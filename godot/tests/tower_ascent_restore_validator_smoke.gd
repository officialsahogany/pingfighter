extends SceneTree

# Production restore/ending/route calls; test doubles only at runtime ports.
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Arrival := preload("res://tests/tower_ascent_node_arrival_test_fixture.gd")
const EventFixture := preload("res://tests/support/tower_scripted_event_test_fixture.gd")
const Catalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")
const EventNode := preload("res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd")
const RecordStore := preload("res://scripts/tower_ascent/tower_ascent_record_store.gd")
const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const ArrivalFlash := preload("res://scripts/tower_ascent/tower_ascent_route_arrival_flash_state.gd")

var _failures: Array[String] = []
var _checks := 0
var _exits := 0
var _paths: Array[String] = []
var _fixtures: Dictionary = {}
var _legacy_settlement: Dictionary = {}

class Owner:
	extends RefCounted
	var selected_character_type := "smasher"
	var current_stage := 1
	var chance_gems_count := 0
	var chance_gems_max := 0
	var perk := "before"
	var pet := "before"
	var tower_ascent_sealed_guardians: Array = []
	var tower_ascent_soul_summoning_owned := false
	var tower_ascent_prayer_count := 4
	var tower_ascent_prayer_locked := true
	func set_tower_ascent_guardian_projection(sealed: Array, soul: bool) -> void:
		tower_ascent_sealed_guardians = sealed.duplicate(true)
		tower_ascent_soul_summoning_owned = soul
	func set_tower_ascent_prayer_projection(count: int, locked: bool) -> void:
		tower_ascent_prayer_count = count
		tower_ascent_prayer_locked = locked
	func request_battle_redraw() -> void:
		pass

class Perks:
	extends RefCounted
	var value := "before"
	var applies := 0
	var pauses := 0
	var resumes := 0
	var arms := 0
	var prayer := 4
	func build_unlock_save_snapshot() -> Dictionary: return {"perk": value}
	func apply_unlock_save_snapshot(data: Dictionary, owner: Object, _registry: Object) -> Dictionary:
		value = str(data.perk)
		owner.perk = value
		applies += 1
		return {"restored": true}
	func _sync_owner(owner: Object) -> void: owner.perk = value
	func _capture_resume_pre_choice_velocity(_owner: Object) -> void: pass
	func _pause_skill_cooldowns_for_choice(_owner: Object, _registry: Object) -> void: pauses += 1
	func _resume_skill_cooldowns_for_choice() -> void: resumes += 1
	func _try_arm_resume_safety(_owner: Object, _registry: Object) -> void: arms += 1
	func cancel_pending_unlock_swap(_owner: Object) -> void: pass
	func get_tower_spring_prayer_count() -> int: return prayer
	func set_tower_spring_prayer_count(count: int, _owner: Object, _registry: Object) -> void: prayer = count

class Pet:
	extends RefCounted
	var value := "before"
	var applies := 0
	func build_save_snapshot() -> Dictionary: return {"pet": value}
	func build_tower_spring_replace_rollback_snapshot() -> Dictionary:
		return {"save_snapshot": build_save_snapshot(), "companion_skill_persistence": {}}
	func apply_save_snapshot(data: Dictionary, owner: Object, _registry: Object) -> Dictionary:
		value = str(data.pet)
		owner.pet = value
		applies += 1
		return {"restored": true}
	func restore_tower_spring_replace_rollback_snapshot(data: Dictionary, owner: Object, registry: Object) -> bool:
		return bool(apply_save_snapshot(data.save_snapshot, owner, registry).restored)

class Skills:
	extends RefCounted
	var equipped_skills: Array[String] = ["before"]
	func get_snapshot() -> Dictionary: return {"equipped_skills": equipped_skills.duplicate()}
	func build_save_snapshot() -> Dictionary: return get_snapshot()
	func apply_save_snapshot(data: Dictionary) -> Dictionary:
		equipped_skills.assign(data.equipped_skills)
		return {"restored": true}

class Audio:
	extends RefCounted
	var stops := 0
	func stop_dash_delay() -> void: stops += 1

class Registry:
	extends RefCounted
	var perks := Perks.new()
	var pet := Pet.new()
	var skills := Skills.new()
	var audio := Audio.new()
	func get_instance(key: String) -> Object:
		return {"runtime_perk_state": perks, "lingpet_egg_runtime": pet,
			"smasher_skill_config": skills, "game_audio": audio}.get(key)
	func get_cached_instance(key: String) -> Object: return get_instance(key)

class MissingEncounterFlow:
	extends "res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
	func get_event_combat_encounter() -> Dictionary: return {}

class RejectRecordStore:
	extends "res://scripts/tower_ascent/tower_ascent_record_store.gd"
	var rejects := 0
	func record_floor_reached(_floor: int, _event_id: String, _boss_id: String = "", _boss_display_name: String = "") -> Dictionary:
		rejects += 1
		return {"accepted": false, "reason": "fixture_store_failure"}

func _initialize() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	# 재클리어 선택(하산/더 오른다)·신선계 길을 시험한다: 신선계 깃발(기본 꺼짐, 2026-10-07)을 켠다.
	Flags.debug_set_immortal_realm_enabled(true)
	_build_fixtures()
	var selected := OS.get_environment("S0A_REVERSE_CASE")
	if selected.is_empty() or selected == "phase": _verify_phases()
	if selected.is_empty() or selected == "targets": _verify_targets()
	if selected.is_empty() or selected == "rollback": _verify_rollback()
	if selected.is_empty() or selected == "identity": _verify_identity()
	for path in _paths:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	Flags.debug_clear_vertical_slice_override()
	Flags.debug_clear_immortal_realm_override()
	_expect(_checks > 20, "seal must execute nonempty assertions")
	print("S0A_VALIDATOR ember=%s checks=%d failures=%d phases=%d" % [OS.get_environment("TOWER_ASCENT_EMBER_RULES"), _checks, _failures.size(), _fixtures.size()])
	for failure in _failures: push_error(failure)
	if _failures.is_empty(): print("tower_ascent_restore_validator_smoke: ok")
	quit(0 if _failures.is_empty() else 1)

func _fresh(stage: int = 1, map_seed: int = 771122) -> Object:
	var flow := Flow.new()
	var path := "user://s0a_validator_%d_%d.cfg" % [OS.get_process_id(), _paths.size()]
	_paths.append(path)
	flow.set_record_store_path_for_tests(path)
	_expect(flow.begin_vertical_slice(null, Callable(), {"run_id": "s0a-fixture", "map_seed": map_seed, "current_stage": stage}), "generated run starts")
	return flow

func _save_fixture(flow: Object) -> void:
	var data: Dictionary = flow.export_persistable_snapshot()
	_expect(not data.is_empty(), "%s production export is persistable" % flow.get_phase_name())
	if not data.is_empty():
		_fixtures[int(data.phase)] = data
		print("S0A_EXPORT phase=%s targets=%d source=%s current=%s" % [flow.get_phase_name(), data.route_target_ids.size(), data.route_source_node_id, data.current_node_id])

func _place_at_gate(flow: Object, floor_number: int) -> void:
	var found := false
	for node: Dictionary in flow.get_graph_nodes():
		if int(node.get("floor", 0)) == floor_number and bool(node.get("gatekeeper", false)):
			var node_id := str(node.id)
			flow.set("_current_node_id", node_id)
			flow.set("_route_source_node_id", node_id)
			flow.set("_route_target_ids", flow.call("_outgoing_target_ids", node_id))
			flow.call("_refresh_route_target_cache")
			found = true
			break
	_expect(found, "production graph owns floor %d gate" % floor_number)

func _build_fixtures() -> void:
	var modal := _fresh(1, Arrival.find_initial_route_seed("guardian_spring"))
	_expect(Arrival.advance_to_node_modal(modal, "guardian_spring"), "actual arrival opens NODE_MODAL")
	_save_fixture(modal)
	modal.call("_reset_runtime_state")
	var route := _fresh()
	route.debug_launch_at_target(0)
	route.update_selective(Arrival.REFERENCE_FLIGHT_SECONDS * Arrival.REFERENCE_SERVE_SPEED_PER_SECOND / maxf(1.0, Tuning.TEMP_ROUTE_AIM_SERVE_SPEED_PER_SECOND))
	route.update_selective(ArrivalFlash.DURATION_SEC)
	_expect(route.get_phase_name() == "MAP_TRANSITION", "actual route arrival reaches MAP_TRANSITION")
	_save_fixture(route)
	route.call("_reset_runtime_state")
	var ending := _fresh(9)
	_place_at_gate(ending, 9)
	_expect(bool(ending.begin_floor_nine_resolution("s0a:first").get("accepted", false)), "terminal first clear commits")
	_save_fixture(ending)
	ending.call("_dismiss_fake_ending_teaser")
	_expect(ending.export_persistable_snapshot().is_empty(), "S11 settlement export is empty")
	_legacy_settlement = ending.export_snapshot()
	_legacy_settlement.stable_boundary = true
	ending.call("_reset_runtime_state")
	var choice := _fresh(9)
	var store := RecordStore.new()
	store.set_save_path(_paths.back())
	_expect(bool(store.record_clear(9, RecordStore.ENDING_STANDARD, false, "s0a:prior").accepted), "prior clear seeded in isolated store")
	_place_at_gate(choice, 9)
	_expect(bool(choice.begin_floor_nine_resolution("s0a:reclear").get("accepted", false)), "terminal reclear opens choice")
	_save_fixture(choice)
	choice.call("_reset_runtime_state")
	var gauntlet := _fresh()
	_expect(bool(gauntlet.call("_activate_graph_phase", 1)), "activate actual upper graph")
	_place_at_gate(gauntlet, 11)
	_expect(bool(gauntlet.begin_floor_eleven_gauntlet("s0a:gauntlet").get("accepted", false)), "gauntlet starts")
	_expect(bool(gauntlet.resolve_gauntlet_victory(Callable(self, "_transition"), null, null, "s0a:victory").get("accepted", false)), "gauntlet victory opens transition")
	_save_fixture(gauntlet)
	gauntlet.call("_reset_runtime_state")
	var combat := _event_flow()
	_expect(combat.begin_vertical_slice(null, Callable(self, "_encounter"), {"run_id": "s0a-event", "map_seed": Arrival.find_initial_question_route_seed("taiji_elder"), "run_state": {"gold": 30}}), "event run starts")
	_expect(Arrival.advance_to_node_modal(combat, "question", null, "scripted_event"), "actual event arrival")
	_drain(combat)
	combat.execute_node_action("scripted_event:taiji_elder:accept", "s0a:event-choice")
	_drain(combat)
	combat.update_selective(0.01)
	_expect(combat.get_phase_name() == "COMBAT", "actual event dispatch reaches COMBAT")
	_save_fixture(combat)
	combat.call("_reset_runtime_state")
	_expect(_fixtures.size() == 6, "six stable phases excluding settlement have production fixtures")

func _event_flow(missing: bool = false) -> Object:
	var flow: Object = MissingEncounterFlow.new() if missing else Flow.new()
	EventFixture.install_pool(flow)
	var descriptor := EventFixture.descriptor()
	descriptor.phases = []
	var option: Dictionary = descriptor.final_options[0].duplicate(true)
	option.effect = {"combat": {"encounter_id": "s0a-event", "victory_reply_key": descriptor.intro_line_keys[0], "defeat_reply_key": descriptor.intro_line_keys[1]}}
	descriptor.final_options = [option]
	var catalog := Catalog.new({"taiji_elder": descriptor})
	flow.set("_scripted_event_catalog", catalog)
	flow.set("_scripted_event_node", EventNode.new(catalog))
	flow.set_event_combat_encounter_resolver(Callable(self, "_resolve"))
	return flow

func _resolve(id: String) -> Dictionary:
	return {"encounter_id": id, "stage": 1, "variant": "podo", "display_name": "fixture"} if id == "s0a-event" else {}

func _drain(flow: Object) -> void:
	var modal: Object = flow.get("_node_modal_state")
	for step in range(100):
		if not modal.is_scripted_event_dialogue_phase(): break
		modal.advance_scripted_event_dialogue()

func _verify_phases() -> void:
	for phase: int in _fixtures:
		var restored := _event_flow() if phase == Flow.PHASE_COMBAT else Flow.new()
		_expect(restored.restore_snapshot(_fixtures[phase]), "allowlisted phase %d restores" % phase)
		_expect(int(restored.get("_phase")) == phase, "phase %d remains exact" % phase)
		restored.call("_reset_runtime_state")
	for invalid: Variant in [99, -3, "1", 1.0, true, null, Flow.PHASE_ROUTE_AIM]:
		var data: Dictionary = _fixtures.get(Flow.PHASE_NODE_MODAL, {}).duplicate(true)
		data.phase = invalid
		_expect(not Flow.new().restore_snapshot(data), "malformed phase %s rejects" % str(invalid))
	var absent: Dictionary = _fixtures.get(Flow.PHASE_NODE_MODAL, {}).duplicate(true)
	absent.erase("phase")
	_expect(not Flow.new().restore_snapshot(absent), "missing phase rejects")
	var plain: Dictionary = _fixtures.get(Flow.PHASE_NODE_MODAL, {}).duplicate(true)
	plain.phase = Flow.PHASE_COMBAT
	_expect(not Flow.new().restore_snapshot(plain), "ordinary COMBAT rejects")

func _verify_targets() -> void:
	var data: Dictionary = _legacy_settlement
	_expect(not data.is_empty() and data.route_target_ids.is_empty(), "terminal production settlement has zero targets")
	var restored := Flow.new()
	var owner := Owner.new()
	var registry := Registry.new()
	_expect(not restored.restore_snapshot(data, Callable(self, "_exit_run"), owner, registry), "S11 terminal settlement restore rejects")
	_expect(not restored.is_active(), "rejected settlement does not open")
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_SPACE
	_expect(not restored.handle_input(key), "rejected settlement consumes no confirmation")
	_expect(_exits == 0 and not restored.is_active(), "rejected settlement invokes no exit callback")
	print("S0A_SETTLEMENT rejected=true exit_calls=%d" % _exits)
	for phase in [Flow.PHASE_NODE_MODAL, Flow.PHASE_MAP_TRANSITION, Flow.PHASE_COMBAT]:
		for count in [0, 3]:
			var invalid: Dictionary = _fixtures.get(phase, {}).duplicate(true)
			invalid.route_target_ids = [] if count == 0 else ["a", "b", "c"]
			var flow := _event_flow() if phase == Flow.PHASE_COMBAT else Flow.new()
			_expect(not flow.restore_snapshot(invalid), "phase %d rejects %d targets" % [phase, count])
			flow.call("_reset_runtime_state")

func _payload(data: Dictionary) -> Dictionary:
	var result := data.duplicate(true)
	result.fallen_monk_history = [{"node_id": str(data.get("current_node_id", "")), "node_resolution_id": "s0a:monk"}]
	result.fallen_monk_runtime_snapshot = {"perk": "saved"}
	result.fallen_monk_skill_config_snapshot = {"equipped_skills": ["saved"]}
	result.guardian_state = {"runtime_snapshot": {"pet": "saved"}}
	return result

func _verify_rollback() -> void:
	for leg in ["targets", "encounter", "late_phase", "defeat_callback"]:
		var phase: int = Flow.PHASE_COMBAT if leg in ["encounter", "defeat_callback"] else Flow.PHASE_NODE_MODAL
		var data := _payload(_fixtures.get(phase, {}))
		if leg == "targets": data.route_target_ids = []
		if leg == "late_phase": data.phase = Flow.PHASE_FAKE_ENDING_TEASER
		if leg == "defeat_callback":
			var source := _event_flow()
			_expect(source.restore_snapshot(_fixtures[Flow.PHASE_COMBAT]), "defeat fixture restores actual unresolved encounter")
			_expect(bool(source.get("_scripted_event_node").record_combat_defeat(source.get_current_node_id()).accepted), "production event records pending defeat")
			data = _payload(source.export_persistable_snapshot())
			data.run_state.chance_gems = 0
			source.call("_reset_runtime_state")
		var flow: Object = _event_flow(leg == "encounter") if phase == Flow.PHASE_COMBAT else Flow.new()
		var store := RejectRecordStore.new()
		if leg == "defeat_callback": flow.set("_record_store", store)
		var owner := Owner.new()
		owner.chance_gems_count = 7
		owner.chance_gems_max = 9
		var registry := Registry.new()
		_expect(not flow.restore_snapshot(data, Callable(self, "_encounter"), owner, registry), "%s failure rejects" % leg)
		_expect(registry.perks.applies >= 2 and registry.pet.applies >= 2, "%s actually applies saved state then rollback" % leg)
		_expect(owner.perk == "before" and owner.pet == "before", "%s restores owner perk and guardian" % leg)
		_expect(registry.skills.equipped_skills == ["before"], "%s restores equipped skills" % leg)
		_expect(not flow.is_active() and not flow.get("_modal_lifecycle").is_active(), "%s leaves no active modal" % leg)
		_expect(owner.tower_ascent_prayer_count == 4 and owner.tower_ascent_prayer_locked and registry.perks.prayer == 4, "%s restores prayer projection" % leg)
		_expect(owner.chance_gems_count == 7 and owner.chance_gems_max == 9, "%s restores chance-gem projection" % leg)
		if leg == "defeat_callback": _expect(store.rejects == 1, "indirect resolve_defeat failure reaches production settlement store")
		if leg == "late_phase":
			_expect(registry.perks.pauses == 1 and registry.perks.resumes == 1 and registry.perks.arms == 1, "late failure resumes cooldown and safety once")
			_expect(registry.audio.stops >= 1, "late modal failure retains loop-audio stop")
		print("S0A_ROLLBACK leg=%s perk=%s pet=%s applies=%d/%d pauses=%d resumes=%d" % [leg, owner.perk, owner.pet, registry.perks.applies, registry.pet.applies, registry.perks.pauses, registry.perks.resumes])

func _verify_identity() -> void:
	var flow := Flow.new()
	var unique := {}
	for index in range(256):
		var id: String = flow.call("_new_run_id", "tower-run-")
		_expect(not unique.has(id) and id.begins_with("tower-run-") and id.length() >= 41, "independent IDs are unique and collision resistant")
		unique[id] = true
		_expect(not id.contains(":") and id.is_valid_filename(), "run ID preserves resolution and path delimiters")
	seed(91472)
	var expected := [randi(), randi(), randi()]
	seed(91472)
	var first := randi()
	var before: Dictionary = flow.get("_gameplay_rng_state").duplicate(true)
	flow.call("_new_run_id", "vertical-slice-")
	_expect([first, randi(), randi()] == expected, "identity does not advance global gameplay RNG")
	_expect(flow.get("_gameplay_rng_state") == before, "identity does not advance Tower gameplay RNG state")
	_expect(flow.ensure_run_started(null), "economy creates production run ID")
	var id: String = flow.get_run_id()
	_expect(id.begins_with("tower-run-") and id.length() >= 41, "economy uses independent ID generator")
	_expect(flow.prepare_vertical_slice_combat(null, {"map_seed": 42, "reuse_existing_run": true}), "map reuses boot economy run")
	_expect(flow.get_run_id() == id, "reuse preserves exact existing ID")
	var resolution: String = flow.call("_make_resolution_id", "node", "kind")
	_expect(resolution.split(":") == PackedStringArray([id, "node", "kind"]), "resolution identity remains three components")
	_expect(not flow.get_header_subtitle().contains(id), "localized header does not lay out the long internal ID")
	_expect(ThemeDB.fallback_font.get_string_size(flow.get_header_subtitle(), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x <= 390.0, "localized header fits before the map close hint")
	flow.call("_reset_runtime_state")
	var fresh := Flow.new()
	_expect(fresh.prepare_vertical_slice_combat(null, {"map_seed": 42}), "fresh map starts")
	_expect(str(fresh.get_run_id()).begins_with("vertical-slice-"), "map preserves vertical-slice prefix")
	fresh.call("_reset_runtime_state")
	print("S0A_ID unique=%d global_rng_unchanged=1 tower_rng_unchanged=1 reuse=1 delimiter=1" % unique.size())

func _exit_run() -> void: _exits += 1
func _encounter(_data: Dictionary) -> void: pass
func _transition(_data: Dictionary) -> void: pass
func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)

extends SceneTree

const Ports := preload("res://tests/support/tower_combat_checkpoint_fixture.gd")
const SaveFixture := preload("res://tests/support/tower_ascent_run_save_fixture.gd")
const Arrival := preload("res://tests/tower_ascent_node_arrival_test_fixture.gd")
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Store := preload("res://scripts/tower_ascent/tower_ascent_run_save_store.gd")
const Equipped := preload("res://scripts/tower_ascent/tower_ascent_equipped_skill_snapshot.gd")
const Owners := preload("res://scripts/tower_ascent/tower_combat_owner_checkpoint.gd")
const Checkpoint := preload("res://scripts/tower_ascent/tower_combat_checkpoint.gd")
const Score := preload("res://scripts/tower_ascent/tower_combat_score_checkpoint.gd")
const Context := preload("res://scripts/characters/runtime_perk_character_context.gd")
const Unlock := preload("res://scripts/characters/runtime_perk_unlock_choice_apply.gd")
const Common := preload("res://scripts/characters/common_skill_catalog.gd")
const Vision := preload("res://scripts/characters/dalji_vision_chosik_state.gd")
const InfoOwner := preload("res://scripts/hud/character_info_overlay_owner_state.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const CHARACTERS := ["smasher", "viper", "soldier", "blacksmith", "optimus"]
const SKILL := Common.DALJI_VISION_CHAIN_TOP_ID
const UNLOCK := Common.DALJI_VISION_CHAIN_TOP_UNLOCK_ID

class SmasherProbe:
	extends "res://scripts/characters/smasher_skill_config.gd"
	var unlock_calls := 0
	func unlock_and_equip_skill(skill_id: String) -> bool:
		unlock_calls += 1
		return super.unlock_and_equip_skill(skill_id)

class ViperProbe:
	extends "res://scripts/characters/viper_skill_config.gd"
	var unlock_calls := 0
	func unlock_and_equip_skill(skill_id: String) -> bool:
		unlock_calls += 1
		return super.unlock_and_equip_skill(skill_id)

class CommandoProbe:
	extends "res://scripts/characters/commando_skill_config.gd"
	var unlock_calls := 0
	func unlock_and_equip_skill(skill_id: String) -> bool:
		unlock_calls += 1
		return super.unlock_and_equip_skill(skill_id)

class BlacksmithProbe:
	extends "res://scripts/characters/blacksmith_skill_config.gd"
	var unlock_calls := 0
	func unlock_and_equip_skill(skill_id: String) -> bool:
		unlock_calls += 1
		return super.unlock_and_equip_skill(skill_id)

class OptimusProbe:
	extends "res://scripts/characters/optimus_skill_config.gd"
	var unlock_calls := 0
	func unlock_and_equip_skill(skill_id: String) -> bool:
		unlock_calls += 1
		return super.unlock_and_equip_skill(skill_id)


class SyncProbe:
	extends "res://scripts/characters/runtime_perk_state.gd"
	var clear_equipment_on_apply := false
	var apply_calls := 0
	func apply_unlock_save_snapshot(snapshot: Dictionary, target: Object = null, modules: Object = null) -> Dictionary:
		apply_calls += 1
		var result := super.apply_unlock_save_snapshot(snapshot, target, modules)
		if clear_equipment_on_apply:
			var context := Context.new()
			var skills: Object = modules.get_instance(context.get_skill_config_key(context.get_owner_character_type(target)))
			var list: Array = skills.get("equipped_permanent" if context.get_owner_character_type(target) == "soldier" else "equipped_skills")
			list.clear()
		return result

var failures: Array[String] = []
var assertions := 0
var mode := ""
var token := ""
var reverse := OS.get_environment("S12_REVERSE")
var owner: Node2D
var registry: Object
var flow: Object
var config: Object
var character := ""
var expected := ConfigFile.new()


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--s12-mode="): mode = argument.trim_prefix("--s12-mode=")
		if argument.begins_with("--s12-token="): token = argument.trim_prefix("--s12-token=")
	if not token.begins_with("tower_s12_") or not OS.get_user_data_dir().replace("\\", "/").ends_with("/" + token):
		quit(1)
		return
	call_deferred("_run")


func _run() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	if mode == "read":
		check(expected.load("user://s12_expected.cfg") == OK, "read writer manifest")
		check(int(expected.get_value("writer", "pid", 0)) != OS.get_process_id(), "fresh reader PID differs")
	elif mode == "write":
		expected.set_value("writer", "pid", OS.get_process_id())
	for id: String in CHARACTERS:
		character = id
		prepare()
		if mode == "write": write_character()
		elif mode == "read":
			read_character()
			contracts()
		else: check(false, "known child mode")
		cleanup()
	if mode == "write": check(expected.save("user://s12_expected.cfg") == OK, "writer manifest durable")
	print("S12_CHECKS mode=%s assertions=%d failures=%s ember=%s reverse=%s" % [mode, assertions, JSON.stringify(failures), OS.get_environment("TOWER_ASCENT_EMBER_RULES"), reverse])
	print("S12_CHILD_DONE mode=%s failures=%d" % [mode, failures.size()])
	quit(0 if failures.is_empty() else 1)


func prepare() -> void:
	owner = Ports.Owner.new()
	root.add_child(owner)
	current_scene = owner
	owner.set("selected_character_type", character)
	owner.set("current_stage", 1)
	registry = Ports.Registry.new()
	config = {"smasher": SmasherProbe, "viper": ViperProbe, "soldier": CommandoProbe, "blacksmith": BlacksmithProbe, "optimus": OptimusProbe}[character].new()
	registry.overrides[Context.new().get_skill_config_key(character)] = config
	registry.overrides["runtime_perk_state"] = SyncProbe.new()
	flow = Flow.new()
	registry.tower = flow
	flow.set_record_store_path_for_tests(OS.get_user_data_dir().path_join(character + "_records.cfg"))
	check(Owners.prepare(registry, 1, character), "S5 production owners prepared")
	registry.get_instance("ember_run_life_state")
	# No fixed default-slot assumptions: report and derive them from live config.
	print("S12_DEFAULT character=%s equipped=%s" % [character, JSON.stringify(config.get_snapshot().equipped_skills)])


func cleanup() -> void:
	current_scene = null
	flow.call("_reset_runtime_state")
	registry.tower = null
	registry.overrides.clear()
	registry.clear_all()
	owner.free()


func slot(suffix: String) -> String:
	return OS.get_user_data_dir().path_join(character + "_" + suffix + ".cfg")


func save_snapshot(snapshot: Dictionary, suffix: String) -> void:
	var session := SaveFixture.new().session(snapshot)
	session.runtime_character_id = character
	var store := Store.new()
	store.set_save_path(slot(suffix))
	var result: Dictionary = store.save(session, snapshot)
	check(bool(result.get("ok", false)), "disk write " + suffix + ": " + str(result))
	print("S12_DISK character=%s slot=%s generation=%d" % [character, suffix, int(result.get("generation", 0))])


func load_snapshot(suffix: String) -> Dictionary:
	var store := Store.new()
	store.set_save_path(slot(suffix))
	var result: Dictionary = store.load()
	check(bool(result.get("found", false)), "disk read " + suffix + ": " + str(result.get("reason", "")))
	return result.get("snapshot", {})


func write_character() -> void:
	var seed_value := Arrival.find_initial_route_seed("guardian_spring")
	check(flow.begin_vertical_slice(null, Callable(), {"run_id": "s12-" + character, "map_seed": seed_value}), "production map begins")
	check(Arrival.advance_to_node_modal(flow, "guardian_spring"), "production NODE_MODAL reached")
	flow.set("_active_owner", owner)
	flow.set("_active_registry", registry)
	var perk: Object = registry.get_instance("runtime_perk_state")
	var choice: Dictionary = registry.get_instance("runtime_perk_catalog").get_perk_data(UNLOCK)
	var acquired := Unlock.new().apply_choice_from_runtime_state(perk, choice, owner, registry)
	check(bool(acquired.get("accepted", false)) and config.is_skill_equipped(SKILL), "real manual acquisition equips learned Chosik")
	check(int(config.unlock_calls) == 1, "acquisition has exactly one unlock call")
	# Non-default slot order must round-trip without recalculation.
	var list: Array = config.get("equipped_permanent" if character == "soldier" else "equipped_skills")
	list.reverse()
	if character == "soldier":
		var weapons: Object = registry.get_instance("commando_weapon_controller")
		weapons.prepare_stage_start(1)
		check(weapons.add_rental_weapon("ak47", 1, 7, true), "production rental acquired with consumed ammo")
	var snapshot: Dictionary = flow.export_persistable_snapshot()
	check(not snapshot.is_empty() and snapshot.build_state.has(Equipped.KEY), "NODE_MODAL export contains equipped slice")
	var image := Equipped.capture(owner, registry)
	expected.set_value(character, "equipped", image)
	expected.set_value(character, "display", config.get_snapshot())
	save_snapshot(snapshot, "map")
	for version in [11, 12]:
		var legacy := snapshot.duplicate(true)
		legacy.schema_version = version
		legacy.build_state.erase(Equipped.KEY)
		save_snapshot(legacy, "legacy" + str(version))
	var coexist := snapshot.duplicate(true)
	coexist.fallen_monk_history = [{"node_id": snapshot.current_node_id, "node_resolution_id": "s12-monk"}]
	coexist.fallen_monk_runtime_snapshot = perk.build_unlock_save_snapshot()
	coexist.fallen_monk_skill_config_snapshot = {"character_type": character, "equipped_skills": [SKILL, SKILL]}
	save_snapshot(coexist, "monk")
	# S5 disk transport uses the same live owners, including the weapon controller.
	var combat := snapshot.duplicate(true)
	var live := snapshot.duplicate(true)
	for node: Dictionary in flow.get_graph_nodes():
		var candidate := live.duplicate(true)
		candidate.current_node_id = str(node.id)
		var encounter := Checkpoint.resolve_encounter(candidate)
		if int(encounter.get("stage", 0)) != 1: continue
		live = candidate
		live.phase = 0
		live.stable_boundary = false
		combat["combat_checkpoint"] = {
			"version": Checkpoint.VERSION, "run_id": snapshot.run_id, "node_id": live.current_node_id,
			"battle_attempt": "0123456789abcdef0123456789abcdef", "generation": 2, "base_generation": 1,
			"base_sha256": Checkpoint.fingerprint(snapshot), "sequence": 1, "encounter": encounter,
			"live_snapshot": live, "score": Score.capture(registry.get_instance("match_score_state"), registry.get_instance("ember_run_life_state"), registry.get_instance("round_flow_state")),
			"owners": Owners.capture(owner, registry, 1, character), "complete": true}
		break
	check(combat.has("combat_checkpoint") and Checkpoint.validate(combat).is_empty(), "valid S5 combat attachment")
	# Establish generation 1 so S5's base-generation contract stays real.
	save_snapshot(snapshot, "combat")
	save_snapshot(combat, "combat")
	if character == "viper": write_real_monk()


func write_real_monk() -> void:
	var runtime: Object = registry.get_instance("runtime_perk_state")
	var extra: Dictionary = registry.get_instance("runtime_perk_catalog").get_perk_data(Common.GAKSITAL_VISION_FAN_THROW_UNLOCK_ID)
	check(bool(Unlock.new().apply_choice_from_runtime_state(runtime, extra, owner, registry).get("accepted", false)), "fill final slot by real acquisition")
	check(config.is_shared_slot_full(), "real monk starts with full Chosik slots")
	flow.call("_reset_runtime_state")
	check(flow.begin_vertical_slice(null, Callable(), {"run_id": "s12-monk-viper", "map_seed": Arrival.find_initial_route_seed("fallen_monk"), "node_modal_kind": "fallen_monk", "run_state": {"muhon": 40}}), "real monk route begins")
	flow.set("_active_owner", owner)
	flow.set("_active_registry", registry)
	var arrived := bool(flow.get("_run_save_trigger").without_requests(Callable(Arrival, "advance_to_node_modal").bind(flow, "fallen_monk", owner)))
	check(arrived, "real monk NODE_MODAL reached")
	if not arrived:
		print("S12_MONK_ARRIVAL phase=%s modal=%s" % [flow.get_phase_name(), str(flow.get_node_modal_view_model())])
		return
	var action := {}
	for value: Dictionary in flow.get_node_modal_view_model().get("actions", []):
		if str(value.get("id", "")).begins_with("fallen_monk:acquire:"):
			action = value
			break
	check(not action.is_empty(), "production monk offers unowned class Chosik")
	var opened: Dictionary = flow.execute_node_action(str(action.get("id", "")), "s12-monk-confirm")
	check(bool(opened.get("accepted", false)) and runtime.has_pending_unlock_swap(), "full-slot monk opens production swap")
	var pending: Dictionary = runtime.get_pending_unlock_swap()
	for index in range(pending.get("candidates", []).size()):
		if pending.candidates[index].skill_id != SKILL:
			runtime.call("_select_unlock_swap_index", index)
			break
	check(runtime.confirm_pending_unlock_swap(owner, registry), "real monk swap confirmed")
	flow.update_selective(0.0, owner)
	check(flow.get_fallen_monk_history().size() == 1 and not flow.has_pending_guardian_spring_chosik_swap(), "one committed monk history, no pending swap")
	var saved: Dictionary = flow.export_persistable_snapshot()
	check(not saved.is_empty(), "post-swap NODE_MODAL is persistable")
	if saved.is_empty(): return
	expected.set_value(character, "monk_real", Equipped.capture(owner, registry))
	save_snapshot(saved, "monk_real")
	print("S12_MONK_WRITE character=viper history=%d equipped=%s" % [flow.get_fallen_monk_history().size(), JSON.stringify(config.get_snapshot().equipped_skills)])


func read_character() -> void:
	var snapshot := load_snapshot("map")
	var image: Dictionary = expected.get_value(character, "equipped", {})
	var initial := Equipped.capture(owner, registry)
	var initial_skills: Array = config.get_snapshot().equipped_skills
	if reverse == "missing": snapshot.build_state.erase(Equipped.KEY)
	check(flow.prepare_resume_snapshot(snapshot, owner, registry), "production map resume prepares")
	if reverse == "replay": config.unlock_and_equip_skill(SKILL)
	if reverse == "weapon" and character == "soldier": registry.get_instance("commando_weapon_controller").prepared_stage_id = 0
	check(Equipped.capture(owner, registry) == image, "map data exactly equals writer")
	check(config.get_snapshot().equipped_skills.has(SKILL), "learned Chosik remains equipped")
	var info: Object = InfoOwner.skill_config(registry, character, Context.new())
	check(info.get_snapshot().equipped_skills == config.get_snapshot().equipped_skills, "real info-window slot source equals restored equipment")
	check(int(config.unlock_calls) == 0, "restore unlock call count is zero")
	var activation := Vision.new().update(0.0, {"up_pressed": true}, true, Vector2(300, 650),
		{"ball_active": true, "special_gauge": 500.0, "height": 750.0}, {"skill_config": config})
	check(bool(activation.get("activated", false)), "real command activates learned Chosik")
	print("S12_MAP character=%s equal=%s slot=%s activated=%s unlock_calls=%d" % [character, Equipped.capture(owner, registry) == image, config.is_skill_equipped(SKILL), activation.get("activated", false), config.unlock_calls])
	flow.cancel_prepared_resume()
	check(Equipped.capture(owner, registry) == initial, "cancel restores complete original slice")
	check(int(config.unlock_calls) == 0, "cancel does not replay unlock")
	for version in [11, 12]:
		var legacy := load_snapshot("legacy" + str(version))
		check(flow.prepare_resume_snapshot(legacy, owner, registry), "legacy v%d accepted" % version)
		if reverse == "legacy":
			var legacy_list: Array = config.get("equipped_permanent" if character == "soldier" else "equipped_skills")
			legacy_list.clear()
			# Empty-default characters must also retain a previously selected skill.
			if initial_skills.is_empty(): legacy_list.append(SKILL)
		check(config.get_snapshot().equipped_skills == initial_skills, "legacy v%d keeps current equipment" % version)
		print("S12_LEGACY character=%s version=%d retained=%s" % [character, version, config.get_snapshot().equipped_skills == initial_skills])
		flow.cancel_prepared_resume()
	# Missing keys must also preserve a non-default current selection, including
	# the two empty-default characters and commando's permanent skill list.
	for version in [11, 12]:
		check(Equipped.restore(image, owner, registry), "prepare selected legacy equipment")
		var selected: Array = config.get_snapshot().equipped_skills
		check(flow.prepare_resume_snapshot(load_snapshot("legacy" + str(version)), owner, registry), "selected legacy v%d accepted" % version)
		if reverse == "legacy":
			config.get("equipped_permanent" if character == "soldier" else "equipped_skills").clear()
		check(config.get_snapshot().equipped_skills == selected, "legacy v%d keeps selected equipment" % version)
		print("S12_LEGACY_SELECTED character=%s version=%d retained=%s" % [character, version, config.get_snapshot().equipped_skills == selected])
		flow.cancel_prepared_resume()
	Equipped.restore(initial, owner, registry)
	var monk := load_snapshot("monk")
	check(flow.prepare_resume_snapshot(monk, owner, registry), "monk coexist resume")
	if reverse == "double":
		flow.get("_fallen_monk_node").restore_runtime(owner, registry)
	check(Equipped.capture(owner, registry) == image, "general image overrides stale monk without duplicate slots")
	check(int(config.unlock_calls) == 0, "monk coexist never replays unlock")
	flow.cancel_prepared_resume()


func contracts() -> void:
	var snapshot := load_snapshot("map")
	var image: Dictionary = expected.get_value(character, "equipped", {})
	var original := Equipped.capture(owner, registry)
	# Adversarial synchronization probe: real perk application runs first, then
	# the probe clears its dependent slots. Only a later data install can win.
	var runtime: Object = registry.get_instance("runtime_perk_state")
	runtime.clear_equipment_on_apply = true
	if reverse == "order":
		Equipped.restore(image, owner, registry)
		snapshot.build_state.erase(Equipped.KEY)
	check(flow.prepare_resume_snapshot(snapshot, owner, registry), "ordering probe resume")
	check(Equipped.capture(owner, registry) == image, "perk apply precedes equipped install")
	print("S12_ORDER character=%s installed_after_sync=%s" % [character, Equipped.capture(owner, registry) == image])
	runtime.clear_equipment_on_apply = false
	flow.cancel_prepared_resume()
	Equipped.restore(original, owner, registry)
	for mutation: String in ["empty", "foreign_character", "missing_field", "wrong_type", "bad_skill_type", "duplicate_skill"]:
		var invalid := load_snapshot("map")
		var data: Dictionary = invalid.build_state[Equipped.KEY]
		var key := Context.new().get_skill_config_key(character)
		if mutation == "empty": data.clear()
		elif mutation == "foreign_character": data.character = "not_this_character"
		elif mutation == "missing_field": data.state[key].erase("item_cooldown_multiplier")
		elif mutation == "wrong_type": data.state[key].item_cooldown_multiplier = "bad"
		elif mutation in ["bad_skill_type", "duplicate_skill"]:
			var field := "equipped_permanent" if character == "soldier" else "equipped_skills"
			data.state[key][field] = [17] if mutation == "bad_skill_type" else [SKILL, SKILL]
		check(not flow.prepare_resume_snapshot(invalid, owner, registry), "reject malformed " + mutation)
		check(Equipped.capture(owner, registry) == original, "rejection preserves old slice " + mutation)
	check(int(config.unlock_calls) == 0 if reverse.is_empty() else true, "all restore/rollback legs have zero unlock calls")
	# Non-default scalar fields are data even when a standalone probe does not
	# represent an authored perk build. S4/S5 parity above uses a real build.
	var scalar_image := original.duplicate(true)
	var config_key := Context.new().get_skill_config_key(character)
	scalar_image.state[config_key].runtime_cooldown_multiplier = 0.73
	scalar_image.state[config_key].item_cooldown_multiplier = 0.81
	check(Equipped.restore(scalar_image, owner, registry), "non-default multipliers install")
	check(Equipped.capture(owner, registry) == scalar_image, "all scalar fields preserved")
	Equipped.restore(original, owner, registry)
	for stage in range(1, 9):
		var stage_schema := Owners.schema(stage, character)
		for path: String in Equipped.schema(character):
			check(stage_schema[path] == Equipped.schema(character)[path], "S5 character slice is stage-independent %d/%s" % [stage, path])
	print("S12_CONTRACTS character=%s assertions=%d failures=%s" % [character, assertions, JSON.stringify(failures)])
	var combat := load_snapshot("combat")
	check(flow.prepare_resume_snapshot(combat, owner, registry), "S5 flow resume prepares")
	check(Owners.restore(combat.combat_checkpoint.owners, owner, registry), "S5 production owner restore")
	check(Equipped.capture(owner, registry) == image, "S4 and S5 character slices identical")
	check(config.get_snapshot() == expected.get_value(character, "display", {}), "S4 and S5 full skill_config snapshots identical")
	print("S12_PATH_PARITY character=%s equal=%s" % [character, Equipped.capture(owner, registry) == image])
	flow.cancel_prepared_resume()
	if character == "viper":
		var monk_real := load_snapshot("monk_real")
		check(flow.prepare_resume_snapshot(monk_real, owner, registry), "real committed monk swap resumes")
		check(Equipped.capture(owner, registry) == expected.get_value(character, "monk_real", {}), "real monk swapped slot order preserved")
		check(int(config.unlock_calls) == 0, "real monk resume no acquisition replay")
		print("S12_MONK_READ character=viper equal=%s unlock_calls=%d" % [Equipped.capture(owner, registry) == expected.get_value(character, "monk_real", {}), config.unlock_calls])
		flow.cancel_prepared_resume()


func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition: failures.append(character + ": " + message)

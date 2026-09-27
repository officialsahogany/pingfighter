extends SceneTree

const EventFixture := preload("res://tests/support/tower_scripted_event_test_fixture.gd")
# expect-zero-object-leaks

const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Catalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")
const EventNode := preload("res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd")
const RunState := preload("res://scripts/tower_ascent/tower_ascent_run_state.gd")
const Arrival := preload("res://tests/tower_ascent_node_arrival_test_fixture.gd")
const Driver := preload("res://scripts/core/battle_scene_match_flow_driver.gd")
const Renderer := preload("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")

const FIXTURE_ID := "temporary_event_encounter"
const ACTION := "scripted_event:taiji_elder:accept"
var _failures: Array[String] = []
var _checks := 0
var _encounters: Array[Dictionary] = []
var _seed := 0
var _snapshot_keys := 0
var _continues := 0
var _ember_exits := 0

class Owner:
	extends RefCounted
	var current_stage := 1
	var chance_gems_count := 0
	var chance_gems_max := 0

class Scoreboard:
	extends RefCounted
	func get_player_points() -> int: return 2
	func get_boss_points() -> int: return 7
	func get_win_goal() -> int: return 7
	func get_last_scoring_side() -> String: return "boss"

class RuntimeState:
	extends RefCounted
	func _capture_resume_pre_choice_velocity(_owner: Object) -> void: pass
	func _pause_skill_cooldowns_for_choice(_owner: Object, _registry: Object) -> void: pass
	func _resume_skill_cooldowns_for_choice() -> void: pass
	func _try_arm_resume_safety(_owner: Object, _registry: Object) -> void: pass

class ContinueScreen:
	extends RefCounted
	var resume := Callable()
	var consume := Callable()
	var calls := 0
	func show_with_consume(_owner: Object, _registry: Object, next: Callable, spend: Callable) -> bool:
		calls += 1
		resume = next
		consume = spend
		return true
	func confirm() -> void:
		var next := resume
		var spend := consume
		resume = Callable()
		consume = Callable()
		if spend.is_valid(): spend.call()
		if next.is_valid(): next.call()

class Registry:
	extends RefCounted
	var entries: Dictionary = {}
	func get_instance(key: String) -> Object: return entries.get(key, null)
	func get_cached_instance(key: String) -> Object: return get_instance(key)

class TransitionSink:
	extends RefCounted
	var encounters: Array[Dictionary] = []
	func begin_tower_boss_transition(_owner: Object, _registry: Object, encounter: Dictionary) -> bool:
		encounters.append(encounter.duplicate(true))
		return true

func _initialize() -> void:
	var previous_ember_flag := OS.get_environment("TOWER_ASCENT_EMBER_RULES")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
	Flags.debug_set_vertical_slice_enabled(true)
	_seed = Arrival.find_initial_question_route_seed("taiji_elder")
	_verify_node_legs()
	_verify_production_victory_and_restore()
	_verify_defeat_and_retry()
	_verify_recorded_result_restore()
	_verify_extension_contract()
	print("EMBER_EVENT_LIFECYCLE off retry_prompt=1 gem_spent=1 callback_once=1")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "1")
	_verify_ember_event_restore()
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", previous_ember_flag)
	Flags.debug_clear_vertical_slice_override()
	if _failures.is_empty():
		print("tower_event_combat_lifecycle_seal: legs=14 entry_pending=1 noncombat_immediate=1 unknown_closed=1 identity_no_fallback=1 c3_fields=4 production_request_return=1 victory_defeat_distinct=1 floor_row_unchanged=1 rewards_once=1 duplicate=already_committed defeat_owner=chance_gems pending_roundtrip=1 midcombat_identity=1 reentry_fields=32 snapshot_keys=%d modal_allowlist_entries=1 renderer_dispatch_entries=1 reentry_state_fields=1 dummy_source_mentions=0" % _snapshot_keys)
		print("tower_event_combat_lifecycle_checks: %d" % _checks)
		print("tower_event_combat_lifecycle_smoke: ok")
		quit(0)
	else:
		for failure in _failures: push_error(failure)
		quit(1)

func _descriptor(encounter_id: String = FIXTURE_ID) -> Dictionary:
	var descriptor: Dictionary = EventFixture.descriptor()
	descriptor["phases"] = []
	var option: Dictionary = descriptor["final_options"][0].duplicate(true)
	option["cost"] = {"gold": 2}
	option["conditions"] = {}
	option["effect"] = {"rewards": {"gold": 11}, "combat": {
		"encounter_id": encounter_id,
		"victory_reply_key": descriptor["intro_line_keys"][0],
		"defeat_reply_key": descriptor["intro_line_keys"][1],
	}}
	descriptor["final_options"] = [option]
	return descriptor

func _restore_ember_flow(snapshot: Dictionary, finish: Callable = Callable()) -> Object:
	var restored := Flow.new()
	EventFixture.install_pool(restored)
	restored.set("_scripted_event_catalog", _catalog())
	restored.set("_scripted_event_node", EventNode.new(restored.get("_scripted_event_catalog")))
	restored.set_event_combat_encounter_resolver(Callable(self, "_resolve"))
	_expect(not snapshot.is_empty() and restored.restore_snapshot(snapshot, finish if finish.is_valid() else Callable(self, "_capture")), "ember full event owner restores stable snapshot")
	var carried: Object = restored.get("_run_state")
	var expected: Dictionary = snapshot.get("run_state", {}).duplicate(true)
	# Existing Ember load migration discards legacy retry gems. The live defeat
	# leg separately proves they were not spent; every Ember field stays exact.
	expected["chance_gems"] = 0
	_expect(carried.export_economy() == expected, "ember stable boundary preserves all economy fields except legacy gem migration")
	var before: Dictionary = carried.export_economy()
	_expect(not carried.try_grant_floor_transition_ember(2) and carried.export_economy() == before, "ember restored current floor cannot pay again")
	return restored


func _verify_ember_event_restore() -> void:
	var flow: Object = _new_flow()
	var run: Object = flow.get("_run_state")
	run.apply_ember_delta(-4, "round_lost")
	_expect(run.grant_ember_card("prior-event-battle"), "ember event fixture records max-only purchase")
	# Seed carried economy independently of the event descriptor; all stable
	# boundaries must retain a nonempty floor receipt and card purchase history.
	_expect(run.try_grant_floor_transition_ember(2), "ember event fixture carries a prior floor grant")
	var modal := _restore_ember_flow(flow.export_persistable_snapshot())
	_expect(modal.get_phase_name() == "NODE_MODAL", "ember NODE_MODAL restored phase")
	modal.execute_node_action(ACTION, "ember-event-choice")
	_drain(modal)
	modal.update_selective(0.01)
	_expect(modal.get_phase_name() == "COMBAT" and modal.get_event_combat_state().status == "in_combat", "ember restored NODE_MODAL resumes through event combat")
	print("EMBER_RESTORE NODE_MODAL full_owner=1 resume=event_combat fields=all floor_once=1")
	var saved: Dictionary = modal.export_persistable_snapshot()
	var resumed := _restore_ember_flow(saved)
	_expect(resumed.get_event_combat_encounter().get("encounter_id") == FIXTURE_ID, "ember COMBAT resume keeps encounter identity")
	_expect(resumed.prepare_vertical_slice_combat(null, {"node_reward_bundle": {"gold": 5}}) and resumed.begin_vertical_slice(null, Callable(self, "_capture")), "ember restored COMBAT finishes victory into source modal")
	_expect(resumed.get_phase_name() == "NODE_MODAL", "ember victory restores source modal")
	print("EMBER_RESTORE COMBAT full_owner=1 resume=victory fields=all floor_once=1")
	var loser := _restore_ember_flow(saved)
	var loser_run: Object = loser.get("_run_state")
	loser_run.apply_ember_delta(-99, "round_lost")
	# Direct injection must not bypass the no-continue resolver.
	loser_run.set("_chance_gems", 3)
	var registry := Registry.new()
	var screen := ContinueScreen.new()
	registry.entries = {"scoreboard_state": Scoreboard.new(), "runtime_perk_state": RuntimeState.new(), "defeat_chance_gems_continue_screen": screen}
	var owner := Owner.new()
	var continues_before := _continues
	var record_path := "user://ember-rev1-settlement-%d.cfg" % Time.get_ticks_usec()
	loser.set_record_store_path_for_tests(record_path)
	for repeat in range(2):
		_expect(loser.resolve_defeat(registry, owner, Callable(self, "_continued"), Callable(self, "_ember_exited")), "ember event defeat enters production settlement")
	_expect(loser.get_phase_name() == "RUN_SETTLEMENT" and loser_run.get_chance_gems() == 3 and screen.calls == 0 and _continues == continues_before and _ember_exits == 0, "ember full flow bypasses continue without spending injected gems or exiting early")
	var best: Dictionary = loser.get_settlement_view_model().best_record
	_expect(best.boss_id == "event:" + FIXTURE_ID and best.boss_name == "fixture", "defeat_pending settlement keeps event display identity instead of reused podo boss")
	# 281f71d3b: settlement ends the run at entry and cannot be resumed.
	_expect(loser.export_persistable_snapshot().is_empty(), "ember settlement must not publish a resume snapshot")
	var settled := Flow.new()
	_expect(not settled.restore_snapshot(loser.export_snapshot()), "ember settlement snapshot must be rejected on restore")
	_expect(loser.get_run_state_snapshot().ember_current == 0, "ember settlement retains zero life")
	loser.call("_confirm_run_settlement")
	loser.call("_confirm_run_settlement")
	_expect(not loser.is_active() and screen.calls == 0 and _continues == continues_before and _ember_exits == 1, "ember settlement confirms run exit exactly once without continue")
	print("EMBER_EVENT_LIFECYCLE on settlement=1 prompt=0 gems_preserved=3 exit_once=1")
	print("EMBER_SETTLEMENT full_owner=1 resume=rejected export=empty exit_once=1 continue=0")
	for participant: Object in [flow, modal, resumed, loser, settled]:
		participant.call("_reset_runtime_state")
	registry.entries.clear()
	if FileAccess.file_exists(record_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(record_path))


func _ember_exited() -> void:
	_ember_exits += 1


func _catalog(encounter_id: String = FIXTURE_ID) -> Object:
	return Catalog.new({"taiji_elder": _descriptor(encounter_id)})

func _resolve(id: String) -> Dictionary:
	return {"encounter_id": id, "stage": 1, "variant": "podo", "display_name": "fixture"} if id == FIXTURE_ID else {}

func _bad_variant(id: String) -> Dictionary:
	return {"encounter_id": id, "stage": 1, "variant": "unregistered_variant"}

func _capture(encounter: Dictionary) -> void:
	_encounters.append(encounter.duplicate(true))

func _new_flow() -> Object:
	var flow := Flow.new()
	EventFixture.install_pool(flow)
	flow.set("_scripted_event_catalog", _catalog())
	flow.set("_scripted_event_node", EventNode.new(flow.get("_scripted_event_catalog")))
	flow.set_event_combat_encounter_resolver(Callable(self, "_resolve"))
	_expect(flow.begin_vertical_slice(null, Callable(self, "_capture"), {"run_id": "event-combat-fixture", "map_seed": _seed, "run_state": {"gold": 30}}), "production initial combat completion must start the route")
	_snapshot_keys = flow.export_snapshot().size()
	_expect(Arrival.advance_to_node_modal(flow, "question", null, "scripted_event"), "selector must reach the existing scripted event node")
	_drain(flow)
	return flow

func _drain(flow: Object) -> void:
	var modal: Object = flow.get("_node_modal_state")
	for step in range(100):
		if not modal.is_scripted_event_dialogue_phase(): break
		modal.advance_scripted_event_dialogue()

func _verify_node_legs() -> void:
	_expect(bool(Catalog.validate_descriptor(_descriptor()).get("accepted", false)), "declarative combat schema must validate")
	var malformed := _descriptor()
	malformed["final_options"][0]["effect"]["combat"]["callback"] = "arbitrary_code"
	_expect(not bool(Catalog.validate_descriptor(malformed).get("accepted", true)), "arbitrary combat callback must reject")
	var node := EventNode.new(_catalog())
	node.set_encounter_resolver(Callable(self, "_resolve"))
	node.begin_visit("taiji_elder", "origin", 7)
	var run := RunState.new()
	run.begin("node-fixture", {"gold": 30})
	var ids: Dictionary = {}
	var result: Dictionary = node.execute_action(ACTION, "choice", "origin", run, ids)
	var state: Dictionary = node.get_combat_state("origin")
	_expect(bool(result.get("applied", false)) and not bool(node.get_modal_snapshot("origin").get("completed", true)), "leg 1: combat choice must remain incomplete")
	_expect(state.get("status") == "entry_pending" and state.get("encounter_id") == FIXTURE_ID and state.get("source_node_id") == "origin" and state.get("resume_phase_id") == Catalog.COMPLETE_PHASE_ID and state.get("result") == "unprocessed", "leg 5: pending state must preserve all C3 values")
	_expect(int(run.export_economy().gold) == 28, "entry pays cost once and defers the victory reward")
	_expect(node.execute_action(ACTION, "choice", "origin", run, ids).get("reason") == "already_committed", "entry replay must use apply_once rejection")
	_expect(node.execute_action(ACTION, "changed-id", "origin", run, ids).get("reason") == "already_committed", "pending entry cannot bypass replay guard with a new id")
	var restored := EventNode.new(_catalog())
	_expect(restored.restore_state(node.export_state(), node.get_history()) and restored.export_state() == node.export_state(), "leg 11: pending export restore reexport must be equal")
	var unknown := EventNode.new(_catalog("missing"))
	unknown.set_encounter_resolver(Callable(self, "_resolve"))
	unknown.begin_visit("taiji_elder", "unknown", 7)
	_expect(not bool(unknown.build_actions("unknown")[0].enabled) and not bool(unknown.execute_action(ACTION, "unknown", "unknown", run, ids).get("accepted", true)), "leg 4: unknown id must disable and reject the option")
	node.set_encounter_resolver(Callable(self, "_bad_variant"))
	_expect(node.request_combat("origin").is_empty(), "invalid runtime variant must reject without catalog default fallback")
	var plain := _descriptor()
	plain["final_options"][0]["effect"].erase("combat")
	var ordinary := EventNode.new(Catalog.new({"taiji_elder": plain}))
	ordinary.begin_visit("taiji_elder", "plain", 7)
	ordinary.execute_action(ACTION, "plain", "plain", run, ids)
	_expect(bool(ordinary.get_modal_snapshot("plain").get("completed", false)), "leg 2 reverse: noncombat option must immediately complete")

func _progress(flow: Object) -> Dictionary:
	var snapshot: Dictionary = flow.export_snapshot()
	return {"current": snapshot.current_node_id, "completed": snapshot.completed_nodes, "progress": snapshot.run_progress, "graph": snapshot.map_graph, "routes": snapshot.route_history, "targets": snapshot.route_target_ids}

func _verify_production_victory_and_restore() -> void:
	var flow: Object = _new_flow()
	var before := _progress(flow)
	var origin := str(flow.get_current_node_id())
	flow.execute_node_action(ACTION, "flow-choice")
	var pending: Dictionary = flow.export_persistable_snapshot()
	var restored := Flow.new()
	EventFixture.install_pool(restored)
	restored.set("_scripted_event_catalog", _catalog())
	restored.set("_scripted_event_node", EventNode.new(restored.get("_scripted_event_catalog")))
	restored.set_event_combat_encounter_resolver(Callable(self, "_resolve"))
	_expect(restored.restore_snapshot(pending, Callable(self, "_capture")), "pending flow snapshot must restore")
	_expect(restored.export_snapshot().get("scripted_event_state") == pending.scripted_event_state, "pending flow state must survive restore unchanged")
	_expect(restored.export_snapshot().get("scripted_event_presentation_state") == pending.scripted_event_presentation_state, "pending receipt presentation must roundtrip")
	_drain(flow)
	var requests_before := _encounters.size()
	flow.update_selective(0.01)
	_expect(_encounters.size() == requests_before + 1 and not flow.is_active(), "leg 6: production result acknowledgment must dispatch combat once")
	flow.update_selective(0.01)
	_expect(_encounters.size() == requests_before + 1, "repeat update must not request combat twice")
	var registry := Registry.new()
	registry.entries["tower_ascent_flow_owner"] = flow
	var driver := Driver.new()
	var rebuilt: Dictionary = driver.call("_rebuild_arrived_tower_encounter", registry, _encounters.back())
	_expect(rebuilt.get("encounter_id") == FIXTURE_ID and rebuilt.get("variant") == "podo", "production match driver must rebuild the event id without boss slot fallback")
	var transition := TransitionSink.new()
	registry.entries["battle_scene_match_event_driver"] = transition
	driver.call("_finish_tower_boss_route", _encounters.back(), registry, Owner.new(), Callable())
	_expect(transition.encounters.size() == 1 and transition.encounters[0].get("encounter_id") == FIXTURE_ID and transition.encounters[0].get("stage") == 1 and transition.encounters[0].get("variant") == "podo", "production route callback must invoke the existing battle transition with exact runtime reference")
	var mid: Dictionary = flow.export_persistable_snapshot()
	_expect(not mid.is_empty(), "midcombat progress must be persistable")
	_expect(restored.restore_snapshot(mid, Callable(self, "_capture")), "midcombat snapshot must restore through same encounter callback")
	_expect(restored.get_event_combat_state().encounter_id == FIXTURE_ID and restored.get_event_combat_state().source_node_id == origin, "leg 12: midcombat restore preserves encounter and source")
	_expect(_encounters.back().get("encounter_id") == FIXTURE_ID, "restored combat request must keep exact id")
	_expect(flow.prepare_vertical_slice_combat(null, {"node_reward_bundle": {"gold": 5}}), "event victory must prepare through existing production entry")
	var margin: Dictionary = flow.apply_victory_margin_reward(7, 3)
	_expect(bool(margin.get("applied", false)), "existing battle margin reward must apply once")
	_expect(flow.apply_victory_margin_reward(7, 3).get("reason") == "already_committed", "margin replay must reject")
	_expect(flow.begin_vertical_slice(null, Callable(self, "_capture")), "event victory must return through existing begin entry")
	_expect(flow.get_phase_name() == "NODE_MODAL" and flow.get_current_node_id() == origin, "victory must return to source modal")
	var progress_unchanged := _progress(flow) == before
	_expect(progress_unchanged, "leg 8: event victory must not change floor, row, graph, completed nodes or routes")
	var run: Object = flow.get("_run_state")
	_expect(int(run.export_economy().gold) == 44, "leg 9: cost 2 plus event 11 plus battle 5 must settle exactly once")
	var node: Object = flow.get("_scripted_event_node")
	_expect(node.complete_combat_victory(origin, run, flow.get("_resolution_ids")).get("reason") == "already_committed", "second reward commit must reject as already_committed")
	_expect(node.complete_combat_victory(origin, run, {}).get("reason") == "already_committed" and int(run.export_economy().gold) == 44, "persisted outcome receipt must reject even before the transaction projection is restored")
	var completed: Dictionary = flow.export_snapshot()
	_expect(restored.restore_snapshot(completed, Callable(self, "_capture")), "completed outcome must restore")
	var restored_node: Object = restored.get("_scripted_event_node")
	_expect(restored_node.complete_combat_victory(origin, restored.get("_run_state"), restored.get("_resolution_ids")).get("reason") == "already_committed", "reward replay after restore must reject")
	restored.call("_open_node_modal")
	_expect(int(restored.get_run_state_snapshot().gold) == 44, "modal reopen must not replay rewards")
	_expect(completed.size() == _snapshot_keys and pending.size() == _snapshot_keys and mid.size() == _snapshot_keys, "leg 13: no top-level snapshot keys added")
	print("tower_event_combat_progress: floor_row_unchanged=%d completed_nodes_unchanged=%d route_history_unchanged=%d reward_gold=%d reward_commits=1 duplicate=already_committed" % [int(progress_unchanged), int(progress_unchanged), int(progress_unchanged), int(run.export_economy().gold)])
	print("tower_event_combat_save: reentry_fields=%d snapshot_keys=%d pending_roundtrip=1 midcombat_identity=1 result_roundtrip=1" % [Flow.REENTRY_PROGRESS_FIELDS.size(), _snapshot_keys])
	registry.entries.clear()
	flow.call("_reset_runtime_state")
	restored.call("_reset_runtime_state")

func _continued() -> void:
	_continues += 1

func _verify_defeat_and_retry() -> void:
	var flow: Object = _new_flow()
	flow.execute_node_action(ACTION, "defeat-choice")
	_drain(flow)
	flow.update_selective(0.01)
	var owner := Owner.new()
	var registry := Registry.new()
	var screen := ContinueScreen.new()
	registry.entries = {"scoreboard_state": Scoreboard.new(), "runtime_perk_state": RuntimeState.new(), "defeat_chance_gems_continue_screen": screen}
	var progress := _progress(flow)
	_expect(flow.resolve_defeat(registry, owner, Callable(self, "_continued"), Callable()), "leg 10: event defeat must use existing chance-gem resolver")
	_expect(flow.get_event_combat_state().result == "defeat" and screen.calls == 1, "defeat must preserve outcome and open the existing retry prompt")
	flow.resolve_defeat(registry, owner, Callable(self, "_continued"), Callable())
	_expect(screen.calls == 1 and flow.get_run_defeat_count() == 1, "same defeat must not reopen or count twice")
	screen.confirm()
	_expect(owner.chance_gems_count == 2 and flow.get_phase_name() == "NODE_MODAL", "confirmed retry spends one run gem and resumes at source event")
	var node: Object = flow.get("_scripted_event_node")
	var defeat_lines: Array = node.get_combat_result_lines(flow.get_current_node_id())
	_drain(flow)
	flow.update_selective(0.01)
	_expect(_continues == 1 and flow.get_event_combat_state().status == "in_combat", "result acknowledgment must invoke existing continue callback once")
	_expect(_progress(flow) == progress, "retry must preserve floor and row")
	flow.prepare_vertical_slice_combat(null)
	flow.begin_vertical_slice(null, Callable(self, "_capture"))
	_expect(node.get_combat_result_lines(flow.get_current_node_id()) != defeat_lines, "leg 7: victory and defeat resume distinct authored dialogue")
	flow.call("_reset_runtime_state")
	registry.entries.clear()

func _verify_extension_contract() -> void:
	for uid_path in ["res://scripts/tower_ascent/tower_ascent_event_combat_lifecycle.gd.uid", "res://tests/tower_event_combat_lifecycle_smoke.gd.uid"]:
		var uid_text := FileAccess.get_file_as_string(uid_path).strip_edges()
		_expect(ResourceUID.text_to_id(uid_text) > 0 and ResourceUID.id_to_text(ResourceUID.text_to_id(uid_text)) == uid_text, "new script UID must be canonical")
	# SE-C 31 → 32: 개선점화(TK-1, 5974c695d) 가 triumph_kindle_history 재진입 필드를 추가했다(스냅샷 키 57→58).
	_expect(_snapshot_keys == 58, "SE-C snapshot retains optional run_stats and guest receipt (%d)" % _snapshot_keys)
	_expect(Flow.REENTRY_PROGRESS_FIELDS.size() == 32, "SE-C reentry field count must remain 32 (31 + triumph_kindle_history)")
	var descriptor := _descriptor()
	descriptor["id"] = "temporary_combat_descriptor"
	descriptor["background_kind"] = "temporary_combat_background"
	var renderer := Renderer.new(false)
	renderer.set("_scripted_event_catalog", Catalog.new({str(descriptor.id): descriptor}))
	_expect(bool(renderer.build_node_modal_backdrop_model(str(descriptor.background_kind), Rect2(0, 0, 760, 750)).get("scripted_event", false)), "injected descriptor must use existing renderer")
	var state := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_flow_state.gd")
	var render := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")
	var map := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd")
	_expect(state.count("\t\t\"scripted_event\",") == 1 and render.count("model.get(\n\t\t\"scripted_event_presentation\"") == 1 and map.count("\t\"scripted_event_state\",") == 1, "leg 14: descriptor must not grow allowlist, dispatch or save fields")
	for path in ["tower_scripted_event_catalog", "tower_ascent_scripted_event_node", "tower_ascent_event_combat_lifecycle", "tower_ascent_question_node_pool"]:
		var source := FileAccess.get_file_as_string("res://scripts/tower_ascent/%s.gd" % path)
		_expect(FIXTURE_ID not in source and "temporary_combat_descriptor" not in source, "temporary fixture must not remain in production sources")

func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)


func _restore_flow(snapshot: Dictionary, owner: Object = null, registry: Object = null) -> Object:
	var flow := Flow.new()
	EventFixture.install_pool(flow)
	flow.set("_scripted_event_catalog", _catalog())
	flow.set("_scripted_event_node", EventNode.new(flow.get("_scripted_event_catalog")))
	flow.set_event_combat_encounter_resolver(Callable(self, "_resolve"))
	_expect(flow.restore_snapshot(snapshot, Callable(self, "_capture"), owner, registry), "recorded outcome snapshot must restore")
	return flow


func _verify_recorded_result_restore() -> void:
	var flow: Object = _new_flow()
	flow.execute_node_action(ACTION, "saved-outcome")
	_drain(flow)
	flow.update_selective(0.01)
	var combat_snapshot: Dictionary = flow.export_persistable_snapshot()
	flow.prepare_vertical_slice_combat(null, {"node_reward_bundle": {"gold": 5}})
	var victory: Object = _restore_flow(flow.export_persistable_snapshot())
	_expect(victory.get_phase_name() == "NODE_MODAL" and int(victory.get_run_state_snapshot().gold) == 44, "victory-pending restore must settle once and resume result modal")
	var repeated: Object = _restore_flow(victory.export_persistable_snapshot())
	_expect(int(repeated.get_run_state_snapshot().gold) == 44, "settled result restore cannot pay again")
	var loser: Object = _restore_flow(combat_snapshot)
	var owner := Owner.new()
	var screen := ContinueScreen.new()
	var registry := Registry.new()
	registry.entries = {"scoreboard_state": Scoreboard.new(), "runtime_perk_state": RuntimeState.new(), "defeat_chance_gems_continue_screen": screen}
	loser.resolve_defeat(registry, owner, Callable(self, "_continued"), Callable())
	var loss: Dictionary = loser.export_persistable_snapshot()
	# A restored recorded loss does not require a live scoreboard.
	registry.entries.erase("scoreboard_state")
	var saved_screen := ContinueScreen.new()
	registry.entries["defeat_chance_gems_continue_screen"] = saved_screen
	var resumed: Object = _restore_flow(loss, owner, registry)
	_expect(saved_screen.calls == 1 and resumed.get_run_defeat_count() == 1, "recorded loss restores the gem prompt without counting another loss")
	saved_screen.confirm()
	_expect(owner.chance_gems_count == 2 and resumed.get_event_combat_state().status == "retry_ready", "restored loss consumes exactly one gem")
	var paid_retry: Object = _restore_flow(resumed.export_persistable_snapshot())
	_drain(paid_retry)
	paid_retry.update_selective(0.01)
	_expect(paid_retry.get_event_combat_state().status == "in_combat" and int(paid_retry.get_run_state_snapshot().chance_gems) == 2, "restored paid retry restarts without a second gem charge")
	var exhausted := loss.duplicate(true)
	exhausted["run_state"]["chance_gems"] = 0
	var terminal: Object = _restore_flow(exhausted, owner, registry)
	_expect(terminal.get_phase_name() == "RUN_SETTLEMENT", "restored loss at zero gems uses existing terminal settlement")
	screen.resume = Callable()
	screen.consume = Callable()
	for candidate: Object in [flow, victory, repeated, loser, resumed, paid_retry, terminal]:
		candidate.call("_reset_runtime_state")
	registry.entries.clear()

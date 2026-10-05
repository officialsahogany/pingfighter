extends SceneTree

const Picker := preload("res://scripts/core/stage_debug_picker.gd")
const NpcModel := preload("res://scripts/core/stage_debug_npc_model.gd")
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Pool := preload("res://scripts/tower_ascent/tower_ascent_question_node_pool.gd")
const Map := preload("res://scripts/tower_ascent/tower_ascent_map_generator.gd")
const ResetSmoke := preload("res://tests/stage_debug_picker_runtime_reset_smoke.gd")
const Driver := preload("res://scripts/core/battle_scene_match_flow_driver.gd")
const EventFixture := preload("res://tests/support/tower_monkey_combat_test_fixture.gd")

class Registry:
	extends RefCounted
	var flow: Object
	func get_instance(key: String) -> Object:
		return flow if key == "tower_ascent_flow_owner" else null

class CombatRegistry:
	extends RefCounted
	var entries: Dictionary = {}
	func get_instance(key: String) -> Object: return entries.get(key, null)
	func get_cached_instance(key: String) -> Object: return entries.get(key, null)

class TransitionSink:
	extends RefCounted
	var encounters: Array[Dictionary] = []
	func begin_tower_boss_transition(_owner: Object, _registry: Object, encounter: Dictionary) -> bool:
		encounters.append(encounter.duplicate(true))
		return true

class WonScoreboard:
	extends RefCounted
	func get_player_points() -> int: return 3
	func get_boss_points() -> int: return 0
	func is_match_won() -> bool: return true

class LostScoreboard:
	extends RefCounted
	func get_player_points() -> int: return 2
	func get_boss_points() -> int: return 7
	func get_win_goal() -> int: return 7
	func get_last_scoring_side() -> String: return "boss"

class LootProbe:
	extends RefCounted
	var calls := 0
	func is_active() -> bool: return false
	func start(_owner: Object, _registry: Object, _player: int, _boss: int, _finish: Callable) -> bool:
		calls += 1
		return true

var _failures: Array[String] = []
var _event_fights := 0
var _continues := 0
var _exits := 0


func _initialize() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	var picker := Picker.new()
	var size := Vector2(2020, 1246)
	picker.toggle()
	picker.handle_input(_key(KEY_TAB), null, null, size)
	_expect(picker.selected_tab == 1, "Tab opens NPC tab")
	picker.close()
	picker.toggle()
	_expect(picker.selected_tab == 1, "last tab retained in session")
	picker.handle_input(_key(KEY_LEFT), null, null, size)
	_expect(picker.selected_tab == 0, "left returns to combat tab")
	picker.handle_input(_key(KEY_RIGHT), null, null, size)
	_expect(picker.selected_tab == 1, "right returns to NPC tab")
	var model := NpcModel.new()
	var events := Pool.EVENT_REGISTRY.duplicate(true)
	events["fb23_fixture"] = {"modal_kind": "rest"}
	var expanded := model.build_rows(true, events)
	_expect(expanded.size() == picker.npc_rows.size() + 1, "event pool addition automatically reaches NPC picker")
	var found_fixture := false
	var actual_events: Array[String] = []
	var actual_kinds: Array[String] = []
	for row in expanded:
		found_fixture = found_fixture or str(row.get("event_id", "")) == "fb23_fixture"
	_expect(found_fixture, "added event identity preserved")
	for row in picker.npc_rows:
		if row.has("event_id"):
			actual_events.append(str(row["event_id"]))
		elif str(row["kind"]) != "other":
			actual_kinds.append(str(row["kind"]))
	_expect(actual_events.size() == Pool.EVENT_REGISTRY.size(), "all canonical question events")
	for kind in Map.GENERATED_NONCOMBAT_NODE_KINDS:
		_expect(actual_kinds.has(kind), "graph NPC kind present: " + kind)
	picker.selected_npc_index = 2
	picker.handle_input(_key(KEY_SPACE), null, null, size)
	_expect(not picker.question_expanded, "question group collapses")
	picker.handle_input(_key(KEY_SPACE), null, null, size)
	_expect(picker.question_expanded, "question group expands")
	var entry_count := 0
	for row in picker.npc_rows.duplicate(true):
		if bool(row.get("group", false)):
			continue
		var flow := Flow.new()
		var registry := Registry.new()
		registry.flow = flow
		_expect(flow.prepare_vertical_slice_combat(null, {"map_seed": 2302}), "prepare canonical graph")
		var before := flow.export_snapshot()
		var stored_before := flow.export_persistable_snapshot()
		var economy := flow.get_run_state_snapshot()
		var pool_before: Dictionary = flow._question_node_pool.export_state()
		picker.open = true
		picker.selected_npc_index = picker.npc_rows.find(row)
		picker.handle_input(_key(KEY_ENTER), null, registry, size)
		for _frame in range(8):
			flow.update_selective(0.25)
		_expect(not picker.is_open(), "NPC selection closes F5")
		_expect(flow.is_active() and flow.get_phase() == Flow.PHASE_NODE_MODAL, "production modal entry: " + str(row["kind"]))
		_expect(flow.get_node_modal_kind() == row["kind"], "correct NPC modal kind")
		_expect(str(flow._node_modal_state._node_id) == flow.get_current_node_id(), "node modal state opened for synthetic node")
		var after := flow.export_snapshot()
		_expect(after["gameplay_rng_state"] == before["gameplay_rng_state"], "NPC entry keeps gameplay RNG")
		_expect(after["route_history"] == before["route_history"], "NPC entry keeps route history")
		_expect(flow._question_node_pool.export_state() == pool_before, "forced event does not consume question pool")
		_expect(flow.get_run_state_snapshot() == economy, "NPC entry keeps reward economy")
		_expect(flow.export_persistable_snapshot() == stored_before, "NPC entry keeps canonical save snapshot")
		flow._confirm_node_modal_action({"id": "end_work", "enabled": true})
		_expect(flow.get_phase() == Flow.PHASE_ROUTE_AIM, "end_work returns through ordinary map route")
		var returned := flow.export_snapshot()
		_expect(returned["gameplay_rng_state"] == before["gameplay_rng_state"], "NPC exit keeps gameplay RNG")
		_expect(returned["route_history"] == before["route_history"], "NPC exit keeps route history")
		_expect(flow.get_current_node_id() == before["current_node_id"], "synthetic node removed on exit")
		flow._finish_vertical_slice()
		registry.flow = null
		entry_count += 1
	var new_flow := Flow.new()
	_expect(new_flow.debug_open_npc_node("shop", "", null, null), "entry without a run creates graph")
	_expect(not new_flow.get_graph_nodes().is_empty(), "new-run graph materialized")
	new_flow._confirm_node_modal_action({"id": "end_work", "enabled": true})
	var before_forced_exit := new_flow.export_snapshot()
	_expect(new_flow.debug_open_npc_node("shop", "", null, null), "reenter NPC before forced exit")
	new_flow._finish_vertical_slice()
	var after_forced_exit := new_flow.export_snapshot()
	_expect(after_forced_exit["current_node_id"] == before_forced_exit["current_node_id"], "forced exit restores real node")
	_expect(after_forced_exit["gameplay_rng_state"] == before_forced_exit["gameplay_rng_state"], "forced exit keeps gameplay RNG")
	var switch_flow := Flow.new()
	var legacy_owner := ResetSmoke.FakeOwner.new()
	legacy_owner.stage1_boss_variant = "podo"
	_expect(switch_flow.debug_open_npc_node("shop", "", legacy_owner, null), "fresh NPC preview accepts unrelated legacy boss identity")
	_expect(legacy_owner.stage1_boss_variant == "podo", "NPC preview preserves live boss identity")
	switch_flow.debug_close_npc_node()
	var switch_registry := Registry.new()
	switch_registry.flow = switch_flow
	_expect(switch_flow.debug_open_npc_node("shop", "", null, null), "open NPC before combat tab selection")
	var switch_owner := ResetSmoke.FakeOwner.new()
	switch_owner.selection_state = ResetSmoke.FakeSelectionState.new()
	picker.selected_tab = 0
	picker.selected_index = 0
	picker.open = true
	picker.handle_input(_key(KEY_ENTER), switch_owner, switch_registry, size)
	_expect(not switch_flow.is_active() and switch_flow._debug_npc_node.is_empty(), "combat tab entry closes synthetic NPC modal")
	_expect(not switch_flow.get_current_node_id().begins_with("debug:"), "combat tab entry restores real node")
	switch_registry.flow = null
	_verify_event_fight("sanjeok", "fight", "stage_switch")
	_verify_event_fight("sanjeok", "fight", "victory")
	_verify_event_fight("monkey_forest", "pet", "victory")
	_verify_event_fight("monkey_forest", "pet", "reopen_npc")
	_verify_event_fight("monkey_forest", "pet", "defeat")
	Flags.debug_clear_vertical_slice_override()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("FB23-B2: tabs=3 remembered=1 pool_addition=1 entered=%d end_work=%d rng_unchanged=1 route_unchanged=1 pool_unconsumed=1" % [entry_count, entry_count])
		print("F5_EVENT_FIGHT: fights=%d transition=driver held_through_combat=1 victory_skips_loot_journal=1 victory_returns_modal=1 defeat_no_settlement=1 exit_restores_run=1" % _event_fights)
		print("stage_debug_picker_npc_tab_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


# User 2026-10-06: an F5 bandit/monkey fight was skipped. The fight leaves the
# modal through the production finish callback; the real match driver must
# still find the encounter on the synthetic node, and the run returns intact.
func _verify_event_fight(event_id: String, action_suffix: String, ending: String) -> void:
	var label := "%s/%s: " % [event_id, ending]
	var flow := Flow.new()
	var sink := TransitionSink.new()
	var registry := CombatRegistry.new()
	registry.entries = {
		"tower_ascent_flow_owner": flow,
		"battle_scene_match_flow_driver": Driver.new(),
		"battle_scene_match_event_driver": sink,
	}
	_expect(flow.debug_open_npc_node("scripted_event", event_id, null, registry), label + "F5 opens the event")
	for _frame in range(8):
		flow.update_selective(0.25)
	_expect(flow.get_phase() == Flow.PHASE_NODE_MODAL, label + "event modal arrives")
	var preview_id: String = flow.get_current_node_id()
	var real_node := str(flow.get("_debug_npc_return_progress").get("current_node_id", ""))
	var real_economy: Dictionary = flow.get("_debug_npc_saved_run").export_economy()
	var stored := flow.export_persistable_snapshot()
	EventFixture.drain(flow)
	var choice: Dictionary = flow.execute_node_action(
		"scripted_event:%s:%s" % [event_id, action_suffix], "f5-%s-%s" % [event_id, ending]
	)
	_expect(bool(choice.get("accepted", false)), label + "fight choice accepted")
	EventFixture.drain(flow)
	flow.update_selective(0.01)
	_expect(
		sink.encounters.size() == 1 and str(sink.encounters[0].get("encounter_id", "")) == event_id,
		label + "fight reaches the battle transition (got %d)" % sink.encounters.size()
	)
	_expect(not flow.is_active() and flow.get_current_node_id() == preview_id, label + "preview node holds through the battle")
	_expect(str(flow.get_event_combat_encounter().get("encounter_id", "")) == event_id, label + "combat state survives on the preview node")
	_expect(flow.export_persistable_snapshot() == stored, label + "fight keeps the canonical save snapshot")
	match ending:
		"stage_switch":
			_expect(flow.debug_close_npc_node(), label + "F5 combat tab ends the held fight")
			_expect(not flow.is_active() and flow.get("_debug_npc_node").is_empty(), label + "held preview released")
		"victory":
			# User 2026-10-06: the preview victory froze on an empty card board. The
			# reward journal cannot be saved from the synthetic node.
			var driver: Object = registry.entries["battle_scene_match_flow_driver"]
			var loot := LootProbe.new()
			registry.entries["victory_loot_phase_state"] = loot
			registry.entries["scoreboard_state"] = WonScoreboard.new()
			_expect(flow.is_debug_npc_preview_fight(), label + "battle is a preview fight")
			_expect(
				not bool(driver.call("_try_start_victory_loot_phase", registry, null, Callable())) and loot.calls == 0,
				label + "preview victory skips the reward journal phase"
			)
			_expect(flow.prepare_vertical_slice_combat(null, {"node_reward_bundle": {"gold": 5}}), label + "victory prepares on the preview node")
			_expect(flow.begin_vertical_slice(null, Callable(self, "_ignore_route")), label + "victory returns to the event")
			_expect(flow.get_phase() == Flow.PHASE_NODE_MODAL and flow.get_current_node_id() == preview_id, label + "victory result reopens the event modal")
			_expect(str(flow.get_event_combat_state().get("status", "")) == "resolved", label + "victory resolves the fight")
			EventFixture.drain(flow)
			flow.update_selective(0.01)
			_expect(flow.get_phase() == Flow.PHASE_ROUTE_AIM, label + "leaving the result returns to the map route")
			_expect(
				not flow.is_debug_npc_preview_fight()
				and bool(driver.call("_try_start_victory_loot_phase", registry, null, Callable()))
				and loot.calls == 1,
				label + "a real run victory still opens the loot phase"
			)
		"defeat":
			var previous_ember := OS.get_environment("TOWER_ASCENT_EMBER_RULES")
			OS.set_environment("TOWER_ASCENT_EMBER_RULES", "1")
			registry.entries["scoreboard_state"] = LostScoreboard.new()
			var defeats_before: int = flow.get_run_defeat_count()
			var continues_before := _continues
			_expect(
				flow.resolve_defeat(registry, null, Callable(self, "_continued"), Callable(self, "_exited")),
				label + "preview defeat handled"
			)
			_expect(flow.get_phase() == Flow.PHASE_NODE_MODAL and flow.get_current_node_id() == preview_id, label + "defeat reopens the event modal")
			_expect(flow.get_run_defeat_count() == defeats_before and _exits == 0, label + "defeat records no run defeat or settlement")
			_expect(flow.get_phase_name() != "RUN_SETTLEMENT", label + "defeat does not settle the real run")
			EventFixture.drain(flow)
			flow.update_selective(0.01)
			_expect(
				_continues == continues_before + 1 and not flow.is_active()
				and str(flow.get_event_combat_state().get("status", "")) == "in_combat",
				label + "defeat reply retries the same fight"
			)
			OS.set_environment("TOWER_ASCENT_EMBER_RULES", previous_ember)
			_expect(flow.debug_close_npc_node(), label + "F5 combat tab ends the retried fight")
		"reopen_npc":
			_expect(flow.debug_open_npc_node("shop", "", null, registry), label + "F5 NPC tab opens during the fight")
			for _frame in range(8):
				flow.update_selective(0.25)
			_expect(flow.get_node_modal_kind() == "shop", label + "second preview opens")
			_expect(str(flow.get("_debug_npc_return_progress").get("current_node_id", "")) == real_node, label + "second preview returns to the real node")
			_expect(flow.export_persistable_snapshot() == stored, label + "second preview keeps the canonical save")
			flow._confirm_node_modal_action({"id": "end_work", "enabled": true})
			_expect(flow.get_phase() == Flow.PHASE_ROUTE_AIM, label + "second preview exits through the map route")
	_expect(flow.get("_debug_npc_node").is_empty() and flow.get_current_node_id() == real_node, label + "real node restored")
	_expect(flow.get("_run_state").export_economy() == real_economy, label + "preview rewards stay out of the run")
	_expect(flow.export_persistable_snapshot() == stored, label + "exit keeps the canonical save snapshot")
	flow._finish_vertical_slice()
	flow.call("_reset_runtime_state")
	registry.entries.clear()
	_event_fights += 1


func _ignore_route(_encounter: Dictionary = {}) -> void:
	pass


func _continued() -> void:
	_continues += 1


func _exited() -> void:
	_exits += 1


func _key(code: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

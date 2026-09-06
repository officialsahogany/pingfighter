extends SceneTree

const Picker := preload("res://scripts/core/stage_debug_picker.gd")
const NpcModel := preload("res://scripts/core/stage_debug_npc_model.gd")
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Pool := preload("res://scripts/tower_ascent/tower_ascent_question_node_pool.gd")
const Map := preload("res://scripts/tower_ascent/tower_ascent_map_generator.gd")
const ResetSmoke := preload("res://tests/stage_debug_picker_runtime_reset_smoke.gd")

class Registry:
	extends RefCounted
	var flow: Object
	func get_instance(key: String) -> Object:
		return flow if key == "tower_ascent_flow_owner" else null

var _failures: Array[String] = []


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
	Flags.debug_clear_vertical_slice_override()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("FB23-B2: tabs=3 remembered=1 pool_addition=1 entered=%d end_work=%d rng_unchanged=1 route_unchanged=1 pool_unconsumed=1" % [entry_count, entry_count])
		print("stage_debug_picker_npc_tab_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _key(code: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

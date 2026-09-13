extends RefCounted

const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Arrival := preload("res://tests/tower_ascent_node_arrival_test_fixture.gd")
const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const Flash := preload("res://scripts/tower_ascent/tower_ascent_route_arrival_flash_state.gd")
const EventFixture := preload("res://tests/support/tower_scripted_event_test_fixture.gd")
const Catalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")
const EventNode := preload("res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd")

var failures: Array[String] = []
var snapshots: Dictionary = {}
var _root := ""
var _serial := 0


func build(root: String) -> Dictionary:
	_root = root
	var modal := _fresh(Arrival.find_initial_route_seed("guardian_spring"))
	_expect(Arrival.advance_to_node_modal(modal, "guardian_spring"), "real NODE_MODAL arrival")
	_export(modal, "NODE_MODAL")
	modal.call("_reset_runtime_state")
	var route := _fresh(771122)
	route.debug_launch_at_target(0)
	route.update_selective(Arrival.REFERENCE_FLIGHT_SECONDS * Arrival.REFERENCE_SERVE_SPEED_PER_SECOND / Tuning.TEMP_ROUTE_AIM_SERVE_SPEED_PER_SECOND)
	route.update_selective(Flash.DURATION_SEC)
	_export(route, "MAP_TRANSITION")
	route.call("_reset_runtime_state")
	var combat := _fresh_event()
	_expect(Arrival.advance_to_node_modal(combat, "question", null, "scripted_event"), "real event arrival")
	_drain(combat)
	combat.execute_node_action("scripted_event:taiji_elder:accept", "s1:event-choice")
	_drain(combat)
	combat.update_selective(0.01)
	_export(combat, "COMBAT")
	combat.call("_reset_runtime_state")
	var ending := _fresh(771122, 9)
	_place_gate(ending, 9)
	_expect(bool(ending.begin_floor_nine_resolution("s1:ending").get("accepted", false)), "production ending")
	ending.call("_dismiss_fake_ending_teaser")
	# S11: legacy codec fixture only; production export must reject this phase.
	_expect(ending.export_persistable_snapshot().is_empty(), "settlement is not a save boundary")
	var legacy: Dictionary = ending.export_snapshot()
	legacy.stable_boundary = true
	snapshots["RUN_SETTLEMENT"] = legacy
	ending.call("_reset_runtime_state")
	return snapshots


func late_snapshot(ember_pairs_per_node: int = 4) -> Dictionary:
	# Traverse one connected route in each generated graph. Bypass battles, not
	# serialization: production route/resolution/Ember owners append all records.
	# The larger variant repeats legal loss/pickup history operations as a stress
	# workload; it is explicitly not a claim about a measured human playthrough.
	var flow := _fresh(771122)
	for phase_index in [0, 1]:
		_expect(bool(flow.call("_activate_graph_phase", phase_index)), "late graph activates")
		var graph: Dictionary = flow.get("_graph_phases")[phase_index]
		var node_id := str(graph.nodes[0].id)
		for _step in range(100):
			var targets: Array[String] = flow.call("_outgoing_target_ids", node_id)
			flow.set("_current_node_id", node_id)
			flow.set("_route_source_node_id", node_id)
			flow.set("_route_target_ids", targets)
			flow.call("_refresh_route_target_cache")
			if targets.is_empty(): break
			flow.call("_resolve_route_target", targets[0])
			_expect(bool(flow.call("_commit_node_resolution", targets[0], "combat_victory", {"reward_source": "victory_loot_phase", "reward_bundle": {"gold": 20}}, "s1:late:%s" % targets[0])), "late production resolution")
			var run_state: Object = flow.get("_run_state")
			for _loss in range(ember_pairs_per_node):
				run_state.apply_ember_delta(-1, "round_lost")
				run_state.apply_ember_delta(1, "route_pickup")
			node_id = targets[0]
	var terminal_node: Dictionary = flow.call("_get_node", flow.get_current_node_id())
	var terminal_floor := int(terminal_node.get("floor", 1))
	var result: Dictionary = flow.begin_run_settlement("defeat", terminal_floor, "s1:late:settlement")
	_expect(bool(result.get("accepted", false)), "late production settlement")
	# Preserve S1's large legacy payload/codec workload, not resume eligibility.
	_expect(flow.export_persistable_snapshot().is_empty(), "late settlement cannot autosave")
	var snapshot: Dictionary = flow.export_snapshot()
	snapshot.stable_boundary = true
	flow.call("_reset_runtime_state")
	return snapshot


func session(snapshot: Dictionary) -> Dictionary:
	return {"character_id": "ufo_player", "runtime_character_id": "smasher", "character_name": "스매셔",
		"league_mode": "champion", "stage_id": 1, "stage1_boss_variant": "dalji",
		"stage1_boss_variant_explicit": false, "stage_boss_variant": "",
		"tower_map_seed": int(snapshot.map_seed), "tower_map_seed_available": true}


func _fresh(map_seed: int, stage: int = 1) -> Object:
	var flow := Flow.new()
	_serial += 1
	flow.set_record_store_path_for_tests(_root.path_join("records_%d.cfg" % _serial))
	_expect(flow.begin_vertical_slice(null, Callable(), {"run_id": "s1-run", "map_seed": map_seed, "current_stage": stage}), "production begin")
	return flow


func _fresh_event() -> Object:
	var flow := Flow.new()
	EventFixture.install_pool(flow)
	var descriptor := EventFixture.descriptor()
	descriptor.phases = []
	var option: Dictionary = descriptor.final_options[0].duplicate(true)
	option.effect = {"combat": {"encounter_id": "s1-event", "victory_reply_key": descriptor.intro_line_keys[0], "defeat_reply_key": descriptor.intro_line_keys[1]}}
	descriptor.final_options = [option]
	var catalog := Catalog.new({"taiji_elder": descriptor})
	flow.set("_scripted_event_catalog", catalog)
	flow.set("_scripted_event_node", EventNode.new(catalog))
	flow.set_event_combat_encounter_resolver(Callable(self, "_resolve"))
	flow.set_record_store_path_for_tests(_root.path_join("event_records.cfg"))
	_expect(flow.begin_vertical_slice(null, Callable(self, "_encounter"), {"run_id": "s1-event", "map_seed": Arrival.find_initial_question_route_seed("taiji_elder"), "run_state": {"gold": 30}}), "production event begin")
	return flow


func _resolve(encounter_id: String) -> Dictionary:
	return {"encounter_id": encounter_id, "stage": 1, "variant": "podo", "display_name": "fixture"}


func _encounter(_encounter_data: Dictionary) -> void:
	pass


func _drain(flow: Object) -> void:
	var modal: Object = flow.get("_node_modal_state")
	for _step in range(100):
		if not modal.is_scripted_event_dialogue_phase(): break
		modal.advance_scripted_event_dialogue()


func _place_gate(flow: Object, floor_number: int) -> void:
	for node: Dictionary in flow.get_graph_nodes():
		if int(node.get("floor", 0)) == floor_number and node.get("gatekeeper", false):
			flow.set("_current_node_id", str(node.id))
			flow.set("_route_source_node_id", str(node.id))
			flow.set("_route_target_ids", flow.call("_outgoing_target_ids", str(node.id)))
			flow.call("_refresh_route_target_cache")
			return
	_expect(false, "gate exists")


func _export(flow: Object, phase: String) -> void:
	_expect(flow.get_phase_name() == phase, "production phase " + phase)
	var snapshot: Dictionary = flow.export_persistable_snapshot()
	_expect(not snapshot.is_empty(), "production export " + phase)
	snapshots[phase] = snapshot


func _expect(condition: bool, message: String) -> void:
	if not condition: failures.append(message)

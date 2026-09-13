extends RefCounted

const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Arrival := preload("res://tests/tower_ascent_node_arrival_test_fixture.gd")
const PAY := "scripted_event:sanjeok:pay"
const FIGHT := "scripted_event:sanjeok:fight"


static func begin(flow: Object, callback: Callable, gold: int = 1000) -> bool:
	var seed_value := Arrival.find_initial_question_route_seed("scripted_event", "sanjeok")
	return seed_value > 0 and flow.begin_vertical_slice(null, callback, {
		"run_id": "sanjeok-production-test", "map_seed": seed_value, "run_state": {"gold": gold},
	}) and Arrival.advance_to_node_modal(flow, "question", null, "scripted_event")


static func drain(flow: Object) -> void:
	var modal: Object = flow.get("_node_modal_state")
	for step in range(100):
		if not modal.is_scripted_event_dialogue_phase(): break
		modal.advance_scripted_event_dialogue()


static func progress(flow: Object) -> Dictionary:
	var snapshot: Dictionary = flow.export_snapshot()
	var result: Dictionary = {}
	for key in ["current_node_id", "active_phase_index", "route_history", "completed_node_ids", "graph"]:
		result[key] = snapshot.get(key)
	return result

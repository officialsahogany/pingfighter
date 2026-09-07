extends RefCounted

const EventFixture := preload("res://tests/support/tower_scripted_event_test_fixture.gd")

const Catalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")
const Arrival := preload("res://tests/tower_ascent_node_arrival_test_fixture.gd")
const ACTION := "scripted_event:taiji_elder:accept"


# A transient declaration assembled from existing authored text. Never added to
# the production registry. Retain the production node and its installed resolver.
static func install_declaration(flow: Object, encounter_id: String) -> void:
	EventFixture.install_pool(flow)
	var descriptor: Dictionary = EventFixture.descriptor()
	descriptor["phases"] = []
	var option: Dictionary = descriptor["final_options"][0].duplicate(true)
	option["cost"] = {}
	option["conditions"] = {}
	option["effect"] = {"combat": {
		"encounter_id": encounter_id,
		"victory_reply_key": descriptor["intro_line_keys"][0],
		"defeat_reply_key": descriptor["intro_line_keys"][1],
	}}
	descriptor["final_options"] = [option]
	var catalog := Catalog.new({"taiji_elder": descriptor})
	flow.set("_scripted_event_catalog", catalog)
	flow.get("_scripted_event_node").set("_catalog", catalog)


static func begin(flow: Object, callback: Callable, seed_value: int) -> bool:
	var arrived: bool = (
		flow.begin_vertical_slice(null, callback, {
			"run_id": "encounter-registry-test", "map_seed": seed_value, "run_state": {"gold": 30},
		})
		and Arrival.advance_to_node_modal(flow, "question", null, "scripted_event")
	)
	if arrived:
		drain(flow)
	return arrived


static func drain(flow: Object) -> void:
	var modal: Object = flow.get("_node_modal_state")
	for step in range(100):
		if not modal.is_scripted_event_dialogue_phase():
			break
		modal.advance_scripted_event_dialogue()

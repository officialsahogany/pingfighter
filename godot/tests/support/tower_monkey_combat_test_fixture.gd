extends RefCounted

# MF-B is intentionally independent of MF-A. Reuse approved Sanjeok text only
# inside this declaration; no authored monkey dialogue or pool entry is added.
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Catalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")
const EventNode := preload("res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd")
const Encounters := preload("res://scripts/tower_ascent/tower_event_encounter_catalog.gd")
const Arrival := preload("res://tests/tower_ascent_node_arrival_test_fixture.gd")
const ACTION := "scripted_event:monkey_forest:pet"


# Keep the real pool's persisted identities and restore validation intact.
# Only the transient result presented to the flow uses the MF-B stub id.
class RoutedQuestionPool:
	extends "res://scripts/tower_ascent/tower_ascent_question_node_pool.gd"
	func resolve_node(node_id: String) -> Dictionary:
		return _project(super.resolve_node(node_id))
	func get_resolved_node(node_id: String) -> Dictionary:
		return _project(super.get_resolved_node(node_id))
	func _project(resolution: Dictionary) -> Dictionary:
		if str(resolution.get("event_id", "")) == "sanjeok":
			resolution["event_id"] = "monkey_forest"
		return resolution


class Registry:
	extends RefCounted
	var entries: Dictionary = {}
	func get_instance(key: String) -> Object: return entries.get(key)
	func get_cached_instance(key: String) -> Object: return entries.get(key)


class TransitionSink:
	extends RefCounted
	var encounter: Dictionary = {}
	func begin_tower_boss_transition(_owner: Object, _registry: Object, value: Dictionary) -> bool:
		encounter = value.duplicate(true)
		return true


class Owner:
	extends RefCounted
	var current_stage := 2
	var stage1_boss_variant := "podo"


static func descriptor() -> Dictionary:
	var entry: Dictionary = Catalog.DESCRIPTORS.sanjeok.duplicate(true)
	entry["id"] = "monkey_forest"
	entry["background_kind"] = "monkey_forest_stub"
	var option: Dictionary = entry["final_options"][1].duplicate(true)
	option["action_suffix"] = "pet"
	option["effect"]["combat"]["encounter_id"] = "monkey_forest"
	entry["final_options"] = [option]
	return entry


static func catalog() -> Catalog:
	return Catalog.new({"monkey_forest": descriptor()})


static func node() -> EventNode:
	var result := EventNode.new(catalog())
	result.set_encounter_resolver(Encounters.resolve)
	return result


static func install(flow: Object) -> void:
	var stub := catalog()
	flow.set("_question_node_pool", RoutedQuestionPool.new())
	flow.set("_scripted_event_catalog", stub)
	flow.get("_scripted_event_node").set("_catalog", stub)


static func begin(flow: Object, callback: Callable) -> bool:
	install(flow)
	var seed_value := Arrival.find_initial_question_route_seed("scripted_event")
	var arrived: bool = seed_value > 0 and flow.begin_vertical_slice(null, callback, {
		"run_id": "monkey-combat-stub-test", "map_seed": seed_value,
		"run_state": {"gold": 30},
	}) and Arrival.advance_to_node_modal(flow, "question", null, "scripted_event")
	if arrived: drain(flow)
	return arrived


static func drain(flow: Object) -> void:
	var modal: Object = flow.get("_node_modal_state")
	for step in range(100):
		if not modal.is_scripted_event_dialogue_phase(): break
		modal.advance_scripted_event_dialogue()


static func context() -> Dictionary:
	return {
		"current_stage": 2, "stage_boss_variant": "cheongringwi",
		"stage1_boss_variant": "dalji", "event_combat_encounter_id": "monkey_forest",
		"selected_character_type": "smasher", "ball_active": true,
		"width": 760.0, "height": 750.0, "ball_size": 10.0,
		"view_size": Vector2(2020, 1246), "game_offset": Vector2(630, 248),
		"game_size": Vector2(760, 750),
		"player_pos": Vector2(280, 690), "player_paddle_size": Vector2(155, 50),
		"player_y": 690.0, "dash_snapshot": {"active": false, "direction": 0},
		"boss_pos": Vector2(330, 25), "boss_vel": 0.0,
		"boss_paddle_width": 100.0, "boss_hitbox_height": 40.0,
		"ball_pos": Vector2(380, 400), "ball_vel": Vector2(0, -10),
		"ball_impact_boost": 1.0, "max_ball_speed": 26.0,
		"impact_boost_max_ball_speed": 26.0, "min_ball_speed": 3.0,
		"max_bounce_angle": 60.0, "special_gauge": 0.0,
	}

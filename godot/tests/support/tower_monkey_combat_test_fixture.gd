extends RefCounted

# MF-A/B/C share the authored registry and the real question-pool identity.
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Catalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")
const EventNode := preload("res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd")
const Encounters := preload("res://scripts/tower_ascent/tower_event_encounter_catalog.gd")
const Arrival := preload("res://tests/tower_ascent_node_arrival_test_fixture.gd")
const ACTION := "scripted_event:monkey_forest:pet"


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
	return Catalog.new().get_descriptor("monkey_forest")


static func catalog() -> Catalog:
	return Catalog.new()


static func node() -> EventNode:
	var result := EventNode.new(catalog())
	result.set_encounter_resolver(Encounters.resolve)
	return result


static func install(flow: Object) -> void:
	var authored := Catalog.new()
	flow.set("_scripted_event_catalog", authored)
	flow.get("_scripted_event_node").set("_catalog", authored)


static func begin(flow: Object, callback: Callable) -> bool:
	var seed_value := Arrival.find_initial_question_route_seed("scripted_event", "monkey_forest")
	var arrived: bool = seed_value > 0 and flow.begin_vertical_slice(null, callback, {
		"run_id": "monkey-combat-production-test", "map_seed": seed_value,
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

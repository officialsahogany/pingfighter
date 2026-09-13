extends "res://tests/support/ember_top_bar_noncombat_fixture.gd"

const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")

class AudioProbe:
	extends RefCounted
	var collects := 0
	func play_starpoint_collect() -> void:
		collects += 1

var sound := AudioProbe.new()
var floor_one: Array[Dictionary] = []
var target_id := ""


func _init() -> void:
	super()
	base.registry.entries["game_audio"] = sound
	for node: Dictionary in flow.get_graph_nodes():
		if Tuning.ember_floor(node) == 1 and str(node.get("kind", "")) in ["boss", "combat", "enraged"]:
			floor_one.append(node)
		elif Tuning.ember_floor(node) == 2 and bool(node.get("gatekeeper", false)):
			target_id = str(node.id)


func configure(fights: int, before: int = 1) -> void:
	flow.get("_floor_ember_charge").clear()
	base.run.begin("fb25-b", {"gold": 1234, "muhon": 56})
	base.run.ember_current = before
	base.run.ember_max = 7
	base.ember.reset()
	base.score.reset()
	flow.get("_completed_nodes").clear()
	flow.get("_resolution_ids").clear()
	flow.set("_active", true)
	flow.set("_phase", flow.PHASE_ROUTE_AIM)
	flow.set("_map_overlay_active", false)
	flow.set("_map_overlay_closing", false)
	flow.set("_current_node_id", str(floor_one[0].id))
	flow.set("_route_source_node_id", str(floor_one[0].id))
	flow.set("_active_registry", base.registry)
	for index in range(fights):
		flow._commit_node_resolution(str(floor_one[index].id), "combat_victory", {}, "fb25-victory-%d" % index)
	flow._refresh_floor_ember_preview()
	flow.get("_route_target_ids").assign([target_id])
	flow._refresh_route_target_cache()
	sound.collects = 0


func start_transition() -> void:
	flow._resolve_route_target(target_id)
	flow.get("_floor_reveal_state").cancel()


func advance_until(elapsed: float) -> void:
	var fade: Object = flow.get("_transition_fade_state")
	var steps := 0
	while float(fade.get("_transition_elapsed_sec")) + 0.000001 < elapsed:
		flow._update_map_transition_with_floor_reveal(minf(1.0 / 72.0, elapsed - float(fade.get("_transition_elapsed_sec"))))
		steps += 1
		if not bool(fade.get("_transition_active")) or steps > 1000:
			break

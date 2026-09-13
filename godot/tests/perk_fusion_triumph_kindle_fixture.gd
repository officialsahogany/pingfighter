extends "res://tests/dual_catalyst_muhon_cost_fixture.gd"

const EmberLife := preload("res://scripts/core/ember_run_life_state.gd")
const MatchScore := preload("res://scripts/core/match_score_state.gd")

var score := MatchScore.new()
var life := EmberLife.new()


func setup_kindle(owned: bool, opportunity: String, full: bool = false) -> void:
	setup(false)
	flow.set("_prepared_resolution_id", opportunity)
	flow.set("_map_seed", 731)
	flow.set("_map_seed_available", true)
	flow.get("_question_node_pool").begin_run(731)
	if not bool(flow.call("_build_generated_graph", 1)):
		push_error("TK1 fixture production graph generation failed")
	flow.set("_current_node_id", flow.get("_route_source_node_id"))
	registry.instances["ember_run_life_state"] = life
	if owned:
		runtime.commit_perk_fusion(["common_bulk_up", "common_training"],
			{"outcome": "byproduct", "byproducts": ["triumph_kindle"]}, catalog)
	var run: Object = flow.get("_run_state")
	if not full:
		run.apply_ember_delta(-2, "fixture")
	score.configure_ember_goal(run.get_ember(), 7)
	score.force_score(7, 0)
	life.begin_battle(run, score)
	flow.set("_ember_battle_state", life)


func release() -> void:
	life.reset()
	flow.call("_reset_runtime_state")
	registry.instances.clear()

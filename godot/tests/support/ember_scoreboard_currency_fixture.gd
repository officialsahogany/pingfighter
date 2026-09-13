extends RefCounted

const Score := preload("res://scripts/core/match_score_state.gd")
const Run := preload("res://scripts/tower_ascent/tower_ascent_run_state.gd")
const Ember := preload("res://scripts/core/ember_run_life_state.gd")
const Board := preload("res://scripts/hud/scoreboard_state.gd")
const Events := preload("res://scripts/core/match_score_event_controller.gd")
const Round := preload("res://scripts/core/round_flow_state.gd")
const Pillar := preload("res://scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd")

var score := Score.new()
var run := Run.new()
var ember := Ember.new()
var board := Board.new()
var events := Events.new()
var round_state := Round.new()
var pillar := Pillar.new()
var registry := Registry.new()

class Registry:
	extends RefCounted
	var entries: Dictionary = {}
	func get_instance(key: String) -> Object:
		return entries.get(key, null)
	func get_cached_instance(key: String) -> Object:
		return entries.get(key, null)

class Flow:
	extends RefCounted
	var run: Object
	func get_run_id() -> String:
		return run.get_run_id()
	func get_run_state_snapshot() -> Dictionary:
		return run.export_economy()
	func peek_hud_currencies() -> Dictionary:
		return run.peek_hud_currencies() if run.has_started() else {}
	func get_ember_run_state() -> Object:
		return run

func _init(player: int = 7, boss: int = 3, maximum: int = 9, enabled: bool = true) -> void:
	run.begin("ember-batch3-fixture", {"gold": 1234, "muhon": 56})
	run.ember_current = player
	run.ember_max = maximum
	if enabled:
		score.configure_ember_goal(player, boss)
	ember.begin_battle(run, score)
	board.sync_score_rules(score, ember)
	var flow := Flow.new()
	flow.run = run
	registry.entries = {"match_score_state": score, "ember_run_life_state": ember, "scoreboard_state": board,
		"tower_ascent_flow_owner": flow, "tower_ascent_run_state": run}

func score_for(side: String) -> void:
	events.handle_score_event(side, {"registry": registry, "score_state": score,
		"scoreboard_state": board, "round_state": round_state, "current_stage": 1}, {})
	board.timer = 0.8

func hud_context() -> Dictionary:
	var result: Dictionary = {"height": 750.0, "gold_hud_amount": pillar._build_gold_hud_amount({}, registry)}
	result.merge(pillar._build_tower_muhon_hud_context(registry), true)
	return result

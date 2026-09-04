extends SceneTree

const BattleFrameFlowController := preload("res://scripts/core/battle_frame_flow_controller.gd")

const EXPECTED_SERVE_WAIT_LABELS := [
	"physics.frame_flow.callback.finish_loading_frame_pacing",
	"physics.frame_flow.observe_viper_pre_gate",
	"physics.frame_flow.weather",
	"physics.frame_flow.mythic_items",
	"physics.frame_flow.lingpet_reconcile",
	"physics.frame_flow.player_control",
	"physics.frame_flow.runtime_perk_resume",
	"physics.frame_flow.active_items",
	"physics.frame_flow.boss_ai",
	"physics.frame_flow.observe_viper_post_actor",
	"physics.frame_flow.serve_wait.controller",
	"physics.frame_flow.lingpet",
	"physics.frame_flow.effects",
	"physics.frame_flow.redraw",
]

var _failures: Array[String] = []
var _callback_calls: Array[String] = []


class FakePerfLogger:
	extends RefCounted

	var labels: Array[String] = []
	var next_start := 1

	func begin_sample() -> int:
		var result := next_start
		next_start += 1
		return result

	func finish_sample(label: String, _start_usec: int) -> void:
		labels.append(label)


class FakeRoundState:
	extends RefCounted

	func is_waiting_for_serve() -> bool:
		return true


class FakeServeFlow:
	extends RefCounted

	var update_calls := 0

	func update(_delta: float, _context: Dictionary, _deps: Dictionary, _callbacks: Dictionary) -> void:
		update_calls += 1


class FakeVictoryState:
	extends RefCounted
	var updates := 0
	var reward := false
	func is_active() -> bool:
		return true
	func is_reward_pick_active() -> bool:
		return reward
	func update(_delta: float) -> void:
		updates += 1


func _init() -> void:
	var logger := FakePerfLogger.new()
	var serve_flow := FakeServeFlow.new()
	var callbacks := {
		"observe_viper_wall_leap_ball_availability": Callable(self, "_mark_call").bind("observe_viper"),
		"update_weather": Callable(self, "_mark_delta_call").bind("weather"),
		"update_mythic_items": Callable(self, "_mark_delta_call").bind("mythic_items"),
		"reconcile_lingpet_mount_presentation": Callable(self, "_mark_call").bind("lingpet_reconcile"),
		"update_player_control": Callable(self, "_mark_delta_call").bind("player_control"),
		"update_runtime_perk_resume": Callable(self, "_mark_delta_call").bind("runtime_perk_resume"),
		"update_active_items": Callable(self, "_mark_delta_call").bind("active_items"),
		"update_boss_ai": Callable(self, "_mark_delta_call").bind("boss_ai"),
		"update_lingpet": Callable(self, "_mark_delta_call").bind("lingpet"),
		"update_effects": Callable(self, "_mark_delta_call").bind("effects"),
		"queue_redraw": Callable(self, "_mark_call").bind("redraw"),
	}

	BattleFrameFlowController.new().update(1.0 / 60.0, {
		"perf_logger": logger,
		"round_state": FakeRoundState.new(),
		"serve_flow_controller": serve_flow,
	}, callbacks)

	for label in EXPECTED_SERVE_WAIT_LABELS:
		_expect(logger.labels.has(label), "serve-wait production path should emit %s" % label)
	_expect(logger.labels.size() == EXPECTED_SERVE_WAIT_LABELS.size(), "serve-wait path should have no unlabeled callback gap")
	_expect(serve_flow.update_calls == 1, "serve-wait controller should execute exactly once")
	_expect(_callback_calls.count("observe_viper") == 2, "Viper availability observation should retain both production calls")
	_verify_early_return_labels(callbacks)

	if _failures.is_empty():
		print("battle_frame_flow_perf_labels_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _mark_call(label: String) -> void:
	_callback_calls.append(label)


func _verify_early_return_labels(callbacks: Dictionary) -> void:
	var logger := FakePerfLogger.new()
	var highlight := FakeVictoryState.new()
	BattleFrameFlowController.new().update(0.1, {
		"perf_logger": logger, "victory_highlight_playback_state": highlight,
	}, callbacks)
	_expect(highlight.updates == 1, "highlight early return must update exactly once")
	_expect(logger.labels.has("physics.frame_flow.victory_highlight"), "highlight update must be measured")
	_expect(logger.labels.has("physics.frame_flow.callback.queue_redraw"), "early-return redraw must be measured")
	logger.labels.clear()
	var loot := FakeVictoryState.new()
	loot.reward = true
	var flow := BattleFrameFlowController.new()
	var deps := {"perf_logger": logger, "victory_loot_phase_state": loot}
	flow.update(0.1, deps, callbacks)
	flow.update(0.1, deps, callbacks)
	_expect(loot.updates == 2, "reward board clock must keep advancing")
	_expect(logger.labels.count("physics.frame_flow.reward_pick.audio_stop") == 1, "reward audio cleanup must stay once per entry")
	_expect(logger.labels.count("physics.frame_flow.reward_pick.update") == 2, "both reward updates must be measured")
	_expect(not logger.labels.has("physics.frame_flow.active_items"), "reward board must keep combat frozen")


func _mark_delta_call(_delta: float, label: String) -> void:
	_callback_calls.append(label)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

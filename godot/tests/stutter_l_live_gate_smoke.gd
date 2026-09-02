extends SceneTree

const BattlePerfLiveGate := preload("res://scripts/core/battle_perf_live_gate.gd")
const BattlePerfLogger := preload("res://scripts/core/battle_perf_logger.gd")
const CharacterSelectScreen := preload("res://scripts/ui/character_select_screen.gd")
const BattleSceneIntroFrameController := preload("res://scripts/core/battle_scene_intro_frame_controller.gd")
const BattleFrameFlowController := preload("res://scripts/core/battle_frame_flow_controller.gd")
const MatchScoreEventController := preload("res://scripts/core/match_score_event_controller.gd")

var _failed := false
var _intro_modules: Dictionary = {}


class FakeBoundaryLogger:
	extends RefCounted
	var boundaries := PackedStringArray()

	func mark_boundary(boundary_name: String) -> void:
		boundaries.append(boundary_name)

	func mark_live_gate_boundary(boundary_name: String) -> void:
		mark_boundary(boundary_name)


class FakeEntryPrewarm:
	extends RefCounted
	var finished := true

	func is_finished() -> bool:
		return finished


class FakeReadiness:
	extends RefCounted

	func is_boot_warmup_finished(_module_getter: Callable) -> bool:
		return true


class FakeOwner:
	extends RefCounted

	func queue_redraw() -> void:
		pass


class FakeScoreState:
	extends RefCounted
	var player_score := 0

	func score_for(_scoring_side: String) -> Dictionary:
		player_score += 1
		return {
			"player_score": player_score,
			"boss_score": 0,
			"match_finished": false,
			"next_player_serves": false,
			"win_goal": 5,
			"deuce_mode": false,
			"deuce_goal": 7,
		}

	func get_snapshot() -> Dictionary:
		return {
			"player_score": player_score,
			"boss_score": 0,
			"win_goal": 5,
			"deuce_mode": false,
			"deuce_goal": 7,
		}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_production_boundary_owners_emit_once_in_order()
	_test_pass_branch_and_idle_transition_exclusion()
	_test_borderline_branch()
	_test_fail_branch()
	_test_invalid_branch_when_boundary_is_removed()
	_test_logger_reuses_sample_funnel()
	_emit_headless_missing_boundary_json()
	if _failed:
		print("stutter_l_live_gate_smoke: FAILED")
		quit(1)
		return
	print("stutter_l_live_gate_smoke: ok")
	quit(0)


func _test_production_boundary_owners_emit_once_in_order() -> void:
	var recorder := FakeBoundaryLogger.new()
	var screen: Control = CharacterSelectScreen.new()
	screen.debug_set_battle_perf_live_gate(recorder)
	screen.entry_background_prewarm = FakeEntryPrewarm.new()
	screen._mark_live_gate_idle_boundary_if_ready()
	screen._mark_live_gate_idle_boundary_if_ready()
	screen._mark_live_gate_boundary("selection_confirm")
	screen.free()

	var readiness := FakeReadiness.new()
	_intro_modules = {
		"battle_perf_logger": recorder,
		"battle_scene_readiness_controller": readiness,
	}
	var intro: Object = BattleSceneIntroFrameController.new()
	intro.process_idle(
		0.016,
		FakeOwner.new(),
		null,
		Callable(self, "_get_intro_module"),
		{
			"is_battle_initialized": func() -> bool: return true,
			"is_stage_landing_intro_started": func() -> bool: return false,
		}
	)
	intro.process_idle(
		0.016,
		FakeOwner.new(),
		null,
		Callable(self, "_get_intro_module"),
		{
			"is_battle_initialized": func() -> bool: return true,
			"is_stage_landing_intro_started": func() -> bool: return false,
		}
	)

	var frame_flow: Object = BattleFrameFlowController.new()
	frame_flow.update(0.016, {"perf_logger": recorder}, {})
	frame_flow.update(0.016, {"perf_logger": recorder}, {})

	var score_controller: Object = MatchScoreEventController.new()
	var score_deps := {
		"perf_logger": recorder,
		"score_state": FakeScoreState.new(),
		"current_stage": 1,
	}
	score_controller.handle_score_event("player", score_deps, {})
	score_controller.handle_score_event("player", score_deps, {})

	var expected := PackedStringArray([
		"charselect_idle_begin",
		"selection_confirm",
		"boot_warmup_finished",
		"battle_playable",
		"first_score",
	])
	_expect(recorder.boundaries == expected, "production owners must emit all five boundaries once and in order: %s" % [recorder.boundaries])


func _test_pass_branch_and_idle_transition_exclusion() -> void:
	var result: Dictionary = _build_session("pass")
	_expect_eq(result.get("verdict", ""), "pass", "nominal session verdict")
	var idle: Dictionary = (result.get("populations", {}) as Dictionary).get("charselect_idle", {})
	_expect_eq(float(idle.get("max_ms", 0.0)), 14.0, "idle transition frame must be excluded from max")
	_expect(float(idle.get("total_ms", 0.0)) >= 60_000.0, "idle population must cover 60 seconds")
	var excluded: Dictionary = result.get("idle_transition_excluded", {})
	_expect_eq(float(excluded.get("delta_ms", 0.0)), 900.0, "excluded transition frame must be recorded separately")


func _test_borderline_branch() -> void:
	var result: Dictionary = _build_session("borderline")
	_expect_eq(result.get("verdict", ""), "borderline", "near-limit p95 must be borderline")
	var reasons: Array = (result.get("decision", {}) as Dictionary).get("borderline_reasons", [])
	_expect(reasons.has("charselect_idle_p95"), "borderline reason must name idle p95")


func _test_fail_branch() -> void:
	var result: Dictionary = _build_session("fail")
	_expect_eq(result.get("verdict", ""), "fail", "hard warmup spike must fail")
	var reasons: Array = (result.get("decision", {}) as Dictionary).get("fail_reasons", [])
	_expect(reasons.has("selection_to_warmup_over_1s"), "fail reason must name >1s warmup frame")


func _test_invalid_branch_when_boundary_is_removed() -> void:
	var result: Dictionary = _build_session("missing_boundary")
	_expect_eq(result.get("verdict", ""), "invalid", "a removed boundary must invalidate rather than fail")
	var reasons: Array = (result.get("decision", {}) as Dictionary).get("invalid_reasons", [])
	_expect(reasons.has("missing_boundary:boot_warmup_finished"), "invalid reason must identify the removed boundary")


func _test_logger_reuses_sample_funnel() -> void:
	var gate: Node = BattlePerfLiveGate.new()
	gate.debug_begin(_valid_environment(), _valid_baseline())
	gate.mark_boundary("charselect_idle_begin")
	gate.observe_process_frame_usec(900_000)
	gate.observe_process_frame_usec(14_000)
	var logger: Object = BattlePerfLogger.new()
	logger.live_gate = gate
	logger.live_gate_active = true
	logger._store_sample("draw.shell.total", 9_000)
	gate.mark_boundary("selection_confirm")
	gate.observe_process_frame_usec(10_000)
	gate.mark_boundary("boot_warmup_finished")
	gate.observe_process_frame_usec(10_000)
	gate.mark_boundary("battle_playable")
	logger._store_sample("physics.shell.total", 3_000)
	logger._store_sample("draw.shell.total", 7_000)
	gate.observe_process_frame_usec(10_000)
	gate.mark_boundary("first_score")
	var result: Dictionary = gate.debug_build_snapshot("sample_funnel")
	var first_samples: Dictionary = result.get("first_frame_samples", {})
	_expect(first_samples.has("first_physics"), "logger sample funnel must capture first physics label")
	_expect(first_samples.has("first_draw"), "logger sample funnel must capture first draw label")
	gate.free()


func _emit_headless_missing_boundary_json() -> void:
	var gate: Node = BattlePerfLiveGate.new()
	gate.debug_begin(
		{"headless": true, "invalid_reasons": ["headless_not_live_f5"]},
		{"valid": false, "status": "n/a", "h_ms": null, "runs_ms": []}
	)
	var result: Dictionary = gate.emit_summary("headless_smoke_missing_boundaries")
	_expect_eq(result.get("verdict", ""), "invalid", "headless missing-boundary JSON verdict")
	var populations: Dictionary = result.get("populations", {})
	_expect_eq((populations.get("charselect_idle", {}) as Dictionary).get("status", ""), "n/a", "headless missing population status")
	gate.free()


func _build_session(profile: String) -> Dictionary:
	var gate: Node = BattlePerfLiveGate.new()
	gate.debug_begin(_valid_environment(), _valid_baseline())
	if profile == "missing_boundary":
		gate.debug_set_drop_boundary("boot_warmup_finished")
	gate.mark_boundary("charselect_idle_begin")
	gate.observe_process_frame_usec(900_000)
	var idle_delta_usec := 16_000 if profile == "borderline" else 14_000
	var idle_frames := int(ceil(60_000_000.0 / float(idle_delta_usec)))
	for _frame: int in range(idle_frames):
		gate.observe_process_frame_usec(idle_delta_usec)
	gate.mark_boundary("selection_confirm")
	if profile == "fail":
		gate.observe_process_frame_usec(1_100_000)
	for _frame: int in range(200):
		gate.observe_process_frame_usec(10_000)
		gate.observe_sample("process.intro.boot_warmup_batch_detail.step_12_to_12.test", 4_000)
	gate.mark_boundary("boot_warmup_finished")
	for _frame: int in range(10):
		gate.observe_process_frame_usec(10_000)
	gate.mark_boundary("battle_playable")
	gate.observe_sample("physics.shell.total", 3_000)
	gate.observe_sample("draw.shell.total", 7_000)
	for _frame: int in range(300):
		gate.observe_process_frame_usec(10_000)
	gate.mark_boundary("first_score")
	var result: Dictionary = gate.debug_build_snapshot(profile)
	gate.free()
	return result


func _valid_environment() -> Dictionary:
	return {
		"headless": false,
		"fps_cap": 72,
		"fps_mode": "72_FPS",
		"vsync": "on",
		"refresh_hz": 144.0,
		"rendering_driver": "vulkan",
		"flags": {"battle_perf_log": true, "battle_perf_samples": true},
		"representative_assets_valid": true,
		"editor_f5": true,
		"contention_count": 0,
		"invalid_reasons": [],
	}


func _valid_baseline() -> Dictionary:
	return {
		"valid": true,
		"status": "measured",
		"h_ms": 2000.0,
		"runs_ms": [1990.0, 2010.0],
		"tip": "smoke-tip",
	}


func _get_intro_module(key: String) -> Object:
	var value: Variant = _intro_modules.get(key, null)
	return value as Object if value is Object else null


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("stutter_l_live_gate_smoke: %s" % message)
	print("FAIL: %s" % message)


func _expect_eq(actual: Variant, expected: Variant, message: String) -> void:
	_expect(actual == expected, "%s (expected=%s actual=%s)" % [message, expected, actual])

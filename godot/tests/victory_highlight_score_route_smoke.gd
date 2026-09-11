extends SceneTree

const Controller := preload("res://scripts/core/match_score_event_controller.gd")
const Score := preload("res://scripts/core/match_score_state.gd")
const Recorder := preload("res://scripts/core/victory_highlight_recorder.gd")
const Eager := preload("res://tests/fixtures/victory_highlight_eager_recorder.gd")
const GoalCaptureChecks := preload("res://tests/fixtures/victory_highlight_goal_capture_checks.gd")
const LABEL := "physics.score_event.victory_highlight_record"

class ScoreTimer:
	extends RefCounted
	var usec := -1
	func begin_sample() -> int:
		return Time.get_ticks_usec()
	func finish_sample(label: String, start: int) -> void:
		if label == "physics.score_event.victory_highlight_record":
			usec = Time.get_ticks_usec() - start


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: Array[String] = await GoalCaptureChecks.new().run(self)
	if not failures.is_empty():
		for failure in failures:
			printerr("M6_GOAL_CAPTURE_FAIL: " + failure)
		quit(1)
		return
	var legs: Array[Dictionary] = []
	for mode in ["before", "after", "after", "before"]:
		var costs: Array[int] = []
		for iteration in range(12):
			var recorder: RefCounted = Eager.new() if mode == "before" else Recorder.new()
			var now := float(Time.get_ticks_usec()) / 1000000.0
			for tick in range(241):
				var sec := now - 2.0 + float(tick) / 120.0
				var pos := Vector2(tick, tick * 2)
				recorder.capture_visual({"current_stage":1,"boss_pos":Vector2.ZERO},
					{"ball_active":true,"ball_pos":pos,"ball_vel":Vector2(300,-300)},sec)
				for event in range(4):
					recorder.record_contact(1+event%3,pos,"skill",sec)
			var timer := ScoreTimer.new()
			Controller.new().handle_score_event("player", {
				"score_state":Score.new(),"victory_highlight_recorder":recorder,"perf_logger":timer,
			}, {})
			if timer.usec < 0 or recorder.get_debug_snapshot()["clip_count"] != 1:
				printerr("victory_highlight_score_route_smoke: missing production label/clip")
				quit(1)
				return
			costs.append(timer.usec)
			recorder.release_match_clips()
		legs.append({"mode":mode,"costs_usec":costs,"max_usec":costs.max()})
	print("M6_SCORE_ROUTE_DIAGNOSTIC: " + JSON.stringify({"label":LABEL,"legs":legs,"acceptance":"synthetic production-path only; real battle window still required"}))
	print("victory_highlight_score_route_smoke: ok")
	quit(0)

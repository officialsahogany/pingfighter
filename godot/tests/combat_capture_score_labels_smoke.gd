extends SceneTree

const Controller := preload("res://scripts/core/match_score_event_controller.gd")
const Score := preload("res://scripts/core/match_score_state.gd")

class PerfProbe:
	extends RefCounted
	var labels: Dictionary = {}
	func begin_sample() -> int: return 1
	func finish_sample(label: String, _started: int) -> void: labels[label] = int(labels.get(label, 0)) + 1


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var perf := PerfProbe.new()
	var callbacks := [0]
	var score := Score.new()
	Controller.new().handle_score_event("player", {"score_state": score, "perf_logger": perf},
		{"reset_ball": func() -> void: callbacks[0] += 1})
	var failures: Array[String] = []
	for suffix: String in ["live_gate_first_score", "ember_presentation_clear", "victory_highlight_record", "combat_checkpoint_gate", "callback.reset_ball"]:
		if perf.labels.get("physics.score_event." + suffix, 0) != 1: failures.append(suffix)
	if score.player_score != 1 or callbacks[0] != 1: failures.append("accepted_score_and_callback")
	print("COMBAT_SCORE_LABELS assertions=6 failures=%s" % JSON.stringify(failures))
	if failures.is_empty(): print("combat_capture_score_labels_smoke: ok")
	quit(0 if failures.is_empty() else 1)

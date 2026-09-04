extends "res://tests/victory_highlight_replay_smoke.gd"


func _run() -> void:
	# Exercise real playback start, renderer selection, labels, skip and teardown.
	# Full replay smoke remains a separate gate (including its baseline fallback failure).
	_test_host_skip_f9_and_reset()
	_test_frame_gate()
	if _failures.is_empty():
		print("stutter_f_victory_start_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)

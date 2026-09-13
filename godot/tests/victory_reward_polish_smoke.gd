extends "res://tools/victory_reward_polish_visual_qa.gd"


func _run() -> void:
	await _run_checks(false)
	if failures.is_empty():
		print("victory_reward_polish_smoke: ok")
	quit(0 if failures.is_empty() else 1)

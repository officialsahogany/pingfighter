extends SceneTree

# Deliberately reproduces the pinned HEAD's untouched caller/callee mismatch.
# This is an expected-RED diagnostic, not a nightly *_smoke.gd acceptance test.
const Motion := preload("res://scripts/ball/ball_frame_motion_controller.gd")
const Overdrive := preload("res://scripts/characters/smasher_overdrive_state.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var motion := Motion.new()
	var state := Overdrive.new()
	var scene := {"ball_pos": Vector2(380, 400), "ball_vel": Vector2(4, -6), "ball_impact_boost": 1.0}
	motion.apply_smasher_overdrive(scene, 1.0, {"selected_character_type": "smasher"}, {
		"smasher_overdrive_state": state,
	})
	print("stutter_f_baseline_smasher_call_probe: reached_after_call; wrapper must reject any SCRIPT ERROR")
	quit(0)

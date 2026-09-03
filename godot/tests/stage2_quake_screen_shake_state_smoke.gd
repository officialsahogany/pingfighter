extends SceneTree

const Stage2QuakeScreenShakeState := preload("res://scripts/stages/stage2/stage2_quake_screen_shake_state.gd")

var _failures: Array[String] = []


func _init() -> void:
	_verify_quake_screen_offset()
	_verify_background_delegates_quake_screen_offset()

	if _failures.is_empty():
		print("stage2_quake_screen_shake_state_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_quake_screen_offset() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2204
	_expect(
		Stage2QuakeScreenShakeState.get_offset(0.0, 80.0 / 60.0, rng) == Vector2.ZERO,
		"inactive quake screen shake should return zero offset"
	)
	var active_offset: Vector2 = Stage2QuakeScreenShakeState.get_offset(0.5, 80.0 / 60.0, rng)
	_expect(active_offset.length() > 0.0, "active quake screen shake should return a visible offset")
	var repeat_rng := RandomNumberGenerator.new()
	repeat_rng.seed = 2204
	_expect(
		Stage2QuakeScreenShakeState.get_offset(0.5, 80.0 / 60.0, repeat_rng) == active_offset,
		"quake screen shake should be deterministic for the same timer and RNG seed"
	)


func _verify_background_delegates_quake_screen_offset() -> void:
	var background_source: String = FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_pillar_background.gd")
	var source: String = FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_quake_coordinator.gd")
	_expect(
		source.find("Stage2QuakeScreenShakeState.get_offset") >= 0,
		"Stage 2 quake coordinator should call the screen-offset helper directly"
	)
	_expect(
		background_source.find("quake_coordinator.update(") >= 0
			and background_source.find("Stage2QuakeScreenShakeState.") < 0
			and source.find("func _get_quake_screen_offset") < 0,
		"Stage 2 background should invoke the quake coordinator without retaining screen-offset wrappers"
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

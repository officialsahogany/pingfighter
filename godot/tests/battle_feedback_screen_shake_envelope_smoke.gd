extends SceneTree

const BattleFeedbackState := preload("res://scripts/effects/battle_feedback_state.gd")

const FRAME_DELTA := 1.0 / 60.0
const CORE_FLIP_FRAMES := 14
const CORE_FLIP_INTENSITY := 6.0

var _failures: Array[String] = []


func _init() -> void:
	_verify_primary_square_envelope_and_hard_stop()
	_verify_decaying_envelope_and_hard_stop()
	_verify_decaying_retrigger_floor()
	_verify_distinct_decaying_envelopes_do_not_mix()
	_verify_max_merge()
	_verify_reset_cleanup()
	_verify_removed_subpixel_formula_counterproof()

	if _failures.is_empty():
		print("battle_feedback_screen_shake_envelope_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_primary_square_envelope_and_hard_stop() -> void:
	var feedback := BattleFeedbackState.new()
	feedback.max_screen_shake(CORE_FLIP_FRAMES * FRAME_DELTA, CORE_FLIP_INTENSITY)
	_expect(
		is_equal_approx(feedback.get_shake_amplitude(), CORE_FLIP_INTENSITY),
		"primary amplitude should equal intensity at activation"
	)
	for _frame in range(CORE_FLIP_FRAMES - 1):
		feedback.update(FRAME_DELTA, 1)
		_expect(
			is_equal_approx(feedback.get_shake_amplitude(), CORE_FLIP_INTENSITY),
			"primary amplitude should remain square before the 14-frame budget ends"
		)
	feedback.update(FRAME_DELTA, 1)
	_expect(feedback.screen_shake == 0.0, "primary timer should hard-stop on frame 14")
	_expect(feedback.screen_shake_intensity == 0.0, "hard-stop should clear primary intensity")
	_expect(feedback.get_shake_amplitude() == 0.0, "expired primary channel should be silent")


func _verify_decaying_envelope_and_hard_stop() -> void:
	var feedback := BattleFeedbackState.new()
	feedback.max_decaying_screen_shake(4.0 * FRAME_DELTA, 12.0, 10.0)
	_expect(_vector2_approx(feedback.get_shake_amplitude_axes(), Vector2(12.0, 10.0)), "decaying channel should start at its X/Y peaks")
	feedback.update(FRAME_DELTA, 1)
	_expect(_vector2_approx(feedback.get_shake_amplitude_axes(), Vector2(9.0, 7.5)), "decaying channel should lose one quarter of each peak per frame")
	feedback.update(3.0 * FRAME_DELTA, 1)
	_expect(feedback.decaying_shake_timer == 0.0, "decaying timer should hard-stop at expiry")
	_expect(feedback.decaying_shake_duration == 0.0, "hard-stop should clear decaying duration")
	_expect(feedback.decaying_shake_peak == Vector2.ZERO, "hard-stop should clear decaying peaks")
	_expect(feedback.get_shake_amplitude_axes() == Vector2.ZERO, "expired decaying channel should be silent")


func _verify_decaying_retrigger_floor() -> void:
	var feedback := BattleFeedbackState.new()
	feedback.max_decaying_screen_shake(40.0 * FRAME_DELTA, 12.0, 10.0)
	feedback.update(20.0 * FRAME_DELTA, 1)
	feedback.max_decaying_screen_shake(25.0 * FRAME_DELTA, 12.0, 10.0)
	_expect(
		is_equal_approx(feedback.decaying_shake_timer, 25.0 * FRAME_DELTA),
		"grenade retrigger should preserve Python max(timer, 25f)"
	)
	_expect(
		_vector2_approx(feedback.get_shake_amplitude_axes(), Vector2(7.5, 6.25)),
		"25f retrigger should keep the original 40f envelope denominator"
	)


func _verify_distinct_decaying_envelopes_do_not_mix() -> void:
	var feedback := BattleFeedbackState.new()
	feedback.max_decaying_screen_shake(40.0 * FRAME_DELTA, 12.0, 10.0)
	feedback.update(39.0 * FRAME_DELTA, 1)
	feedback.max_decaying_screen_shake(10.0 * FRAME_DELTA, 6.0, 4.8)
	_expect(
		_vector2_approx(feedback.get_shake_amplitude_axes(), Vector2(6.0, 4.8)),
		"a fresh bazooka envelope must not inherit a nearly expired grenade denominator"
	)
	feedback.update(FRAME_DELTA, 1)
	_expect(
		_vector2_approx(feedback.get_shake_amplitude_axes(), Vector2(5.4, 4.32)),
		"distinct decaying callers should survive independently and merge by axis max"
	)


func _verify_max_merge() -> void:
	var feedback := BattleFeedbackState.new()
	feedback.max_screen_shake(8.0 * FRAME_DELTA, 5.0)
	feedback.max_decaying_screen_shake(10.0 * FRAME_DELTA, 6.0, 4.8)
	_expect(_vector2_approx(feedback.get_shake_amplitude_axes(), Vector2(6.0, 5.0)), "square and decaying channels should merge by axis max")
	feedback.max_sustained_screen_shake(2.0 * FRAME_DELTA, 9.0)
	_expect(_vector2_approx(feedback.get_shake_amplitude_axes(), Vector2(9.0, 9.0)), "active channels should merge by max intensity")
	feedback.update(2.0 * FRAME_DELTA, 1)
	_expect(feedback.get_shake_amplitude() == 5.0, "primary channel should survive shorter channel expiry")


func _verify_reset_cleanup() -> void:
	var feedback := BattleFeedbackState.new()
	feedback.max_screen_shake(0.25, 7.0)
	feedback.max_sustained_screen_shake(0.50, 11.0)
	feedback.max_decaying_screen_shake(0.40, 12.0, 10.0)
	feedback.push_fixed_shake_offset(Vector2(3.0, -4.0))
	feedback.reset_round(2)
	_expect(feedback.screen_shake == 0.0, "reset should clear primary timer")
	_expect(feedback.screen_shake_intensity == 0.0, "reset should clear primary intensity")
	_expect(feedback.sustained_shake_timer == 0.0, "reset should clear sustained timer")
	_expect(feedback.sustained_shake_intensity == 0.0, "reset should clear sustained intensity")
	_expect(feedback.decaying_shake_timer == 0.0, "reset should clear decaying timer")
	_expect(feedback.decaying_shake_duration == 0.0, "reset should clear decaying duration")
	_expect(feedback.decaying_shake_peak == Vector2.ZERO, "reset should clear decaying peaks")
	_expect(feedback.decaying_shake_envelopes.is_empty(), "reset should clear every decaying envelope")
	_expect(feedback.get_shake_offset() == Vector2.ZERO, "reset should clear every shake offset")


func _verify_removed_subpixel_formula_counterproof() -> void:
	var removed_peak := CORE_FLIP_INTENSITY * 0.15
	_expect(is_equal_approx(removed_peak, 0.9), "legacy formula fixture should reproduce the 0.9px defect")
	_expect(
		not is_equal_approx(removed_peak, CORE_FLIP_INTENSITY),
		"legacy intensity-times-timer formula must not satisfy full-amplitude parity"
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _vector2_approx(actual: Vector2, expected: Vector2) -> bool:
	return is_equal_approx(actual.x, expected.x) and is_equal_approx(actual.y, expected.y)

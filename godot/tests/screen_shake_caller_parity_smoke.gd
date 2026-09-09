extends SceneTree

const ActiveItemThrowController := preload("res://scripts/items/active_item_throw_controller.gd")
const ActiveItemThrowDynamite := preload("res://scripts/items/active_item_throw_dynamite.gd")
const ActiveItemThrowGrenadeFlare := preload("res://scripts/items/active_item_throw_grenade_flare.gd")
const BattleFeedbackState := preload("res://scripts/effects/battle_feedback_state.gd")
const CommandoFirearmHitFeedbackDispatcher := preload("res://scripts/characters/commando_firearm_hit_feedback_dispatcher.gd")
const HornStrawberryBombState := preload("res://scripts/items/horn_strawberry_bomb_state.gd")
const HornStrawberryEatState := preload("res://scripts/items/horn_strawberry_eat_state.gd")
const HornStrawberryHornChargeState := preload("res://scripts/items/horn_strawberry_horn_charge_state.gd")

const FRAME_DELTA := 1.0 / 60.0

var _failures: Array[String] = []


class RecordingFeedback:
	extends RefCounted

	var square_calls: Array[Vector2] = []
	var decaying_calls: Array[Vector3] = []

	func max_screen_shake(amount: float, intensity: float) -> void:
		square_calls.append(Vector2(amount, intensity))

	func set_screen_shake(amount: float, intensity: float) -> void:
		square_calls.append(Vector2(amount, intensity))

	func max_decaying_screen_shake(duration_sec: float, peak_x_px: float, peak_y_px: float) -> void:
		decaying_calls.append(Vector3(duration_sec, peak_x_px, peak_y_px))


class FeedbackRegistry:
	extends RefCounted

	var feedback: Object

	func _init(feedback_value: Object) -> void:
		feedback = feedback_value

	func get_instance(key: String) -> Object:
		if key == "battle_feedback_state":
			return feedback
		return null


func _init() -> void:
	_verify_five_production_callers_and_dynamite_hold()
	_trace_production_envelopes()

	if _failures.is_empty():
		print("screen_shake_caller_parity_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_five_production_callers_and_dynamite_hold() -> void:
	var grenade_feedback := RecordingFeedback.new()
	var grenade_controller := ActiveItemThrowController.new()
	ActiveItemThrowGrenadeFlare.new().trigger_grenade_explosion(
		grenade_controller,
		null,
		FeedbackRegistry.new(grenade_feedback),
		Vector2(380.0, 75.0)
	)
	_expect(
		grenade_feedback.decaying_calls == [Vector3(40.0 / 60.0, 12.0, 10.0)],
		"pokhwatan production caller should request the original 40f/X12/Y10 decay"
	)
	_expect(grenade_feedback.square_calls.is_empty(), "pokhwatan production caller must not use the square channel")

	var bazooka_feedback := RecordingFeedback.new()
	CommandoFirearmHitFeedbackDispatcher.trigger_explosion_screen_shake("bazooka", {"feedback": bazooka_feedback})
	_expect(
		bazooka_feedback.decaying_calls == [Vector3(10.0 / 60.0, 6.0, 4.8)],
		"bazooka production caller should request the original 10f/X6/Y4.8 decay"
	)
	_expect(bazooka_feedback.square_calls.is_empty(), "bazooka production caller must not use the square channel")

	# 화력지원은 Python 정본이 없는 Godot 전용 연출이다. `1.6 / 10.0` 은 옛 감쇠
	# 채널에서 "16px -> 0, 0.8초"를 뜻했고, 사각 포락 복원 뒤 1.6초 동안 10px 로
	# 눌러앉아 있었다. 저작된 포락을 감쇠 채널에 그대로 옮긴다.
	var fire_support_feedback := RecordingFeedback.new()
	CommandoFirearmHitFeedbackDispatcher.trigger_explosion_screen_shake("fire_support", {"feedback": fire_support_feedback})
	_expect(
		fire_support_feedback.decaying_calls == [Vector3(0.8, 16.0, 16.0)],
		"fire support production caller should request the authored 0.8s/16px decay"
	)
	_expect(fire_support_feedback.square_calls.is_empty(), "fire support production caller must not hold the square channel for 1.6s")

	var stem_feedback := RecordingFeedback.new()
	HornStrawberryEatState.new()._apply_boss_hit(
		{"position": Vector2(320.0, 75.0)},
		Rect2(Vector2(330.0, 55.0), Vector2(100.0, 40.0)),
		FeedbackRegistry.new(stem_feedback),
		null
	)
	_expect(stem_feedback.square_calls == [Vector2(12.0 / 60.0, 15.0)], "strawberry stem production caller should request 12f/15px square shake")

	var bomb_feedback := RecordingFeedback.new()
	HornStrawberryBombState.new()._apply_boss_hit(
		Vector2(320.0, 75.0),
		Rect2(Vector2(330.0, 55.0), Vector2(100.0, 40.0)),
		FeedbackRegistry.new(bomb_feedback)
	)
	_expect(bomb_feedback.square_calls == [Vector2(8.0 / 60.0, 12.0)], "strawberry bomb production caller should request 8f/12px square shake")

	var horn_feedback := RecordingFeedback.new()
	HornStrawberryHornChargeState.new()._trigger_impact_shake(FeedbackRegistry.new(horn_feedback))
	_expect(horn_feedback.square_calls == [Vector2(24.0 / 60.0, 35.0)], "horn charge production caller should request 24f/35px square shake")

	var dynamite_feedback := RecordingFeedback.new()
	ActiveItemThrowDynamite.new().trigger_explosion(
		ActiveItemThrowController.new(),
		null,
		FeedbackRegistry.new(dynamite_feedback),
		Vector2(380.0, 75.0)
	)
	_expect(dynamite_feedback.square_calls == [Vector2(0.67, 35.0)], "dynamite must remain unchanged at 0.67s/35px square shake")
	_expect(dynamite_feedback.decaying_calls.is_empty(), "dynamite must not move to the decaying channel before the pending ruling")


func _trace_production_envelopes() -> void:
	var grenade_feedback := BattleFeedbackState.new()
	ActiveItemThrowGrenadeFlare.new().trigger_grenade_explosion(
		ActiveItemThrowController.new(),
		null,
		FeedbackRegistry.new(grenade_feedback),
		Vector2(380.0, 75.0)
	)
	_trace_linear_envelope("pokhwatan", grenade_feedback, 40, Vector2(12.0, 10.0))

	var bazooka_feedback := BattleFeedbackState.new()
	CommandoFirearmHitFeedbackDispatcher.trigger_explosion_screen_shake("bazooka", {"feedback": bazooka_feedback})
	_trace_linear_envelope("bazooka", bazooka_feedback, 10, Vector2(6.0, 4.8))


func _trace_linear_envelope(label: String, feedback: Object, frame_count: int, peak: Vector2) -> void:
	for frame in range(frame_count + 1):
		var actual: Vector2 = feedback.get_shake_amplitude_axes()
		var expected: Vector2 = peak * (float(frame_count - frame) / float(frame_count))
		print("screen_shake_trace %s frame=%02d offset_limit_x=%.3f offset_limit_y=%.3f" % [label, frame, actual.x, actual.y])
		_expect(_vector2_approx(actual, expected), "%s frame %d should remain on the linear envelope" % [label, frame])
		if frame < frame_count:
			feedback.update(FRAME_DELTA, 1)
	_expect(feedback.decaying_shake_timer == 0.0, "%s should hard-stop within %.3fs" % [label, float(frame_count) * FRAME_DELTA])


func _vector2_approx(actual: Vector2, expected: Vector2) -> bool:
	return is_equal_approx(actual.x, expected.x) and is_equal_approx(actual.y, expected.y)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

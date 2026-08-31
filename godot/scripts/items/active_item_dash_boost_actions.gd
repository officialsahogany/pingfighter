extends RefCounted

const ActiveItemDurationBonus := preload("res://scripts/items/active_item_duration_bonus.gd")

const FEEDBACK_SHAKE_AMOUNT := 0.05
const FEEDBACK_SHAKE_DURATION := 1.05

var _duration_bonus: Object = ActiveItemDurationBonus.new()


func activate(
	target: Object,
	registry: Object,
	runtime: Object,
	player_center: Vector2,
	state_applier: Object,
	effect_feedback: Object
) -> bool:
	var duration_multiplier: float = _duration_bonus.get_multiplier(registry)
	var state: Dictionary = runtime.start_state(duration_multiplier)
	state["player_center"] = player_center
	state_applier.apply_dash_boost_state(target, state)
	effect_feedback.trigger_registry_feedback(
		registry,
		false,
		false,
		FEEDBACK_SHAKE_AMOUNT,
		FEEDBACK_SHAKE_DURATION
	)
	effect_feedback.play_first_audio(registry, ["play_active_item"])
	_duration_bonus.notify_applied(registry, duration_multiplier, "dash_boost")

	return true

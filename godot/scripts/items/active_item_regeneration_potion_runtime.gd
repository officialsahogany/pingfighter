extends RefCounted

const PLAYER_SKILL_COOLDOWN_STATE_KEYS := [
	"smasher_skill_state",
	"viper_skill_state",
	"commando_skill_state",
]


func apply(registry: Object) -> Dictionary:
	var logger: Object = _get_instance(registry, "battle_perf_logger")
	var reverse := OS.get_environment("STUTTER_F1_ITEM_PREWARM_REVERSE") == "1"
	for state_key in PLAYER_SKILL_COOLDOWN_STATE_KEYS:
		var started := int(logger.begin_sample()) if logger != null and logger.has_method("begin_sample") else 0
		# Inactive characters have no live cooldown to restore. Their state must
		# not be constructed merely to reset an unused initial value (GRT-042).
		var state: Object = (
			registry.get_cached_instance(str(state_key))
			if not reverse and registry != null and registry.has_method("get_cached_instance")
			else _get_instance(registry, str(state_key))
		)
		_reset_skill_cooldowns(state)
		if logger != null and logger.has_method("finish_sample"):
			logger.finish_sample("physics.items.regeneration." + str(state_key), started)

	var drive_input_state: Object = _get_instance(registry, "smasher_drive_input_state")
	if drive_input_state != null and drive_input_state.has_method("reset_cooldowns"):
		drive_input_state.reset_cooldowns()

	var dash_state: Object = _get_instance(registry, "smasher_dash_state")
	var dash_snapshot: Dictionary = {}
	if dash_state != null:
		if dash_state.has_method("refill_tokens"):
			dash_state.refill_tokens()
		if dash_state.has_method("get_snapshot"):
			dash_snapshot = dash_state.get_snapshot()

	var dash_tokens := int(dash_snapshot.get("tokens", 1))
	var orb_hud_state: Object = _get_instance(registry, "orb_hud_state")
	if orb_hud_state != null and orb_hud_state.has_method("reset_dash_tokens"):
		orb_hud_state.reset_dash_tokens(dash_tokens)

	return {
		"dash_tokens": dash_tokens,
		"has_dash_snapshot": not dash_snapshot.is_empty(),
	}


func _reset_skill_cooldowns(skill_state: Object) -> void:
	if skill_state == null:
		return
	if skill_state.has_method("reset_cooldowns"):
		skill_state.reset_cooldowns()
	elif skill_state.has_method("reset"):
		skill_state.reset()


func _get_instance(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_instance"):
		return null
	return registry.get_instance(key)

extends RefCounted

var source_reader: Object = null
var stage3_boss_skill_state: Object = null
var status_effect_state: Object = null


func configure(input_reader: Object, skill_state: Object, shared_status_state: Object = null) -> Object:
	source_reader = input_reader
	stage3_boss_skill_state = skill_state
	status_effect_state = shared_status_state
	return self


func get_snapshot() -> Dictionary:
	return transform_snapshot(_read_source_snapshot())


func transform_snapshot(source_snapshot: Dictionary) -> Dictionary:
	if _is_player_stun_active():
		return _lock_player_stun_input(source_snapshot)
	if _is_player_confusion_active():
		return _confuse_player_input(source_snapshot)
	if not _is_curse_reverse_active():
		return source_snapshot.duplicate(true)
	return _reverse_horizontal_input(source_snapshot)


func _read_source_snapshot() -> Dictionary:
	if source_reader == null or not source_reader.has_method("get_snapshot"):
		return {}
	var value: Variant = source_reader.get_snapshot()
	if value is Dictionary:
		# transform_snapshot() owns the single defensive deep copy, either in its
		# passthrough branch or inside the stun/reverse transformer.
		return value as Dictionary
	return {}


func _is_curse_reverse_active() -> bool:
	if status_effect_state != null:
		if status_effect_state.has_method("is_player_reverse_active") and bool(status_effect_state.is_player_reverse_active()):
			return true
		if status_effect_state.has_method("has_status") and bool(status_effect_state.has_status("player", "reverse")):
			return true
	if stage3_boss_skill_state == null:
		return false
	if stage3_boss_skill_state.has_method("is_curse_reverse_active"):
		return bool(stage3_boss_skill_state.is_curse_reverse_active())
	if stage3_boss_skill_state.has_method("get_snapshot"):
		var snapshot: Variant = stage3_boss_skill_state.get_snapshot()
		if snapshot is Dictionary:
			return bool(snapshot.get("stage3_curse_reverse_active", false)) or float(snapshot.get("stage3_curse_reverse_ratio", 0.0)) > 0.0
	return false


func _is_player_stun_active() -> bool:
	if status_effect_state == null:
		return false
	if status_effect_state.has_method("is_player_stun_active") and bool(status_effect_state.is_player_stun_active()):
		return true
	if status_effect_state.has_method("has_status") and bool(status_effect_state.has_status("player", "stun")):
		return true
	if status_effect_state.has_method("get_player_control_context"):
		var context: Variant = status_effect_state.get_player_control_context()
		if context is Dictionary:
			return bool(context.get("player_stun_active", false)) or float(context.get("player_stun_ratio", 0.0)) > 0.0
	return false


func _is_player_confusion_active() -> bool:
	if status_effect_state == null:
		return false
	if status_effect_state.has_method("is_player_confusion_active") and bool(status_effect_state.is_player_confusion_active()):
		return true
	if status_effect_state.has_method("has_status") and bool(status_effect_state.has_status("player", "confusion")):
		return true
	if status_effect_state.has_method("get_player_control_context"):
		var context: Variant = status_effect_state.get_player_control_context()
		if context is Dictionary:
			return bool(context.get("player_confusion_active", false)) or float(context.get("player_confusion_ratio", 0.0)) > 0.0
	return false


func _get_player_confusion_direction() -> float:
	if status_effect_state != null:
		if status_effect_state.has_method("get_player_confusion_direction"):
			var dir: float = float(status_effect_state.get_player_confusion_direction())
			if not is_zero_approx(dir):
				return -1.0 if dir < 0.0 else 1.0
		if status_effect_state.has_method("get_player_control_context"):
			var context: Variant = status_effect_state.get_player_control_context()
			if context is Dictionary:
				var ctx_dir: float = float(context.get("player_confusion_direction", 0.0))
				if not is_zero_approx(ctx_dir):
					return -1.0 if ctx_dir < 0.0 else 1.0
	return -1.0 if randf() < 0.5 else 1.0


func _confuse_player_input(snapshot: Dictionary) -> Dictionary:
	var confused: Dictionary = _lock_player_stun_input(snapshot)
	confused.erase("player_stun_active")
	confused.erase("status_player_stun_active")
	var dir: float = _get_player_confusion_direction()
	confused["direction"] = dir
	confused["left_pressed"] = dir < 0.0
	confused["right_pressed"] = dir > 0.0
	if confused.has("movement_direction"):
		confused["movement_direction"] = dir
	if confused.has("movement_left_pressed"):
		confused["movement_left_pressed"] = dir < 0.0
	if confused.has("movement_right_pressed"):
		confused["movement_right_pressed"] = dir > 0.0
	confused["power_smash_direction"] = 0
	confused["player_confusion_active"] = true
	confused["status_player_confusion_active"] = true
	return confused


func _lock_player_stun_input(snapshot: Dictionary) -> Dictionary:
	var locked: Dictionary = snapshot.duplicate(true)
	for key in [
		"left_pressed",
		"right_pressed",
		"up_pressed",
		"down_pressed",
		"action_pressed",
		"action_just_pressed",
		"action_just_released",
		"jetpack_pressed",
		"supply_drop_hold_pressed",
		"commando_supply_drop_hold_pressed",
		"mouse_right_pressed",
		"mouse_right_just_pressed",
		"secondary_action_pressed",
		"secondary_action_just_pressed",
		"gamepad_supply_hold_pressed",
		"mouse_middle_pressed",
		"mouse_middle_just_pressed",
		"firearm_reset_just_pressed",
	]:
		if locked.has(key):
			locked[key] = false
	locked["direction"] = 0.0
	locked["power_smash_direction"] = 0
	locked["player_stun_active"] = true
	locked["status_player_stun_active"] = true
	return locked


func _reverse_horizontal_input(snapshot: Dictionary) -> Dictionary:
	var reversed_snapshot: Dictionary = snapshot.duplicate(true)
	var left_pressed: bool = bool(snapshot.get("left_pressed", false))
	var right_pressed: bool = bool(snapshot.get("right_pressed", false))
	reversed_snapshot["left_pressed"] = right_pressed
	reversed_snapshot["right_pressed"] = left_pressed
	reversed_snapshot["direction"] = _get_horizontal_direction(right_pressed, left_pressed, float(snapshot.get("direction", 0.0)))
	if snapshot.has("power_smash_direction"):
		reversed_snapshot["power_smash_direction"] = -int(snapshot.get("power_smash_direction", 0))
	return reversed_snapshot


func _get_horizontal_direction(left_pressed: bool, right_pressed: bool, fallback_direction: float) -> float:
	var direction := 0.0
	if left_pressed:
		direction -= 1.0
	if right_pressed:
		direction += 1.0
	if direction != 0.0 or left_pressed != right_pressed:
		return direction
	return -fallback_direction

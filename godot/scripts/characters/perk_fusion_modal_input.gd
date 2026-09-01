extends RefCounted

const GamepadInput := preload("res://scripts/core/gamepad_input.gd")
const PerkFusionModalLayout := preload("res://scripts/characters/perk_fusion_modal_layout.gd")

var _layout := PerkFusionModalLayout.new()
var _rt_confirm_latched := false
var _pointer_down_candidate_index := -1
var _pointer_down_action := ""


func suppress_confirm_until_release() -> void:
	_rt_confirm_latched = true


func reset() -> void:
	_rt_confirm_latched = false
	_clear_pointer_press_latch()


func resolve(event: InputEvent, snapshot: Dictionary, view_size: Vector2) -> Dictionary:
	if event == null:
		return {"consumed": false}
	if GamepadInput.is_gamepad_event(event):
		_clear_pointer_press_latch()
		if event is InputEventJoypadMotion:
			var trigger_motion := event as InputEventJoypadMotion
			if trigger_motion.axis == JOY_AXIS_TRIGGER_RIGHT:
				if trigger_motion.axis_value <= GamepadInput.PRIMARY_ACTION_TRIGGER_SUPPRESS_RELEASE_THRESHOLD:
					_rt_confirm_latched = false
					return _with_navigation_focus({"consumed": true})
				if trigger_motion.axis_value >= GamepadInput.TRIGGER_DEADZONE:
					if _rt_confirm_latched:
						return _with_navigation_focus({"consumed": true})
					_rt_confirm_latched = true
					return _with_navigation_focus(
						_navigation_commit_resolution(snapshot)
					)
		var direction := GamepadInput.get_menu_horizontal_event(event)
		if direction != 0:
			return _with_navigation_focus({"consumed": true, "move": direction})
		if event is InputEventJoypadButton:
			var joy_button := event as InputEventJoypadButton
			if joy_button.pressed and joy_button.button_index in [JOY_BUTTON_A, JOY_BUTTON_X]:
				return _with_navigation_focus(_navigation_toggle_resolution(snapshot))
		if GamepadInput.is_confirm_event(event):
			return _with_navigation_focus(_navigation_commit_resolution(snapshot))
		if GamepadInput.is_cancel_event(event):
			return _with_navigation_focus({"consumed": true, "cancel": true})
		return _with_navigation_focus({"consumed": true})
	if event is InputEventKey:
		_clear_pointer_press_latch()
		var key_event := event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return _with_navigation_focus({"consumed": true})
		match key_event.keycode:
			KEY_LEFT, KEY_UP:
				return _with_navigation_focus({"consumed": true, "move": -1})
			KEY_RIGHT, KEY_DOWN:
				return _with_navigation_focus({"consumed": true, "move": 1})
			KEY_ENTER, KEY_KP_ENTER:
				return _with_navigation_focus(_navigation_commit_resolution(snapshot))
			KEY_SPACE, KEY_Z:
				return _with_navigation_focus(_navigation_toggle_resolution(snapshot))
			KEY_ESCAPE, KEY_X:
				return _with_navigation_focus({"consumed": true, "cancel": true})
		return _with_navigation_focus({"consumed": true})
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		var outcome_hover_index := _layout.get_outcome_medallion_index_at(
			snapshot,
			motion.position,
			view_size
		)
		var hovered_index := _layout.get_candidate_index_at(snapshot, motion.position, view_size)
		return {
			"consumed": true,
			"navigation_focus_active": false,
			"highlight_index": hovered_index,
			"outcome_hover_index": outcome_hover_index,
			"pointer_visual_state": _build_pointer_visual_state(
				snapshot,
				motion.position,
				view_size
			),
		}
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index != MOUSE_BUTTON_LEFT:
			return _with_pointer_focus({"consumed": true})
		if mouse.pressed and str(snapshot.get("phase", "")) == "reveal":
			# The result surface has no sibling pointer actions. Route an anywhere
			# left-click through the same confirm/finish entry point as Enter so
			# modal close side effects remain centralized.
			_clear_pointer_press_latch()
			return _with_pointer_focus({"consumed": true, "confirm": true})
		if not mouse.pressed:
			return _resolve_left_release(mouse.position, snapshot, view_size)
		var candidate_index := _layout.get_candidate_index_at(snapshot, mouse.position, view_size)
		if candidate_index >= 0:
			_pointer_down_candidate_index = candidate_index
			_pointer_down_action = ""
			return {
				"consumed": true,
				"navigation_focus_active": false,
				"highlight_index": candidate_index,
				"outcome_hover_index": -1,
				"pointer_visual_state": _build_pointer_visual_state(
					snapshot,
					mouse.position,
					view_size
				),
			}
		var outcome_hover_index := _layout.get_outcome_medallion_index_at(
			snapshot,
			mouse.position,
			view_size
		)
		if outcome_hover_index >= 0:
			_clear_pointer_press_latch()
			return {
				"consumed": true,
				"navigation_focus_active": false,
				"outcome_hover_index": outcome_hover_index,
				"pointer_visual_state": _build_pointer_visual_state(
					snapshot,
					mouse.position,
					view_size
				),
			}
		_pointer_down_candidate_index = -1
		_pointer_down_action = _get_enabled_action_at(
			snapshot,
			mouse.position,
			view_size
		)
		return {
			"consumed": true,
			"navigation_focus_active": false,
			"outcome_hover_index": -1,
			"pointer_visual_state": _build_pointer_visual_state(
				snapshot,
				mouse.position,
				view_size
			),
		}
	return {"consumed": true}


func _resolve_left_release(
	position: Vector2,
	snapshot: Dictionary,
	view_size: Vector2
) -> Dictionary:
	var released_candidate_index := _layout.get_candidate_index_at(
		snapshot,
		position,
		view_size
	)
	var activate_candidate_index := (
		_pointer_down_candidate_index
		if _pointer_down_candidate_index >= 0
		and _pointer_down_candidate_index == released_candidate_index
		else -1
	)
	var released_action := _get_enabled_action_at(snapshot, position, view_size)
	var activate_action := (
		_pointer_down_action
		if not _pointer_down_action.is_empty()
		and _pointer_down_action == released_action
		else ""
	)
	_clear_pointer_press_latch()
	var result := {
		"consumed": true,
		"navigation_focus_active": false,
		"outcome_hover_index": _layout.get_outcome_medallion_index_at(
			snapshot,
			position,
			view_size
		),
		"pointer_visual_state": _build_pointer_visual_state(
			snapshot,
			position,
			view_size
		),
	}
	match activate_action:
		"confirm":
			result["confirm"] = true
		"back":
			result["cancel"] = true
	if activate_candidate_index >= 0:
		result["highlight_index"] = activate_candidate_index
		result["select_index"] = activate_candidate_index
	return result


func _with_navigation_focus(result: Dictionary) -> Dictionary:
	result["navigation_focus_active"] = true
	result["pointer_visual_state"] = _empty_pointer_visual_state()
	return result


func _with_pointer_focus(result: Dictionary) -> Dictionary:
	result["navigation_focus_active"] = false
	result["pointer_visual_state"] = _empty_pointer_visual_state()
	return result


func _navigation_toggle_resolution(snapshot: Dictionary) -> Dictionary:
	if str(snapshot.get("phase", "")) == "materials":
		return {"consumed": true, "toggle_highlighted": true}
	return {"consumed": true, "confirm": true}


func _navigation_commit_resolution(snapshot: Dictionary) -> Dictionary:
	if str(snapshot.get("phase", "")) != "materials":
		return {"consumed": true, "confirm": true}
	var selected_value: Variant = snapshot.get("selected_source_ids", [])
	var selected_sources: Array = selected_value if selected_value is Array else []
	if selected_sources.size() == 2:
		return {"consumed": true, "confirm": true}
	return {"consumed": true, "blocked_reason": "requires_two_sources"}


func _build_pointer_visual_state(
	snapshot: Dictionary,
	position: Vector2,
	view_size: Vector2
) -> Dictionary:
	var hover_candidate_index := _layout.get_candidate_index_at(
		snapshot,
		position,
		view_size
	)
	var hover_action := _get_enabled_action_at(snapshot, position, view_size)
	return {
		"hover_candidate_index": hover_candidate_index,
		"pressed_candidate_index": (
			_pointer_down_candidate_index
			if hover_candidate_index == _pointer_down_candidate_index
			else -1
		),
		"hover_action": hover_action,
		"pressed_action": (
			_pointer_down_action
			if not hover_action.is_empty() and hover_action == _pointer_down_action
			else ""
		),
	}


func _empty_pointer_visual_state() -> Dictionary:
	return {
		"hover_candidate_index": -1,
		"pressed_candidate_index": -1,
		"hover_action": "",
		"pressed_action": "",
	}


func _get_enabled_action_at(
	snapshot: Dictionary,
	position: Vector2,
	view_size: Vector2
) -> String:
	var phase := str(snapshot.get("phase", ""))
	if phase not in ["materials", "confirm"]:
		return ""
	var action := _layout.get_action_at(snapshot, position, view_size)
	if action != "confirm" or phase != "materials":
		return action
	var selected_value: Variant = snapshot.get("selected_source_ids", [])
	var selected_sources: Array = selected_value if selected_value is Array else []
	return action if selected_sources.size() == 2 else ""


func _clear_pointer_press_latch() -> void:
	_pointer_down_candidate_index = -1
	_pointer_down_action = ""

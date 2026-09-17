extends RefCounted

const TowerRpgDialogueState := preload(
	"res://scripts/tower_ascent/tower_rpg_dialogue_state.gd"
)
const PortraitArt := preload("res://scripts/tower_ascent/tower_taiji_elder_portrait_art.gd")
const TowerRewardCardSpec := preload(
	"res://scripts/tower_ascent/tower_reward_card_spec.gd"
)

const PHASE_CLOSED := "closed"
const PHASE_DIALOGUE := "dialogue"
const PHASE_DECISION := "decision"
const PHASE_RESULT := "result"

const BASE_VIEW_SIZE := Vector2(760.0, 750.0)
# Feedback 14 G5: Taiji exchange cards use the same tall reward-card profile as
# the Fallen Monk offer row through TowerRewardCardSpec's shared owner.
const DIALOGUE_RECT := Rect2(86.0, 510.0, 588.0, 116.0)
const QUESTION_RECT := Rect2(126.0, 526.0, 508.0, 48.0)
const ACCEPT_RECT := Rect2(154.0, 590.0, 204.0, 48.0)
const DECLINE_RECT := Rect2(402.0, 590.0, 204.0, 48.0)
const RESULT_RECT := Rect2(86.0, 526.0, 588.0, 102.0)
const POINTER_SURFACE_SOURCE_CARD := "taiji_elder:source"
const POINTER_SURFACE_TARGET_CARD := "taiji_elder:target"
const POINTER_SURFACE_ACCEPT := "taiji_elder:accept"
const POINTER_SURFACE_DECLINE := "taiji_elder:decline"
const POINTER_SURFACE_IDS: Array[String] = [
	POINTER_SURFACE_SOURCE_CARD,
	POINTER_SURFACE_TARGET_CARD,
	POINTER_SURFACE_ACCEPT,
	POINTER_SURFACE_DECLINE,
]

var _enabled := false
var _phase := PHASE_CLOSED
var _dialogue_lines: Array[String] = []
var _dialogue_index := 0
var _speaker_name := ""
var _question := ""
var _accept_result := ""
var _decline_result := ""
var _source_card_label := ""
var _target_card_label := ""
var _result_text := ""
var _result_accepted := false
var _route_ready := false
var _confirmation_ready_pending := false
var _selection := 1
var _pressed_decision := -1
var _pressed_pointer_surface_id := ""
var _dialogue_pointer_armed := false
var _dialogue_pointer_region := -1
var _offer_snapshot: Dictionary = {}
var _rpg_dialogue: Object = TowerRpgDialogueState.new()


func configure(
	enabled: bool,
	offer_snapshot: Dictionary = {},
	dialogue_lines: Array = [],
	question: String = "",
	accept_result: String = "",
	decline_result: String = "",
	speaker_name: String = "",
	source_card_label: String = "",
	target_card_label: String = ""
) -> void:
	reset()
	_enabled = enabled
	if not _enabled:
		return
	_offer_snapshot = offer_snapshot.duplicate(true)
	_dialogue_lines.assign(_string_array(dialogue_lines))
	_speaker_name = speaker_name
	_rpg_dialogue.configure(_speaker_name, _dialogue_lines)
	_question = question
	_accept_result = accept_result
	_decline_result = decline_result
	_source_card_label = source_card_label
	_target_card_label = target_card_label
	if bool(_offer_snapshot.get("choice_committed", false)):
		begin_result(bool(_offer_snapshot.get("accepted_exchange", false)))
	else:
		_phase = PHASE_DIALOGUE


func reset() -> void:
	_enabled = false
	_phase = PHASE_CLOSED
	_dialogue_lines.clear()
	_dialogue_index = 0
	_speaker_name = ""
	_question = ""
	_accept_result = ""
	_decline_result = ""
	_source_card_label = ""
	_target_card_label = ""
	_result_text = ""
	_result_accepted = false
	_route_ready = false
	_confirmation_ready_pending = false
	_selection = 1
	_pressed_decision = -1
	_pressed_pointer_surface_id = ""
	_dialogue_pointer_armed = false
	_offer_snapshot.clear()
	_rpg_dialogue.reset()


func is_enabled() -> bool:
	return _enabled


func is_dialogue_phase() -> bool:
	return _enabled and _phase == PHASE_DIALOGUE


func is_decision_phase() -> bool:
	return _enabled and _phase == PHASE_DECISION


func is_result_phase() -> bool:
	return _enabled and _phase == PHASE_RESULT


func is_interactive_dialogue_phase() -> bool:
	return is_dialogue_phase() or is_result_phase()


func advance_dialogue() -> bool:
	if not is_dialogue_phase():
		return false
	return _advance_interactive_dialogue()


func advance_result_dialogue() -> bool:
	if not is_result_phase():
		return false
	return _advance_interactive_dialogue()


func _advance_interactive_dialogue() -> bool:
	if _phase == PHASE_DIALOGUE and _dialogue_lines.is_empty():
		_phase = PHASE_DECISION
		_confirmation_ready_pending = true
		return true
	var activation: String = str(_rpg_dialogue.activate())
	_dialogue_index = int(_rpg_dialogue.get_line_index())
	if activation in [
		TowerRpgDialogueState.ACTIVATION_SKIPPED_TYPING,
		TowerRpgDialogueState.ACTIVATION_ADVANCED_LINE,
	]:
		return true
	if activation == TowerRpgDialogueState.ACTIVATION_COMPLETED:
		if _phase == PHASE_DIALOGUE:
			_phase = PHASE_DECISION
			_confirmation_ready_pending = true
		elif _phase == PHASE_RESULT:
			_route_ready = true
		_pressed_decision = -1
		_pressed_pointer_surface_id = ""
		return true
	return false


func advance_dialogue_typing(delta: float) -> bool:
	return is_dialogue_phase() and bool(_rpg_dialogue.advance_typing(delta))


func take_confirmation_ready() -> bool:
	if not _confirmation_ready_pending:
		return false
	_confirmation_ready_pending = false
	return true


func begin_dialogue_press(
	position: Vector2,
	view_size: Vector2 = BASE_VIEW_SIZE
) -> bool:
	_dialogue_pointer_region = int(_rpg_dialogue.get_pointer_region(position, view_size, _dialogue_reserved_rects(view_size)))
	_dialogue_pointer_armed = is_interactive_dialogue_phase() and _dialogue_pointer_region >= 0
	return _dialogue_pointer_armed


func release_dialogue_press(
	position: Vector2,
	view_size: Vector2 = BASE_VIEW_SIZE
) -> bool:
	var activated: bool = bool(
		is_interactive_dialogue_phase()
		and _dialogue_pointer_armed
		and _dialogue_pointer_region == int(_rpg_dialogue.get_pointer_region(position, view_size, _dialogue_reserved_rects(view_size)))
	)
	_dialogue_pointer_armed = false
	return activated


func _dialogue_reserved_rects(view_size: Vector2) -> Array[Rect2]:
	# Exchange cards and the accept/decline buttons only take pointer input in
	# the decision phase. During dialogue and result copy they are inert, and
	# reserving them would make the lower half of the dialogue box dead.
	if not is_decision_phase():
		var empty_rects: Array[Rect2] = []
		return empty_rects
	var rects := TowerRewardCardSpec.build_node_row_rects(view_size, 2)
	rects.append(_scale_rect(ACCEPT_RECT, view_size))
	rects.append(_scale_rect(DECLINE_RECT, view_size))
	return rects


func move_selection(direction: int) -> bool:
	if not is_decision_phase() or direction == 0:
		return false
	var next_selection := 0 if _selection == 1 else 1
	var changed := next_selection != _selection
	_selection = next_selection
	_pressed_decision = -1
	_pressed_pointer_surface_id = ""
	return changed


func get_selected_action_id() -> String:
	if not is_decision_phase():
		return ""
	return "taiji_elder:accept" if _selection == 0 else "taiji_elder:decline"


func begin_pointer_press(position: Vector2, view_size: Vector2 = BASE_VIEW_SIZE) -> bool:
	_pressed_pointer_surface_id = get_pointer_surface_id_at(position, view_size)
	match _pressed_pointer_surface_id:
		POINTER_SURFACE_ACCEPT:
			_pressed_decision = 0
		POINTER_SURFACE_DECLINE:
			_pressed_decision = 1
		_:
			_pressed_decision = -1
	return not _pressed_pointer_surface_id.is_empty()


func release_pointer_press(position: Vector2, view_size: Vector2 = BASE_VIEW_SIZE) -> String:
	var pressed_surface_id := _pressed_pointer_surface_id
	_pressed_pointer_surface_id = ""
	if not is_decision_phase():
		_pressed_decision = -1
		return ""
	# Exchange cards are inspectable press surfaces, never transaction actions.
	# Dragging a card press onto a decision button must remain a mutation-free no-op.
	if pressed_surface_id in [POINTER_SURFACE_SOURCE_CARD, POINTER_SURFACE_TARGET_CARD]:
		_pressed_decision = -1
		return ""
	var release_surface_id := get_pointer_surface_id_at(position, view_size)
	var release_index := _decision_index_at(position, view_size)
	var activated := (
		release_index >= 0
		and release_index == _pressed_decision
		and release_surface_id == pressed_surface_id
	)
	_pressed_decision = -1
	if not activated:
		return ""
	_selection = release_index
	return get_selected_action_id()


func cancel_pointer_press() -> void:
	_pressed_decision = -1
	_pressed_pointer_surface_id = ""
	_dialogue_pointer_armed = false


func begin_result(accepted_exchange: bool) -> bool:
	if not _enabled:
		return false
	var copy := _accept_result if accepted_exchange else _decline_result
	if copy.is_empty():
		return false
	_phase = PHASE_RESULT
	_result_accepted = accepted_exchange
	_result_text = copy
	_route_ready = false
	_confirmation_ready_pending = false
	_pressed_decision = -1
	_pressed_pointer_surface_id = ""
	_dialogue_pointer_armed = false
	_offer_snapshot["choice_committed"] = true
	_offer_snapshot["accepted_exchange"] = accepted_exchange
	_rpg_dialogue.configure(_speaker_name, [_result_text])
	_dialogue_index = 0
	return true


func advance_result_typing(delta: float) -> bool:
	if not is_result_phase() or _route_ready:
		return false
	return bool(_rpg_dialogue.advance_typing(delta))


func take_route_ready() -> bool:
	if not _route_ready:
		return false
	_route_ready = false
	return true


func get_action_rects(actions: Array, view_size: Vector2 = BASE_VIEW_SIZE) -> Array[Rect2]:
	var result: Array[Rect2] = []
	for action_value in actions:
		var rect := Rect2()
		if is_decision_phase() and action_value is Dictionary:
			match str((action_value as Dictionary).get("id", "")):
				"taiji_elder:accept":
					rect = _scale_rect(ACCEPT_RECT, view_size)
				"taiji_elder:decline":
					rect = _scale_rect(DECLINE_RECT, view_size)
		result.append(rect)
	return result


func get_pointer_surface_id_at(
	position: Vector2,
	view_size: Vector2 = BASE_VIEW_SIZE
) -> String:
	if not is_decision_phase():
		return ""
	var reward_card_rects := TowerRewardCardSpec.build_node_row_rects(view_size, 2)
	if reward_card_rects.size() >= 1 and reward_card_rects[0].has_point(position):
		return POINTER_SURFACE_SOURCE_CARD
	if reward_card_rects.size() >= 2 and reward_card_rects[1].has_point(position):
		return POINTER_SURFACE_TARGET_CARD
	if _scale_rect(ACCEPT_RECT, view_size).has_point(position):
		return POINTER_SURFACE_ACCEPT
	if _scale_rect(DECLINE_RECT, view_size).has_point(position):
		return POINTER_SURFACE_DECLINE
	return ""


func get_pressed_pointer_surface_id() -> String:
	return _pressed_pointer_surface_id


func build_visual_model(actions: Array, view_size: Vector2 = BASE_VIEW_SIZE) -> Dictionary:
	if not _enabled:
		return {}
	var current_dialogue := ""
	if is_dialogue_phase() and _dialogue_index < _dialogue_lines.size():
		current_dialogue = _dialogue_lines[_dialogue_index]
	var rpg_dialogue_model: Dictionary = (
		_rpg_dialogue.build_visual_model(view_size)
		if is_interactive_dialogue_phase()
		else {}
	)
	var reward_card_rects := TowerRewardCardSpec.build_node_row_rects(view_size, 2)
	var source_card_rect := (
		reward_card_rects[0] as Rect2
		if reward_card_rects.size() >= 1
		else Rect2()
	)
	var target_card_rect := (
		reward_card_rects[1] as Rect2
		if reward_card_rects.size() >= 2
		else Rect2()
	)
	var result := _offer_snapshot.duplicate(true)
	result.merge({
		"enabled": true,
		"phase": _phase,
		"dialogue_index": _dialogue_index,
		"dialogue_lines": _dialogue_lines.duplicate(),
		"portrait_pose": PortraitArt.pose_for_state(_phase, _dialogue_index, _result_accepted),
		"current_dialogue": current_dialogue,
		"visible_dialogue": str(rpg_dialogue_model.get("visible_text", "")),
		"rpg_dialogue": rpg_dialogue_model,
		"question": _question,
		"source_card_label": _source_card_label,
		"target_card_label": _target_card_label,
		"result_text": _result_text,
		"result_accepted": _result_accepted,
		"route_ready": _route_ready,
		"selection": _selection,
		"pressed_decision": _pressed_decision,
		"pressed_pointer_surface_id": _pressed_pointer_surface_id,
		"dialogue_pointer_armed": _dialogue_pointer_armed,
		"canonical_reward_card_spec": true,
		"source_card_rect": source_card_rect,
		"target_card_rect": target_card_rect,
		"dialogue_rect": rpg_dialogue_model.get(
			"dialogue_box_rect",
			_scale_rect(DIALOGUE_RECT, view_size)
		),
		"question_rect": _scale_rect(QUESTION_RECT, view_size),
		"accept_rect": _scale_rect(ACCEPT_RECT, view_size),
		"decline_rect": _scale_rect(DECLINE_RECT, view_size),
		"result_rect": _scale_rect(RESULT_RECT, view_size),
		"action_rects": get_action_rects(actions, view_size),
	}, true)
	return result


func get_debug_state() -> Dictionary:
	return {
		"enabled": _enabled,
		"phase": _phase,
		"dialogue_index": _dialogue_index,
		"selection": _selection,
		"pressed_pointer_surface_id": _pressed_pointer_surface_id,
		"result_accepted": _result_accepted,
		"route_ready": _route_ready,
		"confirmation_ready_pending": _confirmation_ready_pending,
		"typing": _rpg_dialogue.is_typing(),
		"visible_character_count": _rpg_dialogue.visible_character_count(),
	}


func export_state() -> Dictionary:
	if not _enabled:
		return {}
	return {
		"phase": _phase,
		"dialogue_index": _dialogue_index,
		"rpg_dialogue_state": _rpg_dialogue.export_state(),
		"selection": _selection,
		"result_accepted": _result_accepted,
		"route_ready": _route_ready,
		"rpg_dialogue_scope": _phase if is_interactive_dialogue_phase() else "",
	}


func restore_state(value: Variant) -> bool:
	if not _enabled or not (value is Dictionary):
		return false
	var state := value as Dictionary
	var restored_phase := str(state.get("phase", PHASE_DIALOGUE))
	if restored_phase not in [PHASE_DIALOGUE, PHASE_DECISION, PHASE_RESULT]:
		return false
	var choice_committed := bool(_offer_snapshot.get("choice_committed", false))
	if (restored_phase == PHASE_RESULT) != choice_committed:
		return false
	_phase = restored_phase
	_dialogue_index = clampi(
		int(state.get("dialogue_index", 0)),
		0,
		maxi(0, _dialogue_lines.size() - 1)
	)
	var stored_dialogue_scope := str(state.get("rpg_dialogue_scope", ""))
	var can_restore_exact_dialogue := stored_dialogue_scope == restored_phase or (
		stored_dialogue_scope.is_empty() and restored_phase == PHASE_DIALOGUE
	)
	if state.has("rpg_dialogue_state") and can_restore_exact_dialogue:
		if not _rpg_dialogue.restore_state(state.get("rpg_dialogue_state", {})):
			return false
	else:
		# Pre-V2 result saves stored the completed intro typewriter while their
		# result copy advanced by timer. Restore the selected result fully revealed.
		_rpg_dialogue.restore_legacy_line(_dialogue_index, true)
	_dialogue_index = int(_rpg_dialogue.get_line_index())
	_selection = clampi(int(state.get("selection", 1)), 0, 1)
	_result_accepted = bool(state.get(
		"result_accepted",
		_offer_snapshot.get("accepted_exchange", false)
	))
	_result_text = (
		(_accept_result if _result_accepted else _decline_result)
		if restored_phase == PHASE_RESULT
		else ""
	)
	_route_ready = bool(state.get("route_ready", false)) if restored_phase == PHASE_RESULT else false
	_confirmation_ready_pending = false
	_pressed_decision = -1
	_pressed_pointer_surface_id = ""
	_dialogue_pointer_armed = false
	return true


func _decision_index_at(position: Vector2, view_size: Vector2) -> int:
	if _scale_rect(ACCEPT_RECT, view_size).has_point(position):
		return 0
	if _scale_rect(DECLINE_RECT, view_size).has_point(position):
		return 1
	return -1


func _scale_rect(rect: Rect2, view_size: Vector2) -> Rect2:
	var safe_size := Vector2(maxf(1.0, view_size.x), maxf(1.0, view_size.y))
	var scale_value := minf(
		safe_size.x / BASE_VIEW_SIZE.x,
		safe_size.y / BASE_VIEW_SIZE.y
	)
	var offset := (safe_size - BASE_VIEW_SIZE * scale_value) * 0.5
	return Rect2(offset + rect.position * scale_value, rect.size * scale_value)


func _string_array(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if value is Array:
		for line_value in value as Array:
			result.append(str(line_value))
	return result

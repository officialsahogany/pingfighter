extends RefCounted

const TowerScriptedEventCatalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")

const TowerRpgDialogueState := preload(
	"res://scripts/tower_ascent/tower_rpg_dialogue_state.gd"
)

const PHASE_CLOSED := "closed"
const PHASE_INTRO := "intro"
const PHASE_DECISION := "decision"
const PHASE_REPLY := "reply"
const PHASE_RESULT := "result"
const PHASE_COMPLETED := "completed"

const BASE_VIEW_SIZE := Vector2(760.0, 750.0)
const PORTRAIT_RECT := Rect2(42.0, 118.0, 220.0, 354.0)
# A large upper-body portrait continues behind the shared dialogue, like Taiji.
const SANJEOK_SCENE_PORTRAIT_RECT := Rect2(-52.0, 35.0, 572.0, 715.0)
const NAMEPLATE_RECT := Rect2(52.0, 430.0, 200.0, 42.0)
const QUESTION_RECT := Rect2(286.0, 208.0, 420.0, 112.0)
const OPTION_LEFT_RECT := Rect2(286.0, 342.0, 196.0, 62.0)
const OPTION_RIGHT_RECT := Rect2(510.0, 342.0, 196.0, 62.0)
const FINAL_CARD_RECT := Rect2(334.0, 126.0, 324.0, 286.0)
const FINAL_QUESTION_RECT := Rect2(286.0, 432.0, 420.0, 72.0)
const FINAL_OPTION_LEFT_RECT := Rect2(286.0, 526.0, 196.0, 62.0)
const FINAL_OPTION_RIGHT_RECT := Rect2(510.0, 526.0, 196.0, 62.0)

var _enabled := false
var _phase := PHASE_CLOSED
var _snapshot: Dictionary = {}
var _speaker := ""
var _title := ""
var _description := ""
var _question := ""
var _context_line := ""
var _dialogue_scope := ""
var _active_dialogue_lines: Array = []
var _active_portrait_pose := ""
var _dialogue_start_portrait_pose := ""
var _route_ready := false
var _dialogue_pointer_armed := false
var _dialogue_pointer_region := -1
# One shared typewriter instance is reconfigured for intro, reply, and result.
var _rpg_dialogue: Object = TowerRpgDialogueState.new()


func configure(enabled: bool, modal_snapshot: Dictionary = {}) -> void:
	reset()
	_enabled = enabled and not modal_snapshot.is_empty()
	if not _enabled:
		return
	_apply_snapshot(modal_snapshot)
	_active_portrait_pose = _snapshot_portrait_pose()
	if bool(_snapshot.get("completed", false)) or bool(_snapshot.get("combat_route_pending", false)):
		_phase = PHASE_COMPLETED
		_route_ready = true
		return
	var intro_value: Variant = _snapshot.get("intro_lines", [])
	var intro_lines := _dialogue_array(intro_value)
	if intro_lines.is_empty():
		_phase = PHASE_DECISION
		return
	_phase = PHASE_INTRO
	_dialogue_scope = PHASE_INTRO
	_active_dialogue_lines.assign(intro_lines)
	_dialogue_start_portrait_pose = _active_portrait_pose
	_rpg_dialogue.configure(_speaker, intro_lines, _dialogue_start_portrait_pose)


func reset() -> void:
	_enabled = false
	_phase = PHASE_CLOSED
	_snapshot.clear()
	_speaker = ""
	_title = ""
	_description = ""
	_question = ""
	_context_line = ""
	_dialogue_scope = ""
	_active_dialogue_lines.clear()
	_active_portrait_pose = ""
	_dialogue_start_portrait_pose = ""
	_route_ready = false
	_dialogue_pointer_armed = false
	_rpg_dialogue.reset()


func is_enabled() -> bool:
	return _enabled


func is_dialogue_phase() -> bool:
	return _enabled and _phase in [PHASE_INTRO, PHASE_REPLY, PHASE_RESULT]


func is_decision_phase() -> bool:
	return _enabled and _phase == PHASE_DECISION


func is_completed_phase() -> bool:
	return _enabled and _phase == PHASE_COMPLETED


func advance_dialogue_typing(delta: float) -> bool:
	return is_dialogue_phase() and bool(_rpg_dialogue.advance_typing(delta))


func activate_dialogue() -> String:
	if not is_dialogue_phase():
		return TowerRpgDialogueState.ACTIVATION_NONE
	var activation := str(_rpg_dialogue.activate())
	_active_portrait_pose = _rpg_dialogue.get_portrait_pose()
	if activation != TowerRpgDialogueState.ACTIVATION_COMPLETED:
		return activation
	match _phase:
		PHASE_INTRO, PHASE_REPLY:
			_phase = PHASE_DECISION
			_dialogue_scope = ""
		PHASE_RESULT:
			_phase = PHASE_COMPLETED
			_dialogue_scope = ""
			_route_ready = true
	return activation


func begin_dialogue_press(position: Vector2, view_size: Vector2 = BASE_VIEW_SIZE) -> bool:
	_dialogue_pointer_region = int(_rpg_dialogue.get_pointer_region(position, view_size, _dialogue_reserved_rects(view_size)))
	_dialogue_pointer_armed = is_dialogue_phase() and _dialogue_pointer_region >= 0
	return _dialogue_pointer_armed


func release_dialogue_press(position: Vector2, view_size: Vector2 = BASE_VIEW_SIZE) -> bool:
	var activated: bool = (
		is_dialogue_phase()
		and _dialogue_pointer_armed
		and _dialogue_pointer_region == int(_rpg_dialogue.get_pointer_region(position, view_size, _dialogue_reserved_rects(view_size)))
	)
	_dialogue_pointer_armed = false
	return activated


func _dialogue_reserved_rects(view_size: Vector2) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	# The option buttons exist only in the decision phase; get_action_rects()
	# hands back empty rects otherwise. Reserving them while intro/reply/result
	# copy is on screen would leave invisible dead zones over the screen centre
	# and, in the __final__ layout, inside the dialogue box itself.
	if not is_decision_phase():
		return rects
	var final_offer := str(_snapshot.get("phase_id", "")) == "__final__"
	rects.append(
		_scale_rect(FINAL_OPTION_LEFT_RECT if final_offer else OPTION_LEFT_RECT, view_size)
	)
	rects.append(
		_scale_rect(FINAL_OPTION_RIGHT_RECT if final_offer else OPTION_RIGHT_RECT, view_size)
	)
	if final_offer:
		rects.append(_scale_rect(FINAL_CARD_RECT, view_size))
	return rects


func begin_action_result(result: Dictionary, modal_snapshot: Dictionary) -> bool:
	if not _enabled or (
		not bool(result.get("accepted", false))
		and _dialogue_array(result.get("presentation_lines", [])).is_empty()
	):
		return false
	var prior_snapshot_pose := _snapshot_portrait_pose()
	var carried_portrait_pose := _current_portrait_pose()
	_apply_snapshot(modal_snapshot)
	var next_snapshot_pose := _snapshot_portrait_pose()
	_active_portrait_pose = (
		next_snapshot_pose
		if next_snapshot_pose != prior_snapshot_pose
		else carried_portrait_pose
	)
	var presentation_effect := _dictionary(result.get("presentation_effect", {}))
	if presentation_effect.has("portrait_pose"):
		_active_portrait_pose = str(presentation_effect.get("portrait_pose", ""))
	var lines := _dialogue_array(result.get("presentation_lines", []))
	var final_result := bool(_snapshot.get("completed", false)) or bool(_snapshot.get("combat_route_pending", false))
	if lines.is_empty():
		_phase = PHASE_COMPLETED if final_result else PHASE_DECISION
		_route_ready = final_result
		_dialogue_scope = ""
		return true
	_phase = PHASE_RESULT if final_result else PHASE_REPLY
	_dialogue_scope = _phase
	_active_dialogue_lines.assign(lines)
	_route_ready = false
	_dialogue_pointer_armed = false
	_dialogue_start_portrait_pose = _active_portrait_pose
	_rpg_dialogue.configure(_speaker, lines, _dialogue_start_portrait_pose)
	return true


func take_route_ready() -> bool:
	if not _route_ready:
		return false
	_route_ready = false
	return true


func get_action_rects(actions: Array, view_size: Vector2 = BASE_VIEW_SIZE) -> Array[Rect2]:
	var result: Array[Rect2] = []
	var final_offer := str(_snapshot.get("phase_id", "")) == "__final__"
	for index in range(actions.size()):
		var rect := Rect2()
		if is_decision_phase():
			if index == 0:
				rect = _scale_rect(
					FINAL_OPTION_LEFT_RECT if final_offer else OPTION_LEFT_RECT,
					view_size
				)
			elif index == 1:
				rect = _scale_rect(
					FINAL_OPTION_RIGHT_RECT if final_offer else OPTION_RIGHT_RECT,
					view_size
				)
		result.append(rect)
	return result


func build_visual_model(
	actions: Array,
	selected_index: int,
	view_size: Vector2 = BASE_VIEW_SIZE
) -> Dictionary:
	if not _enabled:
		return {}
	var dialogue_model: Dictionary = (
		_rpg_dialogue.build_visual_model(view_size)
		if is_dialogue_phase()
		else {}
	)
	var presentation := _dictionary(_snapshot.get("presentation", {}))
	var scene_portrait := TowerScriptedEventCatalog.is_scene_portrait_kind(str(presentation.get("portrait_kind", "generic_npc")))
	var current_speaker := str(dialogue_model.get("speaker_name", _speaker))
	var current_style := str(dialogue_model.get("style", "normal"))
	var current_portrait_pose := str(
		dialogue_model.get("portrait_pose", _active_portrait_pose)
	)
	return {
		"enabled": true,
		"phase": _phase,
		"dialogue_scope": _dialogue_scope,
		"descriptor_id": str(_snapshot.get("descriptor_id", "")),
		"speaker": current_speaker,
		"dialogue_style": current_style,
		"title": _title,
		"description": _description,
		"question": _question,
		"context_line": _context_line,
		"rpg_dialogue": dialogue_model,
		"actions": actions.duplicate(true),
		"selected_index": selected_index,
		"final_offer": str(_snapshot.get("phase_id", "")) == "__final__",
		"route_ready": _route_ready,
		"portrait_kind": str(presentation.get("portrait_kind", "generic_npc")),
		"portrait_pose": current_portrait_pose,
		"card_title": str(presentation.get("card_title", "")),
		"card_description": str(presentation.get("card_description", "")),
		"portrait_rect": _scale_rect(
			SANJEOK_SCENE_PORTRAIT_RECT if scene_portrait else PORTRAIT_RECT, view_size
		),
		# The shared dialogue chrome owns the only speaker nameplate.
		"nameplate_rect": Rect2() if scene_portrait else _scale_rect(NAMEPLATE_RECT, view_size),
		"question_rect": _scale_rect(
			FINAL_QUESTION_RECT
			if str(_snapshot.get("phase_id", "")) == "__final__"
			else QUESTION_RECT,
			view_size
		),
		"final_card_rect": _scale_rect(FINAL_CARD_RECT, view_size),
		"action_rects": get_action_rects(actions, view_size),
	}


func get_debug_state() -> Dictionary:
	return {
		"enabled": _enabled,
		"phase": _phase,
		"descriptor_id": str(_snapshot.get("descriptor_id", "")),
		"phase_id": str(_snapshot.get("phase_id", "")),
		"typing": _rpg_dialogue.is_typing(),
		"visible_character_count": _rpg_dialogue.visible_character_count(),
		"route_ready": _route_ready,
		"speaker": _current_speaker(),
		"dialogue_style": _current_style(),
		"portrait_pose": _current_portrait_pose(),
	}


func export_state() -> Dictionary:
	if not _enabled:
		return {}
	return {
		"phase": _phase,
		"dialogue_scope": _dialogue_scope,
		"rpg_dialogue_state": _rpg_dialogue.export_state(),
		"dialogue_lines": _rpg_dialogue.get_normalized_lines(),
		"route_ready": _route_ready,
	}


func restore_state(value: Variant) -> bool:
	if not _enabled or not (value is Dictionary):
		return false
	var state := value as Dictionary
	var restored_phase := str(state.get("phase", ""))
	if restored_phase not in [
		PHASE_INTRO,
		PHASE_DECISION,
		PHASE_REPLY,
		PHASE_RESULT,
		PHASE_COMPLETED,
	]:
		return false
	var dialogue_scope := str(state.get("dialogue_scope", ""))
	if restored_phase in [PHASE_INTRO, PHASE_REPLY, PHASE_RESULT]:
		if dialogue_scope != restored_phase:
			return false
		var restored_lines := _dialogue_array(state.get("dialogue_lines", []))
		if restored_lines.is_empty():
			return false
		_active_dialogue_lines.assign(restored_lines)
		_dialogue_start_portrait_pose = _snapshot_portrait_pose()
		_rpg_dialogue.configure(
			_speaker,
			_active_dialogue_lines,
			_dialogue_start_portrait_pose
		)
		if not _rpg_dialogue.restore_state(state.get("rpg_dialogue_state", {})):
			return false
		_active_portrait_pose = _rpg_dialogue.get_portrait_pose()
	else:
		dialogue_scope = ""
		var saved_lines := _dialogue_array(state.get("dialogue_lines", []))
		if not saved_lines.is_empty():
			_rpg_dialogue.configure(_speaker, saved_lines, _snapshot_portrait_pose())
			if not _rpg_dialogue.restore_state(state.get("rpg_dialogue_state", {})):
				return false
			_active_portrait_pose = _rpg_dialogue.get_portrait_pose()
		else:
			_active_portrait_pose = _snapshot_portrait_pose()
	_phase = restored_phase
	_dialogue_scope = dialogue_scope
	_route_ready = bool(state.get("route_ready", false)) if restored_phase == PHASE_COMPLETED else false
	_dialogue_pointer_armed = false
	return true


func _apply_snapshot(modal_snapshot: Dictionary) -> void:
	_snapshot = modal_snapshot.duplicate(true)
	_speaker = str(_snapshot.get("speaker", ""))
	_title = str(_snapshot.get("title", ""))
	_description = str(_snapshot.get("description", ""))
	_question = str(_snapshot.get("question", ""))
	_context_line = str(_snapshot.get("context_line", ""))


func _scale_rect(rect: Rect2, view_size: Vector2) -> Rect2:
	var safe_size := Vector2(maxf(1.0, view_size.x), maxf(1.0, view_size.y))
	var scale_value := minf(safe_size.x / BASE_VIEW_SIZE.x, safe_size.y / BASE_VIEW_SIZE.y)
	var offset := (safe_size - BASE_VIEW_SIZE * scale_value) * 0.5
	return Rect2(offset + rect.position * scale_value, rect.size * scale_value)


func _dialogue_array(value: Variant) -> Array:
	var result: Array = []
	if value is Array:
		for line_value: Variant in value as Array:
			if line_value is Dictionary:
				var structured_line := (line_value as Dictionary).duplicate(true)
				if not str(structured_line.get("text", "")).is_empty():
					result.append(structured_line)
			else:
				var legacy_line := str(line_value)
				if not legacy_line.is_empty():
					result.append(legacy_line)
	return result


func _snapshot_portrait_pose() -> String:
	return str(_dictionary(_snapshot.get("presentation", {})).get("portrait_pose", "neutral"))


func _current_speaker() -> String:
	return _rpg_dialogue.get_speaker_name() if is_dialogue_phase() else _speaker


func _current_style() -> String:
	return _rpg_dialogue.get_style() if is_dialogue_phase() else "normal"


func _current_portrait_pose() -> String:
	return (
		_rpg_dialogue.get_portrait_pose()
		if is_dialogue_phase()
		else _active_portrait_pose
	)


func _dictionary(value: Variant) -> Dictionary:
	return (value as Dictionary).duplicate(true) if value is Dictionary else {}

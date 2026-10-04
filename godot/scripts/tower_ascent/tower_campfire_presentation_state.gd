extends RefCounted

const TowerRpgDialogueState := preload(
	"res://scripts/tower_ascent/tower_rpg_dialogue_state.gd"
)

const PHASE_CLOSED := "closed"
const PHASE_DORMANT := "dormant"
const PHASE_INTRO := "intro"
const PHASE_MENU := "menu"
const PHASE_RESULT := "result"

const BASE_VIEW_SIZE := Vector2(760.0, 750.0)
const FIRE_RECT := Rect2(294.0, 232.0, 172.0, 172.0)
const CHOICE_RECTS := [
	Rect2(132.0, 458.0, 496.0, 52.0),
	Rect2(132.0, 522.0, 496.0, 52.0),
	Rect2(132.0, 586.0, 496.0, 52.0),
]
const IGNITION_STAGE_DORMANT := "dormant"
const IGNITION_STAGE_GATHER := "gather"
const IGNITION_STAGE_BLOOM := "bloom"
const IGNITION_STAGE_LOOP := "loop"
const IGNITION_GATHER_SEC := 0.72
const IGNITION_BLOOM_SEC := 0.36
const IGNITION_TOTAL_SEC := IGNITION_GATHER_SEC + IGNITION_BLOOM_SEC
const FLAME_FRAME_INTERVAL_SEC := 0.08
const FLAME_FRAME_COUNT := 16
const FLAME_LOOP_DURATION_SEC := FLAME_FRAME_INTERVAL_SEC * float(FLAME_FRAME_COUNT)
# The click autosaves at elapsed 0, so a resumed run replays the gather from its start.
# Only that restore (within three 60 Hz ticks) replays the wisp merge from its beginning.
const IGNITION_MERGE_REPLAY_MAX_SEC := 0.05

var _enabled := false
var _phase := PHASE_CLOSED
var _intro_lines: Array[String] = []
var _result_lines: Array[String] = []
var _dialogue_index := 0
var _elapsed_sec := 0.0
var _ignition_elapsed_sec := 0.0
var _result_action_id := ""
var _fire_hovered := false
var _fire_pressed := false
var _dialogue_pointer_armed := false
var _dialogue_pointer_region := -1
var _route_ready := false
var _rpg_dialogue: Object = TowerRpgDialogueState.new()
# Ignition sound: the click plays the wisp merge and the first tick that draws the
# flame (the bloom-stage predicate) plays the catch. A restored ignition replays
# its sound only when its gather replays, and leaving the node fades either cue.
var _audio: Object = null
var _ignite_cue_pending := false
var _merge_replay_pending := false
var _ignition_cues_started := false


func configure(
	enabled: bool,
	intro_lines: Array = [],
	restored_action_id: String = "",
	restored_result_lines: Array = [],
	audio: Object = null
) -> void:
	reset()
	_enabled = enabled
	if not _enabled:
		return
	_audio = audio
	_intro_lines = _string_array(intro_lines)
	_configure_intro_monologue()
	_phase = PHASE_DORMANT
	var restored_id := restored_action_id.strip_edges()
	var restored_lines := _string_array(restored_result_lines)
	if not restored_id.is_empty() and not restored_lines.is_empty():
		_result_action_id = restored_id
		_result_lines = restored_lines
		_phase = PHASE_RESULT
		_ignition_elapsed_sec = IGNITION_TOTAL_SEC
		_configure_result_dialogue()


func reset() -> void:
	_stop_ignition_cues()
	_audio = null
	_ignite_cue_pending = false
	_merge_replay_pending = false
	_enabled = false
	_phase = PHASE_CLOSED
	_intro_lines.clear()
	_result_lines.clear()
	_dialogue_index = 0
	_elapsed_sec = 0.0
	_ignition_elapsed_sec = 0.0
	_result_action_id = ""
	_fire_hovered = false
	_fire_pressed = false
	_dialogue_pointer_armed = false
	_route_ready = false
	_rpg_dialogue.reset()


func is_enabled() -> bool:
	return _enabled


func is_ignition_phase() -> bool:
	return _enabled and _phase == PHASE_DORMANT


func is_menu_phase() -> bool:
	return _enabled and _phase == PHASE_MENU


func is_sequence_input_locked() -> bool:
	return _enabled and _phase in [PHASE_INTRO, PHASE_RESULT]


func is_dialogue_phase() -> bool:
	return is_intro_dialogue_phase() or is_result_dialogue_phase()


func is_intro_dialogue_phase() -> bool:
	return (
		_enabled
		and _phase == PHASE_INTRO
		and not _intro_lines.is_empty()
	)


func is_result_dialogue_phase() -> bool:
	return (
		_enabled
		and _phase == PHASE_RESULT
		and not _result_lines.is_empty()
	)


func ignite() -> bool:
	if not is_ignition_phase():
		return false
	_fire_pressed = false
	_fire_hovered = false
	_dialogue_pointer_armed = false
	_dialogue_index = 0
	_elapsed_sec = 0.0
	_ignition_elapsed_sec = 0.0
	_phase = PHASE_INTRO if not _intro_lines.is_empty() else PHASE_MENU
	if _phase == PHASE_INTRO:
		_configure_intro_monologue()
	_ignite_cue_pending = true
	_ignition_cues_started = true
	_play_audio("play_tower_campfire_wisp_merge")
	return true


func begin_result(action_id: String, lines: Array) -> bool:
	var normalized_action_id := action_id.strip_edges()
	var normalized_lines := _string_array(lines)
	if (
		not _enabled
		or normalized_action_id.is_empty()
		or normalized_lines.is_empty()
	):
		return false
	_result_action_id = normalized_action_id
	_result_lines = normalized_lines
	_dialogue_index = 0
	_elapsed_sec = 0.0
	_ignition_elapsed_sec = maxf(_ignition_elapsed_sec, IGNITION_TOTAL_SEC)
	_phase = PHASE_RESULT
	_fire_hovered = false
	_fire_pressed = false
	_route_ready = false
	_dialogue_pointer_armed = false
	_configure_result_dialogue()
	return true


func advance_intro_dialogue() -> bool:
	if not is_intro_dialogue_phase():
		return false
	return _advance_dialogue()


func advance_result_dialogue() -> bool:
	if not is_result_dialogue_phase():
		return false
	return _advance_dialogue()


func _advance_dialogue() -> bool:
	var activation: String = str(_rpg_dialogue.activate())
	_dialogue_index = int(_rpg_dialogue.get_line_index())
	if activation in [
		TowerRpgDialogueState.ACTIVATION_SKIPPED_TYPING,
		TowerRpgDialogueState.ACTIVATION_ADVANCED_LINE,
	]:
		return true
	if activation == TowerRpgDialogueState.ACTIVATION_COMPLETED:
		if _phase == PHASE_INTRO:
			_phase = PHASE_MENU
			_dialogue_index = 0
			_elapsed_sec = 0.0
		elif _phase == PHASE_RESULT:
			_route_ready = true
		_dialogue_pointer_armed = false
		return true
	return false


func begin_dialogue_press(
	position: Vector2,
	view_size: Vector2 = BASE_VIEW_SIZE
) -> bool:
	_dialogue_pointer_region = int(_rpg_dialogue.get_pointer_region(position, view_size, _dialogue_reserved_rects(view_size)))
	_dialogue_pointer_armed = is_dialogue_phase() and _dialogue_pointer_region >= 0
	return _dialogue_pointer_armed


func release_dialogue_press(
	position: Vector2,
	view_size: Vector2 = BASE_VIEW_SIZE
) -> bool:
	var activated: bool = bool(
		is_dialogue_phase()
		and _dialogue_pointer_armed
		and _dialogue_pointer_region == int(_rpg_dialogue.get_pointer_region(position, view_size, _dialogue_reserved_rects(view_size)))
	)
	_dialogue_pointer_armed = false
	return activated


func _dialogue_reserved_rects(view_size: Vector2) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	# The rest choices are drawn and clickable only in the menu phase. Two of
	# the three CHOICE_RECTS sit inside the dialogue box, so reserving them
	# during intro/result monologue would swallow clicks on the text itself.
	if not is_menu_phase():
		return rects
	for rect in CHOICE_RECTS:
		rects.append(_scale_rect(rect, view_size))
	return rects


func advance(delta: float) -> bool:
	if not _enabled:
		return false
	var safe_delta := minf(0.5, maxf(0.0, delta))
	var changed := false
	if _phase not in [PHASE_CLOSED, PHASE_DORMANT] and safe_delta > 0.0:
		if _merge_replay_pending:
			# Restores happen behind the loading cover; the gather replays from this tick.
			_merge_replay_pending = false
			_ignition_cues_started = true
			_play_audio("play_tower_campfire_wisp_merge")
		_ignition_elapsed_sec += safe_delta
		if _ignite_cue_pending and _ignition_elapsed_sec >= IGNITION_GATHER_SEC:
			_ignite_cue_pending = false
			_ignition_cues_started = true
			_play_audio("play_tower_campfire_ignite")
		if _ignition_elapsed_sec >= IGNITION_TOTAL_SEC + FLAME_LOOP_DURATION_SEC:
			_ignition_elapsed_sec = IGNITION_TOTAL_SEC + fposmod(
				_ignition_elapsed_sec - IGNITION_TOTAL_SEC,
				FLAME_LOOP_DURATION_SEC
			)
		changed = true
	if is_dialogue_phase():
		_elapsed_sec += safe_delta
		changed = bool(_rpg_dialogue.advance_typing(delta)) or changed
	return changed


func take_route_ready() -> bool:
	if not _route_ready:
		return false
	_route_ready = false
	return true


func update_fire_hover(position: Vector2, view_size: Vector2 = BASE_VIEW_SIZE) -> bool:
	if not is_ignition_phase():
		return false
	var next_hovered := get_fire_rect(view_size).has_point(position)
	var changed := next_hovered != _fire_hovered
	_fire_hovered = next_hovered
	return changed


func begin_fire_press(position: Vector2, view_size: Vector2 = BASE_VIEW_SIZE) -> bool:
	if not is_ignition_phase():
		return false
	_fire_pressed = get_fire_rect(view_size).has_point(position)
	return _fire_pressed


func release_fire_press(position: Vector2, view_size: Vector2 = BASE_VIEW_SIZE) -> bool:
	if not is_ignition_phase():
		_fire_pressed = false
		return false
	var activated := _fire_pressed and get_fire_rect(view_size).has_point(position)
	_fire_pressed = false
	return activated


func cancel_pointer_press() -> void:
	_fire_pressed = false
	_dialogue_pointer_armed = false


func get_fire_rect(view_size: Vector2 = BASE_VIEW_SIZE) -> Rect2:
	return _scale_rect(FIRE_RECT, view_size)


func get_action_rects(actions: Array, view_size: Vector2 = BASE_VIEW_SIZE) -> Array[Rect2]:
	var result: Array[Rect2] = []
	var choice_index := 0
	for action_value in actions:
		var rect := Rect2()
		if (
			_phase == PHASE_MENU
			and action_value is Dictionary
			and str((action_value as Dictionary).get("id", "")) != "end_work"
			and choice_index < CHOICE_RECTS.size()
		):
			rect = _scale_rect(CHOICE_RECTS[choice_index], view_size)
			choice_index += 1
		result.append(rect)
	return result


func build_visual_model(
	actions: Array,
	view_size: Vector2 = BASE_VIEW_SIZE
) -> Dictionary:
	if not _enabled:
		return {}
	var rpg_dialogue_model: Dictionary = {}
	if is_dialogue_phase():
		rpg_dialogue_model = _rpg_dialogue.build_visual_model(view_size)
		# Campfire copy is internal narration, so shared UI-006 chrome owns the
		# typewriter while no NPC portrait or nameplate is drawn.
		rpg_dialogue_model["npc_portrait_rect"] = Rect2()
		rpg_dialogue_model["nameplate_rect"] = Rect2()
		rpg_dialogue_model["nameplate_chrome_rect"] = Rect2()
	var banana_result := _result_action_id == "rest:cook_banana"
	return {
		"enabled": true,
		"phase": _phase,
		"intro_lines": _intro_lines.duplicate(),
		"result_lines": _result_lines.duplicate(),
		"dialogue_text": "",
		"rpg_dialogue": rpg_dialogue_model,
		"dialogue_index": _dialogue_index,
		"result_action_id": _result_action_id,
		"menu_visible": _phase == PHASE_MENU,
		"fire_rect": get_fire_rect(view_size),
		"fire_hovered": _fire_hovered,
		"fire_pressed": _fire_pressed,
		"flame_intensity": _flame_intensity(),
		"ignition_stage": _ignition_stage(),
		"ignition_elapsed_sec": _ignition_elapsed_sec,
		"wisp_tween_progress": clampf(
			_ignition_elapsed_sec / IGNITION_GATHER_SEC,
			0.0,
			1.0
		),
		"ignition_bloom_progress": clampf(
			(_ignition_elapsed_sec - IGNITION_GATHER_SEC) / IGNITION_BLOOM_SEC,
			0.0,
			1.0
		),
		"flame_frame_index": _flame_frame_index(),
		"rainbow_glow": banana_result and _phase == PHASE_RESULT and _dialogue_index >= 1,
		"elapsed_sec": _elapsed_sec,
		"action_rects": get_action_rects(actions, view_size),
		"route_ready": _route_ready,
		"dialogue_pointer_armed": _dialogue_pointer_armed,
	}


func get_debug_state() -> Dictionary:
	return {
		"enabled": _enabled,
		"phase": _phase,
		"dialogue_index": _dialogue_index,
		"result_action_id": _result_action_id,
		"route_ready": _route_ready,
		"intro_line_count": _intro_lines.size(),
		"result_line_count": _result_lines.size(),
		"intro_dialogue": is_intro_dialogue_phase(),
		"result_dialogue": is_result_dialogue_phase(),
		"typing": is_dialogue_phase() and bool(_rpg_dialogue.is_typing()),
		"ignition_stage": _ignition_stage(),
		"ignition_elapsed_sec": _ignition_elapsed_sec,
		"flame_frame_index": _flame_frame_index(),
		"ignite_cue_pending": _ignite_cue_pending,
		"merge_replay_pending": _merge_replay_pending,
		"wisp_active": _ignition_stage() in [
			IGNITION_STAGE_GATHER,
			IGNITION_STAGE_BLOOM,
		],
		"visible_character_count": (
			int(_rpg_dialogue.visible_character_count())
			if is_dialogue_phase()
			else 0
		),
	}


func export_state() -> Dictionary:
	if not _enabled:
		return {}
	return {
		"phase": _phase,
		"dialogue_index": _dialogue_index,
		"elapsed_sec": _elapsed_sec,
		"ignition_elapsed_sec": _ignition_elapsed_sec,
		"result_action_id": _result_action_id,
		"route_ready": _route_ready,
		"rpg_dialogue_state": _rpg_dialogue.export_state(),
		"rpg_dialogue_scope": _phase if is_dialogue_phase() else "",
	}


func restore_state(value: Variant) -> bool:
	if not _enabled or not (value is Dictionary):
		return false
	var state := value as Dictionary
	var restored_phase := str(state.get("phase", PHASE_DORMANT))
	if restored_phase not in [PHASE_DORMANT, PHASE_INTRO, PHASE_MENU, PHASE_RESULT]:
		return false
	var restored_action_id := str(state.get("result_action_id", "")).strip_edges()
	var configured_result_action_id := _result_action_id
	if restored_phase == PHASE_RESULT:
		if (
			restored_action_id.is_empty()
			or restored_action_id != configured_result_action_id
			or _result_lines.is_empty()
		):
			return false
		_result_action_id = restored_action_id
	else:
		if not configured_result_action_id.is_empty():
			return false
		_result_action_id = ""
		_result_lines.clear()
	_phase = restored_phase
	var line_count := (
		_result_lines.size() if _phase == PHASE_RESULT else _intro_lines.size()
	)
	_dialogue_index = clampi(
		int(state.get("dialogue_index", 0)),
		0,
		maxi(0, line_count - 1)
	)
	_elapsed_sec = maxf(0.0, float(state.get("elapsed_sec", 0.0)))
	_ignition_elapsed_sec = (
		0.0
		if _phase == PHASE_DORMANT
		else maxf(
			0.0,
			float(state.get("ignition_elapsed_sec", IGNITION_TOTAL_SEC))
		)
	)
	if _ignition_elapsed_sec >= IGNITION_TOTAL_SEC + FLAME_LOOP_DURATION_SEC:
		_ignition_elapsed_sec = IGNITION_TOTAL_SEC + fposmod(
			_ignition_elapsed_sec - IGNITION_TOTAL_SEC,
			FLAME_LOOP_DURATION_SEC
		)
	_route_ready = bool(state.get("route_ready", false)) if _phase == PHASE_RESULT else false
	_configure_dialogue_for_phase()
	if is_dialogue_phase():
		var stored_scope := str(state.get("rpg_dialogue_scope", ""))
		var can_restore_exact := stored_scope == _phase or (
			stored_scope.is_empty() and _phase == PHASE_INTRO
		)
		if state.has("rpg_dialogue_state") and can_restore_exact:
			if not _rpg_dialogue.restore_state(state.get("rpg_dialogue_state", {})):
				return false
		else:
			# Pre-V2 result saves advanced plain copy by timer and their stored RPG
			# state belonged to the intro. Preserve the visible result line in full.
			_rpg_dialogue.restore_legacy_line(_dialogue_index, true)
		_dialogue_index = int(_rpg_dialogue.get_line_index())
	_fire_hovered = false
	_fire_pressed = false
	_dialogue_pointer_armed = false
	_ignite_cue_pending = (
		_phase in [PHASE_INTRO, PHASE_MENU]
		and _ignition_elapsed_sec < IGNITION_GATHER_SEC
	)
	_merge_replay_pending = (
		_ignite_cue_pending
		and _ignition_elapsed_sec <= IGNITION_MERGE_REPLAY_MAX_SEC
	)
	return true


func _flame_intensity() -> float:
	match _phase:
		PHASE_DORMANT:
			return 0.42 + (0.16 if _fire_hovered else 0.0)
		PHASE_INTRO:
			return lerpf(
				0.62,
				1.08,
				clampf(_ignition_elapsed_sec / IGNITION_TOTAL_SEC, 0.0, 1.0)
			)
		PHASE_MENU:
			return 0.92
		PHASE_RESULT:
			return 1.26 if _result_action_id == "rest:cook_banana" else 1.02
	return 0.0


func _ignition_stage() -> String:
	if _phase in [PHASE_CLOSED, PHASE_DORMANT]:
		return IGNITION_STAGE_DORMANT
	if _ignition_elapsed_sec < IGNITION_GATHER_SEC:
		return IGNITION_STAGE_GATHER
	if _ignition_elapsed_sec < IGNITION_TOTAL_SEC:
		return IGNITION_STAGE_BLOOM
	return IGNITION_STAGE_LOOP


func _flame_frame_index() -> int:
	if _ignition_stage() == IGNITION_STAGE_DORMANT:
		return -1
	if _ignition_elapsed_sec < IGNITION_TOTAL_SEC:
		return 0
	return posmod(
		int(floor(
			(_ignition_elapsed_sec - IGNITION_TOTAL_SEC)
			/ FLAME_FRAME_INTERVAL_SEC
		)),
		FLAME_FRAME_COUNT
	)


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
			var line := str(line_value)
			if not line.is_empty():
				result.append(line)
	return result


func _configure_intro_monologue() -> void:
	if not _intro_lines.is_empty():
		_rpg_dialogue.configure("", _intro_lines)
	else:
		_rpg_dialogue.reset()


func _configure_result_dialogue() -> void:
	if not _result_lines.is_empty():
		_rpg_dialogue.configure("", _result_lines)
	else:
		_rpg_dialogue.reset()


func _configure_dialogue_for_phase() -> void:
	if _phase == PHASE_RESULT:
		_configure_result_dialogue()
	elif _phase in [PHASE_DORMANT, PHASE_INTRO]:
		_configure_intro_monologue()
	else:
		_rpg_dialogue.reset()


func _play_audio(method: String) -> void:
	if _audio != null and is_instance_valid(_audio) and _audio.has_method(method):
		_audio.call(method)


func _stop_ignition_cues() -> void:
	if not _ignition_cues_started:
		return
	_ignition_cues_started = false
	_play_audio("stop_tower_campfire_sounds")

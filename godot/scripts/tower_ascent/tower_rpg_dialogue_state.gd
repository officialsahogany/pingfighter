extends RefCounted

const TowerRpgDialogueChromeAssetCatalog := preload(
	"res://scripts/tower_ascent/tower_rpg_dialogue_chrome_asset_catalog.gd"
)

const ACTIVATION_NONE := "none"
const ACTIVATION_SKIPPED_TYPING := "skipped_typing"
const ACTIVATION_ADVANCED_LINE := "advanced_line"
const ACTIVATION_COMPLETED := "completed"

const STATE_VERSION := 1
const BASE_VIEW_SIZE := Vector2(760.0, 750.0)
const NPC_PORTRAIT_RECT := Rect2(24.0, 72.0, 376.0, 466.0)
const DIALOGUE_BOX_RECT := Rect2(48.0, 520.0, 664.0, 170.0)
const WIDE_EXTENSION_MAX := 200.0
# C01 rev3: restore copy capacity across the landscape, capped before the marker socket.
const BODY_TEXT_LEFT_PADDING := 120.0
const BODY_TEXT_RIGHT_GAP := 12.0
const BODY_TEXT_TARGET_MIN_WIDTH := 560.0
const CHARACTERS_PER_SECOND := 30.0

var _default_speaker_name := ""
var _initial_portrait_pose := ""
var _lines: Array[Dictionary] = []
var _line_index := 0
var _revealed_character_progress := 0.0
var _completed := false


func configure(speaker_name: String, lines: Array, initial_portrait_pose: String = "") -> void:
	reset()
	_default_speaker_name = speaker_name
	_initial_portrait_pose = initial_portrait_pose
	_lines.assign(_normalize_lines(lines, speaker_name, initial_portrait_pose))
	_completed = _lines.is_empty()


func reset() -> void:
	_default_speaker_name = ""
	_initial_portrait_pose = ""
	_lines.clear()
	_line_index = 0
	_revealed_character_progress = 0.0
	_completed = false


func advance_typing(delta: float) -> bool:
	if _completed or not is_typing():
		return false
	_revealed_character_progress = minf(
		float(_current_line().length()),
		_revealed_character_progress + maxf(0.0, delta) * CHARACTERS_PER_SECOND
	)
	return true


func reveal_current_line() -> bool:
	if _completed or _lines.is_empty():
		return false
	var line_length := float(_current_line().length())
	var changed := _revealed_character_progress < line_length
	_revealed_character_progress = line_length
	return changed


func activate() -> String:
	if _completed or _lines.is_empty():
		return ACTIVATION_NONE
	if is_typing():
		reveal_current_line()
		return ACTIVATION_SKIPPED_TYPING
	if _line_index < _lines.size() - 1:
		_line_index += 1
		_revealed_character_progress = 0.0
		return ACTIVATION_ADVANCED_LINE
	_completed = true
	return ACTIVATION_COMPLETED


func is_typing() -> bool:
	return (
		not _completed
		and not _lines.is_empty()
		and visible_character_count() < _current_line().length()
	)


func is_completed() -> bool:
	return _completed


func get_line_index() -> int:
	return _line_index


func get_speaker_name() -> String:
	return str(_current_line_descriptor().get("speaker_name", _default_speaker_name))


func get_style() -> String:
	return str(_current_line_descriptor().get("style", "normal"))


func get_portrait_pose() -> String:
	return str(_current_line_descriptor().get("portrait_pose", _initial_portrait_pose))


func visible_character_count() -> int:
	return clampi(
		int(floor(_revealed_character_progress)),
		0,
		_current_line().length()
	)


func get_input_rect(view_size: Vector2 = BASE_VIEW_SIZE) -> Rect2:
	var extension := _wide_extension(view_size)
	return _scale_rect(DIALOGUE_BOX_RECT.grow_side(SIDE_LEFT, extension).grow_side(SIDE_RIGHT, extension), view_size)


func _wide_extension(view_size: Vector2) -> float:
	var scale_value := minf(maxf(1.0, view_size.x) / BASE_VIEW_SIZE.x, maxf(1.0, view_size.y) / BASE_VIEW_SIZE.y)
	return clampf((view_size.x / scale_value - BASE_VIEW_SIZE.x) * 0.5, 0.0, WIDE_EXTENSION_MAX)


func get_pointer_region(position: Vector2, view_size: Vector2, reserved_rects: Array[Rect2]) -> int:
	if not Rect2(Vector2.ZERO, view_size).has_point(position):
		return -1
	# Reserve controls even during typing. Crossing between the dialogue box
	# and the surrounding background is a drag, not a click on either surface.
	for rect in reserved_rects:
		if rect.has_point(position):
			return -1
	return 0 if get_input_rect(view_size).has_point(position) else 1


func build_visual_model(view_size: Vector2 = BASE_VIEW_SIZE) -> Dictionary:
	var full_text := _current_line()
	var speaker_name := get_speaker_name()
	var body := get_input_rect(view_size)
	var scale_value := body.size.y / DIALOGUE_BOX_RECT.size.y
	var source_body := TowerRpgDialogueChromeAssetCatalog.PANEL_BODY_SOURCE_RECT
	var source_size := TowerRpgDialogueChromeAssetCatalog.PANEL_SOURCE_SIZE
	var source_socket := TowerRpgDialogueChromeAssetCatalog.MARKER_SOCKET_SOURCE_RECT
	var art_scale := body.size.y / source_body.size.y
	var chrome := Rect2(
		body.position - source_body.position * art_scale,
		Vector2(body.size.x + (source_size.x - source_body.size.x) * art_scale, source_size.y * art_scale)
	)
	var left_width := TowerRpgDialogueChromeAssetCatalog.PANEL_LEFT_SOURCE_WIDTH * art_scale
	var right_width := TowerRpgDialogueChromeAssetCatalog.PANEL_RIGHT_SOURCE_WIDTH * art_scale
	var left := Rect2(chrome.position, Vector2(left_width, chrome.size.y))
	var right := Rect2(Vector2(chrome.end.x - right_width, chrome.position.y), Vector2(right_width, chrome.size.y))
	var mid := Rect2(Vector2(left.end.x, chrome.position.y), Vector2(right.position.x - left.end.x, chrome.size.y))
	var socket := Rect2(right.position + source_socket.position * art_scale, source_socket.size * art_scale)
	# Inset C01's transparent marker canvas: visible gold/tassel must clear plum and frame.
	var marker_size := Vector2.ONE * 24.0 * scale_value
	var marker := Rect2(socket.get_center() + Vector2(0.0, 5.0) * scale_value - marker_size * 0.5, marker_size)
	var text_origin := body.position + Vector2(BODY_TEXT_LEFT_PADDING, 52.0) * scale_value
	var text_right := minf(
		socket.position.x - BODY_TEXT_RIGHT_GAP * scale_value,
		maxf(right.position.x - BODY_TEXT_RIGHT_GAP * scale_value, text_origin.x + BODY_TEXT_TARGET_MIN_WIDTH * scale_value)
	)
	var text_rect := Rect2(text_origin, Vector2(text_right - text_origin.x, 103.0 * scale_value))
	var nameplate_chrome_rect := Rect2(body.position + Vector2(78.0, -35.0) * scale_value, Vector2(300.0, 131.0 * 300.0 / 768.0) * scale_value)
	var nameplate_content_rect := (
		TowerRpgDialogueChromeAssetCatalog.get_nameplate_content_window(
			nameplate_chrome_rect
		)
		if not speaker_name.strip_edges().is_empty()
		else Rect2()
	)
	if speaker_name.strip_edges().is_empty():
		nameplate_chrome_rect = Rect2()
	return {
		"enabled": not _lines.is_empty(),
		"speaker_name": speaker_name,
		"style": get_style(),
		"portrait_pose": get_portrait_pose(),
		"line_index": _line_index,
		"line_count": _lines.size(),
		"full_text": full_text,
		"visible_text": full_text.left(visible_character_count()),
		"visible_character_count": visible_character_count(),
		"typing": is_typing(),
		"completed": _completed,
		"npc_portrait_rect": _scale_rect(NPC_PORTRAIT_RECT, view_size),
		"dialogue_box_rect": body,
		"dialogue_chrome_rect": chrome,
		"panel_left_rect": left,
		"panel_mid_rect": mid,
		"panel_right_rect": right,
		"wide_extension_px": _wide_extension(view_size),
		"marker_socket_rect": socket,
		# nameplate_rect remains as a compatibility key, but now names the measured
		# inner window. New consumers should use the explicit content key.
		"nameplate_rect": nameplate_content_rect,
		"nameplate_content_rect": nameplate_content_rect,
		"nameplate_chrome_rect": nameplate_chrome_rect,
		"body_text_rect": text_rect,
		"continue_prompt_rect": marker,
		"advance_marker_chrome_rect": marker,
	}


func export_state() -> Dictionary:
	return {
		"version": STATE_VERSION,
		"line_index": _line_index,
		"revealed_character_progress": _revealed_character_progress,
		"completed": _completed,
	}


func restore_state(value: Variant) -> bool:
	if not (value is Dictionary) or _lines.is_empty():
		return false
	var state := value as Dictionary
	if int(state.get("version", 0)) != STATE_VERSION:
		return false
	var restored_index := int(state.get("line_index", -1))
	if restored_index < 0 or restored_index >= _lines.size():
		return false
	var restored_line := _lines[restored_index]
	var max_progress := float(str(restored_line.get("text", "")).length())
	var restored_progress := float(state.get("revealed_character_progress", -1.0))
	if restored_progress < 0.0 or restored_progress > max_progress:
		return false
	var restored_completed := bool(state.get("completed", false))
	if restored_completed and (
		restored_index != _lines.size() - 1
		or restored_progress < max_progress
	):
		return false
	_line_index = restored_index
	_revealed_character_progress = restored_progress
	_completed = restored_completed
	return true


func restore_legacy_line(line_index: int, reveal_line: bool = true) -> bool:
	if _lines.is_empty():
		return false
	_line_index = clampi(line_index, 0, _lines.size() - 1)
	_revealed_character_progress = (
		float(_current_line().length())
		if reveal_line
		else 0.0
	)
	_completed = false
	return true


func _current_line() -> String:
	return str(_current_line_descriptor().get("text", ""))


func get_normalized_lines() -> Array[Dictionary]:
	return _lines.duplicate(true)


func _current_line_descriptor() -> Dictionary:
	if _lines.is_empty() or _line_index < 0 or _line_index >= _lines.size():
		return {}
	return _lines[_line_index]


func _scale_rect(rect: Rect2, view_size: Vector2) -> Rect2:
	var safe_size := Vector2(maxf(1.0, view_size.x), maxf(1.0, view_size.y))
	var scale_value := minf(
		safe_size.x / BASE_VIEW_SIZE.x,
		safe_size.y / BASE_VIEW_SIZE.y
	)
	var offset := (safe_size - BASE_VIEW_SIZE * scale_value) * 0.5
	return Rect2(offset + rect.position * scale_value, rect.size * scale_value)


func _normalize_lines(
	value: Variant,
	default_speaker_name: String,
	initial_portrait_pose: String
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var carried_portrait_pose := initial_portrait_pose
	if not (value is Array):
		return result
	for line_value: Variant in value as Array:
		var line := {
			"text": "",
			"speaker_name": default_speaker_name,
			"style": "normal",
			"portrait_pose": carried_portrait_pose,
		}
		if line_value is Dictionary:
			var source := line_value as Dictionary
			line["text"] = str(source.get("text", ""))
			line["speaker_name"] = str(source.get("speaker_name", default_speaker_name))
			line["style"] = str(source.get("style", "normal"))
			if source.has("portrait_pose"):
				carried_portrait_pose = str(source.get("portrait_pose", carried_portrait_pose))
		else:
			line["text"] = str(line_value)
		if str(line.get("style", "normal")) == "monologue":
			line["speaker_name"] = ""
		line["portrait_pose"] = carried_portrait_pose
		result.append(line)
	return result

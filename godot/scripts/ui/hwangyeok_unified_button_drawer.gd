extends RefCounted

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const REMOVED_ROUTE_ENV := "FEEDBACK16_Q3_REMOVE_UNIFIED_BUTTON_ROUTE"

const ROUTE_NINE_PATCH := "unified_nine_patch"
const ROUTE_PROCEDURAL_FALLBACK := "procedural_fallback"
const ROUTE_REMOVED := "removed"
const ROUTE_INVALID := "invalid"

const KIND_PRIMARY := "primary"
const KIND_SECONDARY := "secondary"
const STATE_IDLE := "idle"
const STATE_HOVER := "hover"
const STATE_PRESSED := "pressed"

# Versioned approved-A paths. The drawer intentionally remains procedural until
# all six states have compatible, prewarmed runtime textures.
const ASSET_DIR := "res://assets/ui/unified_buttons/hwangyeok/v1/"
const TEXTURE_MANIFEST := {
	"primary_idle_v1": ASSET_DIR + "hwangyeok_unified_button_primary_idle_v1.png",
	"primary_hover_v1": ASSET_DIR + "hwangyeok_unified_button_primary_hover_v1.png",
	"primary_pressed_v1": ASSET_DIR + "hwangyeok_unified_button_primary_pressed_v1.png",
	"secondary_idle_v1": ASSET_DIR + "hwangyeok_unified_button_secondary_idle_v1.png",
	"secondary_hover_v1": ASSET_DIR + "hwangyeok_unified_button_secondary_hover_v1.png",
	"secondary_pressed_v1": ASSET_DIR + "hwangyeok_unified_button_secondary_pressed_v1.png",
}
const TEXTURE_KEYS := [
	"primary_idle_v1",
	"primary_hover_v1",
	"primary_pressed_v1",
	"secondary_idle_v1",
	"secondary_hover_v1",
	"secondary_pressed_v1",
]

# Candidate art must preserve this source/slice contract. Source and target
# slices are deliberately separate because the approved art is authored at 2x.
const EXPECTED_SOURCE_SIZE := Vector2(400.0, 108.0)
const NINE_PATCH_SOURCE_SLICE := Vector4(64.0, 28.0, 64.0, 28.0)
const NINE_PATCH_TARGET_SLICE := Vector4(32.0, 14.0, 32.0, 14.0)
const LABEL_SAFE_INSET := Vector4(34.0, 7.0, 34.0, 7.0)
const PRESSED_LABEL_OFFSET := Vector2(0.0, 2.0)

const PRIMARY_FILL := Color(21.0 / 255.0, 91.0 / 255.0, 105.0 / 255.0, 0.98)
const SECONDARY_FILL := Color(18.0 / 255.0, 29.0 / 255.0, 39.0 / 255.0, 0.98)
const DISABLED_FILL := Color(34.0 / 255.0, 40.0 / 255.0, 46.0 / 255.0, 0.94)
const GOLD_BORDER := Color(1.0, 208.0 / 255.0, 96.0 / 255.0, 0.92)
const PRIMARY_ACCENT := Color(0.25, 0.92, 0.84, 0.88)
const SECONDARY_ACCENT := Color(230.0 / 255.0, 205.0 / 255.0, 143.0 / 255.0, 0.78)
const DISABLED_ACCENT := Color(0.48, 0.45, 0.39, 0.42)
const DISABLED_TEXTURE_MODULATE := Color(0.52, 0.49, 0.43, 0.72)

var _textures: Dictionary = {}
var _assets_prewarmed := false
var _approved_asset_set_ready := false
var _prewarm_asset_index := 0
var _route_removed := false
var _last_draw_receipt: Dictionary = {}

# Reused geometry buffers keep the procedural hot path allocation-free apart
# from the receipt required by draw_chrome().
var _button_shape := PackedVector2Array()
var _button_outline := PackedVector2Array()
var _accent_outline := PackedVector2Array()


func _init() -> void:
	_button_shape.resize(8)
	_button_outline.resize(9)
	_accent_outline.resize(9)
	_refresh_removed_route_fixture()


func prewarm_assets() -> void:
	if _assets_prewarmed:
		return
	for texture_key_value: Variant in TEXTURE_KEYS:
		var texture_key := str(texture_key_value)
		var path := str(TEXTURE_MANIFEST.get(texture_key, ""))
		if path.is_empty():
			continue
		if not FileAccess.file_exists(path) and not ResourceLoader.exists(path):
			continue
		var texture: Variant = ProjectResourceLoader.load_imported_texture(path)
		if texture is Texture2D:
			_textures[texture_key] = texture
	_approved_asset_set_ready = _has_complete_texture_set()
	_assets_prewarmed = true
	_prewarm_asset_index = 0


func prewarm_assets_step() -> bool:
	if _assets_prewarmed:
		return true
	while _prewarm_asset_index < TEXTURE_KEYS.size():
		var texture_key := str(TEXTURE_KEYS[_prewarm_asset_index])
		var path := str(TEXTURE_MANIFEST.get(texture_key, ""))
		if (
			path.is_empty()
			or (not FileAccess.file_exists(path) and not ResourceLoader.exists(path))
		):
			_prewarm_asset_index += 1
			continue
		var result: Dictionary = ProjectResourceLoader.prewarm_texture_threaded_step(
			path,
			"",
			"",
			ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_MSEC,
			ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_POLLS,
			false,
			true
		)
		if not bool(result.get("done", false)):
			return false
		var texture := result.get("texture", null) as Texture2D
		if texture != null:
			_textures[texture_key] = texture
		_prewarm_asset_index += 1
		return false
	_assets_prewarmed = true
	_approved_asset_set_ready = _has_complete_texture_set()
	_prewarm_asset_index = 0
	return true


func reset() -> void:
	_last_draw_receipt = {}
	_refresh_removed_route_fixture()


func get_last_draw_receipt() -> Dictionary:
	return _last_draw_receipt.duplicate(true)


func draw_chrome(
	canvas: CanvasItem,
	rect: Rect2,
	enabled: bool,
	primary: bool,
	hovered: bool,
	pressed: bool,
	reduced_lod: bool
) -> Dictionary:
	var kind := KIND_PRIMARY if primary else KIND_SECONDARY
	var state := _resolve_state(enabled, hovered, pressed)
	var texture_key := _texture_key(primary, state)
	var label_rect := _resolve_label_rect(rect, state)
	if canvas == null or not is_instance_valid(canvas):
		return _record_receipt(
			ROUTE_INVALID,
			kind,
			state,
			texture_key,
			false,
			Rect2(),
			rect,
			reduced_lod,
			"canvas_unavailable"
		)
	if (
		not rect.has_area()
		or rect.size.x <= 1.0
		or rect.size.y <= 1.0
		or not rect.position.is_finite()
		or not rect.size.is_finite()
	):
		return _record_receipt(
			ROUTE_INVALID,
			kind,
			state,
			texture_key,
			false,
			Rect2(),
			rect,
			reduced_lod,
			"invalid_rect"
		)
	if _route_removed:
		_draw_procedural_fallback(canvas, rect, enabled, primary, state, reduced_lod)
		return _record_receipt(
			ROUTE_REMOVED,
			kind,
			state,
			texture_key,
			false,
			label_rect,
			rect,
			reduced_lod,
			"deliberate_red_route_removed"
		)
	var texture := _texture(texture_key)
	if _approved_asset_set_ready and texture != null:
		var texture_modulate := Color.WHITE if enabled else DISABLED_TEXTURE_MODULATE
		if _draw_nine_patch_texture(canvas, texture, rect, texture_modulate):
			return _record_receipt(
				ROUTE_NINE_PATCH,
				kind,
				state,
				texture_key,
				true,
				label_rect,
				rect,
				reduced_lod,
				""
			)
	_draw_procedural_fallback(canvas, rect, enabled, primary, state, reduced_lod)
	var fallback_reason := "state_texture_missing"
	if not _assets_prewarmed:
		fallback_reason = "assets_not_prewarmed"
	elif texture != null and not _texture_contract_valid(texture):
		fallback_reason = "texture_contract_invalid"
	elif not _approved_asset_set_ready:
		fallback_reason = "approved_asset_set_incomplete"
	return _record_receipt(
		ROUTE_PROCEDURAL_FALLBACK,
		kind,
		state,
		texture_key,
		false,
		label_rect,
		rect,
		reduced_lod,
		fallback_reason
	)


func _refresh_removed_route_fixture() -> void:
	_route_removed = OS.get_environment(REMOVED_ROUTE_ENV) == "1"


func _resolve_state(enabled: bool, hovered: bool, pressed: bool) -> String:
	if not enabled:
		return STATE_IDLE
	if pressed:
		return STATE_PRESSED
	if hovered:
		return STATE_HOVER
	return STATE_IDLE


func _texture_key(primary: bool, state: String) -> String:
	if primary:
		if state == STATE_PRESSED:
			return "primary_pressed_v1"
		if state == STATE_HOVER:
			return "primary_hover_v1"
		return "primary_idle_v1"
	if state == STATE_PRESSED:
		return "secondary_pressed_v1"
	if state == STATE_HOVER:
		return "secondary_hover_v1"
	return "secondary_idle_v1"


func _texture(texture_key: String) -> Texture2D:
	var value: Variant = _textures.get(texture_key, null)
	return value if value is Texture2D else null


func _texture_contract_valid(texture: Texture2D) -> bool:
	if texture == null:
		return false
	var texture_size := texture.get_size()
	return (
		absf(texture_size.x - EXPECTED_SOURCE_SIZE.x) <= 0.5
		and absf(texture_size.y - EXPECTED_SOURCE_SIZE.y) <= 0.5
	)


func _has_complete_texture_set() -> bool:
	for texture_key_value: Variant in TEXTURE_KEYS:
		var texture := _texture(str(texture_key_value))
		if texture == null or not _texture_contract_valid(texture):
			return false
	return true


func _resolve_label_rect(rect: Rect2, state: String) -> Rect2:
	if not rect.has_area():
		return Rect2()
	var label_rect := Rect2(
		rect.position + Vector2(LABEL_SAFE_INSET.x, LABEL_SAFE_INSET.y),
		Vector2(
			maxf(0.0, rect.size.x - LABEL_SAFE_INSET.x - LABEL_SAFE_INSET.z),
			maxf(0.0, rect.size.y - LABEL_SAFE_INSET.y - LABEL_SAFE_INSET.w)
		)
	)
	if state == STATE_PRESSED:
		label_rect.position += PRESSED_LABEL_OFFSET
	return label_rect


func _draw_procedural_fallback(
	canvas: CanvasItem,
	rect: Rect2,
	enabled: bool,
	primary: bool,
	state: String,
	reduced_lod: bool
) -> void:
	var fill := PRIMARY_FILL if primary else SECONDARY_FILL
	var border := GOLD_BORDER
	var accent := PRIMARY_ACCENT if primary else SECONDARY_ACCENT
	if not enabled:
		fill = DISABLED_FILL
		border = Color(GOLD_BORDER, 0.42)
		accent = DISABLED_ACCENT
	elif state == STATE_HOVER:
		fill = fill.lightened(0.14)
		border = Color(GOLD_BORDER.lightened(0.08), 1.0)
	elif state == STATE_PRESSED:
		fill = fill.darkened(0.10)
		accent = accent.darkened(0.16)
	var frame_rect := _inset_rect(rect, 2.0)
	if not frame_rect.has_area():
		return
	_prepare_button_geometry(frame_rect)
	canvas.draw_colored_polygon(_button_shape, fill)
	canvas.draw_polyline(
		_button_outline,
		border,
		3.0 if enabled and state == STATE_HOVER else 2.5,
		true
	)
	var accent_inset := 5.0 if state == STATE_PRESSED else 4.0
	var accent_rect := _inset_rect(frame_rect, accent_inset)
	if state == STATE_PRESSED:
		accent_rect.position += Vector2(0.0, 2.0)
		accent_rect.size.y = maxf(0.0, accent_rect.size.y - 2.0)
	if accent_rect.has_area():
		_prepare_accent_geometry(accent_rect)
		canvas.draw_polyline(
			_accent_outline,
			accent,
			2.0 if enabled and state == STATE_HOVER else 1.25,
			true
		)
	if not reduced_lod and enabled and state != STATE_PRESSED:
		var rail_inset := minf(18.0, frame_rect.size.x * 0.12)
		var rail_y := frame_rect.position.y + 5.0
		canvas.draw_line(
			Vector2(frame_rect.position.x + rail_inset, rail_y),
			Vector2(frame_rect.end.x - rail_inset, rail_y),
			Color(accent, 0.34 if state == STATE_IDLE else 0.52),
			1.0,
			true
		)


func _inset_rect(rect: Rect2, inset: float) -> Rect2:
	return Rect2(
		rect.position + Vector2(inset, inset),
		Vector2(
			maxf(0.0, rect.size.x - inset * 2.0),
			maxf(0.0, rect.size.y - inset * 2.0)
		)
	)


func _prepare_button_geometry(rect: Rect2) -> void:
	var chamfer := minf(12.0, rect.size.y * 0.18)
	_button_shape[0] = rect.position + Vector2(chamfer, 0.0)
	_button_shape[1] = Vector2(rect.end.x - chamfer, rect.position.y)
	_button_shape[2] = Vector2(rect.end.x, rect.position.y + chamfer)
	_button_shape[3] = Vector2(rect.end.x, rect.end.y - chamfer)
	_button_shape[4] = Vector2(rect.end.x - chamfer, rect.end.y)
	_button_shape[5] = Vector2(rect.position.x + chamfer, rect.end.y)
	_button_shape[6] = Vector2(rect.position.x, rect.end.y - chamfer)
	_button_shape[7] = Vector2(rect.position.x, rect.position.y + chamfer)
	for point_index in range(8):
		_button_outline[point_index] = _button_shape[point_index]
	_button_outline[8] = _button_shape[0]


func _prepare_accent_geometry(rect: Rect2) -> void:
	var chamfer := minf(8.0, rect.size.y * 0.16)
	_accent_outline[0] = rect.position + Vector2(chamfer, 0.0)
	_accent_outline[1] = Vector2(rect.end.x - chamfer, rect.position.y)
	_accent_outline[2] = Vector2(rect.end.x, rect.position.y + chamfer)
	_accent_outline[3] = Vector2(rect.end.x, rect.end.y - chamfer)
	_accent_outline[4] = Vector2(rect.end.x - chamfer, rect.end.y)
	_accent_outline[5] = Vector2(rect.position.x + chamfer, rect.end.y)
	_accent_outline[6] = Vector2(rect.position.x, rect.end.y - chamfer)
	_accent_outline[7] = Vector2(rect.position.x, rect.position.y + chamfer)
	_accent_outline[8] = _accent_outline[0]


func _draw_nine_patch_texture(
	canvas: CanvasItem,
	texture: Texture2D,
	target: Rect2,
	texture_modulate: Color
) -> bool:
	if texture == null or not target.has_area():
		return false
	var texture_size := texture.get_size()
	if texture_size.x <= 1.0 or texture_size.y <= 1.0:
		return false
	var source_left := clampf(NINE_PATCH_SOURCE_SLICE.x, 0.0, texture_size.x * 0.49)
	var source_top := clampf(NINE_PATCH_SOURCE_SLICE.y, 0.0, texture_size.y * 0.49)
	var source_right := clampf(NINE_PATCH_SOURCE_SLICE.z, 0.0, texture_size.x * 0.49)
	var source_bottom := clampf(NINE_PATCH_SOURCE_SLICE.w, 0.0, texture_size.y * 0.49)
	var horizontal_scale := minf(
		1.0,
		target.size.x / maxf(1.0, NINE_PATCH_TARGET_SLICE.x + NINE_PATCH_TARGET_SLICE.z)
	)
	var vertical_scale := minf(
		1.0,
		target.size.y / maxf(1.0, NINE_PATCH_TARGET_SLICE.y + NINE_PATCH_TARGET_SLICE.w)
	)
	var target_left := NINE_PATCH_TARGET_SLICE.x * horizontal_scale
	var target_top := NINE_PATCH_TARGET_SLICE.y * vertical_scale
	var target_right := NINE_PATCH_TARGET_SLICE.z * horizontal_scale
	var target_bottom := NINE_PATCH_TARGET_SLICE.w * vertical_scale
	var source_center_width := texture_size.x - source_left - source_right
	var source_center_height := texture_size.y - source_top - source_bottom
	var target_center_width := target.size.x - target_left - target_right
	var target_center_height := target.size.y - target_top - target_bottom

	_draw_nine_patch_cell(canvas, texture, Rect2(target.position, Vector2(target_left, target_top)), Rect2(Vector2.ZERO, Vector2(source_left, source_top)), texture_modulate)
	_draw_nine_patch_cell(canvas, texture, Rect2(Vector2(target.position.x + target_left, target.position.y), Vector2(target_center_width, target_top)), Rect2(Vector2(source_left, 0.0), Vector2(source_center_width, source_top)), texture_modulate)
	_draw_nine_patch_cell(canvas, texture, Rect2(Vector2(target.end.x - target_right, target.position.y), Vector2(target_right, target_top)), Rect2(Vector2(texture_size.x - source_right, 0.0), Vector2(source_right, source_top)), texture_modulate)
	_draw_nine_patch_cell(canvas, texture, Rect2(Vector2(target.position.x, target.position.y + target_top), Vector2(target_left, target_center_height)), Rect2(Vector2(0.0, source_top), Vector2(source_left, source_center_height)), texture_modulate)
	_draw_nine_patch_cell(canvas, texture, Rect2(Vector2(target.position.x + target_left, target.position.y + target_top), Vector2(target_center_width, target_center_height)), Rect2(Vector2(source_left, source_top), Vector2(source_center_width, source_center_height)), texture_modulate)
	_draw_nine_patch_cell(canvas, texture, Rect2(Vector2(target.end.x - target_right, target.position.y + target_top), Vector2(target_right, target_center_height)), Rect2(Vector2(texture_size.x - source_right, source_top), Vector2(source_right, source_center_height)), texture_modulate)
	_draw_nine_patch_cell(canvas, texture, Rect2(Vector2(target.position.x, target.end.y - target_bottom), Vector2(target_left, target_bottom)), Rect2(Vector2(0.0, texture_size.y - source_bottom), Vector2(source_left, source_bottom)), texture_modulate)
	_draw_nine_patch_cell(canvas, texture, Rect2(Vector2(target.position.x + target_left, target.end.y - target_bottom), Vector2(target_center_width, target_bottom)), Rect2(Vector2(source_left, texture_size.y - source_bottom), Vector2(source_center_width, source_bottom)), texture_modulate)
	_draw_nine_patch_cell(canvas, texture, Rect2(target.end - Vector2(target_right, target_bottom), Vector2(target_right, target_bottom)), Rect2(texture_size - Vector2(source_right, source_bottom), Vector2(source_right, source_bottom)), texture_modulate)
	return true


func _draw_nine_patch_cell(
	canvas: CanvasItem,
	texture: Texture2D,
	target_rect: Rect2,
	source_rect: Rect2,
	texture_modulate: Color
) -> void:
	if not target_rect.has_area() or not source_rect.has_area():
		return
	canvas.draw_texture_rect_region(
		texture,
		target_rect,
		source_rect,
		texture_modulate,
		false,
		true
	)


func _record_receipt(
	route: String,
	kind: String,
	state: String,
	texture_key: String,
	nine_patch: bool,
	label_rect: Rect2,
	draw_rect: Rect2,
	reduced_lod: bool,
	fallback_reason: String
) -> Dictionary:
	_last_draw_receipt = {
		"route": route,
		"kind": kind,
		"state": state,
		"texture_key": texture_key,
		"nine_patch": nine_patch,
		"label_rect": label_rect,
		"draw_rect": draw_rect,
		"reduced_lod": reduced_lod,
		"fallback_reason": fallback_reason,
	}
	return _last_draw_receipt

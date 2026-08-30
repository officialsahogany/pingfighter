extends RefCounted

const SCOREBOARD_FONT: Font = preload("res://assets/fonts/NanumSquareB.ttf")
const ScoreboardTopMiniDigitAtlasRenderer := preload("res://scripts/hud/scoreboard_top_mini_digit_atlas_renderer.gd")
const BattleCoreTexturePaths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const INK_COLOR := Color(0.095, 0.055, 0.030, 1.0)
const MIST_INK_COLOR := Color(0.20, 0.16, 0.11, 1.0)
const WINNER_INK_COLOR := Color(0.50, 0.055, 0.035, 1.0)
const STAMP_PAPER_COLOR := Color(0.96, 0.88, 0.70, 1.0)
const FINAL_SCORE_SEAL_ALPHA_SCALE := 0.74
const FINAL_SCORE_SEAL_SIZE_SCALE := 0.90
const SCORE_BASELINE_Y_RATIO := 0.0
const SCORE_PANEL_CONTENT_SCALE := 0.87
const SCORE_ATLAS_BASE_WIDTH := ScoreboardTopMiniDigitAtlasRenderer.CELL_SIZE * 10.0
const SCORE_OPTICAL_REFERENCE_SIZE := 150.0
const SCORE_INK_COLOR := Color(0.070, 0.034, 0.018, 1.0)
const SCORE_WINNER_INK_COLOR := Color(0.455, 0.032, 0.022, 1.0)
const SCORE_INK_BLEED_ALPHA := 0.035
const SCORE_INK_BODY_ALPHA := 0.985
const SCORE_INK_CORE_ALPHA := 0.08
const SCORE_INK_BLEED_GROW_TO_CAP := 0.006
const SCORE_OPTICAL_OFFSETS_AT_REFERENCE := {
	0: Vector2(0.0, 0.0),
	1: Vector2(0.0, 0.0),
	2: Vector2(-1.0, 0.0),
	3: Vector2(0.5, 0.0),
	4: Vector2(0.0, -1.0),
	5: Vector2(0.0, 0.0),
	6: Vector2(0.5, 1.0),
	7: Vector2(0.0, 0.0),
	8: Vector2(0.0, 0.0),
	9: Vector2(0.5, 0.0),
	10: Vector2(0.0, 0.0),
}

var _digit_atlas_layout_renderer: Object = ScoreboardTopMiniDigitAtlasRenderer.new()


func draw(
	canvas: Node2D,
	board_rect: Rect2,
	player_score: int,
	boss_score: int,
	alpha: float,
	emphasis_side: String = "",
	player_alpha_scale: float = 1.0,
	boss_alpha_scale: float = 1.0,
	match_finished: bool = false,
	brush_digit_texture: Texture2D = null
) -> void:
	if canvas == null or alpha <= 0.001:
		return
	var player_rect: Rect2 = _get_score_field_rect(board_rect, false)
	var boss_rect: Rect2 = _get_score_field_rect(board_rect, true)
	var digit_texture: Texture2D = resolve_brush_digit_texture(brush_digit_texture)
	var player_alpha: float = alpha * clampf(player_alpha_scale, 0.0, 1.0)
	var boss_alpha: float = alpha * clampf(boss_alpha_scale, 0.0, 1.0)
	_draw_panel_atmosphere(canvas, player_rect, player_alpha, emphasis_side == "player", false)
	_draw_panel_atmosphere(canvas, boss_rect, boss_alpha, emphasis_side == "boss", true)
	_draw_center_divider(canvas, board_rect, alpha)
	var shared_score_y_offset: float = board_rect.size.y * SCORE_BASELINE_Y_RATIO
	_draw_ink_score(
		canvas,
		player_rect,
		player_score,
		player_alpha,
		emphasis_side == "player",
		Vector2(0.0, shared_score_y_offset),
		digit_texture
	)
	_draw_ink_score(
		canvas,
		boss_rect,
		boss_score,
		boss_alpha,
		emphasis_side == "boss",
		Vector2(0.0, shared_score_y_offset),
		digit_texture
	)
	if emphasis_side == "player":
		_draw_victory_seal(canvas, player_rect, player_alpha, match_finished)
	elif emphasis_side == "boss":
		_draw_victory_seal(canvas, boss_rect, boss_alpha, match_finished)


func _get_score_field_rect(board_rect: Rect2, boss_side: bool) -> Rect2:
	var x_scale: float = 0.532 if boss_side else 0.165
	return Rect2(
		board_rect.position + Vector2(board_rect.size.x * x_scale, board_rect.size.y * 0.305),
		Vector2(board_rect.size.x * 0.303, board_rect.size.y * 0.420)
	)


func _draw_panel_atmosphere(
	canvas: Node2D,
	rect: Rect2,
	alpha: float,
	is_leading: bool,
	mirrored: bool
) -> void:
	var inner := rect.grow(-6.0)
	canvas.draw_rect(
		inner,
		Color(MIST_INK_COLOR.r, MIST_INK_COLOR.g, MIST_INK_COLOR.b, 0.022 * alpha)
	)
	if is_leading:
		_draw_winner_ink_wash(canvas, inner, alpha)
	_draw_mountain_layers(canvas, inner, alpha, mirrored)
	_draw_mist_bands(canvas, inner, alpha, mirrored)
	_draw_cloud_curl(canvas, inner, alpha, mirrored)
	_draw_inner_corner_marks(canvas, inner, alpha, is_leading)


func _draw_winner_ink_wash(canvas: Node2D, rect: Rect2, alpha: float) -> void:
	var center := rect.get_center() + Vector2(-rect.size.x * 0.015, rect.size.y * 0.015)
	var radius: float = minf(rect.size.x, rect.size.y) * 0.36
	var offsets: Array[Vector2] = [
		Vector2(-0.12, 0.02),
		Vector2(-0.05, -0.09),
		Vector2(0.04, -0.05),
		Vector2(0.11, 0.04),
		Vector2(0.02, 0.10),
	]
	for index in range(offsets.size()):
		var offset: Vector2 = offsets[index]
		var blot_center := center + Vector2(offset.x * rect.size.x, offset.y * rect.size.y)
		var blot_radius: float = radius * (0.76 + float(index % 3) * 0.08)
		canvas.draw_circle(
			blot_center,
			blot_radius,
			Color(WINNER_INK_COLOR.r, WINNER_INK_COLOR.g, WINNER_INK_COLOR.b, 0.018 * alpha)
		)


func _draw_mountain_layers(canvas: Node2D, rect: Rect2, alpha: float, mirrored: bool) -> void:
	var x0: float = rect.position.x
	var y0: float = rect.position.y
	var w: float = rect.size.x
	var h: float = rect.size.y
	var far_points := PackedVector2Array([
		Vector2(x0, y0 + h * 0.82),
		Vector2(x0 + w * 0.10, y0 + h * 0.68),
		Vector2(x0 + w * 0.21, y0 + h * 0.75),
		Vector2(x0 + w * 0.36, y0 + h * 0.56),
		Vector2(x0 + w * 0.52, y0 + h * 0.73),
		Vector2(x0 + w * 0.68, y0 + h * 0.60),
		Vector2(x0 + w * 0.82, y0 + h * 0.76),
		Vector2(x0 + w, y0 + h * 0.66),
		Vector2(x0 + w, y0 + h),
		Vector2(x0, y0 + h),
	])
	var near_points := PackedVector2Array([
		Vector2(x0, y0 + h * 0.90),
		Vector2(x0 + w * 0.16, y0 + h * 0.78),
		Vector2(x0 + w * 0.31, y0 + h * 0.86),
		Vector2(x0 + w * 0.46, y0 + h * 0.70),
		Vector2(x0 + w * 0.61, y0 + h * 0.84),
		Vector2(x0 + w * 0.77, y0 + h * 0.74),
		Vector2(x0 + w, y0 + h * 0.88),
		Vector2(x0 + w, y0 + h),
		Vector2(x0, y0 + h),
	])
	if mirrored:
		far_points = _mirror_points(far_points, rect.get_center().x)
		near_points = _mirror_points(near_points, rect.get_center().x)
	canvas.draw_colored_polygon(
		far_points,
		Color(MIST_INK_COLOR.r, MIST_INK_COLOR.g, MIST_INK_COLOR.b, 0.042 * alpha)
	)
	canvas.draw_colored_polygon(
		near_points,
		Color(INK_COLOR.r, INK_COLOR.g, INK_COLOR.b, 0.052 * alpha)
	)


func _draw_mist_bands(canvas: Node2D, rect: Rect2, alpha: float, mirrored: bool) -> void:
	var direction: float = -1.0 if mirrored else 1.0
	for band_index in range(3):
		var y: float = rect.position.y + rect.size.y * (0.61 + float(band_index) * 0.105)
		var start_x: float = rect.get_center().x - direction * rect.size.x * (0.34 - float(band_index) * 0.05)
		var end_x: float = rect.get_center().x + direction * rect.size.x * (0.28 + float(band_index) * 0.04)
		canvas.draw_line(
			Vector2(start_x, y),
			Vector2(end_x, y - direction * (2.0 + float(band_index))),
			Color(MIST_INK_COLOR.r, MIST_INK_COLOR.g, MIST_INK_COLOR.b, (0.050 - float(band_index) * 0.008) * alpha),
			1.0
		)


func _draw_cloud_curl(canvas: Node2D, rect: Rect2, alpha: float, mirrored: bool) -> void:
	var direction: float = -1.0 if mirrored else 1.0
	var center := Vector2(
		rect.get_center().x - direction * rect.size.x * 0.29,
		rect.position.y + rect.size.y * 0.28
	)
	for arc_index in range(3):
		var arc_center := center + Vector2(direction * float(arc_index) * 9.0, -float(arc_index % 2) * 2.0)
		canvas.draw_arc(
			arc_center,
			7.0 + float(arc_index) * 1.5,
			PI * 1.08,
			PI * 1.92,
			10,
			Color(MIST_INK_COLOR.r, MIST_INK_COLOR.g, MIST_INK_COLOR.b, 0.075 * alpha),
			1.0,
			true
		)


func _draw_inner_corner_marks(canvas: Node2D, rect: Rect2, alpha: float, is_leading: bool) -> void:
	var color: Color = WINNER_INK_COLOR if is_leading else MIST_INK_COLOR
	var mark_alpha: float = 0.25 * alpha if is_leading else 0.13 * alpha
	var length: float = minf(rect.size.x, rect.size.y) * 0.075
	for corner in [
		Vector2(rect.position.x, rect.position.y),
		Vector2(rect.end.x, rect.position.y),
		Vector2(rect.position.x, rect.end.y),
		Vector2(rect.end.x, rect.end.y),
	]:
		var x_direction: float = 1.0 if corner.x < rect.get_center().x else -1.0
		var y_direction: float = 1.0 if corner.y < rect.get_center().y else -1.0
		var crisp_corner := _snap_to_half_pixel(corner)
		canvas.draw_line(
			crisp_corner,
			_snap_to_half_pixel(corner + Vector2(length * x_direction, 0.0)),
			Color(color.r, color.g, color.b, mark_alpha),
			1.25 if is_leading else 1.0
		)
		canvas.draw_line(
			crisp_corner,
			_snap_to_half_pixel(corner + Vector2(0.0, length * y_direction)),
			Color(color.r, color.g, color.b, mark_alpha),
			1.25 if is_leading else 1.0
		)


func _draw_center_divider(canvas: Node2D, board_rect: Rect2, alpha: float) -> void:
	var center_x: float = floorf(board_rect.get_center().x) + 0.5
	var center_y: float = floorf(board_rect.position.y + board_rect.size.y * 0.515) + 0.5
	var line_top: float = floorf(board_rect.position.y + board_rect.size.y * 0.345) + 0.5
	var line_bottom: float = floorf(board_rect.position.y + board_rect.size.y * 0.705) + 0.5
	var line_color := Color(MIST_INK_COLOR.r, MIST_INK_COLOR.g, MIST_INK_COLOR.b, 0.22 * alpha)
	canvas.draw_line(Vector2(center_x, line_top), Vector2(center_x, center_y - 13.0), line_color, 1.0)
	canvas.draw_line(Vector2(center_x, center_y + 13.0), Vector2(center_x, line_bottom), line_color, 1.0)
	for rotation_index in range(4):
		var angle: float = PI * 0.25 + float(rotation_index) * PI * 0.5
		var direction := Vector2(cos(angle), sin(angle))
		var normal := Vector2(-direction.y, direction.x)
		var petal_center := Vector2(center_x, center_y) + direction * 5.0
		var petal := PackedVector2Array([
			petal_center + direction * 4.5,
			petal_center + normal * 2.5,
			petal_center - direction * 3.0,
			petal_center - normal * 2.5,
		])
		canvas.draw_colored_polygon(
			petal,
			Color(INK_COLOR.r, INK_COLOR.g, INK_COLOR.b, 0.31 * alpha)
		)
	canvas.draw_circle(Vector2(center_x, center_y), 2.4, Color(WINNER_INK_COLOR.r, WINNER_INK_COLOR.g, WINNER_INK_COLOR.b, 0.72 * alpha))


func _draw_ink_score(
	canvas: Node2D,
	panel_rect: Rect2,
	value: int,
	alpha: float,
	is_leading: bool,
	center_offset: Vector2,
	digit_texture: Texture2D
) -> void:
	if digit_texture == null or _digit_atlas_layout_renderer == null:
		return
	var layout: Dictionary = build_score_number_layout(panel_rect, value, center_offset)
	var cap_height: float = float(layout.get("cap_height", 0.0))
	var draw_rects: Array = layout.get("draw_rects", [])
	var source_scale: float = resolve_brush_digit_source_scale(digit_texture)
	var body_source_rects: Array = _scale_source_rects(
		layout.get("body_source_rects", []),
		source_scale
	)
	var core_source_rects: Array = _scale_source_rects(
		layout.get("core_source_rects", []),
		source_scale
	)
	var main_color: Color = SCORE_WINNER_INK_COLOR if is_leading else SCORE_INK_COLOR
	var bleed_grow: float = maxf(0.75, cap_height * SCORE_INK_BLEED_GROW_TO_CAP)
	var bleed_color := Color(
		main_color.r,
		main_color.g,
		main_color.b,
		SCORE_INK_BLEED_ALPHA * alpha
	)
	_draw_digit_atlas_pass(canvas, digit_texture, draw_rects, body_source_rects, bleed_color, bleed_grow)
	var body_color := Color(
		main_color.r,
		main_color.g,
		main_color.b,
		SCORE_INK_BODY_ALPHA * alpha
	)
	_draw_digit_atlas_pass(canvas, digit_texture, draw_rects, body_source_rects, body_color)
	var dense_color: Color = main_color.darkened(0.18)
	dense_color.a = SCORE_INK_CORE_ALPHA * alpha
	_draw_digit_atlas_pass(canvas, digit_texture, draw_rects, core_source_rects, dense_color)


func resolve_brush_digit_texture(texture_override: Texture2D = null) -> Texture2D:
	if texture_override != null:
		return texture_override
	return ProjectResourceLoader.get_cached_texture(
		BattleCoreTexturePaths.SCOREBOARD_OVERLAY_HWANGYEOK_DIGITS_TEXTURE_PATH
	)


func resolve_brush_digit_source_scale(texture: Texture2D) -> float:
	if texture == null or texture.get_width() <= 0:
		return 1.0
	return maxf(1.0, float(texture.get_width()) / SCORE_ATLAS_BASE_WIDTH)


func _scale_source_rects(source_rects: Array, source_scale: float) -> Array:
	if is_equal_approx(source_scale, 1.0):
		return source_rects
	var scaled_rects: Array[Rect2] = []
	for source_value in source_rects:
		var source_rect: Rect2 = source_value as Rect2
		scaled_rects.append(Rect2(source_rect.position * source_scale, source_rect.size * source_scale))
	return scaled_rects


func build_score_number_layout(
	panel_rect: Rect2,
	value: int,
	center_offset: Vector2 = Vector2.ZERO
) -> Dictionary:
	if _digit_atlas_layout_renderer == null:
		return {}
	var content_size: Vector2 = panel_rect.size * SCORE_PANEL_CONTENT_SCALE
	var content_panel_rect := Rect2(
		panel_rect.get_center() - content_size * 0.5,
		content_size
	)
	var reference_cap_height: float = (
		content_panel_rect.size.y
		* ScoreboardTopMiniDigitAtlasRenderer.DIGIT_CAP_TO_PANEL_HEIGHT
	)
	var optical_offset: Vector2 = resolve_score_optical_offset(value, reference_cap_height)
	return _digit_atlas_layout_renderer.build_number_layout(
		content_panel_rect,
		value,
		center_offset + optical_offset
	)


func _draw_digit_atlas_pass(
	canvas: CanvasItem,
	digit_texture: Texture2D,
	draw_rects: Array,
	source_rects: Array,
	color: Color,
	grow: float = 0.0
) -> void:
	for digit_index in range(mini(draw_rects.size(), source_rects.size())):
		var destination_rect: Rect2 = draw_rects[digit_index]
		if grow > 0.0:
			destination_rect = destination_rect.grow(grow)
		canvas.draw_texture_rect_region(
			digit_texture,
			destination_rect,
			source_rects[digit_index],
			color,
			false,
			true
		)


func resolve_score_optical_offset(value: int, cap_height: float) -> Vector2:
	var reference_offset: Vector2 = SCORE_OPTICAL_OFFSETS_AT_REFERENCE.get(value, Vector2.ZERO)
	return reference_offset * (cap_height / SCORE_OPTICAL_REFERENCE_SIZE)


func _draw_victory_seal(canvas: Node2D, rect: Rect2, alpha: float, match_finished: bool) -> void:
	var hierarchy_alpha: float = alpha * (FINAL_SCORE_SEAL_ALPHA_SCALE if match_finished else 1.0)
	var size_scale: float = FINAL_SCORE_SEAL_SIZE_SCALE if match_finished else 1.0
	var seal_size: float = clampf(rect.size.y * 0.155, 21.0, 27.0) * size_scale
	var seal_rect := Rect2(
		Vector2(rect.end.x - seal_size - 13.0, rect.position.y + 12.0),
		Vector2.ONE * seal_size
	)
	_draw_stamp_ink_layers(canvas, seal_rect, hierarchy_alpha)
	_draw_stamp_broken_border(canvas, seal_rect.grow(-2.2), hierarchy_alpha)
	_draw_stamp_flecks(canvas, seal_rect, hierarchy_alpha)
	var font: Font = SCOREBOARD_FONT if SCOREBOARD_FONT != null else ThemeDB.fallback_font
	if font == null:
		return
	var seal_text: String = "승" if match_finished else "득"
	var font_size: int = int(clampf(roundf(seal_size * 0.68), 14.0, 18.0))
	var text_size := font.get_string_size(seal_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var baseline := Vector2(
		seal_rect.get_center().x - text_size.x * 0.5,
		seal_rect.get_center().y + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	)
	canvas.draw_string(
		font,
		baseline,
		seal_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size,
		Color(STAMP_PAPER_COLOR.r, STAMP_PAPER_COLOR.g, STAMP_PAPER_COLOR.b, hierarchy_alpha)
	)


func _draw_stamp_ink_layers(canvas: Node2D, rect: Rect2, alpha: float) -> void:
	canvas.draw_colored_polygon(
		_build_stamp_polygon(rect.grow(1.4), true),
		Color(WINNER_INK_COLOR.r, WINNER_INK_COLOR.g, WINNER_INK_COLOR.b, 0.11 * alpha)
	)
	canvas.draw_colored_polygon(
		_build_stamp_polygon(rect, false),
		Color(WINNER_INK_COLOR.r, WINNER_INK_COLOR.g, WINNER_INK_COLOR.b, 0.70 * alpha)
	)
	var dense_patch := PackedVector2Array([
		rect.position + Vector2(rect.size.x * 0.08, rect.size.y * 0.10),
		rect.position + Vector2(rect.size.x * 0.44, rect.size.y * 0.06),
		rect.position + Vector2(rect.size.x * 0.39, rect.size.y * 0.94),
		rect.position + Vector2(rect.size.x * 0.05, rect.size.y * 0.84),
	])
	canvas.draw_colored_polygon(
		dense_patch,
		Color(WINNER_INK_COLOR.r * 0.80, WINNER_INK_COLOR.g * 0.80, WINNER_INK_COLOR.b * 0.80, 0.10 * alpha)
	)


func _build_stamp_polygon(rect: Rect2, bleed_layer: bool) -> PackedVector2Array:
	var p: Vector2 = rect.position
	var w: float = rect.size.x
	var h: float = rect.size.y
	var jitter: float = 0.55 if bleed_layer else 0.35
	return PackedVector2Array([
		p + Vector2(0.8, 0.5 + jitter),
		p + Vector2(w * 0.34, 0.1),
		p + Vector2(w * 0.70, 0.7),
		p + Vector2(w - 0.4, 1.0),
		p + Vector2(w - 0.1, h * 0.38),
		p + Vector2(w - 0.7, h * 0.74),
		p + Vector2(w - 1.1, h - 0.3),
		p + Vector2(w * 0.65, h - 0.7),
		p + Vector2(w * 0.28, h - 0.1),
		p + Vector2(0.4, h - 0.9),
		p + Vector2(0.7, h * 0.64),
		p + Vector2(0.1, h * 0.27),
	])


func _draw_stamp_broken_border(canvas: Node2D, rect: Rect2, alpha: float) -> void:
	var color := Color(STAMP_PAPER_COLOR.r, STAMP_PAPER_COLOR.g, STAMP_PAPER_COLOR.b, 0.50 * alpha)
	var x0: float = rect.position.x
	var x1: float = rect.end.x
	var y0: float = rect.position.y
	var y1: float = rect.end.y
	var mx: float = rect.get_center().x
	var my: float = rect.get_center().y
	canvas.draw_line(Vector2(x0, y0 + 0.5), Vector2(mx - 1.5, y0), color, 1.0)
	canvas.draw_line(Vector2(mx + 0.8, y0 + 0.4), Vector2(x1, y0 + 0.7), color, 1.0)
	canvas.draw_line(Vector2(x1 - 0.2, y0), Vector2(x1, my - 1.0), color, 1.0)
	canvas.draw_line(Vector2(x1 - 0.5, my + 1.8), Vector2(x1 - 0.3, y1), color, 1.0)
	canvas.draw_line(Vector2(x1, y1 - 0.3), Vector2(mx + 1.2, y1), color, 1.0)
	canvas.draw_line(Vector2(mx - 1.5, y1 - 0.4), Vector2(x0, y1 - 0.2), color, 1.0)
	canvas.draw_line(Vector2(x0 + 0.4, y1), Vector2(x0, my + 1.4), color, 1.0)
	canvas.draw_line(Vector2(x0 + 0.2, my - 1.3), Vector2(x0 + 0.5, y0), color, 1.0)


func _draw_stamp_flecks(canvas: Node2D, rect: Rect2, alpha: float) -> void:
	var flecks: Array[Vector3] = [
		Vector3(0.18, 0.24, 0.55),
		Vector3(0.78, 0.18, 0.42),
		Vector3(0.14, 0.68, 0.36),
		Vector3(0.72, 0.78, 0.58),
		Vector3(0.50, 0.42, 0.30),
	]
	for fleck in flecks:
		canvas.draw_circle(
			rect.position + Vector2(fleck.x * rect.size.x, fleck.y * rect.size.y),
			fleck.z,
			Color(STAMP_PAPER_COLOR.r, STAMP_PAPER_COLOR.g, STAMP_PAPER_COLOR.b, 0.22 * alpha)
		)


func _snap_to_half_pixel(point: Vector2) -> Vector2:
	return Vector2(floorf(point.x) + 0.5, floorf(point.y) + 0.5)


func _mirror_points(points: PackedVector2Array, center_x: float) -> PackedVector2Array:
	var mirrored := PackedVector2Array()
	for point in points:
		mirrored.append(Vector2(center_x - (point.x - center_x), point.y))
	return mirrored

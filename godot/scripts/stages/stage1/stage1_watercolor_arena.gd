extends RefCounted

const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const FloorExtension := preload("res://scripts/stages/stage1/stage1_floor_art_extension.gd")
const FloorCache := preload("res://scripts/stages/stage1/stage1_playfield_texture_cache.gd")
const PATH := "res://assets/sprites/stage1/stage1_ochre_arena_watercolor_imagegen_v2.png"
const MARK_COLOR := Color(0.98, 0.92, 0.73, 0.68)
const ART_MODULATE := Color(0.85, 0.85, 0.85, 1.0)

var texture: Texture2D
var load_attempted := false


func prewarm() -> void:
	if load_attempted:
		return
	load_attempted = true
	texture = Loader.load_imported_texture(PATH)


func is_ready(width: float) -> bool:
	return texture != null and Policy.is_full_bleed(width)


func draw(canvas: Object, context: Dictionary, width: float, height: float) -> void:
	if not is_ready(width):
		return
	draw_floor(canvas, texture, width, height)
	# Keep the existing vertical letterbox contract without mirroring side props.
	var band := FloorExtension.vertical_band_field_px(context)
	if band > 0.0:
		var size := texture.get_size()
		var rows := minf(size.y, band * size.y / height)
		canvas.draw_texture_rect_region(texture, Rect2(0.0, -band, width, -band), Rect2(0.0, 0.0, size.x, rows), ART_MODULATE)
		canvas.draw_texture_rect_region(texture, Rect2(0.0, height, width, -band), Rect2(0.0, size.y - rows, size.x, rows), ART_MODULATE)
	draw_marks(canvas, width, height)


static func draw_floor(canvas: Object, floor_texture: Texture2D, width: float, height: float) -> void:
	canvas.draw_texture_rect(floor_texture, Rect2(0.0, 0.0, width, height), false, ART_MODULATE)


static func draw_marks(canvas: Object, width: float, height: float) -> void:
	var center := Vector2(width * 0.5, height * 0.5)
	var radius := FloorCache.STADIUM_CIRCLE_RADIUS
	var line_width := FloorCache.STADIUM_LINE_HALF_WIDTH * 2.0
	canvas.draw_line(Vector2(0.0, center.y), center - Vector2(radius, 0.0), MARK_COLOR, line_width, true)
	canvas.draw_line(center + Vector2(radius, 0.0), Vector2(width, center.y), MARK_COLOR, line_width, true)
	canvas.draw_arc(center, radius, 0.0, TAU, 128, MARK_COLOR, line_width, true)
	canvas.draw_circle(center, FloorCache.STADIUM_CENTER_DOT_RADIUS, MARK_COLOR, true, -1.0, true)

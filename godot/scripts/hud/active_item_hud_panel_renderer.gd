extends RefCounted

const TexturePaths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
# Offline measured single-image regions, not an animation atlas.
const SOURCE_SIZE := Vector2(1024, 1536)
const SOURCE_APERTURE := Rect2(338, 222, 352, 1080)
const SOURCE_BOUNDS := Rect2(272, 40, 480, 1450)
const TOP_SPLIT := 240.0
const BOTTOM_SPLIT := 1275.0
const COMPACT_CAPACITY_RATIO := 6.7
const FRAME_MODULATE := Color(0.81, 0.81, 0.81, 1.0)

var _vertical_panel := StyleBoxFlat.new()
var _art_rect := Rect2()
var _art_slices: Array[Dictionary] = []


static func get_frame_texture() -> Texture2D:
	# The boot resource owner populates this cache; draw never loads from disk.
	return ProjectResourceLoader.get_cached_texture(TexturePaths.ACTIVE_ITEM_TRAY_FRAME_TEXTURE_PATH)


func get_art_slices(rect: Rect2) -> Array[Dictionary]:
	if rect == _art_rect and not _art_slices.is_empty():
		return _art_slices
	_art_rect = rect
	_art_slices = []
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return _art_slices
	var aperture := rect.grow(-rect.size.x * 4.0 / 50.0)
	var art_scale := aperture.size.x / SOURCE_APERTURE.size.x
	var left := aperture.position.x + (SOURCE_BOUNDS.position.x - SOURCE_APERTURE.position.x) * art_scale
	var top := aperture.position.y + (TOP_SPLIT - SOURCE_APERTURE.position.y) * art_scale
	var bottom := aperture.end.y + (BOTTOM_SPLIT - SOURCE_APERTURE.end.y) * art_scale
	var width := SOURCE_BOUNDS.size.x * art_scale
	var compact := rect.size.y / rect.size.x >= COMPACT_CAPACITY_RATIO
	var top_source := 164.0 if compact else SOURCE_BOUNDS.position.y
	var bottom_source := 1364.0 if compact else SOURCE_BOUNDS.end.y
	_append_cap(Rect2(left, aperture.position.y + (top_source - SOURCE_APERTURE.position.y) * art_scale,
		width, (TOP_SPLIT - top_source) * art_scale), top_source, TOP_SPLIT - top_source, compact, art_scale)
	_art_slices.append({"target": Rect2(left, top, width, maxf(0.0, bottom - top)),
		"source": Rect2(SOURCE_BOUNDS.position.x, TOP_SPLIT, SOURCE_BOUNDS.size.x, BOTTOM_SPLIT - TOP_SPLIT)})
	_append_cap(Rect2(left, bottom, width, (bottom_source - BOTTOM_SPLIT) * art_scale),
		BOTTOM_SPLIT, bottom_source - BOTTOM_SPLIT, compact, art_scale)
	return _art_slices


func _append_cap(target: Rect2, source_y: float, source_height: float, compact: bool, art_scale: float) -> void:
	if not compact:
		_art_slices.append({"target": target, "source": Rect2(272, source_y, 480, source_height)})
		return
	# At eight slots the adjacent boss/player orbs leave room only for the bezel.
	# Reuse straight rail spans, keeping flowers out of those neighboring HUDs.
	var edge := 116.0 * art_scale
	_art_slices.append({"target": Rect2(target.position, Vector2(edge, target.size.y)), "source": Rect2(272, source_y, 116, source_height)})
	_art_slices.append({"target": Rect2(target.position + Vector2(edge, 0), Vector2(target.size.x - edge * 2, target.size.y)), "source": Rect2(355, source_y, 10, source_height)})
	_art_slices.append({"target": Rect2(target.end.x - edge, target.position.y, edge, target.size.y), "source": Rect2(636, source_y, 116, source_height)})

func _init() -> void:
	_vertical_panel.bg_color = Color(0.07, 0.08, 0.125, 0.78)
	_vertical_panel.border_color = Color(0.47, 0.59, 0.75)
	_vertical_panel.set_border_width_all(1)
	_vertical_panel.set_corner_radius_all(6)


func draw_slot_panel(canvas: Node2D, rect: Rect2, fill_color: Color, border_color: Color, vertical: bool = false) -> void:
	if vertical:
		var texture := get_frame_texture()
		if texture != null:
			for slice: Dictionary in get_art_slices(rect):
				canvas.draw_texture_rect_region(texture, slice.target, slice.source, FRAME_MODULATE)
			return
		canvas.draw_style_box(_vertical_panel, rect)
		return
	canvas.draw_rect(rect, fill_color)
	canvas.draw_rect(rect, border_color, false, 1.0)
	canvas.draw_line(rect.position + Vector2(1.0, 1.0), Vector2(rect.end.x - 1.0, rect.position.y + 1.0), Color(1.0, 1.0, 1.0, 0.05), 1.0)
	canvas.draw_line(Vector2(rect.position.x + 1.0, rect.end.y - 1.0), rect.end - Vector2(1.0, 1.0), Color(0.0, 0.0, 0.0, 0.22), 1.0)

extends SceneTree

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const Geometry := preload("res://scripts/stages/stage1/stage1_pillar_layer_geometry.gd")
var _failures: Array[String] = []

# Only the CanvasItem annotation is relaxed in memory. Draw bodies, branches,
# constants and imported production owners are unchanged; Vulkan covers the
# actual typed CanvasItem path as the independent pixel gate.
class Recorder extends RefCounted:
	var textures: Array = []
	var rects: Array = []
	var lines: Array = []
	func draw_texture_rect(texture: Texture2D, rect: Rect2, _tile: bool, _color: Color = Color.WHITE) -> void:
		textures.append([texture, rect])
	func draw_texture_rect_region(texture: Texture2D, rect: Rect2, source: Rect2, _color: Color = Color.WHITE, _transpose: bool = false, _clip: bool = true) -> void:
		textures.append([texture, rect, source])
	func draw_rect(rect: Rect2, color: Color, filled: bool = true, _width: float = -1.0, _antialias: bool = false) -> void:
		rects.append([rect, color, filled])
	func draw_line(from: Vector2, to: Vector2, _color: Color, _width: float = -1.0, _aa: bool = false) -> void:
		lines.append([from, to])
	func draw_circle(_pos: Vector2, _radius: float, _color: Color, _filled: bool = true, _width: float = -1.0, _aa: bool = false) -> void:
		pass
	func draw_arc(_pos: Vector2, _radius: float, _start: float, _end: float, _points: int, _color: Color, _width: float = -1.0, _aa: bool = false) -> void:
		pass

class Layers extends RefCounted:
	var clouds := 0
	var trees := 0
	var butterflies := 0
	var borders := 0
	var shine := 0
	func draw_hanji_subtle_borders(_c, _v, _r, _s) -> void:
		borders += 1
	func draw_game_border_shine(_c, _r, _s, _t, _q, _a) -> void:
		shine += 1
	func draw_cloud_motion_layers(_c, _tex, _v, _o, _z, _s, _t, _q, _m) -> void:
		clouds += 1
	func draw_tree_motion_layers(_c, _tex, _v, _o, _z, _s, _shakes, _extra) -> void:
		trees += 1
	func draw_butterflies(_c, _tex, _b, _v, _o, _z, _s, _t, _q) -> void:
		butterflies += 1
	func draw_tree_drop_petals(_c, _p, _q) -> void:
		pass
	func draw_floating_petals(_c, _p, _q) -> void:
		pass

func _adapt(path: String) -> GDScript:
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string(path).replace("canvas: CanvasItem", "canvas")
	_expect(script.reload() == OK, "production canvas adapter compiles " + path)
	return script

func _init() -> void:
	var renderer_script := _adapt("res://scripts/stages/stage1/stage1_playfield_renderer.gd")
	var background_script := _adapt("res://scripts/stages/stage1/stage1_pillar_background.gd")
	var renderer: Object = renderer_script.new()
	# This seal covers the legacy/missing-art border route; the watercolor seal
	# separately verifies the imported wide floor and its preserved marks.
	renderer.watercolor_arena.load_attempted = true
	# 실플레이 14차(2026-09-17): 바닥은 비트맵이 아니라 프리웜이 구운 판석 텍스처(3층 방식). 비트맵 키는 무시된다.
	var floor_tex := ImageTexture.create_from_image(Image.create_empty(760, 750, false, Image.FORMAT_RGBA8))
	var border_tex := ImageTexture.create_from_image(Image.create_empty(760, 750, false, Image.FORMAT_RGBA8))
	renderer.prewarm_runtime_assets()
	var baked_floor: Texture2D = renderer.get_floor_texture()
	_expect(baked_floor != null and baked_floor.get_size() == Vector2(Policy.width_for_stage(1), 750), "prewarm bakes the flagstone floor at the production width")
	for width: float in [Policy.STAGE1_PLAYFIELD_WIDTH, 760.0]:
		var wide := width > 760.0
		var canvas := Recorder.new()
		renderer.draw(canvas, {"width": width, "height": 750.0, "stage1_center_background_texture": floor_tex, "stage1_center_border_texture": border_tex}, Vector2.ZERO)
		var floor_calls := 0
		var border_calls := 0
		var shadows := 0
		var bitmap_calls := 0
		for call in canvas.textures:
			if call[0] == baked_floor:
				floor_calls += 1
			if call[0] == floor_tex:
				bitmap_calls += 1
			if call[0] == border_tex:
				border_calls += 1
		_expect(bitmap_calls == 0, "retired bitmap floor is never drawn")
		for call in canvas.rects:
			if call[1] == renderer.STAGE1_POST_BORDER_SHADOW:
				shadows += 1
		_expect(floor_calls == (1 if wide else 0), "wide draws the prewarmed production-width floor once; legacy 760 bakes its own width")
		var floor_textures := 0
		for call in canvas.textures:
			if call[0] is Texture2D and call[0] != border_tex and call[0] != floor_tex:
				floor_textures += 1
		_expect(floor_textures == 1, "exactly one floor texture draw at any width (no mirror strips)")
		_expect(border_calls == (0 if wide else 1), "bitmap border wide off / legacy on")
		_expect(shadows == (0 if wide else 1), "post border shadow wide off / legacy on")
		var perimeter_lines := 0
		for line in canvas.lines:
			if line[0].y == 0.0 and line[1].y == 750.0 and line[0].x == line[1].x:
				perimeter_lines += 1
		_expect(perimeter_lines == 0, "cyber perimeter lines retired on both widths")
		var full_field_rects := 0
		for call in canvas.rects:
			if call[0] == Rect2(0.0, 0.0, width, 750.0) and call[1] != renderer.STAGE1_POST_BORDER_SHADOW:
				full_field_rects += 1
		_expect(full_field_rects == 0, "no full-field mood/ink grade rect remains over the baked floor")
		canvas.rects.clear()
		renderer._draw_stage1_danjeong_border(canvas, width, 750.0, 1.0)
		_expect(canvas.rects.is_empty() if wide else not canvas.rects.is_empty(), "procedural border bands wide off / legacy on")
		var background: Object = background_script.new()
		var layers := Layers.new()
		background.hanji_texture = floor_tex
		background.layer_renderer = layers
		var size := Vector2(width, 750)
		var offset := Vector2(0, 0) if wide else Vector2(260, 25)
		var view := size if wide else Vector2(1280, 800)
		background.draw(canvas, view, offset, size, width)
		_expect(layers.clouds == (0 if wide else 1) and layers.trees == layers.clouds and layers.butterflies == layers.clouds, "decor removed from wide rear pass")
		background.draw_edge_decor_overlay(canvas, view, offset, size)
		_expect(layers.clouds == 1 and layers.trees == 1 and layers.butterflies == 1, "decor emitted once after field")
		_expect(layers.borders == (0 if wide else 1) and layers.shine == layers.borders, "hanji border and shine")
		if wide:
			background.draw_pillar_background_overlay(canvas, view, offset, size, width)
			_expect(layers.clouds == 1 and layers.shine == 0, "secondary retained overlay does not duplicate decor")
	var geometry := Geometry.new()
	_expect(geometry.get_side_rect("left", Vector2(1334, 750), Vector2.ZERO, Vector2(1334, 750)) == Rect2(0, 0, 90, 750), "wide left inset 90")
	_expect(geometry.get_side_rect("right", Vector2(1334, 750), Vector2.ZERO, Vector2(1334, 750)) == Rect2(1244, 0, 90, 750), "wide right inset 90")
	_expect(geometry.get_side_rect("left", Vector2(1280, 800), Vector2(260, 25), Vector2(760, 750)) == Rect2(0, 0, 260, 800), "legacy side region unchanged")
	if _failures.is_empty():
		print("stage1_playfield_full_bleed_border_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

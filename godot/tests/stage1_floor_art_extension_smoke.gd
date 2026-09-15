extends SceneTree

const Art := preload("res://scripts/stages/stage1/stage1_floor_art_extension.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")

class CanvasRecorder extends RefCounted:
	var calls: Array[Dictionary] = []
	func draw_texture_rect(_texture: Texture2D, rect: Rect2, tile: bool) -> void:
		calls.append({"rect": rect, "tile": tile})
	func draw_texture_rect_region(_texture: Texture2D, rect: Rect2, source: Rect2) -> void:
		calls.append({"rect": rect, "source": source})

var _failures: Array[String] = []

func _init() -> void:
	var source := Image.create(760, 750, false, Image.FORMAT_RGBA8)
	var texture := ImageTexture.create_from_image(source)
	var canvas := CanvasRecorder.new()
	var width := Policy.width_for_stage(1)
	var gap := (width - 760.0) * 0.5
	Art.draw_floor(canvas, texture, width, 750.0)
	_expect(canvas.calls.size() == 3, "wide floor has center and two mirror strips")
	if canvas.calls.size() == 3:
		_expect(canvas.calls[0].rect == Rect2(gap, 0, 760, 750), "unscaled centered floor")
		_expect(canvas.calls[1].rect == Rect2(0, 0, -gap, 750), "left mirror fills gap")
		_expect(canvas.calls[1].source == Rect2(0, 0, gap, 750), "left source edge")
		_expect(canvas.calls[2].rect == Rect2(width - gap, 0, -gap, 750), "right mirror fills gap")
		_expect(canvas.calls[2].source == Rect2(760.0 - gap, 0, gap, 750), "right source edge")
	canvas.calls.clear()
	Art.draw_border(canvas, texture, width, 750.0)
	_expect(canvas.calls.size() == 10, "four corners, four horizontal tiles, two vertical strips")
	var top_count := 0
	var bottom_count := 0
	for call in canvas.calls:
		_expect(call.has("source"), "wide border uses regions")
		if not call.has("source"):
			continue
		_expect(call.rect.size == call.source.size, "border regions preserve pixel scale")
		if call.rect.position.x == 11.0 or call.rect.position.x == 749.0:
			if call.rect.position.y == 0.0:
				top_count += 1
			if call.rect.position.y == 739.0:
				bottom_count += 1
	_expect(top_count == 2 and bottom_count == 2, "top and bottom tile independently")
	for method in ["draw_floor", "draw_border"]:
		canvas.calls.clear()
		if method == "draw_floor":
			Art.draw_floor(canvas, texture, 760.0, 750.0)
		else:
			Art.draw_border(canvas, texture, 760.0, 750.0)
		_expect(canvas.calls == [{"rect": Rect2(0, 0, 760, 750), "tile": false}], "760 exact legacy draw")
	if _failures.is_empty():
		print("stage1_floor_art_extension_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

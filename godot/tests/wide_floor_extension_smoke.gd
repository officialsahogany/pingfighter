extends SceneTree

const Floor := preload("res://scripts/stages/common/wide_floor_extension.gd")

class CanvasRecorder extends RefCounted:
	var calls: Array[Dictionary] = []
	func draw_texture_rect_region(_texture: Texture2D, rect: Rect2, source: Rect2, color: Color = Color.WHITE) -> void:
		calls.append({"rect": rect, "source": source, "color": color})

var _failures: Array[String] = []

func _init() -> void:
	var texture := ImageTexture.create_from_image(Image.create(1520, 1500, false, Image.FORMAT_RGBA8))
	var canvas := CanvasRecorder.new()
	for scale in [1.0, 1080.0 / 750.0]:
		for stage in range(2, 8):
			canvas.calls.clear()
			var origin := Vector2(5, 9)
			Floor.draw_in_rect(canvas, texture, Rect2(origin, Vector2(1334, 750) * scale), 1334.0)
			_expect(canvas.calls.size() == 3, "three floor strips stage %d" % stage)
			if canvas.calls.size() != 3:
				continue
			_expect(canvas.calls[0].rect.is_equal_approx(Rect2(origin + Vector2(287, 0) * scale, Vector2(760, 750) * scale)), "center preserves legacy scale")
			_expect(canvas.calls[1].rect.is_equal_approx(Rect2(origin, Vector2(-287, 750) * scale)), "left mirror covers extension")
			_expect(canvas.calls[2].rect.is_equal_approx(Rect2(origin + Vector2(1047, 0) * scale, Vector2(-287, 750) * scale)), "right mirror covers extension")
			_expect(canvas.calls[1].source == Rect2(0, 0, 574, 1500), "double-resolution source sampled without bake")
	canvas.calls.clear()
	Floor.draw_in_rect(canvas, texture, Rect2(0, 0, 760, 750), 760.0)
	_expect(canvas.calls.size() == 1 and canvas.calls[0].source == Rect2(0, 0, 1520, 1500), "760 single legacy sample")
	_expect(Floor.is_wide_rect(Vector2(1920, 1080)), "framebuffer width normalization")
	_expect(not Floor.is_wide_rect(Vector2(760, 750) * 1.44), "760 framebuffer keeps border")
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("wide_floor_extension_smoke: ok stages=6 resolutions=2 legacy=760")
	quit(0 if _failures.is_empty() else 1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

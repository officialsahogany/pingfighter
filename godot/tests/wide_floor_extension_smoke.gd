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
	# 세로 레터박스 띠 채움(실플레이 8차, 2026-09-16): 위/아래 띠에 바닥 가장자리 rows 를 뒤집어(음수 높이) 이어붙인다.
	canvas.calls.clear()
	Floor.draw_in_rect(canvas, texture, Rect2(0, 0, 1334, 750), 1334.0, Color.WHITE, Rect2(), 40.0, 50.0)
	_expect(canvas.calls.size() == 9, "floor + two bands = nine strips (%d)" % canvas.calls.size())
	if canvas.calls.size() == 9:
		var above: Dictionary = canvas.calls[3]
		var below: Dictionary = canvas.calls[6]
		_expect(above.rect.is_equal_approx(Rect2(287, -40, 760, -40)), "top band centre strip sits above the field, flipped (%s)" % str(above.rect))
		_expect(above.source.is_equal_approx(Rect2(0, 0, 1520, 80)), "top band samples the floor's top rows (%s)" % str(above.source))
		_expect(below.rect.is_equal_approx(Rect2(287, 750, 760, -50)), "bottom band centre strip sits below the field, flipped (%s)" % str(below.rect))
		_expect(below.source.is_equal_approx(Rect2(0, 1400, 1520, 100)), "bottom band samples the floor's bottom rows (%s)" % str(below.source))
		_expect(canvas.calls[4].rect.is_equal_approx(Rect2(0, -40, -287, -40)) and canvas.calls[8].rect.is_equal_approx(Rect2(1047, 750, -287, -50)), "band side mirrors follow the horizontal composition")
	canvas.calls.clear()
	Floor.draw_in_rect(canvas, texture, Rect2(0, 0, 1334, 750), 1334.0, Color.WHITE, Rect2(), 0.0, 0.0)
	_expect(canvas.calls.size() == 3, "no band → no extra strips")
	_expect(is_equal_approx(Floor.vertical_band_field_px({"game_offset": Vector2(0.0, 49.9), "render_scale": 1.195}), 49.9 / 1.195), "band helper converts the letterbox to field units")
	_expect(is_zero_approx(Floor.vertical_band_field_px({"game_offset": Vector2(0.0, 0.27), "render_scale": 1.44}) - 0.27 / 1.44) and is_zero_approx(Floor.vertical_band_field_px({})), "band helper defaults to zero")
	_expect(Floor.is_wide_rect(Vector2(1920, 1080)), "framebuffer width normalization")
	_expect(not Floor.is_wide_rect(Vector2(760, 750) * 1.44), "760 framebuffer keeps border")
	# PW-10 E(실플레이 10차, 2026-09-16): 그레이드 확장 사각형 — 풀블리드면 위·아래 띠까지, 760 이면 필드 사각형 그대로.
	var band_context := {"game_offset": Vector2(0.0, 49.9), "render_scale": 1.195}
	var grade := Floor.grade_rect(band_context, 1334.0, 750.0)
	_expect(is_equal_approx(grade.position.y, -49.9 / 1.195) and grade.position.x == 0.0 and grade.size.x == 1334.0, "grade rect starts one band above the field (%s)" % str(grade))
	_expect(is_equal_approx(grade.end.y, 750.0 + 49.9 / 1.195), "grade rect ends one band below the field")
	_expect(is_equal_approx(Floor.grade_band_field_px(band_context, 1334.0), 49.9 / 1.195), "grade band helper converts the letterbox to field units")
	_expect(Floor.grade_rect(band_context, 760.0, 750.0) == Rect2(0, 0, 760, 750) and Floor.grade_band_field_px(band_context, 760.0) == 0.0, "760 legacy grade rect is the field rect (band ignored)")
	_expect(Floor.grade_rect({}, 1334.0, 750.0) == Rect2(0, 0, 1334, 750), "no letterbox → field rect")
	_expect(Floor.grade_rect({"game_offset": Vector2(120.0, 0.0), "render_scale": 1.0}, 1334.0, 750.0) == Rect2(0, 0, 1334, 750), "horizontal letterbox only → no vertical band")
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("wide_floor_extension_smoke: ok stages=6 resolutions=2 legacy=760")
	quit(0 if _failures.is_empty() else 1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

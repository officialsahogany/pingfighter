extends SceneTree

# 실플레이 15차(2026-09-17): "3층 맵도 정리만, 기존 패턴 동일하게".
# 계약: 3층 바닥 무늬(50px 격자·마모 리듬·국면 색)는 캐시 그대로. 풀블리드에서는 760 캐시 + 거울 스트립(이음새에 20px
# 가는 칸) 대신 운영 폭을 타일 배수로 올린 텍스처(1334 → 1350)를 프리웜이 굽고, 가운데 1334 창을 1:1 로 잘라 그린다
# (양끝 42px 대칭 조각, 이음새 없음). 세로 띠는 가장자리 rows 뒤집기. 760 레거시 경로는 무변.
const Renderer := preload("res://scripts/stages/stage3/stage3_playfield_renderer.gd")
const Cache := preload("res://scripts/stages/stage3/stage3_playfield_texture_cache.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const WIDE := 1334.0
const HEIGHT := 750.0

var _failures: Array[String] = []


class Recorder extends RefCounted:
	var calls: Array = []
	func draw_rect(rect: Rect2, color: Color, filled: bool = true, _width: float = -1.0, _aa: bool = false) -> void:
		calls.append({"kind": "rect", "rect": rect, "color": color, "filled": filled})
	func draw_texture_rect(texture: Texture2D, rect: Rect2, _tile: bool, color: Color = Color.WHITE, _transpose: bool = false) -> void:
		calls.append({"kind": "texture", "rect": rect, "color": color, "texture": texture})
	func draw_texture_rect_region(texture: Texture2D, rect: Rect2, source: Rect2, color: Color = Color.WHITE, _transpose: bool = false, _clip: bool = true) -> void:
		calls.append({"kind": "texture_region", "rect": rect, "source": source, "color": color, "texture": texture})
	func draw_line(from: Vector2, to: Vector2, color: Color, _width: float = -1.0, _aa: bool = false) -> void:
		calls.append({"kind": "line", "from": from, "to": to, "color": color})
	func draw_polyline(points: PackedVector2Array, color: Color, _width: float = -1.0, _aa: bool = false) -> void:
		calls.append({"kind": "polyline", "points": points, "color": color})
	func draw_circle(pos: Vector2, radius: float, color: Color, _filled: bool = true, _width: float = -1.0, _aa: bool = false) -> void:
		calls.append({"kind": "circle", "pos": pos, "radius": radius, "color": color})
	func draw_arc(pos: Vector2, radius: float, start: float, end: float, _points: int, color: Color, _width: float = -1.0, _aa: bool = false) -> void:
		calls.append({"kind": "arc", "pos": pos, "radius": radius, "start": start, "end": end, "color": color})
	func draw_colored_polygon(points: PackedVector2Array, color: Color, _uvs: PackedVector2Array = PackedVector2Array(), _texture: Texture2D = null) -> void:
		calls.append({"kind": "polygon", "points": points, "color": color})
	func draw_polygon(points: PackedVector2Array, colors: PackedColorArray, _uvs: PackedVector2Array = PackedVector2Array(), _texture: Texture2D = null) -> void:
		calls.append({"kind": "polygon", "points": points, "color": colors[0] if colors.size() > 0 else Color.WHITE})
	func draw_primitive(points: PackedVector2Array, colors: PackedColorArray, _uvs: PackedVector2Array, _texture: Texture2D = null) -> void:
		calls.append({"kind": "primitive", "points": points, "color": colors[0] if colors.size() > 0 else Color.WHITE})
	func draw_set_transform(position: Vector2, rotation: float = 0.0, scale: Vector2 = Vector2.ONE) -> void:
		calls.append({"kind": "transform", "position": position, "rotation": rotation, "scale": scale})


func _init() -> void:
	_padding_and_prewarm()
	_wide_draw_is_seamless()
	_legacy_unchanged()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("stage3_playfield_floor_seam_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _adapt(path: String) -> GDScript:
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string(path).replace("canvas: CanvasItem", "canvas")
	_expect(script.reload() == OK, "production canvas adapter compiles " + path)
	return script


func _padding_and_prewarm() -> void:
	_expect(Renderer._padded_cache_width(1334.0) == 1350 and Renderer._padded_cache_width(1350.0) == 1350 and Renderer._padded_cache_width(760.0) == 800, "cache width rounds up to the 50px tile (1334→1350)")
	var renderer: Object = _adapt("res://scripts/stages/stage3/stage3_playfield_renderer.gd").new()
	_expect(renderer.get_floor_texture() == null, "no floor texture before prewarm (GRT-003)")
	renderer.prewarm_assets()
	var baked: Texture2D = renderer.get_floor_texture()
	var expected_width: int = Renderer._padded_cache_width(Policy.width_for_stage(3)) if Policy.is_full_bleed(Policy.width_for_stage(3)) else int(Policy.width_for_stage(3))
	_expect(baked != null and baked.get_size() == Vector2(expected_width, 750), "prewarm bakes the padded production-width floor for the current phase (%s)" % [str(baked.get_size()) if baked != null else "null"])
	_expect(int(renderer.get_performance_snapshot().get("checker_texture_cache_count", 0)) >= 3, "all three emotional phases are prewarmed")
	# 무늬 동일: 1350 텍스처의 왼쪽 760 창은 760 텍스처와 픽셀 단위로 같다(같은 타일 인덱스 → 같은 리듬).
	var cache := Cache.new()
	var wide_image: Image = cache.get_checker_texture(1350, 750, 0).get_image()
	var legacy_image: Image = cache.get_checker_texture(760, 750, 0).get_image()
	var mismatches := 0
	for y in range(5, 750, 37):
		for x in range(5, 750, 23):
			if wide_image.get_pixel(x, y) != legacy_image.get_pixel(x, y):
				mismatches += 1
	_expect(mismatches == 0, "the padded bake keeps the legacy tile pattern pixel for pixel (%d mismatches)" % mismatches)


func _wide_draw_is_seamless() -> void:
	var renderer: Object = _adapt("res://scripts/stages/stage3/stage3_playfield_renderer.gd").new()
	renderer.prewarm_assets()
	var baked: Texture2D = renderer.get_floor_texture()
	var band := 50.0 / (1594.0 / 1334.0)
	var canvas := Recorder.new()
	renderer.draw(canvas, {"width": WIDE, "height": HEIGHT, "game_offset": Vector2(0.0, 50.0), "render_scale": 1594.0 / 1334.0}, Vector2.ZERO, null)
	var field := 0
	var above := 0
	var below := 0
	var other := 0
	var source_x := floorf((1350.0 - WIDE) * 0.5)
	for call in canvas.calls:
		if call.kind != "texture" and call.kind != "texture_region":
			continue
		if call.texture == renderer.statue_sealed_texture or call.texture == renderer.statue_awakened_texture:
			continue  # 중앙 봉인 석상 원판은 바닥이 아니다(stage3_center_seal_statue_smoke 가 봉인).
		if call.kind == "texture_region" and call.texture == baked:
			var rows := band * 750.0 / HEIGHT
			if call.rect == Rect2(0.0, 0.0, WIDE, HEIGHT) and call.source == Rect2(source_x, 0.0, WIDE, 750.0):
				field += 1
			elif call.rect == Rect2(0.0, -band, WIDE, -band) and call.source == Rect2(source_x, 0.0, WIDE, rows):
				above += 1
			elif call.rect == Rect2(0.0, HEIGHT, WIDE, -band) and call.source == Rect2(source_x, 750.0 - rows, WIDE, rows):
				below += 1
			else:
				other += 1
		else:
			other += 1
	_expect(field == 1 and above == 1 and below == 1, "wide floor = one centred 1:1 window of the padded bake + two band strips (field=%d above=%d below=%d)" % [field, above, below])
	_expect(other == 0, "no mirrored strips or other floor textures remain (%d)" % other)
	_expect(is_equal_approx(source_x, 8.0), "the 1334 window is centred in the 1350 bake (both edge slivers 42px)")


func _legacy_unchanged() -> void:
	var renderer: Object = _adapt("res://scripts/stages/stage3/stage3_playfield_renderer.gd").new()
	renderer.prewarm_assets()
	var canvas := Recorder.new()
	renderer.draw(canvas, {"width": 760.0, "height": HEIGHT}, Vector2.ZERO, null)
	var legacy_floor: Texture2D = renderer._get_checker_texture(760, 750, renderer.emotional_phase)
	var legacy := 0
	var regions := 0
	for call in canvas.calls:
		if call.kind == "texture" and call.texture == legacy_floor and call.rect == Rect2(0.0, 0.0, 760.0, HEIGHT):
			legacy += 1
		elif call.kind == "texture_region" and call.texture != renderer.statue_sealed_texture and call.texture != renderer.statue_awakened_texture:
			regions += 1
	_expect(legacy == 1 and regions == 0, "legacy 760 still draws its own 760 bake as one rect (%d rect, %d regions)" % [legacy, regions])

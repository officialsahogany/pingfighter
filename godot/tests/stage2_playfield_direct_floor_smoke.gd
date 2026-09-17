extends SceneTree

# 실플레이 15차(2026-09-17): 2층 맵을 3층처럼 직접 그린다 + 가운데 악어 얼굴 원상복구.
# 계약: 바닥 = 프리웜 step 4 가 운영 폭(1334)으로 굽는 어두운 정글 초록 단색 텍스처(무늬·얼룩·돌·낙엽 없음, "단색으로
# 깔끔하게") 한 장을 1:1 로(풀블리드 세로 띠 = 가장자리 rows 뒤집기). 옛 비트맵은 바닥으로 그리지 않는다. 얼굴·원의 가로 배율은
# 760 레거시(760/600) 상한이라 1334 에서도 760 과 같은 크기이고 전장 가운데(667)에 있다(옛 코드는 scale_x 2.22 로 늘어남).
const FloorTextureCache := preload("res://scripts/stages/stage2/stage2_playfield_texture_cache.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const WIDE := 1334.0
const HEIGHT := 750.0
const BAKE_BUDGET_USEC := 60000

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
	func draw_set_transform(position: Vector2, rotation: float = 0.0, scale: Vector2 = Vector2.ONE) -> void:
		calls.append({"kind": "transform", "position": position, "rotation": rotation, "scale": scale})


func _init() -> void:
	_bake_pixels()
	_prewarm_and_draw()
	_floor_art_route()
	_face_proportions()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("stage2_playfield_direct_floor_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _adapt(path: String) -> GDScript:
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string(path).replace("canvas: CanvasItem", "canvas")
	_expect(script.reload() == OK, "production canvas adapter compiles " + path)
	return script


func _near(a: Color, b: Color, tolerance: float = 2.5 / 255.0) -> bool:
	return absf(a.r - b.r) <= tolerance and absf(a.g - b.g) <= tolerance and absf(a.b - b.b) <= tolerance


func _bake_pixels() -> void:
	var cache: RefCounted = FloorTextureCache.new()
	var started := Time.get_ticks_usec()
	var image: Image = cache.build_floor_image(760, 750)
	var elapsed := Time.get_ticks_usec() - started
	_expect(elapsed < BAKE_BUDGET_USEC, "floor bake stays a prewarm-sized job (%d usec)" % elapsed)
	_expect(image.get_size() == Vector2i(760, 750), "bake is the full 760x750 field")
	# 단색: 어느 픽셀을 찍어도 FLOOR_COLOR 그대로(무늬·얼룩·돌·낙엽 없음).
	var off := 0
	for y in range(0, 750, 25):
		for x in range(0, 760, 20):
			if image.get_pixel(x, y) != FloorTextureCache.FLOOR_COLOR:
				off += 1
	_expect(off == 0, "floor is one solid colour with no pattern (%d off-colour samples)" % off)
	_expect(image.get_pixel(0, 0) == FloorTextureCache.FLOOR_COLOR and image.get_pixel(759, 749) == FloorTextureCache.FLOOR_COLOR, "corners are the floor colour too")
	var wide: Image = cache.build_floor_image(1334, 750)
	_expect(wide.get_pixel(1333, 0) == FloorTextureCache.FLOOR_COLOR and wide.get_pixel(667, 375) == FloorTextureCache.FLOOR_COLOR, "wide bake is the same solid colour")
	# 어두운 정글 초록: g 가 r·b 보다 뚜렷이 높고, 악어 얼굴(38,96,40)·중앙선보다 어둡다.
	var c := FloorTextureCache.FLOOR_COLOR
	_expect(c.g > c.r + 0.06 and c.g > c.b + 0.04 and c.g < 96.0 / 255.0 - 0.05, "solid colour is a dark jungle green (%s)" % str(c))


func _prewarm_and_draw() -> void:
	var renderer: Object = _adapt("res://scripts/stages/stage2/stage2_playfield_renderer.gd").new()
	_expect(renderer.get_floor_texture() == null, "a fresh renderer has no floor texture until prewarm (GRT-003)")
	renderer.prewarm_assets()
	var baked: Texture2D = renderer.get_floor_texture()
	var production_width := int(ceil(Policy.width_for_stage(2)))
	_expect(baked != null and baked.get_size() == Vector2(production_width, 750), "prewarm bakes the production-width floor")
	var before: int = int(renderer.floor_texture_cache.get_snapshot().floor_textures)
	var band := 50.0 / (1594.0 / 1334.0)
	var wide := Recorder.new()
	renderer.draw(wide, {"width": WIDE, "height": HEIGHT, "game_offset": Vector2(0.0, 50.0), "render_scale": 1594.0 / 1334.0}, Vector2.ZERO)
	var field := 0
	var above := 0
	var below := 0
	var bitmap_draws := 0
	for call in wide.calls:
		if call.kind == "texture" and call.texture == baked and call.rect == Rect2(0.0, 0.0, WIDE, HEIGHT):
			field += 1
		elif call.kind == "texture_region" and call.texture == baked:
			var rows: float = band * 750.0 / HEIGHT
			if call.rect == Rect2(0.0, -band, WIDE, -band) and call.source == Rect2(0.0, 0.0, WIDE, rows):
				above += 1
			elif call.rect == Rect2(0.0, HEIGHT, WIDE, -band) and call.source == Rect2(0.0, 750.0 - rows, WIDE, rows):
				below += 1
		elif (call.kind == "texture" or call.kind == "texture_region") and (call.texture == renderer.center_source_texture or call.texture == renderer.center_fallback_texture):
			bitmap_draws += 1
	_expect(field == 1 and above == 1 and below == 1, "wide draw = one 1:1 floor + top/bottom edge-row bands (field=%d above=%d below=%d)" % [field, above, below])
	_expect(bitmap_draws == 0, "retired centre-field bitmap is never drawn as the floor (%d)" % bitmap_draws)
	_expect(int(renderer.floor_texture_cache.get_snapshot().floor_textures) == before, "draw never bakes a new texture after prewarm")
	# 표시선·원·얼굴은 여전히 매 프레임 그려진다(초록 중앙선 = 전폭 line 2개 이상, 원 = polygon).
	var midlines := 0
	var polygons := 0
	for call in wide.calls:
		if call.kind == "line" and call.from.x == 0.0 and call.to.x == WIDE and is_equal_approx(call.from.y, HEIGHT * 0.5):
			midlines += 1
		if call.kind == "polygon":
			polygons += 1
	_expect(midlines >= 2 and polygons >= 4, "centre stadium line and crocodile ellipses still draw over the baked floor (lines %d, polygons %d)" % [midlines, polygons])
	var legacy := Recorder.new()
	renderer.draw(legacy, {"width": 760.0, "height": HEIGHT}, Vector2.ZERO)
	var legacy_floor := 0
	for call in legacy.calls:
		if call.kind == "texture" and call.texture != baked and call.texture is Texture2D and call.texture.get_size() == Vector2(760.0, HEIGHT) and call.rect == Rect2(0.0, 0.0, 760.0, HEIGHT):
			legacy_floor += 1
	_expect(legacy_floor == 1, "legacy 760 draws a 760-wide baked floor as one rect (%d)" % legacy_floor)


# 회화 바닥 경로(코덱스 imagegen 자산 대기): 자산이 없으면 단색 폴백(프리웜이 한 번만 존재 확인, 매 프레임 재탐색 없음),
# 자산을 주입하면 cover 크롭 1:1 + 띠 뒤집기로 깔고 단색 텍스처는 그리지 않는다.
func _floor_art_route() -> void:
	var renderer: Object = _adapt("res://scripts/stages/stage2/stage2_playfield_renderer.gd").new()
	renderer.prewarm_assets()
	_expect(renderer.floor_art_load_attempted, "prewarm checks the floor art path exactly once (GRT-004)")
	_expect(str(renderer.FLOOR_ART_PATH).ends_with("stage2_jungle_courtyard_floor_imagegen_v1.png"), "floor art path is the ordered jungle courtyard asset")
	if not ResourceLoader.exists(renderer.FLOOR_ART_PATH):
		_expect(not renderer.has_floor_art(), "without the asset the renderer keeps the solid fallback")
	var art := ImageTexture.create_from_image(Image.create_empty(2000, 1125, false, Image.FORMAT_RGBA8))
	renderer.floor_art_texture = art
	var baked: Texture2D = renderer.get_floor_texture()
	var band := 50.0 / (1594.0 / 1334.0)
	var wide := Recorder.new()
	renderer.draw(wide, {"width": WIDE, "height": HEIGHT, "game_offset": Vector2(0.0, 50.0), "render_scale": 1594.0 / 1334.0}, Vector2.ZERO)
	var field := 0
	var bands := 0
	var solid := 0
	for call in wide.calls:
		if call.kind == "texture_region" and call.texture == art:
			if call.rect == Rect2(0.0, 0.0, WIDE, HEIGHT):
				field += 1
				# 2000×1125 = 16:9, 전장 1334×750 = 16:9 → cover 크롭은 전체.
				_expect(absf(call.source.size.x - 2000.0) < 1.0 and absf(call.source.size.y - 1125.0) < 1.0 and absf(call.source.position.y) < 1.0, "cover crop keeps (almost) the whole 16:9 asset (%s)" % str(call.source))
			elif call.rect == Rect2(0.0, -band, WIDE, -band) or call.rect == Rect2(0.0, HEIGHT, WIDE, -band):
				bands += 1
		elif (call.kind == "texture" or call.kind == "texture_region") and call.texture == baked:
			solid += 1
	_expect(field == 1 and bands == 2, "floor art draws once 1:1 plus two flipped band strips (field=%d bands=%d)" % [field, bands])
	_expect(solid == 0, "solid fallback texture is not drawn under the art (%d)" % solid)
	var legacy := Recorder.new()
	renderer.draw(legacy, {"width": 760.0, "height": HEIGHT}, Vector2.ZERO)
	var legacy_art := 0
	for call in legacy.calls:
		if call.kind == "texture_region" and call.texture == art and call.rect == Rect2(0.0, 0.0, 760.0, HEIGHT):
			legacy_art += 1
			_expect(is_equal_approx(call.source.size.y, 1125.0) and call.source.size.x < 2000.0 and is_equal_approx(call.source.position.x, (2000.0 - call.source.size.x) * 0.5), "legacy 760 takes a centred cover crop of the art (%s)" % str(call.source))
	_expect(legacy_art == 1, "legacy 760 draws the art once (%d)" % legacy_art)


func _face_proportions() -> void:
	var renderer: Object = _adapt("res://scripts/stages/stage2/stage2_playfield_renderer.gd").new()
	_expect(is_equal_approx(renderer.FACE_SCALE_X_MAX, 760.0 / 600.0), "face x-scale cap is the 760 legacy ratio")
	var legacy_ring: Rect2 = renderer._center_ring_rect(760.0 / 600.0, 1.0)
	var wide_ring: Rect2 = renderer._center_ring_rect(minf(WIDE / 600.0, renderer.FACE_SCALE_X_MAX), 1.0, WIDE * 0.5)
	_expect(wide_ring.size == legacy_ring.size, "wide crocodile ring keeps the 760 size (%s vs %s)" % [str(wide_ring.size), str(legacy_ring.size)])
	_expect(is_equal_approx(wide_ring.get_center().x, WIDE * 0.5) and is_equal_approx(legacy_ring.get_center().x, 380.0), "ring is centred on the field at both widths")
	var stretched: Rect2 = renderer._center_ring_rect(WIDE / 600.0, 1.0, WIDE * 0.5)
	_expect(stretched.size.x > legacy_ring.size.x * 1.5, "control: an uncapped x-scale would stretch the ring (%s)" % str(stretched.size))
	# 운영 draw() 경로: 1334 에서 그려지는 원 폴리곤의 가로 폭이 760 과 같다(가장 넓은 폴리곤 = 바깥 원).
	var wide := Recorder.new()
	renderer.prewarm_assets()
	renderer.draw(wide, {"width": WIDE, "height": HEIGHT}, Vector2.ZERO)
	var legacy := Recorder.new()
	renderer.draw(legacy, {"width": 760.0, "height": HEIGHT}, Vector2.ZERO)
	var wide_span := _widest_polygon_span(wide.calls)
	var legacy_span := _widest_polygon_span(legacy.calls)
	_expect(wide_span.size.x > 100.0 and absf(wide_span.size.x - legacy_span.size.x) < 1.0, "the widest ellipse spans the same width at 1334 and 760 (%.1f vs %.1f)" % [wide_span.size.x, legacy_span.size.x])
	_expect(absf(wide_span.get_center().x - WIDE * 0.5) < 1.0, "the crocodile ring sits on the wide field centre (%.1f)" % wide_span.get_center().x)


func _widest_polygon_span(calls: Array) -> Rect2:
	var best := Rect2()
	for call in calls:
		if call.kind != "polygon":
			continue
		var points: PackedVector2Array = call.points
		if points.is_empty():
			continue
		var min_x := points[0].x
		var max_x := points[0].x
		for point in points:
			min_x = minf(min_x, point.x)
			max_x = maxf(max_x, point.x)
		if max_x - min_x > best.size.x:
			best = Rect2(min_x, 0.0, max_x - min_x, 1.0)
	return best

extends SceneTree

# 실플레이 15차(2026-09-17): 2층 맵을 3층처럼 직접 그린다 + 가운데 악어 얼굴 원상복구.
# 계약: 바닥 = 프리웜 step 4 가 운영 폭(1334)으로 굽는 정글 흙바닥 텍스처(격자 없음: 이끼·풀 얼룩 + 이끼 돌 + 낙엽 + 뿌리,
# 고정 시드 결정적) 한 장을 1:1 로(풀블리드 세로 띠 = 가장자리 rows 뒤집기). 옛 비트맵은 바닥으로 그리지 않는다. 얼굴·원의 가로 배율은
# 760 레거시(760/600) 상한이라 1334 에서도 760 과 같은 크기이고 전장 가운데(667)에 있다(옛 코드는 scale_x 2.22 로 늘어남).
const FloorTextureCache := preload("res://scripts/stages/stage2/stage2_playfield_texture_cache.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const WIDE := 1334.0
const HEIGHT := 750.0
const BAKE_BUDGET_USEC := 120000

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
	# 결정적: 같은 폭이면 픽셀까지 같다(연출 RNG 는 고정 시드 독립 인스턴스).
	var again: Image = cache.build_floor_image(760, 750)
	_expect(again.get_data() == image.get_data(), "bake is deterministic for the same size")
	# 정글 톤: 초록이 우세하고(평균 g > r, b), 얼룩 때문에 단색이 아니며(초록 편차), 격자·줄눈 같은 직선 이음새가 없다.
	var sum := Vector3.ZERO
	var samples: Array[float] = []
	var distinct := {}
	for y in range(20, 750, 70):
		for x in range(20, 760, 60):
			if absf(float(y) - 375.0) < 30.0:
				continue
			var c := image.get_pixel(x, y)
			sum += Vector3(c.r, c.g, c.b)
			samples.append(c.g)
			distinct[str(c)] = true
	var mean := sum / float(samples.size())
	var variance := 0.0
	for g in samples:
		variance += (g - mean.y) * (g - mean.y)
	var deviation := sqrt(variance / float(samples.size()))
	_expect(mean.y > mean.x + 0.03 and mean.y > mean.z + 0.05, "ground reads green (mean rgb %s)" % str(mean))
	_expect(deviation > 0.012, "moss/grass blotches vary the ground (green std %.4f)" % deviation)
	_expect(distinct.size() >= int(samples.size() * 0.6), "ground is organic, not flat tiles (%d distinct of %d)" % [distinct.size(), samples.size()])
	var seam_runs := 0
	for y in [40, 200, 560]:
		var run := 0
		var longest := 0
		for x in range(1, 760):
			if image.get_pixel(x, y) == image.get_pixel(x - 1, y):
				run += 1
				longest = maxi(longest, run)
			else:
				run = 0
		if longest >= 40:
			seam_runs += 1
	_expect(seam_runs == 0, "no straight flat runs (grid seams / tile bodies) across the ground (%d rows)" % seam_runs)
	# 돌: 760 에 14개, 악어 원·중앙선을 피해 놓이고 몸통 픽셀은 돌색.
	var stones: Array = FloorTextureCache.stone_specs(760, 750)
	_expect(stones.size() == 14, "760 field seeds 14 mossy stones (%d)" % stones.size())
	var stones_clear := true
	var stone_pixels := 0
	for stone in stones:
		var pos: Vector2 = stone["pos"]
		var radius: Vector2 = stone["radius"]
		if pos.distance_to(Vector2(380.0, 375.0)) < 110.0 or absf(pos.y - 375.0) < 26.0:
			stones_clear = false
		if _near(image.get_pixel(int(pos.x), int(pos.y + radius.y * 0.1)), FloorTextureCache.STONE, 6.0 / 255.0):
			stone_pixels += 1
	_expect(stones_clear, "stones keep clear of the crocodile ring and the centre line")
	# 낙엽은 돌 뒤에 굽히므로 몇 개는 잎이 돌 위에 떨어질 수 있다(정글답게). 대다수는 돌색 그대로.
	_expect(stone_pixels >= stones.size() - 4, "most stone bodies are baked in stone grey (%d of %d)" % [stone_pixels, stones.size()])
	# 낙엽: 70개, 초록 잎은 초록·갈색 잎은 붉은 기.
	var leaves: Array = FloorTextureCache.leaf_specs(760, 750)
	_expect(leaves.size() == 70, "760 field seeds 70 leaves (%d)" % leaves.size())
	var leaf_hits := 0
	for leaf in leaves:
		var c := image.get_pixel(int(leaf["pos"].x), int(leaf["pos"].y))
		if leaf["color"] == FloorTextureCache.LEAF_BROWN:
			if c.r > c.g:
				leaf_hits += 1
		elif c.g > c.r + 0.06:
			leaf_hits += 1
	_expect(leaf_hits >= leaves.size() - 4, "leaf centres carry their leaf colour (%d of %d)" % [leaf_hits, leaves.size()])
	# 뿌리: 4가닥, 가장자리에서 시작해 6점 이상, 선 위 픽셀은 갈색(r >= g).
	var roots: Array = FloorTextureCache.root_specs(760, 750)
	_expect(roots.size() == 4, "760 field seeds 4 roots (%d)" % roots.size())
	var root_hits := 0
	for root in roots:
		var points: PackedVector2Array = root["points"]
		var start: Vector2 = points[0]
		var on_edge := is_zero_approx(start.x) or is_zero_approx(start.y) or is_equal_approx(start.x, 760.0) or is_equal_approx(start.y, 750.0)
		var mid: Vector2 = (points[0] + points[1]) * 0.5
		var inside := mid.x >= 0.0 and mid.x < 760.0 and mid.y >= 0.0 and mid.y < 750.0
		var c := image.get_pixel(int(mid.x), int(mid.y)) if inside else Color.BLACK
		if points.size() >= 6 and on_edge and (not inside or c.r >= c.g):
			root_hits += 1
	_expect(root_hits == roots.size(), "roots start at an edge, wind 6+ points and bake brown (%d of %d)" % [root_hits, roots.size()])
	# 폭에 비례한 밀도: 1334 는 돌 25·잎 123.
	_expect(FloorTextureCache.stone_specs(1334, 750).size() == 25 and FloorTextureCache.leaf_specs(1334, 750).size() == 123, "wide field scales stone/leaf counts with width")
	_expect(FloorTextureCache.SOIL_BASE.g > FloorTextureCache.SOIL_BASE.r and FloorTextureCache.MOSS_LIGHT.g > FloorTextureCache.MOSS_LIGHT.r + 0.08, "jungle palette is green-leaning")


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

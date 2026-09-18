extends SceneTree

# 실플레이 14차(2026-09-17): 1층 맵을 3층처럼 직접 그린다.
# 계약: 바닥 = 부팅 프리웜 때 운영 폭(1334)으로 한 번 굽는 절차 텍스처(높이 50 박석을 줄마다 엇갈려 깐 running bond,
# 폭 80~120 결정적 순환 + 줄눈 + 놋쇠 경기장 표시선). 실플레이 15차(2026-09-17): 3층의 정사각 격자와 다른 무늬.
# draw() 는 캐시된 텍스처 한 장을 1:1 로 그린다(풀블리드 세로 띠 = 가장자리 rows 뒤집기). 비트맵 바닥·무드·먹·사이버 그레이드
# 겹은 폐기. 착지 인트로의 경기장 미리보기는 레지스트리 비생성 조회로 같은 렌더러 캐시 텍스처를 받는다.
const FloorTextureCache := preload("res://scripts/stages/stage1/stage1_playfield_texture_cache.gd")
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
	func draw_set_transform(position: Vector2, rotation: float = 0.0, scale: Vector2 = Vector2.ONE) -> void:
		calls.append({"kind": "transform", "position": position, "rotation": rotation, "scale": scale})


class IntroOwner extends RefCounted:
	var battle_textures: Dictionary = {}
	var current_stage: int = 1


# 레지스트리 스텁: get_cached_instance 는 비생성 조회(없으면 null), get_instance 는 호출되면 안 된다.
class IntroRegistry extends RefCounted:
	var actor_renderer: Object = null
	var instantiations := 0
	func get_cached_instance(key: String) -> Object:
		return actor_renderer if key == "stage1_actor_renderer" else null
	func get_instance(_key: String) -> Object:
		instantiations += 1
		return null


class ActorStub extends RefCounted:
	var playfield_renderer: Object = null


func _init() -> void:
	_bake_pixels()
	_cache_and_prewarm()
	_production_draw()
	_landing_intro_preview()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("stage1_playfield_direct_floor_smoke: ok")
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


func _fallback_renderer() -> Object:
	var script := _adapt("res://scripts/stages/stage1/stage1_playfield_renderer.gd")
	var renderer: Object = script.new()
	# Preserve these flagstone/760 contracts as the missing-watercolor reverse leg.
	# Normal imported-art routing is covered by stage1_watercolor_arena_smoke.
	renderer.watercolor_arena.load_attempted = true
	return renderer


func _bake_pixels() -> void:
	var started := Time.get_ticks_usec()
	var image: Image = FloorTextureCache.new().build_floor_image(760, 750)
	var elapsed := Time.get_ticks_usec() - started
	_expect(elapsed < BAKE_BUDGET_USEC, "floor bake stays a prewarm-sized job (%d usec)" % elapsed)
	_expect(image.get_size() == Vector2i(760, 750), "bake is the full 760x750 field")
	# 판석: 격자 첫 줄/열은 줄눈, 안쪽은 세 가지 돌색 중 하나, 상단 2px 아래 마모 하이라이트.
	var stones := [FloorTextureCache.STONE_BASE, FloorTextureCache.STONE_ALTERNATE, FloorTextureCache.STONE_SHADED]
	var interior := image.get_pixel(25, 25)
	var interior_ok := false
	for stone in stones:
		if _near(interior, stone):
			interior_ok = true
	_expect(interior_ok, "tile interior is one of the flagstone tones (%s)" % str(interior))
	# 박석: 줄눈은 50px 줄 경계(y = 50k)와 slab_edges 가 주는 판석 모서리에 있고, 이웃 줄은 모서리가 어긋난다(엇갈림).
	_expect(_near(image.get_pixel(25, 50), FloorTextureCache.STONE_GROUT) and _near(image.get_pixel(400, 100), FloorTextureCache.STONE_GROUT), "row grout lines sit on the 50px row boundaries")
	var row0: PackedInt32Array = FloorTextureCache.slab_edges(760, 0)
	var row1: PackedInt32Array = FloorTextureCache.slab_edges(760, 1)
	_expect(row0.size() >= 6 and row0[0] < 0 and row0[row0.size() - 1] < 760, "row 0 spans the width with a leading partial slab (%d slabs)" % row0.size())
	var edge_grout := 0
	var edge_checks := 0
	for edge in row0:
		if edge >= 1 and edge < 759:
			edge_checks += 1
			if _near(image.get_pixel(edge, 25), FloorTextureCache.STONE_GROUT) and _near(image.get_pixel(edge - 1, 25), FloorTextureCache.STONE_GROUT):
				edge_grout += 1
	_expect(edge_checks >= 5 and edge_grout == edge_checks, "every slab edge in row 0 is a 2px grout seam (%d of %d)" % [edge_grout, edge_checks])
	var staggered := true
	for edge in row1:
		if edge >= 1 and edge < 759 and row0.has(edge):
			staggered = false
	_expect(staggered and row1[0] != row0[0], "row 1 is offset from row 0 (running bond, no shared vertical seams)")
	var widths := {}
	for index in range(1, row0.size() - 1):
		widths[row0[index + 1] - row0[index]] = true
	_expect(widths.size() >= 3, "slab widths vary within a row (%s)" % str(widths.keys()))
	var slab_interior := image.get_pixel(row0[1] + 20, 25)
	_expect(not _near(slab_interior, FloorTextureCache.STONE_GROUT), "slab body between seams is stone, not grout")
	var worn_x: int = FloorTextureCache.slab_edges(760, 1)[1] + 20
	var worn := image.get_pixel(worn_x, 52)
	_expect(worn.r > image.get_pixel(worn_x, 60).r - 0.001 and not _near(worn, FloorTextureCache.STONE_GROUT), "worn highlight row is at least as bright as the slab body")
	var tones := {}
	var marks := Rect2(380.0 - 92.0, 375.0 - 92.0, 184.0, 184.0)
	for row in range(0, 15):
		var y := row * 50
		if y <= 377 and y + 50 >= 372:
			continue  # 중앙선이 지나는 줄은 제외
		var edges: PackedInt32Array = FloorTextureCache.slab_edges(760, row)
		for index in range(edges.size()):
			var left := maxi(0, edges[index])
			var right := mini(760, edges[index + 1] if index + 1 < edges.size() else 760)
			if right - left < 24:
				continue
			var slab := Rect2(left, y, right - left, 50.0)
			if slab.intersects(marks):
				continue  # 원이 지나는 판석은 제외
			var key := str(image.get_pixel(left + 12, y + 12))
			tones[key] = int(tones.get(key, 0)) + 1
	_expect(tones.size() == 3, "wear variation uses all three stone tones (%s)" % str(tones))
	# 경기장 표시선: 원 밖 중앙선은 놋쇠, 원 안은 돌(선이 원에서 끊긴다), 원환과 중심점은 놋쇠, 선 아래 1px 그림자.
	_expect(_near(image.get_pixel(100, 375), FloorTextureCache.LINE_BRASS), "centre line outside the circle is brass")
	_expect(_near(image.get_pixel(700, 374), FloorTextureCache.LINE_BRASS), "centre line spans to the right edge")
	var inside := image.get_pixel(340, 375)
	var inside_stone := false
	for stone in stones:
		if _near(inside, stone):
			inside_stone = true
	_expect(inside_stone, "centre line is broken inside the circle (%s)" % str(inside))
	_expect(_near(image.get_pixel(380, 375), FloorTextureCache.LINE_BRASS), "centre dot is brass")
	var ring := image.get_pixel(380 + 88, 375)
	_expect(ring.r > 0.55 and ring.g > 0.45, "circle ring at r=88 reads brass (%s)" % str(ring))
	# 선은 373~375 세 줄(반폭 1.5), 그림자는 바로 아래 376 한 줄.
	var shadow := image.get_pixel(100, 376)
	var below := image.get_pixel(100, 380)
	_expect(shadow.r < below.r - 0.02, "1px shadow row under the centre line is darker than the floor (%s vs %s)" % [str(shadow), str(below)])
	_expect(_near(image.get_pixel(100, 373), FloorTextureCache.LINE_BRASS) and not _near(image.get_pixel(100, 372), FloorTextureCache.LINE_BRASS), "centre line is exactly three rows tall")


func _cache_and_prewarm() -> void:
	var cache: RefCounted = FloorTextureCache.new()
	_expect(cache.peek_floor_texture(760, 750) == null, "peek never bakes (null on a fresh cache)")
	var first: Texture2D = cache.get_floor_texture(760, 750)
	_expect(first != null and cache.get_floor_texture(760, 750) == first, "cache returns the same texture for the same key")
	_expect(cache.peek_floor_texture(760, 750) == first, "peek sees the baked texture")
	cache.clear()
	_expect(cache.peek_floor_texture(760, 750) == null, "clear drops the baked texture")
	var wide_bake: Image = cache.build_floor_image(int(WIDE), 750)
	_expect(_near(wide_bake.get_pixel(int(WIDE) * 0.5 - 300, 375), FloorTextureCache.LINE_BRASS) and _near(wide_bake.get_pixel(667, 375), FloorTextureCache.LINE_BRASS), "wide bake keeps the centre line and dot on the 1334 centre")
	var wide_row0: PackedInt32Array = FloorTextureCache.slab_edges(int(WIDE), 0)
	_expect(wide_row0.size() > FloorTextureCache.slab_edges(760, 0).size() and _near(wide_bake.get_pixel(wide_row0[wide_row0.size() - 1], 25), FloorTextureCache.STONE_GROUT), "wide bake lays more slabs per row and seams reach the far edge")
	var renderer: Object = _fallback_renderer()
	_expect(renderer.get_floor_texture() == null, "a fresh renderer has no floor texture until prewarm (instance-owned cache, GRT-003)")
	var finished: bool = renderer.prewarm_runtime_assets_step()
	var production_width := int(ceil(Policy.width_for_stage(1)))
	_expect(not finished and renderer.get_floor_texture() != null and renderer.get_floor_texture().get_size() == Vector2(production_width, 750), "prewarm step 0 bakes the production-width floor (GRT-003: not in draw)")
	_expect(renderer.get_floor_texture() == renderer.floor_texture_cache.peek_floor_texture(production_width, 750), "renderer exposes the prewarmed texture without baking")
	renderer.prewarm_runtime_assets()


func _production_draw() -> void:
	var renderer: Object = _fallback_renderer()
	renderer.prewarm_runtime_assets()
	var baked: Texture2D = renderer.get_floor_texture()
	var before: int = int(renderer.floor_texture_cache.get_snapshot().floor_textures)
	# 풀블리드 1334: 운영 폭 텍스처 한 장을 1:1 로, 세로 띠가 있으면 위/아래 가장자리 rows 를 뒤집어 덮는다(음수 높이 rect).
	var band := 50.0 / (1594.0 / 1334.0)
	var wide := Recorder.new()
	renderer.draw(wide, {"width": WIDE, "height": HEIGHT, "game_offset": Vector2(0.0, 50.0), "render_scale": 1594.0 / 1334.0}, Vector2.ZERO)
	var field := 0
	var above := 0
	var below := 0
	var other_textures := 0
	var full_rects := 0
	for call in wide.calls:
		if call.kind == "rect" and call.rect.position.x == 0.0 and call.rect.size.x == WIDE:
			full_rects += 1
		if call.kind == "texture" and call.texture == baked and call.rect == Rect2(0.0, 0.0, WIDE, HEIGHT):
			field += 1
		elif call.kind == "texture_region" and call.texture == baked:
			var rows: float = band * 750.0 / HEIGHT
			if call.rect == Rect2(0.0, -band, WIDE, -band) and call.source == Rect2(0.0, 0.0, WIDE, rows):
				above += 1
			elif call.rect == Rect2(0.0, HEIGHT, WIDE, -band) and call.source == Rect2(0.0, 750.0 - rows, WIDE, rows):
				below += 1
			else:
				other_textures += 1
		elif call.kind == "texture" or call.kind == "texture_region":
			other_textures += 1
	_expect(field == 1 and above == 1 and below == 1, "wide draw = one 1:1 floor + top/bottom edge-row bands (field=%d above=%d below=%d)" % [field, above, below])
	_expect(other_textures == 0, "no other floor texture (bitmap / mirror strips) is drawn (%d)" % other_textures)
	_expect(full_rects == 0, "no full-width grade rect over the floor (%d)" % full_rects)
	_expect(int(renderer.floor_texture_cache.get_snapshot().floor_textures) == before, "draw never bakes a new texture after prewarm")
	var no_band := Recorder.new()
	renderer.draw(no_band, {"width": WIDE, "height": HEIGHT}, Vector2.ZERO)
	var no_band_regions := 0
	for call in no_band.calls:
		if call.kind == "texture_region" and call.texture == baked:
			no_band_regions += 1
	_expect(no_band_regions == 0, "without a letterbox no band strips are drawn (%d)" % no_band_regions)
	# 760 레거시(모바일/튜토리얼 폭): 운영 폭이 아니므로 첫 draw 가 그 폭을 한 번 굽고(폴백) 다음부터 재사용한다.
	var legacy := Recorder.new()
	renderer.draw(legacy, {"width": 760.0, "height": HEIGHT}, Vector2.ZERO)
	var legacy_floor := 0
	for call in legacy.calls:
		if call.kind == "texture" and call.texture != baked and call.texture.get_size() == Vector2(760.0, HEIGHT) and call.rect == Rect2(0.0, 0.0, 760.0, HEIGHT):
			legacy_floor += 1
	_expect(legacy_floor == 1, "legacy 760 draws a 760-wide floor as one rect (%d)" % legacy_floor)
	_expect(int(renderer.floor_texture_cache.get_snapshot().floor_textures) == before + 1, "legacy width bakes once as a fallback")
	renderer.draw(Recorder.new(), {"width": 760.0, "height": HEIGHT}, Vector2.ZERO)
	_expect(int(renderer.floor_texture_cache.get_snapshot().floor_textures) == before + 1, "legacy width is reused afterwards")
	# 비트맵 키를 실어도 무시된다(폐기).
	var bitmap := ImageTexture.create_from_image(Image.create_empty(760, 750, false, Image.FORMAT_RGBA8))
	var ignored := Recorder.new()
	renderer.draw(ignored, {"width": WIDE, "height": HEIGHT, "stage1_center_background_texture": bitmap}, Vector2.ZERO)
	var bitmap_calls := 0
	for call in ignored.calls:
		if (call.kind == "texture" or call.kind == "texture_region") and call.texture == bitmap:
			bitmap_calls += 1
	_expect(bitmap_calls == 0, "retired bitmap floor key is ignored by draw()")


func _landing_intro_preview() -> void:
	var intro: Object = _adapt("res://scripts/core/stage_landing_intro.gd").new()
	var owner := IntroOwner.new()
	var bitmap := ImageTexture.create_from_image(Image.create_empty(760, 750, false, Image.FORMAT_RGBA8))
	owner.battle_textures = {"stage1_center_background_texture": bitmap}
	var renderer: Object = _fallback_renderer()
	renderer.prewarm_runtime_assets()
	var baked: Texture2D = renderer.get_floor_texture()
	var actor := ActorStub.new()
	actor.playfield_renderer = renderer
	var registry := IntroRegistry.new()
	registry.actor_renderer = actor
	intro.current_stage = 1
	var preview := Recorder.new()
	intro._draw_playfield_snapshot(preview, owner, registry)
	var baked_calls := 0
	var bitmap_calls := 0
	for call in preview.calls:
		if call.kind == "texture" or call.kind == "texture_region":
			if call.texture == baked:
				baked_calls += 1
			elif call.texture == bitmap:
				bitmap_calls += 1
	_expect(baked_calls >= 1 and bitmap_calls == 0, "stage 1 landing preview uses the baked floor, not the bitmap (baked=%d bitmap=%d)" % [baked_calls, bitmap_calls])
	_expect(registry.instantiations == 0, "landing preview only peeks the cached renderer (never instantiates)")
	# 다른 층(2)은 기존 경로 그대로.
	intro.current_stage = 2
	var other := Recorder.new()
	intro._draw_playfield_snapshot(other, owner, registry)
	var other_bitmap := 0
	for call in other.calls:
		if (call.kind == "texture" or call.kind == "texture_region") and call.texture == bitmap:
			other_bitmap += 1
	_expect(other_bitmap >= 1, "non-stage-1 landing preview keeps the legacy texture path (%d)" % other_bitmap)
	# 렌더러가 아직 없거나(콜드) 프리웜 전이면 미리보기는 굽지 않고 레거시로 물러난다.
	intro.current_stage = 1
	registry.actor_renderer = null
	var cold := Recorder.new()
	intro._draw_playfield_snapshot(cold, owner, registry)
	var cold_bitmap := 0
	for call in cold.calls:
		if (call.kind == "texture" or call.kind == "texture_region") and call.texture == bitmap:
			cold_bitmap += 1
	_expect(cold_bitmap >= 1, "cold landing preview falls back to the legacy texture (%d)" % cold_bitmap)
	var unwarmed: Object = _fallback_renderer()
	actor.playfield_renderer = unwarmed
	registry.actor_renderer = actor
	var early := Recorder.new()
	intro._draw_playfield_snapshot(early, owner, registry)
	_expect(unwarmed.get_floor_texture() == null, "landing preview never bakes on its own (peek-only)")
	var early_bitmap := 0
	for call in early.calls:
		if (call.kind == "texture" or call.kind == "texture_region") and call.texture == bitmap:
			early_bitmap += 1
	_expect(early_bitmap >= 1, "pre-prewarm landing preview falls back to the legacy texture (%d)" % early_bitmap)

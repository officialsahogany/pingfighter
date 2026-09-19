extends SceneTree

# 피드백29-1/10/11/12 (2026-09-18): 페인티드 활주 구슬의 읽기.
# 11 밝은 READY 바탕은 가득 찼을 때만 — 부분 충전은 어두운 바탕 위에 READY 셀 내부를 토큰 부채꼴로 잘라 얹는다.
# 10 가득 차기 전의 내부 창은 반투명 그늘로 눌러 충전 중 액체와 대비한다.
# 12 토큰이 하나라도 있으면(차단·정적 LOD 제외) 액자 뒤에 은은한 광륜이 번진다(부트 프리웜 포함).
#  1 충전 완료 플래시 동안 장식 방울이 고리를 축으로 감쇠 진자처럼 흔들린다(정적 유리 파트는 비우고 연속 파트가 그린다).
# 리테인드 HUD 키는 tokens / 흔들림 여부를 담아 상태가 바뀌면 정적 레이어를 다시 굽는다.
const BODY_PATH := "res://scripts/hud/pillar_dash_orb_body_renderer.gd"
const ORB_PATH := "res://scripts/hud/pillar_dash_orb_renderer.gd"
const FILL_PATH := "res://scripts/hud/pillar_dash_token_fill_renderer.gd"
const CACHE_PATH := "res://scripts/hud/pillar_orb_background_cache.gd"
const Body := preload("res://scripts/hud/pillar_dash_orb_body_renderer.gd")
const Orb := preload("res://scripts/hud/pillar_dash_orb_renderer.gd")
const Fill := preload("res://scripts/hud/pillar_dash_token_fill_renderer.gd")
const Cache := preload("res://scripts/hud/pillar_orb_background_cache.gd")
const OrbDrawer := preload("res://scripts/hud/pillar_orb_drawer.gd")
const RetainedHud := preload("res://scripts/hud/pillar_hud_retained_host.gd")
const TexturePaths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const ContextBuilder := preload("res://scripts/hud/stage1_pillar_status_orb_context_builder.gd")

const CENTER := Vector2(300.0, 200.0)
const RADIUS := 55.0

var _failures: Array[String] = []
var _atlas: Texture2D = null


class CanvasRecorder:
	extends RefCounted
	var calls: Array = []

	func draw_texture_rect_region(texture: Texture2D, rect: Rect2, source: Rect2, _modulate: Color = Color.WHITE, _transpose: bool = false, _clip_uv: bool = true) -> void:
		calls.append({"op": "cell", "texture": texture, "rect": rect, "source": source})

	func draw_texture_rect(texture: Texture2D, rect: Rect2, _tile: bool, modulate: Color = Color.WHITE, _transpose: bool = false) -> void:
		calls.append({"op": "texture_rect", "texture": texture, "rect": rect, "modulate": modulate})

	func draw_circle(center: Vector2, radius: float, color: Color, _filled: bool = true, _width: float = -1.0, _antialiased: bool = false) -> void:
		calls.append({"op": "circle", "center": center, "radius": radius, "color": color})

	func draw_polygon(points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array = PackedVector2Array(), texture: Texture2D = null) -> void:
		calls.append({"op": "polygon", "points": points, "colors": colors, "uvs": uvs, "texture": texture})

	func draw_primitive(points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, texture: Texture2D = null) -> void:
		calls.append({"op": "primitive", "points": points, "colors": colors, "uvs": uvs, "texture": texture})

	func draw_arc(_center: Vector2, _radius: float, _start: float, _end: float, _points: int, _color: Color, _width: float = -1.0, _antialiased: bool = false) -> void:
		calls.append({"op": "arc"})

	func ops(op: String) -> Array:
		var found: Array = []
		for call in calls:
			if str(call.get("op", "")) == op:
				found.append(call)
		return found


class GlowSpy:
	extends RefCounted
	var glow_calls: Array = []
	var prewarm_glow_calls: Array = []
	var background_calls := 0

	func draw_radial_glow(canvas: Object, center: Vector2, radius: float, color: Color, plateau_ratio: float) -> void:
		glow_calls.append({"center": center, "radius": radius, "color": color, "plateau": plateau_ratio})
		if canvas is CanvasRecorder:
			(canvas as CanvasRecorder).calls.append({"op": "glow"})

	func prewarm_radial_glow(color: Color, plateau_ratio: float) -> void:
		prewarm_glow_calls.append({"color": color, "plateau": plateau_ratio})

	func prewarm_radial_background(_radius: float, _outer: Color, _inner: Color) -> void:
		background_calls += 1

	func draw_radial_background(_canvas: Object, _center: Vector2, _radius: float, _outer: Color, _inner: Color) -> void:
		background_calls += 1


class BodySpy:
	extends RefCounted

	func get_state_atlas_selection(_tokens: int, _max_tokens: int, _context: Dictionary) -> Dictionary:
		return {"uses_atlas": true, "column": 0, "row": 0}

	func draw(_canvas: Object, _drawer: Object, _center: Vector2, _radius: float, _frame_width: float, _t: float, _tokens: int, _max_tokens: int, _flash_timer: float, _flash_duration: float, _frame_texture: Variant, _context: Dictionary, _content_radius: float = -1.0) -> bool:
		return true


class TokenSpy:
	extends RefCounted
	var events: Array = []

	func draw_tokens(_canvas: Object, _drawer: Object, _center: Vector2, _radius: float, _max_tokens: int, _tokens: int, _progress: float, _t: float, _scale: float, _divider: float, _start: float, _sector: float, _context: Dictionary) -> void:
		events.append({"op": "tokens"})

	func draw_decorative_bell_overlay(_canvas: Object, _center: Vector2, _inner_radius: float, _context: Dictionary, _containment_radius: float = -1.0, swing_angle: float = 0.0) -> void:
		events.append({"op": "bell", "swing": swing_angle})

	func draw_flash(_canvas: Object, _center: Vector2, _radius: float, _progress: float, _scale: float, _context: Dictionary = {}) -> void:
		events.append({"op": "flash"})


class DrawerSpy:
	extends RefCounted

	func draw_pillar_orb_glass(_canvas: Object, _center: Vector2, _radius: float, _rim: Color) -> void:
		pass

	func draw_pillar_text_centered(_canvas: Object, _center: Vector2, _text: String, _size: int, _color: Color) -> void:
		pass


func _init() -> void:
	# 리테인드 호스트는 첫 is_enabled() 평가 전에 켜 둔다.
	OS.set_environment("PILLAR_HUD_RETAINED_ENABLE", "1")
	OS.set_environment("PILLAR_HUD_RETAINED_REVERSE", "0")
	_load_atlas()
	if _atlas != null:
		_selection()
		_body_draw()
		_prewarm()
		_retained_keys()
	_glow_texture()
	_bell_quad()
	_bell_routing()
	_wobble_angle()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback29_dash_orb_readability_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _load_atlas() -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(TexturePaths.DASH_ORB_STATE_ATLAS_TEXTURE_PATH))
	_expect(image != null and not image.is_empty() and image.get_size() == Vector2i(1536, 1024), "dash orb atlas decodes at 1536x1024")
	if image != null and not image.is_empty():
		_atlas = ImageTexture.create_from_image(image)


func _compile(path: String, signatures: Array[String]) -> GDScript:
	var source: String = FileAccess.get_file_as_string(path)
	for signature in signatures:
		_expect(source.count(signature) == 1, "%s must retain its CanvasItem signature: %s" % [path, signature])
		source = source.replace(signature, signature.replace("canvas: CanvasItem", "canvas: Object"))
	var script := GDScript.new()
	script.source_code = source
	_expect(script.reload() == OK, "recording copy of %s compiles" % path)
	return script


func _context(tokens: int, max_tokens: int, extra: Dictionary = {}) -> Dictionary:
	var context := {"state_atlas_texture": _atlas, "state_atlas_row": 0, "tokens": tokens, "max_tokens": max_tokens, "painted_orb": true}
	context.merge(extra, true)
	return context


func _selection() -> void:
	var body := Body.new()
	var cases := [
		[0, 2, {}, Body.STATE_ATLAS_EXHAUSTED_COLUMN], [1, 2, {}, Body.STATE_ATLAS_EXHAUSTED_COLUMN], [2, 2, {}, Body.STATE_ATLAS_READY_COLUMN],
		[2, 3, {}, Body.STATE_ATLAS_EXHAUSTED_COLUMN], [3, 3, {}, Body.STATE_ATLAS_READY_COLUMN],
		[0, 1, {}, Body.STATE_ATLAS_EXHAUSTED_COLUMN], [1, 1, {}, Body.STATE_ATLAS_READY_COLUMN],
		[2, 2, {"dash_blocked": true}, Body.STATE_ATLAS_BLOCKED_COLUMN], [1, 2, {"dash_blocked": true}, Body.STATE_ATLAS_BLOCKED_COLUMN],
	]
	for case in cases:
		var selection: Dictionary = body.get_state_atlas_selection(case[0], case[1], _context(case[0], case[1], case[2]))
		_expect(bool(selection.get("uses_atlas", false)) and int(selection.get("column", -1)) == int(case[3]), "atlas column for %d/%d %s is %d (got %s)" % [case[0], case[1], case[2], case[3], str(selection.get("column", -1))])


func _draw_body(tokens: int, max_tokens: int, extra: Dictionary = {}) -> Dictionary:
	var script := _compile(BODY_PATH, ["func draw(\n\tcanvas: CanvasItem,", "func _draw_state_atlas_cell(\n\tcanvas: CanvasItem,"])
	if script == null or not script.can_instantiate():
		return {}
	var body: Object = script.new()
	var spy := GlowSpy.new()
	body.background_cache = spy
	var recorder := CanvasRecorder.new()
	var context := _context(tokens, max_tokens, extra)
	var atlas_drawn: bool = body.draw(recorder, OrbDrawer.new(), CENTER, RADIUS, 10.0, 0.4, tokens, max_tokens, 0.0, 0.55, null, context, RADIUS * Body.STATE_ATLAS_INNER_WINDOW_RATIO)
	_expect(atlas_drawn, "%d/%d draws the painted atlas path" % [tokens, max_tokens])
	return {"recorder": recorder, "spy": spy, "body": body}


func _body_draw() -> void:
	var window_radius: float = RADIUS * Body.STATE_ATLAS_LIQUID_WINDOW_RATIO
	var cell_size := float(Body.STATE_ATLAS_CELL_SIZE.x)
	# 1/2: 어두운 바탕 + 그늘 + READY 부채꼴 1개(오른쪽 반) + 광륜.
	var half: Dictionary = _draw_body(1, 2)
	if half.is_empty():
		return
	var recorder: CanvasRecorder = half["recorder"]
	var spy: GlowSpy = half["spy"]
	var cells: Array = recorder.ops("cell")
	_expect(cells.size() == 1 and Rect2(cells[0]["source"]).position.x == cell_size * float(Body.STATE_ATLAS_EXHAUSTED_COLUMN), "1/2 base cell is the dark EXHAUSTED column")
	var circles: Array = recorder.ops("circle")
	_expect(circles.size() == 1 and is_equal_approx(float(circles[0]["radius"]), window_radius) and circles[0]["color"] == Body.STATE_ATLAS_EMPTY_WINDOW_SHADE, "1/2 shades the liquid window before the ready sector (%s)" % str(circles))
	var polygons: Array = recorder.ops("polygon")
	_expect(polygons.size() == 1, "1/2 lays exactly one READY sector (%d)" % polygons.size())
	if polygons.size() == 1:
		var points: PackedVector2Array = polygons[0]["points"]
		var uvs: PackedVector2Array = polygons[0]["uvs"]
		_expect(polygons[0]["texture"] == _atlas, "ready sector samples the state atlas")
		_expect(points.size() == Body.STATE_ATLAS_READY_SECTOR_SEGMENTS + 2 and uvs.size() == points.size(), "sector fan has centre + %d arc points with matching uvs" % (Body.STATE_ATLAS_READY_SECTOR_SEGMENTS + 1))
		_expect(points[0] == CENTER, "sector fan starts at the orb centre")
		var on_window := true
		var right_half := true
		for index in range(1, points.size()):
			on_window = on_window and absf(points[index].distance_to(CENTER) - window_radius) < 0.01
			right_half = right_half and points[index].x >= CENTER.x - 0.01
		_expect(on_window, "sector arc sits on the liquid window radius")
		_expect(right_half, "token 0 sector is the right half (12 o'clock clockwise)")
		var ready_u_max: float = cell_size * float(Body.STATE_ATLAS_READY_COLUMN + 1) / float(_atlas.get_width())
		var inside_ready_cell := true
		for uv in uvs:
			inside_ready_cell = inside_ready_cell and uv.x >= 0.0 and uv.x <= ready_u_max + 0.0001 and uv.y >= 0.0 and uv.y <= 0.5 + 0.0001
		_expect(inside_ready_cell, "sector uvs stay inside the READY cell, normalised to the atlas (GRT-033)")
		var centre_uv := Vector2((cell_size * float(Body.STATE_ATLAS_READY_COLUMN) + cell_size * 0.5) / float(_atlas.get_width()), cell_size * 0.5 / float(_atlas.get_height()))
		_expect(uvs[0].is_equal_approx(centre_uv), "orb centre maps to the READY cell centre (%s vs %s)" % [uvs[0], centre_uv])
		var draw_diameter: float = Body.new().get_state_atlas_draw_diameter(RADIUS)
		var top_uv := Vector2(centre_uv.x, (cell_size * 0.5 - window_radius * cell_size / draw_diameter) / float(_atlas.get_height()))
		_expect(uvs[1].is_equal_approx(top_uv), "12 o'clock rim maps by the atlas draw scale (%s vs %s)" % [uvs[1], top_uv])
	_expect(spy.glow_calls.size() == 1, "1/2 draws the ready glow once (%d)" % spy.glow_calls.size())
	if spy.glow_calls.size() == 1:
		var glow: Dictionary = spy.glow_calls[0]
		_expect(glow["center"] == CENTER and is_equal_approx(float(glow["radius"]), Body.new().get_ready_glow_radius(RADIUS)) and float(glow["radius"]) > Body.new().get_state_atlas_draw_diameter(RADIUS) * 0.5, "glow is centred and reaches past the painted frame")
		_expect(is_equal_approx(Color(glow["color"]).a, Body.READY_GLOW_ALPHA) and is_equal_approx(float(glow["plateau"]), Body.READY_GLOW_PLATEAU_RATIO), "glow uses the soft alpha and plateau")
	var order: Array = []
	for call in recorder.calls:
		order.append(str(call["op"]))
	_expect(order == ["glow", "cell", "circle", "polygon"], "1/2 draw order is glow (behind) → cell → shade → ready sector (%s)" % str(order))
	# 2/2: READY 바탕, 그늘·부채꼴 없음, 광륜 있음.
	var full: Dictionary = _draw_body(2, 2)
	if not full.is_empty():
		var full_recorder: CanvasRecorder = full["recorder"]
		var full_cells: Array = full_recorder.ops("cell")
		_expect(full_cells.size() == 1 and Rect2(full_cells[0]["source"]).position.x == cell_size * float(Body.STATE_ATLAS_READY_COLUMN), "2/2 base cell is the bright READY column")
		_expect(full_recorder.ops("circle").is_empty() and full_recorder.ops("polygon").is_empty(), "2/2 has no shade and no sector overlay")
		_expect((full["spy"] as GlowSpy).glow_calls.size() == 1, "2/2 glows")
	# 0/2: 어두운 바탕 + 그늘, 부채꼴 없음, 광륜 없음.
	var empty: Dictionary = _draw_body(0, 2)
	if not empty.is_empty():
		var empty_recorder: CanvasRecorder = empty["recorder"]
		_expect(empty_recorder.ops("circle").size() == 1 and empty_recorder.ops("polygon").is_empty(), "0/2 shades the window without a sector")
		_expect((empty["spy"] as GlowSpy).glow_calls.is_empty(), "0/2 never glows")
	# 차단: BLOCKED 셀만, 그늘·부채꼴·광륜 없음.
	var blocked: Dictionary = _draw_body(2, 2, {"dash_blocked": true})
	if not blocked.is_empty():
		var blocked_recorder: CanvasRecorder = blocked["recorder"]
		var blocked_cells: Array = blocked_recorder.ops("cell")
		_expect(blocked_cells.size() == 1 and Rect2(blocked_cells[0]["source"]).position.x == cell_size * float(Body.STATE_ATLAS_BLOCKED_COLUMN), "blocked draws the X cell")
		_expect(blocked_recorder.ops("circle").is_empty() and blocked_recorder.ops("polygon").is_empty() and (blocked["spy"] as GlowSpy).glow_calls.is_empty(), "blocked has no shade, sector or glow")
	# 정적 LOD: 광륜만 꺼지고 읽기(그늘·부채꼴)는 유지.
	var static_lod: Dictionary = _draw_body(1, 2, {"pillar_hud_static_lod": true})
	if not static_lod.is_empty():
		var lod_recorder: CanvasRecorder = static_lod["recorder"]
		_expect((static_lod["spy"] as GlowSpy).glow_calls.is_empty(), "static LOD skips the glow")
		_expect(lod_recorder.ops("circle").size() == 1 and lod_recorder.ops("polygon").size() == 1, "static LOD keeps the shade and sector")
	# 3 토큰: 2/3 은 부채꼴 2개.
	var two_of_three: Dictionary = _draw_body(2, 3)
	if not two_of_three.is_empty():
		_expect((two_of_three["recorder"] as CanvasRecorder).ops("polygon").size() == 2, "2/3 lays two READY sectors")


func _prewarm() -> void:
	var body := Body.new()
	var spy := GlowSpy.new()
	body.background_cache = spy
	body.prewarm_caches(RADIUS, {"state_atlas_texture": _atlas, "state_atlas_row": 0}, RADIUS)
	_expect(spy.prewarm_glow_calls.size() == 1 and is_equal_approx(Color(spy.prewarm_glow_calls[0]["color"]).a, Body.READY_GLOW_ALPHA), "atlas prewarm bakes the ready glow with the live alpha (%d)" % spy.prewarm_glow_calls.size())
	var boss_spy := GlowSpy.new()
	body.background_cache = boss_spy
	var boss_context: Dictionary = ContextBuilder.new().build_boss_dash_orb_context({"dash_orb_state_atlas_texture": _atlas}, null)
	body.prewarm_caches(RADIUS, boss_context, RADIUS)
	_expect(boss_spy.prewarm_glow_calls.size() == 1 and Color(boss_spy.prewarm_glow_calls[0]["color"]).b > 0.9, "boss prewarm bakes its own glow colour")
	var boss_alpha: float = Color(boss_spy.prewarm_glow_calls[0]["color"]).a if boss_spy.prewarm_glow_calls.size() == 1 else 1.0
	_expect(boss_alpha > 0.05 and boss_alpha < Body.READY_GLOW_ALPHA and is_equal_approx(boss_alpha, float(boss_context.get("orb_ready_glow_alpha", -1.0))), "boss glow is fainter than the player's and follows the builder alpha (%.2f)" % boss_alpha)
	var no_atlas := GlowSpy.new()
	body.background_cache = no_atlas
	body.prewarm_caches(RADIUS, {}, RADIUS)
	_expect(no_atlas.prewarm_glow_calls.is_empty(), "no atlas → no glow bake")


func _glow_texture() -> void:
	var cache := Cache.new()
	var color := Color(0.92, 0.28, 0.28, Body.READY_GLOW_ALPHA)
	var texture: Texture2D = cache._get_radial_glow_texture(color, Body.READY_GLOW_PLATEAU_RATIO)
	_expect(texture != null and texture.get_width() == Cache.GLOW_TEXTURE_SIZE and texture.get_height() == Cache.GLOW_TEXTURE_SIZE, "glow texture is the fixed soft disc")
	if texture == null:
		return
	var image: Image = texture.get_image()
	var size := Cache.GLOW_TEXTURE_SIZE
	var centre := int((float(size) - 1.0) * 0.5)
	var centre_alpha := image.get_pixel(centre, centre).a
	var mid_alpha := image.get_pixel(centre + int(float(centre) * 0.85), centre).a
	var corner := image.get_pixel(0, 0)
	_expect(absf(centre_alpha - Body.READY_GLOW_ALPHA) < 0.01, "glow centre carries the plateau alpha (%.3f)" % centre_alpha)
	_expect(mid_alpha > 0.0 and mid_alpha < centre_alpha, "glow falls off toward the rim (%.3f)" % mid_alpha)
	_expect(corner.a == 0.0 and absf(corner.r - color.r) < 0.01, "outside the disc is transparent but keeps the glow rgb")
	_expect(cache._get_radial_glow_texture(color, Body.READY_GLOW_PLATEAU_RATIO) == texture, "glow texture is cached")
	var script := _compile(CACHE_PATH, ["func draw_radial_glow(canvas: CanvasItem,"])
	if script == null or not script.can_instantiate():
		return
	var copy: Object = script.new()
	var recorder := CanvasRecorder.new()
	copy.draw_radial_glow(recorder, CENTER, 120.0, color, Body.READY_GLOW_PLATEAU_RATIO)
	var rects: Array = recorder.ops("texture_rect")
	_expect(rects.size() == 1 and Rect2(rects[0]["rect"]) == Rect2(CENTER - Vector2(120.0, 120.0), Vector2(240.0, 240.0)), "glow blit is centred at the glow diameter (%s)" % str(rects))


func _bell_quad() -> void:
	var script := _compile(FILL_PATH, ["func draw_decorative_bell_overlay(\n\tcanvas: CanvasItem,"])
	if script == null or not script.can_instantiate():
		return
	var fill: Object = script.new()
	var bell := ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8))
	var context := {"bell_cell_texture": bell}
	var still := CanvasRecorder.new()
	fill.draw_decorative_bell_overlay(still, CENTER, 50.0, context, 60.0)
	_expect(still.ops("texture_rect").size() == 1 and still.ops("primitive").is_empty(), "resting bell stays a texture rect")
	var rect: Rect2 = still.ops("texture_rect")[0]["rect"] if still.ops("texture_rect").size() == 1 else Rect2()
	var swung := CanvasRecorder.new()
	fill.draw_decorative_bell_overlay(swung, CENTER, 50.0, context, 60.0, 0.2)
	_expect(swung.ops("texture_rect").is_empty() and swung.ops("primitive").size() == 1, "swinging bell becomes one rotated quad")
	if swung.ops("primitive").size() != 1 or rect.size == Vector2.ZERO:
		return
	var quad: Dictionary = swung.ops("primitive")[0]
	var points: PackedVector2Array = quad["points"]
	_expect(points.size() == 4 and quad["texture"] == bell and PackedColorArray(quad["colors"]).size() == 4, "quad has 4 vertices, 4 colours and the bell texture")
	var pivot: Vector2 = Fill.get_bell_pivot(rect)
	_expect(is_equal_approx(pivot.x, rect.get_center().x) and is_equal_approx(pivot.y, rect.position.y + rect.size.y * Fill.BELL_PIVOT_Y_RATIO), "pivot is the loop on the top centre")
	var corners := [rect.position, rect.position + Vector2(rect.size.x, 0.0), rect.end, rect.position + Vector2(0.0, rect.size.y)]
	var lengths_kept := true
	for index in range(4):
		lengths_kept = lengths_kept and absf(points[index].distance_to(pivot) - Vector2(corners[index]).distance_to(pivot)) < 0.01
	_expect(lengths_kept, "rotation keeps every corner at its pivot distance")
	var edge: Vector2 = points[1] - points[0]
	_expect(absf(edge.angle() - 0.2) < 0.001 and absf(edge.length() - rect.size.x) < 0.01, "top edge turns by the swing angle (%.3f)" % edge.angle())
	var top_mid: Vector2 = (points[0] + points[1]) * 0.5
	_expect(top_mid.x > pivot.x, "a positive swing moves the loop-side edge clockwise")


func _bell_routing() -> void:
	var script := _compile(ORB_PATH, ["func _draw_part(canvas: CanvasItem,"])
	if script == null or not script.can_instantiate():
		return
	var orb: Object = script.new()
	orb.body_renderer = BodySpy.new()
	var tokens := TokenSpy.new()
	orb.token_renderer = tokens
	var base := {"pillar_drawer": DrawerSpy.new(), "tokens": 1, "max_tokens": 2, "flash_duration": 0.55, "painted_orb": true, "show_count_text": false}
	var flashing := base.duplicate()
	# 0.49 남음 = 0.06s 경과: 첫 반주기 꼭대기 근처(0.30 은 정확히 한 주기라 0 을 지난다).
	flashing["flash_timer"] = 0.49
	orb._draw_part(CanvasRecorder.new(), CENTER, RADIUS, 0.4, 1.0, flashing, -1)
	var bells: Array = _events(tokens, "bell")
	_expect(bells.size() == 1, "flashing frame draws the bell exactly once (%d)" % bells.size())
	var expected: float = Orb.new().get_bell_wobble_angle(0.49, 0.55)
	_expect(bells.size() == 1 and absf(expected) > 0.01 and is_equal_approx(float(bells[0]["swing"]), expected), "flashing bell swings by the wobble angle (%s)" % str(bells))
	_expect(_index_of(tokens, "flash") >= 0 and _index_of(tokens, "flash") < _index_of(tokens, "bell"), "swinging bell is drawn after the flash burst (continuous part)")
	tokens.events.clear()
	orb._draw_part(CanvasRecorder.new(), CENTER, RADIUS, 0.4, 1.0, base, -1)
	bells = _events(tokens, "bell")
	_expect(bells.size() == 1 and is_zero_approx(float(bells[0]["swing"])), "resting frame draws the bell once without swing (%s)" % str(bells))
	_expect(_index_of(tokens, "flash") < 0 and _index_of(tokens, "tokens") < _index_of(tokens, "bell"), "resting bell keeps its static glass-part order (after the token liquid, no flash)")
	tokens.events.clear()
	var static_flash := flashing.duplicate()
	static_flash["pillar_hud_static_lod"] = true
	orb._draw_part(CanvasRecorder.new(), CENTER, RADIUS, 0.4, 1.0, static_flash, -1)
	bells = _events(tokens, "bell")
	_expect(bells.size() == 1 and is_zero_approx(float(bells[0]["swing"])), "static LOD keeps the bell still even while flashing")
	_expect(orb.is_bell_wobbling(flashing) and not orb.is_bell_wobbling(base) and not orb.is_bell_wobbling(static_flash), "wobble predicate follows flash timer and static LOD")
	# 피드백29-1 보강: 방울 시계는 플래시와 따로 산다 — 플래시가 꺼진 뒤(flash_timer 0)에도 bell_wobble_timer 가 남으면 흔들린다.
	var after_flash := base.duplicate()
	after_flash["flash_timer"] = 0.0
	after_flash["bell_wobble_timer"] = 0.4
	after_flash["bell_wobble_duration"] = 1.0
	tokens.events.clear()
	orb._draw_part(CanvasRecorder.new(), CENTER, RADIUS, 0.4, 1.0, after_flash, -1)
	bells = _events(tokens, "bell")
	var after_flash_expected: float = Orb.new().get_bell_wobble_angle(0.4, 1.0)
	_expect(orb.is_bell_wobbling(after_flash) and bells.size() == 1 and absf(after_flash_expected) > 0.01 and is_equal_approx(float(bells[0]["swing"]), after_flash_expected) and _index_of(tokens, "flash") < 0, "the bell keeps swinging after the flash has ended (%s)" % str(bells))
	var wobble_done := after_flash.duplicate()
	wobble_done["bell_wobble_timer"] = 0.0
	_expect(not orb.is_bell_wobbling(wobble_done), "an expired wobble timer rests the bell even if a flash key lingers")
	var feedback: Object = load("res://scripts/effects/battle_feedback_state.gd").new()
	feedback.reset_round(2)
	feedback.trigger_dash_flash()
	_expect(is_equal_approx(feedback.get_dash_bell_wobble_timer(), feedback.get_dash_bell_wobble_duration()) and feedback.get_dash_bell_wobble_duration() > feedback.get_dash_flash_duration(), "a charged token arms a bell wobble longer than the flash (%.2f > %.2f)" % [feedback.get_dash_bell_wobble_duration(), feedback.get_dash_flash_duration()])
	feedback.update(0.6, 2)
	_expect(is_zero_approx(feedback.get_dash_flash_timer()) and feedback.get_dash_bell_wobble_timer() > 0.3, "0.6s later the flash is over but the bell still swings (%.2f)" % feedback.get_dash_bell_wobble_timer())
	feedback.reset_round(2)
	_expect(is_zero_approx(feedback.get_dash_bell_wobble_timer()), "round reset stops the wobble")
	var drawer_source: String = FileAccess.get_file_as_string("res://scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd")
	var builder_source: String = FileAccess.get_file_as_string("res://scripts/hud/stage1_pillar_status_orb_context_builder.gd")
	_expect(drawer_source.contains('ui_context["dash_bell_wobble_timer"] = feedback.get_dash_bell_wobble_timer()') and builder_source.contains('"bell_wobble_timer": context.get("dash_bell_wobble_timer", 0.0)'), "the HUD context carries the bell wobble clock from the feedback state to the orb")


func _events(spy: TokenSpy, op: String) -> Array:
	var found: Array = []
	for event in spy.events:
		if str(event.get("op", "")) == op:
			found.append(event)
	return found


func _index_of(spy: TokenSpy, op: String) -> int:
	for index in range(spy.events.size()):
		if str(spy.events[index].get("op", "")) == op:
			return index
	return -1


func _wobble_angle() -> void:
	var orb := Orb.new()
	_expect(is_zero_approx(orb.get_bell_wobble_angle(0.0, 0.55)) and is_zero_approx(orb.get_bell_wobble_angle(0.55, 0.55)), "wobble starts and ends at rest")
	var previous := 0.0
	var sign_changes := 0
	var peak := 0.0
	for step in range(1, 55):
		var timer := 0.55 - 0.01 * float(step)
		var angle := orb.get_bell_wobble_angle(timer, 0.55)
		peak = maxf(peak, absf(angle))
		if angle * previous < 0.0:
			sign_changes += 1
		previous = angle
	_expect(peak > 0.1 and peak <= Orb.BELL_WOBBLE_AMPLITUDE_RAD + 0.0001, "wobble peaks under the amplitude (%.3f)" % peak)
	_expect(sign_changes >= 2, "wobble swings back and forth (%d sign changes)" % sign_changes)
	_expect(absf(orb.get_bell_wobble_angle(0.02, 0.55)) < 0.02, "wobble has died down by the end of the flash")
	# 피드백29-1 보강: 1.0초 시계에서는 실효 최대 0.35rad(20°) 이상으로 시작해 세 번 이상 되돌아오고, 플래시가 끝나는 0.55초 뒤에도
	# 0.08rad(약 4.6°) 넘게 남는다(감쇠 진자의 실효 최대 = 진폭 × exp(−감쇠/4f) × (1 − 1/4f) ≈ 0.84 × 진폭).
	var long_peak := 0.0
	var long_sign_changes := 0
	var long_previous := 0.0
	var after_flash_peak := 0.0
	for step in range(1, 100):
		var timer := 1.0 - 0.01 * float(step)
		var angle := orb.get_bell_wobble_angle(timer, 1.0)
		long_peak = maxf(long_peak, absf(angle))
		if timer < 0.45:
			after_flash_peak = maxf(after_flash_peak, absf(angle))
		if angle * long_previous < 0.0:
			long_sign_changes += 1
		long_previous = angle
	_expect(long_peak >= 0.35 and long_sign_changes >= 3 and after_flash_peak > 0.08, "the 1.0s wobble is visibly larger and outlives the flash (peak %.3f, %d swings, after-flash peak %.3f)" % [long_peak, long_sign_changes, after_flash_peak])
	_expect(Orb.BELL_WOBBLE_AMPLITUDE_RAD >= 0.45 and Orb.BELL_WOBBLE_DAMPING <= 1.5, "wobble constants were raised for readability")
	_expect(absf(orb.get_bell_wobble_angle(0.01, 1.0)) < 0.01, "the 1.0s wobble settles back onto the static bell at its end")


func _retained_keys() -> void:
	var canvas := Node2D.new()
	get_root().add_child(canvas)
	var host: Node2D = RetainedHud.prepare(canvas)
	_expect(host != null and RetainedHud.is_active(canvas), "retained host prepares for the key leg")
	if host == null:
		canvas.queue_free()
		return
	var orb := Orb.new()
	var drawer := OrbDrawer.new()
	var bell := ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8))
	var body_layer: Node2D = host.layers[60]
	var glass_layer: Node2D = host.layers[62]
	var builds_before: int = body_layer.command_build_count
	var glass_before: int = glass_layer.command_build_count
	var one_of_three := _context(1, 3, {"pillar_drawer": drawer, "bell_cell_texture": bell, "flash_duration": 0.55, "flash_timer": 0.0})
	orb.draw(canvas, CENTER, RADIUS, 0.4, 1.0, one_of_three)
	_expect(body_layer.command_build_count == builds_before + 1, "first retained draw builds the body layer")
	orb.draw(canvas, CENTER, RADIUS, 0.5, 1.0, one_of_three)
	_expect(body_layer.command_build_count == builds_before + 1, "same tokens reuse the body layer")
	var two_of_three := one_of_three.duplicate()
	two_of_three["tokens"] = 2
	orb.draw(canvas, CENTER, RADIUS, 0.6, 1.0, two_of_three)
	_expect(body_layer.command_build_count == builds_before + 2, "1/3 -> 2/3 (same dark column) rebuilds the body layer for the new sector")
	_expect(glass_layer.command_build_count == glass_before + 1, "glass layer built once while the bell rests")
	var flashing := two_of_three.duplicate()
	flashing["flash_timer"] = 0.3
	orb.draw(canvas, CENTER, RADIUS, 0.7, 1.0, flashing)
	_expect(glass_layer.command_build_count == glass_before + 2, "flash start rebuilds the glass layer without the bell")
	flashing["flash_timer"] = 0.2
	orb.draw(canvas, CENTER, RADIUS, 0.8, 1.0, flashing)
	_expect(glass_layer.command_build_count == glass_before + 2, "ongoing flash keeps the glass layer")
	flashing["flash_timer"] = 0.0
	orb.draw(canvas, CENTER, RADIUS, 0.9, 1.0, flashing)
	_expect(glass_layer.command_build_count == glass_before + 3, "flash end restores the resting bell layer")
	canvas.queue_free()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

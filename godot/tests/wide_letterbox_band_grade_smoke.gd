extends SceneTree

# PW-10 E(실플레이 10차, 2026-09-16) + PW-11 봉인.
# 1. 풀블리드 세로 레터박스 띠는 필드 가장자리와 같은 그레이드를 받는다: 1층 무드·먹·분위기 그늘, 2층 레이지 틴트,
#    4층 붉은 조명, 7층 바닥 음영의 사각형이 [−band, height+band] 를 덮는다. 760 레거시는 draw 호출이 바이트 단위로 무변.
#    1층은 실플레이 14차(2026-09-17)부터 그레이드 겹 없이 구운 바닥 텍스처의 가장자리 rows 거울로 띠를 덮는다.
# 2. 탑 비전투 760 저작 패널(가짜 엔딩·엔딩 선택·연전 전환)은 드로어가 (폭−760)/2 로 중앙 정렬하고 좌우 여백을 같은
#    색으로 덮는다. 등정 종료(RUN_SETTLEMENT)는 정산 렌더러가 스스로 처리하므로 드로어는 옮기지 않는다.
# 픽셀 판정(띠 rows 평균 밝기 − 필드 마지막 rows ≤ 4/255)은 Vulkan QA(wide_letterbox_band_grade_vulkan_qa.gd)가 맡는다.
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const WideFloor := preload("res://scripts/stages/common/wide_floor_extension.gd")
const NoncombatPanel := preload("res://scripts/tower_ascent/tower_noncombat_panel_presentation.gd")

const WIDE := 1334.0
const HEIGHT := 750.0
# 1594x996 서브모니터: render_scale 1594/1334, 띠 = (996 − 750·scale)/2 ≈ 50px 화면 = 41.85 전장.
const CONTEXT_1594 := {"game_offset": Vector2(0.0, 50.0), "render_scale": 1594.0 / 1334.0}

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

class PanelFlow extends RefCounted:
	var phase := "ENDING_CHOICE"
	var draw_count := 0
	var canvas_calls_at_draw := -1
	func is_active() -> bool: return true
	func get_phase_name() -> String: return phase
	func get_map_transition_visual_model() -> Dictionary: return {}
	func draw(canvas: Object, _width: float = 760.0, _height: float = 750.0) -> void:
		draw_count += 1
		canvas_calls_at_draw = canvas.calls.size()

class ContextBuilder extends RefCounted:
	var context: Dictionary = {}
	func build_scene_context(_canvas: Object, _shake: Vector2, _registry: Object) -> Dictionary:
		return context

class Registry extends RefCounted:
	var modules: Dictionary = {}
	func get_cached_instance(key: String) -> Object:
		return modules.get(key, null)
	func get_instance(key: String) -> Object:
		return modules.get(key, null)

var _failures: Array[String] = []

func _adapt(path: String) -> GDScript:
	# Only the CanvasItem annotation is relaxed in memory; bodies, branches and constants are production.
	# (드로어의 `var viewport := canvas.get_viewport()` 한 줄은 캔버스가 비타입이 되면 추론이 막혀 명시 타입으로 바꾼다.)
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string(path).replace("canvas: CanvasItem", "canvas").replace(
		"var viewport := canvas.get_viewport() if canvas != null else null",
		"var viewport: Viewport = canvas.get_viewport() if canvas != null else null")
	_expect(script.reload() == OK, "production canvas adapter compiles " + path)
	return script

func _init() -> void:
	_verify_stage1()
	_verify_stage2_stage4()
	_verify_stage7()
	_verify_drawer_legacy_panels()
	_verify_playfield_scene_drawer_path()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("wide_letterbox_band_grade_smoke: ok stages=1,2,4,7 legacy_760=byte_identical drawer_panels=3+settlement")
	quit(0 if _failures.is_empty() else 1)

func _wide_context(extra: Dictionary = {}) -> Dictionary:
	var context := {"width": WIDE, "height": HEIGHT}
	context.merge(CONTEXT_1594)
	context.merge(extra, true)
	return context

func _covers_band(rect: Rect2, band: float) -> bool:
	return _spans_bands(rect, band) and rect.position.x == 0.0 and rect.size.x == WIDE

func _spans_bands(rect: Rect2, band: float) -> bool:
	return is_equal_approx(rect.position.y, -band) and is_equal_approx(rect.end.y, HEIGHT + band)

func _verify_stage1() -> void:
	# 9b5322dd5: the prewarmed watercolor source scales to the field. Its edge rows
	# still cover the letterbox bands through the production draw path.
	var renderer: Object = _adapt("res://scripts/stages/stage1/stage1_playfield_renderer.gd").new()
	var band := WideFloor.vertical_band_field_px(CONTEXT_1594)
	_expect(band > 40.0 and band < 43.0, "1594x996 band in field units ≈ 41.85 (%f)" % band)
	renderer.prewarm_runtime_assets()
	var floor_tex: Texture2D = renderer.get_floor_texture()
	_expect(floor_tex != null, "stage1 prewarm prepares the authored floor before draw")
	if floor_tex == null:
		return
	_expect(floor_tex == renderer.watercolor_arena.texture, "wide floor selects the accepted watercolor source")
	var expected_rows := band * floor_tex.get_height() / HEIGHT
	var canvas := Recorder.new()
	renderer.draw(canvas, _wide_context(), Vector2.ZERO)
	var field := 0
	var above := 0
	var below := 0
	var full_width_rects := 0
	for call in canvas.calls:
		if call.kind == "rect" and call.rect.position.x == 0.0 and call.rect.size.x == WIDE:
			full_width_rects += 1
		if call.kind == "texture" and call.texture == floor_tex and call.rect == Rect2(0.0, 0.0, WIDE, HEIGHT):
			field += 1
		if call.kind != "texture_region" or call.texture != floor_tex:
			continue
		var rect: Rect2 = call.rect
		var source: Rect2 = call.source
		_expect(is_equal_approx(source.size.x, floor_tex.get_width()) and is_equal_approx(source.size.y, expected_rows), "letterbox source rows preserve the field-to-source scale")
		if rect.position.x == 0.0 and rect.size.x == WIDE and is_equal_approx(rect.position.y, -band) and is_equal_approx(rect.size.y, -band) and source.position.y == 0.0:
			above += 1
		elif rect.position.x == 0.0 and rect.size.x == WIDE and is_equal_approx(rect.position.y, HEIGHT) and is_equal_approx(rect.size.y, -band) and is_equal_approx(source.end.y, floor_tex.get_size().y):
			below += 1
	_expect(field == 1, "stage1 draws its authored floor once across the full production field (%d)" % field)
	_expect(above == 1 and below == 1, "stage1 letterbox bands are the floor's own edge rows flipped (above=%d below=%d)" % [above, below])
	_expect(full_width_rects == 0, "stage1 wide draw has no full-width grade rect left over the baked floor (%d)" % full_width_rects)
	# 760 레거시: 레터박스가 있어도(창 세로 여백) draw 호출이 바이트 단위로 같고 필드 밖에 그리지 않는다.
	var legacy_plain := Recorder.new()
	var legacy_boxed := Recorder.new()
	var legacy_renderer: Object = _adapt("res://scripts/stages/stage1/stage1_playfield_renderer.gd").new()
	legacy_renderer.draw(legacy_plain, {"width": 760.0, "height": HEIGHT}, Vector2.ZERO)
	legacy_renderer.draw(legacy_boxed, {"width": 760.0, "height": HEIGHT, "game_offset": Vector2(0.0, 50.0), "render_scale": 1.44}, Vector2.ZERO)
	_expect(_same_static_calls(legacy_plain.calls, legacy_boxed.calls), "760 legacy floor/grade calls are identical with or without a letterbox")
	var legacy_band_rects := 0
	for call in legacy_boxed.calls:
		if call.kind in ["rect", "texture", "texture_region"] and (call.rect.position.y < 0.0 or call.rect.end.y > HEIGHT + 0.001):
			legacy_band_rects += 1
	_expect(legacy_band_rects == 0, "760 legacy never draws outside the field (%d)" % legacy_band_rects)

# 정적 호출 = 바닥 텍스처·전폭/전높이 사각형. 글리치·파티클·전류선은 시간·RNG 로 움직이므로 제외.
func _static_calls(calls: Array) -> Array:
	var result: Array = []
	for call in calls:
		if call.kind == "texture" or call.kind == "texture_region":
			result.append([call.kind, call.rect, call.get("source", Rect2())])
		elif call.kind == "rect":
			var rect: Rect2 = call.rect
			if (rect.position.x == 0.0 and rect.size.x == 760.0) or (rect.position.y == 0.0 and rect.size.y == HEIGHT):
				result.append(["rect", rect, call.color])
	return result

func _same_static_calls(a: Array, b: Array) -> bool:
	var left := _static_calls(a)
	var right := _static_calls(b)
	return left.size() >= 1 and left == right

func _verify_stage2_stage4() -> void:
	var band := WideFloor.vertical_band_field_px(CONTEXT_1594)
	var stage2: Object = _adapt("res://scripts/stages/stage2/stage2_playfield_renderer.gd").new()
	var canvas := Recorder.new()
	stage2._draw_rage_tint(canvas, _wide_context({"stage2_boss_rage_tint": 1.0}), WIDE, HEIGHT)
	_expect(canvas.calls.size() == 1 and _covers_band(canvas.calls[0].rect, band), "stage2 rage tint covers the bands (%s)" % str(canvas.calls))
	canvas.calls.clear()
	stage2._draw_rage_tint(canvas, {"width": 760.0, "height": HEIGHT, "stage2_boss_rage_tint": 1.0, "game_offset": Vector2(0.0, 50.0), "render_scale": 1.44}, 760.0, HEIGHT)
	_expect(canvas.calls.size() == 1 and canvas.calls[0].rect == Rect2(0, 0, 760, 750), "stage2 760 rage tint stays the field rect")
	canvas.calls.clear()
	stage2._draw_rage_tint(canvas, _wide_context(), WIDE, HEIGHT)
	_expect(canvas.calls.is_empty(), "stage2 zero rage draws nothing (negative leg)")
	var stage4: Object = _adapt("res://scripts/stages/stage4/stage4_playfield_renderer.gd").new()
	canvas.calls.clear()
	stage4._draw_destruction_overlays(canvas, _wide_context({"stage4_red_light_alpha": 1.0}), WIDE, HEIGHT, Vector2.ONE, Vector2.ZERO, 1.0)
	_expect(canvas.calls.size() == 1 and _covers_band(canvas.calls[0].rect, band), "stage4 red light covers the bands (%s)" % str(canvas.calls))
	canvas.calls.clear()
	stage4._draw_destruction_overlays(canvas, {"width": 760.0, "height": HEIGHT, "stage4_red_light_alpha": 1.0, "game_offset": Vector2(0.0, 50.0), "render_scale": 1.44}, 760.0, HEIGHT, Vector2.ONE, Vector2.ZERO, 1.0)
	_expect(canvas.calls.size() == 1 and canvas.calls[0].rect == Rect2(0, 0, 760, 750), "stage4 760 red light stays the field rect")

func _verify_stage7() -> void:
	var background: Object = _adapt("res://scripts/stages/stage7/stage7_akamu_pillar_background.gd").new()
	var canvas := Recorder.new()
	# 1594x996: 필드 (0,50)-(1594,946), 띠 50px 위·아래(뷰 좌표).
	var offset := Vector2(0.0, 50.0)
	var size := Vector2(1594.0, 896.0)
	background._draw_field_base(canvas, offset, size, 1.0)
	var shade_rects: Array = canvas.calls.filter(func(call: Dictionary) -> bool: return call.kind == "rect" and call.color == background.FIELD_SHADE)
	_expect(shade_rects.size() == 1 and shade_rects[0].rect == Rect2(0.0, 0.0, 1594.0, 996.0), "stage7 field shade covers field + bands in view space (%s)" % str(shade_rects))
	canvas.calls.clear()
	background._draw_field_base(canvas, Vector2(120.0, 50.0), Vector2(760.0, 750.0), 1.0)
	shade_rects = canvas.calls.filter(func(call: Dictionary) -> bool: return call.kind == "rect" and call.color == background.FIELD_SHADE)
	_expect(shade_rects.size() == 1 and shade_rects[0].rect == Rect2(120.0, 50.0, 760.0, 750.0), "stage7 760 field shade stays the field rect")

func _verify_drawer_legacy_panels() -> void:
	var drawer: Object = _adapt("res://scripts/core/battle_scene_drawer.gd").new()
	var registry := Registry.new()
	var flow := PanelFlow.new()
	registry.modules["tower_ascent_flow_owner"] = flow
	var band := WideFloor.vertical_band_field_px(CONTEXT_1594)
	var transform := {"origin": Vector2(10.0, 20.0), "scale": Vector2(1.5, 1.5), "letterbox_band": band}
	for phase in ["FAKE_ENDING_TEASER", "ENDING_CHOICE", "GAUNTLET_TRANSITION"]:
		flow.phase = phase
		flow.draw_count = 0
		var canvas := Recorder.new()
		drawer._draw_tower_ascent_playfield_flow_only(canvas, registry, WIDE, HEIGHT, transform)
		var dim: Color = NoncombatPanel.DIM_BY_PHASE[phase]
		_expect(flow.draw_count == 1, phase + ": flow drawn once")
		_expect(canvas.calls.size() == 6, phase + ": band dims + side dims + centering transform + restore (%d)" % canvas.calls.size())
		if canvas.calls.size() != 6:
			continue
		_expect(canvas.calls[0].kind == "rect" and canvas.calls[0].rect.is_equal_approx(Rect2(0, -band, WIDE, band)) and canvas.calls[0].color == dim, phase + ": top letterbox band dimmed")
		_expect(canvas.calls[1].kind == "rect" and canvas.calls[1].rect.is_equal_approx(Rect2(0, HEIGHT, WIDE, band)) and canvas.calls[1].color == dim, phase + ": bottom letterbox band dimmed")
		_expect(canvas.calls[2].kind == "rect" and canvas.calls[2].rect == Rect2(0, 0, 287, 750) and canvas.calls[2].color == dim, phase + ": left margin dimmed with the panel colour")
		_expect(canvas.calls[3].kind == "rect" and canvas.calls[3].rect == Rect2(1047, 0, 287, 750) and canvas.calls[3].color == dim, phase + ": right margin dimmed with the panel colour")
		_expect(canvas.calls[4].kind == "transform" and canvas.calls[4].position == Vector2(10.0 + 287.0 * 1.5, 20.0) and canvas.calls[4].scale == Vector2(1.5, 1.5), phase + ": centering transform keeps the caller origin/scale and shifts x by 287*scale")
		_expect(flow.canvas_calls_at_draw == 5, phase + ": flow draws after the centering transform")
		_expect(canvas.calls[5].kind == "transform" and canvas.calls[5].position == Vector2(10.0, 20.0) and canvas.calls[5].scale == Vector2(1.5, 1.5), phase + ": caller transform restored (never identity)")
	# 등정 종료는 정산 렌더러가 폭·전 폭 덮개를 스스로 처리한다: 드로어는 띠만 덮고 옮기지 않는다.
	flow.phase = "RUN_SETTLEMENT"
	var settlement := Recorder.new()
	drawer._draw_tower_ascent_playfield_flow_only(settlement, registry, WIDE, HEIGHT, transform)
	_expect(settlement.calls.size() == 2 and settlement.calls[0].rect.is_equal_approx(Rect2(0, -band, WIDE, band)) and settlement.calls[1].rect.is_equal_approx(Rect2(0, HEIGHT, WIDE, band)) and settlement.calls[0].color == NoncombatPanel.DIM_BY_PHASE["RUN_SETTLEMENT"], "RUN_SETTLEMENT: only the letterbox bands are dimmed, no shift (%d calls)" % settlement.calls.size())
	# 띠가 없는 창(16:9 이상): 띠 덮개 없음, 중앙 정렬만.
	flow.phase = "ENDING_CHOICE"
	var no_band := Recorder.new()
	drawer._draw_tower_ascent_playfield_flow_only(no_band, registry, WIDE, HEIGHT, {"origin": Vector2(10.0, 20.0), "scale": Vector2(1.5, 1.5)})
	_expect(no_band.calls.size() == 4 and no_band.calls[0].rect == Rect2(0, 0, 287, 750), "no letterbox → no band dims, centering only (%d calls)" % no_band.calls.size())
	# ROUTE_AIM 은 덮개 대상이 아니다(반대 레그).
	flow.phase = "ROUTE_AIM"
	var route := Recorder.new()
	drawer._draw_tower_ascent_playfield_flow_only(route, registry, WIDE, HEIGHT, transform)
	_expect(route.calls.is_empty(), "ROUTE_AIM draws no dims or transform (%d calls)" % route.calls.size())
	# 760 레거시: 아무것도 덧그리지 않는다(띠가 있어도).
	flow.phase = "ENDING_CHOICE"
	var legacy := Recorder.new()
	drawer._draw_tower_ascent_playfield_flow_only(legacy, registry, 760.0, HEIGHT, transform)
	_expect(legacy.calls.is_empty(), "760 legacy panels draw without margins, band dims or transform (%d calls)" % legacy.calls.size())
	registry.modules.clear()

# 전투 플레이필드 전체 패스(리테인드 배경이 없을 때 = 전투 직후 등정 종료의 실제 경로): battle_playfield_scene_drawer 의
# _draw_tower_ascent_flow 도 같은 헬퍼로 띠 덮개·중앙 정렬을 건다. transform_state 는 draw_context 에서 만든다.
func _verify_playfield_scene_drawer_path() -> void:
	var scene_drawer: Object = _adapt("res://scripts/core/battle_playfield_scene_drawer.gd").new()
	var registry := Registry.new()
	var flow := PanelFlow.new()
	registry.modules["tower_ascent_flow_owner"] = flow
	var band := WideFloor.vertical_band_field_px(CONTEXT_1594)
	var context := _wide_context({"shake_offset": Vector2(2.0, 0.0)})
	var state: Dictionary = NoncombatPanel.build_transform_state(context, WIDE)
	_expect(state.origin.is_equal_approx(Vector2(2.0 * 1594.0 / 1334.0, 50.0)) and state.scale.is_equal_approx(Vector2.ONE * 1594.0 / 1334.0) and is_equal_approx(float(state.letterbox_band), band), "transform state from draw_context: origin = game_offset + shake*scale, scale, band (%s)" % str(state))
	_expect(NoncombatPanel.build_transform_state({"width": 760.0, "game_offset": Vector2(0, 50), "render_scale": 1.44}, 760.0).letterbox_band == 0.0, "760 draw_context → band 0")
	flow.phase = "GAUNTLET_TRANSITION"
	var canvas := Recorder.new()
	scene_drawer._draw_tower_ascent_flow(canvas, registry, context, WIDE, HEIGHT)
	_expect(flow.draw_count == 1 and canvas.calls.size() == 6, "playfield-scene path: band dims + side dims + transform + restore around the flow draw (%d calls)" % canvas.calls.size())
	if canvas.calls.size() == 6:
		_expect(canvas.calls[0].rect.is_equal_approx(Rect2(0, -band, WIDE, band)) and canvas.calls[3].rect == Rect2(1047, 0, 287, 750) and canvas.calls[0].color == NoncombatPanel.DIM_BY_PHASE["GAUNTLET_TRANSITION"], "playfield-scene path dims")
		_expect(canvas.calls[4].kind == "transform" and canvas.calls[4].position.is_equal_approx(state.origin + Vector2(287.0 * float(state.scale.x), 0.0)) and canvas.calls[5].position.is_equal_approx(state.origin), "playfield-scene path centres with the context transform and restores it")
	flow.phase = "RUN_SETTLEMENT"
	canvas.calls.clear()
	scene_drawer._draw_tower_ascent_flow(canvas, registry, context, WIDE, HEIGHT)
	_expect(canvas.calls.size() == 2 and canvas.calls[1].rect.is_equal_approx(Rect2(0, HEIGHT, WIDE, band)), "playfield-scene path RUN_SETTLEMENT: bands only (%d)" % canvas.calls.size())
	flow.phase = "COMBAT"
	canvas.calls.clear()
	scene_drawer._draw_tower_ascent_flow(canvas, registry, context, WIDE, HEIGHT)
	_expect(canvas.calls.is_empty() and flow.draw_count == 3, "COMBAT flow draw passes through untouched (negative)")
	flow.phase = "NODE_MODAL"
	canvas.calls.clear()
	scene_drawer._draw_tower_ascent_flow(canvas, registry, context, WIDE, HEIGHT)
	_expect(canvas.calls.is_empty() and flow.draw_count == 3, "screen-space NODE_MODAL is not drawn in the playfield pass (negative)")
	registry.modules.clear()

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

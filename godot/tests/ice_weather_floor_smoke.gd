extends SceneTree

# 빙결(ice) 날씨 바닥 빙하 연출 씰(실플레이 9차, 2026-09-16).
# 계약: (1) 옛 띠 2장+사선 선 대신 구운 서리·균열 시트(타일)·네 벽 서리 테두리·바닥 깊이·광택 띠로 그린다.
# (2) 베이크는 고정 시드로 결정적이고 전역 RNG 를 건드리지 않으며, 한 장당 로딩 틱 예산 안에 든다.
# (3) 시트는 이음새 없이 타일되고 반투명(배우 위에 덮여도 읽힘), 균열은 밝은 빛으로 얹힌다.
# (4) 테두리는 벽 쪽이 진하고 안쪽으로 사라진다. (5) LOD 계획: 시트·깊이·네 벽 테두리는 LOD 무관(72 FPS 상한 =
# 심각 LOD 가 제품 기본값), LOD 에서는 광택 띠만 뺀다.
# (6) 실제 CanvasItem 드로우 경로가 오류 없이 돌고(프리웜 draw 포함), 선 스트로크는 0.

const WeatherEventRenderer := preload("res://scripts/stages/common/weather_event_renderer.gd")
const WeatherEventState := preload("res://scripts/stages/common/weather_event_state.gd")
const ICE_SHEET_BAKE_BUDGET_MSEC := 450
const ICE_EDGE_BAKE_BUDGET_MSEC := 300

var _failures: Array[String] = []


class DrawProbe extends Node2D:
	var renderer: RefCounted
	var weather: RefCounted
	var lod := 1.0
	var draws := 0
	var sheen_phases: Array = []
	func _draw() -> void:
		renderer.draw(weather, self, Vector2(3.0, -2.0), lod)
		# 광택 띠: 필드 밖으로 나가는 위상에서도 예외 없이 잘라 그린다(세 위상 직접 호출).
		for msec in sheen_phases:
			renderer._draw_ice_sheen(self, Vector2.ZERO, 760.0, int(msec))
		draws += 1


func _init() -> void:
	call_deferred("run")


func run() -> void:
	_bake_contract()
	_sheet_contract()
	_edge_contract()
	_plan_contract()
	await _real_draw_contract()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("ice_weather_floor_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _bake_contract() -> void:
	for key in WeatherEventRenderer.ICE_TEXTURE_KEYS:
		_expect(WeatherEventRenderer.PREWARM_TEXTURE_KEYS.has(key), "%s is prewarmed on the staged loading path" % key)
	# 전역 RNG 무접촉: 시드 고정 → 베이크 → 다음 난수가 베이크 없이 뽑은 값과 같다.
	seed(4242)
	var expected := [randi(), randi(), randi()]
	seed(4242)
	var renderer: RefCounted = WeatherEventRenderer.new()
	var started := Time.get_ticks_msec()
	var sheet: Texture2D = renderer._build_texture("ice_sheet")
	var sheet_msec := Time.get_ticks_msec() - started
	started = Time.get_ticks_msec()
	var edge: Texture2D = renderer._build_texture("ice_frost_edge")
	var edge_msec := Time.get_ticks_msec() - started
	var edge_v: Texture2D = renderer._build_texture("ice_frost_edge_v")
	var depth: Texture2D = renderer._build_texture("ice_depth")
	var after := [randi(), randi(), randi()]
	_expect(after == expected, "ice bakes never advance the global RNG")
	_expect(sheet != null and edge != null and edge_v != null and depth != null, "all four ice textures bake")
	_expect(sheet_msec <= ICE_SHEET_BAKE_BUDGET_MSEC, "ice sheet bake fits a loading tick budget (%d ms <= %d)" % [sheet_msec, ICE_SHEET_BAKE_BUDGET_MSEC])
	_expect(edge_msec <= ICE_EDGE_BAKE_BUDGET_MSEC, "frost edge bake fits a loading tick budget (%d ms <= %d)" % [edge_msec, ICE_EDGE_BAKE_BUDGET_MSEC])
	# 결정성: 두 번째 렌더러가 같은 바이트를 굽는다.
	var again: Texture2D = WeatherEventRenderer.new()._build_texture("ice_sheet")
	_expect(sheet.get_image().get_data() == again.get_image().get_data(), "ice sheet bake is deterministic across renderer instances")
	# 세로 테두리 = 가로 테두리를 시계 방향 회전(0행 → 오른쪽 열).
	var h: Image = edge.get_image()
	var v: Image = edge_v.get_image()
	_expect(v.get_width() == h.get_height() and v.get_height() == h.get_width(), "vertical frost edge is the rotated horizontal one")
	_expect(v.get_pixel(v.get_width() - 1, 5).a > 0.5 and v.get_pixel(0, 5).a < 0.05, "vertical frost edge keeps the wall on its right column")
	print("ICE_FLOOR bake sheet=%dms edge=%dms" % [sheet_msec, edge_msec])


func _sheet_contract() -> void:
	var image: Image = WeatherEventRenderer.new()._build_texture("ice_sheet").get_image()
	var size := image.get_width()
	_expect(size == WeatherEventRenderer.ICE_SHEET_TEXTURE_SIZE and image.get_height() == size, "sheet is a %d square" % WeatherEventRenderer.ICE_SHEET_TEXTURE_SIZE)
	var alpha_sum := 0.0
	var bright := 0
	var min_alpha := 1.0
	var max_alpha := 0.0
	for y in range(0, size, 2):
		for x in range(0, size, 2):
			var p: Color = image.get_pixel(x, y)
			alpha_sum += p.a
			min_alpha = minf(min_alpha, p.a)
			max_alpha = maxf(max_alpha, p.a)
			if p.a > 0.7 and p.get_luminance() > 0.8:
				bright += 1
	var samples := float((size / 2) * (size / 2))
	var mean_alpha := alpha_sum / samples
	_expect(mean_alpha > 0.30 and mean_alpha < 0.70, "sheet stays translucent over the actors (mean alpha %.2f)" % mean_alpha)
	_expect(min_alpha < 0.45 and max_alpha > 0.85, "sheet has both clear ice and bright veins (alpha %.2f..%.2f)" % [min_alpha, max_alpha])
	_expect(bright > int(samples * 0.005) and bright < int(samples * 0.25), "bright crack veins cover a thin share of the sheet (%d of %d samples)" % [bright, int(samples)])
	# 이음새: 왼쪽 열↔오른쪽 열, 윗줄↔아랫줄이 연속.
	var seam_x := 0.0
	var seam_y := 0.0
	var interior := 0.0
	for i in range(size):
		seam_x += _pixel_delta(image.get_pixel(0, i), image.get_pixel(size - 1, i))
		seam_y += _pixel_delta(image.get_pixel(i, 0), image.get_pixel(i, size - 1))
		interior += _pixel_delta(image.get_pixel(size / 2, i), image.get_pixel(size / 2 + 40, i))
	_expect(seam_x < interior * 0.5 and seam_y < interior * 0.5, "sheet tiles seamlessly (seam %.1f/%.1f vs interior %.1f)" % [seam_x, seam_y, interior])
	_expect(image.get_pixel(size / 3, size / 3).b >= image.get_pixel(size / 3, size / 3).r, "sheet reads cold blue")


func _edge_contract() -> void:
	var image: Image = WeatherEventRenderer.new()._build_texture("ice_frost_edge").get_image()
	var length := image.get_width()
	var depth := image.get_height()
	var wall_alpha := 0.0
	var mid_alpha := 0.0
	var inner_alpha := 0.0
	var front_min := depth
	var front_max := 0
	for x in range(length):
		wall_alpha += image.get_pixel(x, 0).a
		mid_alpha += image.get_pixel(x, depth / 2).a
		inner_alpha += image.get_pixel(x, depth - 1).a
		var front := 0
		for y in range(depth):
			if image.get_pixel(x, y).a > 0.08:
				front = y
		front_min = mini(front_min, front)
		front_max = maxi(front_max, front)
	wall_alpha /= float(length)
	mid_alpha /= float(length)
	inner_alpha /= float(length)
	_expect(wall_alpha > 0.55, "frost is thick at the wall (mean alpha %.2f)" % wall_alpha)
	_expect(inner_alpha < 0.03, "frost fades to nothing at the inner edge (mean alpha %.3f)" % inner_alpha)
	_expect(wall_alpha > mid_alpha and mid_alpha > inner_alpha, "frost thins monotonically inward (%.2f > %.2f > %.3f)" % [wall_alpha, mid_alpha, inner_alpha])
	_expect(front_max - front_min >= depth / 5, "frost front is jagged, not a flat band (front rows %d..%d)" % [front_min, front_max])


func _plan_contract() -> void:
	var full: Dictionary = WeatherEventRenderer.get_ice_draw_plan(760.0, 1.0)
	_expect(int(full.sheet_tiles) == 9 and int(full.edges) == 4 and bool(full.sheen) and bool(full.depth_band) and int(full.line_draws) == 0, "760 full quality: 9 tiles, 4 edges, sheen, no lines (%s)" % str(full))
	var wide: Dictionary = WeatherEventRenderer.get_ice_draw_plan(1334.0, 1.0)
	_expect(int(wide.sheet_tiles) == 18, "1334 wide field tiles the sheet across the full width (%d)" % int(wide.sheet_tiles))
	var lod: Dictionary = WeatherEventRenderer.get_ice_draw_plan(760.0, 0.9)
	_expect(int(lod.edges) == 4 and not bool(lod.sheen), "LOD keeps the edges and drops the sheen")
	var severe: Dictionary = WeatherEventRenderer.get_ice_draw_plan(760.0, 0.5)
	_expect(int(severe.edges) == 4 and not bool(severe.sheen) and is_equal_approx(float(severe.sheet_alpha), float(full.sheet_alpha)) and int(severe.sheet_tiles) == 9, "severe LOD (72 FPS cap default) keeps the full floor and drops only the sheen")
	var capped: Dictionary = WeatherEventRenderer.get_ice_draw_plan(760.0, WeatherEventRenderer.WeatherEventRenderBudget.SEVERE_LOD_ACTIVE_THRESHOLD - 0.08)
	_expect(int(capped.edges) == 4 and bool(capped.depth_band), "FPS-cap effect scale (0.58) still draws four frost edges")
	# 스냅샷 경로: ice 일 때만 계획이 실린다.
	var weather: RefCounted = WeatherEventState.new()
	var renderer: RefCounted = WeatherEventRenderer.new()
	var idle: Dictionary = renderer.build_visual_snapshot(weather)
	_expect((idle.get("ice_draw_plan", {}) as Dictionary).is_empty(), "no ice plan without ice weather")
	weather.force_start_weather_event("ice", 1, 1, null, null)
	var active: Dictionary = renderer.build_visual_snapshot(weather)
	_expect(int((active.get("ice_draw_plan", {}) as Dictionary).get("sheet_tiles", 0)) == 9, "visual snapshot carries the ice draw plan")
	# 옛 연출 잔재 없음: 사선 선 카운트 상수·draw_line 호출이 ice 분기에 없다.
	var source := FileAccess.get_file_as_string("res://scripts/stages/common/weather_event_renderer.gd")
	_expect(source.find("ICE_OVERLAY_LINE_COUNT") < 0, "old ice streak-line constants are gone")
	var ice_branch_start := source.find("func _draw_ice_floor(")
	var ice_branch_end := source.find("func _draw_sand_segments(")
	_expect(ice_branch_start > 0 and ice_branch_end > ice_branch_start and source.substr(ice_branch_start, ice_branch_end - ice_branch_start).find("draw_line(") < 0, "ice floor draws with light (textures/primitives), no stroke lines")


func _real_draw_contract() -> void:
	var weather: RefCounted = WeatherEventState.new()
	weather.force_start_weather_event("ice", 1, 1, null, null)
	var renderer: RefCounted = WeatherEventRenderer.new()
	renderer.prewarm_assets()
	var probe := DrawProbe.new()
	probe.renderer = renderer
	probe.weather = weather
	root.add_child(probe)
	for lod in [1.0, 0.9, 0.5]:
		probe.lod = lod
		probe.queue_redraw()
		await process_frame
	_expect(probe.draws >= 3, "real CanvasItem draw path ran for every LOD (%d)" % probe.draws)
	probe.sheen_phases = [0, int(WeatherEventRenderer.ICE_SHEEN_PERIOD_MSEC * 0.5), WeatherEventRenderer.ICE_SHEEN_PERIOD_MSEC - 1]
	probe.lod = 1.0
	probe.queue_redraw()
	await process_frame
	_expect(probe.draws >= 4, "sheen band clips at every travel phase without errors (%d)" % probe.draws)
	probe.queue_free()
	await process_frame


func _pixel_delta(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) + absf(a.a - b.a)


func _expect(value: bool, label: String) -> void:
	if not value:
		_failures.append(label)

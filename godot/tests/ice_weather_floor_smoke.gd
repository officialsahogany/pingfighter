extends SceneTree

# 빙결(ice) 날씨 바닥 얼음 띠 연출 씰(실플레이 9차 빙하판 → 12차 되돌림, 2026-09-17).
# 계약: (1) 필드 전체 빙하판 대신 원본 핑파이터처럼 플레이어/보스 쪽 바닥 띠(RINK 56px) 2장에만 서리 스트립 + 벽 서리
# 테두리 + 반짝임 + 광택 띠. 필드 가운데는 손대지 않는다.
# (2) 베이크는 고정 시드로 결정적이고 전역 RNG 를 건드리지 않으며, 한 장당 로딩 틱 예산 안에 든다.
# (3) 스트립은 가로 이음새 없이 이어지고 벽 쪽이 짙고 안쪽 끝은 투명하며, 얼음 결정 정맥은 밝은 빛으로 얹힌다.
# (4) 테두리는 벽 쪽이 진하고 안쪽으로 사라진다. (5) LOD 계획: 띠·테두리는 LOD 무관(72 FPS 상한 = 심각 LOD 가
# 제품 기본값), LOD 에서는 광택 띠만 뺀다. (6) 반짝임 입자는 띠 안에서만 생성된다(난수 소비 무변).
# (7) 실제 CanvasItem 드로우 경로가 오류 없이 돌고(프리웜 draw 포함), 선 스트로크는 0.

const WeatherEventRenderer := preload("res://scripts/stages/common/weather_event_renderer.gd")
const WeatherEventState := preload("res://scripts/stages/common/weather_event_state.gd")
const ICE_RINK_BAKE_BUDGET_MSEC := 450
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
	_rink_contract()
	_edge_contract()
	_plan_contract()
	_sparkle_contract()
	await _real_draw_contract()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("ice_weather_floor_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _bake_contract() -> void:
	for key in WeatherEventRenderer.ICE_TEXTURE_KEYS:
		_expect(WeatherEventRenderer.PREWARM_TEXTURE_KEYS.has(key), "%s is prewarmed on the staged loading path" % key)
	for stale in ["ice_sheet", "ice_depth", "ice_frost_edge_v"]:
		_expect(not WeatherEventRenderer.PREWARM_TEXTURE_KEYS.has(stale), "old full-field ice texture %s is no longer baked" % stale)
	# 전역 RNG 무접촉: 시드 고정 → 베이크 → 다음 난수가 베이크 없이 뽑은 값과 같다.
	seed(4242)
	var expected := [randi(), randi(), randi()]
	seed(4242)
	var renderer: RefCounted = WeatherEventRenderer.new()
	var started := Time.get_ticks_msec()
	var rink: Texture2D = renderer._build_texture("ice_rink")
	var rink_msec := Time.get_ticks_msec() - started
	started = Time.get_ticks_msec()
	var edge: Texture2D = renderer._build_texture("ice_frost_edge")
	var edge_msec := Time.get_ticks_msec() - started
	var after := [randi(), randi(), randi()]
	_expect(after == expected, "ice bakes never advance the global RNG")
	_expect(rink != null and edge != null, "both ice textures bake")
	_expect(rink_msec <= ICE_RINK_BAKE_BUDGET_MSEC, "ice rink strip bake fits a loading tick budget (%d ms <= %d)" % [rink_msec, ICE_RINK_BAKE_BUDGET_MSEC])
	_expect(edge_msec <= ICE_EDGE_BAKE_BUDGET_MSEC, "frost edge bake fits a loading tick budget (%d ms <= %d)" % [edge_msec, ICE_EDGE_BAKE_BUDGET_MSEC])
	var again: Texture2D = WeatherEventRenderer.new()._build_texture("ice_rink")
	_expect(rink.get_image().get_data() == again.get_image().get_data(), "ice rink bake is deterministic across renderer instances")
	print("ICE_FLOOR bake rink=%dms edge=%dms" % [rink_msec, edge_msec])


func _rink_contract() -> void:
	var image: Image = WeatherEventRenderer.new()._build_texture("ice_rink").get_image()
	var length := image.get_width()
	var height := image.get_height()
	_expect(length == WeatherEventRenderer.ICE_RINK_TEXTURE_LENGTH and height == WeatherEventRenderer.ICE_RINK_TEXTURE_HEIGHT, "rink strip is %dx%d" % [WeatherEventRenderer.ICE_RINK_TEXTURE_LENGTH, WeatherEventRenderer.ICE_RINK_TEXTURE_HEIGHT])
	var wall_alpha := 0.0
	var mid_alpha := 0.0
	var inner_alpha := 0.0
	var bright := 0
	var max_alpha := 0.0
	for x in range(length):
		wall_alpha += image.get_pixel(x, 0).a
		mid_alpha += image.get_pixel(x, height / 2).a
		inner_alpha += image.get_pixel(x, height - 1).a
		for y in range(0, height, 2):
			var p: Color = image.get_pixel(x, y)
			max_alpha = maxf(max_alpha, p.a)
			if p.a > 0.5 and p.get_luminance() > 0.85:
				bright += 1
	wall_alpha /= float(length)
	mid_alpha /= float(length)
	inner_alpha /= float(length)
	var samples := float(length * (height / 2))
	_expect(wall_alpha > 0.18 and wall_alpha < 0.60, "rink base is a soft frost at the wall like the original (mean alpha %.2f)" % wall_alpha)
	_expect(inner_alpha < 0.02, "rink fades to nothing at the inner edge so the mid field stays clean (%.3f)" % inner_alpha)
	_expect(wall_alpha > mid_alpha and mid_alpha > inner_alpha, "rink thins monotonically inward (%.2f > %.2f > %.3f)" % [wall_alpha, mid_alpha, inner_alpha])
	_expect(max_alpha > 0.6, "ice crystal veins read as bright light on the strip (max alpha %.2f)" % max_alpha)
	_expect(bright > int(samples * 0.004) and bright < int(samples * 0.30), "crystal veins cover a thin share of the strip (%d of %d samples)" % [bright, int(samples)])
	# 가로 이음새: 왼쪽 열↔오른쪽 열 연속.
	var seam := 0.0
	var interior := 0.0
	for y in range(height):
		seam += _pixel_delta(image.get_pixel(0, y), image.get_pixel(length - 1, y))
		interior += _pixel_delta(image.get_pixel(length / 2, y), image.get_pixel(length / 2 + 40, y))
	_expect(seam < interior * 0.5, "rink strip tiles seamlessly across the width (seam %.1f vs interior %.1f)" % [seam, interior])
	var sample: Color = image.get_pixel(length / 3, 4)
	_expect(sample.b >= sample.r, "rink reads cold blue-white")


func _edge_contract() -> void:
	var image: Image = WeatherEventRenderer.new()._build_texture("ice_frost_edge").get_image()
	var length := image.get_width()
	var depth := image.get_height()
	_expect(depth == WeatherEventRenderer.ICE_FROST_EDGE_DEPTH and float(depth) < WeatherEventRenderer.ICE_RINK_HEIGHT, "frost edge is shallower than the rink band (%d < %.0f)" % [depth, WeatherEventRenderer.ICE_RINK_HEIGHT])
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
	_expect(is_equal_approx(WeatherEventState.ICE_RINK_HEIGHT, WeatherEventRenderer.ICE_RINK_HEIGHT), "state and renderer agree on the rink height")
	var full: Dictionary = WeatherEventRenderer.get_ice_draw_plan(760.0, 1.0)
	_expect(int(full.rink_bands) == 2 and int(full.rink_strips) == 4 and int(full.edges) == 2 and bool(full.sheen) and int(full.sheet_tiles) == 0 and not bool(full.depth_band) and int(full.line_draws) == 0, "760 full quality: 2 bands (4 strips), 2 edges, sheen, no full-field sheet/depth, no lines (%s)" % str(full))
	var wide: Dictionary = WeatherEventRenderer.get_ice_draw_plan(1334.0, 1.0)
	_expect(int(wide.rink_strips) == 8 and int(wide.sheet_tiles) == 0, "1334 wide field spans the bands across the full width without a field sheet (%d strips)" % int(wide.rink_strips))
	var lod: Dictionary = WeatherEventRenderer.get_ice_draw_plan(760.0, 0.9)
	_expect(int(lod.edges) == 2 and int(lod.rink_bands) == 2 and not bool(lod.sheen), "LOD keeps the bands and edges and drops the sheen")
	var severe: Dictionary = WeatherEventRenderer.get_ice_draw_plan(760.0, 0.5)
	_expect(int(severe.rink_bands) == 2 and int(severe.edges) == 2 and not bool(severe.sheen) and is_equal_approx(float(severe.rink_alpha), float(full.rink_alpha)), "severe LOD (72 FPS cap default) keeps the full bands and drops only the sheen")
	var rects: Array = WeatherEventRenderer.get_ice_rink_rects(760.0)
	_expect(rects.size() == 2 and (rects[0] as Rect2) == Rect2(0.0, 0.0, 760.0, WeatherEventRenderer.ICE_RINK_HEIGHT) and (rects[1] as Rect2) == Rect2(0.0, 750.0 - WeatherEventRenderer.ICE_RINK_HEIGHT, 760.0, WeatherEventRenderer.ICE_RINK_HEIGHT), "rink rects hug the boss ceiling and the player floor only")
	# 스냅샷 경로: ice 일 때만 계획이 실린다.
	var weather: RefCounted = WeatherEventState.new()
	var renderer: RefCounted = WeatherEventRenderer.new()
	var idle: Dictionary = renderer.build_visual_snapshot(weather)
	_expect((idle.get("ice_draw_plan", {}) as Dictionary).is_empty(), "no ice plan without ice weather")
	weather.force_start_weather_event("ice", 1, 1, null, null)
	var active: Dictionary = renderer.build_visual_snapshot(weather)
	_expect(int((active.get("ice_draw_plan", {}) as Dictionary).get("rink_bands", 0)) == 2, "visual snapshot carries the ice draw plan")
	# 옛 연출 잔재 없음: 전체 시트 타일·깊이 층·사선 선이 ice 분기에 없다.
	var source := FileAccess.get_file_as_string("res://scripts/stages/common/weather_event_renderer.gd")
	_expect(source.find("ICE_OVERLAY_LINE_COUNT") < 0 and source.find("ICE_SHEET_TEXTURE_SIZE") < 0 and source.find("ICE_FLOOR_DEPTH_HEIGHT") < 0, "old full-field ice constants are gone")
	var ice_branch_start := source.find("func _draw_ice_floor(")
	var ice_branch_end := source.find("func _draw_sand_segments(")
	var ice_branch := source.substr(ice_branch_start, ice_branch_end - ice_branch_start)
	_expect(ice_branch_start > 0 and ice_branch_end > ice_branch_start and ice_branch.find("draw_line(") < 0, "ice floor draws with light (textures/primitives), no stroke lines")
	_expect(ice_branch.find("get_ice_rink_rects(") >= 0, "sheen is clipped to the rink rects, never the whole field")


func _sparkle_contract() -> void:
	# 반짝임 입자는 위/아래 얼음 띠 안에서만 생긴다. 난수 소비는 옛 판(x, y 각 1회)과 같다.
	var weather: RefCounted = WeatherEventState.new()
	weather.force_start_weather_event("ice", 1, 1, null, null)
	seed(777)
	var top := 0
	var bottom := 0
	var stray := 0
	for _i in range(200):
		var particle: Dictionary = weather._make_particle("ice")
		weather.weather_particles.append(particle)
		var y: float = float(particle.get("y", -1.0))
		if y >= 0.0 and y <= WeatherEventState.ICE_RINK_HEIGHT:
			top += 1
		elif y >= 750.0 - WeatherEventState.ICE_RINK_HEIGHT and y <= 750.0:
			bottom += 1
		else:
			stray += 1
	_expect(stray == 0, "no ice sparkle spawns in the mid field (%d strays)" % stray)
	_expect(top >= 60 and bottom >= 60, "sparkles split between the boss band and the player band (%d / %d)" % [top, bottom])
	seed(777)
	var draws_before := [randf(), randf()]
	seed(777)
	weather._make_particle("ice")
	var draws_after := [randf(), randf()]
	seed(777)
	for _draw in range(6):
		randf_range(0.0, 1.0)
	var expected_after := [randf(), randf()]
	_expect(draws_after == expected_after and draws_before != draws_after, "an ice sparkle spawn consumes exactly six global randf_range draws as before (band y, x, vx, vy, life, size)")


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

extends SceneTree

# 사막화(sand) 날씨 넓은 전장(1334) 배치·잔여 실창 Vulkan QA (2026-09-20).
# 버그 1: 모래 가로축이 760 시절 상수 40~720 에 고정돼 1334 전장에서 왼쪽 절반에만 사막이 깔렸다.
# 버그 2: 깊이 0 열에도 1.4px 윤곽선이 바닥선에 남고 0.5~1.0 잔여가 그려져 "보이는데 공이 통과해 실점하는"
#         얇은 모래가 남았다.
# 절차: 제품 부트 → 날씨 없음 캡처(00) → debug_force_weather_event("sand") 뒤 위/아래 깊이를 평평한 30 으로
# 고정 → 캡처(01): 40~1294 를 8구간으로 나눠 위·아래 띠 모두에 새 모래 픽셀이 있어야 한다(옛 코드는 720 너머
# 구간이 빈다). 이어 x 600~1000 열을 0(한 열은 0.8 잔여)으로 비우고 캡처(02): 그 틈의 바닥 6px 줄에 날씨 없음
# 대비 바뀐 모래색 픽셀이 없어야 한다(옛 코드는 윤곽선·잔여 열이 얇은 띠로 남는다).
# 캡처는 content_scale DISABLED(제품 스트레치 공허 GREEN 방지). 산출: docs/qa/sand_weather_wide_20260920/.

const WeatherEventState := preload("res://scripts/stages/common/weather_event_state.gd")
const OUTPUT := "res://../docs/qa/sand_weather_wide_20260920/"
const WINDOW := Vector2i(1334, 750)
const FLAT_DEPTH := 30.0
const GAP_START_X := 600.0
const GAP_END_X := 1000.0
const RESIDUE_X := 800.0
const RESIDUE_DEPTH := 0.8
const GAP_EDGE_MARGIN := 64.0
const BINS := 8
const MIN_NEW_SAND_PIXELS_PER_BIN := 400
const MAX_GAP_RESIDUE_PIXELS := 12

var battle: Node
var registry: Object
var weather: Object


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	get_root().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_root().content_scale_size = Vector2i.ZERO
	get_root().size = WINDOW
	var selection := get_root().get_node("GameSelectionState")
	selection.set_character({"id": "ufo_player", "runtime_id": "smasher", "name": "한미량"})
	selection.set_stage(1)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	if change_scene_to_file("res://scenes/main.tscn") != OK:
		_fail("main scene failed to open")
		return
	var deadline := Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < deadline:
		battle = current_scene
		if battle != null and battle.has_method("_is_boot_warmup_finished") and battle._is_boot_warmup_finished() and battle._is_battle_initialized() and battle._is_mobile_touch_scene_ready():
			break
		await process_frame
	if battle == null or not battle._is_boot_warmup_finished():
		_fail("production boot did not finish")
		return
	print("SAND-QA production boot ready")
	battle.set_process(false)
	battle.set_physics_process(false)
	registry = battle.get("gameplay_modules")
	registry.get_instance("round_flow_state").pause_serve_for_intro()
	weather = registry.get_instance("weather_event_state")
	# 패들·공은 아래 띠의 판정 구간(틈 600~1000) 밖에 둔다.
	battle.set("player_pos", Vector2(60.0, 700.0))
	battle.set("ball_active", true)
	battle.set("ball_pos", Vector2(500.0, 300.0))
	battle.set("ball_vel", Vector2.ZERO)
	get_root().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_root().content_scale_size = Vector2i.ZERO
	get_root().size = WINDOW
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var before: Image = await _capture("00_no_weather_wide")
	if before == null:
		return
	var result: Dictionary = weather.debug_force_weather_event("sand", battle, registry)
	if not bool(result.get("started", false)):
		_fail("sand weather did not start: %s" % str(result))
		return
	for frame in range(40):
		weather.update(battle, registry, 1.0 / 60.0)
	var context: Dictionary = weather.get_weather_context()
	var field_w: float = float(context.get("width", 760.0))
	var bottom: Array = weather._get_sand_depths("bottom")
	var top: Array = weather._get_sand_depths("top")
	var expected_segments: int = int(floor((field_w - 2.0 * WeatherEventState.SAND_HORIZONTAL_MARGIN) / WeatherEventState.SAND_SEG_SIZE))
	print("SAND-QA field width=%.0f bottom segments=%d top segments=%d expected=%d" % [field_w, bottom.size(), top.size(), expected_segments])
	if field_w < 1300.0 or bottom.size() != expected_segments or top.size() != expected_segments:
		_fail("sand wall segment count does not follow the wide playfield width")
		return
	_fill_depths(bottom, FLAT_DEPTH)
	_fill_depths(top, FLAT_DEPTH)
	weather.sand_depths = bottom
	weather._mark_sand_visual_dirty()
	var flat: Image = await _capture("01_sand_flat_wide")
	if flat == null:
		return
	# 화면 좌표: 제품 뷰 레이아웃(game_offset/game_size/render_scale). 창 바닥이 아니라 전장 바닥을 잰다.
	var layout: Dictionary = registry.get_instance("battle_view_layout").build_game_layout(Vector2(WINDOW), field_w, 750.0)
	var offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var size: Vector2 = layout.get("game_size", Vector2(WINDOW))
	var scale: float = float(layout.get("render_scale", 1.0))
	var field_top: int = int(offset.y)
	var field_bottom: int = int(offset.y + size.y)
	var band: int = maxi(8, int(FLAT_DEPTH * scale) - 2)
	print("SAND-QA field rect=%s scale=%.3f band=%d" % [Rect2(offset, size), scale, band])
	var ok := true
	var axis_start: float = WeatherEventState.SAND_HORIZONTAL_MARGIN
	var axis_end: float = field_w - WeatherEventState.SAND_HORIZONTAL_MARGIN
	var bin_width: float = (axis_end - axis_start) / float(BINS)
	for bin in range(BINS):
		var x0: int = int(offset.x + (axis_start + bin_width * float(bin)) * scale)
		var x1: int = int(offset.x + (axis_start + bin_width * float(bin + 1)) * scale)
		var bottom_new: int = _count_new_sand(before, flat, x0, field_bottom - band, x1 - x0, band)
		var top_new: int = _count_new_sand(before, flat, x0, field_top, x1 - x0, band)
		print("SAND-QA bin %d field x %.0f..%.0f: bottom new sand=%d top new sand=%d" % [bin, axis_start + bin_width * float(bin), axis_start + bin_width * float(bin + 1), bottom_new, top_new])
		if bottom_new < MIN_NEW_SAND_PIXELS_PER_BIN:
			push_error("SAND-QA bottom sand missing in bin %d (%d px) — desert does not span the wide playfield" % [bin, bottom_new])
			ok = false
		if top_new < MIN_NEW_SAND_PIXELS_PER_BIN:
			push_error("SAND-QA top sand missing in bin %d (%d px) — desert does not span the wide playfield" % [bin, top_new])
			ok = false
	# 틈: 600~1000 열을 비우고(한 열은 문턱 아래 0.8 잔여) 바닥 줄에 아무것도 남지 않아야 한다.
	var residue_column: int = -1
	for index in range(bottom.size()):
		var center_x: float = axis_start + float(index) * WeatherEventState.SAND_SEG_SIZE + WeatherEventState.SAND_SEG_SIZE * 0.5
		if center_x >= GAP_START_X and center_x <= GAP_END_X:
			bottom[index] = 0.0
			if residue_column < 0 and center_x >= RESIDUE_X:
				residue_column = index
	if residue_column >= 0:
		bottom[residue_column] = RESIDUE_DEPTH
	weather.sand_depths = bottom
	weather._mark_sand_visual_dirty()
	var gap: Image = await _capture("02_sand_gap_wide")
	if gap == null:
		return
	# 틈 양끝은 테이퍼 쐐기(렌더 스트라이드 최대 4열 = 48px + 윤곽선)를 제외한다.
	var gap_x0: int = int(offset.x + (GAP_START_X + GAP_EDGE_MARGIN) * scale)
	var gap_x1: int = int(offset.x + (GAP_END_X - GAP_EDGE_MARGIN) * scale)
	var residue: int = _count_new_sand(before, gap, gap_x0, field_bottom - 6, gap_x1 - gap_x0, 6)
	var residue_any: int = _count_changed(before, gap, gap_x0, field_bottom - 6, gap_x1 - gap_x0, 6)
	var neighbour_kept: int = _count_new_sand(before, gap, int(offset.x + 200.0 * scale), field_bottom - band, int(200.0 * scale), band)
	print("SAND-QA gap floor rows (field x %.0f..%.0f, residue column at x≈%.0f depth %.1f): new sand=%d changed=%d | kept sand left of gap=%d" % [GAP_START_X + GAP_EDGE_MARGIN, GAP_END_X - GAP_EDGE_MARGIN, RESIDUE_X, RESIDUE_DEPTH, residue, residue_any, neighbour_kept])
	if residue > MAX_GAP_RESIDUE_PIXELS or residue_any > MAX_GAP_RESIDUE_PIXELS * 2:
		push_error("SAND-QA cleared sand still leaves a thin residue line on the floor (new sand=%d changed=%d)" % [residue, residue_any])
		ok = false
	if neighbour_kept < MIN_NEW_SAND_PIXELS_PER_BIN:
		push_error("SAND-QA sand outside the gap should stay drawn (%d px)" % neighbour_kept)
		ok = false
	if not ok:
		quit(1)
		return
	print("sand_weather_wide_vulkan_qa: ok captures=3")
	quit(0)


func _fill_depths(depths: Array, depth: float) -> void:
	for index in range(depths.size()):
		depths[index] = depth


func _is_new_sand(before: Color, after: Color) -> bool:
	return after.r - before.r > 0.08 and after.r > after.b + 0.08


func _count_new_sand(before: Image, after: Image, x0: int, y0: int, w: int, h: int) -> int:
	var count := 0
	for y in range(maxi(0, y0), mini(after.get_height(), y0 + h)):
		for x in range(maxi(0, x0), mini(after.get_width(), x0 + w)):
			if _is_new_sand(before.get_pixel(x, y), after.get_pixel(x, y)):
				count += 1
	return count


func _count_changed(before: Image, after: Image, x0: int, y0: int, w: int, h: int) -> int:
	var count := 0
	for y in range(maxi(0, y0), mini(after.get_height(), y0 + h)):
		for x in range(maxi(0, x0), mini(after.get_width(), x0 + w)):
			var pa: Color = before.get_pixel(x, y)
			var pb: Color = after.get_pixel(x, y)
			if absf(pa.r - pb.r) + absf(pa.g - pb.g) + absf(pa.b - pb.b) > 0.15:
				count += 1
	return count


func _capture(label: String) -> Image:
	battle.request_battle_redraw()
	battle._flush_battle_redraw_request()
	await process_frame
	await RenderingServer.frame_post_draw
	var capture := get_root().get_texture().get_image()
	if capture.get_size() != WINDOW or capture.save_png(OUTPUT + label + ".png") != OK:
		_fail("capture size/save failed: " + label)
		return null
	print("SAND-QA captured %s" % label)
	return capture


func _fail(message: String) -> void:
	push_error("SAND-QA " + message)
	quit(1)

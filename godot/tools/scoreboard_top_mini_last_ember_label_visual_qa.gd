extends SceneTree

# 상단 미니 점수판 마지막 불씨 연출(머리 표지 + 불타는 판) 실창 Vulkan 픽셀 영수증.
# 실제 stage1 드로어 -> ScoreboardRenderer(리테인드 호스트) -> 미니 렌더러 경로로 그린다.
# 배경/패들은 QA 기준물이며 전투 시뮬레이션은 돌리지 않는다.
#   ember_boss_last   불씨 7:1  -> 불타는 판 + "결정전!" (한쪽만 마지막 불씨)
#   ember_player_last 불씨 1:5  -> 불타는 판 + "결정전!" (한쪽만 마지막 불씨)
#   ember_both_last   불씨 1:1  -> 불타는 판 + "결정전!" (양쪽 마지막 불씨)
#   ember_calm        불씨 7:3  -> 표지 없음(대조군)
#   legacy_deuce      7점제 6:6 -> 듀스 렌더러 + "연장전!"(종전 유지 대조군)
# 표지 판정 = 표지 앵커 주변 창의 밝은 미색 픽셀 수(대조군 소음 바닥, 표지 케이스는 그 10배 이상).
# 불꽃 판정 = 같은 케이스를 t 를 바꿔 두 번 찍어 숫자 칸 안쪽 픽셀 차이를 센다. 사용자 지적이
# "문구만 바뀌고 애니메이션이 재생되지 않는다" 였으므로 정지 캡처 한 장으로는 증명되지 않는다.
const Fixture := preload("res://tests/support/ember_scoreboard_currency_fixture.gd")
const Board := preload("res://scripts/hud/scoreboard_renderer.gd")
const Mini := preload("res://scripts/stages/stage1/stage1_top_mini_scoreboard_scene_drawer.gd")
const Host := preload("res://scripts/hud/scoreboard_top_mini_retained_host.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
const Cache := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Presentation := preload("res://scripts/hud/ember_round_presentation.gd")
const MapHint := preload("res://scripts/hud/ember_top_bar_map_hint.gd")
const InfoHint := preload("res://scripts/hud/ember_top_bar_info_hint.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const Chrome := preload("res://scripts/hud/ember_top_bar_chrome.gd")
const StakesLabel := preload("res://scripts/hud/scoreboard_top_mini_stakes_label.gd")
const Normal := preload("res://scripts/hud/scoreboard_top_mini_normal_renderer.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const CASES := ["ember_boss_last", "ember_player_last", "ember_both_last", "ember_calm", "legacy_deuce"]
const CONTROL_MAX_LIT := 8
const LABEL_MIN_LIT := CONTROL_MAX_LIT * 10
# 여유 상태 판은 리테인드 재사용으로 픽셀이 완전히 고정된다(차이 0). 불타는 판은 두 프레임이 달라야 한다.
const FLAME_MIN_ANIMATED_PIXELS := 200
const CALM_MAX_ANIMATED_PIXELS := 0
const FLAME_SAMPLE_SECONDS := 0.37
# 제출 비용은 콜드 프레임(첫 커맨드 구축·텍스처 업로드)을 버리고 워엄 구간만 평균낸다(GRT-042).
const WARMUP_FRAMES := 8
const MEASURED_FRAMES := 24


class RoundStub:
	extends RefCounted
	func is_waiting_for_serve() -> bool:
		return false


class QaCanvas:
	extends Node2D
	var fixture: Object
	var board := Board.new()
	var mini := Mini.new()
	var layout: Dictionary
	var view_size: Vector2
	var gameplay_width := 760.0
	var time_seconds := 0.0
	var submit_usec_total := 0
	var submit_samples := 0

	func _draw() -> void:
		var offset: Vector2 = layout.game_offset
		var size: Vector2 = layout.game_size
		var sf: float = layout.render_scale
		draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.07, 0.075, 0.085))
		draw_rect(Rect2(offset, size), Color(0.045, 0.055, 0.067))
		draw_rect(Rect2(offset + Vector2(size.x * 0.5 - 60 * sf, 32 * sf), Vector2(120, 18) * sf), Color(0.62, 0.22, 0.19))
		draw_rect(Rect2(offset + Vector2(size.x * 0.5 - 60 * sf, size.y - 48 * sf), Vector2(120, 18) * sf), Color(0.21, 0.49, 0.67))
		# 상단 미니 제출 CPU 시간(리테인드 키 계산 + 필요 시 커맨드 재구축). 불타는 판은 매 프레임 재구축한다.
		var started := Time.get_ticks_usec()
		mini.draw(self, {"width": gameplay_width, "height": 750.0}, fixture.registry,
			{"scoreboard_state": fixture.board}, offset, size, time_seconds)
		submit_usec_total += Time.get_ticks_usec() - started
		submit_samples += 1


func _init() -> void:
	Engine.max_fps = 90
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_driver_name() != "vulkan":
		push_error("Windowed Vulkan is required")
		quit(1)
		return
	var gameplay_width := 760.0
	var configured_width := OS.get_environment("EMBER_HUD_QA_FIELD_WIDTH")
	if configured_width in ["760", "1334"]:
		gameplay_width = float(configured_width)
	var size := Vector2(root.size)
	root.content_scale_size = Vector2i(size)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	Cache.prewarm()
	MapHint.prewarm()
	InfoHint.prewarm()
	Presentation.prewarm_banner_chrome()
	for path: String in [Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_FRAME_TEXTURE_PATH,
		Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_GLOW_TEXTURE_PATH,
		Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_DIGITS_TEXTURE_PATH,
		Paths.TOP_BAR_CHROME_TEXTURE_PATH]:
		if Loader.load_imported_texture(path) == null:
			push_error("Required mini-board texture missing: " + path)
			quit(1)
			return
	var output: String = OS.get_environment("EMBER_HUD_QA_OUTPUT")
	if output.is_empty():
		output = ProjectSettings.globalize_path("res://.godot/last_ember_label_qa")
	DirAccess.make_dir_recursive_absolute(output)
	var failures: Array[String] = []
	var counts: Dictionary = {}
	for case_name: String in CASES:
		var fixture: Object = _build_fixture(case_name)
		var canvas := QaCanvas.new()
		canvas.fixture = fixture
		canvas.gameplay_width = gameplay_width
		canvas.layout = Layout.new().build_game_layout(size, gameplay_width, 750.0)
		canvas.view_size = size
		fixture.registry.entries.scoreboard_renderer = canvas.board
		fixture.registry.entries.round_flow_state = RoundStub.new()
		Presentation.clear(0)
		root.add_child(canvas)
		var host := Host.new()
		canvas.add_child(host)
		for frame in range(WARMUP_FRAMES):
			canvas.time_seconds = 0.05 * float(frame)
			canvas.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
		canvas.submit_usec_total = 0
		canvas.submit_samples = 0
		for frame in range(MEASURED_FRAMES):
			canvas.time_seconds = 0.05 * float(frame)
			canvas.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
		var submit_usec: float = float(canvas.submit_usec_total) / float(maxi(1, canvas.submit_samples))
		canvas.time_seconds = 0.0
		canvas.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		# 같은 판을 시계만 돌려 한 번 더: 불타는 판이면 칸 안쪽 픽셀이 바뀐다.
		canvas.time_seconds = FLAME_SAMPLE_SECONDS
		canvas.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var moved: Image = root.get_texture().get_image()
		var path: String = output.path_join("%s_%dx%d.png" % [case_name, int(size.x), int(size.y)])
		if img.get_size() != Vector2i(size) or img.save_png(path) != OK:
			push_error("Capture size/save failed for " + case_name)
			quit(1)
			return
		# 표지 창: 실제 그린 판(board_rect)의 표지 앵커 주변. 판 위치는 미니 렌더러와 같은 정본에서 계산한다.
		var board_rect: Rect2 = _resolve_board_rect(canvas.layout, gameplay_width, fixture)
		var anchor: Vector2 = StakesLabel.label_center(board_rect, canvas.layout.render_scale)
		var font_size: float = float(StakesLabel.label_font_size(canvas.layout.render_scale))
		var window := Rect2(anchor - Vector2(font_size * 2.6, font_size * 0.9), Vector2(font_size * 5.2, font_size * 1.8))
		var lit: int = _count_label_pixels(img, window)
		var animated: int = 0
		for bay: Rect2 in _resolve_score_bays(board_rect, canvas.layout, gameplay_width, fixture):
			animated += _count_changed_pixels(img, moved, bay)
		counts[case_name] = {"label": lit, "animated": animated, "submit_usec": snappedf(submit_usec, 0.1)}
		var crop_rect := Rect2i(Vector2i(int(board_rect.position.x) - 40, int(maxf(0.0, board_rect.position.y - 40.0))),
			Vector2i(int(board_rect.size.x) + 80, int(board_rect.size.y) + 80))
		crop_rect = crop_rect.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		var crop: Image = img.get_region(crop_rect)
		crop.resize(crop.get_width() * 3, crop.get_height() * 3, Image.INTERPOLATE_NEAREST)
		crop.save_png(output.path_join("%s_%dx%d_crop3x.png" % [case_name, int(size.x), int(size.y)]))
		# 대조군은 크롬 하이라이트 소음 바닥(실측 1920x1080: 2px)만 허용하고, 표지 케이스는 그 10배 이상이어야 한다.
		var expected_label: bool = case_name != "ember_calm"
		if expected_label and lit < LABEL_MIN_LIT:
			failures.append("%s: label window has only %d lit pixels (window=%s)" % [case_name, lit, window])
		if not expected_label and lit > CONTROL_MAX_LIT:
			failures.append("%s: control drew %d label pixels (max %d)" % [case_name, lit, CONTROL_MAX_LIT])
		if expected_label and animated < FLAME_MIN_ANIMATED_PIXELS:
			failures.append("%s: score bays only changed %d px between clocks (the board is not burning)" % [case_name, animated])
		if not expected_label and animated > CALM_MAX_ANIMATED_PIXELS:
			failures.append("%s: comfortable board animated %d px (retained reuse broken)" % [case_name, animated])
		print("LAST_EMBER_LABEL_QA case=%s size=%dx%d board=%s anchor=%s lit=%d animated=%d submit_usec=%.1f text=%s" % [
			case_name, int(size.x), int(size.y), board_rect, anchor, lit, animated, submit_usec, _expected_text(case_name)])
		root.remove_child(canvas)
		canvas.free()
	if not failures.is_empty():
		for failure: String in failures:
			push_error(failure)
		quit(1)
		return
	print("scoreboard_top_mini_last_ember_label_visual_qa: ok cases=%d counts=%s output=%s" % [CASES.size(), counts, output])
	quit(0)


func _build_fixture(case_name: String) -> Object:
	var fixture: Object
	match case_name:
		"ember_boss_last":
			fixture = Fixture.new(7, 3, 9)
			fixture.score_for("player")
			fixture.score_for("player")
		"ember_player_last":
			fixture = Fixture.new(3, 5, 9)
			fixture.score_for("boss")
			fixture.score_for("boss")
		"ember_both_last":
			fixture = Fixture.new(3, 2, 9)
			fixture.score_for("player")
			fixture.score_for("boss")
			fixture.score_for("boss")
		"legacy_deuce":
			fixture = Fixture.new(7, 3, 9, false)
			fixture.score.force_score(6, 6)
			fixture.board.start(6, 6, false, "", 7, true, fixture.score.deuce_goal)
		_:
			fixture = Fixture.new(7, 3, 9)
	if fixture.score.is_ember_mode():
		fixture.ember.sync()
	fixture.ember.battle_started_msec = 0
	fixture.ember.last_event = {}
	fixture.board.timer = 0.0
	return fixture


# 숫자 칸 두 개 = 불꽃이 그려지는 자리. 미니 렌더러와 같은 정본(띠 크롬 windows)에서 읽는다.
func _resolve_score_bays(board_rect: Rect2, layout: Dictionary, gameplay_width: float, fixture: Object) -> Array[Rect2]:
	var windows: Array = []
	if fixture.score.is_ember_mode() and Chrome.texture() != null:
		var chrome: Dictionary = Chrome.build_layout(layout.game_offset, layout.game_size, gameplay_width, {})
		windows = chrome.get("windows", [])
	var bays: Array[Rect2] = []
	var resolved: Dictionary = Normal.new()._get_score_layout(board_rect, layout.render_scale, windows)
	for key: String in ["player_rect", "boss_rect"]:
		bays.append(resolved.get(key, Rect2()))
	return bays


func _count_changed_pixels(first: Image, second: Image, region: Rect2) -> int:
	var changed := 0
	var x0: int = maxi(0, int(region.position.x))
	var y0: int = maxi(0, int(region.position.y))
	var x1: int = mini(first.get_width(), int(region.end.x))
	var y1: int = mini(first.get_height(), int(region.end.y))
	for y in range(y0, y1):
		for x in range(x0, x1):
			if first.get_pixel(x, y) != second.get_pixel(x, y):
				changed += 1
	return changed


func _expected_text(case_name: String) -> String:
	return "연장전!" if case_name == "legacy_deuce" else ("(none)" if case_name == "ember_calm" else "결정전!")


func _resolve_board_rect(layout: Dictionary, gameplay_width: float, fixture: Object) -> Rect2:
	var offset: Vector2 = layout.game_offset
	var size: Vector2 = layout.game_size
	if fixture.score.is_ember_mode() and Chrome.texture() != null:
		var chrome: Dictionary = Chrome.build_layout(offset, size, gameplay_width, {})
		if not chrome.is_empty():
			return chrome.board_rect
	var scale_factor: float = size.x / gameplay_width
	var box_height: float = maxf(30.0, floorf(41.0 * scale_factor))
	box_height = minf(box_height, offset.y * 0.86)
	var box_width: float = box_height * 3.585
	return Rect2(offset.x + (size.x - box_width) * 0.5, maxf(2.0, (offset.y - box_height) * 0.5), box_width, box_height)


# 표지 본체색(1.0, 1.0, 0.90) 근방의 밝은 미색 픽셀만 센다. 금색 발광/숫자(채도 높음)는 제외된다.
func _count_label_pixels(img: Image, window: Rect2) -> int:
	var lit := 0
	var x0: int = maxi(0, int(window.position.x))
	var y0: int = maxi(0, int(window.position.y))
	var x1: int = mini(img.get_width(), int(window.end.x))
	var y1: int = mini(img.get_height(), int(window.end.y))
	for y in range(y0, y1):
		for x in range(x0, x1):
			var c: Color = img.get_pixel(x, y)
			if c.r >= 0.9 and c.g >= 0.9 and c.b >= 0.72:
				lit += 1
	return lit

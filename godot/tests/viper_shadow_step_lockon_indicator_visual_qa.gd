extends SceneTree

# 세린 선풍각 락온 표식 비헤드리스 픽셀 QA. 실창 Vulkan 에서 실제 드로어를
# 실제 조각·실제 색으로 돌려 네 장을 찍고 픽셀로 판정한다:
#   - 활주 중(범위 밖): 자주 원환 + 글로우가 배경 위로 읽힌다(파랑 > 초록)
#   - 락온 순간(범위 안): 원환이 금박으로 밝아지고(초록 > 파랑) 공 위에 옥빛 인장
#   - 유도 예고: 목적지 x 레인에 실루엣이 선다(플레이어 자리와 다른 곳)
#   - 축소 LOD: 글로우 띠가 사라지고 원환 본체는 남는다(UI-004)
#   - 역방향: 조각 캐시를 비우면 원환 델타가 무너진다(측정이 배경이 아니라 표식이다)
# 실행: tools/run_serin_whirlwind_lockon_indicator_visual_qa.ps1

const LockonTextureCache := preload("res://scripts/characters/viper_shadow_step_lockon_texture_cache.gd")
const LockonIndicatorRenderer := preload("res://scripts/characters/viper_shadow_step_lockon_indicator_renderer.gd")
const ViperSkillRuntime := preload("res://scripts/characters/viper_skill_runtime.gd")

const GAME_SIZE := Vector2(760.0, 750.0)
const PLAYER_CENTER := Vector2(300.0, 690.0)
const PADDLE_SIZE := Vector2(155.0, 50.0)
const BALL_POS := Vector2(452.0, 548.0)
# 계약: 목적지 x 는 클램프된 패들 좌상단이다(실루엣 중심 = +폭/2).
const TARGET_LEFT_X := 374.0
const TARGET_CENTER_X := TARGET_LEFT_X + PADDLE_SIZE.x * 0.5
const DASH_RADIUS := 205.0

const CAPTURE_DIR := "res://.tmp/"
const CAPTURE_PREFIX := CAPTURE_DIR + "viper_shadow_step_lockon_indicator_visual_qa_"
const SILHOUETTE_CONSTANTS := {
	"base_visual_size": Vector2(160.0, 160.0),
	"base_paddle_width": 155.0,
	"feet_offset": 12.0,
}

const RING_BAND_TOLERANCE := 14.0
const DELTA_THRESHOLD := 0.045
const RING_MIN_PIXELS := 260
const GLOW_MIN_PIXELS := 220
const MARK_MIN_PIXELS := 90
const SILHOUETTE_MIN_PIXELS := 200


class LockonRuntime:
	extends ViperSkillRuntime

	# shadow_lockon_* 5필드는 Codex 착지 cfb414819 이후 부모 viper_skill_runtime 이 소유한다.
	# 여기서 다시 선언하면 "member already exists in parent class" 파싱 오류(착지 시 관제탑 개정).
	pass


class Backdrop:
	extends Node2D

	var view_size := Vector2i(760, 750)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(view_size)), Color(0.014, 0.020, 0.040), true)
		for x in range(0, view_size.x + 1, 40):
			draw_rect(Rect2(Vector2(float(x), 0.0), Vector2(1.0, float(view_size.y))), Color(0.16, 0.26, 0.40, 0.10), true)
		for y in range(30, view_size.y, 40):
			draw_rect(Rect2(Vector2(0.0, float(y)), Vector2(float(view_size.x), 1.0)), Color(0.16, 0.26, 0.40, 0.08), true)
		# 패들과 공(표식이 무엇에 붙는지 눈으로 읽히게).
		draw_rect(Rect2(PLAYER_CENTER - PADDLE_SIZE * 0.5, PADDLE_SIZE), Color(0.16, 0.22, 0.36, 1.0), true)
		draw_rect(Rect2(BALL_POS - Vector2(11.0, 11.0), Vector2(22.0, 22.0)), Color(0.82, 0.86, 0.94, 1.0), true)


class IndicatorProbe:
	extends Node2D

	var runtime: Object = null
	var layout: Dictionary = {}
	var lod_scale := 1.0
	var now_msec := 0
	var last_draw_count := 0

	func _draw() -> void:
		last_draw_count = LockonIndicatorRenderer.draw(
			runtime,
			self,
			Vector2.ZERO,
			layout,
			SILHOUETTE_CONSTANTS,
			lod_scale,
			now_msec
		)


var _view_size := Vector2i(760, 750)
var _viewport: SubViewport = null
var _backdrop: Backdrop = null
var _probe: IndicatorProbe = null
var _runtime: LockonRuntime = null
var _failures: Array[String] = []
var _captures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CAPTURE_DIR))
	if DisplayServer.get_name().to_lower().contains("headless"):
		print("viper_shadow_step_lockon_indicator_visual_qa: capture skipped under headless display server")
		print("viper_shadow_step_lockon_indicator_visual_qa: ok")
		quit(0)
		return
	var window_size: Vector2i = DisplayServer.window_get_size()
	if window_size.x >= 760 and window_size.y >= 750:
		_view_size = window_size
	Engine.max_fps = 90

	LockonTextureCache.reset_cache_for_test()
	LockonTextureCache.prewarm()
	LockonIndicatorRenderer.clear()

	_runtime = LockonRuntime.new()
	_seed_hologram_sheet(_runtime)
	_runtime.shadow_lockon_active = true
	_runtime.shadow_lockon_radius = DASH_RADIUS
	_runtime.shadow_lockon_ball_pos = BALL_POS
	_runtime.shadow_lockon_target_x = TARGET_LEFT_X

	_viewport = SubViewport.new()
	_viewport.size = _view_size
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.transparent_bg = false
	get_root().add_child(_viewport)
	_backdrop = Backdrop.new()
	_backdrop.view_size = _view_size
	_viewport.add_child(_backdrop)
	_probe = IndicatorProbe.new()
	_probe.runtime = _runtime
	_probe.layout = {
		"game_offset": Vector2.ZERO,
		"render_scale": 1.0,
		"player_center": PLAYER_CENTER,
		"player_paddle_size": PADDLE_SIZE,
	}
	_viewport.add_child(_probe)

	# 기준선: 표식만 숨긴 같은 프레임.
	_probe.visible = false
	var baseline := await _capture()
	_probe.visible = true
	if baseline.get_width() != _view_size.x:
		_fail("the QA viewport should render at the requested resolution")
		_finish()
		return

	# 1) 활주 중, 범위 밖 — 자주 원환 + 글로우.
	# 첫 프레임은 0.08초 등장 스케일 인의 시작점이라 비어 있다. 먼저 포락을 연다.
	_runtime.shadow_lockon_in_range = false
	await _draw_step(1000, 1.0)
	var dash := await _draw_step(1100, 1.0)
	_save(dash, "dash_ring")
	var dash_ring_pixels: int = _count_ring_delta(baseline, dash)
	_expect(
		dash_ring_pixels >= RING_MIN_PIXELS,
		"the dash-radius ring should read over the playfield (%d px)" % dash_ring_pixels
	)
	var dash_hue: Color = _mean_ring_color(baseline, dash)
	_expect(dash_hue.b > dash_hue.g, "the idle ring should read violet (b %.3f vs g %.3f)" % [dash_hue.b, dash_hue.g])
	var dash_glow_pixels: int = _count_band_delta(baseline, dash, DASH_RADIUS * 1.10, DASH_RADIUS * 1.28)
	_expect(
		dash_glow_pixels >= GLOW_MIN_PIXELS,
		"the outer glow should spill past the brush ring (%d px)" % dash_glow_pixels
	)

	# 2) 락온 — 금박 원환 + 공 위 옥빛 인장 + 유도 예고 실루엣.
	_runtime.shadow_lockon_in_range = true
	var lock := await _draw_step(1180, 1.0)
	_save(lock, "lock_gold_mark")
	_expect(_probe.last_draw_count == 4, "the locked frame should submit all four layers (got %d)" % _probe.last_draw_count)
	var lock_hue: Color = _mean_ring_color(baseline, lock)
	_expect(
		lock_hue.g > lock_hue.b,
		"the locked ring should brighten toward gold (g %.3f vs b %.3f)" % [lock_hue.g, lock_hue.b]
	)
	_expect(
		lock_hue.g > dash_hue.g,
		"lock-on should raise the ring luminance (g %.3f -> %.3f)" % [dash_hue.g, lock_hue.g]
	)
	var mark_pixels: int = _count_rect_delta(baseline, lock, Rect2(BALL_POS - Vector2(30.0, 30.0), Vector2(60.0, 60.0)))
	_expect(mark_pixels >= MARK_MIN_PIXELS, "the jade ball mark should paint over the ball (%d px)" % mark_pixels)

	# 3) 유도 예고 실루엣 — 목적지 x 레인에 선다.
	var silhouette_rect := Rect2(
		Vector2(TARGET_CENTER_X - 80.0, PLAYER_CENTER.y + PADDLE_SIZE.y * 0.5 + 12.0 - 160.0),
		Vector2(160.0, 160.0)
	)
	var silhouette_pixels: int = _count_rect_delta(baseline, lock, silhouette_rect)
	_expect(
		silhouette_pixels >= SILHOUETTE_MIN_PIXELS,
		"the homing prediction silhouette should stand on the target lane (%d px)" % silhouette_pixels
	)
	_save(lock, "predict_silhouette")

	# 4) 축소 LOD — 글로우 띠가 사라지고 원환 본체는 남는다.
	LockonIndicatorRenderer.clear()
	await _draw_step(2000, 0.48)
	var lod := await _draw_step(2200, 0.48)
	_save(lod, "reduced_lod")
	_expect(_probe.last_draw_count == 3, "reduced LOD should drop one layer (got %d)" % _probe.last_draw_count)
	var lod_ring_pixels: int = _count_ring_delta(baseline, lod)
	var lod_glow_pixels: int = _count_band_delta(baseline, lod, DASH_RADIUS * 1.10, DASH_RADIUS * 1.28)
	_expect(lod_ring_pixels >= RING_MIN_PIXELS, "reduced LOD must keep the ring body (%d px)" % lod_ring_pixels)
	_expect(
		lod_glow_pixels * 3 < dash_glow_pixels,
		"reduced LOD must drop the outer glow band (%d px vs %d px)" % [lod_glow_pixels, dash_glow_pixels]
	)

	# 역방향: 조각 캐시를 비우면 원환이 무너진다 — 델타가 배경이 아니라 표식이었음을 증명한다.
	LockonTextureCache.reset_cache_for_test()
	LockonIndicatorRenderer.clear()
	await _draw_step(3000, 1.0)
	var hollow := await _draw_step(3200, 1.0)
	var hollow_ring_pixels: int = _count_ring_delta(baseline, hollow)
	_expect(
		hollow_ring_pixels * 8 < dash_ring_pixels,
		"reverse leg: with no baked pieces the ring must collapse (%d px vs %d px)" % [
			hollow_ring_pixels,
			dash_ring_pixels,
		]
	)
	LockonTextureCache.prewarm()
	_finish()


func _finish() -> void:
	if _probe != null:
		_probe.queue_free()
	if _backdrop != null:
		_backdrop.queue_free()
	if _viewport != null:
		_viewport.queue_free()
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("viper_shadow_step_lockon_indicator_visual_qa: %dx%d" % [_view_size.x, _view_size.y])
	for path: String in _captures:
		print(ProjectSettings.globalize_path(path))
	print("viper_shadow_step_lockon_indicator_visual_qa: ok")
	quit(0)


func _draw_step(now_msec: int, lod_scale: float) -> Image:
	_probe.now_msec = now_msec
	_probe.lod_scale = lod_scale
	_probe.queue_redraw()
	return await _capture()


func _capture() -> Image:
	_backdrop.queue_redraw()
	for _frame in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = _viewport.get_texture().get_image()
	if image == null or image.is_empty():
		_fail("the lockon visual QA should render a non-empty image")
		return Image.create(1, 1, false, Image.FORMAT_RGBA8)
	return image


func _save(image: Image, suffix: String) -> void:
	var path: String = "%s%s_%dx%d.png" % [CAPTURE_PREFIX, suffix, _view_size.x, _view_size.y]
	if image.save_png(path) != OK:
		_fail("failed to save capture %s" % path)
		return
	_captures.append(path)


# 원환 획이 앉는 띠(반지름 ± 여유)에서만 배경 대비 변화를 센다.
func _count_ring_delta(baseline: Image, frame: Image) -> int:
	return _count_band_delta(
		baseline,
		frame,
		DASH_RADIUS - RING_BAND_TOLERANCE,
		DASH_RADIUS + RING_BAND_TOLERANCE
	)


func _count_band_delta(baseline: Image, frame: Image, inner: float, outer: float) -> int:
	var changed := 0
	var min_x: int = maxi(0, int(PLAYER_CENTER.x - outer))
	var max_x: int = mini(frame.get_width() - 1, int(PLAYER_CENTER.x + outer))
	var min_y: int = maxi(0, int(PLAYER_CENTER.y - outer))
	var max_y: int = mini(frame.get_height() - 1, int(PLAYER_CENTER.y + outer))
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var distance: float = Vector2(float(x), float(y)).distance_to(PLAYER_CENTER)
			if distance < inner or distance > outer:
				continue
			if _delta(baseline, frame, x, y) > DELTA_THRESHOLD:
				changed += 1
	return changed


func _count_rect_delta(baseline: Image, frame: Image, rect: Rect2) -> int:
	var changed := 0
	var min_x: int = maxi(0, int(rect.position.x))
	var max_x: int = mini(frame.get_width() - 1, int(rect.end.x))
	var min_y: int = maxi(0, int(rect.position.y))
	var max_y: int = mini(frame.get_height() - 1, int(rect.end.y))
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			if _delta(baseline, frame, x, y) > DELTA_THRESHOLD:
				changed += 1
	return changed


# 원환 띠에서 "표식이 실제로 바꾼" 픽셀들만의 평균 색. 배경/공/그리드가 섞이면
# 자주-금박 전이 판정이 통째로 오염된다.
func _mean_ring_color(baseline: Image, frame: Image) -> Color:
	var total := Color(0.0, 0.0, 0.0, 0.0)
	var samples := 0
	var inner: float = DASH_RADIUS - RING_BAND_TOLERANCE
	var outer: float = DASH_RADIUS + RING_BAND_TOLERANCE
	var min_x: int = maxi(0, int(PLAYER_CENTER.x - outer))
	var max_x: int = mini(frame.get_width() - 1, int(PLAYER_CENTER.x + outer))
	var min_y: int = maxi(0, int(PLAYER_CENTER.y - outer))
	var max_y: int = mini(frame.get_height() - 1, int(PLAYER_CENTER.y + outer))
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var distance: float = Vector2(float(x), float(y)).distance_to(PLAYER_CENTER)
			if distance < inner or distance > outer:
				continue
			if _delta(baseline, frame, x, y) <= DELTA_THRESHOLD:
				continue
			total += frame.get_pixel(x, y)
			samples += 1
	if samples == 0:
		return Color(0.0, 0.0, 0.0, 0.0)
	return Color(total.r / float(samples), total.g / float(samples), total.b / float(samples), 1.0)


func _delta(baseline: Image, frame: Image, x: int, y: int) -> float:
	var a: Color = baseline.get_pixel(x, y)
	var b: Color = frame.get_pixel(x, y)
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)


func _seed_hologram_sheet(runtime: Object) -> void:
	if runtime._get_viper_hologram_attack_sheet(1) != null:
		return
	var image: Image = Image.create(640, 320, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.72, 0.86, 1.0, 1.0))
	runtime.viper_hologram_attack_right_sheet = ImageTexture.create_from_image(image)
	runtime.viper_hologram_attack_left_sheet = runtime.viper_hologram_attack_right_sheet


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _fail(message: String) -> void:
	_failures.append(message)

extends SceneTree

# 세린 선풍각 각도 발차기 비헤드리스 픽셀 QA. 실창 Vulkan 에서 생산 드로어를
# 실제 시트로 돌려 다섯 장을 찍고 픽셀로 판정한다:
#   - 공이 우상단 / 바로 위 / 좌하단: 발차기가 그 방향으로 기운다
#   - 범위 밖(비유도 수평): 개정 전과 같은 축 정렬 발차기
#   - 활주 프레임: 락온 표식이 사라져 배경과 픽셀이 완전히 같다
# 실행: tools/run_serin_whirlwind_angled_kick_visual_qa.ps1
#
# 캡처는 정확히 760x750 SubViewport 로 뜬다. 창 크기에 맞추면 논리 해상도 ×
# content_scale 축소로 before/after 가 같아지는 공허 GREEN 이 난다.

const ViperSkillRuntime := preload("res://scripts/characters/viper_skill_runtime.gd")

const VIEW_SIZE := Vector2i(760, 750)
const PLAYER_CENTER := Vector2(380.0, 690.0)
const PADDLE_SIZE := Vector2(155.0, 50.0)
const GHOST_T := 0.35

const CAPTURE_DIR := "res://.tmp/"
const CAPTURE_PREFIX := CAPTURE_DIR + "viper_shadow_step_angled_kick_visual_qa_"

const DRAW_CONSTANTS := {
	"hologram_frames": 30.0,
	"base_visual_size": Vector2(160.0, 160.0),
	"base_paddle_width": 155.0,
	"feet_offset": 12.0,
	"starburst_frames": 5,
}

# 배경과 다르다고 볼 채널 델타.
const DELTA_THRESHOLD := 0.045
# 발차기가 실제로 칠해졌다고 볼 최소 픽셀.
const MIN_PAINTED := 1200
# 방향이 바뀌었다고 볼 최소 무게중심 이동(px).
const MIN_CENTROID_SHIFT := 30.0


# 각도 필드는 SW-A 가 viper_skill_runtime 에 올린 생산 필드를 그대로 쓴다.
# 재선언하면 "member already exists in parent class" 로 파싱이 깨진다.
class AngledRuntime:
	extends ViperSkillRuntime

	pass


class Backdrop:
	extends Node2D

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.014, 0.020, 0.040), true)
		for x in range(0, VIEW_SIZE.x + 1, 40):
			draw_rect(Rect2(Vector2(float(x), 0.0), Vector2(1.0, float(VIEW_SIZE.y))), Color(0.16, 0.26, 0.40, 0.10), true)
		for y in range(30, VIEW_SIZE.y, 40):
			draw_rect(Rect2(Vector2(0.0, float(y)), Vector2(float(VIEW_SIZE.x), 1.0)), Color(0.16, 0.26, 0.40, 0.08), true)
		draw_rect(Rect2(PLAYER_CENTER - PADDLE_SIZE * 0.5, PADDLE_SIZE), Color(0.16, 0.22, 0.36, 1.0), true)


class KickProbe:
	extends Node2D

	var runtime: Object = null
	var draw_count := 0

	func _draw() -> void:
		if runtime == null:
			return
		runtime.shadow_effect_renderer.draw_shadow_step_hologram(self, Vector2.ZERO, runtime, DRAW_CONSTANTS)
		draw_count = int(runtime.shadow_effect_renderer.last_hologram_draw_count)


var _viewport: SubViewport = null
var _backdrop: Backdrop = null
var _probe: KickProbe = null
var _runtime: AngledRuntime = null
var _failures: Array[String] = []
var _captures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CAPTURE_DIR))
	if DisplayServer.get_name().to_lower().contains("headless"):
		print("viper_shadow_step_angled_kick_visual_qa: capture skipped under headless display server")
		print("viper_shadow_step_angled_kick_visual_qa: ok")
		quit(0)
		return
	Engine.max_fps = 90

	_runtime = AngledRuntime.new()
	_seed_hologram_sheet(_runtime)
	_runtime.shadow_paddle_size = PADDLE_SIZE
	_runtime.shadow_hologram_target = PLAYER_CENTER
	_runtime.shadow_hologram_frames = ViperSkillRuntime.SHADOW_STEP_HOLOGRAM_FRAMES * GHOST_T

	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.transparent_bg = false
	get_root().add_child(_viewport)
	_backdrop = Backdrop.new()
	_viewport.add_child(_backdrop)
	_probe = KickProbe.new()
	_probe.runtime = _runtime
	_viewport.add_child(_probe)

	# 기준선: 발차기를 끈 같은 프레임.
	_runtime.shadow_hologram_active = false
	var baseline: Image = await _capture()
	if baseline.get_width() != VIEW_SIZE.x or baseline.get_height() != VIEW_SIZE.y:
		_fail("the QA viewport must render at exactly 760x750 (got %dx%d)" % [baseline.get_width(), baseline.get_height()])
		_finish()
		return
	_save(baseline, "00_baseline")

	# 5) 활주 프레임 — 표식이 제거되어 배경과 픽셀이 완전히 같다.
	_runtime.shadow_lockon_active = true
	_runtime.shadow_lockon_radius = 205.0
	_runtime.shadow_lockon_in_range = true
	_runtime.shadow_lockon_ball_pos = Vector2(470.0, 560.0)
	_runtime.shadow_lockon_target_x = 430.0
	var dash: Image = await _capture()
	_save(dash, "05_dash_no_marker")
	var dash_painted: int = _count_delta(baseline, dash)
	_expect(
		dash_painted == 0,
		"a dash frame must be pixel-identical to the backdrop now the lockon ring is gone (%d px differ)" % dash_painted
	)
	_runtime.shadow_lockon_active = false

	# 4) 범위 밖 = 비유도 수평. 개정 전과 같은 축 정렬 발차기.
	_runtime.shadow_hologram_active = true
	_runtime.shadow_hologram_kick_dir = 1
	_runtime.shadow_kick_angle = 0.0
	var axis: Image = await _capture()
	_save(axis, "04_axis_horizontal_no_homing")
	var axis_painted: int = _count_delta(baseline, axis)
	_expect(axis_painted >= MIN_PAINTED, "the non-homing kick should paint the sprite (%d px)" % axis_painted)
	var axis_c: Vector2 = _centroid(baseline, axis)
	_expect(_probe.draw_count == 9, "the non-homing frame should submit 9 quads (got %d)" % _probe.draw_count)

	# 1) 공이 우상단 -> -45도.
	_runtime.shadow_kick_angle = -PI * 0.25
	var upright: Image = await _capture()
	_save(upright, "01_ball_upper_right")
	var upright_c: Vector2 = _centroid(baseline, upright)
	_expect(
		_count_delta(baseline, upright) >= MIN_PAINTED,
		"the upper-right kick should paint the sprite"
	)
	_expect(
		upright_c.y < axis_c.y - MIN_CENTROID_SHIFT,
		"an upper-right kick must lean the body upward (centroid y %.1f -> %.1f)" % [axis_c.y, upright_c.y]
	)
	# 가로 성분은 아래 좌하단 캡처와 함께 판정한다. 중심 회전이라 축 정렬 대비
	# 잉크 무게중심의 x 이동은 0 에 가깝다(실측 -1.1px) — 그것을 오른쪽 쏠림의
	# 근거로 삼으면 거짓 단언이 된다.

	# 2) 공이 바로 위 -> -90도.
	_runtime.shadow_kick_angle = -PI * 0.5
	var up: Image = await _capture()
	_save(up, "02_ball_straight_up")
	var up_c: Vector2 = _centroid(baseline, up)
	_expect(_count_delta(baseline, up) >= MIN_PAINTED, "the straight-up kick should paint the sprite")
	_expect(
		up_c.y < upright_c.y,
		"a straight-up kick must lean higher than the upper-right one (%.1f vs %.1f)" % [up_c.y, upright_c.y]
	)
	_expect(
		absf(up_c.x - axis_c.x) < absf(upright_c.x - axis_c.x) + 40.0,
		"a straight-up kick must not drift sideways more than the diagonal one"
	)
	# 세로로 선 몸: 칠해진 영역이 가로보다 세로로 길다.
	var up_box: Rect2i = _delta_bounds(baseline, up)
	var axis_box: Rect2i = _delta_bounds(baseline, axis)
	_expect(
		float(up_box.size.y) / maxf(1.0, float(up_box.size.x))
			> float(axis_box.size.y) / maxf(1.0, float(axis_box.size.x)),
		"a straight-up kick must be taller than wide relative to the axis-aligned pose (%dx%d vs %dx%d)"
			% [up_box.size.x, up_box.size.y, axis_box.size.x, axis_box.size.y]
	)

	# 3) 공이 좌하단 -> +135도(화면 y 는 아래가 양수).
	_runtime.shadow_hologram_kick_dir = -1
	_runtime.shadow_kick_angle = PI * 0.75
	var downleft: Image = await _capture()
	_save(downleft, "03_ball_lower_left")
	var downleft_c: Vector2 = _centroid(baseline, downleft)
	_expect(_count_delta(baseline, downleft) >= MIN_PAINTED, "the lower-left kick should paint the sprite")
	_expect(
		downleft_c.x < axis_c.x - MIN_CENTROID_SHIFT,
		"a lower-left kick must lean left (centroid x %.1f -> %.1f)" % [axis_c.x, downleft_c.x]
	)
	_expect(
		downleft_c.y > up_c.y,
		"a lower-left kick must sit lower than a straight-up one (%.1f vs %.1f)" % [downleft_c.y, up_c.y]
	)
	# 세 방향이 서로 구분되는가 — 가로는 우상단 vs 좌하단으로 판정한다.
	_expect(
		upright_c.x > downleft_c.x + MIN_CENTROID_SHIFT,
		"an upper-right kick must lean right of a lower-left one (%.1f vs %.1f)" % [upright_c.x, downleft_c.x]
	)
	_expect(
		up_c.y < axis_c.y - MIN_CENTROID_SHIFT and downleft_c.y > up_c.y,
		"the three homing directions must be mutually distinguishable by centroid"
	)

	# 역방향: 각도를 다시 0 으로 되돌리면 무게중심이 축 정렬 자리로 돌아온다 —
	# 위 델타가 배경 흔들림이 아니라 회전이었음을 증명한다.
	_runtime.shadow_hologram_kick_dir = 1
	_runtime.shadow_kick_angle = 0.0
	var back: Image = await _capture()
	var back_c: Vector2 = _centroid(baseline, back)
	_expect(
		back_c.distance_to(axis_c) < 12.0,
		"reverse leg: returning the angle to 0 must land back on the axis-aligned centroid (%.1f px apart)"
			% back_c.distance_to(axis_c)
	)

	print("viper_shadow_step_angled_kick_visual_qa: centroids axis=%s upper_right=%s up=%s lower_left=%s" % [
		axis_c, upright_c, up_c, downleft_c
	])
	_finish()


func _finish() -> void:
	for path: String in _captures:
		print("viper_shadow_step_angled_kick_visual_qa: capture %s" % ProjectSettings.globalize_path(path))
	if _failures.is_empty():
		print("viper_shadow_step_angled_kick_visual_qa: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _capture() -> Image:
	_backdrop.queue_redraw()
	_probe.queue_redraw()
	await process_frame
	await process_frame
	return _viewport.get_texture().get_image()


func _save(image: Image, tag: String) -> void:
	var path: String = CAPTURE_PREFIX + tag + ".png"
	image.save_png(ProjectSettings.globalize_path(path))
	_captures.append(path)


func _is_different(a: Color, b: Color) -> bool:
	return (
		absf(a.r - b.r) > DELTA_THRESHOLD
		or absf(a.g - b.g) > DELTA_THRESHOLD
		or absf(a.b - b.b) > DELTA_THRESHOLD
	)


func _count_delta(baseline: Image, shot: Image) -> int:
	var total := 0
	for y in range(0, shot.get_height(), 2):
		for x in range(0, shot.get_width(), 2):
			if _is_different(baseline.get_pixel(x, y), shot.get_pixel(x, y)):
				total += 1
	return total


func _centroid(baseline: Image, shot: Image) -> Vector2:
	var sum := Vector2.ZERO
	var total := 0
	for y in range(0, shot.get_height(), 2):
		for x in range(0, shot.get_width(), 2):
			if _is_different(baseline.get_pixel(x, y), shot.get_pixel(x, y)):
				sum += Vector2(float(x), float(y))
				total += 1
	if total == 0:
		return Vector2.ZERO
	return sum / float(total)


func _delta_bounds(baseline: Image, shot: Image) -> Rect2i:
	var min_x := shot.get_width()
	var min_y := shot.get_height()
	var max_x := -1
	var max_y := -1
	for y in range(0, shot.get_height(), 2):
		for x in range(0, shot.get_width(), 2):
			if not _is_different(baseline.get_pixel(x, y), shot.get_pixel(x, y)):
				continue
			min_x = mini(min_x, x)
			min_y = mini(min_y, y)
			max_x = maxi(max_x, x)
			max_y = maxi(max_y, y)
	if max_x < 0:
		return Rect2i()
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


func _seed_hologram_sheet(runtime: Object) -> void:
	var sheet: Texture2D = runtime._get_viper_hologram_attack_sheet(1)
	if sheet == null:
		_fail("the real attack sheet must load for a pixel QA - a synthetic fill would be a vacuous green")
		return
	if runtime._get_viper_hologram_attack_sheet(-1) == null:
		_fail("the left-facing attack sheet must load for a pixel QA")


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_fail(message)


func _fail(message: String) -> void:
	_failures.append(message)

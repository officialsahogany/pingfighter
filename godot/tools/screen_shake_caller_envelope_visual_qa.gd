extends SceneTree

# 9/9 재도출한 네 호출자(천뢰진경 명중·화력지원 폭발·링펫 지면강타·링펫 개틀링)의
# 포락을 실제 Vulkan 렌더로 검증한다. 호출값 단언은 각 집중 스모크가 이미 봉인하므로
# 여기서는 "그 값이 실제로 몇 프레임 동안 화면을 얼마나 움직이는가"만 본다.
#
# 프레임마다 생산 `BattleFeedbackState.get_shake_amplitude_axes()`(= 생산
# `get_shake_offset()` 이 매 프레임 뽑아 쓰는 진폭 상한)로 플레이필드를 옮겨 그린 뒤
# 무진동 기준 프레임과 픽셀을 비교한다. 난수 표본이 아니라 상한을 쓰므로 판정이
# 결정적이며, 상한이 0이면 생산 오프셋도 반드시 0이다(같은 프레임에서 함께 단언).
#
# 각 호출자마다 폐기된 옛 감쇠-의미론 보정값을 같은 렌더 경로에 태워 대조군으로
# 둔다. 새 포락이 0이 된 프레임에서 옛 값이 여전히 흔들리면 RED 반증이 성립한다.

const BattleFeedbackState := preload("res://scripts/effects/battle_feedback_state.gd")
const CommandoFirearmHitFeedbackDispatcher := preload("res://scripts/characters/commando_firearm_hit_feedback_dispatcher.gd")
const LingpetGatlingBurstSkill := preload("res://scripts/lingpet/lingpet_gatling_burst_skill.gd")
const LingpetHeadbuttSkill := preload("res://scripts/lingpet/lingpet_headbutt_skill.gd")
const MythicItemAudioRouter := preload("res://scripts/items/mythic_item_audio_router.gd")
const MythicItemRuntimeConstants := preload("res://scripts/items/mythic_item_runtime_constants.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const GAME_OFFSET := Vector2(630.0, 248.0)
const GAME_SIZE := Vector2(760.0, 750.0)
const FRAME_DELTA := 1.0 / 60.0
const PIXEL_DELTA_THRESHOLD := 0.04
# 육안으로 "흔들린다" 고 읽히는 최소 변화 픽셀 수. 서브픽셀 꼬리를 가시로 세지 않는다.
const VISIBLE_PIXEL_MIN := 200


class CaptureCanvas:
	extends Node2D

	func _draw() -> void:
		draw_set_transform(GAME_OFFSET, 0.0, Vector2.ONE)
		_draw_playfield()

	func _draw_playfield() -> void:
		draw_rect(Rect2(Vector2.ZERO, GAME_SIZE), Color(0.018, 0.042, 0.082), true)
		for x in range(0, int(GAME_SIZE.x), 20):
			var color := Color(0.12, 0.48, 0.72, 0.68) if x % 40 == 0 else Color(0.07, 0.24, 0.42, 0.48)
			draw_line(Vector2(float(x), 0.0), Vector2(float(x), GAME_SIZE.y), color, 1.0)
		for y in range(0, int(GAME_SIZE.y), 20):
			var color := Color(0.12, 0.48, 0.72, 0.68) if y % 40 == 0 else Color(0.07, 0.24, 0.42, 0.48)
			draw_line(Vector2(0.0, float(y)), Vector2(GAME_SIZE.x, float(y)), color, 1.0)
		draw_circle(Vector2(380.0, 360.0), 46.0, Color(0.95, 0.34, 0.62))
		draw_circle(Vector2(380.0, 360.0), 20.0, Color(1.0, 0.94, 0.72))
		draw_rect(Rect2(Vector2(302.5, 680.0), Vector2(155.0, 50.0)), Color(0.34, 0.92, 1.0), true)


class FeedbackRegistry:
	extends RefCounted

	var feedback: Object

	func _init(feedback_value: Object) -> void:
		feedback = feedback_value

	func get_instance(key: String) -> Object:
		if key == "battle_feedback_state":
			return feedback
		return null


class RagnarokFeedbackRuntime:
	extends RefCounted

	var audio_router: Object = MythicItemAudioRouter.new()

	func _get_dict(value: Variant) -> Dictionary:
		return value if value is Dictionary else {}


var _failures: Array[String] = []
var _viewport: SubViewport = null
var _canvas: CaptureCanvas = null
var _zero_frame: Image = null
var _output_dir := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var root_window: Window = get_root()
	root_window.size = VIEW_SIZE
	_output_dir = _resolve_output_dir()
	if DirAccess.make_dir_recursive_absolute(_output_dir) != OK:
		_failures.append("could not create capture directory: %s" % _output_dir)

	var viewport_container := SubViewportContainer.new()
	viewport_container.size = Vector2(VIEW_SIZE)
	viewport_container.stretch = true
	root_window.add_child(viewport_container)
	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport_container.add_child(_viewport)
	_canvas = CaptureCanvas.new()
	_viewport.add_child(_canvas)
	await process_frame
	_zero_frame = await _capture(Vector2.ZERO)

	await _verify_case(
		"ragnarok_impact",
		"MythicItemAudioRouter.apply_ragnarok_feedback(RAGNAROK_CONSTANTS)",
		_arm_ragnarok_impact,
		_arm_retired_ragnarok_impact,
		18,
		14.0
	)
	await _verify_case(
		"fire_support_explosion",
		"CommandoFirearmHitFeedbackDispatcher.trigger_explosion_screen_shake(\"fire_support\")",
		_arm_fire_support,
		_arm_retired_fire_support,
		48,
		16.0
	)
	await _verify_case(
		"lingpet_ground_slam",
		"LingpetHeadbuttSkill._apply_ground_slam_shake",
		_arm_ground_slam,
		_arm_retired_ground_slam,
		18,
		14.4
	)
	await _verify_case(
		"lingpet_gatling_mount",
		"LingpetGatlingBurstSkill.launch",
		_arm_gatling,
		_arm_retired_gatling,
		5,
		2.0
	)
	await _verify_gatling_cross_contamination()

	viewport_container.queue_free()
	await process_frame
	if _failures.is_empty():
		print("screen_shake_caller_envelope_visual_qa: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


# --- 생산 호출자 무장 -------------------------------------------------------

func _arm_ragnarok_impact(feedback: Object) -> void:
	var constants: Dictionary = MythicItemRuntimeConstants.RAGNAROK_CONSTANTS
	MythicItemAudioRouter.new().apply_ragnarok_feedback(
		RagnarokFeedbackRuntime.new(),
		{"feedback": feedback},
		float(constants.get("impact_shake_amount", 0.0)),
		float(constants.get("impact_shake_intensity", 0.0))
	)


func _arm_retired_ragnarok_impact(feedback: Object) -> void:
	feedback.max_screen_shake(1.38, 22.0)


func _arm_fire_support(feedback: Object) -> void:
	CommandoFirearmHitFeedbackDispatcher.trigger_explosion_screen_shake("fire_support", {"feedback": feedback})


func _arm_retired_fire_support(feedback: Object) -> void:
	feedback.max_screen_shake(1.6, 10.0)


func _arm_ground_slam(feedback: Object) -> void:
	LingpetHeadbuttSkill.new()._apply_ground_slam_shake(FeedbackRegistry.new(feedback))


func _arm_retired_ground_slam(feedback: Object) -> void:
	feedback.max_screen_shake(0.60, 24.0)


func _arm_gatling(feedback: Object) -> void:
	LingpetGatlingBurstSkill.new().launch(
		Vector2(380.0, 640.0),
		null,
		{"registry": FeedbackRegistry.new(feedback), "companion_pos": Vector2(380.0, 640.0)}
	)


func _arm_retired_gatling(feedback: Object) -> void:
	# 인자 뒤바뀜 원형: amount 2.0초, intensity 0.08px.
	feedback.max_screen_shake(2.0, 0.08)


# --- 검증 -------------------------------------------------------------------

func _verify_case(
	label: String,
	route: String,
	arm: Callable,
	arm_retired: Callable,
	expected_stop_frame: int,
	expected_peak_px: float
) -> void:
	var feedback: Object = BattleFeedbackState.new()
	arm.call(feedback)
	var peak: Vector2 = feedback.get_shake_amplitude_axes()
	if not is_equal_approx(maxf(peak.x, peak.y), expected_peak_px):
		_failures.append(
			"%s production peak amplitude was %.3fpx, expected %.3fpx" % [label, maxf(peak.x, peak.y), expected_peak_px]
		)

	var first_frame: Image = await _capture(peak)
	var first_diff: int = _count_playfield_difference(_zero_frame, first_frame)
	if first_diff < VISIBLE_PIXEL_MIN:
		_failures.append("%s first frame moved only %d pixels; the shake is not visible" % [label, first_diff])
	_save_frame(first_frame, "%s_01_peak" % label)

	# 정지 프레임까지 진행시킨 뒤, 그 프레임에서 진폭과 생산 오프셋이 모두 0인지 본다.
	var last_visible_frame := -1
	for frame in range(expected_stop_frame):
		var amplitude: Vector2 = feedback.get_shake_amplitude_axes()
		if amplitude != Vector2.ZERO:
			last_visible_frame = frame
		feedback.update(FRAME_DELTA, 1)
	var stop_amplitude: Vector2 = feedback.get_shake_amplitude_axes()
	var stop_offset: Vector2 = feedback.get_shake_offset()
	if stop_amplitude != Vector2.ZERO:
		_failures.append(
			"%s still had %s amplitude at frame %d; the envelope did not hard-stop" % [label, stop_amplitude, expected_stop_frame]
		)
	if stop_offset != Vector2.ZERO:
		_failures.append("%s production get_shake_offset() was %s after hard stop" % [label, stop_offset])
	var stop_frame_image: Image = await _capture(stop_amplitude)
	var stop_diff: int = _count_playfield_difference(_zero_frame, stop_frame_image)
	if stop_diff != 0:
		_failures.append("%s moved %d pixels at its stop frame %d" % [label, stop_diff, expected_stop_frame])

	# 대조군: 폐기된 옛 값은 같은 프레임에서 아직 눈에 보이게 흔들려야 한다.
	var retired: Object = BattleFeedbackState.new()
	arm_retired.call(retired)
	for _frame in range(expected_stop_frame):
		retired.update(FRAME_DELTA, 1)
	var retired_amplitude: Vector2 = retired.get_shake_amplitude_axes()
	var retired_frame: Image = await _capture(retired_amplitude)
	var retired_diff: int = _count_playfield_difference(_zero_frame, retired_frame)
	if retired_amplitude == Vector2.ZERO:
		_failures.append(
			"%s retired-value counterproof already hard-stopped at frame %d; it no longer demonstrates the regression"
			% [label, expected_stop_frame]
		)
	# 서브픽셀 진폭은 캔버스 리샘플만 건드리므로 픽셀 수를 가시 증거로 쓰지 않는다.
	# 개틀링 폐기값(0.08px)이 그 경우이며, 그 피해는 자기 가시성이 아니라
	# `_verify_gatling_cross_contamination` 이 재는 타이머 점유다.
	var retired_peak: float = maxf(retired_amplitude.x, retired_amplitude.y)
	if retired_peak >= 1.0 and retired_diff < VISIBLE_PIXEL_MIN:
		_failures.append(
			"%s retired-value counterproof moved only %d pixels at frame %d despite a %.2fpx amplitude"
			% [label, retired_diff, expected_stop_frame, retired_peak]
		)
	_save_frame(retired_frame, "%s_02_retired_at_stop_frame" % label)

	print(
		"screen_shake_caller_envelope_visual_qa: case=%s route=%s peak=%.2fpx first_diff=%d last_visible_frame=%d stop_frame=%d stop_diff=%d retired_amplitude=%.2fpx retired_diff=%d"
		% [
			label,
			route,
			maxf(peak.x, peak.y),
			first_diff,
			last_visible_frame,
			expected_stop_frame,
			stop_diff,
			maxf(retired_amplitude.x, retired_amplitude.y),
			retired_diff
		]
	)


func _verify_gatling_cross_contamination() -> void:
	# 개틀링 인자 뒤바뀜의 진짜 피해는 자기 흔들림이 아니라 교차 오염이었다.
	# `max_screen_shake` 는 타이머와 강도를 따로 max 하므로, 긴 서브픽셀 호출이
	# 살아 있으면 뒤이은 짧고 강한 흔들림이 그 타이머 끝까지 끌려간다.
	var rally_amount := 0.12
	var rally_intensity := 4.0
	# 사각 채널은 프레임마다 delta 를 빼고 0 에서 하드 스톱하므로, 잔량이 사라지는
	# 첫 프레임은 `ceil` 이다. `round` 로 7 을 쓰면 랠리 자체가 아직 살아 있어
	# 오염 여부를 구분하지 못한다.
	var rally_stop_frame := int(ceil(rally_amount / FRAME_DELTA))

	var fixed: Object = BattleFeedbackState.new()
	_arm_gatling(fixed)
	fixed.max_screen_shake(rally_amount, rally_intensity)
	for _frame in range(rally_stop_frame):
		fixed.update(FRAME_DELTA, 1)
	var fixed_amplitude: Vector2 = fixed.get_shake_amplitude_axes()
	var fixed_frame: Image = await _capture(fixed_amplitude)
	var fixed_diff: int = _count_playfield_difference(_zero_frame, fixed_frame)
	if fixed_diff != 0:
		_failures.append(
			"gatling cross-contamination: a rally hit still moved %d pixels %d frames after the gatling mount shake"
			% [fixed_diff, rally_stop_frame]
		)

	var contaminated: Object = BattleFeedbackState.new()
	_arm_retired_gatling(contaminated)
	contaminated.max_screen_shake(rally_amount, rally_intensity)
	for _frame in range(rally_stop_frame):
		contaminated.update(FRAME_DELTA, 1)
	var contaminated_amplitude: Vector2 = contaminated.get_shake_amplitude_axes()
	var contaminated_frame: Image = await _capture(contaminated_amplitude)
	var contaminated_diff: int = _count_playfield_difference(_zero_frame, contaminated_frame)
	if contaminated_diff < VISIBLE_PIXEL_MIN:
		_failures.append(
			"gatling cross-contamination counterproof moved only %d pixels; it no longer demonstrates the regression"
			% contaminated_diff
		)
	_save_frame(contaminated_frame, "gatling_cross_contamination_03_retired")

	print(
		"screen_shake_caller_envelope_visual_qa: case=gatling_cross_contamination rally=%.2fs/%.1fpx stop_frame=%d fixed_amplitude=%.2fpx fixed_diff=%d contaminated_amplitude=%.2fpx contaminated_diff=%d"
		% [
			rally_amount,
			rally_intensity,
			rally_stop_frame,
			maxf(fixed_amplitude.x, fixed_amplitude.y),
			fixed_diff,
			maxf(contaminated_amplitude.x, contaminated_amplitude.y),
			contaminated_diff
		]
	)


# --- 렌더 유틸 --------------------------------------------------------------

func _capture(offset: Vector2) -> Image:
	_canvas.position = offset
	_canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var captured: Image = _viewport.get_texture().get_image()
	return Image.create_from_data(
		captured.get_width(),
		captured.get_height(),
		captured.has_mipmaps(),
		captured.get_format(),
		captured.get_data()
	)


func _count_playfield_difference(first: Image, second: Image) -> int:
	if first == null or second == null or first.is_empty() or second.is_empty():
		return 0
	var left := int(GAME_OFFSET.x) - 12
	var top := int(GAME_OFFSET.y) - 12
	var right := int(GAME_OFFSET.x + GAME_SIZE.x) + 12
	var bottom := int(GAME_OFFSET.y + GAME_SIZE.y) + 12
	var changed := 0
	for y in range(top, bottom):
		for x in range(left, right):
			var a: Color = first.get_pixel(x, y)
			var b: Color = second.get_pixel(x, y)
			var delta := absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
			if delta > PIXEL_DELTA_THRESHOLD:
				changed += 1
	return changed


func _save_frame(image: Image, name: String) -> void:
	if _output_dir.is_empty() or image == null:
		return
	if image.save_png(_output_dir.path_join("%s.png" % name)) != OK:
		_failures.append("could not save Vulkan capture: %s" % name)


func _resolve_output_dir() -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			return ProjectSettings.globalize_path(argument.trim_prefix("--output-dir="))
	return ProjectSettings.globalize_path("res://.godot/codex_captures/screen_shake_caller_envelope_2020x1246")

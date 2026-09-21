extends SceneTree

# 삼재개문 발동 연출(원본 메긴교르드 번개) Vulkan 픽셀 QA (2026-09-22).
# 생산 드로어(battle_scene_drawer) + 생산 보상 카드 상태 위에서 mythic 활성 효과를 켜고,
# 켜기 전/후 프레임을 비교해 연출이 보상 카드 모달 *위에* 실제 픽셀로 그려지는지 잰다.
# 발동 자체(면제 → start_activation_effect)는 feedback19_cd_samjaegaemun_muhon_waiver_smoke 가 잠근다.

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const MythicItemRuntime := preload("res://scripts/items/mythic_item_runtime.gd")
const UpgradeFixture := preload(
	"res://tests/support/feedback13_upgrade_modal_production_fixture.gd"
)

const VIEW_SIZE := Vector2i(1400, 1050)
const DEFAULT_OUTPUT_DIR := "res://.godot/codex_artifacts/samjaegaemun_activation"
const BEFORE_CAPTURE_NAME := "samjaegaemun_activation_before_1400x1050.png"
const AFTER_CAPTURE_NAME := "samjaegaemun_activation_reward_pick_1400x1050.png"
const CAPTURE_ELAPSED_MSEC := 750
const MIN_LIT_PIXELS := 600
const MIN_TEXT_PIXELS := 80

var _fixture: Object = null
var _viewport: SubViewport = null
var _mythic: Object = null
var _original_max_fps := 0


class FakeGameAudio:
	extends RefCounted
	var megingjord_plays := 0

	func play_megingjord() -> void:
		megingjord_plays += 1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_original_max_fps = int(Engine.max_fps)
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("Samjaegaemun activation visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("Samjaegaemun activation visual QA requires Vulkan")
		return
	if RenderingServer.get_current_rendering_method() != "mobile":
		_fail("Samjaegaemun activation visual QA requires the mobile renderer")
		return
	LanguageSettings.set_test_locale_override("ko")
	var output_dir := ProjectSettings.globalize_path(DEFAULT_OUTPUT_DIR)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("Samjaegaemun activation capture directory could not be created")
		return

	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	_fixture = UpgradeFixture.new()
	if not _fixture.build(_viewport, Vector2(VIEW_SIZE)):
		_fail("Samjaegaemun activation production reward-pick fixture could not start")
		return
	# 픽스처 카드(가격 99)를 살 수 있게 잔액을 올려 "살 수 있는 카드 없음" 자동 종료가 보드를
	# 닫지 않게 한다(참조 QA 는 강화 모달을 바로 열어 같은 종료를 피한다).
	_fixture.flow.balances["muhon"] = 999
	# 생산 mythic 런타임 + megin.wav 라우팅 확인용 오디오 fake 를 생산 레지스트리에 꽂는다.
	var mythic: Object = MythicItemRuntime.new()
	_mythic = mythic
	while not mythic.prewarm_initialization_step(false):
		pass
	var audio := FakeGameAudio.new()
	_fixture.registry.instances["mythic_item_runtime"] = mythic
	_fixture.registry.instances["game_audio"] = audio

	Engine.max_fps = 48
	_fixture.reward_state.update(0.25)
	_fixture.owner.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	var before: Image = _viewport.get_texture().get_image()
	if before == null or before.is_empty() or before.get_size() != VIEW_SIZE:
		_fail("Samjaegaemun activation baseline capture failed")
		return
	if bool(mythic.is_activation_effect_active()):
		_fail("Samjaegaemun activation effect must be idle before the start call")
		return
	if not bool(_fixture.loot_state.is_reward_pick_active()):
		_fail("Samjaegaemun activation fixture must keep the reward-pick board open for the capture")
		return

	mythic.start_activation_effect(_fixture.owner, _fixture.registry)
	var started_msec := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started_msec < CAPTURE_ELAPSED_MSEC:
		_fixture.owner.queue_redraw()
		await process_frame
	_fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	var after: Image = _viewport.get_texture().get_image()
	if after == null or after.is_empty() or after.get_size() != VIEW_SIZE:
		_fail("Samjaegaemun activation capture failed")
		return
	var route_status: Dictionary = _fixture.get_production_route_status()
	if (
		not bool(mythic.is_activation_effect_active())
		or audio.megingjord_plays != 1
		or int(route_status.get("battle_scene_draw_count", 0)) < 2
	):
		_fail(
			"Samjaegaemun activation runtime state drifted: active=%s megin_plays=%d draws=%d"
			% [
				str(mythic.is_activation_effect_active()),
				audio.megingjord_plays,
				int(route_status.get("battle_scene_draw_count", 0)),
			]
		)
		return

	var center := Vector2(VIEW_SIZE.x * 0.5, VIEW_SIZE.y * 0.5 - 40.0)
	var lit_pixels := _count_lit_pixels(before, after, Rect2(center - Vector2(320.0, 280.0), Vector2(640.0, 560.0)))
	var text_pixels := _count_gold_text_pixels(after, Rect2(center + Vector2(-260.0, 66.0), Vector2(520.0, 46.0)))
	var before_path := output_dir.path_join(BEFORE_CAPTURE_NAME)
	var after_path := output_dir.path_join(AFTER_CAPTURE_NAME)
	if before.save_png(before_path) != OK or after.save_png(after_path) != OK:
		_fail("Samjaegaemun activation captures could not be saved")
		return
	if lit_pixels < MIN_LIT_PIXELS or text_pixels < MIN_TEXT_PIXELS:
		_fail(
			"Samjaegaemun activation effect is not visible above the reward pick: lit=%d text=%d"
			% [lit_pixels, text_pixels]
		)
		return

	_cleanup()
	await process_frame
	print(
		"samjaegaemun_activation_visual_qa: production_drawer=true reward_pick_active=true "
		+ "megin_plays=1 elapsed_msec>=%d" % CAPTURE_ELAPSED_MSEC
	)
	print(
		"samjaegaemun_activation_visual_qa: lit_pixels=%d>=%d text_pixels=%d>=%d"
		% [lit_pixels, MIN_LIT_PIXELS, text_pixels, MIN_TEXT_PIXELS]
	)
	print(
		"samjaegaemun_activation_capture: %s renderer=%s device=%s"
		% [
			after_path,
			RenderingServer.get_current_rendering_method(),
			RenderingServer.get_video_adapter_name(),
		]
	)
	print("samjaegaemun_activation_visual_qa: ok")
	await process_frame
	quit(0)


# 켜기 전보다 뚜렷이 밝아진 픽셀 수(번개 코어·파티클·엠블럼·문구 후광이 모두 여기 든다).
func _count_lit_pixels(before: Image, after: Image, region: Rect2) -> int:
	var rect := region.intersection(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)))
	var count := 0
	for y in range(floori(rect.position.y), ceili(rect.end.y)):
		for x in range(floori(rect.position.x), ceili(rect.end.x)):
			var delta := after.get_pixel(x, y).get_luminance() - before.get_pixel(x, y).get_luminance()
			if delta > 0.20:
				count += 1
	return count


# "삼재개문 발동!" 금색 문구 띠: 붉은·초록 높고 파랑 낮은 픽셀.
func _count_gold_text_pixels(image: Image, region: Rect2) -> int:
	var rect := region.intersection(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)))
	var count := 0
	for y in range(floori(rect.position.y), ceili(rect.end.y)):
		for x in range(floori(rect.position.x), ceili(rect.end.x)):
			var color := image.get_pixel(x, y)
			if color.r > 0.82 and color.g > 0.66 and color.b < 0.68:
				count += 1
	return count


# 형제 도구(battle_scene_victory_modal_zorder_visual_qa)와 같은 정리 순서: 생산 mythic 런타임이
# 프리웜 때 만든 GPU 자원을 라운드 리셋으로 놓아주고 레지스트리 참조를 끊은 뒤 뷰포트를 해제한다.
# 이 순서를 지키지 않으면 종료 시 RID/셰이더 누수 경고가 나와 래퍼가 RED 로 승격한다.
func _cleanup() -> void:
	Engine.max_fps = _original_max_fps
	LanguageSettings.set_test_locale_override("")
	if _mythic != null and _fixture != null and _mythic.has_method("reset_round"):
		_mythic.reset_round(_fixture.registry)
	if _fixture != null:
		_fixture.dispose()
		_fixture.registry.instances.clear()
	# 강화 성공 FX 호스트는 확정 클릭 전엔 미부착 상태다. 렌더러 PREDELETE 의 queue_free 가 종료 전에
	# 처리되도록 픽스처(렌더러 프록시 보유)를 여기서 놓고, 호출자가 한 프레임을 기다린 뒤 quit 한다.
	_fixture = null
	_mythic = null
	if _viewport != null and is_instance_valid(_viewport):
		if _viewport.get_parent() == get_root():
			get_root().remove_child(_viewport)
		_viewport.queue_free()


func _fail(message: String) -> void:
	push_error(message)
	_cleanup()
	quit(1)

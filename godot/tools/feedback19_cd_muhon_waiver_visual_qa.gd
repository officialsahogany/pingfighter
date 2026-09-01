extends SceneTree

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const RuntimePerkMuhonWaiverPolicy := preload(
	"res://scripts/characters/runtime_perk_muhon_waiver_policy.gd"
)
const TowerRewardPickLocalization := preload(
	"res://scripts/tower_ascent/tower_reward_pick_localization.gd"
)
const UpgradeFixture := preload(
	"res://tests/support/feedback13_upgrade_modal_production_fixture.gd"
)

const VIEW_SIZE := Vector2i(1400, 1050)
const DEFAULT_OUTPUT_DIR := "res://.godot/codex_artifacts/feedback19_cd"
const CAPTURE_NAME := "feedback19_cd_upgrade_muhon_waiver_1400x1050.png"

var _fixture: Object = null
var _viewport: SubViewport = null
var _original_max_fps := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_original_max_fps = int(Engine.max_fps)
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("Feedback19 CD waiver visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("Feedback19 CD waiver visual QA requires Vulkan")
		return
	if RenderingServer.get_current_rendering_method() != "mobile":
		_fail("Feedback19 CD waiver visual QA requires the mobile renderer")
		return
	LanguageSettings.set_test_locale_override("ko")
	var output_dir := ProjectSettings.globalize_path(DEFAULT_OUTPUT_DIR)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("Feedback19 CD waiver capture directory could not be created")
		return

	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	_fixture = UpgradeFixture.new()
	var focused_icon_ids: Array[String] = ["common_swiftness", "megingjord"]
	if not _fixture.build(
		_viewport,
		Vector2(VIEW_SIZE),
		true,
		focused_icon_ids
	):
		_fail("Feedback19 CD production upgrade fixture could not start")
		return
	var waiver_policy := RuntimePerkMuhonWaiverPolicy.new()
	var waiver_opportunity_id := "feedback19-cd-visual:samjaegaemun_muhon_waiver"
	var winning_seed := _find_winning_seed(waiver_policy, waiver_opportunity_id, 4)
	if winning_seed <= 0:
		_fail("Feedback19 CD production policy did not provide a winning fixture seed")
		return
	_fixture.flow.muhon_waiver_receipt = waiver_policy.resolve(
		true,
		winning_seed,
		waiver_opportunity_id,
		4
	)
	var expected_waiver_text := TowerRewardPickLocalization.text(
		"samjaegaemun_waiver_receipt"
	)
	var starting_muhon := int(_fixture.flow.balances.get("muhon", -1))
	if not _fixture.open_upgrade_via_production_input("common_swiftness"):
		_fail("Feedback19 CD upgrade modal did not open through production input")
		return
	var confirm_center: Vector2 = _fixture.get_action_center("confirm")
	_fixture.route_mouse_motion(confirm_center)
	_fixture.route_mouse_button(confirm_center, true)
	_fixture.route_mouse_button(confirm_center, false)
	var modal: Dictionary = _fixture.get_modal()
	var success_value: Variant = modal.get("upgrade_success", {})
	var success: Dictionary = (
		(success_value as Dictionary).duplicate(true)
		if success_value is Dictionary
		else {}
	)
	if (
		_fixture.flow.upgrade_calls != 1
		or int(_fixture.flow.balances.get("muhon", -1)) != starting_muhon
		or not bool(success.get("active", false))
		or not bool(_fixture.flow.muhon_waiver_receipt.get("committed", false))
		or str(success.get("muhon_waiver_text", "")) != expected_waiver_text
	):
		_fail("Feedback19 CD production input did not preserve the waiver receipt")
		return

	Engine.max_fps = 48
	_fixture.reward_state.update(0.25)
	_fixture.owner.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	var renderer: Object = _fixture.renderer_proxy.renderer
	var receipt: Dictionary = renderer.get_last_tower_reward_upgrade_draw_receipt()
	var route_status: Dictionary = _fixture.get_production_route_status()
	if (
		not bool(receipt.get("muhon_waiver_feedback_expected", false))
		or int(receipt.get("muhon_waiver_feedback_draw_count", 0)) != 1
		or not bool(receipt.get("muhon_waiver_feedback_reduced_lod_visible", false))
		or int(route_status.get("battle_scene_draw_count", 0)) < 1
		or int(route_status.get("battle_scene_input_event_count", 0)) < 4
	):
		_fail("Feedback19 CD production drawer did not retain static-LOD waiver feedback")
		return

	var image: Image = _viewport.get_texture().get_image()
	var capture_path := output_dir.path_join(CAPTURE_NAME)
	if (
		image == null
		or image.is_empty()
		or image.get_size() != VIEW_SIZE
		or _count_waiver_accent_pixels(image, modal) < 80
		or image.save_png(capture_path) != OK
	):
		_fail("Feedback19 CD waiver capture did not contain the visible cyan ribbon")
		return

	_cleanup()
	await process_frame
	print(
		"feedback19_cd_muhon_waiver_visual_qa: "
		+ "production_input=true production_drawer=true charged_muhon=0 "
		+ "policy_receipt=true localized_by_state=true"
	)
	print(
		"feedback19_cd_muhon_waiver_visual_qa: "
		+ "static_lod=visible receipt_draw_count=1 accent_pixels>=80"
	)
	print(
		"feedback19_cd_muhon_waiver_capture: %s renderer=%s device=%s"
		% [
			capture_path,
			RenderingServer.get_current_rendering_method(),
			RenderingServer.get_video_adapter_name(),
		]
	)
	print("feedback19_cd_muhon_waiver_visual_qa: ok")
	quit(0)


func _count_waiver_accent_pixels(image: Image, modal: Dictionary) -> int:
	var layout_value: Variant = modal.get("layout", {})
	var layout: Dictionary = layout_value if layout_value is Dictionary else {}
	var panel_rect: Rect2 = layout.get("panel_rect", Rect2())
	var card_band_rect: Rect2 = layout.get("card_band_rect", Rect2())
	if not panel_rect.has_area() or not card_band_rect.has_area():
		return 0
	var scale := maxf(0.001, float(layout.get("reference_scale", 1.0)))
	var ribbon_size := Vector2(
		minf(panel_rect.size.x * 0.52, 560.0 * scale),
		38.0 * scale
	)
	var ribbon_rect := Rect2(
		Vector2(
			panel_rect.get_center().x - ribbon_size.x * 0.5,
			card_band_rect.position.y - ribbon_size.y - 5.0 * scale
		),
		ribbon_size
	).intersection(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)))
	var accent_pixels := 0
	for y in range(floori(ribbon_rect.position.y), ceili(ribbon_rect.end.y)):
		for x in range(floori(ribbon_rect.position.x), ceili(ribbon_rect.end.x)):
			var color := image.get_pixel(x, y)
			if color.g > 0.62 and color.b > 0.58 and color.r < 0.72:
				accent_pixels += 1
	return accent_pixels


func _find_winning_seed(policy: Object, opportunity_id: String, base_cost: int) -> int:
	for seed in range(1, 10000):
		if bool(policy.preview(
			true,
			seed,
			opportunity_id,
			opportunity_id,
			base_cost
		).get("waived", false)):
			return seed
	return 0


func _cleanup() -> void:
	Engine.max_fps = _original_max_fps
	LanguageSettings.set_test_locale_override("")
	if _fixture != null:
		_fixture.dispose()
		_fixture = null
	if _viewport != null and is_instance_valid(_viewport):
		_viewport.queue_free()
		_viewport = null


func _fail(message: String) -> void:
	_cleanup()
	push_error(message)
	quit(1)

extends SceneTree

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const UpgradeFixture := preload(
	"res://tests/support/feedback13_upgrade_modal_production_fixture.gd"
)

const VIEW_SIZE := Vector2i(1400, 1050)
const OUTPUT_DIR := "res://.godot/codex_captures/feedback13_v3"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		push_error("feedback13_v3_upgrade_modal_visual_qa requires a real window")
		quit(1)
		return
	if RenderingServer.get_rendering_device() == null:
		push_error("feedback13_v3_upgrade_modal_visual_qa requires Vulkan")
		quit(1)
		return
	LanguageSettings.set_test_locale_override("ko")
	var old_max_fps := int(Engine.max_fps)
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		push_error("feedback13 V3 capture directory could not be created")
		quit(1)
		return
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var fixture := UpgradeFixture.new()
	if not fixture.build(viewport, Vector2(VIEW_SIZE)):
		_fail("production reward-pick fixture could not start", old_max_fps)
		return
	if not fixture.open_upgrade_via_production_input():
		_fail("production input could not open the upgrade modal", old_max_fps)
		return
	var modal: Dictionary = fixture.get_modal()
	if (
		str(modal.get("chrome_asset_status", "")) != "approved_imagegen_v1"
		or not bool(modal.get("approved_chrome_promoted", false))
	):
		_fail("approved imagegen chrome did not enter the production model", old_max_fps)
		return
	var chrome_status: Dictionary = fixture.renderer_proxy.get_tower_reward_upgrade_chrome_status()
	if (
		not bool(chrome_status.get("approved_chrome_promoted", false))
		or str(chrome_status.get("source", "")) != "approved_imagegen_v1"
	):
		_fail("approved upgrade chrome texture was not prewarmed", old_max_fps)
		return
	var layout_value: Variant = modal.get("layout", {})
	var layout: Dictionary = layout_value if layout_value is Dictionary else {}
	var chrome_rect_value: Variant = layout.get("chrome_rect", Rect2())
	if (
		str(layout.get("layout_source", "")) != "approved_imagegen_v1"
		or not bool(layout.get("content_only_chrome", false))
		or not (chrome_rect_value is Rect2)
		or not (chrome_rect_value as Rect2).has_area()
		or not is_equal_approx(
			(chrome_rect_value as Rect2).size.x / 1536.0,
			(chrome_rect_value as Rect2).size.y / 1024.0
		)
	):
		_fail("approved chrome did not retain its uniform source-anchor layout", old_max_fps)
		return
	var confirm_center: Vector2 = fixture.get_action_center("confirm")
	var back_arrow_center: Vector2 = fixture.get_action_center("back_arrow")
	var checkbox_center: Vector2 = fixture.get_action_center("checkbox")
	var back_center: Vector2 = fixture.get_action_center("back")
	Engine.max_fps = 48
	fixture.route_mouse_motion(Vector2(20.0, 20.0))
	if not await _capture(fixture, viewport, output_dir, "01_idle_static_lod", ""):
		_fail("idle static-LOD capture failed", old_max_fps)
		return
	fixture.route_mouse_motion(confirm_center)
	if not await _capture(fixture, viewport, output_dir, "02_upgrade_hover_static_lod", "confirm"):
		_fail("Upgrade hover static-LOD capture failed", old_max_fps)
		return
	fixture.route_mouse_button(confirm_center, true)
	if not await _capture(fixture, viewport, output_dir, "03_upgrade_press_static_lod", "confirm", "confirm"):
		_fail("Upgrade press static-LOD capture failed", old_max_fps)
		return
	fixture.route_mouse_button(Vector2(20.0, 20.0), false)
	fixture.route_mouse_motion(back_arrow_center)
	if not await _capture(
		fixture,
		viewport,
		output_dir,
		"04_back_arrow_hover_static_lod",
		"back_arrow"
	):
		_fail("Back-arrow hover static-LOD capture failed", old_max_fps)
		return
	fixture.route_mouse_button(back_arrow_center, true)
	if not await _capture(
		fixture,
		viewport,
		output_dir,
		"05_back_arrow_press_static_lod",
		"back_arrow",
		"back_arrow"
	):
		_fail("Back-arrow press static-LOD capture failed", old_max_fps)
		return
	fixture.route_mouse_button(Vector2(20.0, 20.0), false)
	fixture.route_mouse_motion(checkbox_center)
	if not await _capture(
		fixture,
		viewport,
		output_dir,
		"06_checkbox_hover_static_lod",
		"checkbox"
	):
		_fail("checkbox hover static-LOD capture failed", old_max_fps)
		return
	fixture.route_mouse_button(checkbox_center, true)
	if not await _capture(
		fixture,
		viewport,
		output_dir,
		"07_checkbox_press_static_lod",
		"checkbox",
		"checkbox"
	):
		_fail("checkbox press static-LOD capture failed", old_max_fps)
		return
	fixture.route_mouse_button(Vector2(20.0, 20.0), false)
	fixture.route_mouse_motion(back_center)
	if not await _capture(fixture, viewport, output_dir, "08_back_hover_static_lod", "back"):
		_fail("Back hover static-LOD capture failed", old_max_fps)
		return
	fixture.route_mouse_button(back_center, true)
	if not await _capture(fixture, viewport, output_dir, "09_back_press_static_lod", "back", "back"):
		_fail("Back press static-LOD capture failed", old_max_fps)
		return
	fixture.route_mouse_button(Vector2(20.0, 20.0), false)
	Engine.max_fps = 144
	fixture.route_mouse_motion(confirm_center)
	if not await _capture(fixture, viewport, output_dir, "10_upgrade_hover_high_refresh", "confirm"):
		_fail("Upgrade high-refresh capture failed", old_max_fps)
		return
	var route_status: Dictionary = fixture.get_production_route_status()
	if (
		int(route_status.get("battle_scene_draw_count", 0)) < 10
		or int(route_status.get("battle_scene_input_event_count", 0)) < 10
		or str(route_status.get("renderer_last_draw_source", ""))
		!= "approved_imagegen_v1"
	):
		_fail("UI-004 production input/drawer/renderer route was not sealed", old_max_fps)
		return
	fixture.dispose()
	viewport.queue_free()
	Engine.max_fps = old_max_fps
	LanguageSettings.set_test_locale_override("")
	await process_frame
	print("feedback13_v3_upgrade_modal_visual_qa: captures=10")
	print("feedback13_v3_upgrade_modal_visual_qa: production_drawer=true production_input=true")
	print("feedback13_v3_upgrade_modal_visual_qa: approved_bitmap_promoted=true")
	print("feedback13_v3_upgrade_modal_visual_qa: clickable_surfaces=confirm,back_arrow,checkbox,back")
	print("feedback13_v3_upgrade_modal_visual_qa: static_hud_captures=9 high_refresh_captures=1")
	print("feedback13_v3_upgrade_modal_visual_qa: ok")
	quit(0)


func _capture(
	fixture: Object,
	viewport: SubViewport,
	output_dir: String,
	name: String,
	expected_hover: String,
	expected_press: String = ""
) -> bool:
	var modal: Dictionary = fixture.get_modal()
	if (
		str(modal.get("hover_action", "")) != expected_hover
		or str(modal.get("pressed_action", "")) != expected_press
	):
		return false
	fixture.owner.queue_redraw()
	for _frame_index in range(3):
		await process_frame
	var renderer: Object = fixture.renderer_proxy.renderer
	var expected_reason := "fps_cap" if int(Engine.max_fps) == 48 else "high_refresh"
	if (
		renderer.get_last_tower_reward_upgrade_lod_trace() != "reduced-visible"
		or renderer.get_last_tower_reward_upgrade_lod_reason() != expected_reason
		or str(fixture.renderer_proxy.get_tower_reward_upgrade_chrome_status().get(
			"last_draw_source",
			""
		)) != "approved_imagegen_v1"
	):
		return false
	var image: Image = viewport.get_texture().get_image()
	var output_path := output_dir.path_join("%s.png" % name)
	if (
		image == null
		or image.is_empty()
		or image.get_size() != VIEW_SIZE
		or image.save_png(output_path) != OK
	):
		return false
	print("feedback13_v3_capture: %s state=%s/%s lod=%s" % [
		output_path,
		expected_hover if not expected_hover.is_empty() else "idle",
		expected_press if not expected_press.is_empty() else "released",
		expected_reason,
	])
	return true


func _fail(message: String, old_max_fps: int) -> void:
	Engine.max_fps = old_max_fps
	LanguageSettings.set_test_locale_override("")
	push_error(message)
	quit(1)

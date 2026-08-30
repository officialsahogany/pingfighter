extends SceneTree

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const UpgradeFixture := preload(
	"res://tests/support/feedback13_upgrade_modal_production_fixture.gd"
)

const VIEW_SIZE := Vector2i(1400, 1050)
const OUTPUT_DIR := "res://.godot/codex_captures/feedback13_v4"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("feedback13 V4 visual QA requires a real window", 0)
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("feedback13 V4 visual QA requires Vulkan", 0)
		return
	LanguageSettings.set_test_locale_override("ko")
	var old_max_fps := int(Engine.max_fps)
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("feedback13 V4 capture directory could not be created", old_max_fps)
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
	var confirm_center: Vector2 = fixture.get_action_center("confirm")
	fixture.route_mouse_motion(confirm_center)
	fixture.route_mouse_button(confirm_center, true)
	fixture.route_mouse_button(confirm_center, false)
	Engine.max_fps = 48
	fixture.reward_state.update(0.25)
	if not await _capture(fixture, viewport, output_dir, "01_ignition_static_lod", "ignition", "fps_cap"):
		_fail("ignition static-LOD capture failed", old_max_fps)
		return
	fixture.reward_state.update(0.70)
	Engine.max_fps = 144
	if not await _capture(fixture, viewport, output_dir, "02_wreath_high_refresh", "wreath", "high_refresh"):
		_fail("wreath high-refresh capture failed", old_max_fps)
		return
	fixture.reward_state.update(0.70)
	Engine.max_fps = 48
	if not await _capture(fixture, viewport, output_dir, "03_burst_static_lod", "burst", "fps_cap"):
		_fail("burst static-LOD capture failed", old_max_fps)
		return
	var route_status: Dictionary = fixture.get_production_route_status()
	if (
		int(route_status.get("battle_scene_draw_count", 0)) < 3
		or int(route_status.get("battle_scene_input_event_count", 0)) < 4
		or not bool(route_status.get("approved_flame_texture_promoted", false))
		or str(route_status.get("success_fx_source", "")) != "approved_imagegen_v1"
		or str(route_status.get("success_fx_parent_name", "")) != str(fixture.owner.name)
	):
		_fail("production route did not reach the approved V4 host", old_max_fps)
		return
	fixture.dispose()
	viewport.queue_free()
	Engine.max_fps = old_max_fps
	LanguageSettings.set_test_locale_override("")
	await process_frame
	print("feedback13_v4_upgrade_success_flame_visual_qa: captures=3")
	print("feedback13_v4_upgrade_success_flame_visual_qa: production_drawer=true production_input=true")
	print("feedback13_v4_upgrade_success_flame_visual_qa: static_hud_captures=2 high_refresh_captures=1")
	print("feedback13_v4_upgrade_success_flame_visual_qa: bitmap_atlas=3x1 frames=3")
	print("feedback13_v4_upgrade_success_flame_visual_qa: approved_bitmap_promoted=true")
	print("feedback13_v4_upgrade_success_flame_visual_qa: ok")
	quit(0)


func _capture(
	fixture: Object,
	viewport: SubViewport,
	output_dir: String,
	name: String,
	expected_cut: String,
	expected_lod: String
) -> bool:
	var success_value: Variant = fixture.get_modal().get("upgrade_success", {})
	var success: Dictionary = success_value if success_value is Dictionary else {}
	if (
		str(success.get("cut", "")) != expected_cut
		or not bool(success.get("approved_flame_texture_promoted", false))
		or str(success.get("texture_piece_source", "")) != "approved_imagegen_v1"
	):
		return false
	fixture.owner.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	var status: Dictionary = (
		fixture.renderer_proxy.get_tower_reward_upgrade_success_fx_status()
	)
	var expected_roles: Array = {
		"ignition": ["lower_crescent"],
		"wreath": ["lower_crescent", "flame_crown"],
		"burst": ["flame_crown", "circular_impact"],
	}.get(expected_cut, [])
	if (
		str(status.get("cut", "")) != expected_cut
		or str(status.get("lod_reason", "")) != expected_lod
		or not bool(status.get("visible", false))
		or not bool(status.get("inside_tree", false))
		or not bool(status.get("approved_flame_texture_promoted", false))
		or str(status.get("texture_piece_source", "")) != "approved_imagegen_v1"
		or status.get("visible_piece_roles", []) != expected_roles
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
	print("feedback13_v4_capture: %s cut=%s lod=%s" % [
		output_path,
		expected_cut,
		expected_lod,
	])
	return true


func _fail(message: String, old_max_fps: int) -> void:
	Engine.max_fps = old_max_fps
	LanguageSettings.set_test_locale_override("")
	push_error(message)
	quit(1)

extends SceneTree

const Fixture := preload("res://tests/dual_catalyst_muhon_cost_fixture.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Conversion := preload("res://scripts/characters/perk_conversion_flags.gd")
const Locale := preload("res://scripts/core/language_settings.gd")
const Overlay := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const Icons := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const FlowRenderer := preload("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")
const VIEW_SIZE := Vector2i(2020, 1246)
const OUTPUT := "res://../docs/qa_evidence/dual_catalyst_muhon_cost_20260913"


class Canvas:
	extends Node2D
	var fixture: Object
	var training := false
	var renderer := FlowRenderer.new()
	func _draw() -> void:
		if training:
			renderer.draw_fullscreen_node_modal(self, fixture.flow, Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)))
		else:
			fixture.reward.draw(self, Vector2(VIEW_SIZE))


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless") or RenderingServer.get_rendering_device() == null:
		push_error("DC1 capture requires a real Vulkan window")
		quit(1)
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = VIEW_SIZE
	root.content_scale_size = Vector2i.ZERO
	Locale.set_test_locale_override("ko")
	Flags.debug_set_vertical_slice_enabled(true)
	Conversion.debug_set_enabled(true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	for owned: bool in [false, true]:
		var fixture := Fixture.new()
		fixture.setup(owned, 10)
		var overlay := Overlay.new()
		var icons := Icons.new()
		fixture.registry.instances["runtime_perk_overlay_renderer"] = overlay
		fixture.registry.instances["runtime_perk_icon_renderer"] = icons
		fixture.reward.set("_card_renderer", overlay)
		fixture.reward.set("_icon_renderer", icons)
		var choice: Dictionary = fixture.catalog.get_perk_data("item_luck")
		choice.merge({"id": "item_luck", "reward_pick_kind": "mugong", "reward_pick_cost": 2}, true)
		fixture.reward.choices.assign([choice])
		fixture.reward.spent_flags.assign([false])
		fixture.reward.active = true
		fixture.reward.animation_time = 1.0
		fixture.reward.set("_mode", "upgrade")
		fixture.reward.call("_prewarm_card_assets")
		var model: Dictionary = fixture.reward.call("_build_upgrade_modal_model", Vector2(VIEW_SIZE))
		if int(model.get("cost", -1)) != 3 - int(owned):
			push_error("DC1 upgrade capture quote mismatch")
			quit(1)
			return
		var canvas := Canvas.new()
		canvas.fixture = fixture
		root.add_child(canvas)
		if not await _capture(canvas, "upgrade_owned.png" if owned else "upgrade_unowned.png"):
			return
		canvas.queue_free()
		await process_frame
		if owned:
			fixture.flow.get("_run_state").set("_muhon", 0)
			fixture.configure_training()
			fixture.flow.call("_open_node_modal")
			var training_canvas := Canvas.new()
			training_canvas.fixture = fixture
			training_canvas.training = true
			root.add_child(training_canvas)
			if not await _capture(training_canvas, "training_owned_free.png"):
				return
			training_canvas.queue_free()
			await process_frame
	print("DC1 Vulkan captures=3 size=2020x1246 content_scale=DISABLED")
	print("dual_catalyst_muhon_cost_visual_qa: ok")
	quit(0)


func _capture(canvas: CanvasItem, filename: String) -> bool:
	canvas.queue_redraw()
	for _frame: int in range(8):
		await process_frame
	await RenderingServer.frame_post_draw
	var capture := root.get_texture().get_image()
	if capture == null or capture.is_empty() or capture.get_size() != VIEW_SIZE:
		push_error("DC1 capture size/content invalid")
		quit(1)
		return false
	var path := OUTPUT.path_join(filename)
	if capture.save_png(ProjectSettings.globalize_path(path)) != OK:
		push_error("DC1 capture write failed")
		quit(1)
		return false
	print("DC1_CAPTURE %s" % path)
	return true

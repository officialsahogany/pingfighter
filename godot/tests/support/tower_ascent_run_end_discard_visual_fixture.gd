extends "res://tests/support/tower_ascent_run_end_discard_fixture.gd"

const VIEW := Vector2i(2020, 1246)


class SettlementCanvas:
	extends Node2D
	var flow: Object
	var renderer := preload("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd").new()
	func _draw() -> void:
		if flow != null: renderer.call("_draw_run_settlement", self, flow)


func _run() -> void:
	_expect(DisplayServer.get_name() != "headless" and RenderingServer.get_current_rendering_driver_name() == "vulkan", "real windowed Vulkan")
	Flags.debug_set_vertical_slice_enabled(true)
	Language.set_test_locale_override("ko")
	root.size = VIEW
	root.content_scale_size = VIEW
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var original := root.get_node("TowerRunSaveCoordinator")
	root.remove_child(original)
	original.free()
	_service = AsyncFixture.Service.new()
	_service.name = "TowerRunSaveCoordinator"
	root.add_child(_service)
	var bundle := _open(Settlement.RESULT_DEFEAT, "visual_defeat")
	await _wait_clean()
	var canvas := SettlementCanvas.new()
	canvas.flow = bundle.flow
	canvas.position = Vector2((VIEW.x - 760) / 2.0, (VIEW.y - 750) / 2.0)
	bundle.owner.add_child(canvas)
	canvas.queue_redraw()
	await _capture("settlement_unconfirmed")
	_service.fail_next = true
	_confirm(bundle.flow)
	var deadline := Time.get_ticks_msec() + 10000
	while not bundle.flow.get("_settlement_discard").failed and Time.get_ticks_msec() < deadline: await process_frame
	_expect(bundle.flow.get("_settlement_discard").failed, "failure keeps settlement for retry")
	canvas.queue_redraw()
	await _capture("settlement_delete_failed")
	_confirm(bundle.flow)
	await _wait_clean()
	await process_frame
	_expect(_exits == 1 and not bool(_load("visual_defeat").found), "production settlement confirm discarded before exit")
	_close(bundle)
	var menu := await _menu()
	for _frame in range(20): await process_frame
	_expect(not menu.run_entry.has_save(), "post-discard menu has no save")
	_expect(menu.start_button.text != Language.translate("main_menu.continue"), "post-discard Continue absent")
	_expect(menu.touch_start_prompt.prompt_label.is_visible_in_tree() and menu.touch_start_prompt.prompt_label.text == Language.translate("main_menu.start_prompt"), "visible fresh-start label uses production copy")
	_expect(not menu.run_controls.new_button.visible, "no abandon-existing-run action")
	await _capture("post_discard_main_menu")
	await _close_menu(menu)
	print("S6_VULKAN_CHECKS assertions=%d failures=%s userdir=%s" % [_checks, JSON.stringify(_failures), OS.get_user_data_dir()])
	if _failures.is_empty(): print("S6_VULKAN_CHILD: ok")
	Flags.debug_clear_vertical_slice_override()
	Language.set_test_locale_override("")
	quit(0 if _failures.is_empty() else 1)


func _capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var path := OS.get_user_data_dir().path_join(label + ".png")
	_expect(frame != null and frame.get_size() == VIEW, "acceptance resolution: " + label)
	if frame != null:
		_expect(frame.save_png(path) == OK, "capture saved: " + label)
		print("S6_VULKAN_CAPTURE " + path)

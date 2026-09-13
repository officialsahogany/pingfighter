extends "res://tools/fb25_b_floor_ember_visual_qa.gd"

const Presentation := preload("res://scripts/hud/ember_round_presentation.gd")


func run() -> void:
	if DisplayServer.get_name().contains("headless") or RenderingServer.get_rendering_device() == null:
		push_error("B rev2 requires a real Vulkan framebuffer")
		quit(1)
		return
	Language.set_test_locale_override("ko")
	ThemeDB.fallback_font = load("res://assets/fonts/NanumSquareB.ttf")
	Pieces.prewarm()
	for path: String in [Paths.TOP_BAR_CHROME_TEXTURE_PATH, Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_FRAME_TEXTURE_PATH,
		Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_GLOW_TEXTURE_PATH, Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_DIGITS_TEXTURE_PATH]:
		Loader.load_texture(path)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(2020, 1246)
	output = ProjectSettings.globalize_path("res://../docs/qa_evidence/fb25_b_rev2_charge_visible_20260913")
	DirAccess.make_dir_recursive_absolute(output)
	var fixture := Fixture.new()
	fixture.prepare_visuals()
	var canvas := Fixture.SurfaceCanvas.new()
	canvas.fixture = fixture
	canvas.view_size = Vector2(2020, 1246)
	root.add_child(canvas)
	await process_frame
	for before: int in [7, 6, 1]:
		fixture.configure(2, before)
		fixture.base.run.reveal_floor(2)
		fixture.start_transition()
		var fade: Object = fixture.flow.get("_transition_fade_state")
		var charge_start: float = fade.get_ember_charge_start_sec()
		fixture.advance_until(charge_start + 0.60)
		await render(canvas)
		var model: Dictionary = fixture.flow.get_floor_ember_charge_visual_model()
		var label := "count%d_middle_row_only" % int(model.count)
		record(fixture, root.size, label, 0)
		expect(model.active and Presentation.get_floor_glow().active and not Row.last_player_layout.is_empty(), "visible charge " + label)
		expect(canvas.battle.get_floor_ember_charge_fx_host() == null, "E1 absent; production late HUD still renders " + label)
		var lit := root.get_texture().get_image()
		var row := Row.last_player_layout
		var roi := Rect2i(Row.build_side_bounds(row)).intersection(Rect2i(Vector2i.ZERO, root.size))
		Presentation.clear_floor_glow()
		await render(canvas)
		var unlit := root.get_texture().get_image()
		unlit.save_png(OS.get_environment("FB25_B_QA_RAW").path_join(label + "_glow_off.png"))
		var changed := 0
		var energy_on := 0.0
		var energy_off := 0.0
		for y in range(roi.position.y, roi.end.y):
			for x in range(roi.position.x, roi.end.x):
				var a := lit.get_pixel(x, y)
				var b := unlit.get_pixel(x, y)
				if a != b:
					changed += 1
					energy_on += a.r + a.g + a.b
					energy_off += b.r + b.g + b.b
		expect(changed > 100 and energy_on > energy_off * 1.03, "row-only glow changes and brightens actual pixels " + label)
		receipts.back()["glow_only_changed_pixels"] = changed
		receipts.back()["glow_only_rgb_ratio"] = energy_on / maxf(0.0001, energy_off)
		receipts.back()["e1_present"] = false
		receipts.back()["row_roi"] = box(Rect2(roi))
		print("FB25_B_REV2_PIXEL label=%s changed=%d rgb_ratio=%.4f" % [label, changed, energy_on / maxf(0.0001, energy_off)])
		fixture.flow.get("_floor_ember_charge").sample(0.60)
		lit.save_png(output.path_join(label + "_2020x1246.png"))
	var file := FileAccess.open(output.path_join("capture_receipts.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(receipts, "\t"))
	fixture.flow.get("_floor_ember_charge").clear()
	fixture.close()
	canvas.free()
	Language.set_test_locale_override("")
	for failure: String in failures:
		push_error(failure)
	print("fb25_b_rev2_charge_visible_qa: %s captures=%d failures=%s" % ["ok" if failures.is_empty() else "FAILED", receipts.size(), str(failures)])
	quit(0 if failures.is_empty() else 1)

extends SceneTree

const Catalog := preload("res://scripts/lingpet/guardian_skill_emblem_catalog.gd")
const Controller := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Rail := preload("res://scripts/stages/common/lingpet_rail_card.gd")
var _failures: Array[String] = []


class Board extends Node2D:
	var ids: Array = []
	var factor := 1.0
	var symbols_visible := true

	func plate_rect(index: int, dark: bool) -> Rect2:
		var cell := Vector2(55 + (index % 6) * 310, 130 + floori(float(index) / 6.0) * 290) * factor
		var size := Vector2(35, 46) if factor == 1.0 else Vector2(70, 92)
		return Rect2(cell + Vector2(55 if not dark else 185, 65) * factor, size)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(1920, 1080) * factor), Color("211d1b"))
		draw_string(ThemeDB.fallback_font, Vector2(40, 53) * factor,
			"Guardian skill emblems | imported CanvasTexture | actual HUD size", HORIZONTAL_ALIGNMENT_LEFT,
			-1, int(28 * factor), Color("eee4cd"))
		for i in range(ids.size()):
			var key := str(ids[i])
			var origin := Vector2(55 + (i % 6) * 310, 130 + floori(float(i) / 6.0) * 290) * factor
			draw_rect(Rect2(origin, Vector2(132, 188) * factor), Color("b08254"))
			draw_rect(Rect2(origin + Vector2(132, 0) * factor, Vector2(132, 188) * factor), Color("101418"))
			for dark in [false, true]:
				var rect := plate_rect(i, dark)
				draw_texture_rect(Catalog.peek_plate(), rect, false)
				var symbol := Catalog.peek_emblem(key)
				if symbols_visible and symbol != null:
					var alpha_rect := Catalog.get_symbol_alpha_rect(key)
					var scale_xy := rect.size / Catalog.peek_plate().get_size()
					var inner := Catalog.get_plate_inner_rect()
					var window := Rect2(rect.position + inner.position * scale_xy, inner.size * scale_xy)
					var ratio := minf(window.size.x * 0.96 / alpha_rect.size.x, window.size.y * 0.96 / alpha_rect.size.y)
					var extent := alpha_rect.size * ratio
					draw_texture_rect_region(symbol, Rect2(window.get_center() - extent * 0.5, extent), alpha_rect)
			draw_string(ThemeDB.fallback_font, origin + Vector2(0, 218) * factor, key,
				HORIZONTAL_ALIGNMENT_LEFT, -1, int(16 * factor), Color("eee4cd"))
		var fallback := Catalog.peek_emblem("__unknown_emblem__")
		if fallback != null:
			draw_texture_rect(fallback, Rect2(Vector2(1820, 985) * factor, Vector2(35, 46) * factor), false)
		draw_string(ThemeDB.fallback_font, Vector2(40, 1040) * factor,
			"Isolated catalog validation. Guardian gauge connection is a separate integration step.",
			HORIZONTAL_ALIGNMENT_LEFT, -1, int(18 * factor), Color("c8bfae"))


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless") or RenderingServer.get_rendering_device() == null:
		push_error("Emblem QA requires a windowed Vulkan device")
		quit(1)
		return
	var output := OS.get_environment("GUARDIAN_EMBLEM_QA_OUTPUT")
	if output.is_empty():
		output = "res://.godot/codex_captures/guardian_skill_emblems"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var ids := Catalog.get_symbol_ids()
	var controller := Controller.new()
	# Exercise the production loading dispatch, including its existing card,
	# socket and tray owners, before any symbol is consumed by drawing.
	for stage in [1]:
		var deadline := Time.get_ticks_msec() + 60000
		var complete := false
		while not complete and Time.get_ticks_msec() < deadline:
			complete = controller._run_stage_runtime_prewarm_step(null, Callable(), stage, 11)
			await process_frame
		if not complete:
			_failures.append("production stage prewarm timeout: %d" % stage)
	controller = null
	if Catalog.peek_plate() == null or int(Catalog.get_prewarm_debug_snapshot()["materializations"]) != 26:
		push_error("Emblem QA did not finish loading all imported assets")
		quit(1)
		return
	var warm_snapshot := Catalog.get_prewarm_debug_snapshot()
	var captures: Array[String] = []
	var visible_samples := 0
	for factor in [1.0, 2.0]:
		for page in range(2):
			var viewport := SubViewport.new()
			viewport.size = Vector2i(1920, 1080) * int(factor)
			viewport.disable_3d = true
			viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(viewport)
			var board := Board.new()
			board.ids = ids.slice(page * 18, page * 18 + 18)
			board.factor = factor
			viewport.add_child(board)
			var display := TextureRect.new()
			display.texture = viewport.get_texture()
			display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			root.add_child(display)
			await process_frame
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var image := viewport.get_texture().get_image()
			var filename := "emblems_%dx%d_page_%d.png" % [viewport.size.x, viewport.size.y, page + 1]
			if image.save_png(output.path_join(filename)) != OK:
				_failures.append("capture write: " + filename)
			captures.append(filename)
			board.symbols_visible = false
			board.queue_redraw()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var plate_only := viewport.get_texture().get_image()
			for i in range(board.ids.size()):
				for dark in [false, true]:
					var rect := board.plate_rect(i, dark)
					var different := 0
					for y in range(int(rect.position.y), int(rect.end.y)):
						for x in range(int(rect.position.x), int(rect.end.x)):
							var delta := image.get_pixel(x, y) - plate_only.get_pixel(x, y)
							if maxf(absf(delta.r), maxf(absf(delta.g), absf(delta.b))) > 0.02:
								different += 1
					if different == 0:
						_failures.append("blank symbol render: " + str(board.ids[i]))
					else:
						visible_samples += 1
			display.queue_free()
			viewport.queue_free()
			await process_frame
	if Catalog.get_prewarm_debug_snapshot() != warm_snapshot:
		_failures.append("rendering performed loader work")
	var result := {"captures": captures, "visible_symbol_samples": visible_samples,
		"expected_samples": 100, "draw_loader_work": 0, "snapshot": warm_snapshot,
		"failures": _failures, "prewarm_owner": "battle_boot_resource_prewarm_controller step 11, stage 1 prepares all 25 guardian IDs",
		"scope": "windowed Vulkan catalog proof, gauge not connected"}
	var file := FileAccess.open(output.path_join("visual_qa.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "\t") + "\n")
	file.close()
	if _failures.is_empty() and visible_samples == 100:
		print("guardian_skill_emblem_visual_qa: ok")
		_finish.call_deferred(0)
	else:
		for failure in _failures:
			push_error(failure)
		_finish.call_deferred(1)


func _finish(exit_code: int) -> void:
	# Unwind capture locals before retiring workers and queued viewport resources.
	for _frame in range(4):
		Rail.clear_caches()
		Loader.clear_caches()
		await process_frame
		await RenderingServer.frame_post_draw
	quit.call_deferred(exit_code)

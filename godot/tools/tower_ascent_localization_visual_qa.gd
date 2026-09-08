extends SceneTree

const LS := preload("res://scripts/core/language_settings.gd")
const NODE_TEXT := preload("res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd")
const NODE_STATE := preload("res://scripts/tower_ascent/tower_ascent_node_modal_state.gd")
const SETTLEMENT_STATE := preload("res://scripts/tower_ascent/tower_ascent_settlement_state.gd")
const RENDERER := preload("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")
const FLOW := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const FLAGS := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const GAME_SIZE := Vector2i(2020, 1246)


class SurfaceFlow:
	extends RefCounted
	var phase := "NODE_MODAL"
	var kind := "fallen_monk"
	var node := NODE_STATE.new()
	var settlement := SETTLEMENT_STATE.new()
	func is_active() -> bool:
		return true
	func get_phase_name() -> String:
		return phase
	func get_node_modal_kind() -> String:
		return kind
	func get_node_modal_view_model(size: Vector2 = Vector2(GAME_SIZE)) -> Dictionary:
		return node.build_view_model(size)
	func get_settlement_view_model() -> Dictionary:
		return settlement.build_view_model()


class CaptureCanvas:
	extends Node2D
	var renderer := RENDERER.new()
	var flow: Object
	var surface := "node"
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(GAME_SIZE)), Color("18171c"))
		if surface == "map":
			renderer.draw_fullscreen_map(self, flow, Rect2(Vector2.ZERO, Vector2(GAME_SIZE)))
		elif surface == "node":
			renderer.draw_fullscreen_node_modal(self, flow, Rect2(Vector2.ZERO, Vector2(GAME_SIZE)))
		else:
			var scale_factor := float(GAME_SIZE.y) / 750.0
			draw_set_transform(Vector2((float(GAME_SIZE.x) - 760.0 * scale_factor) * 0.5, 0.0), 0.0, Vector2.ONE * scale_factor)
			renderer.draw(self, flow)
			draw_set_transform(Vector2.ZERO)


func _init() -> void:
	root.unfocusable = true
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless") or RenderingServer.get_rendering_device() == null:
		_fail("a windowed Vulkan renderer is required")
		return
	var output_dir := OS.get_environment("LOCALIZATION_QA_OUTPUT_DIR")
	if output_dir.is_empty() or DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("a writable unique output directory is required")
		return
	FLAGS.debug_set_vertical_slice_enabled(true)
	root.size = Vector2i(1280, 800)
	var viewport := SubViewport.new()
	viewport.size = GAME_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := CaptureCanvas.new()
	var count := 0
	var models: Dictionary = {}
	var map := FLOW.new()
	if not map.begin_vertical_slice(null, Callable(), {"run_id": "localization-qa", "map_seed": 83521}):
		_fail("map fixture failed")
		return
	var requested_locale := OS.get_environment("LOCALIZATION_QA_LOCALE")
	var locales: Array = [requested_locale] if requested_locale in LS.SUPPORTED_LANGUAGES else LS.SUPPORTED_LANGUAGES
	for locale: String in locales:
		LS.set_test_locale_override(locale)
		canvas.flow = map
		canvas.surface = "map"
		if not await _capture(canvas, viewport, output_dir.path_join(locale + "_map.png")):
			return
		count += 1
		var node := SurfaceFlow.new()
		node.node.open("localization-qa", "fallen_monk", {"gold": 91, "muhon": 12, "chance_gems": 2}, [
			{"id": "learn", "label": NODE_TEXT.text(NODE_TEXT.KEY_MONK_ACQUIRE_OPTION, {"name": "[QA]"}), "enabled": true},
			{"id": "swap", "label": NODE_TEXT.text(NODE_TEXT.KEY_MONK_SWAP_OPTION, {"old_name": "[A]", "new_name": "[B]"}), "enabled": false, "unavailable_reason": NODE_TEXT.text(NODE_TEXT.KEY_INSUFFICIENT_MUHON, {"required": 120, "shortfall": 108})}
		])
		canvas.flow = node
		canvas.surface = "node"
		if not await _capture(canvas, viewport, output_dir.path_join(locale + "_node.png")):
			return
		count += 1
		var lost := SETTLEMENT_STATE.build_lost_build_summary(
			{"muhon": 17, "gold": 231},
			{"mugong": ["fixture"], "chosik": ["fixture"], "active_items": ["fixture"], "mythic": {"fixture": 1}},
			{"active_guardian": {"pet_id": "fixture"}}
		)
		var income := SETTLEMENT_STATE.build_persistent_income(
			{"highest_floor": 12, "clear_count": 3, "undefeated_true_ending_medal": true}, []
		)
		node.phase = "RUN_SETTLEMENT"
		node.settlement.open(SETTLEMENT_STATE.RESULT_TRUE_ENDING, "localization-qa", 12, lost, income)
		canvas.surface = "settlement"
		models[locale] = node.settlement.build_view_model()
		if not await _capture(canvas, viewport, output_dir.path_join(locale + "_settlement.png")):
			return
		count += 1
	var model_file := FileAccess.open(output_dir.path_join(requested_locale + "_settlement_models.json"), FileAccess.WRITE)
	model_file.store_string(JSON.stringify(models, "\t"))
	model_file.close()
	LS.set_test_locale_override("")
	FLAGS.debug_clear_vertical_slice_override()
	canvas.flow = null
	canvas.free()
	viewport.queue_free()
	await process_frame
	print("tower_ascent_localization_visual_qa: ok captures=%d resolution=%dx%d" % [count, GAME_SIZE.x, GAME_SIZE.y])
	quit(0)


func _capture(canvas: CanvasItem, viewport: SubViewport, path: String) -> bool:
	# Each surface owns any retained renderer children it creates. Reusing the
	# node canvas for the map would also retain its presentation overlays.
	var capture_canvas := CaptureCanvas.new()
	capture_canvas.flow = canvas.flow
	capture_canvas.surface = canvas.surface
	viewport.add_child(capture_canvas)
	capture_canvas.queue_redraw()
	for _frame in range(8):
		capture_canvas.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	var capture := viewport.get_texture().get_image()
	if capture == null or capture.is_empty() or capture.get_size() != GAME_SIZE or capture.save_png(path) != OK:
		_fail("capture failed: " + path)
		return false
	print("localization_capture: " + path)
	capture_canvas.queue_free()
	await process_frame
	return true


func _fail(message: String) -> void:
	LS.set_test_locale_override("")
	FLAGS.debug_clear_vertical_slice_override()
	push_error(message)
	quit(1)

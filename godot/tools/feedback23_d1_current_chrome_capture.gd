extends SceneTree

# Art-direction evidence only. Production renderers and assets remain unchanged.
const EffectRenderer := preload("res://scripts/items/active_item_effect_renderer.gd")
const GaugeRenderer := preload("res://scripts/items/active_item_timer_gauge_renderer.gd")
const TimerStack := preload("res://scripts/hud/horizontal_timer_gauge_stack.gd")
const RenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const FIELD_SIZE := Vector2(760.0, 750.0)

class CaptureCanvas:
	extends Node2D
	var owner_renderer: Object = EffectRenderer.new()
	var stack: Object = TimerStack.new()
	var chrome: Texture2D
	var use_chrome := true
	var view_size := Vector2i(760, 750)
	var field_offset := Vector2.ZERO
	var production_draws := 0

	func prewarm() -> bool:
		owner_renderer._timer_gauge_renderer.prewarm_assets()
		owner_renderer._heupinjin_renderer.prewarm_assets()
		owner_renderer._geumgang_barrier_renderer.prewarm_assets()
		chrome = owner_renderer._timer_gauge_renderer.duration_gauge_frame_texture
		return (
			chrome != null
			and owner_renderer._timer_gauge_renderer.magnet_field_icon_texture != null
			and owner_renderer._timer_gauge_renderer.holy_barrier_icon_texture != null
		)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(view_size)), Color("151a1f"))
		draw_rect(Rect2(field_offset, FIELD_SIZE), Color("241e19"))
		draw_set_transform(field_offset)
		owner_renderer._timer_gauge_renderer.duration_gauge_frame_texture = chrome if use_chrome else null
		stack.reset()
		stack.begin_frame()
		var magnet := {
			"active": true, "timer_frames": 360.0, "initial_timer_frames": 480.0,
			"player_center": Vector2(380.0, 688.0), "field_phase": 3.8,
		}
		var barrier := {
			"active": true, "timer_frames": 600.0, "initial_timer_frames": 1200.0,
			"width": 760.0, "barrier_y": 725.0, "barrier_height": 20.0,
			"glow_phase": 1.1,
		}
		owner_renderer.draw_field_effects(
			self, [], [], [], {}, magnet, [], barrier, [], {}, {}, {}, {},
			{}, [], Vector2.ZERO, stack
		)
		stack.end_frame()
		production_draws += 1
		draw_set_transform(Vector2.ZERO)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless") or RenderingServer.get_current_rendering_method() != "mobile":
		push_error("FB23_D1 requires windowed mobile/Vulkan")
		quit(1)
		return
	var output_dir := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.trim_prefix("--output-dir=")
	if output_dir.is_empty() or DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		push_error("FB23_D1 output directory missing")
		quit(1)
		return
	var canvas := CaptureCanvas.new()
	if not canvas.prewarm():
		push_error("FB23_D1 real chrome/icons missing")
		canvas.free()
		quit(1)
		return
	root.add_child(canvas)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	var old_max_fps := Engine.max_fps
	var captures: Array[Dictionary] = []
	var ok := true
	for view_size: Vector2i in [Vector2i(760, 750), Vector2i(2020, 1246)]:
		root.size = view_size
		canvas.view_size = view_size
		canvas.field_offset = (Vector2(view_size) - FIELD_SIZE) * 0.5
		var positive: Image = null
		for mode: String in ["v1", "removed", "static_lod"]:
			canvas.use_chrome = mode != "removed"
			Engine.max_fps = 48 if mode == "static_lod" else 90
			RenderQuality.reset_cache_for_test()
			var draws_before := canvas.production_draws
			canvas.queue_redraw()
			for _frame in range(5):
				await process_frame
			await RenderingServer.frame_post_draw
			var pixels := root.get_texture().get_image()
			var name := "d1_%s_%dx%d.png" % [mode, view_size.x, view_size.y]
			var saved := pixels != null and pixels.get_size() == view_size and pixels.save_png(output_dir.path_join(name)) == OK
			var rows_ok: bool = canvas.stack.get_index("magnet_field") == 0 and canvas.stack.get_index("holy_barrier") == 2
			var invoked := canvas.production_draws > draws_before
			var static_lod := RenderQuality.is_fps_cap_lod_active()
			ok = ok and saved and rows_ok and invoked and static_lod == (mode == "static_lod")
			var chrome_delta := 0
			if mode == "v1":
				positive = pixels
			elif mode == "removed" and pixels != null and positive != null:
				chrome_delta = _chrome_delta(positive, pixels, canvas.field_offset)
				ok = ok and chrome_delta > 180
				print("FB23_D1 removed_chrome_pixel_counterproof delta=", chrome_delta, " threshold=180")
			captures.append({
				"file": name, "size": [view_size.x, view_size.y], "saved": saved,
				"production_draws": canvas.production_draws - draws_before,
				"magnet_row": canvas.stack.get_index("magnet_field"),
				"barrier_row": canvas.stack.get_index("holy_barrier"),
				"static_lod": static_lod, "chrome": canvas.use_chrome, "chrome_delta": chrome_delta,
			})
	Engine.max_fps = old_max_fps
	RenderQuality.reset_cache_for_test()
	var report := FileAccess.open(output_dir.path_join("capture_receipts.json"), FileAccess.WRITE)
	if report != null:
		report.store_string(JSON.stringify({"ok": ok, "captures": captures, "owner": "active_item_effect_renderer->active_item_timer_gauge_renderer", "fixture": "fixed active contexts; production field and gauge renderers, real icons; not a whole battle"}, "\t"))
	else:
		ok = false
	canvas.queue_free()
	await process_frame
	print("FB23_D1 captures=6 owner=active_item_effect_renderer->active_item_timer_gauge_renderer")
	print("FB23_D1_CURRENT_CHROME_OK" if ok else "FB23_D1_CURRENT_CHROME_FAILED")
	quit(0 if ok else 1)


func _chrome_delta(first: Image, second: Image, offset: Vector2) -> int:
	var changed := 0
	for row in [0, 2]:
		var frame := Rect2(Vector2(
			GaugeRenderer.FIELD_WIDTH - GaugeRenderer.LONG_BOOST_TIMER_BAR_SIZE.x - GaugeRenderer.LONG_BOOST_TIMER_BAR_MARGIN.x,
			GaugeRenderer.FIELD_HEIGHT - GaugeRenderer.LONG_BOOST_TIMER_BAR_MARGIN.y - float(row) * GaugeRenderer.LONG_BOOST_TIMER_STACK_SPACING
		), GaugeRenderer.LONG_BOOST_TIMER_BAR_SIZE)
		var layout := GaugeRenderer.get_duration_gauge_chrome_layout(frame)
		var bounds: Rect2 = layout.get("bounds", Rect2())
		var icon_center: Vector2 = layout.get("icon_center", Vector2.ZERO)
		for y in range(int(bounds.position.y), int(ceil(bounds.end.y))):
			for x in range(int(bounds.position.x), int(ceil(bounds.end.x))):
				var point := Vector2(float(x), float(y))
				if frame.grow(1.0).has_point(point) or point.distance_to(icon_center) < 15.0:
					continue
				var pixel := Vector2i(point + offset)
				var a := first.get_pixelv(pixel)
				var b := second.get_pixelv(pixel)
				if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.14:
					changed += 1
	return changed

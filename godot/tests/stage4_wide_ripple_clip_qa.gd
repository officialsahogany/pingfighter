extends SceneTree

const Builder := preload("res://scripts/stages/stage4/stage4_ponk_fx_context_builder.gd")
const Illusion := preload("res://scripts/stages/stage4/stage4_ponk_illusion_state.gd")
const Host := preload("res://scripts/stages/stage4/stage4_ponk_illusion_ripple_fx_host.gd")

class Checker extends Node2D:
	# 0 = checker, 1 = vertical stripes, 2 = horizontal stripes.
	var pattern := 0
	func _draw() -> void:
		if pattern != 0:
			draw_rect(Rect2(0, 0, 2020, 1246), Color.BLACK)
			for i in range(80, 2020 if pattern == 1 else 1246, 160):
				draw_rect(Rect2(i - 3, 0, 6, 1246) if pattern == 1 else Rect2(0, i - 3, 2020, 6), Color.WHITE)
			return
		for y in range(0, 1246, 24):
			for x in range(0, 2020, 24):
				draw_rect(Rect2(x, y, 24, 24), Color("eb287f") if (x / 24 + y / 24) % 2 else Color("1780b9"))

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var view := Vector2i(1920, 1080)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view="):
			var parts := arg.trim_prefix("--view=").split("x")
			view = Vector2i(int(parts[0]), int(parts[1]))
	root.size = view
	root.content_scale_size = Vector2i(2020, 1246)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	var canvas := Checker.new()
	root.add_child(canvas)
	var host := Host.new()
	canvas.add_child(host)
	await process_frame
	host.set_active(false)
	await RenderingServer.frame_post_draw
	var baseline := root.get_texture().get_image()
	var state := Illusion.new()
	state.force_activate()
	state.illusion_timer_frames = 270.0
	var context := {"width": 1334.0, "height": 750.0, "render_scale": 1.0,
		"game_size": Vector2(1334, 750), "game_offset": Vector2(343, 248)}
	var fx := Builder.new().build_illusion(context, state, 1.25, canvas)
	var transform := root.get_final_transform() * canvas.get_canvas_transform()
	var expected: Rect2 = transform * fx.clip_rect_canvas
	var output := "res://.godot/pw9_stage4/clip"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var rows: Array = []
	var passed := RenderingServer.get_rendering_device() != null
	for enabled in [false, true]:
		var probe := fx.duplicate()
		if not enabled:
			probe.clip_rect_canvas = Rect2()
		host.sync_state(probe, true)
		host.set_process(false)
		await process_frame
		await RenderingServer.frame_post_draw
		var pixels := root.get_texture().get_image()
		pixels.save_png(ProjectSettings.globalize_path(output.path_join("%dx%d_%s.png" % [view.x, view.y, "on" if enabled else "off"])))
		var outside := 0
		var inside := 0
		for y in range(0, view.y, 2):
			for x in range(0, view.x, 2):
				var a := baseline.get_pixel(x, y)
				var b := pixels.get_pixel(x, y)
				var changed := absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.025
				if not changed:
					continue
				if expected.grow(-2).has_point(Vector2(x, y)):
					inside += 1
				elif not expected.grow(2).has_point(Vector2(x, y)):
					outside += 1
		rows.append({"clip": enabled, "outside_changed_samples": outside, "inside_changed_samples": inside,
			"expected_pixels": str(expected), "host": host.get_debug_status()})
		passed = passed and inside > 1000 and (outside == 0 if enabled else outside > 1000)
		if enabled:
			passed = passed and host.get_debug_status().clip_rect_px.is_equal_approx(expected)
			passed = passed and not expected.is_equal_approx(fx.clip_rect_canvas)
	# Warp strength parity: inside the clip, the legacy (unclipped) and wide
	# paths must shift stripes equally. A framebuffer-px divisor on the wide path
	# made its shift 1 / stretch of legacy (58% at 4K).
	var px_scale := transform.get_scale()
	var region := expected.grow(-ceilf(50.0 * maxf(px_scale.x, px_scale.y)) - 2.0)
	for pattern in [1, 2]:
		canvas.pattern = pattern
		canvas.queue_redraw()
		host.set_active(false)
		await process_frame
		await RenderingServer.frame_post_draw
		var still := root.get_texture().get_image()
		var shifts: Array[float] = []
		for enabled in [false, true]:
			var probe := fx.duplicate()
			probe.merge({"strength": 1.0, "hue_wave_amp": 0.0, "saturation_boost": 0.0, "chroma_offset_px": 0.0}, true)
			if not enabled:
				probe.clip_rect_canvas = Rect2()
			host.sync_state(probe, true)
			host.set_process(false)
			await process_frame
			await RenderingServer.frame_post_draw
			var half_window := int(80.0 * (px_scale.x if pattern == 1 else px_scale.y)) - 2
			shifts.append(_mean_stripe_shift(still, root.get_texture().get_image(), region, pattern == 1, half_window))
		var ratio := shifts[1] / maxf(0.001, shifts[0])
		rows.append({"warp_axis": "x" if pattern == 1 else "y", "legacy_mean_shift_px": shifts[0],
			"wide_mean_shift_px": shifts[1], "wide_over_legacy": ratio, "px_scale": str(px_scale)})
		passed = passed and shifts[0] > 4.0 and absf(ratio - 1.0) < 0.03
	var file := FileAccess.open(output.path_join("%dx%d.json" % [view.x, view.y]), FileAccess.WRITE)
	file.store_string(JSON.stringify(rows, "\t"))
	print("PW9_STAGE4_CLIP ", JSON.stringify(rows))
	host.tear_down()
	canvas.queue_free()
	await process_frame
	if passed:
		print("stage4_wide_ripple_clip_qa: ok")
	else:
		push_error("Stage 4 clip failed pixel, non-unit framebuffer conversion, or warp parity proof")
	quit(0 if passed else 1)

# Mean |stripe shift| in framebuffer px inside region: x shift of vertical
# stripes, or y shift of horizontal ones, measured as intensity centroids.
func _mean_stripe_shift(still: Image, warped: Image, region: Rect2, vertical: bool, half_window: int) -> float:
	var axis_end := still.get_width() if vertical else still.get_height()
	var middle := int(region.get_center().y if vertical else region.get_center().x)
	var centers: Array[int] = []
	var run_start := -1
	for i in range(axis_end):
		var lit := (still.get_pixel(i, middle) if vertical else still.get_pixel(middle, i)).r > 0.5
		if lit and run_start < 0:
			run_start = i
		elif not lit and run_start >= 0:
			centers.append((run_start + i - 1) >> 1)
			run_start = -1
	var low := region.position.x if vertical else region.position.y
	var high := region.end.x if vertical else region.end.y
	var total := 0.0
	var count := 0
	for across in range(int(region.position.y if vertical else region.position.x), int(region.end.y if vertical else region.end.x), 12):
		for center in centers:
			if center - half_window < low or center + half_window > high:
				continue
			var mass := 0.0
			var moment := 0.0
			for i in range(center - half_window, center + half_window + 1):
				var value := (warped.get_pixel(i, across) if vertical else warped.get_pixel(across, i)).r
				mass += value
				moment += value * i
			if mass > 0.5:
				total += absf(moment / mass - center)
				count += 1
	return total / maxf(1.0, count)

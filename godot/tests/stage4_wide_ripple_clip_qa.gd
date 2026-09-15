extends SceneTree

const Builder := preload("res://scripts/stages/stage4/stage4_ponk_fx_context_builder.gd")
const Illusion := preload("res://scripts/stages/stage4/stage4_ponk_illusion_state.gd")
const Host := preload("res://scripts/stages/stage4/stage4_ponk_illusion_ripple_fx_host.gd")

class Checker extends Node2D:
	func _draw() -> void:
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
	var file := FileAccess.open(output.path_join("%dx%d.json" % [view.x, view.y]), FileAccess.WRITE)
	file.store_string(JSON.stringify(rows, "\t"))
	print("PW9_STAGE4_CLIP ", JSON.stringify(rows))
	host.tear_down()
	canvas.queue_free()
	await process_frame
	if passed:
		print("stage4_wide_ripple_clip_qa: ok")
	else:
		push_error("Stage 4 clip failed pixel or non-unit framebuffer conversion proof")
	quit(0 if passed else 1)

extends SceneTree

const Renderer := preload("res://scripts/stages/stage6/stage6_tetriser_playfield_renderer.gd")
var _view := Vector2i(1920, 1080)
var _failures: Array[String] = []

class Canvas extends Node2D:
	var renderer: RefCounted
	var context: Dictionary
	func _draw() -> void:
		draw_rect(get_viewport_rect(), Color(0.01, 0.02, 0.04))
		draw_set_transform(context.game_offset, 0, Vector2.ONE * context.render_scale)
		renderer.draw(self, context, Vector2.ZERO)
		draw_set_transform(Vector2.ZERO)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	if RenderingServer.get_rendering_device() == null:
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view="):
			var parts := arg.trim_prefix("--view=").split("x")
			_view = Vector2i(int(parts[0]), int(parts[1]))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = _view
	var render_scale := minf((_view.x - 128.0) / 1334.0, (_view.y - 128.0) / 750.0)
	var field_size := Vector2(1334, 750) * render_scale
	var field := Rect2((Vector2(_view) - field_size) * 0.5, field_size)
	var canvas := Canvas.new()
	canvas.renderer = Renderer.new()
	canvas.renderer.prewarm_assets()
	canvas.context = {"width": 1334.0, "height": 750.0, "game_offset": field.position,
		"game_size": field.size, "render_scale": render_scale,
		"boss_pos": Vector2(1264, 335), "boss_paddle_size": Vector2(100, 40)}
	root.add_child(canvas)
	var baseline := await _frame(canvas)
	var directory := "res://.godot/pw9_stage6/clip"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	var rows: Array = []
	for channel in ["beam", "crystal"]:
		if channel == "beam":
			canvas.context.stage6_tetriser_laser = {"state": "firing", "progress": 0.1, "target": Vector2(1434, 500)}
		else:
			canvas.context.erase("stage6_tetriser_laser")
			canvas.renderer.clear_transient_canvas_items()
			var blocks: Array = []
			for index in range(24):
				var angle := TAU * index / 24.0
				blocks.append({"position": Vector2(1314, 375) + Vector2(cos(angle), sin(angle)) * 165,
					"size": 16.0, "alpha": 1.0, "color": Color(0.3, 0.9, 1.0), "active": true})
			canvas.context.merge({"stage6_tetriser_crystal_shield_blocks": blocks,
				"stage6_tetriser_crystal_shield_center": Vector2(1314, 375),
				"stage6_tetriser_crystal_shield_radius": 165.0,
				"stage6_tetriser_crystal_shield_progress": 1.0}, true)
		var clipped := await _frame(canvas)
		var host: Control = canvas.renderer.get("_" + channel + "_fx_host")
		var metrics := _measure(baseline, clipped, field, render_scale)
		_expect(is_instance_valid(host) and host.visible and host.clip_contents, channel + " actual host visible")
		_expect(metrics.outside == 0 and metrics.extension > 100, channel + " zero leakage and lit new right region")
		clipped.save_png(directory.path_join("%s_%dx%d_clipped.png" % [channel, _view.x, _view.y]))
		# Negative pixel control: the identical host must leak when clipping is disabled.
		host.clip_contents = false
		var unbounded := await _frame(canvas)
		var control := _measure(baseline, unbounded, field, render_scale)
		_expect(control.outside > 100, channel + " unclipped control detects escaped pixels")
		host.clip_contents = true
		var restored := _measure(baseline, await _frame(canvas), field, render_scale)
		_expect(restored.outside == 0, channel + " clip restored")
		rows.append({"channel": channel, "clipped": metrics, "unclipped": control, "restored": restored})
		print("PW9_STAGE6_PIXEL_CLIP ", JSON.stringify(rows[-1]))
		canvas.renderer.clear_transient_canvas_items()
	var file := FileAccess.open(directory.path_join("%dx%d.json" % [_view.x, _view.y]), FileAccess.WRITE)
	file.store_string(JSON.stringify({"view": [_view.x, _view.y], "field": str(field), "cases": rows}, "\t"))
	canvas.queue_free()
	await process_frame
	if _failures.is_empty():
		print("stage6_wide_fx_clip_qa: ok")
	else:
		for failure in _failures:
			push_error(failure)
	quit(0 if _failures.is_empty() else 1)

func _frame(canvas: Node2D) -> Image:
	for frame in range(8):
		canvas.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _measure(baseline: Image, image: Image, field: Rect2, render_scale: float) -> Dictionary:
	var outside := 0
	var extension := 0
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var a := baseline.get_pixel(x, y)
			var b := image.get_pixel(x, y)
			if maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))) < 0.03:
				continue
			var point := Vector2(x + 0.5, y + 0.5)
			if not field.grow(1.0).has_point(point):
				outside += 1
			elif x > field.position.x + 760.0 * render_scale:
				extension += 1
	return {"outside": outside, "extension": extension}

func _expect(value: bool, message: String) -> void:
	if not value:
		_failures.append(message)

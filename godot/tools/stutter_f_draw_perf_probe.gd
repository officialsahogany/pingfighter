extends SceneTree

const SAMPLE_FRAMES := 120
const WARM_FRAMES := 12
var _canvas: DrawCanvas = null


class StaticStage2:
	extends "res://scripts/stages/stage2/stage2_playfield_renderer.gd"
	func _tick_delta() -> float:
		return 0.0


class StaticStage3:
	extends "res://scripts/stages/stage3/stage3_playfield_renderer.gd"
	func _tick_delta() -> float:
		return 0.0


class DrawCanvas:
	extends Node2D
	var renderer: Object = null
	var context: Dictionary = {}
	var samples := PackedInt64Array()
	var capturing := false
	func _draw() -> void:
		if renderer == null:
			return
		var started := Time.get_ticks_usec()
		renderer.draw(self, context, Vector2.ZERO)
		if capturing:
			samples.append(Time.get_ticks_usec() - started)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if not await preload("res://tools/stutter_f_probe_priority.gd").wait_for_wrapper(self):
		_fail("wrapper priority verification missing")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("real Vulkan renderer required")
		return
	if not FileAccess.file_exists("res://scripts/stages/common/ellipse_fill_drawer.gd"):
		_fail("ellipse experiment is retired; use preserved codex/stutter-f-ellipse-experiment-20260906 branch")
		return
	var output_dir := OS.get_environment("STUTTER_F_PROBE_OUTPUT")
	if output_dir.is_empty():
		_fail("isolated F wrapper output required")
		return
	OS.set_environment("STUTTER_F_DRAW_QA", "1")
	root.size = Vector2i(760, 750)
	root.content_scale_size = Vector2i(760, 750)
	root.content_scale_factor = 1.0
	await process_frame
	if root.get_visible_rect().size != Vector2(760, 750):
		_fail("logical playfield must also be 760x750")
		return
	_canvas = DrawCanvas.new()
	root.add_child(_canvas)
	var results: Array[Dictionary] = []
	for stage in [2, 3]:
		for cap in [72, 90, 144]:
			Engine.max_fps = cap
			for pose in range(3):
				var renderer: Object = StaticStage2.new() if stage == 2 else StaticStage3.new()
				renderer.prewarm_assets()
				renderer.set("time_sec", 3.45 + float(pose))
				_canvas.renderer = renderer
				_canvas.context = {
					"width": 760.0, "height": 750.0, "selected_character_type": "smasher",
					"current_stage": stage, "boss_pos": Vector2(330, 30),
					"boss_paddle_size": Vector2(100, 40), "stage3_emotional_phase": pose,
					"stage3_kuromi_petrified": pose == 1, "stage3_kuromi_awakened": pose == 2,
				}
				_canvas.capturing = false
				for _frame in range(WARM_FRAMES):
					await _render_frame()
				_canvas.samples.clear()
				_canvas.capturing = true
				for _frame in range(SAMPLE_FRAMES):
					await _render_frame()
				_canvas.capturing = false
				var capture := root.get_texture().get_image()
				var name := "s%d_cap%d_pose%d" % [stage, cap, pose]
				if capture == null or capture.get_size() != Vector2i(760, 750):
					_fail("capture missing or wrong resolution:" + name)
					return
				if capture.save_png(output_dir.path_join(name + ".png")) != OK:
					_fail("capture write failed:" + name)
					return
				var costs := _canvas.samples.duplicate()
				costs.sort()
				var fill: Object = renderer.get("_ellipse_fill_drawer")
				var triangle_calls := int(fill.get("triangle_draw_calls"))
				var polygon_calls := int(fill.get("polygon_draw_calls"))
				if costs.size() != SAMPLE_FRAMES or triangle_calls + polygon_calls <= 0:
					_fail("production ellipse route/sample count missing:" + name)
					return
				results.append({
					"case": name, "samples": costs.size(), "p95_usec": costs[ceili(costs.size() * 0.95) - 1],
					"max_usec": costs[-1], "triangle_calls": triangle_calls, "polygon_calls": polygon_calls,
				})
				_canvas.renderer = null
				renderer = null
	var file := FileAccess.open(output_dir.path_join("draw.json"), FileAccess.WRITE)
	if file == null:
		_fail("draw results unavailable")
		return
	file.store_string(JSON.stringify({"acceptance": "diagnostic_only", "route": "production_stage_playfield_draw",
		"frozen": "presentation clock only; production motion/draw/geometry retained",
		"results": results}, "\t"))
	file.close()
	_canvas.queue_free()
	_canvas = null
	await process_frame
	await process_frame
	print("stutter_f_draw_perf_probe: cases=18 route=production_stage_playfield_draw")
	print("stutter_f_draw_perf_probe: ok")
	quit(0)


func _render_frame() -> void:
	_canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw


func _fail(message: String) -> void:
	push_error("stutter_f_draw_perf_probe: " + message)
	if _canvas != null:
		_canvas.renderer = null
		_canvas.queue_free()
		_canvas = null
	await process_frame
	quit(1)

extends SceneTree

const State := preload("res://scripts/stages/stage6/stage6_tetriser_state.gd")
# 03d3ff860, Godot 4.6.2 Forward Mobile, fixed fallback geometry at 760x750.
const EXPECTED_RGBA_HEX_SHA256 := "c516c167c251618341f94fe79be65e2c3b15f900b56b93315fbd0cf2b90d80e7"

class StableRenderer extends "res://scripts/stages/stage6/stage6_tetriser_playfield_renderer.gd":
	func _get_quality_scale(_context: Dictionary) -> float:
		return 0.1

class Canvas extends Node2D:
	var renderer: RefCounted
	var context: Dictionary
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 760, 750), Color(0.01, 0.02, 0.04))
		renderer.draw(self, context, Vector2.ZERO)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	if RenderingServer.get_rendering_device() == null:
		quit(2)
		return
	root.size = Vector2i(760, 750)
	root.content_scale_size = Vector2i(760, 750)
	var tag := "candidate"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			tag = arg.trim_prefix("--tag=")
	# Baseline modules are extracted from 03d3ff860 under the task-local cache.
	var state: Object = load("res://.godot/pw9_stage6/baseline_sources/stage6_tetriser_state.gd").new() if tag == "baseline" else State.new()
	state.debug_set_rng_seed(20260916)
	state.reset()
	var context := {"current_stage": 6, "width": 760.0, "height": 750.0,
		"boss_pos": Vector2(330, 25), "boss_paddle_size": Vector2(100, 40),
		"ball_active": false, "waiting_for_serve": true,
		"game_size": Vector2(760, 750), "game_offset": Vector2.ZERO, "render_scale": 1.0}
	state.update(0.0, context)
	state.debug_force_spawn_wall()
	state.debug_spawn_tetromino_at(Vector2(600, 300), "L")
	state.debug_spawn_tetromino_at(Vector2(80, 450), "I", true)
	state.debug_spawn_guard_at(Vector2(500, 40), "right")
	state.debug_start_crystal_shield(Vector2(380, 45), true)
	context.merge(state.get_actor_draw_context(), true)
	context["stage6_tetriser_laser"] = {"state": "charging", "progress": 0.6, "target": Vector2(380, 375)}
	var canvas := Canvas.new()
	# Pin the production light-fallback path to exclude wall-clock shader time
	# and unseeded GPU particles from the byte-for-byte geometry comparison.
	canvas.renderer = load("res://.godot/pw9_stage6/baseline_sources/fallback_renderer.gd").new() if tag == "baseline" else StableRenderer.new()
	canvas.renderer.prewarm_assets()
	canvas.context = context
	root.add_child(canvas)
	await process_frame
	await RenderingServer.frame_post_draw
	var pixels := root.get_texture().get_image()
	var directory := "res://.godot/pw9_stage6/mobile"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	var path := directory.path_join(tag + ".png")
	assert(pixels.save_png(path) == OK)
	var digest := pixels.get_data().hex_encode().sha256_text()
	var file := FileAccess.open(directory.path_join(tag + ".json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"sha256": digest, "size": str(pixels.get_size()), "renderer": RenderingServer.get_current_rendering_method()}))
	print("PW9_STAGE6_MOBILE_PIXEL ", tag, " sha256=", digest)
	var passed := true
	if tag != "baseline":
		passed = digest == EXPECTED_RGBA_HEX_SHA256
	canvas.renderer.clear_transient_canvas_items()
	canvas.queue_free()
	await process_frame
	if passed:
		print("stage6_wide_mobile_pixel_qa: ok")
	else:
		push_error("mobile Vulkan pixels differ from 03d3ff860")
	quit(0 if passed else 1)

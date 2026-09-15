extends SceneTree

const Renderer := preload("res://scripts/stages/stage7/stage7_akamu_playfield_renderer.gd")
const Floor := preload("res://scripts/stages/stage7/stage7_akamu_pillar_background.gd")
const Boss := preload("res://scripts/stages/stage7/stage7_akamu_boss_actor_renderer.gd")

class Canvas extends Node2D:
	var renderer: RefCounted
	var floor_renderer: RefCounted
	var boss_renderer: RefCounted
	var context: Dictionary
	func _draw() -> void:
		floor_renderer.draw(self, Vector2(760, 750), Vector2.ZERO, Vector2(760, 750), 760.0)
		renderer.draw(self, context, Vector2.ZERO)
		boss_renderer.set("_last_msec", 0)
		boss_renderer.set("_time", 0.0)
		boss_renderer.draw(self, context, Vector2.ZERO)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	if RenderingServer.get_rendering_device() == null:
		quit(2)
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(760, 750)
	var tag := "candidate"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			tag = arg.trim_prefix("--tag=")
	var canvas := Canvas.new()
	var prefix := "res://.godot/pw9_stage7/baseline_sources/"
	canvas.renderer = load(prefix + "stage7_akamu_playfield_renderer.gd").new() if tag == "baseline" else Renderer.new()
	canvas.floor_renderer = load(prefix + "stage7_akamu_pillar_background.gd").new() if tag == "baseline" else Floor.new()
	canvas.boss_renderer = load(prefix + "stage7_akamu_boss_actor_renderer.gd").new() if tag == "baseline" else Boss.new()
	canvas.boss_renderer.prewarm_assets()
	canvas.renderer.prewarm_assets()
	canvas.floor_renderer.prewarm_assets()
	canvas.context = {"width": 760.0, "height": 750.0, "game_size": Vector2(760, 750),
		"game_offset": Vector2.ZERO, "render_scale": 1.0, "boss_pos": Vector2(330, 25),
		"boss_paddle_size": Vector2(100, 40),
		"stage7_akamu_shurikens": [{"center": Vector2(650, 600), "angle": 0.3}],
		"stage7_akamu_clones": [{"center": Vector2(180, 110), "size": Vector2(110, 96), "alpha": 0.78, "phase": "active", "age_sec": 1.2}],
		"stage7_akamu_cloud": {"active": true, "alpha": 0.8, "center": Vector2(380, 420), "ellipse_size": Vector2(506, 644), "elapsed_sec": 1.5},
		"stage7_akamu_superspeed_active": true, "stage7_akamu_superspeed_remaining": 4.0}
	root.add_child(canvas)
	for frame in range(8):
		var veil: Node = canvas.renderer.get("_cloud_veil_fx_host")
		if is_instance_valid(veil) and veil.get("_veil_material") != null:
			# Instance IDs intentionally seed production clouds. Pin only that seed
			# for a byte-for-byte baseline comparison across separate processes.
			veil.get("_veil_material").set_shader_parameter("seed", 0.25)
		canvas.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	var pixels := root.get_texture().get_image()
	var directory := "res://.godot/pw9_stage7/mobile"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	assert(pixels.save_png(directory.path_join(tag + ".png")) == OK)
	var digest := pixels.get_data().hex_encode().sha256_text()
	var file := FileAccess.open(directory.path_join(tag + ".json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"sha256": digest, "size": str(pixels.get_size()), "renderer": RenderingServer.get_current_rendering_method()}))
	file.close()
	var passed := true
	if tag != "baseline":
		var baseline: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(directory.path_join("baseline.json")))
		passed = digest == baseline.sha256
	print("PW9_STAGE7_MOBILE_PIXEL ", tag, " sha256=", digest)
	canvas.renderer.clear_transient_canvas_items()
	canvas.queue_free()
	await process_frame
	if passed:
		print("stage7_wide_mobile_pixel_qa: ok")
	else:
		push_error("mobile Vulkan pixels differ from 440806ef8")
	quit(0 if passed else 1)

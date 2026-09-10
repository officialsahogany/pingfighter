extends SceneTree

const Ink := preload("res://scripts/core/loading_ink_haze_host.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")

var output_dir := ""
var measure_only := false
var boot: Control
var before: Dictionary = {}
var after: Dictionary = {}
var boot_host_id := 0
var texture_id := 0
var last_frame_usec := 0
var seam_start_usec := 0
var seam_msec := 0.0
var menu_frames: Array[float] = []
var menu_started_usec := 0
var failures := 0
var captured_first := false
var captured_second := false
var captured_settled := false
var boot_image: Image
var seam_pixel_mean := 0.0
var recording_started_usec := 0
var captured_morph_middle := false
var captured_title_start := false
var captured_title_middle := false
var captured_title_complete := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	output_dir = OS.get_environment("MT_A_QA_DIR")
	measure_only = OS.get_environment("MT_A_MEASURE_ONLY") == "1"
	if DisplayServer.get_name() == "headless" or output_dir.is_empty():
		push_error("MT-A requires a real Vulkan window and output directory")
		quit(1)
		return
	RenderingServer.frame_post_draw.connect(_on_frame)
	boot = load("res://scenes/boot_flow.tscn").instantiate()
	root.add_child(boot)
	current_scene = boot
	boot.set_process(false)
	boot.set_process_input(false)
	# This automatic recording observes boot and one full menu ambient cycle.
	# Keep incidental desktop input from leaving the scene under observation.
	root.gui_disable_input = true
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i(2020, 1246)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.title = OS.get_environment("MT_A_QA_WINDOW")
	root.position = Vector2i(0, 0)
	root.show()
	root.grab_focus()
	await process_frame
	FileAccess.open(output_dir.path_join("window.ready"), FileAccess.WRITE).store_string("ready")
	while not FileAccess.file_exists(output_dir.path_join("recording.ready")):
		await process_frame
	recording_started_usec = Time.get_ticks_usec()
	boot.set_process(true)
	await scene_changed
	current_scene.set_process_input(false)
	var reveal := current_scene.get_node("RevealLayer")
	after = reveal.first_frame_debug
	_expect(not before.is_empty() and not after.is_empty(), "both sides of production seam must be observed")
	for key in ["visual_elapsed_seconds", "last_source_elapsed_seconds", "pending_visual_seconds", "absorbed_stall_seconds", "resolved_view_size", "composition_scale", "protection_y", "stage", "fade_alpha", "boot_lightweight"]:
		_expect(before.get(key) == after.get(key), "seam mismatch: %s" % key)
	_expect(not is_instance_id_valid(boot_host_id), "boot host must be destroyed before menu entry")
	_expect(_count_hosts(root) == 1, "menu must have exactly one ink host")
	var cached := Loader.get_cached_texture(Ink.INK_BODY_PATH)
	_expect(cached != null and cached.get_instance_id() == texture_id, "menu must reuse boot texture without a cold load")
	menu_started_usec = Time.get_ticks_usec()
	var duration := 4.0 if measure_only or OS.get_environment("MT_A_QUICK_CAPTURE") == "1" else 64.0
	while float(Time.get_ticks_usec() - menu_started_usec) / 1000000.0 < duration:
		await process_frame
	_expect(is_instance_valid(reveal) and not reveal.is_reveal_active(), "observed menu reveal must remain valid and complete in live play")
	_expect(_count_hosts(root) == 0, "live reveal completion must release host")
	if not measure_only:
		_capture("menu_ambient_cycle.png")
		_expect(captured_title_start and captured_title_middle and captured_title_complete, "continuous boot recording must observe title start, middle and completion")
	var telemetry := {
		"framebuffer": root.size,
		"logical_view_size": root.get_visible_rect().size,
		"measure_only": measure_only,
		"seam_frame_msec": seam_msec,
		"seam_record_seconds": float(seam_start_usec - recording_started_usec) / 1000000.0 + 1.0,
		"seam_pixel_mean": seam_pixel_mean,
		"first_menu_frames_msec": menu_frames,
		"before": before, "after": after,
		"texture_reused": cached != null and cached.get_instance_id() == texture_id,
		"failures": failures,
	}
	FileAccess.open(output_dir.path_join("telemetry.json"), FileAccess.WRITE).store_string(JSON.stringify(telemetry, "\t"))
	print("MT-A Vulkan: seam_ms=%.3f phase_before=%.6f phase_after=%.6f texture_reused=%s framebuffer=%s logical=%s" % [seam_msec, float(before.get("visual_elapsed_seconds", 0.0)), float(after.get("visual_elapsed_seconds", 0.0)), telemetry["texture_reused"], telemetry["framebuffer"], telemetry["logical_view_size"]])
	current_scene.queue_free()
	current_scene = null
	RenderingServer.frame_post_draw.disconnect(_on_frame)
	await process_frame
	if not measure_only:
		var probe := preload("res://tools/main_menu_ink_morph_pixel_probe.gd")
		var morph: Dictionary = await probe.run(self, output_dir)
		FileAccess.open(output_dir.path_join("morph_pixels.json"), FileAccess.WRITE).store_string(JSON.stringify(morph, "\t"))
		failures += int(morph["failures"])
		print("MT-B pixels: " + JSON.stringify(morph))
	cached = null
	Loader.clear_caches()
	await process_frame
	await process_frame
	OS.delay_msec(250)
	if failures == 0:
		print("loading_ink_menu_vulkan_qa: ok")
	quit(0 if failures == 0 else 1)


func _on_frame() -> void:
	var now := Time.get_ticks_usec()
	if is_instance_valid(boot) and boot.menu_change_pending and before.is_empty():
		var host: Node2D = boot.loading_ink_haze_host
		before = host.get_debug_state()
		boot_host_id = host.get_instance_id()
		texture_id = Loader.get_cached_texture(Ink.INK_BODY_PATH).get_instance_id()
		seam_start_usec = now
		if not measure_only:
			_capture("boot_last.png")
			boot_image = root.get_texture().get_image()
	elif not after.is_empty() and not captured_first:
		seam_msec = float(now - seam_start_usec) / 1000.0
		captured_first = true
		if not measure_only:
			_capture("menu_first.png")
			var first_image := root.get_texture().get_image()
			var difference := 0.0
			var samples := 0
			for y in range(300, 720, 4):
				for x in range(320, 1600, 4):
					var left := boot_image.get_pixel(x, y)
					var right := first_image.get_pixel(x, y)
					difference += absf(left.r - right.r) + absf(left.g - right.g) + absf(left.b - right.b)
					samples += 3
			seam_pixel_mean = difference / float(samples)
			_expect(seam_pixel_mean < 0.002, "first rendered smoke frame must preserve pixels (mean=%f)" % seam_pixel_mean)
	elif captured_first and not captured_second:
		captured_second = true
		if not measure_only:
			_capture("menu_second.png")
	if captured_first and menu_frames.size() < 120 and last_frame_usec > 0:
		menu_frames.append(float(now - last_frame_usec) / 1000.0)
	if captured_first and not captured_morph_middle and is_instance_valid(current_scene):
		var reveal := current_scene.get_node_or_null("RevealLayer")
		if reveal != null and reveal.is_reveal_active() and reveal.elapsed >= reveal.TOTAL_DURATION_SEC * reveal.MASK_CLEAR_FRACTION:
			captured_morph_middle = true
			if not measure_only:
				_capture("menu_morph_middle.png")
	if captured_first and is_instance_valid(current_scene) and not measure_only:
		var title := current_scene.get_node_or_null("TitleLayer")
		if title != null:
			if title.is_processing() and not captured_title_start:
				captured_title_start = true
				_capture("menu_title_start.png")
			if title.elapsed >= title.DURATION_SEC * 0.5 and not captured_title_middle:
				captured_title_middle = true
				_capture("menu_title_middle.png")
			if title.animation_done and not captured_title_complete:
				captured_title_complete = true
				_capture("menu_title_complete.png")
	if menu_started_usec > 0 and not captured_settled and is_instance_valid(current_scene) and not current_scene.intro_reveal_active:
		captured_settled = true
		if not measure_only:
			_capture("menu_settled.png")
	last_frame_usec = now


func _capture(filename: String) -> void:
	var capture := root.get_texture().get_image()
	_expect(capture.get_size() == Vector2i(1920, 1080), "capture must use acceptance framebuffer")
	_expect(capture.save_png(output_dir.path_join(filename)) == OK, "capture must save")


func _count_hosts(node: Node) -> int:
	var count := 1 if node.get_script() == Ink else 0
	for child in node.get_children():
		count += _count_hosts(child)
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

extends RefCounted

# Probe-only post-boot contract. Production configure_window can override CLI
# geometry, so flags alone cannot prove the framebuffer used for the leg.
static func apply(tree: SceneTree, scene: Node) -> Dictionary:
	var requested: Variant = JSON.parse_string(OS.get_environment("STUTTER_M1_DISPLAY_PROFILE"))
	if not requested is Dictionary:
		return {"ok": false, "reason": "invalid profile JSON"}
	var profile: Dictionary = requested
	var size := Vector2i(int(profile.get("width", 0)), int(profile.get("height", 0)))
	var renderer := str(profile.get("renderer", ""))
	var fullscreen := bool(profile.get("fullscreen", false))
	var screen := int(profile.get("screen", -1))
	if size.x < 320 or size.y < 320 or renderer not in ["mobile", "forward_plus"]:
		return {"ok": false, "reason": "unsupported dimensions or renderer"}
	if screen < 0 or screen >= DisplayServer.get_screen_count():
		return {"ok": false, "reason": "requested screen unavailable"}
	var window := tree.root
	window.mode = Window.MODE_WINDOWED
	window.current_screen = screen
	if fullscreen:
		if DisplayServer.screen_get_size(screen) != size:
			return {"ok": false, "reason": "fullscreen native size differs from requested profile"}
		window.mode = Window.MODE_FULLSCREEN
	else:
		window.size = size
		window.position = DisplayServer.screen_get_position(screen) + (DisplayServer.screen_get_size(screen) - size) / 2
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	# Fixed settling and one readback are outside CanonicalBegin in EVERY
	# condition. ViewportTexture.get_size() includes stretch in Godot 4.6.2;
	# only the readback image proves the actual render target dimensions.
	for _frame in range(12):
		await tree.process_frame
	scene.call("request_battle_redraw")
	await RenderingServer.frame_post_draw
	var texture_reported_size: Vector2 = window.get_texture().get_size()
	var capture := window.get_texture().get_image()
	if capture == null or capture.is_empty():
		return {"ok": false, "reason": "pre-measurement framebuffer readback unavailable"}
	var framebuffer_size := capture.get_size()
	capture = null
	# Do not carry the synchronous readback stall into the first measured frame.
	for _frame in range(12):
		await tree.process_frame
	var actual_renderer := RenderingServer.get_current_rendering_method()
	var result := {
		"requested": profile,
		"renderer": actual_renderer,
		"window_size": [window.size.x, window.size.y],
		"framebuffer_size": [framebuffer_size.x, framebuffer_size.y],
		"texture_reported_size": [int(texture_reported_size.x), int(texture_reported_size.y)],
		"window_mode": int(window.mode), "screen": window.current_screen,
		"screen_native": [DisplayServer.screen_get_size(screen).x, DisplayServer.screen_get_size(screen).y],
		"vsync": int(DisplayServer.window_get_vsync_mode()),
		"max_fps": Engine.max_fps, "physics_ticks_per_second": Engine.physics_ticks_per_second,
		"stretch_mode": str(ProjectSettings.get_setting("display/window/stretch/mode", "")),
	}
	result["ok"] = (
		actual_renderer == renderer and window.size == size and framebuffer_size == size
		and window.current_screen == screen
		and window.mode == (Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED)
		and DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED
		and Engine.max_fps == 72 and Engine.physics_ticks_per_second == 72
		and result["stretch_mode"] == "canvas_items"
	)
	result["reason"] = "verified" if result["ok"] else "observed display differs from requested profile"
	print("[StutterM1-Display] " + JSON.stringify(result))
	return result

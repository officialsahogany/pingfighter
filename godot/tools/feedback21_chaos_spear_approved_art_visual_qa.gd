extends SceneTree

const ChaosSpearFxHost := preload("res://scripts/characters/viper_chaos_spear_fx_host.gd")
const ChaosSpearEffectRenderer := preload("res://scripts/characters/viper_skill_chaos_spear_effect_renderer.gd")

const VIEW_SIZE := Vector2i(1180, 680)
const PIXEL_PROBE_SIZE := Vector2i(512, 512)
const DEFAULT_OUTPUT_DIR := "res://.godot/codex_artifacts/feedback21_chaos_spear_approved_art"
const PIXEL_RED_ENV := "FEEDBACK21_CHAOS_SPEAR_PIXEL_RED"

var _failures: Array[String] = []
var _capture_metrics := {}
var _draw_pixel_counts := {}


class PhaseBackdrop:
	extends Node2D

	var title: String = ""

	func _draw() -> void:
		var view_size: Vector2 = get_viewport_rect().size
		draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.008, 0.010, 0.024), true)
		draw_rect(Rect2(50.0, 52.0, view_size.x - 100.0, view_size.y - 104.0), Color(0.025, 0.035, 0.072), true)
		for line_index: int in range(9):
			var y := 105.0 + float(line_index) * 58.0
			draw_line(Vector2(70.0, y), Vector2(view_size.x - 70.0, y), Color(0.30, 0.22, 0.58, 0.12), 1.0)
		for line_index: int in range(15):
			var x := 92.0 + float(line_index) * 70.0
			draw_line(Vector2(x, 74.0), Vector2(x, view_size.y - 74.0), Color(0.18, 0.34, 0.62, 0.08), 1.0)
		var font: Font = ThemeDB.fallback_font
		draw_string(font, Vector2(72.0, 38.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Color(0.84, 0.78, 1.0))


class DrawProbe:
	extends Node2D

	var renderer: Object = null
	var route: String = ""
	var suppressed_route: String = ""
	var draw_count: int = 0

	func _draw() -> void:
		draw_count += 1
		if route == suppressed_route:
			return
		match route:
			"startup":
				renderer.call(
					"draw_chaos_startup",
					self,
					Vector2.ZERO,
					Vector2(180.0, 300.0),
					Vector2(420.0, 220.0),
					18.0,
					24.0,
					260.0
				)
			"impact":
				renderer.call("draw_chaos_impact", self, Vector2(256.0, 256.0), 0.35, 1.0)
			"spear":
				renderer.call("draw_chaos_spear", self, Vector2(430.0, 256.0), PI, 1.0, 1.0, 320.0)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	get_root().size = VIEW_SIZE
	RenderingServer.set_default_clear_color(Color(0.008, 0.010, 0.024, 1.0))
	var display_name := DisplayServer.get_name().to_lower()
	var rendering_driver := RenderingServer.get_current_rendering_driver_name().to_lower()
	_expect(display_name.find("headless") < 0, "Feedback21 Chaos Spear visual QA requires a real window")
	_expect(rendering_driver == "vulkan", "Feedback21 Chaos Spear visual QA requires Vulkan")
	if not _failures.is_empty():
		_finish()
		return

	var red_route := OS.get_environment(PIXEL_RED_ENV).strip_edges().to_lower()
	if red_route.is_empty():
		var output_dir := _resolve_output_dir()
		_expect(DirAccess.make_dir_recursive_absolute(output_dir) == OK, "could not create Feedback21 capture directory")
		if not _failures.is_empty():
			_finish()
			return
		await _capture_phase("startup", "ACTIVATION / GLYPH + SPEAR", "feedback21_chaos_spear_startup_glyph_spear_1180x680.png", output_dir)
		await _capture_phase("flying", "FLIGHT / SPEAR + TRAIL", "feedback21_chaos_spear_flight_spear_trail_1180x680.png", output_dir)
		await _capture_phase("impact", "IMPACT / BURST + GLYPH REVIEW", "feedback21_chaos_spear_impact_burst_glyph_1180x680.png", output_dir)
	await _verify_renderer_pixel_seals(red_route)
	_finish()


func _capture_phase(phase_id: String, title: String, file_name: String, output_dir: String) -> void:
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var backdrop := PhaseBackdrop.new()
	backdrop.title = title
	backdrop.z_index = -20
	viewport.add_child(backdrop)
	var host := ChaosSpearFxHost.new()
	viewport.add_child(host)
	host.prewarm_runtime_nodes()
	var state := _phase_state(phase_id)
	host.sync_state(state, true)
	_verify_phase_visibility(host, phase_id)
	if phase_id == "impact":
		_apply_impact_glyph_review_overlay(host, Vector2(620.0, 340.0), 330.0)
	for _frame: int in range(8):
		await process_frame
	var image: Image = viewport.get_texture().get_image()
	_expect(image != null and not image.is_empty(), "%s Vulkan capture must produce an image" % phase_id)
	if image != null and not image.is_empty():
		if image.get_format() != Image.FORMAT_RGBA8:
			image.convert(Image.FORMAT_RGBA8)
		_expect(image.get_size() == VIEW_SIZE, "%s capture must remain 1180x680" % phase_id)
		var purple_pixels := _count_purple_pixels(image)
		_expect(purple_pixels > 240, "%s capture must contain visible violet effect pixels" % phase_id)
		var output_path := output_dir.path_join(file_name)
		_expect(image.save_png(output_path) == OK, "%s capture must save to %s" % [phase_id, output_path])
		_capture_metrics[phase_id] = {"purple_pixels": purple_pixels, "path": output_path}
	host.tear_down(false)
	viewport.queue_free()
	for _frame: int in range(2):
		await process_frame


func _phase_state(phase_id: String) -> Dictionary:
	var origin := Vector2(235.0, 430.0)
	var current := Vector2(610.0, 350.0)
	var target := Vector2(920.0, 285.0)
	var player := Vector2(420.0, 425.0)
	var size := 310.0
	var progress := 0.45
	if phase_id == "startup":
		origin = Vector2(390.0, 445.0)
		current = Vector2(560.0, 390.0)
		target = Vector2(860.0, 245.0)
		player = Vector2(560.0, 390.0)
		size = 340.0
		progress = 0.76
	elif phase_id == "impact":
		origin = Vector2(240.0, 430.0)
		current = Vector2(620.0, 340.0)
		target = Vector2(620.0, 340.0)
		player = Vector2(-600.0, 340.0)
		size = 330.0
		progress = 0.35
	else:
		player = Vector2(-600.0, 425.0)
	return {
		"phase": phase_id,
		"screen_center": target,
		"screen_current": current,
		"screen_origin": origin,
		"screen_player_center": player,
		"screen_size": size,
		"alpha": 1.0,
		"progress": progress,
		"phase_progress": progress,
		"render_scale": 1.0,
		"spawn_msec": 2100 + phase_id.length(),
		"flight_angle": (target - origin).angle(),
		"enraged": false,
	}


func _verify_phase_visibility(host: Node, phase_id: String) -> void:
	var status := host.call("get_debug_status") as Dictionary
	_expect(bool(status.get("active", false)), "%s production host must be active" % phase_id)
	match phase_id:
		"startup":
			_expect(bool(status.get("glyph_visible", false)), "startup must show the approved glyph")
			_expect(bool(status.get("spear_visible", false)), "startup must show the approved spear")
		"flying":
			_expect(bool(status.get("spear_visible", false)), "flight must show the approved spear")
			_expect(bool(status.get("trail_visible", false)), "flight must retain the v1 trail")
		"impact":
			_expect(bool(status.get("impact_burst_visible", false)), "impact must show the approved burst")
			_expect(bool(status.get("spear_visible", false)), "impact must keep the approved spear planted")


func _apply_impact_glyph_review_overlay(host: Node, center: Vector2, width: float) -> void:
	# The approval directive limits runtime edits to the three path constants.
	# Production impact currently hides the startup glyph, so this review-only
	# overlay reuses the host's already-prewarmed Sprite2D and ADD material
	# without changing phase behavior.
	var glyph := host.get_node_or_null("ChaosSpearGlyph") as Sprite2D
	_expect(glyph != null and glyph.texture != null, "impact review must reuse the production glyph Sprite2D")
	if glyph == null or glyph.texture == null:
		return
	glyph.visible = true
	glyph.position = center
	glyph.rotation = 0.0
	var uniform_scale := width / maxf(1.0, float(glyph.texture.get_width()))
	glyph.scale = Vector2.ONE * uniform_scale
	glyph.modulate = Color.WHITE


func _verify_renderer_pixel_seals(suppressed_route: String) -> void:
	for route_value: Variant in ["startup", "impact", "spear"]:
		var route := str(route_value)
		var viewport := SubViewport.new()
		viewport.size = PIXEL_PROBE_SIZE
		viewport.transparent_bg = true
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
		get_root().add_child(viewport)
		var probe := DrawProbe.new()
		probe.renderer = ChaosSpearEffectRenderer.new()
		probe.route = route
		probe.suppressed_route = suppressed_route
		viewport.add_child(probe)
		probe.queue_redraw()
		for _frame: int in range(6):
			await process_frame
		_expect(probe.draw_count > 0, "%s draw probe must execute a CanvasItem draw pass" % route)
		var image: Image = viewport.get_texture().get_image()
		_expect(image != null and not image.is_empty(), "%s draw probe must return Vulkan pixels" % route)
		var lit_pixels := 0
		if image != null and not image.is_empty():
			if image.get_format() != Image.FORMAT_RGBA8:
				image.convert(Image.FORMAT_RGBA8)
			lit_pixels = _count_lit_pixels(image)
		_draw_pixel_counts[route] = lit_pixels
		_expect(lit_pixels > 0, "draw_chaos_%s pixel seal requires lit > 0" % route)
		viewport.queue_free()
		await process_frame


func _count_lit_pixels(image: Image) -> int:
	var lit_pixels := 0
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var color := image.get_pixel(x, y)
			if color.a > 0.01 and maxf(color.r, maxf(color.g, color.b)) > 0.02:
				lit_pixels += 1
	return lit_pixels


func _count_purple_pixels(image: Image) -> int:
	var purple_pixels := 0
	for y in range(0, image.get_height(), 2):
		for x in range(0, image.get_width(), 2):
			var color := image.get_pixel(x, y)
			if color.b > 0.22 and color.r > 0.10 and color.b > color.g * 1.16:
				purple_pixels += 1
	return purple_pixels


func _resolve_output_dir() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			return ProjectSettings.globalize_path(argument.trim_prefix("--output-dir="))
	return ProjectSettings.globalize_path(DEFAULT_OUTPUT_DIR)


func _finish() -> void:
	if not _failures.is_empty():
		for failure in _failures:
			push_error(failure)
		quit(1)
		return
	print(
		"feedback21_chaos_spear_approved_art_visual_qa: captures=%s draw_pixels=%s renderer=%s adapter=%s"
		% [
			str(_capture_metrics),
			str(_draw_pixel_counts),
			RenderingServer.get_current_rendering_driver_name(),
			RenderingServer.get_video_adapter_name(),
		]
	)
	print("feedback21_chaos_spear_approved_art_visual_qa: ok")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

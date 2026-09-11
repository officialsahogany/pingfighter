extends SceneTree

const Scoreboard := preload("res://scripts/hud/scoreboard_state.gd")
const Score := preload("res://scripts/core/match_score_state.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Overlay := preload("res://scripts/hud/scoreboard_overlay_renderer.gd")
const TopMini := preload("res://scripts/hud/scoreboard_top_mini_renderer.gd")
const Pillar := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const SIZE := Vector2i(960, 900)
const RENDER_SIZE := Vector2i(1200, 1125)
const OFFSET := Vector2(100, 90)
const FIELD := Vector2(760, 750)
const OUTPUT := "res://.godot/codex_captures/feedback24_e_ember"
var failures: Array[String] = []
var finishes := 0


class ScreenCanvas:
	extends Node2D
	var state: Object
	var overlay: Object
	var top: Object
	var pillar: Object
	var digit_texture: Texture2D

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE)), Color(0.025, 0.021, 0.018))
		draw_rect(Rect2(OFFSET, FIELD), Color(0.12, 0.1, 0.07))
		top.draw(self, OFFSET, FIELD, 760.0, 4, 0, false, 0.0, 0.35, 0.0, 1.0, {
			"ember_mode": true,
			"ember_row": {"rules_active": true, "boss_max": 7, "boss_current": 0, "player_max": 7, "player_current": 4},
		})
		pillar._draw_muhon_hud(self, OFFSET, FIELD, {
			"tower_muhon_hud_visible": true,
			"tower_muhon_hud_amount": state.get_ember_victory_display_amount(27),
		})
		draw_set_transform(OFFSET)
		overlay.draw(self, state, 760.0, 750.0, 7, 0.25, {
			"textures": {"scoreboard_overlay_hwangyeok_digits_texture": digit_texture},
		})
		draw_set_transform(Vector2.ZERO)


func _init() -> void:
	call_deferred("run")


func run() -> void:
	if DisplayServer.get_name().contains("headless") or RenderingServer.get_rendering_device() == null:
		failures.append("real window and Vulkan rendering device required")
		finish()
		return
	Pieces.prewarm()
	for path: String in [Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_FRAME_TEXTURE_PATH,
		Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_GLOW_TEXTURE_PATH, Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_DIGITS_TEXTURE_PATH]:
		expect(Loader.load_texture(path, "Missing %s", "Failed %s") != null, "top-mini authored art loaded")
	var viewport := SubViewport.new()
	viewport.size = RENDER_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var screen := TextureRect.new()
	screen.texture = viewport.get_texture()
	screen.size = Vector2(RENDER_SIZE)
	root.add_child(screen)
	root.content_scale_size = RENDER_SIZE
	var state := Scoreboard.new()
	expect(state.prewarm_ember_victory_fx(7), "battle FX resources prewarmed")
	state.start(7, 3, true, "player")
	var rules := Score.new()
	rules.configure_ember_goal(7, 7)
	state.sync_score_rules(rules)
	state.update_scoreboard(4)
	var canvas := ScreenCanvas.new()
	canvas.scale = Vector2(1.25, 1.25)
	canvas.state = state
	canvas.overlay = Overlay.new()
	canvas.top = TopMini.new()
	canvas.pillar = Pillar.new()
	canvas.digit_texture = Loader.get_cached_texture(Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_DIGITS_TEXTURE_PATH)
	viewport.add_child(canvas)
	state.prewarm_ember_victory_fx(7, canvas)
	state.sync_ember_victory_fx(canvas, OFFSET, FIELD)
	await process_frame
	await process_frame
	expect(state.start_ember_victory_transform(null, {"amount": 7, "record": {"boss_ember_total": 7}}, Callable(self, "on_finished")), "production Ember timeline started")
	var elapsed := 0.0
	var output := ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(output)
	var baseline: Image
	for phase: Dictionary in [{"name": "01_highlight", "time": 0.4}, {"name": "02_flight", "time": 1.15},
		{"name": "03_convergence", "time": 1.74}, {"name": "04_number_pop", "time": 2.1}]:
		state.update_victory_margin_transform(float(phase.time) - elapsed)
		elapsed = float(phase.time)
		canvas.queue_redraw()
		await create_timer(0.12).timeout
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var capture := viewport.get_texture().get_image()
		expect(capture.get_size() == RENDER_SIZE, "non-unit canvas capture dimensions match the actual render target")
		expect(capture.save_png(output.path_join(str(phase.name) + "_vulkan.png")) == OK, "phase capture saved")
		var host: Node2D = state.get_ember_victory_fx_host()
		host.visible = false
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		baseline = viewport.get_texture().get_image()
		host.visible = true
		var changed := changed_pixels(capture, baseline)
		expect(changed > 150, "phase contributes visible pixels above the same production backdrop")
		print("FB24_E3_CAPTURE phase=%s time=%f changed=%d spawned=%d display=%d size=%s" % [phase.name, elapsed, changed, host.spawned_count, state.get_ember_victory_display_amount(27), capture.get_size()])
		expect(host.spawned_count == 7 and finishes == 0, "seven flames before reward overlay handoff")
	state.update_victory_margin_transform(0.31)
	expect(finishes == 1, "reward handoff follows all four visual phases")
	expect(not state.get_ember_victory_fx_host().visible, "timeline finish retires all pixels")
	state.reset()
	canvas.free()
	screen.free()
	viewport.free()
	print("FB24_E3_EVIDENCE ", output)
	finish()


func on_finished() -> void:
	finishes += 1


func changed_pixels(actual: Image, baseline: Image) -> int:
	var count := 0
	for y in range(actual.get_height()):
		for x in range(actual.get_width()):
			var a := actual.get_pixel(x, y)
			var b := baseline.get_pixel(x, y)
			if maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))) > 3.0 / 255.0:
				count += 1
	return count


func expect(value: bool, message: String) -> void:
	if not value:
		failures.append(message)


func finish() -> void:
	for failure in failures:
		push_error(failure)
	print("feedback24_e_ember_visual_qa: %s" % ("ok" if failures.is_empty() else "FAILED"))
	quit(0 if failures.is_empty() else 1)

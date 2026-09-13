extends SceneTree

const State := preload("res://scripts/core/boss_soul_ascension_state.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Stage1 := preload("res://scripts/stages/stage1/stage1_actor_renderer.gd")
const Stage4 := preload("res://scripts/stages/stage4/stage4_actor_renderer.gd")
const SIZE := Vector2i(2020, 1246)
const OUTPUT := "res://.godot/codex_captures/fb25_e3"
const FIELD_SCALE := 1.40
const OFFSET := Vector2(478, 98)
const FIELD := Vector2(760, 750) * FIELD_SCALE
const TestSupport := preload("res://tests/fb25_e3_boss_soul_ascension_smoke.gd")

var failures: Array[String] = []


class Canvas:
	extends Node2D
	var boss_soul_ascension_hidden := false
	var boss_soul_ascension_active := false
	var actor: Object
	var context: Dictionary = {}
	func request_battle_redraw() -> void:
		queue_redraw()
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE)), Color(0.015, 0.018, 0.022))
		draw_set_transform(OFFSET, 0.0, Vector2.ONE * FIELD_SCALE)
		context["boss_soul_ascension_hidden"] = boss_soul_ascension_hidden
		actor.draw(self, context)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class Context:
	extends RefCounted
	var values: Dictionary
	func build_scene_context(_owner: Object, _shake: Vector2, _registry: Object) -> Dictionary:
		return values
	func build_scene_deps(_registry: Object, _feedback: Object, _power: Object, _scene: Dictionary) -> Dictionary:
		return {}
	func build_actor_context(_scene: Dictionary, _deps: Dictionary) -> Dictionary:
		return values.duplicate()


class Route:
	extends RefCounted
	var actor: Object
	func get_instance(_registry: Object, _stage: int, _role: String) -> Object:
		return actor


func _init() -> void:
	call_deferred("run")


func run() -> void:
	Engine.max_fps = 90 # Capture every full-quality layer; LOD is tested separately.
	root.size = SIZE
	root.content_scale_size = SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	Pieces.prewarm()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	await capture_stage(1)
	await capture_stage(4)
	for failure in failures:
		print("FAIL: ", failure)
	if failures.is_empty():
		print("fb25_e3_boss_soul_visual_qa: ok")
	quit(0 if failures.is_empty() else 1)


func capture_stage(stage: int) -> void:
	var canvas := Canvas.new()
	var actor: Object = Stage1.new() if stage == 1 else Stage4.new()
	canvas.actor = actor
	# Keep the actual production stage background and boss renderer; unrelated
	# player/weapon presentation is absent from this controlled FX capture.
	actor.player_renderer = TestSupport.RendererFixture.new()
	actor.commando_firearm_renderer = TestSupport.RendererFixture.new()
	actor.playfield_renderer.prewarm_runtime_assets() if actor.playfield_renderer.has_method("prewarm_runtime_assets") else actor.playfield_renderer.prewarm_assets()
	if actor.boss_renderer.has_method("prewarm_assets"):
		actor.boss_renderer.prewarm_assets()
	if stage == 4:
		actor.bird_event_renderer = TestSupport.RendererFixture.new()
		actor.monk_event_renderer = TestSupport.RendererFixture.new()
		actor.ponk_skill_renderer = TestSupport.RendererFixture.new()
	canvas.context = {
		"current_stage": stage, "width": 760.0, "height": 750.0,
		"boss_pos": Vector2(330, 170), "boss_paddle_size": Vector2(100, 40),
		"boss_hitbox_height": 40.0, "boss_sprite_draw_size": Vector2(96, 112),
		"boss_defeat_active": true, "boss_result_frame": 7, "boss_defeat_frame": 7,
		"boss_max_health": 100, "boss_current_health": 0, "current_msec": 1000,
		"stage4_moon_red_intensity": 0.0, "stage4_temple_destroyed": true,
	}
	if stage == 1:
		canvas.context["boss_defeat_sheet"] = load("res://assets/sprites/stage1/dalji/dalji_boss_defeat.png")
	var registry := TestSupport.Registry.new()
	var context := Context.new()
	context.values = canvas.context
	var route := Route.new()
	route.actor = actor
	var state := State.new()
	registry.instances = {
		"boss_soul_ascension_state": state, "battle_draw_context": context,
		"stage_runtime_router": route, "scoreboard_state": TestSupport.Scoreboard.new(),
		"game_audio": TestSupport.AudioFixture.new(), "battle_scene_skill_tooltip_driver": TestSupport.PauseFixture.new(),
	}
	root.add_child(canvas)
	while not state.prewarm(canvas):
		await process_frame
	state.sync_layout(OFFSET, FIELD)
	await process_frame
	await RenderingServer.frame_post_draw
	if not state.start(canvas, registry, Callable()):
		failures.append("stage %d start failed" % stage)
		canvas.free()
		return
	var host: Object = state.get_fx_host()
	var frame_controller := TestSupport.FrameController.new()
	var frame_callbacks := {
		"is_battle_initialized": func(): return true,
		"is_stage_landing_intro_started": func(): return true,
	}
	print("E3_RENDER stage=%d reduced_fx=%s particles=%d/%d clock=outer_physics_gate" % [stage, host.reduced_fx, host.wisps.amount, host.dust.amount])
	await process_frame
	await RenderingServer.frame_post_draw
	var snapshot: Image = host.snapshot_viewport.get_texture().get_image()
	snapshot.save_png(OUTPUT + "/stage%d_snapshot.png" % stage)
	if host.snapshot_canvas.capture_count != 1:
		failures.append("stage %d did not capture once" % stage)
	for time: float in [0.4, 1.2, 2.0]:
		# Advance the production state clock up to the capture, preserving births.
		while state.elapsed + 0.000001 < time:
			frame_controller.process_physics(minf(1.0 / 60.0, time - state.elapsed), canvas, registry, registry.get_instance, frame_callbacks)
			await process_frame
		await RenderingServer.frame_post_draw
		var actual: Image = root.get_texture().get_image()
		var path := OUTPUT + "/stage%d_t%.1f.png" % [stage, time]
		actual.save_png(path)
		var bbox := Rect2(OFFSET + (host.soul.position - Vector2(110, 110)) * FIELD_SCALE, Vector2(220, 220) * FIELD_SCALE)
		# Compare with the same retained stage draw; all outside-top pixels must
		# be unchanged when the host is removed.
		host.hide()
		await process_frame
		await RenderingServer.frame_post_draw
		var without: Image = root.get_texture().get_image()
		var count := count_lit(actual, without, bbox.intersection(Rect2(OFFSET, FIELD)))
		var outside := count_top_difference(actual, without)
		host.show()
		if time >= 0.5 and count == 0:
			failures.append("stage %d t%.1f soul has zero bright pixels" % [stage, time])
		if outside > 0:
			failures.append("stage %d t%.1f top clip leaked %d pixels" % [stage, time, outside])
		print("E3_PIXEL stage=%d time=%.1f lit=%d top_outside=%d snapshot_draws=%d path=%s" %
			[stage, time, count, outside, host.snapshot_canvas.capture_count, path])
	state.reset()
	# Stress the actual top boundary separately from the six phase captures.
	# Removing the clip must create a visible leak, proving a non-vacuous seal.
	canvas.context["boss_pos"] = Vector2(330, 25)
	if not state.start(canvas, registry, Callable()):
		failures.append("stage %d top-edge restart failed" % stage)
	else:
		frame_controller.process_physics(1.2, canvas, registry, registry.get_instance, frame_callbacks)
		await process_frame
		await RenderingServer.frame_post_draw
		var clipped: Image = root.get_texture().get_image()
		clipped.save_png(OUTPUT + "/stage%d_top_clipped.png" % stage)
		host.hide()
		await process_frame
		await RenderingServer.frame_post_draw
		var baseline: Image = root.get_texture().get_image()
		host.show()
		host.get("_clip").clip_contents = false
		await process_frame
		await RenderingServer.frame_post_draw
		var unclipped: Image = root.get_texture().get_image()
		unclipped.save_png(OUTPUT + "/stage%d_top_unclipped_counterproof.png" % stage)
		host.get("_clip").clip_contents = true
		await process_frame
		await RenderingServer.frame_post_draw
		var restored: Image = root.get_texture().get_image()
		var first := count_top_difference(clipped, baseline)
		var removed := count_top_difference(unclipped, baseline)
		var final := count_top_difference(restored, baseline)
		if first != 0 or removed == 0 or final != 0:
			failures.append("stage %d top-edge counterproof failed: %d/%d/%d" % [stage, first, removed, final])
		print("E3_TOP_CLIP stage=%d clipped=%d removed=%d restored=%d" % [stage, first, removed, final])
	state.reset()
	await process_frame
	canvas.free()
	await process_frame


func count_lit(image: Image, baseline: Image, rect: Rect2) -> int:
	var count := 0
	for y in range(maxi(0, int(rect.position.y)), mini(image.get_height(), int(rect.end.y))):
		for x in range(maxi(0, int(rect.position.x)), mini(image.get_width(), int(rect.end.x))):
			var color := image.get_pixel(x, y)
			if color.b > 0.60 and color.g > 0.48 and color.b - baseline.get_pixel(x, y).b > 0.20:
				count += 1
	return count


func count_top_difference(actual: Image, baseline: Image) -> int:
	var count := 0
	for y in range(int(OFFSET.y)):
		for x in range(actual.get_width()):
			if actual.get_pixel(x, y) != baseline.get_pixel(x, y):
				count += 1
	return count

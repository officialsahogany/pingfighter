extends SceneTree

const BASE := "res://.godot/pw9_stage4/baseline/"
const LIVE := "res://scripts/stages/stage4/"

class PixelCanvas extends Node2D:
	var renderer: Object
	var hud_context: Dictionary = {}
	var mode := "floor"
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 760, 750), Color("142136"))
		if mode == "ripple":
			for y in range(0, 750, 25):
				for x in range(0, 760, 25):
					draw_rect(Rect2(x, y, 25, 25), Color("ec2384") if (x / 25 + y / 25) % 2 else Color("2388ad"))
			return
		var context := {"width": 760.0, "height": 750.0, "stage4_monk_visual_time_sec": 2.0,
			"boss_pos": Vector2(330, 25), "boss_paddle_size": Vector2(100, 40), "boss_soul_snapshot": true}
		if mode == "hud":
			renderer.draw(self, hud_context)
		elif mode == "body":
			renderer._draw_body_sheet(self, Vector2(380, 80), false, 0.0)
		else:
			renderer.time_sec = 2.0
			if mode == "collapse":
				context.merge({"stage4_destruction_active": true, "stage4_destruction_phase": 4,
					"stage4_collapse_progress": 0.4, "stage4_destruction_phase_timer": 2.0,
					"stage4_collapse_debris": [{"x": 570.0, "y": 450.0, "size": 12.0, "sprite_index": 0}]})
			renderer.draw(self, context, Vector2.ZERO)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var passed := RenderingServer.get_rendering_device() != null
	var output := "res://.godot/pw9_stage4/mobile"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var rows: Array = []
	for mode in ["floor", "collapse", "body", "ripple", "hud"]:
		var captures: Array[Image] = []
		for baseline in [true, false]:
			var prefix := BASE if baseline else LIVE
			var viewport := SubViewport.new()
			viewport.size = Vector2i(760, 750)
			viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(viewport)
			var canvas := PixelCanvas.new()
			canvas.mode = mode
			var host: Node = null
			var renderer: Object = null
			if mode == "ripple":
				host = load(prefix + "stage4_ponk_illusion_ripple_fx_host.gd").new()
			else:
				var renderer_name := "stage4_playfield_renderer.gd"
				if mode == "body":
					renderer_name = "stage4_ponk_boss_actor_renderer.gd"
				elif mode == "hud":
					renderer_name = "stage4_ponk_boss_skill_hud_renderer.gd"
				var script: Script = load(prefix + renderer_name)
				if mode == "body":
					# Freeze only the existing sheet clock; both accepted graphs use the same frame.
					var source := script.source_code
					var body := source.substr(source.find("func _draw_body_sheet"), source.find("func _draw_paddle") - source.find("func _draw_body_sheet"))
					body = body.replace("Time.get_ticks_msec()", "1000")
					var frozen := GDScript.new()
					frozen.source_code = "extends \"" + prefix + "stage4_ponk_boss_actor_renderer.gd\"\n\n" + body
					if frozen.reload() != OK:
						quit(2)
						return
					script = frozen
				renderer = script.new()
				renderer.prewarm_assets()
				canvas.renderer = renderer
				if mode == "hud":
					var skill: Object = load(prefix + "stage4_ponk_skill_state.gd").new()
					skill.reset()
					canvas.hud_context = skill.get_skill_card_hud_context()
					canvas.hud_context.merge({"current_stage": 4, "width": 760.0,
						"view_size": Vector2(760, 750), "game_offset": Vector2(190, 187.5),
						"game_size": Vector2(380, 375), "render_scale": 0.5, "time_seconds": 2.0})
			viewport.add_child(canvas)
			if host != null:
				canvas.add_child(host)
				host.sync_state({"active": true, "strength": 1.0, "view_size_px": Vector2(760, 750), "elapsed_sec": 1.25}, true)
				host.set_process(false)
			for frame in range(3):
				await process_frame
			await RenderingServer.frame_post_draw
			var pixels := viewport.get_texture().get_image()
			captures.append(pixels)
			pixels.save_png(ProjectSettings.globalize_path(output.path_join(mode + ("_baseline.png" if baseline else "_candidate.png"))))
			canvas.renderer = null
			if host != null:
				host.tear_down()
			viewport.queue_free()
			renderer = null
			await process_frame
		var same := captures[0].get_data() == captures[1].get_data()
		passed = passed and same
		var hashing := HashingContext.new()
		hashing.start(HashingContext.HASH_SHA256)
		hashing.update(captures[0].get_data())
		rows.append({"layer": mode, "exact_pixels": same, "rgba_sha256": hashing.finish().hex_encode()})
	var replay := _replay()
	passed = passed and bool(replay.passed)
	var file := FileAccess.open(output.path_join("comparison.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"baseline": "440806ef8", "width": 760, "pixels": rows, "replay": replay}, "\t"))
	print("PW9_STAGE4_MOBILE ", JSON.stringify({"pixels": rows, "replay": replay}))
	if passed:
		print("stage4_mobile_pixel_qa: ok")
	else:
		push_error("Stage 4 mobile differs from 440806ef8")
	root.get_node("ApplicationQuitCoordinator").request_quit(0 if passed else 1)

func _replay() -> Dictionary:
	var rows: Array = []
	var passed := true
	for name in ["stage4_bird_event", "stage4_brazier_monk_event", "stage4_moon_event", "stage4_temple_destruction_event", "stage4_ponk_skill_state"]:
		var before: Object = load(BASE + name + ".gd").new()
		var after: Object = load(LIVE + name + ".gd").new()
		before.rng.seed = 20260916
		after.rng.seed = 20260916
		before.reset()
		after.reset()
		if before.has_method("prewarm_assets"):
			before.prewarm_assets()
			after.prewarm_assets()
		var context := {"width": 760.0, "height": 750.0, "current_stage": 4,
			"ball_active": true, "waiting_for_serve": false, "boss_pos": Vector2(330, 25),
			"boss_paddle_size": Vector2(100, 40), "player_pos": Vector2(302.5, 700),
			"player_paddle_size": Vector2(155, 50), "ball_pos": Vector2(500, 500), "ball_vel": Vector2(4, -8)}
		var first_difference := -1
		var random_frames := 0
		for tick in range(900):
			if tick == 0 or tick == 500:
				for state: Object in [before, after]:
					match name:
						"stage4_bird_event": state.force_spawn_bird("right")
						"stage4_brazier_monk_event": state.spawn_smoke_grenade_monks_from_brazier()
						"stage4_moon_event": state.force_spawn_moon_fragments(4)
						"stage4_temple_destruction_event": state.start_destruction_animation("mobile")
						"stage4_ponk_skill_state":
							state.force_activate_illusion()
							state.force_activate_magnetic(context)
							state.force_activate_meditation(context)
			var random_before: int = before.rng.state
			before.update(1.0 / 60.0, context, {})
			after.update(1.0 / 60.0, context, {})
			if random_before != before.rng.state:
				random_frames += 1
			var a: Dictionary = before.get_actor_draw_context(true) if before.has_method("get_actor_draw_context") else before.get_snapshot()
			var b: Dictionary = after.get_actor_draw_context(true) if after.has_method("get_actor_draw_context") else after.get_snapshot()
			# Fragment IDs embed wall-clock milliseconds; exclude only that identity field.
			_strip_clock_ids(a)
			_strip_clock_ids(b)
			if name == "stage4_temple_destruction_event" and before.temple_destroyed:
				# Idle moon breathing is the existing wall-clock presentation oscillator.
				a.erase("stage4_moon_pulse_scale")
				b.erase("stage4_moon_pulse_scale")
			if JSON.stringify(a) != JSON.stringify(b) or before.rng.state != after.rng.state:
				first_difference = tick
				break
		var same := first_difference == -1
		passed = passed and same
		rows.append({"owner": name, "ticks": 900, "exact_rng_and_payloads": same, "first_difference": first_difference, "rng_advancing_frames": random_frames})
		before.reset()
		after.reset()
	return {"passed": passed, "owners": rows}

func _strip_clock_ids(value: Variant) -> void:
	if value is Dictionary:
		value.erase("fragment_id")
		for child: Variant in value.values():
			_strip_clock_ids(child)
	elif value is Array:
		for child: Variant in value:
			_strip_clock_ids(child)

extends SceneTree

const CASES := [
	["floor", "stage3_playfield_renderer"],
	["yeonmyo", "stage3_menhera_skill_effect_renderer"],
	["teddy", "stage3_variant_boss_renderer"],
	["teddy_body", "stage3_variant_boss_renderer"],
	["alice_body", "stage3_variant_boss_renderer"],
	["alice", "stage3_alice_mirror_presentation"],
]

class PixelCanvas extends Node2D:
	var renderer: Object
	var mode := ""
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 760, 750), Color("182030"))
		var context := {"width": 760.0, "height": 750.0, "stage3_psychoball_hitstop_active": true, "stage3_psychoball_hitstop_ratio": 0.6,
			"stage3_teddy_hug_ratio": 0.5, "ball_pos": Vector2(460, 350)}
		match mode:
			"floor":
				renderer._draw_background_pattern(self, 760.0, 750.0)
				renderer._draw_border(self, 760.0, 750.0, Vector2.ZERO)
			"yeonmyo":
				renderer._draw_psychoball_hitstop_flash(self, context, Vector2.ZERO)
			"teddy":
				renderer._draw_deadly_hug(self, context, Vector2.ZERO)
			"teddy_body":
				renderer._draw_teddy(self, context, Vector2.ZERO)
			"alice_body":
				renderer._draw_alice(self, context, Vector2.ZERO)
			"alice":
				renderer._draw_wave_bands(self, 21.0)
				renderer._draw_mirror_shards(self, 21.0)
				renderer._draw_concentric_waves(self, 21.0)
				renderer._draw_vignette(self, 0.8)
				renderer._draw_edge_plates(self, 0.8)
				renderer._draw_filled_cracks(self, 0.8, 21.0)
				renderer._draw_sparkles(self, 0.8, 21.0)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	if RenderingServer.get_rendering_device() == null:
		quit(1)
		return
	AudioServer.set_bus_mute(0, true)
	create_timer(90.0).timeout.connect(func(): quit(2))
	var output := "res://.godot/pw9_stage3/mobile_pixels"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var rows: Array = []
	var passed := _compare_mobile_replays(output)
	for spec: Array in CASES:
		var images: Array[Image] = []
		for baseline: bool in [true, false]:
			var path: String = ("res://.godot/pw9_stage3/baseline/" if baseline else "res://scripts/stages/stage3/") + str(spec[1]) + ".gd"
			var script: Script = load(path)
			var renderer: Object = script.new()
			if renderer.has_method("prewarm_assets"):
				renderer.prewarm_assets()
			else:
				while not renderer.prewarm_assets_step():
					pass
			var viewport := SubViewport.new()
			viewport.size = Vector2i(760, 750)
			viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(viewport)
			var canvas := PixelCanvas.new()
			canvas.renderer = renderer
			canvas.mode = spec[0]
			viewport.add_child(canvas)
			for frame in range(4):
				await process_frame
			await RenderingServer.frame_post_draw
			var captured := viewport.get_texture().get_image()
			images.append(captured)
			captured.save_png(ProjectSettings.globalize_path(output.path_join(str(spec[0]) + ("_base.png" if baseline else "_candidate.png"))))
			if renderer.has_method("clear_transient_canvas_items"):
				renderer.clear_transient_canvas_items()
			canvas.renderer = null
			viewport.queue_free()
			await process_frame
		var same := images[0].get_data() == images[1].get_data()
		passed = passed and same
		var base_hash := HashingContext.new()
		base_hash.start(HashingContext.HASH_SHA256)
		base_hash.update(images[0].get_data())
		var row := {"layer": spec[0], "baseline": "03d3ff860", "width": 760, "exact_pixels": same, "rgba_sha256": base_hash.finish().hex_encode()}
		rows.append(row)
		print("PW9_STAGE3_MOBILE_PIXELS ", JSON.stringify(row))
	var file := FileAccess.open(output.path_join("comparison.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(rows, "\t"))
	if passed:
		print("stage3_mobile_pixel_qa: ok")
	else:
		push_error("Stage 3 mobile pixels or RNG replay changed from baseline")
	root.get_node("ApplicationQuitCoordinator").request_quit(0 if passed else 1)


func _compare_mobile_replays(output: String) -> bool:
	var baseline: Script = load("res://.godot/pw9_stage3/baseline/stage3_boss_variant_skill_state.gd")
	var candidate: Script = load("res://scripts/stages/stage3/stage3_boss_variant_skill_state.gd")
	var rows: Array = []
	var passed := true
	for variant: String in ["yeonmyo", "teddy_bear", "alice"]:
		var before: Object = baseline.new()
		var after: Object = candidate.new()
		var context := {"current_stage": 3, "stage_boss_variant": variant,
			"width": 760.0, "height": 750.0, "ball_active": true,
			"waiting_for_serve": false, "boss_pos": Vector2(330.0, 25.0),
			"boss_paddle_width": 100.0, "boss_hitbox_height": 40.0,
			"player_pos": Vector2(302.5, 700.0), "player_paddle_size": Vector2(155.0, 50.0),
			"boss_score": 0, "player_score": 0, "ball_vel": Vector2(5.0, -12.0)}
		var first_difference := -1
		var active_frames := 0
		var live_clock_velocity_frames := 0
		var differences: Dictionary = {}
		for tick in range(1800):
			var rng_before := [before.rng.state, before.teddy_bear_state.rng.state, before.alice_state.rng.state]
			context.ball_pos = Vector2(380.0 + sin(tick * 0.03) * 300.0, 400.0 + cos(tick * 0.023) * 240.0)
			var a: Dictionary = before.update(0.05, context, {})
			var b: Dictionary = after.update(0.05, context, {})
			var hit_equal := true
			if tick % 120 == 0:
				hit_equal = JSON.stringify(before.register_boss_hit(context.ball_vel, context, {})) == JSON.stringify(after.register_boss_hit(context.ball_vel, context, {}))
			var draw_before: Dictionary = before.get_actor_draw_context(true)
			if rng_before != [before.rng.state, before.teddy_bear_state.rng.state, before.alice_state.rng.state]:
				active_frames += 1
			# Psychoball's established sine curve reads Time.get_ticks_msec().
			# Sequential owners may cross a millisecond boundary. Its live-clock
			# velocity is outside this RNG/snapshot seal; the parity smoke owns it.
			if variant == "yeonmyo" and before.get("_psychoball_state").overdrive_active:
				if a.has("ball_vel") or b.has("ball_vel"):
					live_clock_velocity_frames += 1
				a.erase("ball_vel")
				b.erase("ball_vel")
			var equal := hit_equal and JSON.stringify(a) == JSON.stringify(b)
			equal = equal and JSON.stringify(draw_before) == JSON.stringify(after.get_actor_draw_context(true))
			equal = equal and JSON.stringify(before.get_snapshot()) == JSON.stringify(after.get_snapshot())
			equal = equal and before.rng.state == after.rng.state
			equal = equal and before.teddy_bear_state.rng.state == after.teddy_bear_state.rng.state
			equal = equal and before.alice_state.rng.state == after.alice_state.rng.state
			equal = equal and before.alice_state.presentation_rng.state == after.alice_state.presentation_rng.state
			if not equal:
				first_difference = tick
				differences = {"result": _different_keys(a, b), "draw": _different_keys(draw_before, after.get_actor_draw_context(true)),
					"snapshot": _different_keys(before.get_snapshot(), after.get_snapshot()),
					"rng_equal": [before.rng.state == after.rng.state, before.teddy_bear_state.rng.state == after.teddy_bear_state.rng.state, before.alice_state.rng.state == after.alice_state.rng.state]}
				break
		var same := first_difference == -1 and active_frames > 0
		passed = passed and same
		var row := {"variant": variant, "width": 760, "baseline": "03d3ff860",
			"ticks": 1800, "step": 0.05, "hit_interval_ticks": 120, "rng_advancing_frames": active_frames,
			"exact_rng_draw_snapshot": same, "result_excluded_live_clock_velocity_frames": live_clock_velocity_frames,
			"first_difference": first_difference, "differences": differences}
		rows.append(row)
		print("PW9_STAGE3_MOBILE_REPLAY ", JSON.stringify(row))
		before.reset()
		after.reset()
	var file := FileAccess.open(output.path_join("replay_comparison.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(rows, "\t"))
	return passed


func _different_keys(a: Dictionary, b: Dictionary) -> Array:
	var keys: Array = []
	for key in a:
		if JSON.stringify(a[key]) != JSON.stringify(b.get(key)):
			keys.append(str(key))
	for key in b:
		if not a.has(key):
			keys.append(str(key))
	return keys

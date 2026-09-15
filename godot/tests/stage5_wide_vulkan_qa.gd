extends "res://tests/stage1_playfield_width_fx_clip_smoke.gd"

var _acceptance: Dictionary = {}

func _seed_verified_sparse_textures() -> void:
	# Optional HEAD-hash-verified QA hydration, without materializing sparse assets.
	var path := "res://.godot/pw9_stage5/verified_sources/manifest.json"
	if not FileAccess.file_exists(path):
		return
	var manifest: Array = JSON.parse_string(FileAccess.get_file_as_string(path))
	var loader := preload("res://scripts/resources/project_resource_loader.gd")
	for entry: Dictionary in manifest:
		_expect(FileAccess.get_sha256(entry.copy) == entry.sha256, "verified HEAD asset hash")
		var source := Image.load_from_file(ProjectSettings.globalize_path(entry.copy))
		loader.store_texture(entry.path, ImageTexture.create_from_image(source))

func _exercise_stage5(width: float) -> void:
	var state: Object = _module("stage5_hongryun_state")
	var machine: Object = _module("stage5_hongryun_fire_machine_event")
	_main.set("ball_active", true)
	_module("round_flow_state").begin_serve(Time.get_ticks_msec())
	_main.set("ball_vel", Vector2(10.0, -14.0))
	_main.set("ball_pos", Vector2(width * 0.80, 360.0))
	_main.set("ball_prev", _main.get("ball_pos"))
	_main.set("boss_pos", Vector2(width * 0.75, Policy.get_boss_lane_y(width)))
	await _capture("rally")
	var context: Dictionary = _module("ball_update_context").build_update_context(_main)
	context["waiting_for_serve"] = false
	state.fireball_projectiles = [{"pos": Vector2(width - 70.0, 440.0), "vel": Vector2(0.0, 10.0), "radius": state.FIREBALL_RADIUS}]
	state.update(1.0 / 60.0, context)
	_expect(state.fireball_projectiles.size() == 1, "right-wing projectile survives production update")
	machine.rng.seed = 52916
	machine.set_enraged_mode(true)
	machine.update(0.0, context)
	machine.active = true
	machine.phase = "machine_rise_wait"
	machine.timer_frames = machine.MACHINE_RISE_DELAY
	machine.update(1.0 / 60.0, context)
	machine.machine_scale = 1.0
	machine.door_open_percent = 1.0
	for tick in range(120):
		machine.update(1.0 / 60.0, context)
	await _capture("fire_machine")
	state.debug_force_inferno_ready()
	state.register_boss_paddle_contact(Vector2(0.0, -14.0), {}, context)
	_main.set("ball_pos", Vector2(width - 180.0, 150.0))
	_main.set("ball_prev", _main.get("ball_pos"))
	await _capture("inferno_charge")
	_expect(state.inferno_active and state.inferno_phase == 1, "real boss contact enters charge")
	state.inferno_phase = 2
	state.inferno_trail_elapsed_sec = 2.0
	state.inferno_trail_positions.clear()
	for index in range(30):
		state.inferno_trail_positions.append(Vector2(width - 190.0 + index * 8.0, 320.0 + index * 4.0))
	_main.set("ball_pos", state.inferno_trail_positions.back())
	_main.set("ball_prev", _main.get("ball_pos"))
	await _capture("inferno_trail_right_edge")
	var renderer: Object = _module("stage5_hongryun_actor_renderer").playfield_renderer
	var trail: Node = renderer._inferno_trail_fx_host
	_expect(trail != null and trail.visible, "production trail host visible at new right edge")
	var expected: Dictionary = Layout.new().build_game_layout(Vector2(_view), width, 750.0)
	var material: ShaderMaterial = trail.get("_head_material")
	_expect(bool(material.get_shader_parameter("screen_clip_enabled")), "production wide trail clip enabled")
	_expect((material.get_shader_parameter("screen_clip_max_px") as Vector2).is_equal_approx(expected.game_offset + expected.game_size), "production clip is full width")
	_acceptance["trail_clip_max_px"] = str(material.get_shader_parameter("screen_clip_max_px"))
	state.inferno_active = false
	state.inferno_phase = 0
	state.pending_inferno_burst_active = true
	state.pending_inferno_burst_pos = Vector2(width - 15.0, Policy.get_player_lane_y(width))
	await _capture("inferno_burst_right_edge")
	state.pending_inferno_burst_active = false
	await create_timer(0.12).timeout
	await _capture("inferno_burst_peak")
	var chrome: Dictionary = _module("scoreboard_renderer").get_top_bar_layout()
	_expect(not chrome.is_empty(), "production top bar is resident")
	var boss_box := Rect2(expected.game_offset + (_main.get("boss_pos") as Vector2) * float(expected.render_scale), Vector2(float(_main.get("boss_paddle_width")), float(_main.get("boss_hitbox_height"))) * float(expected.render_scale))
	var occlusion := _overlap_area(boss_box, chrome.get("board_rect", Rect2()))
	for region: Dictionary in chrome.get("regions", []):
		occlusion += _overlap_area(boss_box, region.rect)
	_acceptance["boss_occluded_area_px2"] = occlusion
	_expect(occlusion == 0.0, "boss row clears top bar")
	state.reset_round()
	machine.reset_round()
	renderer.reset()
	await _capture("reset")
	_expect(not trail.visible, "reset hides trail host")

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("PW9 Vulkan capture requires a real window")
		quit(2)
		return
	_expect(RenderingServer.get_rendering_device() != null, "Vulkan device")
	_stage = 5
	_variant = "hongryun"
	_full_bleed = true
	_view = Vector2i(1920, 1080)
	_output = "res://.godot/pw9_stage5/captures"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view="):
			var parts := arg.trim_prefix("--view=").split("x")
			_view = Vector2i(int(parts[0]), int(parts[1]))
		elif arg.begins_with("--stage="):
			_stage = int(arg.trim_prefix("--stage="))
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output))
	AudioServer.set_bus_mute(0, true)
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": "smasher", "runtime_id": "smasher", "name": "한미량"})
	selection.set_stage(_stage)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	_seed_verified_sparse_textures()
	_geometry()
	_main = MainScene.instantiate()
	root.add_child(_main)
	var ready := false
	for frame in range(7200):
		_geometry()
		await process_frame
		var warm: Object = _module("battle_boot_warmup_controller")
		if warm != null and warm.is_finished():
			ready = true
			break
		if frame % 600 == 0:
			print("PW9_PREWARM stage=", _stage, " frame=", frame)
	_expect(ready, "production prewarm")
	_expect(_module("stage5_hongryun_actor_renderer").boss_renderer.walk_texture != null, "HEAD Hongryun sprite resident; fallback is not acceptance")
	if not ready:
		await _finish()
		return
	_main.set_process(false)
	_main.set_physics_process(false)
	for key in ["penguin_logo_intro", "stage_landing_intro", "stage_ball_spawn_intro"]:
		var intro: Object = _module(key)
		if intro != null:
			if intro.has_method("reset"):
				intro.reset()
			intro.set("active", false)
	var flow: Object = _module("battle_scene_flow_controller")
	flow.set("_battle_initialized", true)
	flow.set("_stage_landing_intro_started", true)
	flow.set("_ball_spawn_intro_started", true)
	var tower: Object = _module("tower_ascent_flow_owner")
	tower.set("_map_overlay_active", false)
	tower.set("_map_overlay_closing", false)
	tower.set("_active", false)
	tower.set("_phase", 0)
	_module("match_score_state").configure_ember_goal(5, 5)
	var width := Policy.get_width(_main)
	_expect(int(_main.get("current_stage")) == _stage and width == 1334.0, "requested stage and wide production owner")
	_module("round_flow_state").prepare_serve_after_intro()
	_module("battle_scene_ball_update_driver").reset_ball(_main, _main.get("gameplay_modules"))
	_main.set("ball_pos", Vector2(width * 0.5, 650.0))
	_main.set("ball_prev", _main.get("ball_pos"))
	_main.set("ball_active", false)
	await _capture("serve")
	await _exercise_stage5(width)
	var floor_texture := _get_floor_texture()
	_expect(floor_texture != null, "production floor texture resident; no fallback acceptance")
	var layout: Dictionary = Layout.new().build_game_layout(Vector2(_view), width, 750.0)
	var context: Dictionary = _module("ball_update_context").build_update_context(_main)
	_expect(not context.get("hud_obstacles", []).is_empty(), "visible shared HUD collision geometry")
	var receipt := {"stage": _stage, "view": str(_view), "width": width,
		"field": str(Rect2(layout.game_offset, layout.game_size)), "reserved_y": str(Policy.get_layout_margins_y(width)),
		"boss_y": _main.get("boss_pos").y, "player_y": _main.get("player_pos").y,
		"hud_obstacles": context.get("hud_obstacles", []).size(), "renderer": RenderingServer.get_current_rendering_method(),
		"acceptance": _acceptance,
		"floor_texture_resident": floor_texture != null, "floor_source_size": str(floor_texture.get_size()) if floor_texture != null else "missing"}
	var file := FileAccess.open(_output.path_join("stage%d_%dx%d_geometry.json" % [_stage, _view.x, _view.y]), FileAccess.WRITE)
	file.store_string(JSON.stringify(receipt, "\t"))
	file.close()
	print("PW9_VULKAN ", JSON.stringify(receipt))
	context.clear()
	floor_texture = null
	flow = null
	tower = null
	await _finish()


func _get_floor_texture() -> Texture2D:
	match _stage:
		2:
			return _module("stage2_actor_renderer").playfield_renderer.center_source_texture
		3:
			return _module("stage3_actor_renderer").playfield_renderer.checker_texture_cache.get("760:750:0")
		4:
			return _module("stage4_actor_renderer").playfield_renderer.center_background
		5:
			return _module("stage5_hongryun_pillar_background").base_texture
		6:
			return _module("stage6_tetriser_pillar_background").base_texture
		7:
			return _module("stage7_akamu_pillar_background").field_texture
	return null

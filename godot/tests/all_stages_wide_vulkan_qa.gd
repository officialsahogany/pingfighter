extends "res://tests/stage1_playfield_width_fx_clip_smoke.gd"

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("PW9 Vulkan capture requires a real window")
		quit(2)
		return
	_expect(RenderingServer.get_rendering_device() != null, "Vulkan device")
	_full_bleed = true
	_view = Vector2i(1920, 1080)
	_output = "res://.godot/pw9/captures"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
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
	var width := Policy.get_width(_main)
	_expect(int(_main.get("current_stage")) == _stage and width == 1334.0, "requested stage and wide production owner")
	_module("round_flow_state").prepare_serve_after_intro()
	_module("battle_scene_ball_update_driver").reset_ball(_main, _main.get("gameplay_modules"))
	_main.set("ball_pos", Vector2(width * 0.5, 650.0))
	_main.set("ball_prev", _main.get("ball_pos"))
	_main.set("ball_active", false)
	await _capture("serve")
	var floor_texture := _get_floor_texture()
	_expect(floor_texture != null, "production floor texture resident; no fallback acceptance")
	var layout: Dictionary = Layout.new().build_game_layout(Vector2(_view), width, 750.0)
	var context: Dictionary = _module("ball_update_context").build_update_context(_main)
	_expect(not context.get("hud_obstacles", []).is_empty(), "visible shared HUD collision geometry")
	var receipt := {"stage": _stage, "view": str(_view), "width": width,
		"field": str(Rect2(layout.game_offset, layout.game_size)), "reserved_y": str(Policy.get_layout_margins_y(width)),
		"boss_y": _main.get("boss_pos").y, "player_y": _main.get("player_pos").y,
		"hud_obstacles": context.get("hud_obstacles", []).size(), "renderer": RenderingServer.get_current_rendering_method(),
		"floor_texture_resident": floor_texture != null, "floor_source_size": str(floor_texture.get_size()) if floor_texture != null else "missing"}
	var file := FileAccess.open(_output.path_join("stage%d_geometry.json" % _stage), FileAccess.WRITE)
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
		1:
			return _module("stage1_actor_renderer").playfield_renderer.get_floor_texture()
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

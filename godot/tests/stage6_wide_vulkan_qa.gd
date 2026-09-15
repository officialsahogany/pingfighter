extends "res://tests/all_stages_wide_vulkan_qa.gd"

var _receipts: Array = []

func _run() -> void:
	_expect(RenderingServer.get_rendering_device() != null, "real Vulkan device")
	_full_bleed = true
	_stage = 6
	_variant = "tetriser"
	_view = Vector2i(1920, 1080)
	_output = "res://.godot/pw9_stage6/captures"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view="):
			var parts := arg.trim_prefix("--view=").split("x")
			_view = Vector2i(int(parts[0]), int(parts[1]))
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output))
	AudioServer.set_bus_mute(0, true)
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": "smasher", "runtime_id": "smasher", "name": "한미량"})
	selection.set_stage(6)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	_geometry()
	_main = MainScene.instantiate()
	root.add_child(_main)
	current_scene = _main
	create_timer(240.0).timeout.connect(func(): quit(2))
	var ready := false
	for frame in range(7200):
		_geometry()
		await process_frame
		var warm: Object = _module("battle_boot_warmup_controller")
		if warm != null and warm.is_finished():
			ready = true
			break
		if frame % 600 == 0:
			print("PW9_STAGE6_PREWARM frame=", frame)
	_expect(ready, "production stage boot prewarm")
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
	_expect(width == 1334.0 and int(_main.get("current_stage")) == 6, "production stage 6 entry width")
	_module("round_flow_state").prepare_serve_after_intro()
	_module("battle_scene_ball_update_driver").reset_ball(_main, _main.get("gameplay_modules"))
	_main.set("ball_active", false)
	var state: Object = _module("stage6_tetriser_state")
	# Check the first post-boot draw before QA manually advances the stage owner.
	await _capture_stage("serve")
	_expect(_get_floor_texture() != null, "production floor asset resident")
	_expect(state.get_actor_draw_context().stage6_tetriser_cube.center == Vector2(width * 0.5, 375), "first visible cube uses width before forced QA updates")
	_module("round_flow_state").begin_serve(0)
	_main.set("ball_active", true)
	_main.set("boss_pos", Vector2(width * 0.80 - 50, Policy.get_boss_lane_y(width)))
	_main.set("boss_pos_prev", _main.get("boss_pos"))
	_main.set("ball_pos", Vector2(width * 0.78, 520))
	_main.set("ball_prev", _main.get("ball_pos"))
	_main.set("ball_vel", Vector2(-8, -15))
	var context: Dictionary = _module("battle_update_context").build_effects_context(_main, _main.get("gameplay_modules"))
	_expect(context.width == width, "production effects producer carries width")
	state.update(0.0, context)
	await _capture_stage("rally")
	state.debug_set_rng_seed(20260916)
	state.debug_set_gauge(200)
	state.debug_set_spawn_timer(0.0)
	state.get("_guard_state").debug_force_scheduler_ready()
	state.get("_wall_state").set("_timer_sec", 0.0)
	_tick_state(state, context, 0.1)
	await _capture_stage("grid_assembly")
	_tick_state(state, context, 1.5)
	await _capture_stage("grid_installed")
	var draw: Dictionary = state.get_actor_draw_context()
	var right_wall := 0.0
	for cell: Dictionary in draw.stage6_tetriser_wall_cells:
		right_wall = maxf(right_wall, cell.origin.x + 20)
	_expect(is_equal_approx(right_wall, width), "production grid occupies right edge")
	context.waiting_for_serve = true
	context.ball_active = false
	context.player_score = 4
	context.round_player_score = 4
	state.debug_force_crystal_shield_pending()
	_tick_state(state, context, 0.1)
	await _capture_stage("crystal_forming")
	_tick_state(state, context, 1.8)
	await _capture_stage("crystal_active")
	_expect(state.debug_is_crystal_shield_active(), "production shield formation completes")
	context.waiting_for_serve = false
	context.ball_active = true
	state.debug_set_gauge(500)
	_tick_state(state, context, 0.1)
	await _capture_stage("beam_charging")
	_tick_state(state, context, 0.9)
	await _capture_stage("beam_firing")
	_expect(state.debug_get_laser_state() == "firing", "production beam firing transition")
	state.reset_for_result()
	_module("stage6_tetriser_actor_renderer").playfield_renderer.clear_transient_canvas_items()
	await _capture_stage("cleanup")
	var file := FileAccess.open(_output.path_join("%s_%dx%d_geometry.json" % [_tag, _view.x, _view.y]), FileAccess.WRITE)
	file.store_string(JSON.stringify({"stage": 6, "variant": "tetriser", "renderer": RenderingServer.get_current_rendering_method(), "cases": _receipts}, "\t"))
	file.close()
	state = null
	context.clear()
	flow = null
	tower = null
	await _finish()

func _tick_state(state: Object, context: Dictionary, seconds: float) -> void:
	var remaining := seconds
	while remaining > 0.000001:
		var delta := minf(0.05, remaining)
		state.update(delta, context)
		remaining -= delta

func _capture_stage(label: String) -> void:
	await _capture(label)
	var width := Policy.get_width(_main)
	var layout: Dictionary = Layout.new().build_game_layout(Vector2(_view), width, 750.0)
	var chrome: Dictionary = _module("scoreboard_renderer").get_top_bar_layout()
	var boss := Rect2(layout.game_offset + _main.get("boss_pos") * layout.render_scale,
		Vector2(_main.get("boss_paddle_width"), _main.get("boss_hitbox_height")) * layout.render_scale)
	var actor: Object = _module("stage6_tetriser_actor_renderer")
	var boss_context := {"width": width, "boss_pos": _main.get("boss_pos"),
		"boss_paddle_size": Vector2(_main.get("boss_paddle_width"), _main.get("boss_hitbox_height"))}
	boss_context.merge(_module("stage6_tetriser_state").get_actor_draw_context(), true)
	var body: Rect2 = actor.boss_renderer.get_visual_rect(boss_context)
	body = Rect2(layout.game_offset + body.position * layout.render_scale, body.size * layout.render_scale)
	var occluded := 0.0
	if not chrome.is_empty():
		occluded = body.intersection(chrome.board_rect).get_area()
	_expect(occluded == 0, "whole boss sprite top strip occlusion=0 " + label)
	var renderer: Object = _module("stage6_tetriser_actor_renderer").playfield_renderer
	var clips: Dictionary = {}
	for key in ["_beam_fx_host", "_crystal_fx_host"]:
		var host: Control = renderer.get(key)
		if is_instance_valid(host) and host.visible:
			_expect(host.clip_contents and host.position.is_equal_approx(layout.game_offset) and host.size.is_equal_approx(layout.game_size), "actual FX host clip matches screen field " + key)
			clips[key] = _rect_data(Rect2(host.position, host.size))
	var draw: Dictionary = _module("stage6_tetriser_state").get_actor_draw_context()
	var hud_context: Dictionary = _module("battle_draw_context").build_pillar_scene_context(_main, Vector2(_view), layout, 0.35)
	var hud: Object = _module("stage6_tetriser_pillar_scene_drawer").hud_scene_drawer
	hud.prepare_top_bar_currency(hud_context, _main.get("gameplay_modules"), layout.game_offset, layout.game_size)
	hud._sync_boss_card_avoid_rect_for_boss_hud(hud_context, _main.get("gameplay_modules"), layout.game_offset, layout.game_size)
	hud_context.merge(_module("stage6_tetriser_state").get_hud_context(), true)
	var cards: Dictionary = _module("stage6_tetriser_boss_skill_hud_renderer").build_card_layout(hud_context)
	_expect(cards.get("rects", []).size() == 4, "four production boss cards visible " + label)
	var tray := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd").get_tray_rect(cards.get("stack_rect", Rect2()), hud_context)
	var card_overlap := tray.intersection(hud_context.get("top_bar_currency_rect", Rect2())).get_area()
	if not chrome.is_empty():
		card_overlap += tray.intersection(chrome.board_rect).get_area()
	_expect(card_overlap == 0, "card top strip occlusion=0 " + label)
	var receipt := {"phase": label, "view": [_view.x, _view.y], "width": width,
		"field": _rect_data(Rect2(layout.game_offset, layout.game_size)), "boss": _rect_data(boss), "boss_sprite": _rect_data(body),
		"boss_top_strip_overlap_px2": occluded, "card_top_strip_overlap_px2": card_overlap,
		"card_tray": _rect_data(tray), "fx_clips": clips,
		"cube": str(draw.stage6_tetriser_cube.center), "wall_cells": draw.stage6_tetriser_wall_cells.size(),
		"tetrominoes": draw.stage6_tetriser_tetrominoes.size(), "beam": draw.stage6_tetriser_laser,
		"shield_phase": draw.stage6_tetriser_crystal_shield_phase}
	_receipts.append(receipt)
	renderer = null
	actor = null
	boss_context.clear()
	hud = null
	hud_context.clear()
	print("PW9_STAGE6_GEOMETRY ", JSON.stringify(receipt))

func _finish() -> void:
	# Let the real quit owner retire current_scene before releasing GPU caches.
	_main = null
	if _failures.is_empty():
		print("stage6_wide_vulkan_qa: ok")
	else:
		for failure in _failures:
			push_error(failure)
	root.get_node("ApplicationQuitCoordinator").request_quit(0 if _failures.is_empty() else 1)

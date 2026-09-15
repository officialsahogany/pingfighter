extends "res://tests/all_stages_wide_vulkan_qa.gd"

var _receipts: Array = []

func _run() -> void:
	_expect(RenderingServer.get_rendering_device() != null, "real Vulkan device")
	_full_bleed = true
	_stage = 7
	_variant = "akamu_rigo"
	_view = Vector2i(1920, 1080)
	_output = "res://.godot/pw9_stage7/captures"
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
	selection.set_stage(7)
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
			print("PW9_STAGE7_PREWARM frame=", frame)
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
	var video: Object = _module("stage7_akamu_prebattle_presentation")
	video.reset_for_result()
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
	_expect(width == 1334.0 and int(_main.get("current_stage")) == 7, "production stage 7 entry width")
	_module("round_flow_state").prepare_serve_after_intro()
	_module("battle_scene_ball_update_driver").reset_ball(_main, _main.get("gameplay_modules"))
	_main.set("ball_active", false)
	var score: Object = _module("match_score_state")
	score.configure_ember_goal(5, 5)
	_module("scoreboard_state").sync_score_rules(score, null)
	_module("battle_scene_effects_update_driver").update_effects(_main, _main.get("gameplay_modules"), 0.0)
	var state: Object = _module("stage7_akamu_state")
	state.debug_seed_rng(20260916)
	await _capture_stage("serve")
	_expect(_get_floor_texture() != null, "production floor asset resident")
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
	_expect(state.debug_start_clone_cast(context, true), "clone production cast")
	_tick_state(state, context, 1.2)
	state.debug_spawn_shuriken(Vector2(width * 0.80, 340), Vector2(width * 0.80, 700))
	await _capture_stage("clones_shuriken")
	state.reset_round()
	_expect(state.debug_start_cloud(context, {}, true), "cloud production cast")
	_tick_state(state, context, 1.15)
	await _capture_stage("cloud")
	_expect(state.debug_get_cloud_snapshot().field_active, "production cloud active")
	state.reset_round()
	_expect(state.debug_start_escape(context, {}, 0.8), "escape production start")
	_tick_state(state, context, 0.1)
	await _capture_stage("escape")
	state.reset_round()
	state.debug_force_complete_awakening(_main.get("boss_pos"))
	await _capture_stage("awakened")
	state.debug_set_superspeed_cooldown_remaining(0)
	state.debug_set_gauge(500)
	_expect(state.debug_start_superspeed(context), "superspeed production start")
	await _capture_stage("superspeed_freeze")
	_tick_state(state, context, 0.5)
	state.notify_superspeed_dash_started(_main.get("boss_pos"), Vector2(100, 40), 1, width - 100, 12.0)
	_tick_state(state, context, 0.1)
	await _capture_stage("superspeed")
	state.reset_for_result()
	_module("stage7_akamu_actor_renderer").playfield_renderer.clear_transient_canvas_items()
	await _capture_stage("cleanup")
	# Exercise the production video layout owner at the same acceptance resolution.
	video._sync_host_layout(_main, _main.get("gameplay_modules"))
	var layout: Dictionary = Layout.new().build_game_layout(Vector2(_view), width, 750.0)
	var clip: Dictionary = video.get_host_for_test().get_clip_snapshot()
	_expect(clip.clip_size.is_equal_approx(layout.game_size), "prebattle video clip uses live width")
	var file := FileAccess.open(_output.path_join("%s_%dx%d_geometry.json" % [_tag, _view.x, _view.y]), FileAccess.WRITE)
	file.store_string(JSON.stringify({"stage": 7, "variant": _variant, "renderer": RenderingServer.get_current_rendering_method(), "cases": _receipts}, "\t"))
	file.close()
	state = null
	context.clear()
	video = null
	flow = null
	tower = null
	await _finish()

func _tick_state(state: Object, context: Dictionary, seconds: float) -> void:
	var remaining := seconds
	while remaining > 0.000001:
		var delta := minf(0.05, remaining)
		var result: Dictionary = state.update(delta, context)
		if result.get("boss_pos", null) is Vector2:
			_main.set("boss_pos", result.boss_pos)
			_main.set("boss_pos_prev", result.boss_pos)
		remaining -= delta

func _capture_stage(label: String) -> void:
	await _capture(label)
	var width := Policy.get_width(_main)
	var layout: Dictionary = Layout.new().build_game_layout(Vector2(_view), width, 750.0)
	var chrome: Dictionary = _module("scoreboard_renderer").get_top_bar_layout()
	_expect(not chrome.is_empty(), "production top strip geometry published " + label)
	var boss_pos: Vector2 = _main.get("boss_pos")
	var body: Rect2 = _module("stage7_akamu_actor_renderer").boss_renderer.get_visual_rect({"width": width, "boss_pos": boss_pos, "boss_paddle_size": Vector2(100, 40)})
	_expect(body.position.y >= Policy.get_boss_lane_y(width), "complete boss body below top strip " + label)
	body = Rect2(layout.game_offset + body.position * layout.render_scale, body.size * layout.render_scale)
	var occluded := 0.0
	if not chrome.is_empty():
		occluded = body.intersection(chrome.board_rect).get_area()
	_expect(occluded == 0, "whole boss sprite top strip occlusion=0 " + label)
	var renderer: Object = _module("stage7_akamu_actor_renderer").playfield_renderer
	var clips: Dictionary = {}
	for key in ["_afterimage_fx_host", "_cloud_veil_fx_host"]:
		var host: Node2D = renderer.get(key)
		if is_instance_valid(host) and host.visible:
			_expect(key != "_cloud_veil_fx_host" or label == "cloud", "cloud retires when logical state clears " + label)
			var clip: Control = host.get("_playfield_clip")
			_expect(clip.clip_contents and clip.size == Vector2(width, 750), "actual FX logical clip " + key)
			_expect(host.position.is_equal_approx(layout.game_offset) and host.scale.is_equal_approx(Vector2.ONE * layout.render_scale), "actual FX framebuffer transform " + key)
			clips[key] = _rect_data(Rect2(host.position, clip.size * host.scale))
	var hud_context: Dictionary = _module("battle_draw_context").build_pillar_scene_context(_main, Vector2(_view), layout, 0.35)
	var hud: Object = _module("stage7_akamu_pillar_scene_drawer").hud_scene_drawer
	hud.prepare_top_bar_currency(hud_context, _main.get("gameplay_modules"), layout.game_offset, layout.game_size)
	hud._sync_boss_card_avoid_rect_for_boss_hud(hud_context, _main.get("gameplay_modules"), layout.game_offset, layout.game_size)
	hud_context.merge(_module("stage7_akamu_state").get_hud_context(null, hud_context), true)
	var cards: Dictionary = _module("stage7_akamu_boss_skill_hud_renderer").build_card_layout(hud_context)
	var expected_cards := 4 if _module("stage7_akamu_state").debug_is_awakened() else 3
	_expect(cards.get("rects", []).size() == expected_cards, "production boss cards visible " + label)
	var tray := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd").get_tray_rect(cards.get("stack_rect", Rect2()), hud_context)
	var card_overlap := tray.intersection(hud_context.get("top_bar_currency_rect", Rect2())).get_area()
	if not chrome.is_empty():
		card_overlap += tray.intersection(chrome.board_rect).get_area()
		for region: Dictionary in chrome.get("regions", []):
			card_overlap += tray.intersection(region.rect).get_area()
			occluded += body.intersection(region.rect).get_area()
	_expect(occluded == 0, "boss clears every top strip region " + label)
	_expect(card_overlap == 0, "card top strip occlusion=0 " + label)
	var receipt := {"phase": label, "view": [_view.x, _view.y], "width": width,
		"field": _rect_data(Rect2(layout.game_offset, layout.game_size)), "boss_sprite": _rect_data(body),
		"boss_top_strip_overlap_px2": occluded, "card_top_strip_overlap_px2": card_overlap,
		"card_tray": _rect_data(tray), "fx_clips": clips}
	_receipts.append(receipt)
	print("PW9_STAGE7_GEOMETRY ", JSON.stringify(receipt))

func _finish() -> void:
	_main = null
	if _failures.is_empty():
		print("stage7_wide_vulkan_qa: ok")
	else:
		for failure in _failures:
			push_error(failure)
	root.get_node("ApplicationQuitCoordinator").request_quit(0 if _failures.is_empty() else 1)

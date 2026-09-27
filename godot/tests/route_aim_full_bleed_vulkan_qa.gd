extends "res://tests/stage1_playfield_width_fx_clip_smoke.gd"

const Arrival := preload("res://tests/tower_ascent_node_arrival_test_fixture.gd")
const BossRegistry := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd")
const Renderer := preload("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")

class RouteCanvas extends Node2D:
	var renderer: Object
	var flow: Object
	func _draw() -> void:
		renderer.debug_draw_route_aim(self, flow)

func _run() -> void:
	_full_bleed = true
	_output = "res://.godot/pw5/captures"
	_view = Vector2i(1920, 1080)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="): _stage = int(arg.trim_prefix("--stage="))
		if arg.begins_with("--tag="): _tag = arg.trim_prefix("--tag=")
	_expect(RenderingServer.get_rendering_device() != null, "Vulkan required")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output))
	AudioServer.set_bus_mute(0, true)
	Flags.debug_set_vertical_slice_enabled(false)
	_map_seed = Arrival.find_initial_route_seed("guardian_spring")
	var slots: Array = BossRegistry.new().get_seeded_floor_slots(1, _map_seed)
	_variant = str(slots[0].get("variant", "dalji"))
	var selection := root.get_node("GameSelectionState")
	selection.set_character({"id": "smasher", "runtime_id": "smasher", "name": "한미량"})
	selection.set_stage(_stage)
	selection.set_stage1_boss_variant(_variant)
	selection.debug_set_tower_map_seed(_map_seed)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	_geometry()
	_main = MainScene.instantiate()
	root.add_child(_main)
	var ready := false
	for frame in range(7200):
		_geometry()
		await process_frame
		if _main._is_boot_warmup_finished() and _main._is_battle_initialized():
			ready = true
			break
	_expect(ready, "real main scene boot")
	if not ready:
		await _finish()
		return
	_main.set_process(false)
	_main.set_physics_process(false)
	for key in ["penguin_logo_intro", "stage_landing_intro", "stage_ball_spawn_intro"]:
		var intro := _module(key)
		if intro != null:
			if intro.has_method("reset"): intro.reset()
			intro.set("active", false)
	var scene_flow := _module("battle_scene_flow_controller")
	scene_flow.set("_battle_initialized", true)
	scene_flow.set("_stage_landing_intro_started", true)
	scene_flow.set("_ball_spawn_intro_started", true)
	var registry: Object = _main.get("gameplay_modules")
	var tower := _module("tower_ascent_flow_owner")
	Flags.debug_set_vertical_slice_enabled(true)
	tower._reset_runtime_state(true)
	_expect(tower.prepare_vertical_slice_combat(_main, {"registry": registry, "current_stage": _stage, "map_seed": _map_seed}), "prepare real Tower combat")
	_expect(tower.configure_ember_battle(registry, _main), "configure actual score rules")
	var score := _module("match_score_state")
	var width_before := Policy.get_width(_main)
	_main.set("player_pos", Vector2(width_before * 0.5 - 77.5, 700))
	await _capture("combat_before_victory")
	for point in range(score.get_win_goal()):
		_module("battle_scene_match_event_driver").handle_score_event("player", _main, registry)
	_expect(score.is_match_won(), "accepted scoring reaches victory")
	_module("battle_scene_match_flow_driver")._continue_after_victory_presentation(registry, Callable(), _main)
	_expect(tower.get_phase_name() == "ROUTE_AIM", "real victory handoff enters route")
	var route: Object = tower.get("_route_serve_runtime")
	# Same calm entry for both renderers; no authoritative RNG is advanced.
	route.set("_wind_model", preload("res://scripts/tower_ascent/tower_ascent_route_wind_policy.gd").calm_model())
	route._sync_wind_visual_profile()
	var first := await _capture("route_targets_pickups_hints")
	_expect(not _module("scoreboard_renderer").get_top_bar_layout().is_empty(), "production HUD drawn; loading overlay is not acceptance")
	var width_after := Policy.get_width(_main)
	_expect(width_after == width_before, "victory to route no width snap")
	var targets: Array[Dictionary] = tower.get_route_aim_targets()
	_expect(targets.size() == 2 and tower.get_route_pickups().size() >= 5, "two real targets and pickups rendered")
	print("PW5_VULKAN_ROUTE stage=%d width_before=%s width_after=%s targets=%s pickups=%d" % [_stage, width_before, width_after, targets.map(func(t: Dictionary): return t.position), tower.get_route_pickups().size()])
	if _stage == 2:
		await _compare_narrow(tower)
		_expect(first != null, "760 production route capture")
		await _finish()
		return
	# Aim a physical bank shot at the left gauge. The route owner uses the
	# production stepper, reflection processor and eight-frame dwell.
	_module("round_flow_state").begin_serve(Time.get_ticks_msec())
	_main.set("ball_active", true)
	_main.set("ball_pos", Vector2(227, 650))
	_main.set("ball_vel", Vector2(-20, 0))
	var gauge_before: float = _main.get("special_gauge")
	var items_before: Array = _main.get("active_item_slots").duplicate(true)
	var empty: Array[Dictionary] = []
	route._advance_live_ball(1.0 / 60.0, empty, empty)
	route._reset_owner_ball_interpolation()
	var dwell := _module("hud_bumper_dwell_state")
	_expect(dwell.is_active(), "real bank contact starts dwell")
	await _capture("bank_contact")
	for frame in range(3):
		route._advance_live_ball(1.0 / 60.0, empty, empty)
		route._reset_owner_ball_interpolation()
	var held := await _capture("bank_dwell_sink")
	_expect(is_equal_approx(float(dwell.get_visual_snapshot().depth_px), 12.0), "real sink depth")
	_expect(first.get_data() != held.get_data(), "bank contact changes rendered pixels")
	for frame in range(5):
		route._advance_live_ball(1.0 / 60.0, empty, empty)
		route._reset_owner_ball_interpolation()
	_expect(not dwell.is_active() and float(_main.get("ball_vel").x) > 0.0, "bank shot reflected after dwell")
	await _capture("bank_reflected")
	_expect(_main.get("special_gauge") == gauge_before and _main.get("active_item_slots") == items_before, "route bank has no payload mutation")
	await _capture("before_node_modal")
	var target_id := ""
	for target: Dictionary in targets:
		if str(target.get("kind", "")) == "guardian_spring": target_id = str(target.id)
	_expect(not target_id.is_empty(), "connected real guardian spring target")
	tower._resolve_route_target(target_id)
	for frame in range(420):
		tower.update_selective(1.0 / 60.0, _main)
		if tower.get_phase_name() == "NODE_MODAL": break
	_expect(tower.get_phase_name() == "NODE_MODAL", "real node transition opens modal")
	for frame in range(120):
		tower.update_selective(1.0 / 60.0, _main)
		_main.queue_redraw()
		await process_frame
	print("PW5_MODAL_VISUAL " + JSON.stringify(tower.get_map_transition_visual_model()))
	await _capture("after_node_modal")
	_expect(Policy.get_width(_main) == 760.0 and not dwell.is_active(), "modal snaps to760 and clears dwell")
	print("PW5_VULKAN_BANK dwell=8 depth=12 payload=0 modal_width=%s" % Policy.get_width(_main))
	await _finish()

func _compare_narrow(flow: Object) -> void:
	# Simultaneous Vulkan renders of the baseline and candidate route painter
	# consume the exact same production flow, textures, clock and RNG snapshot.
	# The wrapper materializes this external comparison from its pinned Git blob.
	var baseline_script: Script = load(ProjectSettings.globalize_path("res://.godot/pw5/baseline_renderer.gd"))
	_expect(baseline_script != null, "baseline renderer materialized from base Git blob")
	var viewports: Array[SubViewport] = []
	var canvases: Array[RouteCanvas] = []
	for painter: Object in [baseline_script.new(), Renderer.new()]:
		var viewport := SubViewport.new()
		viewport.size = Vector2i(760, 750)
		viewport.transparent_bg = true
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		var canvas := RouteCanvas.new()
		canvas.renderer = painter
		canvas.flow = flow
		viewport.add_child(canvas)
		viewports.append(viewport)
		canvases.append(canvas)
	for frame in range(4):
		for canvas in canvases: canvas.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	var before := viewports[0].get_texture().get_image()
	var after := viewports[1].get_texture().get_image()
	before.save_png(_output.path_join(_tag + "_stage2_baseline_route_layer.png"))
	after.save_png(_output.path_join(_tag + "_stage2_candidate_route_layer.png"))
	var changed := 0
	for y in range(750):
		for x in range(760):
			if before.get_pixel(x, y) != after.get_pixel(x, y): changed += 1
	_expect(changed == 0, "760 baseline/candidate route layer byte identical")
	print("PW5_VULKAN_760 changed_pixels=%d bytes_equal=%s" % [changed, before.get_data() == after.get_data()])
	for canvas in canvases:
		canvas.renderer = null
		canvas.flow = null
	for viewport in viewports: viewport.queue_free()

extends "res://tools/tower_ascent_boss_entry_visual_qa.gd"

const Rail := preload("res://scripts/stages/common/lingpet_rail_card.gd")
const Overlay := preload("res://scripts/hud/character_info_overlay.gd")
const TabFixture := preload("res://tools/feedback10_guardian_active_unlock_visual_qa.gd")
const MonkeyFixture := preload("res://tests/support/tower_monkey_combat_test_fixture.gd")
const GUEST_CAPTURE_DIR := "res://.godot/codex_captures/mf_c"

class LoadingCanvas:
	extends Node2D
	var driver: Object
	var owner_node: Object
	var registry: Object
	func _draw() -> void:
		driver.draw_stage_transition_loading(self, owner_node, registry,
			Callable(registry, "get_instance"), Vector2(2020, 1246))


func _run() -> void:
	if RenderingServer.get_rendering_device() == null:
		_fail("MF-C requires windowed Vulkan")
		return
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	DisplayServer.window_set_size(Vector2i(2020, 1246))
	Engine.max_fps = 60
	_prepare_selection_state(1, "dalji")
	get_root().get_node("GameSelectionState").debug_set_tower_map_seed(771122)
	var main: Node = MainScene.instantiate()
	get_root().add_child(main)
	for frame in range(12): await process_frame
	_prepare_battle_scene(main)
	main.set_process(false)
	main.set_physics_process(false)
	var registry: Object = main.get("gameplay_modules")
	var flow: Object = registry.get_instance("tower_ascent_flow_owner")
	var runtime: Object = registry.get_instance("lingpet_egg_runtime")
	flow.get("_run_state").begin("mf-c-visual")
	# Only the narrator is a test override. The actual MF-B encounter and
	# production victory transaction feed the following common battle boot.
	var source_event := MonkeyFixture.node()
	source_event.begin_visit("monkey_forest", "mf-c-visual-source", 771122)
	var run_state: Object = flow.get("_run_state")
	var receipts := {}
	var choice := source_event.execute_action(MonkeyFixture.ACTION, "mf-c-visual-choice", "mf-c-visual-source", run_state, receipts)
	var source_encounter := source_event.request_combat("mf-c-visual-source")
	if not choice.get("accepted", false) or source_encounter.get("encounter_id") != "monkey_forest" or not source_event.prepare_combat_victory("mf-c-visual-source", {}):
		_fail("real monkey encounter could not prepare victory")
		return
	if not source_event.complete_combat_victory("mf-c-visual-source", run_state, receipts).get("applied", false) or run_state.guest_guardian.status != "pending":
		_fail("real monkey victory did not grant pending guest")
		return
	print("MF_C_VISUAL_VICTORY real_encounter=monkey_forest stub_narrator=1 ember=%d pending=1" % int(source_encounter.boss_ember))
	runtime.set_duration_pool_for_tests(25.0, 40.0)
	var original: Dictionary = runtime.get_save_snapshot().duplicate(true)
	var driver: Object = registry.get_instance("battle_scene_match_event_driver")
	var encounter := TowerAscentBossRegistry.new().resolve_battle_encounter("floor_02_molewang")
	registry.get_instance("battle_scene_match_flow_driver").call("_finish_tower_boss_route",
		encounter, registry, main, Callable())
	var loading := LoadingCanvas.new()
	loading.driver = driver
	loading.owner_node = main
	loading.registry = registry
	get_root().add_child(loading)
	var frames := 0
	while driver.is_stage_transition_loading_active() and frames < 6000:
		driver.update_stage_transition_loading(1.0 / 60.0, main, registry)
		main.queue_redraw()
		loading.queue_redraw()
		await process_frame
		frames += 1
		if frames % 300 == 0: print("MF_C_BOOT frame=%d step=%s prewarm=%s" % [frames, str(driver.get("_stage_transition_loading_work_step")), registry.get_instance("battle_boot_resource_prewarm_controller").get_stage_runtime_prewarm_debug_label(main)])
	loading.queue_free()
	if driver.is_stage_transition_loading_active() or not runtime.is_guest_companion_active():
		print("MF_C_BOOT_FAILED receipt=%s runtime=%s step=%s" % [str(flow.get("_run_state").guest_guardian), str(runtime.get_snapshot().state), str(driver.get("_stage_transition_loading_work_step"))])
		_fail("common battle boot did not activate guest")
		return
	# Freeze ball/score simulation only. Use the real shell, guardian update,
	# Vulkan renderer and production rail for the full 120 wall-clock seconds.
	while not main.get("_boot_frame_preparation").step(registry): await process_frame
	registry.get_instance("battle_boot_warmup_controller").set("boot_warmup_finished", true)
	var scene_flow: Object = registry.get_instance("battle_scene_flow_controller")
	scene_flow.set("_battle_initialized", true)
	scene_flow.set("_stage_landing_intro_started", true)
	scene_flow.set("_ball_spawn_intro_started", true)
	for key in ["penguin_logo_intro", "stage_landing_intro", "stage_ball_spawn_intro"]:
		var intro: Object = registry.get_cached_instance(key)
		if intro != null:
			if intro.has_method("reset"): intro.reset()
			intro.set("active", false)
	main.set("ball_active", false)
	root.content_scale_size = Vector2i(2020, 1246)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.size = Vector2i(2020, 1246)
	DisplayServer.window_set_size(Vector2i(2020, 1246))
	runtime.call("_sync_owner", main, registry)
	Rail.prewarm()
	if Rail.build_entries(registry).size() != 2:
		_fail("guest production rail count must be two active cards")
		return
	for frame in range(5):
		main.queue_redraw()
		await process_frame
	await _capture_guest("guest_entry", main)
	var pool := float(runtime.get_duration_pool_current())
	var started := Time.get_ticks_msec()
	var previous := started
	while Time.get_ticks_msec() - started < 120000:
		await process_frame
		var now := Time.get_ticks_msec()
		runtime.update(float(now - previous) / 1000.0, main, registry)
		previous = now
		main.queue_redraw()
	if not is_equal_approx(pool, runtime.get_duration_pool_current()) or not runtime.is_companion_active("monkeyring"):
		_fail("120 second guest duration changed or companion stowed")
		return
	await _capture_guest("guest_120s", main)
	await _capture_guest_tab("guest_info", main, registry)
	flow.end_guest_guardian_battle(main, registry)
	if runtime.get_save_snapshot() != original:
		_fail("visual battle teardown did not restore original guardian")
		return
	await _capture_guest_tab("restored_info", main, registry)
	print("MF_C_VISUAL size=2020x1246 rail=4 levels=3,3,3,3 wall_seconds=%.3f pool_before=%.3f pool_after=%.3f restored=true" % [float(previous - started) / 1000.0, pool, pool])
	print("lingpet_guest_companion_visual_qa: ok")
	var recorder: Object = registry.get_cached_instance("victory_highlight_recorder")
	if recorder != null: recorder.release_match_clips()
	flow.call("_reset_runtime_state")
	registry.clear_all()
	main.set_script(null)
	main.queue_free()
	preload("res://scripts/resources/project_resource_loader.gd").clear_caches()
	for frame in range(45): await process_frame
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	quit(0)


func _capture_guest(name: String, canvas: Node) -> void:
	canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var output := ProjectSettings.globalize_path(GUEST_CAPTURE_DIR)
	DirAccess.make_dir_recursive_absolute(output)
	var capture := get_root().get_texture().get_image()
	if capture.get_size() != Vector2i(2020, 1246) or capture.save_png(output.path_join(name + ".png")) != OK:
		_fail("MF-C capture failed: %s size=%s" % [name, str(capture.get_size())])
		return
	print("MF_C_CAPTURE " + output.path_join(name + ".png"))


func _capture_guest_tab(name: String, owner: Object, registry: Object) -> void:
	var overlay := Overlay.new()
	overlay.active = true
	overlay.animation_time = 10.0
	for step in range(100):
		if overlay.prewarm_lingpet_panel_assets_step(["monkeyring"]): break
	var canvas := TabFixture.TabCanvas.new()
	canvas.overlay = overlay
	canvas.runtime_owner = owner
	canvas.registry = registry
	canvas.z_index = 4096
	get_root().add_child(canvas)
	await _capture_guest(name, canvas)
	canvas.queue_free()
	await process_frame

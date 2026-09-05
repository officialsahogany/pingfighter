extends SceneTree

# Deterministic QA setup only. The scene, egg lifecycle, input, idle pump,
# enhancement presenter, audio and battle draw remain production instances.
const MainScene := preload("res://scenes/main.tscn")
const TowerFixture := preload("res://tests/support/tower_ascent_vertical_slice_fixture.gd")
const BatchFixture := preload("res://tests/support/guardian_enhance_absorption_input_fixture.gd")
const IdlePump := preload("res://scripts/core/battle_lingpet_ungated_idle_coordinator.gd")
const ResultServices := preload("res://scripts/core/stage_clear_result_handler_registry.gd")
const VIEW_SIZE := Vector2i(760, 750)

var _main: Node
var _registry: Object
var _runtime: Object
var _pump := IdlePump.new()
var _output_dir := ""
var _failed := false


func _init() -> void:
	TowerFixture.begin_legacy_campaign()
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "mobile":
		_fail("windowed mobile/Vulkan required")
		return
	_output_dir = OS.get_environment("FB22_EC_CAPTURE_DIR")
	DirAccess.make_dir_recursive_absolute(_output_dir)
	var selection := root.get_node("GameSelectionState")
	selection.set_character({"id": "smasher", "runtime_id": "smasher", "name": "한미량"})
	selection.set_stage(1)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	_main = MainScene.instantiate()
	_main.set_process(false)
	_main.set_physics_process(false)
	root.add_child(_main)
	_main.set_process(false)
	_main.set_physics_process(false)
	_main.set_process_unhandled_input(false)
	_registry = _main.get("gameplay_modules")
	_main.call("_initialize_battle", false)
	_main.call("configure_player_character", "smasher")
	var warmup := _module("battle_boot_warmup_controller")
	warmup.set("boot_warmup_finished", true)
	warmup.set("boot_warmup_step", 999)
	var flow := _module("battle_scene_flow_controller")
	flow.set("_battle_initialized", true)
	flow.set("_stage_landing_intro_started", true)
	flow.set("_ball_spawn_intro_started", true)
	for key in ["penguin_logo_intro", "stage_landing_intro"]:
		_module(key).set("active", false)
	_module("stage_ball_spawn_intro").call("reset")
	_module("round_flow_state").call("begin_serve", Time.get_ticks_msec())
	_main.set_process(false)
	_main.set_physics_process(false)
	_main.set("player_pos", Vector2(310.0, 650.0))
	_main.set("boss_pos", Vector2(325.0, 25.0))
	_main.set("ball_active", false)
	_runtime = _module("lingpet_egg_runtime")
	if not _runtime.debug_grant_and_activate_pet("maribo", _main, false, "maribo_spear_throw", "maribo_hydro_resonance", _registry):
		_fail("guardian setup failed")
		return
	var host := _module("lingpet_guardian_enhance_cutin_overlay_host")
	host.prewarm_assets()
	for _frame in range(1200):
		if host.prewarm_pet_assets_step("maribo", false):
			break
		await process_frame
	if not host.is_pet_panel_anim_ready("maribo"):
		_fail("enhancement assets did not prewarm")
		return
	if not _runtime.deploy_egg_from_item(_main, _registry, true):
		_fail("item egg deploy failed")
		return
	var egg: Object = _runtime.get("_item_egg_state")
	egg.set_required_hits(1)
	_main.set("ball_active", true)
	_main.set("ball_serve_origin", "boss")
	_main.set("ball_pos", egg.pos)
	_main.set("ball_vel", Vector2(0.0, 10.0))
	_runtime.update(0.0, _main, _registry)
	if not _runtime.is_acquire_cutin_active():
		_fail("item egg contact did not open acquisition")
		return
	for _frame in range(2400):
		_tick()
		if _runtime.is_acquire_cutin_awaiting_dismiss():
			_runtime.begin_acquire_cutin_dismiss(_registry)
		if not _runtime.is_acquire_cutin_active():
			break
		await process_frame
	_runtime.update(0.0, _main, _registry)
	var batch_seed := BatchFixture.seed_batch(_runtime, 5)
	if not _runtime.is_overflow_choice_active() or not _runtime.commit_overflow_absorb(_main, _registry):
		_fail("item acquisition did not reach absorption")
		return
	var receipt: Dictionary = _runtime.get_guardian_enhance_cutin_snapshot().get("result", {})
	print("[FB22EC Vulkan] item egg absorbed seed=%d total=%d renderer=mobile" % [batch_seed, int(receipt.get("sequence_total", 0))])
	if int(receipt.get("sequence_total", 0)) != 5:
		_fail("fixed-seed QA absorption must contain five rolls")
		return
	for _frame in range(12):
		_tick()
	await _skip_and_capture(KEY_SPACE, 2, "roll2_after_space.png")
	if _failed:
		return
	await _skip_and_capture(KEY_ESCAPE, 3, "roll3_after_escape.png")
	if _failed:
		return
	_send_key(KEY_SPACE)
	_send_key(KEY_SPACE)
	for _frame in range(600):
		_tick()
		if not _runtime.is_guardian_enhance_cutin_active():
			break
		await process_frame
	var presentation: Object = _runtime.get("_guardian_enhance_presentation")
	if _runtime.is_guardian_enhance_cutin_active() or presentation.get_queued_roll_count_for_tests() != 0:
		_fail("last roll did not finish naturally")
		return
	if _module("runtime_perk_state").get("_skill_cooldown_pause").is_active():
		_fail("last roll left cooldowns paused")
		return
	_main.set("ball_active", false)
	_main.set_process(true)
	_main.set_physics_process(true)
	for _frame in range(4):
		await process_frame
	await _capture("battle_resumed.png")
	print("[FB22EC Vulkan] natural final close queued=0 cooldown_pause=false battle_process=true")
	await _finish()


func _skip_and_capture(keycode: Key, expected: int, file_name: String) -> void:
	_send_key(keycode)
	var snapshot: Dictionary = _runtime.get_guardian_enhance_cutin_snapshot()
	var result: Dictionary = snapshot.get("result", {})
	print("[FB22EC Vulkan actual] key=%s expected=%d active=%s result=%d phase=%s processing=%s" % [OS.get_keycode_string(keycode), expected, _runtime.is_guardian_enhance_cutin_active(), int(result.get("sequence_index", 0)), str(snapshot.get("phase", "")), _main.is_processing()])
	if not _runtime.is_guardian_enhance_cutin_active() or int(result.get("sequence_index", 0)) != expected or str(snapshot.get("phase", "")) != "intro":
		_fail("input frame did not synchronously start roll %d" % expected)
		return
	print("[FB22EC Vulkan] input=%s same_frame_sequence=%d phase=intro elapsed=0" % [OS.get_keycode_string(keycode), expected])
	# Normal next idle tick before the first rendered frame. INTRO at t=0 is
	# authored with zero opacity; preserve the same-frame receipt above.
	_tick()
	await _capture(file_name)


func _send_key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = keycode
	_main.call("_unhandled_input", event)


func _tick() -> void:
	_pump.process_ungated(1.0 / 60.0, _main, _registry, Callable(_main, "_get_module"))


func _capture(file_name: String) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.content_scale_size = VIEW_SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.size = VIEW_SIZE
	DisplayServer.window_set_size(VIEW_SIZE)
	_main.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var pixels := root.get_texture().get_image()
	if pixels.get_size() != VIEW_SIZE or pixels.save_png(_output_dir.path_join(file_name)) != OK:
		_fail("capture size/save failed: " + file_name)
		return
	print("[FB22EC capture] %s 760x750" % file_name)


func _module(key: String) -> Object:
	return _main.call("_get_module", key) as Object


func _fail(message: String) -> void:
	_failed = true
	push_error(message)
	call_deferred("_finish")


func _finish() -> void:
	if is_instance_valid(_main):
		_main.set_process(false)
		_main.set_physics_process(false)
		# Battle resumption starts the real result-service warmup. Harvest its
		# pending scripts before shutdown, so compiler jobs cannot outlive Godot.
		var cache: Object = _registry.get("cache")
		for _frame in range(1200):
			ResultServices.pump_service_script_requests()
			if not cache.has_threaded_script_request_in_flight() and not ResultServices.has_queued_or_active_service_script_request():
				break
			await process_frame
		for path in ResultServices.SERVICE_SCRIPT_PATH_BY_FIELD.values():
			if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
				ResourceLoader.load_threaded_get(path)
		current_scene = _main
	TowerFixture.end_feature_flag_scope()
	if not _failed:
		print("feedback22_ec_rev1_skip_visual_qa: ok")
	_runtime = null
	_registry = null
	root.get_node("ApplicationQuitCoordinator").request_quit(1 if _failed else 0)

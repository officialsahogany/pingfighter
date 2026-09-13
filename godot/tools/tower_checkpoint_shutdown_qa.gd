extends SceneTree

var _failures: Array[String] = []
var _checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_expect(OS.get_user_data_dir().get_file().begins_with("tower_s10_quit_"), "private user directory before any gameplay")
	_expect(DisplayServer.get_name() != "headless" and RenderingServer.get_current_rendering_driver_name() == "vulkan", "real Vulkan window")
	if not _failures.is_empty(): _finish(); return
	var selection := root.get_node("GameSelectionState")
	selection.set_character({"id": "ufo_player", "runtime_id": "smasher", "name": "한미량"})
	selection.set_stage(2)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	_expect(change_scene_to_file("res://scenes/main.tscn") == OK, "production main scene starts")
	var deadline := Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < deadline:
		if current_scene != null and current_scene._is_boot_warmup_finished() and current_scene._is_battle_initialized(): break
		await process_frame
	_expect(current_scene != null and current_scene._is_boot_warmup_finished() and current_scene._is_battle_initialized(), "actual battle boot completed before quit")
	if not _failures.is_empty(): _finish(); return
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(2020, 1246)
	deadline = Time.get_ticks_msec() + 60000
	while not _battle_visible() and Time.get_ticks_msec() < deadline: await process_frame
	_expect(_battle_visible(), "production landing and ball-spawn intros completed before capture")
	if not _failures.is_empty(): _finish(); return
	for frame in range(120): await process_frame
	var service := root.get_node("TowerRunSaveCoordinator")
	# A deterministic reject reaches the real worker in this rendered process.
	var rejected: Dictionary = service.request_snapshot({"invalid_s10_probe": true}, selection.get_selection())
	deadline = Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < deadline and not rejected.completion.get_status().terminal: await process_frame
	_expect(rejected.completion.get_status().state == "rejected", "rendered quit has a terminal rejected save")
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	var path := OS.get_environment("S10_QUIT_CAPTURE")
	_expect(picture != null and picture.get_size() == Vector2i(2020, 1246) and picture.save_png(path) == OK, "production framebuffer saved at acceptance resolution")
	print("S10_QUIT_RENDER scene=%s stage=%d nodes=%d resources=%d capture=%s" % [current_scene.scene_file_path, current_scene.current_stage, get_node_count(), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), path])
	_finish()

func _battle_visible() -> bool:
	if current_scene == null: return false
	var getter := Callable(current_scene, "_get_module")
	var readiness: Object = current_scene._get_module("battle_scene_readiness_controller")
	if not readiness.is_mobile_touch_scene_ready(getter, current_scene._is_battle_initialized(), current_scene._is_stage_landing_intro_started()): return false
	var spawn: Object = current_scene._get_module("stage_ball_spawn_intro")
	return not spawn.is_overlay_active()

func _finish() -> void:
	print("S10_QUIT_CHECKS assertions=%d failures=%s ember=%s" % [_checks, JSON.stringify(_failures), OS.get_environment("TOWER_ASCENT_EMBER_RULES")])
	root.get_node("ApplicationQuitCoordinator").request_quit(0 if _failures.is_empty() else 1)

func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)

extends "res://tests/tower_ascent_map_overlay_input_smoke.gd"


func _run() -> void:
	_live = true
	_output_dir = OS.get_environment("VICTORY_MAP_QA_OUTPUT")
	DirAccess.make_dir_recursive_absolute(_output_dir)
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	LanguageSettings.set_test_locale_override("ko")
	_expect(RenderingServer.get_rendering_device() != null, "QA requires windowed Vulkan")
	await _prepare_main_scene()
	var dimensions := Vector2i(760, 750) if OS.get_environment("VICTORY_MAP_QA_SIZE") == "small" else Vector2i(2020, 1246)
	_container.size = Vector2(dimensions)
	DisplayServer.window_set_size(dimensions)
	DisplayServer.window_set_title("Victory reward / result map preview QA")
	_main.visible = true
	_main.set_process_unhandled_input(true)
	_expect(_flow.prepare_vertical_slice_combat(_main, {"registry": _registry, "map_seed": 83521}), "QA combat graph prepares")
	_flow.get("_floor_reveal_state").begin_if_needed(2, 1)
	var loot: Object = _registry.get_instance("victory_loot_phase_state")
	var pick: Object = loot.get("_reward_pick_state")
	_expect(pick.start(_main, _registry, Callable(), {}), "QA production reward board starts")
	loot.set("active", true)
	loot.set("_owner", _main)
	loot.set("_registry", _registry)
	pick.update(1.0)
	pick.set("selected_index", 1)
	var choices_before: Array = pick.get("choices").duplicate(true)
	var spent_before: Array = pick.get("spent_flags").duplicate()
	await _capture_preview("reward_before")
	_viewport.push_input(_key_event(KEY_M), true)
	_expect(_flow.is_map_overlay_read_only(), "QA reward M opens read-only")
	await _settle_preview()
	await _capture_preview("reward_map")
	_viewport.push_input(_key_event(KEY_M), true)
	await _settle_preview()
	_expect(pick.get("selected_index") == 1 and pick.get("choices") == choices_before and pick.get("spent_flags") == spent_before, "QA reward selection/history preserved")
	await _capture_preview("reward_restored")
	loot.reset()
	var result_screen: Object = _registry.get_instance("stage_clear_result_screen")
	var shell: Object = result_screen.get("_scene_shell_handler")
	var scene: Control = shell.spawn_scene(_main, {
		"player_score": 7, "boss_score": 2, "current_stage": 4,
		"selected_character_type": "smasher", "reward_plan": {}, "stage_reward_snapshot": {},
		"runtime_perk_owner": _main, "runtime_perk_registry": _registry,
		"driven_by_controller": true,
	}, {})
	result_screen.set("_scene_node", scene)
	result_screen.set("_pending_owner", _main)
	result_screen.set("_pending_registry", _registry)
	result_screen.set("active", true)
	scene.set_process(false)
	scene.set("_scroll_phase", "visible")
	scene.set("_scroll_timer", 0.95)
	scene.set("_scroll_position_offset", Vector2(0, 37))
	scene.grab_focus()
	await _capture_preview("result_before")
	_viewport.push_input(_key_event(KEY_M), true)
	_expect(_flow.is_map_overlay_read_only(), "QA result M opens read-only")
	await _settle_preview()
	await _capture_preview("result_map")
	_viewport.push_input(_key_event(KEY_ESCAPE), true)
	await _settle_preview()
	_expect(result_screen.is_active() and scene.get("_scroll_position_offset") == Vector2(0, 37), "QA result scroll and active state preserved")
	await _capture_preview("result_restored")
	result_screen.reset()
	_flow.call("_reset_runtime_state")
	_registry.clear_all()
	_registry = null
	_flow = null
	_main.set_script(null)
	_main = null
	_container.queue_free()
	await process_frame
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	LanguageSettings.set_test_locale_override("")
	ProjectResourceLoader.clear_caches()
	if _failures.is_empty():
		print("victory_reward_result_map_preview_visual_qa: ok size=%s captures=6" % dimensions)
	else:
		for failure in _failures:
			push_error(failure)
	quit(0 if _failures.is_empty() else 1)


func _settle_preview() -> void:
	var terminal_idle := preload("res://scripts/core/battle_terminal_overlay_idle_coordinator.gd").new()
	for _step in range(45):
		if not terminal_idle.process_idle(STEP, _main, _registry, Callable(_main, "_get_module")):
			_flow.update_selective(STEP, _main)
	_main.request_battle_redraw()
	await process_frame


func _capture_preview(label: String) -> void:
	_main.request_battle_redraw()
	_main.call("_flush_battle_redraw_request")
	await process_frame
	await RenderingServer.frame_post_draw
	var capture := _viewport.get_texture().get_image()
	var colors: Dictionary = {}
	for y in range(1, 10):
		for x in range(1, 10):
			var sample_x := int(float(capture.get_width() * x) / 10.0)
			var sample_y := int(float(capture.get_height() * y) / 10.0)
			colors[capture.get_pixel(sample_x, sample_y).to_rgba32()] = true
	_expect(colors.size() > 20, "QA must render content rather than an empty viewport: " + label)
	_expect(capture.save_png(_output_dir.path_join(label + ".png")) == OK, "QA capture saves: " + label)
	print("[VictoryMapCapture] %s" % _output_dir.path_join(label + ".png"))

extends SceneTree

const MainScene := preload("res://scenes/main.tscn")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Rail := preload("res://scripts/stages/common/lingpet_rail_card.gd")

var _main: Node
var _registry: Object
var _failed := false
var _output := ""


func _init() -> void:
	Flags.debug_set_vertical_slice_enabled(false)
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "mobile":
		push_error("FB23-B requires windowed mobile/Vulkan")
		quit(1)
		return
	_output = OS.get_environment("FB23_B_CAPTURE_DIR")
	DirAccess.make_dir_recursive_absolute(_output)
	var selection := root.get_node("GameSelectionState")
	selection.set_character({"id": "smasher", "runtime_id": "smasher", "name": "한미량"})
	selection.set_stage(1)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	_main = MainScene.instantiate()
	root.add_child(_main)
	_registry = _main.get("gameplay_modules")
	var warmup := _module("battle_boot_warmup_controller")
	for _frame in range(7200):
		if bool(warmup.get("boot_warmup_finished")):
			break
		await process_frame
	if not bool(warmup.get("boot_warmup_finished")):
		push_error("FB23-B production boot warmup timed out")
		quit(1)
		return
	print("FB23-B production boot warmup complete")
	_main.set_process(false)
	_main.set_physics_process(false)
	_main.set_process_unhandled_input(false)
	_main.call("_initialize_battle", false)
	_main.set_process(false)
	_main.set_physics_process(false)
	_main.call("configure_player_character", "smasher")
	_module("battle_boot_warmup_controller").set("boot_warmup_finished", true)
	_module("battle_boot_warmup_controller").set("boot_warmup_step", 999)
	var battle_flow := _module("battle_scene_flow_controller")
	for key in ["_battle_initialized", "_stage_landing_intro_started", "_ball_spawn_intro_started"]:
		battle_flow.set(key, true)
	for key in ["penguin_logo_intro", "stage_landing_intro"]:
		_module(key).set("active", false)
	_module("stage_ball_spawn_intro").call("reset")
	_module("round_flow_state").call("begin_serve", Time.get_ticks_msec())
	_main.set("ball_active", false)
	_main.set("player_pos", Vector2(310, 650))
	_main.set("boss_pos", Vector2(325, 25))
	_set_size(Vector2i(2020, 1246))
	var picker := _module("lingpet_debug_picker")
	picker.toggle(_main)
	for index in range(picker._get_entries().size()):
		if picker.get_pet_id_for_tests(index) == "maribo":
			picker._select_pet_index(index, _main)
	for key in [KEY_E, KEY_SPACE, KEY_R, KEY_X, KEY_SPACE, KEY_V]:
		picker.handle_input(_key(key), _main, _registry, Vector2(2020, 1246))
	await _capture("f7_two_active_two_passive_2020x1246.png", Vector2i(2020, 1246))
	_set_size(Vector2i(1456, 1086))
	await _capture("f7_two_active_two_passive_1456x1086.png", Vector2i(1456, 1086))
	_set_size(Vector2i(2020, 1246))
	picker.handle_input(_key(KEY_ENTER), _main, _registry, Vector2(2020, 1246))
	var runtime := _module("lingpet_egg_runtime")
	for _frame in range(2400):
		runtime.advance_acquire_cutin(0.05, _registry)
		if runtime.is_acquire_cutin_awaiting_dismiss():
			runtime.begin_acquire_cutin_dismiss(_registry)
		if not runtime.is_acquire_cutin_active():
			break
		await process_frame
	var snapshot: Dictionary = runtime.get_snapshot()
	if runtime.is_acquire_cutin_active() or str(snapshot.get("companion_skill_id_1", "")).is_empty() or Rail.build_entries(_registry).size() != 2:
		_failed = true
		push_error("FB23-B live HUD missing second skill")
	runtime._sync_owner(_main, _registry)
	await _capture("battle_hud_two_skills_2020x1246.png", Vector2i(2020, 1246))
	print("FB23-B HUD: primary=%s second=%s" % [snapshot.get("companion_skill_id", ""), snapshot.get("companion_skill_id_1", "")])
	var stage_picker := _module("stage_debug_picker")
	stage_picker.toggle(_main)
	await _capture("f5_combat_tab_2020x1246.png", Vector2i(2020, 1246))
	stage_picker.handle_input(_key(KEY_TAB), _main, _registry, Vector2(2020, 1246))
	await _capture("f5_npc_tab_expanded_2020x1246.png", Vector2i(2020, 1246))
	Flags.debug_set_vertical_slice_enabled(true)
	var flow := _module("tower_ascent_flow_owner")
	for kind in ["guardian_spring", "scripted_event"]:
		stage_picker.open = true
		for index in range(stage_picker.npc_rows.size()):
			if str(stage_picker.npc_rows[index]["kind"]) == kind:
				stage_picker.selected_npc_index = index
		stage_picker.handle_input(_key(KEY_ENTER), _main, _registry, Vector2(2020, 1246))
		print("FB23-B NPC entered: kind=%s phase=%s synthetic=%s" % [kind, flow.get_phase(), flow._debug_npc_node])
		for _frame in range(2400):
			flow.update_selective(0.05, _main)
			if flow.get_phase() == flow.PHASE_NODE_MODAL:
				break
			await process_frame
		for _frame in range(90):
			flow.update_selective(1.0 / 60.0, _main)
			await process_frame
		if flow.get_node_modal_kind() != kind or not flow.is_active() or stage_picker.open or flow._debug_npc_node.is_empty():
			_failed = true
			push_error("FB23-B live NPC entry failed: " + kind)
		await _capture("npc_" + kind + "_2020x1246.png", Vector2i(2020, 1246))
		print("FB23-B NPC before exit: kind=%s phase=%s synthetic=%s" % [kind, flow.get_phase(), flow._debug_npc_node])
		flow._confirm_node_modal_action({"id": "end_work", "enabled": true})
		if flow.get_phase() != flow.PHASE_ROUTE_AIM or not flow._debug_npc_node.is_empty():
			_failed = true
			push_error("FB23-B live NPC end_work failed: " + kind)
	flow._finish_callback = Callable()
	flow._finish_vertical_slice()
	# The production Spring state owns an attached Node. Detach it while the
	# scene tree is unlocked, before the main-scene teardown frees its owner.
	var spring_fx: Node = flow._node_modal_state._guardian_spring_presentation.get_ritual_fx_host()
	if spring_fx != null:
		spring_fx.call("detach_from_parent")
	Flags.debug_clear_vertical_slice_override()
	current_scene = _main
	if not _failed:
		print("feedback23_b_debug_pickers_visual_qa: ok captures=7 renderer=mobile")
	root.get_node("ApplicationQuitCoordinator").request_quit(1 if _failed else 0)


func _capture(file_name: String, size: Vector2i) -> void:
	for _frame in range(8):
		_main.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	var pixels := root.get_texture().get_image()
	if pixels.get_size() != size or pixels.save_png(_output.path_join(file_name)) != OK:
		_failed = true
		push_error("FB23-B capture size/save failed: " + file_name)
	else:
		print("FB23-B capture: " + file_name)


func _set_size(size: Vector2i) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.content_scale_size = size
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.size = size
	DisplayServer.window_set_size(size)


func _module(key: String) -> Object:
	return _main.call("_get_module", key) as Object


func _key(code: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event

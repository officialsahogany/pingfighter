extends SceneTree

const Fixture := preload("res://tests/support/tower_ascent_run_save_fixture.gd")
const Store := preload("res://scripts/tower_ascent/tower_ascent_run_save_store.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const Runtime := preload("res://scripts/characters/runtime_perk_state.gd")
const VIEW := Vector2i(2020, 1246)

var _failures: Array[String] = []
var _checks := 0
var _token := ""


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--s4-token="): _token = argument.trim_prefix("--s4-token=")
	if not _token.begins_with("tower_s4_visual_") or not OS.get_user_data_dir().replace("\\", "/").ends_with("/" + _token):
		push_error("S4 visual private userdir guard rejected")
		quit(1)
		return
	call_deferred("_run")


func _run() -> void:
	_expect(DisplayServer.get_name() != "headless" and RenderingServer.get_current_rendering_driver_name() == "vulkan", "real windowed Vulkan required")
	Flags.debug_set_vertical_slice_enabled(true)
	Language.set_test_locale_override("ko")
	root.size = VIEW
	root.content_scale_size = VIEW
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var fixture := Fixture.new()
	var snapshots := fixture.build(OS.get_user_data_dir())
	for failure in fixture.failures: _expect(false, failure)
	var snapshot: Dictionary = snapshots.NODE_MODAL
	var runtime := Runtime.new()
	runtime.runtime_skill_levels["common_bulk_up"] = 2
	var build: Dictionary = snapshot.get("build_state", {}).duplicate(true)
	build.runtime_perk_snapshot = runtime.build_unlock_save_snapshot()
	snapshot.build_state = build
	var store := Store.new()
	_expect(bool(store.save(fixture.session(snapshot), snapshot).ok), "private visual save committed")
	var menu := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	await _frames(8)
	var reveal := menu.get_node("RevealLayer")
	_expect(reveal.has_method("_finish_reveal"), "production menu reveal controller is available")
	if not reveal.has_method("_finish_reveal"):
		await _capture("baseline_menu_reveal_unavailable")
		current_scene = null
		menu.queue_free()
		await _frames(4)
		_finish("baseline_menu_reveal_unavailable")
		return
	reveal.call("_finish_reveal")
	await _frames(12)
	_expect(menu.run_controls.new_button.visible and menu.start_button.text == "이어하기", "Continue and New Journey visible")
	await _capture("continue_new_journey")
	menu.run_controls.new_button.pressed.emit()
	await _frames(4)
	_expect(menu.run_controls.is_confirmation_open(), "confirmation modal visible")
	await _capture("new_journey_confirmation")
	menu.run_controls.cancel_button.pressed.emit()
	if OS.get_cmdline_user_args().has("--s4-menu-only"):
		menu.call("_stop_main_menu_bgm")
		menu.call("_stop_start_transition_sfx")
		current_scene = null
		menu.queue_free()
		await _frames(4)
		_finish("menu_only")
		return
	var entry: RefCounted = menu.run_entry
	menu.call("_on_start_pressed")
	var deadline := Time.get_ticks_msec() + 300000
	var sampled_frames := 0
	var logo_frames := 0
	while entry.state not in ["active", "failed"] and Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene == null: continue
		if is_instance_valid(menu) and current_scene == menu: continue
		var live_registry: Object = current_scene.get("gameplay_modules")
		if live_registry == null: continue
		var logo: Object = live_registry.get_cached_instance("penguin_logo_intro")
		if logo == null: continue
		sampled_frames += 1
		if logo.is_active(): logo_frames += 1
		if sampled_frames in [1, 4, 12, 36]:
			root.mode = Window.MODE_WINDOWED
			root.size = VIEW
			root.content_scale_size = VIEW
			await _capture("s7_resume_loading_%03d" % sampled_frames)
	_expect(sampled_frames > 0 and logo_frames == 0, "S7 resume has no logo across rendered loading frames")
	print("S7_VULKAN_LOGO sampled_frames=%d logo_frames=%d" % [sampled_frames, logo_frames])
	_expect(entry.state == "active" and entry.activation_count == 1, "real menu to battle bootstrap activates resume once: " + entry.failure_reason)
	if entry.state == "active" and current_scene != null:
		var battle := current_scene
		var registry: Object = battle.get("gameplay_modules")
		var tower: Object = registry.get_instance("tower_ascent_flow_owner")
		var perks: Object = registry.get_instance("runtime_perk_state")
		_expect(tower.get_current_node_id() == snapshot.current_node_id and tower.get_map_seed() == snapshot.map_seed, "actual battle uses saved graph and node")
		_expect(int(perks.runtime_skill_levels.get("common_bulk_up", 0)) == 2, "saved perk survives real bootstrap reset")
		_expect(tower.is_active() and tower.blocks_battle_physics(), "real restored modal owns battle pause")
		# Production window settings are applied during bootstrap. Re-apply only
		# the acceptance capture size afterwards, then let layout/redraw settle.
		root.mode = Window.MODE_WINDOWED
		root.size = VIEW
		root.content_scale_size = VIEW
		await _frames(25)
		await _capture("resumed_node_modal")
		var menu_audio := preload("res://scripts/audio/main_menu_audio_controller.gd")
		_expect(root.get_node_or_null(menu_audio.PRELOADED_BGM_PLAYER_NAME) == null, "S7 actual root menu player released")
		var audio: Object = registry.get_instance("game_audio")
		var player: AudioStreamPlayer = audio.call("_get_bgm_player", audio.get_current_bgm_name())
		_expect(player != null and player.playing, "S7 actual resumed destination BGM playing")
		# Teardown the QA's modal while the tree is still mutable. Direct engine
		# quit during guardian presentation otherwise hits its existing host
		# destructor while the viewport is already removing children.
		tower.call("_reset_runtime_state")
		registry.clear_all()
		current_scene = null
		battle.queue_free()
		await _frames(4)
	_finish("full_resume")


func _finish(scope: String) -> void:
	print("S4_VULKAN_CHECKS scope=%s assertions=%d failures=%s userdir=%s" % [scope, _checks, JSON.stringify(_failures), OS.get_user_data_dir()])
	if _failures.is_empty(): print("S4_VULKAN_CHILD: ok")
	Flags.debug_clear_vertical_slice_override()
	Language.set_test_locale_override("")
	quit(0 if _failures.is_empty() else 1)


func _frames(count: int) -> void:
	for _frame in range(count): await process_frame


func _capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var path := OS.get_user_data_dir().path_join(label + ".png")
	_expect(frame != null and frame.get_size() == VIEW, "capture size: " + label)
	if frame != null:
		_expect(frame.save_png(path) == OK, "capture saved: " + label)
		print("S4_VULKAN_CAPTURE " + path)


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)

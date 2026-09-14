extends SceneTree

const Store := preload("res://scripts/tower_ascent/tower_ascent_run_save_store.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Context := preload("res://scripts/characters/runtime_perk_character_context.gd")
const Common := preload("res://scripts/characters/common_skill_catalog.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const VIEW := Vector2i(2020, 1246)
var failures: Array[String] = []
var assertions := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	check(OS.get_user_data_dir().get_file().begins_with("tower_s12_visual_"), "private visual user directory")
	check(DisplayServer.get_name() != "headless" and RenderingServer.get_current_rendering_driver_name() == "vulkan", "real windowed Vulkan")
	if not failures.is_empty(): finish(); return
	Flags.debug_set_vertical_slice_enabled(true)
	Language.set_test_locale_override("ko")
	var source := Store.new()
	source.set_save_path(OS.get_environment("S12_INPUT_SLOT"))
	var loaded := source.load()
	check(bool(loaded.get("found", false)), "read separate writer's durable map slot")
	if not failures.is_empty(): finish(); return
	var store := Store.new()
	if OS.get_environment("S12_VISUAL_OMIT_EQUIPPED") == "1":
		loaded.snapshot.build_state.erase("equipped_skill_snapshot")
	check(bool(store.save(loaded.session, loaded.snapshot).get("ok", false)), "install into private menu slot")
	var menu := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	for frame in range(12): await process_frame
	menu.get_node("RevealLayer").call("_finish_reveal")
	for frame in range(12): await process_frame
	check(menu.start_button.text == "이어하기", "production menu offers Continue")
	var entry: RefCounted = menu.run_entry
	menu.call("_on_start_pressed")
	var deadline := Time.get_ticks_msec() + 240000
	while entry.state not in ["active", "failed"] and Time.get_ticks_msec() < deadline:
		await process_frame
	check(entry.state == "active" and entry.activation_count == 1, "menu -> main production resume active: " + entry.failure_reason)
	if entry.state != "active": finish(); return
	var battle := current_scene
	var registry: Object = battle.get("gameplay_modules")
	var character := str(loaded.session.runtime_character_id)
	var config: Object = registry.get_instance(Context.new().get_skill_config_key(character))
	check(config.is_skill_equipped(Common.DALJI_VISION_CHAIN_TOP_ID), "learned Chosik survives full bootstrap")
	var tower: Object = registry.get_instance("tower_ascent_flow_owner")
	check(tower.get_current_node_id() == loaded.snapshot.current_node_id and tower.get_phase_name() == "NODE_MODAL", "saved NODE_MODAL activated")
	var info: Object = registry.get_instance("character_info_overlay")
	root.mode = Window.MODE_WINDOWED
	root.size = VIEW
	root.content_scale_size = VIEW
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	info.prewarm_assets(battle, registry, Callable(registry, "get_instance"), true, Vector2(VIEW))
	# The same public overlay owner used by TAB renders through main's real draw.
	info.open(battle, registry)
	for frame in range(20):
		battle.request_battle_redraw()
		await process_frame
	check(info.is_active(), "actual character-info overlay active")
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	var path := OS.get_environment("S12_CAPTURE")
	check(picture != null and picture.get_size() == VIEW and picture.save_png(path) == OK, "production framebuffer captured")
	print("S12_VULKAN character=%s scene=%s phase=%s equipped=%s capture=%s" % [character, battle.scene_file_path, tower.get_phase_name(), JSON.stringify(config.get_snapshot().equipped_skills), path])
	info.close()
	# Leave frame_post_draw and finish the production close animation before
	# invoking normal application teardown from a process callback.
	await create_timer(0.5).timeout
	finish()


func finish() -> void:
	print("S12_VULKAN_CHECKS assertions=%d failures=%s ember=%s" % [assertions, JSON.stringify(failures), OS.get_environment("TOWER_ASCENT_EMBER_RULES")])
	root.get_node("ApplicationQuitCoordinator").request_quit(0 if failures.is_empty() else 1)


func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition: failures.append(message)

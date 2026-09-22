extends SceneTree

# 열화병 / 화조뢰 / 용염토식이 공유하는 화염 지대(molotov fire zone) 실창 캡처.
#
# 생산 전투 씬(스테이지 1)을 부팅해 실제 active_item_runtime.trigger_molotov_fire_zone
# 으로 지대를 스폰하고, 생산 throw_controller 를 프레임 단위로 밟으면서 폭발
# 직후·전성기·중반·소멸 직전을 같은 창에서 찍는다. 미학 판정과 리디자인 전후
# 비교용이며 수치 게이트는 두지 않는다(캡처 크기·저장 실패만 RED).

const MainScene := preload("res://scenes/main.tscn")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const ZONE_CENTER := Vector2(660.0, 45.0)
const CAPTURE_FRAMES := [2, 8, 30, 75, 120, 145]
const CROP_HALF := Vector2(230.0, 150.0)

var _main: Node
var _runtime: Object
var _failure := ""
var _output_dir := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_rendering_device() == null:
		_finish("molotov fire zone QA requires a real Vulkan window")
		return
	_output_dir = _resolve_output_dir()
	DirAccess.make_dir_recursive_absolute(_output_dir)
	_prepare_selection_state()
	_main = MainScene.instantiate()
	_runtime = _get_module(_main, "active_item_runtime")
	if _runtime == null:
		_finish("active_item_runtime module missing")
		return
	while not _runtime.prewarm_initialization_step(true):
		pass
	root.add_child(_main)
	_set_view_geometry()
	var warmup: Object = _get_module(_main, "battle_boot_warmup_controller")
	var deadline := Time.get_ticks_msec() + 180000
	while warmup != null and not warmup.boot_warmup_finished and Time.get_ticks_msec() < deadline:
		_set_view_geometry()
		await process_frame
	if warmup != null and not warmup.boot_warmup_finished:
		_finish("production battle warmup timed out")
		return
	_prepare_battle_scene(_main)
	_main.set_process(false)
	_main.set_physics_process(false)
	_set_view_geometry()
	for _frame in range(3):
		_main.request_battle_redraw()
		_main.queue_redraw()
		await process_frame
	var field_width: float = PlayfieldWidthPolicy.get_width(_main)
	var zone_center := Vector2(field_width * 0.5, ZONE_CENTER.y)
	_runtime.trigger_molotov_fire_zone(zone_center, _main, _main.gameplay_modules, true)
	var throw_controller: Object = _runtime.get("throw_controller")
	if throw_controller == null:
		_finish("throw_controller missing after trigger")
		return
	var zones: Array = throw_controller.get("molotov_fire_zones")
	if zones.is_empty():
		_finish("production trigger did not append a molotov fire zone")
		return
	for frame in range(150):
		_set_view_geometry()
		throw_controller.update(_main, _main.gameplay_modules, 1.0 / 60.0)
		_main.request_battle_redraw()
		_main.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		if CAPTURE_FRAMES.has(frame):
			if DisplayServer.window_get_size() != VIEW_SIZE:
				_finish("actual window resolution drifted to %s" % [DisplayServer.window_get_size()])
				return
			_capture("frame_%03d" % frame, zone_center, field_width)
			if _failure != "":
				break
	_finish("")


func _capture(name: String, zone_center: Vector2, field_width: float) -> void:
	var image := root.get_texture().get_image()
	if image == null or image.get_size() != VIEW_SIZE:
		_failure = "invalid Vulkan capture dimensions: %s" % [image.get_size() if image != null else Vector2i.ZERO]
		return
	var layout := BattleViewLayout.new().build_game_layout(Vector2(VIEW_SIZE), field_width, 750.0)
	var offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var render_scale: float = float(layout.get("render_scale", 1.0))
	var full_path := _output_dir.path_join(name + "_full.png")
	if image.save_png(full_path) != OK:
		_failure = "capture save failed: %s" % full_path
		return
	var center_screen: Vector2 = offset + zone_center * render_scale
	var half: Vector2 = CROP_HALF * render_scale
	var crop := Rect2i(
		Vector2i((center_screen - half).floor()),
		Vector2i((half * 2.0).ceil())
	)
	crop = crop.intersection(Rect2i(Vector2i.ZERO, VIEW_SIZE))
	var crop_path := _output_dir.path_join(name + "_zone.png")
	if crop.size.x > 0 and crop.size.y > 0:
		image.get_region(crop).save_png(crop_path)
	print("[MOLOTOV_QA] capture=%s render_scale=%.3f offset=%s crop=%s" % [name, render_scale, offset, crop])


func _finish(message: String) -> void:
	if message != "":
		_failure = message
	if _runtime != null and _runtime.has_method("reset"):
		_runtime.reset()
	if _runtime != null:
		var facade: Object = _runtime.get("render_facade")
		if facade != null and facade.has_method("deactivate_all_hosts"):
			facade.deactivate_all_hosts()
	if is_instance_valid(_main):
		var mythic: Object = _main.call("_get_cached_module", "mythic_item_runtime")
		if mythic != null and mythic.has_method("tear_down_venom_mist_fx"):
			mythic.tear_down_venom_mist_fx(true)
		_main.queue_free()
	for _frame in range(8):
		await process_frame
	_runtime = null
	_main = null
	ProjectResourceLoader.clear_caches()
	for _frame in range(4):
		await process_frame
	if _failure == "":
		print("molotov_fire_zone_visual_qa: ok")
	else:
		push_error(_failure)
	var coordinator := root.get_node_or_null("ApplicationQuitCoordinator")
	if coordinator != null:
		coordinator.request_quit(0 if _failure == "" else 1)
	else:
		quit(0 if _failure == "" else 1)


func _prepare_selection_state() -> void:
	var selection_state := root.get_node_or_null("GameSelectionState")
	if selection_state == null:
		return
	if selection_state.has_method("set_character"):
		selection_state.set_character({"id": "smasher", "runtime_id": "smasher", "name": "스매셔"})
	if selection_state.has_method("set_stage"):
		selection_state.set_stage(1)
	if selection_state.has_method("set_league_mode"):
		selection_state.set_league_mode("champion")
	if selection_state.has_method("request_skip_battle_logo_once"):
		selection_state.request_skip_battle_logo_once()


func _prepare_battle_scene(main_node: Node) -> void:
	main_node.set("current_stage", 1)
	main_node.set("stage1_boss_variant", "dalji")
	main_node.set("selected_character_type", "smasher")
	main_node.set("selected_runtime_character_id", "smasher")
	main_node.set("selected_character_id", "smasher")
	main_node.set("selected_character_name", "스매셔")
	if main_node.has_method("_initialize_battle"):
		main_node.call("_initialize_battle", false)
	if main_node.has_method("configure_player_character"):
		main_node.call("configure_player_character", "smasher")
	var logo_intro: Object = _get_module(main_node, "penguin_logo_intro")
	if logo_intro != null:
		logo_intro.set("active", false)
	var flow: Object = _get_module(main_node, "battle_scene_flow_controller")
	if flow != null:
		flow.set("_battle_initialized", true)
		flow.set("_stage_landing_intro_started", true)
		flow.set("_ball_spawn_intro_started", true)
	var landing_intro: Object = _get_module(main_node, "stage_landing_intro")
	if landing_intro != null:
		landing_intro.set("active", false)
	var ball_spawn_intro: Object = _get_module(main_node, "stage_ball_spawn_intro")
	if ball_spawn_intro != null:
		if ball_spawn_intro.has_method("reset"):
			ball_spawn_intro.reset()
		ball_spawn_intro.set("active", false)
		ball_spawn_intro.set("overlay_active", false)
	var round_state: Object = _get_module(main_node, "round_flow_state")
	if round_state != null and round_state.has_method("begin_serve"):
		round_state.begin_serve(Time.get_ticks_msec())
	var field_width: float = PlayfieldWidthPolicy.get_width(main_node)
	main_node.set("ball_active", true)
	main_node.set("ball_pos", Vector2(field_width * 0.5 + 120.0, 380.0))
	main_node.set("ball_vel", Vector2(0.0, 0.0))
	main_node.set("boss_pos", Vector2(field_width * 0.5 - 330.0, 25.0))
	main_node.set("player_pos", Vector2(field_width * 0.5 - 75.0, 650.0))
	main_node.request_battle_redraw()


# The production display controller re-applies the saved fullscreen mode
# (geometry repair), so re-pin windowed mode + 1:1 canvas every warmup frame
# and right before each capture (same pattern as all_stages_wide_vulkan_qa).
# With stretch left on, a 4K fullscreen frame gets captured and the pixel
# judgment is vacuous.
func _set_view_geometry() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = VIEW_SIZE
	DisplayServer.window_set_size(VIEW_SIZE)


func _resolve_output_dir() -> String:
	for argument in OS.get_cmdline_user_args():
		var text := str(argument)
		if text.begins_with("--output-dir="):
			return text.substr("--output-dir=".length())
	return ProjectSettings.globalize_path("res://.godot/codex_artifacts/molotov_fire_zone")


func _get_module(main_node: Node, key: String) -> Object:
	if main_node == null or not main_node.has_method("_get_module"):
		return null
	var value: Variant = main_node.call("_get_module", key)
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null

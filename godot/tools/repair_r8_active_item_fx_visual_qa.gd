extends SceneTree

const MainScene := preload("res://scenes/main.tscn")
const EffectRenderer := preload("res://scripts/items/active_item_effect_renderer.gd")
const FacadeTestSupport := preload("res://tests/active_item_fx_facade_test_support.gd")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const VIEW_SIZE := Vector2i(1280, 860)
const OUTPUT_DIR := "res://.godot/codex_captures/repair_r8"

class ChukjibuProbe extends "res://scripts/items/active_item_chukjibu_renderer.gd":
	var cold_loads := 0
	var active_draws := 0
	func get_ground_seal_texture() -> Texture2D:
		if ground_seal_texture == null:
			cold_loads += 1
		return super.get_ground_seal_texture()
	func draw(canvas: CanvasItem, context: Dictionary, particles: Array, shake: Vector2) -> void:
		if bool(context.get("active", false)):
			active_draws += 1
		super.draw(canvas, context, particles, shake)


class WatchProbe extends "res://scripts/items/active_item_yosul_pocket_watch_renderer.gd":
	var cold_loads := 0
	var active_draws := 0
	func get_icon_texture() -> Texture2D:
		if _icon_texture == null:
			cold_loads += 1
		return super.get_icon_texture()
	func draw(canvas: CanvasItem, context: Dictionary) -> void:
		if bool(context.get("active", false)):
			active_draws += 1
		super.draw(canvas, context)


class HeupinjinProbe extends "res://scripts/items/active_item_heupinjin_renderer.gd":
	var cold_loads := 0
	var active_draws := 0
	func get_icon_texture() -> Texture2D:
		if _icon_texture == null:
			cold_loads += 1
		return super.get_icon_texture()
	func draw(canvas: CanvasItem, context: Dictionary, particles: Array, shake: Vector2) -> void:
		if bool(context.get("active", false)):
			active_draws += 1
		super.draw(canvas, context, particles, shake)


class BarrierProbe extends "res://scripts/items/active_item_geumgang_barrier_renderer.gd":
	var cold_loads := 0
	var active_draws := 0
	func get_seal_texture() -> Texture2D:
		if seal_texture == null:
			cold_loads += 1
		return super.get_seal_texture()
	func draw(canvas: CanvasItem, context: Dictionary, particles: Array, shake: Vector2) -> void:
		if bool(context.get("active", false)):
			active_draws += 1
		super.draw(canvas, context, particles, shake)


class FacadeProbe extends EffectRenderer:
	var feathers := 0
	func _init() -> void:
		_chukjibu_renderer = ChukjibuProbe.new()
		_yosul_pocket_watch_renderer = WatchProbe.new()
		_heupinjin_renderer = HeupinjinProbe.new()
		_geumgang_barrier_renderer = BarrierProbe.new()
	func _draw_gyeongsinhwan_feather_particle(canvas: CanvasItem, particle: Dictionary, shake: Vector2) -> void:
		feathers += 1
		super._draw_gyeongsinhwan_feather_particle(canvas, particle, shake)
	func cold_load_count() -> int:
		return _chukjibu_renderer.cold_loads + _yosul_pocket_watch_renderer.cold_loads + _heupinjin_renderer.cold_loads + _geumgang_barrier_renderer.cold_loads
	func draw_counts() -> Array:
		return [_chukjibu_renderer.active_draws, _yosul_pocket_watch_renderer.active_draws, feathers, _heupinjin_renderer.active_draws, _geumgang_barrier_renderer.active_draws]


var _main: Node
var _runtime: Object
var _probe: FacadeProbe
var _failure := ""
var _frame_log: FileAccess
var _prewarm_cold_loads := 0
var _legacy_signatures := 0
var _source_hash := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_rendering_device() == null:
		_finish("R8 QA requires a real Vulkan window")
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	_frame_log = FileAccess.open(OUTPUT_DIR.path_join("frames.jsonl"), FileAccess.WRITE)
	_prepare_selection_state()
	_main = MainScene.instantiate()
	_runtime = _get_module(_main, "active_item_runtime")
	while not _runtime.prewarm_initialization_step(true):
		pass
	_probe = FacadeProbe.new()
	_runtime.render_facade.effect_renderer = _probe
	root.add_child(_main)
	_set_view_geometry()
	var warmup: Object = _get_module(_main, "battle_boot_warmup_controller")
	var deadline := Time.get_ticks_msec() + 180000
	while not warmup.boot_warmup_finished and Time.get_ticks_msec() < deadline:
		await process_frame
	if not warmup.boot_warmup_finished:
		_finish("production battle warmup timed out")
		return
	if _runtime.render_facade.effect_renderer != _probe or not FacadeTestSupport.all_assets_ready(_probe):
		_finish("production boot did not prewarm the instrumented facade")
		return
	_prewarm_cold_loads = _probe.cold_load_count()
	print("[R8QA] production_boot_complete caches=%s cold_loads_during_boot=%d" % [FacadeTestSupport.field_asset_snapshot(_probe), _prewarm_cold_loads])
	_prepare_battle_scene(_main)
	_main.set_process(false)
	_main.set_physics_process(false)
	_set_view_geometry()
	_main.set("ball_active", true)
	_main.set("ball_pos", Vector2(380, 350))
	_main.set("ball_vel", Vector2(180, -220))
	var source := FileAccess.get_file_as_string("res://scripts/items/active_item_effect_renderer.gd")
	_source_hash = source.sha256_text()
	for token: String in ["STOPWATCH_FACE_NUMBERS", "func _draw_dash_boost_particle(", "GYEONGSINHWAN_WIND_SEAL_PATH", "func _draw_gyeongsinhwan_wind_fallback("]:
		if source.contains(token):
			_legacy_signatures += 1
	var cases := ["dash_boost", "stopwatch", "vitamin_pill", "magnet_field", "holy_barrier"]
	for key: String in cases:
		_runtime.effect_controller.reset()
		_main.set("ball_vel", Vector2(180, -220))
		if not bool(_runtime.effect_controller.call("activate_" + key, _main, _main.gameplay_modules)):
			_finish("production activation failed: " + key)
			return
		var counts_before := _probe.draw_counts()
		for frame in range(150 if key == "stopwatch" else 60):
			_runtime.effect_controller.update(_main, 1.0 / 60.0)
			_main.request_battle_redraw()
			# The shell's process is paused to keep the battle pose deterministic;
			# its production drawer still executes on every requested frame.
			_main.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			var row := {"item": key, "frame": frame, "stage": int(_main.get("current_stage")), "facade_sha256": _source_hash, "cold_loads_after_boot": _probe.cold_load_count() - _prewarm_cold_loads, "legacy_signatures": _legacy_signatures, "draw_counts": _probe.draw_counts()}
			_frame_log.store_line(JSON.stringify(row))
			if frame == 28 or (key == "stopwatch" and frame == 135):
				_capture(key + ("_recovery" if frame == 135 else ""))
		var index := cases.find(key)
		if int(_probe.draw_counts()[index]) <= int(counts_before[index]):
			_finish("live production draw route was not traversed: " + key)
			return
	if _probe.cold_load_count() != _prewarm_cold_loads or _legacy_signatures != 0:
		_finish("field rendering attempted a cold asset load or retained a legacy signature")
		return
	_frame_log.close()
	print("[R8QA] frames=390 cold_loads_after_boot=0 legacy_signature_frames=0 draw_counts=%s" % [_probe.draw_counts()])
	_finish("")


func _capture(name: String) -> void:
	var image := root.get_texture().get_image()
	var layout := BattleViewLayout.new().build_game_layout(Vector2(VIEW_SIZE), 760.0, 750.0)
	var offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var size: Vector2 = layout.get("game_size", Vector2.ZERO)
	if image == null or image.get_size() != VIEW_SIZE or size != Vector2(760, 750):
		_failure = "invalid Vulkan capture dimensions"
		return
	image.save_png(OUTPUT_DIR.path_join(name + "_full_1280x860.png"))
	image.get_region(Rect2i(Vector2i(offset), Vector2i(760, 750))).save_png(OUTPUT_DIR.path_join(name + "_760x750.png"))
	print("[R8QA] capture=%s crop=%s" % [name, Rect2i(Vector2i(offset), Vector2i(760, 750))])


func _finish(message: String) -> void:
	if message != "":
		_failure = message
	if _runtime != null:
		_runtime.effect_controller.reset()
		_runtime.render_facade.deactivate_all_hosts()
	if is_instance_valid(_main):
		# This QA fully prewarms the battle but never equips Venom Mist, so its
		# prewarmed host never attaches to a canvas/registered teardown owner.
		# Release that unused QA resource via its existing owner API.
		var mythic: Object = _main.call("_get_cached_module", "mythic_item_runtime")
		if mythic != null:
			mythic.tear_down_venom_mist_fx(true)
		_main.queue_free()
	for _frame in range(8):
		await process_frame
	_runtime = null
	_probe = null
	_main = null
	ProjectResourceLoader.clear_caches()
	for _frame in range(4):
		await process_frame
	root.print_orphan_nodes()
	if _failure == "":
		print("repair_r8_active_item_fx_visual_qa: ok")
	else:
		push_error(_failure)
	var coordinator := root.get_node_or_null("ApplicationQuitCoordinator")
	if coordinator != null:
		coordinator.request_quit(0 if _failure == "" else 1)
	else:
		push_error("R8 QA requires ApplicationQuitCoordinator teardown")
		quit(1)


func _prepare_selection_state() -> void:
	var selection_state := root.get_node_or_null("GameSelectionState")
	if selection_state == null:
		return
	if selection_state.has_method("set_character"):
		selection_state.set_character({
			"id": "smasher",
			"runtime_id": "smasher",
			"name": "스매셔",
		})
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
	main_node.set("ball_active", false)
	main_node.set("boss_pos", Vector2(325.0, 25.0))
	main_node.set("player_pos", Vector2(310.0, 650.0))
	main_node.request_battle_redraw()


func _set_view_geometry() -> void:
	root.mode = Window.MODE_WINDOWED
	root.content_scale_size = VIEW_SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.size = VIEW_SIZE
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(VIEW_SIZE)


func _get_module(main_node: Node, key: String) -> Object:
	if main_node == null or not main_node.has_method("_get_module"):
		return null
	var value: Variant = main_node.call("_get_module", key)
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null

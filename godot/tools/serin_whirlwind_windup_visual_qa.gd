extends SceneTree

# Deterministic scripted play in the real battle scene. Raw key events traverse
# main._unhandled_input/BattleSceneInputController, the real Viper reader,
# command tracker, dash/controller, result applier and existing renderers.
const FIELD_SIZE := Vector2i(760, 750)
const CAPTURE_DIR := "res://.tmp/sw_e/visual"
const Geometry := preload("res://scripts/characters/viper_skill_geometry.gd")
const TICK := 1.0 / 60.0
var owner: Node
var registry: Object
var runtime: Object
var reader: Object
var actor: Object
var context_builder: Object
var failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(270.0).timeout.connect(func() -> void: _fail("capture watchdog"))
	if DisplayServer.get_name() == "headless":
		_fail("Vulkan framebuffer required")
		return
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": "viper", "runtime_id": "viper", "name": "세린"})
	selection.set_stage(1, "dalji")
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	if change_scene_to_file("res://scenes/main.tscn") != OK:
		_fail("main scene load")
		return
	var deadline := Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < deadline:
		owner = current_scene
		if owner != null and owner._is_boot_warmup_finished() and owner._is_battle_initialized() and owner._is_mobile_touch_scene_ready():
			break
		await process_frame
	if owner == null or not owner._is_battle_initialized():
		_fail("battle startup")
		return
	registry = owner.get("gameplay_modules")
	runtime = registry.get_instance("viper_skill_runtime")
	reader = registry.get_instance("viper_input_reader")
	actor = registry.get_instance("battle_scene_actor_update_driver")
	context_builder = registry.get_instance("battle_update_context")
	owner.set_process(false)
	owner.set_physics_process(false)
	owner.set_process_unhandled_input(false)
	root.mode = Window.MODE_WINDOWED
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = FIELD_SIZE
	root.size = FIELD_SIZE
	root.position = Vector2i(50, 50)
	registry.get_instance("battle_scene_ball_update_driver").serve_ball(owner, registry)
	await _vertical_reach_trials()
	if failed:
		return
	for direction in [1, -1]:
		_prepare_trial()
		_dash(direction)
		var before: Vector2 = owner.get("player_pos")
		_stage_ball(Vector2(740.0 if direction > 0 else 20.0, 250.0), Vector2(0.0, 3.0))
		_press(KEY_S, true)
		_tick()
		if (owner.get("player_pos").x - before.x) * direction <= 0.0 or runtime.shadow_hit_consumed:
			_fail("out-of-range directional advance")
			return
		_press(KEY_S, false)
		for _frame in range(10):
			_simulation_tick()
		await _capture("01_advance_right" if direction > 0 else "02_advance_left")
	_prepare_trial()
	_dash(1)
	var before: Vector2 = owner.get("player_pos")
	var size := Vector2(owner.get("player_paddle_width"), owner.get("player_paddle_height"))
	_stage_ball(before + size * 0.5 + Vector2(70.0, -170.0), Vector2(2.0, 3.0))
	_press(KEY_S, true)
	_tick()
	if runtime.shadow_hit_consumed or runtime.shadow_windup_frames != 9.0:
		_fail("activation must begin nine-frame windup")
		return
	_ball_tick()
	_press(KEY_S, false)
	for _frame in range(4):
		_simulation_tick()
	if runtime.shadow_hit_consumed or owner.get("ball_vel").y <= 0.0:
		_fail("mid windup must show untouched moving ball")
		return
	await _capture("04_windup_frame4_unhit")
	for _frame in range(4):
		_simulation_tick()
	_tick() # Ninth control frame: capture contact before ball takes its next step.
	if not runtime.shadow_hit_consumed or owner.get("ball_vel").y >= 0.0:
		_fail("ninth-frame guaranteed hit")
		return
	_effect_tick()
	await _capture("03_homing_contact")
	print("[SW-C real contact] player=%s ball=%s jetpack_offset=%.3f" % [str(owner.get("player_pos")), str(owner.get("ball_pos")), registry.get_instance("viper_jetpack_state").get_offset_y()])
	for _frame in range(70):
		_simulation_tick()
	if registry.get_instance("viper_jetpack_state").get_offset_y() != 0.0:
		_fail("natural landing")
		return
	await _capture("05_after_landing")
	if not runtime.marshal_ready:
		_fail("delayed marshal window must remain usable")
		return
	_press(KEY_S, true)
	_tick()
	if not runtime.marshal_active:
		_fail("raw S followup must activate marshal")
		return
	print("[SW-C real chain] raw S -> marshal active after windup and landing")
	print("serin_whirlwind_windup_visual_qa: ok")
	_finish(0)


func _vertical_reach_trials() -> void:
	for index in range(2):
		_prepare_trial()
		_dash(1)
		var start: Vector2 = owner.get("player_pos")
		var size := Vector2(owner.get("player_paddle_width"), owner.get("player_paddle_height"))
		var offset := Vector2(180.0, -180.0) if index == 0 else Vector2(0.0, -350.0)
		_stage_ball(start + size * 0.5 + offset, Vector2.ZERO)
		_press(KEY_S, true)
		_tick()
		_press(KEY_S, false)
		if runtime.shadow_windup_frames <= 0.0 or not runtime.shadow_step_homing or not is_equal_approx(runtime.shadow_windup_target.y, start.y + offset.y):
			_fail("SW-E homing target altitude offset=%s target=%s" % [offset, runtime.shadow_windup_target])
			return
		for _frame in range(4):
			_simulation_tick()
		if owner.get("player_pos").y >= start.y or registry.get_instance("viper_jetpack_state").get_offset_y() >= 0.0:
			_fail("SW-E visible homing rise")
			return
		await _capture("E01_upper_right_homing" if index == 0 else "E02_far_above_homing")
		print("[SW-E visual homing] offset=%s target=%s player=%s" % [offset, runtime.shadow_windup_target, owner.get("player_pos")])
		for _frame in range(5):
			_simulation_tick()
		if not runtime.shadow_hit_consumed:
			_fail("SW-E visual guaranteed hit after approach")
			return
	_prepare_trial()
	_dash(1)
	var start: Vector2 = owner.get("player_pos")
	var size := Vector2(owner.get("player_paddle_width"), owner.get("player_paddle_height"))
	var offset := Vector2(280.0, -450.0)
	_stage_ball(start + size * 0.5 + offset, Vector2.ZERO)
	var rx: float = runtime.shadow_lockon_max_distance
	var ry := rx * Geometry.SHADOW_STEP_VERTICAL_REACH_RATIO
	var expected := start + offset / sqrt(pow(offset.x / rx, 2.0) + pow(offset.y / ry, 2.0))
	_press(KEY_S, true)
	_tick()
	_press(KEY_S, false)
	var destination: Vector2 = owner.get("player_pos")
	if destination.distance_to(expected) > 0.001 or runtime.shadow_step_homing or runtime.shadow_windup_frames != 0.0 or runtime.shadow_kick_angle >= 0.0:
		_fail("SW-E real 2D fallback expected=%s actual=%s" % [expected, destination])
		return
	print("[SW-E visual advance] expected=%s actual=%s angle=%.6f offset_y=%.3f" % [expected, destination, runtime.shadow_kick_angle, registry.get_instance("viper_jetpack_state").get_offset_y()])
	for _frame in range(10):
		_simulation_tick()
	await _capture("E03_outside_ellipse_2d_advance")
	for _frame in range(150):
		_simulation_tick()
	if registry.get_instance("viper_jetpack_state").get_offset_y() != 0.0 or owner.get("player_pos").y != start.y or runtime.shadow_hit_consumed:
		_fail("SW-E fallback natural landing without hit")
		return
	await _capture("E04_fallback_landed")
	_prepare_trial()
	_dash(1)
	var origin: Vector2 = runtime.dash_origin_pos
	owner.set("ball_active", false)
	_press(KEY_S, true)
	_tick()
	_press(KEY_S, false)
	if owner.get("player_pos") != origin or runtime.shadow_step_homing or runtime.shadow_kick_angle != PI:
		_fail("SW-E inactive ball retains origin return and PI angle")
		return
	for _frame in range(10):
		_effect_tick()
	await _capture("E05_inactive_ball_return")
	print("[SW-E visual return] origin=%s actual=%s angle=%.6f" % [origin, owner.get("player_pos"), runtime.shadow_kick_angle])


func _dash(direction: int) -> void:
	var key: Key = KEY_D if direction > 0 else KEY_A
	_press(key, true)
	_press(KEY_S, true)
	for _frame in range(8):
		_tick()
	_press(key, false)
	_press(KEY_S, false)
	_tick()


func _simulation_tick() -> void:
	_tick()
	_ball_tick()


func _ball_tick() -> void:
	registry.get_instance("battle_scene_ball_update_driver").update_ball(owner, registry, TICK)
	owner.reset_ball_interpolation()
	_effect_tick()



func _prepare_trial() -> void:
	_press(KEY_S, false)
	_press(KEY_D, false)
	_press(KEY_A, false)
	runtime.reset()
	registry.get_instance("viper_skill_state").cooldowns.clear()
	registry.get_instance("smasher_dash_state").reset_full()
	registry.get_instance("viper_jetpack_state").reset()
	owner.set("special_gauge", 500.0)
	owner.set("player_pos", Vector2(200.0, 680.0))
	owner.set("player_speed", 0.0)
	owner.set("player_collision_cooldown", 0.0)
	_stage_ball(Vector2(730.0, 200.0), Vector2(0.0, 8.0))
	_tick()


func _tick() -> void:
	reader._same_frame_snapshot_key = -1
	actor._vision_input_frame_key = -1
	actor.update_player_control(owner, registry, TICK)
	owner.request_battle_redraw()
	owner._flush_battle_redraw_request()


func _effect_tick() -> void:
	runtime.update_effects(1.0, Time.get_ticks_msec(), context_builder.build_effects_context(owner, registry), context_builder.build_effects_deps(registry, 1, "viper", "dalji"))


func _press(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	if owner != null:
		owner._unhandled_input(event)


func _stage_ball(position: Vector2, velocity: Vector2) -> void:
	owner.set("ball_pos", position)
	owner.set("ball_vel", velocity)
	owner.set("ball_impact_boost", 1.0)
	owner.set("ball_active", true)
	owner.reset_ball_interpolation()


func _capture(label: String) -> void:
	owner.request_battle_redraw()
	owner._flush_battle_redraw_request()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var capture := root.get_texture().get_image()
	if capture == null or capture.get_size() != FIELD_SIZE:
		_fail("760x750 capture size")
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CAPTURE_DIR))
	if capture.save_png(CAPTURE_DIR.path_join(label + ".png")) != OK:
		_fail("capture save")
	print("[SerinCapture] %s frames_drawn=%d size=%s content_scale_mode=%d hit=%s windup=%.1f" % [label, Engine.get_frames_drawn(), str(capture.get_size()), root.content_scale_mode, str(runtime.shadow_hit_consumed), runtime.shadow_windup_frames])


func _fail(message: String) -> void:
	if failed:
		return
	failed = true
	push_error(message)
	_finish(1)


func _finish(code: int) -> void:
	_press(KEY_S, false)
	_press(KEY_D, false)
	_press(KEY_A, false)
	if runtime != null:
		runtime.reset()
	runtime = null
	reader = null
	actor = null
	context_builder = null
	registry = null
	owner = null
	root.get_node("ApplicationQuitCoordinator").request_quit(code)

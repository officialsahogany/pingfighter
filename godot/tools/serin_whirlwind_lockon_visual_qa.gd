extends SceneTree

# Deterministic scripted play in the real battle scene. Raw key events traverse
# main._unhandled_input/BattleSceneInputController, the real Viper reader,
# command tracker, dash/controller, result applier and existing renderers.
const FIELD_SIZE := Vector2i(760, 750)
const CAPTURE_DIR := "res://.tmp/sw_a/visual"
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
	var successes := 0
	for trial in range(10):
		_prepare_trial()
		var start: Vector2 = owner.get("player_pos")
		_press(KEY_D, true)
		_press(KEY_S, true)
		for _frame in range(8):
			_tick()
		_press(KEY_D, false)
		_press(KEY_S, false)
		_tick()
		var before: Vector2 = owner.get("player_pos")
		var width: float = owner.get("player_paddle_width")
		var height: float = owner.get("player_paddle_height")
		var side := 1.0 if trial % 2 == 0 else -1.0
		var velocity_x := side * (4.0 + trial)
		var ball := before + Vector2(width * 0.5 + side * (35.0 + trial * 3.0), height * 0.5 - (180.0 if side > 0.0 else 10.0))
		_stage_ball(ball, Vector2(velocity_x, 8.0))
		var hits_before: int = runtime.kick_read_event_id
		_press(KEY_S, true)
		_tick()
		var hit: bool = runtime.shadow_hit_consumed and runtime.kick_read_event_id == hits_before + 1 and owner.get("ball_vel").y < 0.0
		if hit:
			successes += 1
		print("[SerinTrial] trial=%d dash=%.2f ball=%s vx=%.1f target=%s hit=%s angle=%.6f" % [trial + 1, absf(before.x - start.x), str(ball), velocity_x, str(owner.get("player_pos")), str(hit), runtime.shadow_kick_angle])
		if trial == 0:
			await _capture("01_front_high_homing")
			_press(KEY_S, false)
			_tick()
			for _frame in range(18):
				_effect_tick()
			if not runtime.marshal_ready:
				_fail("shadow hit did not open marshal window")
				return
			_press(KEY_S, true)
			_tick()
			if not runtime.marshal_active:
				_fail("raw followup down did not start marshal kick")
				return
			for _frame in range(12):
				_tick()
				_effect_tick()
		if trial == 1:
			await _capture("02_rear_homing")
		_press(KEY_S, false)
	_prepare_trial()
	_press(KEY_D, true)
	_press(KEY_S, true)
	for _frame in range(8):
		_tick()
	_press(KEY_D, false)
	_press(KEY_S, false)
	_tick()
	_stage_ball(Vector2(740.0, 200.0), Vector2(6.0, 8.0))
	var origin: Vector2 = runtime.dash_origin_pos
	_press(KEY_S, true)
	_tick()
	if owner.get("player_pos") != origin or runtime.shadow_hit_consumed:
		_fail("out of range must return without immediate hit")
		return
	await _capture("03_out_of_range_return")
	print("[SerinTrials] scripted_production_play=%d/10 (not human exhibition acceptance)" % successes)
	if successes != 10:
		_fail("homing hit matrix")
		return
	print("serin_whirlwind_lockon_visual_qa: ok")
	_finish(0)


func _prepare_trial() -> void:
	_press(KEY_S, false)
	_press(KEY_D, false)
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
	print("[SerinCapture] %s frames_drawn=%d size=%s content_scale_mode=%d" % [label, Engine.get_frames_drawn(), str(capture.get_size()), root.content_scale_mode])


func _fail(message: String) -> void:
	if failed:
		return
	failed = true
	push_error(message)
	_finish(1)


func _finish(code: int) -> void:
	_press(KEY_S, false)
	_press(KEY_D, false)
	if runtime != null:
		runtime.reset()
	runtime = null
	reader = null
	actor = null
	context_builder = null
	registry = null
	owner = null
	root.get_node("ApplicationQuitCoordinator").request_quit(code)

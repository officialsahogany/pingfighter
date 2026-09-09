extends SceneTree

const FIELD_SIZE := Vector2i(760, 750)
const CAPTURE_DIR := "res://.tmp/sw_d/visual"
var owner: Node
var registry: Object
var runtime: Object
var reader: Object
var actor: Object
var hitstop: Object
var failed := false
var measuring := false
var frozen_pos := Vector2.ZERO
var observed_frames := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(270.0).timeout.connect(func() -> void: _fail("watchdog"))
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
	if owner == null or not owner._is_boot_warmup_finished():
		_fail("battle startup")
		return
	registry = owner.get("gameplay_modules")
	runtime = registry.get_instance("viper_skill_runtime")
	reader = registry.get_instance("viper_input_reader")
	actor = registry.get_instance("battle_scene_actor_update_driver")
	hitstop = registry.get_instance("round_flow_state").get_hitstop_state()
	owner.set_process(false)
	owner.set_physics_process(false)
	owner.set_process_unhandled_input(false)
	root.mode = Window.MODE_WINDOWED
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = FIELD_SIZE
	root.size = FIELD_SIZE
	root.position = Vector2i(60, 60)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.physics_ticks_per_second = 60
	process_frame.connect(_observe_render_frame)
	for hz in [72, 144]:
		Engine.max_fps = hz
		for _warm_frame in range(12):
			await process_frame
		for trial in range(3):
			_prepare_trial()
			await physics_frame
			_press(KEY_S, true)
			# SW-C 는 유도 타격을 9프레임 전개 뒤로 미룬다. 전개 틱은 정지를 만들지
			# 않으므로, 타격이 성립하는 틱 직전에 기준점을 잡아야 정지 길이 측정이
			# 원래 의미를 유지한다(고주사율에서 fps_scale < 1 이라 틱 수는 가변이다).
			var start_usec := Time.get_ticks_usec()
			var windup_guard := 0
			while not runtime.shadow_hit_consumed and windup_guard < 64:
				start_usec = Time.get_ticks_usec()
				_tick()
				windup_guard += 1
			_press(KEY_S, false)
			if not runtime.shadow_hit_consumed or hitstop.remaining_frames != 5.0:
				_fail("homing activation did not consume first stopped tick")
				return
			if windup_guard < 2:
				_fail("windup must span more than the activation tick")
				return
			frozen_pos = owner.get("ball_pos")
			observed_frames = 0
			measuring = true
			var player_pos: Vector2 = owner.get("player_pos")
			var boss_pos: Vector2 = owner.get("boss_pos")
			var skill_timer: float = runtime.shadow_marshal_delay_frames
			var audio: Object = registry.get_instance("game_audio")
			audio.paddle_sound_cooldown = 1.0
			print("[SWD-Vulkan] hz=%d trial=%d tick=1 ball=%s remaining=%.1f" % [hz, trial, frozen_pos, hitstop.remaining_frames])
			for tick in range(2, 7):
				await physics_frame
				_tick()
				if owner.get("ball_pos") != frozen_pos or owner.get("player_pos") != player_pos or owner.get("boss_pos") != boss_pos or runtime.shadow_marshal_delay_frames != skill_timer:
					_fail("production coordinates/skill timer moved under hitstop")
					return
				print("[SWD-Vulkan] hz=%d trial=%d tick=%d ball=%s remaining=%.1f audio_cd=%.6f" % [hz, trial, tick, owner.get("ball_pos"), hitstop.remaining_frames, audio.paddle_sound_cooldown])
			await physics_frame
			var elapsed_ms := float(Time.get_ticks_usec() - start_usec) / 1000.0
			measuring = false
			_tick()
			if owner.get("ball_pos") == frozen_pos or hitstop.is_active() or absf(elapsed_ms - 100.0) > 35.0 or observed_frames < 3:
				_fail("release/timing/render observations hz=%d elapsed=%.3f frames=%d" % [hz, elapsed_ms, observed_frames])
				return
			print("[SWD-Timing] max_fps=%d physics_hz=%d trial=%d duration_ms=%.3f render_observations=%d resumed_ball=%s" % [hz, Engine.physics_ticks_per_second, trial, elapsed_ms, observed_frames, owner.get("ball_pos")])
		# Separate capture from the timing trial: framebuffer readback must not
		# contaminate the 72/144 Hz measurement.
		_prepare_trial()
		_press(KEY_S, true)
		_tick()
		_press(KEY_S, false)
		await _capture("hitstop_%d" % hz)
	print("short_hitstop_visual_qa: ok")
	_finish(0)


func _prepare_trial() -> void:
	_press(KEY_S, false)
	runtime.reset()
	registry.get_instance("viper_skill_state").cooldowns.clear()
	registry.get_instance("smasher_dash_state").reset_full()
	registry.get_instance("viper_jetpack_state").reset()
	registry.get_instance("round_flow_state").begin_serve(Time.get_ticks_msec())
	owner.set("special_gauge", 500.0)
	owner.set("player_pos", Vector2(350.0, 680.0))
	owner.set("player_speed", 0.0)
	owner.set("player_collision_cooldown", 0.0)
	owner.set("ball_pos", Vector2(500.0, 610.0))
	owner.set("ball_vel", Vector2(6.0, 8.0))
	owner.set("ball_impact_boost", 1.0)
	owner.set("ball_active", true)
	owner.reset_ball_interpolation()
	runtime.dash_origin_pos = Vector2(200.0, 680.0)
	runtime.dash_origin_valid = true
	runtime.dash_grace_frames = 36.0
	runtime.core_flip_last_dash_start_msec = Time.get_ticks_msec()
	runtime.core_flip_consumed = false


func _tick() -> void:
	reader._same_frame_snapshot_key = -1
	actor._vision_input_frame_key = -1
	# Full shell -> frame controller -> update driver -> frame-flow production path.
	owner._physics_process(1.0 / 60.0)
	owner._flush_battle_redraw_request()


func _observe_render_frame() -> void:
	if not measuring or failed:
		return
	observed_frames += 1
	if owner.get("ball_pos") != frozen_pos or owner.get("ball_pos_prev") != frozen_pos:
		_fail("consecutive rendered-frame ball coordinates changed")
	print("[SWD-Render] draw=%d ball=%s previous=%s" % [Engine.get_frames_drawn(), owner.get("ball_pos"), owner.get("ball_pos_prev")])


func _press(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	if owner != null:
		owner._unhandled_input(event)


func _capture(label: String) -> void:
	owner.request_battle_redraw()
	owner._flush_battle_redraw_request()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var capture := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CAPTURE_DIR))
	if capture == null or capture.get_size() != FIELD_SIZE or capture.save_png(CAPTURE_DIR.path_join(label + ".png")) != OK:
		_fail("760x750 capture")


func _fail(message: String) -> void:
	if failed:
		return
	failed = true
	push_error(message)
	_finish(1)


func _finish(code: int) -> void:
	measuring = false
	_press(KEY_S, false)
	if runtime != null:
		runtime.reset()
	runtime = null
	reader = null
	actor = null
	hitstop = null
	registry = null
	owner = null
	root.get_node("ApplicationQuitCoordinator").request_quit(code)

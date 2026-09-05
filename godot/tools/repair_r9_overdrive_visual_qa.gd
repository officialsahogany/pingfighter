extends SceneTree

# Deterministic input/ball fixtures in the real main scene. Movement, paddle
# collision, launch, meteor rendering, scoring and shutdown keep their owners.
const FIELD_SIZE := Vector2i(760, 750)
const CAPTURE_DIR := "res://.tmp/r9"
const TICK := 1.0 / 72.0

var _owner: Node
var _registry: Object
var _overdrive: Object
var _reader: Object
var _ball_driver: Object
var _match_driver: Object
var _input_deps: Dictionary = {}
var _ticks := 0
var _failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(270.0).timeout.connect(func() -> void: _fail("R9 capture watchdog expired"))
	if DisplayServer.get_name() == "headless":
		_fail("R9 capture requires Vulkan rendering")
		return
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": "ufo_player", "runtime_id": "smasher", "name": "스매셔"})
	selection.set_stage(1, "dalji")
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	if change_scene_to_file("res://scenes/main.tscn") != OK:
		_fail("cannot open the production battle scene")
		return
	var deadline := Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < deadline:
		_owner = current_scene
		if _owner != null and _owner._is_boot_warmup_finished() and _owner._is_battle_initialized() and _owner._is_mobile_touch_scene_ready():
			break
		await process_frame
	if _owner == null or not _owner._is_battle_initialized():
		_fail("production battle did not finish startup")
		return
	_registry = _owner.get("gameplay_modules")
	_overdrive = _registry.get_instance("smasher_overdrive_state")
	_reader = _registry.get_instance("smasher_input_reader")
	_ball_driver = _registry.get_instance("battle_scene_ball_update_driver")
	_match_driver = _registry.get_instance("battle_scene_match_event_driver")
	var config: Object = _registry.get_instance("smasher_skill_config")
	if not config.equipped_skills.has("smasher_overdrive"):
		config.equipped_skills.append("smasher_overdrive")
	_input_deps = {
		"input_reader": _reader,
		"skill_config": config,
		"skill_state": _registry.get_instance("smasher_skill_state"),
		"power_state": _registry.get_instance("smasher_power_smash_state"),
		"audio": _registry.get_instance("game_audio"),
	}
	_input_deps["power_state"].reset()
	_overdrive.reset_round()
	_owner.set_process(false)
	_owner.set_physics_process(false)
	_owner.set_process_unhandled_input(false)
	_owner.set("special_gauge", 500.0)
	_owner.set("player_collision_cooldown", 0.0)
	# Keep the test window at the acceptance resolution after the production
	# display-settings startup has run. No persisted display setting is changed.
	root.mode = Window.MODE_WINDOWED
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = FIELD_SIZE
	root.size = FIELD_SIZE
	root.position = Vector2i(40, 40)
	var player_pos: Vector2 = _owner.get("player_pos")
	var ball_context: Dictionary = _registry.get_instance("ball_update_context").build_update_context(_owner)
	var paddle_size: Vector2 = ball_context["player_paddle_size"]
	_ball_driver.serve_ball(_owner, _registry)
	_stage_ball(Vector2(player_pos.x + paddle_size.x * 0.5, player_pos.y - 85.0), Vector2(2.0, 12.0))
	_press_right(true)
	_tick()
	if not _overdrive.is_armed() or _overdrive.is_active():
		_fail("raw RMB must arm freely before real paddle contact")
		return
	print("[R9Battle] armed=true gauge=%.1f" % float(_owner.get("special_gauge")))
	await _capture("01_armed")
	var launched := false
	var captured_glide := false
	var captured_break := false
	while _ticks < 165 and not _failed:
		_tick()
		if not launched and _overdrive.is_active():
			launched = true
			print("[R9Battle] paddle_launch_tick=%d gauge=%.1f phase=%s" % [_ticks, float(_owner.get("special_gauge")), str(_overdrive.get_snapshot().get("smasher_overdrive_phase", ""))])
		if launched and not captured_glide and _overdrive.cutin_state.get_progress() >= 0.08:
			if str(_overdrive.get_snapshot().get("smasher_overdrive_phase", "")) != "glide":
				_fail("glide capture must precede the late reversal")
				return
			captured_glide = true
			await _capture("02_glide_and_cutin")
		var meteor: Dictionary = _overdrive.get_meteor_fx_snapshot()
		if not captured_break and str(meteor.get("phase", "")) == "impact":
			captured_break = true
			print("[R9Battle] reversal_tick=%d kink=%s impact=%s" % [_ticks, str(_overdrive.last_kink_event), str(meteor.get("impact_pos"))])
			await _capture("03_reversal_shatter")
		await process_frame
	_press_right(false)
	if not launched or not captured_glide or not captured_break:
		_fail("production trajectory did not traverse all three capture states")
		return
	print("[R9Battle] production_ball_ticks=%d captures=3" % _ticks)
	# Complete one deterministic seven-point match through actual out-of-bounds
	# events and the real score callback, rather than writing final score fields.
	var score: Object = _registry.get_instance("match_score_state")
	score.reset()
	for point in 7:
		_ball_driver.serve_ball(_owner, _registry)
		_stage_ball(Vector2(380.0, -60.0), Vector2(0.0, -12.0))
		_ball_driver.update_ball(_owner, _registry, TICK, Callable(self, "_score"))
		if int(score.player_score) != point + 1:
			_fail("production ball-out score did not commit point %d" % (point + 1))
			return
		await process_frame
	print("[R9Battle] match_score=%d:%d match_finished=%s" % [score.player_score, score.boss_score, score._is_match_finished()])
	if not score._is_match_finished():
		_fail("the deterministic battle must reach match completion")
		return
	print("repair_r9_overdrive_visual_qa: ok")
	_finish(0)


func _tick() -> void:
	_reader._same_frame_snapshot_key = -1
	var input: Dictionary = _reader.get_snapshot()
	_overdrive.update_input(input, Time.get_ticks_msec(), float(_owner.get("special_gauge")), _owner.get("player_pos"), {"ball_active": true}, _input_deps)
	_ball_driver.update_ball(_owner, _registry, TICK, Callable(self, "_score"))
	_overdrive.update_effects(60.0 / 72.0, {}, _input_deps)
	_owner.request_battle_redraw()
	_owner._flush_battle_redraw_request()
	_ticks += 1


func _stage_ball(position: Vector2, velocity: Vector2) -> void:
	_owner.set("ball_pos", position)
	_owner.set("ball_vel", velocity)
	_owner.set("ball_impact_boost", 1.0)
	_owner.set("ball_active", true)
	_owner.reset_ball_interpolation()


func _score(side: String) -> void:
	_match_driver.handle_score_event(side, _owner, _registry)


func _capture(label: String) -> void:
	_owner.request_battle_redraw()
	_owner._flush_battle_redraw_request()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.get_size() != FIELD_SIZE:
		_fail("capture must be an actual 760x750 Vulkan framebuffer")
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CAPTURE_DIR))
	var path := CAPTURE_DIR.path_join(label + ".png")
	if image.save_png(path) != OK:
		_fail("cannot write " + path)
		return
	print("[R9Capture] %s size=%s frames_drawn=%d phase=%s meteor=%s" % [path, image.get_size(), Engine.get_frames_drawn(), str(_overdrive.get_snapshot().get("smasher_overdrive_phase", "")), str(_overdrive.get_meteor_fx_snapshot().get("phase", ""))])


func _press_right(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _fail(message: String) -> void:
	_failed = true
	push_error(message)
	_finish(1)


func _finish(code: int) -> void:
	_press_right(false)
	if _overdrive != null:
		_overdrive.reset_round()
	_input_deps.clear()
	_overdrive = null
	_reader = null
	_ball_driver = null
	_match_driver = null
	_registry = null
	_owner = null
	root.get_node("ApplicationQuitCoordinator").request_quit(code)

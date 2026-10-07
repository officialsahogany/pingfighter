extends RefCounted

const BallContextReader := preload("res://scripts/ball/ball_context_reader.gd")

const STAGE_ID := 1
const BOSS_VARIANT := "podo"
const GAUGE_COST := 150.0
const PHASE_IDLE := "idle"
const PHASE_SUMMONING := "summoning"
const PHASE_PATROLLING := "patrolling"
const PHASE_EXITING := "exiting"
# ED-3: Pododaejang stays planted for this exact one-second beckoning clip.
const SUMMON_MOTION_FRAMES := 60.0
const DURATION_FRAMES := 300.0
const GUARD_RADIUS := 18.0
const GUARD_COUNT := 2
const GUARD_ENTRY_TARGET_X := [300.0, 460.0]
const GUARD_SPAWN_Y_OFFSET := 30.0
const GUARD_EDGE_MARGIN := 28.0
const PATROL_LEFT := 140.0
const PATROL_RIGHT := 620.0
const TARGET_LEFT := 160.0
const TARGET_RIGHT := 600.0
const PATROL_SPEED_MIN_PX_PER_SECOND := 110.0
const PATROL_SPEED_MAX_PX_PER_SECOND := 180.0
const INITIAL_WAIT_MIN_FRAMES := 10.0
const INITIAL_WAIT_MAX_FRAMES := 30.0
const WAIT_MIN_FRAMES := 24.0
const WAIT_MAX_FRAMES := 90.0
const TARGET_REACHED_DISTANCE := 3.0
const PUSH_SPEED_PX_PER_FRAME := 8.0
const PUSH_FRAMES := 10.0
const PUSH_DECAY_PER_FRAME := 0.85
const COLLISION_COOLDOWN_FRAMES := 10.0
const POJOL_FRAME_COUNT := 8
const POJOL_FRAME_DURATION := 6.0
const EXIT_SPEED_PX_PER_SECOND := 260.0
const EXIT_MAX_FRAMES := 180.0
const BOSS_MOTION_FRAME_COUNT := 8

var active := false
var phase := PHASE_IDLE
var summon_motion_timer := 0.0
var timer_frames := 0.0
var exit_timer_frames := 0.0
var used_this_round := false
var spawn_side := 0
var exit_side := 0
var guards: Array = []
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.randomize()
	reset()


func reset() -> void:
	reset_round()


func reset_round() -> void:
	_finish_effect()
	used_this_round = false


func can_activate(context: Dictionary = {}) -> bool:
	return (
		int(context.get("current_stage", STAGE_ID)) == STAGE_ID
		and _is_pododaejang_context(context)
		and not active
		and not used_this_round
	)


func should_roll_activation(gauge: float, context: Dictionary = {}) -> bool:
	return gauge >= GAUGE_COST and can_activate(context)


func activate(context: Dictionary, deps: Dictionary = {}) -> bool:
	if not can_activate(context):
		return false
	active = true
	phase = PHASE_SUMMONING
	used_this_round = true
	summon_motion_timer = SUMMON_MOTION_FRAMES
	timer_frames = DURATION_FRAMES
	exit_timer_frames = 0.0
	spawn_side = -1 if rng.randi_range(0, 1) == 0 else 1
	exit_side = 0
	_spawn_guards(context)
	_play_summon_audio(deps)
	return true


func _spawn_guards(context: Dictionary) -> void:
	guards.clear()
	var boss_pos: Vector2 = _get_vector2(context, "boss_pos", Vector2.ZERO)
	var boss_size: Vector2 = _get_vector2(context, "boss_paddle_size", Vector2(100.0, 40.0))
	var boss_height: float = maxf(1.0, float(context.get("boss_hitbox_height", boss_size.y)))
	var spawn_y: float = boss_pos.y + boss_height + GUARD_SPAWN_Y_OFFSET
	var play_left: float = float(context.get("play_left", 0.0))
	var play_right: float = float(context.get("play_right", float(context.get("width", 760.0))))
	for index in range(GUARD_COUNT):
		var direction := float(spawn_side)
		var edge_offset := GUARD_EDGE_MARGIN * float(index + 1)
		var spawn_x := play_left - edge_offset if spawn_side < 0 else play_right + edge_offset
		guards.append({
			"x": spawn_x,
			"y": spawn_y,
			"direction": direction,
			"target_x": GUARD_ENTRY_TARGET_X[index],
			"entry_target_x": GUARD_ENTRY_TARGET_X[index],
			"entering": true,
			"wait_timer": 0.0,
			"patrol_speed": rng.randf_range(PATROL_SPEED_MIN_PX_PER_SECOND, PATROL_SPEED_MAX_PX_PER_SECOND),
			"push_vx": 0.0,
			"push_timer": 0.0,
			"collision_cooldown": 0.0,
			"age_frames": 0.0,
			"alpha": 1.0,
		})


func update_and_collide(
	fps_scale: float,
	scene: Dictionary,
	context: Dictionary,
	deps: Dictionary = {}
) -> Dictionary:
	if int(context.get("current_stage", STAGE_ID)) != STAGE_ID or not _is_pododaejang_context(context):
		reset_round()
		return {}
	if not active:
		return {}
	if phase == PHASE_SUMMONING:
		summon_motion_timer = maxf(0.0, summon_motion_timer - fps_scale)
		if summon_motion_timer <= 0.0:
			phase = PHASE_PATROLLING
		return {}
	if phase == PHASE_EXITING:
		_update_exiting_guards(fps_scale, context)
		return {}
	if phase != PHASE_PATROLLING or guards.is_empty():
		_finish_effect()
		return {}
	timer_frames = maxf(0.0, timer_frames - fps_scale)
	if timer_frames <= 0.0:
		_start_exit()
		return {}
	_update_guards(fps_scale)
	return _check_ball_collision(scene, context, deps)


func get_draw_context() -> Dictionary:
	return {
		"stage1_pododaejang_patrol_guards_active": active and phase != PHASE_SUMMONING,
		"stage1_pododaejang_patrol_guards": guards.duplicate(true),
		"stage1_pododaejang_patrol_guards_timer": timer_frames,
		"stage1_pododaejang_patrol_guards_duration": DURATION_FRAMES,
		"stage1_pododaejang_patrol_guards_phase": phase,
		"stage1_pododaejang_patrol_guards_spawn_side": spawn_side,
		"stage1_pododaejang_patrol_guards_exit_side": exit_side,
		"boss_patrol_guards_summon_active": phase == PHASE_SUMMONING,
		"boss_patrol_guards_summon_frame": get_boss_motion_frame_index(),
		"boss_patrol_guards_summon_progress": get_boss_motion_progress(),
	}


func get_ai_context() -> Dictionary:
	return {
		"stage1_pododaejang_patrol_guards_stationary_active": phase == PHASE_SUMMONING,
	}


func get_boss_motion_frame_index() -> int:
	if phase != PHASE_SUMMONING or summon_motion_timer <= 0.0:
		return BOSS_MOTION_FRAME_COUNT - 1
	var progress: float = clampf(1.0 - summon_motion_timer / SUMMON_MOTION_FRAMES, 0.0, 0.999)
	return int(progress * float(BOSS_MOTION_FRAME_COUNT))


# How far the 1 s summoning call has run (Stage1PododaejangHighframeRenderer walks the call by it).
func get_boss_motion_progress() -> float:
	if phase != PHASE_SUMMONING or summon_motion_timer <= 0.0:
		return 1.0
	return clampf(1.0 - summon_motion_timer / SUMMON_MOTION_FRAMES, 0.0, 1.0)


func is_active() -> bool:
	return active


func was_used_this_round() -> bool:
	return used_this_round


func set_rng_seed_for_test(seed_value: int) -> void:
	rng.seed = seed_value


func _update_guards(fps_scale: float) -> void:
	var delta_seconds: float = fps_scale / 60.0
	for index in range(guards.size()):
		var guard_value: Variant = guards[index]
		if not (guard_value is Dictionary):
			continue
		var guard: Dictionary = guard_value
		guard["age_frames"] = float(guard.get("age_frames", 0.0)) + fps_scale
		guard["alpha"] = 1.0
		guard["collision_cooldown"] = maxf(
			0.0,
			float(guard.get("collision_cooldown", 0.0)) - fps_scale
		)

		var push_timer: float = maxf(0.0, float(guard.get("push_timer", 0.0)))
		if push_timer > 0.0:
			guard["x"] = float(guard.get("x", 0.0)) + float(guard.get("push_vx", 0.0)) * fps_scale
			guard["push_vx"] = float(guard.get("push_vx", 0.0)) * pow(PUSH_DECAY_PER_FRAME, fps_scale)
			guard["push_timer"] = maxf(0.0, push_timer - fps_scale)
		else:
			_update_patrol_guard(guard, fps_scale, delta_seconds)
		# Preserve the authored offscreen run-in. Clamping an entering guard here
		# teleports it onto the patrol rail on its first visible frame.
		if not bool(guard.get("entering", false)):
			guard["x"] = clampf(float(guard.get("x", 0.0)), PATROL_LEFT, PATROL_RIGHT)
		guards[index] = guard


func _update_patrol_guard(guard: Dictionary, fps_scale: float, delta_seconds: float) -> void:
	if bool(guard.get("entering", false)):
		var entry_x: float = float(guard.get("entry_target_x", guard.get("target_x", 0.0)))
		var entry_delta: float = entry_x - float(guard.get("x", 0.0))
		var entry_step: float = float(guard.get("patrol_speed", PATROL_SPEED_MIN_PX_PER_SECOND)) * delta_seconds
		guard["direction"] = signf(entry_delta)
		guard["x"] = move_toward(float(guard.get("x", 0.0)), entry_x, entry_step)
		if is_equal_approx(float(guard.get("x", 0.0)), entry_x):
			guard["entering"] = false
			guard["target_x"] = rng.randf_range(TARGET_LEFT, TARGET_RIGHT)
			guard["wait_timer"] = rng.randf_range(INITIAL_WAIT_MIN_FRAMES, INITIAL_WAIT_MAX_FRAMES)
		return
	var wait_timer: float = maxf(0.0, float(guard.get("wait_timer", 0.0)))
	if wait_timer > 0.0:
		guard["wait_timer"] = maxf(0.0, wait_timer - fps_scale)
		return
	var x: float = float(guard.get("x", 0.0))
	var target_x: float = float(guard.get("target_x", x))
	var delta_x: float = target_x - x
	if absf(delta_x) <= TARGET_REACHED_DISTANCE:
		guard["x"] = target_x
		guard["target_x"] = rng.randf_range(TARGET_LEFT, TARGET_RIGHT)
		guard["wait_timer"] = rng.randf_range(WAIT_MIN_FRAMES, WAIT_MAX_FRAMES)
		return
	var direction: float = signf(delta_x)
	guard["direction"] = direction
	guard["x"] = x + direction * float(guard.get("patrol_speed", PATROL_SPEED_MIN_PX_PER_SECOND)) * delta_seconds


func _start_exit() -> void:
	phase = PHASE_EXITING
	exit_timer_frames = EXIT_MAX_FRAMES
	exit_side = -1 if rng.randi_range(0, 1) == 0 else 1
	for index in range(guards.size()):
		var guard_value: Variant = guards[index]
		if not (guard_value is Dictionary):
			continue
		var guard: Dictionary = guard_value
		guard["entering"] = false
		guard["direction"] = float(exit_side)
		guard["wait_timer"] = 0.0
		guards[index] = guard


func _update_exiting_guards(fps_scale: float, context: Dictionary) -> void:
	exit_timer_frames = maxf(0.0, exit_timer_frames - fps_scale)
	var delta_seconds := fps_scale / 60.0
	var play_left: float = float(context.get("play_left", 0.0))
	var play_right: float = float(context.get("play_right", float(context.get("width", 760.0))))
	var next_guards: Array = []
	for guard_value in guards:
		if not (guard_value is Dictionary):
			continue
		var guard: Dictionary = guard_value
		guard["age_frames"] = float(guard.get("age_frames", 0.0)) + fps_scale
		guard["direction"] = float(exit_side)
		guard["x"] = float(guard.get("x", 0.0)) + float(exit_side) * EXIT_SPEED_PX_PER_SECOND * delta_seconds
		var x: float = float(guard.get("x", 0.0))
		if (exit_side < 0 and x < play_left - GUARD_EDGE_MARGIN) or (exit_side > 0 and x > play_right + GUARD_EDGE_MARGIN):
			continue
		next_guards.append(guard)
	guards = next_guards
	if guards.is_empty() or exit_timer_frames <= 0.0:
		_finish_effect()


func _finish_effect() -> void:
	active = false
	phase = PHASE_IDLE
	summon_motion_timer = 0.0
	timer_frames = 0.0
	exit_timer_frames = 0.0
	spawn_side = 0
	exit_side = 0
	guards.clear()


func _check_ball_collision(scene: Dictionary, context: Dictionary, deps: Dictionary) -> Dictionary:
	if not bool(context.get("ball_active", false)):
		return {}
	var ball_pos: Vector2 = _get_vector2(scene, "ball_pos", _get_vector2(context, "ball_pos", Vector2.ZERO))
	var ball_vel: Vector2 = _get_vector2(scene, "ball_vel", _get_vector2(context, "ball_vel", Vector2.ZERO))
	var ball_radius: float = maxf(1.0, float(context.get("ball_size", 28.6)) * 0.5)
	for index in range(guards.size()):
		var guard_value: Variant = guards[index]
		if not (guard_value is Dictionary):
			continue
		var guard: Dictionary = guard_value
		if float(guard.get("alpha", 1.0)) < 0.5:
			continue
		if float(guard.get("collision_cooldown", 0.0)) > 0.0:
			continue
		var guard_pos := Vector2(float(guard.get("x", 0.0)), float(guard.get("y", 0.0)))
		if ball_pos.distance_to(guard_pos) >= GUARD_RADIUS + ball_radius:
			continue
		var speed: float = ball_vel.length()
		if speed <= 0.001:
			speed = 6.0
		var random_angle: float = rng.randf_range(0.0, TAU)
		var next_ball_vel := Vector2(cos(random_angle), sin(random_angle)) * speed
		guard["push_vx"] = cos(random_angle) * PUSH_SPEED_PX_PER_FRAME
		guard["push_timer"] = PUSH_FRAMES
		guard["collision_cooldown"] = COLLISION_COOLDOWN_FRAMES
		guards[index] = guard
		_spawn_impact(guard_pos, deps)
		_play_collision_audio(deps)
		return {
			"ball_vel": next_ball_vel,
			"stage1_pododaejang_patrol_guard_hit": true,
		}
	return {}


func _spawn_impact(pos: Vector2, deps: Dictionary) -> void:
	var impact_effects: Object = deps.get("impact_effects", null)
	if impact_effects == null:
		return
	if impact_effects.has_method("create_energy_explosion"):
		impact_effects.create_energy_explosion(pos, 0.45, 0.8)
	if impact_effects.has_method("spawn_paddle_hit_particles"):
		impact_effects.spawn_paddle_hit_particles(pos, false, Vector2.UP, 0.85)


func _play_summon_audio(deps: Dictionary) -> void:
	var audio: Object = deps.get("audio", null)
	if audio != null and audio.has_method("play_whip"):
		audio.play_whip()


func _play_collision_audio(deps: Dictionary) -> void:
	var audio: Object = deps.get("audio", null)
	if audio != null and audio.has_method("play_paddle_hit"):
		audio.play_paddle_hit()


func _is_pododaejang_context(context: Dictionary) -> bool:
	var variant: String = str(context.get("stage1_boss_variant", "dalji")).strip_edges().to_lower()
	return variant in [BOSS_VARIANT, "pododaejang", "podo_daejang"]


func _get_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	return BallContextReader.get_vector2(source, key, fallback)

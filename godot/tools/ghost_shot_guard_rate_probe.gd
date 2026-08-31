extends SceneTree

# Deterministic GS-3 diagnostic. It keeps the real frame order (boss AI, then
# ball update), runs the complete 2.6-second ghost-shot performance preamble,
# and separates edge-clamped releases from ordinary releases. This is a probe,
# not a balance seal: its output is evidence for the parity report.

const BossAiState := preload("res://scripts/ai/boss_ai_state.gd")
const BossContextBuilder := preload("res://scripts/core/battle_update_boss_ai_context_builder.gd")
const BallUpdateController := preload("res://scripts/ball/ball_update_controller.gd")
const BallMotionStepper := preload("res://scripts/ball/ball_motion_stepper.gd")
const SmasherPowerSmashMotionController := preload("res://scripts/characters/smasher_power_smash_motion_controller.gd")
const SmasherPowerSmashState := preload("res://scripts/characters/smasher_power_smash_state.gd")

const TRIALS_PER_BATCH := 400
const DELTA := 1.0 / 60.0
const FPS_SCALE := 1.0
const PREAMBLE_FRAME_LIMIT := 320
const FLIGHT_FRAME_LIMIT := 240
const FIELD_WIDTH := 760.0
const FIELD_HEIGHT := 750.0
const BALL_RADIUS := 14.3
const START_MSEC_BASE := 1000000

var _release_failures := 0


class FakeMotionStepper:
	extends RefCounted

	func step(ball_pos: Vector2, delta: Vector2, _ball_vel: Vector2, _context: Dictionary) -> Dictionary:
		return {
			"ball_pos": ball_pos + delta,
			"event": "none",
		}


func _init() -> void:
	var builder: Object = BossContextBuilder.new()
	print(
		(
			"GHOST_SHOT_GUARD_PROBE trials_per_batch=%d preamble=full_2.6s "
			+ "stage=1 variant=dalji frame_order=boss_then_ball"
		)
		% TRIALS_PER_BATCH
	)
	for mode_index in range(3):
		var mode: String = ["champion", "limit", "mythic"][mode_index]
		for dash_enabled in [true, false]:
			_run_batch(builder, mode, mode_index, dash_enabled)
	if _release_failures > 0:
		push_error("ghost-shot production path failed to release in %d trials" % _release_failures)
		quit(1)
		return
	print("ghost_shot_guard_rate_probe: ok")
	quit(0)


func _run_batch(builder: Object, mode: String, mode_index: int, dash_enabled: bool) -> void:
	var buckets := {
		"all": _new_bucket(),
		"clamp=no": _new_bucket(),
		"clamp=yes": _new_bucket(),
	}
	for trial in range(TRIALS_PER_BATCH):
		var result: Dictionary = _run_trial(builder, mode, mode_index, dash_enabled, trial)
		if not bool(result.get("released", false)):
			_release_failures += 1
			continue
		_record_bucket(buckets["all"], result)
		_record_bucket(buckets["clamp=yes" if bool(result["clamped"]) else "clamp=no"], result)

	for bucket_name in ["all", "clamp=no", "clamp=yes"]:
		var bucket: Dictionary = buckets[bucket_name]
		var trials: int = int(bucket["trials"])
		var guards: int = int(bucket["guards"])
		var dash_starts: int = int(bucket["dash_starts"])
		var read_failures: int = int(bucket["read_failures"])
		var guard_rate := 0.0 if trials <= 0 else 100.0 * float(guards) / float(trials)
		var dash_rate := 0.0 if trials <= 0 else 100.0 * float(dash_starts) / float(trials)
		var read_failure_rate := 0.0 if trials <= 0 else 100.0 * float(read_failures) / float(trials)
		print(
			"GUARD_RATE mode=%s dash=%s clamp=%s guard=%.1f%% (%d/%d) dash_started=%.1f%% read_failed=%.1f%%"
			% [
				mode,
				"on" if dash_enabled else "off",
				str(bucket_name).trim_prefix("clamp="),
				guard_rate,
				guards,
				trials,
				dash_rate,
				read_failure_rate,
			]
		)


func _run_trial(
	builder: Object,
	mode: String,
	mode_index: int,
	dash_enabled: bool,
	trial: int
) -> Dictionary:
	# Keep geometry and ghost-shot RNG paired between dash-on/off legs. Boss AI
	# uses the global RNG, so reset that stream independently for every trial.
	seed(910000 + mode_index * 100000 + trial * 7)
	var geometry_rng := RandomNumberGenerator.new()
	geometry_rng.seed = 20260901 + mode_index * 100000 + trial
	var start_msec: int = START_MSEC_BASE + trial * 7919
	var boss_paddle_width: float = builder._get_boss_paddle_width(null, mode)
	var initial_center_x: float = geometry_rng.randf_range(80.0, FIELD_WIDTH - 80.0)
	var boss_pos := Vector2(initial_center_x - boss_paddle_width * 0.5, BossContextBuilder.BOSS_Y)
	var boss_vel := 0.0
	var boss: Object = BossAiState.new()
	boss.reset()
	var dash_tokens: int = builder._get_boss_dash_max_tokens(mode, 1)
	boss.boss_dash_max_tokens = dash_tokens
	boss.boss_dash_tokens = dash_tokens

	var power_state: Object = SmasherPowerSmashState.new()
	power_state.begin_activation(0, 0.0, 0, 30.0, true, start_msec)
	power_state.update_freeze(0.0, 0.0)
	var ball_controller: Object = BallUpdateController.new()
	var ball_context: Dictionary = _make_ball_context(boss_pos, boss_paddle_width)
	var ball_deps := {
		"power_state": power_state,
		"power_motion_controller": SmasherPowerSmashMotionController.new(),
		"motion_stepper": FakeMotionStepper.new(),
	}
	var ai_context: Dictionary = _make_ai_context(builder, mode, dash_enabled, boss_paddle_width)
	var scheduled_target := Vector2.ZERO
	var dash_started := false
	var read_failure_started := false
	var released := false

	for frame in range(PREAMBLE_FRAME_LIMIT):
		# Production battle_frame_flow_controller updates the boss before the ball.
		_update_ai_frame(ai_context, ball_context, boss_pos, boss_vel, boss_paddle_width, power_state)
		var boss_result: Dictionary = boss.update(DELTA, boss_pos, boss_vel, ai_context)
		boss_pos = _vector2(boss_result.get("boss_pos", boss_pos), boss_pos)
		boss_vel = float(boss_result.get("boss_vel", boss_vel))
		dash_started = dash_started or bool(boss.boss_dash_active)

		ball_context["boss_pos"] = boss_pos
		ball_context["boss_vel"] = boss_vel
		ball_context["current_msec"] = start_msec + int(float(frame) * 1000.0 / 60.0)
		var ball_result: Dictionary = ball_controller.update(DELTA, ball_context, ball_deps)
		var snapshot_value: Variant = ball_result.get("snapshot", {})
		if snapshot_value is Dictionary:
			var snapshot: Dictionary = snapshot_value
			ball_context.merge(snapshot, true)
		if (
			power_state.ghost_state.has_pending_teleport()
			and bool(power_state.ghost_state.pending_teleport.get("fire_on_arrive", false))
		):
			scheduled_target = _vector2(
				power_state.ghost_state.pending_teleport.get("target", Vector2.ZERO),
				Vector2.ZERO
			)
		if (
			scheduled_target != Vector2.ZERO
			and not power_state.is_ghost_shot_motion_active()
			and not bool(ball_context.get("skip_ball_motion_step", true))
			and _vector2(ball_context.get("ball_vel", Vector2.ZERO), Vector2.ZERO).length() >= 12.0
		):
			released = true
			break

	if not released:
		return {"released": false}

	var ball_pos: Vector2 = _vector2(ball_context.get("ball_pos", Vector2.ZERO), Vector2.ZERO)
	var ball_vel: Vector2 = _vector2(ball_context.get("ball_vel", Vector2.ZERO), Vector2.ZERO)
	var motion_stepper: Object = BallMotionStepper.new()
	var guarded := false
	for _frame in range(FLIGHT_FRAME_LIMIT):
		_update_ai_frame(ai_context, ball_context, boss_pos, boss_vel, boss_paddle_width, power_state)
		ai_context["ball_pos"] = ball_pos
		ai_context["ball_vel"] = ball_vel
		var boss_result: Dictionary = boss.update(DELTA, boss_pos, boss_vel, ai_context)
		boss_pos = _vector2(boss_result.get("boss_pos", boss_pos), boss_pos)
		boss_vel = float(boss_result.get("boss_vel", boss_vel))
		dash_started = dash_started or bool(boss.boss_dash_active)
		read_failure_started = read_failure_started or bool(boss.prediction_state.kick_read_failure_active)

		var collision_context: Dictionary = ai_context.duplicate()
		collision_context["height"] = FIELD_HEIGHT
		collision_context["boss_pos"] = boss_pos
		collision_context["boss_paddle_size"] = Vector2(
			boss_paddle_width,
			BossContextBuilder.BOSS_HITBOX_HEIGHT
		)
		collision_context["player_paddle_size"] = Vector2(BossContextBuilder.PADDLE_WIDTH, 50.0)
		collision_context["boss_collision_cooldown"] = 0.0
		collision_context["player_collision_cooldown"] = 0.0
		var motion_result: Dictionary = motion_stepper.step(
			ball_pos,
			ball_vel * FPS_SCALE,
			ball_vel,
			collision_context
		)
		ball_pos = _vector2(motion_result.get("ball_pos", ball_pos), ball_pos)
		var event := str(motion_result.get("event", "none"))
		if event == "boss_paddle":
			guarded = true
			break
		if event == "player_scored":
			break
		if event == "wall":
			ball_vel.x = absf(ball_vel.x) if str(motion_result.get("side", "")) == "left" else -absf(ball_vel.x)

	return {
		"released": true,
		"guarded": guarded,
		"dash_started": dash_started,
		"read_failure_started": read_failure_started,
		"clamped": (
			is_equal_approx(scheduled_target.x, BALL_RADIUS)
			or is_equal_approx(scheduled_target.x, FIELD_WIDTH - BALL_RADIUS)
		),
	}


func _make_ai_context(
	builder: Object,
	mode: String,
	dash_enabled: bool,
	boss_paddle_width: float
) -> Dictionary:
	var dash_profile: Dictionary = builder._build_boss_dash_profile(1)
	var movement_profile: Dictionary = builder._build_boss_movement_profile(null, 1, mode)
	var mistake_profile: Dictionary = builder._build_boss_mistake_profile(1, mode)
	var dash_tokens: int = builder._get_boss_dash_max_tokens(mode, 1)
	var dash_chance: float = builder._get_boss_dash_trigger_chance(mode)
	var context := {
		"width": FIELD_WIDTH,
		"play_left": 0.0,
		"play_right": FIELD_WIDTH,
		"current_stage": 1,
		"stage1_boss_variant": "dalji",
		"ai_mode": mode,
		"boss_paddle_width": boss_paddle_width,
		"boss_dash_enabled": dash_enabled,
		"boss_dash_max_tokens": dash_tokens,
		"boss_dash_trigger_chance": dash_chance,
		"boss_dash_chain_enabled": dash_tokens > 1,
		"boss_dash_chain_trigger_chance": dash_chance,
		"boss_dash_stun_seconds": 0.60,
		"boss_ghost_shot_read_failure_chance": builder._get_ghost_shot_read_failure_chance(mode),
		"ghost_shot_read_event_id": 0,
		"ball_active": true,
		"waiting_for_serve": false,
		"player_serves": true,
		"boss_serve_timer": 0.0,
		"boss_serve_target_delay": 1.0,
		"player_pos": Vector2(302.5, 700.0),
		"player_paddle_width": BossContextBuilder.PADDLE_WIDTH,
		"ball_impact_boost": 1.0,
		"ball_boost_decay_rate": 0.975,
		"ball_min_boost": 0.70,
		"prediction_play_left": 0.0,
		"prediction_play_right": FIELD_WIDTH,
		"prediction_reflect_velocity": false,
		"ball_size": BossContextBuilder.BALL_SIZE,
		"boss_y": BossContextBuilder.BOSS_Y,
		"boss_hitbox_height": BossContextBuilder.BOSS_HITBOX_HEIGHT,
		"hitbox_padding": BossContextBuilder.HITBOX_PADDING,
	}
	context.merge(movement_profile, true)
	context.merge(mistake_profile, true)
	context.merge(dash_profile, true)
	return context


func _make_ball_context(boss_pos: Vector2, boss_paddle_width: float) -> Dictionary:
	return {
		"selected_character_type": "smasher",
		"ball_active": true,
		"ball_pos": Vector2(380.0, 520.0),
		"ball_vel": Vector2(2.0, -11.0),
		"ball_size": BossContextBuilder.BALL_SIZE,
		"skip_ball_motion_step": false,
		"ball_impact_boost": 1.0,
		"ball_boost_decay_rate": 0.975,
		"ball_min_boost": 0.70,
		"player_collision_cooldown": 0.0,
		"boss_collision_cooldown": 0.0,
		"vertical_bounce_count": 0,
		"ball_spin_strength": 0.0,
		"ball_spin_direction": 0,
		"drive_ball_active": false,
		"drive_hit_boss": false,
		"drive_speed_increase": 0.0,
		"drive_text_timer_frames": 0.0,
		"special_gauge": 0.0,
		"player_speed": 0.0,
		"boss_vel": 0.0,
		"player_pos": Vector2(302.5, 700.0),
		"boss_pos": boss_pos,
		"player_paddle_size": Vector2(BossContextBuilder.PADDLE_WIDTH, 50.0),
		"boss_paddle_size": Vector2(boss_paddle_width, BossContextBuilder.BOSS_HITBOX_HEIGHT),
		"boss_paddle_width": boss_paddle_width,
		"boss_hitbox_height": BossContextBuilder.BOSS_HITBOX_HEIGHT,
		"current_stage": 1,
		"max_ball_speed": 26.0,
		"power_smash_max_ball_speed": 35.0,
	}


func _update_ai_frame(
	ai_context: Dictionary,
	ball_context: Dictionary,
	boss_pos: Vector2,
	boss_vel: float,
	boss_paddle_width: float,
	power_state: Object
) -> void:
	ai_context["ball_pos"] = _vector2(ball_context.get("ball_pos", Vector2.ZERO), Vector2.ZERO)
	ai_context["ball_vel"] = _vector2(ball_context.get("ball_vel", Vector2.ZERO), Vector2.ZERO)
	ai_context["boss_center_x"] = boss_pos.x + boss_paddle_width * 0.5
	ai_context["boss_vel_x"] = boss_vel
	ai_context["ghost_shot_read_event_id"] = int(power_state.get_ghost_shot_read_event_id())


func _new_bucket() -> Dictionary:
	return {
		"trials": 0,
		"guards": 0,
		"dash_starts": 0,
		"read_failures": 0,
	}


func _record_bucket(bucket: Dictionary, result: Dictionary) -> void:
	bucket["trials"] = int(bucket["trials"]) + 1
	if bool(result.get("guarded", false)):
		bucket["guards"] = int(bucket["guards"]) + 1
	if bool(result.get("dash_started", false)):
		bucket["dash_starts"] = int(bucket["dash_starts"]) + 1
	if bool(result.get("read_failure_started", false)):
		bucket["read_failures"] = int(bucket["read_failures"]) + 1


func _vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback

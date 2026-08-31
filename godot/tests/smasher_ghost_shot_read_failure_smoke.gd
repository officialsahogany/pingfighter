extends SceneTree

# RF-3 production-path seal. The opportunity must originate at the real
# ghost-shot fire-on-arrive transition, then travel through the boss context,
# BossAiState prediction, movement, and the real paddle collision detector.

const BossAiContextBuilder := preload("res://scripts/core/battle_update_boss_ai_context_builder.gd")
const BossAiState := preload("res://scripts/ai/boss_ai_state.gd")
const BallMotionStepper := preload("res://scripts/ball/ball_motion_stepper.gd")
const BallUpdateController := preload("res://scripts/ball/ball_update_controller.gd")
const SmasherPowerSmashMotionController := preload("res://scripts/characters/smasher_power_smash_motion_controller.gd")
const SmasherPowerSmashState := preload("res://scripts/characters/smasher_power_smash_state.gd")

const DELTA := 1.0 / 60.0
const FIELD_WIDTH := 760.0
const FIELD_HEIGHT := 750.0
const BALL_RADIUS := 14.3
const PREAMBLE_FRAME_LIMIT := 320
const FLIGHT_FRAME_LIMIT := 240

var _failures: Array[String] = []


class FakeMotionStepper:
	extends RefCounted

	func step(ball_pos: Vector2, delta: Vector2, _ball_vel: Vector2, _context: Dictionary) -> Dictionary:
		return {
			"ball_pos": ball_pos + delta,
			"event": "none",
		}


class CapturingBossAiState:
	extends BossAiState

	var dash_candidate_captured := false
	var dash_candidate_x := 0.0

	func clear_dash_candidate_capture() -> void:
		dash_candidate_captured = false

	func _try_start_boss_dash(
		boss_pos: Vector2,
		context: Dictionary,
		predicted_target_x: float,
		force_trigger: bool = false
	) -> bool:
		# Capture the value delivered by the real BossAiState.update path, then
		# leave the production dash decision and motion untouched.
		dash_candidate_captured = true
		dash_candidate_x = predicted_target_x
		return super._try_start_boss_dash(boss_pos, context, predicted_target_x, force_trigger)


class FakeOwner:
	extends RefCounted

	var current_stage := 1
	var stage1_boss_variant := "dalji"
	var ai_mode := "champion"
	var ball_active := true
	var player_pos := Vector2(302.5, 700.0)
	var ball_pos := Vector2(380.0, 520.0)
	var ball_vel := Vector2(2.0, -11.0)
	var boss_pos := Vector2(330.0, 25.0)
	var boss_vel := 0.0
	var selected_character_type := "smasher"


class FakeRoundState:
	extends RefCounted

	func is_waiting_for_serve() -> bool:
		return false

	func does_player_serve() -> bool:
		return true

	func get_snapshot() -> Dictionary:
		return {"serve_timer": 0.0, "serve_delay": 1.0}


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func _init(power_state: Object) -> void:
		instances["round_flow_state"] = FakeRoundState.new()
		instances["smasher_power_smash_state"] = power_state

	func get_instance(key: String) -> Object:
		return instances.get(key, null)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_league_profile_chances()
	_test_final_release_is_one_opportunity_and_one_roll()
	_test_round_reset_keeps_release_serial_monotonic()
	_test_probability_one_makes_every_reachable_fixture_miss()
	_test_read_failure_is_revalidated_after_trajectory_rewrite()
	_test_junior_is_a_strict_zero_chance_leg()
	_test_dash_target_uses_the_read_failure_prediction()

	if _failures.is_empty():
		print("smasher_ghost_shot_read_failure_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _test_league_profile_chances() -> void:
	var expected := {
		"junior": 0.0,
		"champion": 0.65,
		"limit": 0.90,
		"mythic": 1.00,
	}
	for mode in expected.keys():
		var profile: Dictionary = _build_profile_context(str(mode))
		_expect(
			absf(float(profile.get("boss_ghost_shot_read_failure_chance", -1.0)) - float(expected[mode])) <= 0.0001,
			"%s ghost-shot read-failure chance should be %.2f (actual %.3f)" % [
				str(mode),
				float(expected[mode]),
				float(profile.get("boss_ghost_shot_read_failure_chance", -1.0)),
			]
		)


func _test_final_release_is_one_opportunity_and_one_roll() -> void:
	var result: Dictionary = _run_production_rally("limit", false, 1.0, 1000000, 380.0, false, true)
	_expect(bool(result.get("released", false)), "production ball path should reach final ghost-shot release")
	_expect(int(result.get("event_id", 0)) == 1, "final fire-on-arrive should publish event serial 1")
	_expect(int(result.get("event_changes", 0)) == 1, "performance teleports and later frames must not publish extra events")
	_expect(int(result.get("context_event_id", 0)) == 1, "boss production context should carry the release event")
	_expect(bool(result.get("armed", false)), "100% reachable release should arm the shared read-failure rail")
	_expect(int(result.get("armed_frames", 0)) >= 2, "fixture should keep the read-failure latch for multiple frames")
	_expect(bool(result.get("flinch_monotonic", false)), "same event must not reroll/reset flinch on later frames")
	_expect(bool(result.get("stale_suppressed", false)), "expired release event must not arm on the next ordinary rising ball")


func _test_round_reset_keeps_release_serial_monotonic() -> void:
	var power_state: Object = SmasherPowerSmashState.new()
	power_state.ghost_shot_read_event_id = 7
	power_state.reset()
	_expect(
		int(power_state.get_ghost_shot_read_event_id()) == 7,
		"round reset must not rewind the ghost-shot read-event serial"
	)


func _test_probability_one_makes_every_reachable_fixture_miss() -> void:
	var fixtures := [
		{"start": 1000000, "center": 100.0},
		{"start": 1007919, "center": 180.0},
		{"start": 1015838, "center": 260.0},
		{"start": 1023757, "center": 340.0},
		{"start": 1031676, "center": 420.0},
		{"start": 1039595, "center": 500.0},
		{"start": 1047514, "center": 580.0},
		{"start": 1055433, "center": 660.0},
	]
	var reachable := 0
	var misses := 0
	var clamped_reachable := 0
	for fixture in fixtures:
		var result: Dictionary = _run_production_rally(
			"limit",
			false,
			1.0,
			int(fixture["start"]),
			float(fixture["center"])
		)
		_expect(bool(result.get("released", false)), "every RF fixture should reach final release")
		_expect(int(result.get("event_changes", 0)) == 1, "each final release should publish exactly one event")
		if not bool(result.get("armed", false)):
			continue
		reachable += 1
		if bool(result.get("clamped", false)):
			clamped_reachable += 1
		if not bool(result.get("guarded", false)):
			misses += 1
	_expect(reachable >= 5, "100%% counterproof should exercise at least five reachable production fixtures (got %d)" % reachable)
	_expect(clamped_reachable >= 1, "100% counterproof should include at least one clamp fixture")
	_expect(misses == reachable, "100%% read failure must make every reachable fixture miss (%d/%d)" % [misses, reachable])
	print("GHOST_SHOT_READ_FAILURE_COUNTERPROOF chance=1.0 misses=%d/%d clamp_reachable=%d" % [misses, reachable, clamped_reachable])


func _test_read_failure_is_revalidated_after_trajectory_rewrite() -> void:
	var result: Dictionary = _run_production_rally("limit", false, 1.0, 1000000, 380.0, true)
	_expect(bool(result.get("armed", false)), "rewrite fixture should arm before its trajectory changes")
	_expect(bool(result.get("revalidation_cleared", false)), "unreachable rewritten trajectory must clear the live latch")


func _test_junior_is_a_strict_zero_chance_leg() -> void:
	var result: Dictionary = _run_production_rally("junior", false, -1.0, 1000000, 380.0)
	_expect(bool(result.get("released", false)), "junior fixture should reach final release")
	_expect(int(result.get("event_id", 0)) == 1, "junior still publishes and acknowledges the real release event")
	_expect(not bool(result.get("armed", false)), "junior 0% chance must be a strict no-op")


func _test_dash_target_uses_the_read_failure_prediction() -> void:
	var followed := 0
	for trial in range(12):
		var result: Dictionary = _run_production_rally(
			"mythic",
			true,
			1.0,
			1200000 + trial * 7919,
			100.0 + float(trial % 6) * 112.0
		)
		if bool(result.get("dash_target_checked", false)):
			followed += 1
			_expect(bool(result.get("dash_target_followed", false)), "boss dash target should follow the read-failure predicted_x")
	_expect(followed >= 1, "dash verification should observe at least one post-read-failure dash candidate")
	print("GHOST_SHOT_READ_FAILURE_DASH predicted_x_followed=%d" % followed)


func _run_production_rally(
	mode: String,
	dash_enabled: bool,
	chance_override: float,
	start_msec: int,
	initial_boss_center: float,
	rewrite_after_arm: bool = false,
	check_stale_after: bool = false
) -> Dictionary:
	seed(start_msec + (1701 if dash_enabled else 0))
	var builder: Object = BossAiContextBuilder.new()
	var power_state: Object = SmasherPowerSmashState.new()
	power_state.begin_activation(0, 0.0, 0, 30.0, true, start_msec)
	power_state.update_freeze(0.0, 0.0)
	var registry := FakeRegistry.new(power_state)
	var owner := FakeOwner.new()
	owner.ai_mode = mode
	var boss_paddle_width: float = builder._get_boss_paddle_width(owner, mode)
	owner.boss_pos = Vector2(
		clampf(initial_boss_center, boss_paddle_width * 0.5, FIELD_WIDTH - boss_paddle_width * 0.5)
		- boss_paddle_width * 0.5,
		BossAiContextBuilder.BOSS_Y
	)
	var boss: Object = CapturingBossAiState.new()
	boss.reset()
	var dash_tokens: int = builder._get_boss_dash_max_tokens(mode, 1)
	boss.boss_dash_max_tokens = dash_tokens
	boss.boss_dash_tokens = dash_tokens
	var ball_controller: Object = BallUpdateController.new()
	var ball_context: Dictionary = _make_ball_context(owner.boss_pos, boss_paddle_width)
	var ball_deps := {
		"power_state": power_state,
		"power_motion_controller": SmasherPowerSmashMotionController.new(),
		"motion_stepper": FakeMotionStepper.new(),
	}
	var previous_event_id := _get_release_event_id(power_state)
	var event_changes := 0
	var scheduled_target := Vector2.ZERO
	var released := false

	for frame in range(PREAMBLE_FRAME_LIMIT):
		_sync_owner(owner, ball_context)
		var ai_context: Dictionary = builder.build_context(owner, registry)
		# Keep the preamble dash-free in this seal so the final-flight dash leg
		# starts with a token and isolates whether its target consumes predicted_x.
		_configure_ai_context(ai_context, false, chance_override, boss_paddle_width)
		var boss_result: Dictionary = boss.update(DELTA, owner.boss_pos, owner.boss_vel, ai_context)
		owner.boss_pos = _vector2(boss_result.get("boss_pos", owner.boss_pos), owner.boss_pos)
		owner.boss_vel = float(boss_result.get("boss_vel", owner.boss_vel))

		ball_context["boss_pos"] = owner.boss_pos
		ball_context["boss_vel"] = owner.boss_vel
		ball_context["current_msec"] = start_msec + int(float(frame) * 1000.0 / 60.0)
		var ball_result: Dictionary = ball_controller.update(DELTA, ball_context, ball_deps)
		var snapshot_value: Variant = ball_result.get("snapshot", {})
		if snapshot_value is Dictionary:
			ball_context.merge(snapshot_value, true)
		if (
			power_state.ghost_state.has_pending_teleport()
			and bool(power_state.ghost_state.pending_teleport.get("fire_on_arrive", false))
		):
			scheduled_target = _vector2(power_state.ghost_state.pending_teleport.get("target", Vector2.ZERO), Vector2.ZERO)
		var event_id := _get_release_event_id(power_state)
		if event_id != previous_event_id:
			event_changes += 1
			previous_event_id = event_id
		if (
			scheduled_target != Vector2.ZERO
			and not power_state.is_ghost_shot_motion_active()
			and not bool(ball_context.get("skip_ball_motion_step", true))
			and _vector2(ball_context.get("ball_vel", Vector2.ZERO), Vector2.ZERO).length() >= 12.0
		):
			released = true
			break

	if not released:
		return {"released": false, "event_id": _get_release_event_id(power_state), "event_changes": event_changes}

	var ball_pos: Vector2 = _vector2(ball_context.get("ball_pos", Vector2.ZERO), Vector2.ZERO)
	var ball_vel: Vector2 = _vector2(ball_context.get("ball_vel", Vector2.ZERO), Vector2.ZERO)
	var motion_stepper: Object = BallMotionStepper.new()
	var armed := false
	var armed_frames := 0
	var guarded := false
	var context_event_id := 0
	var previous_flinch := INF
	var flinch_monotonic := true
	var rewrite_pending := false
	var revalidation_cleared := false
	var dash_target_checked := false
	var dash_target_followed := false
	var stale_suppressed := false

	for _frame in range(FLIGHT_FRAME_LIMIT):
		if rewrite_pending:
			ball_pos = Vector2(owner.boss_pos.x + boss_paddle_width * 0.5, 110.0)
			ball_vel = Vector2(0.0, -20.0)
		owner.ball_pos = ball_pos
		owner.ball_vel = ball_vel
		var ai_context: Dictionary = builder.build_context(owner, registry)
		_configure_ai_context(ai_context, dash_enabled, chance_override, boss_paddle_width)
		context_event_id = int(ai_context.get("ghost_shot_read_event_id", 0))
		var exact_arrival: float = boss.prediction_state.predict_exact_arrival_x(
			ball_pos,
			ball_vel,
			0.0,
			FIELD_WIDTH,
			boss_paddle_width,
			ai_context,
			1.0
		)
		boss.clear_dash_candidate_capture()
		var boss_result: Dictionary = boss.update(DELTA, owner.boss_pos, owner.boss_vel, ai_context)
		owner.boss_pos = _vector2(boss_result.get("boss_pos", owner.boss_pos), owner.boss_pos)
		owner.boss_vel = float(boss_result.get("boss_vel", owner.boss_vel))
		var read_active: bool = bool(boss.prediction_state.kick_read_failure_active)
		if read_active:
			armed = true
			armed_frames += 1
			var flinch: float = float(boss.prediction_state.kick_read_flinch_frames)
			if is_finite(previous_flinch) and flinch > previous_flinch + 0.001:
				flinch_monotonic = false
			previous_flinch = flinch
			if rewrite_after_arm:
				rewrite_pending = true
		elif rewrite_pending:
			revalidation_cleared = true
			break

		if bool(boss.dash_candidate_captured) and read_active:
			dash_target_checked = true
			var predicted_delta: float = float(boss.dash_candidate_x) - exact_arrival
			var miss_threshold: float = (
				boss_paddle_width * 0.5
				+ BossAiContextBuilder.HITBOX_PADDING
				+ BossAiContextBuilder.BALL_SIZE * 0.5
			)
			dash_target_followed = absf(predicted_delta) >= miss_threshold - 0.001

		var collision_context: Dictionary = ai_context.duplicate()
		collision_context["height"] = FIELD_HEIGHT
		collision_context["boss_pos"] = owner.boss_pos
		collision_context["boss_paddle_size"] = Vector2(boss_paddle_width, BossAiContextBuilder.BOSS_HITBOX_HEIGHT)
		collision_context["player_paddle_size"] = Vector2(BossAiContextBuilder.PADDLE_WIDTH, 50.0)
		collision_context["boss_collision_cooldown"] = 0.0
		collision_context["player_collision_cooldown"] = 0.0
		var motion_result: Dictionary = motion_stepper.step(ball_pos, ball_vel, ball_vel, collision_context)
		ball_pos = _vector2(motion_result.get("ball_pos", ball_pos), ball_pos)
		var event := str(motion_result.get("event", "none"))
		if event == "boss_paddle":
			guarded = true
			break
		if event == "player_scored":
			break
		if event == "wall":
			ball_vel.x = absf(ball_vel.x) if str(motion_result.get("side", "")) == "left" else -absf(ball_vel.x)

	if check_stale_after:
		# Expire/acknowledge through the real BossAiState inactive-ball branch,
		# then present an ordinary rising ball with the same published serial.
		owner.ball_active = false
		owner.ball_pos = Vector2(380.0, 300.0)
		owner.ball_vel = Vector2(0.0, 12.0)
		var expired_context: Dictionary = builder.build_context(owner, registry)
		_configure_ai_context(expired_context, false, 1.0, boss_paddle_width)
		boss.update(DELTA, owner.boss_pos, owner.boss_vel, expired_context)
		owner.ball_active = true
		owner.ball_vel = Vector2(0.0, -20.0)
		var next_ball_context: Dictionary = builder.build_context(owner, registry)
		_configure_ai_context(next_ball_context, false, 1.0, boss_paddle_width)
		boss.update(DELTA, owner.boss_pos, owner.boss_vel, next_ball_context)
		stale_suppressed = not bool(boss.prediction_state.kick_read_failure_active)

	return {
		"released": true,
		"event_id": _get_release_event_id(power_state),
		"event_changes": event_changes,
		"context_event_id": context_event_id,
		"armed": armed,
		"armed_frames": armed_frames,
		"flinch_monotonic": flinch_monotonic and armed_frames >= 2,
		"guarded": guarded,
		"revalidation_cleared": revalidation_cleared,
		"dash_target_checked": dash_target_checked,
		"dash_target_followed": dash_target_followed,
		"stale_suppressed": stale_suppressed,
		"clamped": (
			is_equal_approx(scheduled_target.x, BALL_RADIUS)
			or is_equal_approx(scheduled_target.x, FIELD_WIDTH - BALL_RADIUS)
		),
	}


func _build_profile_context(mode: String) -> Dictionary:
	var power_state: Object = SmasherPowerSmashState.new()
	var owner := FakeOwner.new()
	owner.ai_mode = mode
	return BossAiContextBuilder.new().build_context(owner, FakeRegistry.new(power_state))


func _configure_ai_context(
	context: Dictionary,
	dash_enabled: bool,
	chance_override: float,
	boss_paddle_width: float
) -> void:
	context["boss_dash_enabled"] = dash_enabled
	context["boss_dash_trigger_chance"] = 1.0
	context["boss_dash_chain_trigger_chance"] = 1.0
	context["boss_paddle_width"] = boss_paddle_width
	context["boss_paddle_size"] = Vector2(boss_paddle_width, BossAiContextBuilder.BOSS_HITBOX_HEIGHT)
	context["boss_collision_cooldown"] = 0.0
	if chance_override >= 0.0:
		context["boss_ghost_shot_read_failure_chance"] = chance_override


func _sync_owner(owner: Object, ball_context: Dictionary) -> void:
	owner.ball_pos = _vector2(ball_context.get("ball_pos", owner.ball_pos), owner.ball_pos)
	owner.ball_vel = _vector2(ball_context.get("ball_vel", owner.ball_vel), owner.ball_vel)


func _get_release_event_id(power_state: Object) -> int:
	if power_state != null and power_state.has_method("get_ghost_shot_read_event_id"):
		return int(power_state.get_ghost_shot_read_event_id())
	return 0


func _make_ball_context(boss_pos: Vector2, boss_paddle_width: float) -> Dictionary:
	return {
		"selected_character_type": "smasher",
		"ball_active": true,
		"ball_pos": Vector2(380.0, 520.0),
		"ball_vel": Vector2(2.0, -11.0),
		"ball_size": BossAiContextBuilder.BALL_SIZE,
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
		"player_paddle_size": Vector2(BossAiContextBuilder.PADDLE_WIDTH, 50.0),
		"boss_paddle_size": Vector2(boss_paddle_width, BossAiContextBuilder.BOSS_HITBOX_HEIGHT),
		"boss_paddle_width": boss_paddle_width,
		"boss_hitbox_height": BossAiContextBuilder.BOSS_HITBOX_HEIGHT,
		"current_stage": 1,
		"max_ball_speed": 26.0,
		"power_smash_max_ball_speed": 35.0,
	}


func _vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

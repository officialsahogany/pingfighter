extends SceneTree

const BallUpdateController := preload("res://scripts/ball/ball_update_controller.gd")
const SmasherPowerSmashMotionController := preload("res://scripts/characters/smasher_power_smash_motion_controller.gd")
const SmasherPowerSmashState := preload("res://scripts/characters/smasher_power_smash_state.gd")

const FIELD_WIDTH := 760.0
const BALL_RADIUS := 14.3
const BOSS_PADDLE_WIDTH := 100.0
const BOSS_LEFT := 330.0
const BOSS_CENTER_X := BOSS_LEFT + BOSS_PADDLE_WIDTH * 0.5
const MIN_TELEPORT_DISTANCE := 250.0
const MAX_TELEPORT_DISTANCE := 400.0
const SHORT_DISTANCE_MAX := 285.0
const CLAMP_DISTANCE_MIN := 375.0

var _failures: Array[String] = []


class FakeMotionStepper:
	extends RefCounted

	func step(ball_pos: Vector2, delta: Vector2, _ball_vel: Vector2, _context: Dictionary) -> Dictionary:
		return {
			"ball_pos": ball_pos + delta,
			"event": "none",
		}


func _init() -> void:
	_verify_center_anchor_and_ball_radius_clamp_through_ball_path()

	if _failures.is_empty():
		print("smasher_ghost_shot_teleport_anchor_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_center_anchor_and_ball_radius_clamp_through_ball_path() -> void:
	var fixtures: Array[Dictionary] = [
		_find_fixture(true, false),
		_find_fixture(false, false),
		_find_fixture(true, true),
		_find_fixture(false, true),
	]
	var saw_right := false
	var saw_left := false
	var saw_right_clamp := false
	var saw_left_clamp := false
	var right_distance := 0.0
	var left_distance := 0.0

	for fixture in fixtures:
		_expect(not fixture.is_empty(), "fixture search should find every side/clamp combination")
		if fixture.is_empty():
			continue
		var start_msec: int = int(fixture["start_msec"])
		var side: float = float(fixture["side"])
		var requested_distance: float = float(fixture["distance"])
		var raw_target_x: float = BOSS_CENTER_X + side * requested_distance
		var expected_target_x: float = clamp(raw_target_x, BALL_RADIUS, FIELD_WIDTH - BALL_RADIUS)
		var result: Dictionary = _run_production_ball_path(start_msec)
		_expect(bool(result.get("released", false)), "production ball path should reach the final ghost-shot release")
		if not bool(result.get("released", false)):
			continue
		var actual_target: Vector2 = _vector2(result.get("target", Vector2.ZERO), Vector2.ZERO)
		var actual_distance: float = absf(actual_target.x - BOSS_CENTER_X)
		var clamped_fixture: bool = bool(fixture["clamped"])

		_expect(
			is_equal_approx(actual_target.x, expected_target_x),
			"final teleport should anchor to boss center and clamp at ball radius "
			+ "(side=%s requested=%.3f expected=%.3f actual=%.3f)" % [
				"right" if side > 0.0 else "left",
				requested_distance,
				expected_target_x,
				actual_target.x,
			]
		)
		_expect(
			actual_distance >= MIN_TELEPORT_DISTANCE - 0.001,
			"center-relative final teleport distance must never compress below 250px in the centered fixture"
		)
		_expect(
			actual_distance <= MAX_TELEPORT_DISTANCE + 0.001,
			"center-relative final teleport distance must remain within the 400px source contract"
		)

		if side > 0.0:
			saw_right = true
			right_distance = actual_distance if not clamped_fixture else right_distance
			saw_right_clamp = saw_right_clamp or clamped_fixture
		else:
			saw_left = true
			left_distance = actual_distance if not clamped_fixture else left_distance
			saw_left_clamp = saw_left_clamp or clamped_fixture

	_expect(saw_right and saw_left, "seal should traverse both final-teleport sides")
	_expect(saw_right_clamp and saw_left_clamp, "seal should traverse both ball-radius clamp edges")
	print(
		"GHOST_SHOT_ANCHOR_PRODUCTION_PATH sides=both clamp=both right_distance=%.3f left_distance=%.3f" % [
			right_distance,
			left_distance,
		]
	)


func _find_fixture(want_right: bool, want_clamped: bool) -> Dictionary:
	for start_msec in range(1000, 20000):
		var sample: Dictionary = _sample_final_rng(start_msec)
		var side: float = float(sample["side"])
		var distance: float = float(sample["distance"])
		if (side > 0.0) != want_right:
			continue
		var raw_target_x: float = BOSS_CENTER_X + side * distance
		var clamped_fixture: bool = raw_target_x < BALL_RADIUS or raw_target_x > FIELD_WIDTH - BALL_RADIUS
		if clamped_fixture != want_clamped:
			continue
		if want_clamped and distance < CLAMP_DISTANCE_MIN:
			continue
		if not want_clamped and distance > SHORT_DISTANCE_MAX:
			continue
		return {
			"start_msec": start_msec,
			"side": side,
			"distance": distance,
			"clamped": clamped_fixture,
		}
	return {}


func _sample_final_rng(start_msec: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	# Production `_seeded_rng(start_msec + 99991)` normalizes with abs()+1.
	rng.seed = int(abs(start_msec + 99991)) + 1
	return {
		"side": -1.0 if rng.randf() < 0.5 else 1.0,
		"distance": rng.randf_range(MIN_TELEPORT_DISTANCE, MAX_TELEPORT_DISTANCE),
	}


func _run_production_ball_path(start_msec: int) -> Dictionary:
	var power_state: Object = SmasherPowerSmashState.new()
	power_state.begin_activation(0, 0.0, 0, 30.0, true, start_msec)
	power_state.update_freeze(0.0, 0.0)
	var context: Dictionary = _base_context()
	var deps: Dictionary = {
		"power_state": power_state,
		"power_motion_controller": SmasherPowerSmashMotionController.new(),
		"motion_stepper": FakeMotionStepper.new(),
	}
	var controller: Object = BallUpdateController.new()

	for frame in range(320):
		context["current_msec"] = start_msec + int(float(frame) * 1000.0 / 60.0)
		var result: Dictionary = controller.update(1.0 / 60.0, context, deps)
		var snapshot: Variant = result.get("snapshot", {})
		if not (snapshot is Dictionary):
			continue
		var frame_snapshot: Dictionary = snapshot
		context.merge(frame_snapshot, true)
		if (
			not power_state.is_ghost_shot_motion_active()
			and not bool(context.get("skip_ball_motion_step", true))
			and _vector2(context.get("ball_vel", Vector2.ZERO), Vector2.ZERO).length() >= 12.0
		):
			return {
				"released": true,
				# BallUpdateController records the teleport destination immediately before
				# the shared motion step advances the newly fired ball.
				"target": _vector2(frame_snapshot.get("previous_ball_pos", Vector2.ZERO), Vector2.ZERO),
			}
	return {"released": false}


func _base_context() -> Dictionary:
	return {
		"selected_character_type": "smasher",
		"ball_active": true,
		"ball_pos": Vector2(380.0, 520.0),
		"ball_vel": Vector2(2.0, -11.0),
		"ball_size": BALL_RADIUS * 2.0,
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
		"boss_pos": Vector2(BOSS_LEFT, 25.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"boss_paddle_size": Vector2(BOSS_PADDLE_WIDTH, 40.0),
		"boss_paddle_width": BOSS_PADDLE_WIDTH,
		"boss_hitbox_height": 40.0,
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

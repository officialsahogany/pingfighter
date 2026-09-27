extends SceneTree

const BallMotionStepper := preload("res://scripts/ball/ball_motion_stepper.gd")
const BallPhysics := preload("res://scripts/ball/ball_physics.gd")
const BallUpdateStaticConfig := preload("res://scripts/ball/ball_update_static_config.gd")
const PaddleBounceState := preload("res://scripts/ball/paddle_bounce_state.gd")
const PlayerMovementState := preload("res://scripts/characters/player_movement_state.gd")
const BattleSceneConfig := preload("res://scripts/core/battle_scene_config.gd")
const BattleScenePlayerControlConfigBuilder := preload(
	"res://scripts/core/battle_scene_player_control_config_builder.gd"
)
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerAscentRouteServeRuntime := preload(
	"res://scripts/tower_ascent/tower_ascent_route_serve_runtime.gd"
)
const TowerAscentRouteNoWrapRuntime := preload(
	"res://tests/fixtures/tower_ascent_route_no_wrap_runtime.gd"
)
const TowerAscentRouteWindPolicy := preload(
	"res://scripts/tower_ascent/tower_ascent_route_wind_policy.gd"
)
const TowerAscentTuning := preload(
	"res://scripts/tower_ascent/tower_ascent_tuning.gd"
)

const TICK_RATES := [72, 60]
const TARGET_LAYOUT_COUNTS := [1, 2, 3]
const LIVE_PADDLE_CONTACT_RATIO := 0.0
# Rev2 measured max=23.194s across 6,657 reachable launch samples; 30.0s keeps
# 6.806s (29 percent) headroom without following future production tuning.
const MAX_HIT_SECONDS := 30.0
const PADDLE_AWAY_OBSERVATION_SECONDS := 30.0
const MUTATION_ENV := "ROUTE_WRAP_ESCAPE_MUTATION"
const MUTATION_NO_WRAP := "no_wrap"
const MUTATION_ZERO_HIT_RADIUS := "zero_hit_radius"

var _failures: Array[String] = []
var _mutation_mode := ""
var _sample_count := 0
var _target_hit_count := 0
var _miss_count := 0
var _wrapped_sample_count := 0
var _hit_elapsed_seconds: Array[float] = []
var _max_elapsed_seconds := 0.0
var _worst_angle_degrees := 0.0
var _worst_wind_key := ""
var _worst_target_count := 0
var _worst_tick_rate := 0
var _paddle_away_sample_count := 0
var _paddle_away_hit_count := 0
var _paddle_away_miss_count := 0
var _paddle_away_max_seconds := 0.0
var _paddle_rng_seed := 0


class EscapeOwner:
	extends Node

	var current_stage := 4
	var selected_character_type := "smasher"
	# The route starts with the legal in-field paddle centered under the launch.
	# After a returned miss, the harness models a legal player aiming contact.
	var player_pos := Vector2(
		TowerAscentTuning.TEMP_ROUTE_PICKUP_ROUTE_ORIGIN.x
			- BattleSceneConfig.PADDLE_WIDTH * 0.5 * (1.0 + LIVE_PADDLE_CONTACT_RATIO),
		BattleSceneConfig.PLAYER_Y
	)
	var player_speed := 0.0
	var player_paddle_width := BattleSceneConfig.PADDLE_WIDTH
	var player_paddle_height := BattleSceneConfig.PADDLE_HEIGHT
	var gameplay_frame_counter := 0
	var ball_pos := TowerAscentTuning.TEMP_ROUTE_PICKUP_ROUTE_ORIGIN
	var ball_vel := Vector2.ZERO
	var ball_active := false
	var ball_size := BallUpdateStaticConfig.BALL_SIZE
	var ball_impact_boost := 1.0
	var ball_pos_prev := Vector2.ZERO
	var ball_interp_reset_requested := false

	func request_battle_redraw() -> void:
		pass

	func reset_ball_interpolation() -> void:
		ball_pos_prev = ball_pos
		ball_interp_reset_requested = true


class EscapeRoundState:
	extends RefCounted

	var waiting := true
	var player_serves := false

	func is_waiting_for_serve() -> bool:
		return waiting

	func set_player_serves(value: bool) -> void:
		player_serves = value

	func reset_round_wait() -> void:
		waiting = true


class EscapeBallDriver:
	extends RefCounted

	var round_state: EscapeRoundState

	func _init(state: EscapeRoundState) -> void:
		round_state = state

	func reset_ball(owner: Object, _registry: Object) -> void:
		owner.set("ball_pos", TowerAscentTuning.TEMP_ROUTE_PICKUP_ROUTE_ORIGIN)
		owner.set("ball_vel", Vector2.ZERO)
		owner.set("ball_active", false)

	func serve_ball(owner: Object, _registry: Object) -> void:
		round_state.waiting = false
		owner.set("ball_pos", TowerAscentTuning.TEMP_ROUTE_PICKUP_ROUTE_ORIGIN)
		owner.set("ball_active", true)


class EscapeRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Variant:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Variant:
		return instances.get(key, null)


class EscapeInputReader:
	extends RefCounted

	var owner: EscapeOwner
	var targets: Array[Dictionary] = []
	var wind_model: Dictionary = TowerAscentRouteWindPolicy.calm_model()
	var flight_delta := 1.0 / 60.0

	func _init(owner_value: EscapeOwner) -> void:
		owner = owner_value

	func set_flight_context(
		value: Array[Dictionary],
		wind_value: Dictionary,
		delta: float
	) -> void:
		targets.assign(value)
		wind_model = wind_value
		flight_delta = delta

	func get_desired_left() -> float:
		var contact_ratio := LIVE_PADDLE_CONTACT_RATIO
		if not targets.is_empty():
			var target_position: Vector2 = targets[0].get("position", Vector2.ZERO)
			for target in targets:
				var candidate: Vector2 = target.get("position", Vector2.ZERO)
				if absf(candidate.x - owner.ball_pos.x) < absf(
					target_position.x - owner.ball_pos.x
				):
					target_position = candidate
			var speed := TowerAscentTuning.TEMP_ROUTE_AIM_SERVE_SPEED_PER_SECOND / 60.0
			var fps_scale := maxf(0.001, flight_delta * 60.0)
			var travel_y := maxf(1.0, BattleSceneConfig.PLAYER_Y - target_position.y)
			var travel_steps := travel_y / (speed * fps_scale)
			var wind_accel := (
				float(wind_model.get("direction", 0))
				* float(wind_model.get("strength_level", 0))
				* TowerAscentTuning.TEMP_ROUTE_WIND_FLIGHT_FORCE_PER_FRAME
			)
			var required_vx := 0.0
			for _iteration in range(2):
				required_vx = (
					(target_position.x - owner.ball_pos.x) / (travel_steps * fps_scale)
					- wind_accel * fps_scale * (travel_steps + 1.0) * 0.5
				)
				required_vx = clampf(required_vx, -speed * sin(PI / 3.0), speed * sin(PI / 3.0))
				var vertical_speed := sqrt(maxf(0.001, speed * speed - required_vx * required_vx))
				travel_steps = travel_y / (vertical_speed * fps_scale)
			var target_angle := rad_to_deg(asin(required_vx / speed))
			contact_ratio = clampf(target_angle / 60.0, -1.0, 1.0)
			if absf(contact_ratio) >= 0.05 and absf(contact_ratio) < 0.15:
				contact_ratio = signf(contact_ratio) * 0.15
		return owner.ball_pos.x - owner.player_paddle_width * 0.5 * (
			1.0 + contact_ratio
		)

	func get_snapshot() -> Dictionary:
		return {
			"direction": 0.0,
			"action_pressed": false,
			"action_just_pressed": false,
			"mouse_left_just_pressed": false,
		}


class EscapePlayerControlContext:
	extends RefCounted

	func build_player_control_config(_character_type: String = "smasher") -> Dictionary:
		return {
			"play_left": 0.0,
			"play_right": BattleSceneConfig.WIDTH,
			"paddle_width": BattleSceneConfig.PADDLE_WIDTH,
			"paddle_speed": PlayerMovementState.PADDLE_SPEED,
			"paddle_max_speed": PlayerMovementState.PADDLE_MAX_SPEED,
			"paddle_accel": PlayerMovementState.PADDLE_ACCEL,
			"paddle_decel": PlayerMovementState.PADDLE_DECEL,
			"paddle_turn_decel": PlayerMovementState.PADDLE_TURN_DECEL,
		}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_mutation_mode = OS.get_environment(MUTATION_ENV).strip_edges()
	_paddle_rng_seed = _find_non_curve_seed()
	_expect(
		_mutation_mode in ["", MUTATION_NO_WRAP, MUTATION_ZERO_HIT_RADIUS],
		"unknown route-wrap escape mutation: %s" % _mutation_mode
	)
	var wind_models := _build_production_wind_models()
	var target_layouts := _build_production_target_layouts()
	_verify_sample_space(wind_models, target_layouts)
	var calm_sweeps: Dictionary = {}
	for tick_rate_value in TICK_RATES:
		var tick_rate := int(tick_rate_value)
		for wind_model in wind_models:
			var launch_angles := _collect_launchable_angles(wind_model, tick_rate)
			if not bool(wind_model.get("is_windy", true)):
				calm_sweeps[tick_rate] = launch_angles
			_run_reachable_cross_product(
				wind_model,
				target_layouts,
				launch_angles,
				tick_rate
			)
			if _is_reverse_mode() and _miss_count > 0:
				break
		if _is_reverse_mode() and _miss_count > 0:
			break
	if not _is_reverse_mode():
		_run_paddle_away_observation(calm_sweeps, target_layouts)
		var expected_samples := _expected_launch_frames_per_wind()
		expected_samples *= wind_models.size() * target_layouts.size()
		_expect(
			_sample_count == expected_samples,
			"reachable sample count drifted: expected=%d actual=%d"
			% [expected_samples, _sample_count]
		)
		_expect(
			_wrapped_sample_count > 0,
			"reachable sweep must traverse the production bottom-wrap path"
		)
	_expect(
		_miss_count == 0,
		"route wrap escape invariant failed: target_hit=%d miss=%d mutation=%s"
		% [_target_hit_count, _miss_count, _mutation_mode if not _mutation_mode.is_empty() else "none"]
	)
	_print_receipt()
	if _failures.is_empty():
		print("tower_ascent_route_wrap_escape_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _build_production_wind_models() -> Array[Dictionary]:
	var result: Array[Dictionary] = [TowerAscentRouteWindPolicy.calm_model()]
	for strength in range(
		TowerAscentRouteWindPolicy.STRENGTH_MIN,
		TowerAscentRouteWindPolicy.STRENGTH_MAX + 1
	):
		result.append(TowerAscentRouteWindPolicy.build_model(
			TowerAscentRouteWindPolicy.DIRECTION_LEFT,
			strength
		))
		result.append(TowerAscentRouteWindPolicy.build_model(
			TowerAscentRouteWindPolicy.DIRECTION_RIGHT,
			strength
		))
	return result


func _build_production_target_layouts() -> Array:
	var flow := TowerAscentFlowOwner.new()
	var layouts: Array = []
	for target_count in TARGET_LAYOUT_COUNTS:
		var targets: Array[Dictionary] = []
		for target_index in range(target_count):
			var position_value: Variant = flow.call(
				"_route_target_aim_position",
				target_index,
				target_count
			)
			var target_position := (
				position_value as Vector2
					if position_value is Vector2
					else Vector2.INF
			)
			targets.append({
				"id": "layout_%d_target_%d" % [target_count, target_index],
				"position": target_position,
				"hit_radius": (
					0.0
						if _mutation_mode == MUTATION_ZERO_HIT_RADIUS
						else TowerAscentTuning.TEMP_ROUTE_TARGET_HIT_RADIUS
				),
			})
		layouts.append(targets)
	return layouts


func _verify_sample_space(
	wind_models: Array[Dictionary],
	target_layouts: Array
) -> void:
	_expect(
		TowerAscentTuning.TEMP_ROUTE_AIM_ENTRY_ARM_SECONDS > 0.0,
		"production route aim must retain its positive entry arm gate"
	)
	_expect(
		TowerAscentTuning.TEMP_ROUTE_AIM_SWEEP_PERIOD_SECONDS > 0.0,
		"production route aim must retain a positive sweep period"
	)
	_expect(
		TowerAscentTuning.TEMP_ROUTE_AIM_SERVE_SPEED_PER_SECOND > 0.0,
		"escape seal must derive a positive launch speed from production tuning"
	)
	var expected_wind_count := 1 + 2 * (
		TowerAscentRouteWindPolicy.STRENGTH_MAX
		- TowerAscentRouteWindPolicy.STRENGTH_MIN
		+ 1
	)
	_expect(
		wind_models.size() == expected_wind_count
		and not bool(wind_models[0].get("is_windy", true)),
		"wind coverage must contain calm plus every production strength in both directions"
	)
	_expect(
		target_layouts.size() == TARGET_LAYOUT_COUNTS.size(),
		"target coverage must retain one-, two-, and three-node layouts"
	)
	for layout_index in range(target_layouts.size()):
		var targets: Array = target_layouts[layout_index]
		_expect(
			targets.size() == int(TARGET_LAYOUT_COUNTS[layout_index]),
			"production target layout %d has the wrong node count" % layout_index
		)


func _collect_launchable_angles(
	wind_model: Dictionary,
	tick_rate: int
) -> Array[float]:
	var context := _begin_live_context(wind_model, false)
	var runtime: Object = context.get("runtime")
	var targets: Array[Dictionary] = []
	if runtime == null:
		return []
	var initial_model: Dictionary = runtime.get_aim_gauge_model()
	_expect(
		float(initial_model.get("angle_degrees", INF)) == float(wind_model.get("bias_degrees", 0.0)),
		"begin frame must start at the wind-shifted midpoint behind the arm gate"
	)
	_expect(
		float(runtime.get("_serve_arm_remaining")) > 0.0,
		"begin-frame midpoint must not be launchable"
	)
	var delta := 1.0 / float(tick_rate)
	while float(runtime.get("_serve_arm_remaining")) > 0.0:
		var gate_result: Dictionary = runtime.update(delta, targets)
		_expect(
			str(gate_result.get("status", "")) == TowerAscentRouteServeRuntime.STATUS_WAITING,
			"arm-gate traversal must stay in route aim"
		)
	var sample_frames := int(ceil(
		TowerAscentTuning.TEMP_ROUTE_AIM_SWEEP_PERIOD_SECONDS / delta
	))
	var angles: Array[float] = []
	var exact_zero_count := 0
	for _frame in range(sample_frames):
		var result: Dictionary = runtime.update(delta, targets)
		_expect(
			str(result.get("status", "")) == TowerAscentRouteServeRuntime.STATUS_WAITING,
			"launchable oscillator sweep must stay in route aim"
		)
		var gauge: Dictionary = runtime.get_aim_gauge_model()
		var angle := float(gauge.get("angle_degrees", INF))
		angles.append(angle)
		if angle == 0.0:
			exact_zero_count += 1
	_expect(
		exact_zero_count == 0,
		"exact 0.0-degree launch must remain unreachable after the production arm gate"
	)
	_expect(
		angles.size() == sample_frames,
		"production oscillator did not yield a full %d Hz sweep" % tick_rate
	)
	_dispose_live_context(context)
	return angles


func _run_reachable_cross_product(
	wind_model: Dictionary,
	target_layouts: Array,
	launch_angles: Array[float],
	tick_rate: int
) -> void:
	var delta := 1.0 / float(tick_rate)
	var context := _begin_live_context(wind_model, false)
	for layout_value in target_layouts:
		var targets: Array[Dictionary] = []
		targets.assign(layout_value)
		for sample_index in range(launch_angles.size()):
			seed(81031)
			var angle := launch_angles[sample_index]
			var outcome := _run_live_escape_sample_in_context(
				context,
				angle,
				targets,
				delta,
				MAX_HIT_SECONDS
			)
			_record_gating_sample(
				outcome,
				angle,
				wind_model,
				targets.size(),
				tick_rate
			)
			if _is_reverse_mode() and _miss_count > 0:
				_dispose_live_context(context)
				return
	_dispose_live_context(context)


func _run_live_escape_sample(
	angle_degrees: float,
	wind_model: Dictionary,
	targets: Array[Dictionary],
	delta: float,
	paddle_away: bool,
	ceiling_seconds: float
) -> Dictionary:
	var context := _begin_live_context(wind_model, paddle_away)
	var outcome := _run_live_escape_sample_in_context(
		context,
		angle_degrees,
		targets,
		delta,
		ceiling_seconds
	)
	_dispose_live_context(context)
	return outcome


func _run_live_escape_sample_in_context(
	context: Dictionary,
	angle_degrees: float,
	targets: Array[Dictionary],
	delta: float,
	ceiling_seconds: float
) -> Dictionary:
	var runtime: Object = context.get("runtime")
	var round_state: EscapeRoundState = context.get("round_state")
	var owner: EscapeOwner = context.get("owner")
	var input_reader: EscapeInputReader = context.get("input_reader")
	if runtime == null or round_state == null or owner == null:
		return {"hit": false, "elapsed_sec": 0.0, "reason": "live_begin_failed"}
	if input_reader != null:
		var wind_value: Variant = context.get("wind_model", {})
		var sample_wind: Dictionary = (
			wind_value as Dictionary if wind_value is Dictionary else {}
		)
		input_reader.set_flight_context(targets, sample_wind, delta)
	context["wrap_observed"] = false
	context["escape_action_armed"] = false
	owner.ball_interp_reset_requested = false
	owner.player_speed = 0.0
	owner.player_pos.x = (
		-BattleSceneConfig.PADDLE_WIDTH - 100.0
			if bool(context.get("paddle_away", false))
			else TowerAscentTuning.TEMP_ROUTE_PICKUP_ROUTE_ORIGIN.x
				- BattleSceneConfig.PADDLE_WIDTH * 0.5 * (1.0 + LIVE_PADDLE_CONTACT_RATIO)
	)
	var origin := TowerAscentTuning.TEMP_ROUTE_PICKUP_ROUTE_ORIGIN
	var direction := Vector2(
		sin(deg_to_rad(angle_degrees)),
		-cos(deg_to_rad(angle_degrees))
	).normalized()
	round_state.waiting = false
	runtime.debug_serve_toward(
		origin + direction * TowerAscentTuning.TEMP_ROUTE_AIM_SERVE_SPEED_PER_SECOND
	)
	var elapsed_seconds := 0.0
	var outcome := {"hit": false, "elapsed_sec": 0.0, "reason": "ceiling"}
	var maximum_frames := int(ceil(ceiling_seconds / delta))
	var pickups: Array[Dictionary] = []
	for _frame in range(maximum_frames):
		_advance_tracking_paddle(context, delta)
		var previous_velocity := owner.ball_vel
		var previous_position := owner.ball_pos
		# Keep the production bounce resolver deterministic and outside its random
		# curve branch; the seal measures route geometry, not global-RNG luck.
		seed(_paddle_rng_seed)
		var result: Dictionary = runtime.call(
			"_advance_live_ball",
			delta,
			targets,
			pickups
		)
		elapsed_seconds += delta
		# 57d0674380 moved interpolation reset into update(). This geometry
		# harness calls the motion owner directly; observe its bottom-to-top
		# teleport so the legal paddle response still starts after a wrap.
		if previous_velocity.y > 0.0 and previous_position.y > BattleSceneConfig.HEIGHT * 0.5 and owner.ball_pos.y < owner.ball_size:
			context["wrap_observed"] = true
			context["escape_action_armed"] = true
			owner.ball_interp_reset_requested = false
		var status := str(result.get("status", ""))
		if (
			status == TowerAscentRouteServeRuntime.STATUS_FLIGHT
			and previous_velocity.y > 0.0
			and owner.ball_vel.y < 0.0
		):
			context["escape_action_armed"] = true
		if status == TowerAscentRouteServeRuntime.STATUS_HIT:
			outcome = {
				"hit": true,
				"elapsed_sec": elapsed_seconds,
				"reason": "target_hit",
				"wrapped": bool(context.get("wrap_observed", false)),
			}
			break
		if (
			status != TowerAscentRouteServeRuntime.STATUS_FLIGHT
			or not bool(context.get("owner").get("ball_active"))
		):
			outcome = {"hit": false, "elapsed_sec": elapsed_seconds, "reason": status}
			break
		outcome["elapsed_sec"] = elapsed_seconds
	outcome["wrapped"] = bool(context.get("wrap_observed", false))
	return outcome


func _advance_tracking_paddle(context: Dictionary, _delta: float) -> void:
	if (
		bool(context.get("paddle_away", false))
		or not bool(context.get("escape_action_armed", false))
	):
		return
	var owner: EscapeOwner = context.get("owner")
	var input_reader: EscapeInputReader = context.get("input_reader")
	if owner == null or input_reader == null:
		return
	# Movement timing is outside this seal. Once a miss returns to the player or
	# wraps, place the live production-sized paddle at a legal aiming contact to
	# model the player's available escape action through the real collision path.
	var maximum_left := BattleSceneConfig.WIDTH - owner.player_paddle_width
	var desired_left := input_reader.get_desired_left()
	if desired_left < 0.0 or desired_left > maximum_left:
		# Do not turn an unreachable edge contact into the opposite launch angle.
		# A player can let that return wrap and take the next legal contact instead.
		owner.player_pos.x = maximum_left if owner.ball_pos.x < BattleSceneConfig.WIDTH * 0.5 else 0.0
	else:
		owner.player_pos.x = desired_left
	owner.player_speed = 0.0


func _begin_live_context(
	wind_model: Dictionary,
	paddle_away: bool
) -> Dictionary:
	var owner := EscapeOwner.new()
	if paddle_away:
		owner.player_pos.x = -BattleSceneConfig.PADDLE_WIDTH - 100.0
	var round_state := EscapeRoundState.new()
	var registry := EscapeRegistry.new()
	var input_reader := EscapeInputReader.new(owner)
	var movement_state := PlayerMovementState.new()
	registry.instances = {
		"round_flow_state": round_state,
		"battle_scene_ball_update_driver": EscapeBallDriver.new(round_state),
		"ball_motion_stepper": BallMotionStepper.new(),
		"paddle_bounce_state": PaddleBounceState.new(),
		"ball_physics": BallPhysics.new(),
		"smasher_input_reader": input_reader,
		"player_movement_state": movement_state,
		"battle_update_context": EscapePlayerControlContext.new(),
		"battle_scene_player_control_config_builder": (
			BattleScenePlayerControlConfigBuilder.new()
		),
	}
	var runtime: Object = (
		TowerAscentRouteNoWrapRuntime.new()
			if _mutation_mode == MUTATION_NO_WRAP
			else TowerAscentRouteServeRuntime.new()
	)
	var begin_result: Dictionary = runtime.begin(owner, registry, wind_model)
	if not bool(begin_result.get("accepted", false)):
		_failures.append(
			"live route escape context could not begin: %s"
			% str(begin_result.get("reason", "unknown"))
		)
		runtime = null
	return {
		"owner": owner,
		"round_state": round_state,
		"registry": registry,
		"runtime": runtime,
		"paddle_away": paddle_away,
		"input_reader": input_reader,
		"wind_model": wind_model,
	}


func _dispose_live_context(context: Dictionary) -> void:
	var runtime: Object = context.get("runtime")
	if runtime != null:
		runtime.cancel()
	var owner: EscapeOwner = context.get("owner")
	if owner != null:
		owner.free()


func _run_paddle_away_observation(
	calm_sweeps: Dictionary,
	target_layouts: Array
) -> void:
	var off_column_targets: Array[Dictionary] = []
	off_column_targets.assign(target_layouts[1])
	for target in off_column_targets:
		var target_position: Vector2 = target.get("position", Vector2.INF)
		_expect(
			not is_equal_approx(
				target_position.x,
				TowerAscentTuning.TEMP_ROUTE_PICKUP_ROUTE_ORIGIN.x
			),
			"paddle-away observation must keep every target outside the launch column"
		)
	var calm := TowerAscentRouteWindPolicy.calm_model()
	for tick_rate_value in TICK_RATES:
		var tick_rate := int(tick_rate_value)
		var angles_value: Variant = calm_sweeps.get(tick_rate, [])
		var angles: Array[float] = []
		angles.assign(angles_value)
		if angles.is_empty():
			_expect(false, "paddle-away observation is missing the calm oscillator sweep")
			continue
		var worst_angle := angles[0]
		for angle in angles:
			if absf(angle) < absf(worst_angle):
				worst_angle = angle
		seed(99031 + tick_rate)
		var outcome := _run_live_escape_sample(
			worst_angle,
			calm,
			off_column_targets,
			1.0 / float(tick_rate),
			true,
			PADDLE_AWAY_OBSERVATION_SECONDS
		)
		_paddle_away_sample_count += 1
		var elapsed_seconds := float(outcome.get("elapsed_sec", 0.0))
		_paddle_away_max_seconds = maxf(_paddle_away_max_seconds, elapsed_seconds)
		if bool(outcome.get("hit", false)):
			_paddle_away_hit_count += 1
		else:
			_paddle_away_miss_count += 1


func _record_gating_sample(
	outcome: Dictionary,
	angle_degrees: float,
	wind_model: Dictionary,
	target_count: int,
	tick_rate: int
) -> void:
	_sample_count += 1
	var elapsed_seconds := float(outcome.get("elapsed_sec", 0.0))
	if bool(outcome.get("hit", false)):
		_target_hit_count += 1
		_hit_elapsed_seconds.append(elapsed_seconds)
	else:
		_miss_count += 1
		print(
			"route_wrap_escape_miss: angle=%.6f wind=%s nodes=%d tick=%d elapsed=%.3f reason=%s"
			% [
				angle_degrees,
				_wind_key(wind_model),
				target_count,
				tick_rate,
				elapsed_seconds,
				str(outcome.get("reason", "unknown")),
			]
		)
	if bool(outcome.get("wrapped", false)):
		_wrapped_sample_count += 1
	if elapsed_seconds >= _max_elapsed_seconds:
		_max_elapsed_seconds = elapsed_seconds
		_worst_angle_degrees = angle_degrees
		_worst_wind_key = _wind_key(wind_model)
		_worst_target_count = target_count
		_worst_tick_rate = tick_rate


func _print_receipt() -> void:
	print(
		"route_wrap_escape: samples=%d target_hit=%d miss=%d wrapped_samples=%d p50_sec=%.3f p95_sec=%.3f max_sec=%.3f worst_angle=%.6f worst_wind=%s worst_nodes=%d worst_tick=%d paddle_away_samples=%d paddle_away_hit=%d paddle_away_miss=%d paddle_away_max_sec=%.3f mutation=%s"
		% [
			_sample_count,
			_target_hit_count,
			_miss_count,
			_wrapped_sample_count,
			_percentile(_hit_elapsed_seconds, 0.50),
			_percentile(_hit_elapsed_seconds, 0.95),
			_max_elapsed_seconds,
			_worst_angle_degrees,
			_worst_wind_key,
			_worst_target_count,
			_worst_tick_rate,
			_paddle_away_sample_count,
			_paddle_away_hit_count,
			_paddle_away_miss_count,
			_paddle_away_max_seconds,
			_mutation_mode if not _mutation_mode.is_empty() else "none",
		]
	)


func _percentile(values: Array[float], ratio: float) -> float:
	if values.is_empty():
		return 0.0
	var sorted_values := values.duplicate()
	sorted_values.sort()
	var index := clampi(
		int(ceil(clampf(ratio, 0.0, 1.0) * float(sorted_values.size()))) - 1,
		0,
		sorted_values.size() - 1
	)
	return sorted_values[index]


func _expected_launch_frames_per_wind() -> int:
	var result := 0
	for tick_rate_value in TICK_RATES:
		result += int(ceil(
			TowerAscentTuning.TEMP_ROUTE_AIM_SWEEP_PERIOD_SECONDS
			* float(tick_rate_value)
		))
	return result


func _wind_key(wind_model: Dictionary) -> String:
	return "%s:%d" % [
		str(wind_model.get("direction_key", "unknown")),
		int(wind_model.get("strength_level", -1)),
	]


func _is_reverse_mode() -> bool:
	return _mutation_mode in [MUTATION_NO_WRAP, MUTATION_ZERO_HIT_RADIUS]


func _find_non_curve_seed() -> int:
	for candidate in range(1, 1000):
		seed(candidate)
		if randf() >= 0.30:
			return candidate
	return 1


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

extends RefCounted

const BallContextReader := preload("res://scripts/ball/ball_context_reader.gd")
const ScoringFeelExperiment := preload("res://scripts/core/scoring_feel_experiment.gd")

const NO_CURVE_CONTROL: Dictionary = {}
const CURVE_CONTROL_ARG_COUNT := 17

# resolve_velocity 가 17번째 인자(curve_control)를 받는지 스크립트별로 한 번만 잰다. 덕타이핑 가짜(16인자, 기존 스모크
# 8곳)에 실험이 켜진 채 17인자를 보내면 호출이 깨진다(GRT-048). 받지 못하면 예전 16인자 호출로 돌아간다.
var _curve_arity_cache: Dictionary = {}


func apply(
	paddle_bounce_state: Object,
	frame_state: Object,
	ball_vel: Vector2,
	hit_pos: float,
	is_player: bool,
	incoming_dx: float,
	outgoing_direction: float,
	speed: float,
	angle_rad: float,
	drive_activated: bool,
	frame: Dictionary,
	physics: Object,
	deps: Dictionary,
	context: Dictionary
) -> Dictionary:
	if paddle_bounce_state == null:
		return {"ball_vel": ball_vel}

	var minimum_speed: float = float(context.get("min_ball_speed", 3.0))
	if physics != null and physics.has_method("get_minimum_rally_speed"):
		minimum_speed = max(minimum_speed, float(physics.get_minimum_rally_speed()))

	var weather: Object = deps.get("weather_event_state", null)
	var max_ball_speed: float = float(context.get("max_ball_speed", 20.0))
	var fire_weather_active: bool = _is_fire_weather_active(weather)
	if fire_weather_active:
		max_ball_speed = float(context.get("fire_weather_max_ball_speed", 35.0))
	if is_player:
		max_ball_speed = max(max_ball_speed, _get_magnum_grip_pending_speed_cap(deps))
	if fire_weather_active:
		max_ball_speed = min(max_ball_speed, float(context.get("fire_weather_max_ball_speed", 35.0)))
	if _is_speed_limit_disabled(context) and not fire_weather_active:
		max_ball_speed = INF

	var bounce_result: Dictionary = {}
	var curve_control: Dictionary = _resolve_curve_control(is_player, drive_activated, deps, context)
	if curve_control.is_empty() or not _accepts_curve_control(paddle_bounce_state):
		bounce_result = paddle_bounce_state.resolve_velocity(
			ball_vel,
			hit_pos,
			is_player,
			incoming_dx,
			outgoing_direction,
			speed,
			angle_rad,
			drive_activated,
			float(frame["accel_scale"]),
			int(frame["vertical_bounce_count"]),
			physics,
			deps.get("drive_bounce_state", null),
			float(frame["drive_speed_increase"]),
			float(frame["ball_spin_strength"]),
			minimum_speed,
			max_ball_speed
		)
	else:
		# 득점의 손맛 실험 B3(조작 커브)가 켜진 플레이어 일반 타구만 17번째 인자를 싣는다. 꺼져 있으면
		# 위 16인자 호출 그대로다(덕타이핑 가짜 resolve_velocity 가 여럿 있다, GRT-048).
		bounce_result = paddle_bounce_state.resolve_velocity(
			ball_vel,
			hit_pos,
			is_player,
			incoming_dx,
			outgoing_direction,
			speed,
			angle_rad,
			drive_activated,
			float(frame["accel_scale"]),
			int(frame["vertical_bounce_count"]),
			physics,
			deps.get("drive_bounce_state", null),
			float(frame["drive_speed_increase"]),
			float(frame["ball_spin_strength"]),
			minimum_speed,
			max_ball_speed,
			curve_control
		)
	if frame_state != null:
		frame_state.apply_bounce_result(frame, bounce_result)
	var next_ball_vel: Vector2 = _get_vector2(bounce_result, "ball_vel", ball_vel)
	if weather != null and weather.has_method("apply_fire_hit_speed"):
		next_ball_vel = weather.apply_fire_hit_speed(next_ball_vel)
	if fire_weather_active:
		next_ball_vel = _cap_velocity(next_ball_vel, max_ball_speed)
	return {
		"ball_vel": next_ball_vel,
	}


func _get_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	return BallContextReader.get_vector2(source, key, fallback)


func _accepts_curve_control(paddle_bounce_state: Object) -> bool:
	var script: Variant = paddle_bounce_state.get_script()
	var key: Variant = script if script != null else paddle_bounce_state.get_class()
	if _curve_arity_cache.has(key):
		return bool(_curve_arity_cache[key])
	var accepts := false
	for method_value in paddle_bounce_state.get_method_list():
		var method_info: Dictionary = method_value if method_value is Dictionary else {}
		if str(method_info.get("name", "")) != "resolve_velocity":
			continue
		var args: Array = method_info.get("args", [])
		accepts = args.size() >= CURVE_CONTROL_ARG_COUNT
		break
	_curve_arity_cache[key] = accepts
	return accepts


# 득점의 손맛 실험 B3. 켜져 있고 플레이어 일반 타구(드라이브 아님)일 때만 조작 커브 입력을 만든다.
# player_speed 는 접촉 순간의 부호 있는 가로 속도(px/frame). 활주 중에는 0 으로 강제되므로(이동은 활주가 직접 옮김)
# 활주 중·복귀 중 타격은 "수비 타구"로 보고 무작위 꺾임을 남긴다.
func _resolve_curve_control(is_player: bool, drive_activated: bool, deps: Dictionary, context: Dictionary) -> Dictionary:
	if not is_player or drive_activated:
		return NO_CURVE_CONTROL
	if not ScoringFeelExperiment.is_enabled(ScoringFeelExperiment.FEATURE_CONTROLLED_CURVE):
		return NO_CURVE_CONTROL
	var scramble := false
	var dash_state: Object = deps.get("dash_state", null)
	if dash_state != null:
		if dash_state.has_method("is_active") and bool(dash_state.is_active()):
			scramble = true
		elif dash_state.has_method("is_recovering") and bool(dash_state.is_recovering()):
			scramble = true
	return {
		"enabled": true,
		"player_speed": float(context.get("player_speed", 0.0)),
		"scramble": scramble,
	}


func _get_magnum_grip_pending_speed_cap(deps: Dictionary) -> float:
	var magnum_state: Object = deps.get("smasher_magnum_grip_state", null)
	if magnum_state == null or not magnum_state.has_method("get_pending_release_hit_speed_cap"):
		return 0.0
	return float(magnum_state.get_pending_release_hit_speed_cap())


func _cap_velocity(velocity: Vector2, max_speed: float) -> Vector2:
	if max_speed <= 0.0 or velocity.length() <= max_speed:
		return velocity
	return velocity.normalized() * max_speed


func _is_fire_weather_active(weather: Object) -> bool:
	return weather != null and weather.has_method("is_fire_active") and bool(weather.is_fire_active())


func _is_speed_limit_disabled(context: Dictionary) -> bool:
	return (
		bool(context.get("speed_limit_disabled", false))
		or bool(context.get("commando_suicide_drone_ball_boost_active", false))
		or bool(context.get("lingpet_wild_roar_ball_boost_active", false))
		or bool(context.get("active_item_aipill_ball_boost_active", false))
	)

extends RefCounted

const BallContextReader := preload("res://scripts/ball/ball_context_reader.gd")
const PaddleBounceContactShapeResolver := preload("res://scripts/ball/paddle_bounce_contact_shape_resolver.gd")
const PaddleBounceSpeedMultiplierResolver := preload("res://scripts/ball/paddle_bounce_speed_multiplier_resolver.gd")
const PaddleBounceVerticalStallGuard := preload("res://scripts/ball/paddle_bounce_vertical_stall_guard.gd")
const PaddleBounceVelocityRules := preload("res://scripts/ball/paddle_bounce_velocity_rules.gd")

const PADDLE_HIT_BOOST: float = 1.0
const CENTER_HIT_THRESHOLD: float = 0.05
const MID_HIT_THRESHOLD: float = 0.15
const NORMAL_CURVE_CHANCE: float = 0.30
const NORMAL_MID_ZONE_ROTATION_DEG: float = 35.0
# 득점의 손맛 실험 B3(조작 커브, 기본 꺼짐): 플레이어 일반 타구의 무작위 꺾임(30% ±20°, 중앙 옆 ±35° 두 번)을
# 접촉 순간 패들 가로 속도에 비례한 꺾임으로 바꾼다. 움직인 쪽으로 최대 ±14°(속도 6px/frame 에서 포화).
# 무작위는 빗맞음(|hit|>0.9)과 활주 중·복귀 중 타격에만 남기고, 중앙 옆은 한 번의 ±10° 로 줄인다.
# 보스 반환·드라이브·온라인은 그대로다(호출자가 curve_control 을 넘기지 않는다).
const CONTROLLED_CURVE_MAX_DEG: float = 14.0
const CONTROLLED_CURVE_REFERENCE_SPEED: float = 6.0
const CONTROLLED_MID_ZONE_ROTATION_DEG: float = 10.0
const CONTROLLED_MISHIT_THRESHOLD: float = 0.9

var contact_shape_resolver: Object = PaddleBounceContactShapeResolver.new()
var speed_multiplier_resolver: Object = PaddleBounceSpeedMultiplierResolver.new()
var vertical_stall_guard: Object = PaddleBounceVerticalStallGuard.new()
var velocity_rules: Object = PaddleBounceVelocityRules.new()


func get_initial_speed(ball_velocity: Vector2) -> float:
	return ball_velocity.length() * PADDLE_HIT_BOOST


func resolve_velocity(
	ball_velocity: Vector2,
	hit_pos: float,
	is_player: bool,
	incoming_dx: float,
	outgoing_direction: float,
	speed: float,
	angle_rad: float,
	drive_activated: bool,
	accel_scale: float,
	vertical_bounce_count: int,
	ball_physics: Object,
	drive_bounce_state: Object,
	current_drive_speed_increase: float,
	current_spin_strength: float,
	min_ball_speed: float,
	max_ball_speed: float,
	curve_control: Dictionary = {}
) -> Dictionary:
	var drive_speed_increase: float = current_drive_speed_increase
	var spin_strength: float = current_spin_strength
	var controlled: bool = is_player and not drive_activated and bool(curve_control.get("enabled", false))

	speed = speed_multiplier_resolver.apply(speed, hit_pos, is_player, drive_activated, accel_scale, ball_physics)
	var bounce_vector: Vector2 = Vector2(0.0, outgoing_direction).rotated(angle_rad)

	var contact_shape_result: Dictionary = contact_shape_resolver.apply(
		speed,
		bounce_vector,
		hit_pos,
		incoming_dx,
		is_player,
		drive_activated,
		accel_scale,
		ball_physics,
		drive_bounce_state,
		drive_speed_increase,
		spin_strength,
		CONTROLLED_MID_ZONE_ROTATION_DEG if controlled else NORMAL_MID_ZONE_ROTATION_DEG
	)
	speed = float(contact_shape_result.get("speed", speed))
	bounce_vector = _get_vector2(contact_shape_result, "bounce_vector", bounce_vector)
	drive_speed_increase = float(contact_shape_result.get("drive_speed_increase", drive_speed_increase))
	spin_strength = float(contact_shape_result.get("ball_spin_strength", spin_strength))

	if controlled:
		bounce_vector = bounce_vector.rotated(deg_to_rad(resolve_controlled_curve_deg(hit_pos, curve_control)))
	elif abs(hit_pos) >= CENTER_HIT_THRESHOLD and abs(hit_pos) < MID_HIT_THRESHOLD:
		bounce_vector = bounce_vector.rotated(deg_to_rad(randf_range(-35.0, 35.0)))
	elif not drive_activated and randf() < NORMAL_CURVE_CHANCE:
		bounce_vector = bounce_vector.rotated(deg_to_rad(randf_range(-20.0, 20.0)))

	bounce_vector = velocity_rules.ensure_min_vertical_component(ball_physics, bounce_vector, outgoing_direction)
	speed = clamp(speed, min_ball_speed, max_ball_speed)
	ball_velocity = bounce_vector.normalized() * speed

	var stall_result: Dictionary = vertical_stall_guard.apply(ball_velocity, bounce_vector, speed, vertical_bounce_count)
	var guarded_ball_velocity: Variant = stall_result.get("ball_vel", ball_velocity)
	if guarded_ball_velocity is Vector2:
		ball_velocity = guarded_ball_velocity
	vertical_bounce_count = int(stall_result.get("vertical_bounce_count", vertical_bounce_count))

	return {
		"ball_vel": ball_velocity,
		"vertical_bounce_count": vertical_bounce_count,
		"drive_speed_increase": drive_speed_increase,
		"ball_spin_strength": spin_strength,
	}


# B3 꺾임(도). 양수 = 오른쪽. 플레이어 쪽 바깥 방향(0,-1)을 +θ 돌리면 x 가 +sinθ 로 커진다.
# 무작위는 빗맞음·활주 타격에만(전역 RNG, 기존 30% ±20° 와 같은 굴림). 멀쩡한 타구는 굴림이 없다.
func resolve_controlled_curve_deg(hit_pos: float, curve_control: Dictionary) -> float:
	var reference: float = maxf(0.001, float(curve_control.get("reference_speed", CONTROLLED_CURVE_REFERENCE_SPEED)))
	var ratio: float = clampf(float(curve_control.get("player_speed", 0.0)) / reference, -1.0, 1.0)
	var degrees: float = ratio * CONTROLLED_CURVE_MAX_DEG
	var mishit: bool = absf(hit_pos) > CONTROLLED_MISHIT_THRESHOLD or bool(curve_control.get("scramble", false))
	if mishit and randf() < NORMAL_CURVE_CHANCE:
		degrees += randf_range(-20.0, 20.0)
	return degrees


func _get_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	return BallContextReader.get_vector2(source, key, fallback)

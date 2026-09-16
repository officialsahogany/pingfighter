extends RefCounted

const POWER_SMASH_MIN_TURN_RATIO := 0.466307658
const POWER_SMASH_MIN_TURN_SIN := 0.422618262
const POWER_SMASH_MIN_TURN_COS := 0.906307787
# Side-smash launch angle CEILING (40 deg from vertical). The incoming ball can
# arrive nearly horizontal; without a ceiling the launch keeps (and side_mult
# amplifies) that wide angle, the per-frame arc then widens it even further, and
# the ball drifts into the side wall -- loses speed to the 0.95 wall damping and
# becomes trivial for the boss to guard. Mirrors the MIN floor below and is
# speed-preserving (sin^2 + cos^2 = 1). tan/sin/cos of 40 deg.
const POWER_SMASH_MAX_TURN_RATIO := 0.839099631
const POWER_SMASH_MAX_TURN_SIN := 0.642787610
const POWER_SMASH_MAX_TURN_COS := 0.766044443
const POWER_SMASH_EFFECT_MULT := 1.0
const POWER_SMASH_SIDE_STRAIGHT_MULT := 1.0 + ((1.065856 - 1.0) * POWER_SMASH_EFFECT_MULT)
# 피드백26-3(2026-09-16): 발사 각도가 패들의 어디에 맞았는지를 따른다. 가운데 = 가파르게(20°), 패들 끝 =
# 완만하게(40° = 비행 중 측면 상한과 같다; 더 넓히면 motion resolver 가 첫 프레임에 다시 40° 로 자른다).
# 옛 규칙은 들어온 각도를 25~40° 로만 잘라 늘 비슷하게 나갔다. 각도는 수직 기준, 속력 보존.
# 접촉 오프셋 = (공 중심 − 패들 중심) / (패들 반폭), −1..1.
const POWER_SMASH_CENTER_ANGLE_DEG := 20.0
const POWER_SMASH_EDGE_ANGLE_DEG := 40.0


# 접촉 오프셋(0 = 패들 가운데, 1 = 패들 끝)에 따른 발사 각도(수직 기준, 라디안).
static func launch_angle_for_offset(offset_ratio: float) -> float:
	var t := clampf(absf(offset_ratio), 0.0, 1.0)
	return deg_to_rad(lerpf(POWER_SMASH_CENTER_ANGLE_DEG, POWER_SMASH_EDGE_ANGLE_DEG, t))


static func contact_offset_ratio(ball_position: Vector2, player_position: Vector2, paddle_width: float) -> float:
	var half := maxf(1.0, paddle_width * 0.5)
	return clampf((ball_position.x - (player_position.x + half)) / half, -1.0, 1.0)


func apply_side_direction(ball_velocity: Vector2, direction: int, base_speed: float, ball_physics: Object, offset_ratio: float = 0.0) -> Vector2:
	var dir_sign: float = -1.0 if direction < 0 else 1.0
	var side_mult: float = _apply_dampened_multiplier(ball_physics, ball_velocity.length(), POWER_SMASH_SIDE_STRAIGHT_MULT)
	ball_velocity.x = dir_sign * abs(ball_velocity.x) * side_mult

	# 접촉 오프셋이 발사 각도를 정한다(속력 보존). 옛 25~40° 클램프는 이 각도로 대체.
	var angle := launch_angle_for_offset(offset_ratio)
	ball_velocity = _retarget_to_fixed_angle(ball_velocity, dir_sign, base_speed, sin(angle), cos(angle))
	return ball_velocity


func _retarget_to_fixed_angle(ball_velocity: Vector2, dir_sign: float, base_speed: float, sin_value: float, cos_value: float) -> Vector2:
	# Re-point the launch to a fixed angle from vertical while preserving speed.
	var turn_speed: float = ball_velocity.length()
	if turn_speed <= 0.0:
		turn_speed = base_speed
	var y_sign: float = -1.0 if ball_velocity.y < 0.0 else 1.0
	if abs(ball_velocity.y) <= 0.0001:
		y_sign = -1.0
	ball_velocity.x = dir_sign * turn_speed * sin_value
	ball_velocity.y = y_sign * turn_speed * cos_value
	return ball_velocity


func apply_straight_direction(
	ball_velocity: Vector2,
	ball_position: Vector2,
	player_position: Vector2,
	paddle_width: float,
	base_speed: float,
	ball_physics: Object
) -> Vector2:
	var x_diff: float = ball_position.x - (player_position.x + paddle_width * 0.5)
	if abs(ball_velocity.x) < base_speed * 0.3:
		if abs(x_diff) > 3.0:
			# 피드백26-3: 방향키 없는 발사도 패들 끝에 가까울수록 더 옆으로(0.3 → 0.85 × 기본 속도).
			var offset := absf(contact_offset_ratio(ball_position, player_position, paddle_width))
			ball_velocity.x = base_speed * lerpf(0.3, 0.85, offset) * (1.0 if x_diff > 0.0 else -1.0)
		else:
			ball_velocity.x *= 0.3
	var straight_mult: float = _apply_dampened_multiplier(ball_physics, ball_velocity.length(), POWER_SMASH_SIDE_STRAIGHT_MULT)
	ball_velocity *= straight_mult
	return ball_velocity


func _apply_dampened_multiplier(ball_physics: Object, current_speed: float, raw_multiplier: float) -> float:
	if ball_physics != null and ball_physics.has_method("apply_dampened_multiplier"):
		return float(ball_physics.apply_dampened_multiplier(current_speed, raw_multiplier))
	return raw_multiplier

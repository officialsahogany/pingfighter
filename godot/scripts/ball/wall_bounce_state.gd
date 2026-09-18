extends RefCounted

const WALL_DAMPING := 0.95
const WALL_SHAKE_SPEED_THRESHOLD := 16.0
const WALL_SHAKE_BASE := 0.05
const WALL_SHAKE_INTENSITY_DIVISOR := 6.0
const WALL_SHAKE_MIN_INTENSITY := 2.5
const WALL_SHAKE_MAX_INTENSITY := 5.0
const DRAW_BOUNCE_LIMIT := 6
const DRAW_TIME_LIMIT_MSEC := 6000
const PADDLE_HIT_GRACE_MSEC := 100
# 피드백29-3 (2026-09-18): 수평에 가까운 공을 꺾는 정체 보정을 더 세게 — 두 번째 좌우 왕복부터 15°, 여섯 번째엔 40°
# (예전 8°→25°, 세 번째부터). 같은 보정이 스킬카드·액티브 아이템 HUD 장애물의 세로면 반사에도 돈다(resolve_hud_side_bounce).
const HORIZONTAL_STALL_START_BOUNCE := 1
const HORIZONTAL_STALL_MIN_ANGLE_DEG := 15.0
const HORIZONTAL_STALL_MAX_ANGLE_DEG := 40.0
const HORIZONTAL_STALL_ZERO_EPSILON := 0.001

# 무승부 재시작 계수: 진짜 벽 왕복만 센다(HUD 세로면은 여기 섞이지 않는다 — 코덱스 리뷰 P2, 2026-09-18).
var wall_bounce_count := 0
var last_wall_hit := ""
var last_paddle_hit_msec := 0
# 각도 보정(수평 정체) 계수: 진짜 벽 + HUD 장애물 세로면을 함께 센다. 패들 타격·라운드 리셋에서 둘 다 0.
var stall_bounce_count := 0
var last_stall_side := ""


func reset_round() -> void:
	wall_bounce_count = 0
	last_wall_hit = ""
	last_paddle_hit_msec = 0
	stall_bounce_count = 0
	last_stall_side = ""


func register_paddle_hit(current_msec: int = -1) -> void:
	wall_bounce_count = 0
	last_wall_hit = ""
	stall_bounce_count = 0
	last_stall_side = ""
	last_paddle_hit_msec = _resolve_msec(current_msec)


func resolve(ball_velocity: Vector2, impact_boost: float, side: String, current_msec: int = -1) -> Dictionary:
	var impact_speed: float = ball_velocity.length() * max(1.0, impact_boost)
	var resolved_msec := _resolve_msec(current_msec)
	if side == "left":
		ball_velocity.x = abs(ball_velocity.x) * WALL_DAMPING
	else:
		ball_velocity.x = -abs(ball_velocity.x) * WALL_DAMPING
	ball_velocity.y *= WALL_DAMPING

	var shake_amount := 0.0
	var shake_intensity := 0.0
	if impact_speed >= WALL_SHAKE_SPEED_THRESHOLD:
		shake_amount = WALL_SHAKE_BASE
		shake_intensity = clamp(
			impact_speed / WALL_SHAKE_INTENSITY_DIVISOR,
			WALL_SHAKE_MIN_INTENSITY,
			WALL_SHAKE_MAX_INTENSITY
		)

	var rematch_requested := _register_wall_bounce(side, resolved_msec)
	if not rematch_requested:
		_register_stall_bounce(side, resolved_msec)
		ball_velocity = _apply_horizontal_stall_guard(ball_velocity, side)

	return {
		"ball_vel": ball_velocity,
		"impact_speed": impact_speed,
		"screen_shake": shake_amount,
		"screen_shake_intensity": shake_intensity,
		"rematch_requested": rematch_requested,
	}


# 피드백29-3: HUD 장애물(스킬카드 레일·액티브 아이템 트레이 등)의 세로면에서 튕긴 공. 법선이 가로일 때만 벽으로 친다:
# 법선이 오른쪽을 향하면 장애물은 왼쪽 벽 역할("left"). 각도 보정 계수(stall)만 벽과 공유하고 같은 보정을 받는다.
# 무승부 재시작 계수(wall_bounce_count)는 진짜 벽만 세므로 HUD 이력이 다음 벽 접촉의 재시작으로 새지 않는다.
func resolve_hud_side_bounce(ball_velocity: Vector2, normal: Vector2, current_msec: int = -1) -> Dictionary:
	if absf(normal.x) <= absf(normal.y) or absf(normal.x) <= HORIZONTAL_STALL_ZERO_EPSILON:
		return {"ball_vel": ball_velocity, "counted": false}
	var side := "left" if normal.x > 0.0 else "right"
	_register_stall_bounce(side, _resolve_msec(current_msec))
	return {"ball_vel": _apply_horizontal_stall_guard(ball_velocity, side), "counted": true}


func _register_wall_bounce(side: String, current_msec: int) -> bool:
	if side != "left" and side != "right":
		return false
	if current_msec - last_paddle_hit_msec <= PADDLE_HIT_GRACE_MSEC:
		return false

	var opposite_side := "right" if side == "left" else "left"
	if last_wall_hit == opposite_side:
		wall_bounce_count += 1
		var time_without_paddle := current_msec - last_paddle_hit_msec
		if wall_bounce_count >= DRAW_BOUNCE_LIMIT and time_without_paddle >= DRAW_TIME_LIMIT_MSEC:
			reset_round()
			return true
	else:
		wall_bounce_count = 0
	last_wall_hit = side
	return false


# 각도 보정 계수: 반대쪽 면(벽 또는 HUD 세로면)이 이어지면 +1, 같은 쪽이 반복되면 0. 패들 유예(100ms) 안은 무시.
func _register_stall_bounce(side: String, current_msec: int) -> void:
	if side != "left" and side != "right":
		return
	if current_msec - last_paddle_hit_msec <= PADDLE_HIT_GRACE_MSEC:
		return
	var opposite_side := "right" if side == "left" else "left"
	if last_stall_side == opposite_side:
		stall_bounce_count += 1
	else:
		stall_bounce_count = 0
	last_stall_side = side


func _resolve_msec(current_msec: int) -> int:
	if current_msec >= 0:
		return current_msec
	return Time.get_ticks_msec()


func _apply_horizontal_stall_guard(ball_velocity: Vector2, side: String) -> Vector2:
	if side != "left" and side != "right":
		return ball_velocity
	if stall_bounce_count < HORIZONTAL_STALL_START_BOUNCE:
		return ball_velocity

	var speed := ball_velocity.length()
	if speed <= HORIZONTAL_STALL_ZERO_EPSILON:
		return ball_velocity

	var target_angle_deg := _get_horizontal_stall_target_angle_deg()
	var current_angle_deg := rad_to_deg(atan2(abs(ball_velocity.y), abs(ball_velocity.x)))
	if current_angle_deg >= target_angle_deg:
		return ball_velocity

	var target_angle_rad := deg_to_rad(target_angle_deg)
	var horizontal_sign := 1.0 if side == "left" else -1.0
	var vertical_sign := _resolve_horizontal_stall_vertical_sign(ball_velocity)
	return Vector2(
		cos(target_angle_rad) * speed * horizontal_sign,
		sin(target_angle_rad) * speed * vertical_sign
	)


func _get_horizontal_stall_target_angle_deg() -> float:
	var ramp_span := maxf(1.0, float(DRAW_BOUNCE_LIMIT - HORIZONTAL_STALL_START_BOUNCE))
	var ramp_progress := clampf(
		float(stall_bounce_count - HORIZONTAL_STALL_START_BOUNCE) / ramp_span,
		0.0,
		1.0
	)
	return lerpf(
		HORIZONTAL_STALL_MIN_ANGLE_DEG,
		HORIZONTAL_STALL_MAX_ANGLE_DEG,
		ramp_progress
	)


func _resolve_horizontal_stall_vertical_sign(ball_velocity: Vector2) -> float:
	if abs(ball_velocity.y) > HORIZONTAL_STALL_ZERO_EPSILON:
		return 1.0 if ball_velocity.y > 0.0 else -1.0
	return -1.0 if randf() < 0.5 else 1.0

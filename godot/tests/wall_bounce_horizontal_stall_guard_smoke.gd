extends SceneTree

# 피드백29-3 (2026-09-18): 수평 정체 보정은 두 번째 좌우 왕복부터 15° 로 시작해 여섯 번째엔 40° 까지 오른다(예전 세 번째 8°→25°).
# 같은 보정이 스킬카드·액티브 아이템 HUD 장애물의 세로면(가로 법선) 반사에도 돈다: 왕복 계수는 벽과 공유하고,
# 무승부 재시작은 진짜 벽 왕복에만 남는다. 세로 법선(트레이 윗면/아랫면)은 계수·보정 대상이 아니다.
const WallBounceState := preload("res://scripts/ball/wall_bounce_state.gd")
const WallBounceController := preload("res://scripts/ball/wall_bounce_controller.gd")
const EventProcessor := preload("res://scripts/ball/ball_motion_event_processor.gd")

const ANGLE_EPSILON_DEG := 0.6
const SPEED_EPSILON := 0.01

var _failures: Array[String] = []


func _init() -> void:
	_verify_third_alternating_wall_hit_gets_angle_floor()
	_verify_angle_floor_ramps_before_draw_reset()
	_verify_steep_wall_bounces_are_not_retuned()
	_verify_vertical_direction_is_preserved()
	_verify_zero_vertical_speed_gets_a_tiebreak_angle()
	_verify_draw_reset_remains_as_fallback()
	_verify_hud_vertical_face_counts_as_wall()
	_verify_hud_side_bounce_never_draws()
	_verify_event_processor_routes_hud_side_bounce()

	if _failures.is_empty():
		print("wall_bounce_horizontal_stall_guard_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_third_alternating_wall_hit_gets_angle_floor() -> void:
	var state: Object = WallBounceState.new()
	state.register_paddle_hit(0)

	var first: Dictionary = state.resolve(Vector2(-20.0, 0.2), 1.0, "left", 1000)
	var second: Dictionary = state.resolve(_get_ball_vel(first), 1.0, "right", 1100)
	var before_third: Vector2 = _get_ball_vel(second)
	var third: Dictionary = state.resolve(before_third, 1.0, "left", 1200)
	var third_velocity: Vector2 = _get_ball_vel(third)
	var third_angle: float = _angle_from_horizontal_deg(third_velocity)

	_expect(_angle_from_horizontal_deg(_get_ball_vel(first)) < 2.0, "first shallow wall bounce should stay shallow")
	_expect(
		abs(_angle_from_horizontal_deg(_get_ball_vel(second)) - 15.0) <= ANGLE_EPSILON_DEG,
		"second alternating wall bounce should already floor a shallow angle to 15 deg, got %.2f" % _angle_from_horizontal_deg(_get_ball_vel(second))
	)
	_expect(
		abs(third_angle - 20.0) <= ANGLE_EPSILON_DEG,
		"third alternating wall bounce should floor shallow angle to about 20 deg, got %.2f" % third_angle
	)
	_expect(
		abs(third_velocity.length() - before_third.length() * 0.95) <= SPEED_EPSILON,
		"horizontal stall guard should preserve post-wall-damping speed"
	)


func _verify_angle_floor_ramps_before_draw_reset() -> void:
	var state: Object = WallBounceState.new()
	state.register_paddle_hit(0)

	var velocity := Vector2(-20.0, 0.2)
	var side := "left"
	var angles: Array[float] = []
	for index in range(6):
		var result: Dictionary = state.resolve(velocity, 1.0, side, 1000 + index * 100)
		velocity = _get_ball_vel(result)
		angles.append(_angle_from_horizontal_deg(velocity))
		side = "right" if side == "left" else "left"

	_expect(angles[1] > angles[0] + 10.0, "second wall bounce should visibly raise a shallow horizontal path")
	_expect(angles[2] > angles[1] + 3.0 and angles[3] > angles[2] + 3.0, "later wall bounces should continue the gradual angle ramp")
	_expect(angles[5] >= 34.0 and angles[5] <= 40.0 + ANGLE_EPSILON_DEG, "sixth quick wall bounce should be steered near 35 deg before the timed draw reset (%.2f)" % angles[5])


func _verify_steep_wall_bounces_are_not_retuned() -> void:
	var state: Object = WallBounceState.new()
	state.register_paddle_hit(0)

	var first: Dictionary = state.resolve(Vector2(-20.0, 20.0), 1.0, "left", 1000)
	var second: Dictionary = state.resolve(_get_ball_vel(first), 1.0, "right", 1100)
	var before_third: Vector2 = _get_ball_vel(second)
	var expected_angle: float = _angle_from_horizontal_deg(before_third)
	var third: Dictionary = state.resolve(before_third, 1.0, "left", 1200)
	var actual_angle: float = _angle_from_horizontal_deg(_get_ball_vel(third))

	_expect(expected_angle > 40.0, "test setup should use an already-steep wall path")
	_expect(
		abs(actual_angle - expected_angle) <= ANGLE_EPSILON_DEG,
		"already-steep wall bounces should not be retuned, expected %.2f got %.2f" % [expected_angle, actual_angle]
	)


func _verify_vertical_direction_is_preserved() -> void:
	var state: Object = WallBounceState.new()
	state.register_paddle_hit(0)

	var first: Dictionary = state.resolve(Vector2(-20.0, -0.2), 1.0, "left", 1000)
	var second: Dictionary = state.resolve(_get_ball_vel(first), 1.0, "right", 1100)
	var third: Dictionary = state.resolve(_get_ball_vel(second), 1.0, "left", 1200)
	var third_velocity: Vector2 = _get_ball_vel(third)

	_expect(third_velocity.y < 0.0, "horizontal stall guard should preserve an upward drift direction")
	_expect(
		abs(_angle_from_horizontal_deg(third_velocity) - 20.0) <= ANGLE_EPSILON_DEG,
		"upward shallow wall path should still receive the third-bounce angle floor"
	)


func _verify_zero_vertical_speed_gets_a_tiebreak_angle() -> void:
	var state: Object = WallBounceState.new()
	state.register_paddle_hit(0)

	var first: Dictionary = state.resolve(Vector2(-20.0, 0.0), 1.0, "left", 1000)
	var second: Dictionary = state.resolve(_get_ball_vel(first), 1.0, "right", 1100)
	var third: Dictionary = state.resolve(_get_ball_vel(second), 1.0, "left", 1200)
	var third_velocity: Vector2 = _get_ball_vel(third)

	_expect(abs(third_velocity.y) > 0.1, "perfectly horizontal wall loops should receive a vertical tiebreak")
	_expect(
		abs(_angle_from_horizontal_deg(third_velocity) - 20.0) <= ANGLE_EPSILON_DEG,
		"perfectly horizontal wall loop should be retargeted to the third-bounce angle floor"
	)


func _verify_draw_reset_remains_as_fallback() -> void:
	var state: Object = WallBounceState.new()
	state.register_paddle_hit(0)

	var velocity := Vector2(-20.0, 0.2)
	var side := "left"
	var result: Dictionary = {}
	for index in range(7):
		result = state.resolve(velocity, 1.0, side, 1000 + index * 1000)
		velocity = _get_ball_vel(result)
		side = "right" if side == "left" else "left"

	_expect(bool(result.get("rematch_requested", false)), "timed alternating wall loop should still request rematch fallback")


func _verify_hud_vertical_face_counts_as_wall() -> void:
	var state: Object = WallBounceState.new()
	state.register_paddle_hit(0)
	var first: Dictionary = state.resolve(Vector2(-20.0, 0.2), 1.0, "left", 1000)
	# 오른쪽 아이템 트레이의 안쪽 세로면(법선이 왼쪽) = 오른쪽 벽 역할 → 두 번째 왕복, 15° 바닥.
	var hud: Dictionary = state.resolve_hud_side_bounce(Vector2(-absf(_get_ball_vel(first).x), _get_ball_vel(first).y), Vector2(-1.0, 0.0), 1100)
	var hud_velocity: Vector2 = _get_ball_vel(hud)
	_expect(bool(hud.get("counted", false)) and int(state.get("stall_bounce_count")) == 1 and str(state.get("last_stall_side")) == "right", "HUD vertical face alternates the shared stall counter as the right side")
	_expect(int(state.get("wall_bounce_count")) == 0 and str(state.get("last_wall_hit")) == "left", "HUD vertical face leaves the real-wall draw counter alone")
	_expect(hud_velocity.x < 0.0 and abs(_angle_from_horizontal_deg(hud_velocity) - 15.0) <= ANGLE_EPSILON_DEG, "HUD vertical face applies the second-bounce angle floor (%.2f)" % _angle_from_horizontal_deg(hud_velocity))
	_expect(abs(hud_velocity.length() - _get_ball_vel(first).length()) <= SPEED_EPSILON, "HUD side bounce keeps the reflected speed")
	# 이어서 왼쪽 벽 → 세 번째 왕복 20°.
	var third: Dictionary = state.resolve(hud_velocity, 1.0, "left", 1200)
	_expect(abs(_angle_from_horizontal_deg(_get_ball_vel(third)) - 20.0) <= ANGLE_EPSILON_DEG, "wall after a HUD face continues the shared ramp (%.2f)" % _angle_from_horizontal_deg(_get_ball_vel(third)))
	# 세로에 가까운 법선(트레이 윗면·모서리 위쪽)은 계수·보정 대상이 아니다: |x| 가 |y| 보다 작으면 벽이 아니다.
	for flat_normal in [Vector2(0.0, -1.0), Vector2(-0.3, -1.0).normalized()]:
		var flat: Dictionary = state.resolve_hud_side_bounce(Vector2(20.0, -0.2), flat_normal, 1300)
		_expect(not bool(flat.get("counted", true)) and _get_ball_vel(flat) == Vector2(20.0, -0.2) and int(state.get("stall_bounce_count")) == 2, "mostly-vertical HUD faces neither count nor steer (%s)" % str(flat_normal))
	# 패들 히트 직후 유예(100ms) 안의 HUD 세로면은 벽과 같이 세지 않는다.
	var fresh: Object = WallBounceState.new()
	fresh.register_paddle_hit(5000)
	fresh.resolve_hud_side_bounce(Vector2(20.0, 0.2), Vector2(1.0, 0.0), 5050)
	_expect(int(fresh.get("stall_bounce_count")) == 0 and str(fresh.get("last_stall_side")) == "", "HUD face inside the paddle grace window is ignored like a wall")


func _verify_hud_side_bounce_never_draws() -> void:
	var state: Object = WallBounceState.new()
	state.register_paddle_hit(0)
	var velocity := Vector2(20.0, 0.2)
	var normal := Vector2(1.0, 0.0)
	var last_angle := 0.0
	for index in range(8):
		var result: Dictionary = state.resolve_hud_side_bounce(velocity, normal, 1000 + index * 1000)
		_expect(not result.has("rematch_requested"), "HUD side bounces never request the timed draw")
		velocity = _get_ball_vel(result)
		last_angle = _angle_from_horizontal_deg(velocity)
		normal = -normal
		velocity = Vector2(absf(velocity.x) * normal.x, velocity.y)
	_expect(int(state.get("stall_bounce_count")) >= 6 and int(state.get("wall_bounce_count")) == 0, "HUD-only loop keeps the stall counter growing while the real-wall draw counter stays 0 (%d / %d)" % [int(state.get("stall_bounce_count")), int(state.get("wall_bounce_count"))])
	_expect(abs(last_angle - 40.0) <= ANGLE_EPSILON_DEG, "HUD-only loop saturates at the 40 deg ceiling (%.2f)" % last_angle)
	# 코덱스 리뷰 P2(2026-09-18): HUD 세로면 8회(마지막은 오른쪽 역할) 뒤 8초 시점의 첫 진짜 벽 접촉이 무승부를 요청해서는 안 된다(대조군과 같다).
	# 공은 왼쪽으로 가고 있으므로 다음 진짜 벽은 왼쪽 벽: 각도 보정 계수는 이어지고(40°), 무승부 계수는 0 에서 시작한다.
	var first_wall: Dictionary = state.resolve(Vector2(-20.0, 0.2), 1.0, "left", 8000)
	var control: Object = WallBounceState.new()
	control.register_paddle_hit(0)
	var control_wall: Dictionary = control.resolve(Vector2(-20.0, 0.2), 1.0, "left", 8000)
	_expect(not bool(first_wall.get("rematch_requested", false)) and not bool(control_wall.get("rematch_requested", false)), "HUD-only history never turns the first real wall contact into a draw")
	_expect(int(state.get("wall_bounce_count")) == 0 and str(state.get("last_wall_hit")) == "left", "the first real wall after HUD faces starts the draw counter from zero")
	_expect(abs(_angle_from_horizontal_deg(_get_ball_vel(first_wall)) - 40.0) <= ANGLE_EPSILON_DEG, "the angle floor still carries the HUD history onto that wall (%.2f)" % _angle_from_horizontal_deg(_get_ball_vel(first_wall)))
	_expect(int(state.get("stall_bounce_count")) == 8 and str(state.get("last_stall_side")) == "left", "the stall counter keeps alternating across HUD faces and the real wall (%d)" % int(state.get("stall_bounce_count")))
	# 리뷰 원문 순서 그대로: HUD 7회(마지막은 왼쪽 역할) 뒤 오른쪽 진짜 벽 — 무승부 요청 없음.
	var review: Object = WallBounceState.new()
	review.register_paddle_hit(0)
	for index in range(7):
		var review_normal := Vector2.RIGHT if index % 2 == 0 else Vector2.LEFT
		review.resolve_hud_side_bounce(Vector2(review_normal.x * 20.0, 0.2), review_normal, 1000 + index * 1000)
	var review_wall: Dictionary = review.resolve(Vector2(20.0, 0.2), 1.0, "right", 8000)
	_expect(int(review.get("stall_bounce_count")) == 7 and int(review.get("wall_bounce_count")) == 0 and not bool(review_wall.get("rematch_requested", false)), "review sequence: 7 HUD faces then the first right wall never draws (stall %d, wall %d)" % [int(review.get("stall_bounce_count")), int(review.get("wall_bounce_count"))])


func _verify_event_processor_routes_hud_side_bounce() -> void:
	# 실제 이벤트 처리기 경로: 아이템 슬롯의 안쪽 세로면 반사가 벽 왕복 계수와 보정을 탄다.
	var controller: Object = WallBounceController.new()
	controller.wall_bounce_state.register_paddle_hit(0)
	controller.wall_bounce_state.resolve(Vector2(-20.0, 0.2), 1.0, "left", 4000)
	var processor: Object = EventProcessor.new()
	var scene := {"ball_vel": Vector2(20.0, 0.2), "ball_pos": Vector2(1200.0, 400.0)}
	var context := {"current_msec": 5000, "width": 1334.0, "height": 750.0, "ball_size": 28.6}
	processor._process_hud_obstacle({"normal": Vector2(-1.0, 0.0), "obstacle_id": "item_slot_0", "ball_pos": Vector2(1200.0, 400.0)}, scene, context, {"wall_bounce_controller": controller})
	var out: Vector2 = _get_ball_vel(scene)
	_expect(out.x < 0.0 and abs(_angle_from_horizontal_deg(out) - 15.0) <= ANGLE_EPSILON_DEG, "item tray inner face steers the shallow ball down the shared ramp (%s)" % str(out))
	_expect(int(controller.wall_bounce_state.get("stall_bounce_count")) == 1 and int(controller.wall_bounce_state.get("wall_bounce_count")) == 0, "item tray inner face counted on the stall counter only")
	# 보스 스킬카드의 윗면(세로 법선)은 그대로 반사만 한다.
	var flat_scene := {"ball_vel": Vector2(20.0, 5.0), "ball_pos": Vector2(200.0, 300.0)}
	processor._process_hud_obstacle({"normal": Vector2(0.0, -1.0), "obstacle_id": "boss_card_0", "ball_pos": Vector2(200.0, 300.0)}, flat_scene, context, {"wall_bounce_controller": controller})
	_expect(_get_ball_vel(flat_scene) == Vector2(20.0, -5.0) and int(controller.wall_bounce_state.get("stall_bounce_count")) == 1, "skill card top face is a plain reflection outside the stall counter")
	# 벽 컨트롤러가 없어도(옛 의존 묶음) HUD 반사는 그대로 동작한다.
	var bare_scene := {"ball_vel": Vector2(20.0, 0.2), "ball_pos": Vector2(1200.0, 400.0)}
	processor._process_hud_obstacle({"normal": Vector2(-1.0, 0.0), "obstacle_id": "item_slot_0", "ball_pos": Vector2(1200.0, 400.0)}, bare_scene, context, {})
	_expect(_get_ball_vel(bare_scene) == Vector2(-20.0, 0.2), "missing wall controller leaves the plain HUD reflection")


func _get_ball_vel(result: Dictionary) -> Vector2:
	var value: Variant = result.get("ball_vel", Vector2.ZERO)
	if value is Vector2:
		return value
	return Vector2.ZERO


func _angle_from_horizontal_deg(velocity: Vector2) -> float:
	return rad_to_deg(atan2(abs(velocity.y), abs(velocity.x)))


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

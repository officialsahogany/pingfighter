extends SceneTree

# 수호령 방어율 도달 거리(2026-10-06, 사용자 "방어율이 100%일때도 방어를 안하는경우가있는거같아서" → A안).
# 실제 순찰·수비 모듈(lingpet_companion_motion_state → lingpet_companion_defense_state)에 공을 보스 높이에서
# 내려보내 결과를 본다. 막음 판정은 몸통 충돌(lingpet_companion_body_hit_state)과 같은 사각형 식이다.
# 1) 방어율 100% 물보라가 수비 범위 안 200~280px 로 떨어지는 공을 실제로 막는다(예전 320px 창은 늦었다).
# 2) 공 하나가 내려오는 동안 굴림은 한 번이다. 공이 올라갔다 다시 내려오면 새로 굴린다.
# 3) 범위 밖 공은 여전히 맡지 않는다(필드 질주 금지).

const MotionState := preload("res://scripts/lingpet/lingpet_companion_motion_state.gd")
const DefenseState := preload("res://scripts/lingpet/lingpet_companion_defense_state.gd")

const W := 1334.0
const BALL_R := 14.3
const DT := 1.0 / 60.0
const FLOOR_Y := 676.0
const CATCH_W := 100.0
const CATCH_H := 44.0
const BOSS_RETURN_Y := 140.0

var _failures: Array[String] = []


class ProbeOwner:
	extends RefCounted

	var fields: Dictionary = {}

	func _get(property: StringName) -> Variant:
		return fields.get(str(property), null)

	func _set(property: StringName, value: Variant) -> bool:
		fields[str(property)] = value
		return true


func _init() -> void:
	_verify_full_rate_reaches_zone_balls()
	_verify_one_roll_per_descent()
	_verify_far_ball_stays_out_of_scope()
	if _failures.is_empty():
		print("lingpet_defense_descent_reach_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_full_rate_reaches_zone_balls() -> void:
	# [수호령에서 떨어진 거리, 아래로 속도 px/프레임, 옆 속도]
	for case in [[200.0, 10.0, 0.0], [-200.0, 10.0, 0.0], [280.0, 8.0, 0.0], [-240.0, 9.0, 3.0], [230.0, 12.0, -2.0]]:
		var result := _descend(1.0, 600.0, float(case[0]), float(case[1]), float(case[2]), 2026)
		_expect(bool(result["armed"]), "100%% defense arms for a ball %spx away (vy %s)" % [case[0], case[1]])
		_expect(bool(result["blocked"]), "100%% defense reaches and blocks a ball %spx away (vy %s, closest %.1fpx)" % [case[0], case[1], float(result["closest"])])


func _verify_one_roll_per_descent() -> void:
	# 굴림이 늘 실패하는 아주 낮은 방어율로, 느린 공 하나가 2초 넘게 내려오는 동안 굴림 횟수를 센다.
	var owner := _owner(Vector2(150.0, FLOOR_Y))
	var motion: Object = _motion(owner, 0.0001, 600.0, 77)
	var lane_y := float(motion.get("patrol_lane_y"))
	var rolls := 0
	for descent in range(2):
		var ball_pos := Vector2(700.0, BOSS_RETURN_Y)
		var ball_vel := Vector2(0.0, 4.0)
		var previous_timer := float(motion.get("defense_decision_timer"))
		while ball_pos.y < lane_y - CATCH_H:
			ball_pos += ball_vel
			owner.fields["ball_pos"] = ball_pos
			owner.fields["ball_vel"] = ball_vel
			motion.update(DT, owner, false, 0.0001, 0, 120.0, 70.0, 135.0, "patrol", 0.0, 1.0, false, false, CATCH_W)
			var timer := float(motion.get("defense_decision_timer"))
			if timer > previous_timer + 0.0001:
				rolls += 1
			previous_timer = timer
		_expect(rolls == descent + 1, "a %ds slow descent rolls exactly once (descent %d, total rolls %d)" % [int((lane_y - BOSS_RETURN_Y) / 4.0 / 60.0), descent + 1, rolls])
		# 공이 올라가면 다음 내리막에서 새로 굴린다.
		owner.fields["ball_vel"] = Vector2(0.0, -6.0)
		motion.update(DT, owner, false, 0.0001, 0, 120.0, 70.0, 135.0, "patrol", 0.0, 1.0, false, false, CATCH_W)


func _verify_far_ball_stays_out_of_scope() -> void:
	var result := _descend(1.0, 600.0, 450.0, 10.0, 0.0, 9)
	_expect(not bool(result["armed"]), "a ball 450px away stays outside the 350px local zone (no field sprint)")


func _descend(rate: float, guard_x: float, offset: float, vy: float, vx: float, seed: int) -> Dictionary:
	var land_x := guard_x + offset
	var player_x := 60.0 if land_x > W * 0.5 else W - 60.0 - 155.0
	var owner := _owner(Vector2(player_x, FLOOR_Y))
	var motion: Object = _motion(owner, rate, guard_x, seed)
	var lane_y := float(motion.get("patrol_lane_y"))
	var contact_y := lane_y - CATCH_H * 0.5 - BALL_R
	var frames := (contact_y - BOSS_RETURN_Y) / vy
	var ball_pos := Vector2(land_x - vx * frames, BOSS_RETURN_Y)
	var ball_vel := Vector2(vx, vy)
	var armed := false
	var closest := INF
	for _frame in range(400):
		ball_pos += ball_vel
		owner.fields["ball_pos"] = ball_pos
		owner.fields["ball_vel"] = ball_vel
		motion.update(DT, owner, false, rate, 0, 120.0, 70.0, 135.0, "patrol", 0.0, 1.0, false, false, CATCH_W)
		armed = armed or bool(motion.get("defense_intercept_active"))
		var guard: Vector2 = motion.get("pos")
		var dx := absf(ball_pos.x - guard.x)
		if absf(ball_pos.y - guard.y) <= CATCH_H * 0.5 + BALL_R:
			closest = minf(closest, dx)
			if dx <= CATCH_W * 0.5 + BALL_R:
				return {"armed": armed, "blocked": true, "closest": dx}
		if ball_pos.y > lane_y + CATCH_H:
			break
	return {"armed": armed, "blocked": false, "closest": closest}


func _owner(player_pos: Vector2) -> ProbeOwner:
	var owner := ProbeOwner.new()
	owner.fields = {
		"playfield_width": W,
		"player_floor_y": FLOOR_Y,
		"player_paddle_width": 155.0,
		"player_paddle_height": 50.0,
		"selected_character_type": "smasher",
		"ball_active": true,
		"ball_size": BALL_R * 2.0,
		"ball_impact_boost": 1.0,
		"ball_pos": Vector2(W * 0.5, BOSS_RETURN_Y),
		"ball_vel": Vector2(0.0, -1.0),
		"player_pos": player_pos,
	}
	return owner


func _motion(owner: ProbeOwner, rate: float, guard_x: float, seed: int) -> Object:
	var motion: Object = MotionState.new()
	motion.set("patrol_seed", seed)
	motion.update(DT, owner, false, rate, 0, 120.0, 70.0, 135.0, "patrol", 0.0, 1.0, false, false, CATCH_W)
	var pos: Vector2 = motion.get("pos")
	motion.set("pos", Vector2(guard_x, pos.y))
	# 순찰 걸음이 결과를 흔들지 않게 멈춰 둔다(수비가 걸리면 수비가 이 멈춤을 푼다).
	motion.set("patrol_pause", 30.0)
	return motion


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

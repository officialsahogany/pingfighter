extends SceneTree

# 천뢰격(power smash) 피드백26-3(2026-09-16):
# 1) 측면 발사 각도는 패들의 어디에 맞았는지를 따른다: 가운데 20° → 패들 끝 40°(수직 기준, 속력 보존).
#    옛 규칙은 들어온 각도를 25~40° 로 자르기만 해서 늘 비슷하게 나갔다. 방향키 없는 발사도 끝에 가까울수록 더 옆으로.
# 2) 천뢰격 포물선 중 보스 실수율은 콤보에 비례해 오른다: max(모드 기본, 4% + 2%×콤보, 상한 20%) — 극한·초월에도.
#    원본 "보스 집중 → 실수율 절반" 은 폐기. 주니어 80% 는 그대로. 실제 굴림(_roll_approach_decision)으로 판정.

const Direction := preload("res://scripts/characters/smasher_power_smash_hit_direction_resolver.gd")
const Velocity := preload("res://scripts/characters/smasher_power_smash_hit_velocity_resolver.gd")
const SmasherPowerSmashState := preload("res://scripts/characters/smasher_power_smash_state.gd")
const Prediction := preload("res://scripts/ai/boss_ai_prediction_state.gd")

const BASE_SPEED := 7.65
const PADDLE_WIDTH := 155.0
const PLAYER_POS := Vector2(400.0, 688.0)

var _failures: Array[String] = []


func _init() -> void:
	_angle_follows_contact_offset()
	_real_hit_velocity_path()
	_straight_launch_scales_with_offset()
	_mistake_chance_contract()
	_mistake_roll_by_mode()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("fb26_power_smash_angle_mistake_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _angle_deg(velocity: Vector2) -> float:
	return rad_to_deg(atan2(absf(velocity.x), absf(velocity.y)))


func _angle_follows_contact_offset() -> void:
	_expect(is_equal_approx(rad_to_deg(Direction.launch_angle_for_offset(0.0)), Direction.POWER_SMASH_CENTER_ANGLE_DEG), "centre contact launches at the centre angle")
	_expect(is_equal_approx(rad_to_deg(Direction.launch_angle_for_offset(1.0)), Direction.POWER_SMASH_EDGE_ANGLE_DEG), "edge contact launches at the edge angle")
	_expect(is_equal_approx(rad_to_deg(Direction.launch_angle_for_offset(-1.0)), Direction.POWER_SMASH_EDGE_ANGLE_DEG), "offset sign does not matter for the angle")
	_expect(Direction.POWER_SMASH_EDGE_ANGLE_DEG > Direction.POWER_SMASH_CENTER_ANGLE_DEG + 15.0, "edge is clearly flatter than the centre")
	var resolver := Direction.new()
	var previous := -1.0
	var incoming := Vector2(4.0, -18.0)
	for step in range(0, 11):
		var offset := float(step) / 10.0
		var launched: Vector2 = resolver.apply_side_direction(incoming, 1, BASE_SPEED, null, offset)
		var angle := _angle_deg(launched)
		_expect(angle > previous, "launch angle grows monotonically with the contact offset (offset %.1f → %.1f)" % [offset, angle])
		_expect(is_equal_approx(launched.length(), incoming.length() * Direction.POWER_SMASH_SIDE_STRAIGHT_MULT) or absf(launched.length() - incoming.length()) < incoming.length() * 0.2, "speed stays in the launch band (offset %.1f)" % offset)
		_expect(launched.x > 0.0 and launched.y < 0.0, "right smash goes up-right (offset %.1f)" % offset)
		previous = angle
	# 같은 접촉 오프셋이면 들어온 각도와 무관하게 같은 발사 각도(옛 25~40° 클램프 잔재 없음).
	var steep: Vector2 = resolver.apply_side_direction(Vector2(1.0, -20.0), -1, BASE_SPEED, null, 0.5)
	var flat: Vector2 = resolver.apply_side_direction(Vector2(20.0, -6.0), -1, BASE_SPEED, null, 0.5)
	_expect(absf(_angle_deg(steep) - _angle_deg(flat)) < 0.01 and steep.x < 0.0 and flat.x < 0.0, "launch angle depends on the contact, not on the incoming angle (%.1f vs %.1f)" % [_angle_deg(steep), _angle_deg(flat)])


func _real_hit_velocity_path() -> void:
	# 실제 히트 속도 경로: power state 방향 +1, 공 위치가 패들 가운데/끝.
	var centre_state: Object = SmasherPowerSmashState.new()
	centre_state.begin_activation(1, 0.5, 0, 30.0, false, 1000, 0.0)
	var centre: Vector2 = Velocity.new().apply(centre_state.runtime_state, Vector2(3.0, -14.0), Vector2(PLAYER_POS.x + PADDLE_WIDTH * 0.5, 660.0), PLAYER_POS, PADDLE_WIDTH, BASE_SPEED, null, 2)
	var edge_state: Object = SmasherPowerSmashState.new()
	edge_state.begin_activation(1, 0.5, 0, 30.0, false, 1000, 0.0)
	var edge: Vector2 = Velocity.new().apply(edge_state.runtime_state, Vector2(3.0, -14.0), Vector2(PLAYER_POS.x + PADDLE_WIDTH, 660.0), PLAYER_POS, PADDLE_WIDTH, BASE_SPEED, null, 2)
	_expect(absf(_angle_deg(centre) - Direction.POWER_SMASH_CENTER_ANGLE_DEG) < 0.5, "hit-velocity path: centre contact launches at %.0f° (%.1f)" % [Direction.POWER_SMASH_CENTER_ANGLE_DEG, _angle_deg(centre)])
	_expect(absf(_angle_deg(edge) - Direction.POWER_SMASH_EDGE_ANGLE_DEG) < 0.5, "hit-velocity path: edge contact launches at %.0f° (%.1f)" % [Direction.POWER_SMASH_EDGE_ANGLE_DEG, _angle_deg(edge)])
	_expect(centre.y < 0.0 and edge.y < 0.0, "both launches go upward")
	print("FB26_SMASH_ANGLE centre=", _angle_deg(centre), " edge=", _angle_deg(edge))


func _straight_launch_scales_with_offset() -> void:
	var resolver := Direction.new()
	var near: Vector2 = resolver.apply_straight_direction(Vector2(0.5, -14.0), Vector2(PLAYER_POS.x + PADDLE_WIDTH * 0.5 + 12.0, 660.0), PLAYER_POS, PADDLE_WIDTH, BASE_SPEED, null)
	var far: Vector2 = resolver.apply_straight_direction(Vector2(0.5, -14.0), Vector2(PLAYER_POS.x + PADDLE_WIDTH - 2.0, 660.0), PLAYER_POS, PADDLE_WIDTH, BASE_SPEED, null)
	_expect(far.x > near.x and near.x > 0.0, "keyless launch drifts more sideways near the paddle edge (%.2f vs %.2f)" % [near.x, far.x])
	var left: Vector2 = resolver.apply_straight_direction(Vector2(0.5, -14.0), Vector2(PLAYER_POS.x + 4.0, 660.0), PLAYER_POS, PADDLE_WIDTH, BASE_SPEED, null)
	_expect(left.x < 0.0, "keyless launch on the left half goes left")


func _mistake_chance_contract() -> void:
	_expect(is_equal_approx(Prediction.power_smash_mistake_chance(0), Prediction.POWER_SMASH_MISTAKE_BASE_CHANCE), "no combo = base chance")
	_expect(Prediction.power_smash_mistake_chance(3) > Prediction.power_smash_mistake_chance(1), "chance grows with combo")
	_expect(is_equal_approx(Prediction.power_smash_mistake_chance(3), 0.10), "combo 3 = 10%")
	_expect(is_equal_approx(Prediction.power_smash_mistake_chance(50), Prediction.POWER_SMASH_MISTAKE_CHANCE_CAP), "chance caps at 20%")


func _mistake_roll_by_mode() -> void:
	# 실제 굴림: 극한(7%) / 초월(0.5%) 기본에 천뢰격 콤보 5 → 14% 가 max 로 올라온다. 콤보 0 은 4% 라 극한은 7% 유지.
	seed(260916)
	for mode_case in [["limit", 0.07, 5, 0.14], ["mythic", 0.005, 5, 0.14], ["mythic", 0.005, 0, 0.04], ["limit", 0.07, 0, 0.07], ["champion", 0.10, 8, 0.20]]:
		var mode: String = mode_case[0]
		var base_chance: float = mode_case[1]
		var combo: int = mode_case[2]
		var expected: float = mode_case[3]
		var rate := _mistake_rate(mode, base_chance, combo, true)
		_expect(absf(rate - expected) < 0.02, "%s combo %d power-smash mistake rate ≈ %.0f%% (measured %.1f%%)" % [mode, combo, expected * 100.0, rate * 100.0])
		var plain := _mistake_rate(mode, base_chance, combo, false)
		_expect(absf(plain - base_chance) < 0.02, "%s without power smash keeps its base %.1f%% (measured %.1f%%)" % [mode, base_chance * 100.0, plain * 100.0])
	# 반증: 옛 절반 규칙이 남아 있으면 극한 콤보 5 는 3.5% 로 떨어진다(위 14% 판정이 잡는다).
	var junior := _mistake_rate("junior", 0.15, 0, true)
	_expect(junior > 0.7, "junior keeps its 80%% power-smash mistake (measured %.1f%%)" % (junior * 100.0))
	print("FB26_SMASH_MISTAKE limit5=", _mistake_rate("limit", 0.07, 5, true), " mythic5=", _mistake_rate("mythic", 0.005, 5, true))


func _mistake_rate(mode: String, base_chance: float, combo: int, parabola: bool) -> float:
	var hits := 0
	var trials := 4000
	var prediction := Prediction.new()
	for trial in range(trials):
		prediction._roll_approach_decision(Vector2(6.0, -12.0), {"ai_mode": mode, "boss_mistake_chance": base_chance, "power_smashing_parabola_active": parabola, "power_smashing_combo_consumed": combo})
		if prediction.approach_mistake_active:
			hits += 1
	return float(hits) / float(trials)


func _expect(value: bool, label: String) -> void:
	if not value:
		_failures.append(label)

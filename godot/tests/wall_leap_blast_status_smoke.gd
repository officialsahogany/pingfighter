extends SceneTree

const Support := preload("res://tests/wall_leap_test_support.gd")
const StatusEffectState := preload("res://scripts/status/status_effect_state.gd")
const BossAiState := preload("res://scripts/ai/boss_ai_state.gd")

var _support := Support.new()
var _failures: Array[String] = []


func _init() -> void:
	_verify_blast_offset(50.0, true)
	_verify_blast_offset(230.0, true)
	_verify_blast_offset(231.0, false)
	_verify_staged_detonation()
	_finish()


# 1차 폭발(±50, 커밋 즉시) 과 2차 폭발(±230, 0.4초 뒤) 의 단계 분리.
# 오프셋 50 → 1차에서 1회, 2차는 재적용하지 않는다.
# 오프셋 230 → 1차는 빗나가고(22프레임까지 0회) 2차가 맞힌다(27프레임 1회).
# 오프셋 231 → 둘 다 빗나간다. reset 은 대기 중인 2차를 취소한다.
func _verify_staged_detonation() -> void:
	var aligned: Dictionary = _make_probe_blast_fixture(50.0)
	_support.advance_frames(aligned, 2)
	_expect(_stun_call_count(aligned) == 1, "primary blast must stun immediately at the legacy 50px range")
	_expect(bool(aligned["runtime"].get_snapshot().get("wall_leap_raid_secondary_blast_pending", false)), "primary commit must arm the delayed secondary blast")
	_support.advance_frames(aligned, 41)
	_expect(_stun_call_count(aligned) == 1, "secondary blast must not re-stun a boss the primary already hit")
	_expect(not bool(aligned["runtime"].get_snapshot().get("wall_leap_raid_secondary_blast_vfx_hit", true)), "already-stunned boss must not draw the secondary hit accent")

	var extended: Dictionary = _make_probe_blast_fixture(230.0)
	_support.advance_frames(extended, 22)
	_expect(_stun_call_count(extended) == 0, "230px boss must survive the primary blast and the 0.4-second gap")
	_expect(not bool(extended["runtime"].get_snapshot().get("wall_leap_raid_secondary_blast_vfx_active", true)), "secondary blast must not fire before its 0.4-second delay")
	_support.advance_frames(extended, 5)
	_expect(_stun_call_count(extended) == 1, "secondary blast must stun a 230px boss after the 0.4-second delay")
	var extended_snapshot: Dictionary = extended["runtime"].get_snapshot()
	_expect(bool(extended_snapshot.get("wall_leap_raid_secondary_blast_vfx_active", false)), "secondary detonation must start its own presentation")
	_expect(bool(extended_snapshot.get("wall_leap_raid_secondary_blast_vfx_hit", false)), "secondary detonation must carry the hit accent when it lands")
	_expect(bool(extended_snapshot.get("wall_leap_raid_last_action_hit", false)), "secondary hit must flip the last-action hit flag")
	var calls: Array = (extended["status"] as Object).calls
	if calls.size() == 1:
		var data: Dictionary = calls[0].get("data", {})
		_expect(is_equal_approx(float(calls[0].get("duration_frames", 0.0)), 180.0) and is_equal_approx(float(data.get("knockback_vel", 0.0)), 19.0), "secondary stun must reuse the primary stun/knockback payload")

	var far: Dictionary = _make_probe_blast_fixture(231.0)
	_support.advance_frames(far, 43)
	_expect(_stun_call_count(far) == 0, "231px boss must stay outside both detonations")
	_expect(not bool(far["runtime"].get_snapshot().get("wall_leap_raid_secondary_blast_vfx_hit", true)), "secondary miss must not draw a hit accent")

	var cancelled: Dictionary = _make_probe_blast_fixture(230.0)
	_support.advance_frames(cancelled, 10)
	cancelled["runtime"].reset()
	_expect(not bool(cancelled["runtime"].get_snapshot().get("wall_leap_raid_secondary_blast_pending", true)), "runtime reset must cancel the pending secondary blast")
	_support.advance_frames(cancelled, 40)
	_expect(_stun_call_count(cancelled) == 0, "a reset must not let the cancelled secondary blast fire later")
	_expect(not cancelled["runtime"].has_visible_effects(), "reset must close the secondary blast draw fanout")


func _make_probe_blast_fixture(offset: float) -> Dictionary:
	var fixture: Dictionary = _support.make_fixture()
	_support.enter(fixture)
	_support.advance_to_infiltrating(fixture)
	_support.advance_frames(fixture, 16)
	var player_center_x: float = (fixture["player_pos"] as Vector2).x + 77.5
	fixture["context"]["boss_pos"] = Vector2(player_center_x + offset - 50.0, 25.0)
	_support.route_once(fixture, {"secondary_action_pressed": true, "secondary_action_just_pressed": true})
	_support.advance_frames(fixture, 43)
	return fixture


func _stun_call_count(fixture: Dictionary) -> int:
	var count := 0
	for entry in (fixture["status"] as Object).calls:
		if str(entry.get("status_id", "")) == "stun":
			count += 1
	return count


func _verify_blast_offset(offset: float, should_hit: bool) -> void:
	var fixture: Dictionary = _support.make_fixture()
	var status := StatusEffectState.new()
	fixture["deps"]["status_effect_state"] = status
	_support.enter(fixture)
	_support.advance_to_infiltrating(fixture)
	_support.advance_frames(fixture, 16)
	var player_center_x: float = (fixture["player_pos"] as Vector2).x + 77.5
	fixture["context"]["boss_pos"] = Vector2(player_center_x + offset - 50.0, 25.0)
	_support.route_once(fixture, {"secondary_action_pressed": true, "secondary_action_just_pressed": true})
	_expect(is_equal_approx(float(fixture["special_gauge"]), 320.0), "blast branch must keep the gauge left after the single 180 activation cost")
	# 43프레임 = FUSE 커밋(1차 폭발), +27프레임 = 0.4초 뒤 2차 폭발까지 포함
	_support.advance_frames(fixture, 70)
	var stun: Dictionary = status.get_status("boss", "stun")
	_expect((not stun.is_empty()) == should_hit, "blast offset %.1f hit result mismatch" % offset)
	if not should_hit:
		return
	_expect(is_equal_approx(float(stun.get("remaining_frames", 0.0)), 180.0), "blast stun must last three seconds")
	_expect(is_equal_approx(float(stun.get("knockback_vel", 0.0)), 19.0), "blast must use 19px initial knockback")
	_expect(is_equal_approx(float(stun.get("knockback_frames", 0.0)), 18.0), "blast must carry 18 knockback frames")
	var ai := BossAiState.new()
	var ai_context: Dictionary = status.get_boss_ai_context()
	ai_context.merge({"width": 760.0, "boss_paddle_width": 100.0, "current_stage": 1}, true)
	var first: Dictionary = ai.update(1.0 / 60.0, Vector2(300.0, 25.0), 0.0, ai_context)
	_expect(is_equal_approx((first.get("boss_pos", Vector2.ZERO) as Vector2).x, 319.0), "shared AI consumer must turn stun knockback into 19px displacement")
	status.update(1.0)
	var decayed_context: Dictionary = status.get_boss_ai_context()
	decayed_context.merge({"width": 760.0, "boss_paddle_width": 100.0, "current_stage": 1}, true)
	var second: Dictionary = ai.update(1.0 / 60.0, first.get("boss_pos", Vector2.ZERO), 0.0, decayed_context)
	var second_dx: float = (second.get("boss_pos", Vector2.ZERO) as Vector2).x - (first.get("boss_pos", Vector2.ZERO) as Vector2).x
	_expect(second_dx > 0.0 and second_dx < 19.0, "shared status decay must reduce later knockback displacement")


func _expect(condition: bool, message: String) -> void:
	if not condition: _failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("wall_leap_blast_status_smoke: ok")
		quit(0)
		return
	for failure in _failures: push_error(failure)
	quit(1)

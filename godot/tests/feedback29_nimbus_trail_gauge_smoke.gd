extends SceneTree

# 피드백29-8 (2026-09-18): 근두운비행 중 뒤에 남는 궤적 구름에 공이 맞아도 패들 타격과 같은 기력을 얻는다.
# 잔영 반사는 paddle_bounce_event_router.register_player_hit 에 nimbus_trail_hit 표시로 들어온다: 예전엔 "nimbus" 사유로
# 획득을 건너뛰었다. 운폭낙하 파동(nimbus_wave_hit)은 그대로 제외, 활주 중 획득 차단·드라이브/파워 스매싱 분기도 그대로.
const Router := preload("res://scripts/ball/paddle_bounce_event_router.gd")
const Combo := preload("res://scripts/characters/smasher_combo_state.gd")

var _failures: Array[String] = []


class FeedbackSpy:
	extends RefCounted
	var gauge_flashes := 0

	func trigger_gauge_flash() -> void:
		gauge_flashes += 1


func _init() -> void:
	var context := {"gauge_charge_per_hit": 60.0, "gauge_max": 500.0, "selected_character_type": "smasher"}
	var trail_feedback := FeedbackSpy.new()
	var trail_gauge: float = Router.new().register_player_hit(Vector2(300.0, 600.0), 0.0, false, false, 100.0, context, {"nimbus_trail_hit": true, "combo_state": Combo.new(), "feedback": trail_feedback})
	_expect(is_equal_approx(trail_gauge, 160.0), "nimbus trail cloud hit awards the paddle gauge gain (100 -> %.1f)" % trail_gauge)
	_expect(trail_feedback.gauge_flashes == 1, "trail hit flashes the gauge like a paddle hit")
	var plain_gauge: float = Router.new().register_player_hit(Vector2(300.0, 600.0), 0.0, false, false, 100.0, context, {"combo_state": Combo.new()})
	_expect(is_equal_approx(plain_gauge, trail_gauge), "trail hit gain equals the plain paddle hit gain")
	var wave_gauge: float = Router.new().register_player_hit(Vector2(300.0, 600.0), 0.0, false, false, 100.0, context, {"nimbus_wave_hit": true, "combo_state": Combo.new()})
	_expect(is_equal_approx(wave_gauge, 100.0), "cloud drop wave hit still awards nothing (%.1f)" % wave_gauge)
	var capped: float = Router.new().register_player_hit(Vector2(300.0, 600.0), 0.0, false, false, 480.0, context, {"nimbus_trail_hit": true, "combo_state": Combo.new()})
	_expect(is_equal_approx(capped, 500.0), "trail gain respects the gauge cap (%.1f)" % capped)
	var drive_gauge: float = Router.new().register_player_hit(Vector2(300.0, 600.0), 0.0, true, false, 100.0, context, {"nimbus_trail_hit": true, "combo_state": Combo.new()})
	_expect(is_equal_approx(drive_gauge, 100.0), "drive activation still skips the gain on a trail hit")
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback29_nimbus_trail_gauge_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

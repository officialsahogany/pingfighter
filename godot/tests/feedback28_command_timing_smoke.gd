extends SceneTree

# 피드백28 A3·A4(2026-09-17): 초식 커맨드는 "더 빠르게" 입력해야 발동한다.
# A3 근두운비행·검기탄 더블탭 창 250 → 180ms (형제 씰 smasher_nimbus_ride_smoke·viper_ricochet_slash_smoke 가 150 통과/200·300
#    미발동을 봉인). 여기서는 상수만 대조.
# A4 풍운천선무 A→W→D: 키 사이 350ms, 마지막 키 뒤 발동 유예 120ms. 막힌 게이트(공 비활성)가 입력을 미뤄 뒀다가 게이트가 열린
#    뒤 "뒤늦게" 발동하던 것(옛 600ms)을 막는다.
const WheelState := preload("res://scripts/characters/smasher_wheel_state.gd")
const Nimbus := preload("res://scripts/characters/smasher_nimbus_ride_state.gd")
const Ricochet := preload("res://scripts/characters/viper_skill_ricochet_slash_runtime.gd")

var _failures: Array[String] = []


class FakeSkillConfig:
	func is_skill_equipped(skill_name: String) -> bool:
		return skill_name == "smasher_wheel"
	func get_skill_cost(skill_name: String) -> float:
		return 240.0 if skill_name == "smasher_wheel" else 0.0
	func get_cooldown_seconds(skill_name: String) -> float:
		return 28.0 if skill_name == "smasher_wheel" else 0.0


class FakeSkillState:
	func get_configured_cooldown_remaining(_skill_name: String, _current_msec: int, _skill_config: Object) -> float:
		return 0.0
	func trigger_configured_cooldown(_skill_name: String, _current_msec: int, _skill_config: Object) -> void:
		pass


func _init() -> void:
	_windows()
	_wheel_fast_sequence_activates()
	_wheel_slow_gap_does_not()
	_wheel_deferred_by_gate_does_not_fire_late()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback28_command_timing_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _config(ball_active: bool) -> Dictionary:
	return {"paddle_width": 155.0, "paddle_height": 50.0, "paddle_max_speed": 6.0, "paddle_accel": 0.5, "paddle_decel": 0.5, "paddle_turn_decel": 1.0, "ball_active": ball_active}


func _deps() -> Dictionary:
	return {"skill_config": FakeSkillConfig.new(), "skill_state": FakeSkillState.new()}


func _sequence(wheel: Object, times: Array, config: Dictionary, deps: Dictionary) -> bool:
	var keys := [{"left_pressed": true}, {"up_pressed": true}, {"right_pressed": true}]
	var activated := false
	for index in range(3):
		var result: Dictionary = wheel.update_input(keys[index], int(times[index]), 250.0, Vector2(300.0, 700.0), config, deps)
		activated = activated or bool(result.get("activated", false))
	return activated


func _windows() -> void:
	_expect(Nimbus.DOUBLE_TAP_MSEC == 180, "nimbus double tap window is 180ms (%d)" % Nimbus.DOUBLE_TAP_MSEC)
	_expect(Ricochet.DOUBLE_TAP_MSEC == 180, "ricochet slash double tap window is 180ms (%d)" % Ricochet.DOUBLE_TAP_MSEC)
	_expect(WheelState.COMMAND_WINDOW_MSEC == 350 and WheelState.COMMAND_FIRE_GRACE_MSEC == 120, "wheel key gap 350ms / fire grace 120ms (%d / %d)" % [WheelState.COMMAND_WINDOW_MSEC, WheelState.COMMAND_FIRE_GRACE_MSEC])


func _wheel_fast_sequence_activates() -> void:
	var wheel := WheelState.new()
	_expect(_sequence(wheel, [1000, 1100, 1200], _config(true), _deps()), "A(1000) W(1100) D(1200) with the ball live activates on the D frame")
	var wide := WheelState.new()
	_expect(_sequence(wide, [1000, 1300, 1600], _config(true), _deps()), "300ms key gaps still fit the 350ms window")


func _wheel_slow_gap_does_not() -> void:
	var wheel := WheelState.new()
	_expect(not _sequence(wheel, [1000, 1400, 1800], _config(true), _deps()), "400ms key gaps (inside the old 600ms window) no longer activate")
	_expect(not bool(wheel.update_input({}, 1850, 250.0, Vector2(300.0, 700.0), _config(true), _deps()).get("activated", false)), "and nothing fires on a later empty frame")


func _wheel_deferred_by_gate_does_not_fire_late() -> void:
	# 게이트 닫힘(공 비활성)에서 A·W·D 를 넣고, 300ms 뒤 게이트가 열린 프레임: 옛 600ms 유예는 여기서 발동했다.
	var wheel := WheelState.new()
	var closed := _config(false)
	_expect(not _sequence(wheel, [1000, 1100, 1200], closed, _deps()), "precondition: the closed gate does not activate")
	var late: Dictionary = wheel.update_input({}, 1500, 250.0, Vector2(300.0, 700.0), _config(true), _deps())
	_expect(not bool(late.get("activated", false)) and not bool(wheel.active), "a sequence completed 300ms ago does not fire late when the gate opens (grace 120ms)")
	# 유예를 넘긴 A·W·D 는 버퍼에서 비운다: 남겨 두면 뒤이은 W(1550)·A(1600)가 옛 D(1200)와 이어져 D-W-A 로 "뒤늦게" 발동한다.
	var stale_w: Dictionary = wheel.update_input({"up_pressed": true}, 1550, 250.0, Vector2(300.0, 700.0), _config(true), _deps())
	var stale_a: Dictionary = wheel.update_input({"left_pressed": true}, 1600, 250.0, Vector2(300.0, 700.0), _config(true), _deps())
	_expect(not bool(stale_w.get("activated", false)) and not bool(stale_a.get("activated", false)) and not bool(wheel.active), "the expired sequence is dropped, so a following W·A does not complete a stale D-W-A")
	# 유예 안(100ms 뒤)에 열리면 발동한다: 원하는 순간의 입력만 살아남는다.
	var prompt := WheelState.new()
	_sequence(prompt, [1000, 1100, 1200], closed, _deps())
	var soon: Dictionary = prompt.update_input({}, 1300, 250.0, Vector2(300.0, 700.0), _config(true), _deps())
	_expect(bool(soon.get("activated", false)), "a sequence completed 100ms ago still fires when the gate opens inside the grace")

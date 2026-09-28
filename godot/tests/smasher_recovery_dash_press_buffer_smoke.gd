extends SceneTree

# 경신보 활주 비행 중 W 예약 씰 (2026-09-28 사용자: "경신보 발동시 대쉬직후 즉시 안되고
# 몇번 w키를 눌러야지 발동되는 불편함이 있음").
#
# 원인: smasher_recovery_state.update_input 이 W 의 뗐다-누름 판정을 발동 조건보다 먼저
# 소모했다. 활주 비행(기본 15프레임)에는 후딜이 아직 없어 조건이 닫혀 있는데, 비행 끝 무렵은
# 감속(28 -> 2px/프레임)으로 거의 멈춰 보여서 "활주 직후"에 누른 W 가 그대로 버려졌다. 누른 채
# 후딜에 들어가도 판정이 이미 소모돼 손을 뗐다가 다시 눌러야 했다. Python 원본은 이 판정을
# 후딜 분기 안에서만 갱신해 비행 중 입력이 살아 있었다(GRT-053 호출 위치 차이, 게이트별
# 버림/미룸 선언은 GRT-050).
#
# 계약(실 SmasherPlayerController + SmasherDashState 관통):
#   1) 비행 중 아무 때나 W 를 톡 치면 후딜 첫 프레임에 한 번 발동한다(후딜 해제, 기력 120,
#      쿨타임, 효과음, 가속). 후딜은 비행이 끝난 그 한 프레임만 남고 곧바로 다시 활주할 수 있다.
#      대조군: 경신보가 없으면 같은 입력에서 후딜이 남아 다시 활주할 수 없다.
#   2) 비행 중 누른 채 후딜에 들어가도 한 번만 발동하고, 누른 채로 다음 활주를 해도 새로
#      누르기 전에는 다시 터지지 않는다.
#   3) 연쇄 활주면 예약이 마지막 활주의 후딜로 넘어간다.
#   4) 후딜 중에 누르면 그 프레임에 바로 발동한다(기존 계약).
#   5) 활주가 아닐 때 누른 W 는 버린다. 누른 채 활주해도 다음 후딜로 넘어가지 않는다.
#   6) 후딜 없이 끝난 비행의 예약은 버린다. 다음 활주 후딜로 새지 않는다.
#   7) 후딜 첫 프레임에 기력이 모자라면 예약을 버린다. 기력이 차도 저절로 터지지 않고, 새로
#      누르면 발동한다.

const SmasherDashState := preload("res://scripts/characters/smasher_dash_state.gd")
const SmasherPlayerController := preload("res://scripts/characters/smasher_player_controller.gd")
const SmasherRecoveryState := preload("res://scripts/characters/smasher_recovery_state.gd")
const SmasherSkillConfig := preload("res://scripts/characters/smasher_skill_config.gd")
const SmasherSkillState := preload("res://scripts/characters/smasher_skill_state.gd")

const START_GAUGE := 300.0
const RECOVERY_COST := 120.0
const DELTA := 1.0 / 60.0
const MAX_PHASE_FRAMES := 240
const EXPECTED_LEGS := 8

var _failures: Array[String] = []
var _completed_legs := 0
# 반증 러너가 변형 소스를 끼울 수 있게 경신보 스크립트 참조를 한 곳에 둔다.
var _recovery_script: GDScript = SmasherRecoveryState


class FakeInputReader:
	extends RefCounted

	var snapshot: Dictionary = {}

	func get_snapshot() -> Dictionary:
		return snapshot


class FakeAudio:
	extends RefCounted

	var recovery_calls := 0
	var dash_delay_play_calls := 0
	var dash_delay_stop_calls := 0

	func play_recovery() -> void:
		recovery_calls += 1

	func play_dash_delay() -> void:
		dash_delay_play_calls += 1

	func stop_dash_delay() -> void:
		dash_delay_stop_calls += 1


class Rig:
	extends RefCounted

	var controller: Object
	var reader: Object
	var audio: Object
	var skill_config: Object
	var skill_state: Object
	var dash_state: Object
	var recovery_state: Object
	var deps: Dictionary = {}
	var player_pos := Vector2(300.0, 700.0)
	var player_speed := 0.0
	var gauge := 0.0
	var frame := 0
	var activation_frames: Array[int] = []
	var recovering_after_frames: Array[int] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_flight_tap_fires_on_first_recovery_frame()
	_verify_unequipped_control_keeps_recovery()
	_verify_flight_hold_fires_once_and_needs_fresh_press()
	_verify_chain_dash_carries_press_to_last_recovery()
	_verify_recovery_press_fires_same_frame()
	_verify_idle_press_is_not_carried_into_dash()
	_verify_flight_without_recovery_drops_press()
	_verify_short_gauge_drops_press()
	_expect(
		_completed_legs == EXPECTED_LEGS,
		"레그가 중간에 끊겼다 (완료 %d / %d)" % [_completed_legs, EXPECTED_LEGS]
	)
	if _failures.is_empty():
		print("smasher_recovery_dash_press_buffer_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_flight_tap_fires_on_first_recovery_frame() -> void:
	var flight_frames: int = int(SmasherDashState.DASH_BASE_DURATION_FRAMES)
	# 비행 초반, 중반, 마지막 프레임(감속으로 거의 멈춰 보이는 구간). 마지막 프레임은 컨트롤러가
	# 경신보 입력을 활주 갱신보다 먼저 보므로, 같은 프레임 뒤쪽에서 후딜이 서는 경계다.
	for tap_offset: int in [1, floori(flight_frames * 0.5), flight_frames - 1]:
		var label := "비행 %d프레임째 W" % tap_offset
		var rig := _new_rig()
		var start_frame := _start_dash(rig)
		var flight_end := _fly(rig, start_frame, [tap_offset, tap_offset + 1])
		_expect(
			flight_end - start_frame + 1 == flight_frames,
			"픽스처 무효(%s): 기본 활주 비행이 %d프레임이 아니다 (%d)" % [label, flight_frames, flight_end - start_frame + 1]
		)
		_expect(bool(rig.dash_state.is_recovering()), "픽스처 무효(%s): 비행 뒤 후딜이 서지 않았다" % label)
		_expect(rig.activation_frames.is_empty(), "%s: 비행 중에는 경신보가 먼저 터지면 안 된다 %s" % [label, str(rig.activation_frames)])
		var delay_stops_before: int = int(rig.audio.dash_delay_stop_calls)
		_step(rig)
		_expect(
			_frames_are(rig.activation_frames, [flight_end + 1]),
			"%s: 후딜 첫 프레임(%d)에 경신보가 한 번 터져야 한다 %s" % [label, flight_end + 1, str(rig.activation_frames)]
		)
		_expect(not bool(rig.dash_state.is_recovering()), "%s: 경신보가 후딜을 지워야 한다" % label)
		_expect(int(rig.audio.dash_delay_play_calls) == 1, "%s: 픽스처 무효: 후딜 소리가 한 번 시작돼야 한다 (%d)" % [label, int(rig.audio.dash_delay_play_calls)])
		_expect(int(rig.audio.dash_delay_stop_calls) > delay_stops_before, "%s: 경신보가 발동 프레임에 후딜 소리를 꺼야 한다" % label)
		_expect(
			_frames_are(rig.recovering_after_frames, [flight_end]),
			"%s: 후딜은 비행이 끝난 한 프레임만 남아야 한다 %s" % [label, str(rig.recovering_after_frames)]
		)
		_expect(is_equal_approx(rig.gauge, START_GAUGE - RECOVERY_COST), "%s: 기력 120 을 한 번 써야 한다 (%.1f)" % [label, rig.gauge])
		_expect(bool(rig.recovery_state.is_boost_active()), "%s: 이동속도 가속이 켜져야 한다" % label)
		_expect(_cooldown_remaining(rig) > 0.0, "%s: 경신보 쿨타임이 걸려야 한다" % label)
		_expect(int(rig.audio.recovery_calls) == 1, "%s: 경신보 효과음이 한 번 나야 한다 (%d)" % [label, int(rig.audio.recovery_calls)])
		# 후딜이 남아 있었다면 막혔을 프레임에 곧바로 다시 활주가 선다(대조군 레그와 짝).
		_step(rig, {"down": true, "right": true})
		_expect(bool(rig.dash_state.is_active()), "%s: 경신보 직후 다시 활주할 수 있어야 한다" % label)
		for _i in range(40):
			_step(rig)
		_expect(rig.activation_frames.size() == 1, "%s: 한 번 누른 W 로 두 번 터지면 안 된다 %s" % [label, str(rig.activation_frames)])
	_completed_legs += 1


func _verify_unequipped_control_keeps_recovery() -> void:
	# 대조군: 같은 입력이라도 경신보가 없으면 후딜이 남아 곧바로 다시 활주할 수 없다. 위 레그의
	# "후딜 한 프레임, 즉시 재활주" 단언이 실제로 경신보 효과를 재는지 확인한다.
	var rig := _new_rig(false)
	var start_frame := _start_dash(rig)
	var flight_end := _fly(rig, start_frame, [7, 8])
	_step(rig)
	_step(rig, {"down": true, "right": true})
	_expect(rig.activation_frames.is_empty(), "대조군: 경신보 미장착이면 발동하면 안 된다 %s" % str(rig.activation_frames))
	_expect(bool(rig.dash_state.is_recovering()), "대조군: 경신보가 없으면 후딜이 남아 있어야 한다")
	_expect(not bool(rig.dash_state.is_active()), "대조군: 후딜 중에는 새 활주가 서면 안 된다")
	_expect(
		_frames_are(rig.recovering_after_frames, [flight_end, flight_end + 1, flight_end + 2]),
		"대조군: 후딜이 비행 뒤 매 프레임 이어져야 한다 %s" % str(rig.recovering_after_frames)
	)
	_expect(is_equal_approx(rig.gauge, START_GAUGE), "대조군: 기력이 줄면 안 된다 (%.1f)" % rig.gauge)
	_completed_legs += 1


func _verify_flight_hold_fires_once_and_needs_fresh_press() -> void:
	var rig := _new_rig(true, 3)
	var start_frame := _start_dash(rig)
	var flight_end := _fly(rig, start_frame, [], true)
	_step(rig, {"up": true})
	_expect(
		_frames_are(rig.activation_frames, [flight_end + 1]),
		"누른 채 후딜에 들어가도 후딜 첫 프레임에 한 번 터져야 한다 %s" % str(rig.activation_frames)
	)
	# 쿨타임과 기력을 되돌려, 다시 안 터지는 이유가 쿨타임이 아니라 "새로 누르지 않았음"이게 한다.
	rig.skill_state.reset_slot_cooldown("recovery")
	rig.gauge = START_GAUGE
	for _i in range(3):
		_step(rig, {"up": true})
	var second_start := _start_dash(rig, true, true)
	_fly(rig, second_start, [], true)
	for _i in range(20):
		_step(rig, {"up": true})
	_expect(rig.activation_frames.size() == 1, "누른 채 둔 W 가 다음 활주 후딜에서 다시 터지면 안 된다 %s" % str(rig.activation_frames))
	_expect(bool(rig.dash_state.is_recovering()), "픽스처 무효: 두 번째 활주 후딜이 남아 있어야 한다")
	_step(rig)
	var press_frame: int = rig.frame
	_step(rig, {"up": true})
	_expect(
		_frames_are(rig.activation_frames, [flight_end + 1, press_frame]),
		"뗐다가 새로 누르면 후딜 중 바로 터져야 한다 %s" % str(rig.activation_frames)
	)
	_completed_legs += 1


func _verify_chain_dash_carries_press_to_last_recovery() -> void:
	var rig := _new_rig(true, 3)
	var start_frame := _start_dash(rig)
	var chain_offset: int = int(SmasherDashState.CONSECUTIVE_DASH_START_DELAY_FRAMES)
	var guard := 0
	while bool(rig.dash_state.is_active()) and guard < MAX_PHASE_FRAMES:
		var offset: int = rig.frame - start_frame
		if offset == chain_offset:
			_step(rig, {"down": true, "right": true})
		else:
			_step(rig, {"up": offset == 3})
		guard += 1
	var flight_end: int = rig.frame - 1
	var min_chained_flight: int = chain_offset + int(SmasherDashState.DASH_BASE_DURATION_FRAMES)
	_expect(
		flight_end - start_frame + 1 >= min_chained_flight,
		"픽스처 무효: 연쇄 활주가 서지 않았다 (비행 %d프레임)" % (flight_end - start_frame + 1)
	)
	_expect(rig.activation_frames.is_empty(), "연쇄 비행 중에는 터지면 안 된다 %s" % str(rig.activation_frames))
	_step(rig)
	_expect(
		_frames_are(rig.activation_frames, [flight_end + 1]),
		"첫 활주 중 누른 W 는 마지막 활주 후딜 첫 프레임에 터져야 한다 %s" % str(rig.activation_frames)
	)
	_expect(not bool(rig.dash_state.is_recovering()), "연쇄 활주 뒤 후딜도 경신보가 지워야 한다")
	_completed_legs += 1


func _verify_recovery_press_fires_same_frame() -> void:
	var rig := _new_rig()
	var start_frame := _start_dash(rig)
	_fly(rig, start_frame)
	for _i in range(5):
		_step(rig)
	_expect(rig.activation_frames.is_empty(), "W 없이 후딜에 들어가면 터지면 안 된다 %s" % str(rig.activation_frames))
	_expect(bool(rig.dash_state.is_recovering()), "픽스처 무효: 후딜 중이어야 한다")
	var press_frame: int = rig.frame
	_step(rig, {"up": true})
	_expect(
		_frames_are(rig.activation_frames, [press_frame]),
		"후딜 중 누른 W 는 그 프레임에 바로 터져야 한다 %s" % str(rig.activation_frames)
	)
	_expect(not bool(rig.dash_state.is_recovering()), "후딜 중 발동도 후딜을 지워야 한다")
	_completed_legs += 1


func _verify_idle_press_is_not_carried_into_dash() -> void:
	# (a) 활주 전에 톡 친 W.
	var tapped := _new_rig()
	_step(tapped, {"up": true})
	_step(tapped)
	var tapped_start := _start_dash(tapped)
	_fly(tapped, tapped_start)
	for _i in range(10):
		_step(tapped)
	_expect(tapped.activation_frames.is_empty(), "활주 전에 톡 친 W 가 다음 후딜로 넘어가면 안 된다 %s" % str(tapped.activation_frames))
	_expect(bool(tapped.dash_state.is_recovering()), "픽스처 무효: 후딜이 남아 있어야 한다(톡)")
	# (b) 활주 전부터 누른 채인 W(한령탄 충전 등). 새로 누르지 않았으니 후딜을 지우지 않는다.
	var held := _new_rig()
	_step(held, {"up": true})
	_step(held, {"up": true})
	var held_start := _start_dash(held, false, true)
	_fly(held, held_start, [], true)
	for _i in range(10):
		_step(held, {"up": true})
	_expect(held.activation_frames.is_empty(), "활주 전부터 누른 채인 W 로 후딜이 지워지면 안 된다 %s" % str(held.activation_frames))
	_expect(bool(held.dash_state.is_recovering()), "픽스처 무효: 후딜이 남아 있어야 한다(누름)")
	_completed_legs += 1


func _verify_flight_without_recovery_drops_press() -> void:
	var rig := _new_rig(true, 3)
	# 신화 센서 자동 활주와 같은 후딜 생략 활주(skip_recovery).
	_expect(
		bool(rig.dash_state.start(-1.0, false, null, null, true, true)),
		"픽스처 무효: 후딜 생략 활주가 서지 않았다"
	)
	var skip_start: int = rig.frame
	_fly(rig, skip_start, [3, 4])
	_expect(not bool(rig.dash_state.is_recovering()), "픽스처 무효: 후딜 생략 활주는 후딜 없이 끝나야 한다")
	for _i in range(5):
		_step(rig)
	_expect(rig.activation_frames.is_empty(), "후딜이 없으면 터지면 안 된다 %s" % str(rig.activation_frames))
	var next_start := _start_dash(rig)
	_fly(rig, next_start)
	for _i in range(10):
		_step(rig)
	_expect(rig.activation_frames.is_empty(), "후딜 없이 끝난 비행의 예약이 다음 활주 후딜로 새면 안 된다 %s" % str(rig.activation_frames))
	_expect(bool(rig.dash_state.is_recovering()), "픽스처 무효: 다음 활주 후딜이 남아 있어야 한다")
	_completed_legs += 1


func _verify_short_gauge_drops_press() -> void:
	var rig := _new_rig()
	rig.gauge = RECOVERY_COST - 20.0
	var start_frame := _start_dash(rig)
	_fly(rig, start_frame, [6, 7])
	_step(rig)
	_expect(rig.activation_frames.is_empty(), "기력이 모자라면 후딜 첫 프레임에 터지면 안 된다 %s" % str(rig.activation_frames))
	_expect(bool(rig.dash_state.is_recovering()), "픽스처 무효: 기력 부족이면 후딜이 남아 있어야 한다")
	# 후딜 중 기력이 차도(공 받아치기 등) 버린 예약이 저절로 터지지 않는다.
	rig.gauge = START_GAUGE
	for _i in range(5):
		_step(rig)
	_expect(rig.activation_frames.is_empty(), "버린 예약이 기력이 찬 뒤 저절로 터지면 안 된다 %s" % str(rig.activation_frames))
	var press_frame: int = rig.frame
	_step(rig, {"up": true})
	_expect(
		_frames_are(rig.activation_frames, [press_frame]),
		"기력이 찬 뒤 새로 누르면 그 프레임에 터져야 한다 %s" % str(rig.activation_frames)
	)
	_completed_legs += 1


func _new_rig(equip_recovery: bool = true, max_tokens: int = 1) -> Rig:
	var rig := Rig.new()
	rig.controller = SmasherPlayerController.new()
	rig.reader = FakeInputReader.new()
	rig.audio = FakeAudio.new()
	rig.skill_config = SmasherSkillConfig.new()
	if equip_recovery:
		_expect(bool(rig.skill_config.unlock_and_equip_skill("recovery")), "픽스처 무효: 경신보를 장착하지 못했다")
	rig.skill_state = SmasherSkillState.new()
	rig.dash_state = SmasherDashState.new()
	rig.dash_state.reset_full(max_tokens)
	rig.recovery_state = _recovery_script.new()
	rig.gauge = START_GAUGE
	rig.deps = {
		"input_reader": rig.reader,
		"skill_config": rig.skill_config,
		"skill_state": rig.skill_state,
		"dash_state": rig.dash_state,
		"smasher_recovery_state": rig.recovery_state,
		"audio": rig.audio,
	}
	return rig


func _start_dash(rig: Rig, to_right: bool = false, hold_up: bool = false) -> int:
	var start_frame: int = rig.frame
	_step(rig, {"down": true, "left": not to_right, "right": to_right, "up": hold_up})
	_expect(bool(rig.dash_state.is_active()), "픽스처 무효: S+방향으로 활주가 서지 않았다 (frame %d)" % start_frame)
	return start_frame


# 비행이 끝날 때까지 돌린다. up_offsets 는 활주 시작 프레임 기준으로 W 를 누르고 있을 오프셋이다.
# 반환값은 비행이 끝나 후딜이 선 프레임이다.
func _fly(rig: Rig, start_frame: int, up_offsets: Array = [], hold_up: bool = false) -> int:
	var guard := 0
	while bool(rig.dash_state.is_active()) and guard < MAX_PHASE_FRAMES:
		var offset: int = rig.frame - start_frame
		_step(rig, {"up": hold_up or up_offsets.has(offset)})
		guard += 1
	_expect(not bool(rig.dash_state.is_active()), "픽스처 무효: 활주 비행이 끝나지 않았다")
	return rig.frame - 1


func _step(rig: Rig, keys: Dictionary = {}) -> Dictionary:
	rig.reader.set("snapshot", _snapshot(keys))
	var result: Dictionary = rig.controller.update(
		DELTA,
		rig.frame,
		rig.player_pos,
		rig.player_speed,
		_config(rig.gauge),
		rig.deps
	)
	var next_pos: Variant = result.get("player_pos", rig.player_pos)
	if next_pos is Vector2:
		rig.player_pos = next_pos
	rig.player_speed = float(result.get("player_speed", rig.player_speed))
	rig.gauge = float(result.get("special_gauge", rig.gauge))
	if str(result.get("activated_skill", "")) == "recovery":
		rig.activation_frames.append(rig.frame)
	if bool(rig.dash_state.is_recovering()):
		rig.recovering_after_frames.append(rig.frame)
	rig.frame += 1
	return result


func _snapshot(keys: Dictionary) -> Dictionary:
	var left: bool = bool(keys.get("left", false))
	var right: bool = bool(keys.get("right", false))
	var direction := 0.0
	if left != right:
		direction = -1.0 if left else 1.0
	return {
		"left_pressed": left,
		"right_pressed": right,
		"down_pressed": bool(keys.get("down", false)),
		"up_pressed": bool(keys.get("up", false)),
		"action_pressed": false,
		"direction": direction,
	}


func _config(gauge: float) -> Dictionary:
	return {
		"special_gauge": gauge,
		"gauge_max": 500.0,
		"width": 760.0,
		"play_left": 0.0,
		"play_right": 760.0,
		"paddle_width": 155.0,
		"paddle_height": 50.0,
		"horizontal_input_locked": false,
		"player_skill_input_locked": false,
	}


func _cooldown_remaining(rig: Rig) -> float:
	return float(rig.skill_state.get_configured_cooldown_remaining("recovery", Time.get_ticks_msec(), rig.skill_config))


func _frames_are(actual: Array[int], expected: Array) -> bool:
	if actual.size() != expected.size():
		return false
	for index in range(actual.size()):
		if actual[index] != int(expected[index]):
			return false
	return true


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

extends RefCounted

# HUD 큰 구슬(기력·플레이어 활주·보스 오브) 범퍼 접촉의 "물리적 눌림" 소유자.
#
# 공이 접촉 프레임에 즉시 반사되지 않고, 접촉점에서 법선 반대 방향으로 가라앉았다가
# (sink) 잠깐 머문 뒤(hold) 튀어나온다(spring). 그동안 공은 owned-ball skip 계약
# (skip_ball_motion_step, 허공환영 차지·연습모드 홀드와 같은 채널)으로 소유되며,
# 반사 속도(+30%·상한·A9 탈출 보정 적용 완료값)는 접촉 시점에 확정돼 여기 보관됐다가
# 방출 프레임에 그대로 실린다. 페이로드·오디오·히트 펄스는 접촉 프레임 그대로다.
#
# 표시≠물리 계약: 눌림 깊이는 실제 ball_pos 로 실린다(렌더 오프셋이 아니다).
# 방출 프레임 ball_pos 는 접촉점과 정확히 같고, 그 프레임부터 일반 step_motion 이 돈다.
#
# 시각 소비자(hud_orb_dent_fx_host)는 get_visual_snapshot() 만 읽는다. 구슬 찌그러짐의
# 뒤울림(release 뒤 잔진동)은 호스트 자기 시계라 여기엔 없다.

const DWELL_TOTAL_FRAMES := 8.0
const SINK_END_FRAME := 3.0
const HOLD_END_FRAME := 4.0
const MAX_DEPTH_PX := 12.0
const BIG_ORB_IDS: Array[String] = ["player_gauge", "player_dash", "boss_orb"]

const PHASE_NONE := "none"
const PHASE_SINK := "sink"
const PHASE_HOLD := "hold"
const PHASE_SPRING := "spring"

var _active := false
var _obstacle_id := ""
var _contact_pos := Vector2.ZERO
var _normal := Vector2.UP
var _exit_velocity := Vector2.ZERO
var _elapsed_frames := 0.0
var _serial := 0
var _released_serial := 0
# 마지막 방출의 정체(연출 소유자가 방출 프레임 뒤에도 읽는다). reset() 이 지운다.
var _last_release: Dictionary = {}


static func is_big_orb(obstacle_id: String) -> bool:
	return obstacle_id in BIG_ORB_IDS


func is_active() -> bool:
	return _active


func get_serial() -> int:
	return _serial


func get_exit_velocity() -> Vector2:
	return _exit_velocity


func begin(obstacle_id: String, contact_pos: Vector2, normal: Vector2, exit_velocity: Vector2) -> void:
	_active = true
	_obstacle_id = obstacle_id
	_contact_pos = contact_pos
	_normal = normal.normalized() if normal.length_squared() > 0.0001 else Vector2.UP
	_exit_velocity = exit_velocity
	_elapsed_frames = 0.0
	_serial += 1


func reset() -> void:
	_active = false
	_obstacle_id = ""
	_elapsed_frames = 0.0
	_exit_velocity = Vector2.ZERO


# 라운드/서브/취소 정리: 방출 정보까지 지워 다음 라운드에 뒤울림이 새지 않게 한다.
func clear_release_history() -> void:
	_last_release = {}


func get_last_release() -> Dictionary:
	return _last_release


# 프레임마다 skip 조기 반환 앞에서 호출된다. 소유 중이면 위치·정지·skip 을 돌려주고,
# 방출 프레임에는 접촉점·반사 속도·skip 해제를 돌려준 뒤 비활성이 된다.
func apply_dwell_ball_motion(fps_scale: float) -> Dictionary:
	if not _active:
		return {}
	_elapsed_frames += maxf(0.0, fps_scale)
	if _elapsed_frames >= DWELL_TOTAL_FRAMES:
		var exit_velocity := _exit_velocity
		var contact := _contact_pos
		_released_serial = _serial
		_last_release = {
			"obstacle_id": _obstacle_id,
			"normal": _normal,
			"contact_pos": _contact_pos,
			"serial": _serial,
		}
		reset()
		return {
			"ball_pos": contact,
			"ball_vel": exit_velocity,
			"skip_ball_motion_step": false,
		}
	return {
		"ball_pos": _contact_pos - _normal * get_depth_px(_elapsed_frames),
		"ball_vel": Vector2.ZERO,
		"skip_ball_motion_step": true,
	}


static func get_depth_px(elapsed_frames: float) -> float:
	var t := clampf(elapsed_frames, 0.0, DWELL_TOTAL_FRAMES)
	if t <= SINK_END_FRAME:
		# 가라앉기: ease-out(빠르게 들어가 느려짐).
		var u := t / SINK_END_FRAME
		return MAX_DEPTH_PX * (1.0 - (1.0 - u) * (1.0 - u))
	if t <= HOLD_END_FRAME:
		return MAX_DEPTH_PX
	# 튀어나오기: ease-in-out.
	var v := (t - HOLD_END_FRAME) / (DWELL_TOTAL_FRAMES - HOLD_END_FRAME)
	var s := v * v * (3.0 - 2.0 * v)
	return MAX_DEPTH_PX * (1.0 - s)


static func get_phase_for(elapsed_frames: float) -> String:
	if elapsed_frames <= SINK_END_FRAME:
		return PHASE_SINK
	if elapsed_frames <= HOLD_END_FRAME:
		return PHASE_HOLD
	return PHASE_SPRING


func get_visual_snapshot() -> Dictionary:
	if not _active:
		return {}
	var depth := get_depth_px(_elapsed_frames)
	return {
		"active": true,
		"obstacle_id": _obstacle_id,
		"contact_pos": _contact_pos,
		"normal": _normal,
		"depth_px": depth,
		"depth_ratio": depth / MAX_DEPTH_PX,
		"elapsed_frames": _elapsed_frames,
		"progress": clampf(_elapsed_frames / DWELL_TOTAL_FRAMES, 0.0, 1.0),
		"phase": get_phase_for(_elapsed_frames),
		"serial": _serial,
		"ball_pos": _contact_pos - _normal * depth,
	}


# 방출 직후 한 번만 true 를 돌려준다(스플래시 one-shot 게이트용).
func consume_release(serial_seen: int) -> bool:
	return _released_serial > serial_seen

extends RefCounted

# HUD 구슬 범퍼 접촉의 "물리적 눌림" 소유자 — 큰 구슬 3종(기력·플레이어 활주·보스 오브)과
# 초식구슬 5종(스프링).
#
# 공이 접촉 프레임에 즉시 반사되지 않고, 접촉점에서 법선 반대 방향으로 가라앉았다가
# (sink) 잠깐 머문 뒤(hold) 튀어나온다(spring). 그동안 공은 owned-ball skip 계약
# (skip_ball_motion_step, 허공환영 차지·연습모드 홀드와 같은 채널)으로 소유되며,
# 반사 속도(+30%·상한·A9 탈출 보정 적용 완료값)는 접촉 시점에 확정돼 여기 보관됐다가
# 방출 프레임에 그대로 실린다. 페이로드·오디오·히트 펄스는 접촉 프레임 그대로다.
#
# 초식구슬(사용자 결정 2026-09-16): 눌림은 얕고 짧은 스프링 프로필(6px·6f)이고, 방출
# 방향은 물리 반사가 아니라 "전장 중앙 쪽 대각선 위"로 고정된다 — 구슬 군집 하단
# (특히 맨 오른쪽 초식구슬)에 맞은 공이 아래로 떨어져 실점하던 경우를 없앤다. 그 발사
# 방향이 구슬 안쪽을 향하면(아래에서 올려친 공) 물리 반사를 유지한다(터널링 방지).
#
# 표시≠물리 계약: 눌림 깊이는 실제 ball_pos 로 실린다(렌더 오프셋이 아니다).
# 방출 프레임 ball_pos 는 접촉점과 정확히 같고, 그 프레임부터 일반 step_motion 이 돈다.
#
# 시각 소비자(hud_orb_dent_fx_host)는 get_visual_snapshot() 만 읽는다. 구슬 찌그러짐의
# 뒤울림(release 뒤 잔진동)은 호스트 자기 시계라 여기엔 없다.

const DWELL_TOTAL_FRAMES := 8.0
const SINK_END_FRAME := 3.0
const HOLD_END_FRAME := 4.0
# 눌림 깊이(사용자 결정 2026-09-16: 시각적 눌림 2배 → 12→24, 초식 6→12).
const MAX_DEPTH_PX := 24.0
const BIG_ORB_IDS: Array[String] = ["player_gauge", "player_dash", "boss_orb"]

const SKILL_ORB_ID_PREFIX := "skill_orb_"
const SKILL_ORB_TOTAL_FRAMES := 6.0
const SKILL_ORB_SINK_END_FRAME := 2.0
const SKILL_ORB_HOLD_END_FRAME := 3.0
const SKILL_ORB_MAX_DEPTH_PX := 12.0
# 플레이어 쪽 큰 구슬(기력·활주): 물리 반사가 아래(실점 방향)로 향하면 초식구슬처럼 전장
# 중앙 쪽 대각선 위로 바꾼다(사용자 결정 2026-09-16). 위/옆으로 나가는 반사는 그대로.
const PLAYER_BIG_ORB_IDS: Array[String] = ["player_gauge", "player_dash"]
# 초식구슬 스프링 발사: 전장 중앙 쪽 대각선 위. 접촉이 구슬 위쪽이면 더 가파르게,
# 아래쪽이면 더 완만하게(45° ± 10°). 발사 방향이 구슬 안쪽을 향하면 물리 반사 유지.
const SKILL_ORB_LAUNCH_ELEVATION_DEG := 45.0
const SKILL_ORB_LAUNCH_ELEVATION_SWING_DEG := 10.0
const SKILL_ORB_LAUNCH_MIN_OUTWARD_DOT := 0.15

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
var _obstacle_center := Vector2.ZERO
var _obstacle_radius := 0.0
var _total_frames := DWELL_TOTAL_FRAMES
var _sink_end_frame := SINK_END_FRAME
var _hold_end_frame := HOLD_END_FRAME
var _max_depth_px := MAX_DEPTH_PX
# 마지막 방출의 정체(연출 소유자가 방출 프레임 뒤에도 읽는다). reset() 이 지운다.
var _last_release: Dictionary = {}


static func is_big_orb(obstacle_id: String) -> bool:
	return obstacle_id in BIG_ORB_IDS


static func is_skill_orb(obstacle_id: String) -> bool:
	return obstacle_id.begins_with(SKILL_ORB_ID_PREFIX)


# 눌림을 타는 장애물: 큰 구슬 3종 + 초식구슬. 아이템 슬롯·보스 카드·트레이 캡은 즉시 반사.
static func is_dwell_target(obstacle_id: String) -> bool:
	return is_big_orb(obstacle_id) or is_skill_orb(obstacle_id)


static func is_player_big_orb(obstacle_id: String) -> bool:
	return obstacle_id in PLAYER_BIG_ORB_IDS


# 플레이어 쪽 큰 구슬 상승 반사: 반사가 아래로 향할 때만 스프링 발사(중앙 쪽 대각선 위)로 대체.
# 발사가 구슬 안쪽을 향하면(아래에서 올려친 공) 물리 반사 유지. 속력(+30% 반영값) 보존.
static func compute_player_orb_updraft(reflected: Vector2, normal: Vector2, obstacle_center: Vector2, field_width: float) -> Vector2:
	if reflected.y <= 0.0:
		return reflected
	return compute_skill_orb_launch(reflected, normal, obstacle_center, field_width)


# 초식구슬 스프링 발사 속도. reflected 는 A9 탈출 보정까지 끝난 물리 반사 속도(속력 보존).
# side: 구슬이 전장 왼쪽 절반이면 +1(오른쪽 위로), 오른쪽 절반이면 -1(왼쪽 위로).
static func compute_skill_orb_launch(reflected: Vector2, normal: Vector2, obstacle_center: Vector2, field_width: float) -> Vector2:
	var speed := reflected.length()
	if speed <= 0.0001:
		return reflected
	var side := 1.0 if obstacle_center.x <= field_width * 0.5 else -1.0
	var unit_normal := normal.normalized() if normal.length_squared() > 0.0001 else Vector2.UP
	# 캔버스 y-down: normal.y < 0 = 구슬 위쪽 접촉 → 더 가파르게.
	var elevation := deg_to_rad(SKILL_ORB_LAUNCH_ELEVATION_DEG - SKILL_ORB_LAUNCH_ELEVATION_SWING_DEG * clampf(unit_normal.y, -1.0, 1.0))
	var launch := Vector2(side * cos(elevation), -sin(elevation))
	if launch.dot(unit_normal) < SKILL_ORB_LAUNCH_MIN_OUTWARD_DOT:
		return reflected
	return launch * speed


func is_active() -> bool:
	return _active


func get_serial() -> int:
	return _serial


func get_exit_velocity() -> Vector2:
	return _exit_velocity


func get_max_depth_px() -> float:
	return _max_depth_px


func get_total_frames() -> float:
	return _total_frames


func begin(obstacle_id: String, contact_pos: Vector2, normal: Vector2, exit_velocity: Vector2, obstacle_center: Vector2 = Vector2.INF, obstacle_radius: float = 0.0) -> void:
	_active = true
	_obstacle_id = obstacle_id
	_contact_pos = contact_pos
	_normal = normal.normalized() if normal.length_squared() > 0.0001 else Vector2.UP
	_exit_velocity = exit_velocity
	_elapsed_frames = 0.0
	_serial += 1
	_obstacle_center = obstacle_center
	_obstacle_radius = maxf(0.0, obstacle_radius)
	if is_skill_orb(obstacle_id):
		_total_frames = SKILL_ORB_TOTAL_FRAMES
		_sink_end_frame = SKILL_ORB_SINK_END_FRAME
		_hold_end_frame = SKILL_ORB_HOLD_END_FRAME
		_max_depth_px = SKILL_ORB_MAX_DEPTH_PX
	else:
		_total_frames = DWELL_TOTAL_FRAMES
		_sink_end_frame = SINK_END_FRAME
		_hold_end_frame = HOLD_END_FRAME
		_max_depth_px = MAX_DEPTH_PX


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
	if _elapsed_frames >= _total_frames:
		var exit_velocity := _exit_velocity
		var contact := _contact_pos
		_released_serial = _serial
		_last_release = {
			"obstacle_id": _obstacle_id,
			"normal": _normal,
			"contact_pos": _contact_pos,
			"serial": _serial,
			"obstacle_center": _obstacle_center,
			"obstacle_radius": _obstacle_radius,
			"max_depth_px": _max_depth_px,
		}
		reset()
		return {
			"ball_pos": contact,
			"ball_vel": exit_velocity,
			"skip_ball_motion_step": false,
		}
	return {
		"ball_pos": _contact_pos - _normal * get_current_depth_px(),
		"ball_vel": Vector2.ZERO,
		"skip_ball_motion_step": true,
	}


func get_current_depth_px() -> float:
	return get_depth_px_for_profile(_elapsed_frames, _max_depth_px, _total_frames, _sink_end_frame, _hold_end_frame)


# 큰 구슬 기본 프로필(12px·8f) — 기존 씰·연출 계약 유지.
static func get_depth_px(elapsed_frames: float) -> float:
	return get_depth_px_for_profile(elapsed_frames, MAX_DEPTH_PX, DWELL_TOTAL_FRAMES, SINK_END_FRAME, HOLD_END_FRAME)


static func get_depth_px_for_profile(elapsed_frames: float, max_depth: float, total_frames: float, sink_end: float, hold_end: float) -> float:
	var t := clampf(elapsed_frames, 0.0, total_frames)
	if t <= sink_end:
		# 가라앉기: ease-out(빠르게 들어가 느려짐).
		var u := t / maxf(0.0001, sink_end)
		return max_depth * (1.0 - (1.0 - u) * (1.0 - u))
	if t <= hold_end:
		return max_depth
	# 튀어나오기: ease-in-out.
	var v := (t - hold_end) / maxf(0.0001, total_frames - hold_end)
	var s := v * v * (3.0 - 2.0 * v)
	return max_depth * (1.0 - s)


static func get_phase_for(elapsed_frames: float, sink_end: float = SINK_END_FRAME, hold_end: float = HOLD_END_FRAME) -> String:
	if elapsed_frames <= sink_end:
		return PHASE_SINK
	if elapsed_frames <= hold_end:
		return PHASE_HOLD
	return PHASE_SPRING


func get_visual_snapshot() -> Dictionary:
	if not _active:
		return {}
	var depth := get_current_depth_px()
	return {
		"active": true,
		"obstacle_id": _obstacle_id,
		"contact_pos": _contact_pos,
		"normal": _normal,
		"depth_px": depth,
		"depth_ratio": depth / maxf(0.0001, _max_depth_px),
		"max_depth_px": _max_depth_px,
		"elapsed_frames": _elapsed_frames,
		"progress": clampf(_elapsed_frames / _total_frames, 0.0, 1.0),
		"phase": get_phase_for(_elapsed_frames, _sink_end_frame, _hold_end_frame),
		"serial": _serial,
		"ball_pos": _contact_pos - _normal * depth,
		"obstacle_center": _obstacle_center,
		"obstacle_radius": _obstacle_radius,
	}


# 방출 직후 한 번만 true 를 돌려준다(스플래시 one-shot 게이트용).
func consume_release(serial_seen: int) -> bool:
	return _released_serial > serial_seen

extends RefCounted

# 경로 보너스 움직임 (사용자 2026-10-07). 경로의 보너스(금화·무혼·불씨·아이템 꾸러미·오색 영기 구슬)는
# 1) 모든 경로에서 제자리에 살랑인다("제자리에서 흔들리는거 이쁜데 이걸 기본으로"). 바람이 없으면 좌우 대칭이고
#    보너스마다 박자가 다르다. 직선 통로(발사 지점 -> 노드) 가까운 보너스는 통로 여유만큼만 흔들린다.
# 2) 바람이 불면 바람 쪽으로 기우는 흔들림(돌풍 물결은 바람 방향으로 220 px/s, 바람 파티클 흐름 120~300 px/s 와 맞춤)이
#    얹히고, 보너스 전체가 바람에 밀려 계속 움직인다("바람불면 아예 전체적으로 계속 이동", "벽에 부딪히면 다시 반사").
#    바람은 일정한 가속도처럼 민다: 자리에서 멈춘 채 시작해 바람 쪽 벽으로 점점 빨라지고, 벽에서 탄성 반사로 튕겨 나와
#    바람을 거슬러 느려지다 자기 자리에서 멈추고 다시 밀린다. 위치는 자리·벽·시간의 닫힌 식이라 상태 적분이 없다.
# 이 모듈은 시계·켜짐/꺼짐 감쇠와 움직임 식만 소유한다. 자리(seat)는 경로 픽업 상태가 그대로 가지고(배치 검증·저장 좌표),
# 움직인 위치는 픽업 상태가 공 접촉·그리기·자석 비행 출발점에 같은 값으로 넘긴다(보이는 자리 = 맞는 자리).
# 게임플레이 RNG 를 읽지도 쓰지도 않는다(보너스마다 다른 박자는 픽업 id 해시에서 파생).

const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

# 기본 살랑임(바람 없음): 폭 8 px(좌우 최대 0.65배 = 5.2 px), 주기 2.7~3.3 s(보너스마다 다름), 박자는 보너스마다 전부 다르다.
const CALM_AMPLITUDE_PX := 8.0
const CALM_PERIOD_SEC := 3.0
const CALM_PERIOD_SPREAD := 0.2
# 바람 흔들림: 세기별 바람 쪽 기울기 폭(px)과 한 번 흔들리는 주기(s).
const AMPLITUDE_PX_BY_LEVEL: Array[float] = [0.0, 6.0, 10.0, 14.0]
const PERIOD_SEC_BY_LEVEL: Array[float] = [0.0, 2.8, 2.5, 2.2]
const GUST_TRAVEL_PX_PER_SEC := 220.0
# 바람 밀림 가속도(px/s², 세기별). 처음 4초에 약 80/128/192 px 밀리고, 가장 먼 자리에서 출발한 보너스도 벽에 닿는 순간
# 초당 150~240 px 안쪽이다(경로 공 411 px/s): 보고 쏘면 맞힐 수 있다.
const DRIFT_ACCEL_PX_PER_SEC2_BY_LEVEL: Array[float] = [0.0, 10.0, 16.0, 24.0]
# 흔들림 식 = 폭 × (LEAN + SWING·sin θ + FLUTTER·sin(2θ+FLUTTER_PHASE)). 바람은 LEAN 0.35 만큼 바람 쪽으로 밀린 자리를
# 중심으로 약 -0.27 ~ 0.88, 기본 살랑임은 LEAN 0 이라 좌우 대칭(최대 0.65).
const LEAN := 0.35
const SWING := 0.55
const FLUTTER := 0.10
const FLUTTER_PHASE := 0.6
# 세로로는 폭의 18% 만큼 살랑인다(2배 박자). 바람 흔들림 변위 상한 = 폭 × √(1 + 0.18²) < 폭 × 1.02.
const BOB_RATIO := 0.18
const MAX_DISPLACEMENT_RATIO := 1.02
# 바람 흔들림은 보너스마다 박자를 조금씩 어긋나게(±0.35 rad): 돌풍 물결의 이동이 훨씬 커서 흐름 방향은 그대로 읽힌다.
const PHASE_JITTER := 0.35
# 경로에 들어서면 0.8 s 에 걸쳐 움직임이 차오르고, 꺼지면 같은 시간에 걸쳐 자리로 돌아간다. 바람이 바뀌면 지금 밀림을
# 자리로 되돌린 뒤 새 바람이 자리에서 다시 민다(실제 경로에서는 진입 때 굴린 바람이 끝까지 그대로다).
const RAMP_SEC := 0.8

var _clock_sec := 0.0
var _calm_envelope := 0.0
var _wind_envelope := 0.0
var _drift_sec := 0.0
var _direction := 0
var _level := 0
var _enabled := false
var _windy := false
var _width := PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH


func reset() -> void:
	_clock_sec = 0.0
	_calm_envelope = 0.0
	_wind_envelope = 0.0
	_drift_sec = 0.0
	_direction = 0
	_level = 0
	_enabled = false
	_windy = false
	_width = PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH


# 경로 틱마다 흐름이 부른다. wind_model = 서브 런타임의 지금 바람(경로 진입 때 굴린 값, 이어하기는 저장값).
# enabled = 실제 전투 소유자(또는 디버그 덮어쓰기)일 때만 참: 픽스처 흐름은 바람이 불어도 보너스가 제자리다.
# width = 지금 플레이필드 폭(벽 위치).
func advance(delta: float, wind_model: Dictionary, enabled: bool, width: float = 0.0) -> void:
	var safe_delta := maxf(0.0, delta)
	var ramp_step := safe_delta / RAMP_SEC
	var level := clampi(int(wind_model.get("strength_level", 0)), 0, AMPLITUDE_PX_BY_LEVEL.size() - 1)
	var raw_direction := int(wind_model.get("direction", 0))
	var direction := 0 if raw_direction == 0 else (-1 if raw_direction < 0 else 1)
	if width > 0.0:
		_width = width
	_enabled = enabled
	_windy = enabled and bool(wind_model.get("is_windy", false)) and level > 0 and direction != 0
	_calm_envelope = move_toward(_calm_envelope, 1.0 if enabled and not _windy else 0.0, ramp_step)
	var same_wind := direction == _direction and level == _level
	if _windy and (same_wind or _wind_envelope <= 0.0):
		if not same_wind:
			_direction = direction
			_level = level
			_drift_sec = 0.0
		_wind_envelope = move_toward(_wind_envelope, 1.0, ramp_step)
	else:
		_wind_envelope = move_toward(_wind_envelope, 0.0, ramp_step)
		if _wind_envelope <= 0.0 and not _windy:
			_direction = 0
			_level = 0
			_drift_sec = 0.0
	if _wind_envelope > 0.0 and _direction != 0:
		_drift_sec += safe_delta
	_clock_sec += safe_delta


func is_active() -> bool:
	return _calm_envelope > 0.0 or (_wind_envelope > 0.0 and _direction != 0 and _level > 0)


# corridor_clearance_px: 직선 통로(발사 지점 -> 노드)에서 이 자리까지 배치 최소 간격을 빼고 남는 거리(INF = 노드 없음).
# 기본 살랑임은 이 여유 안에서만 흔들려 노드로 곧장 쏜 공이 보너스를 건드리지 않는다는 배치 규칙이 그대로다.
# 바람이 불 때는 보너스 전체가 밀려 통로를 가로지르므로(그 보장은 바람 없는 경로의 것) 여유로 줄이지 않는다.
func offset_for(seat: Vector2, pickup_id: String, draw_radius: float, corridor_clearance_px: float) -> Vector2:
	var offset := Vector2.ZERO
	if _calm_envelope > 0.0:
		var calm_factor := clampf(corridor_clearance_px / calm_max_displacement_px(), 0.0, 1.0)
		offset += calm_offset(pickup_id, _clock_sec, smoothstep(0.0, 1.0, _calm_envelope) * calm_factor)
	if _wind_envelope > 0.0 and _direction != 0 and _level > 0:
		var envelope := smoothstep(0.0, 1.0, _wind_envelope)
		offset += sway_offset(seat, pickup_id, _direction, _level, _clock_sec, envelope)
		var travel := drift_distance(
			distance_to_wall(seat.x, draw_radius, _direction, _level, _width),
			drift_accel(_level),
			_drift_sec
		)
		offset.x += float(_direction) * travel * envelope
	return offset


func get_level() -> int:
	return _level


func get_debug_snapshot() -> Dictionary:
	var mode := "off"
	if _wind_envelope > 0.0 and _direction != 0:
		mode = "wind"
	elif _calm_envelope > 0.0:
		mode = "calm"
	return {
		"active": is_active(),
		"mode": mode,
		"enabled": _enabled,
		"windy": _windy,
		"clock_sec": _clock_sec,
		"calm_envelope": _calm_envelope,
		"wind_envelope": _wind_envelope,
		"drift_sec": _drift_sec,
		"direction": _direction,
		"strength_level": _level,
		"amplitude_px": amplitude_px(_level),
		"period_sec": PERIOD_SEC_BY_LEVEL[_level] if _level > 0 else 0.0,
		"drift_accel": drift_accel(_level),
		"width": _width,
	}


static func amplitude_px(level: int) -> float:
	return AMPLITUDE_PX_BY_LEVEL[clampi(level, 0, AMPLITUDE_PX_BY_LEVEL.size() - 1)]


# 바람 흔들림 변위 상한(밀림 제외).
static func max_displacement_px(level: int) -> float:
	return amplitude_px(level) * MAX_DISPLACEMENT_RATIO


# 기본 살랑임 변위 상한 = 폭 × √((SWING + FLUTTER)² + BOB_RATIO²).
static func calm_max_displacement_px() -> float:
	return CALM_AMPLITUDE_PX * Vector2(SWING + FLUTTER, BOB_RATIO).length()


static func drift_accel(level: int) -> float:
	return DRIFT_ACCEL_PX_PER_SEC2_BY_LEVEL[clampi(level, 0, DRIFT_ACCEL_PX_PER_SEC2_BY_LEVEL.size() - 1)]


# 밀림이 닿는 벽 자리: 보너스 그림 반지름 + 바람 흔들림 상한만큼 안쪽이라, 벽에서 튕길 때도 흔들림이 벽을 넘지 않는다.
static func wall_x(draw_radius: float, direction: int, level: int, width: float) -> float:
	var inset := maxf(0.0, draw_radius) + max_displacement_px(level)
	return width - inset if direction > 0 else inset


static func distance_to_wall(seat_x: float, draw_radius: float, direction: int, level: int, width: float) -> float:
	if direction == 0:
		return 0.0
	return maxf(0.0, (wall_x(draw_radius, direction, level, width) - seat_x) * float(signi(direction)))


# 자리에서 벽까지(distance) 일정한 가속도(accel)로 밀렸다가 탄성 반사로 자리까지 돌아오는 왕복의 반 주기.
static func drift_half_period(distance: float, accel: float) -> float:
	if distance <= 0.0 or accel <= 0.0:
		return 0.0
	return sqrt(2.0 * distance / accel)


# 시각 t 에 자리에서 바람 쪽으로 밀려 나간 거리(0 ~ distance). 반 주기에 벽(distance)에 닿아 튕기고, 한 주기에 자리로 돌아온다.
static func drift_distance(distance: float, accel: float, t: float) -> float:
	var half := drift_half_period(distance, accel)
	if half <= 0.0 or t <= 0.0:
		return 0.0
	var phase := fmod(t, 2.0 * half)
	var since_turn := phase if phase <= half else 2.0 * half - phase
	return minf(distance, 0.5 * accel * since_turn * since_turn)


# 기본 살랑임(순수 함수). 좌우 대칭, 보너스마다 박자·주기가 다르다.
static func calm_offset(pickup_id: String, clock_sec: float, envelope: float) -> Vector2:
	if envelope <= 0.0:
		return Vector2.ZERO
	var id_hash := absi(hash("calm:" + pickup_id))
	var phase := float(id_hash % 1000) / 1000.0 * TAU
	var bob_phase := float(floori(float(id_hash) / 1000.0) % 1000) / 1000.0 * TAU
	var period_scale := 1.0 + (float(floori(float(id_hash) / 1000000.0) % 1000) / 1000.0 * 2.0 - 1.0) * CALM_PERIOD_SPREAD * 0.5
	var theta := TAU / (CALM_PERIOD_SEC * period_scale) * clock_sec + phase
	var side := SWING * sin(theta) + FLUTTER * sin(2.0 * theta + FLUTTER_PHASE)
	var amplitude := CALM_AMPLITUDE_PX * envelope
	return Vector2(amplitude * side, amplitude * BOB_RATIO * sin(2.0 * theta + bob_phase))


# 바람 흔들림(순수 함수, 밀림 제외). envelope = 켜짐 감쇠. 자리 x 가 바람 위쪽일수록 돌풍이 먼저 닿는다.
static func sway_offset(seat: Vector2, pickup_id: String, direction: int, level: int, clock_sec: float, envelope: float) -> Vector2:
	if envelope <= 0.0 or direction == 0 or level <= 0:
		return Vector2.ZERO
	var safe_level := clampi(level, 1, AMPLITUDE_PX_BY_LEVEL.size() - 1)
	var amplitude := AMPLITUDE_PX_BY_LEVEL[safe_level] * envelope
	var omega := TAU / PERIOD_SEC_BY_LEVEL[safe_level]
	var id_hash := absi(hash(pickup_id))
	var jitter := (float(id_hash % 1000) / 1000.0 * 2.0 - 1.0) * PHASE_JITTER
	var bob_phase := float(floori(float(id_hash) / 1000.0) % 1000) / 1000.0 * TAU
	var wind := -1.0 if direction < 0 else 1.0
	var theta := omega * (clock_sec - wind * seat.x / GUST_TRAVEL_PX_PER_SEC) + jitter
	var lean := LEAN + SWING * sin(theta) + FLUTTER * sin(2.0 * theta + FLUTTER_PHASE)
	return Vector2(wind * amplitude * lean, amplitude * BOB_RATIO * sin(2.0 * theta + bob_phase))

extends RefCounted

# 바람 부는 경로의 보너스 흔들림 (사용자 2026-10-07 "바람부는 경로에서 바람 방향으로 흔들리게").
# 경로 바람(왼쪽·오른쪽, 약·중·강)이 불면 경로의 보너스(금화·무혼·불씨·꾸러미·오색 영기 구슬)가 제자리를 중심으로
# 바람 쪽으로 기울며 흔들린다. 돌풍 물결은 바람 방향으로 화면을 가로질러 지나가(바람 파티클 흐름 120~300 px/s 와 맞춘
# 220 px/s) 바람 위쪽 보너스가 먼저 밀리고 아래쪽이 뒤따른다. 이 모듈은 시계·세기 감쇠(켜질 때 서서히, 꺼질 때 서서히)와
# 흔들림 식만 소유한다. 자리(seat)는 경로 픽업 상태가 그대로 가지고(저장·복원 검증 좌표), 흔들린 위치는 픽업 상태가
# 공 접촉·그리기·자석 비행 출발점에 같은 값으로 넘긴다(보이는 자리 = 맞는 자리). 게임플레이 RNG 를 읽지도 쓰지도 않는다
# (보너스마다 다른 박자는 픽업 id 해시에서 파생).

# 세기별 바람 쪽 기울기 폭(px)과 한 번 흔들리는 주기(s). 가장 빠를 때도 초당 30 px 안팎이라 경로 공(411 px/s)이 보너스까지
# 가는 0.3~1 s 동안 판정 거리(보너스 20 + 공 약 14 px) 안에서 움직인다: 눈으로 보고 쏘면 맞는다.
const AMPLITUDE_PX_BY_LEVEL: Array[float] = [0.0, 6.0, 10.0, 14.0]
const PERIOD_SEC_BY_LEVEL: Array[float] = [0.0, 2.8, 2.5, 2.2]
const GUST_TRAVEL_PX_PER_SEC := 220.0
# 바람 쪽 기울기 = 폭 × (LEAN + SWING·sin θ + FLUTTER·sin(2θ+FLUTTER_PHASE)): 약 -0.27 ~ 0.88, 평균은 바람 쪽으로 0.35 밀린 자리.
const LEAN := 0.35
const SWING := 0.55
const FLUTTER := 0.10
const FLUTTER_PHASE := 0.6
# 세로로는 폭의 18% 만큼 살랑인다(2배 박자). 전체 변위 상한 = 폭 × √(1 + 0.18²) < 폭 × 1.02.
const BOB_RATIO := 0.18
const MAX_DISPLACEMENT_RATIO := 1.02
# 보너스마다 박자를 조금씩 어긋나게(±0.35 rad). 돌풍 물결의 이동(거리/220 px/s)이 훨씬 커서 흐름 방향은 그대로 읽힌다.
const PHASE_JITTER := 0.35
# 바람이 켜지면(경로 진입·이어하기) 0.8 s 에 걸쳐 흔들림이 차오르고, 꺼지면 같은 시간에 걸쳐 제자리로 돌아간다.
const RAMP_SEC := 0.8

var _clock_sec := 0.0
var _ramp := 0.0
var _direction := 0
var _level := 0
var _wanted := false


func reset() -> void:
	_clock_sec = 0.0
	_ramp = 0.0
	_direction = 0
	_level = 0
	_wanted = false


# 경로 틱마다 흐름이 부른다. wind_model = 서브 런타임의 지금 바람(경로 진입 때 굴린 값, 이어하기는 저장값).
# enabled = 실제 전투 소유자(또는 디버그 덮어쓰기)일 때만 참: 픽스처 흐름은 바람이 불어도 보너스가 제자리다.
func advance(delta: float, wind_model: Dictionary, enabled: bool) -> void:
	var safe_delta := maxf(0.0, delta)
	var level := clampi(int(wind_model.get("strength_level", 0)), 0, AMPLITUDE_PX_BY_LEVEL.size() - 1)
	var direction := int(wind_model.get("direction", 0))
	_wanted = enabled and bool(wind_model.get("is_windy", false)) and level > 0 and direction != 0
	if _wanted:
		_direction = -1 if direction < 0 else 1
		_level = level
	_ramp = move_toward(_ramp, 1.0 if _wanted else 0.0, safe_delta / RAMP_SEC)
	if _ramp <= 0.0 and not _wanted:
		_direction = 0
		_level = 0
	_clock_sec += safe_delta


func is_active() -> bool:
	return _ramp > 0.0 and _direction != 0 and _level > 0


# clearance_factor: 직선 통로(발사 지점 -> 노드)에서 이 자리까지 남는 여유를 최대 변위로 나눈 값(0~1). 통로 가까운
# 보너스는 덜 흔들려, 노드로 곧장 쏜 공은 보너스를 건드리지 않는다는 배치 규칙을 흔들리는 동안에도 지킨다.
func offset_for(seat: Vector2, pickup_id: String, clearance_factor: float) -> Vector2:
	if not is_active():
		return Vector2.ZERO
	return sway_offset(seat, pickup_id, _direction, _level, _clock_sec, smoothstep(0.0, 1.0, _ramp) * clampf(clearance_factor, 0.0, 1.0))


func get_level() -> int:
	return _level


func get_debug_snapshot() -> Dictionary:
	return {
		"active": is_active(),
		"wanted": _wanted,
		"clock_sec": _clock_sec,
		"ramp": _ramp,
		"direction": _direction,
		"strength_level": _level,
		"amplitude_px": amplitude_px(_level),
		"period_sec": PERIOD_SEC_BY_LEVEL[_level] if _level > 0 else 0.0,
	}


static func amplitude_px(level: int) -> float:
	return AMPLITUDE_PX_BY_LEVEL[clampi(level, 0, AMPLITUDE_PX_BY_LEVEL.size() - 1)]


static func max_displacement_px(level: int) -> float:
	return amplitude_px(level) * MAX_DISPLACEMENT_RATIO


# 흔들림 식(순수 함수). envelope = 켜짐 감쇠 × 통로 여유 비율. 자리 x 가 바람 위쪽일수록 돌풍이 먼저 닿는다.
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

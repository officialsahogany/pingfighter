extends RefCounted

# 오색 영기 구슬(무지개 자석 구체)의 끌림 시간표와 표시 모델 (사용자 2026-10-05).
# 노드 선택 공 경로에서 공이 구슬을 지나가면 그 경로에 남은 무혼·불씨·금화·아이템 꾸러미가 플레이어에게 천천히 끌려온다.
# 이 모듈은 비행 시간표·위치·표시 모델과 "끌림 중" id 집합만 소유한다. 끌림 중인 픽업은 경로 픽업 상태에 그대로
# 남되(공 접촉·정적 그리기에서만 빠진다) 도착 틱에 플레이어 자리로 옮겨지고, 흐름이 공 접촉과 같은 소유자
# (_collect_route_pickup_contacts)로 지급·연출한다. 도착 순서는 플레이어와 가까운 것부터, 휘어짐·떨림은 픽업 id
# 해시에서 파생한다 — 게임플레이 RNG 를 읽지도 쓰지도 않는다. 비행 배열·꼬리 배열·표시 모델은 begin 에서 만들고
# 매 틱 제자리 갱신하므로 그리기 경로는 할당 없이 읽기만 한다.
#
# 시간표(구슬 명중 = 0초): 0~0.32초 남은 보너스가 오색 빛을 띠며 떨린다 → 0.30~0.75초 가까운 것부터 떠난다 →
# 가속하며 소용돌이처럼 휘어 들어와 1.70~4.70초에 고르게 도착(도착 틱에 지급) → 0.30초 잔광 뒤 끝(총 5.0초).
# 끌리는 도중 공이 노드에 닿으면 기다리지 않는다: 평소처럼 노드 도착 섬광(1초)이 끝나는 틱에 경로가 정해지고,
# 그때 아직 날아오던 보너스는 flush 로 한꺼번에 도착 처리되어 지급된다(사용자 2026-10-05).

const BURST_SEC := 0.62
const CATCH_SEC := 0.32
const DEPART_FIRST_SEC := 0.30
const DEPART_SPREAD_SEC := 0.45
const ARRIVE_FIRST_SEC := 1.70
const ARRIVE_LAST_SEC := 4.70
const SETTLE_SEC := 0.30
const TOTAL_SEC := ARRIVE_LAST_SEC + SETTLE_SEC
# 자석처럼 처음엔 느리게, 가까워질수록 빨라진다(진행률의 거듭제곱).
const FLIGHT_EASE_POWER := 2.2
const SWIRL_DISTANCE_RATIO := 0.16
const SWIRL_MAX_PX := 64.0
const TREMBLE_PX := 2.6
# 꼬리 = 같은 비행 식으로 계산한 과거 위치(프레임률과 무관). 느린 초반엔 짧고, 가속할수록 길어진다.
const TRAIL_SAMPLES := 10
const TRAIL_SPACING_SEC := 0.045
# 저장 복원 검증(경로 픽업 최대 256)과 같은 상한. 실제 개수는 배치 칸이 먼저 막는다.
const MAX_FLIGHTS := 256
const FIELD_ATTACK_SEC := 0.40
# 구슬이 맞는 순간 경로의 모든 보너스가 함께 붙잡혔다는 짧은 섬광(0 → 1 → 0).
const CATCH_FLASH_SEC := 0.42
const ARRIVAL_PULSE_DECAY_PER_SEC := 3.4
const CLOCK_WRAP_SEC := 1024.0

const STATE_WAITING := 0
const STATE_FLYING := 1
const STATE_ARRIVED := 2

var _active := false
var _elapsed_sec := 0.0
var _complete_sec := 0.0
var _clock_sec := 0.0
var _anchor := Vector2.ZERO
var _arrival_pulse := 0.0
var _flights: Array[Dictionary] = []
var _arrivals: Array[Dictionary] = []
# 아직 도착하지 않은 끌림 픽업 id → true. 경로 픽업 상태가 공 접촉·정적 그리기에서 뺄 때 읽는다.
var _pulling: Dictionary = {}
var _arrived_count := 0
var _begin_count := 0
var _visual_model: Dictionary = {}


func _init() -> void:
	_visual_model = {
		"active": false,
		"orb_visible": false,
		"orb_position": Vector2.ZERO,
		"orb_radius": 0.0,
		"orb_hue": 0.0,
		"clock_sec": 0.0,
		"magnet_active": false,
		"elapsed_sec": 0.0,
		"burst_active": false,
		"burst_progress": 1.0,
		"burst_position": Vector2.ZERO,
		"burst_radius": 0.0,
		"field_strength": 0.0,
		"arrival_pulse": 0.0,
		"catch_pulse": 0.0,
		"anchor": Vector2.ZERO,
		"flights": _flights,
		"flight_count": 0,
		"arrived_count": 0,
		"trail_samples": TRAIL_SAMPLES,
	}


# 경로에 떠 있는(아직 맞지 않은) 구슬의 자리. 픽업 상태가 틱마다 픽업 목록에서 동기화한다.
func set_orb(orb_visible: bool, position: Vector2 = Vector2.ZERO, radius: float = 0.0) -> void:
	_visual_model["orb_visible"] = orb_visible
	if orb_visible:
		_visual_model["orb_position"] = position
		_visual_model["orb_radius"] = maxf(1.0, radius)
		_visual_model["orb_hue"] = fposmod(position.x * 0.0071 + position.y * 0.0043, 1.0)
	_refresh_active()


# 구슬 명중 순간. pickups = 끌려올 보너스의 사본(원본은 경로 픽업 상태에 남는다). 반환 = 비행 수(진행 중이면 -1).
func begin(orb_position: Vector2, orb_radius: float, anchor: Vector2, pickups: Array[Dictionary]) -> int:
	if _active:
		return -1
	_flights.clear()
	_arrivals.clear()
	_pulling.clear()
	_arrived_count = 0
	_arrival_pulse = 0.0
	_elapsed_sec = 0.0
	_anchor = anchor
	_begin_count += 1
	var ordered: Array[Dictionary] = []
	for pickup in pickups:
		if ordered.size() >= MAX_FLIGHTS:
			break
		ordered.append(pickup)
	# 가까운 것부터 도착한다. 거리가 같으면 id 로 순서를 고정한다(결정적).
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var distance_a := _vector2(a.get("position", Vector2.ZERO)).distance_squared_to(anchor)
		var distance_b := _vector2(b.get("position", Vector2.ZERO)).distance_squared_to(anchor)
		if not is_equal_approx(distance_a, distance_b):
			return distance_a < distance_b
		return str(a.get("id", "")) < str(b.get("id", ""))
	)
	var count := ordered.size()
	var last_arrive_sec := 0.0
	for index in range(count):
		var pickup: Dictionary = ordered[index]
		var fraction := float(index) / float(count - 1) if count > 1 else 0.0
		var start := _vector2(pickup.get("position", Vector2.ZERO))
		var pickup_id := str(pickup.get("id", ""))
		var id_hash := absi(hash(pickup_id))
		var unit_a := float(id_hash % 1000) / 1000.0
		var unit_b := float(floori(float(id_hash) * 0.001) % 1000) / 1000.0
		var arrive_sec := ARRIVE_FIRST_SEC + (ARRIVE_LAST_SEC - ARRIVE_FIRST_SEC) * fraction
		last_arrive_sec = maxf(last_arrive_sec, arrive_sec)
		var trail: Array[Vector2] = []
		trail.resize(TRAIL_SAMPLES)
		trail.fill(start)
		_pulling[pickup_id] = true
		_flights.append({
			"id": pickup_id,
			"kind": str(pickup.get("kind", "")),
			"amount": int(pickup.get("amount", 0)),
			"draw_radius": float(pickup.get("draw_radius", 18.0)),
			"start": start,
			"position": start,
			"depart_sec": DEPART_FIRST_SEC + DEPART_SPREAD_SEC * fraction,
			"arrive_sec": arrive_sec,
			"swirl_px": minf(SWIRL_MAX_PX, start.distance_to(anchor) * SWIRL_DISTANCE_RATIO) * lerpf(0.72, 1.15, unit_b),
			"phase": unit_a * TAU,
			"hue": fposmod(fraction * 0.62 + unit_b * 0.18, 1.0),
			"state": STATE_WAITING,
			"progress": 0.0,
			"glow": 0.0,
			"scale": 1.0,
			"trail": trail,
			"trail_count": 0,
		})
	_complete_sec = maxf(BURST_SEC, last_arrive_sec + SETTLE_SEC) if count > 0 else BURST_SEC
	_visual_model["burst_position"] = orb_position
	_visual_model["burst_radius"] = maxf(1.0, orb_radius)
	_active = true
	_update_visual(0.0)
	return count


# 흐름이 경로 틱마다 부른다(구슬이 없어도 시계만 돈다). 반환 배열 = 이번 틱 도착 사건, 다음 advance 까지만 유효.
func advance(delta: float, anchor: Vector2) -> Array[Dictionary]:
	_arrivals.clear()
	var safe_delta := maxf(0.0, delta)
	_clock_sec = fposmod(_clock_sec + safe_delta, CLOCK_WRAP_SEC)
	_anchor = anchor
	if _active:
		_elapsed_sec += safe_delta
		for flight in _flights:
			_advance_flight(flight)
		if _elapsed_sec >= _complete_sec:
			_active = false
	_update_visual(safe_delta)
	return _arrivals


# 비정상 종료 경계용: 아직 도착하지 않은 비행을 지금 전부 도착시킨다. 반환 = 그 도착 사건들.
func flush() -> Array[Dictionary]:
	_arrivals.clear()
	for flight in _flights:
		if int(flight.get("state", STATE_WAITING)) == STATE_ARRIVED:
			continue
		flight["state"] = STATE_ARRIVED
		flight["position"] = _anchor
		_pulling.erase(str(flight.get("id", "")))
		_arrived_count += 1
		_arrivals.append(_arrival_event(flight))
	_active = false
	_update_visual(0.0)
	return _arrivals


func reset() -> void:
	_active = false
	_elapsed_sec = 0.0
	_complete_sec = 0.0
	_arrival_pulse = 0.0
	_flights.clear()
	_arrivals.clear()
	_pulling.clear()
	_arrived_count = 0
	_visual_model["orb_visible"] = false
	_update_visual(0.0)


func is_active() -> bool:
	return _active


func is_pulling(pickup_id: String) -> bool:
	return _pulling.has(pickup_id)


func get_visual_model() -> Dictionary:
	# 상태가 소유한 모델을 그대로 넘긴다(렌더러는 읽기만 한다).
	return _visual_model


func get_complete_sec() -> float:
	return _complete_sec


func get_pending_count() -> int:
	return _flights.size() - _arrived_count


func get_debug_snapshot() -> Dictionary:
	var schedule: Array[Dictionary] = []
	for flight in _flights:
		schedule.append({
			"id": str(flight.get("id", "")),
			"kind": str(flight.get("kind", "")),
			"amount": int(flight.get("amount", 0)),
			"depart_sec": float(flight.get("depart_sec", 0.0)),
			"arrive_sec": float(flight.get("arrive_sec", 0.0)),
			"state": int(flight.get("state", STATE_WAITING)),
			"position": _vector2(flight.get("position", Vector2.ZERO)),
		})
	return {
		"active": _active,
		"elapsed_sec": _elapsed_sec,
		"complete_sec": _complete_sec,
		"flight_count": _flights.size(),
		"arrived_count": _arrived_count,
		"pending_count": get_pending_count(),
		"begin_count": _begin_count,
		"orb_visible": bool(_visual_model.get("orb_visible", false)),
		"schedule": schedule,
	}


func _advance_flight(flight: Dictionary) -> void:
	if int(flight["state"]) == STATE_ARRIVED:
		return
	var elapsed := _elapsed_sec
	var depart := float(flight["depart_sec"])
	var arrive := float(flight["arrive_sec"])
	var catch_ramp := smoothstep(0.0, CATCH_SEC, elapsed)
	flight["glow"] = catch_ramp
	flight["position"] = _flight_position(flight, elapsed)
	if elapsed < depart:
		# 붙잡힌 순간: 제자리에서 오색 빛을 띠며 떤다.
		flight["scale"] = 1.0 + 0.06 * catch_ramp
		return
	flight["state"] = STATE_FLYING
	var progress := clampf((elapsed - depart) / maxf(0.001, arrive - depart), 0.0, 1.0)
	flight["progress"] = progress
	flight["scale"] = (1.06 + 0.08 * smoothstep(0.0, 0.35, progress)) * lerpf(1.0, 0.5, smoothstep(0.78, 1.0, progress))
	_fill_trail(flight, elapsed, depart)
	if progress < 1.0:
		return
	flight["state"] = STATE_ARRIVED
	flight["position"] = _anchor
	_pulling.erase(str(flight["id"]))
	_arrived_count += 1
	_arrival_pulse = 1.0
	_arrivals.append(_arrival_event(flight))


# 비행 식: 출발 전엔 제자리 떨림, 출발 뒤엔 시작점→플레이어 보간(진행률 거듭제곱)에 같은 쪽 휘어짐과 잔떨림을 더한다.
# 휘어짐은 sin(π·진행률) 이라 양 끝에서 0 — 출발·도착 자리가 정확하다.
func _flight_position(flight: Dictionary, elapsed: float) -> Vector2:
	var depart := float(flight["depart_sec"])
	var arrive := float(flight["arrive_sec"])
	var start: Vector2 = flight["start"]
	var phase := float(flight["phase"])
	if elapsed < depart:
		return start + Vector2(
			sin(elapsed * 31.0 + phase),
			cos(elapsed * 27.0 + phase * 1.37)
		) * TREMBLE_PX * smoothstep(0.0, CATCH_SEC, elapsed)
	var progress := clampf((elapsed - depart) / maxf(0.001, arrive - depart), 0.0, 1.0)
	var to_anchor := _anchor - start
	var direction := to_anchor.normalized() if to_anchor.length_squared() > 0.0001 else Vector2.UP
	var swirl := Vector2(-direction.y, direction.x) * float(flight["swirl_px"]) * sin(PI * progress)
	var wobble := Vector2(sin(elapsed * 9.0 + phase), cos(elapsed * 7.0 + phase)) * 1.6 * (1.0 - progress)
	return start.lerp(_anchor, pow(progress, FLIGHT_EASE_POWER)) + swirl + wobble


# 꼬리 표본 k = TRAIL_SPACING_SEC·(k+1) 초 전 위치(출발 전 시각은 쓰지 않는다). 배열은 begin 에서 만든 것을 제자리 갱신.
func _fill_trail(flight: Dictionary, elapsed: float, depart: float) -> void:
	var trail: Array[Vector2] = flight["trail"]
	var count := 0
	for sample_index in range(TRAIL_SAMPLES):
		var sample_time := elapsed - TRAIL_SPACING_SEC * float(sample_index + 1)
		if sample_time < depart:
			break
		trail[sample_index] = _flight_position(flight, sample_time)
		count += 1
	flight["trail_count"] = count


func _arrival_event(flight: Dictionary) -> Dictionary:
	return {
		"id": str(flight.get("id", "")),
		"kind": str(flight.get("kind", "")),
		"amount": int(flight.get("amount", 0)),
		"position": _anchor,
	}


func _update_visual(delta: float) -> void:
	_arrival_pulse = maxf(0.0, _arrival_pulse - delta * ARRIVAL_PULSE_DECAY_PER_SEC)
	_visual_model["clock_sec"] = _clock_sec
	_visual_model["magnet_active"] = _active
	_visual_model["elapsed_sec"] = _elapsed_sec
	_visual_model["burst_active"] = _active and _elapsed_sec < BURST_SEC
	_visual_model["burst_progress"] = clampf(_elapsed_sec / BURST_SEC, 0.0, 1.0)
	var field := 0.0
	if _active and not _flights.is_empty():
		field = (
			smoothstep(0.0, FIELD_ATTACK_SEC, _elapsed_sec)
			* (1.0 - smoothstep(_complete_sec - SETTLE_SEC, _complete_sec, _elapsed_sec))
		)
	_visual_model["field_strength"] = field
	_visual_model["arrival_pulse"] = _arrival_pulse
	_visual_model["catch_pulse"] = (
		sin(PI * clampf(_elapsed_sec / CATCH_FLASH_SEC, 0.0, 1.0))
		if _active and _elapsed_sec < CATCH_FLASH_SEC
		else 0.0
	)
	_visual_model["anchor"] = _anchor
	_visual_model["flight_count"] = _flights.size()
	_visual_model["arrived_count"] = _arrived_count
	_refresh_active()


func _refresh_active() -> void:
	_visual_model["active"] = bool(_visual_model.get("orb_visible", false)) or _active


func _vector2(value: Variant) -> Vector2:
	return value as Vector2 if value is Vector2 else Vector2.ZERO

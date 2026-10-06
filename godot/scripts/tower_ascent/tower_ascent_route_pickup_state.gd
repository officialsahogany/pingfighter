extends RefCounted

const ActiveItemFieldSpawnPool := preload(
	"res://scripts/items/active_item_field_spawn_pool.gd"
)
const ActiveItemCatalog := preload("res://scripts/items/active_item_catalog.gd")
const TowerAscentTuning := preload(
	"res://scripts/tower_ascent/tower_ascent_tuning.gd"
)
const TowerAscentRouteMagnetState := preload(
	"res://scripts/tower_ascent/tower_ascent_route_magnet_state.gd"
)
const TowerAscentRouteWindSway := preload(
	"res://scripts/tower_ascent/tower_ascent_route_wind_sway.gd"
)

const KIND_GOLD := "gold"
const KIND_MUHON := "muhon"
const KIND_EMBER := "ember"
const KIND_ACTIVE_ITEM := "active_item"
# 오색 영기 구슬(무지개 자석 구체, 사용자 2026-10-05): 맞으면 남은 무혼·불씨·금화·아이템 꾸러미를 플레이어에게 끌어온다.
const KIND_MAGNET_ORB := "magnet_orb"
# 자석이 끌어오는 종류(사용자 2026-10-05 "아이템 꾸러미도 끌어오게"). 꾸러미는 슬롯이 차서 획득이 거절되면 공으로 닿았을
# 때처럼 경로에 남는다: 도착 뒤 끌림 집합에서 빠져 원래 자리에 다시 놓인다(좌표는 저장 검증 때문에 바꾸지 않는다).
const MAGNET_PULL_KINDS: Array[String] = [KIND_GOLD, KIND_MUHON, KIND_EMBER, KIND_ACTIVE_ITEM]
const FIXTURE_FALLBACK_ACTIVE_ITEM_NAME := "gauge_charge"

var _spawn_pool: Object = ActiveItemFieldSpawnPool.new()
var _pickups: Array[Dictionary] = []
var _roll_count := 0
var _magnet: Object = TowerAscentRouteMagnetState.new()
# 경로 보너스 움직임(사용자 2026-10-07: 늘 제자리에 살랑이고, 바람이 불면 밀려 계속 움직이며 벽에서 튕긴다).
# _pickups 의 position 은 자리(저장·검증 좌표) 그대로 두고, 공 접촉·그리기·자석 출발점에는 자리 + 움직임을 넘긴다.
# 기본 살랑임의 직선 통로 여유는 경로의 노드 목록으로 계산한다.
var _sway: Object = TowerAscentRouteWindSway.new()
var _sway_targets: Array[Dictionary] = []


func prewarm_candidates(perf_logger: Object = null) -> void:
	_spawn_pool.prewarm_spawn_candidate_templates(perf_logger)


func build_active_candidates(registry: Object, owner: Object) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = _spawn_pool.build_spawn_candidates(registry, owner)
	# Existing route fixtures intentionally use a null or RefCounted owner and do
	# not build the production unlock registry. Keep that explicit fixture lane
	# deterministic without weakening unlock filtering for a real battle Node.
	if candidates.is_empty() and (owner == null or not (owner is Node)):
		var fallback := ActiveItemCatalog.new().build_item_by_name(
			FIXTURE_FALLBACK_ACTIVE_ITEM_NAME
		)
		if not fallback.is_empty():
			candidates.append(fallback)
	return candidates


func begin(
	gameplay_rng_state: Dictionary,
	targets: Array[Dictionary],
	active_candidates: Array[Dictionary],
	run_state: Object = null,
	width: float = TowerAscentTuning.PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH,
	count_scale: float = 1.0,
	kind_count_scales: Dictionary = {},
	magnet_orb_chance: float = 0.0
) -> Dictionary:
	# count_scale: 삼라만상 — 금화·무혼·불씨 전부에 걸리는 배율.
	# kind_count_scales: 낙성결(muhon)·취금결(gold) 종류별 배율 {"gold": 1.4, "muhon": 1.3}.
	# 두 배율은 곱으로 겹친다(삼라만상 ×4 × 낙성결 3성 ×2.2 = ×8.8). 불씨는 count_scale 만 받는다.
	# magnet_orb_chance: 오색 영기 구슬 등장 확률(흐름이 튜닝 값을 넘긴다; 0 = 굴리지 않음).
	_magnet.reset()
	_sway.reset()
	_sway_targets = targets
	clear_route()
	var eligible_candidates := _eligible_active_candidates(active_candidates)
	if eligible_candidates.is_empty():
		return {
			"accepted": false,
			"reason": "no_active_item_candidates",
			"gameplay_rng_state": gameplay_rng_state.duplicate(true),
		}

	var seed_value := int(gameplay_rng_state.get("seed", 140913))
	if seed_value == 0:
		seed_value = 140913
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var state_value := int(gameplay_rng_state.get("state", seed_value))
	if state_value != 0:
		rng.state = state_value

	var gold_count := rng.randi_range(
		TowerAscentTuning.TEMP_ROUTE_PICKUP_CURRENCY_COUNT_MIN,
		TowerAscentTuning.TEMP_ROUTE_PICKUP_CURRENCY_COUNT_MAX
	)
	var muhon_count := rng.randi_range(
		TowerAscentTuning.TEMP_ROUTE_PICKUP_CURRENCY_COUNT_MIN,
		TowerAscentTuning.TEMP_ROUTE_PICKUP_CURRENCY_COUNT_MAX
	)
	var active_item := _pick_weighted_active_candidate(eligible_candidates, rng.randf())
	if active_item.is_empty():
		return {
			"accepted": false,
			"reason": "active_item_roll_failed",
			"gameplay_rng_state": gameplay_rng_state.duplicate(true),
		}

	for index in range(gold_count):
		if not _append_pickup(KIND_GOLD, index, targets, rng, "", width):
			return _placement_failure(gameplay_rng_state)
	for index in range(muhon_count):
		if not _append_pickup(KIND_MUHON, index, targets, rng, "", width):
			return _placement_failure(gameplay_rng_state)
	if not _append_pickup(
		KIND_ACTIVE_ITEM,
		0,
		targets,
		rng,
		str(active_item.get("name", "")),
		width
	):
		return _placement_failure(gameplay_rng_state)

	# 피드백28 D1: 절세무공 삼라만상 — 흩뿌려지는 개수 배율(4배). 기본 금화·무혼·아이템 배치 뒤에 덧붙여
	# 미보유 스트림(자리·순서)은 그대로 두고, 자리가 모자라면 경로를 거부하지 않고 거기서 멈춘다(best-effort).
	# 취금결(gold)·낙성결(muhon)의 종류별 개수 배율은 같은 덧붙임 구간에서 삼라만상과 곱으로 겹친다
	# (사용자 2026-09-22: 접촉 지급량 보너스 → 삼라만상과 같은 경로 흩뿌리기 개수 증가로 변경).
	var extra_gold := scaled_pickup_count(gold_count, kind_count_scale(count_scale, kind_count_scales, KIND_GOLD)) - gold_count
	var extra_muhon := scaled_pickup_count(muhon_count, kind_count_scale(count_scale, kind_count_scales, KIND_MUHON)) - muhon_count
	var extras_open := true
	for index in range(extra_gold):
		if not _append_pickup(KIND_GOLD, gold_count + index, targets, rng, "", width):
			extras_open = false
			break
	for index in range(extra_muhon if extras_open else 0):
		if not _append_pickup(KIND_MUHON, muhon_count + index, targets, rng, "", width):
			break

	if run_state != null and preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd").is_ember_rules_enabled() and run_state.get_ember() < run_state.get_ember_max():
		# A separate route stream keeps the existing currency/item sequence stable.
		var ember_rng := RandomNumberGenerator.new()
		ember_rng.seed = absi(hash("%d:%d:ember_pickup" % [seed_value, state_value]))
		if ember_rng.randf() < 0.30:
			# 삼라만상은 불씨 개수도 같은 배율(best-effort).
			for index in range(scaled_pickup_count(1, count_scale)):
				if not _append_pickup(KIND_EMBER, index, targets, ember_rng, "", width):
					break
	if magnet_orb_chance > 0.0:
		# 오색 영기 구슬: 불씨처럼 별도 스트림에서 경로 진입당 한 번 굴리고 맨 뒤에 놓는다. 기존 금화·무혼·아이템·불씨의
		# 자리·순서와 돌려주는 게임플레이 RNG 상태가 그대로다. 자리가 없으면 그 경로에는 나오지 않는다(best-effort).
		var orb_rng := RandomNumberGenerator.new()
		orb_rng.seed = absi(hash("%d:%d:magnet_orb" % [seed_value, state_value]))
		if orb_rng.randf() < clampf(magnet_orb_chance, 0.0, 1.0):
			_append_pickup(KIND_MAGNET_ORB, 0, targets, orb_rng, "", width)
	_sync_orb_visual()
	_roll_count += 1
	return {
		"accepted": true,
		"reason": "ready",
		"pickups": get_pickups(),
		"gameplay_rng_state": {
			"seed": int(rng.seed),
			"state": int(rng.state),
		},
	}


# 경로 위에 놓인 픽업을 걷는다. 끌려오는 중인 보너스(자석 비행)는 플레이어 몫으로 확정된 것이라 도착할 때까지 남는다.
func clear_route() -> void:
	if _magnet.is_active():
		var pulled: Array[Dictionary] = []
		for pickup in _pickups:
			if not bool(pickup.get("consumed", false)) and _magnet.is_pulling(str(pickup.get("id", ""))):
				pulled.append(pickup)
		_pickups.assign(pulled)
	else:
		_pickups.clear()
	_sync_orb_visual()


func reset() -> void:
	clear_route()
	_sway.reset()
	_roll_count = 0
	_magnet.reset()


# 경로 위에서 공이 닿을 수 있는 픽업. 오색 영기 구슬에 끌려오는 중인 보너스는 비행 그림이 따로 그리므로 뺀다.
# position 은 지금 보이는 자리(살랑임·바람 밀림이 반영된 위치)다: 공 접촉과 그리기가 같은 값을 읽는다. 자리 저장소(_pickups)는
# 흔들림이 바꾸지 않는다.
func get_pickups() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for pickup in _pickups:
		if not bool(pickup.get("consumed", false)) and not _magnet.is_pulling(str(pickup.get("id", ""))):
			var copy := pickup.duplicate(true)
			if _sway.is_active():
				copy["position"] = _live_position(pickup)
			result.append(copy)
	return result


# 끌려오는 중인 보너스는 도착 전까지 접촉 지급 대상이 아니다(도착 틱에 플레이어 자리로 옮겨진 뒤 지급된다).
func get_pickup(pickup_id: String) -> Dictionary:
	if _magnet.is_pulling(pickup_id):
		return {}
	for pickup in _pickups:
		if str(pickup.get("id", "")) == pickup_id:
			var copy := pickup.duplicate(true)
			if _sway.is_active():
				copy["position"] = _live_position(pickup)
			return copy
	return {}


func consume(pickup_id: String) -> bool:
	for pickup in _pickups:
		if str(pickup.get("id", "")) != pickup_id:
			continue
		if bool(pickup.get("consumed", false)):
			return false
		pickup["consumed"] = true
		return true
	return false


func get_roll_count() -> int:
	return _roll_count


static func is_magnet_pull_kind(kind: String) -> bool:
	return MAGNET_PULL_KINDS.has(kind)


# 오색 영기 구슬이 맞은 직후(흐름이 구슬을 consume 한 뒤): 경로에 남은 무혼·불씨·금화·꾸러미를 전부 자석 비행에 넘긴다.
# 넘긴 픽업은 consumed 가 아니라 "끌림 중"이 되어 공 접촉·정적 그리기에서만 빠지고, 도착 틱에 플레이어 자리로 옮겨져
# 흐름의 접촉 소유자가 한 번만 지급한다. 반환 = 끌려오는 보너스 수(이미 끌림이 진행 중이면 -1).
func start_magnet_pull(orb_position: Vector2, anchor: Vector2) -> int:
	if _magnet.is_active():
		return -1
	var pulled: Array[Dictionary] = []
	for pickup in _pickups:
		if bool(pickup.get("consumed", false)) or not is_magnet_pull_kind(str(pickup.get("kind", ""))):
			continue
		if pulled.size() >= TowerAscentRouteMagnetState.MAX_FLIGHTS:
			break
		# 비행은 지금 보이는 자리(살랑임·바람 밀림이 반영된 위치)에서 출발한다.
		var flight_source := pickup.duplicate(true)
		flight_source["position"] = _live_position(pickup)
		pulled.append(flight_source)
	_magnet.begin(orb_position, TowerAscentTuning.ROUTE_MAGNET_ORB_DRAW_RADIUS, anchor, pulled)
	_sync_orb_visual()
	return pulled.size()


# 흐름이 경로 틱마다 부른다. 반환 = 이번 틱에 플레이어에게 닿은 보너스(다음 호출 전까지 유효). 닿은 보너스는
# 끌림 중 집합에서 빠져 다시 접촉 지급 대상이 된다 — 흐름은 같은 틱에 그 id 들로 접촉 소유자를 부른다. 픽업 좌표는
# 원래 자리 그대로다(경로 저장 검증은 배치 영역 안 좌표만 받는다). 도착 자리는 사건의 position 이 들고 간다.
func advance_magnet(delta: float, anchor: Vector2) -> Array[Dictionary]:
	_sync_orb_visual()
	return _magnet.advance(delta, anchor)


# 경로가 비정상으로 끝나는 경계용: 아직 날아오는 보너스를 지금 전부 도착 처리해 돌려준다.
func flush_magnet() -> Array[Dictionary]:
	return _magnet.flush()


func is_magnet_pulling(pickup_id: String) -> bool:
	return _magnet.is_pulling(pickup_id)


func is_magnet_active() -> bool:
	return _magnet.is_active()


func get_magnet_visual_model() -> Dictionary:
	return _magnet.get_visual_model()


func get_magnet_debug_snapshot() -> Dictionary:
	return _magnet.get_debug_snapshot()


# 경로에 떠 있는(아직 안 맞은) 구슬을 표시 모델에 옮긴다(살랑임·바람 밀림이 반영된 위치). 픽업 수만큼 훑을 뿐 할당은 없다.
func _sync_orb_visual() -> void:
	for pickup in _pickups:
		if bool(pickup.get("consumed", false)) or str(pickup.get("kind", "")) != KIND_MAGNET_ORB:
			continue
		_magnet.set_orb(
			true,
			_live_position(pickup),
			float(pickup.get("draw_radius", TowerAscentTuning.ROUTE_MAGNET_ORB_DRAW_RADIUS))
		)
		return
	_magnet.set_orb(false)


# 경로 보너스 움직임(사용자 2026-10-07): 흐름이 경로 틱마다 공 이동·자석 진행보다 먼저 부른다.
# wind_model = 서브 런타임의 지금 바람, enabled = 실제 전투 소유자(픽스처는 거짓), targets = 이 경로의 노드,
# width = 지금 플레이필드 폭(바람 밀림이 튕기는 벽).
func advance_wind_sway(
	delta: float,
	wind_model: Dictionary,
	enabled: bool,
	targets: Array[Dictionary],
	width: float = 0.0
) -> void:
	_sway_targets = targets
	_sway.advance(delta, wind_model, enabled, width)


func is_wind_sway_active() -> bool:
	return _sway.is_active()


func get_wind_sway_debug_snapshot() -> Dictionary:
	return _sway.get_debug_snapshot()


# 지금 보이는 자리 = 자리 + 살랑임(+ 바람이 불면 밀림). 픽스처 흐름이면 자리 그대로.
func _live_position(pickup: Dictionary) -> Vector2:
	var seat := _vector2(pickup.get("position", Vector2.ZERO))
	if not _sway.is_active():
		return seat
	var offset: Vector2 = _sway.offset_for(
		seat,
		str(pickup.get("id", "")),
		float(pickup.get("draw_radius", TowerAscentTuning.TEMP_ROUTE_PICKUP_DRAW_RADIUS)),
		_sway_corridor_clearance(seat)
	)
	return seat + offset


# 직선 통로(발사 지점 -> 각 노드)에서 자리까지 배치 최소 간격을 빼고 남는 거리(px, 노드가 없으면 INF). 배치
# (_is_position_clear)와 같은 통로·같은 최소 간격이라, 기본 살랑임 동안에도 노드로 곧장 쏜 공은 보너스를 건드리지 않는다.
func _sway_corridor_clearance(seat: Vector2) -> float:
	var clearance := INF
	for target in _sway_targets:
		clearance = minf(clearance, _distance_to_segment(
			seat,
			TowerAscentTuning.TEMP_ROUTE_PICKUP_ROUTE_ORIGIN,
			_vector2(target.get("position", Vector2.ZERO))
		))
	if clearance == INF:
		return INF
	return clearance - TowerAscentTuning.TEMP_ROUTE_PICKUP_MIN_PATH_CENTER_GAP


# 개수 배율 적용(반올림, 기본 개수 밑으로는 내려가지 않는다).
static func scaled_pickup_count(base_count: int, count_scale: float) -> int:
	if base_count <= 0:
		return base_count
	return maxi(base_count, int(round(float(base_count) * maxf(1.0, count_scale))))


# 종류별 최종 개수 배율 = 공통 배율(삼라만상) × 종류 배율(취금결/낙성결). 미등록 종류·1 미만 값은 1.0.
static func kind_count_scale(count_scale: float, kind_count_scales: Dictionary, kind: String) -> float:
	return maxf(1.0, count_scale) * maxf(1.0, float(kind_count_scales.get(kind, 1.0)))


func _append_pickup(
	kind: String,
	index: int,
	targets: Array[Dictionary],
	rng: RandomNumberGenerator,
	item_name: String = "",
	width: float = TowerAscentTuning.PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH
) -> bool:
	var position := _find_position(targets, rng, width)
	if position == Vector2.INF:
		return false
	var amount := (
		TowerAscentTuning.ROUTE_PICKUP_GOLD_AMOUNT
		if kind == KIND_GOLD
		else 1
	)
	var is_orb := kind == KIND_MAGNET_ORB
	var pickup := {
		"id": "route_pickup_%s_%02d" % [kind, index],
		"kind": kind,
		"position": position,
		"draw_radius": (
			TowerAscentTuning.ROUTE_MAGNET_ORB_DRAW_RADIUS
			if is_orb
			else TowerAscentTuning.TEMP_ROUTE_PICKUP_DRAW_RADIUS
		),
		"hit_radius": (
			TowerAscentTuning.ROUTE_MAGNET_ORB_HIT_RADIUS
			if is_orb
			else TowerAscentTuning.TEMP_ROUTE_PICKUP_HIT_RADIUS
		),
		"amount": amount,
		"consumed": false,
	}
	if not item_name.is_empty():
		pickup["item_name"] = item_name
	_pickups.append(pickup)
	return true


func _find_position(
	targets: Array[Dictionary],
	rng: RandomNumberGenerator,
	width: float = TowerAscentTuning.PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH
) -> Vector2:
	var placement_rect := TowerAscentTuning.route_pickup_placement_rect(width)
	for _attempt in range(TowerAscentTuning.TEMP_ROUTE_PICKUP_PLACEMENT_ATTEMPTS):
		var candidate := Vector2(
			rng.randf_range(placement_rect.position.x, placement_rect.end.x),
			rng.randf_range(placement_rect.position.y, placement_rect.end.y)
		)
		if _is_position_clear(candidate, targets):
			return candidate

	var step := TowerAscentTuning.TEMP_ROUTE_PICKUP_FALLBACK_GRID_STEP
	var row_count := maxi(1, int(floor(placement_rect.size.y / step.y)) + 1)
	var column_count := maxi(1, int(floor(placement_rect.size.x / step.x)) + 1)
	var candidate_count := row_count * column_count
	var start_index := rng.randi_range(0, maxi(0, candidate_count - 1))
	for offset in range(candidate_count):
		var candidate_index := (start_index + offset) % candidate_count
		var row := floori(float(candidate_index) / float(column_count))
		var column := candidate_index % column_count
		var fallback_position := Vector2(
			minf(placement_rect.end.x, placement_rect.position.x + float(column) * step.x),
			minf(placement_rect.end.y, placement_rect.position.y + float(row) * step.y)
		)
		if _is_position_clear(fallback_position, targets):
			return fallback_position
	return Vector2.INF


func _is_position_clear(position: Vector2, targets: Array[Dictionary]) -> bool:
	for pickup in _pickups:
		var other_position := _vector2(pickup.get("position", Vector2.ZERO))
		if position.distance_to(other_position) < TowerAscentTuning.TEMP_ROUTE_PICKUP_MIN_CENTER_GAP:
			return false
	for target in targets:
		var target_position := _vector2(target.get("position", Vector2.ZERO))
		if position.distance_to(target_position) < TowerAscentTuning.TEMP_ROUTE_PICKUP_MIN_TARGET_CENTER_GAP:
			return false
		if _distance_to_segment(
			position,
			TowerAscentTuning.TEMP_ROUTE_PICKUP_ROUTE_ORIGIN,
			target_position
		) < TowerAscentTuning.TEMP_ROUTE_PICKUP_MIN_PATH_CENTER_GAP:
			return false
	return true


func _eligible_active_candidates(candidates: Array[Dictionary]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for candidate in candidates:
		if (
			str(candidate.get("type", "")).to_lower() == "active"
			and not str(candidate.get("name", "")).is_empty()
			and float(candidate.get("chance", 0.0)) > 0.0
		):
			result.append(candidate)
	return result


func _pick_weighted_active_candidate(
	candidates: Array[Dictionary],
	unit_roll: float
) -> Dictionary:
	var total_weight := 0.0
	for candidate in candidates:
		total_weight += maxf(0.0, float(candidate.get("chance", 0.0)))
	if total_weight <= 0.0:
		return {}
	var remaining := clampf(unit_roll, 0.0, 0.999999) * total_weight
	for candidate in candidates:
		remaining -= maxf(0.0, float(candidate.get("chance", 0.0)))
		if remaining <= 0.0:
			return candidate.duplicate(true)
	return candidates.back().duplicate(true)


func _placement_failure(previous_rng_state: Dictionary) -> Dictionary:
	clear_route()
	return {
		"accepted": false,
		"reason": "pickup_placement_failed",
		"gameplay_rng_state": previous_rng_state.duplicate(true),
	}


func _distance_to_segment(
	point: Vector2,
	segment_start: Vector2,
	segment_end: Vector2
) -> float:
	var segment := segment_end - segment_start
	var length_squared := segment.length_squared()
	if length_squared <= 0.0001:
		return point.distance_to(segment_start)
	var ratio := clampf((point - segment_start).dot(segment) / length_squared, 0.0, 1.0)
	return point.distance_to(segment_start + segment * ratio)


func _vector2(value: Variant) -> Vector2:
	return value as Vector2 if value is Vector2 else Vector2.ZERO

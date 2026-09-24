extends RefCounted

const CommandoSupplyDropAircraftLifecycleState := preload("res://scripts/characters/commando_supply_drop_aircraft_lifecycle_state.gd")
const CommandoSupplyDropCollectibleState := preload("res://scripts/characters/commando_supply_drop_collectible_state.gd")

const PAYLOAD_MIN_Y := 15.0
const PAYLOAD_MAX_Y := 735.0
# 해동청 보따리는 위에서 바닥까지 떨어지므로 투하 구간은 공유 HUD 장애물(hud_rope_context 가 조작 config 에 싣는
# hud_obstacles) **전부**가 막는다: 상단 보스 스킬카드 레일·보스 활주구슬만이 아니라 하단 기력 구슬·초식 구슬·플레이어
# 활주구슬·아이템 트레이까지(사용자 2026-09-24: 첫 구현이 상단만 봐서 보따리가 하단 초식 구슬 위로 떨어졌다).
# 보따리 그림 반폭(v2 한지 낙하산 폭 46.8 그리기 px, 프레젠테이션 배치 실측)과 흔들림 진폭만큼 더 들여,
# 떨어지는 내내 그림이 구슬 안쪽 끝을 넘지 않게 한다.
const DROP_ZONE_PAYLOAD_HALF_WIDTH := 24.0
const DROP_ZONE_DEP_KEYS := [
	"commando_supply_drop_aircraft_center_min_x",
	"commando_supply_drop_aircraft_center_max_x",
	"commando_supply_drop_center_min_x",
	"commando_supply_drop_center_max_x",
]
# 마지막으로 구간을 계산한 공유 장애물 목록(동일성 비교용)·폭·결과. 목록은 Vector2/Rect2 값만 담는다.
static var _drop_zone_cache_obstacles: Array = []
static var _drop_zone_cache_width := 0.0
static var _drop_zone_cache := Vector2.ZERO


static func build_collision_context(deps: Dictionary) -> Dictionary:
	var context_value: Variant = deps.get("commando_supply_drop_collision_context", {})
	var context: Dictionary = context_value.duplicate(true) if context_value is Dictionary else {}
	var active_item_runtime: Object = deps.get("active_item_runtime", null)
	if active_item_runtime == null or not active_item_runtime.has_method("get_ball_collision_context"):
		return context
	var active_item_context_value: Variant = active_item_runtime.get_ball_collision_context()
	if active_item_context_value is Dictionary and not (active_item_context_value as Dictionary).is_empty():
		context.merge(active_item_context_value as Dictionary, true)
	return context


# 해동청 투하 범위(사용자 결정 2026-09-22 "스킬카드 내측 ~ 보스 활주구슬 내측", 9/24 "구슬 내측을 벗어남" 정정):
# 풀블리드 전장에서 물자는 좌우 HUD(카드 레일·구슬 무리) 안쪽 끝 사이에만 떨어진다(resolve_hud_drop_zone).
# 항공기 투하 게이트(타이머는 구간 위에서만 흐르고 투하도 구간 위에서만)와 낙하 지점 클램프가 같은 구간을 읽도록
# 두 키 쌍을 함께 싣고, 전장 폭도 같이 실어 항공기 끝점·낙하 흔들림 클램프가 760 상수로 되돌아가지 않게 한다.
# 장애물은 공 범퍼와 같은 공유 목록에서 읽으므로 그린 자리 = 투하 구간(GRT-022 방향).
# 760 레거시(HUD 가 전장 밖 필러)는 목록이 없어 키 집합·값 모두 종전 기본을 유지한다.
static func apply_drop_zone_deps(config: Dictionary, deps: Dictionary) -> void:
	var play_width: float = max(1.0, float(config.get("width", deps.get(
		"play_width",
		CommandoSupplyDropAircraftLifecycleState.DEFAULT_PLAY_WIDTH
	))))
	deps["play_width"] = play_width
	# 공유 목록은 레이아웃이 바뀔 때까지 같은 읽기 전용 인스턴스이므로 프레임당 재스캔 대신 동일성으로 캐시한다.
	var obstacles: Variant = config.get("hud_obstacles", null)
	var zone: Vector2
	if obstacles is Array and is_same(obstacles, _drop_zone_cache_obstacles) and play_width == _drop_zone_cache_width:
		zone = _drop_zone_cache
	else:
		zone = resolve_hud_drop_zone(obstacles, play_width)
		_drop_zone_cache_obstacles = obstacles if obstacles is Array else []
		_drop_zone_cache_width = play_width
		_drop_zone_cache = zone
	if zone.x >= zone.y:
		for key in DROP_ZONE_DEP_KEYS:
			deps.erase(key)
		return
	for key in DROP_ZONE_DEP_KEYS:
		deps[key] = zone.x if str(key).ends_with("_min_x") else zone.y


# 보따리 중심 x 구간. 장애물을 전장 가운데 기준 좌/우로 나눠 왼쪽은 가장 오른쪽 끝, 오른쪽은 가장 왼쪽 끝을
# 안쪽 경계로 삼고(1334 호란 5칸: 왼쪽 = 초식 구슬 278.7, 오른쪽 = 두 활주구슬 1188) 그림 반폭 + 흔들림만큼 들인다.
# 한쪽에 장애물이 없으면(픽스처 등) 그쪽은 안전 여백, 목록이 아예 없으면 빈 구간(760 레거시 = 키 없음).
static func resolve_hud_drop_zone(obstacles: Variant, play_width: float) -> Vector2:
	if not (obstacles is Array) or (obstacles as Array).is_empty():
		return Vector2.ZERO
	var safe_margin: float = CommandoSupplyDropCollectibleState.COLLECTIBLE_DROP_SAFE_MARGIN
	var inset: float = DROP_ZONE_PAYLOAD_HALF_WIDTH + CommandoSupplyDropCollectibleState.COLLECTIBLE_DROP_SWAY_AMOUNT
	var middle: float = play_width * 0.5
	var left: float = -INF
	var right: float = INF
	for obstacle in obstacles:
		if not (obstacle is Dictionary):
			continue
		var span: Vector2 = get_obstacle_x_span(obstacle)
		if span.x > span.y:
			continue
		if (span.x + span.y) * 0.5 < middle:
			left = maxf(left, span.y)
		else:
			right = minf(right, span.x)
	if left == -INF and right == INF:
		return Vector2.ZERO
	left = safe_margin if left == -INF else left + inset
	right = play_width - safe_margin if right == INF else right - inset
	return Vector2(clampf(left, 0.0, play_width), clampf(right, 0.0, play_width))


# 원(center/radius) 또는 rect 장애물의 가로 구간. 면적 없는 rect 는 빈 구간(x > y)으로 돌려 건너뛰게 한다.
static func get_obstacle_x_span(obstacle: Dictionary) -> Vector2:
	if str(obstacle.get("shape", "")) == "circle":
		var center: Vector2 = obstacle.get("center", Vector2.ZERO)
		var radius: float = float(obstacle.get("radius", 0.0))
		return Vector2(center.x - radius, center.x + radius)
	var rect: Rect2 = obstacle.get("rect", Rect2())
	if not rect.has_area():
		return Vector2(1.0, 0.0)
	return Vector2(rect.position.x, rect.end.x)


static func get_payload_spawn_position(aircraft_pos: Vector2, deps: Dictionary = {}) -> Vector2:
	var bounds: Vector2 = get_payload_center_bounds(deps)
	var offset: Vector2 = CommandoSupplyDropAircraftLifecycleState.PAYLOAD_SPAWN_OFFSET
	return Vector2(
		clamp(aircraft_pos.x + offset.x, bounds.x, bounds.y),
		clamp(aircraft_pos.y + offset.y, PAYLOAD_MIN_Y, PAYLOAD_MAX_Y)
	)


static func get_payload_center_bounds(deps: Dictionary = {}) -> Vector2:
	var default_play_width: float = CommandoSupplyDropAircraftLifecycleState.DEFAULT_PLAY_WIDTH
	var play_width: float = max(1.0, float(deps.get("play_width", deps.get("width", default_play_width))))
	var safe_margin: float = CommandoSupplyDropCollectibleState.COLLECTIBLE_DROP_SAFE_MARGIN
	var min_x: float = clamp(
		float(deps.get("commando_supply_drop_center_min_x", safe_margin)),
		0.0,
		play_width
	)
	var max_x: float = clamp(
		float(deps.get("commando_supply_drop_center_max_x", play_width - safe_margin)),
		0.0,
		play_width
	)
	if max_x < min_x:
		var center_x: float = play_width * 0.5
		return Vector2(center_x, center_x)
	return Vector2(min_x, max_x)

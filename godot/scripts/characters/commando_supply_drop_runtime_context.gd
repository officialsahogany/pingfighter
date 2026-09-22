extends RefCounted

const CommandoSupplyDropAircraftLifecycleState := preload("res://scripts/characters/commando_supply_drop_aircraft_lifecycle_state.gd")
const CommandoSupplyDropCollectibleState := preload("res://scripts/characters/commando_supply_drop_collectible_state.gd")

const PAYLOAD_MIN_Y := 15.0
const PAYLOAD_MAX_Y := 735.0
# 해동청 투하 구간을 읽는 공유 HUD 장애물 id(hud_rope_context 가 조작 config 에 싣는 hud_obstacles):
# 왼쪽 = 보스 스킬카드 면·트레이 캡 rect 의 오른쪽 끝, 오른쪽 = 보스 활주구슬 원의 왼쪽 끝.
const DROP_ZONE_LEFT_OBSTACLE_PREFIXES := ["boss_card_", "boss_tray_cap_"]
const DROP_ZONE_RIGHT_OBSTACLE_ID := "boss_orb"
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


# 해동청 투하 범위(사용자 결정 2026-09-22): 풀블리드 전장에서 물자는 왼쪽 보스 스킬카드 레일 안쪽
# 가장자리 ~ 오른쪽 보스 활주구슬 안쪽 가장자리 사이에만 떨어진다. 항공기 투하 게이트(타이머는 구간
# 위에서만 흐르고 투하도 구간 위에서만)와 낙하 지점 클램프가 같은 구간을 읽도록 두 키 쌍을 함께
# 싣고, 전장 폭도 같이 실어 항공기 끝점·낙하 흔들림 클램프가 760 상수로 되돌아가지 않게 한다.
# 레일/구슬 rect 는 공 범퍼와 같은 공유 목록에서 읽으므로 그린 자리 = 투하 구간(GRT-022 방향).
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


# 한쪽만 있는 목록(카드 없는 층·픽스처)은 그쪽만 안전 여백으로 대체하고, 목록이 아예 없으면 빈 구간.
static func resolve_hud_drop_zone(obstacles: Variant, play_width: float) -> Vector2:
	if not (obstacles is Array) or (obstacles as Array).is_empty():
		return Vector2.ZERO
	var safe_margin: float = CommandoSupplyDropCollectibleState.COLLECTIBLE_DROP_SAFE_MARGIN
	var left: float = -INF
	var right: float = INF
	for obstacle in obstacles:
		if not (obstacle is Dictionary):
			continue
		var id: String = str(obstacle.get("id", ""))
		if id == DROP_ZONE_RIGHT_OBSTACLE_ID:
			var center: Vector2 = obstacle.get("center", Vector2.ZERO)
			right = minf(right, center.x - float(obstacle.get("radius", 0.0)))
			continue
		for prefix in DROP_ZONE_LEFT_OBSTACLE_PREFIXES:
			if id.begins_with(prefix):
				var rect: Rect2 = obstacle.get("rect", Rect2())
				left = maxf(left, rect.end.x)
				break
	if left == -INF and right == INF:
		return Vector2.ZERO
	if left == -INF:
		left = safe_margin
	if right == INF:
		right = play_width - safe_margin
	return Vector2(clampf(left, 0.0, play_width), clampf(right, 0.0, play_width))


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

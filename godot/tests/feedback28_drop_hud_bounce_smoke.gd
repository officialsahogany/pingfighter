extends SceneTree

# 피드백28 B2·B3(2026-09-17): 전투 노드의 낙하물이 HUD 장애물을 벽으로 본다.
# B2 무혼(starpoint) 드랍: 기력구슬·활주구슬·초식구슬에 닿으면 통통 튕기며(감쇠 반사) 아래로 떨어진다 → 구슬 뒤(패들이
#    못 닿는 자리)로 들어가 사라지지 않는다. 7개 스테이지 상태가 효과 컨텍스트의 hud_obstacles(프레임 공유 목록)를 넘긴다.
# B3 액티브 아이템 드랍: 기력구슬·활주구슬·아이템 슬롯·스킬카드·초식구슬에 닿으면 벽과 같이 완전 반사(튕김 횟수 +1).
# 공용 기하 HudObstacleBounce 는 A1 팽이 헬퍼도 같이 쓴다.
const Bounce := preload("res://scripts/hud/hud_obstacle_bounce.gd")
const DropMotion := preload("res://scripts/stages/common/starpoint_drop_motion_state.gd")
const TopMotion := preload("res://scripts/stages/stage1/stage1_dalji_spinning_top_motion.gd")
const FieldItemMotion := preload("res://scripts/items/active_item_field_item_motion.gd")
const PickupFlow := preload("res://scripts/items/active_item_field_pickup_flow.gd")
const EffectsContext := preload("res://scripts/core/battle_update_effects_owner_context_builder.gd")
const FrameCache := preload("res://scripts/hud/hud_obstacle_frame_cache.gd")
const Stage6Starpoints := preload("res://scripts/stages/stage6/stage6_tetriser_starpoint_state.gd")

const WIDTH := 1334.0
const HEIGHT := 750.0
# 와이드 전장의 기력구슬(왼쪽 아래) 원 장애물과 스킬카드 사각 장애물(픽스처 형태와 같은 키).
const GAUGE_ORB := {"id": "player_gauge", "shape": "circle", "center": Vector2(120.0, 690.0), "radius": 70.0}
const SKILL_CARD := {"id": "skill_card_0", "shape": "rect", "rect": Rect2(20.0, 200.0, 110.0, 40.0)}

var _failures: Array[String] = []


class Owner extends RefCounted:
	var values: Dictionary = {"playfield_width": WIDTH, "current_stage": 1, "player_pos": Vector2(600.0, 700.0), "player_paddle_width": 155.0, "player_paddle_height": 50.0, "boss_pos": Vector2(600.0, 25.0), "active_item_slots": []}
	func _get(key: StringName) -> Variant:
		return values.get(str(key), null)
	func _set(key: StringName, value: Variant) -> bool:
		values[str(key)] = value
		return true


class Registry extends RefCounted:
	var modules: Dictionary = {}
	func get_instance(key: String) -> Object:
		return modules.get(key, null)
	func get_cached_instance(key: String) -> Object:
		return modules.get(key, null)


func _init() -> void:
	_geometry()
	_starpoint_drop_bounces()
	_starpoint_drop_without_obstacles_unchanged()
	_field_item_reflects()
	_effects_context_and_stage_states()
	_pickup_flow_passes_obstacles()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback28_drop_hud_bounce_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _geometry() -> void:
	# 원: 위에서 떨어지는 점이 구슬 꼭대기에 닿으면 위로 밀려나고 y 속도만 감쇠 반사.
	var hit: Dictionary = Bounce.reflect(Vector2(120.0, 615.0), Vector2(0.0, 6.0), 12.0, [GAUGE_ORB], 0.5)
	_expect(str(hit.obstacle_id) == "player_gauge" and Vector2(hit.pos).is_equal_approx(Vector2(120.0, 608.0)) and Vector2(hit.vel).is_equal_approx(Vector2(0.0, -3.0)), "circle: pushed to the tangent, vertical speed reflected with restitution 0.5 (%s)" % [hit])
	# 접선 방향 속도는 보존, 나가는 중이면 무변.
	var leaving: Dictionary = Bounce.reflect(Vector2(120.0, 615.0), Vector2(3.0, -6.0), 12.0, [GAUGE_ORB], 0.5)
	_expect(Vector2(leaving.vel).is_equal_approx(Vector2(3.0, -6.0)) and str(leaving.obstacle_id) == "player_gauge", "leaving the circle keeps its velocity but still reports the contact")
	# 사각: 가장 얕은 축으로 밀어내고 완전 반사(restitution 1).
	var rect_hit: Dictionary = Bounce.reflect(Vector2(75.0, 195.0), Vector2(1.0, 5.0), 10.0, [SKILL_CARD], 1.0)
	_expect(str(rect_hit.obstacle_id) == "skill_card_0" and Vector2(rect_hit.pos).is_equal_approx(Vector2(75.0, 190.0)) and Vector2(rect_hit.vel).is_equal_approx(Vector2(1.0, -5.0)), "rect: pushed above the card, vertical speed fully reflected (%s)" % [rect_hit])
	var miss: Dictionary = Bounce.reflect(Vector2(600.0, 400.0), Vector2(0.0, 5.0), 12.0, [GAUGE_ORB, SKILL_CARD], 1.0)
	_expect(str(miss.obstacle_id).is_empty() and Vector2(miss.vel) == Vector2(0.0, 5.0), "no overlap: no contact")
	# A1 팽이 헬퍼는 같은 기하를 쓴다.
	var top := {"x": 120.0, "y": 615.0, "vx": 0.0, "vy": 6.0}
	_expect(TopMotion.bounce_off_hud_obstacles(top, [GAUGE_ORB], 12.0) == "player_gauge" and is_equal_approx(float(top.vy), -6.0) and is_equal_approx(float(top.y), 608.0), "the spinning top helper delegates to the shared geometry (full reflection)")


func _run_drop(obstacles: Array, frames: int) -> Dictionary:
	var drop := {"pos": Vector2(120.0, 420.0), "vel": Vector2(0.0, 0.0), "life": 600.0, "size": 12.0}
	var bounces := 0
	var alive := true
	var last_pos := Vector2.ZERO
	for frame in range(frames):
		alive = DropMotion.update_drop(drop, 1.0, 0.0, WIDTH, HEIGHT, 12.0, 12.0, 0.25, 0.7, obstacles)
		if not alive:
			break
		last_pos = drop.pos
		if drop.has("hud_bounce_id"):
			bounces += 1
	return {"alive": alive, "drop": drop, "bounces": bounces, "last_pos": last_pos}


func _starpoint_drop_bounces() -> void:
	var run := _run_drop([GAUGE_ORB], 600)
	var drop: Dictionary = run.drop
	_expect(int(run.bounces) > 0 and str(drop.get("hud_bounce_id", "")) == "player_gauge", "a starpoint falling onto the gauge orb touches it (%d contact frames)" % int(run.bounces))
	# 첫 접촉 직후 위로 튕긴다(통통).
	var probe := {"pos": Vector2(120.0, 606.0), "vel": Vector2(0.0, 8.0), "life": 600.0, "size": 12.0}
	DropMotion.update_drop(probe, 1.0, 0.0, WIDTH, HEIGHT, 12.0, 12.0, 0.25, 0.7, [GAUGE_ORB])
	_expect(Vector2(probe.vel).y < 0.0 and Vector2(probe.vel).y > -8.0 and Vector2(probe.pos).y <= 608.0 + 0.01, "contact bounces the starpoint upward with damping (vel %s pos %s)" % [probe.vel, probe.pos])
	# 결국 구슬 옆으로 굴러 떨어져 전장 아래로 나간다(구슬 안에 머물지 않는다).
	_expect(not bool(run.alive), "the starpoint eventually falls past the bottom instead of sitting inside the orb")
	var last: Vector2 = run.last_pos
	_expect(last.distance_to(GAUGE_ORB.center) >= float(GAUGE_ORB.radius) + 12.0 - 0.5, "it never rests inside the orb (last pos %s)" % last)
	_expect(is_equal_approx(DropMotion.HUD_BOUNCE_RESTITUTION, 0.55), "drop restitution 0.55 (bouncy, damped)")


func _starpoint_drop_without_obstacles_unchanged() -> void:
	var run := _run_drop([], 600)
	var drop: Dictionary = run.drop
	_expect(int(run.bounces) == 0 and not drop.has("hud_bounce_id"), "without obstacles the drop never reports a HUD contact")
	var legacy := {"pos": Vector2(120.0, 606.0), "vel": Vector2(0.0, 8.0), "life": 600.0, "size": 12.0}
	DropMotion.update_drop(legacy, 1.0, 0.0, WIDTH, HEIGHT, 12.0, 12.0, 0.25, 0.7)
	_expect(Vector2(legacy.vel).y > 8.0 and Vector2(legacy.pos).y > 606.0, "the default argument keeps the legacy (760) fall unchanged")


func _field_item_reflects() -> void:
	var motion: Object = FieldItemMotion.new()
	motion.field_width = WIDTH
	var item: Dictionary = motion.build_field_item({"name": "grenade"}, Vector2(75.0, 170.0))
	item["velocity"] = Vector2(0.0, 4.0)
	item["spawn_skip_update_once"] = false
	var player_rect := Rect2(600.0, 700.0, 155.0, 50.0)
	var bounces_before: int = int(item.bounce_count)
	for frame in range(12):
		motion.advance_field_item_in_place(item, player_rect, {}, 1.0 / 60.0, [SKILL_CARD])
	_expect(str(item.get("hud_bounce_id", "")) == "skill_card_0" and Vector2(item.velocity).y < 0.0 and Vector2(item.position).y <= 190.0 + 0.01, "an item drop falling onto the skill card reflects like a wall (vel %s pos %s)" % [item.velocity, item.position])
	_expect(int(item.bounce_count) == bounces_before + 1, "the HUD reflection counts as one bounce (%d)" % int(item.bounce_count))
	var free: Dictionary = motion.build_field_item({"name": "grenade"}, Vector2(75.0, 170.0))
	free["velocity"] = Vector2(0.0, 4.0)
	free["spawn_skip_update_once"] = false
	for frame in range(12):
		motion.advance_field_item_in_place(free, player_rect, {}, 1.0 / 60.0)
	_expect(not free.has("hud_bounce_id") and Vector2(free.velocity).y > 0.0, "without obstacles (760) the item keeps falling through the card area")


func _effects_context_and_stage_states() -> void:
	# 효과 컨텍스트는 프레임 공유 목록을 그대로 싣고(복사 없음), 캐시가 없으면 빈 배열.
	var owner := Owner.new()
	var registry := Registry.new()
	var empty: Dictionary = EffectsContext.new().build_context(owner, registry, "smasher", {})
	_expect(empty.has("hud_obstacles") and (empty.hud_obstacles as Array).is_empty(), "no frame cache: empty obstacle list")
	var cache: Object = FrameCache.new()
	registry.modules[FrameCache.MODULE_KEY] = cache
	var context: Dictionary = EffectsContext.new().build_context(owner, registry, "smasher", {})
	var shared: Array = cache.get_obstacles(owner, WIDTH, HEIGHT)
	_expect(not shared.is_empty() and is_same(context.hud_obstacles, shared), "the effects context carries the shared frame-cache list (%d obstacles, same instance)" % shared.size())
	# 7개 스테이지 상태의 호출부 계약: context.get("hud_obstacles", []) 를 update_drop 에 넘긴다.
	for path in ["res://scripts/stages/stage1/stage1_balloon_starpoint_state.gd", "res://scripts/stages/stage2/stage2_starpoint_coordinator.gd",
			"res://scripts/stages/stage3/stage3_starpoint_state.gd", "res://scripts/stages/stage4/stage4_bird_starpoint_state.gd",
			"res://scripts/stages/stage5/stage5_hongryun_state.gd", "res://scripts/stages/stage6/stage6_tetriser_starpoint_state.gd",
			"res://scripts/stages/stage7/stage7_akamu_starpoint_state.gd"]:
		var source: String = FileAccess.get_file_as_string(path)
		var call_at := source.find("StarpointDropMotionState.update_drop(")
		var close_at := source.find("):", call_at)
		_expect(call_at >= 0 and close_at > call_at and source.substr(call_at, close_at - call_at).contains('context.get("hud_obstacles", [])'), "%s passes the HUD obstacle list into update_drop" % path.get_file())
	# 실제 상태 하나(6층 테트리서 무혼)를 컨텍스트로 돌려 구슬 위에서 튕기는지 본다.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var state: Object = Stage6Starpoints.new(rng)
	state.field_width = WIDTH
	state.spawn(Vector2(120.0, 560.0))
	var drop: Dictionary = state._drops[0]
	drop["vel"] = Vector2(0.0, 8.0)
	var stage_context := {"hud_obstacles": [GAUGE_ORB], "player_pos": Vector2(600.0, 700.0), "player_paddle_size": Vector2(155.0, 50.0), "width": WIDTH, "play_left": 0.0, "play_right": WIDTH}
	var touched := false
	for frame in range(40):
		state.update(1.0, stage_context, {})
		if state._drops.is_empty():
			break
		if state._drops[0].has("hud_bounce_id"):
			touched = true
			break
	_expect(touched, "the stage-6 starpoint state feeds the context obstacles into the drop (bounce on the gauge orb)")


func _pickup_flow_passes_obstacles() -> void:
	# 호출자 경로(GRT-048): pickup flow 가 motion.get_hud_obstacles 로 목록을 얻어 advance 에 넘긴다.
	var owner := Owner.new()
	var registry := Registry.new()
	registry.modules[FrameCache.MODULE_KEY] = FrameCache.new()
	var motion: Object = FieldItemMotion.new()
	motion.field_width = WIDTH
	var obstacles: Array = motion.get_hud_obstacles(owner, registry)
	_expect(not obstacles.is_empty(), "field item motion reads the shared obstacle list (%d)" % obstacles.size())
	var card: Dictionary = {}
	for obstacle in obstacles:
		if str(obstacle.get("shape", "")) != "circle" and (obstacle.get("rect", Rect2()) as Rect2).has_area():
			card = obstacle
			break
	_expect(not card.is_empty(), "the shared list includes a rect obstacle (%s)" % [obstacles.map(func(o): return o.get("id", ""))])
	if card.is_empty():
		return
	var rect: Rect2 = card.rect
	var item: Dictionary = motion.build_field_item({"name": "grenade"}, Vector2(rect.get_center().x, rect.position.y - 30.0))
	item["velocity"] = Vector2(0.0, 4.0)
	item["spawn_skip_update_once"] = false
	var items: Array[Dictionary] = [item]
	var flow: Object = PickupFlow.new()
	for frame in range(12):
		items = flow.update_field_items(owner, registry, items, motion, 1.0 / 60.0, Callable(), Callable())
	_expect(items.size() == 1 and not str(items[0].get("hud_bounce_id", "")).is_empty() and Vector2(items[0].velocity).y < 0.0, "the production pickup flow reflects the item off a HUD rect (%s)" % [items[0].get("hud_bounce_id", "")])

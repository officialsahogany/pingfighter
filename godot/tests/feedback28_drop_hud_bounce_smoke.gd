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
const Layout := preload("res://scripts/hud/battle_hud_obstacle_layout.gd")
const RopeContext := preload("res://scripts/hud/hud_rope_context.gd")
const RopeSpan := preload("res://scripts/characters/hud_rope_bounce_resolver.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const WIDTH := 1334.0
const HEIGHT := 750.0
const PADDLE_WIDTH := 155.0
const PADDLE_HEIGHT := 50.0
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
	_starpoint_drop_sheds_toward_arena()
	_starpoint_drop_trapped_escape()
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
	_expect(Vector2(legacy.vel).x == 0.0 and not legacy.has("hud_contact_time"), "without obstacles there is no arena shed either")


func _real_obstacles(character: String, slots: int, capacity: int = 3) -> Array:
	return Layout.new().build_obstacles(WIDTH, HEIGHT, {"selected_character_type": character, "max_slots": slots, "item_capacity": capacity})


# hud_rope_context.apply 와 같은 식: 패들 줄 띠에 걸친 장애물이 패들 가장자리를 막는다 → 무혼 중심이 패들에 닿는 x 범위.
func _paddle_reach(obstacles: Array, lane_y: float) -> Vector2:
	var band := Rect2(0.0, lane_y, WIDTH, PADDLE_HEIGHT)
	var left := PADDLE_WIDTH * 0.5
	var right := WIDTH - PADDLE_WIDTH * 0.5
	for obstacle: Dictionary in obstacles:
		var span := RopeSpan.horizontal_span(obstacle, band)
		if span.x <= span.y:
			if (span.x + span.y) * 0.5 < WIDTH * 0.5:
				left = maxf(left, span.y + PADDLE_WIDTH * 0.5)
			else:
				right = minf(right, span.x - PADDLE_WIDTH * 0.5)
	return Vector2(left - PADDLE_WIDTH * 0.5 - 12.0, right + PADDLE_WIDTH * 0.5 + 12.0)


# 패들 줄을 처음 지날 때까지(또는 수명 600 끝까지) 돌린다. fell=false 면 HUD 위에 멈춘 채 수명이 다했다.
func _run_to_lane(start: Vector2, start_vel: Vector2, obstacles: Array, fps_scale: float, lane_y: float) -> Dictionary:
	var drop := {"pos": start, "vel": start_vel, "life": 600.0, "size": 12.0, "float_timer": start.x * 0.37}
	var escaped := false
	var max_x := start.x
	var min_x := start.x
	while true:
		var before: Vector2 = drop.pos
		if not DropMotion.update_drop(drop, fps_scale, 0.0, WIDTH, HEIGHT, 12.0, 12.0, 0.25, 0.7, obstacles):
			return {"fell": false, "pos": before, "touched": drop.has("hud_bounce_id"), "escaped": escaped}
		var pos: Vector2 = drop.pos
		escaped = escaped or drop.has("hud_escape")
		max_x = maxf(max_x, pos.x)
		min_x = minf(min_x, pos.x)
		if before.y < lane_y and pos.y >= lane_y:
			return {"fell": true, "lane_x": pos.x, "touched": drop.has("hud_bounce_id"), "escaped": escaped,
				"life": float(drop.life), "max_x": max_x, "min_x": min_x}
	return {}


# 2026-09-25 실플레이 "무혼이 떨어지다가 초식구슬에 걸림": 실제 와이드 배치에서 벽-첫 초식구슬 홈(스매셔 17px·세린 10px)과
# 초식구슬 사이 골짜기(18.5px)가 무혼 지름 24px 보다 좁아 멈췄다(기준선 캐릭터당 ~200/1300 낙하가 수명 끝까지 정지,
# 홈을 비집고 빠진 무혼은 기력구슬 뒤 패들이 못 닿는 구석으로). HUD 장애물은 무혼을 전장 쪽으로만 흘려보낸다.
func _starpoint_drop_sheds_toward_arena() -> void:
	var lane_y := WidthPolicy.get_player_lane_y(WIDTH, PADDLE_HEIGHT)
	# 판정식이 hud_rope_context 의 패들 경계와 같은지 먼저 대조한다(같은 공유 장애물 목록).
	var owner := Owner.new()
	owner.values["player_pos"] = Vector2(600.0, lane_y)
	var registry := Registry.new()
	var cache: Object = FrameCache.new()
	registry.modules[FrameCache.MODULE_KEY] = cache
	var rope_context := {"paddle_width": PADDLE_WIDTH, "paddle_height": PADDLE_HEIGHT}
	RopeContext.new().apply(rope_context, owner, registry, false)
	var shared: Array = cache.get_obstacles(owner, WIDTH, HEIGHT)
	var oracle := _paddle_reach(shared, lane_y)
	_expect(is_equal_approx(oracle.x, float(rope_context.get("player_rope_left", NAN)) - 12.0) and is_equal_approx(oracle.y, float(rope_context.get("player_rope_right", NAN)) + 12.0),
		"the paddle-reach oracle mirrors hud_rope_context (%s vs %s..%s)" % [oracle, rope_context.get("player_rope_left"), rope_context.get("player_rope_right")])

	# 스크린샷 재현: 왼쪽 벽을 타고 떨어진 무혼이 첫 초식구슬 위 V자 홈(기준선 (11.97, 579.2) 에서 영구 정지).
	var smasher := _real_obstacles("smasher", 5)
	var reach := _paddle_reach(smasher, lane_y)
	var orb0: Dictionary = smasher[1]
	_expect(str(orb0.id) == "skill_orb_0" and float(Vector2(orb0.center).x) - float(orb0.radius) < 24.0, "fixture: the first skill orb leaves a wall gap narrower than the drop (%s)" % [orb0])
	var wedge := _run_to_lane(Vector2(12.0, 420.0), Vector2.ZERO, smasher, 1.0, lane_y)
	_expect(bool(wedge.get("fell", false)) and float(wedge.get("lane_x", -1.0)) >= reach.x, "a starpoint sliding down the left wall is not caught in the wall/skill-orb wedge and reaches the paddle lane inside reach %s (%s)" % [reach, wedge])
	_expect(float(wedge.get("max_x", 0.0)) > float(Vector2(orb0.center).x), "it hops over the first skill orb toward the arena instead of slipping into the corner (%s)" % [wedge])
	_expect(float(wedge.get("life", 0.0)) > 300.0, "it gets out within five seconds of its ten-second life (%s)" % [wedge])
	# 홈 안에 멈춰 있던 자리에서 한 틱: 전장 쪽 가로 속도와 위로 튀는 속도를 얻고 벽 안쪽에 머문다.
	var pinned := {"pos": Vector2(11.97, 579.21), "vel": Vector2(0.0, 0.3), "life": 600.0, "size": 12.0, "float_timer": 0.0}
	DropMotion.update_drop(pinned, 1.0, 0.0, WIDTH, HEIGHT, 12.0, 12.0, 0.25, 0.7, smasher)
	_expect(str(pinned.get("hud_bounce_id", "")) == "skill_orb_0" and Vector2(pinned.vel).x >= DropMotion.HUD_SHED_MIN_SPEED_X - 0.001 and Vector2(pinned.vel).y <= -DropMotion.HUD_SHED_MIN_POP_Y + 0.001 and Vector2(pinned.pos).x >= 12.0 - 0.001,
		"a drop resting in the wedge is shed toward the arena with a hop (vel %s pos %s)" % [pinned.vel, pinned.pos])
	# 오른쪽: 활주구슬 벽쪽 면에 떨어진 무혼은 벽과 구슬 사이(패들 밖 구석)로 빠지지 않고 전장 쪽으로 넘어온다.
	var dash_side := _run_to_lane(Vector2(1296.0, 480.0), Vector2.ZERO, smasher, 1.0, lane_y)
	_expect(bool(dash_side.get("touched", false)) and bool(dash_side.get("fell", false)) and float(dash_side.get("lane_x", 9999.0)) <= reach.y, "a starpoint landing on the wall side of the dash orb comes back into paddle reach (%s, reach %s)" % [dash_side, reach])

	# 전수: 캐릭터 궤도(스매셔 205°/세린 195°)·슬롯 수·아이템 칸·틱 배율(144Hz·60Hz·30Hz 따라잡기)마다 HUD 에 닿은 무혼은
	# 모두 수명 안에 패들이 닿는 범위로 패들 줄을 지난다. 위에서 떨어진 무혼은 안전망(장애물 무시 탈출)을 쓰지 않는다.
	for layout_case: Array in [["smasher", 5, 3], ["viper", 5, 3], ["smasher", 6, 3], ["viper", 3, 6]]:
		var obstacles := _real_obstacles(layout_case[0], layout_case[1], layout_case[2])
		var case_reach := _paddle_reach(obstacles, lane_y)
		for fps_scale: float in [1.0, 60.0 / 144.0, 2.0]:
			var touched := 0
			var failures: Array[String] = []
			for spawn_y: float in [120.0, 480.0]:
				for spawn_vx: float in [-2.5, 0.0, 2.5]:
					var x := 0.0
					while x <= WIDTH:
						var run := _run_to_lane(Vector2(x, spawn_y), Vector2(spawn_vx, -3.0), obstacles, fps_scale, lane_y)
						if bool(run.touched):
							touched += 1
							var lane_x := float(run.get("lane_x", NAN))
							if not bool(run.fell) or lane_x < case_reach.x or lane_x > case_reach.y:
								failures.append("x=%d y=%d vx=%.1f -> %s" % [x, spawn_y, spawn_vx, run])
							elif spawn_y < 200.0 and bool(run.escaped):
								failures.append("x=%d y=%d vx=%.1f needed the trapped escape" % [x, spawn_y, spawn_vx])
						x += 18.0
			_expect(touched > 100 and failures.is_empty(), "%s slots=%d items=%d fps_scale=%.2f: every HUD-touching starpoint reaches paddle reach %s (%d touched, %d failed %s)" % [layout_case[0], layout_case[1], layout_case[2], fps_scale, case_reach, touched, failures.size(), failures.slice(0, 3)])


# 안전망: 장애물 안에서 생긴 무혼(아이템 트레이 블록 안)은 누적 접촉이 임계를 넘으면 장애물을 무시하고 전장 쪽으로 떠 흘러 나온다.
func _starpoint_drop_trapped_escape() -> void:
	var lane_y := WidthPolicy.get_player_lane_y(WIDTH, PADDLE_HEIGHT)
	var obstacles := _real_obstacles("smasher", 5, 6)
	var reach := _paddle_reach(obstacles, lane_y)
	var backwall: Dictionary = {}
	for obstacle: Dictionary in obstacles:
		if str(obstacle.id) == "item_tray_backwall":
			backwall = obstacle
	_expect(not backwall.is_empty(), "fixture: the item tray backwall exists")
	if backwall.is_empty():
		return
	# 튕김만으로는 슬롯과 뒷벽 사이에서 번갈아 밀려 못 나오는 자리(안전망 없는 프로브에서 (1308, 315) 정지).
	var inside := Vector2(1302.0, 350.0)
	_expect((backwall.rect as Rect2).grow(12.0).has_point(inside), "fixture: the spawn overlaps the tray backwall (%s)" % [backwall.rect])
	var run := _run_to_lane(inside, Vector2(0.0, -3.0), obstacles, 1.0, lane_y)
	_expect(bool(run.escaped) and bool(run.fell) and float(run.get("lane_x", 9999.0)) <= reach.y, "a starpoint born inside the tray block escapes toward the arena and reaches paddle reach (%s, reach %s)" % [run, reach])
	# 탈출 중에는 중력 없이 전장 쪽으로 흐르고, 장애물 목록이 사라지면(760 전환) 탈출 상태를 버리고 다시 떨어진다.
	var drifting := {"pos": inside, "vel": Vector2.ZERO, "life": 600.0, "size": 12.0, "float_timer": 0.0, "hud_escape": true}
	DropMotion.update_drop(drifting, 1.0, 0.0, WIDTH, HEIGHT, 12.0, 12.0, 0.25, 0.7, obstacles)
	_expect(Vector2(drifting.vel) == Vector2(-DropMotion.HUD_ESCAPE_SPEED_X, 0.0) and bool(drifting.get("hud_escape", false)), "an escaping drop drifts toward the arena without gravity while it overlaps (%s)" % [drifting.vel])
	DropMotion.update_drop(drifting, 1.0, 0.0, WIDTH, HEIGHT, 12.0, 12.0, 0.25, 0.7)
	_expect(not drifting.has("hud_escape") and Vector2(drifting.vel).y > 0.0, "without obstacles the escape state is dropped and gravity returns (%s)" % [drifting])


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

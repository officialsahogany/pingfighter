extends SceneTree

# 해동청(호란 물자투하) 투하 범위 = 좌우 HUD 안쪽 끝 사이 (사용자 결정 2026-09-22 "스킬카드 내측 ~ 보스 활주구슬
# 내측", 2026-09-24 "여전히 구슬 내측을 벗어남" 정정: 보따리는 바닥까지 떨어지므로 하단 기력 구슬·초식 구슬도 막는다).
# 1) 공유 HUD 장애물 목록(공 범퍼와 같은 목록) 전부를 좌/우로 나눠 가장 안쪽 끝을 경계로 삼고 보따리 그림 반폭 +
#    흔들림만큼 들인 구간을 항공기 게이트·낙하 클램프 두 키 쌍 + 전장 폭으로 deps 에 싣는다. 2) 조작 컨트롤러
#    실경로(생산 config 빌더 → commando_player_controller)로 그 deps 가 물자 상태에 닿는다. 3) 실제 물자 상태 비행
#    전 구간에서 모든 낙하 x 가 구간 안이고, 흔들리며 떨어지는 동안에도 낙하산 그림이 구슬 안쪽 끝을 넘지 않는다.
#    4) 항공기는 전장 폭 뒤 여백까지 난다. 5) 760 레거시는 키 집합·값 불변.
# 반증: 구간 키를 빼면 첫 낙하가 구간 왼쪽(138)에 떨어진다. 옛 규칙(상단 카드 레일만)은 하단 기력 구슬 위로 떨어진다.

const Layout := preload("res://scripts/hud/battle_hud_obstacle_layout.gd")
const Field := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const RuntimeContext := preload("res://scripts/characters/commando_supply_drop_runtime_context.gd")
const Lifecycle := preload("res://scripts/characters/commando_supply_drop_aircraft_lifecycle_state.gd")
const Collectible := preload("res://scripts/characters/commando_supply_drop_collectible_state.gd")
const SupplyDropState := preload("res://scripts/characters/commando_supply_drop_state.gd")
const CommandoSkillConfig := preload("res://scripts/characters/commando_skill_config.gd")
const CommandoSkillState := preload("res://scripts/characters/commando_skill_state.gd")
const CommandoWeaponController := preload("res://scripts/characters/commando_weapon_controller.gd")
const CommandoPlayerController := preload("res://scripts/characters/commando_player_controller.gd")
const ConfigBuilder := preload("res://scripts/core/battle_scene_player_control_config_builder.gd")
const UpdateContext := preload("res://scripts/core/battle_update_context.gd")
const ObstacleFixture := preload("res://tests/support/hud_obstacle_fixture.gd")
const DaljiCooldown := preload("res://scripts/stages/stage1/stage1_dalji_boss_skill_cooldown_state.gd")
const DaljiRenderer := preload("res://scripts/stages/stage1/stage1_dalji_boss_skill_hud_renderer.gd")
const Stage1Drawer := preload("res://scripts/stages/stage1/stage1_pillar_scene_drawer.gd")

const WIDE := 1334.0
const FRAME := 1.0 / 60.0
# 픽스처(호란 5칸·카드 138)의 좌우 HUD 안쪽 끝: 왼쪽은 하단 초식 구슬 맨 오른쪽(254.7+24=278.7)이 상단 카드 레일(162)·
# 기력 구슬(202)보다 안쪽이라 경계가 되고, 오른쪽은 보스/플레이어 활주구슬 (1334-91)-55 = 1188.
# 보따리 중심 구간은 그림 반폭 24 + 흔들림 13 = 37 만큼 들인다.
const FIXTURE_CARD_SIZE := Vector2(138.0, 120.0)
const CARD_RAIL_EDGE := 24.0 + 138.0
const GAUGE_ORB_EDGE := 147.0 + Field.PILLAR_ORB_RADIUS_BASE
const SKILL_ORB_EDGE_LITERAL := 278.7
const RAW_RIGHT := WIDE - 91.0 - Field.PILLAR_ORB_RADIUS_BASE
const INSET := RuntimeContext.DROP_ZONE_PAYLOAD_HALF_WIDTH + Collectible.COLLECTIBLE_DROP_SWAY_AMOUNT
const CANOPY_HALF_WIDTH := 23.4   # v2 한지 낙하산 폭 46.8 그리기 px 의 반(프레젠테이션 배치 실측)
const EXPECTED_RIGHT := RAW_RIGHT - INSET
var RAW_LEFT := 0.0
var EXPECTED_LEFT := 0.0

var _failures: Array[String] = []
var _checks := 0


class FakeInputReader:
	extends RefCounted

	func get_snapshot() -> Dictionary:
		return {}


class FakeSharedController:
	extends RefCounted

	func update(_delta: float, frame_counter: int, player_pos: Vector2, player_speed: float, config: Dictionary, _deps: Dictionary) -> Dictionary:
		return {"frame_counter": frame_counter + 1, "player_pos": player_pos, "player_speed": player_speed, "special_gauge": float(config.get("special_gauge", 0.0))}


class CapturingSupplyState:
	extends RefCounted

	var seen_deps: Dictionary = {}
	var calls := 0

	func update_input(_input_snapshot: Dictionary, _delta: float, _special_gauge: float, _skill_config: Object, _skill_state: Object, deps: Dictionary) -> Dictionary:
		calls += 1
		seen_deps = deps.duplicate()
		# deps 는 이 상태 자신을 담고 있다(자기 순환 = ObjectDB 누수). 값만 보관한다.
		seen_deps.erase("commando_supply_drop_state")
		seen_deps.erase("input_reader")
		return {"activated": false, "special_gauge_delta": 0.0}

	func cancel_transient() -> void:
		pass


func _init() -> void:
	var innermost: Dictionary = _left_side_innermost(_fixture_obstacles())
	RAW_LEFT = float(innermost.get("edge", 0.0))
	EXPECTED_LEFT = RAW_LEFT + INSET
	_expect(str(innermost.get("id", "")).begins_with("skill_orb_"), "the innermost left HUD edge is the bottom skill-orb arc (%s)" % str(innermost.get("id", "")))
	_expect(absf(RAW_LEFT - SKILL_ORB_EDGE_LITERAL) < 0.3, "fixture skill-orb inner edge stays at 278.7 (got %.2f) — re-measure if the orbit moved" % RAW_LEFT)
	_expect(RAW_LEFT > GAUGE_ORB_EDGE and GAUGE_ORB_EDGE > CARD_RAIL_EDGE, "bottom orbs reach further in than the top card rail")
	_verify_zone_from_shared_obstacles()
	_verify_sway_never_crosses_orb_edges()
	_verify_partial_lists_and_legacy_defaults()
	_verify_aircraft_span_follows_field_width()
	_verify_production_controller_path()
	_verify_full_flight_drops_inside_zone("left_to_right")
	_verify_full_flight_drops_inside_zone("right_to_left")
	_verify_zone_removed_counterproof()
	_verify_snapshot_round_trip()
	_expect(_checks >= 60, "seal must not be vacuous (%d checks)" % _checks)
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("commando_supply_drop_hud_drop_zone_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _fixture_obstacles() -> Array[Dictionary]:
	var ctx := {"selected_character_type": "soldier", "max_slots": 5, "item_capacity": 3,
		"boss_card_top_limit": 48.0, "boss_card_size": FIXTURE_CARD_SIZE}
	return Layout.new().build_obstacles(WIDE, 750.0, ctx)


func _zone_deps(direction: String = "left_to_right") -> Dictionary:
	var deps := {"current_stage": 1}
	RuntimeContext.apply_drop_zone_deps({"width": WIDE, "hud_obstacles": _fixture_obstacles()}, deps)
	deps["commando_supply_drop_direction"] = direction
	return deps


func _verify_zone_from_shared_obstacles() -> void:
	var obstacles := _fixture_obstacles()
	_expect(obstacles.any(func(o: Dictionary) -> bool: return str(o.id).begins_with("boss_tray_cap_")), "fixture publishes a boss card tray")
	_expect(obstacles.any(func(o: Dictionary) -> bool: return o.id == "boss_orb"), "fixture publishes the boss dash orb")
	var zone: Vector2 = RuntimeContext.resolve_hud_drop_zone(obstacles, WIDE)
	_expect_close(zone.x, EXPECTED_LEFT, "left bound = innermost left HUD edge (skill orb arc) + payload half width + sway")
	_expect_close(zone.y, EXPECTED_RIGHT, "right bound = dash orb inner edge - payload half width - sway")
	# 사용자 스크린샷(2026-09-24) 회귀: 보따리 중심이 기력 구슬 오른쪽 끝(202) 안으로 들어오면 안 된다.
	_expect(zone.x - CANOPY_HALF_WIDTH - Collectible.COLLECTIBLE_DROP_SWAY_AMOUNT >= RAW_LEFT - 0.01, "a swaying canopy at the left bound stays right of every left orb")
	var old_rule_left: float = CARD_RAIL_EDGE
	_expect(old_rule_left < GAUGE_ORB_EDGE and zone.x > GAUGE_ORB_EDGE + CANOPY_HALF_WIDTH, "the old card-rail-only bound (162) would let bundles fall over the gauge orb; the new one cannot")
	var deps := {}
	RuntimeContext.apply_drop_zone_deps({"width": WIDE, "hud_obstacles": obstacles}, deps)
	_expect_close(float(deps.get("play_width", 0.0)), WIDE, "field width rides along for the aircraft/collectible owners")
	for key in RuntimeContext.DROP_ZONE_DEP_KEYS:
		_expect(deps.has(key), "zone key %s produced" % key)
	_expect_close(float(deps.get("commando_supply_drop_aircraft_center_min_x", -1.0)), EXPECTED_LEFT, "aircraft gate min = zone left")
	_expect_close(float(deps.get("commando_supply_drop_aircraft_center_max_x", -1.0)), EXPECTED_RIGHT, "aircraft gate max = zone right")
	_expect_close(float(deps.get("commando_supply_drop_center_min_x", -1.0)), EXPECTED_LEFT, "payload clamp min = zone left")
	_expect_close(float(deps.get("commando_supply_drop_center_max_x", -1.0)), EXPECTED_RIGHT, "payload clamp max = zone right")
	# 낙하 지점 클램프는 같은 구간을 읽는다.
	_expect_close(RuntimeContext.get_payload_spawn_position(Vector2(-100.0, 56.0), deps).x, EXPECTED_LEFT, "payload left of the zone clamps to its left bound")
	_expect_close(RuntimeContext.get_payload_spawn_position(Vector2(1300.0, 56.0), deps).x, EXPECTED_RIGHT, "payload past the zone clamps to its right bound")
	_expect_close(RuntimeContext.get_payload_spawn_position(Vector2(700.0, 56.0), deps).x, 700.0, "payload inside zone keeps aircraft x")
	# 항공기 게이트 창(초): 좌→우 (left+360)/120 .. (right+360)/120, 우→좌 (1694-right)/120 .. (1694-left)/120.
	var aircraft := Lifecycle.new()
	deps["commando_supply_drop_direction"] = "left_to_right"
	aircraft.begin(deps)
	var window: Vector2 = aircraft.get_payload_drop_zone_elapsed_window(deps)
	_expect_close(window.x, (EXPECTED_LEFT + 360.0) / 120.0, "gate opens when the aircraft reaches the zone left bound")
	_expect_close(window.y, (EXPECTED_RIGHT + 360.0) / 120.0, "gate closes at the zone right bound")
	var reverse_deps := deps.duplicate()
	reverse_deps["commando_supply_drop_direction"] = "right_to_left"
	aircraft.begin(reverse_deps)
	var reverse_window: Vector2 = aircraft.get_payload_drop_zone_elapsed_window(reverse_deps)
	_expect_close(reverse_window.x, (WIDE + 360.0 - EXPECTED_RIGHT) / 120.0, "reverse gate opens at the zone right bound")
	_expect_close(reverse_window.y, (WIDE + 360.0 - EXPECTED_LEFT) / 120.0, "reverse gate closes at the zone left bound")


func _verify_partial_lists_and_legacy_defaults() -> void:
	var margin: float = Collectible.COLLECTIBLE_DROP_SAFE_MARGIN
	var orb_only: Array[Dictionary] = [{"id": "boss_orb", "shape": "circle", "center": Vector2(WIDE - 91.0, 104.0), "radius": 55.0}]
	var zone: Vector2 = RuntimeContext.resolve_hud_drop_zone(orb_only, WIDE)
	_expect_close(zone.x, margin, "no left obstacle -> left falls back to the collectible safe margin")
	_expect_close(zone.y, EXPECTED_RIGHT, "orb-only list still caps the right side")
	var cards_only: Array[Dictionary] = [{"id": "boss_card_0", "shape": "rect", "rect": Rect2(24.0, 52.0, 138.0, 30.0)}]
	zone = RuntimeContext.resolve_hud_drop_zone(cards_only, WIDE)
	_expect_close(zone.x, CARD_RAIL_EDGE + INSET, "cards-only list still lifts the left side")
	_expect_close(zone.y, WIDE - margin, "no right obstacle -> right falls back to width minus safe margin")
	# 위(카드 레일)와 아래(기력 구슬)가 둘 다 있으면 더 안쪽으로 나온 쪽이 경계다 — 상단만 보던 첫 구현의 결함.
	var top_and_bottom: Array[Dictionary] = [cards_only[0], {"id": "player_gauge", "shape": "circle", "center": Vector2(147.0, 650.0), "radius": 55.0}]
	zone = RuntimeContext.resolve_hud_drop_zone(top_and_bottom, WIDE)
	_expect_close(zone.x, GAUGE_ORB_EDGE + INSET, "the bottom gauge orb (202) binds over the top card rail (162)")
	_expect(RuntimeContext.resolve_hud_drop_zone([], WIDE) == Vector2.ZERO, "empty list yields an empty zone")
	_expect(RuntimeContext.resolve_hud_drop_zone(null, WIDE) == Vector2.ZERO, "missing list yields an empty zone")
	# 760 레거시: hud_obstacles 없음 → 구간 키 없음, 폭 760, 낙하 클램프 종전 [32, 728].
	var legacy := {"stale": true}
	for key in RuntimeContext.DROP_ZONE_DEP_KEYS:
		legacy[key] = 999.0
	RuntimeContext.apply_drop_zone_deps({"width": 760.0}, legacy)
	_expect_close(float(legacy.get("play_width", 0.0)), 760.0, "legacy width published")
	for key in RuntimeContext.DROP_ZONE_DEP_KEYS:
		_expect(not legacy.has(key), "legacy court leaves no stale zone key (%s)" % key)
	_expect_close(RuntimeContext.get_payload_spawn_position(Vector2(-100.0, 56.0), legacy).x, margin, "legacy clamp keeps the safe margin")
	_expect_close(RuntimeContext.get_payload_spawn_position(Vector2(900.0, 56.0), legacy).x, 760.0 - margin, "legacy clamp keeps width minus safe margin")
	var legacy_aircraft := Lifecycle.new()
	legacy_aircraft.begin(legacy)
	_expect_close(legacy_aircraft.get_end_x(), 1120.0, "legacy aircraft still exits at 1120")
	_expect_close(legacy_aircraft.get_travel_duration(), 1480.0 / 120.0, "legacy travel duration unchanged")


func _verify_aircraft_span_follows_field_width() -> void:
	var aircraft := Lifecycle.new()
	aircraft.begin({"play_width": WIDE, "commando_supply_drop_direction": "left_to_right", "commando_supply_drop_aircraft_arrival_delay": 0.0})
	_expect_close(aircraft.get_start_x(), -360.0, "wide flight still starts 360 beyond the left edge")
	_expect_close(aircraft.get_end_x(), WIDE + 360.0, "wide flight ends 360 beyond the right edge")
	_expect_close(aircraft.get_travel_duration(), (WIDE + 720.0) / 120.0, "wide travel duration spans the whole field")
	aircraft.spawn(true)
	aircraft.advance_flight((1120.0 + 360.0) / 120.0, {})
	_expect_close(aircraft.pos.x, 1120.0, "aircraft reaches the legacy exit x")
	_expect(not aircraft.is_offscreen(), "aircraft is NOT offscreen at x=1120 on a 1334 field")
	aircraft.advance_flight((EXPECTED_RIGHT - 1120.0) / 120.0, {})
	_expect_close(aircraft.pos.x, EXPECTED_RIGHT, "aircraft flies on to the zone right bound")
	_expect(aircraft.is_over_payload_drop_zone(_zone_deps()), "aircraft over the zone right bound is still inside the drop zone")
	aircraft.advance_flight(1.0, {})
	_expect(not aircraft.is_over_payload_drop_zone(_zone_deps()), "past the zone right bound the drop zone is closed")
	_expect(aircraft.begin_crash(true, "ball"), "wide aircraft can still be shot down")
	_expect_close(aircraft.crash_target_pos.x, clamp(EXPECTED_RIGHT + 120.0 + 96.0, 42.0, WIDE - 42.0), "crash target clamps to the wide field")
	var reverse := Lifecycle.new()
	reverse.begin({"play_width": WIDE, "commando_supply_drop_direction": "right_to_left"})
	_expect(reverse.pos == Vector2(WIDE + 360.0, 56.0), "reverse flight begins beyond the wide right edge, not at 1120")
	reverse.spawn(true)
	reverse.advance_flight(1.0, {})
	_expect_close(reverse.pos.x, WIDE + 240.0, "reverse flight moves left from the wide edge")


func _verify_production_controller_path() -> void:
	var fixture := ObstacleFixture.new(WIDE)
	fixture.owner.set("selected_character_type", "soldier")
	var cooldown := DaljiCooldown.new()
	var renderer := DaljiRenderer.new()
	fixture.registry.modules.merge({"stage1_dalji_boss_skill_cooldown_state": cooldown,
		"stage1_dalji_boss_skill_hud_renderer": renderer, "stage1_pillar_scene_drawer": Stage1Drawer.new()}, true)
	var config: Dictionary = ConfigBuilder.new().build_config(fixture.owner, fixture.registry, "soldier", UpdateContext.new())
	_expect_close(float(config.get("width", 0.0)), WIDE, "production config carries the wide field width")
	var obstacles: Array = config.get("hud_obstacles", [])
	var cards: Array = obstacles.filter(func(o: Dictionary) -> bool: return str(o.id).begins_with("boss_card_") or str(o.id).begins_with("boss_tray_cap_"))
	_expect(cards.size() >= 2, "production config carries real dalji card rail obstacles (%d)" % cards.size())
	var rail_right := -INF
	for card in cards:
		rail_right = maxf(rail_right, (card.rect as Rect2).end.x)
	var live_innermost: Dictionary = _left_side_innermost(obstacles)
	var live_left: float = float(live_innermost.get("edge", 0.0))
	_expect(str(live_innermost.get("id", "")).begins_with("skill_orb_") and live_left > rail_right, "production: Horan's bottom skill orbs (%.1f) reach further in than the card rail (%.1f)" % [live_left, rail_right])
	var zone_left: float = live_left + INSET
	var controller := CommandoPlayerController.new()
	controller.shared_controller = FakeSharedController.new()
	var supply := CapturingSupplyState.new()
	var deps := {"input_reader": FakeInputReader.new(), "commando_supply_drop_state": supply}
	config["special_gauge"] = 500.0
	config["current_msec"] = 1000
	controller.update(FRAME, 0, Vector2(600.0, 688.0), 0.0, config, deps)
	_expect(supply.calls == 1, "controller drove the supply state once")
	_expect_close(float(supply.seen_deps.get("play_width", 0.0)), WIDE, "supply deps carry the wide width through the controller")
	_expect_close(float(supply.seen_deps.get("commando_supply_drop_aircraft_center_min_x", -1.0)), zone_left, "controller-fed gate min = live innermost left HUD edge + inset")
	_expect_close(float(supply.seen_deps.get("commando_supply_drop_center_min_x", -1.0)), zone_left, "controller-fed clamp min = live innermost left HUD edge + inset")
	_expect_close(float(supply.seen_deps.get("commando_supply_drop_aircraft_center_max_x", -1.0)), EXPECTED_RIGHT, "controller-fed gate max = live dash orb inner edge - inset")
	_expect_close(float(supply.seen_deps.get("commando_supply_drop_center_max_x", -1.0)), EXPECTED_RIGHT, "controller-fed clamp max = live dash orb inner edge - inset")
	# 760 레거시 조작 config: 키 없음.
	var legacy := ObstacleFixture.new(760.0)
	legacy.owner.set("selected_character_type", "soldier")
	var legacy_config: Dictionary = ConfigBuilder.new().build_config(legacy.owner, legacy.registry, "soldier", UpdateContext.new())
	_expect(not legacy_config.has("hud_obstacles"), "legacy config has no HUD obstacle list")
	var legacy_supply := CapturingSupplyState.new()
	legacy_config["special_gauge"] = 500.0
	controller.update(FRAME, 1, Vector2(300.0, 700.0), 0.0, legacy_config, {"input_reader": FakeInputReader.new(), "commando_supply_drop_state": legacy_supply})
	_expect_close(float(legacy_supply.seen_deps.get("play_width", 0.0)), 760.0, "legacy controller path publishes 760")
	for key in RuntimeContext.DROP_ZONE_DEP_KEYS:
		_expect(not legacy_supply.seen_deps.has(key), "legacy controller path adds no zone key (%s)" % key)
	# 픽스처 순환 참조 해제(hud_bumper_payload_fixture.dispose_all 과 같은 순서).
	for f in [fixture, legacy]:
		f.owner.set("gameplay_modules", null)
		f.deps.clear()
		f.registry.modules.clear()


func _run_flight(deps: Dictionary, payload_count: int = 3) -> Dictionary:
	var supply := SupplyDropState.new()
	deps["commando_weapon_controller"] = CommandoWeaponController.new()
	deps["commando_supply_drop_payload_count"] = payload_count
	deps["commando_supply_drop_forced_payloads"] = [
		{"type": "field_item", "item_id": "grenade"},
		{"type": "field_item", "item_id": "flare"},
		{"type": "field_item", "item_id": "ammo_box"},
	]
	deps["commando_supply_drop_aircraft_arrival_delay"] = 0.0
	deps["commando_supply_drop_payload_delays"] = [1.15, 0.28, 0.28]
	# 형제 씰(multi_payload)과 같은 1초 홀드 한 번으로 발동한다(홀드 게이지는 delta 로 찬다).
	var activated: Dictionary = supply.update_input({"down_pressed": true, "action_pressed": true}, 1.0, 500.0, CommandoSkillConfig.new(), CommandoSkillState.new(), deps)
	var drops: Array[Vector2] = []
	var max_x := -INF
	var min_x := INF
	var alive_past_legacy_exit := false
	var frames := 0
	while bool(supply.get_snapshot().get("active", false)) and frames < 60 * 30:
		var result: Dictionary = supply.update(FRAME, deps)
		for drop in result.get("drops", []):
			var position: Vector2 = drop.get("drop_position", Vector2.ZERO)
			drops.append(position)
		var snapshot: Dictionary = supply.get_snapshot()
		var pos: Vector2 = snapshot.get("aircraft_pos", Vector2.ZERO)
		if bool(snapshot.get("aircraft_spawned", false)):
			max_x = maxf(max_x, pos.x)
			min_x = minf(min_x, pos.x)
			if pos.x > 1120.0 + 1.0 and pos.x < WIDE:
				alive_past_legacy_exit = true
		frames += 1
	return {"activated": bool(activated.get("activated", false)), "drops": drops, "max_x": max_x, "min_x": min_x,
		"alive_past_legacy_exit": alive_past_legacy_exit, "frames": frames,
		"flight_duration": float(supply.get_snapshot().get("flight_duration", 0.0))}


func _verify_full_flight_drops_inside_zone(direction: String) -> void:
	var run: Dictionary = _run_flight(_zone_deps(direction))
	_expect(bool(run.activated), "%s: supply drop activates" % direction)
	var drops: Array = run.drops
	_expect(drops.size() == 3, "%s: all three payloads drop inside the flight (%d)" % [direction, drops.size()])
	for position in drops:
		_expect(position.x >= EXPECTED_LEFT - 0.01 and position.x <= EXPECTED_RIGHT + 0.01, "%s: payload x %.1f within [%.0f, %.0f]" % [direction, position.x, EXPECTED_LEFT, EXPECTED_RIGHT])
	_expect(bool(run.alive_past_legacy_exit), "%s: aircraft still flies between x 1120 and the field edge" % direction)
	if direction == "left_to_right":
		_expect(float(run.max_x) >= WIDE + 300.0, "%s: aircraft exits beyond the wide right edge (%.0f)" % [direction, float(run.max_x)])
		_expect(drops.size() > 0 and drops[0].x > EXPECTED_LEFT + 100.0, "%s: first payload lands well inside the zone left bound (%.1f)" % [direction, drops[0].x if drops.size() > 0 else -1.0])
	else:
		_expect(float(run.min_x) <= -300.0, "%s: aircraft exits beyond the left edge (%.0f)" % [direction, float(run.min_x)])
		_expect(drops.size() > 0 and drops[0].x < EXPECTED_RIGHT - 100.0, "%s: first payload lands well inside the zone right bound (%.1f)" % [direction, drops[0].x if drops.size() > 0 else -1.0])
	_expect(int(run.frames) < 60 * 30, "%s: flight completes on its own" % direction)


func _verify_zone_removed_counterproof() -> void:
	# 반증(같은 코드, 구간 키만 제거): 게이트 [0, 1334] 로 첫 낙하가 x≈138 → 왼쪽 HUD(카드 레일·구슬) 위에 떨어진다.
	var deps := _zone_deps("left_to_right")
	for key in RuntimeContext.DROP_ZONE_DEP_KEYS:
		deps.erase(key)
	var run: Dictionary = _run_flight(deps)
	var drops: Array = run.drops
	_expect(drops.size() == 3, "counterproof flight still drops three payloads (%d)" % drops.size())
	_expect(drops.size() > 0 and drops[0].x < RAW_LEFT, "counterproof: without the zone the first payload lands over the left HUD (%.1f)" % (drops[0].x if drops.size() > 0 else -1.0))


func _verify_snapshot_round_trip() -> void:
	var supply := SupplyDropState.new()
	var deps := _zone_deps("left_to_right")
	deps["commando_weapon_controller"] = CommandoWeaponController.new()
	deps["commando_supply_drop_aircraft_arrival_delay"] = 0.0
	supply.update_input({"down_pressed": true, "action_pressed": true}, 1.0, 500.0, CommandoSkillConfig.new(), CommandoSkillState.new(), deps)
	supply.update(2.0, deps)
	var saved: Dictionary = supply.get_save_snapshot()
	_expect_close(float(saved.get("aircraft_play_width", 0.0)), WIDE, "save snapshot records the flight's field width")
	var restored := SupplyDropState.new()
	restored.apply_save_snapshot(saved, deps)
	var snapshot: Dictionary = restored.get_snapshot()
	_expect_close(float(snapshot.get("aircraft_play_width", 0.0)), WIDE, "restore keeps the wide flight width")
	_expect_close(float(snapshot.get("flight_duration", 0.0)), (WIDE + 720.0) / 120.0, "restored flight duration spans the wide field")
	var legacy_saved := saved.duplicate(true)
	legacy_saved.erase("aircraft_play_width")
	legacy_saved["flight_duration"] = 0.0
	var legacy := SupplyDropState.new()
	legacy.apply_save_snapshot(legacy_saved, {})
	_expect_close(float(legacy.get_snapshot().get("aircraft_play_width", 0.0)), 760.0, "legacy save without the key restores the 760 flight")
	_expect_close(float(legacy.get_snapshot().get("flight_duration", 0.0)), 1480.0 / 120.0, "legacy save restores the 760 travel duration")


func _left_side_innermost(obstacles: Array) -> Dictionary:
	var best := {"edge": -INF, "id": ""}
	for obstacle in obstacles:
		if not (obstacle is Dictionary):
			continue
		var span: Vector2 = RuntimeContext.get_obstacle_x_span(obstacle)
		if span.x > span.y or (span.x + span.y) * 0.5 >= WIDE * 0.5:
			continue
		if span.y > float(best.edge):
			best = {"edge": span.y, "id": str(obstacle.get("id", ""))}
	return best


func _verify_sway_never_crosses_orb_edges() -> void:
	# 구간 양 끝에서 떨어뜨린 보따리를 실제 수집물 update 로 바닥까지 굴려, 흔들리는 동안 낙하산 그림 가장자리가
	# 좌우 구슬 안쪽 끝을 한 번도 넘지 않는지 본다(판정 상자가 아니라 그려지는 폭 기준).
	for edge in [EXPECTED_LEFT, EXPECTED_RIGHT]:
		var collectible := Collectible.new()
		for phase_index in range(4):
			collectible.spawn({"payload_index": phase_index}, Vector2(edge, 160.0))
		var min_x := INF
		var max_x := -INF
		for _step in range(60 * 6):
			collectible.update(FRAME, {"play_width": WIDE, "play_height": 750.0})
			for drop in collectible.drops:
				var pos: Vector2 = drop.pos
				min_x = minf(min_x, pos.x)
				max_x = maxf(max_x, pos.x)
		_expect(min_x - CANOPY_HALF_WIDTH >= RAW_LEFT - 0.01, "swaying bundle from %.1f keeps its canopy right of the left orbs (%.1f >= %.1f)" % [edge, min_x - CANOPY_HALF_WIDTH, RAW_LEFT])
		_expect(max_x + CANOPY_HALF_WIDTH <= RAW_RIGHT + 0.01, "swaying bundle from %.1f keeps its canopy left of the dash orbs (%.1f <= %.1f)" % [edge, max_x + CANOPY_HALF_WIDTH, RAW_RIGHT])
		_expect(max_x - min_x > 10.0, "the sway actually moved the bundle (%.1f px) — otherwise this leg is vacuous" % (max_x - min_x))


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)


func _expect_close(actual: float, expected: float, message: String, tolerance: float = 0.01) -> void:
	_expect(absf(actual - expected) <= tolerance, "%s (expected %.4f, got %.4f)" % [message, expected, actual])

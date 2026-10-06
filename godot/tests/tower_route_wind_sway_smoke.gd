extends SceneTree

## 바람 부는 경로의 보너스 흔들림 씰 (사용자 2026-10-07 "바람부는 경로에서 바람 방향으로 흔들리게하는 아이디어 좋다").
## 1) 켜기 규칙: 고요한 경로·픽스처 흐름(소유자 없음·Node 아님)은 제자리, 실제 전투 소유자(Node)·덮어쓰기만 흔든다.
## 2) 바람 쪽으로 기운다: 평균 변위가 바람 방향이고 폭은 약 < 중 < 강, 세로 살랑임은 폭의 18% 이하.
## 3) 켜질 때 0.8 s 에 걸쳐 차오르고 꺼지면 제자리로 돌아온다. 틱마다 미끄러질 뿐 순간이동이 없다.
## 4) 돌풍 물결이 바람 방향으로 220 px/s 로 지나간다(바람 아래쪽 보너스가 그만큼 늦게 같은 몸짓을 한다).
## 5) 직선 통로 보장: 흔들리는 동안에도 모든 보너스가 발사 지점 -> 노드 직선에서 배치 최소 간격(38 px) 밖이다.
## 6) 보이는 자리 = 맞는 자리: 실제 서브 런타임 접촉이 흔들린 위치로 판정한다(자리로 쏜 공은 안 맞는다).
## 7) 저장은 자리 그대로: 흔들림은 자리 저장소(_pickups)를 바꾸지 않고, export·거절 복원 스냅샷·경로 인스턴스
##    스냅샷(그 저장 경로가 있을 때만 검사)도 흔들린 위치를 쓰지 않는다.
## 8) 오색 영기 구슬도 흔들리고, 자석 비행은 흔들린 위치에서 출발한다.
## 9) 생산 배선: 경로 틱이 서브 런타임의 지금 바람으로 흔들림을 진행하고, 공 이동·자석 진행보다 먼저 진행한다.

const SourceContractFunctionBody := preload("res://tests/source_contract_function_body.gd")
const TowerAscentFeatureFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const TowerAscentFlowOwner := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const TowerAscentRoutePickupState := preload("res://scripts/tower_ascent/tower_ascent_route_pickup_state.gd")
const TowerAscentRouteWindSway := preload("res://scripts/tower_ascent/tower_ascent_route_wind_sway.gd")
const TowerAscentRouteWindPolicy := preload("res://scripts/tower_ascent/tower_ascent_route_wind_policy.gd")
const TowerAscentTuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")

const EXPECTED_LEG_COUNT := 9
const TICK := 1.0 / 60.0
const FIXTURE_WIDTH := 760.0
const MAP_SEED := 475523
const CORRIDOR_SEEDS := 120

var _failures: Array[String] = []
var _leg_count := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	_verify_gate_and_calm()
	_verify_downwind_lean_and_strength()
	_verify_ramp_and_glide()
	_verify_gust_travels_downwind()
	_verify_straight_corridor_guarantee()
	_verify_hit_follows_visible_position()
	_verify_saves_keep_seats()
	_verify_orb_and_magnet_follow_sway()
	_verify_production_wiring_follows_current_wind()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	_expect(_leg_count == EXPECTED_LEG_COUNT, "all %d wind sway legs must execute (ran %d)" % [EXPECTED_LEG_COUNT, _leg_count])
	if _failures.is_empty():
		print("tower_route_wind_sway_smoke: ok PASS=%d" % _leg_count)
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


# 1) 고요·픽스처는 제자리, 바람 + 켜짐만 흔든다. 흐름의 켜기 규칙은 소유자 종류와 덮어쓰기로 정해진다.
func _verify_gate_and_calm() -> void:
	_leg_count += 1
	var state := TowerAscentRoutePickupState.new()
	_begin(state, 81, 1.0)
	var seats := _seat_map(state)
	var strong := TowerAscentRouteWindPolicy.build_model(1, 3)
	var calm := TowerAscentRouteWindPolicy.calm_model()
	var calm_moved := 0.0
	var disabled_moved := 0.0
	var live_moved := 0.0
	for tick in range(180):
		state.advance_wind_sway(TICK, calm, true, _targets())
		calm_moved = maxf(calm_moved, _max_displacement(state, seats))
	for tick in range(180):
		state.advance_wind_sway(TICK, strong, false, _targets())
		disabled_moved = maxf(disabled_moved, _max_displacement(state, seats))
	for tick in range(120):
		state.advance_wind_sway(TICK, strong, true, _targets())
		live_moved = maxf(live_moved, _max_displacement(state, seats))
	_expect(is_zero_approx(calm_moved), "a calm route keeps every bonus on its seat (%.3f px)" % calm_moved)
	_expect(is_zero_approx(disabled_moved), "a disabled (fixture) flow keeps every bonus on its seat even in strong wind (%.3f px)" % disabled_moved)
	_expect(live_moved > 4.0 and state.is_wind_sway_active(), "an enabled windy route sways the bonuses (%.2f px)" % live_moved)
	var flow := TowerAscentFlowOwner.new()
	_expect(not bool(flow.call("_route_wind_sway_enabled")), "a flow without an owner keeps the fixture lane still")
	var fixture_owner := RefCounted.new()
	flow.set("_active_owner", fixture_owner)
	_expect(not bool(flow.call("_route_wind_sway_enabled")), "a RefCounted fixture owner keeps the bonuses still")
	var live_owner := Node.new()
	flow.set("_active_owner", live_owner)
	_expect(bool(flow.call("_route_wind_sway_enabled")), "a live battle owner (Node) sways the bonuses")
	flow.debug_set_route_wind_sway_override(0)
	_expect(not bool(flow.call("_route_wind_sway_enabled")), "an explicit off override wins over the live owner")
	flow.debug_set_route_wind_sway_override(-1)
	flow.set("_active_owner", fixture_owner)
	flow.debug_set_route_wind_sway_override(1)
	_expect(bool(flow.call("_route_wind_sway_enabled")), "an explicit on override wins over the fixture rule")
	flow.debug_set_route_wind_sway_override(-1)
	flow.set("_active_owner", null)
	live_owner.free()


# 2) 바람 쪽 기울기·세기 비례·세로 살랑임 상한(통로 여유가 넉넉한 보너스 기준).
func _verify_downwind_lean_and_strength() -> void:
	_leg_count += 1
	var full_reach_by_level := {}
	for direction in [-1, 1]:
		for level in [1, 2, 3]:
			var state := TowerAscentRoutePickupState.new()
			_begin(state, 81, 1.0)
			var seats := _seat_map(state)
			var model := TowerAscentRouteWindPolicy.build_model(direction, level)
			for tick in range(60):
				state.advance_wind_sway(TICK, model, true, _targets())
			var amplitude := TowerAscentRouteWindSway.amplitude_px(level)
			var sum_x := {}
			var max_x := {}
			var max_y := {}
			var samples := 0
			for tick in range(360):
				state.advance_wind_sway(TICK, model, true, _targets())
				samples += 1
				for pickup in state.get_pickups():
					var id := str(pickup.get("id", ""))
					var offset: Vector2 = (pickup.get("position", Vector2.ZERO) as Vector2) - (seats[id] as Vector2)
					sum_x[id] = float(sum_x.get(id, 0.0)) + offset.x
					max_x[id] = maxf(float(max_x.get(id, 0.0)), absf(offset.x))
					max_y[id] = maxf(float(max_y.get(id, 0.0)), absf(offset.y))
			var free_swingers := 0
			for id in seats:
				var factor := float(state.call("_sway_clearance_factor", seats[id]))
				_expect(float(max_x.get(id, 0.0)) <= amplitude * factor + 0.01, "sideways reach never exceeds the clearance-limited amplitude (%s level %d)" % [id, level])
				_expect(float(max_y.get(id, 0.0)) <= amplitude * factor * TowerAscentRouteWindSway.BOB_RATIO + 0.01, "the vertical flutter stays within 18%% of the amplitude (%s)" % id)
				if factor < 0.999:
					continue
				free_swingers += 1
				var mean_x := float(sum_x.get(id, 0.0)) / float(samples)
				_expect(mean_x * float(direction) > 0.2 * amplitude, "a free bonus leans downwind on average (%s dir %d level %d mean %.2f)" % [id, direction, level, mean_x])
				full_reach_by_level[level] = maxf(float(full_reach_by_level.get(level, 0.0)), float(max_x.get(id, 0.0)))
			_expect(free_swingers >= 2, "the fixture route keeps free-swinging bonuses to measure (level %d: %d)" % [level, free_swingers])
	var weak := float(full_reach_by_level.get(1, 0.0))
	var steady := float(full_reach_by_level.get(2, 0.0))
	var strong := float(full_reach_by_level.get(3, 0.0))
	_expect(weak > 0.0 and weak < steady and steady < strong, "stronger wind swings further (weak %.2f < steady %.2f < strong %.2f)" % [weak, steady, strong])
	# 기울기 식의 최대값은 폭의 약 0.88배다(LEAN 0.35 + SWING 0.55 + FLUTTER 의 위상 상쇄).
	_expect(strong >= TowerAscentRouteWindSway.amplitude_px(3) * 0.85, "strong wind reaches about its full lean (%.2f px)" % strong)
	print("WIND_SWAY_REACH weak=%.2f steady=%.2f strong=%.2f" % [weak, steady, strong])


# 3) 0.8 s 차오름, 틱 간 이동 상한, 바람이 그치면 0.8 s 에 자리로 돌아온다.
func _verify_ramp_and_glide() -> void:
	_leg_count += 1
	var state := TowerAscentRoutePickupState.new()
	_begin(state, 81, 0.0)
	var seats := _seat_map(state)
	var strong := TowerAscentRouteWindPolicy.build_model(-1, 3)
	_expect(is_zero_approx(_max_displacement(state, seats)), "before any wind tick the bonuses sit on their seats")
	state.advance_wind_sway(TICK, strong, true, _targets())
	var first := _max_displacement(state, seats)
	var first_bound := TowerAscentRouteWindSway.max_displacement_px(3) * smoothstep(0.0, 1.0, TICK / TowerAscentRouteWindSway.RAMP_SEC) + 0.0001
	_expect(first <= first_bound, "the sway eases in instead of popping (first tick %.4f <= %.4f px)" % [first, first_bound])
	var previous := _positions(state)
	var max_step := 0.0
	var half_ramp := -1.0
	var advances := 1
	var half_ramp_advances := roundi(TowerAscentRouteWindSway.RAMP_SEC * 0.5 / TICK)
	for tick in range(240):
		state.advance_wind_sway(TICK, strong, true, _targets())
		advances += 1
		var current := _positions(state)
		max_step = maxf(max_step, _max_step(previous, current))
		previous = current
		if advances == half_ramp_advances:
			half_ramp = float(state.get_wind_sway_debug_snapshot().get("ramp", 0.0))
	_expect(absf(half_ramp - 0.5) < 0.02, "the ramp is half way at half the ramp time (%.3f)" % half_ramp)
	var calm := TowerAscentRouteWindPolicy.calm_model()
	var settle_ticks := int(ceil(TowerAscentRouteWindSway.RAMP_SEC / TICK)) + 2
	for tick in range(settle_ticks):
		state.advance_wind_sway(TICK, calm, true, _targets())
		var current := _positions(state)
		max_step = maxf(max_step, _max_step(previous, current))
		previous = current
	# 최악은 강풍이 차오르는 동안 흔들림 + 차오름이 겹칠 때 약 0.98 px/틱(60 Hz)이다.
	_expect(max_step <= 1.2, "the bonuses glide, never teleport (max %.3f px per 60 Hz tick)" % max_step)
	_expect(is_zero_approx(_max_displacement(state, seats)) and not state.is_wind_sway_active(), "when the wind stops every bonus settles back on its seat")
	print("WIND_SWAY_GLIDE first=%.4f max_step=%.3f half_ramp=%.3f" % [first, max_step, half_ramp])


# 4) 돌풍 물결: 같은 몸짓이 바람 방향으로 220 px/s 늦게 도착한다(같은 id 로 박자 어긋남을 지운 순수 식).
func _verify_gust_travels_downwind() -> void:
	_leg_count += 1
	var upwind := Vector2(200.0, 320.0)
	var downwind := Vector2(420.0, 320.0)
	for direction in [-1, 1]:
		var first := upwind if direction > 0 else downwind
		var second := downwind if direction > 0 else upwind
		var delay := absf(second.x - first.x) / TowerAscentRouteWindSway.GUST_TRAVEL_PX_PER_SEC
		var worst := 0.0
		var spread := 0.0
		for sample in range(240):
			var t := 3.0 + float(sample) * TICK
			var lead := TowerAscentRouteWindSway.sway_offset(first, "gust_probe", direction, 3, t - delay, 1.0)
			var follow := TowerAscentRouteWindSway.sway_offset(second, "gust_probe", direction, 3, t, 1.0)
			worst = maxf(worst, lead.distance_to(follow))
			spread = maxf(spread, TowerAscentRouteWindSway.sway_offset(first, "gust_probe", direction, 3, t, 1.0).distance_to(follow))
		_expect(worst < 0.0005, "the downwind bonus repeats the upwind gesture %.2f s later (dir %d, err %.5f)" % [delay, direction, worst])
		_expect(spread > 2.0, "bonuses along the wind do not move in lockstep (dir %d, spread %.2f px)" % [direction, spread])


# 5) 직선 통로 보장(배치와 같은 통로·같은 최소 간격), 그리고 보너스 대부분이 실제로 흔들린다(공허 통과 방지).
func _verify_straight_corridor_guarantee() -> void:
	_leg_count += 1
	var violations := {}
	var moving := 0
	var total := 0
	var worst_margin := INF
	for seed_value in range(1, CORRIDOR_SEEDS + 1):
		for direction in [-1, 1]:
			var state := TowerAscentRoutePickupState.new()
			if not bool(_begin(state, seed_value, 1.0).get("accepted", false)):
				_note_violation(violations, "route pickups must roll", seed_value)
				continue
			var seats := _seat_map(state)
			var model := TowerAscentRouteWindPolicy.build_model(direction, 3)
			var reach := {}
			for tick in range(60 + 140):
				state.advance_wind_sway(TICK, model, true, _targets())
				if tick < 60 or tick % 3 != 0:
					continue
				for pickup in state.get_pickups():
					var id := str(pickup.get("id", ""))
					var position: Vector2 = pickup.get("position", Vector2.ZERO)
					reach[id] = maxf(float(reach.get(id, 0.0)), position.distance_to(seats[id]))
					for target in _targets():
						var gap := _distance_to_segment(position, TowerAscentTuning.TEMP_ROUTE_PICKUP_ROUTE_ORIGIN, target.get("position", Vector2.ZERO))
						worst_margin = minf(worst_margin, gap - TowerAscentTuning.TEMP_ROUTE_PICKUP_MIN_PATH_CENTER_GAP)
						if gap < TowerAscentTuning.TEMP_ROUTE_PICKUP_MIN_PATH_CENTER_GAP - 0.01:
							_note_violation(violations, "a swaying bonus enters a straight launch corridor", seed_value)
			for id in reach:
				total += 1
				if float(reach[id]) > 1.0:
					moving += 1
	for rule in violations:
		var entry: Dictionary = violations[rule]
		_expect(false, "%s (%d cases, first seed %d)" % [rule, int(entry["count"]), int(entry["first"])])
	var ratio := float(moving) / float(maxi(1, total))
	_expect(ratio >= 0.5, "most bonuses really sway in strong wind (%d/%d)" % [moving, total])
	print("WIND_SWAY_CORRIDOR seeds=%d moving=%d/%d worst_margin=%.3f violations=%d" % [CORRIDOR_SEEDS, moving, total, worst_margin, violations.size()])


# 6) 실제 흐름의 서브 런타임 접촉: 흔들린 위치 옆을 지나는 공은 맞고, 자리 옆(흔들린 위치에선 먼)을 지나는 공은 안 맞는다.
func _verify_hit_follows_visible_position() -> void:
	_leg_count += 1
	var flow := TowerAscentFlowOwner.new()
	flow.debug_set_route_magnet_orb_chance(0.0)
	flow.debug_set_route_wind_sway_override(1)
	_expect(flow.begin_vertical_slice(null, Callable(), {"run_id": "route-wind-sway-hit", "map_seed": MAP_SEED}), "the real route flow begins")
	var serve: Object = flow.get("_route_serve_runtime")
	serve.set("_wind_model", TowerAscentRouteWindPolicy.build_model(1, 3))
	var state: Object = flow.get("_route_pickup_state")
	var seats := _seat_map(state)
	var pick := {}
	var predicted := Vector2.ZERO
	for tick in range(300):
		flow.update_selective(TICK)
		if tick < 60:
			continue
		var snapshot: Dictionary = flow.get_route_wind_sway_debug_snapshot()
		var next_clock := float(snapshot.get("clock_sec", 0.0)) + TICK
		for pickup in flow.get_route_pickups():
			var kind := str(pickup.get("kind", ""))
			if kind not in [TowerAscentRoutePickupState.KIND_GOLD, TowerAscentRoutePickupState.KIND_MUHON]:
				continue
			var id := str(pickup.get("id", ""))
			var seat: Vector2 = seats[id]
			var factor := float(state.call("_sway_clearance_factor", seat))
			var next := seat + TowerAscentRouteWindSway.sway_offset(seat, id, 1, 3, next_clock, factor)
			if next.x - seat.x >= 8.0:
				pick = pickup
				predicted = next
				break
		if not pick.is_empty():
			break
	_expect(not pick.is_empty(), "the windy route offers a bonus pushed at least 8 px downwind")
	if pick.is_empty():
		flow.call("_reset_runtime_state")
		return
	var pick_id := str(pick.get("id", ""))
	var reach := float(pick.get("hit_radius", 0.0)) + float(serve.call("_ball_radius"))
	var pick_seat: Vector2 = seats[pick_id]
	# 자리 바로 옆(바람 위쪽)을 지나는 공: 자리로 판정했다면 맞았을 거리, 흔들린 위치에서는 판정 밖.
	_fire_vertical(serve, pick_seat.x - (reach - 3.0), predicted.y)
	flow.update_selective(TICK)
	serve.set("_fixture_ball_active", false)
	var after_seat_pass: Dictionary = state.get_pickup(pick_id)
	_expect(not after_seat_pass.is_empty() and not bool(after_seat_pass.get("consumed", true)), "a ball grazing the seat misses the bonus that the wind moved away")
	# 다음 틱의 흔들린 위치 바로 옆(바람 아래쪽)을 지나는 공: 자리에서는 판정 밖, 흔들린 위치에서는 판정 안.
	var sway_snapshot: Dictionary = flow.get_route_wind_sway_debug_snapshot()
	var pick_factor := float(state.call("_sway_clearance_factor", pick_seat))
	var pass_position := pick_seat + TowerAscentRouteWindSway.sway_offset(pick_seat, pick_id, 1, 3, float(sway_snapshot.get("clock_sec", 0.0)) + TICK, pick_factor)
	_expect(pass_position.x - pick_seat.x > 3.0, "the visible-position pass is out of reach from the seat (push %.2f px)" % (pass_position.x - pick_seat.x))
	_fire_vertical(serve, pass_position.x + (reach - 3.0), pass_position.y)
	flow.update_selective(TICK)
	serve.set("_fixture_ball_active", false)
	var after_live_pass: Dictionary = state.get_pickup(pick_id)
	_expect(bool(after_live_pass.get("consumed", false)), "a ball passing the visible (wind-pushed) position collects the bonus")
	_expect(
		(after_live_pass.get("position", Vector2.INF) as Vector2).distance_to(pass_position) < 0.001,
		"the bonus reports the visible position the ball touched"
	)
	print("WIND_SWAY_HIT id=%s push=%.2f reach=%.2f" % [pick_id, pass_position.x - pick_seat.x, reach])
	flow.call("_reset_runtime_state")


# 7) 저장 좌표는 자리 그대로(흔들리는 중에도).
func _verify_saves_keep_seats() -> void:
	_leg_count += 1
	var state := TowerAscentRoutePickupState.new()
	_begin(state, 81, 1.0)
	var seats := _seat_map(state)
	var strong := TowerAscentRouteWindPolicy.build_model(1, 3)
	for tick in range(150):
		state.advance_wind_sway(TICK, strong, true, _targets())
	_expect(_max_displacement(state, seats) > 2.0, "the save fixture is really swaying")
	# 자리 저장소 자체가 흔들림에 바뀌지 않는다(지금과 앞으로의 모든 저장 경로가 읽는 값).
	_expect(
		_seats_match(state.get("_pickups") as Array, seats, true),
		"swaying never writes the seat store (_pickups keeps seats inside the placement rect)"
	)
	var checked := PackedStringArray(["store"])
	if state.has_method("export_route_pickups"):
		_expect(
			_seats_match(state.call("export_route_pickups") as Array, seats, true),
			"the route save exports seats inside the placement rect, never swayed positions"
		)
		checked.append("export")
	if state.has_method("snapshot_for_rejected_entry"):
		var rejected: Dictionary = state.call("snapshot_for_rejected_entry")
		_expect(_seats_match(rejected.get("pickups", []) as Array, seats, false), "the rejected-entry snapshot keeps seats")
		checked.append("rejected_entry")
	print("WIND_SWAY_SAVE_PATHS checked=%s" % ",".join(checked))
	var flow := TowerAscentFlowOwner.new()
	if not flow.has_method("get_route_instance_snapshot"):
		print("WIND_SWAY_SNAPSHOT skipped=no_route_instance_snapshot")
		return
	flow.debug_set_route_magnet_orb_chance(0.0)
	flow.debug_set_route_wind_sway_override(1)
	_expect(flow.begin_vertical_slice(null, Callable(), {"run_id": "route-wind-sway-save", "map_seed": MAP_SEED}), "snapshot fixture flow begins")
	flow.get("_route_serve_runtime").set("_wind_model", TowerAscentRouteWindPolicy.build_model(-1, 3))
	var flow_seats := _seat_map(flow.get("_route_pickup_state"))
	for tick in range(120):
		flow.update_selective(TICK)
	var snapshot: Dictionary = flow.call("get_route_instance_snapshot")
	var snapshot_ok := not snapshot.is_empty()
	for pickup_variant in (snapshot.get("pickups", []) as Array):
		var pickup: Dictionary = pickup_variant
		snapshot_ok = snapshot_ok and pickup.get("position", Vector2.ZERO) == flow_seats.get(str(pickup.get("id", "")), Vector2.INF)
	_expect(snapshot_ok, "the route instance save keeps seats while the bonuses sway")
	print("WIND_SWAY_SNAPSHOT skipped=false")
	flow.call("_reset_runtime_state")


# 8) 떠 있는 구슬도 흔들리고, 자석 비행은 지금 보이는 자리에서 출발한다.
func _verify_orb_and_magnet_follow_sway() -> void:
	_leg_count += 1
	var strong := TowerAscentRouteWindPolicy.build_model(-1, 3)
	var anchor := Vector2(380.0, 699.0)
	# 구슬이 직선 통로 바로 옆이면 흔들림 폭이 0 이라 증거가 못 된다: 구슬이 넉넉히 흔들릴 수 있는 경로를 고른다.
	var state := TowerAscentRoutePickupState.new()
	var seats := {}
	for seed_value in range(81, 161):
		state = TowerAscentRoutePickupState.new()
		_begin(state, seed_value, 1.0)
		seats = _seat_map(state)
		state.advance_wind_sway(TICK, strong, true, _targets())
		var floating := _first_kind(state.get_pickups(), TowerAscentRoutePickupState.KIND_MAGNET_ORB)
		if not floating.is_empty() and float(state.call("_sway_clearance_factor", seats[str(floating.get("id", ""))])) >= 0.6:
			break
	var orb := {}
	for tick in range(240):
		state.advance_wind_sway(TICK, strong, true, _targets())
		state.advance_magnet(TICK, anchor)
		orb = _first_kind(state.get_pickups(), TowerAscentRoutePickupState.KIND_MAGNET_ORB)
		if tick > 60 and not orb.is_empty() and (orb.get("position", Vector2.ZERO) as Vector2).distance_to(seats[str(orb.get("id", ""))]) >= 2.0:
			break
	_expect(not orb.is_empty(), "the sway fixture places the orb")
	if orb.is_empty():
		return
	var orb_live: Vector2 = orb.get("position", Vector2.ZERO)
	_expect(orb_live.distance_to(seats[str(orb.get("id", ""))]) >= 2.0, "the floating orb sways with the wind")
	var model: Dictionary = state.get_magnet_visual_model()
	_expect((model.get("orb_position", Vector2.ZERO) as Vector2).distance_to(orb_live) < 0.001, "the orb body is drawn where it can be hit")
	var live_by_id := {}
	for pickup in state.get_pickups():
		live_by_id[str(pickup.get("id", ""))] = pickup.get("position", Vector2.ZERO)
	state.consume(str(orb.get("id", "")))
	var pulled := int(state.start_magnet_pull(orb_live, anchor))
	var starts_ok := pulled > 0
	var displaced := 0
	for entry in state.get_magnet_debug_snapshot().get("schedule", []):
		var flight: Dictionary = entry
		var id := str(flight.get("id", ""))
		var start: Vector2 = flight.get("position", Vector2.ZERO)
		starts_ok = starts_ok and live_by_id.has(id) and start.distance_to(live_by_id[id]) < 0.001
		if start.distance_to(seats.get(id, start)) > 0.5:
			displaced += 1
	_expect(starts_ok, "every pulled bonus starts its flight from its visible (swayed) position")
	_expect(displaced > 0, "at least one flight starts away from its seat (non-vacuous)")


# 9) 생산 배선: 경로 틱이 서브 런타임의 지금 바람을 따른다(바람이 바뀌면 따라가고, 그치면 제자리), 공보다 먼저.
func _verify_production_wiring_follows_current_wind() -> void:
	_leg_count += 1
	var source := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd")
	var body := SourceContractFunctionBody.extract(source, "func _update_route_serve(")
	var sway_at := body.find("advance_wind_sway(")
	_expect(sway_at >= 0 and body.find("_route_serve_runtime.get_wind_model()") > sway_at, "the route tick advances the sway with the serve owner's current wind")
	_expect(sway_at >= 0 and sway_at < body.find("_advance_route_magnet(delta)") and sway_at < body.find("_route_serve_runtime.update("), "the sway advances before the magnet and the ball step of the same tick")
	var flow := TowerAscentFlowOwner.new()
	flow.debug_set_route_magnet_orb_chance(0.0)
	flow.debug_set_route_wind_sway_override(1)
	_expect(flow.begin_vertical_slice(null, Callable(), {"run_id": "route-wind-sway-wiring", "map_seed": MAP_SEED}), "the wiring flow begins")
	var serve: Object = flow.get("_route_serve_runtime")
	var seats := _seat_map(flow.get("_route_pickup_state"))
	serve.set("_wind_model", TowerAscentRouteWindPolicy.build_model(1, 3))
	for tick in range(60):
		flow.update_selective(TICK)
	var strong: Dictionary = flow.get_route_wind_sway_debug_snapshot()
	_expect(flow.is_route_wind_sway_active() and int(strong.get("direction", 0)) == 1 and int(strong.get("strength_level", 0)) == 3, "the real route tick sways with the strong right wind (%s)" % str(strong))
	_expect(_max_displacement(flow.get("_route_pickup_state"), seats) > 2.0, "the real route bonuses leave their seats")
	serve.set("_wind_model", TowerAscentRouteWindPolicy.build_model(-1, 1))
	flow.update_selective(TICK)
	var turned: Dictionary = flow.get_route_wind_sway_debug_snapshot()
	_expect(int(turned.get("direction", 0)) == -1 and int(turned.get("strength_level", 0)) == 1, "the sway follows the current wind on the next tick (%s)" % str(turned))
	serve.set("_wind_model", TowerAscentRouteWindPolicy.calm_model())
	for tick in range(int(ceil(TowerAscentRouteWindSway.RAMP_SEC / TICK)) + 2):
		flow.update_selective(TICK)
	_expect(not flow.is_route_wind_sway_active() and is_zero_approx(_max_displacement(flow.get("_route_pickup_state"), seats)), "a calmed route settles every bonus back on its seat")
	flow.debug_set_route_wind_sway_override(-1)
	serve.set("_wind_model", TowerAscentRouteWindPolicy.build_model(1, 3))
	for tick in range(60):
		flow.update_selective(TICK)
	_expect(not flow.is_route_wind_sway_active(), "an owner-less fixture flow stays still even in strong wind")
	flow.call("_reset_runtime_state")


func _fire_vertical(serve: Object, x: float, y: float) -> void:
	serve.set("_fixture_ball_position", Vector2(x, y + 22.0))
	serve.set("_fixture_ball_velocity", Vector2(0.0, -44.0))
	serve.set("_fixture_ball_active", true)


func _begin(state: Object, seed_value: int, orb_chance: float) -> Dictionary:
	var candidates: Array[Dictionary] = [{"name": "gauge_charge", "type": "active", "chance": 1.0}]
	return state.begin(
		{"seed": seed_value, "state": seed_value},
		_targets(),
		candidates,
		null,
		FIXTURE_WIDTH,
		1.0,
		{},
		orb_chance
	)


func _targets() -> Array[Dictionary]:
	return [
		{"id": "left", "position": Vector2(220.0, 150.0), "hit_radius": 36.0},
		{"id": "right", "position": Vector2(540.0, 150.0), "hit_radius": 36.0},
	]


# 자리 = 픽업 상태의 자리 저장소(_pickups). 흔들림은 이 값을 바꾸지 않는다.
func _seat_map(state: Object) -> Dictionary:
	var seats := {}
	for pickup_variant in state.get("_pickups") as Array:
		var pickup: Dictionary = pickup_variant
		seats[str(pickup.get("id", ""))] = pickup.get("position", Vector2.ZERO)
	return seats


func _seats_match(pickups: Array, seats: Dictionary, check_rect: bool) -> bool:
	if pickups.is_empty():
		return false
	var rect := TowerAscentTuning.route_pickup_placement_rect(FIXTURE_WIDTH)
	for pickup_variant in pickups:
		var pickup: Dictionary = pickup_variant
		var position: Vector2 = pickup.get("position", Vector2.INF)
		if position != seats.get(str(pickup.get("id", "")), Vector2.INF):
			return false
		if check_rect and not rect.has_point(position):
			return false
	return true


func _positions(state: Object) -> Dictionary:
	var positions := {}
	for pickup in state.get_pickups():
		positions[str(pickup.get("id", ""))] = pickup.get("position", Vector2.ZERO)
	return positions


func _max_displacement(state: Object, seats: Dictionary) -> float:
	var worst := 0.0
	for pickup in state.get_pickups():
		var id := str(pickup.get("id", ""))
		if seats.has(id):
			worst = maxf(worst, (pickup.get("position", Vector2.ZERO) as Vector2).distance_to(seats[id]))
	return worst


func _max_step(previous: Dictionary, current: Dictionary) -> float:
	var worst := 0.0
	for id in current:
		if previous.has(id):
			worst = maxf(worst, (current[id] as Vector2).distance_to(previous[id]))
	return worst


func _first_kind(pickups: Array[Dictionary], kind: String) -> Dictionary:
	for pickup in pickups:
		if str(pickup.get("kind", "")) == kind:
			return pickup
	return {}


func _distance_to_segment(point: Vector2, start: Vector2, end: Vector2) -> float:
	var segment := end - start
	var length_squared := segment.length_squared()
	if length_squared <= 0.0001:
		return point.distance_to(start)
	var t := clampf((point - start).dot(segment) / length_squared, 0.0, 1.0)
	return point.distance_to(start + segment * t)


func _note_violation(violations: Dictionary, rule: String, seed_value: int) -> void:
	if not violations.has(rule):
		violations[rule] = {"count": 0, "first": seed_value}
	var entry: Dictionary = violations[rule]
	entry["count"] = int(entry["count"]) + 1


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

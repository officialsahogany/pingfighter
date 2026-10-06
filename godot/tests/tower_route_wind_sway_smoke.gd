extends SceneTree

## 경로 보너스 움직임 씰 (사용자 2026-10-07 "바람부는 경로에서 바람 방향으로 흔들리게하는 아이디어 좋다" ->
## "제자리에서 흔들리는거 이쁜데 이걸 기본으로하고. 바람불면 아애 전체적으로 계속 이동", "벽에 부딪히면 다시 반사").
## 1) 켜기 규칙: 픽스처 흐름(소유자 없음·Node 아님)은 제자리, 실제 전투 소유자(Node)·덮어쓰기면 고요한 경로도 살랑이고
##    바람이 불면 밀린다.
## 2) 기본 살랑임: 좌우 대칭(평균 0), 폭 상한, 세로 18% 이하, 보너스마다 박자가 다르다.
## 3) 기본 살랑임의 직선 통로 보장: 모든 보너스가 발사 지점 -> 노드 직선에서 배치 최소 간격(38 px) 밖이다.
## 4) 바람 밀림: 자리에서 멈춘 채 시작해 바람 쪽으로 일정한 가속도(약 < 중 < 강)로 밀리고, 위치는 닫힌 식과 정확히 같다.
## 5) 벽 반사: 바람 쪽 벽에 닿으면 탄성 반사로 튕겨 나와 자기 자리까지 돌아갔다 다시 밀린다. 몸통은 벽을 넘지 않는다.
## 6) 켜질 때 0.8 s 에 걸쳐 차오르고, 틱마다 미끄러질 뿐 순간이동이 없다. 바람이 그치면 밀림이 걷히고 살랑임만 남는다.
## 7) 바람 흔들림의 돌풍 물결이 바람 방향으로 220 px/s 로 지나간다.
## 8) 보이는 자리 = 맞는 자리: 실제 서브 런타임 접촉이 움직인 위치로 판정한다(자리로 쏜 공은 안 맞는다).
## 9) 저장은 자리 그대로: 움직임은 자리 저장소(_pickups)를 바꾸지 않고, export·거절 복원 스냅샷·경로 인스턴스
##    스냅샷(그 저장 경로가 있을 때만 검사)도 움직인 위치를 쓰지 않는다.
## 10) 오색 영기 구슬도 밀리고, 자석 비행은 지금 보이는 위치에서 출발한다.
## 11) 생산 배선: 경로 틱이 서브 런타임의 지금 바람·지금 플레이필드 폭으로, 공 이동·자석 진행보다 먼저 진행한다.
## 12) 벽 = 지금 플레이필드 폭(1334 넓은 판에서는 760 이 아니라 1334 쪽 벽에서 튕긴다).

const SourceContractFunctionBody := preload("res://tests/source_contract_function_body.gd")
const TowerAscentFeatureFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const TowerAscentFlowOwner := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const TowerAscentRoutePickupState := preload("res://scripts/tower_ascent/tower_ascent_route_pickup_state.gd")
const TowerAscentRouteWindSway := preload("res://scripts/tower_ascent/tower_ascent_route_wind_sway.gd")
const TowerAscentRouteWindPolicy := preload("res://scripts/tower_ascent/tower_ascent_route_wind_policy.gd")
const TowerAscentTuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")

const EXPECTED_LEG_COUNT := 12
const TICK := 1.0 / 60.0
const FIXTURE_WIDTH := 760.0
const WIDE_WIDTH := 1334.0
const MAP_SEED := 475523
const CORRIDOR_SEEDS := 120

var _failures: Array[String] = []
var _leg_count := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	_verify_gate_and_modes()
	_verify_calm_default_sway()
	_verify_calm_corridor_guarantee()
	_verify_wind_drift_from_rest()
	_verify_wall_bounce()
	_verify_ramp_and_glide()
	_verify_gust_travels_downwind()
	_verify_hit_follows_visible_position()
	_verify_saves_keep_seats()
	_verify_orb_and_magnet_follow_motion()
	_verify_production_wiring()
	_verify_wall_is_live_playfield_width()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	_expect(_leg_count == EXPECTED_LEG_COUNT, "all %d route motion legs must execute (ran %d)" % [EXPECTED_LEG_COUNT, _leg_count])
	if _failures.is_empty():
		print("tower_route_wind_sway_smoke: ok PASS=%d" % _leg_count)
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


# 1) 픽스처는 제자리, 켜지면 고요해도 살랑이고 바람이 불면 밀린다. 흐름의 켜기 규칙은 소유자 종류와 덮어쓰기로 정해진다.
func _verify_gate_and_modes() -> void:
	_leg_count += 1
	var state := TowerAscentRoutePickupState.new()
	_begin(state, 81, 1.0)
	var seats := _seat_map(state)
	var strong := TowerAscentRouteWindPolicy.build_model(1, 3)
	var calm := TowerAscentRouteWindPolicy.calm_model()
	var disabled_moved := 0.0
	for tick in range(180):
		state.advance_wind_sway(TICK, strong, false, _targets(), FIXTURE_WIDTH)
		disabled_moved = maxf(disabled_moved, _max_displacement(state, seats))
	_expect(is_zero_approx(disabled_moved) and not state.is_wind_sway_active(), "a disabled (fixture) flow keeps every bonus on its seat even in strong wind (%.3f px)" % disabled_moved)
	var calm_moved := 0.0
	for tick in range(180):
		state.advance_wind_sway(TICK, calm, true, _targets(), FIXTURE_WIDTH)
		calm_moved = maxf(calm_moved, _max_displacement(state, seats))
	var calm_mode := str(state.get_wind_sway_debug_snapshot().get("mode", ""))
	_expect(calm_moved > 1.0 and calm_mode == "calm", "a calm route sways in place by default (%.2f px, mode %s)" % [calm_moved, calm_mode])
	_expect(calm_moved <= TowerAscentRouteWindSway.calm_max_displacement_px() + 0.01, "the calm sway stays in place (%.2f px)" % calm_moved)
	var windy_moved := 0.0
	for tick in range(240):
		state.advance_wind_sway(TICK, strong, true, _targets(), FIXTURE_WIDTH)
		windy_moved = maxf(windy_moved, _max_displacement(state, seats))
	var wind_mode := str(state.get_wind_sway_debug_snapshot().get("mode", ""))
	_expect(windy_moved > 30.0 and wind_mode == "wind", "an enabled windy route drifts the bonuses (%.2f px, mode %s)" % [windy_moved, wind_mode])
	var flow := TowerAscentFlowOwner.new()
	_expect(not bool(flow.call("_route_wind_sway_enabled")), "a flow without an owner keeps the fixture lane still")
	var fixture_owner := RefCounted.new()
	flow.set("_active_owner", fixture_owner)
	_expect(not bool(flow.call("_route_wind_sway_enabled")), "a RefCounted fixture owner keeps the bonuses still")
	var live_owner := Node.new()
	flow.set("_active_owner", live_owner)
	_expect(bool(flow.call("_route_wind_sway_enabled")), "a live battle owner (Node) moves the bonuses")
	flow.debug_set_route_wind_sway_override(0)
	_expect(not bool(flow.call("_route_wind_sway_enabled")), "an explicit off override wins over the live owner")
	flow.debug_set_route_wind_sway_override(-1)
	flow.set("_active_owner", fixture_owner)
	flow.debug_set_route_wind_sway_override(1)
	_expect(bool(flow.call("_route_wind_sway_enabled")), "an explicit on override wins over the fixture rule")
	flow.debug_set_route_wind_sway_override(-1)
	flow.set("_active_owner", null)
	live_owner.free()


# 2) 기본 살랑임: 좌우 대칭·폭 상한·세로 상한, 보너스마다 박자가 달라 한 몸처럼 움직이지 않는다.
func _verify_calm_default_sway() -> void:
	_leg_count += 1
	var state := TowerAscentRoutePickupState.new()
	_begin(state, 81, 1.0)
	var seats := _seat_map(state)
	var calm := TowerAscentRouteWindPolicy.calm_model()
	for tick in range(60):
		state.advance_wind_sway(TICK, calm, true, _targets(), FIXTURE_WIDTH)
	var amplitude := TowerAscentRouteWindSway.CALM_AMPLITUDE_PX
	var side_limit := TowerAscentRouteWindSway.SWING + TowerAscentRouteWindSway.FLUTTER
	var sum_x := {}
	var max_x := {}
	var max_y := {}
	var samples := 0
	var widest_spread := 0.0
	for tick in range(720):
		state.advance_wind_sway(TICK, calm, true, _targets(), FIXTURE_WIDTH)
		samples += 1
		var lowest := INF
		var highest := -INF
		for pickup in state.get_pickups():
			var id := str(pickup.get("id", ""))
			var offset: Vector2 = (pickup.get("position", Vector2.ZERO) as Vector2) - (seats[id] as Vector2)
			sum_x[id] = float(sum_x.get(id, 0.0)) + offset.x
			max_x[id] = maxf(float(max_x.get(id, 0.0)), absf(offset.x))
			max_y[id] = maxf(float(max_y.get(id, 0.0)), absf(offset.y))
			if _calm_factor(state, seats[id]) >= 0.999:
				lowest = minf(lowest, offset.x)
				highest = maxf(highest, offset.x)
		if highest > lowest:
			widest_spread = maxf(widest_spread, highest - lowest)
	var free_swingers := 0
	var full_reach := 0.0
	for id in seats:
		var factor := _calm_factor(state, seats[id])
		_expect(float(max_x.get(id, 0.0)) <= amplitude * side_limit * factor + 0.01, "the calm sideways reach stays within the clearance-limited amplitude (%s)" % id)
		_expect(float(max_y.get(id, 0.0)) <= amplitude * TowerAscentRouteWindSway.BOB_RATIO * factor + 0.01, "the calm vertical flutter stays within 18%% of the amplitude (%s)" % id)
		_expect(absf(float(sum_x.get(id, 0.0)) / float(samples)) <= 0.15 * amplitude * maxf(factor, 0.001), "the calm sway is symmetric around the seat (%s mean %.3f)" % [id, float(sum_x.get(id, 0.0)) / float(samples)])
		if factor >= 0.999:
			free_swingers += 1
			full_reach = maxf(full_reach, float(max_x.get(id, 0.0)))
	_expect(free_swingers >= 2, "the fixture route keeps free-swinging bonuses to measure (%d)" % free_swingers)
	_expect(full_reach >= amplitude * 0.55, "a free bonus reaches about its full calm sway (%.2f px)" % full_reach)
	_expect(widest_spread > 2.0, "calm bonuses do not move in lockstep (spread %.2f px)" % widest_spread)
	print("ROUTE_MOTION_CALM reach=%.2f spread=%.2f free=%d" % [full_reach, widest_spread, free_swingers])


# 3) 기본 살랑임 동안에도 직선 통로 보장(배치와 같은 통로·같은 최소 간격), 보너스 대부분이 실제로 살랑인다(공허 통과 방지).
func _verify_calm_corridor_guarantee() -> void:
	_leg_count += 1
	var violations := {}
	var moving := 0
	var total := 0
	var worst_margin := INF
	var calm := TowerAscentRouteWindPolicy.calm_model()
	for seed_value in range(1, CORRIDOR_SEEDS + 1):
		var state := TowerAscentRoutePickupState.new()
		if not bool(_begin(state, seed_value, 1.0).get("accepted", false)):
			_note_violation(violations, "route pickups must roll", seed_value)
			continue
		var seats := _seat_map(state)
		var reach := {}
		for tick in range(60 + 200):
			state.advance_wind_sway(TICK, calm, true, _targets(), FIXTURE_WIDTH)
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
						_note_violation(violations, "a calm-swaying bonus enters a straight launch corridor", seed_value)
		for id in reach:
			total += 1
			if float(reach[id]) > 1.0:
				moving += 1
	for rule in violations:
		var entry: Dictionary = violations[rule]
		_expect(false, "%s (%d cases, first seed %d)" % [rule, int(entry["count"]), int(entry["first"])])
	var ratio := float(moving) / float(maxi(1, total))
	_expect(ratio >= 0.5, "most bonuses really sway on a calm route (%d/%d)" % [moving, total])
	print("ROUTE_MOTION_CORRIDOR seeds=%d moving=%d/%d worst_margin=%.3f violations=%d" % [CORRIDOR_SEEDS, moving, total, worst_margin, violations.size()])


# 4) 바람 밀림: 자리에서 멈춘 채 시작, 바람 쪽으로 일정한 가속도. 실제 위치 = 자리 + 바람 흔들림 + 닫힌 식 밀림(오차 0.001 px).
func _verify_wind_drift_from_rest() -> void:
	_leg_count += 1
	# 닫힌 식: 반 주기 전까지 a t²/2.
	var probe := TowerAscentRouteWindSway.drift_distance(400.0, 20.0, 1.5)
	_expect(absf(probe - 0.5 * 20.0 * 1.5 * 1.5) < 0.0001, "before the wall the push grows as a t^2 / 2 (%.4f)" % probe)
	var mean_by_level := {}
	for direction in [-1, 1]:
		for level in [1, 2, 3]:
			var state := TowerAscentRoutePickupState.new()
			_begin(state, 81, 1.0)
			var seats := _seat_map(state)
			var model := TowerAscentRouteWindPolicy.build_model(direction, level)
			for tick in range(120):
				state.advance_wind_sway(TICK, model, true, _targets(), FIXTURE_WIDTH)
			var snapshot: Dictionary = state.get_wind_sway_debug_snapshot()
			var residual := _drift_residual(state, seats, snapshot)
			_expect(residual < 0.001, "the drift follows the closed form exactly (dir %d level %d, residual %.5f)" % [direction, level, residual])
			var sum := 0.0
			var count := 0
			for pickup in state.get_pickups():
				var id := str(pickup.get("id", ""))
				var drift := _drift_component(pickup, seats[id], snapshot)
				_expect(drift * float(direction) >= -0.0001, "every bonus is pushed downwind, never upwind (%s dir %d)" % [id, direction])
				sum += drift * float(direction)
				count += 1
			var mean := sum / float(maxi(1, count))
			mean_by_level[level] = float(mean_by_level.get(level, 0.0)) + mean
			_expect(mean > 5.0, "the wind visibly pushes the bonuses after 2 s (dir %d level %d mean %.2f px)" % [direction, level, mean])
	var weak := float(mean_by_level.get(1, 0.0))
	var steady := float(mean_by_level.get(2, 0.0))
	var strong := float(mean_by_level.get(3, 0.0))
	_expect(weak < steady and steady < strong, "stronger wind pushes further (weak %.2f < steady %.2f < strong %.2f)" % [weak, steady, strong])
	print("ROUTE_MOTION_DRIFT weak=%.2f steady=%.2f strong=%.2f" % [weak * 0.5, steady * 0.5, strong * 0.5])


# 5) 벽 반사: 반 주기에 벽에 닿아 튕기고 한 주기에 자리로 돌아온다. 실제 상태에서 모든 보너스가 벽에서 튕기고, 몸통은 벽을 넘지 않는다.
func _verify_wall_bounce() -> void:
	_leg_count += 1
	var half := TowerAscentRouteWindSway.drift_half_period(300.0, 24.0)
	_expect(absf(half - 5.0) < 0.0001, "the push reaches a wall 300 px away in sqrt(2 D / a) = 5 s (%.4f)" % half)
	_expect(absf(TowerAscentRouteWindSway.drift_distance(300.0, 24.0, 5.0) - 300.0) < 0.001, "the push touches the wall at the half period")
	var before := TowerAscentRouteWindSway.drift_distance(300.0, 24.0, 4.9)
	var after := TowerAscentRouteWindSway.drift_distance(300.0, 24.0, 5.1)
	_expect(absf(before - after) < 0.001 and after < 300.0, "the bonus comes back off the wall as it went in (elastic, %.3f / %.3f)" % [before, after])
	_expect(TowerAscentRouteWindSway.drift_distance(300.0, 24.0, 10.0) < 0.001, "after a full period the bonus is back on its seat")
	_expect(absf(TowerAscentRouteWindSway.drift_distance(300.0, 24.0, 10.5) - TowerAscentRouteWindSway.drift_distance(300.0, 24.0, 0.5)) < 0.001, "the bounce repeats")
	for direction in [-1, 1]:
		var state := TowerAscentRoutePickupState.new()
		_begin(state, 81, 1.0)
		var seats := _seat_map(state)
		var model := TowerAscentRouteWindPolicy.build_model(direction, 3)
		var touched := {}
		var bounced := {}
		var returned := {}
		var worst_residual := 0.0
		var body_out := 0
		for tick in range(2400):
			state.advance_wind_sway(TICK, model, true, _targets(), FIXTURE_WIDTH)
			var snapshot: Dictionary = state.get_wind_sway_debug_snapshot()
			worst_residual = maxf(worst_residual, _drift_residual(state, seats, snapshot))
			for pickup in state.get_pickups():
				var id := str(pickup.get("id", ""))
				var radius := float(pickup.get("draw_radius", 0.0))
				var x := (pickup.get("position", Vector2.ZERO) as Vector2).x
				if x - radius < -0.01 or x + radius > FIXTURE_WIDTH + 0.01:
					body_out += 1
				var reach_to_wall := TowerAscentRouteWindSway.distance_to_wall((seats[id] as Vector2).x, radius, direction, 3, FIXTURE_WIDTH)
				var pushed := _drift_component(pickup, seats[id], snapshot) * float(direction)
				# 벽 근처에서는 한 틱에 최대 sqrt(2 a D) / 60 px 움직이므로 두 틱 거리 안이면 닿은 것으로 본다.
				var touch_window := sqrt(2.0 * TowerAscentRouteWindSway.drift_accel(3) * reach_to_wall) * TICK * 2.0 + 1.0
				if pushed >= reach_to_wall - touch_window:
					touched[id] = true
				elif touched.has(id) and pushed <= reach_to_wall - 10.0:
					bounced[id] = true
				if bounced.has(id) and pushed <= 1.0:
					returned[id] = true
		_expect(worst_residual < 0.001, "the long run follows the closed form (dir %d residual %.5f)" % [direction, worst_residual])
		_expect(body_out == 0, "no bonus body crosses the playfield wall (dir %d, %d samples out)" % [direction, body_out])
		_expect(bounced.size() == seats.size(), "every bonus hits the downwind wall and bounces back within 40 s (dir %d: %d/%d)" % [direction, bounced.size(), seats.size()])
		_expect(returned.size() == seats.size(), "every bonus swings back to its seat after a bounce (dir %d: %d/%d)" % [direction, returned.size(), seats.size()])
		print("ROUTE_MOTION_BOUNCE dir=%d bounced=%d/%d returned=%d residual=%.5f" % [direction, bounced.size(), seats.size(), returned.size(), worst_residual])


# 6) 0.8 s 차오름, 틱 간 이동 상한(가장 먼 자리의 벽 도달 속도 + 흔들림), 바람이 그치면 밀림이 걷히고 살랑임만 남는다.
func _verify_ramp_and_glide() -> void:
	_leg_count += 1
	var state := TowerAscentRoutePickupState.new()
	_begin(state, 81, 0.0)
	var seats := _seat_map(state)
	var strong := TowerAscentRouteWindPolicy.build_model(-1, 3)
	_expect(is_zero_approx(_max_displacement(state, seats)), "before any route tick the bonuses sit on their seats")
	state.advance_wind_sway(TICK, strong, true, _targets(), FIXTURE_WIDTH)
	var first := _max_displacement(state, seats)
	var first_bound := TowerAscentRouteWindSway.max_displacement_px(3) * smoothstep(0.0, 1.0, TICK / TowerAscentRouteWindSway.RAMP_SEC) + 0.001
	_expect(first <= first_bound, "the motion eases in instead of popping (first tick %.4f <= %.4f px)" % [first, first_bound])
	var fastest := 0.0
	for pickup in state.get_pickups():
		var id := str(pickup.get("id", ""))
		var radius := float(pickup.get("draw_radius", 0.0))
		for direction in [-1, 1]:
			var distance := TowerAscentRouteWindSway.distance_to_wall((seats[id] as Vector2).x, radius, direction, 3, FIXTURE_WIDTH)
			fastest = maxf(fastest, sqrt(2.0 * TowerAscentRouteWindSway.drift_accel(3) * distance))
	var step_bound := fastest * TICK + 1.2
	var previous := _positions(state)
	var max_step := 0.0
	var half_ramp := -1.0
	var advances := 1
	var half_ramp_advances := roundi(TowerAscentRouteWindSway.RAMP_SEC * 0.5 / TICK)
	for tick in range(1800):
		state.advance_wind_sway(TICK, strong, true, _targets(), FIXTURE_WIDTH)
		advances += 1
		var current := _positions(state)
		max_step = maxf(max_step, _max_step(previous, current))
		previous = current
		if advances == half_ramp_advances:
			half_ramp = float(state.get_wind_sway_debug_snapshot().get("wind_envelope", 0.0))
	_expect(absf(half_ramp - 0.5) < 0.02, "the wind ramps half way at half the ramp time (%.3f)" % half_ramp)
	_expect(max_step <= step_bound, "the bonuses glide, never teleport (max %.3f <= %.3f px per 60 Hz tick)" % [max_step, step_bound])
	var calm := TowerAscentRouteWindPolicy.calm_model()
	for tick in range(int(ceil(TowerAscentRouteWindSway.RAMP_SEC / TICK)) + 2):
		state.advance_wind_sway(TICK, calm, true, _targets(), FIXTURE_WIDTH)
	var settled := true
	var snapshot: Dictionary = state.get_wind_sway_debug_snapshot()
	for pickup in state.get_pickups():
		var id := str(pickup.get("id", ""))
		var expected: Vector2 = (seats[id] as Vector2) + TowerAscentRouteWindSway.calm_offset(
			id, float(snapshot.get("clock_sec", 0.0)), smoothstep(0.0, 1.0, float(snapshot.get("calm_envelope", 0.0))) * _calm_factor(state, seats[id])
		)
		settled = settled and (pickup.get("position", Vector2.ZERO) as Vector2).distance_to(expected) < 0.001
	_expect(settled and str(snapshot.get("mode", "")) == "calm", "when the wind stops the push clears and only the calm sway remains (%s)" % str(snapshot.get("mode", "")))
	previous = _positions(state)
	var calm_step := 0.0
	for tick in range(240):
		state.advance_wind_sway(TICK, calm, true, _targets(), FIXTURE_WIDTH)
		var current := _positions(state)
		calm_step = maxf(calm_step, _max_step(previous, current))
		previous = current
	_expect(calm_step <= 0.6, "the calm sway glides gently (max %.3f px per tick)" % calm_step)
	print("ROUTE_MOTION_GLIDE first=%.4f max_step=%.3f bound=%.3f calm_step=%.3f half_ramp=%.3f" % [first, max_step, step_bound, calm_step, half_ramp])


# 7) 돌풍 물결: 같은 몸짓이 바람 방향으로 220 px/s 늦게 도착한다(같은 id 로 박자 어긋남을 지운 순수 식).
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


# 8) 실제 흐름의 서브 런타임 접촉: 바람에 밀려간 위치 옆을 지나는 공은 맞고, 자리를 지나는 공은 안 맞는다.
func _verify_hit_follows_visible_position() -> void:
	_leg_count += 1
	var flow := TowerAscentFlowOwner.new()
	flow.debug_set_route_magnet_orb_chance(0.0)
	flow.debug_set_route_wind_sway_override(1)
	_expect(flow.begin_vertical_slice(null, Callable(), {"run_id": "route-motion-hit", "map_seed": MAP_SEED}), "the real route flow begins")
	var serve: Object = flow.get("_route_serve_runtime")
	serve.set("_wind_model", TowerAscentRouteWindPolicy.build_model(1, 3))
	var state: Object = flow.get("_route_pickup_state")
	var seats := _seat_map(state)
	var reach := float(serve.call("_ball_radius")) + TowerAscentTuning.TEMP_ROUTE_PICKUP_HIT_RADIUS
	var pick := {}
	for tick in range(420):
		flow.update_selective(TICK)
		if tick < 90:
			continue
		var snapshot: Dictionary = flow.get_route_wind_sway_debug_snapshot()
		if float(snapshot.get("wind_envelope", 0.0)) < 1.0 or float(snapshot.get("calm_envelope", 1.0)) > 0.0:
			continue
		for pickup in flow.get_route_pickups():
			if str(pickup.get("kind", "")) not in [TowerAscentRoutePickupState.KIND_GOLD, TowerAscentRoutePickupState.KIND_MUHON]:
				continue
			var id := str(pickup.get("id", ""))
			var seat: Vector2 = seats[id]
			var to_wall := TowerAscentRouteWindSway.distance_to_wall(seat.x, float(pickup.get("draw_radius", 0.0)), 1, 3, FIXTURE_WIDTH)
			var pushed := (pickup.get("position", Vector2.ZERO) as Vector2).x - seat.x
			if pushed >= reach + 8.0 and pushed <= to_wall - 40.0:
				pick = pickup
				break
		if not pick.is_empty():
			break
	_expect(not pick.is_empty(), "the windy route carries a bonus well away from its seat")
	if pick.is_empty():
		flow.call("_reset_runtime_state")
		return
	var pick_id := str(pick.get("id", ""))
	var pick_seat: Vector2 = seats[pick_id]
	var pick_radius := float(pick.get("draw_radius", 0.0))
	var pick_reach := float(pick.get("hit_radius", 0.0)) + float(serve.call("_ball_radius"))
	# 자리 위를 곧게 지나는 공: 자리로 판정했다면 맞았을 길, 밀려간 위치에서는 판정 밖.
	_fire_vertical(serve, pick_seat.x, pick_seat.y)
	flow.update_selective(TICK)
	serve.set("_fixture_ball_active", false)
	var after_seat_pass: Dictionary = state.get_pickup(pick_id)
	_expect(not after_seat_pass.is_empty() and not bool(after_seat_pass.get("consumed", true)), "a ball crossing the seat misses the bonus the wind carried away")
	# 다음 틱의 위치(닫힌 식으로 예측) 바로 옆을 지나는 공: 자리에서는 한참 밖, 움직인 위치에서는 판정 안.
	var snapshot: Dictionary = flow.get_route_wind_sway_debug_snapshot()
	var next_clock := float(snapshot.get("clock_sec", 0.0)) + TICK
	var next_drift := float(snapshot.get("drift_sec", 0.0)) + TICK
	var predicted := pick_seat + TowerAscentRouteWindSway.sway_offset(pick_seat, pick_id, 1, 3, next_clock, 1.0)
	predicted.x += TowerAscentRouteWindSway.drift_distance(
		TowerAscentRouteWindSway.distance_to_wall(pick_seat.x, pick_radius, 1, 3, FIXTURE_WIDTH),
		TowerAscentRouteWindSway.drift_accel(3),
		next_drift
	)
	_expect(predicted.x - pick_seat.x > pick_reach, "the visible-position pass is out of reach from the seat (push %.2f px)" % (predicted.x - pick_seat.x))
	_fire_vertical(serve, predicted.x + (pick_reach - 3.0), predicted.y)
	flow.update_selective(TICK)
	serve.set("_fixture_ball_active", false)
	var after_live_pass: Dictionary = state.get_pickup(pick_id)
	_expect(bool(after_live_pass.get("consumed", false)), "a ball passing the visible (wind-carried) position collects the bonus")
	_expect(
		(after_live_pass.get("position", Vector2.INF) as Vector2).distance_to(predicted) < 0.001,
		"the bonus reports the visible position the ball touched"
	)
	print("ROUTE_MOTION_HIT id=%s push=%.2f reach=%.2f" % [pick_id, predicted.x - pick_seat.x, pick_reach])
	flow.call("_reset_runtime_state")


# 9) 저장 좌표는 자리 그대로(움직이는 중에도).
func _verify_saves_keep_seats() -> void:
	_leg_count += 1
	var state := TowerAscentRoutePickupState.new()
	_begin(state, 81, 1.0)
	var seats := _seat_map(state)
	var strong := TowerAscentRouteWindPolicy.build_model(1, 3)
	for tick in range(240):
		state.advance_wind_sway(TICK, strong, true, _targets(), FIXTURE_WIDTH)
	_expect(_max_displacement(state, seats) > 20.0, "the save fixture is really moving")
	# 자리 저장소 자체가 움직임에 바뀌지 않는다(지금과 앞으로의 모든 저장 경로가 읽는 값).
	_expect(
		_seats_match(state.get("_pickups") as Array, seats, true),
		"motion never writes the seat store (_pickups keeps seats inside the placement rect)"
	)
	var checked := PackedStringArray(["store"])
	if state.has_method("export_route_pickups"):
		_expect(
			_seats_match(state.call("export_route_pickups") as Array, seats, true),
			"the route save exports seats inside the placement rect, never moved positions"
		)
		checked.append("export")
	if state.has_method("snapshot_for_rejected_entry"):
		var rejected: Dictionary = state.call("snapshot_for_rejected_entry")
		_expect(_seats_match(rejected.get("pickups", []) as Array, seats, false), "the rejected-entry snapshot keeps seats")
		checked.append("rejected_entry")
	print("ROUTE_MOTION_SAVE_PATHS checked=%s" % ",".join(checked))
	var flow := TowerAscentFlowOwner.new()
	if not flow.has_method("get_route_instance_snapshot"):
		print("ROUTE_MOTION_SNAPSHOT skipped=no_route_instance_snapshot")
		return
	flow.debug_set_route_magnet_orb_chance(0.0)
	flow.debug_set_route_wind_sway_override(1)
	_expect(flow.begin_vertical_slice(null, Callable(), {"run_id": "route-motion-save", "map_seed": MAP_SEED}), "snapshot fixture flow begins")
	flow.get("_route_serve_runtime").set("_wind_model", TowerAscentRouteWindPolicy.build_model(-1, 3))
	var flow_seats := _seat_map(flow.get("_route_pickup_state"))
	for tick in range(180):
		flow.update_selective(TICK)
	var snapshot: Dictionary = flow.call("get_route_instance_snapshot")
	var snapshot_ok := not snapshot.is_empty()
	for pickup_variant in (snapshot.get("pickups", []) as Array):
		var pickup: Dictionary = pickup_variant
		snapshot_ok = snapshot_ok and pickup.get("position", Vector2.ZERO) == flow_seats.get(str(pickup.get("id", "")), Vector2.INF)
	_expect(snapshot_ok, "the route instance save keeps seats while the bonuses move")
	print("ROUTE_MOTION_SNAPSHOT skipped=false")
	flow.call("_reset_runtime_state")


# 10) 떠 있는 구슬도 바람에 밀리고, 자석 비행은 지금 보이는 위치에서 출발한다.
func _verify_orb_and_magnet_follow_motion() -> void:
	_leg_count += 1
	var strong := TowerAscentRouteWindPolicy.build_model(-1, 3)
	var anchor := Vector2(380.0, 699.0)
	var state := TowerAscentRoutePickupState.new()
	_begin(state, 81, 1.0)
	var seats := _seat_map(state)
	var orb := {}
	for tick in range(300):
		state.advance_wind_sway(TICK, strong, true, _targets(), FIXTURE_WIDTH)
		state.advance_magnet(TICK, anchor)
		orb = _first_kind(state.get_pickups(), TowerAscentRoutePickupState.KIND_MAGNET_ORB)
		if tick > 60 and not orb.is_empty() and (orb.get("position", Vector2.ZERO) as Vector2).distance_to(seats[str(orb.get("id", ""))]) >= 10.0:
			break
	_expect(not orb.is_empty(), "the motion fixture places the orb")
	if orb.is_empty():
		return
	var orb_live: Vector2 = orb.get("position", Vector2.ZERO)
	_expect(orb_live.distance_to(seats[str(orb.get("id", ""))]) >= 10.0, "the floating orb is carried by the wind")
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
		if start.distance_to(seats.get(id, start)) > 5.0:
			displaced += 1
	_expect(starts_ok, "every pulled bonus starts its flight from its visible (moved) position")
	_expect(displaced > 0, "at least one flight starts away from its seat (non-vacuous)")


# 11) 생산 배선: 경로 틱이 서브 런타임의 지금 바람·지금 폭을 따른다(공·자석보다 먼저). 고요해지면 살랑임만, 픽스처는 제자리.
func _verify_production_wiring() -> void:
	_leg_count += 1
	var source := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd")
	var body := SourceContractFunctionBody.extract(source, "func _update_route_serve(")
	var sway_at := body.find("advance_wind_sway(")
	var call_end := body.find("\n\t)", maxi(sway_at, 0))
	var call_text := body.substr(sway_at, call_end - sway_at) if sway_at >= 0 and call_end > sway_at else ""
	_expect(call_text.contains("_route_serve_runtime.get_wind_model()"), "the route tick moves the bonuses with the serve owner's current wind")
	_expect(call_text.contains("PlayfieldWidthPolicy.get_width(_active_owner)"), "the route tick passes the live playfield width (the wall)")
	_expect(sway_at >= 0 and sway_at < body.find("_advance_route_magnet(delta)") and sway_at < body.find("_route_serve_runtime.update("), "the motion advances before the magnet and the ball step of the same tick")
	var flow := TowerAscentFlowOwner.new()
	flow.debug_set_route_magnet_orb_chance(0.0)
	flow.debug_set_route_wind_sway_override(1)
	_expect(flow.begin_vertical_slice(null, Callable(), {"run_id": "route-motion-wiring", "map_seed": MAP_SEED}), "the wiring flow begins")
	var serve: Object = flow.get("_route_serve_runtime")
	var state: Object = flow.get("_route_pickup_state")
	var seats := _seat_map(state)
	serve.set("_wind_model", TowerAscentRouteWindPolicy.build_model(1, 3))
	for tick in range(120):
		flow.update_selective(TICK)
	var strong: Dictionary = flow.get_route_wind_sway_debug_snapshot()
	_expect(str(strong.get("mode", "")) == "wind" and int(strong.get("direction", 0)) == 1 and int(strong.get("strength_level", 0)) == 3, "the real route tick drifts with the strong right wind (%s)" % str(strong))
	_expect(is_equal_approx(float(strong.get("width", 0.0)), FIXTURE_WIDTH), "an owner-less test flow walls the motion at the default width (%.1f)" % float(strong.get("width", 0.0)))
	_expect(_max_displacement(state, seats) > 20.0, "the real route bonuses leave their seats")
	serve.set("_wind_model", TowerAscentRouteWindPolicy.build_model(-1, 1))
	for tick in range(int(ceil(TowerAscentRouteWindSway.RAMP_SEC / TICK)) + 3):
		flow.update_selective(TICK)
	var turned: Dictionary = flow.get_route_wind_sway_debug_snapshot()
	_expect(str(turned.get("mode", "")) == "wind" and int(turned.get("direction", 0)) == -1 and int(turned.get("strength_level", 0)) == 1, "a changed wind takes over after the old push clears (%s)" % str(turned))
	serve.set("_wind_model", TowerAscentRouteWindPolicy.calm_model())
	for tick in range(int(ceil(TowerAscentRouteWindSway.RAMP_SEC / TICK)) + 3):
		flow.update_selective(TICK)
	var calmed: Dictionary = flow.get_route_wind_sway_debug_snapshot()
	var in_place := _max_displacement(state, seats) <= TowerAscentRouteWindSway.calm_max_displacement_px() + 0.01
	_expect(str(calmed.get("mode", "")) == "calm" and in_place, "a calmed route keeps only the in-place sway (%s)" % str(calmed.get("mode", "")))
	flow.debug_set_route_wind_sway_override(-1)
	serve.set("_wind_model", TowerAscentRouteWindPolicy.build_model(1, 3))
	for tick in range(int(ceil(TowerAscentRouteWindSway.RAMP_SEC / TICK)) + 3):
		flow.update_selective(TICK)
	_expect(not flow.is_route_wind_sway_active() and is_zero_approx(_max_displacement(state, seats)), "an owner-less fixture flow stays still even in strong wind")
	flow.call("_reset_runtime_state")


# 12) 벽 = 지금 플레이필드 폭: 넓은 판(1334)에서는 760 을 지나 1334 쪽 벽까지 밀려 가서 튕기고, 몸통은 그 벽을 넘지 않는다.
func _verify_wall_is_live_playfield_width() -> void:
	_leg_count += 1
	var state := TowerAscentRoutePickupState.new()
	_begin(state, 81, 1.0)
	var model := TowerAscentRouteWindPolicy.build_model(1, 3)
	var farthest := 0.0
	var body_out := 0
	for tick in range(900):
		state.advance_wind_sway(TICK, model, true, _targets(), WIDE_WIDTH)
		for pickup in state.get_pickups():
			var x := (pickup.get("position", Vector2.ZERO) as Vector2).x
			farthest = maxf(farthest, x)
			if x + float(pickup.get("draw_radius", 0.0)) > WIDE_WIDTH + 0.01:
				body_out += 1
	_expect(is_equal_approx(float(state.get_wind_sway_debug_snapshot().get("width", 0.0)), WIDE_WIDTH), "the motion keeps the live playfield width")
	_expect(farthest > FIXTURE_WIDTH + 40.0, "on a wide playfield the wind carries bonuses past the narrow width (%.1f)" % farthest)
	_expect(body_out == 0, "no bonus body crosses the wide playfield wall (%d samples out)" % body_out)
	print("ROUTE_MOTION_WIDE farthest=%.1f" % farthest)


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


func _calm_factor(state: Object, seat: Vector2) -> float:
	return clampf(float(state.call("_sway_corridor_clearance", seat)) / TowerAscentRouteWindSway.calm_max_displacement_px(), 0.0, 1.0)


# 지금 위치에서 자리·바람 흔들림을 뺀 바람 밀림 성분(바람 쪽 부호 포함). 바람이 다 차오른 뒤(감쇠 1, 살랑임 0)에만 쓴다.
func _drift_component(pickup: Dictionary, seat: Vector2, snapshot: Dictionary) -> float:
	var id := str(pickup.get("id", ""))
	var sway := TowerAscentRouteWindSway.sway_offset(
		seat, id, int(snapshot.get("direction", 0)), int(snapshot.get("strength_level", 0)), float(snapshot.get("clock_sec", 0.0)), 1.0
	)
	return (pickup.get("position", Vector2.ZERO) as Vector2).x - seat.x - sway.x


# 실제 위치와 닫힌 식(자리 + 바람 흔들림 + 밀림)의 최대 차이.
func _drift_residual(state: Object, seats: Dictionary, snapshot: Dictionary) -> float:
	var direction := int(snapshot.get("direction", 0))
	var level := int(snapshot.get("strength_level", 0))
	var clock := float(snapshot.get("clock_sec", 0.0))
	var drift_sec := float(snapshot.get("drift_sec", 0.0))
	var width := float(snapshot.get("width", FIXTURE_WIDTH))
	var envelope := smoothstep(0.0, 1.0, float(snapshot.get("wind_envelope", 0.0)))
	var worst := 0.0
	for pickup in state.get_pickups():
		var id := str(pickup.get("id", ""))
		var seat: Vector2 = seats[id]
		var expected := seat + TowerAscentRouteWindSway.sway_offset(seat, id, direction, level, clock, envelope)
		expected.x += float(direction) * envelope * TowerAscentRouteWindSway.drift_distance(
			TowerAscentRouteWindSway.distance_to_wall(seat.x, float(pickup.get("draw_radius", 0.0)), direction, level, width),
			TowerAscentRouteWindSway.drift_accel(level),
			drift_sec
		)
		worst = maxf(worst, (pickup.get("position", Vector2.ZERO) as Vector2).distance_to(expected))
	return worst


# 자리 = 픽업 상태의 자리 저장소(_pickups). 움직임은 이 값을 바꾸지 않는다.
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

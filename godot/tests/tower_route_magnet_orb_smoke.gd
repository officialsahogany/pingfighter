extends SceneTree

## 오색 영기 구슬(무지개 자석 구체) 씰 (사용자 2026-10-05).
## 노드 선택 공 경로에 드물게 구슬이 나오고, 공이 맞히면 그 경로에 남은 무혼·불씨·금화·아이템 꾸러미가 플레이어에게
## 천천히 끌려와(약 5초) 도착하는 틱에 지급된다.
## 1) 등장 판정: 별도 스트림 — 기존 픽업의 자리·순서·돌려주는 게임플레이 RNG 가 확률과 무관하게 같다, 확률 0 이면 없다.
## 2) 끌림 시간표: 가까운 것부터 1.70~4.70초에 고르게 도착, 5.0초에 끝, 순간이동 없음, 끌림 중엔 접촉·정적 그리기에서 빠진다
##    (꾸러미도 끌린다, 구슬 자신은 아니다).
## 3) 생산 접촉 소유자: 구슬 접촉은 재화 0 + 전용 효과음 1회, 지급은 도착 틱마다 같은 소유자가 정확히 한 번(파열·꾸러미
##    획득 연출의 출발점은 플레이어 자리).
## 4) 실제 흐름: 끌리는 도중 공이 노드에 닿으면 기다리지 않고 섬광(1초)이 끝나는 틱에 지도로 넘어가며, 그때 아직
##    날아오던 보너스는 그 틱에 한꺼번에 정확히 한 번 지급된다(사용자 2026-10-05).
## 5) 도착 섬광은 제 길이(1초)에 끝나고, 슬롯이 차서 거절된 꾸러미는 공 접촉 때처럼 원래 자리로 돌아간다.
## 6) 경로 정리·초기화, 7) 호스트 세 레이어(후광→구슬 셰이더→별빛) 그리기,
## 8) 즉시 드로우 비행 아이콘·대체 그림, 9) 전투 PSO step33 예열 노드, 10) 저장 스냅샷 가드(WIP 경로가 있을 때).

const SourceContractFunctionBody := preload("res://tests/source_contract_function_body.gd")
const TowerAscentFeatureFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const TowerAscentFlowOwner := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const TowerAscentFlowRenderer := preload("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")
const TowerAscentRoutePickupState := preload("res://scripts/tower_ascent/tower_ascent_route_pickup_state.gd")
const TowerAscentRouteMagnetState := preload("res://scripts/tower_ascent/tower_ascent_route_magnet_state.gd")
const TowerAscentRouteArrivalFlashState := preload("res://scripts/tower_ascent/tower_ascent_route_arrival_flash_state.gd")
const TowerAscentRouteCollisionFxRenderer := preload("res://scripts/tower_ascent/tower_ascent_route_collision_fx_renderer.gd")
const TowerRouteCollisionFxHost := preload("res://scripts/tower_ascent/tower_route_collision_fx_host.gd")
const TowerAscentTuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")

const EXPECTED_LEG_COUNT := 10
const TICK := 1.0 / 60.0
const ROLL_TRIALS := 400
const FIXTURE_WIDTH := 760.0
const MAP_SEED := 475523
const MAGNET_ORB_SHADER_PATH := "res://shaders/playfield/tower_route_magnet_orb.gdshader"

var _failures: Array[String] = []
var _leg_count := 0


class MagnetOwner:
	extends RefCounted

	var active_item_slots: Array = []
	var chance_gems_count := 0
	var chance_gems_max := 0
	var player_pos := Vector2(302.5, 700.0)
	var player_paddle_width := 155.0
	var player_paddle_height := 50.0
	var redraw_requests := 0

	func request_battle_redraw() -> void:
		redraw_requests += 1


class MagnetGameAudio:
	extends RefCounted

	var starpoint_collect_calls := 0
	var ember_pickup_calls := 0
	var lucky_coin_spawn_calls := 0
	var magnet_orb_calls := 0

	func play_starpoint_collect() -> void:
		starpoint_collect_calls += 1

	func play_tower_route_ember_pickup() -> void:
		ember_pickup_calls += 1

	func play_lucky_coin_spawn() -> void:
		lucky_coin_spawn_calls += 1

	func play_tower_route_magnet_orb() -> void:
		magnet_orb_calls += 1


class MagnetActiveItemRuntime:
	extends RefCounted

	var accept := true
	var calls: Array[Dictionary] = []

	func collect_item_by_name(item_name: String, position: Vector2, _owner: Object, _registry: Object) -> bool:
		calls.append({"item_name": item_name, "position": position, "accepted": accept})
		return accept


class MagnetRiseProbe:
	extends RefCounted

	var plays: Array[Dictionary] = []

	func play(kind: String, anchor: Vector2) -> int:
		plays.append({"kind": kind, "anchor": anchor})
		return plays.size() - 1


class MagnetRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		var value: Variant = instances.get(key, null)
		return value as Object if value is Object else null

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


class MagnetModelFlow:
	extends RefCounted

	var state: Object = null

	func get_route_magnet_visual_model() -> Dictionary:
		return state.get_magnet_visual_model()

	func get_route_pickups() -> Array[Dictionary]:
		return state.get_pickups()


class CircleRecorder:
	extends RefCounted

	var circles := 0

	func draw_circle(_center: Vector2, _radius: float, _color: Color, _filled: bool = true, _width: float = -1.0, _antialiased: bool = false) -> void:
		circles += 1


class MagnetDrawCanvas:
	extends Node2D

	var presentation: Object = null
	var flow: Object = null
	var flights_drawn := -1
	var draw_passes := 0

	func _draw() -> void:
		if presentation == null or flow == null:
			return
		draw_passes += 1
		flights_drawn = int(presentation.debug_draw_route_magnet_flights(self, flow))


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	_verify_orb_roll_stream_isolation()
	_verify_magnet_schedule_and_pull_set()
	_verify_flow_contact_owner_grants_on_arrival()
	_verify_node_hit_moves_on_and_flushes_through_real_flow()
	_verify_flash_duration_and_rejected_bag_returns()
	_verify_clear_route_and_reset_boundaries()
	await _verify_host_draws_three_layers()
	await _verify_presentation_flight_icons_and_fallback()
	await _verify_pso_coverage_and_warm_node()
	_verify_route_snapshot_guard_when_present()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	_expect(_leg_count == EXPECTED_LEG_COUNT, "all %d magnet orb legs must execute (ran %d)" % [EXPECTED_LEG_COUNT, _leg_count])
	if _failures.is_empty():
		print("tower_route_magnet_orb_smoke: ok PASS=%d" % _leg_count)
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


# 1) 등장 판정은 별도 스트림: 확률을 바꿔도 기존 픽업과 돌려주는 RNG 가 같고, 구슬은 맨 뒤에 한 개, 확률 0 이면 없다.
func _verify_orb_roll_stream_isolation() -> void:
	_leg_count += 1
	var orb_at_ten_percent := 0
	var placement_misses := 0
	var checked_layouts := 0
	# 시드마다 실패 줄을 내면 수백 줄이 다른 다리의 실패 줄을 가린다 — 규칙별로 어긋난 시드 수와 첫 시드만 모은다.
	var violations := {}
	for seed_value in range(1, ROLL_TRIALS + 1):
		var base := TowerAscentRoutePickupState.new()
		var forced := TowerAscentRoutePickupState.new()
		var tuned := TowerAscentRoutePickupState.new()
		var base_roll: Dictionary = _begin(base, seed_value, 0.0)
		var forced_roll: Dictionary = _begin(forced, seed_value, 1.0)
		var tuned_roll: Dictionary = _begin(tuned, seed_value, TowerAscentTuning.ROUTE_MAGNET_ORB_CHANCE)
		if not bool(base_roll.get("accepted", false)) or not bool(forced_roll.get("accepted", false)):
			_note_violation(violations, "route pickups must roll", seed_value)
			continue
		if not (
			base_roll.get("gameplay_rng_state") == forced_roll.get("gameplay_rng_state")
			and base_roll.get("gameplay_rng_state") == tuned_roll.get("gameplay_rng_state")
		):
			_note_violation(violations, "the orb roll must not change the returned gameplay RNG state", seed_value)
		if _count_kind(base.get_pickups(), TowerAscentRoutePickupState.KIND_MAGNET_ORB) != 0:
			_note_violation(violations, "chance 0 must never place an orb", seed_value)
		var forced_pickups: Array[Dictionary] = forced.get_pickups()
		var orb_count := _count_kind(forced_pickups, TowerAscentRoutePickupState.KIND_MAGNET_ORB)
		if orb_count == 0:
			placement_misses += 1
			continue
		if orb_count != 1:
			_note_violation(violations, "a forced roll must place exactly one orb", seed_value)
		var orb: Dictionary = forced_pickups.back()
		if str(orb.get("kind", "")) != TowerAscentRoutePickupState.KIND_MAGNET_ORB:
			_note_violation(violations, "the orb must be appended after every existing pickup", seed_value)
		var others: Array[Dictionary] = forced_pickups.slice(0, forced_pickups.size() - 1)
		if others != base.get_pickups():
			_note_violation(violations, "the orb must not move, add or drop any existing pickup", seed_value)
		if not (
			is_equal_approx(float(orb.get("draw_radius", 0.0)), TowerAscentTuning.ROUTE_MAGNET_ORB_DRAW_RADIUS)
			and is_equal_approx(float(orb.get("hit_radius", 0.0)), TowerAscentTuning.ROUTE_MAGNET_ORB_HIT_RADIUS)
			and str(orb.get("id", "")) == "route_pickup_magnet_orb_00"
		):
			_note_violation(violations, "the orb must carry its own radii and a stable id", seed_value)
		var orb_position: Vector2 = orb.get("position", Vector2.ZERO)
		if not TowerAscentTuning.route_pickup_placement_rect(FIXTURE_WIDTH).has_point(orb_position):
			_note_violation(violations, "the orb must stay in the authored placement rect", seed_value)
		for other in others:
			if orb_position.distance_to(other.get("position", Vector2.ZERO)) < TowerAscentTuning.TEMP_ROUTE_PICKUP_MIN_CENTER_GAP - 0.001:
				_note_violation(violations, "the orb must keep the pickup spacing seal", seed_value)
		for target in _targets():
			if orb_position.distance_to(target.get("position", Vector2.ZERO)) < TowerAscentTuning.TEMP_ROUTE_PICKUP_MIN_TARGET_CENTER_GAP - 0.001:
				_note_violation(violations, "the orb must not overlap a route target", seed_value)
		checked_layouts += 1
		if _count_kind(tuned.get_pickups(), TowerAscentRoutePickupState.KIND_MAGNET_ORB) > 0:
			orb_at_ten_percent += 1
			if tuned.get_pickups().back() != orb:
				_note_violation(violations, "the tuned roll must place the orb exactly where the forced roll does", seed_value)
	for rule in violations:
		var entry: Dictionary = violations[rule]
		_expect(false, "%s (%d seeds, first seed %d)" % [rule, int(entry["count"]), int(entry["first"])])
	var again := TowerAscentRoutePickupState.new()
	var once := TowerAscentRoutePickupState.new()
	_expect(_begin(again, 4242, 1.0) == _begin(once, 4242, 1.0), "the same gameplay RNG state must reproduce the orb roll")
	var rate := float(orb_at_ten_percent) / float(ROLL_TRIALS)
	_expect(placement_misses == 0 and checked_layouts == ROLL_TRIALS, "every 760-wide default route must find a seat for a forced orb (misses=%d)" % placement_misses)
	_expect(rate >= 0.05 and rate <= 0.16, "the tuned chance must stay rare: %.3f over %d routes" % [rate, ROLL_TRIALS])
	print("MAGNET_ORB_ROLL trials=%d tuned_hits=%d rate=%.3f forced_misses=%d violations=%d" % [ROLL_TRIALS, orb_at_ten_percent, rate, placement_misses, violations.size()])


func _note_violation(violations: Dictionary, rule: String, seed_value: int) -> void:
	if not violations.has(rule):
		violations[rule] = {"count": 0, "first": seed_value}
	var entry: Dictionary = violations[rule]
	entry["count"] = int(entry["count"]) + 1


# 2) 끌림 시간표·끌림 중 집합·도착 자리.
func _verify_magnet_schedule_and_pull_set() -> void:
	_leg_count += 1
	var state := TowerAscentRoutePickupState.new()
	_begin(state, 81, 1.0)
	var pickups: Array[Dictionary] = state.get_pickups()
	var orb := _first_kind(pickups, TowerAscentRoutePickupState.KIND_MAGNET_ORB)
	var anchor := Vector2(380.0, 699.0)
	var pull_ids: Array[String] = []
	var distance_by_id := {}
	for pickup in pickups:
		if TowerAscentRoutePickupState.is_magnet_pull_kind(str(pickup.get("kind", ""))):
			pull_ids.append(str(pickup.get("id", "")))
			distance_by_id[str(pickup.get("id", ""))] = (pickup.get("position", Vector2.ZERO) as Vector2).distance_to(anchor)
	var bag := _first_kind(pickups, TowerAscentRoutePickupState.KIND_ACTIVE_ITEM)
	_expect(not orb.is_empty() and not bag.is_empty() and pull_ids.size() >= 4, "schedule fixture must have an orb, a bag and at least four bonuses")
	_expect(TowerAscentRoutePickupState.is_magnet_pull_kind(TowerAscentRoutePickupState.KIND_ACTIVE_ITEM) and not TowerAscentRoutePickupState.is_magnet_pull_kind(TowerAscentRoutePickupState.KIND_MAGNET_ORB), "the bag is pulled with the bonuses; the orb itself never is")
	_expect(pull_ids.has(str(bag.get("id", ""))), "the route's item bag is in the pull set")
	_expect(state.consume(str(orb.get("id", ""))), "the orb consumes like any contact")
	var pulled := int(state.start_magnet_pull(orb.get("position", Vector2.ZERO), anchor))
	_expect(pulled == pull_ids.size(), "every remaining Muhon/Ember/gold/bag must be pulled (%d/%d)" % [pulled, pull_ids.size()])
	_expect(int(state.start_magnet_pull(orb.get("position", Vector2.ZERO), anchor)) == -1, "a second pull while one is running is rejected")
	_expect(state.get_pickups().is_empty(), "nothing stays touchable on the field during the pull (%d left)" % state.get_pickups().size())
	for pull_id in pull_ids:
		_expect(state.is_magnet_pulling(pull_id) and state.get_pickup(pull_id).is_empty(), "a pulled bonus cannot be granted by contact before it arrives: %s" % pull_id)
	var model: Dictionary = state.get_magnet_visual_model()
	_expect(bool(model.get("magnet_active", false)) and bool(model.get("burst_active", false)) and not bool(model.get("orb_visible", true)), "the hit swaps the floating orb for its burst")
	var arrivals_by_time: Array[Dictionary] = []
	var elapsed := 0.0
	var last_positions := {}
	var max_step := 0.0
	var active_at_4_9 := false
	var inactive_after := -1.0
	var same_model := true
	for tick in range(int(5.6 / TICK)):
		var arrivals: Array[Dictionary] = state.advance_magnet(TICK, anchor)
		elapsed += TICK
		same_model = same_model and is_same(state.get_magnet_visual_model(), model)
		for arrival in arrivals:
			arrivals_by_time.append({"id": str(arrival.get("id", "")), "t": elapsed})
			var landed: Dictionary = state.get_pickup(str(arrival.get("id", "")))
			_expect(
				not landed.is_empty() and not bool(landed.get("consumed", true))
				and (arrival.get("position", Vector2.ZERO) as Vector2).is_equal_approx(anchor),
				"an arrival hands an unconsumed bonus back to the contact owner, at the player"
			)
			_expect(
				TowerAscentTuning.route_pickup_placement_rect(FIXTURE_WIDTH).has_point(landed.get("position", Vector2.ZERO)),
				"the stored pickup keeps its seat inside the placement rect (route save validation)"
			)
		for flight_variant in model.get("flights", []):
			var flight: Dictionary = flight_variant
			var flight_id := str(flight.get("id", ""))
			var position: Vector2 = flight.get("position", Vector2.ZERO)
			if last_positions.has(flight_id) and int(flight.get("state", 0)) != TowerAscentRouteMagnetState.STATE_ARRIVED:
				max_step = maxf(max_step, (last_positions[flight_id] as Vector2).distance_to(position))
			last_positions[flight_id] = position
		if absf(elapsed - 4.9) < TICK * 0.5:
			active_at_4_9 = state.is_magnet_active()
		if inactive_after < 0.0 and not state.is_magnet_active():
			inactive_after = elapsed
	_expect(same_model, "the renderer reads one state-owned model (no per-tick model allocation)")
	_expect(arrivals_by_time.size() == pull_ids.size(), "every pulled bonus arrives exactly once (%d/%d)" % [arrivals_by_time.size(), pull_ids.size()])
	var previous_distance := -1.0
	for entry in arrivals_by_time:
		var distance := float(distance_by_id.get(entry["id"], 0.0))
		_expect(distance + 0.001 >= previous_distance, "bonuses arrive nearest first")
		previous_distance = distance
	if arrivals_by_time.size() >= 2:
		_expect(absf(float(arrivals_by_time.front()["t"]) - TowerAscentRouteMagnetState.ARRIVE_FIRST_SEC) <= TICK * 1.5, "the first bonus arrives at %.2f s (got %.3f)" % [TowerAscentRouteMagnetState.ARRIVE_FIRST_SEC, float(arrivals_by_time.front()["t"])])
		_expect(absf(float(arrivals_by_time.back()["t"]) - TowerAscentRouteMagnetState.ARRIVE_LAST_SEC) <= TICK * 1.5, "the last bonus arrives at %.2f s (got %.3f)" % [TowerAscentRouteMagnetState.ARRIVE_LAST_SEC, float(arrivals_by_time.back()["t"])])
	_expect(active_at_4_9 and absf(inactive_after - TowerAscentRouteMagnetState.TOTAL_SEC) <= TICK * 1.5, "the whole pull lasts about five seconds (ended at %.3f)" % inactive_after)
	_expect(max_step <= 24.0, "the pull glides, never teleports (max %.1f px per 60 Hz tick)" % max_step)
	print("MAGNET_SCHEDULE pulled=%d first=%.3f last=%.3f end=%.3f max_step=%.1f" % [pull_ids.size(), float(arrivals_by_time.front()["t"]) if not arrivals_by_time.is_empty() else -1.0, float(arrivals_by_time.back()["t"]) if not arrivals_by_time.is_empty() else -1.0, inactive_after, max_step])


# 3) 생산 접촉 소유자가 구슬 접촉과 도착 지급을 모두 처리한다.
func _verify_flow_contact_owner_grants_on_arrival() -> void:
	_leg_count += 1
	var flow := TowerAscentFlowOwner.new()
	var owner := MagnetOwner.new()
	var registry := MagnetRegistry.new()
	var audio := MagnetGameAudio.new()
	var rise := MagnetRiseProbe.new()
	var item_runtime := MagnetActiveItemRuntime.new()
	registry.instances["game_audio"] = audio
	registry.instances["currency_gain_rise_state"] = rise
	registry.instances["active_item_runtime"] = item_runtime
	_expect(flow.ensure_run_started(owner, {"run_id": "route-magnet-contact", "run_state": {"gold": 10, "muhon": 20}}), "magnet contact fixture run must start")
	flow.set("_active_owner", owner)
	flow.set("_active_registry", registry)
	# 등장 확률 소유자: 픽스처 흐름은 기존 픽업 구성 그대로(0), 실제 전투 소유자는 튜닝 값, 명시 덮어쓰기가 우선.
	_expect(is_zero_approx(float(flow.call("_route_magnet_orb_chance"))), "a fixture owner keeps the legacy route pickup set")
	var live_owner := Node.new()
	flow.set("_active_owner", live_owner)
	_expect(is_equal_approx(float(flow.call("_route_magnet_orb_chance")), TowerAscentTuning.ROUTE_MAGNET_ORB_CHANCE), "a live battle owner rolls the tuned orb chance")
	flow.debug_set_route_magnet_orb_chance(0.0)
	_expect(is_zero_approx(float(flow.call("_route_magnet_orb_chance"))), "an explicit override wins over the live chance")
	flow.debug_set_route_magnet_orb_chance(-1.0)
	flow.set("_active_owner", owner)
	live_owner.free()
	var state: Object = flow.get("_route_pickup_state")
	var feedback: Object = flow.get("_route_pickup_feedback_state")
	var rng_before: Dictionary = flow.get("_gameplay_rng_state").duplicate(true)
	feedback.begin_route(rng_before)
	_begin(state, 81, 1.0)
	var orb := _first_kind(state.get_pickups(), TowerAscentRoutePickupState.KIND_MAGNET_ORB)
	var bag := _first_kind(state.get_pickups(), TowerAscentRoutePickupState.KIND_ACTIVE_ITEM)
	var gold_count := _count_kind(state.get_pickups(), TowerAscentRoutePickupState.KIND_GOLD)
	var muhon_count := _count_kind(state.get_pickups(), TowerAscentRoutePickupState.KIND_MUHON)
	var all_ids: Array[String] = []
	for pickup in state.get_pickups():
		all_ids.append(str(pickup.get("id", "")))
	var balances_before: Dictionary = flow.get_run_state_snapshot()
	flow.call("_collect_route_pickup_contacts", [str(orb.get("id", ""))])
	_expect(flow.is_route_magnet_active() and audio.magnet_orb_calls == 1, "the orb contact starts the pull and plays its own cue once")
	_expect(audio.lucky_coin_spawn_calls == 0, "the orb no longer borrows the lucky coin cue")
	_expect(flow.get_run_state_snapshot() == balances_before and audio.starpoint_collect_calls == 0, "the orb contact itself grants nothing")
	flow.call("_collect_route_pickup_contacts", all_ids)
	_expect(
		flow.get_run_state_snapshot() == balances_before and audio.starpoint_collect_calls == 0 and item_runtime.calls.is_empty(),
		"replayed contact ids cannot grant a bonus (or the bag) that is still being pulled"
	)
	var expected_anchor := owner.player_pos + Vector2(owner.player_paddle_width, owner.player_paddle_height) * 0.5 + TowerAscentTuning.ROUTE_MAGNET_ANCHOR_OFFSET
	var first_grant_time := -1.0
	var elapsed := 0.0
	var spawn_seen := 0
	var bursts_at_player := true
	for tick in range(int(5.6 / TICK)):
		flow.call("_update_route_serve", TICK)
		elapsed += TICK
		# 가까운 것부터 도착하므로 첫 도착이 꾸러미일 수 있다: 재화 잔고 또는 아이템 런타임 호출 중 먼저 바뀐 쪽이 첫 지급이다.
		if first_grant_time < 0.0 and (flow.get_run_state_snapshot() != balances_before or not item_runtime.calls.is_empty()):
			first_grant_time = elapsed
		var spawn_count := int(feedback.get_debug_snapshot().get("spawn_count", 0))
		if spawn_count > spawn_seen:
			var newest: Dictionary = feedback.get_draw_models().back()
			bursts_at_player = bursts_at_player and (newest.get("center", Vector2.ZERO) as Vector2).is_equal_approx(expected_anchor)
			spawn_seen = spawn_count
	var balances: Dictionary = flow.get_run_state_snapshot()
	_expect(int(balances.get("gold", 0)) == 10 + gold_count * 100 and int(balances.get("muhon", 0)) == 20 + muhon_count, "arrivals credit exactly the pulled amounts (%s)" % str(balances))
	_expect(absf(first_grant_time - TowerAscentRouteMagnetState.ARRIVE_FIRST_SEC) <= TICK * 1.5, "nothing is granted before the first arrival (%.3f)" % first_grant_time)
	_expect(audio.starpoint_collect_calls == gold_count + muhon_count, "every arrival plays the collection cue once (%d)" % audio.starpoint_collect_calls)
	_expect(int(feedback.get_debug_snapshot().get("spawn_count", -1)) == gold_count + muhon_count, "every currency arrival spawns its pickup burst once")
	_expect(spawn_seen > 0 and bursts_at_player, "arrival bursts pop at the player, not where the bonus started")
	_expect(flow.get("_route_magnet_feedback_position") == null, "the player-anchored burst override is cleared after each arrival batch")
	_expect(rise.plays.size() == gold_count + muhon_count, "every arrival plays the currency rise at the paddle")
	_expect(not flow.is_route_magnet_active() and flow.get("_gameplay_rng_state") == rng_before, "the pull ends and never advances gameplay RNG")
	_expect(
		item_runtime.calls.size() == 1
		and str(item_runtime.calls[0].get("item_name", "")) == str(bag.get("item_name", "-"))
		and (item_runtime.calls[0].get("position", Vector2.ZERO) as Vector2).is_equal_approx(expected_anchor),
		"the pulled bag is collected once through the item runtime, its acquisition flight starting at the player (%s)" % str(item_runtime.calls)
	)
	_expect(
		state.get_pickups().is_empty() and bool((state.get_pickup(str(bag.get("id", ""))) as Dictionary).get("consumed", false)),
		"an accepted bag is consumed and leaves the field"
	)
	flow.call("_collect_route_pickup_contacts", all_ids)
	_expect(
		flow.get_run_state_snapshot() == balances and audio.starpoint_collect_calls == gold_count + muhon_count and item_runtime.calls.size() == 1,
		"arrived bonuses and the bag cannot be granted twice"
	)
	_expect(audio.magnet_orb_calls == 1, "arrivals never replay the orb cue")
	flow.call("_finish_vertical_slice")
	flow.call("_reset_runtime_state")
	registry.instances.clear()


# 4) 실제 흐름: 끌리는 도중 노드에 닿으면 기다리지 않고 섬광(1초)이 끝나는 틱에 넘어가고, 날아오던 보너스는 그 틱에 지급된다.
func _verify_node_hit_moves_on_and_flushes_through_real_flow() -> void:
	_leg_count += 1
	var flow := TowerAscentFlowOwner.new()
	flow.debug_set_route_magnet_orb_chance(1.0)
	_expect(flow.begin_vertical_slice(null, Callable(), {"run_id": "route-magnet-hold", "map_seed": MAP_SEED}), "real route flow must begin")
	_expect(flow.get_phase_name() == "ROUTE_AIM", "real flow enters ROUTE_AIM")
	var pickups: Array[Dictionary] = flow.get_route_pickups()
	var orb := _first_kind(pickups, TowerAscentRoutePickupState.KIND_MAGNET_ORB)
	_expect(not orb.is_empty(), "a forced chance places the orb on the real route")
	if orb.is_empty():
		flow.call("_reset_runtime_state")
		return
	var gold_total := _count_kind(pickups, TowerAscentRoutePickupState.KIND_GOLD)
	var muhon_total := _count_kind(pickups, TowerAscentRoutePickupState.KIND_MUHON)
	var balances_before: Dictionary = flow.get_run_state_snapshot()
	var serve: Object = flow.get("_route_serve_runtime")
	serve.debug_serve_toward(orb.get("position", Vector2.ZERO))
	var steps := 0
	while not flow.is_route_magnet_active() and steps < 240:
		flow.update_selective(TICK)
		steps += 1
	_expect(flow.is_route_magnet_active(), "the physical ball contact with the orb starts the pull (%d ticks)" % steps)
	flow.debug_launch_at_target(0)
	var flash_ticks := 0
	while not flow.is_route_arrival_flash_active() and flash_ticks < 360 and flow.get_phase_name() == "ROUTE_AIM":
		flow.update_selective(TICK)
		flash_ticks += 1
	_expect(flow.is_route_arrival_flash_active(), "the relaunched ball reaches a node while the pull runs")
	var resolve_ticks := 0
	var pending_on_last_aim_tick := -1
	var balances_on_last_aim_tick: Dictionary = {}
	var magnet_done_when_resolved := false
	while flow.get_phase_name() == "ROUTE_AIM" and resolve_ticks < int(8.0 / TICK):
		pending_on_last_aim_tick = int(flow.get_route_magnet_debug_snapshot().get("pending_count", -1))
		balances_on_last_aim_tick = flow.get_run_state_snapshot()
		flow.update_selective(TICK)
		resolve_ticks += 1
		if flow.get_phase_name() != "ROUTE_AIM":
			var magnet: Dictionary = flow.get_route_magnet_debug_snapshot()
			magnet_done_when_resolved = not bool(magnet.get("active", true)) and int(magnet.get("pending_count", -1)) == 0
	var flash_ticks_expected := int(round(TowerAscentRouteArrivalFlashState.DURATION_SEC / TICK))
	_expect(
		flow.get_phase_name() == "MAP_TRANSITION" and absi(resolve_ticks - flash_ticks_expected) <= 1,
		"a node hit mid-pull moves on when its one-second flash ends, not when the pull ends (%d ticks)" % resolve_ticks
	)
	_expect(pending_on_last_aim_tick > 0, "bonuses were still flying when the route moved on (pending=%d)" % pending_on_last_aim_tick)
	_expect(magnet_done_when_resolved, "the move-on tick lands every bonus that was still flying (no pull survives the route)")
	var balances: Dictionary = flow.get_run_state_snapshot()
	_expect(
		int(balances.get("gold", 0)) - int(balances_before.get("gold", 0)) == gold_total * 100
		and int(balances.get("muhon", 0)) - int(balances_before.get("muhon", 0)) == muhon_total,
		"every route currency is credited exactly once by the move-on tick (%s -> %s)" % [str(balances_before), str(balances)]
	)
	_expect(
		balances_on_last_aim_tick != balances,
		"the still-flying bonuses are credited on the move-on tick itself (%s -> %s)" % [str(balances_on_last_aim_tick), str(balances)]
	)
	print("MAGNET_NODE_HIT orb_ticks=%d flash_ticks=%d resolve_ticks=%d pending_at_move_on=%d gold=%d muhon=%d" % [steps, flash_ticks, resolve_ticks, pending_on_last_aim_tick, gold_total, muhon_total])
	flow.call("_reset_runtime_state")


# 5) 도착 섬광은 제 길이(1초)에 정확히 한 번 끝난다(끌림 보류 없음). 슬롯이 차서 거절된 꾸러미는 공 접촉 때처럼
#    원래 자리(배치 영역 안)로 돌아가 다시 공에 닿을 수 있고, 그때 받아지면 꾸러미 자리에서 획득 연출이 시작된다.
func _verify_flash_duration_and_rejected_bag_returns() -> void:
	_leg_count += 1
	var flash := TowerAscentRouteArrivalFlashState.new()
	flash.begin_route({"seed": 7, "state": 7})
	_expect(bool(flash.begin("node_a", Vector2(200.0, 160.0), 30.0, false).get("accepted", false)), "flash fixture begins")
	var edge_tick := -1
	var edges := 0
	for tick in range(120):
		if flash.advance(TICK):
			edges += 1
			if edge_tick < 0:
				edge_tick = tick + 1
	_expect(
		edges == 1 and absi(edge_tick - int(round(TowerAscentRouteArrivalFlashState.DURATION_SEC / TICK))) <= 1 and not flash.is_active(),
		"the arrival flash completes once at its own duration (tick %d, edges %d)" % [edge_tick, edges]
	)
	var flow := TowerAscentFlowOwner.new()
	var owner := MagnetOwner.new()
	var registry := MagnetRegistry.new()
	var item_runtime := MagnetActiveItemRuntime.new()
	item_runtime.accept = false
	registry.instances["game_audio"] = MagnetGameAudio.new()
	registry.instances["currency_gain_rise_state"] = MagnetRiseProbe.new()
	registry.instances["active_item_runtime"] = item_runtime
	_expect(flow.ensure_run_started(owner, {"run_id": "route-magnet-full-bag", "run_state": {"gold": 0, "muhon": 0}}), "full-bag fixture run must start")
	flow.set("_active_owner", owner)
	flow.set("_active_registry", registry)
	var state: Object = flow.get("_route_pickup_state")
	flow.get("_route_pickup_feedback_state").begin_route(flow.get("_gameplay_rng_state").duplicate(true))
	_begin(state, 81, 1.0)
	var orb := _first_kind(state.get_pickups(), TowerAscentRoutePickupState.KIND_MAGNET_ORB)
	var bag := _first_kind(state.get_pickups(), TowerAscentRoutePickupState.KIND_ACTIVE_ITEM)
	var bag_id := str(bag.get("id", ""))
	var bag_seat: Vector2 = bag.get("position", Vector2.ZERO)
	flow.call("_collect_route_pickup_contacts", [str(orb.get("id", ""))])
	_expect(state.is_magnet_pulling(bag_id) and state.get_pickup(bag_id).is_empty(), "the bag flies with the bonuses even when the slots may be full")
	for tick in range(int(5.4 / TICK)):
		flow.call("_update_route_serve", TICK)
	var returned: Dictionary = state.get_pickup(bag_id)
	_expect(item_runtime.calls.size() == 1 and not bool(item_runtime.calls[0].get("accepted", true)), "the arriving bag asks the item runtime once and is refused")
	_expect(
		not returned.is_empty() and not bool(returned.get("consumed", true)) and not state.is_magnet_pulling(bag_id)
		and (returned.get("position", Vector2.ZERO) as Vector2).is_equal_approx(bag_seat)
		and _count_kind(state.get_pickups(), TowerAscentRoutePickupState.KIND_ACTIVE_ITEM) == 1,
		"a refused bag goes back to its own seat on the field, unconsumed"
	)
	_expect(TowerAscentTuning.route_pickup_placement_rect(FIXTURE_WIDTH).has_point(bag_seat), "the returned seat stays inside the placement rect (route save validation)")
	item_runtime.accept = true
	flow.call("_collect_route_pickup_contacts", [bag_id])
	_expect(
		item_runtime.calls.size() == 2 and bool(item_runtime.calls[1].get("accepted", false))
		and (item_runtime.calls[1].get("position", Vector2.ZERO) as Vector2).is_equal_approx(bag_seat)
		and bool((state.get_pickup(bag_id) as Dictionary).get("consumed", false))
		and _count_kind(state.get_pickups(), TowerAscentRoutePickupState.KIND_ACTIVE_ITEM) == 0,
		"a later ball contact still collects the returned bag, from the bag's own seat"
	)
	flow.call("_finish_vertical_slice")
	flow.call("_reset_runtime_state")
	registry.instances.clear()


# 6) 경로 정리는 끌려오는 보너스를 남기고, 초기화·새 경로는 끌림을 지운다.
func _verify_clear_route_and_reset_boundaries() -> void:
	_leg_count += 1
	var state := TowerAscentRoutePickupState.new()
	_begin(state, 81, 1.0)
	var orb := _first_kind(state.get_pickups(), TowerAscentRoutePickupState.KIND_MAGNET_ORB)
	state.consume(str(orb.get("id", "")))
	var anchor := Vector2(380.0, 699.0)
	var pulled := int(state.start_magnet_pull(orb.get("position", Vector2.ZERO), anchor))
	state.clear_route()
	_expect(state.get_pickups().is_empty() and state.is_magnet_active(), "a node hit clears the field but keeps the bonuses already in flight")
	var arrivals := 0
	for tick in range(int(5.4 / TICK)):
		for arrival in state.advance_magnet(TICK, anchor):
			if not state.get_pickup(str(arrival.get("id", ""))).is_empty():
				arrivals += 1
	_expect(arrivals == pulled, "every in-flight bonus survives the field clear and lands (%d/%d)" % [arrivals, pulled])
	var again := TowerAscentRoutePickupState.new()
	_begin(again, 81, 1.0)
	var again_orb := _first_kind(again.get_pickups(), TowerAscentRoutePickupState.KIND_MAGNET_ORB)
	again.consume(str(again_orb.get("id", "")))
	again.start_magnet_pull(again_orb.get("position", Vector2.ZERO), anchor)
	again.reset()
	_expect(not again.is_magnet_active() and not bool(again.get_magnet_visual_model().get("active", true)), "a run reset drops the pull and the orb")
	_begin(again, 82, 0.0)
	_expect(not again.is_magnet_active() and again.get_pickups().size() > 0, "a new route entry starts without a pull")
	var renewed := TowerAscentRoutePickupState.new()
	_begin(renewed, 81, 1.0)
	var renewed_orb := _first_kind(renewed.get_pickups(), TowerAscentRoutePickupState.KIND_MAGNET_ORB)
	renewed.consume(str(renewed_orb.get("id", "")))
	renewed.start_magnet_pull(renewed_orb.get("position", Vector2.ZERO), anchor)
	_begin(renewed, 83, 0.0)
	var none_pulled := true
	for pickup in renewed.get_pickups():
		none_pulled = none_pulled and not renewed.is_magnet_pulling(str(pickup.get("id", "")))
	_expect(not renewed.is_magnet_active() and none_pulled, "re-entering a route mid-pull resets the pull set")


# 7) 호스트: 후광(가산) → 구슬(구슬 셰이더) → 별빛(가산) 세 레이어가 같은 모델로 그린다.
func _verify_host_draws_three_layers() -> void:
	_leg_count += 1
	var canvas := Node2D.new()
	canvas.name = "MagnetOrbHostSealCanvas"
	root.add_child(canvas)
	var presentation: Object = TowerAscentFlowRenderer.new()._route_presentation
	var host: Node = presentation.prewarm_route_collision_fx_host(canvas)
	_expect(host != null and host.is_inside_tree(), "route entry prewarm attaches the host")
	if host == null:
		canvas.queue_free()
		return
	var status: Dictionary = host.get_debug_status()
	_expect(
		bool(status.get("orb_material_ok", false)) and bool(status.get("magnet_light_material_ok", false))
		and bool(status.get("halo_material_ok", false)) and bool(status.get("piece_material_ok", false)),
		"every layer holds its own material; magnet light is a shaderless ADD material (%s)" % str(status)
	)
	_expect(
		status.get("layer_order", []) == ["RouteCollisionHaloLayer", "RouteMagnetGlowLayer", "RouteMagnetOrbLayer", "RouteCollisionPieceLayer", "RouteMagnetSparkLayer"],
		"draw order: collision glow, magnet glow, orb body, collision pieces, magnet sparks (%s)" % str(status.get("layer_order", []))
	)
	var renderer: Object = TowerAscentRouteCollisionFxRenderer.new()
	var state := TowerAscentRoutePickupState.new()
	_begin(state, 81, 1.0)
	var layout := {"game_offset": Vector2(40.0, 20.0), "render_scale": 1.25, "width": FIXTURE_WIDTH}
	host.sync(renderer, [], {}, layout, state.get_magnet_visual_model())
	_expect(host.visible, "a floating orb alone keeps the host live")
	await process_frame
	await process_frame
	status = host.get_debug_status()
	_expect(
		int(status.get("orb_last_drawn", 0)) == 1
		and int(status.get("magnet_glow_last_drawn", 0)) == 3
		and int(status.get("magnet_spark_last_drawn", 0)) == TowerAscentRouteCollisionFxRenderer.MAGNET_ORB_SPARK_COUNT
		and int(status.get("halo_last_drawn", -1)) == 0 and int(status.get("piece_last_drawn", -1)) == 0,
		"floating orb: one shader body, three ADD glows, orbiting sparks; the collision layers draw none of it (%s)" % str(status)
	)
	var orb := _first_kind(state.get_pickups(), TowerAscentRoutePickupState.KIND_MAGNET_ORB)
	state.consume(str(orb.get("id", "")))
	var pulled := int(state.start_magnet_pull(orb.get("position", Vector2.ZERO), Vector2(380.0, 699.0)))
	for tick in range(6):
		state.advance_magnet(TICK, Vector2(380.0, 699.0))
	host.sync(renderer, [], {}, layout, state.get_magnet_visual_model())
	await process_frame
	await process_frame
	status = host.get_debug_status()
	var burst_glow_floor := 1 + TowerAscentRouteCollisionFxRenderer.MAGNET_BURST_BEAD_COUNT + 3 + pulled
	var burst_spark_floor := 3 + TowerAscentRouteCollisionFxRenderer.MAGNET_BURST_SPARK_COUNT + pulled
	_expect(
		int(status.get("orb_last_drawn", 0)) == 1
		and int(status.get("magnet_glow_last_drawn", 0)) >= burst_glow_floor
		and int(status.get("magnet_spark_last_drawn", 0)) >= burst_spark_floor,
		"the hit draws the bursting orb, its rainbow ring, the player field and every caught bonus (%s)" % str(status)
	)
	for tick in range(int(5.4 / TICK)):
		state.advance_magnet(TICK, Vector2(380.0, 699.0))
	host.sync(renderer, [], {}, layout, state.get_magnet_visual_model())
	_expect(not host.visible and not bool(host.get_debug_status().get("orb_has_renderer", true)), "a finished pull with no orb lowers the host and drops the renderer")
	BattleFxRegistry.tear_down_from_canvas(canvas, true)
	canvas.queue_free()
	await process_frame


# 8) 즉시 드로우: 끌려오는 보너스는 원래 아이콘으로 비행 자리에 그리고, 호스트가 없으면 대체 원 그림이 남는다.
func _verify_presentation_flight_icons_and_fallback() -> void:
	_leg_count += 1
	var state := TowerAscentRoutePickupState.new()
	_begin(state, 81, 1.0)
	var flow := MagnetModelFlow.new()
	flow.state = state
	var presentation: Object = TowerAscentFlowRenderer.new()._route_presentation
	var recorder := CircleRecorder.new()
	_expect(int(presentation.debug_draw_route_magnet_fallback(recorder, flow)) == 4 and recorder.circles == 4, "without the host the floating orb keeps a material-free fallback")
	var orb := _first_kind(state.get_pickups(), TowerAscentRoutePickupState.KIND_MAGNET_ORB)
	state.consume(str(orb.get("id", "")))
	var pulled := int(state.start_magnet_pull(orb.get("position", Vector2.ZERO), Vector2(380.0, 699.0)))
	state.advance_magnet(0.8, Vector2(380.0, 699.0))
	var canvas := MagnetDrawCanvas.new()
	canvas.presentation = presentation
	canvas.flow = flow
	root.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(canvas.draw_passes >= 1 and canvas.flights_drawn == pulled, "every caught bonus is drawn with its own icon while it flies (%d/%d)" % [canvas.flights_drawn, pulled])
	for tick in range(int(5.0 / TICK)):
		state.advance_magnet(TICK, Vector2(380.0, 699.0))
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(canvas.flights_drawn == 0, "landed bonuses stop drawing as flights")
	canvas.queue_free()
	await process_frame


# 9) 전투 PSO step33 이 구슬 셰이더와 경로 가산 재질을 실제로 든 레이어로 예열하고 스스로 비운다.
func _verify_pso_coverage_and_warm_node() -> void:
	_leg_count += 1
	var source := FileAccess.get_file_as_string("res://scripts/core/battle_pso_prewarmer.gd")
	_expect(source.contains('"%s": "battle_pso.step33"' % MAGNET_ORB_SHADER_PATH), "the orb shader declares its step33 PSO owner")
	var step_body := SourceContractFunctionBody.extract(source, "func _prewarm_tower_route_collision_fx_shader(")
	_expect(step_body.contains("TowerRouteCollisionFxHost.build_pso_warm_node("), "step33 attaches the real orb-material warm node")
	var renderer: Object = TowerAscentRouteCollisionFxRenderer.new()
	var node: Node2D = TowerRouteCollisionFxHost.build_pso_warm_node(renderer)
	_expect(node.get_child_count() == 2, "the warm node holds the magnet light layer and the orb layer")
	if node.get_child_count() != 2:
		node.free()
		return
	var halo: Node2D = node.get_child(0)
	var orb_layer: Node2D = node.get_child(1)
	_expect(halo.material == TowerAscentRouteCollisionFxRenderer.peek_magnet_light_material() and orb_layer.material == TowerAscentRouteCollisionFxRenderer.peek_orb_material(), "each warm layer holds the production material")
	_expect((TowerAscentRouteCollisionFxRenderer.peek_orb_material().shader as Shader).resource_path == MAGNET_ORB_SHADER_PATH, "the orb material uses the orb shader")
	root.add_child(node)
	for frame in range(TowerRouteCollisionFxHost.PSO_WARM_FRAMES + 3):
		await process_frame
	_expect(int(halo.get("draw_count")) >= 1 and int(orb_layer.get("draw_count")) >= 1, "both warm layers issue a draw")
	_expect(halo.get("renderer") == null and (orb_layer.get("magnet_model") as Dictionary).is_empty() and not orb_layer.is_processing(), "warm layers clear themselves after the warm frames")
	node.queue_free()
	await process_frame


# 10) 저장 스냅샷(경로 인스턴스 WIP)이 있으면: 끌림 중에는 경로 스냅샷을 내지 않고, 구슬 종류를 복원 검증이 받는다.
func _verify_route_snapshot_guard_when_present() -> void:
	_leg_count += 1
	var flow := TowerAscentFlowOwner.new()
	if not flow.has_method("get_route_instance_snapshot"):
		print("MAGNET_SNAPSHOT_GUARD skipped=no_route_instance_snapshot")
		return
	flow.debug_set_route_magnet_orb_chance(1.0)
	_expect(flow.begin_vertical_slice(null, Callable(), {"run_id": "route-magnet-snapshot", "map_seed": MAP_SEED}), "snapshot fixture flow begins")
	var state: Object = flow.get("_route_pickup_state")
	var exported: Array = state.export_route_pickups()
	var restore_probe := TowerAscentRoutePickupState.new()
	_expect(_count_kind(flow.get_route_pickups(), TowerAscentRoutePickupState.KIND_MAGNET_ORB) == 1 and restore_probe.restore_route_pickups(exported), "a saved route with the orb restores")
	_expect(not flow.get_route_instance_snapshot().is_empty(), "a waiting route without a pull still snapshots")
	var orb := _first_kind(flow.get_route_pickups(), TowerAscentRoutePickupState.KIND_MAGNET_ORB)
	flow.call("_collect_route_pickup_contacts", [str(orb.get("id", ""))])
	_expect(flow.is_route_magnet_active() and flow.get_route_instance_snapshot().is_empty(), "no route snapshot while bonuses are in flight")
	for tick in range(int(5.4 / TICK)):
		flow.update_selective(TICK)
	_expect(not flow.is_route_magnet_active() and not flow.get_route_instance_snapshot().is_empty(), "after the pull the waiting route snapshots again")
	print("MAGNET_SNAPSHOT_GUARD skipped=false")
	flow.call("_reset_runtime_state")


func _begin(state: Object, seed_value: int, chance: float) -> Dictionary:
	var candidates: Array[Dictionary] = [{"name": "gauge_charge", "type": "active", "chance": 1.0}]
	return state.begin(
		{"seed": seed_value, "state": seed_value},
		_targets(),
		candidates,
		null,
		FIXTURE_WIDTH,
		1.0,
		{},
		chance
	)


func _targets() -> Array[Dictionary]:
	return [
		{"id": "left", "position": Vector2(220.0, 150.0), "hit_radius": 36.0},
		{"id": "right", "position": Vector2(540.0, 150.0), "hit_radius": 36.0},
	]


func _count_kind(pickups: Array[Dictionary], kind: String) -> int:
	var count := 0
	for pickup in pickups:
		if str(pickup.get("kind", "")) == kind:
			count += 1
	return count


func _first_kind(pickups: Array[Dictionary], kind: String) -> Dictionary:
	for pickup in pickups:
		if str(pickup.get("kind", "")) == kind:
			return pickup
	return {}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

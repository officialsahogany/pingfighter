extends SceneTree

# 지굴왕 땅굴파기 발동 → 땅굴 판 자리에서 바위 8개(피드백28 B6, 옛 4~5개)가 보스 벽쪽(청린귀 방어벽
# 띠)으로 튀어나가 흩어지고, 5초 뒤부터 0.4~1초 간격으로 하나씩 자연 파괴된다.
# 바위는 좀더 미리 흩뿌려진다(사용자 2026-09-22): 760·1334 폭 모두 마지막 바위까지 굴 파기(0.5초)가
# 끝나기 전에 착지해, 보스가 땅속을 이동하는 동안 벽이 이미 서 있다.
# 실제 Stage2PillarBackground + 실제 molewang state 를 관통해 봉인한다.

const Stage2MolewangBossState := preload("res://scripts/stages/stage2/stage2_molewang_boss_state.gd")
const Stage2PillarBackground := preload("res://scripts/stages/stage2/stage2_pillar_background.gd")
const Stage2QuakeRockDropState := preload("res://scripts/stages/stage2/stage2_quake_rock_drop_state.gd")
const Stage2RockLifecycleCoordinator := preload("res://scripts/stages/stage2/stage2_rock_lifecycle_coordinator.gd")
const Stage2RockQuery := preload("res://scripts/stages/stage2/stage2_rock_query.gd")

const EXPECTED_LEG_COUNT := 6
const TICK := 1.0 / 72.0
const BOSS_WIDTH := 124.0
const BOSS_HEIGHT := 40.0

var _failures: Array[String] = []
var _leg_count := 0


class FakeAudio:
	extends RefCounted

	var spawn_calls := 0
	var break_calls := 0
	var tunnel_start_calls := 0

	func play_stage2_rock_spawn() -> void:
		spawn_calls += 1

	func play_stage2_stonebreak_for_size(_size: float) -> void:
		break_calls += 1

	func play_stage2_molewang_tunnel_start() -> void:
		tunnel_start_calls += 1


func _init() -> void:
	_verify_activation_spawns_scattered_wall_rocks()
	_verify_burst_flight_arc_and_landing()
	_verify_wide_field_wall_lands_before_dig_ends()
	_verify_timed_one_by_one_crumble()
	_verify_plain_expiry_and_no_arc_paths_unchanged()
	_verify_missing_background_and_full_field_gates()
	if _leg_count != EXPECTED_LEG_COUNT:
		_failures.append("smoke legs aborted: %d/%d completed" % [_leg_count, EXPECTED_LEG_COUNT])

	if _failures.is_empty():
		print("stage2_molewang_tunnel_burst_rocks_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _build_context(width: float = 760.0) -> Dictionary:
	return {
		"current_stage": 2,
		"stage_boss_variant": "molewang",
		"ball_active": true,
		"waiting_for_serve": false,
		"ball_pos": Vector2(300.0, 60.0),
		"ball_vel": Vector2(4.0, 6.0),
		"ball_size": 32.0,
		"boss_pos": Vector2(width * 0.5 - BOSS_WIDTH * 0.5, 25.0),
		"boss_y": 25.0,
		"boss_paddle_width": BOSS_WIDTH,
		"boss_hitbox_height": BOSS_HEIGHT,
		"player_pos": Vector2(width * 0.5 - 77.5, 700.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"play_left": 0.0,
		"play_right": width,
		"width": width,
		"height": 750.0,
	}


func _trigger_tunnel(state: Object, background: Object, audio: Object, context: Dictionary) -> Dictionary:
	var deps := {"audio": audio, "stage_background": background}
	state.update(0.0, context, deps)
	state.tunnel_cooldown = 0.0
	state.spinning_claw_cooldown = 10.0
	# Tunnel Raid auto-starts from the production update owner once ready.
	return state.update(0.0, context, deps)


func _expected_origin(context: Dictionary) -> Vector2:
	var boss_pos: Vector2 = context["boss_pos"]
	return Vector2(boss_pos.x + BOSS_WIDTH * 0.5, float(context["boss_y"]) + BOSS_HEIGHT)


func _verify_activation_spawns_scattered_wall_rocks() -> void:
	var background := Stage2PillarBackground.new()
	var state := Stage2MolewangBossState.new()
	var audio := FakeAudio.new()
	var context := _build_context()
	var hit: Dictionary = _trigger_tunnel(state, background, audio, context)
	_expect(bool(hit.get("molewang_tunnel_triggered", false)), "tunnel dig must auto-trigger through the production update owner")
	var count: int = int(hit.get("molewang_tunnel_burst_rock_count", -1))
	_expect(count == 8 and Stage2RockLifecycleCoordinator.TUNNEL_BURST_ROCK_COUNT_MIN == 8 and Stage2RockLifecycleCoordinator.TUNNEL_BURST_ROCK_COUNT_MAX == 8, "tunnel dig must throw 8 rocks (feedback28 B6), got %d" % count)
	_expect(background.get_rock_count() == count, "the reported burst count must match live rocks in the stage background")
	_expect(audio.spawn_calls == 1 and audio.tunnel_start_calls == 1, "burst must play one rock-spawn cue alongside the tunnel start cue")
	var origin := _expected_origin(context)
	var xs: Array[float] = []
	var lifetimes: Array[float] = []
	for rock_value in background.rocks:
		var rock: Dictionary = rock_value
		_expect(bool(rock.get("tunnel_burst", false)) and bool(rock.get("expire_destroy", false)), "burst rocks must carry the tunnel_burst + expire_destroy tags")
		_expect(bool(rock.get("falling", false)), "burst rocks must start in flight")
		_expect((rock.get("start_pos", Vector2.ZERO) as Vector2).is_equal_approx(origin), "burst rocks must launch from the dig ground point")
		var target: Vector2 = rock.get("target_pos", Vector2.ZERO)
		_expect(
			target.y >= Stage2RockLifecycleCoordinator.CRISIS_ROCK_WALL_Y_MIN
				and target.y <= Stage2RockLifecycleCoordinator.CRISIS_ROCK_WALL_Y_MAX,
			"burst rocks must land inside the boss-wall band (crisis wall Y band), got %.1f" % target.y
		)
		_expect(target.x >= 70.0 and target.x <= 690.0, "burst rock targets must stay inside the wall X span")
		_expect(float(rock.get("launch_arc", 0.0)) > 0.0, "burst rocks must carry a positive launch arc")
		_expect(int(rock.get("hp", 0)) == 1 and not bool(rock.get("is_golden", false)), "burst rocks are one-hit, never golden")
		xs.append(target.x)
		lifetimes.append(float(rock.get("life", -1.0)))
	var distinct_x := true
	for a in range(xs.size()):
		for b in range(a + 1, xs.size()):
			if absf(xs[a] - xs[b]) < 1.0:
				distinct_x = false
	_expect(distinct_x, "burst rocks must scatter to distinct X positions")
	lifetimes.sort()
	_expect(is_equal_approx(lifetimes[0], Stage2RockLifecycleCoordinator.TUNNEL_BURST_HOLD_SEC), "the first crumble must be scheduled exactly 5s after the dig")
	for index in range(1, lifetimes.size()):
		var gap: float = lifetimes[index] - lifetimes[index - 1]
		_expect(gap >= 0.4 - 0.0001 and gap <= 1.0 + 0.0001, "consecutive crumbles must be 0.4~1.0s apart, got %.3f" % gap)
	# Reverse leg: the burst is not the crisis wall (no water-cannon cancel tagging).
	_expect(not bool((background.rocks[0] as Dictionary).get("crisis_wall", false)), "burst rocks must not masquerade as the rage crisis wall")
	_leg_count += 1


func _verify_burst_flight_arc_and_landing() -> void:
	var background := Stage2PillarBackground.new()
	var state := Stage2MolewangBossState.new()
	var audio := FakeAudio.new()
	var context := _build_context()
	_trigger_tunnel(state, background, audio, context)
	var query := Stage2RockQuery.new()
	var origin := _expected_origin(context)
	var deps := {"audio": audio}
	var saw_airborne_above_both_endpoints := false
	var saw_unlanded_rock := false
	var elapsed := 0.0
	while elapsed < 0.30:
		background.update(TICK, context, deps)
		elapsed += TICK
		for rock_value in background.rocks:
			var rock: Dictionary = rock_value
			if float(rock.get("drop_delay", 0.0)) > 0.0 or not bool(rock.get("falling", false)):
				continue
			saw_unlanded_rock = saw_unlanded_rock or not query.is_landed(rock)
			var pos: Vector2 = rock.get("pos", Vector2.ZERO)
			var target: Vector2 = rock.get("target_pos", Vector2.ZERO)
			if pos.y < minf(origin.y, target.y) - 8.0:
				saw_airborne_above_both_endpoints = true
	_expect(saw_airborne_above_both_endpoints, "mid-flight rocks must rise above both the dig point and the landing band (parabolic pop-out)")
	_expect(saw_unlanded_rock, "in-flight rocks must read as not landed so ball contact ignores them")
	_advance_to_dig_end_and_expect_wall_standing(background, query, context, deps, elapsed, 760.0)
	while elapsed < 1.5:
		background.update(TICK, context, deps)
		elapsed += TICK
	_expect(background.get_rock_count() >= 4, "no rock may crumble during the flight/hold window")
	for rock_value in background.rocks:
		var rock: Dictionary = rock_value
		_expect(query.is_landed(rock), "every burst rock must have landed by 1.5s")
		_expect((rock.get("pos", Vector2.ZERO) as Vector2).is_equal_approx(rock.get("target_pos", Vector2.ONE)), "landed burst rocks must sit exactly on their scatter target")
		_expect(is_equal_approx(float(rock.get("shadow_scale", 0.0)), 1.0), "landed burst rocks must restore the full ground shadow")
	_leg_count += 1


func _verify_wide_field_wall_lands_before_dig_ends() -> void:
	# 1334 폭에서는 가장자리 바위가 가장 멀리 난다. 옛 0.05초 간격 + 0.40 + px*0.0005 비행은 마지막
	# 바위가 발동 1초 뒤에나 앉아 보스가 이미 아래에서 솟는 시점이었다(사용자 2026-09-22).
	var background := Stage2PillarBackground.new()
	var state := Stage2MolewangBossState.new()
	var audio := FakeAudio.new()
	var context := _build_context(1334.0)
	var hit: Dictionary = _trigger_tunnel(state, background, audio, context)
	_expect(int(hit.get("molewang_tunnel_burst_rock_count", -1)) == 8, "wide-field dig must still throw 8 rocks")
	var query := Stage2RockQuery.new()
	var max_x := 0.0
	for rock_value in background.rocks:
		var rock: Dictionary = rock_value
		max_x = maxf(max_x, (rock.get("target_pos", Vector2.ZERO) as Vector2).x)
	_expect(max_x > 760.0, "wide-field burst must scatter into the right extension so the far-flight case is exercised")
	_advance_to_dig_end_and_expect_wall_standing(background, query, context, {"audio": audio}, 0.0, 1334.0)
	_leg_count += 1


func _advance_to_dig_end_and_expect_wall_standing(
	background: Object,
	query: Object,
	context: Dictionary,
	deps: Dictionary,
	elapsed: float,
	width: float
) -> void:
	# 발동 직후의 발사 지연 + 비행 시간 합이 곧 착지 시각이다. 틱 반올림과 무관한 계약 씰.
	var dig_sec: float = Stage2MolewangBossState.TUNNEL_DIG_SEC
	var latest_landing := 0.0
	for rock_value in background.rocks:
		var rock: Dictionary = rock_value
		if query.is_landed(rock):
			continue
		latest_landing = maxf(latest_landing, float(rock.get("drop_delay", 0.0)) + float(rock.get("fall_timer", 0.0)))
	_expect(
		latest_landing + elapsed < dig_sec,
		"[%.0f] the last burst rock must be scheduled to land before the dig ends (%.2fs), got %.3fs" % [width, dig_sec, latest_landing + elapsed]
	)
	# 시뮬레이션 씰: 굴 파기가 끝나는 틱에 바위 전부가 착지 상태(= 공과 충돌하는 벽)여야 한다.
	while elapsed + 0.00001 < dig_sec:
		background.update(TICK, context, deps)
		elapsed += TICK
	var landed_count := 0
	for rock_value in background.rocks:
		var rock: Dictionary = rock_value
		if query.is_landed(rock):
			landed_count += 1
	_expect(
		landed_count == background.get_rock_count() and landed_count > 0,
		"[%.0f] every burst rock must stand as a wall by the end of the dig (%.2fs), landed %d/%d" % [width, dig_sec, landed_count, background.get_rock_count()]
	)


func _verify_timed_one_by_one_crumble() -> void:
	var background := Stage2PillarBackground.new()
	var state := Stage2MolewangBossState.new()
	var audio := FakeAudio.new()
	var context := _build_context()
	var hit: Dictionary = _trigger_tunnel(state, background, audio, context)
	var count: int = int(hit.get("molewang_tunnel_burst_rock_count", 0))
	var deps := {"audio": audio}
	var elapsed := 0.0
	while elapsed < 4.9:
		background.update(TICK, context, deps)
		elapsed += TICK
	_expect(background.get_rock_count() == count, "all burst rocks must survive until the 5s hold elapses")
	_expect(audio.break_calls == 0, "no crumble cue may fire before the 5s hold")
	var removal_times: Array[float] = []
	var previous_count: int = background.get_rock_count()
	var fragments_after_first_crumble := -1
	while elapsed < 12.0 and background.get_rock_count() > 0:
		background.update(TICK, context, deps)
		elapsed += TICK
		var live: int = background.get_rock_count()
		if live < previous_count:
			_expect(previous_count - live == 1, "burst rocks must crumble one at a time, never in a batch")
			removal_times.append(elapsed)
			if fragments_after_first_crumble < 0:
				fragments_after_first_crumble = background.get_rock_fragment_count()
			previous_count = live
	_expect(removal_times.size() == count, "every burst rock must crumble on its own, got %d/%d" % [removal_times.size(), count])
	if not removal_times.is_empty():
		_expect(absf(removal_times[0] - 5.0) <= TICK * 1.5, "the first crumble must land at ~5.0s, got %.3f" % removal_times[0])
	for index in range(1, removal_times.size()):
		var gap: float = removal_times[index] - removal_times[index - 1]
		_expect(gap >= 0.4 - TICK * 1.5 and gap <= 1.0 + TICK * 1.5, "live crumble gaps must stay within 0.4~1.0s, got %.3f" % gap)
	_expect(fragments_after_first_crumble > 0, "a natural crumble must burst rock fragments like a real break")
	_expect(audio.break_calls == count, "each natural crumble must play the stonebreak cue, got %d/%d" % [audio.break_calls, count])
	_leg_count += 1


func _verify_plain_expiry_and_no_arc_paths_unchanged() -> void:
	# Reverse leg: a finite-life rock WITHOUT expire_destroy keeps the quiet
	# expiry (no fragments, no stonebreak cue).
	var background := Stage2PillarBackground.new()
	var audio := FakeAudio.new()
	background.rocks = [{
		"id": 90,
		"pos": Vector2(400.0, 300.0),
		"target_pos": Vector2(400.0, 300.0),
		"quake_offset": Vector2.ZERO,
		"falling": false,
		"drop_delay": 0.0,
		"radius": 20.0,
		"visual_radius": 40.0,
		"hp": 1,
		"life": 0.01,
	}]
	background.update(0.02, {"current_stage": 2}, {"audio": audio})
	_expect(background.rocks.is_empty(), "plain finite-life rock must still expire")
	_expect(background.get_rock_fragment_count() == 0 and audio.break_calls == 0, "plain expiry must not gain fragments or a stonebreak cue")

	# No-arc timed drop stays byte-identical: straight lerp, no shadow_scale write.
	var plain := {
		"pos": Vector2.ZERO,
		"start_pos": Vector2(0.0, 100.0),
		"target_pos": Vector2(100.0, 100.0),
		"falling": true,
		"fall_timer": 0.2,
		"fall_total": 0.2,
		"drop_delay": 0.0,
	}
	Stage2QuakeRockDropState.update_timed_drop(plain, 0.1, Vector2(100.0, 100.0), 0.34, 0.42)
	var expected_eased: float = 1.0 - pow(0.5, 3.0)
	_expect((plain["pos"] as Vector2).is_equal_approx(Vector2(100.0 * expected_eased, 100.0)), "a rock without launch_arc must keep the straight eased lerp")
	_expect(not plain.has("shadow_scale"), "a rock without launch_arc must not gain a shadow_scale write")
	var arced := plain.duplicate(true)
	arced["fall_timer"] = 0.2
	arced["launch_arc"] = 50.0
	Stage2QuakeRockDropState.update_timed_drop(arced, 0.1, Vector2(100.0, 100.0), 0.34, 0.42)
	_expect(is_equal_approx((arced["pos"] as Vector2).y, 100.0 - 50.0), "at half progress the arc must lift the rock by the full launch_arc height")
	_leg_count += 1


func _verify_missing_background_and_full_field_gates() -> void:
	var state := Stage2MolewangBossState.new()
	var context := _build_context()
	var deps := {"audio": FakeAudio.new()}
	state.update(0.0, context, deps)
	state.tunnel_cooldown = 0.0
	state.spinning_claw_cooldown = 10.0
	var hit: Dictionary = state.update(0.0, context, deps)
	_expect(bool(hit.get("molewang_tunnel_triggered", false)), "tunnel dig must still auto-trigger without a stage background")
	_expect(int(hit.get("molewang_tunnel_burst_rock_count", -1)) == 0, "without a stage background the burst count must report zero")

	var background := Stage2PillarBackground.new()
	var full: Array = []
	for index in range(Stage2RockLifecycleCoordinator.MAX_ROCKS):
		full.append({
			"id": 100 + index,
			"pos": Vector2(80.0 + 70.0 * index, 300.0),
			"target_pos": Vector2(80.0 + 70.0 * index, 300.0),
			"quake_offset": Vector2.ZERO,
			"falling": false,
			"drop_delay": 0.0,
			"radius": 20.0,
			"visual_radius": 40.0,
			"hp": 1,
			"life": -1.0,
		})
	background.rocks = full
	var spawned: int = background.spawn_tunnel_burst_rocks(Vector2(380.0, 65.0), deps)
	_expect(spawned == 0 and background.get_rock_count() == Stage2RockLifecycleCoordinator.MAX_ROCKS, "a full rock field must refuse the burst instead of exceeding MAX_ROCKS")
	_leg_count += 1


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

extends SceneTree

# 피드백28 A6·A7(2026-09-17) 거미각시 거미줄.
# A6 거미줄 발사·연쇄 거미줄 발사(분노)의 거미줄은 착지 8~10초 뒤 자연 소멸한다(옛 계약: 일반 5초, 분노 영구).
# A7 거미줄 목표 x 는 HUD 로프(기력구슬·활주구슬) 안쪽으로 반지름만큼 들여온 범위에만 떨어진다(구슬 위=패들이 못 닿는다).
#    로프가 없으면(760/비풀블리드) 옛 전장 여백 그대로.
const Arachne := preload("res://scripts/stages/stage2/stage2_arachne_boss_state.gd")

const WIDTH := 1334.0
const ROPE_LEFT := 190.0
const ROPE_RIGHT := 1144.0
const R := Arachne.WEB_TRAP_RADIUS

var _failures: Array[String] = []


func _init() -> void:
	_lifetime_bounds()
	_normal_web_expires()
	_rage_web_expires()
	_web_trap_target_inside_ropes()
	_rage_targets_inside_ropes()
	_no_rope_keeps_legacy_margins()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback28_spider_web_lifetime_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _context(with_ropes: bool, width: float = WIDTH) -> Dictionary:
	var context := {
		"current_stage": 2,
		"stage_boss_variant": "arachne",
		"width": width,
		"play_left": 0.0,
		"play_right": width,
		"ball_active": true,
		"boss_pos": Vector2(width * 0.5 - 65.0, 25.0),
		"boss_paddle_width": 130.0,
		"player_pos": Vector2(width * 0.5, 700.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"dash_snapshot": {"active": false},
	}
	if with_ropes:
		context["player_rope_left"] = ROPE_LEFT
		context["player_rope_right"] = ROPE_RIGHT
	return context


func _land(state: Object, rage: bool) -> Dictionary:
	state._land_web_projectile({"target": Vector2(600.0, 700.0), "rage": rage, "golden": false})
	return state.web_traps[state.web_traps.size() - 1]


func _lifetime_bounds() -> void:
	_expect(Arachne.WEB_TRAP_DURATION_MIN_SEC == 8.0 and Arachne.WEB_TRAP_DURATION_MAX_SEC == 10.0, "web lifetime is 8~10s (%s~%s)" % [Arachne.WEB_TRAP_DURATION_MIN_SEC, Arachne.WEB_TRAP_DURATION_MAX_SEC])
	var state: Object = Arachne.new()
	state.rng.seed = 4242
	var lowest := INF
	var highest := -INF
	for index in range(200):
		var trap := _land(state, index % 2 == 1)
		var remaining := float(trap.get("remaining", -1.0))
		lowest = minf(lowest, remaining)
		highest = maxf(highest, remaining)
	_expect(lowest >= 8.0 and highest <= 10.0 and highest - lowest > 0.5, "landed webs (normal and rage) get a lifetime in [8, 10] (min %.2f max %.2f)" % [lowest, highest])


func _run_until_gone(state: Object, context: Dictionary, seconds: float) -> float:
	var elapsed := 0.0
	while elapsed < seconds and not state.web_traps.is_empty():
		state._update_web_traps(0.05, context, {})
		elapsed += 0.05
	return elapsed


func _normal_web_expires() -> void:
	var state: Object = Arachne.new()
	state.rng.seed = 7
	var context := _context(true)
	var trap := _land(state, false)
	var lifetime := float(trap.get("remaining", 0.0))
	var elapsed := _run_until_gone(state, context, 12.0)
	_expect(state.web_traps.is_empty(), "a normal web disappears on its own")
	_expect(absf(elapsed - lifetime) <= 0.051, "it disappears at its 8~10s lifetime (elapsed %.2f, lifetime %.2f)" % [elapsed, lifetime])
	_expect(state.break_bursts.size() == 1, "natural expiry still plays the break burst")


func _rage_web_expires() -> void:
	var state: Object = Arachne.new()
	state.rng.seed = 9
	var context := _context(true)
	var trap := _land(state, true)
	_expect(float(trap.get("remaining", -1.0)) > 0.0, "a rage web is no longer permanent (remaining %s)" % trap.get("remaining"))
	var elapsed := _run_until_gone(state, context, 12.0)
	_expect(state.web_traps.is_empty() and elapsed >= 8.0 and elapsed <= 10.05, "a rage web disappears 8~10s after landing (elapsed %.2f)" % elapsed)
	# 7.9초 시점에는 아직 남아 있다.
	var early: Object = Arachne.new()
	early.rng.seed = 9
	_land(early, true)
	for index in range(158):
		early._update_web_traps(0.05, context, {})
	_expect(early.web_traps.size() == 1, "a rage web is still there at 7.9s")


func _collect_web_trap_targets(with_ropes: bool, samples: int) -> Array[float]:
	var xs: Array[float] = []
	var state: Object = Arachne.new()
	state.rng.seed = 1234
	var context := _context(with_ropes)
	for index in range(samples):
		state._activate_web_trap(context, {})
		xs.append(Vector2(state.web_trap_projectile["target"]).x)
		state.web_trap_projectile.clear()
	return xs


func _web_trap_target_inside_ropes() -> void:
	var xs := _collect_web_trap_targets(true, 300)
	var low := ROPE_LEFT + R
	var high := ROPE_RIGHT - R
	var inside := true
	var lowest := INF
	var highest := -INF
	for x in xs:
		inside = inside and x >= low and x <= high
		lowest = minf(lowest, x)
		highest = maxf(highest, x)
	_expect(inside, "every web trap target sits inside the rope span padded by the radius [%s, %s] (min %.1f max %.1f)" % [low, high, lowest, highest])
	_expect(highest - lowest > (high - low) * 0.8, "targets still spread across the allowed span (min %.1f max %.1f)" % [lowest, highest])
	var free := _collect_web_trap_targets(false, 300)
	var outside := 0
	for x in free:
		if x < low or x > high:
			outside += 1
	_expect(outside > 0, "without rope keys the wide field still uses the legacy margins (%d of 300 outside the rope span)" % outside)


func _rage_targets_inside_ropes() -> void:
	var state: Object = Arachne.new()
	state.rng.seed = 555
	var context := _context(true)
	var low := ROPE_LEFT + R
	var high := ROPE_RIGHT - R
	for round_index in range(40):
		state._build_rage_targets(context)
		_expect(state.rage_targets.size() == 3, "rage builds three targets")
		for x in state.rage_targets:
			_expect(float(x) >= low and float(x) <= high, "rage target %.1f inside the rope span [%s, %s]" % [x, low, high])
	state.rage_targets.clear()
	state._spawn_rage_projectile(context, -1, {})
	var fallback_x: float = Vector2(state.rage_projectiles[0]["target"]).x
	_expect(fallback_x >= low and fallback_x <= high, "rage fallback target %.1f inside the rope span" % fallback_x)
	# 로프 없이 와이드 전장: 옛 구간(30..730 사상)이라 로프 밖 좌표가 나온다.
	var free: Object = Arachne.new()
	free.rng.seed = 555
	var free_context := _context(false)
	var outside := 0
	for round_index in range(40):
		free._build_rage_targets(free_context)
		for x in free.rage_targets:
			if float(x) < low or float(x) > high:
				outside += 1
	_expect(outside > 0, "without rope keys rage targets use the legacy zones (%d outside)" % outside)


func _no_rope_keeps_legacy_margins() -> void:
	var state: Object = Arachne.new()
	var context := _context(false, 760.0)
	_expect(state._web_target_span(context, 20.0) == Vector2(20.0, 740.0), "760 web trap span stays 20..740 (%s)" % state._web_target_span(context, 20.0))
	_expect(state._web_target_span(context, 30.0) == Vector2(30.0, 730.0), "760 rage span stays 30..730 (%s)" % state._web_target_span(context, 30.0))
	var narrow := _context(true)
	narrow["player_rope_left"] = 600.0
	narrow["player_rope_right"] = 640.0
	var folded: Vector2 = state._web_target_span(narrow, 20.0)
	_expect(is_equal_approx(folded.x, folded.y), "an inverted span folds to a single point (%s)" % folded)

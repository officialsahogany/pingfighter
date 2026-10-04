extends "res://tests/stage1_playfield_width_fx_clip_smoke.gd"

# 수호령 다음 스킬 게이지 실창 Vulkan 증거 (Claude FX 레인, 2026-10-04).
#
# 실제 1층 전투(달지, 불씨 탑 HUD, 풀블리드 1334 전장)를 부트 프리웜까지 띄운 뒤 쾅쇠(벽력화탄·벽력연환포)를 동행시키고,
# 생산 경로(배우 렌더러 → 수호령 몸 훅 → 공통 게이지 패스)가 그리는 화면을 찍는다. 게이지는 전투 진입 로딩(공통 10단계,
# 수호령 런타임 프리웜)이 만든 것이다. 이 QA 는 전투 물리를 멈춰 두므로 게이지 틱만 손으로 돌린다.
#   gn_bar      : 반대 다리 — 같은 장면에서 프리웜 안 된 게이지로 바꾸면 예전 세로 지속시간 바가 그려진다.
#   gn_charging : 벽력연환포 충전 중 — 수호령 왼쪽에 엠블럼(수호령 카탈로그가 아직 없으면 판 자리 빛 띠)과 캡슐.
#   gn_ready    : 준비 — 빛무리·반짝임으로 밝아진다.
#   gn_fire     : 시전 — 그 카드가 터지고 벽력화탄으로 바뀐다.
#   gn_wall     : 왼쪽 벽 — 게이지가 몸 오른쪽으로 넘어간다.
#   gn_off      : 반증 — 소환이 풀리면 게이지 자리가 기준 화면으로 돌아간다.

const Experiment := preload("res://scripts/core/scoring_feel_experiment.gd")
const Gauge := preload("res://scripts/lingpet/lingpet_next_skill_gauge.gd")
const NextSkillPresentation := preload("res://scripts/effects/boss_next_skill_presentation.gd")

const QA_DELTA := 1.0 / 60.0
const GROUND_Y := 690.0
const CHANGE_DELTA := 0.10


func _init() -> void:
	# 부트 프리웜(공통 10단계)이 수호령 게이지를 만들도록 부트보다 먼저 켠다(스모크 실행이라 실제 플레이 기본값은 안 쓴다).
	Experiment.debug_set_features([Experiment.FEATURE_BOSS_NEXT_SKILL, Experiment.FEATURE_GUARDIAN_NEXT_SKILL])
	super()


func _capture(label: String) -> Image:
	var image := await super._capture(label)
	if label != "rally" or _stage != 1:
		return image
	await _run_guardian_qa()
	return image


func _run_guardian_qa() -> void:
	var runtime: Object = _module("lingpet_egg_runtime")
	_expect(runtime != null, "the production lingpet runtime exists")
	if runtime == null:
		return
	var gauge: Object = runtime.get_next_skill_gauge_for_tests()
	_expect(gauge != null and gauge.replaces_duration_gauge(), "battle-entry loading built the guardian gauge (runtime prewarm)")
	if gauge == null or not gauge.replaces_duration_gauge():
		return
	var registry: Object = _main.get("gameplay_modules")
	var width := Policy.get_width(_main)
	_expect(bool(runtime.debug_grant_and_activate_pet("volty", _main, false, "volty_bomb_surprise", "", registry, 1, 1, "volty_gatling_burst")), "fixture: 쾅쇠 joins with both actives")
	runtime.set("_state", "companion")
	runtime.set("_guardian_stowed", false)
	runtime.get("_guardian_run_state").set_duration_pool_for_tests(30.0, 60.0)
	var body_x: float = width * 0.5 - 220.0
	runtime.get("_companion_motion_coordinator").set_position(Vector2(body_x, GROUND_Y))
	var states: Array = runtime.get("_companion_skill_states")
	_expect(states.size() >= 2, "fixture: two active slots")
	if states.size() < 2:
		return
	var canvas_size: Vector2 = root.get_visible_rect().size
	var layout: Dictionary = Layout.new().build_game_layout(canvas_size, width, 750.0)
	var scale := float(layout.render_scale)
	var offset: Vector2 = layout.game_offset
	var to_fb: Transform2D = root.get_final_transform()

	# 기준(게이지 없음): 소환을 풀어 둔 같은 장면. 수호령 몸도 없다.
	states[0].cooldown = 6.0
	states[1].cooldown = 2.0
	runtime.set("_guardian_stowed", true)
	await _tick_gauge(runtime, gauge, 40, false)
	var empty := await _capture("gn_empty")
	runtime.set("_guardian_stowed", false)

	# 반대 다리: 프리웜 안 된 게이지로 바꾸면 공통 게이지 패스가 지속시간 바를 그린다.
	var live_gauge: Object = gauge
	runtime.set("_next_skill_gauge", Gauge.new())
	var bar := await _capture("gn_bar")
	var bar_layout: Dictionary = runtime.get_last_duration_gauge_layout_for_tests()
	_expect(bool(bar_layout.get("visible", false)), "reverse leg: an un-prewarmed gauge leaves the duration bar (%s)" % bar_layout.get("color_key", ""))
	runtime.set("_next_skill_gauge", live_gauge)

	# 1. 충전.
	await _tick_gauge(runtime, gauge, 30, true)
	var charging := await _capture("gn_charging")
	var state: Dictionary = gauge.get_debug_state()
	var replaced: Dictionary = runtime.get_last_duration_gauge_layout_for_tests()
	_expect(str(state.get("card_id", "")) == "volty_gatling_burst", "charging: 벽력연환포 is next (got %s)" % state.get("card_id", ""))
	_expect(bool(replaced.get("replaced_by_next_skill_gauge", false)), "charging: the duration bar is not drawn")
	var center: Vector2 = state.get("last_center", Vector2.ZERO)
	_expect(center.x < body_x and float(state.get("gauge_side", 0.0)) < 0.0, "charging: the gauge stands left of the guardian (%.1f < %.1f)" % [center.x, body_x])
	var bounds: Rect2 = NextSkillPresentation.gauge_bounds_at(center, Gauge.SCALE).grow(6.0)
	var gauge_fb := _field_rect_fb(to_fb, offset, scale, bounds)
	var charging_lit := _count_changed(empty, charging, gauge_fb)
	_expect(charging_lit > 250, "charging: the gauge draws beside the guardian (%d px)" % charging_lit)
	var bar_track: Rect2 = bar_layout.get("track_rect", Rect2())
	var bar_fb := _field_rect_fb(to_fb, offset, scale, bar_track.grow(1.0))

	# 2. 준비.
	states[1].cooldown = 0.0
	await _tick_gauge(runtime, gauge, 30, true)
	var ready := await _capture("gn_ready")
	state = gauge.get_debug_state()
	_expect(str(state.get("card_id", "")) == "volty_gatling_burst" and bool(state.get("ready", false)), "ready: the same card turns ready")
	var ready_brighter := _count_brighter(charging, ready, _field_rect_fb(to_fb, offset, scale, bounds.grow(10.0)), 0.06)
	_expect(ready_brighter > 80, "ready: the halo lights the gauge (%d brighter px)" % ready_brighter)

	# 3. 시전.
	states[1].windup_active = true
	await _tick_gauge(runtime, gauge, 4, true)
	var fire := await _capture("gn_fire")
	state = gauge.get_debug_state()
	_expect(int(state.get("fire_count", 0)) == 1 and str(state.get("card_id", "")) == "volty_bomb_surprise", "cast: the card bursts and 벽력화탄 swaps in (%s)" % state)
	var fire_lit := _count_brighter(empty, fire, _field_rect_fb(to_fb, offset, scale, bounds.grow(24.0)), 0.08)
	_expect(fire_lit > 150, "cast: the burst lights around the gauge (%d brighter px)" % fire_lit)
	states[1].windup_active = false
	states[1].cooldown = 9.0
	await _tick_gauge(runtime, gauge, 40, true)

	# 4. 왼쪽 벽: 오른쪽으로 넘어간다.
	var wall_x := 40.0
	runtime.get("_companion_motion_coordinator").set_position(Vector2(wall_x, GROUND_Y))
	await _tick_gauge(runtime, gauge, 6, true)
	var wall := await _capture("gn_wall")
	state = gauge.get_debug_state()
	var wall_center: Vector2 = state.get("last_center", Vector2.ZERO)
	_expect(float(state.get("gauge_side", 0.0)) > 0.0 and wall_center.x > wall_x, "wall: the gauge flips to the guardian's right (%.1f > %.1f)" % [wall_center.x, wall_x])
	var wall_bounds: Rect2 = NextSkillPresentation.gauge_bounds_at(wall_center, Gauge.SCALE)
	_expect(wall_bounds.position.x >= 0.0, "wall: the flipped gauge stays inside the field")

	# 5. 반증: 소환이 풀리면 게이지 자리가 기준 화면으로 돌아간다.
	runtime.get("_companion_motion_coordinator").set_position(Vector2(body_x, GROUND_Y))
	runtime.set("_guardian_stowed", true)
	await _tick_gauge(runtime, gauge, 40, false)
	var off := await _capture("gn_off")
	var off_changed := _count_changed(empty, off, gauge_fb)
	var off_budget: int = maxi(12, int(gauge_fb.get_area() * 0.004))
	_expect(off_changed <= off_budget, "negative control: stowed, the gauge region returns to the empty frame (%d px, budget %d)" % [off_changed, off_budget])
	runtime.set("_guardian_stowed", false)
	print("GUARDIAN_GAUGE_QA ", JSON.stringify({
		"view": [_view.x, _view.y],
		"scale": snappedf(scale, 0.0001),
		"center": [snappedf(center.x, 0.01), snappedf(center.y, 0.01)],
		"gauge_fb": [snappedf(gauge_fb.position.x, 0.1), snappedf(gauge_fb.position.y, 0.1), snappedf(gauge_fb.size.x, 0.1), snappedf(gauge_fb.size.y, 0.1)],
		"bar_fb": [snappedf(bar_fb.position.x, 0.1), snappedf(bar_fb.position.y, 0.1), snappedf(bar_fb.size.x, 0.1), snappedf(bar_fb.size.y, 0.1)],
		"charging": charging_lit,
		"ready_brighter": ready_brighter,
		"fire_lit": fire_lit,
		"off": off_changed,
		"catalog_ready": bool(gauge.get_debug_state().get("catalog_ready", false)),
	}))


func _tick_gauge(runtime: Object, gauge: Object, frames: int, summoned: bool) -> void:
	for _frame in range(frames):
		runtime.call("_invalidate_runtime_snapshot_cache")
		gauge.tick(QA_DELTA, summoned, runtime)
		_main.queue_redraw()
		await process_frame


func _field_rect_fb(to_fb: Transform2D, offset: Vector2, scale: float, rect: Rect2) -> Rect2:
	var top_left: Vector2 = to_fb * (offset + rect.position * scale)
	var bottom_right: Vector2 = to_fb * (offset + rect.end * scale)
	return Rect2(top_left, bottom_right - top_left)


func _count_changed(before: Image, after: Image, rect: Rect2) -> int:
	if before == null or after == null:
		return 0
	var width: int = mini(before.get_width(), after.get_width())
	var height: int = mini(before.get_height(), after.get_height())
	var count := 0
	for y in range(clampi(int(rect.position.y), 0, height), clampi(int(rect.end.y), 0, height)):
		for x in range(clampi(int(rect.position.x), 0, width), clampi(int(rect.end.x), 0, width)):
			var a: Color = before.get_pixel(x, y)
			var b: Color = after.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > CHANGE_DELTA:
				count += 1
	return count


func _count_brighter(before: Image, after: Image, rect: Rect2, luma_delta: float) -> int:
	if before == null or after == null:
		return 0
	var width: int = mini(before.get_width(), after.get_width())
	var height: int = mini(before.get_height(), after.get_height())
	var count := 0
	for y in range(clampi(int(rect.position.y), 0, height), clampi(int(rect.end.y), 0, height)):
		for x in range(clampi(int(rect.position.x), 0, width), clampi(int(rect.end.x), 0, width)):
			if after.get_pixel(x, y).get_luminance() - before.get_pixel(x, y).get_luminance() > luma_delta:
				count += 1
	return count

extends SceneTree

# 수호령 다음 스킬 게이지 봉인 (득점의 손맛 실험 guardian_next_skill, 2026-10-04).
#
# 계약:
#  1. 스위치: guardian_next_skill 은 기본 묶음·전체 목록·실제 플레이 기본값에 든다(연출만). 스크립트 스모크 기본은 꺼짐.
#  2. 꺼져 있으면(또는 프리웜 전) 연출 스크립트를 싣지 않고 공통 게이지 패스가 지속시간 바를 그대로 그린다(반대 다리).
#  3. 다음 카드 = 레일 정렬(BossSkillCardHudSpec.compare_skill_entries_by_next_activation)의 첫 발동형 카드. 시전 중인
#     카드는 다른 후보가 없을 때만, 권한형은 빠진다. 카드 해석은 레일과 같은 LingpetRailCard.build_entries_from_surface.
#  4. 나감 판정: 거의 찬(0.85 이상) 시전 아닌 카드가 시전에 들어가거나 크게 줄면. 충전 중 카드의 시전·사라진 카드는 아니다.
#  5. 자리: 몸 왼쪽, 몸과 겹치지 않음, 판 위~캡슐 아래 묶음의 가운데 = 몸 중심 높이. 왼쪽 벽에 막히면 오른쪽(되돌림
#     여유), 몸이 전장 밖이면 숨김(밀어 넣지 않음). 0.8배 = 판 24x32. 몸통이 넓은 업구렁이는 판이 똬리 밖에 선다
#     (런타임이 지금 수호령 id 를 넘긴다, 사용자 10/04 "간격 조정").
#  6. 보스 게이지는 그대로: 새 연출 인스턴스는 배율 1·보스 카탈로그, capsule_rect 기본 인자 = 예전 식.
#  7. 실제 런타임 경로: 켜고 프리웜하면 공통 게이지 패스가 지속시간 바 대신 게이지를 그리고(지속 레이아웃 = 대체 표식),
#     틱 표본이 수호령 두 스킬 중 먼저 나올 카드를 고르며, 준비·시전·나감이 연출에 들어간다. 소환이 풀리면 비운다.

const Experiment := preload("res://scripts/core/scoring_feel_experiment.gd")
const Gauge := preload("res://scripts/lingpet/lingpet_next_skill_gauge.gd")
const SpriteAnimator := preload("res://scripts/lingpet/lingpet_companion_sprite_animator.gd")

const EGG_RUNTIME_PATH := "res://scripts/lingpet/lingpet_egg_runtime.gd"
const CARD_SPEC_PATH := "res://scripts/stages/common/boss_skill_card_hud_spec.gd"
const BOSS_CATALOG_PATH := "res://scripts/stages/common/boss_skill_emblem_catalog.gd"
const TICK := 1.0 / 60.0
const BODY_CENTER := Vector2(380.0, 684.0)
const FIELD_WIDTH := 760.0
const WIDE_FIELD_WIDTH := 1334.0

var _failures: Array[String] = []
var _probe: DrawProbe = null


class OperationalOwner:
	extends RefCounted

	var player_pos := Vector2(300.0, 675.0)
	var player_paddle_width := 155.0
	var player_speed := 0.0
	var selected_character_type := "smasher"
	var ball_active := false
	var ball_pos := Vector2.ZERO
	var ball_vel := Vector2.ZERO
	var ball_size := 28.6


class SpyRegistry:
	extends RefCounted

	var cached: Dictionary = {}

	func get_cached_instance(key: String) -> Variant:
		return cached.get(key, null)

	func get_instance(key: String) -> Variant:
		return cached.get(key, null)


class DrawProbe:
	extends Node2D

	var pending: Array = []

	func _draw() -> void:
		for request in pending:
			(request as Callable).call(self)
		pending.clear()


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_probe = DrawProbe.new()
	get_root().add_child(_probe)
	_switch_contract()
	await _off_leg_keeps_duration_bar()
	_pick_order_matches_rail()
	_fire_detection()
	_geometry_contract()
	_boss_gauge_unchanged()
	await _body_alpha_contract()
	await _runtime_path_contract()
	_runtime_update_wiring()
	await _wide_body_runtime_spacing()
	Experiment.reset_cache_for_test()
	_probe.queue_free()
	await process_frame
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("guardian_next_skill_gauge_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _switch_contract() -> void:
	var feature := Experiment.FEATURE_GUARDIAN_NEXT_SKILL
	_expect(feature == "guardian_next_skill", "feature id is guardian_next_skill")
	_expect(Experiment.ALL_FEATURES.has(feature), "the feature is a known experiment feature")
	_expect(Experiment.DEFAULT_BUNDLE.has(feature), "env 'on' includes the guardian gauge")
	_expect(Experiment.GAME_DEFAULT_FEATURES.has(feature), "real play turns the guardian gauge on by default (presentation only)")
	_expect(Experiment.resolve_features(feature, false).keys() == [feature], "the guardian gauge can be tried alone")
	_expect(Experiment.resolve_features("", false, "", true).has(feature), "real play with no env or flag file: guardian gauge on")
	_expect(not Experiment.resolve_features("", false, "", false).has(feature), "a scripted run with no env or flag file: off")
	_expect(Experiment.resolve_features("off", false, "", true).is_empty(), "env off turns the real-play default off")


# 꺼짐: 프리웜이 연출을 싣지 않고, 공통 게이지 패스가 지속시간 바를 그린다.
func _off_leg_keeps_duration_bar() -> void:
	Experiment.debug_set_features([])
	var fixture := _make_runtime("volty", "volty_bomb_surprise", "volty_gatling_burst")
	var runtime: Object = fixture["runtime"]
	var gauge: Object = runtime.get_next_skill_gauge_for_tests()
	gauge.prewarm()
	_expect(not gauge.replaces_duration_gauge(), "off: prewarm builds no gauge")
	_expect(not ResourceLoader.has_cached(Gauge.PRESENTATION_PATH), "off: the presentation script is not loaded by the lingpet runtime")
	await _draw_body(runtime)
	var layout: Dictionary = runtime.get_last_duration_gauge_layout_for_tests()
	_expect(bool(layout.get("visible", false)), "off: the common gauge pass still draws the duration bar")
	_expect(not layout.has("replaced_by_next_skill_gauge"), "off: the duration layout is the bar's own layout")
	runtime.reset_for_tests()
	Experiment.debug_clear_override()


func _pick_order_matches_rail() -> void:
	var rail_card := load(Gauge.RAIL_CARD_PATH) as Script
	var spec := load(CARD_SPEC_PATH) as Script
	var cases: Array[Dictionary] = [
		{"label": "two charging: shorter remaining first", "slots": [_slot("a_skill", 6.0), _slot("b_skill", 2.0)], "want": "b_skill"},
		{"label": "ready beats charging", "slots": [_slot("a_skill", 3.0), _slot("b_skill", 0.0, true)], "want": "b_skill"},
		{"label": "equal remaining: id order", "slots": [_slot("z_skill", 4.0), _slot("b_skill", 4.0)], "want": "b_skill"},
		{"label": "casting is not next while another card charges", "slots": [_slot("a_skill", 0.0, true, true), _slot("b_skill", 9.0)], "want": "b_skill"},
		{"label": "a lone casting card stays", "slots": [_slot("a_skill", 0.0, true, true)], "want": "a_skill"},
		{"label": "permit card is skipped", "slots": [_slot("saddle", 0.0, false, false, true), _slot("b_skill", 5.0)], "want": "b_skill"},
		{"label": "permit alone gives no card", "slots": [_slot("saddle", 0.0, false, false, true)], "want": ""},
	]
	for case in cases:
		var entries: Array = rail_card.build_entries_from_surface(_surface(case["slots"]))
		var picked: Dictionary = Gauge.pick_next(entries)
		_expect(str(picked.get("id", "")) == str(case["want"]), "pick: %s (got '%s')" % [case["label"], picked.get("id", "")])
		# 레일 정렬과 대조: 발동형·시전 아닌 카드 중 레일 첫 카드(없으면 시전 카드).
		var rail_first := ""
		var candidates: Array = []
		for entry in entries:
			if not Gauge.is_permit(entry) and not Gauge.is_casting(entry):
				candidates.append(entry)
		if candidates.is_empty():
			for entry in entries:
				if not Gauge.is_permit(entry):
					candidates.append(entry)
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return bool(spec.compare_skill_entries_by_next_activation(a, b)))
		if not candidates.is_empty():
			rail_first = str((candidates[0] as Dictionary).get("id", ""))
		_expect(str(picked.get("id", "")) == rail_first, "pick = rail sort first card: %s (rail '%s')" % [case["label"], rail_first])


func _fire_detection() -> void:
	var rail_card := load(Gauge.RAIL_CARD_PATH) as Script
	var casting_now: Array = rail_card.build_entries_from_surface(_surface([_slot("a_skill", 0.0, true, true)]))
	var drained_now: Array = rail_card.build_entries_from_surface(_surface([_slot("a_skill", 9.0)]))
	var other_only: Array = rail_card.build_entries_from_surface(_surface([_slot("b_skill", 2.0)]))
	_expect(Gauge.detect_fired(casting_now, "a_skill", 1.0, false), "a ready card entering casting fired")
	_expect(Gauge.detect_fired(drained_now, "a_skill", 0.95, false), "a nearly full card that drained fired")
	_expect(not Gauge.detect_fired(casting_now, "a_skill", 0.5, false), "a half-charged card does not count as fired")
	_expect(not Gauge.detect_fired(casting_now, "a_skill", 1.0, true), "a card already casting does not fire again")
	_expect(not Gauge.detect_fired(other_only, "a_skill", 1.0, false), "a card that left the rail (pet switch) is not a fire")


func _geometry_contract() -> void:
	var presentation_script := load(Gauge.PRESENTATION_PATH) as Script
	var bounds: Rect2 = presentation_script.gauge_bounds_at(Vector2.ZERO, Gauge.SCALE)
	var plate: Rect2 = presentation_script.plate_rect(Vector2.ZERO, Gauge.SCALE)
	_expect(plate.size.is_equal_approx(Vector2(24.0, 32.0)), "0.8x plate is 24x32 game units (got %s)" % str(plate.size))
	var half: float = bounds.size.x * 0.5
	var lift: float = (bounds.position.y + bounds.end.y) * 0.5
	var body_px := 82.0
	var side: float = Gauge.resolve_side(BODY_CENTER.x, body_px, -1.0, FIELD_WIDTH, half)
	_expect(side < 0.0, "mid-field: the gauge stands on the left")
	var center: Vector2 = Gauge.gauge_center(BODY_CENTER, body_px, side, half, lift)
	var gauge_rect: Rect2 = presentation_script.gauge_bounds_at(center, Gauge.SCALE)
	var body_left: float = BODY_CENTER.x - body_px * Gauge.BODY_HALF_WIDTH_RATIO
	_expect(gauge_rect.end.x <= body_left, "the gauge does not cover the body (gauge end %.2f, body left %.2f)" % [gauge_rect.end.x, body_left])
	_expect(absf(gauge_rect.get_center().y - BODY_CENTER.y) <= 0.01, "plate top..capsule bottom is centred on the body (%.2f vs %.2f)" % [gauge_rect.get_center().y, BODY_CENTER.y])
	# 왼쪽 벽: 오른쪽으로 넘기고 전장 안에 머문다.
	var wall_x := 33.0
	var wall_side: float = Gauge.resolve_side(wall_x, body_px, -1.0, FIELD_WIDTH, half)
	_expect(wall_side > 0.0, "at the left wall the gauge flips right")
	var wall_rect: Rect2 = presentation_script.gauge_bounds_at(Gauge.gauge_center(Vector2(wall_x, BODY_CENTER.y), body_px, wall_side, half, lift), Gauge.SCALE)
	_expect(wall_rect.position.x >= Gauge.WALL_MARGIN and wall_rect.position.x > wall_x, "the flipped gauge stays inside the field on the body's right")
	# 되돌림 여유: 막 넘어갈 자리보다 조금 안쪽에서는 오른쪽을 유지하고, 여유만큼 들어오면 돌아온다.
	var threshold_x: float = Gauge.WALL_MARGIN + half - (Gauge.plate_center_x(0.0, body_px, -1.0, half))
	_expect(Gauge.resolve_side(threshold_x + 2.0, body_px, -1.0, FIELD_WIDTH, half) < 0.0, "just past the wall threshold a left gauge stays left")
	_expect(Gauge.resolve_side(threshold_x + 2.0, body_px, 1.0, FIELD_WIDTH, half) > 0.0, "a right gauge does not flip back inside the hysteresis band")
	_expect(Gauge.resolve_side(threshold_x + Gauge.SIDE_HYSTERESIS + 1.0, body_px, 1.0, FIELD_WIDTH, half) < 0.0, "past the hysteresis band it returns left")
	# 오른쪽 벽: 왼쪽 그대로.
	_expect(Gauge.resolve_side(FIELD_WIDTH - 33.0, body_px, -1.0, FIELD_WIDTH, half) < 0.0, "at the right wall the gauge stays left")
	_expect(Gauge.resolve_side(WIDE_FIELD_WIDTH - 33.0, body_px, -1.0, WIDE_FIELD_WIDTH, half) < 0.0, "1334 field right wall: stays left")
	# 출격형 진입·퇴장: 몸이 전장 밖이면 숨김(밀어 넣지 않는다).
	_expect(Gauge.resolve_side(-190.0, body_px, -1.0, FIELD_WIDTH, half) == 0.0, "an off-screen sortie body hides the gauge (left)")
	_expect(Gauge.resolve_side(FIELD_WIDTH + 190.0, body_px, 1.0, FIELD_WIDTH, half) == 0.0, "an off-screen sortie body hides the gauge (right)")
	# 큰 몸(104px)도 몸과 겹치지 않는다.
	var big_center: Vector2 = Gauge.gauge_center(BODY_CENTER, 104.0, -1.0, half, lift)
	var big_rect: Rect2 = presentation_script.gauge_bounds_at(big_center, Gauge.SCALE)
	_expect(big_rect.end.x <= BODY_CENTER.x - 104.0 * Gauge.BODY_HALF_WIDTH_RATIO, "a 104px body is not covered either")
	# 몸통이 넓은 업구렁이(둥근 똬리가 그리는 크기의 0.432 까지, 10/04 시트 실측): 판의 보이는 가장자리가 똬리 밖에 선다.
	_expect(is_equal_approx(Gauge.body_half_width_ratio("volty"), Gauge.BODY_HALF_WIDTH_RATIO), "ordinary guardians keep the duration bar's 0.30")
	var coil_px := 98.0
	var coil_edge: float = BODY_CENTER.x - coil_px * 0.432
	var coil_ratio: float = Gauge.body_half_width_ratio("orosha")
	var coil_plate_x: float = Gauge.plate_center_x(BODY_CENTER.x, coil_px, -1.0, half, coil_ratio)
	var coil_visible_right: float = coil_plate_x + half * Gauge.PLATE_VISIBLE_WIDTH_RATIO
	_expect(coil_visible_right <= coil_edge, "orosha: the plate stands outside the coil (plate edge %.1f, coil edge %.1f)" % [coil_visible_right, coil_edge])
	var default_visible_right: float = Gauge.plate_center_x(BODY_CENTER.x, coil_px, -1.0, half) + half * Gauge.PLATE_VISIBLE_WIDTH_RATIO
	_expect(default_visible_right > coil_edge, "negative control: at 0.30 the plate would cover the coil (%.1f > %.1f)" % [default_visible_right, coil_edge])


func _boss_gauge_unchanged() -> void:
	var presentation_script := load(Gauge.PRESENTATION_PATH) as Script
	var boss_catalog := load(BOSS_CATALOG_PATH) as Script
	var boss: Object = presentation_script.new()
	_expect(is_equal_approx(float(boss.get_scale()), 1.0), "a boss presentation keeps scale 1")
	_expect(boss.get("_catalog") == boss_catalog, "a boss presentation keeps the boss emblem catalog")
	var center := Vector2(200.0, 150.0)
	var plate_size: Vector2 = presentation_script.PLATE_SIZE
	var ring_px: Vector2 = presentation_script.PLATE_RING_PX
	var source_size: Vector2 = presentation_script.PLATE_SOURCE_SIZE
	var plate := Rect2(center - plate_size * 0.5, plate_size)
	var ring: Vector2 = plate.position + ring_px * (plate.size.x / source_size.x)
	var width: float = presentation_script.CAPSULE_WIDTH
	var expected := Rect2(Vector2(ring.x - width * 0.5, ring.y + float(presentation_script.CAPSULE_HANG)), Vector2(width, float(presentation_script.CAPSULE_LENGTH)))
	_expect(presentation_script.capsule_rect(center) == expected, "boss capsule rect is the pre-guardian formula exactly")
	_expect(presentation_script.gauge_bounds_at(center) == plate.merge(expected), "boss gauge bounds are unchanged")
	var guardian: Object = presentation_script.new()
	guardian.configure(Gauge.SCALE, null)
	guardian.ingest("volty_bomb_surprise", 0.5, false, false, Gauge.ACCENT, false, 0.0, false)
	_expect(guardian.get_debug_state().get("plate_ready", true) == false, "a guardian presentation without a catalog uses the plate-less fallback")
	_expect(int(guardian.draw_at(null, center, 1.0)) == 0, "draw_at without a canvas draws nothing")


# 몸 최종 알파가 게이지 알파다: 몸이 안 나온 프레임(0)에는 게이지도 없다(지속시간 바와 같은 계약).
func _body_alpha_contract() -> void:
	var presentation_script := load(Gauge.PRESENTATION_PATH) as Script
	var guardian: Object = presentation_script.new()
	guardian.configure(Gauge.SCALE, null)
	guardian.ingest("volty_bomb_surprise", 0.6, false, false, Gauge.ACCENT, false, 0.0, false)
	for _index in range(20):
		guardian.update(TICK, true)
	var drawn: Array[int] = [0, 0, 0]
	_probe.pending.append(func(canvas: CanvasItem) -> void:
		drawn[0] = int(guardian.draw_at(canvas, BODY_CENTER, 1.0))
		drawn[1] = int(guardian.draw_at(canvas, BODY_CENTER, 0.0))
		drawn[2] = int(guardian.draw_at(canvas, BODY_CENTER, 0.004)))
	_probe.queue_redraw()
	await process_frame
	await process_frame
	_expect(drawn[0] > 0, "a visible guardian presentation draws at full body alpha")
	_expect(drawn[1] == 0, "body alpha 0 draws nothing")
	_expect(drawn[2] > 0, "a faint body (alpha 0.004) still carries its gauge")


func _runtime_path_contract() -> void:
	Experiment.debug_set_features([Experiment.FEATURE_GUARDIAN_NEXT_SKILL])
	var fixture := _make_runtime("volty", "volty_bomb_surprise", "volty_gatling_burst")
	var runtime: Object = fixture["runtime"]
	var gauge: Object = runtime.get_next_skill_gauge_for_tests()
	_expect(not gauge.replaces_duration_gauge(), "on but not prewarmed: no gauge yet (no hot-path creation)")
	runtime.prewarm_assets()
	_expect(gauge.replaces_duration_gauge(), "on: the one-shot runtime prewarm builds the gauge")
	_expect(ResourceLoader.has_cached(Gauge.PRESENTATION_PATH), "positive control: the prewarm loads the presentation")
	var states: Array = runtime.get("_companion_skill_states")
	_expect(states.size() >= 2, "the fixture has two active skill slots")
	if states.size() < 2:
		runtime.reset_for_tests()
		Experiment.debug_clear_override()
		return
	# 1. 충전: 벽력연환포(2초)가 벽력화탄(6초)보다 먼저.
	states[0].cooldown = 6.0
	states[1].cooldown = 2.0
	_tick(runtime, gauge, 20, true)
	var charging: Dictionary = gauge.get_debug_state()
	_expect(str(charging.get("card_id", "")) == "volty_gatling_burst", "charging: the shorter cooldown is the next card (got %s)" % charging.get("card_id", ""))
	_expect(not bool(charging.get("ready", true)) and float(charging.get("target_fill", 0.0)) > 0.0 and float(charging.get("target_fill", 1.0)) < 1.0, "charging: partial fill, not ready")
	_expect(float(charging.get("visibility", 0.0)) > 0.9, "the gauge fades in while summoned")
	_expect(is_equal_approx(float(charging.get("scale", 0.0)), Gauge.SCALE), "the guardian presentation runs at 0.8x")
	# 실제 그리기: 공통 게이지 패스가 지속시간 바 대신 게이지를 그린다.
	var draws_before := int(charging.get("draw_count", 0))
	await _draw_body(runtime)
	var drawn: Dictionary = gauge.get_debug_state()
	_expect(int(drawn.get("draw_count", 0)) > draws_before, "the common gauge pass draws the guardian gauge")
	var layout: Dictionary = runtime.get_last_duration_gauge_layout_for_tests()
	_expect(bool(layout.get("replaced_by_next_skill_gauge", false)) and not bool(layout.get("visible", true)), "the duration bar is not drawn while the gauge owns the slot")
	var drawn_center: Vector2 = drawn.get("last_center", Vector2.ZERO)
	var body_pos: Vector2 = runtime.get("_companion_pos")
	_expect(drawn_center.x < body_pos.x and float(drawn.get("gauge_side", 0.0)) < 0.0, "the gauge is drawn on the guardian's left (%.1f < %.1f)" % [drawn_center.x, body_pos.x])
	# 2. 준비: 그대로 같은 카드, 가득.
	states[1].cooldown = 0.0
	_tick(runtime, gauge, 6, true)
	var ready: Dictionary = gauge.get_debug_state()
	_expect(str(ready.get("card_id", "")) == "volty_gatling_burst" and bool(ready.get("ready", false)), "ready: the same card turns ready")
	_expect(is_equal_approx(float(ready.get("target_fill", 0.0)), 1.0), "ready: full fill")
	# 3. 시전: 그 카드가 터지고 다음 카드(벽력화탄)로 바뀐다.
	var fires_before := int(ready.get("fire_count", 0))
	var swaps_before := int(ready.get("swap_count", 0))
	states[1].windup_active = true
	_tick(runtime, gauge, 6, true)
	var fired: Dictionary = gauge.get_debug_state()
	_expect(int(fired.get("fire_count", 0)) == fires_before + 1, "cast: the ready card fires once")
	_expect(str(fired.get("card_id", "")) == "volty_bomb_surprise" and int(fired.get("swap_count", 0)) == swaps_before + 1, "cast: the next card swaps in (got %s)" % fired.get("card_id", ""))
	_tick(runtime, gauge, 12, true)
	_expect(int(gauge.get_debug_state().get("fire_count", 0)) == fires_before + 1, "the same cast does not fire twice")
	# 4. 소환이 풀리면 카드가 비고 게이지가 사라진다.
	states[1].windup_active = false
	_tick(runtime, gauge, 30, false)
	var stowed: Dictionary = gauge.get_debug_state()
	_expect(str(stowed.get("card_id", "x")) == "" and float(stowed.get("visibility", 1.0)) == 0.0, "not summoned: no card, faded out")
	# 5. 정리.
	_tick(runtime, gauge, 6, true)
	runtime.prepare_guardian_duration_for_stage_transition()
	var cleared: Dictionary = gauge.get_debug_state()
	_expect(str(cleared.get("card_id", "x")) == "" and float(cleared.get("visibility", 1.0)) == 0.0, "stage transition clears the gauge")
	runtime.reset_for_tests()
	Experiment.debug_clear_override()


# 런타임 update 가 게이지를 실제로 돌린다(수호령 상태 끝의 틱), 수호령 상태가 아니면 비운다.
func _runtime_update_wiring() -> void:
	Experiment.debug_set_features([Experiment.FEATURE_GUARDIAN_NEXT_SKILL])
	var fixture := _make_runtime("volty", "volty_bomb_surprise", "volty_gatling_burst")
	var runtime: Object = fixture["runtime"]
	var owner: Object = fixture["owner"]
	var registry: Object = fixture["registry"]
	var gauge: Object = runtime.get_next_skill_gauge_for_tests()
	# 전투 진입 로딩(공통 10단계)이 부르는 단계별 프리웜에서 게이지가 드는 단계(4, 아이템 알 흡수 준비와 같은 단계)만
	# 돌린다. 앞 단계(알·동행 텍스처)를 다 준비한 런타임에 update 까지 돌리면 짧은 스모크 종료 때 RefCounted 하나가
	# 남는다(게이지와 무관, 게이지 프리웜만 한 런타임은 깨끗하다).
	runtime.set("_prewarm_assets_step_index", 4)
	_expect(not bool(runtime.prewarm_assets_step()) and int(runtime.get("_prewarm_assets_step_index")) == 5, "fixture: staged runtime prewarm step 4 runs once and advances")
	_expect(gauge.replaces_duration_gauge(), "on: the staged runtime prewarm builds the gauge")
	var states: Array = runtime.get("_companion_skill_states")
	if states.size() >= 2:
		states[0].cooldown = 20.0
		states[1].cooldown = 12.0
	for _index in range(8):
		runtime.update(TICK, owner, registry)
	var live: Dictionary = gauge.get_debug_state()
	_expect(int(live.get("sample_count", 0)) >= 2, "runtime.update samples the gauge (samples %d)" % int(live.get("sample_count", 0)))
	_expect(str(live.get("card_id", "")) == "volty_gatling_burst", "runtime.update feeds the live next card (got %s)" % live.get("card_id", ""))
	_expect(float(live.get("visibility", 0.0)) > 0.0, "runtime.update advances the gauge clock")
	runtime.set("_state", "none")
	runtime.update(TICK, owner, registry)
	var left: Dictionary = gauge.get_debug_state()
	_expect(str(left.get("card_id", "x")) == "" and float(left.get("visibility", 1.0)) == 0.0, "leaving the companion state clears the gauge")
	runtime.reset_for_tests()
	Experiment.debug_clear_override()


# 런타임이 지금 수호령 id 를 넘겨 몸이 넓은 수호령(업구렁이)의 게이지를 더 바깥에 그린다.
func _wide_body_runtime_spacing() -> void:
	Experiment.debug_set_features([Experiment.FEATURE_GUARDIAN_NEXT_SKILL])
	var fixture := _make_runtime("orosha", "orosha_star_coil", "")
	var runtime: Object = fixture["runtime"]
	var gauge: Object = runtime.get_next_skill_gauge_for_tests()
	gauge.prewarm()
	_tick(runtime, gauge, 20, true)
	await _draw_body(runtime)
	var state: Dictionary = gauge.get_debug_state()
	var drawn_center: Vector2 = state.get("last_center", Vector2.ZERO)
	var presentation_script := load(Gauge.PRESENTATION_PATH) as Script
	var bounds: Rect2 = presentation_script.gauge_bounds_at(Vector2.ZERO, Gauge.SCALE)
	var half: float = bounds.size.x * 0.5
	var lift: float = (bounds.position.y + bounds.end.y) * 0.5
	var companion_pos: Vector2 = runtime.get("_companion_pos")
	var body_center: Vector2 = companion_pos + Vector2(0.0, SpriteAnimator.WALK_Y_OFFSET)
	var draw_px: float = float(runtime.call("_get_companion_walk_draw_size"))
	if draw_px <= 0.0:
		draw_px = Gauge.DEFAULT_BODY_PX
	var expected: Vector2 = Gauge.gauge_center(body_center, draw_px, -1.0, half, lift, Gauge.body_half_width_ratio("orosha"))
	_expect(int(state.get("draw_count", 0)) > 0, "orosha: the common gauge pass draws the gauge")
	_expect(drawn_center.distance_to(expected) <= 0.01, "orosha: the runtime passes the guardian id and the gauge stands outside the coil (%s vs %s)" % [drawn_center, expected])
	runtime.reset_for_tests()
	Experiment.debug_clear_override()


func _make_runtime(pet_id: String, first_skill: String, second_skill: String) -> Dictionary:
	var owner := OperationalOwner.new()
	var registry := SpyRegistry.new()
	var runtime: Object = (load(EGG_RUNTIME_PATH) as Script).new()
	registry.cached["lingpet_egg_runtime"] = runtime
	runtime.debug_grant_and_activate_pet(pet_id, owner, false, first_skill, "", registry, 1, 1, second_skill)
	runtime.set("_state", "companion")
	runtime.set("_guardian_stowed", false)
	runtime.get("_companion_motion_coordinator").set_position(BODY_CENTER + Vector2(0.0, 6.0))
	runtime.get("_guardian_run_state").set_duration_pool_for_tests(30.0, 60.0)
	return {"runtime": runtime, "owner": owner, "registry": registry}


func _tick(runtime: Object, gauge: Object, frames: int, summoned: bool) -> void:
	for _index in range(frames):
		runtime.call("_invalidate_runtime_snapshot_cache")
		gauge.tick(TICK, summoned, runtime)


func _draw_body(runtime: Object) -> void:
	_probe.pending.append(func(canvas: CanvasItem) -> void:
		runtime.draw_lingpet_body_behind_actors(canvas, Vector2.ZERO))
	_probe.queue_redraw()
	await process_frame
	await process_frame


func _slot(skill_id: String, cooldown: float, ready: bool = false, winding: bool = false, permit: bool = false) -> Dictionary:
	return {"id": skill_id, "cooldown": cooldown, "ready": ready, "winding": winding, "permit": permit}


func _surface(slots: Array) -> Dictionary:
	var surface: Dictionary = {}
	for index in range(slots.size()):
		var suffix := "" if index == 0 else "_1"
		var slot: Dictionary = slots[index]
		var permit := bool(slot.get("permit", false))
		surface["companion_skill_id%s" % suffix] = str(slot.get("id", ""))
		surface["companion_skill_name%s" % suffix] = str(slot.get("id", ""))
		surface["companion_skill_cooldown%s" % suffix] = float(slot.get("cooldown", 0.0))
		surface["companion_skill_cooldown_duration%s" % suffix] = 10.0
		surface["companion_skill_ready%s" % suffix] = bool(slot.get("ready", false))
		surface["companion_skill_winding_up%s" % suffix] = bool(slot.get("winding", false))
		surface["companion_skill_activation_model%s" % suffix] = Gauge.ACTIVATION_MODEL_PERMIT if permit else "launch"
		surface["companion_skill_interaction_available%s" % suffix] = permit
		surface["companion_skill_interaction_active%s" % suffix] = false
	return surface


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append("guardian_next_skill_gauge_smoke: " + label)

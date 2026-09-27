extends SceneTree

# 활주구슬 주머니 경고(사용자 제안 2026-09-27, Claude FX 레인) 계약:
#  1. 판정(is_ball_trapped): 주머니 안에서 떨어지거나 수평이면 갇힘. 솟음·주머니 밖(전장 쪽)·구슬 꼭대기 위·바닥선 아래·
#     다른 소유자 = 아님. 이 구슬 눌림 중이면 보관된 방출 속도(아래 = 갇힘, 위 = 아님), 반동 테두리 굴림·다른 구슬 눌림 = 아님.
#  2. 실 경로(hud_obstacle_fixture = 실 ball_update_controller 틱): 주머니에 떨어지는 공은 갇힘 → 경고가 선다. 활주 접촉
#     틱에 반동 발사 → 갇힘 해제 + 구출 피어남. 반증 다리: 걷기 접촉이면 공은 계속 갇혀 경고가 남는다.
#     구출은 실제 반동 성공 번호(get_recoil_launch_serial)로만 — 자연 탈출 중 기력구슬 활주·주머니 밖 활주구슬 활주는
#     소비만 되고 피어남이 없다(b80aca359 리뷰 P2).
#  3. 시계: 무장 지연(ARM_MSEC 전엔 안 보임), 페이드 인 상승, 페이드 아웃 소멸, reset 즉시 내림(생산 정리 경로
#     reset_for_serve), 전투 국면 밖·760 레거시(장애물 없음)·오른쪽 아래 사분면 밖 = 무표시(사분면 밖은 장애물 peek 도 안 함).
#  4. 호스트: 프리웜 노드(스크린 스코프·전장 클립·z 936/952·보간 OFF), 배치(문구는 전장 클립 안·구슬 위·오른쪽 정렬, 키캡 2,
#     화살 3 은 구슬 왼쪽 호 앞에 왼→오, "활주!" 는 그 줄 앞(구슬 가운데 남은 횟수 글자를 가리지 않음), 후광 중심 = 구슬),
#     들어오는 미끄럼(정적 LOD 면 없음), 동기화 끊기면 스스로 닫힘, tear_down.
#  5. 배선(소스): 드로어가 peek 로 sync, 정리(_reset_hud_obstacles)가 reset, 카탈로그·부트 7단계 계획(5캐릭터) 등재.
#  6. 문구: ko 는 원문 그대로, 6개 언어 번역은 한글 없음·키캡 토큰(→ ↓) 보존.

const Presentation := preload("res://scripts/effects/hud_dash_pocket_alert_presentation.gd")
const Host := preload("res://scripts/effects/hud_dash_pocket_alert_fx_host.gd")
const Dwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")
const Hits := preload("res://scripts/hud/hud_obstacle_hit_state.gd")
const Fixture := preload("res://tests/support/hud_obstacle_fixture.gd")
const Layout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const RoundCleanup := preload("res://scripts/ball/ball_round_cleanup.gd")
const BootPlan := preload("res://scripts/core/battle_boot_warmup_plan.gd")
const EffectCatalog := preload("res://scripts/resources/gameplay_effect_audio_module_catalog.gd")
const BattleUiLocalization := preload("res://scripts/core/battle_ui_localization.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const FIELD := Vector2(1334.0, 750.0)
const BALL_RADIUS := 14.3
const SCALE := 1.5
const OFFSET := Vector2(40.0, 66.0)
var _failures: Array[String] = []


class ObstacleLayoutStub extends RefCounted:
	var obstacles: Array = []
	var calls := 0
	func get_cached_obstacles() -> Array:
		calls += 1
		return obstacles


class BallContextStub extends RefCounted:
	var hud_obstacle_layout := ObstacleLayoutStub.new()


class FlowStub extends RefCounted:
	var phase := "COMBAT"
	func is_active() -> bool:
		return true
	func get_phase_name() -> String:
		return phase


class RegistryStub extends RefCounted:
	var modules: Dictionary = {}
	var lookups := 0
	func get_instance(key: String) -> Object:
		return modules.get(key, null)
	func get_cached_instance(key: String) -> Object:
		if key == "ball_update_context":
			lookups += 1
		return modules.get(key, null)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	LanguageSettings.set_test_locale_override("ko")
	# 출시 기본(안정 72fps) 조건으로 고정: FPS 상한 LOD 에서도 경고는 움직인다(정적 축소판은 명시 플래그·고주사율 LOD 만).
	var previous_max_fps := Engine.max_fps
	Engine.max_fps = 72
	_expect(not Presentation.is_static_lod({}), "shipped 72 fps cap keeps the alert animated")
	Engine.max_fps = 144
	_expect(Presentation.is_static_lod({}), "high-refresh LOD (144 fps) selects the static reduced variant")
	Engine.max_fps = 72
	var anchors: Dictionary = Layout.get_field_anchors(FIELD.x, FIELD.y, "smasher")
	var center: Vector2 = anchors.player_dash_center
	var radius := float(Layout.PILLAR_ORB_RADIUS_BASE)
	_expect(center == Vector2(FIELD.x - 91.0, 653.0) and is_equal_approx(radius, 55.0), "live dash orb anchor (%s r%.1f)" % [center, radius])
	_check_predicate(center, radius)
	var canvas := Node2D.new()
	root.add_child(canvas)
	_check_clock_and_host(canvas, center, radius)
	_check_live_path(canvas)
	_check_rescue_needs_real_launch(canvas, center, radius)
	_check_wiring()
	_check_copy()
	Engine.max_fps = previous_max_fps
	LanguageSettings.set_test_locale_override("")
	canvas.queue_free()
	await process_frame
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("hud_dash_pocket_alert_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _trapped(pos: Vector2, vel: Vector2, center: Vector2, radius: float, owned: bool = false, dwell: Object = null) -> bool:
	return Presentation.is_ball_trapped(pos, vel, BALL_RADIUS, center, radius, FIELD.x, FIELD.y, owned, dwell)


func _check_predicate(center: Vector2, radius: float) -> void:
	var falling := Vector2(1.5, 7.0)
	_expect(_trapped(Vector2(1316, 660), falling, center, radius), "falling ball in the pocket is trapped")
	_expect(_trapped(Vector2(1316, 700), Vector2(-3.0, 0.0), center, radius), "horizontal ball in the pocket is trapped")
	_expect(_trapped(Vector2(1300, 600), falling, center, radius), "pocket entry just under the orb top is trapped")
	_expect(not _trapped(Vector2(1316, 660), Vector2(0.5, -9.0), center, radius), "rising ball in the pocket is not trapped (it is leaving)")
	_expect(not _trapped(Vector2(1200, 700), falling, center, radius), "field side of the orb is not the pocket")
	_expect(not _trapped(Vector2(1300, 560), falling, center, radius), "above the orb top is not the pocket")
	_expect(not _trapped(Vector2(1316, FIELD.y + BALL_RADIUS + 2.0), falling, center, radius), "a ball past the floor line is already scored")
	_expect(not _trapped(Vector2(1316, 660), falling, center, radius, true), "another owner (skip) keeps the alert off")
	_expect(not _trapped(Vector2(1316, 660), falling, Vector2.INF, radius), "no orb geometry (760 legacy) is never trapped")
	# 이 구슬 눌림 중: 보관된 방출 속도로 판정.
	var contact := center + Vector2(radius + BALL_RADIUS, 0.0)
	var dwell := Dwell.new()
	dwell.begin("player_dash", contact, Vector2.RIGHT, Vector2(-4.0, 9.0), center, radius)
	dwell.apply_dwell_ball_motion(1.0)
	_expect(_trapped(dwell.get_current_ball_pos(), Vector2.ZERO, center, radius, true, dwell), "dent on the dash orb with a downward exit is trapped")
	dwell.begin("player_dash", contact, Vector2.RIGHT, Vector2(4.0, -12.0), center, radius)
	dwell.apply_dwell_ball_motion(1.0)
	_expect(not _trapped(dwell.get_current_ball_pos(), Vector2.ZERO, center, radius, true, dwell), "dent on the dash orb with an upward exit (recoil override) is not trapped")
	dwell.begin("boss_orb", contact, Vector2.RIGHT, Vector2(-4.0, 9.0), center, radius)
	_expect(not _trapped(contact, Vector2.ZERO, center, radius, true, dwell), "a dent on another orb is not this pocket")
	dwell.reset()
	var roll := Dwell.build_recoil_rim_roll(Vector2(1250, 735), 10.0, BALL_RADIUS, center, radius, FIELD.x, 26.0)
	dwell.begin_pocket_roll("player_dash", Vector2(1250, 735), (Vector2(1250, 735) - center).normalized(), roll, center, radius)
	_expect(dwell.is_pocket_roll() and not _trapped(Vector2(1250, 735), Vector2.ZERO, center, radius, true, dwell), "recoil rim roll in progress is a rescue, not a trap")


func _obstacles(center: Vector2, radius: float) -> Array:
	return [
		{"id": "player_gauge", "shape": "circle", "center": Vector2(147, 650), "radius": radius},
		{"id": "player_dash", "shape": "circle", "center": center, "radius": radius},
		{"id": "boss_orb", "shape": "circle", "center": Vector2(center.x, 104.0), "radius": radius},
	]


func _draw_context(pos: Vector2, vel: Vector2, extra: Dictionary = {}) -> Dictionary:
	var context := {"ball_pos": pos, "ball_vel": vel, "ball_size": BALL_RADIUS * 2.0, "skip_ball_motion_step": false, "selected_character_type": "smasher"}
	context.merge(extra, true)
	return context


func _layout() -> Dictionary:
	return {"game_offset": OFFSET, "render_scale": SCALE, "view_size": Vector2(2020.0, 1246.0)}


func _check_clock_and_host(canvas: Node2D, center: Vector2, radius: float) -> void:
	var registry := RegistryStub.new()
	var ball_context := BallContextStub.new()
	ball_context.hud_obstacle_layout.obstacles = _obstacles(center, radius)
	registry.modules["ball_update_context"] = ball_context
	var presentation := Presentation.new()
	presentation.prewarm_assets_step()
	presentation.prewarm_runtime_nodes(canvas)
	var host: Node = presentation.get_fx_host()
	_expect(host != null and host is Host and not host.visible, "boot prewarm creates the hidden host")
	_expect(host != null and BattleFxRegistry.is_screen_scope(host.get_parent()), "host lives in the screen scope (no Alice mirror flip, same place as the HUD orb)")
	_expect(host != null and host.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF, "host physics interpolation off (GRT-039)")
	var pipeline: Dictionary = Host.build_pipeline_status()
	_expect(bool(pipeline.get("hud_dash_pocket_alert_glow_ready", false)) and bool(pipeline.get("hud_dash_pocket_alert_halo_ready", false)) and bool(pipeline.get("hud_dash_pocket_alert_chevron_ready", false)) and bool(pipeline.get("hud_dash_pocket_alert_font_ready", false)) and bool(pipeline.get("hud_dash_pocket_alert_keycap_ready", false)), "textures, font and keycap styles are baked by prewarm")
	var layout := _layout()
	var pocket := Vector2(1316, 660)
	var falling := Vector2(1.5, 7.0)
	var now := 20000
	# 사분면 밖(전장 왼쪽 위): 장애물도 보지 않는다.
	var lookups_before := registry.lookups
	presentation.sync(canvas, registry, null, _draw_context(Vector2(400, 300), falling), FIELD.x, FIELD.y, layout, now)
	_expect(registry.lookups == lookups_before and ball_context.hud_obstacle_layout.calls == 0, "idle frame outside the lower-right quadrant never peeks the obstacle list")
	# 무장 지연.
	var state: Dictionary = presentation.sync(canvas, registry, null, _draw_context(pocket, falling), FIELD.x, FIELD.y, layout, now + 16)
	_expect(state.is_empty() and presentation.is_trapped() and presentation.get_level() == 0.0, "first trapped frame is armed but not shown yet")
	state = presentation.sync(canvas, registry, null, _draw_context(pocket, falling), FIELD.x, FIELD.y, layout, now + 16 + Presentation.ARM_MSEC - 10)
	_expect(state.is_empty(), "still hidden inside the arm delay")
	state = presentation.sync(canvas, registry, null, _draw_context(pocket, falling), FIELD.x, FIELD.y, layout, now + 16 + Presentation.ARM_MSEC + 4)
	_expect(bool(state.get("active", false)) and float(state.get("level", 0.0)) > 0.0 and float(state.get("level", 1.0)) < 1.0, "fade-in starts once the arm delay passes (level %.2f)" % float(state.get("level", 0.0)))
	_expect(host.visible, "host visible while the alert shows")
	var status: Dictionary = host.get_debug_status()
	var first_headline: Rect2 = status.get("headline_rect", Rect2())
	var margin_right := (FIELD.x - Host.TEXT_RIGHT_MARGIN_FIELD) * SCALE
	_expect(first_headline.end.x > margin_right + 1.0, "headline slides in from the right on the first frames (%.1f > %.1f)" % [first_headline.end.x, margin_right])
	var t := now + 16 + Presentation.ARM_MSEC + 4
	for _i in range(20):
		t += 16
		state = presentation.sync(canvas, registry, null, _draw_context(pocket, falling), FIELD.x, FIELD.y, layout, t)
	_expect(is_equal_approx(presentation.get_level(), 1.0), "fade-in reaches full level (%.2f)" % presentation.get_level())
	status = host.get_debug_status()
	_check_host_geometry(status, center, radius)
	# 정적 LOD: 미끄럼·맥동 없이 같은 자리.
	var lod_presentation := Presentation.new()
	var lod_canvas := Node2D.new()
	root.add_child(lod_canvas)
	lod_presentation.prewarm_runtime_nodes(lod_canvas)
	lod_presentation.sync(lod_canvas, registry, null, _draw_context(pocket, falling, {"pillar_hud_static_lod": true}), FIELD.x, FIELD.y, layout, now)
	var lod_state: Dictionary = lod_presentation.sync(lod_canvas, registry, null, _draw_context(pocket, falling, {"pillar_hud_static_lod": true}), FIELD.x, FIELD.y, layout, now + Presentation.ARM_MSEC + 8)
	var lod_status: Dictionary = lod_presentation.get_fx_host().get_debug_status() if lod_presentation.get_fx_host() != null else {}
	_expect(bool(lod_state.get("static_lod", false)) and bool(lod_status.get("static_lod", false)), "static HUD LOD reaches the host (UI-004)")
	_expect(absf(Rect2(lod_status.get("headline_rect", Rect2())).end.x - margin_right) < 0.5, "static LOD draws the headline in place on its first frame (no slide)")
	lod_canvas.queue_free()
	# 페이드 아웃: 공이 솟으면 사라진다.
	var rising := Vector2(0.5, -11.0)
	state = presentation.sync(canvas, registry, null, _draw_context(pocket, rising), FIELD.x, FIELD.y, layout, t + 16)
	_expect(not presentation.is_trapped() and presentation.get_level() < 1.0 and presentation.get_level() > 0.0, "rising ball starts the fade-out")
	t += 16
	var fade_end := t + int(Presentation.FADE_OUT_MSEC) + 32
	while t < fade_end:
		t += 16
		state = presentation.sync(canvas, registry, null, _draw_context(pocket, rising), FIELD.x, FIELD.y, layout, t)
	_expect(state.is_empty() and presentation.get_level() == 0.0 and not host.visible, "fade-out ends hidden")
	# 전투 국면 밖(탑 경로 조준 등).
	var flow := FlowStub.new()
	flow.phase = "ROUTE_AIM"
	registry.modules["tower_ascent_flow_owner"] = flow
	presentation.sync(canvas, registry, null, _draw_context(pocket, falling), FIELD.x, FIELD.y, layout, t + 400)
	presentation.sync(canvas, registry, null, _draw_context(pocket, falling), FIELD.x, FIELD.y, layout, t + 500)
	_expect(not presentation.is_trapped() and presentation.get_level() == 0.0, "no alert outside the combat phase")
	flow.phase = "COMBAT"
	# 760 레거시(장애물 없음).
	var legacy := RegistryStub.new()
	legacy.modules["ball_update_context"] = BallContextStub.new()
	presentation.sync(canvas, legacy, null, _draw_context(pocket, falling), FIELD.x, FIELD.y, layout, t + 600)
	presentation.sync(canvas, legacy, null, _draw_context(pocket, falling), FIELD.x, FIELD.y, layout, t + 700)
	_expect(not presentation.is_trapped() and presentation.get_level() == 0.0, "no dash orb obstacle (760 legacy) means no alert")
	# 동기화가 끊기면 호스트가 스스로 닫힌다.
	t += 1000
	presentation.sync(canvas, registry, null, _draw_context(pocket, falling), FIELD.x, FIELD.y, layout, t)
	presentation.sync(canvas, registry, null, _draw_context(pocket, falling), FIELD.x, FIELD.y, layout, t + 80)
	_expect(host.visible, "alert back on for the grace test")
	host.force_timeout_for_tests()
	_expect(not host.visible, "host closes itself when the owner stops syncing (hidden ball)")
	# 생산 정리 경로(reset_for_serve)가 즉시 내린다.
	presentation.sync(canvas, registry, null, _draw_context(pocket, falling), FIELD.x, FIELD.y, layout, t + 100)
	_expect(host.visible and presentation.get_level() > 0.0, "alert visible before the serve reset")
	var cleanup_registry := RegistryStub.new()
	cleanup_registry.modules["hud_dash_pocket_alert_presentation"] = presentation
	RoundCleanup.new().reset_for_serve({"registry": cleanup_registry})
	_expect(presentation.get_level() == 0.0 and not presentation.is_trapped() and not host.visible, "reset_for_serve hides the alert immediately")
	# tear_down(false) 는 호스트를 내리고 다시 동기화하면 되살아난다.
	presentation.sync(canvas, registry, null, _draw_context(pocket, falling), FIELD.x, FIELD.y, layout, t + 200)
	presentation.sync(canvas, registry, null, _draw_context(pocket, falling), FIELD.x, FIELD.y, layout, t + 260)
	host.tear_down(false)
	_expect(not host.visible and host.process_mode == Node.PROCESS_MODE_DISABLED, "tear_down retires the host")
	presentation.sync(canvas, registry, null, _draw_context(pocket, falling), FIELD.x, FIELD.y, layout, t + 280)
	_expect(host.visible and host.process_mode == Node.PROCESS_MODE_INHERIT, "a later sync re-activates the torn-down host")
	presentation.reset()


func _check_host_geometry(status: Dictionary, center: Vector2, radius: float) -> void:
	var clip: Rect2 = status.get("clip_rect", Rect2())
	_expect(bool(status.get("clip_contents", false)) and clip.position.is_equal_approx(OFFSET) and clip.size.is_equal_approx(FIELD * SCALE), "playfield clip = game_offset + field x render_scale (GRT-045) %s" % [clip])
	_expect(int(status.get("z_index", 0)) == Host.DANGER_Z_INDEX and int(status.get("signal_z_index", 0)) == Host.SIGNAL_Z_INDEX and not bool(status.get("signal_z_relative", true)), "danger light under the dent host (936 < 940), signal above it (952)")
	var field_rect := Rect2(Vector2.ZERO, FIELD * SCALE)
	var orb_center: Vector2 = center * SCALE
	var orb_radius := radius * SCALE
	var orb_top := orb_center.y - orb_radius
	var headline: Rect2 = status.get("headline_rect", Rect2())
	var call: Rect2 = status.get("call_rect", Rect2())
	var margin_right := (FIELD.x - Host.TEXT_RIGHT_MARGIN_FIELD) * SCALE
	_expect(headline.has_area() and call.has_area(), "both warning lines laid out (%s / %s)" % [headline, call])
	_expect(field_rect.encloses(headline) and field_rect.encloses(call), "warning lines sit inside the playfield clip")
	_expect(absf(headline.end.x - margin_right) < 0.5 and absf(call.end.x - margin_right) < 0.5, "warning lines right-aligned to the right edge margin (%.1f / %.1f vs %.1f)" % [headline.end.x, call.end.x, margin_right])
	_expect(headline.end.y <= call.position.y + 2.0 and call.end.y < orb_top, "headline above the call line, both above the orb")
	_expect(int(status.get("call_key_count", 0)) == 2 and int(status.get("call_element_count", 0)) == 4, "call line draws → and ↓ as keycaps (%d keys / %d elements)" % [int(status.get("call_key_count", 0)), int(status.get("call_element_count", 0))])
	var halo: Rect2 = status.get("halo_rect", Rect2())
	_expect(halo.get_center().distance_to(orb_center) < 0.5 and halo.size.x > orb_radius * 2.0, "halo centered on the orb and wider than it")
	var chevrons: Array = status.get("chevron_rects", [])
	_expect(chevrons.size() == Host.CHEVRON_COUNT, "three light chevrons")
	var chevron_y: float = orb_center.y + Host.CHEVRON_ORB_DY_FIELD * SCALE
	var dy := absf(chevron_y - orb_center.y)
	var chord_left := orb_center.x - sqrt(maxf(0.0, orb_radius * orb_radius - dy * dy))
	var previous_x := -INF
	for rect_value in chevrons:
		var rect: Rect2 = rect_value
		_expect(rect.end.x < chord_left and rect.position.x > previous_x and absf(rect.get_center().y - chevron_y) < 0.5, "chevron %s runs left to right and stops before the orb arc (%.1f)" % [rect, chord_left])
		_expect(field_rect.encloses(rect), "chevron inside the playfield")
		previous_x = rect.position.x
	# "활주!" 는 화살 줄 앞(같은 높이)에 서고 구슬 가운데(남은 활주 횟수 글자)를 가리지 않는다.
	var label: Rect2 = status.get("orb_label_rect", Rect2())
	var first_chevron: Rect2 = chevrons[0] if not chevrons.is_empty() else Rect2()
	_expect(label.has_area() and label.end.x <= first_chevron.position.x and absf(label.get_center().y - chevron_y) < 0.5, "dash tag stands in front of the chevron line (%s)" % [label])
	_expect(not label.has_point(orb_center) and label.end.x < orb_center.x - orb_radius, "dash tag leaves the orb's token count text uncovered")
	_expect(field_rect.encloses(label), "dash tag inside the playfield")
	var danger: Rect2 = status.get("danger_rect", Rect2())
	var pocket_point := Vector2((orb_center.x + orb_radius + FIELD.x * SCALE) * 0.5, orb_center.y)
	_expect(danger.has_point(pocket_point), "danger light covers the pocket beside the wall")


func _check_live_path(canvas: Node2D) -> void:
	# 실 ball_update_controller 틱으로 주머니에 떨어지는 공을 만들고, 그 스냅샷을 드로어처럼 읽힌다.
	var fixture := Fixture.new()
	# 드로어가 peek 하는 물리 목록(ball_update_context.hud_obstacle_layout)은 별도 레지스트리로 넘긴다. 픽스처 레지스트리에
	# 빌더를 꽂으면 레지스트리 → 빌더 → 오너 → 레지스트리 순환이 생겨 종료 때 누수 ERROR 가 난다.
	var live_registry := RegistryStub.new()
	live_registry.modules["ball_update_context"] = fixture.builder
	var presentation := Presentation.new()
	presentation.prewarm_runtime_nodes(canvas)
	var layout := _layout()
	var start := Vector2(1316, 660)
	var falling := Vector2(2.0, 6.0)
	fixture.launch(start, falling)
	var now := 40000
	var drawn := _sync_fixture(presentation, canvas, fixture, live_registry, now)
	drawn = _sync_fixture(presentation, canvas, fixture, live_registry, now + 48)
	_expect(presentation.is_trapped() and bool(drawn.get("active", false)), "live tick: the falling pocket ball raises the alert (pos %s vel %s)" % [fixture.context.ball_pos, fixture.context.ball_vel])
	_expect(Vector2(drawn.get("orb_center_field", Vector2.ZERO)).is_equal_approx(Vector2(FIELD.x - 91.0, 653.0)), "live obstacle list supplies the dash orb")
	# 활주 접촉 → 반동 발사 → 구출 피어남.
	fixture.hits.register_paddle_hit("player_dash", "dash", -1, 1000)
	fixture.tick()
	_expect(float(fixture.context.ball_vel.y) < 0.0, "live dash contact launches the ball upward (%s)" % [fixture.context.ball_vel])
	drawn = _sync_fixture(presentation, canvas, fixture, live_registry, now + 64)
	_expect(not presentation.is_trapped() and presentation.get_clear_flare_progress(now + 64) >= 0.0 and float(drawn.get("flare", -1.0)) >= 0.0, "rescue by the dash recoil starts the clear flare")
	drawn = _sync_fixture(presentation, canvas, fixture, live_registry, now + 64 + int(Presentation.CLEAR_FADE_OUT_MSEC) + 20)
	_expect(bool(drawn.get("active", false)) and presentation.get_level() == 0.0 and float(drawn.get("flare", -1.0)) > 0.0, "the flare outlives the text fade")
	drawn = _sync_fixture(presentation, canvas, fixture, live_registry, now + 64 + Presentation.CLEAR_FLARE_MSEC + 20)
	_expect(drawn.is_empty(), "the flare ends and the alert is gone")
	presentation.reset()
	live_registry.modules.clear()
	# 반증 다리: 걷기 접촉은 반동 요청이 없어 공이 계속 떨어지고 경고가 남는다.
	var walk := Fixture.new()
	var walk_registry := RegistryStub.new()
	walk_registry.modules["ball_update_context"] = walk.builder
	var walk_alert := Presentation.new()
	walk_alert.prewarm_runtime_nodes(canvas)
	walk.launch(start, falling)
	_sync_fixture(walk_alert, canvas, walk, walk_registry, now)
	_sync_fixture(walk_alert, canvas, walk, walk_registry, now + 48)
	walk.hits.register_paddle_hit("player_dash", "walk", -1, 1000)
	walk.tick()
	var walk_drawn := _sync_fixture(walk_alert, canvas, walk, walk_registry, now + 64)
	_expect(walk_alert.is_trapped() and bool(walk_drawn.get("active", false)) and walk_alert.get_clear_flare_progress(now + 64) < 0.0, "counter-proof: a walk contact launches nothing and the alert stays (vel %s)" % [walk.context.ball_vel])
	walk_alert.reset()
	walk_registry.modules.clear()


# b80aca359 리뷰 P2(2026-09-28): 반동 요청 소비 번호는 실패한 요청에도 오른다. 구출 피어남은 실제 반동 성공
# (get_recoil_launch_serial)으로만 켜져야 한다. 리뷰 반례 = 공이 스스로 빠져나가는 중 기력구슬 활주(결과 {}).
func _check_rescue_needs_real_launch(canvas: Node2D, center: Vector2, radius: float) -> void:
	var registry := RegistryStub.new()
	var ball_context := BallContextStub.new()
	ball_context.hud_obstacle_layout.obstacles = _obstacles(center, radius)
	registry.modules["ball_update_context"] = ball_context
	var obstacles := _obstacles(center, radius)
	var layout := _layout()
	var pocket := Vector2(1316, 660)
	var falling := Vector2(1.5, 7.0)
	var rising := Vector2(0.5, -9.0)
	var dwell := Dwell.new()
	var hits := Hits.new()
	var alert := Presentation.new()
	alert.prewarm_runtime_nodes(canvas)
	var now := 70000
	alert.sync(canvas, registry, dwell, _draw_context(pocket, falling), FIELD.x, FIELD.y, layout, now)
	alert.sync(canvas, registry, dwell, _draw_context(pocket, falling), FIELD.x, FIELD.y, layout, now + 48)
	_expect(alert.get_level() > 0.0, "alert armed before the rescue counter-proofs")
	# 1) 리뷰 반례: 자연 탈출 중 기력구슬 활주 → 소비만 되고 발사 없음 → 피어남 금지.
	hits.register_paddle_hit("player_gauge", "dash", 1, now + 50)
	var missed: Dictionary = dwell.consume_paddle_dash_recoil(hits, pocket, rising, BALL_RADIUS, obstacles, FIELD.x, 26.0, false)
	_expect(missed.is_empty() and dwell.get_recoil_serial_seen() == 1 and dwell.get_recoil_launch_serial() == 0, "gauge-orb dash is consumed without a launch (serial %d, launches %d)" % [dwell.get_recoil_serial_seen(), dwell.get_recoil_launch_serial()])
	alert.sync(canvas, registry, dwell, _draw_context(pocket, rising), FIELD.x, FIELD.y, layout, now + 64)
	_expect(not alert.is_trapped() and alert.get_clear_flare_progress(now + 64) < 0.0, "natural escape plus an other-orb dash shows no rescue flare")
	# 2) 활주구슬 활주지만 공이 이미 주머니 위로 빠져나감 → 발사 없음 → 피어남 금지.
	var above := Vector2(1300, 560)
	hits.register_paddle_hit("player_dash", "dash", -1, now + 80)
	var outside: Dictionary = dwell.consume_paddle_dash_recoil(hits, above, rising, BALL_RADIUS, obstacles, FIELD.x, 26.0, false)
	_expect(outside.is_empty() and dwell.get_recoil_serial_seen() == 2 and dwell.get_recoil_launch_serial() == 0, "dash-orb dash after the ball left the pocket launches nothing")
	alert.sync(canvas, registry, dwell, _draw_context(above, rising), FIELD.x, FIELD.y, layout, now + 96)
	_expect(alert.get_clear_flare_progress(now + 96) < 0.0, "a failed dash-orb recoil shows no rescue flare")
	# 3) 실제 발사(자유 공 즉시 발사) → 성공 번호 증가 + 피어남.
	alert.reset()
	var t := now + 400
	alert.sync(canvas, registry, dwell, _draw_context(pocket, falling), FIELD.x, FIELD.y, layout, t)
	alert.sync(canvas, registry, dwell, _draw_context(pocket, falling), FIELD.x, FIELD.y, layout, t + 48)
	hits.register_paddle_hit("player_dash", "dash", -1, t + 50)
	var launched: Dictionary = dwell.consume_paddle_dash_recoil(hits, pocket, falling, BALL_RADIUS, obstacles, FIELD.x, 26.0, false)
	var launched_vel: Vector2 = launched.get("ball_vel", Vector2.ZERO)
	_expect(not launched.is_empty() and launched_vel.y < 0.0 and dwell.get_recoil_launch_serial() == 1, "a real recoil launch counts one launch (%s)" % [launched])
	alert.sync(canvas, registry, dwell, _draw_context(pocket, launched_vel), FIELD.x, FIELD.y, layout, t + 64)
	_expect(alert.get_clear_flare_progress(t + 64) >= 0.0, "a real recoil launch starts the rescue flare")
	alert.reset()
	# 4) 성공 번호는 방출 속도 교체(이 구슬 눌림 중)와 테두리 굴림에서도 오르고, 걷기 접촉에서는 오르지 않는다.
	var contact := center + Vector2(radius + BALL_RADIUS, 0.0)
	dwell.begin("player_dash", contact, Vector2.RIGHT, Vector2(-4.0, 9.0), center, radius)
	dwell.apply_dwell_ball_motion(1.0)
	hits.register_paddle_hit("player_dash", "dash", -1, t + 100)
	var swapped: Dictionary = dwell.consume_paddle_dash_recoil(hits, dwell.get_current_ball_pos(), Vector2.ZERO, BALL_RADIUS, obstacles, FIELD.x, 26.0, true)
	_expect(bool(swapped.get("override", false)) and dwell.get_recoil_launch_serial() == 2, "dent exit swap counts as a launch")
	dwell.reset()
	hits.register_paddle_hit("player_dash", "dash", -1, t + 120)
	var rolled: Dictionary = dwell.consume_paddle_dash_recoil(hits, Vector2(1250, 735), falling, BALL_RADIUS, obstacles, FIELD.x, 26.0, false)
	_expect(bool(rolled.get("roll", false)) and dwell.get_recoil_launch_serial() == 3, "rim roll counts as a launch")
	dwell.reset()
	hits.register_paddle_hit("player_dash", "walk", -1, t + 140)
	var walked: Dictionary = dwell.consume_paddle_dash_recoil(hits, pocket, falling, BALL_RADIUS, obstacles, FIELD.x, 26.0, false)
	_expect(walked.is_empty() and dwell.get_recoil_launch_serial() == 3, "walk contact registers no launch")


func _sync_fixture(presentation: Object, canvas: Node2D, fixture: Object, registry: Object, now: int) -> Dictionary:
	var context: Dictionary = fixture.context
	return presentation.sync(canvas, registry, fixture.dwell, {
		"ball_pos": context.get("ball_pos", Vector2.ZERO),
		"ball_vel": context.get("ball_vel", Vector2.ZERO),
		"ball_size": context.get("ball_size", 28.6),
		"skip_ball_motion_step": bool(context.get("skip_ball_motion_step", false)),
		"selected_character_type": "smasher",
	}, FIELD.x, FIELD.y, _layout(), now)


func _check_wiring() -> void:
	var drawer_source := FileAccess.get_file_as_string("res://scripts/core/battle_playfield_ball_drawer.gd")
	_expect(drawer_source.contains("_get_cached_instance(registry, \"hud_dash_pocket_alert_presentation\")") and drawer_source.contains("pocket_alert.sync("), "ball drawer peeks the presentation and syncs it every visible ball frame")
	var cleanup_source := FileAccess.get_file_as_string("res://scripts/ball/ball_round_cleanup.gd")
	_expect(cleanup_source.contains("get_cached_instance(\"hud_dash_pocket_alert_presentation\")") and cleanup_source.contains("pocket_alert.reset()"), "round cleanup (score/serve/restart) resets the alert")
	var entry: Dictionary = EffectCatalog.MODULES.get("hud_dash_pocket_alert_presentation", {})
	_expect(str(entry.get("path", "")) == "res://scripts/effects/hud_dash_pocket_alert_presentation.gd", "module registered in the effect catalog")
	for character in ["smasher", "viper", "commando", "blacksmith", "optimus"]:
		_expect(BootPlan.get_selected_character_runtime_module_keys(character).has("hud_dash_pocket_alert_presentation"), "boot step 7 prewarms the alert for %s (GRT-063)" % character)


func _check_copy() -> void:
	for source in [Presentation.HEADLINE_TEXT, Presentation.CALL_TEXT, Presentation.ORB_TEXT]:
		_expect(LanguageSettings.translate_text(source) == source, "ko shows the source text as-is (%s)" % source)
		for locale in ["en", "zh", "ja", "es", "pt-BR", "ru"]:
			var translated := str(BattleUiLocalization.translate_text(source, locale))
			_expect(not translated.is_empty() and not _has_hangul(translated), "%s translation of %s has no Hangul (%s)" % [locale, source, translated])
			_expect(Presentation.translate_for_locale(source, locale) == translated, "prewarm glyph path uses the same %s row" % locale)
			if source == Presentation.CALL_TEXT:
				var tokens: PackedStringArray = translated.split(" ", false)
				_expect(tokens.has("→") and tokens.has("↓"), "%s call line keeps the → ↓ keycap tokens (%s)" % [locale, translated])


func _has_hangul(text: String) -> bool:
	for index in range(text.length()):
		var code := text.unicode_at(index)
		if code >= 0xAC00 and code <= 0xD7A3:
			return true
	return false


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)

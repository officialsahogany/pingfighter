extends SceneTree

# 건곤환문 포탈 흡입·반대편 상단 배출(WG-S1) 실창 Vulkan QA (2026-09-16).
# 제품 부트(한미량, 1층) → 물리 몇 프레임(로프 경계 동기) → 서브 대기 해제 → 건곤환문 활성 →
# 보스 타구를 왼쪽 포탈 흡입 반경에 놓고 실제 공/이펙트 드라이버를 프레임 단위로 돌려 3장 캡처:
#   01_suction  흡입 중(흡인 궤적 빛조각), 02_capture 포획(공 숨김 + 섬광), 03_exit 배출(우측 상단 포탈 + 공).
# 판정: 흡입 ROI(공↔포탈 축) 밝아짐, 포획 뒤 공 자리 어두워짐, 배출 ROI(우측 상단) 밝아짐, 레터박스 불변.
# 캡처는 content_scale DISABLED(제품 스트레치 공허 GREEN 방지). 760x750 창은 1334 필드 0.57배.

const SuctionState := preload("res://scripts/characters/smasher_warp_gate_portal_suction_state.gd")
const OUTPUT := "res://../docs/qa/warp_gate_portal_suction_20260916/"
const WINDOW := Vector2i(760, 750)

var battle: Node
var registry: Object
var warp_gate: Object
var ball_driver: Object
var effects_driver: Object
var _wide := false
var _layout: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_wide = "--wg-wide" in OS.get_cmdline_user_args()
	var window_size: Vector2i = Vector2i(1334, 750) if _wide else WINDOW
	get_root().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_root().content_scale_size = Vector2i.ZERO
	get_root().size = window_size
	var selection := get_root().get_node("GameSelectionState")
	selection.set_character({"id": "ufo_player", "runtime_id": "smasher", "name": "한미량"})
	selection.set_stage(1)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	if change_scene_to_file("res://scenes/main.tscn") != OK:
		_fail("main scene failed to open")
		return
	var deadline := Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < deadline:
		battle = current_scene
		if battle != null and battle.has_method("_is_boot_warmup_finished") and battle._is_boot_warmup_finished() and battle._is_battle_initialized() and battle._is_mobile_touch_scene_ready():
			break
		await process_frame
	if battle == null or not battle._is_boot_warmup_finished():
		_fail("production boot did not finish")
		return
	print("WG-QA production boot ready")
	registry = battle.get("gameplay_modules")
	# 로프 경계·플레이어 조작 컨텍스트가 한 번은 돌아야 게이트 선이 실제 로프 값이 된다.
	for _frame in range(20):
		await process_frame
	battle.set_process(false)
	battle.set_physics_process(false)
	registry.get_instance("round_flow_state").pause_serve_for_intro()
	warp_gate = registry.get_instance("smasher_warp_gate_state")
	ball_driver = registry.get_instance("battle_scene_ball_update_driver")
	effects_driver = registry.get_instance("battle_scene_effects_update_driver")
	if warp_gate == null or ball_driver == null or effects_driver == null:
		_fail("registry missing warp gate / ball / effects drivers")
		return
	var width: float = float(battle.get("playfield_width"))
	var player_pos := Vector2(width * 0.5 - 77.0, 688.0 if width > 760.0 else 700.0)
	battle.set("player_pos", player_pos)
	battle.set("ball_active", true)
	battle.set("ball_vel", Vector2.ZERO)
	get_root().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_root().content_scale_size = Vector2i.ZERO
	get_root().size = window_size
	_layout = registry.get_instance("battle_view_layout").build_game_layout(Vector2(window_size), width, 750.0)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var suffix := "_wide" if _wide else ""

	# 기준: 건곤환문 없음, 공은 필드 중앙에 정지.
	var neutral_ball := Vector2(width * 0.5, 320.0)
	battle.set("ball_pos", neutral_ball)
	battle.set("ball_pos_prev", neutral_ball)
	var before: Image = await _capture("00_baseline" + suffix)
	if before == null:
		return

	# 건곤환문 활성(제품 _activate) → 왼쪽 포탈 중심·흡입 시작 위치.
	warp_gate._activate(Time.get_ticks_msec(), player_pos, {"paddle_width": 155.0, "paddle_height": 50.0}, {})
	var gate_lines: Vector2 = warp_gate.get_gate_lines()
	var portal_center: Vector2 = warp_gate.get_portal_suction_center(-1)
	print("WG-QA width=%.0f gate_lines=%s portal_center=%s layout=%s" % [width, gate_lines, portal_center, _layout])
	# 벽문 노드 FX 호스트는 첫 드로우에서 deferred 부착된다(한 프레임은 의도적으로 비어 있음) — 캡처 전 예열 드로우.
	await _warm_draw()
	await _warm_draw()
	var suction_start: Vector2 = portal_center + Vector2(140.0, -150.0)
	_place_boss_ball(suction_start, Vector2(0.0, 12.0))
	for _frame in range(10):
		_tick()
	var suction_state: Object = warp_gate.get_portal_suction_state_for_tests()
	if not bool(suction_state.is_pulling()) or int(suction_state.get_streak_count()) == 0:
		_fail("suction did not engage in the live drivers (pulling=%s streaks=%d)" % [suction_state.is_pulling(), suction_state.get_streak_count()])
		return
	var ball_during_suction: Vector2 = battle.get("ball_pos")
	var suction: Image = await _capture("01_suction" + suffix)
	if suction == null:
		return

	# 포획: 공을 포탈 중심 반경 안으로.
	_place_boss_ball(portal_center + Vector2(20.0, -20.0), Vector2(0.0, 12.0))
	for _frame in range(3):
		_tick()
	if not bool(warp_gate.is_ball_captured()):
		_fail("ball was not captured by the live drivers")
		return
	# 포획 섬광(22틱)이 잦아든 뒤 찍어 "포탈 중심에 공이 없음"을 포탈 자체 발광과 분리해 잰다.
	for _frame in range(26):
		_tick()
	var capture: Image = await _capture("02_capture" + suffix)
	if capture == null:
		return

	# 배출: 남은 지연을 돌려 배출 프레임 + 2틱.
	var guard := 0
	while bool(warp_gate.is_ball_captured()) and guard < 120:
		_tick()
		guard += 1
	if bool(warp_gate.is_ball_captured()):
		_fail("ball never exited the portal")
		return
	var exit_ball: Vector2 = battle.get("ball_pos")
	_tick()
	_tick()
	var exit: Image = await _capture("03_exit" + suffix)
	if exit == null:
		return

	# 판정.
	var ok := true
	var scale: float = float(_layout.get("render_scale", 1.0))
	var axis_mid: Vector2 = (ball_during_suction + portal_center) * 0.5
	var suction_roi := _roi(axis_mid, 90.0, 70.0)
	var lum_before := _mean_region(before, suction_roi).get_luminance()
	var lum_suction := _mean_region(suction, suction_roi).get_luminance()
	print("WG-QA suction axis lum before=%.4f suction=%.4f" % [lum_before, lum_suction])
	if not (lum_suction > lum_before + 0.02):
		push_error("WG-QA suction axis did not brighten (streaks/portal glow missing)")
		ok = false
	# 포획 뒤 공이 있던 자리(흡입 시작 위치)는 공이 사라져 어두워진다(기준 프레임엔 공이 없으므로 흡입 프레임과 비교).
	var ball_roi := _roi(ball_during_suction, 26.0, 26.0)
	var lum_ball_visible := _mean_region(suction, ball_roi).get_luminance()
	var lum_ball_hidden := _mean_region(capture, ball_roi).get_luminance()
	print("WG-QA ball roi lum during suction=%.4f after capture=%.4f" % [lum_ball_visible, lum_ball_hidden])
	if not (lum_ball_hidden < lum_ball_visible - 0.05):
		push_error("WG-QA captured ball is still visible at its pre-capture spot")
		ok = false
	# 포획 중 공은 포탈 중심에 정지해 있지만 그려지지 않는다: 공 본체의 흰 코어(휘도 > 0.9)가 포탈 중심 ROI 에
	# 없어야 한다. 포탈 자체 발광(보라/청록 중간 휘도·맥동)과 분리되는 판정. 양성 대조 = 흡입 프레임의 공 자리.
	var hold_roi := _roi(portal_center, 30.0, 30.0)
	# 같은 ROI 의 흡입 프레임(공 없음, 포탈·HUD 크롬만)과 비교한다 — 와이드 로프 포탈은 HUD 구슬 크롬과 겹친다.
	var bright_ball_visible := _count_bright(suction, ball_roi, 0.9)
	var bright_hold_suction := _count_bright(suction, hold_roi, 0.9)
	var bright_hold_capture := _count_bright(capture, hold_roi, 0.9)
	print("WG-QA bright-core px: visible ball roi=%d, hold roi no-ball=%d hidden-ball=%d" % [bright_ball_visible, bright_hold_suction, bright_hold_capture])
	if bright_ball_visible < 4:
		push_error("WG-QA positive control failed: visible ball has no bright core pixels")
		ok = false
	if bright_hold_capture > bright_hold_suction + maxi(4, bright_ball_visible / 8):
		push_error("WG-QA hidden ball still shows a bright core at the portal center")
		ok = false
	var exit_center: Vector2 = SuctionState.get_exit_center(-1, gate_lines, float(battle.get("boss_pos").y))
	var exit_roi := _roi(exit_center, 80.0, 80.0)
	var lum_exit_before := _mean_region(before, exit_roi).get_luminance()
	var lum_exit := _mean_region(exit, exit_roi).get_luminance()
	print("WG-QA exit roi lum before=%.4f exit=%.4f ball=%s exit_center=%s" % [lum_exit_before, lum_exit, exit_ball, exit_center])
	if not (lum_exit > lum_exit_before + 0.03):
		push_error("WG-QA exit portal/ball did not brighten the opposite top corner")
		ok = false
	if exit_ball.distance_to(exit_center) > 40.0:
		push_error("WG-QA released ball is not at the exit portal: %s vs %s" % [exit_ball, exit_center])
		ok = false
	var field_top: int = int((_layout.get("game_offset", Vector2.ZERO) as Vector2).y)
	if field_top >= 8:
		var field_left: int = int((_layout.get("game_offset", Vector2.ZERO) as Vector2).x)
		var field_width: int = int((_layout.get("game_size", Vector2(window_size)) as Vector2).x)
		var margin_before := _mean_region(before, Rect2i(field_left, 0, field_width, field_top - 4))
		var margin_exit := _mean_region(exit, Rect2i(field_left, 0, field_width, field_top - 4))
		if absf(margin_exit.get_luminance() - margin_before.get_luminance()) > 0.01:
			push_error("WG-QA letterbox outside the field changed")
			ok = false
	print("WG-QA scale=%.3f" % scale)
	if not ok:
		quit(1)
		return
	print("warp_gate_portal_suction_vulkan_qa: ok captures=4%s" % ("wide" if _wide else ""))
	quit(0)


func _place_boss_ball(pos: Vector2, vel: Vector2) -> void:
	battle.set("ball_active", true)
	battle.set("ball_pos", pos)
	battle.set("ball_pos_prev", pos)
	battle.set("ball_vel", vel)
	battle.set("skip_ball_motion_step", false)
	battle.set("ball_impact_boost", 1.0)
	var ball_intensity: Object = registry.get_instance("ball_intensity")
	ball_intensity.reset()
	ball_intensity.register_hit("boss")


# 제품 공 경로 + 이펙트 경로 1틱(frame_flow 의 update_ball → update_effects 순서).
func _tick() -> void:
	ball_driver.update_ball(battle, registry, 1.0 / 60.0)
	effects_driver.update_effects(battle, registry, 1.0 / 60.0)


func _roi(game_center: Vector2, half_w: float, half_h: float) -> Rect2i:
	var offset: Vector2 = _layout.get("game_offset", Vector2.ZERO)
	var scale: float = float(_layout.get("render_scale", 1.0))
	var top_left: Vector2 = offset + (game_center - Vector2(half_w, half_h)) * scale
	var size: Vector2 = Vector2(half_w, half_h) * 2.0 * scale
	return Rect2i(int(top_left.x), int(top_left.y), maxi(4, int(size.x)), maxi(4, int(size.y)))


func _count_bright(image: Image, rect: Rect2i, threshold: float) -> int:
	var count := 0
	for y in range(maxi(0, rect.position.y), mini(image.get_height(), rect.position.y + rect.size.y)):
		for x in range(maxi(0, rect.position.x), mini(image.get_width(), rect.position.x + rect.size.x)):
			if image.get_pixel(x, y).get_luminance() > threshold:
				count += 1
	return count


func _mean_region(image: Image, rect: Rect2i) -> Color:
	var sum := Color(0.0, 0.0, 0.0, 0.0)
	var count := 0
	for y in range(maxi(0, rect.position.y), mini(image.get_height(), rect.position.y + rect.size.y), 2):
		for x in range(maxi(0, rect.position.x), mini(image.get_width(), rect.position.x + rect.size.x), 2):
			sum += image.get_pixel(x, y)
			count += 1
	return sum / float(maxi(1, count))


func _warm_draw() -> void:
	battle.request_battle_redraw()
	battle._flush_battle_redraw_request()
	await process_frame
	await RenderingServer.frame_post_draw


func _capture(label: String) -> Image:
	battle.request_battle_redraw()
	battle._flush_battle_redraw_request()
	await process_frame
	await RenderingServer.frame_post_draw
	var capture := get_root().get_texture().get_image()
	var expected: Vector2i = Vector2i(1334, 750) if _wide else WINDOW
	if capture.get_size() != expected or capture.save_png(OUTPUT + label + ".png") != OK:
		_fail("capture size/save failed: " + label)
		return null
	print("WG-QA captured %s" % label)
	return capture


func _fail(message: String) -> void:
	push_error("WG-QA " + message)
	quit(1)

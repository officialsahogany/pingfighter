extends SceneTree

# HUD 큰 구슬 범퍼 눌림 연출(Claude FX 레인) 계약:
#   dwell 중: 호스트 활성·깊이 = 물리 깊이·법선·구슬 중심(공용 앵커)·공 사본 활성(alpha 1, 납작 override).
#   방출 직후: 뒤울림(음수 깊이)·링 파동·스플래시 one-shot(시리얼 1회)·액체 출렁임 요청 1회.
#   0.30초 뒤: 그릴 것 없음 → 호스트 비활성. reset 은 뒤울림을 끊는다.
#   렌더러 override: ball_contact_deformation_override 가 있으면 그 스냅샷을 그대로 쓴다.

const Presentation := preload("res://scripts/effects/hud_orb_dent_presentation.gd")
const Host := preload("res://scripts/effects/hud_orb_dent_fx_host.gd")
const Dwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")
const BallRenderer := preload("res://scripts/ball/ball_renderer.gd")
var _failures: Array[String] = []


class LiquidStub extends Node2D:
	var requests: Array[String] = []

	func request_slosh(slot_key: String) -> void:
		requests.append(slot_key)


func _init() -> void:
	_expect(Presentation.build_ball_squash(Vector2.UP, 0.0).axis_scale == 1.0, "no squash at zero depth")
	var full: Dictionary = Presentation.build_ball_squash(Vector2(1.0, 0.0), 1.0)
	_expect(is_equal_approx(float(full.axis_scale), 0.66) and is_equal_approx(float(full.perpendicular_scale), 1.0 / sqrt(0.66)) and full.axis == Vector2(1.0, 0.0), "full squash 34 percent along the normal, volume kept")
	var centers: Dictionary = Presentation.build_obstacle_centers(1334.0, 750.0, "smasher")
	_expect(centers.get("player_gauge") == Vector2(147, 650) and centers.get("player_dash") == Vector2(1243, 653) and centers.get("boss_orb") == Vector2(1243, 104), "obstacle centers come from the shared field anchors")
	_expect(Presentation.build_obstacle_centers(760.0, 750.0, "smasher").is_empty(), "760 has no bumper orbs")

	# 렌더러 override.
	var renderer := BallRenderer.new()
	var override: Dictionary = Presentation.build_ball_squash(Vector2.UP, 0.5)
	var resolved: Dictionary = renderer._resolve_contact_deformation({"ball_contact_deformation_override": override}, "energy", false, "", {}, 0.0)
	_expect(resolved == override, "renderer takes the dwell squash override verbatim")
	_expect(renderer._resolve_contact_deformation({}, "energy", false, "", {}, 0.0).is_empty(), "no override → normal contact path (idle = empty)")

	# dwell + 호스트.
	var canvas := Node2D.new()
	var liquid := LiquidStub.new()
	liquid.name = "PillarOrbLiquidFxHost"
	canvas.add_child(liquid)
	var dwell := Dwell.new()
	var presentation := Presentation.new()
	var layout := {"view_size": Vector2(1920.0, 1080.0), "game_offset": Vector2(0.0, 0.27), "render_scale": 1.4393}
	var ball_context := {"ball_visual_type": "energy", "ball_render_alpha": 0.0}
	var now := 10000
	_expect(not presentation.has_visible_work(dwell, now), "idle: nothing to draw")
	_expect(presentation.sync(canvas, dwell, layout, ball_context, renderer, Vector2.ZERO, centers, now).is_empty(), "idle sync draws nothing")
	dwell.begin("player_gauge", Vector2(216.3, 650.0), Vector2(1.0, 0.0), Vector2(26.0, 0.0))
	dwell.apply_dwell_ball_motion(2.0)
	_expect(presentation.has_visible_work(dwell, now), "dwell active: visible work")
	var state: Dictionary = presentation.sync(canvas, dwell, layout, ball_context, renderer, Vector2(206.0, 650.0), centers, now)
	_expect(bool(state.get("active", false)) and state.get("orb_center_field") == Vector2(147, 650) and state.get("normal") == Vector2(1.0, 0.0), "dwell state carries orb center and normal")
	_expect(is_equal_approx(float(state.get("depth_field", 0.0)), Dwell.get_depth_px(2.0)) and float(state.get("depth_field", 0.0)) > 0.0, "depth follows the physics dwell")
	var copy: Dictionary = state.get("ball_copy", {})
	_expect(bool(copy.get("active", false)) and float(copy.ball_context.get("ball_render_alpha", 0.0)) == 1.0 and copy.ball_context.has("ball_contact_deformation_override"), "ball copy drawn opaque with the squash override")
	_expect(not bool(copy.ball_context.get("ball_ground_shadow_enabled", true)) and Dictionary(copy.ball_context.get("smasher_overdrive_fx", {"x": 1})).is_empty() and Dictionary(copy.ball_context.get("smasher_wheel_rebound_fx", {"x": 1})).is_empty(), "ball copy carries no ground shadow and no trail renderer feed")
	var host: Node = presentation.get_fx_host()
	_expect(host != null and host is Host, "host created and attached")
	var status: Dictionary = host.get_debug_status() if host != null else {}
	_expect(bool(status.get("active", false)) and status.get("contact_dir") == Vector2(1.0, 0.0) and bool(status.get("ball_copy_active", false)), "host active with contact dir and ball copy")
	_expect(is_equal_approx(float(status.get("orb_radius_px", 0.0)), 55.0 * 1.4393), "orb radius in screen px")
	_expect(is_equal_approx(float(status.get("depth_px", 0.0)), Dwell.get_depth_px(2.0) * 1.4393), "dent depth in screen px")
	# 제품 스트레치에서 RECT 복사는 검은 사각형이 된다(실플레이 결함) — 전체 뷰포트 복사여야 한다.
	_expect(status.get("copy_mode") == BackBufferCopy.COPY_MODE_VIEWPORT, "back buffer copy is the whole viewport (RECT breaks under canvas_items stretch)")
	_expect(int(status.get("last_splash_serial", 0)) == 0, "no splash while sinking")
	# 방출.
	for _i in range(6):
		dwell.apply_dwell_ball_motion(1.0)
	_expect(not dwell.is_active(), "dwell released")
	# 방출 프레임: dwell 은 죽었고 뒤울림은 아직 안 시작했지만, 소비 안 한 방출이 있으므로
	# 드로어 게이트(has_visible_work)는 true 여야 sync 가 불려 뒤울림이 시작된다.
	# (이 게이트가 false 면 호스트가 최대 깊이·공 사본 상태로 굳는다 — 실창 QA 에서 잡힌 결함.)
	_expect(presentation.has_visible_work(dwell, now + 15), "release frame counts as visible work before the wobble starts")
	var release_state: Dictionary = presentation.sync(canvas, dwell, layout, ball_context, renderer, Vector2.ZERO, centers, now + 15)
	_expect(bool(release_state.get("active", false)) and float(release_state.get("depth_field", 0.0)) < 0.0, "release frame starts an outward wobble")
	_expect(float(release_state.get("ripple_amp_field", 0.0)) > 0.0 and int(release_state.get("splash_serial", 0)) == 1, "release frame carries ripple and splash serial")
	_expect(not bool(release_state.get("ball_copy", {}).get("active", false)), "no ball copy after release")
	_expect(liquid.requests == ["ki_gauge"], "liquid slosh requested once for the gauge slot")
	var again: Dictionary = presentation.sync(canvas, dwell, layout, ball_context, renderer, Vector2.ZERO, centers, now + 30)
	_expect(int(again.get("splash_serial", 0)) == 1 and int(host.get_debug_status().get("last_splash_serial", 0)) == 1 and liquid.requests.size() == 1, "splash and slosh are one-shot per release")
	_expect(presentation.has_visible_work(dwell, now + 200), "wobble still visible at 0.2s")
	_expect(not presentation.has_visible_work(dwell, now + 320), "wobble over at 0.32s")
	_expect(presentation.sync(canvas, dwell, layout, ball_context, renderer, Vector2.ZERO, centers, now + 320).is_empty() and not bool(host.get_debug_status().get("active", true)), "host hidden when nothing is left to draw")
	# reset 은 뒤울림을 끊는다.
	dwell.begin("boss_orb", Vector2(1243.0, 181.3), Vector2(0.0, 1.0), Vector2(0.0, 26.0))
	for _i in range(8):
		dwell.apply_dwell_ball_motion(1.0)
	presentation.sync(canvas, dwell, layout, ball_context, renderer, Vector2.ZERO, centers, now + 400)
	_expect(presentation.is_wobbling(now + 400), "second release wobbles")
	presentation.reset()
	_expect(not presentation.is_wobbling(now + 400) and not bool(host.get_debug_status().get("active", true)), "reset cancels the wobble and hides the host")
	_expect(liquid.requests == ["ki_gauge", "boss_dash"], "boss orb release sloshes the boss dash slot")
	# 초식구슬: 스냅샷의 구슬 기하(중심·반경 24)와 얕은 프로필을 그대로 싣고, 스플래시는 축소,
	# 액체 출렁임은 없다(초식구슬엔 액체 슬롯이 없다).
	dwell.begin("skill_orb_4", Vector2(249.0, 580.0), Vector2.UP, Vector2(10.0, -10.0), Vector2(249.0, 604.0), 24.0)
	dwell.apply_dwell_ball_motion(1.0)
	var spring_state: Dictionary = presentation.sync(canvas, dwell, layout, ball_context, renderer, Vector2.ZERO, centers, now + 600)
	_expect(spring_state.get("orb_center_field") == Vector2(249.0, 604.0) and is_equal_approx(float(spring_state.get("orb_radius_field", 0.0)), 24.0), "skill orb dent uses the collision geometry, not the big-orb anchors")
	_expect(is_equal_approx(float(spring_state.get("max_depth_field", 0.0)), Dwell.SKILL_ORB_MAX_DEPTH_PX) and float(spring_state.get("depth_field", 0.0)) > 0.0, "skill orb dent depth follows the skill profile")
	_expect(float(spring_state.get("splash_scale", 1.0)) < 0.5, "small orb scales the splash down")
	for _i in range(5):
		dwell.apply_dwell_ball_motion(1.0)
	var spring_release: Dictionary = presentation.sync(canvas, dwell, layout, ball_context, renderer, Vector2.ZERO, centers, now + 620)
	_expect(not dwell.is_active() and float(spring_release.get("depth_field", 0.0)) < 0.0 and absf(float(spring_release.get("depth_field", 0.0))) < Dwell.SKILL_ORB_MAX_DEPTH_PX * 0.32 + 0.01, "skill orb wobble amplitude scales with the skill profile")
	_expect(liquid.requests.size() == 2, "no liquid slosh for skill orbs")
	presentation.reset()
	canvas.free()

	if _failures.is_empty():
		print("hud_orb_dent_presentation_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)

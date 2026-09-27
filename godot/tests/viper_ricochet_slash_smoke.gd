extends SceneTree

const Support := preload("res://tests/wall_leap_test_support.gd")
const Motion := preload("res://scripts/ball/ball_frame_motion_controller.gd")
const BallUpdate := preload("res://scripts/ball/ball_update_controller.gd")
const BallRound := preload("res://scripts/ball/ball_round_state.gd")
const BallPhysics := preload("res://scripts/ball/ball_physics.gd")
const WallBounce := preload("res://scripts/ball/wall_bounce_controller.gd")

class RecordingMotion:
	extends "res://scripts/ball/ball_frame_motion_controller.gd"
	var results: Array[Dictionary] = []
	func _apply_viper_motion_result(scene: Dictionary, result: Dictionary) -> void:
		if not result.is_empty():
			results.append(result.duplicate())
		super._apply_viper_motion_result(scene, result)

class CountingStepper:
	extends "res://scripts/ball/ball_motion_stepper.gd"
	var calls := 0
	func step(pos: Vector2, movement: Vector2, velocity: Vector2, context: Dictionary) -> Dictionary:
		calls += 1
		return super.step(pos, movement, velocity, context)
const SnapshotApplier := preload("res://scripts/core/battle_scene_ball_snapshot_applier.gd")
const Player := preload("res://scripts/characters/viper_player_controller.gd")
const Jetpack := preload("res://scripts/characters/viper_jetpack_state.gd")
const Dash := preload("res://scripts/characters/smasher_dash_state.gd")
const Tooltip := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const Status := preload("res://scripts/status/status_effect_state.gd")
const Config := preload("res://scripts/characters/viper_skill_config.gd")
const Catalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const Preview := preload("res://scripts/hud/skill_orb_tooltip_effect_preview_renderer.gd")
const GameAudio := preload("res://scripts/audio/game_audio.gd")
const IconPaths := preload("res://scripts/resources/battle_skill_icon_paths.gd")
const IconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

class IntensityProbe:
	extends RefCounted
	var hits: Array[String] = []
	func register_hit(who: String) -> void:
		hits.append(who)
	func get_last_hit_by() -> String:
		return hits.back() if not hits.is_empty() else ""

class RecoveryDash:
	extends Dash
	var clears := 0
	func clear_recovery() -> void:
		clears += 1
		super.clear_recovery()

class RecoveryAudio:
	extends Support.AudioProbe
	var stops := 0
	func stop_dash_delay() -> void:
		stops += 1

class BossHitAudio:
	extends Support.AudioProbe
	var boss_hits := 0
	func play_viper_ricochet_boss_hit() -> void:
		boss_hits += 1

var support := Support.new()
var failures: Array[String] = []
var checks := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_double_tap()
	_test_recoil_and_animation()
	_test_input_discard()
	_test_airborne_controller()
	_test_projectiles()
	_test_capsule_contacts()
	_test_swept_capture()
	_test_wall_sweep_segments()
	_test_ball_hit()
	_test_carry_release_boundaries()
	_test_chaos_owned_projectiles()
	_test_side_flick()
	_test_boss_hit()
	await _test_production_boss_hit_audio()
	_test_boss_capsule()
	_test_gates_and_reset()
	_test_relaxed_gates()
	_test_blackhole_player_ball_passes()
	_test_catalog_and_rng()
	_test_promoted_icons()
	await _test_production_audio_rng()
	for failure in failures:
		push_error(failure)
	print("RS1 checks=%d failures=%d" % [checks, failures.size()])
	if failures.is_empty():
		print("viper_ricochet_slash_smoke: ok")
	root.get_node("ApplicationQuitCoordinator").request_quit(0 if failures.is_empty() else 1)


func fixture(gauge: float = 500.0) -> Dictionary:
	var f := support.make_fixture(gauge)
	f.skill_config.equipped_skills = ["ricochet_slash", "blade_rush", "shadow_step", "dual_glitch", "wall_leap_raid"]
	f.deps["ball_intensity"] = IntensityProbe.new()
	return f


func tick(f: Dictionary, keys: Dictionary, msec: int, delta: float = 0.0) -> Dictionary:
	var r: Object = f.runtime
	var input: Dictionary = r.command_tracker.update_before_movement(r, keys, f.skill_config, f.deps, msec, {})
	var result: Dictionary = r.ricochet_slash_state.try_update_or_activate(r, delta, f.player_pos, f.special_gauge, f.context, f.deps, input, msec)
	f.player_pos = result.get("player_pos", f.player_pos)
	f.special_gauge = result.get("special_gauge", f.special_gauge)
	return result


# 피드백28 A3: 검기탄 더블탭 창 180ms — 150 은 통과, 200·300 은 미발동.
func start(f: Dictionary, direction: int = 1, gap: int = 150) -> Dictionary:
	var key := {"right_pressed": true} if direction > 0 else {"left_pressed": true}
	tick(f, key, 1000)
	tick(f, {}, 1050)
	return tick(f, key, 1000 + gap)


func fly(f: Dictionary, step: float = 1.0, overrides: Dictionary = {}) -> Dictionary:
	var scene := {"ball_active": true, "ball_pos": Vector2(100.0, 300.0), "ball_vel": Vector2(0.0, 7.0), "special_gauge": f.special_gauge}
	scene.merge(overrides, true)
	Motion.new().apply_viper_chaos_spear(scene, step, f.context, f.deps)
	f.special_gauge = scene.special_gauge
	return scene


func projectile(f: Dictionary, pos: Vector2, velocity: Vector2) -> Dictionary:
	var p := {"pos": pos, "vel": velocity, "life_frames": 96.0, "ball_hit_cooldown": 0.0, "gauge_awarded": false, "boss_hit": false, "trail": []}
	f.runtime.ricochet_slash_state.projectiles.append(p)
	return p


func expect(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)


func near(actual: float, expected: float, message: String, tolerance: float = 0.01) -> void:
	expect(absf(actual - expected) <= tolerance, "%s actual=%.4f expected=%.4f" % [message, actual, expected])


func _test_double_tap() -> void:
	var f := fixture()
	start(f)
	expect(f.runtime.ricochet_slash_state.state == "swing", "leg1 D double tap must enter swing")
	near(f.special_gauge, 500.0, "leg1 cost waits for spawn")
	tick(f, {}, 1300, 0.096)
	near(f.special_gauge, 410.0, "leg1 spawn charges 90")
	near(f.skill_state.get_cooldown_total_seconds("ricochet_slash"), 7.0, "leg10 cooldown")
	var late := fixture()
	start(late, 1, 300)
	expect(late.runtime.ricochet_slash_state.state == "idle", "leg1 300ms misses")
	near(late.special_gauge, 500.0, "leg1 late gauge unchanged")
	var old_window := fixture()
	start(old_window, 1, 200)
	expect(old_window.runtime.ricochet_slash_state.state == "idle", "leg1 200ms (old window) misses")
	expect(preload("res://scripts/characters/viper_skill_ricochet_slash_runtime.gd").DOUBLE_TAP_MSEC == 180, "double tap window is 180ms")
	var alternating := fixture()
	tick(alternating, {"left_pressed": true}, 1000)
	tick(alternating, {}, 1050)
	tick(alternating, {"right_pressed": true}, 1150)
	expect(alternating.runtime.ricochet_slash_state.state == "idle", "leg1 A-D misses")
	expect(alternating.runtime.dual_glitch_cmd_buffer.size() == 2, "leg1 alternating clone buffer preserved")
	var both := fixture()
	tick(both, {"right_pressed": true}, 1000)
	tick(both, {}, 1050)
	tick(both, {"left_pressed": true, "right_pressed": true}, 1150)
	expect(both.runtime.ricochet_slash_state.state == "idle", "leg2 simultaneous keys discarded")
	var poor := fixture(89.0)
	start(poor)
	near(poor.special_gauge, 89.0, "leg10 insufficient gauge preserved")
	expect(poor.runtime.ricochet_slash_state.state == "idle", "leg10 insufficient gauge gate")
	var exact := fixture(90.0)
	start(exact)
	expect(exact.runtime.ricochet_slash_state.is_active(), "leg10 exact 90 gauge allowed")
	tick(exact, {}, 1296, 0.096)
	near(exact.special_gauge, 0.0, "leg10 exact gauge charged on spawn")
	near(exact.runtime.ricochet_slash_state.projectiles.size(), 1.0, "leg10 exact gauge fires")
	tick(f, {}, 1600, 0.304)
	tick(f, {"right_pressed": true}, 1700)
	tick(f, {}, 1750)
	tick(f, {"right_pressed": true}, 1900)
	expect(f.runtime.ricochet_slash_state.state == "idle", "leg10 cooldown blocks retrigger")


func _test_recoil_and_animation() -> void:
	for row in [[300.0, 1, 204.0], [300.0, -1, 396.0], [20.0, -1, 116.0], [600.0, 1, 504.0], [5.0, 1, 0.0]]:
		var f := fixture()
		f.player_pos = Vector2(row[0], 560.0)
		start(f, row[1])
		tick(f, {}, 1250, 0.05)
		var actor: Dictionary = f.runtime.get_actor_draw_context()
		near(actor.get("player_hit_frame", -1), 1.0, "leg15 slash frame")
		near(actor.get("player_hit_side", 0), row[1], "leg15 slash facing")
		near(actor.get("player_hit_lunge_x", -1), 0.0, "leg15 no visual-only lunge")
		# 참격은 발차기(기본 타격 시트)가 아니라 칼 휘두르기 시트로 그린다(2026-09-20).
		expect(str(actor.get("player_hit_variant", "")) == "viper_slash", "leg15 slash draws the sword-swing variant")
		for index in range(35):
			tick(f, {"left_pressed": true, "up_pressed": true, "down_pressed": true}, 1260 + index * 10, 0.01)
			near(f.player_pos.y, 560.0, "leg4 recoil preserves y")
		near(f.player_pos.x, row[2], "leg4 physical recoil", 1.0)
		var velocity: Vector2 = f.runtime.ricochet_slash_state.projectiles[0].vel
		near(velocity.x, row[1] * 21.36, "leg6 signed vx", 0.05)
		near(velocity.y, -17.92, "leg6 signed vy", 0.05)
		expect(f.runtime.ricochet_slash_state.state == "idle", "leg4 control restored at 0.4")
		expect(not f.runtime.ricochet_slash_state.get_actor_draw_context().has("player_hit_active"), "leg15 animation ended")
	var f := fixture()
	start(f)
	tick(f, {}, 1296, 0.096)
	var p: Dictionary = f.runtime.ricochet_slash_state.projectiles[0]
	near(p.pos.x, 429.5, "leg6 spawn x")
	near(p.pos.y, 695.0, "leg6 spawn y")
	near(p.vel.x, 21.36, "leg6 vx", 0.05)
	near(p.vel.y, -17.92, "leg6 vy", 0.05)
	tick(f, {}, 1500, 0.204)
	expect(f.runtime.ricochet_slash_state.is_active(), "leg15 0.3 swing still locked")
	expect(not f.runtime.ricochet_slash_state.get_actor_draw_context().has("player_hit_active"), "leg15 0.3 animation over")


func _test_input_discard() -> void:
	var f := fixture()
	start(f)
	for index in range(24):
		var keys := {"left_pressed": index % 2 == 0, "right_pressed": index % 2 != 0, "up_pressed": true, "down_pressed": true,
			"secondary_action_pressed": true, "secondary_action_just_pressed": true}
		var result := support.route_once(f, keys)
		expect(bool(result.get("handled", false)), "leg3 swing owns production entry")
		expect(not f.runtime.wall_leap_state.is_active(), "leg3 RMB cannot preempt swing")
		expect(not f.runtime.blade_motion_active and f.runtime.shadow_windup_frames == 0.0, "leg3 W/S cannot preempt")
	# End with buffered inputs in the tracker on the exact terminal frame.
	tick(f, {"left_pressed": true, "up_pressed": true, "down_pressed": true}, 1700, 0.02)
	expect(f.runtime.dual_glitch_cmd_buffer.is_empty() and f.runtime.chaos_cmd_buffer.is_empty(), "leg3 terminal command buffers empty")
	near(f.runtime.core_flip_left_press_frame, -999999, "leg3 terminal core input discarded")
	near(f.runtime.ignition_hold_start_msec, 0, "leg3 terminal W hold discarded")
	near(f.runtime.dive_hold_start_msec, 0, "leg3 terminal S hold discarded")
	support.route_once(f, {"left_pressed": true, "up_pressed": true, "down_pressed": true})
	expect(not f.runtime.blade_motion_active and not f.runtime.wall_leap_state.is_active() and f.runtime.dual_glitch_state == "idle", "leg3 no delayed skill on release frame")


func _test_airborne_controller() -> void:
	var f := fixture()
	var jet := Jetpack.new()
	jet.set_offset_y(-120.0)
	f.deps.viper_jetpack_state = jet
	f.deps.dash_state = Dash.new()
	f.player_pos = Vector2(300.0, 580.0)
	start(f)
	var player := Player.new()
	for frame in range(25):
		f.input.snapshot = {"up_pressed": true, "left_pressed": true}
		f.context.special_gauge = f.special_gauge
		var result: Dictionary = player.update(0.016, frame, f.player_pos, 4.0, f.context, f.deps)
		f.player_pos = result.player_pos
		f.special_gauge = result.get("special_gauge", f.special_gauge)
		near(f.player_pos.y, 580.0, "leg5 real controller altitude lock")
		near(jet.get_offset_y(), -120.0, "leg5 real jetpack offset lock")
	f.input.snapshot = {}
	var resumed: Dictionary = player.update(1.0 / 60.0, 26, f.player_pos, 0.0, f.context, f.deps)
	near(resumed.player_pos.y, 583.0, "leg5 natural fall resumes from held height")


func _test_projectiles() -> void:
	var f := fixture()
	start(f)
	tick(f, {}, 1296, 0.096)
	# Keep the production launch velocity so speed regressions also fail reflections.
	var p: Dictionary = f.runtime.ricochet_slash_state.projectiles[0]
	p.pos = Vector2(750.0, 900.0)
	fly(f)
	near(p.pos.x, 752.0, "leg7 first wall x")
	near(p.vel.x, -21.36, "leg7 first reflection", 0.05)
	near(p.vel.y, -17.92, "leg7 first reflection vy unchanged", 0.05)
	for index in range(35):
		fly(f)
	near(p.pos.x, 8.0, "leg7 second wall x")
	near(p.vel.x, 21.36, "leg7 second unlimited reflection", 0.05)
	near(p.vel.y, -17.92, "leg7 vy unchanged", 0.05)
	near(p.life_frames, 60.0, "leg7 one ball-pass tick per frame")
	p.pos.y = -41.0
	fly(f)
	expect(f.runtime.ricochet_slash_state.projectiles.is_empty(), "leg7 above ceiling removed")
	projectile(f, Vector2(300, 400), Vector2.ZERO)
	for index in range(95):
		fly(f)
	expect(f.runtime.ricochet_slash_state.projectiles.size() == 1, "leg7 alive at frame 95")
	fly(f)
	expect(f.runtime.ricochet_slash_state.projectiles.is_empty(), "leg7 life expires after 96 frames")
	var limited := fixture()
	projectile(limited, Vector2(10, 500), Vector2.ZERO)
	projectile(limited, Vector2(20, 500), Vector2.ZERO)
	start(limited)
	tick(limited, {}, 1296, 0.096)
	expect(limited.runtime.ricochet_slash_state.projectiles.size() == 2, "leg7 at most two projectiles")
	near(limited.runtime.ricochet_slash_state.projectiles[0].pos.x, 20.0, "leg7 removes oldest projectile")
	expect(limited.runtime.is_player_guard_available(), "leg5 paddle guard remains active during swing")


func _test_capsule_contacts() -> void:
	# RS11 ball centerline limits: -(88 + 52 + 14.3) .. +(64 + 52 + 14.3) = [-154.3, 130.3]; side 52 + 14.3 = 66.3.
	for facing in [-1.0, 1.0]:
		for entry in [[Vector2(-70, 20), true], [Vector2(-117, 0), true], [Vector2(63, 0), true], [Vector2(20, 0), true], [Vector2(-100, 0), true], [Vector2(30, 0), true], [Vector2(-154.2, 0), true], [Vector2(-154.4, 0), false], [Vector2(130.2, 0), true], [Vector2(130.4, 0), false], [Vector2(-40, 66.2), true], [Vector2(-40, 66.4), false], [Vector2(-128.4, 0), true], [Vector2(72.4, 0), true], [Vector2(-40, 40.4), true]]:
			var f := fixture(320.0)
			var direction := Vector2(facing, 0)
			var p := projectile(f, Vector2(380, 450), direction * 27.885)
			var offset: Vector2 = entry[0]
			var point: Vector2 = p.pos + direction * offset.x + direction.orthogonal() * offset.y
			fly(f, 0.0, {"ball_pos": point, "previous_ball_pos": point, "ball_vel": Vector2.ZERO})
			var captured: bool = f.deps.ball_intensity.hits.size() == 1
			expect(captured == bool(entry[1]), "leg6c capsule offset%s facing%.0f" % [offset, facing])
			if bool(entry[1]):
				expect(bool(p.get("carrying", false)), "leg6c every contact carries offset%s" % offset)
			if offset == Vector2(-70, 20):
				near(p.get("ball_contact_kind", 0), 1, "leg6c tail contact uses current capsule")
	print("RS11 ball capsule centerline [-154.3,130.3] (2x of RS8 [-128.3,72.3]); side 66.2=hit/66.4=miss; RS8 misses(-128.4,72.4,side40.4) now hit")
func _test_swept_capture() -> void:
	var f := fixture(320.0)
	var velocity := Vector2(21.36115, -17.92413)
	var direction := velocity.normalized()
	var p := projectile(f, Vector2(300, 600), velocity)
	# Ball starts 200 ahead (outside the 130.3 front reach) and crosses the whole blade in one 8-frame step.
	var previous_ball: Vector2 = p.pos + direction * 200.0
	var current_ball := previous_ball - direction * 26.0 * 8.0
	var scene := {"ball_active": true, "ball_pos": current_ball, "previous_ball_pos": previous_ball,
		"ball_vel": -direction * 26.0, "special_gauge": 320.0, "max_ball_speed": 26.0}
	expect(previous_ball.distance_to(p.pos + direction * 64.0) > 66.3, "leg6d previous ball starts outside the doubled front reach")
	ball_frame(f, scene, 8.0 / 60.0)
	near(f.deps.ball_intensity.hits.size(), 1, "leg6d crossing ball captured by production ball pass")
	expect(int(p.get("ball_contact_kind", 0)) >= 1, "leg6d capture kind recorded (%d)" % int(p.get("ball_contact_kind", 0)))
	expect(bool(p.get("carrying", false)) and bool(scene.get("skip_ball_motion_step", false)), "leg6d swept capture attaches and skips the ball step")
	near(scene.special_gauge, 350.0, "leg6d sweep commits one reward")
	print("RS11 sweep capture_frame=8 kind=%d" % int(p.get("ball_contact_kind", 0)))
	for explicit_previous in [false, true]:
		var old := fixture()
		var old_p := projectile(old, Vector2(300, 400), Vector2(27.885, 0))
		var context := {"ball_pos": Vector2(500, 400), "ball_vel": Vector2(200, 0)}
		if explicit_previous:
			context["previous_ball_pos"] = Vector2(500, 700)
		fly(old, 1.0, context)
		near(old_p.get("ball_contact_kind", 0), 0 if explicit_previous else 2, "leg6d previous snapshot overrides velocity fallback")
func _test_wall_sweep_segments() -> void:
	for facing in [-1.0, 1.0]:
		var f := fixture()
		# RS11 (공 캡슐 앞64·반지름66.3): 시작 x600/160, 공 (600,548)/(160,548) 이 분할 스윕 78 > 66.3 · 통짜 현 62.4 < 66.3.
		var p := projectile(f, Vector2(600 if facing > 0 else 160, 650), Vector2(21.36115 * facing, -17.92413))
		var previous_front: Vector2 = p.pos + p.vel.normalized() * 64.0
		var ball := Vector2(600 if facing > 0 else 160, 548)
		fly(f, 12.0, {"ball_pos": ball, "previous_ball_pos": ball, "ball_vel": Vector2.ZERO})
		near(p.pos.x, 752.0 if facing > 0 else 8.0, "leg6d wall sweep clamps before endpoint")
		near(f.deps.ball_intensity.hits.size(), 0, "leg6d split wall sweep rejects rotation chord")
		var current_front: Vector2 = p.pos + p.vel.normalized() * 64.0
		expect(f.runtime.ricochet_slash_state._segment_distance_squared(previous_front, current_front, ball, ball) < 66.3 * 66.3, "leg6d unsplit rotation chord would falsely capture")
	print("RS6 wall sweep mirrored split paths reject false rotation chord")


func _test_ball_hit() -> void:
	var f := fixture(320.0)
	start(f)
	tick(f, {}, 1296, 0.096)
	var p: Dictionary = f.runtime.ricochet_slash_state.projectiles[0]
	p.pos = Vector2(260, 700)
	# 보스를 멀리 두어 수명 만료 해제만 본다(보스 접촉 해제는 leg8d boss_overlap).
	f.context.boss_pos = Vector2(-2000.0, -2000.0)
	var scene := push_scene(f, p)
	prepare_push_physics(f)
	var life_at_capture: float = p.life_frames
	var frames := 0
	while bool(p.get("carrying", false)) or frames == 0:
		tick(f, {}, 1400 + frames * 16, 1.0 / 60.0)
		ball_frame(f, scene)
		frames += 1
		if not bool(p.get("carrying", false)):
			break
		check_carry(scene, p, "leg8a frame%d" % frames)
		if frames == 1:
			near(scene.player_collision_cooldown, 6.0, "leg8a capture collision cooldown")
			near(scene.ball_impact_boost, 1.0, "leg8a capture normalizes impact boost")
		near(f.runtime.get_blade_hit_speed_cap(), 30.0, "leg8g capture already opens cap")
		near(scene.ball_vel.length(), 27.885, "leg8a carried ball reports blade velocity", 0.01)
		near(scene.special_gauge, 260.0, "leg8a exactly one +30 reward after90 cost")
		near(f.deps.motion_stepper.calls, 0, "leg8a carried ball never runs its own step")
		if frames > 200:
			expect(false, "leg8a carry never released")
			break
	# 끝까지: 칼날이 필드를 떠날 때(천장, 약 41f)까지 붙어 있다가 칼날 속도로 놓인다(수명 96f 안).
	expect(frames >= 38 and frames <= int(life_at_capture) and (p.pos as Vector2).y < -40.0, "leg8a carry lasts until the blade leaves the field (%d frames, y=%.1f)" % [frames, (p.pos as Vector2).y])
	expect(not bool(p.get("carrying", true)), "leg8a field exit releases")
	near(scene.ball_vel.distance_to(p.vel.normalized() * 27.885), 0.0, "leg8a release launches at blade velocity", 0.01)
	expect(not bool(scene.get("skip_ball_motion_step", true)), "leg8a release clears skip")
	near(f.deps.motion_stepper.calls, 1, "leg8a release frame runs the normal step")
	expect(f.runtime.ricochet_slash_state.projectiles.is_empty(), "leg8a expired blade removed")
	near(f.deps.ball_intensity.hits.size(), 1, "leg8a intensity once during carry")
	expect(f.deps.ball_intensity.get_last_hit_by() == "player", "leg8a last hit player")
	near(f.owner.values.special_gauge, 320.0, "leg8a no owner.set mid-collision")
	SnapshotApplier.new().apply_snapshot(f.owner, scene)
	near(f.owner.values.special_gauge, 260.0, "leg8a final snapshot commits gauge")
	print("RS11 attach carry frames=%d release_speed=%.3f normal_steps=%d" % [frames, scene.ball_vel.length(), f.deps.motion_stepper.calls])
	_test_any_contact_carries()
	var wall_a := _wall_carry_trace()
	var wall_b := _wall_carry_trace()
	expect(wall_a == wall_b, "leg8c repeated wall input is deterministic")
	print("RS11 wall trace=%s deterministic=true" % str(wall_a))
	var capped := fixture(495.0)
	var capped_p := projectile(capped, Vector2(300, 500), Vector2(21.36115, -17.92413))
	var capped_scene := push_scene(capped, capped_p)
	ball_frame(capped, capped_scene)
	near(capped_scene.special_gauge, 500.0, "leg8g reward respects gauge maximum")
func prepare_push_physics(f: Dictionary) -> void:
	f.deps.motion_stepper = CountingStepper.new()
	f.deps.ball_physics = BallPhysics.new()
	f.deps.wall_bounce_controller = WallBounce.new()
	f.deps.audio = null
	f["motion_probe"] = RecordingMotion.new()
	f["ball_update"] = BallUpdate.new()
	f.ball_update.frame_motion_controller = f.motion_probe


func push_scene(f: Dictionary, p: Dictionary, tangent_offset: float = 0.0) -> Dictionary:
	var direction: Vector2 = p.vel.normalized()
	var along := 32.0 + sqrt(40.3 * 40.3 - tangent_offset * tangent_offset)
	return {"ball_active": true, "ball_pos": p.pos + direction * along + direction.orthogonal() * tangent_offset,
		"ball_vel": direction * 8.0 + direction.orthogonal() * signf(tangent_offset) * 8.0,
		"special_gauge": f.special_gauge, "max_ball_speed": 26.0}


func ball_frame(f: Dictionary, scene: Dictionary, delta: float = 1.0 / 60.0) -> void:
	if not f.has("ball_update"):
		prepare_push_physics(f)
	f.motion_probe.results.clear()
	var context: Dictionary = f.context.duplicate()
	context.merge(scene, true)
	var update: Dictionary = f.ball_update.update(delta, context, f.deps)
	expect(update.has("snapshot"), "leg8 production update returns snapshot")
	scene.merge(update.get("snapshot", {}), true)
	f.special_gauge = scene.special_gauge


func check_carry(scene: Dictionary, p: Dictionary, label: String) -> void:
	var direction: Vector2 = p.vel.normalized()
	var local: Vector2 = scene.ball_pos - p.pos
	var along := local.dot(direction)
	var across := local.dot(direction.orthogonal())
	expect(along >= -88.0 - 14.3 and along <= 64.0 + 14.3 + 0.01, label + " ball rides within the blade capsule (along %.1f)" % along)
	expect(absf(across) <= 66.3 + 0.01, label + " ball rides beside the blade axis (across %.1f)" % across)
	expect(bool(scene.get("skip_ball_motion_step", false)), label + " carried ball skips its own step")
	expect(bool(p.get("carrying", false)), label + " contact retained")
	expect(scene.ball_vel.distance_to(p.vel) <= 0.01, label + " carried velocity = blade velocity")
func _wall_carry_trace() -> Array:
	var f := fixture()
	var velocity := Vector2(21.36115, -17.92413)
	var p := projectile(f, Vector2(752.0 - velocity.x * 4.0, 600), velocity)
	var scene := push_scene(f, p)
	var trace: Array = []
	for frame in range(12):
		ball_frame(f, scene)
		expect(scene.ball_pos.x >= 14.299 and scene.ball_pos.x <= 745.701, "leg8c carried ball stays inside walls")
		expect(bool(p.get("carrying", false)), "leg8c wall reflection keeps the ball attached frame%d" % frame)
		trace.append([bool(p.get("carrying", false)), snappedf(scene.ball_pos.x, 0.001), signf(scene.ball_vel.x), signf(p.vel.x)])
	expect(trace[11][3] == -1.0 and trace[11][2] == -1.0, "leg8c after the wall both blade and ball travel inward")
	return trace


func _test_any_contact_carries() -> void:
	# 어느 면에 닿든(앞·옆·꼬리·75도 밖) 붙는다: RS-5~8 의 75도 이탈/옆면 flick 폐기.
	for facing in [-1.0, 1.0]:
		for angle in [0.0, 70.1, 75.1, 110.0, 180.0]:
			var f := fixture(320.0)
			var d := Vector2(facing, 0)
			var normal := d.rotated(deg_to_rad(angle))
			var p := projectile(f, Vector2(380, 400), d * 27.885)
			var point: Vector2 = p.pos + d * 32.0 + normal * 40.2
			fly(f, 0, {"ball_pos": point, "previous_ball_pos": point, "ball_vel": d * 8})
			expect(bool(p.get("carrying", false)), "leg8b angle %.1f contact carries" % angle)
			expect(not bool(p.get("released_frame", false)), "leg8b angle %.1f no flick release" % angle)
			var snapped := fly(f, 1, {"ball_pos": point, "previous_ball_pos": point, "ball_vel": d * 8})
			expect(bool(snapped.get("skip_ball_motion_step", false)) and bool(p.get("carrying", false)), "leg8b angle %.1f still attached next frame" % angle)
			var along: float = ((snapped.ball_pos as Vector2) - (p.pos as Vector2)).dot(d)
			expect(along > ((point - (p.pos as Vector2)).dot(d)) - 0.01 or angle < 1.0, "leg8b angle %.1f offset slides toward the tip" % angle)
	print("RS11 leg8b angles 0/70.1/75.1/110/180 all carry; no flick")
func _test_carry_release_boundaries() -> void:
	var velocity := Vector2(21.36115, -17.92413)
	for reason in ["boss_overlap", "boss_hit", "life", "ceiling", "inactive", "freeze"]:
		var f := fixture()
		var p := projectile(f, Vector2(300, 450), velocity)
		var scene := push_scene(f, p)
		ball_frame(f, scene)
		expect(bool(p.get("carrying", false)), "leg8d push begins " + reason)
		var original_pos: Vector2 = scene.ball_pos
		match reason:
			"boss_overlap": f.context.boss_pos = original_pos - Vector2(50, 20)
			"boss_hit": f.context.boss_pos = p.pos + p.vel - Vector2(50, 20)
			"life": p.life_frames = 1.0
			"ceiling": p.pos.y = -41.0
			"inactive": scene.ball_active = false
			"freeze": f.context.stopwatch_freeze_active = true
		# Inspect the actual motion result; the regular step may now move/hit.
		ball_frame(f, scene)
		expect(not f.runtime.ricochet_slash_state.has_carried_ball(), "leg8d forced release " + reason)
		expect(not f.motion_probe.results.is_empty(), "leg8d forced release result consumed " + reason)
		for result: Dictionary in f.motion_probe.results:
			expect(not result.has("ball_pos"), "leg8d forced release does not reposition " + reason)
			expect(not bool(result.get("skip_ball_motion_step", false)), "leg8d release hands the step back " + reason)
			near(result.get("ball_vel", Vector2.ZERO).distance_to(velocity), 0.0, "leg8d forced launch velocity " + reason)
		expect(f.runtime.consume_ricochet_slash_ball_release().is_empty(), "leg8d no delayed launch " + reason)
		if reason in ["boss_hit", "life", "ceiling", "inactive", "freeze"]:
			expect(f.runtime.ricochet_slash_state.projectiles.is_empty(), "leg8d removes projectile " + reason)
	var reset_fixture := fixture()
	var reset_p := projectile(reset_fixture, Vector2(300, 450), velocity)
	var reset_scene := push_scene(reset_fixture, reset_p)
	ball_frame(reset_fixture, reset_scene)
	reset_fixture.runtime.reset_round(reset_fixture.deps)
	reset_scene.merge(BallRound.new().build_reset_snapshot(760, 750), true)
	SnapshotApplier.new().apply_snapshot(reset_fixture.owner, reset_scene)
	expect(reset_fixture.runtime.ricochet_slash_state.projectiles.is_empty(), "leg8e round removes projectiles")
	expect(not reset_scene.skip_ball_motion_step and not reset_fixture.owner.values.skip_ball_motion_step, "leg8e round snapshot does not retain skip")
	near(reset_fixture.runtime.get_blade_hit_speed_cap(), 0.0, "leg8e round clears cap")
	expect(reset_fixture.runtime.consume_ricochet_slash_ball_release().is_empty(), "leg8e no stale launch")
	var multiple := fixture()
	var first := projectile(multiple, Vector2(300, 450), velocity)
	var multiple_scene := push_scene(multiple, first)
	ball_frame(multiple, multiple_scene)
	var second := projectile(multiple, first.pos, velocity)
	multiple.runtime.ricochet_slash_state.projectiles.reverse()
	ball_frame(multiple, multiple_scene)
	expect(bool(first.get("carrying", false)) and not bool(second.get("carrying", false)), "leg8f existing pusher wins at later array index")
	near(multiple.deps.ball_intensity.hits.size(), 1, "leg8f second blade cannot hit")
	var simultaneous := fixture()
	var a := projectile(simultaneous, Vector2(300, 450), velocity)
	var b := projectile(simultaneous, Vector2(300, 450), velocity)
	var simultaneous_scene := push_scene(simultaneous, a)
	ball_frame(simultaneous, simultaneous_scene)
	expect(bool(a.get("carrying", false)) != bool(b.get("carrying", false)), "leg8f only one simultaneous pusher")
	var foreign := fixture()
	var foreign_p := projectile(foreign, Vector2(300, 450), velocity)
	var foreign_scene := push_scene(foreign, foreign_p)
	foreign.runtime.chaos_state = "blackhole"
	foreign.runtime.chaos_target = Vector2(380, 300)
	ball_frame(foreign, foreign_scene)
	near(foreign.deps.ball_intensity.hits.size(), 0, "leg8h blackhole prevents capture")
	expect(not foreign.runtime.ricochet_slash_state.has_carried_ball(), "leg8h no competing pusher")
	expect(foreign.runtime.chaos_ball_motion_owned and foreign_scene.skip_ball_motion_step, "leg8h chaos keeps its hold")
	multiple.runtime.chaos_state = "blackhole"
	multiple.runtime.chaos_target = Vector2(380, 300)
	ball_frame(multiple, multiple_scene)
	expect(not multiple.runtime.ricochet_slash_state.has_carried_ball(), "leg8h chaos takeover cancels push")
	expect(multiple.runtime.consume_ricochet_slash_ball_release().is_empty(), "leg8h no delayed foreign velocity")


func _test_chaos_owned_projectiles() -> void:
	for ownership in ["blackhole", "owned", "pending"]:
		var f := fixture(320.0)
		var p := projectile(f, Vector2(744, 440), Vector2(27.885, 0))
		f.runtime.chaos_state = "blackhole" if ownership == "blackhole" else "idle"
		f.runtime.chaos_ball_motion_owned = ownership == "owned"
		f.runtime.chaos_release_pending = ownership == "pending"
		var context: Dictionary = f.context.duplicate()
		context.merge({"ball_pos": p.pos, "previous_ball_pos": p.pos, "ball_vel": Vector2(5, 7), "special_gauge": 320.0,
			"skip_ball_motion_step": true, "boss_pos": Vector2(805, 437), "boss_paddle_size": Vector2(6, 6)}, true)
		var result: Dictionary = f.runtime.apply_ricochet_slash_ball_motion(1.0, {}, context, f.deps)
		expect(not bool(p.get("carrying", false)), "leg8i no competing capture " + ownership)
		expect(not result.has("ball_vel") and not result.has("ball_pos"), "leg8i no ball overwrite " + ownership)
		near(result.get("special_gauge", 320.0), 320.0, "leg8i no reward " + ownership)
		near(f.deps.ball_intensity.hits.size(), 0, "leg8i no hit registration " + ownership)
		near(p.pos.x, 752.0, "leg8i moves to wall " + ownership)
		near(p.vel.x, -27.885, "leg8i wall reflection " + ownership)
		near(p.life_frames, 95.0, "leg8i lifetime ticks " + ownership)
		expect(bool(p.boss_hit) and f.status.calls.size() == 1, "leg8i boss capsule remains active " + ownership)
		if not f.status.calls.is_empty():
			near(f.status.calls[0].duration_frames, 27, "leg8i boss stun " + ownership)
			near(f.status.calls[0].data.knockback_vel, -25.2, "leg8i reflected boss knockback " + ownership)
		# A takeover ends a live push without queuing a competing release.
		p = projectile(f, Vector2(380, 440), Vector2(27.885, 0))
		p.merge({"carrying": true, "carry_along": 78.3, "carry_across": 0.0, "contact_active": true, "gauge_awarded": true}, true)
		context.boss_pos = Vector2(330, 25)
		result = f.runtime.apply_ricochet_slash_ball_motion(1.0, {}, context, f.deps)
		expect(not bool(p.carrying), "leg8i takeover ends existing push " + ownership)
		expect(not result.has("ball_vel") and not result.has("ball_pos"), "leg8i takeover preserves foreign velocity " + ownership)
		near(p.ball_hit_cooldown, 4, "leg8i takeover exit cooldown " + ownership)
		expect(f.runtime.consume_ricochet_slash_ball_release().is_empty(), "leg8i no deferred takeover launch " + ownership)
	print("RS7 leg8i blackhole/owned/pending: no capture or velocity writes; movement/reflection/boss27/kb25.2 retained")


func _test_side_flick() -> void:
	# RS11: 옆면 접촉도 붙는다. 들어오던 속도는 버려지고 칼날 속도로 실린다.
	for facing in [-1.0, 1.0]:
		for side in [-1.0, 1.0]:
			for speed in [0.0, 16.0, 40.0]:
				var f := fixture(320.0)
				var d := Vector2(facing, 0)
				var n: Vector2 = d.orthogonal() * side
				var p := projectile(f, Vector2(380, 440), d * 27.885)
				var contact: Vector2 = p.pos - d * 40.0 + n * 60.0
				var scene := {"ball_active": true, "ball_pos": contact, "previous_ball_pos": contact,
					"ball_vel": -d * speed, "special_gauge": 320.0, "max_ball_speed": 26.0}
				ball_frame(f, scene)
				expect(bool(p.get("carrying", false)), "leg8j side contact carries")
				expect(bool(scene.get("skip_ball_motion_step", false)), "leg8j carried ball skips physics step")
				near(scene.ball_vel.distance_to(p.vel), 0.0, "leg8j carried velocity = blade velocity")
				near(scene.special_gauge, 350, "leg8j one gauge reward")
				near(f.deps.ball_intensity.hits.size(), 1, "leg8j one player hit")
				near(p.ball_hit_cooldown, 12, "leg8j capture cooldown retained")
				near(f.runtime.get_blade_hit_speed_cap(), 30, "leg8j cap activated")
				near(f.deps.motion_stepper.calls, 0, "leg8j no normal step while carried")
				var across_first: float = ((scene.ball_pos as Vector2) - (p.pos as Vector2)).dot(d.orthogonal())
				for index in range(6):
					ball_frame(f, scene)
				var across_later: float = ((scene.ball_pos as Vector2) - (p.pos as Vector2)).dot(d.orthogonal())
				expect(absf(across_later) < absf(across_first), "leg8j side offset slides toward the axis (%.1f -> %.1f)" % [across_first, across_later])
				near(scene.special_gauge, 350, "leg8j same blade never awards twice")
	print("RS11 leg8j side contact carries at blade velocity; offset slides to the axis")
func _test_boss_hit() -> void:
	for direction in [-1, 1]:
		var f := fixture()
		var audio := BossHitAudio.new()
		f.deps.audio = audio
		var status := Status.new()
		f.deps.status_effect_state = status
		var p := projectile(f, Vector2(350, 40), Vector2(direction * 21.36, -17.92))
		near(audio.boss_hits, 0, "leg9 no hit sound before contact")
		fly(f)
		near(audio.boss_hits, 1, "leg9 boss contact frame plays once")
		expect(bool(p.boss_hit), "leg9 audio frame commits boss latch")
		expect(f.runtime.ricochet_slash_state.projectiles.is_empty(), "leg9 projectile consumed on boss")
		var stun: Dictionary = status.get_status("boss", "stun")
		near(stun.get("remaining_frames", stun.get("duration_frames", -1)), 27.0, "leg9 stun duration")
		var data: Dictionary = stun
		near(data.get("knockback_vel", 0), direction * 25.2, "leg9 signed status knockback")
		near(data.get("knockback_frames", 0), 18.0, "leg9 knockback duration unchanged")
		near(data.get("knockback_decay_per_frame", 0), 0.92, "leg9 knockback decay unchanged")
		near(data.get("knockback_stop_threshold", 0), 0.3, "leg9 knockback threshold unchanged")
		fly(f)
		near(f.feedback.shakes.size(), 1, "leg9 no duplicate boss feedback")
		near(audio.boss_hits, 1, "leg9 next frame adds no sound")
		# Re-enter the same contact with the same projectile's committed latch.
		p.pos = Vector2(350, 40)
		p.life_frames = 96.0
		f.runtime.ricochet_slash_state.projectiles.append(p)
		fly(f)
		near(audio.boss_hits, 1, "leg9 same projectile recontact adds no sound")
		projectile(f, Vector2(350, 40), Vector2(direction * 21.36, -17.92))
		fly(f)
		near(audio.boss_hits, 2, "leg9 another projectile gets its own hit sound")
		near(audio.slash_count + audio.blast_count, 0, "leg9 hit does not replay launch or blast")
	var ball := fixture()
	var ball_audio := BossHitAudio.new()
	ball.deps.audio = ball_audio
	start(ball)
	tick(ball, {}, 1296, 0.096)
	near(ball_audio.slash_count, 1, "leg9 launch retains original slash sound")
	near(ball_audio.boss_hits, 0, "leg9 launch has no boss sound")
	var ball_p: Dictionary = ball.runtime.ricochet_slash_state.projectiles[0]
	ball_p.pos = Vector2(260, 700)
	var scene := push_scene(ball, ball_p)
	prepare_push_physics(ball)
	ball.deps.audio = ball_audio
	ball_frame(ball, scene)
	expect(bool(ball_p.gauge_awarded), "leg9 ball-only fixture actually hits ball")
	near(ball_audio.boss_hits, 0, "leg9 ball hit frame has no boss sound")
	ball.runtime.ricochet_slash_state.projectiles.clear()
	projectile(ball, Vector2(733, 450), Vector2(27.885, 0))
	fly(ball)
	near(ball_audio.boss_hits, 0, "leg9 reflection has no boss sound")
	var wall := fixture()
	var wall_audio := BossHitAudio.new()
	wall.deps.audio = wall_audio
	support.enter(wall)
	support.advance_to_infiltrating(wall)
	support.advance_frames(wall, 16)
	support.route_once(wall, {"secondary_action_pressed": true, "secondary_action_just_pressed": true})
	support.advance_frames(wall, 70)
	near(wall_audio.blast_count, 1, "leg9 Wall Leap retains original grenade explosion")
	near(wall_audio.boss_hits, 0, "leg9 Wall Leap does not use ricochet hit sound")
	print("RS10 leg9 boss=1 next=0 recontact=0 next_projectile=1 launch=0 ball=0 reflection=0 wall_leap=0")


func _test_production_boss_hit_audio() -> void:
	var audio := GameAudio.new()
	var spec: Dictionary = audio.viper_skill_audio.get_spec("ricochet_boss_hit")
	var path := str(spec.get("path", ""))
	expect(path == "res://assets/sounds/viper_ricochet_boss_hit.wav", "leg9 production hit path")
	expect(audio._get_audio_setup_stream_paths(1).count(path) == 1, "leg9 hit prewarmed once in production step1")
	var player: AudioStreamPlayer = audio.player_factory.create(root, str(spec.get("player_name", "")), path, float(spec.get("gain_db", 0.0)))
	audio.viper_ricochet_boss_hit_sfx = player
	expect(audio._get_sfx_players().has(player), "leg9 hit participates in SFX bus routing")
	near(player.volume_db, -1.5, "leg9 measured hit gain")
	var stream := player.stream as AudioStreamWAV
	expect(stream != null, "leg9 production factory loads real hit stream")
	if stream != null:
		expect(stream.mix_rate == 44100 and stream.stereo, "leg9 imported 44100 stereo")
		expect(stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, "leg9 hit stream is one-shot")
		expect(stream.get_length() > 0.0 and stream.get_length() <= 0.62, "leg9 imported hit length <=0.62s")
	var bytes := FileAccess.get_file_as_bytes(path)
	expect(bytes.size() >= 44, "leg9 WAV header exists")
	if bytes.size() >= 44:
		expect(bytes.slice(0, 4).get_string_from_ascii() == "RIFF" and bytes.slice(8, 12).get_string_from_ascii() == "WAVE", "leg9 RIFF WAVE container")
		expect(bytes.decode_u32(4) == bytes.size() - 8, "leg9 RIFF declared size matches")
		expect(bytes.slice(12, 16).get_string_from_ascii() == "fmt " and bytes.decode_u32(16) == 16, "leg9 canonical PCM format chunk")
		expect(bytes.decode_u16(20) == 1 and bytes.decode_u16(22) == 2 and bytes.decode_u32(24) == 44100 and bytes.decode_u16(34) == 16, "leg9 PCM16 44100 2ch source")
		expect(bytes.slice(36, 40).get_string_from_ascii() == "data" and bytes.decode_u32(40) == bytes.size() - 44, "leg9 no metadata or trailing chunks")
	# Exercise the real frame owner -> hit latch -> facade -> player, muted for QA.
	player.volume_db = -80.0
	for index in range(8):
		var f := fixture()
		f.deps.audio = audio
		projectile(f, Vector2(350, 40), Vector2(21.36, -17.92))
		seed(10310 + index)
		var expected := randi()
		seed(10310 + index)
		fly(f)
		expect(randi() == expected, "leg9 production hit preserves global RNG")
		expect(player.playing, "leg9 production contact plays real stream")
		expect(player.pitch_scale >= 0.97 and player.pitch_scale <= 1.03, "leg9 production hit pitch bounds")
		player.stop()
	if DisplayServer.get_name() != "headless" and stream != null:
		var finished := [false]
		player.finished.connect(func() -> void: finished[0] = true, CONNECT_ONE_SHOT)
		audio.play_viper_ricochet_boss_hit()
		var deadline := Time.get_ticks_msec() + 2000
		while not bool(finished[0]) and Time.get_ticks_msec() < deadline:
			await process_frame
		expect(bool(finished[0]) and not player.playing, "leg9 hit finishes naturally")
		print("RS10_AUDIO natural_finish=%s" % str(finished[0]))
	player.stop()
	audio.viper_ricochet_boss_hit_sfx = null
	player.stream = null
	player.free()
	audio = null
	await process_frame


func _test_boss_capsule() -> void:
	for facing in [-1.0, 1.0]:
		for entry in [[Vector2(-60, 0), true], [Vector2(-100, 0), true], [Vector2(-106, 0), true], [Vector2(45, 19), true], [Vector2(41, 15), true], [Vector2(-116.9, 0), true], [Vector2(-117.1, 0), false], [Vector2(60.9, 0), true], [Vector2(61.1, 0), false], [Vector2(54, 22), false], [Vector2(52, 20), true]]:
			var f := fixture()
			f.deps.status_effect_state = Status.new()
			var direction := Vector2(facing, 0)
			var p := projectile(f, Vector2(380, 450), direction * 27.885)
			var offset: Vector2 = entry[0]
			var center: Vector2 = p.pos + direction * offset.x + direction.orthogonal() * offset.y
			f.context.boss_pos = center - Vector2(3, 3)
			f.context.boss_paddle_size = Vector2(6, 6)
			fly(f, 0.0)
			expect(bool(p.boss_hit) == bool(entry[1]), "leg9b capsule rect offset%s facing%.0f" % [offset, facing])
			if bool(entry[1]):
				var status: Dictionary = f.deps.status_effect_state.get_status("boss", "stun")
				near(status.get("remaining_frames", -1), 27.0, "leg9b tail stun27")
				near(status.get("knockback_vel", 0), facing * 25.2, "leg9b tail signed knockback25.2")
	var swept := fixture()
	swept.deps.status_effect_state = Status.new()
	var swept_p := projectile(swept, Vector2(300, 450), Vector2(27.885, 0))
	swept.context.boss_pos = Vector2(423, 447)
	swept.context.boss_paddle_size = Vector2(6, 6)
	fly(swept, 10.0)
	expect(bool(swept_p.boss_hit), "leg9b boss between disjoint endpoint capsules hit by sweep")
	print("RS8 boss capsule rect6 centerline [-117,61]; old misses(-106,0)/(45,19)=hit; rounded corner (54,22)=miss/(52,20)=hit; swept gap sealed")


func _test_gates_and_reset() -> void:
	for gauge in [89.0, 90.0]:
		var boundary := fixture(gauge)
		start(boundary)
		expect(boundary.runtime.ricochet_slash_state.is_active() == (gauge == 90.0), "leg12 gauge boundary %.0f" % gauge)
		tick(boundary, {}, 1296, 0.096)
		near(boundary.special_gauge, 89.0 if gauge == 89.0 else 0.0, "leg12 boundary charge %.0f" % gauge)
		near(boundary.runtime.ricochet_slash_state.projectiles.size(), 0.0 if gauge == 89.0 else 1.0, "leg12 boundary spawn %.0f" % gauge)
	for gate in ["dash", "lock", "serve", "wall", "blade", "inactive", "vision"]:
		var f := fixture()
		match gate:
			"dash": f.dash.active = true
			"lock": f.power.active = true
			"serve": f.round.waiting = true
			"wall": f.runtime.wall_leap_state.state = "infiltrating"
			"blade": f.runtime.blade_motion_active = true
			"inactive": f.context.ball_active = false
			"vision":
				tick(f, {"right_pressed": true, "vision_input_exclusive": true}, 1000)
				tick(f, {}, 1050)
				tick(f, {"right_pressed": true, "vision_input_exclusive": true}, 1150)
		if gate != "vision":
			start(f)
		expect(f.runtime.ricochet_slash_state.state == "idle", "leg12 blocked: " + gate)
		near(f.special_gauge, 500.0, "leg12 no cost: " + gate)
		f.dash.active = false
		f.dash.recovering = false
		f.power.active = false
		f.round.waiting = false
		f.context.ball_active = true
		f.runtime.blade_motion_active = false
		f.runtime.wall_leap_state.reset()
		f.runtime.ricochet_slash_state.reset()
		tick(f, {}, 900)
		start(f)
		expect(f.runtime.ricochet_slash_state.is_active(), "leg12 opposite enabled: " + gate)
		tick(f, {}, 1296, 0.096)
		f.runtime.reset_round(f.deps)
		expect(f.runtime.ricochet_slash_state.projectiles.is_empty(), "leg11 round clears projectiles")
		expect(f.runtime.ricochet_slash_state.state == "idle", "leg11 round clears swing")
		expect(not f.runtime.ricochet_slash_state.get_actor_draw_context().has("player_hit_active"), "leg11 round clears actor")


func _test_relaxed_gates() -> void:
	var recovering := fixture()
	var dash := RecoveryDash.new()
	dash.motion_state.dash_stun_timer = 30.0
	dash.motion_state.dash_recovery_total_frames = 42.0
	var audio := RecoveryAudio.new()
	recovering.deps.dash_state = dash
	recovering.deps.audio = audio
	tick(recovering, {"right_pressed": true}, 1000)
	near(dash.clears, 0, "leg12 single tap keeps recovery")
	tick(recovering, {}, 1050)
	tick(recovering, {"right_pressed": true}, 1150)
	expect(recovering.runtime.ricochet_slash_state.is_active(), "leg12 recovery allows activation")
	near(dash.clears, 1, "leg12 recovery cleared once")
	near(audio.stops, 1, "leg12 recovery audio stopped once")
	expect(not dash.is_recovering(), "leg12 real dash recovery ended")
	tick(recovering, {}, 1296, 0.096)
	near(dash.clears, 1, "leg12 swing does not repeat recovery cleanup")
	for chaos in ["blackhole", "startup", "flying", "impact"]:
		var f := fixture()
		f.runtime.chaos_state = chaos
		start(f)
		expect(f.runtime.ricochet_slash_state.is_active() == (chaos == "blackhole"), "leg12 chaos gate " + chaos)
		near(f.special_gauge, 500, "leg12 chaos gate no premature charge " + chaos)
		if chaos == "blackhole":
			tick(f, {}, 1296, 0.096)
			near(f.runtime.ricochet_slash_state.projectiles.size(), 1, "leg12 blackhole still spawns blade")
			near(f.special_gauge, 410, "leg12 blackhole charges normal cost")
	for gate in ["windup", "core", "marshal", "phase0", "phase1"]:
		var f := fixture()
		match gate:
			"windup": f.runtime.shadow_windup_frames = 5.0
			"core": f.runtime.core_flip_attack_active = true
			"marshal": f.runtime.marshal_active = true
			_:
				f.runtime.blade_motion_active = true
				f.runtime.blade_motion_phase = 0 if gate == "phase0" else 1
		start(f)
		expect(not f.runtime.ricochet_slash_state.is_active(), "leg12 prefire/other attack stays blocked " + gate)
	for dark in [false, true]:
		var f := fixture()
		f.runtime.blade_motion_active = true
		f.runtime.blade_motion_phase = 2
		f.runtime.blade_dark_mode = dark
		f.runtime.blade_motion_pos = Vector2(300, 580)
		f.runtime.blade_phase2_base_y = 580.0
		f.runtime.blade_projectile_active = true
		f.runtime.blade_projectile_pos = Vector2(430, 250)
		f.runtime.blade_air_combo_window = true
		f.runtime.blade_air_fire_frames = 14.0
		f.runtime.blade_dark_combo_window = true
		f.runtime.blade_dark_fire_frames = 19.0
		var jet := Jetpack.new()
		jet.set_offset_y(-120)
		f.deps.viper_jetpack_state = jet
		f.deps.dash_state = Dash.new()
		f.player_pos = Vector2(300, 580)
		start(f)
		expect(f.runtime.ricochet_slash_state.is_active(), "leg12 phase2 allows activation dark=%s" % dark)
		expect(not f.runtime.blade_motion_active, "leg12 ends descending body only")
		expect(f.runtime.blade_projectile_active and f.runtime.blade_projectile_pos == Vector2(430, 250), "leg12 flying blade preserved")
		expect(f.runtime.blade_air_combo_window and f.runtime.blade_dark_combo_window, "leg12 both followup windows preserved")
		near(f.runtime.blade_air_fire_frames, 14, "leg12 air followup timer preserved")
		near(f.runtime.blade_dark_fire_frames, 19, "leg12 dark followup timer preserved")
		var player := Player.new()
		for frame in range(25):
			f.context.special_gauge = f.special_gauge
			var result: Dictionary = player.update(0.016, frame, f.player_pos, 0, f.context, f.deps)
			f.player_pos = result.player_pos
			f.special_gauge = result.get("special_gauge", f.special_gauge)
			near(f.player_pos.y, 580, "leg12 handoff holds altitude for full swing")
		var resumed: Dictionary = player.update(1.0 / 60.0, 26, f.player_pos, 0, f.context, f.deps)
		near(resumed.player_pos.y, 583, "leg12 handoff resumes jetpack fall")
	var flying := fixture()
	flying.runtime.blade_projectile_active = true
	start(flying)
	expect(flying.runtime.ricochet_slash_state.is_active() and flying.runtime.blade_projectile_active, "leg12 projectile-only gate allowed")
	print("RS7 leg12 recovery cleanup=1 blackhole=allowed startup/flying/impact=blocked phase2/projectile=allowed phase0/1=blocked; combo windows and altitude handoff preserved")


func _test_blackhole_player_ball_passes() -> void:
	var f := fixture()
	f.deps.dash_state = Dash.new()
	f.deps.viper_jetpack_state = Jetpack.new()
	f.runtime.chaos_state = "blackhole"
	f.runtime.chaos_phase_frames = 20.0
	f.runtime.chaos_target = Vector2(380, 330)
	var scene := {"ball_active": true, "ball_pos": Vector2(380, 330), "ball_vel": Vector2(0, 7), "special_gauge": 500.0}
	var player := Player.new()
	for keys in [{}, {"right_pressed": true}, {}, {"right_pressed": true}]:
		f.input.snapshot = keys
		f.context.special_gauge = f.special_gauge
		var result: Dictionary = player.update(0, 0, f.player_pos, 0, f.context, f.deps)
		f.player_pos = result.get("player_pos", f.player_pos)
		ball_frame(f, scene, 0)
	expect(f.runtime.ricochet_slash_state.is_active(), "leg12 blackhole player-ball passes retain double tap")
	for frame in range(10):
		f.input.snapshot = {}
		f.context.special_gauge = f.special_gauge
		var result: Dictionary = player.update(1.0 / 60.0, frame, f.player_pos, 0, f.context, f.deps)
		f.player_pos = result.get("player_pos", f.player_pos)
		scene.special_gauge = result.get("special_gauge", f.special_gauge)
		ball_frame(f, scene)
		expect(f.runtime.ricochet_slash_state.is_active(), "leg12 Chaos skip observation preserves swing")
		expect(f.runtime.chaos_ball_motion_owned and scene.skip_ball_motion_step, "leg8i actual Chaos lane still owns skip")
	near(f.runtime.ricochet_slash_state.projectiles.size(), 1, "leg12 actual blackhole launch")
	near(scene.special_gauge, 410, "leg12 actual blackhole normal cost and no capture reward")
	near(f.deps.ball_intensity.hits.size(), 0, "leg8i actual blackhole no ricochet hit")
	for boundary in ["waiting_for_serve", "stopwatch_freeze_active", "perk_resume_freeze_active"]:
		var blocked := {"ball_active": true, "skip_ball_motion_step": true}
		blocked[boundary] = true
		expect(f.runtime.ricochet_slash_state.is_ball_unavailable(f.runtime, blocked, f.deps), "leg12 Chaos exception preserves boundary " + boundary)
	expect(f.runtime.ricochet_slash_state.is_ball_unavailable(f.runtime, {"ball_active": false, "skip_ball_motion_step": true}, f.deps), "leg12 Chaos exception preserves inactive ball")
	f.runtime.chaos_state = "idle"
	f.runtime.chaos_ball_motion_owned = false
	f.runtime.chaos_release_pending = false
	expect(f.runtime.ricochet_slash_state.is_ball_unavailable(f.runtime, {"skip_ball_motion_step": true}, f.deps), "leg12 non-Chaos skip remains unavailable")
	print("RS7 leg12 actual Player->BallUpdate passes: blackhole launch survives shared skip; serve/freeze/inactive/foreign skip blocked")


func _test_catalog_and_rng() -> void:
	near(Config.SKILL_COSTS.ricochet_slash, 90, "catalog cost")
	near(Config.COOLDOWN_SECONDS.ricochet_slash, 7, "catalog cooldown")
	near(Config.SKILL_DATA.ricochet_slash.cost, 90, "catalog display cost")
	near(Config.SKILL_DATA.ricochet_slash.cooldown, 7, "catalog display cooldown")
	expect(Catalog.VIPER_PERKS.unlock_ricochet_slash.unlocks_skill == "ricochet_slash", "manual unlock target")
	expect(Preview.new().get_effect_preview_family("ricochet_slash") == "viper", "preview dispatch")
	var font: Font = load("res://assets/fonts/NanumSquareB.ttf")
	var lines: Array = Tooltip.new()._wrap_text(Config.SKILL_DATA.ricochet_slash.description, font, 12, 276.0, 100)
	expect(lines.size() <= int(Config.SKILL_DATA.ricochet_slash.description_max_lines), "leg13 uncapped actual 300px wrap fits budget")
	var config := Config.new()
	config.equipped_skills = ["ricochet_slash"]
	var restored := Config.new()
	restored.apply_save_snapshot(config.get_save_snapshot())
	expect(restored.is_skill_equipped("ricochet_slash"), "save load preserves equipped new skill")
	seed(34112)
	var expected := randi()
	seed(34112)
	var f := fixture()
	start(f)
	tick(f, {}, 1296, 0.096)
	projectile(f, Vector2(750, 900), Vector2(19.42, -16.29))
	fly(f)
	projectile(f, Vector2(350, 40), Vector2(19.42, -16.29))
	fly(f)
	projectile(f, Vector2(100,307), Vector2(0,-7))
	fly(f)
	expect(randi() == expected, "leg14 gameplay RNG unchanged")
	for boundary in ["ball_active", "waiting_for_serve", "skip_ball_motion_step"]:
		var cancelled := fixture()
		projectile(cancelled, Vector2(300,400), Vector2(19.42,-16.29))
		var context: Dictionary = cancelled.context.duplicate()
		context[boundary] = boundary != "ball_active"
		cancelled.runtime.observe_wall_leap_ball_availability(context, cancelled.deps)
		expect(cancelled.runtime.ricochet_slash_state.projectiles.is_empty(), "leg11 early-return cleanup " + boundary)


func _test_promoted_icons() -> void:
	var orb_path: String = IconPaths.VIPER_SKILL_ICON_PATHS.ricochet_slash
	expect(orb_path == IconRenderer.SKILL_ICON_PATHS.ricochet_slash, "leg16 orb registries agree")
	expect(IconRenderer.UNLOCK_ALIASES.unlock_ricochet_slash == "ricochet_slash", "leg16 manual unlock alias")
	for path in [orb_path, str(IconRenderer.MANUAL_ICON_PATHS.unlock_ricochet_slash)]:
		expect(FileAccess.file_exists(path), "leg16 registered icon exists: " + path)
		var texture: Texture2D = ProjectResourceLoader.load_texture(path)
		expect(texture != null, "leg16 production loader returns icon: " + path)
		if texture != null:
			expect(texture.get_size() == Vector2(256, 256), "leg16 icon size is 256x256: " + path)
			print("RS1 leg16 loaded=%s size=%s" % [path, texture.get_size()])
	var renderer := IconRenderer.new()
	for skill_id in ["ricochet_slash", "unlock_ricochet_slash"]:
		expect(renderer.has_icon(skill_id), "leg16 production icon cache loads: " + skill_id)


func _test_production_audio_rng() -> void:
	var audio := GameAudio.new()
	var stream_count := 0
	var unique_streams: Dictionary = {}
	for step in range(6):
		var paths: Array[String] = audio._get_audio_setup_stream_paths(step)
		stream_count += paths.size()
		for path in paths:
			unique_streams[path] = true
	# RS-10: 검기파 보스 적중 SFX +1. cf9c53410의 노드/불씨 2종을 포함한 227 -> 228.
	# 2026-09-27 무공 강화 연출 효과음 5종(합성 큐 1 + 증가분 띵 4, UI 피드백 step 0): 228 -> 233.
	# 같은 날 합성 큐를 사용자 지정 구매음·등장음 2종으로 바꿔 233 -> 234.
	print("RS1 audio setup entries=%d unique_streams=%d budget=234" % [stream_count, unique_streams.size()])
	expect(unique_streams.size() <= 234, "leg14 unique sound budget 234")
	expect(unique_streams.size() == 234, "leg14 exact unique streams 234 (228 + six upgrade presentation cues)")
	var player := AudioStreamPlayer.new()
	player.stream = load("res://assets/sounds/venomattack.wav")
	player.volume_db = -80.0
	root.add_child(player)
	audio.viper_venom_attack_sfx = player
	expect(player.stream != null, "leg14 production slash stream loaded")
	for index in range(8):
		seed(8310 + index)
		var expected := randi()
		seed(8310 + index)
		audio.play_viper_venom_attack()
		expect(randi() == expected, "leg14 production slash audio preserves global RNG")
		expect(player.playing, "leg14 production slash audio plays")
		expect(player.pitch_scale >= 0.98 and player.pitch_scale <= 1.02, "leg14 production pitch bounds")
		player.stop()
	audio.viper_venom_attack_sfx = null
	audio = null
	player.stream = null
	player.free()
	await process_frame

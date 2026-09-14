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
	_test_boss_hit()
	_test_boss_capsule()
	_test_gates_and_reset()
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


func start(f: Dictionary, direction: int = 1, gap: int = 200) -> Dictionary:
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
	var alternating := fixture()
	tick(alternating, {"left_pressed": true}, 1000)
	tick(alternating, {}, 1050)
	tick(alternating, {"right_pressed": true}, 1200)
	expect(alternating.runtime.ricochet_slash_state.state == "idle", "leg1 A-D misses")
	expect(alternating.runtime.dual_glitch_cmd_buffer.size() == 2, "leg1 alternating clone buffer preserved")
	var both := fixture()
	tick(both, {"right_pressed": true}, 1000)
	tick(both, {}, 1050)
	tick(both, {"left_pressed": true, "right_pressed": true}, 1200)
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
	# Capsule end caps include the radius, so -100/+30 are hits, not misses.
	for facing in [-1.0, 1.0]:
		for entry in [[Vector2(-70, 20), true], [Vector2(-117, 0), false], [Vector2(63, 0), false], [Vector2(20, 0), true], [Vector2(-100, 0), true], [Vector2(30, 0), true]]:
			var f := fixture(320.0)
			var direction := Vector2(facing, 0)
			var p := projectile(f, Vector2(380, 450), direction * 27.885)
			var offset: Vector2 = entry[0]
			var point: Vector2 = p.pos + direction * offset.x + direction.orthogonal() * offset.y
			fly(f, 0.0, {"ball_pos": point, "previous_ball_pos": point, "ball_vel": Vector2.ZERO})
			var captured: bool = f.deps.ball_intensity.hits.size() == 1
			expect(captured == bool(entry[1]), "leg6c capsule offset%s facing%.0f" % [offset, facing])
			if offset == Vector2(-70, 20):
				near(p.get("ball_contact_kind", 0), 1, "leg6c tail contact uses current capsule")
				expect(not bool(p.get("carrying", false)), "leg6c side normal exits70-degree front immediately")
	print("RS6 capsule tail(-70,20)=hit front20=hit rounded_ends(-100,30)=hit outside(-117,63)=miss")


func _test_swept_capture() -> void:
	var f := fixture(320.0)
	var velocity := Vector2(21.36115, -17.92413)
	var direction := velocity.normalized()
	var p := projectile(f, Vector2(300, 600), velocity)
	var previous_ball: Vector2 = p.pos + direction * 70.0
	var current_ball := previous_ball - direction * 26.0 * 4.0
	var scene := {"ball_active": true, "ball_pos": current_ball, "previous_ball_pos": previous_ball,
		"ball_vel": -direction * 26.0, "special_gauge": 320.0, "max_ball_speed": 26.0}
	# At one frame, 53.885 relative travel is smaller than the old 56.6 diameter.
	# Four-frame delta misses both endpoint tests; only sweep(c) hits.
	expect(current_ball.distance_to(p.pos + velocity * 4.0) > 28.3, "leg6d legacy current circle misses")
	expect(previous_ball.distance_to(p.pos) > 28.3, "leg6d legacy previous circle misses")
	ball_frame(f, scene, 4.0 / 60.0)
	near(f.deps.ball_intensity.hits.size(), 1, "leg6d tunneling captured by production ball pass")
	near(p.get("ball_contact_kind", 0), 3, "leg6d only front sweep(c) captures")
	near(scene.special_gauge, 350.0, "leg6d sweep commits one reward")
	print("RS6 sweep capture_frame=4 update=1 fps_scale=4 kind=%d legacy_current_distance=%.3f legacy_previous_distance=70" % [p.get("ball_contact_kind", 0), current_ball.distance_to(p.pos)])
	for explicit_previous in [false, true]:
		var old := fixture()
		var old_p := projectile(old, Vector2(300, 400), Vector2(27.885, 0))
		var context := {"ball_pos": Vector2(500, 400), "ball_vel": Vector2(200, 0)}
		if explicit_previous:
			context["previous_ball_pos"] = Vector2(100, 700)
		fly(old, 1.0, context)
		near(old_p.get("ball_contact_kind", 0), 0 if explicit_previous else 2, "leg6d previous snapshot overrides velocity fallback")


func _test_wall_sweep_segments() -> void:
	for facing in [-1.0, 1.0]:
		var f := fixture()
		var p := projectile(f, Vector2(700 if facing > 0 else 60, 650), Vector2(21.36115 * facing, -17.92413))
		var previous_front: Vector2 = p.pos + p.vel.normalized() * 26.0
		var ball := Vector2(690 if facing > 0 else 70, 580)
		fly(f, 12.0, {"ball_pos": ball, "previous_ball_pos": ball, "ball_vel": Vector2.ZERO})
		near(p.pos.x, 752.0 if facing > 0 else 8.0, "leg6d wall sweep clamps before endpoint")
		near(f.deps.ball_intensity.hits.size(), 0, "leg6d split wall sweep rejects rotation chord")
		var current_front: Vector2 = p.pos + p.vel.normalized() * 26.0
		expect(f.runtime.ricochet_slash_state._segment_distance_squared(previous_front, current_front, ball, ball) < 36.3 * 36.3, "leg6d unsplit rotation chord would falsely capture")
	print("RS6 wall sweep mirrored split paths reject false rotation chord")


func _test_ball_hit() -> void:
	var f := fixture(320.0)
	start(f)
	tick(f, {}, 1296, 0.096)
	var p: Dictionary = f.runtime.ricochet_slash_state.projectiles[0]
	p.pos = Vector2(260, 700)
	var scene := push_scene(f, p)
	prepare_push_physics(f)
	for frame in range(18):
		var remaining: float = p.get("carry_frames_left", 18.0)
		tick(f, {}, 1400 + frame * 16, 1.0 / 60.0)
		near(p.get("carry_frames_left", 18.0), remaining, "leg8a no player-pass timer tick")
		ball_frame(f, scene)
		check_front_push(scene, p, "leg8a post-step frame%d" % frame)
		if frame == 0:
			near(scene.player_collision_cooldown, 6.0, "leg8a capture collision cooldown")
			near(p.get("carry_frames_left", -1), 18.0, "leg8a capture starts18 frames")
			near(scene.ball_impact_boost, 1.0, "leg8a capture normalizes impact boost")
		near(f.runtime.get_blade_hit_speed_cap(), 30.0, "leg8g capture already opens cap")
		near(scene.ball_vel.length(), 27.885, "leg8a not clipped to normal26", 0.01)
		near(scene.special_gauge, 260.0, "leg8a exactly one +30 reward after90 cost")
		for result: Dictionary in f.motion_probe.results:
			expect(not result.has("skip_ball_motion_step"), "leg8a hook never writes skip")
	near(f.deps.motion_stepper.calls, 18, "leg8a normal ball step runs every push frame")
	near(f.deps.ball_intensity.hits.size(), 1, "leg8a intensity once during push")
	expect(f.deps.ball_intensity.get_last_hit_by() == "player", "leg8a last hit player")
	ball_frame(f, scene)
	expect(not bool(p.get("carrying", true)), "leg8a frame18 expires")
	near(p.get("carry_frames_left", -1), 0.0, "leg8a expiry exhausts timer")
	near(scene.ball_vel.distance_to(p.vel), 0.0, "leg8a expiry launches at blade velocity")
	near(f.deps.motion_stepper.calls, 19, "leg8a expiry also runs normal step")
	expect(f.runtime.ricochet_slash_state.projectiles.size() == 1, "leg8a expiry preserves blade")
	near(f.owner.values.special_gauge, 320.0, "leg8a no owner.set mid-collision")
	SnapshotApplier.new().apply_snapshot(f.owner, scene)
	near(f.owner.values.special_gauge, 260.0, "leg8a final snapshot commits gauge")
	print("RS6 frontal push=18 expiry_frame=18 normal_steps=%d speed=%.3f" % [f.deps.motion_stepper.calls, scene.ball_vel.length()])
	for side in [-1.0, 1.0]:
		_test_glancing_exit(side)
	var wall_a := _wall_push_trace()
	var wall_b := _wall_push_trace()
	expect(wall_a == wall_b, "leg8c repeated wall input is deterministic")
	print("RS6 wall trace=%s deterministic=true" % str(wall_a))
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
	var along := 26.0 + sqrt(36.3 * 36.3 - tangent_offset * tangent_offset)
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


func check_front_push(scene: Dictionary, p: Dictionary, label: String) -> void:
	var separation: Vector2 = scene.ball_pos - (p.pos + p.vel.normalized() * 26.0)
	near(separation.length(), 36.3, label + " capsule front contact distance", 0.5)
	near(scene.ball_pos.distance_to(p.pos), 62.3, label + " capsule center distance", 0.5)
	expect(separation.normalized().dot(p.vel.normalized()) >= 0.99, label + " front aligned")
	expect(scene.ball_vel.length() <= 30.001, label + " speed cap")
	expect(not bool(scene.get("skip_ball_motion_step", false)), label + " normal step allowed")
	expect(bool(p.get("carrying", false)), label + " contact retained")


func _test_glancing_exit(side: float) -> void:
	var f := fixture(320.0)
	var p := projectile(f, Vector2(300, 600), Vector2(21.36115, -17.92413))
	var scene := push_scene(f, p, side * 18.0)
	var normal: Vector2 = (scene.ball_pos - (p.pos + p.vel.normalized() * 26.0)).normalized()
	var tangent := normal.orthogonal()
	var initial_tangent_speed: float = scene.ball_vel.dot(tangent)
	ball_frame(f, scene)
	expect(bool(p.get("carrying", false)), "leg8b glancing contact begins")
	var pushed: Dictionary = f.motion_probe.results.back() if not f.motion_probe.results.is_empty() else {}
	expect(pushed.has("ball_vel"), "leg8b contact produces pushed velocity")
	var pushed_velocity: Vector2 = pushed.get("ball_vel", Vector2.ZERO)
	near(pushed_velocity.dot(tangent), initial_tangent_speed, "leg8b preserves tangential velocity", 0.01)
	var exit_frame := -1
	for frame in range(1, 18):
		var before: Vector2 = scene.ball_vel
		ball_frame(f, scene)
		if not bool(p.get("carrying", false)):
			exit_frame = frame
			near(scene.ball_vel.distance_to(before), 0.0, "leg8b free exit preserves entire velocity")
			expect(scene.ball_vel.dot(p.vel.normalized().orthogonal()) * side > 0.0, "leg8b slides toward offset sign")
			expect(f.motion_probe.results.is_empty(), "leg8b free exit writes no forced release")
			break
	near(exit_frame, 2, "leg8b larger capsule radius reaches exit at frame2")
	near(scene.special_gauge, 350.0, "leg8b one gauge award")
	expect(f.runtime.consume_ricochet_slash_ball_release().is_empty(), "leg8b no pending free-exit velocity")
	print("RS6 glancing offset=%.0f exit_frame=%d speed=%.4f tangent=%.4f" % [side * 18.0, exit_frame, scene.ball_vel.length(), scene.ball_vel.dot(p.vel.normalized().orthogonal())])
	near(p.get("ball_hit_cooldown", -1), 4.0, "leg6e exit starts4 cooldown")
	for since_exit in range(1, 5):
		scene = push_scene(f, p)
		scene["previous_ball_pos"] = scene.ball_pos
		ball_frame(f, scene)
		near(f.deps.ball_intensity.hits.size(), 2 if since_exit == 4 else 1, "leg6e recapture only at f+4, attempt%d" % since_exit)
	expect(bool(p.get("carrying", false)), "leg6e f+4 captures again")
	near(p.get("ball_hit_cooldown", -1), 12.0, "leg6e capture still starts12 cooldown")
	near(scene.special_gauge, 350.0, "leg8b no repeated projectile gauge")
	near(f.deps.ball_intensity.hits.size(), 2, "leg8b registers second contact once")
	print("RS6 recapture exit_frame=%d rejected_through=%d recaptured_frame=%d" % [exit_frame, exit_frame + 3, exit_frame + 4])


func _wall_push_trace() -> Array:
	var f := fixture()
	var velocity := Vector2(21.36115, -17.92413)
	var p := projectile(f, Vector2(752.0 - velocity.x * 4.0, 600), velocity)
	var scene := push_scene(f, p)
	var trace: Array = []
	for frame in range(7):
		ball_frame(f, scene)
		expect(scene.ball_pos.x >= 14.299 and scene.ball_pos.x <= 745.701, "leg8c ball stays inside walls")
		trace.append([bool(p.get("carrying", false)), snappedf(scene.ball_pos.x, 0.001), signf(scene.ball_vel.x), signf(p.vel.x)])
	expect(trace[1][2] == -1.0 and trace[1][3] == 1.0, "leg8c larger capsule front makes ball reflect earlier")
	expect(trace[3][0] == false and trace[3][2] == -1.0 and trace[3][3] == -1.0, "leg8c mismatch releases and both travel inward")
	return trace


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
			expect(not result.has("skip_ball_motion_step"), "leg8d release never owns skip " + reason)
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


func _test_boss_hit() -> void:
	for direction in [-1, 1]:
		var f := fixture()
		var status := Status.new()
		f.deps.status_effect_state = status
		projectile(f, Vector2(350, 40), Vector2(direction * 21.36, -17.92))
		fly(f)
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


func _test_boss_capsule() -> void:
	for facing in [-1.0, 1.0]:
		for entry in [[Vector2(-60, 0), true], [Vector2(-100, 0), true], [Vector2(-106, 0), false], [Vector2(45, 19), false], [Vector2(41, 15), true]]:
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
	print("RS6 boss capsule tail hit, rounded -100 hit, -106 miss, corner distance and swept gap sealed")


func _test_gates_and_reset() -> void:
	for gauge in [89.0, 90.0]:
		var boundary := fixture(gauge)
		start(boundary)
		expect(boundary.runtime.ricochet_slash_state.is_active() == (gauge == 90.0), "leg12 gauge boundary %.0f" % gauge)
		tick(boundary, {}, 1296, 0.096)
		near(boundary.special_gauge, 89.0 if gauge == 89.0 else 0.0, "leg12 boundary charge %.0f" % gauge)
		near(boundary.runtime.ricochet_slash_state.projectiles.size(), 0.0 if gauge == 89.0 else 1.0, "leg12 boundary spawn %.0f" % gauge)
	for gate in ["dash", "recover", "lock", "serve", "wall", "blade", "inactive", "vision"]:
		var f := fixture()
		match gate:
			"dash": f.dash.active = true
			"recover": f.dash.recovering = true
			"lock": f.power.active = true
			"serve": f.round.waiting = true
			"wall": f.runtime.wall_leap_state.state = "infiltrating"
			"blade": f.runtime.blade_motion_active = true
			"inactive": f.context.ball_active = false
			"vision":
				tick(f, {"right_pressed": true, "vision_input_exclusive": true}, 1000)
				tick(f, {}, 1050)
				tick(f, {"right_pressed": true, "vision_input_exclusive": true}, 1200)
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
	print("RS1 audio setup entries=%d unique_streams=%d budget=225" % [stream_count, unique_streams.size()])
	expect(unique_streams.size() <= 225, "leg14 existing unique sound budget 225")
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

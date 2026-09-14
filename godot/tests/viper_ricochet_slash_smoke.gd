extends SceneTree

const Support := preload("res://tests/wall_leap_test_support.gd")
const Motion := preload("res://scripts/ball/ball_frame_motion_controller.gd")
const BallUpdate := preload("res://scripts/ball/ball_update_controller.gd")
const BallRound := preload("res://scripts/ball/ball_round_state.gd")
const BallPhysics := preload("res://scripts/ball/ball_physics.gd")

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
	_test_ball_hit()
	_test_carry_release_boundaries()
	_test_boss_hit()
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


func _test_ball_hit() -> void:
	var f := fixture(320.0)
	start(f)
	tick(f, {}, 1296, 0.096)
	var p: Dictionary = f.runtime.ricochet_slash_state.projectiles[0]
	p.pos = Vector2(500, 650)
	var velocity: Vector2 = p.vel
	var scene := carry_scene(f, p)
	var stepper := CountingStepper.new()
	f.deps.motion_stepper = stepper
	f.deps.ball_physics = BallPhysics.new()
	ball_frame(f, scene)
	var awarded := float(scene.special_gauge)
	near(awarded, 260.0, "leg8 one gauge award after 90 cost")
	near(scene.player_collision_cooldown, 6.0, "leg8 player collision cooldown")
	expect(f.deps.ball_intensity.get_last_hit_by() == "player", "leg8 player registered")
	near(p.get("carry_frames_left", -1), 18.0, "leg8 capture stores 18 frames")
	check_carried(scene, p, "leg8 contact")
	var reflections := 0
	for index in range(17):
		# Player/effects observation receives the previous snapshot's true skip.
		# It must neither cancel its own carry nor tick the ball-pass timer.
		f.context.merge(scene, true)
		var remaining := float(p.get("carry_frames_left", -1))
		tick(f, {}, 1400 + index * 16, 1.0 / 60.0)
		near(p.get("carry_frames_left", -1), remaining, "leg8 no player-pass carry tick")
		var previous_vx: float = p.vel.x
		ball_frame(f, scene)
		check_carried(scene, p, "leg8 carry frame %d" % (index + 1))
		if signf(previous_vx) != signf(p.vel.x):
			reflections += 1
			expect(signf(scene.ball_vel.x) == signf(p.vel.x), "leg8 reflection turns ball same frame")
		near(scene.special_gauge, awarded, "leg8 gauge not repeated during carry")
	near(reflections, 1, "leg8 one wall reflection during carry")
	near(stepper.calls, 0, "leg8 carry bypasses actual normal movement")
	near(f.deps.ball_intensity.hits.size(), 1, "leg8 intensity once during carry")
	var before_release: Vector2 = scene.ball_pos
	ball_frame(f, scene)
	expect(not bool(scene.get("skip_ball_motion_step", true)), "leg8 frame18 explicitly releases skip")
	expect(not bool(p.get("carrying", true)), "leg8 frame18 carry finished")
	near(p.get("carry_frames_left", -1), 0.0, "leg8 frame18 countdown exhausted")
	near(scene.ball_vel.distance_to((p.vel as Vector2).normalized() * minf((p.vel as Vector2).length(), 30.0)), 0.0, "leg8 release velocity")
	near(f.runtime.get_blade_hit_speed_cap(), 30.0, "leg8 release opens blade cap")
	near(scene.ball_vel.length(), 27.885, "leg8 real cap lane preserves speed above26")
	near(stepper.calls, 1, "leg8 release resumes real movement same frame")
	near(scene.ball_pos.distance_to(before_release + scene.ball_vel), 0.0, "leg8 release moves independently", 0.05)
	expect(f.runtime.ricochet_slash_state.projectiles.size() == 1, "leg8 release keeps projectile")
	# Redirect the freed ball as a later collision would; the projectile must
	# neither rewrite its position/velocity nor recapture during the cooldown.
	scene.ball_vel = Vector2(0, 12)
	ball_frame(f, scene)
	near(stepper.calls, 2, "leg8 following frame uses normal movement")
	expect(scene.ball_pos.distance_to(p.pos + p.vel.normalized() * 26.3) > 10.0, "leg8 freed ball leaves carry offset")
	for index in range(11):
		fly(f, 1.0, {"ball_pos": Vector2(100, 600), "skip_ball_motion_step": false})
	p.pos.y = 500.0
	var recaptured := fly(f, 1.0, {"ball_pos": p.pos + p.vel, "skip_ball_motion_step": false})
	expect(bool(recaptured.get("skip_ball_motion_step", false)), "leg8 cooldown permits recarry")
	near(f.deps.ball_intensity.hits.size(), 2, "leg8 second contact registers once")
	near(recaptured.special_gauge, awarded, "leg8 no repeated projectile gauge")
	near(f.owner.values.special_gauge, 320.0, "leg8 collision does not owner.set gauge")
	SnapshotApplier.new().apply_snapshot(f.owner, recaptured)
	near(f.owner.values.special_gauge, awarded, "leg8 final snapshot commits gauge to owner")
	var capped := fixture(495.0)
	projectile(capped, Vector2(300,400), velocity)
	var capped_result := fly(capped, 1.0, {"ball_pos": Vector2(300,400) + velocity})
	near(capped_result.special_gauge, 500.0, "leg8 gauge cap")
	f.runtime.clear_blade_hit_speed_cap()
	near(f.runtime.get_blade_hit_speed_cap(), 0.0, "leg8 paddle cap cleanup")


func carry_scene(f: Dictionary, p: Dictionary) -> Dictionary:
	return {"ball_active": true, "ball_pos": p.pos + p.vel, "ball_vel": Vector2(3, 4),
		"special_gauge": f.special_gauge, "skip_ball_motion_step": false, "max_ball_speed": 26.0}


func ball_frame(f: Dictionary, scene: Dictionary) -> void:
	var context: Dictionary = f.context.duplicate()
	context.merge(scene, true)
	var update: Dictionary = BallUpdate.new().update(1.0 / 60.0, context, f.deps)
	expect(update.has("snapshot"), "leg8 production update returns snapshot")
	scene.merge(update.get("snapshot", {}), true)
	f.special_gauge = scene.special_gauge


func check_carried(scene: Dictionary, p: Dictionary, label: String) -> void:
	var expected: Vector2 = p.pos + p.vel.normalized() * (14.0 + 14.3 - 2.0)
	expected.x = clampf(expected.x, 14.3, 745.7)
	near(scene.ball_pos.distance_to(expected), 0.0, label + " exact offset", 0.5)
	near(scene.ball_vel.distance_to(p.vel), 0.0, label + " matches velocity")
	expect(bool(scene.get("skip_ball_motion_step", false)), label + " skip true")
	expect(scene.ball_pos.x >= 14.299 and scene.ball_pos.x <= 745.701, label + " inside side walls")


func _test_carry_release_boundaries() -> void:
	var velocity := Vector2(21.36115, -17.92413)
	for reason in ["boss_overlap", "boss_hit", "life", "ceiling", "inactive", "freeze"]:
		var f := fixture()
		var p := projectile(f, Vector2(300, 450), velocity)
		var scene := carry_scene(f, p)
		ball_frame(f, scene)
		check_carried(scene, p, "leg8b initial " + reason)
		var original_pos: Vector2 = scene.ball_pos
		match reason:
			"boss_overlap": f.context.boss_pos = original_pos - Vector2(50, 20)
			"boss_hit": f.context.boss_pos = p.pos + p.vel - Vector2(50, 20)
			"life": p.life_frames = 1.0
			"ceiling": p.pos.y = -41.0
			"inactive": scene.ball_active = false
			"freeze": f.context.stopwatch_freeze_active = true
		ball_frame(f, scene)
		expect(not bool(scene.get("skip_ball_motion_step", true)), "leg8b same-frame release " + reason)
		near(scene.ball_pos.distance_to(original_pos), 0.0, "leg8b no carry correction on release " + reason)
		expect(not f.runtime.ricochet_slash_state.has_carried_ball(), "leg8b ownership cleared " + reason)
		if reason in ["boss_hit", "life", "ceiling", "inactive", "freeze"]:
			expect(f.runtime.ricochet_slash_state.projectiles.is_empty(), "leg8b projectile removed " + reason)
	var reset_fixture := fixture()
	var reset_p := projectile(reset_fixture, Vector2(300, 450), velocity)
	var reset_scene := carry_scene(reset_fixture, reset_p)
	ball_frame(reset_fixture, reset_scene)
	reset_fixture.runtime.reset_round(reset_fixture.deps)
	reset_scene.merge(BallRound.new().build_reset_snapshot(760, 750), true)
	SnapshotApplier.new().apply_snapshot(reset_fixture.owner, reset_scene)
	expect(reset_fixture.runtime.ricochet_slash_state.projectiles.is_empty(), "leg8c round removes all projectiles")
	expect(not reset_scene.skip_ball_motion_step and not reset_fixture.owner.values.skip_ball_motion_step, "leg8c scene and final owner snapshot clear skip")
	near(reset_fixture.runtime.get_blade_hit_speed_cap(), 0.0, "leg8c round clears cap")
	expect(reset_fixture.runtime.consume_ricochet_slash_ball_release().is_empty(), "leg8c no stale release after round")
	var multiple := fixture()
	var first := projectile(multiple, Vector2(300, 450), velocity)
	var multiple_scene := carry_scene(multiple, first)
	ball_frame(multiple, multiple_scene)
	var second := projectile(multiple, multiple_scene.ball_pos - velocity, velocity)
	multiple.runtime.ricochet_slash_state.projectiles.reverse()
	ball_frame(multiple, multiple_scene)
	expect(bool(first.get("carrying", false)) and not bool(second.get("carrying", false)), "leg8d existing carrier wins even at later array index")
	near(multiple.deps.ball_intensity.hits.size(), 1, "leg8d second projectile cannot register hit")
	var simultaneous := fixture()
	var a := projectile(simultaneous, Vector2(300, 450), velocity)
	var b := projectile(simultaneous, Vector2(300, 450), velocity)
	var simultaneous_scene := carry_scene(simultaneous, a)
	ball_frame(simultaneous, simultaneous_scene)
	expect(bool(a.get("carrying", false)) != bool(b.get("carrying", false)), "leg8d only one simultaneous capture")
	# Same shared skip lane: chaos takeover must outlive ricochet cancellation.
	multiple.runtime.chaos_state = "blackhole"
	multiple.runtime.chaos_target = Vector2(380, 300)
	ball_frame(multiple, multiple_scene)
	expect(not multiple.runtime.ricochet_slash_state.has_carried_ball(), "leg8d chaos takeover cancels carrier")
	expect(multiple.runtime.chaos_ball_motion_owned and multiple_scene.skip_ball_motion_step, "leg8d chaos retains its skip")
	expect(multiple.runtime.consume_ricochet_slash_ball_release().is_empty(), "leg8d no delayed foreign-hold release")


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
		near(data.get("knockback_vel", 0), direction * 16.8, "leg9 signed status knockback")
		near(data.get("knockback_frames", 0), 18.0, "leg9 knockback duration unchanged")
		near(data.get("knockback_decay_per_frame", 0), 0.92, "leg9 knockback decay unchanged")
		near(data.get("knockback_stop_threshold", 0), 0.3, "leg9 knockback threshold unchanged")
		fly(f)
		near(f.feedback.shakes.size(), 1, "leg9 no duplicate boss feedback")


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

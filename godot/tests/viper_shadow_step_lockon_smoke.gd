extends SceneTree

const Runtime := preload("res://scripts/characters/viper_skill_runtime.gd")
const Geometry := preload("res://scripts/characters/viper_skill_geometry.gd")
const Controller := preload("res://scripts/characters/viper_player_controller.gd")
const Dash := preload("res://scripts/characters/smasher_dash_state.gd")
const Parity := preload("res://tests/viper_shadow_step_port_smoke.gd")
const ControlDeps := preload("res://scripts/core/battle_update_player_control_deps_builder.gd")
const SceneInput := preload("res://scripts/core/battle_scene_input_controller.gd")
const ViperReader := preload("res://scripts/characters/viper_input_reader.gd")
const ShadowStep := preload("res://scripts/characters/viper_skill_shadow_step_runtime.gd")
const Jetpack := preload("res://scripts/characters/viper_jetpack_state.gd")
const BallMotion := preload("res://scripts/ball/ball_frame_motion_controller.gd")
const BallStepper := preload("res://scripts/ball/ball_motion_stepper.gd")

var failures: Array[String] = []


class ReachRuntime:
	extends Runtime
	var observed_hit_size := Vector2.ZERO
	func _apply_shadow_step_hit(hit_center: Vector2, hit_size: Vector2, curve_dir: int, source: String, scene: Dictionary, context: Dictionary, deps: Dictionary) -> Dictionary:
		observed_hit_size = hit_size
		return super._apply_shadow_step_hit(hit_center, hit_size, curve_dir, source, scene, context, deps)


class DampenedPhysics:
	var calls := 0
	func apply_dampened_multiplier(_speed: float, _multiplier: float) -> float:
		calls += 1
		return 1.25


class DashBonus:
	func get_dash_duration_frames(_base: float) -> float:
		return 20.0
	func get_dash_distance_multiplier() -> float:
		return 1.5


class InputOwner:
	var selected_character_type := "viper"
	var current_stage := 1
	func queue_redraw() -> void:
		pass
	func get_viewport_rect() -> Rect2:
		return Rect2(0.0, 0.0, 760.0, 750.0)


func _init() -> void:
	_verify_targets_and_hits()
	_verify_symmetry_and_angles()
	_verify_homing_strength()
	_verify_fallbacks()
	_verify_observer_and_reset()
	_verify_rng_and_controller()
	_verify_real_reader()
	_verify_vertical_reach()
	_verify_ellipse_advance()
	_verify_ellipse_strength()
	if failures.is_empty():
		print("viper_shadow_step_lockon_smoke: ok")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _fixture(ball_pos: Vector2, velocity_x: float, origin_x: float = 200.0, player_x: float = 350.0) -> Dictionary:
	var runtime: Object = ReachRuntime.new()
	runtime.dash_origin_pos = Vector2(origin_x, 680.0)
	runtime.dash_origin_valid = true
	runtime.dash_grace_frames = 36.0
	runtime.core_flip_last_dash_start_msec = Time.get_ticks_msec()
	runtime.core_flip_consumed = false
	var reader := Parity.FakeInput.new()
	reader.snapshot["down_pressed"] = true
	var jetpack: Object = Jetpack.new()
	jetpack.update(0.0, Vector2(player_x, 680.0), {"player_floor_y": 680.0}, {})
	return {
		"runtime": runtime, "player": Vector2(player_x, 680.0),
		"config": {"selected_character_type": "viper", "ball_active": true,
			"width": 760.0, "height": 750.0, "play_left": 0.0, "play_right": 760.0, "player_floor_y": 680.0,
			"paddle_width": 155.0, "paddle_height": 50.0, "ball_size": 28.6,
			"ball_pos": ball_pos, "ball_vel": Vector2(velocity_x, 8.0),
			"boss_pos": Vector2(380.0, 45.0), "special_gauge": 300.0},
		"deps": {"input_reader": reader, "skill_config": Parity.FakeSkillConfig.new(),
			"skill_state": Parity.FakeSkillState.new(), "audio": Parity.FakeAudio.new(),
			"runtime_perk_state": Parity.FakePerkState.new(), "ball_physics": Parity.FakeBallPhysics.new(),
			"viper_jetpack_state": jetpack, "viper_skill_runtime": runtime}
	}


func _activate(fixture: Dictionary) -> Dictionary:
	var result: Dictionary = fixture.runtime.try_activate_before_movement(1.0 / 60.0, fixture.player, 300.0, fixture.config, fixture.deps)
	fixture.config.special_gauge = result.get("special_gauge", 300.0)
	return result


func _tick(fixture: Dictionary) -> void:
	var result: Dictionary = Controller.new().update(1.0 / 60.0, 10, fixture.player, 0.0, fixture.config, fixture.deps)
	fixture.player = result.player_pos
	fixture.config.merge(result, true)
	_ball_tick(fixture)


func _ball_tick(fixture: Dictionary) -> void:
	fixture.config.player_pos = fixture.player
	var scene: Dictionary = fixture.config.duplicate()
	BallMotion.new().apply_viper_chaos_spear(scene, 1.0, fixture.config, fixture.deps)
	fixture.config.merge(scene, true)
	fixture.player = scene.player_pos
	if fixture.runtime.shadow_hit_consumed and not fixture.has("impact_ball"):
		fixture.impact_ball = fixture.config.ball_pos
	fixture.config.ball_pos += fixture.config.ball_vel
	fixture.runtime.update_effects(1.0, Time.get_ticks_msec(), fixture.config, fixture.deps)


func _complete(fixture: Dictionary) -> void:
	_ball_tick(fixture)
	for _frame in range(9):
		if fixture.runtime.shadow_windup_frames <= 0.0:
			break
		_tick(fixture)


func _verify_loss_line() -> void:
	var fixture := _fixture(Vector2(500.0, 710.0), 0.0)
	fixture.config.ball_vel = Vector2(0.0, 12.0)
	_activate(fixture)
	_ball_tick(fixture) # 722
	_tick(fixture) # 734, still not touching the line
	_expect(not fixture.runtime.shadow_hit_consumed, "SW-C loss guard does not fire before impending line contact")
	_tick(fixture) # would reach 746 (+radius crosses 750): emergency hit
	_expect(fixture.runtime.shadow_hit_consumed and fixture.deps.audio.shadow_kick == 1, "SW-C loss-line hit accelerated before nine frames")
	_expect(fixture.config.ball_vel.y < 0.0 and fixture.config.ball_pos.y < 750.0, "SW-C accelerated hit prevents loss")
	_expect(fixture.config.player_pos == fixture.player and fixture.player == fixture.runtime.shadow_windup_target, "SW-C emergency position survives ball scene snapshot bridge")
	var score_context := {"width": 760.0, "height": 750.0, "ball_size": 28.6, "player_collision_cooldown": 10.0}
	var reverse: Dictionary = BallStepper.new().step(Vector2(500.0, 734.0), Vector2(0.0, 24.0), Vector2(0.0, 24.0), score_context)
	var protected: Dictionary = BallStepper.new().step(Vector2(500.0, 734.0), fixture.config.ball_vel, fixture.config.ball_vel, score_context)
	_expect(reverse.event == "boss_scored" and protected.event == "none", "SW-C real stepper scores reverse leg and rejects loss after accelerated hit")
	print("[SW-C loss-line] hit_before_frame9=true audio=1 scene_position=PASS velocity_y=%.3f" % fixture.config.ball_vel.y)


func _verify_landing_and_cancel() -> void:
	var fixture := _fixture(Vector2(500.0, 540.0), 0.0)
	fixture.deps.viper_jetpack_state.hold_timer = 37.0
	_activate(fixture)
	_complete(fixture)
	_expect(fixture.deps.viper_jetpack_state.hold_timer == 37.0, "SW-C ascent spends no jetpack hold time")
	var before: float = fixture.player.y
	_tick(fixture)
	_expect(is_equal_approx(fixture.player.y, before + 3.0), "SW-C hit returns via natural 3px descent")
	for _frame in range(65):
		_tick(fixture)
	_expect(fixture.player.y == 680.0 and fixture.deps.viper_jetpack_state.get_offset_y() == 0.0, "SW-C natural landing reaches owned floor")
	var air := _fixture(Vector2(500.0, 540.0), 0.0)
	air.player.y = 600.0
	air.deps.viper_jetpack_state.set_offset_y(-80.0)
	_activate(air)
	_complete(air)
	_expect(air.runtime.shadow_was_airborne and air.deps.runtime_perk_state.gold == 24, "SW-C already-airborne activation retains 1.5 gold multiplier")
	var high := _fixture(Vector2(500.0, 360.0), 0.0)
	high.runtime.shadow_lockon_max_distance = 570.0
	high.config.ball_vel = Vector2.ZERO
	_activate(high)
	_complete(high)
	high.deps.input_reader.snapshot["jetpack_pressed"] = true
	var high_before: float = high.player.y
	var high_result: Dictionary = high.deps.viper_jetpack_state.update(1.0 / 60.0, high.player, high.config, high.deps)
	_expect(is_equal_approx(high_result.player_pos.y, high_before + 3.0), "SW-C held thrust above jetpack ceiling descends gradually instead of snapping to 200px")
	var cancelled := _fixture(Vector2(500.0, 540.0), 0.0)
	_activate(cancelled)
	_tick(cancelled)
	cancelled.config.ball_active = false
	_tick(cancelled)
	_expect(cancelled.runtime.shadow_windup_frames == 0.0 and not cancelled.runtime.shadow_kick_ready and cancelled.deps.audio.shadow_kick == 0, "SW-C inactive ball cancels pending hit")
	cancelled.runtime.reset_round(cancelled.deps)
	_expect(cancelled.runtime.shadow_windup_target == Vector2.ZERO and cancelled.runtime.shadow_homing_radius == 0.0, "SW-C round reset clears pending position/radius")
	print("[SW-C landing] natural_descent=3 hold_time_preserved=true floor=680 air_gold=24 cancel/reset=PASS")


func _verify_targets_and_hits() -> void:
	for direction in [-1, 1]:
		var fixture := _fixture(Vector2(427.5 + direction * 100.0, 570.0), direction * 3.0)
		var runtime: Object = fixture.runtime
		var result := _activate(fixture)
		_expect(bool(result.get("activated", false)) and not runtime.shadow_hit_consumed, "SW-C windup activation has no hit")
		_expect(result.player_pos == fixture.player and not result.has("ball_vel"), "SW-C no activation teleport or ball hold")
		var predicted: Vector2 = fixture.config.ball_pos + fixture.config.ball_vel * 9.0
		var center: Vector2 = runtime.shadow_windup_target + Vector2(77.5, 25.0)
		_expect(is_equal_approx(absf(center.x - predicted.x), 51.0) and is_equal_approx(center.y, predicted.y), "SW-C measured reach 51px and matching ball altitude")
		_expect(Geometry.SHADOW_STEP_KICK_REACH == 51.0, "SW-C measured reach must not regress to 77.5")
		_expect(runtime.shadow_hologram_kick_dir == direction and runtime.shadow_wave_dir == direction, "SW-C left/right kick faces activation ball")
		_expect(result.special_gauge == 200.0 and fixture.deps.skill_state.triggered == "shadow_step", "SW-C cost cooldown unchanged")
		_ball_tick(fixture)
		for frame in range(1, 10):
			_tick(fixture)
			_expect(runtime.shadow_hit_consumed == (frame == 9), "SW-C exact windup hit frame=" + str(frame))
			if frame == 4:
				var offset: float = fixture.deps.viper_jetpack_state.get_offset_y()
				_expect(offset < -20.0 and fixture.player.y < 660.0, "SW-C jetpack owns rising position")
				var owner_result: Dictionary = fixture.deps.viper_jetpack_state.update(0.0, fixture.player, fixture.config, fixture.deps)
				_expect(owner_result.player_pos == fixture.player, "SW-C owner update retains height instead of restoring floor")
				var next_owner_result: Dictionary = fixture.deps.viper_jetpack_state.update(1.0 / 60.0, fixture.player, fixture.config, fixture.deps)
				_expect(is_equal_approx(next_owner_result.player_pos.y, fixture.player.y + 3.0), "SW-C next jetpack tick descends naturally, not to floor")
				_expect(runtime.shadow_kick_ready and runtime.shadow_kick_ready_frames == 300.0, "SW-C fallback window does not expire in windup")
		# Exact-frame/hit-consumed assertions still reject a missing impact.
		var impact: Vector2 = fixture.get("impact_ball", fixture.config.ball_pos)
		center = runtime.shadow_hologram_target
		_expect(is_equal_approx(absf(center.x - impact.x), 51.0) and is_equal_approx(center.y, impact.y), "SW-C impact body within measured reach on both axes")
		_expect(fixture.deps.audio.shadow_kick == 1 and fixture.deps.runtime_perk_state.gold == 16, "SW-C grounded activation remains 16 gold after rise")
		_expect(not runtime.shadow_was_airborne, "SW-C rise cannot contaminate activation airborne snapshot")
		_expect(runtime.core_flip_ready_msec > 0 and runtime.shadow_marshal_delay_frames > 0.0, "SW-C hit opens hwarang and schedules marshal")
		_expect(not runtime.shadow_kick_ready and runtime.kick_guard_speed_reduction_pending_pct == 50, "SW-C one-hit fallback consumption and boss speed restore")
		for _frame in range(18):
			runtime.update_effects(1.0, Time.get_ticks_msec(), fixture.config, fixture.deps)
		_expect(runtime.marshal_ready and runtime.marshal_ready_from_shadow_step_chain, "SW-C marshal chain opens after delayed hit")
		_expect(runtime.kick_read_event_id == 1 and fixture.deps.audio.shadow_kick == 1, "SW-C one authoritative hit and audio")
		print("[SW-C windup] dir=%d activation=0 hit_frame=9 reach=51 owner_y=PASS gold=16 chain=PASS" % direction)
	_verify_loss_line()
	_verify_landing_and_cancel()

func _verify_symmetry_and_angles() -> void:
	var high := _fixture(Vector2(577.5, 500.0), 6.0)
	high.runtime.shadow_lockon_max_distance = 315.0
	ShadowStep.update_lockon(high.runtime, high.player, high.config)
	_expect(high.runtime.shadow_lockon_in_range, "SW-C high front remains eligible without vertical cut")
	_activate(high)
	_complete(high)
	_expect(high.runtime.shadow_hit_consumed and high.player.y < 680.0, "SW-C high ball approached and hit")
	for direction in [-1.0, 1.0]:
		var early := _fixture(Vector2(307.5 + direction * 200.0, 610.0), direction * 2.0, 200.0, 230.0)
		early.config.ball_pos.y = 680.0
		ShadowStep.update_lockon(early.runtime, early.player, early.config)
		_expect(early.runtime.shadow_lockon_radius == 210.0 and early.runtime.shadow_lockon_in_range, "SW-C short dash retains total radius both directions")
		_activate(early)
		_complete(early)
		_expect(early.runtime.shadow_hit_consumed, "SW-C short dash guaranteed hit")
	var still := _fixture(Vector2(427.5, 540.0), 0.0)
	still.config.ball_vel = Vector2.ZERO
	_activate(still)
	_complete(still)
	_expect(still.runtime.shadow_hologram_kick_dir == 1 and absf(still.runtime.shadow_kick_angle) < 0.001, "SW-C same-x direction +1; beside ball kick horizontal")
	var frozen: float = still.runtime.shadow_kick_angle
	still.config.ball_pos = Vector2(20.0, 20.0)
	for _frame in range(35):
		still.runtime.update_effects(1.0, Time.get_ticks_msec(), still.config, still.deps)
		still.runtime.apply_shadow_step_ball_motion(1.0, still.config, still.config, still.deps)
	_expect(still.runtime.shadow_kick_angle == frozen and still.deps.audio.shadow_kick == 1, "SW-C angle frozen after actual impact")
	for row in [[20.0, 180.0, 30.0], [740.0, 430.0, 580.0]]:
		var wall := _fixture(Vector2(row[0], 610.0), 0.0, row[1], row[2])
		_activate(wall)
		_complete(wall)
		_expect(wall.player.x >= 0.0 and wall.player.x <= 605.0 and wall.runtime.shadow_hit_consumed, "SW-C wall clamp and guaranteed hit")
	print("[SW-C symmetry] high/short/front/rear/same-x/wall/frozen-angle=PASS")

func _verify_homing_strength() -> void:
	for ball_y in [625.0, 525.0]:
		var fixture := _fixture(Vector2(500.0, ball_y), 2.0)
		_activate(fixture)
		_complete(fixture)
		var expected_t := 1.0 - 51.0 / 210.0
		var actual_t: float = (fixture.runtime.shadow_curve_total - 10.0) / 40.0
		_expect(is_equal_approx(actual_t, expected_t), "SW-C same radius-based profile at new 51px contact")
		_expect(fixture.runtime.shadow_lockon_radius == 0.0 and fixture.runtime.shadow_homing_radius == 210.0, "SW-C hit radius retained after lockon clear")
		print("[SW-C strength] ball_y=%.1f center_t=%.6f expected=%.6f" % [ball_y, actual_t, expected_t])

func _verify_fallbacks() -> void:
	for direction in [-1, 1]:
		var fixture := _fixture(Vector2(427.5 + direction * 300.0, 705.0), direction * 6.0, 350.0 - direction * 100.0)
		var result := _activate(fixture)
		var expected_x: float = clampf(350.0 + direction * 210.0, 0.0, 605.0)
		_expect(result.player_pos == Vector2(expected_x, 680.0), "SW-C out-of-range advance direction=" + str(direction))
		_expect(fixture.runtime.shadow_wave_target_x == expected_x + 77.5 and fixture.runtime.shadow_wave_dir == direction, "SW-C wave follows advance destination")
		_expect(not fixture.runtime.shadow_hit_consumed and not result.has("ball_vel"), "SW-C nonhoming retains contact timing")
		_expect(is_equal_approx(fixture.runtime.shadow_kick_angle, PI if direction < 0 else 0.0), "SW-C nonhoming horizontal angle")
		print("[SW-C advance] dir=%d target_x=%.1f wave_dir=%d" % [direction, result.player_pos.x, fixture.runtime.shadow_wave_dir])
	for guard in ["origin", "grace", "ball", "radius"]:
		var invalid := _fixture(Vector2(427.5, 705.0), 6.0)
		invalid.runtime.shadow_lockon_active = true
		invalid.runtime.shadow_lockon_in_range = true
		invalid.runtime.shadow_lockon_radius = 210.0
		match guard:
			"origin": invalid.runtime.dash_origin_valid = false
			"grace": invalid.runtime.dash_grace_frames = 0.0
			"ball": invalid.config.ball_active = false
			"radius": invalid.runtime.shadow_lockon_max_distance = 0.0
		ShadowStep.update_lockon(invalid.runtime, invalid.player, invalid.config)
		_expect(not invalid.runtime.shadow_lockon_in_range, "SW-C no stale lockon: " + guard)
		var result := _activate(invalid)
		_expect(not invalid.runtime.shadow_hit_consumed and not result.has("ball_vel"), "SW-C invalid ticket cannot hit: " + guard)
		if guard in ["ball", "radius"]:
			_expect(result.player_pos == Vector2(200.0, 680.0), "SW-C inactive/zero keeps dash-origin return")
		else:
			_expect(not bool(result.get("activated", false)), "SW-C expired/missing dash cannot activate")
	var gated := _fixture(Vector2(500.0, 630.0), 6.0)
	gated.deps.input_reader.snapshot.right_pressed = true
	_expect(not bool(_activate(gated).get("activated", false)), "lateral input blocks")
	gated.deps.input_reader.snapshot.right_pressed = false
	_expect(not bool(_activate(gated).get("activated", false)), "GRT-050 held down does not become delayed activation")
	gated.deps.input_reader.snapshot.down_pressed = false
	_activate(gated)
	gated.deps.input_reader.snapshot.down_pressed = true
	_expect(bool(_activate(gated).get("activated", false)), "fresh down edge activates")
	print("[SW-C guards] inactive-ball/zero-radius return; invalid/expired ticket; real edge=PASS")

func _verify_observer_and_reset() -> void:
	var fixture := _fixture(Vector2(400.0, 700.0), 6.0)
	var dash: Object = Dash.new()
	fixture.deps["dash_state"] = dash
	dash.start(1.0, false)
	fixture.runtime.observe_after_movement(1.0 / 60.0, Vector2(200.0, 680.0), Vector2(250.0, 680.0), fixture.deps, fixture.config)
	var snapshot: Dictionary = fixture.runtime.get_snapshot()
	_expect(snapshot.shadow_lockon_active and snapshot.shadow_lockon_radius == 210.0 and snapshot.shadow_lockon_in_range, "observer starts with total dash radius")
	fixture.runtime.observe_after_movement(1.0 / 60.0, Vector2(250.0, 680.0), Vector2(350.0, 680.0), fixture.deps, fixture.config)
	snapshot = fixture.runtime.get_snapshot()
	_expect(snapshot.shadow_lockon_radius == 210.0 and snapshot.shadow_lockon_in_range and snapshot.shadow_lockon_ball_pos == fixture.config.ball_pos, "observer keeps total radius each movement frame")
	_expect(is_equal_approx(fixture.runtime.shadow_lockon_max_distance, 210.0), "h cap from production dash curve")
	dash.cancel_until_key_release()
	fixture.runtime.observe_after_movement(0.01, fixture.player, fixture.player, fixture.deps, fixture.config)
	_expect(fixture.runtime.shadow_lockon_active, "grace keeps indicator")
	fixture.runtime.observe_after_movement(1.0, fixture.player, fixture.player, fixture.deps, fixture.config)
	_expect(not fixture.runtime.shadow_lockon_active and fixture.runtime.shadow_lockon_radius == 0.0, "expired grace clears indicator")
	for reset_name in ["reset_round", "reset"]:
		fixture.runtime.shadow_lockon_active = true
		fixture.runtime.shadow_lockon_in_range = true
		fixture.runtime.shadow_lockon_radius = 200.0
		fixture.runtime.shadow_lockon_ball_pos = Vector2.ONE
		fixture.runtime.shadow_lockon_target_x = 100.0
		fixture.runtime.shadow_kick_angle = -PI / 3.0
		fixture.runtime.call(reset_name)
		snapshot = fixture.runtime.get_snapshot()
		_expect(not snapshot.shadow_lockon_active and not snapshot.shadow_lockon_in_range and snapshot.shadow_lockon_radius == 0.0 and snapshot.shadow_lockon_ball_pos == Vector2.ZERO and snapshot.shadow_lockon_target_x == 0.0, "i " + reset_name)
		_expect(snapshot.shadow_kick_angle == 0.0, "SW-A kick angle " + reset_name)
	print("[Lockon observer/i] active/grace/expiry/reset_round/reset=PASS")
	dash.reset_full()
	dash.start(1.0, false, DashBonus.new())
	fixture.runtime.observe_after_movement(1.0 / 60.0, fixture.player, fixture.player, fixture.deps, fixture.config)
	_expect(is_equal_approx(fixture.runtime.shadow_lockon_max_distance, 570.0), "h effective duration and distance multiplier preserved")
	print("[Lockon h/bonus] duration=20 multiplier=1.5 cap=570")


func _verify_rng_and_controller() -> void:
	for test_seed in [17, 91007, 20260909]:
		for ball in [Vector2(462.5, 525.0), Vector2(300.0, 625.0)]:
			var fixture := _fixture(ball, 2.0)
			var rng := RandomNumberGenerator.new()
			rng.seed = test_seed
			fixture.deps["rng"] = rng
			var before: int = rng.state
			seed(test_seed)
			var expected := randi()
			seed(test_seed)
			_activate(fixture)
			_complete(fixture)
			_expect(fixture.runtime.shadow_hit_consumed and rng.state == before and randi() == expected, "SW-C homing preserves both RNG streams through approach/hit")
			_expect(fixture.config.ball_vel.y < 0.0 and fixture.deps.runtime_perk_state.gold == 16, "SW-C controller propagates delayed velocity/gold")
		var nonhoming := _fixture(Vector2(727.5, 250.0), 6.0)
		var fallback_rng := RandomNumberGenerator.new()
		fallback_rng.seed = test_seed
		nonhoming.deps.rng = fallback_rng
		var fallback_before: int = fallback_rng.state
		seed(test_seed)
		var activation_expected := randi()
		seed(test_seed)
		_activate(nonhoming)
		_expect(randi() == activation_expected, "SW-E diagonal fallback activation consumes no global RNG")
		nonhoming.config.ball_pos = nonhoming.runtime.shadow_hologram_target
		nonhoming.runtime.shadow_hologram_frames = 12.0
		seed(test_seed)
		randf_range(-55.0, 55.0)
		randf_range(25.0, 50.0)
		var expected := randi()
		seed(test_seed)
		var result: Dictionary = nonhoming.runtime.apply_shadow_step_ball_motion(1.0, nonhoming.config, nonhoming.config, nonhoming.deps)
		_expect(result.has("ball_vel") and randi() == expected, "SW-C nonhoming retains exactly two legacy global draws")
		_expect(fallback_rng.state == fallback_before, "SW-E diagonal fallback activation/contact preserves injected RNG")
	print("[SW-C RNG differential] seeds=17,91007,20260909 homing=0 nonhoming=2 global draws")
	var physics := DampenedPhysics.new()
	var registry := Parity.FakeRegistry.new()
	registry.instances["ball_physics"] = physics
	var built: Dictionary = ControlDeps.new().build_deps(registry, "viper")
	_expect(built.get("ball_physics") == physics, "production deps include dampening owner")
	var fixture := _fixture(Vector2(500.0, 540.0), 6.0)
	fixture.deps.ball_physics = built.ball_physics
	_activate(fixture)
	_complete(fixture)
	_expect(physics.calls == 1 and is_equal_approx(fixture.config.ball_vel.length(), 10.0 * 1.25), "SW-C delayed hit preserves dampened multiplier")
	print("[SW-C controller] result propagation and real deps dampening=PASS")

func _reach_fixture(offset: Vector2, radius: float = 210.0) -> Dictionary:
	var fixture := _fixture(Vector2(427.5, 725.0) + offset, 0.0)
	fixture.player.y = 700.0
	fixture.runtime.dash_origin_pos.y = 700.0
	fixture.runtime.shadow_lockon_max_distance = radius
	fixture.config.player_floor_y = 700.0
	fixture.config.ball_vel = Vector2.ZERO
	fixture.deps.viper_jetpack_state.update(0.0, fixture.player, fixture.config, fixture.deps)
	return fixture


func _verify_vertical_reach() -> void:
	# Correct the handoff arithmetic: (200,-150) is outside 210x378 (1.0645).
	# Keep the requested 378px vertical budget, and test those exact offsets too.
	for row in [[Vector2(180.0, -180.0), 210.0], [Vector2(190.0, -150.0), 210.0], [Vector2(200.0, -180.0), 240.0], [Vector2(200.0, -150.0), 240.0]]:
		var offset: Vector2 = row[0]
		var radius: float = row[1]
		var fixture := _reach_fixture(offset, radius)
		ShadowStep.update_lockon(fixture.runtime, fixture.player, fixture.config)
		_expect(offset.length() > radius, "SW-E diagonal counterfactual is outside old circle")
		_expect(fixture.runtime.shadow_lockon_in_range, "SW-E ellipse diagonal eligible offset=%s rx=%.1f" % [offset, radius])
		_activate(fixture)
		var target: Vector2 = fixture.runtime.shadow_windup_target
		_expect(fixture.runtime.shadow_windup_frames > 0.0 and is_equal_approx(target.y, 700.0 + offset.y), "SW-E diagonal homing target y offset=%s actual=%.3f" % [offset, target.y])
		_complete(fixture)
		_expect(fixture.runtime.shadow_hit_consumed and is_equal_approx(fixture.player.y, target.y), "SW-E diagonal production approach reaches target altitude")
		print("[SW-E diagonal] offset=%s rx=%.1f target=%s hit=%s" % [offset, radius, target, fixture.runtime.shadow_hit_consumed])
	for offset in [Vector2(200.0, -150.0), Vector2(200.0, -180.0)]:
		var outside := _reach_fixture(offset)
		ShadowStep.update_lockon(outside.runtime, outside.player, outside.config)
		_expect(not outside.runtime.shadow_lockon_in_range, "SW-E original handoff coordinates are outside default ellipse: %s" % offset)
	for row in [[Vector2(0.0, -377.9), true], [Vector2(0.0, -378.0), true], [Vector2(0.0, -378.1), false], [Vector2(209.9, 0.0), true], [Vector2(210.0, 0.0), true], [Vector2(210.1, 0.0), false], [Vector2(-210.0, 0.0), true], [Vector2(-210.1, 0.0), false]]:
		var fixture := _reach_fixture(row[0])
		ShadowStep.update_lockon(fixture.runtime, fixture.player, fixture.config)
		_expect(fixture.runtime.shadow_lockon_radius == 210.0 and fixture.runtime.shadow_lockon_in_range == row[1], "SW-E ellipse boundary offset=%s expected=%s actual=%s rx=%.1f" % [row[0], row[1], fixture.runtime.shadow_lockon_in_range, fixture.runtime.shadow_lockon_radius])
	# Derive increased distance from the real dash owner.
	var bonus := _reach_fixture(Vector2.ZERO)
	var dash: Object = Dash.new()
	bonus.deps.dash_state = dash
	dash.start(1.0, false, DashBonus.new())
	bonus.runtime.observe_after_movement(1.0 / 60.0, bonus.player, bonus.player, bonus.deps, bonus.config)
	var rx: float = bonus.runtime.shadow_lockon_max_distance
	for scale_y in [1.8 - 0.001, 1.8 + 0.001]:
		bonus.config.ball_pos = bonus.player + Vector2(77.5, 25.0 - rx * scale_y)
		ShadowStep.update_lockon(bonus.runtime, bonus.player, bonus.config)
		_expect(bonus.runtime.shadow_lockon_in_range == (scale_y < 1.8), "SW-E dash bonus scales measured vertical boundary")
	print("[SW-E boundary] default rx=210 ry=378 y_min=347 horizontal=210; measured bonus rx=%.1f ry=%.1f" % [rx, rx * Geometry.SHADOW_STEP_VERTICAL_REACH_RATIO])


func _verify_ellipse_advance() -> void:
	for offset in [Vector2(300.0, -450.0), Vector2(-300.0, -450.0), Vector2(0.0, -450.0)]:
		var fixture := _reach_fixture(offset)
		fixture.deps.viper_jetpack_state.hold_timer = 37.0
		var result := _activate(fixture)
		var norm := sqrt(pow(offset.x / 210.0, 2.0) + pow(offset.y / 378.0, 2.0))
		var expected: Vector2 = fixture.player + offset / norm
		var actual: Vector2 = result.player_pos
		_expect(actual.distance_to(expected) < 0.001, "SW-E 2D destination offset=%s expected=%s actual=%s" % [offset, expected, actual])
		_expect(actual.y < 700.0 and fixture.runtime.shadow_windup_frames == 0.0 and not result.has("ball_vel"), "SW-E 2D fallback rises immediately without guaranteed hit or windup")
		var expected_angle: float = (fixture.config.ball_pos - (actual + Vector2(77.5, 25.0))).angle()
		_expect(absf(angle_difference(fixture.runtime.shadow_kick_angle, expected_angle)) < 0.001 and fixture.runtime.shadow_kick_angle < 0.0, "SW-E 2D kick aims upward toward ball")
		_expect(fixture.runtime.shadow_hologram_target.distance_to(actual + Vector2(77.5, 25.0)) < 0.001, "SW-E hologram target matches projected body destination")
		var owned_y: float = fixture.deps.viper_jetpack_state.get_offset_y()
		_expect(is_equal_approx(owned_y, expected.y - 700.0), "SW-E jetpack ownership expected_offset=%.3f actual=%.3f" % [expected.y - 700.0, owned_y])
		_expect(fixture.deps.viper_jetpack_state.hold_timer == 37.0 and fixture.deps.viper_jetpack_state.particles.is_empty(), "SW-E projection spends no hold/recharge/particle tick")
		var next: Dictionary = fixture.deps.viper_jetpack_state.update(1.0 / 60.0, actual, fixture.config, fixture.deps)
		_expect(is_equal_approx(next.player_pos.y, expected.y + 3.0), "SW-E jetpack next tick retains rise and descends 3px expected=%.3f actual=%.3f" % [expected.y + 3.0, next.player_pos.y])
		print("[SW-E advance] offset=%s destination=%s angle=%.6f owned_y=%.3f next_y=%.3f" % [offset, actual, fixture.runtime.shadow_kick_angle, owned_y, next.player_pos.y])
		for _frame in range(150):
			next = fixture.deps.viper_jetpack_state.update(1.0 / 60.0, next.player_pos, fixture.config, fixture.deps)
		_expect(next.player_pos.y == 700.0 and fixture.deps.viper_jetpack_state.get_offset_y() == 0.0, "SW-E fallback naturally lands")
	for row in [[Vector2(3000.0, -1000.0), 900.0, 605.0], [Vector2(-3000.0, -1000.0), 900.0, 0.0], [Vector2(0.0, -3000.0), 900.0, 350.0], [Vector2(0.0, 1000.0), 210.0, 350.0]]:
		var fixture := _reach_fixture(row[0], row[1])
		var result := _activate(fixture)
		_expect(is_equal_approx(result.player_pos.x, row[2]) and result.player_pos.y >= 0.0 and result.player_pos.y <= 700.0, "SW-E field/ceiling/floor clamp offset=%s actual=%s" % [row[0], result.player_pos])
		if row[0].x == 0.0:
			_expect(result.player_pos.y == (0.0 if row[0].y < 0.0 else 700.0), "SW-E exact ceiling/floor clamp")


func _verify_ellipse_strength() -> void:
	var fixture := _reach_fixture(Vector2(0.0, -350.0))
	_activate(fixture)
	_complete(fixture)
	var size: Vector2 = fixture.runtime.observed_hit_size
	_expect(fixture.runtime.shadow_hit_consumed and fixture.runtime.shadow_lockon_radius == 0.0, "SW-E strength observed at production hit after lockon clear")
	_expect(size.distance_to(Vector2(420.0, 756.0)) < 0.001, "SW-E production hit_size expected=(420,756) actual=%s" % size)
	# The approach normally centers y on the ball. Observe the actual finish_homing
	# argument before probing vertical attenuation; a helper-only size would miss RED5.
	var previous := 2.0
	for dy in [0.0, 100.0, 250.0, 350.0, 378.0, 500.0]:
		var profile := Geometry.shadow_step_hit_profile(Vector2(0.0, -dy), Vector2.ZERO, size, 1.48, 1.96, 10.0, 50.0, 0.4, 2.0)
		var expected := maxf(0.0, 1.0 - dy / 378.0)
		var actual: float = profile.center_t
		_expect(is_equal_approx(actual, expected), "SW-E vertical strength dy=%.1f expected=%.6f actual=%.6f" % [dy, expected, actual])
		_expect(actual >= 0.0 and actual <= 1.0 and actual <= previous, "SW-E strength bounded and monotonic")
		previous = actual
		print("[SW-E strength] observed_size=%s dy=%.1f center_t=%.6f" % [size, dy, actual])


func _verify_real_reader() -> void:
	var fixture := _fixture(Vector2(500.0, 700.0), 6.0)
	var reader: Object = ViperReader.new()
	fixture.deps["input_reader"] = reader
	var event := InputEventKey.new()
	event.keycode = KEY_S
	event.physical_keycode = KEY_S
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	SceneInput.new().handle_unhandled_input(event, InputOwner.new(), Parity.FakeRegistry.new(), Callable(self, "_no_module"), {})
	var result := _activate(fixture)
	_expect(bool(result.get("activated", false)) and not fixture.runtime.shadow_hit_consumed, "GRT-050 scene input -> real Viper reader -> command tracker -> windup")
	_complete(fixture)
	_expect(fixture.runtime.shadow_hit_consumed, "GRT-050 real reader reaches delayed hit")
	event = InputEventKey.new()
	event.keycode = KEY_S
	event.physical_keycode = KEY_S
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	print("[Lockon production-input] raw KEY_S -> BattleSceneInputController -> ViperInputReader -> command tracker -> hit")


func _no_module(_key: String) -> Object:
	return null


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

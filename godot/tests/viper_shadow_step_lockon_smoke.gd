extends SceneTree

const Runtime := preload("res://scripts/characters/viper_skill_runtime.gd")
const Geometry := preload("res://scripts/characters/viper_skill_geometry.gd")
const Controller := preload("res://scripts/characters/viper_player_controller.gd")
const Dash := preload("res://scripts/characters/smasher_dash_state.gd")
const Parity := preload("res://tests/viper_shadow_step_port_smoke.gd")
const ControlDeps := preload("res://scripts/core/battle_update_player_control_deps_builder.gd")
const SceneInput := preload("res://scripts/core/battle_scene_input_controller.gd")
const ViperReader := preload("res://scripts/characters/viper_input_reader.gd")

var failures: Array[String] = []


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
	_verify_fallbacks()
	_verify_observer_and_reset()
	_verify_rng_and_controller()
	_verify_real_reader()
	if failures.is_empty():
		print("viper_shadow_step_lockon_smoke: ok")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _fixture(ball_pos: Vector2, velocity_x: float, origin_x: float = 200.0, player_x: float = 350.0) -> Dictionary:
	var runtime: Object = Runtime.new()
	runtime.dash_origin_pos = Vector2(origin_x, 680.0)
	runtime.dash_origin_valid = true
	runtime.dash_grace_frames = 36.0
	runtime.core_flip_last_dash_start_msec = Time.get_ticks_msec()
	runtime.core_flip_consumed = false
	var reader := Parity.FakeInput.new()
	reader.snapshot["down_pressed"] = true
	return {
		"runtime": runtime, "player": Vector2(player_x, 680.0),
		"config": {"selected_character_type": "viper", "ball_active": true,
			"width": 760.0, "height": 750.0, "play_left": 0.0, "play_right": 760.0,
			"paddle_width": 155.0, "paddle_height": 50.0, "ball_size": 28.6,
			"ball_pos": ball_pos, "ball_vel": Vector2(velocity_x, 8.0),
			"boss_pos": Vector2(380.0, 45.0), "special_gauge": 300.0},
		"deps": {"input_reader": reader, "skill_config": Parity.FakeSkillConfig.new(),
			"skill_state": Parity.FakeSkillState.new(), "audio": Parity.FakeAudio.new(),
			"runtime_perk_state": Parity.FakePerkState.new(), "ball_physics": Parity.FakeBallPhysics.new()}
	}


func _activate(fixture: Dictionary) -> Dictionary:
	return fixture.runtime.try_activate_before_movement(1.0 / 60.0, fixture.player, 300.0, fixture.config, fixture.deps)


func _verify_targets_and_hits() -> void:
	# Handoff formula is paddle CENTER x; convert to Godot top-left coordinates.
	for row in [[500.0, 6.0, 345.0, 1], [380.0, -6.0, 380.0, -1], [500.0, 0.0, 422.5, 1]]:
		var fixture := _fixture(Vector2(row[0], 700.0), row[1])
		var runtime: Object = fixture.runtime
		var result := _activate(fixture)
		_expect(bool(result.get("activated", false)), "a/d activated")
		_expect(result.get("player_pos") == Vector2(row[2], 680.0), "a/d target x=" + str(row[2]))
		_expect(runtime.shadow_hit_consumed and result.has("ball_vel"), "a/d immediate hit returned in activation frame")
		_expect(runtime.shadow_hologram_kick_dir == row[3] and runtime.shadow_wave_dir == row[3] and runtime.phantom_strike_curve_dir == row[3], "a combo directions face ball")
		_expect(runtime.core_flip_ready_msec > 0 and runtime.shadow_marshal_delay_frames == 18.0, "a unchanged core flip and marshal windows")
		_expect(result.get("special_gauge") == 200.0 and fixture.deps.skill_state.triggered == "shadow_step", "a unchanged cost/cooldown owner")
		for _index in range(35):
			runtime.apply_shadow_step_ball_motion(1.0, result, fixture.config, fixture.deps)
			runtime.update_effects(1.0, Time.get_ticks_msec(), fixture.config, fixture.deps)
		_expect(fixture.deps.audio.shadow_kick == 1 and fixture.deps.runtime_perk_state.gold == 16, "g exactly one sound and gold award")
		_expect(runtime.kick_read_event_id == 1 and runtime.marshal_ready, "g single authoritative hit; marshal chain opens")
		print("[Lockon a/d/g] ball_x=%.1f vx=%.1f target_x=%.1f dir=%d hits=%d" % [row[0], row[1], result.player_pos.x, row[3], fixture.deps.audio.shadow_kick])
	for row in [[20.0, 6.0, 0.0, 180.0, 30.0], [740.0, -6.0, 605.0, 430.0, 580.0]]:
		var fixture := _fixture(Vector2(row[0], 700.0), row[1], row[3], row[4])
		var result := _activate(fixture)
		_expect(result.get("player_pos") == Vector2(row[2], 680.0) and fixture.runtime.shadow_hit_consumed, "e wall clamp and hit")
		print("[Lockon e] ball_x=%.1f target_x=%.1f" % [row[0], result.player_pos.x])


func _verify_fallbacks() -> void:
	for row in [[Vector2(700.0, 700.0), 200.0, "b radius"], [Vector2(427.5, 629.0), 200.0, "c vertical"], [Vector2(427.5, 700.0), 350.0, "f zero"]]:
		var fixture := _fixture(row[0], 6.0, row[1])
		var result := _activate(fixture)
		_expect(result.get("player_pos") == Vector2(row[1], 680.0), str(row[2]) + " original return")
		_expect(not fixture.runtime.shadow_hit_consumed and not result.has("ball_vel"), str(row[2]) + " no immediate hit")
		print("[Lockon %s] return_x=%.1f hit=false" % [row[2], result.player_pos.x])
	var capped := _fixture(Vector2(680.0, 700.0), 6.0, 0.0)
	var cap_result := _activate(capped)
	_expect(cap_result.get("player_pos") == Vector2(0.0, 680.0), "h displacement 350 capped at default dash 210")
	var pending := _fixture(Vector2(500.0, 630.0), 6.0)
	var pending_result := _activate(pending)
	_expect(pending_result.get("player_pos") == Vector2(345.0, 680.0) and not pending.runtime.shadow_hit_consumed, "vertical gate may qualify before actual rect overlap")
	_expect(pending.runtime.shadow_wave_active and pending.runtime.shadow_kick_ready, "nonoverlap retains wave/hologram window")
	pending.config.ball_pos = Vector2(500.0, 700.0)
	pending.runtime.shadow_hologram_frames = 12.0
	pending.runtime.apply_shadow_step_ball_motion(1.0, pending.config, pending.config, pending.deps)
	_expect(pending.runtime.shadow_hit_consumed, "pending window later hits")
	print("[Lockon h/pending] cap=210 later_overlap=true")
	var gated := _fixture(Vector2(500.0, 700.0), 6.0)
	gated.deps.input_reader.snapshot["right_pressed"] = true
	_expect(not bool(_activate(gated).get("activated", false)), "lateral input still blocks activation")
	gated.deps.input_reader.snapshot["right_pressed"] = false
	_expect(not bool(_activate(gated).get("activated", false)), "GRT-050 held down does not become delayed activation")
	gated.deps.input_reader.snapshot["down_pressed"] = false
	_activate(gated)
	gated.deps.input_reader.snapshot["down_pressed"] = true
	_expect(bool(_activate(gated).get("activated", false)), "fresh down edge activates after lateral release")
	print("[Lockon input-gate] lateral blocks; held edge discarded; fresh edge accepted")


func _verify_observer_and_reset() -> void:
	var fixture := _fixture(Vector2(400.0, 700.0), 6.0)
	var dash: Object = Dash.new()
	fixture.deps["dash_state"] = dash
	dash.start(1.0, false)
	fixture.runtime.observe_after_movement(1.0 / 60.0, Vector2(200.0, 680.0), Vector2(250.0, 680.0), fixture.deps, fixture.config)
	var snapshot: Dictionary = fixture.runtime.get_snapshot()
	_expect(snapshot.shadow_lockon_active and snapshot.shadow_lockon_radius == 50.0 and not snapshot.shadow_lockon_in_range, "observer starts with real displacement")
	fixture.runtime.observe_after_movement(1.0 / 60.0, Vector2(250.0, 680.0), Vector2(350.0, 680.0), fixture.deps, fixture.config)
	snapshot = fixture.runtime.get_snapshot()
	_expect(snapshot.shadow_lockon_radius == 150.0 and snapshot.shadow_lockon_in_range and snapshot.shadow_lockon_ball_pos == fixture.config.ball_pos, "observer updates presentation each movement frame")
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
		fixture.runtime.call(reset_name)
		snapshot = fixture.runtime.get_snapshot()
		_expect(not snapshot.shadow_lockon_active and not snapshot.shadow_lockon_in_range and snapshot.shadow_lockon_radius == 0.0 and snapshot.shadow_lockon_ball_pos == Vector2.ZERO and snapshot.shadow_lockon_target_x == 0.0, "i " + reset_name)
	print("[Lockon observer/i] active/grace/expiry/reset_round/reset=PASS")
	dash.reset_full()
	dash.start(1.0, false, DashBonus.new())
	fixture.runtime.observe_after_movement(1.0 / 60.0, fixture.player, fixture.player, fixture.deps, fixture.config)
	_expect(is_equal_approx(fixture.runtime.shadow_lockon_max_distance, 570.0), "h effective duration and distance multiplier preserved")
	print("[Lockon h/bonus] duration=20 multiplier=1.5 cap=570")


func _verify_rng_and_controller() -> void:
	var fixture := _fixture(Vector2(500.0, 700.0), 6.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91007
	fixture.deps["rng"] = rng
	var before: int = rng.state
	var controller: Object = Controller.new()
	seed(91007)
	var expected := randi()
	seed(91007)
	var result: Dictionary = controller.update(1.0 / 60.0, 10, fixture.player, 0.0, fixture.config, fixture.deps.merged({"viper_skill_runtime": fixture.runtime}))
	_expect(rng.state == before and randi() == expected, "j instance and global RNG unchanged")
	_expect(result.get("ball_vel", Vector2.ZERO).y < 0.0 and result.get("player_collision_cooldown", 0.0) >= 6.0 and result.get("runtime_perk_gold", 0) == 16, "controller retains velocity/cooldown/gold hit result")
	print("[Lockon j/controller] RNG unchanged; hit result propagated")
	var physics := DampenedPhysics.new()
	var registry := Parity.FakeRegistry.new()
	registry.instances["ball_physics"] = physics
	var built: Dictionary = ControlDeps.new().build_deps(registry, "viper")
	_expect(built.get("ball_physics") == physics, "production activation deps include dampening owner")
	fixture = _fixture(Vector2(500.0, 700.0), 60.0)
	fixture.deps["ball_physics"] = built.ball_physics
	result = _activate(fixture)
	_expect(physics.calls == 1 and is_equal_approx(result.ball_vel.length(), Vector2(60.0, 8.0).length() * 1.25), "same-frame hit preserves dampened multiplier")
	print("[Lockon dampening] production deps and hit multiplier=PASS")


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
	_expect(bool(result.get("activated", false)) and fixture.runtime.shadow_hit_consumed, "GRT-050 scene input -> real Viper reader -> command tracker -> same-frame hit")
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

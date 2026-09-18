extends SceneTree

# 피드백29-4 (2026-09-18): 세린 혈영참(dark_blade) 발동부터 검기 발사까지 공의 진행 속도 50%, 발사 프레임에 원상복구.
#  - 채널: viper_skill_runtime.get_ball_collision_context()["ball_motion_step_multiplier"] (월담야습 잠입 감속과 같은 스텝 배율).
#    속도 벡터는 손대지 않으므로 "원상복구" 는 배율이 1.0 으로 돌아오는 것으로 끝난다.
#  - 실제 모션 런타임(_start_blade_motion → try_activate_before_movement)으로 회전·감속·발사를 돌려 배율 전이를 본다.
#  - 월영참(blade_rush, 비다크)·비활성·발사 후에는 1.0. 월담야습의 비활성 1.0 이 감속을 덮어쓰지 않는다.
#  - 이벤트 처리기의 스텝은 그 배율만큼 이동을 줄인다(채널 소비 경로).
const ViperSkillRuntime := preload("res://scripts/characters/viper_skill_runtime.gd")
const BallMotionEventProcessor := preload("res://scripts/ball/ball_motion_event_processor.gd")

var _failures: Array[String] = []


class FakeInput:
	var snapshot := {"left_pressed": false, "right_pressed": false, "up_pressed": false, "down_pressed": false, "direction": 0.0}

	func get_snapshot() -> Dictionary:
		return snapshot


class FakeSkillConfig:
	func is_skill_equipped(skill_name: String) -> bool:
		return skill_name in ["blade_rush", "dark_blade", "marshal_kick"]

	func get_skill_cost(skill_name: String) -> float:
		return {"blade_rush": 200.0, "dark_blade": 150.0, "marshal_kick": 80.0}.get(skill_name, 0.0)


class FakeSkillState:
	func trigger_configured_cooldown(_skill_name: String, _now_msec: int, _skill_config: Object) -> void:
		pass

	func get_configured_cooldown_remaining(_skill_name: String, _now_msec: int, _skill_config: Object) -> float:
		return 0.0


class FakeAudio:
	func play_viper_blade_spin() -> void:
		pass

	func stop_viper_blade_spin() -> void:
		pass

	func play_viper_blade() -> void:
		pass


class FakeOrbHud:
	func trigger_gauge_spin(_now_msec: int) -> void:
		pass


class FakeFeedback:
	func set_screen_shake(_duration: float, _amount: float) -> void:
		pass

	func max_screen_shake(_duration: float, _amount: float) -> void:
		pass


class FakeJetpack:
	var airborne := true

	func is_airborne(_threshold: float = 10.0) -> bool:
		return airborne

	func force_land(_deps: Dictionary = {}) -> void:
		airborne = false

	func get_ball_collision_context(player_pos: Vector2 = Vector2.ZERO, _paddle_size: Vector2 = Vector2.ZERO) -> Dictionary:
		return {"player_pos": player_pos, "player_y": player_pos.y, "viper_jetpack_offset_y": 0.0, "viper_jetpack_floor_y": 680.0}


class FakePerkState:
	func get_runtime_skill_level(_skill_id: String) -> int:
		return 0

	func award_gold(amount: int) -> int:
		return amount


class MotionProbe:
	var displacement := Vector2.ZERO

	func step(ball_pos: Vector2, effective_move: Vector2, _ball_vel: Vector2, _context: Dictionary) -> Dictionary:
		displacement = effective_move
		return {"event": "none", "ball_pos": ball_pos + effective_move}


func _init() -> void:
	_state_predicate()
	_real_motion_transition()
	_step_channel_consumes_multiplier()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback29_dark_blade_windup_slow_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _deps() -> Dictionary:
	return {
		"input_reader": FakeInput.new(), "skill_config": FakeSkillConfig.new(), "skill_state": FakeSkillState.new(), "audio": FakeAudio.new(),
		"orb_hud_state": FakeOrbHud.new(), "feedback": FakeFeedback.new(), "viper_jetpack_state": FakeJetpack.new(), "viper_skill_runtime": null,
		"runtime_perk_state": FakePerkState.new(),
	}


func _config() -> Dictionary:
	return {
		"selected_character_type": "viper", "ball_active": true, "width": 760.0, "height": 750.0, "play_left": 0.0, "play_right": 760.0,
		"paddle_width": 155.0, "paddle_height": 50.0, "player_floor_y": 680.0, "player_paddle_size": Vector2(155.0, 50.0), "ball_size": 28.6,
		"special_gauge": 500.0, "ball_pos": Vector2(380.0, 120.0), "ball_vel": Vector2(3.0, -6.0),
	}


func _multiplier(runtime: Object) -> float:
	return float(runtime.get_ball_collision_context().get("ball_motion_step_multiplier", 1.0))


func _state_predicate() -> void:
	var runtime: Object = ViperSkillRuntime.new()
	_expect(is_equal_approx(_multiplier(runtime), 1.0) and not runtime.is_dark_blade_windup_active(), "idle runtime publishes a neutral step multiplier")
	runtime.blade_motion_active = true
	runtime.blade_dark_mode = true
	for phase in [0, 1]:
		runtime.blade_motion_phase = phase
		_expect(is_equal_approx(_multiplier(runtime), ViperSkillRuntime.DARK_BLADE_WINDUP_BALL_MOTION_MULTIPLIER) and runtime.is_dark_blade_windup_active(), "dark blade phase %d (windup) halves the ball step" % phase)
	runtime.blade_motion_phase = 2
	_expect(is_equal_approx(_multiplier(runtime), 1.0) and not runtime.is_dark_blade_windup_active(), "dark blade phase 2 (after launch) restores the ball step")
	runtime.blade_motion_phase = 0
	runtime.blade_dark_mode = false
	_expect(is_equal_approx(_multiplier(runtime), 1.0), "moon shadow slash (blade_rush) windup never slows the ball")
	runtime.blade_dark_mode = true
	runtime.blade_motion_active = false
	_expect(is_equal_approx(_multiplier(runtime), 1.0), "inactive blade motion never slows the ball")
	_expect(is_equal_approx(ViperSkillRuntime.DARK_BLADE_WINDUP_BALL_MOTION_MULTIPLIER, 0.5), "windup multiplier is 50 percent")
	# 월담야습이 비활성으로 1.0 을 합쳐도 감속이 살아남는다(합치기 뒤에 곱한다).
	runtime.blade_motion_active = true
	runtime.blade_motion_phase = 1
	var context: Dictionary = runtime.get_ball_collision_context()
	_expect(is_equal_approx(float(context.get("ball_motion_step_multiplier", 1.0)), 0.5) and bool(context.get("player_guard_available", false)), "wall-leap's idle multiplier does not erase the windup slow")


func _real_motion_transition() -> void:
	var runtime: Object = ViperSkillRuntime.new()
	var deps := _deps()
	var config := _config()
	var player_pos := Vector2(302.5, 560.0)
	var result: Dictionary = runtime._start_blade_motion(player_pos, 500.0, config, deps, true, Time.get_ticks_msec())
	player_pos = result.get("player_pos", player_pos)
	_expect(is_equal_approx(_multiplier(runtime), 0.5), "activation frame already slows the ball (%.2f)" % _multiplier(runtime))
	var slowed_frames := 0
	var launch_frame := -1
	var restored_on_launch := false
	for frame in range(200):
		config["player_speed"] = float(result.get("player_speed", 0.0))
		result = runtime.try_activate_before_movement(1.0 / 60.0, player_pos, float(result.get("special_gauge", 300.0)), config, deps)
		player_pos = result.get("player_pos", player_pos)
		var snap: Dictionary = runtime.get_snapshot()
		var fired: bool = bool(snap.get("blade_projectile_active", false))
		var multiplier := _multiplier(runtime)
		if launch_frame < 0:
			if fired:
				launch_frame = frame
				restored_on_launch = is_equal_approx(multiplier, 1.0)
			else:
				slowed_frames += 1 if is_equal_approx(multiplier, 0.5) else 0
				_expect(is_equal_approx(multiplier, 0.5), "ball stays at half step until the blade fires (frame %d: %.2f)" % [frame, multiplier])
		elif int(snap.get("blade_motion_phase", -1)) == 2:
			_expect(is_equal_approx(multiplier, 1.0), "ball step stays restored after the launch (frame %d)" % frame)
		if launch_frame >= 0 and frame > launch_frame + 5:
			break
	_expect(launch_frame > 10 and slowed_frames == launch_frame, "the whole windup (%d frames) ran at half step before the launch at frame %d" % [slowed_frames, launch_frame])
	_expect(restored_on_launch, "the launch frame itself restores the full ball step")


func _step_channel_consumes_multiplier() -> void:
	var processor := BallMotionEventProcessor.new()
	var probe := MotionProbe.new()
	var scene := {"ball_pos": Vector2(300.0, 300.0), "ball_vel": Vector2(6.0, -8.0), "ball_impact_boost": 1.0}
	processor.step_motion(scene, 1.0, {"ball_motion_step_multiplier": ViperSkillRuntime.DARK_BLADE_WINDUP_BALL_MOTION_MULTIPLIER}, {"motion_stepper": probe}, {})
	_expect(is_equal_approx(probe.displacement.length(), 5.0) and is_equal_approx((scene["ball_vel"] as Vector2).length(), 10.0), "half multiplier halves the step and leaves the velocity intact")
	processor.step_motion(scene, 1.0, {"ball_motion_step_multiplier": 1.0}, {"motion_stepper": probe}, {})
	_expect(is_equal_approx(probe.displacement.length(), 10.0), "unit multiplier restores the full step")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

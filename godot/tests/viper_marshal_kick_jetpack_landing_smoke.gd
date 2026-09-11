extends SceneTree

# 선풍각(SW-C 상승) 뒤 무영발 연계에서 착지 후 캐릭터가 다시 위로 순간이동하는 회귀 씰.
# 세로 위치 소유자는 viper_jetpack_state 인데, 무영발이 프레임을 handled 로 가져가는 동안
# 컨트롤러가 제트팩 update 를 건너뛰어 offset_y 가 상승 값에 얼어 있다. 무영발 복귀는
# player_floor_y 로 내려오므로, 복귀 완료 다음 프레임에 제트팩이 floor + 얼어 있던 offset
# 을 다시 대입하면 캐릭터가 공중으로 튀어오른다.

const Runtime := preload("res://scripts/characters/viper_skill_runtime.gd")
const Controller := preload("res://scripts/characters/viper_player_controller.gd")
const Parity := preload("res://tests/viper_shadow_step_port_smoke.gd")
const Jetpack := preload("res://scripts/characters/viper_jetpack_state.gd")
const BallMotion := preload("res://scripts/ball/ball_frame_motion_controller.gd")

const FLOOR_Y := 680.0

var failures: Array[String] = []


func _init() -> void:
	_verify_shadow_step_lift_then_marshal_lands()
	_verify_marshal_return_lands_frozen_offset()
	_verify_marshal_from_floor_keeps_floor()
	if failures.is_empty():
		print("viper_marshal_kick_jetpack_landing_smoke: ok")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _fixture(ball_pos: Vector2, player_x: float = 350.0) -> Dictionary:
	var runtime: Object = Runtime.new()
	runtime.dash_origin_pos = Vector2(200.0, FLOOR_Y)
	runtime.dash_origin_valid = true
	runtime.dash_grace_frames = 36.0
	runtime.core_flip_last_dash_start_msec = Time.get_ticks_msec()
	runtime.core_flip_consumed = false
	var reader := Parity.FakeInput.new()
	var jetpack: Object = Jetpack.new()
	jetpack.update(0.0, Vector2(player_x, FLOOR_Y), {"player_floor_y": FLOOR_Y}, {})
	return {
		"runtime": runtime, "player": Vector2(player_x, FLOOR_Y),
		"config": {"selected_character_type": "viper", "ball_active": true,
			"width": 760.0, "height": 750.0, "play_left": 0.0, "play_right": 760.0, "player_floor_y": FLOOR_Y,
			"paddle_width": 155.0, "paddle_height": 50.0, "ball_size": 28.6,
			"ball_pos": ball_pos, "ball_vel": Vector2.ZERO,
			"boss_pos": Vector2(380.0, 45.0), "special_gauge": 300.0},
		"deps": {"input_reader": reader, "skill_config": Parity.FakeSkillConfig.new(),
			"skill_state": Parity.FakeSkillState.new(), "audio": Parity.FakeAudio.new(),
			"runtime_perk_state": Parity.FakePerkState.new(), "ball_physics": Parity.FakeBallPhysics.new(),
			"viper_jetpack_state": jetpack, "viper_skill_runtime": runtime}
	}


# Production owner path: viper_player_controller decides whether the jetpack ticks.
func _tick(fixture: Dictionary) -> Dictionary:
	var result: Dictionary = Controller.new().update(1.0 / 60.0, 10, fixture.player, 0.0, fixture.config, fixture.deps)
	fixture.player = result.player_pos
	fixture.config.merge(result, true)
	fixture.config.special_gauge = 300.0
	fixture.config.player_pos = fixture.player
	var scene: Dictionary = fixture.config.duplicate()
	BallMotion.new().apply_viper_chaos_spear(scene, 1.0, fixture.config, fixture.deps)
	fixture.config.merge(scene, true)
	fixture.player = scene.player_pos
	fixture.config.ball_pos += fixture.config.ball_vel
	fixture.runtime.update_effects(1.0, Time.get_ticks_msec(), fixture.config, fixture.deps)
	return result


func _press_s(fixture: Dictionary, pressed: bool) -> void:
	fixture.deps.input_reader.snapshot["down_pressed"] = pressed


func _verify_shadow_step_lift_then_marshal_lands() -> void:
	# 높은 공(540) 을 선풍각 유도로 맞히면 SW-C 가 제트팩 offset 으로 몸을 띄운다.
	var fixture := _fixture(Vector2(500.0, 540.0))
	_press_s(fixture, true)
	var activation: Dictionary = _tick(fixture)
	_expect(bool(activation.get("activated", false)) and fixture.runtime.shadow_step_homing, "shadow step homing activates against the high ball")
	_press_s(fixture, false)
	for _frame in range(12):
		if fixture.runtime.shadow_hit_consumed:
			break
		_tick(fixture)
	_expect(fixture.runtime.shadow_hit_consumed, "shadow step windup lands the hit")
	var lifted_offset: float = fixture.deps.viper_jetpack_state.get_offset_y()
	_expect(lifted_offset < -100.0 and fixture.player.y < 580.0, "SW-C lift leaves the body high (offset=%.1f y=%.1f)" % [lifted_offset, fixture.player.y])
	# 공을 무영발 사거리 안에 고정해 실제 타격 연계를 재현한다.
	fixture.config.ball_vel = Vector2.ZERO
	fixture.config.ball_pos = Vector2(560.0, 430.0)
	# 무영발 창이 열릴 때까지(마샬 딜레이 18f) 자연 하강한다.
	for _frame in range(40):
		if fixture.runtime.marshal_ready:
			break
		_tick(fixture)
	_expect(fixture.runtime.marshal_ready, "shadow step hit opens the marshal kick window")
	var pre_marshal_offset: float = fixture.deps.viper_jetpack_state.get_offset_y()
	_expect(pre_marshal_offset < -40.0, "body is still airborne when the marshal window opens (offset=%.1f)" % pre_marshal_offset)
	_press_s(fixture, true)
	var marshal_start: Dictionary = _tick(fixture)
	_expect(bool(marshal_start.get("activated", false)) and str(marshal_start.get("skill_name", "")) == "marshal_kick", "S in the window starts marshal kick from mid-air")
	_press_s(fixture, false)
	var marshal_hit := false
	var frames := 0
	while fixture.runtime.marshal_active and frames < 400:
		_tick(fixture)
		frames += 1
		marshal_hit = marshal_hit or bool(fixture.runtime.marshal_ball_hit)
	_expect(not fixture.runtime.marshal_active, "marshal kick finishes its return within budget (frames=%d)" % frames)
	_expect(marshal_hit, "marshal kick charge hits the parked ball")
	_expect(is_equal_approx(fixture.player.y, FLOOR_Y), "marshal return ends on the floor (y=%.1f)" % fixture.player.y)
	# 핵심: 복귀 완료 다음 프레임에 제트팩이 다시 위치를 소유해도 바닥이어야 한다.
	_tick(fixture)
	_expect(is_equal_approx(fixture.player.y, FLOOR_Y), "no upward teleport after marshal return (y=%.1f, jetpack offset=%.1f)" % [fixture.player.y, fixture.deps.viper_jetpack_state.get_offset_y()])
	_expect(fixture.deps.viper_jetpack_state.get_offset_y() == 0.0, "jetpack offset is landed with the marshal return")
	for _frame in range(5):
		_tick(fixture)
	_expect(is_equal_approx(fixture.player.y, FLOOR_Y), "body stays on the floor afterwards (y=%.1f)" % fixture.player.y)
	print("[marshal landing] lift_offset=%.1f pre_marshal_offset=%.1f marshal_frames=%d hit=%s post_y=%.1f" % [lifted_offset, pre_marshal_offset, frames, str(marshal_hit), fixture.player.y])


func _verify_marshal_return_lands_frozen_offset() -> void:
	# 직접 레그: 어떤 경로로든 제트팩 offset 이 남은 채 무영발이 끝나면 착지해야 한다.
	var fixture := _fixture(Vector2(560.0, 430.0))
	fixture.deps.viper_jetpack_state.set_offset_y(-120.0)
	fixture.player.y = FLOOR_Y - 120.0
	fixture.runtime.open_marshal_kick_window(true, false)
	_press_s(fixture, true)
	var start: Dictionary = _tick(fixture)
	_expect(str(start.get("skill_name", "")) == "marshal_kick" and fixture.runtime.marshal_active, "direct leg starts marshal kick")
	_press_s(fixture, false)
	var frames := 0
	while fixture.runtime.marshal_active and frames < 400:
		_tick(fixture)
		frames += 1
	_expect(not fixture.runtime.marshal_active and is_equal_approx(fixture.player.y, FLOOR_Y), "direct leg returns to the floor")
	_expect(fixture.deps.viper_jetpack_state.get_offset_y() == 0.0, "direct leg lands the jetpack offset at return completion")
	_tick(fixture)
	_expect(is_equal_approx(fixture.player.y, FLOOR_Y), "direct leg: next owner frame keeps the floor (y=%.1f)" % fixture.player.y)


func _verify_marshal_from_floor_keeps_floor() -> void:
	# 역레그: 바닥에서 시작한 무영발은 원래대로 바닥으로 돌아오고 offset 은 0 그대로다.
	var fixture := _fixture(Vector2(560.0, 430.0))
	fixture.runtime.open_marshal_kick_window(true, false)
	_press_s(fixture, true)
	_tick(fixture)
	_press_s(fixture, false)
	var frames := 0
	while fixture.runtime.marshal_active and frames < 400:
		_tick(fixture)
		frames += 1
	_tick(fixture)
	_expect(is_equal_approx(fixture.player.y, FLOOR_Y) and fixture.deps.viper_jetpack_state.get_offset_y() == 0.0, "floor marshal kick stays grounded before and after return")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

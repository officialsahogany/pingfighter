extends SceneTree

# 혈영참 보스 가드 감속(2026-09-19): 세린 혈영참 검기에 맞아 날아간 공을 상대(보스)가 가드하면 되돌아오는 공 속도 일시 −40%.
# 무장 = 혈영참(dark_mode) 검기가 공을 때리는 순간(viper_skill_blade_motion_runtime.apply_hit). 월영참(air)은 무장하지 않는다.
# 소비·해제·캡 후속은 검기탄(피드백28 B1)과 같은 blade_carry_guard_slow 레인(feedback28_blade_guard_slow_smoke)을 탄다.
const BallFixture := preload("res://tests/support/hud_obstacle_fixture.gd")
const BallUpdateController := preload("res://scripts/ball/ball_update_controller.gd")
const PaddleBounceController := preload("res://scripts/ball/paddle_bounce_controller.gd")
const PaddleBounceState := preload("res://scripts/ball/paddle_bounce_state.gd")
const ViperRuntime := preload("res://scripts/characters/viper_skill_runtime.gd")
const Ricochet := preload("res://scripts/characters/viper_skill_ricochet_slash_runtime.gd")

var _failures: Array[String] = []


class FakeMotionStepper:
	func step(ball_pos: Vector2, motion_delta: Vector2, _ball_vel: Vector2, _context: Dictionary) -> Dictionary:
		return {"ball_pos": ball_pos + motion_delta, "event": "none"}


class FakeAudio:
	func play_paddle_hit(_source_x: float = 380.0) -> void:
		pass


class FakeFeedback:
	func trigger_gauge_flash() -> void:
		pass

	func set_screen_shake(_duration: float, _amount: float) -> void:
		pass

	func max_screen_shake(_duration: float, _amount: float) -> void:
		pass


class FakePerkState:
	var gold := 0

	func get_runtime_skill_level(_skill_id: String) -> int:
		return 0

	func award_gold(amount: int) -> int:
		gold += max(0, amount)
		return gold


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_direct_hit_arms_dark_only()
	_production_projectile_hit_arms()
	_boss_guard_after_dark_hit_returns_60_percent()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("viper_dark_blade_guard_slow_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _hit_deps(runtime: Object) -> Dictionary:
	return {
		"audio": FakeAudio.new(),
		"feedback": FakeFeedback.new(),
		"runtime_perk_state": FakePerkState.new(),
		"motion_stepper": FakeMotionStepper.new(),
		"paddle_bounce_controller": PaddleBounceController.new(),
		"paddle_bounce_state": PaddleBounceState.new(),
		"viper_skill_runtime": runtime,
	}


func _hit_context() -> Dictionary:
	return {
		"selected_character_type": "viper",
		"ball_active": true,
		"width": 760.0,
		"height": 750.0,
		"play_left": 0.0,
		"play_right": 760.0,
		"ball_size": 28.6,
		"player_pos": Vector2(302.5, 650.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"paddle_width": 155.0,
		"paddle_height": 50.0,
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
		"special_gauge": 500.0,
		"max_ball_speed": 26.0,
	}


# 검기가 공을 때리는 순간(apply_hit)을 직접 구동: dark_mode(혈영참)만 무장하고 air(월영참)는 무장하지 않는다.
func _apply_hit(dark_mode: bool) -> Object:
	var runtime: Object = ViperRuntime.new()
	var deps := _hit_deps(runtime)
	var scene := {"ball_pos": Vector2(380.0, 420.0), "ball_vel": Vector2(0.0, -8.0), "ball_impact_boost": 1.0, "player_collision_cooldown": 0.0}
	var context: Dictionary = _hit_context()
	context.merge(scene, true)
	var result: Dictionary = runtime.call("_apply_blade_hit", scene, context, deps, dark_mode, true, false, false, 1.0)
	_expect(result.has("ball_vel") and Vector2(result.ball_vel).y < 0.0, "%s hit launches the ball upward" % ("dark" if dark_mode else "air"))
	# 검기 벽 뱅크샷(2026-09-22)은 타격 뒤 120프레임 동안 공을 벽 쪽 포물선으로 돌린다. 이 씰은 가드 감속 레인만 보므로
	# 합성 재발사 궤도가 휘지 않게 레인을 접는다(뱅크샷 자체는 viper_blade_wall_bank_shot_smoke 가 봉인).
	runtime.clear_blade_wall_bank_shot()
	return runtime


func _direct_hit_arms_dark_only() -> void:
	var dark: Object = _apply_hit(true)
	_expect(dark.blade_carry_guard_slow_pending, "Blood-Shadow Slash (dark) blade hit arms the boss-guard slow")
	_expect(not dark.is_blade_guard_return_slow_active(), "arming alone does not open the 60% return cap before the boss guards")
	var air: Object = _apply_hit(false)
	_expect(not air.blade_carry_guard_slow_pending, "Moon Shadow Slash (air) blade hit does not arm the boss-guard slow")


# 실제 공 프레임 경로: 활성 혈영참 검기(blade_projectile_active + blade_dark_mode)가 BallUpdateController 한 틱 안에서 공과 겹쳐 맞히면 무장.
func _production_projectile_hit_arms() -> void:
	for dark_mode in [true, false]:
		var ball := BallFixture.new()
		ball.context["selected_character_type"] = "viper"
		ball.deps["paddle_bounce_controller"] = PaddleBounceController.new()
		ball.deps["paddle_bounce_state"] = PaddleBounceState.new()
		ball.deps["runtime_perk_state"] = FakePerkState.new()
		var runtime: Object = ViperRuntime.new()
		ball.deps["viper_skill_runtime"] = runtime
		ball.registry.modules["viper_skill_runtime"] = runtime
		var ball_pos := Vector2(500.0, 400.0)
		runtime.blade_projectile_active = true
		runtime.blade_dark_mode = dark_mode
		runtime.blade_projectile_pos = ball_pos + Vector2(0.0, 30.0)
		runtime.blade_projectile_start_y = ball_pos.y + 30.0
		runtime.blade_projectile_target_y = 60.0
		runtime.blade_projectile_width = ViperRuntime.BLADE_BASE_WIDTH
		ball.launch(ball_pos, Vector2(0.0, -8.0))
		_expect(runtime.blade_projectile_hit_ball, "%s projectile overlapping the ball registers the hit on the production ball frame" % ("dark" if dark_mode else "air"))
		if dark_mode:
			_expect(runtime.blade_carry_guard_slow_pending, "production dark projectile hit arms the boss-guard slow")
		else:
			_expect(not runtime.blade_carry_guard_slow_pending, "production air projectile hit leaves the boss-guard slow unarmed")


func _boss_hit(runtime: Object) -> Dictionary:
	var ball := BallFixture.new()
	ball.deps["paddle_bounce_controller"] = PaddleBounceController.new()
	ball.deps["paddle_bounce_state"] = PaddleBounceState.new()
	ball.deps["viper_skill_runtime"] = runtime
	ball.registry.modules["viper_skill_runtime"] = runtime
	var boss_pos: Vector2 = ball.context.boss_pos
	# 느린 공(속도 8): 되돌아오는 속도가 상한 아래라 −40% 가 그대로 보인다(feedback28 씰과 같은 조건).
	var result: Dictionary = ball.launch(Vector2(boss_pos.x + 50.0, boss_pos.y + 40.0 + 30.0), Vector2(1.0, -8.0))
	var event := str(result.get("event", ""))
	for frame in range(12):
		if event == "boss_paddle":
			break
		result = ball.tick()
		event = str(result.get("event", ""))
	return {"vel": Vector2(ball.context.ball_vel), "event": event}


# 혈영참 타격으로 무장된 런타임 vs 월영참 타격(무장 없음) 런타임: 같은 보스 가드에서 되돌아오는 속도가 0.6배.
func _boss_guard_after_dark_hit_returns_60_percent() -> void:
	var dark_runtime: Object = _apply_hit(true)
	var air_runtime: Object = _apply_hit(false)
	var slowed := _boss_hit(dark_runtime)
	var plain := _boss_hit(air_runtime)
	var slow_vel: Vector2 = slowed.vel
	var plain_vel: Vector2 = plain.vel
	_expect(str(slowed.event) == "boss_paddle" and str(plain.event) == "boss_paddle" and slow_vel.y > 0.0 and plain_vel.y > 0.0, "both boss hits return the ball downward (%s / %s)" % [slow_vel, plain_vel])
	_expect(is_equal_approx(slow_vel.length(), plain_vel.length() * Ricochet.GUARD_RETURN_SPEED_SCALE), "boss guard after a Blood-Shadow Slash hit returns at 60%% of the plain return (%.2f vs %.2f)" % [slow_vel.length(), plain_vel.length()])
	_expect(not dark_runtime.blade_carry_guard_slow_pending and dark_runtime.is_blade_guard_return_slow_active(), "the slow is consumed by that one boss guard and keeps the return cap at 60%% until the player hits")
	_expect(not air_runtime.is_blade_guard_return_slow_active(), "the Moon Shadow Slash control never opens the 60% cap")

extends SceneTree

# 피드백28 B1(2026-09-17): 세린 검기탄 발사 후 검기가 공을 끌고 가다 상대(보스)가 가드했을 때 되돌아오는 공 속도 일시 −40%.
# 무장 = 보스 앞에서 끌던 공을 놓는 순간(carry release, boss_overlap/boss_hit). 소비 = 다음 보스 패들 타격 1회(0.6배).
# 해제 = 플레이어 패들 타격, 라운드 리셋. 무장 없이는 보스 반사 속도 무변.
const Support := preload("res://tests/wall_leap_test_support.gd")
const BallFixture := preload("res://tests/support/hud_obstacle_fixture.gd")
const BallUpdate := preload("res://scripts/ball/ball_update_controller.gd")
const BallPhysics := preload("res://scripts/ball/ball_physics.gd")
const WallBounce := preload("res://scripts/ball/wall_bounce_controller.gd")
const ViperRuntime := preload("res://scripts/characters/viper_skill_runtime.gd")
const Ricochet := preload("res://scripts/characters/viper_skill_ricochet_slash_runtime.gd")
const PaddleBounceController := preload("res://scripts/ball/paddle_bounce_controller.gd")
const PaddleBounceState := preload("res://scripts/ball/paddle_bounce_state.gd")

var support := Support.new()
var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_flag_api()
	_carry_release_at_boss_arms()
	_boss_guard_slows_once()
	_player_hit_clears()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback28_blade_guard_slow_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _flag_api() -> void:
	_expect(is_equal_approx(Ricochet.GUARD_RETURN_SPEED_SCALE, 0.6), "guard return scale 0.6 (−40%)")
	var runtime: Object = ViperRuntime.new()
	_expect(not runtime.consume_blade_carry_guard_slow(), "idle: nothing to consume")
	runtime.arm_blade_carry_guard_slow()
	_expect(runtime.consume_blade_carry_guard_slow() and not runtime.consume_blade_carry_guard_slow(), "armed flag is consumed exactly once")
	runtime.arm_blade_carry_guard_slow()
	runtime.clear_blade_carry_guard_slow()
	_expect(not runtime.consume_blade_carry_guard_slow(), "clear drops the armed flag")
	runtime.arm_blade_carry_guard_slow()
	runtime.reset_round()
	_expect(not runtime.blade_carry_guard_slow_pending, "round reset clears the armed flag")


func _fixture() -> Dictionary:
	var f := support.make_fixture(500.0)
	f.skill_config.equipped_skills = ["ricochet_slash", "blade_rush", "shadow_step", "dual_glitch", "wall_leap_raid"]
	return f


func _projectile(f: Dictionary, pos: Vector2, velocity: Vector2) -> Dictionary:
	var p := {"pos": pos, "vel": velocity, "life_frames": 96.0, "ball_hit_cooldown": 0.0, "gauge_awarded": false, "boss_hit": false, "trail": []}
	f.runtime.ricochet_slash_state.projectiles.append(p)
	return p


func _push_scene(f: Dictionary, p: Dictionary) -> Dictionary:
	var direction: Vector2 = p.vel.normalized()
	var along := 32.0 + 40.3
	return {"ball_active": true, "ball_pos": p.pos + direction * along, "ball_vel": direction * 8.0, "special_gauge": f.special_gauge, "max_ball_speed": 26.0}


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


func _ball_frame(f: Dictionary, scene: Dictionary) -> void:
	if not f.has("ball_update"):
		f.deps.motion_stepper = CountingStepper.new()
		f.deps.ball_physics = BallPhysics.new()
		f.deps.wall_bounce_controller = WallBounce.new()
		f.deps.audio = null
		f["motion_probe"] = RecordingMotion.new()
		f["ball_update"] = BallUpdate.new()
		f.ball_update.frame_motion_controller = f.motion_probe
	var context: Dictionary = f.context.duplicate()
	context.merge(scene, true)
	var update: Dictionary = f.ball_update.update(1.0 / 60.0, context, f.deps)
	scene.merge(update.get("snapshot", {}), true)


func _carry_release_at_boss_arms() -> void:
	# 검기가 공을 끌다(carrying) 보스와 겹치면 놓는다 → 무장.
	for reason in ["boss_overlap", "boss_hit"]:
		var f := _fixture()
		var p := _projectile(f, Vector2(300, 450), Vector2(21.36115, -17.92413))
		var scene := _push_scene(f, p)
		_ball_frame(f, scene)
		_expect(bool(p.get("carrying", false)) and not f.runtime.blade_carry_guard_slow_pending, "%s: carrying, not armed yet" % reason)
		if reason == "boss_overlap":
			f.context.boss_pos = Vector2(scene.ball_pos) - Vector2(50, 20)
		else:
			f.context.boss_pos = Vector2(p.pos) + Vector2(p.vel) - Vector2(50, 20)
		_ball_frame(f, scene)
		_expect(not f.runtime.ricochet_slash_state.has_carried_ball() and f.runtime.blade_carry_guard_slow_pending, "%s: releasing the carried ball at the boss arms the guard slow" % reason)
	# 벽/수명으로 놓는 건 무장하지 않는다.
	var life := _fixture()
	var lp := _projectile(life, Vector2(300, 450), Vector2(21.36115, -17.92413))
	var life_scene := _push_scene(life, lp)
	_ball_frame(life, life_scene)
	lp.life_frames = 1.0
	_ball_frame(life, life_scene)
	_expect(not life.runtime.ricochet_slash_state.has_carried_ball() and not life.runtime.blade_carry_guard_slow_pending, "a life-out release away from the boss does not arm")


func _boss_hit(armed: bool) -> Dictionary:
	var ball := BallFixture.new()
	ball.deps["paddle_bounce_controller"] = PaddleBounceController.new()
	ball.deps["paddle_bounce_state"] = PaddleBounceState.new()
	var runtime: Object = ViperRuntime.new()
	if armed:
		runtime.arm_blade_carry_guard_slow()
	ball.deps["viper_skill_runtime"] = runtime
	ball.registry.modules["viper_skill_runtime"] = runtime
	var boss_pos: Vector2 = ball.context.boss_pos
	# 느린 공(속도 8): 되돌아오는 속도가 상한(≈11) 아래라 −40% 가 그대로 보인다.
	var result: Dictionary = ball.launch(Vector2(boss_pos.x + 50.0, boss_pos.y + 40.0 + 30.0), Vector2(1.0, -8.0))
	var event := str(result.get("event", ""))
	for frame in range(12):
		if event == "boss_paddle":
			break
		result = ball.tick()
		event = str(result.get("event", ""))
	return {"vel": Vector2(ball.context.ball_vel), "runtime": runtime, "context": ball.context, "event": event}


func _boss_guard_slows_once() -> void:
	var plain := _boss_hit(false)
	var slowed := _boss_hit(true)
	var plain_vel: Vector2 = plain.vel
	var slow_vel: Vector2 = slowed.vel
	_expect(str(plain.event) == "boss_paddle" and str(slowed.event) == "boss_paddle" and plain_vel.y > 0.0 and slow_vel.y > 0.0, "both boss hits return the ball downward (%s / %s)" % [plain_vel, slow_vel])
	_expect(is_equal_approx(slow_vel.length(), plain_vel.length() * Ricochet.GUARD_RETURN_SPEED_SCALE), "the armed guard return is 60%% of the plain return (%.2f vs %.2f)" % [slow_vel.length(), plain_vel.length()])
	_expect(not slowed.runtime.blade_carry_guard_slow_pending and slowed.runtime.is_blade_guard_return_slow_active(), "the slow is consumed by that one boss hit and keeps the return cap at 60%% until the player hits")


func _player_hit_clears() -> void:
	var ball := BallFixture.new()
	ball.deps["paddle_bounce_controller"] = PaddleBounceController.new()
	ball.deps["paddle_bounce_state"] = PaddleBounceState.new()
	var runtime: Object = ViperRuntime.new()
	runtime.arm_blade_carry_guard_slow()
	ball.deps["viper_skill_runtime"] = runtime
	ball.registry.modules["viper_skill_runtime"] = runtime
	var player_pos: Vector2 = ball.context.player_pos
	var result: Dictionary = ball.launch(Vector2(player_pos.x + 77.5, player_pos.y - 30.0), Vector2(0.0, 8.0))
	for frame in range(12):
		if str(result.get("event", "")) == "player_paddle":
			break
		result = ball.tick()
	_expect(str(result.get("event", "")) == "player_paddle" and Vector2(ball.context.ball_vel).y < 0.0, "player paddle returns the ball upward (%s)" % result.get("event", ""))
	_expect(not runtime.blade_carry_guard_slow_pending and not runtime.is_blade_guard_return_slow_active(), "a player hit before the boss guard drops the armed slow")

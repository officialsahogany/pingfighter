extends SceneTree

# 피드백29-5 (2026-09-18): 세린 검기파의 부착은 가장자리 접촉이면 100% 가 아니다.
#  - 굴림(순수 함수): 중앙(가로 비율 < 0.45)은 절대 안 미끄러진다. 가장자리로 갈수록 확률 25%→65%, 시점은 남은 수명의 45~65%.
#  - 실제 부착 경로(생산 ball_update → apply_ball_motion): 굴림이 "미끄러짐" 이면 그 프레임에 붙었던 쪽으로 28° 비스듬히,
#    칼날 속력의 80% 로 놓이고(skip 해제, 자기 스텝 재개), 같은 칼날은 쿨다운 동안 다시 붙지 않는다.
#    굴림이 "안 미끄러짐" 이면 예전처럼 칼날이 필드를 떠날 때까지 붙어 간다. 중앙 접촉은 굴림 자체가 없다(-1).
#  - 보스 앞 해제(피드백28 B1)는 미끄러짐보다 우선한다.
const Support := preload("res://tests/wall_leap_test_support.gd")
const Motion := preload("res://scripts/ball/ball_frame_motion_controller.gd")
const BallUpdate := preload("res://scripts/ball/ball_update_controller.gd")
const BallPhysics := preload("res://scripts/ball/ball_physics.gd")
const WallBounce := preload("res://scripts/ball/wall_bounce_controller.gd")
const Ricochet := preload("res://scripts/characters/viper_skill_ricochet_slash_runtime.gd")

class CountingStepper:
	extends "res://scripts/ball/ball_motion_stepper.gd"
	var calls := 0
	func step(pos: Vector2, movement: Vector2, velocity: Vector2, context: Dictionary) -> Dictionary:
		calls += 1
		return super.step(pos, movement, velocity, context)

class IntensityProbe:
	extends RefCounted
	func register_hit(_who: String) -> void:
		pass
	func get_last_hit_by() -> String:
		return "player"

var support := Support.new()
var _failures: Array[String] = []


func _init() -> void:
	_roll_contract()
	_slip_velocity_contract()
	_center_capture_never_rolls()
	_edge_capture_slips_when_rolled()
	_edge_capture_holds_when_not_rolled()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback29_ricochet_carry_slip_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _roll_contract() -> void:
	_expect(is_zero_approx(Ricochet.carry_slip_chance(0.0)) and is_zero_approx(Ricochet.carry_slip_chance(0.44)), "centre-zone contacts have zero slip chance")
	_expect(is_equal_approx(Ricochet.carry_slip_chance(Ricochet.CARRY_SLIP_EDGE_START), Ricochet.CARRY_SLIP_CHANCE_MIN), "slip chance starts at the minimum on the edge threshold")
	_expect(is_equal_approx(Ricochet.carry_slip_chance(1.0), Ricochet.CARRY_SLIP_CHANCE_MAX), "slip chance peaks at the blade edge")
	_expect(Ricochet.carry_slip_chance(0.6) < Ricochet.carry_slip_chance(0.8) and Ricochet.carry_slip_chance(0.8) < Ricochet.carry_slip_chance(1.0), "slip chance grows toward the edge")
	_expect(Ricochet.CARRY_SLIP_CHANCE_MAX < 1.0 and Ricochet.CARRY_SLIP_CHANCE_MIN > 0.0, "slip never becomes certain nor impossible past the threshold")
	_expect(Ricochet.roll_carry_slip_frames(0.2, 96.0, 0.0, 0.5) < 0.0, "centre contact never slips even on a zero roll")
	_expect(Ricochet.roll_carry_slip_frames(1.0, 96.0, 0.9, 0.5) < 0.0, "edge contact with a high roll keeps the full carry")
	var early: float = Ricochet.roll_carry_slip_frames(1.0, 96.0, 0.1, 0.0)
	var late: float = Ricochet.roll_carry_slip_frames(1.0, 96.0, 0.1, 1.0)
	_expect(is_equal_approx(early, 96.0 * Ricochet.CARRY_SLIP_PROGRESS_MIN) and is_equal_approx(late, 96.0 * Ricochet.CARRY_SLIP_PROGRESS_MAX), "slip timing spans 45..65 percent of the remaining life (%.1f..%.1f)" % [early, late])
	_expect(Ricochet.CARRY_SLIP_PROGRESS_MIN >= 0.4 and Ricochet.CARRY_SLIP_PROGRESS_MAX <= 0.7, "slip happens around the middle of the carry")
	# 남은 부착 길이: 위로 가는 칼날은 천장 이탈이 수명보다 먼저 온다; 옆으로만 가는 칼날은 수명이 상한.
	_expect(is_equal_approx(Ricochet.expected_carry_frames(Vector2(300.0, 500.0), Vector2(0.0, -27.0), 96.0), 20.0), "remaining carry is bounded by the ceiling exit")
	_expect(is_equal_approx(Ricochet.expected_carry_frames(Vector2(300.0, 500.0), Vector2(27.0, 0.0), 96.0), 96.0), "a level blade keeps the life-based bound")


func _slip_velocity_contract() -> void:
	var direction := Vector2(1.0, -1.0).normalized()
	var plus: Vector2 = Ricochet.carry_slip_velocity(direction, 1.0)
	var minus: Vector2 = Ricochet.carry_slip_velocity(direction, -1.0)
	_expect(is_equal_approx(plus.length(), Ricochet.PROJECTILE_SPEED * Ricochet.CARRY_SLIP_SPEED_SCALE), "slip speed is 80 percent of the blade speed")
	_expect(absf(absf(rad_to_deg(direction.angle_to(plus))) - Ricochet.CARRY_SLIP_ANGLE_DEG) < 0.01 and absf(absf(rad_to_deg(direction.angle_to(minus))) - Ricochet.CARRY_SLIP_ANGLE_DEG) < 0.01, "slip leaves 28 deg off the blade axis")
	_expect(plus.dot(direction.orthogonal()) > 0.0 and minus.dot(direction.orthogonal()) < 0.0, "slip side follows the carry_across sign (orthogonal = (y, -x))")


func _fixture() -> Dictionary:
	var f := support.make_fixture(500.0)
	f.skill_config.equipped_skills = ["ricochet_slash", "blade_rush", "shadow_step", "dual_glitch", "wall_leap_raid"]
	f.deps["ball_intensity"] = IntensityProbe.new()
	f.deps.motion_stepper = CountingStepper.new()
	f.deps.ball_physics = BallPhysics.new()
	f.deps.wall_bounce_controller = WallBounce.new()
	f.deps.audio = null
	f["ball_update"] = BallUpdate.new()
	f.ball_update.frame_motion_controller = Motion.new()
	# 보스를 멀리 두어 보스 접촉 해제를 배제한다.
	f.context.boss_pos = Vector2(-2000.0, -2000.0)
	return f


func _projectile(f: Dictionary, pos: Vector2, velocity: Vector2) -> Dictionary:
	var p := {"pos": pos, "vel": velocity, "life_frames": 96.0, "ball_hit_cooldown": 0.0, "gauge_awarded": false, "boss_hit": false, "trail": []}
	f.runtime.ricochet_slash_state.projectiles.append(p)
	return p


# 공을 칼날 캡슐 옆(축에서 tangent_offset, 접촉 반지름 66.3 안)에 둔다: 칼날이 한 스텝 나아간 뒤의 자리 기준.
func _push_scene(f: Dictionary, p: Dictionary, tangent_offset: float) -> Dictionary:
	var direction: Vector2 = p.vel.normalized()
	return {"ball_active": true, "ball_pos": p.pos + p.vel + direction * 20.0 + direction.orthogonal() * tangent_offset,
		"ball_vel": direction * 2.0, "special_gauge": f.special_gauge, "max_ball_speed": 26.0}


func _ball_frame(f: Dictionary, scene: Dictionary) -> void:
	var context: Dictionary = f.context.duplicate()
	context.merge(scene, true)
	var update: Dictionary = f.ball_update.update(1.0 / 60.0, context, f.deps)
	scene.merge(update.get("snapshot", {}), true)
	f.special_gauge = scene.special_gauge


# 칼날을 필드 아래쪽에서 위로 쏘아 필드를 떠나기까지 40프레임 넘게 남기고, 공을 칼날 가로 오프셋에 놓는다.
func _capture(f: Dictionary, tangent_offset: float, rng_seed: int) -> Dictionary:
	var p := _projectile(f, Vector2(300.0, 700.0), Vector2(0.0, -1.0) * Ricochet.PROJECTILE_SPEED)
	var scene := _push_scene(f, p, tangent_offset)
	seed(rng_seed)
	_ball_frame(f, scene)
	_expect(bool(p.get("carrying", false)), "offset %.1f contact carries" % tangent_offset)
	return {"projectile": p, "scene": scene}


func _center_capture_never_rolls() -> void:
	var f := _fixture()
	var captured := _capture(f, 0.0, 7)
	var p: Dictionary = captured.projectile
	_expect(float(p.get("carry_slip_frames", 0.0)) < 0.0, "centre capture stores no slip (%.1f)" % float(p.get("carry_slip_frames", 0.0)))
	var frames := 0
	while bool(p.get("carrying", false)) and frames < 200:
		_ball_frame(f, captured.scene)
		frames += 1
	_expect(frames >= 20 and (p.pos as Vector2).y < -40.0 and not bool(p.get("carry_slipped", false)), "centre capture rides until the blade leaves the field (%d frames)" % frames)


func _find_seed(f_builder: Callable, tangent_offset: float, want_slip: bool) -> Dictionary:
	# 게임플레이 RNG 는 전역 randf: 시드를 훑어 원하는 굴림(미끄러짐/유지)이 나오는 픽스처를 찾는다.
	for rng_seed in range(1, 60):
		var f: Dictionary = f_builder.call()
		var captured := _capture(f, tangent_offset, rng_seed)
		var slip_frames := float((captured.projectile as Dictionary).get("carry_slip_frames", -1.0))
		if (slip_frames >= 0.0) == want_slip:
			captured["fixture"] = f
			captured["seed"] = rng_seed
			return captured
	return {}


func _edge_capture_slips_when_rolled() -> void:
	var found := _find_seed(Callable(self, "_fixture"), 60.0, true)
	_expect(not found.is_empty(), "some seed rolls a slip for an edge capture (offset 60 of 66.3)")
	if found.is_empty():
		return
	var f: Dictionary = found.fixture
	var p: Dictionary = found.projectile
	var scene: Dictionary = found.scene
	var slip_frames := float(p.get("carry_slip_frames", -1.0))
	# 세로로 쏜 칼날: 남은 부착 길이 = 천장 이탈까지(수명 95 보다 짧다). 미끄러짐은 그 길이의 45~65% 지점.
	var expected_carry: float = Ricochet.expected_carry_frames(p.pos, p.vel, float(p.life_frames))
	_expect(expected_carry < float(p.life_frames) and slip_frames >= expected_carry * Ricochet.CARRY_SLIP_PROGRESS_MIN - 0.01 and slip_frames <= expected_carry * Ricochet.CARRY_SLIP_PROGRESS_MAX + 0.01, "stored slip frame lies in the 45..65 percent band of the remaining carry (%.1f of %.1f)" % [slip_frames, expected_carry])
	var frames := 0
	var slipped_frame := -1
	var velocity_at_slip := Vector2.ZERO
	while frames < 200:
		var stepper_calls_before: int = f.deps.motion_stepper.calls
		_ball_frame(f, scene)
		frames += 1
		if not bool(p.get("carrying", true)):
			slipped_frame = frames
			velocity_at_slip = scene.ball_vel
			_expect(bool(p.get("carry_slipped", false)), "release came from the slip path")
			_expect(not bool(scene.get("skip_ball_motion_step", true)) and f.deps.motion_stepper.calls == stepper_calls_before + 1, "slip frame resumes the ball's own step")
			break
	_expect(slipped_frame > 0 and float(slipped_frame) >= slip_frames and float(slipped_frame) <= slip_frames + 1.5, "ball slips at the rolled frame (%d vs %.1f)" % [slipped_frame, slip_frames])
	_expect((p.pos as Vector2).y > -40.0 and float(p.life_frames) > 0.0, "the blade was still alive and inside the field when the ball slipped")
	var expected: Vector2 = Ricochet.carry_slip_velocity((p.vel as Vector2).normalized(), float(p.get("carry_slip_side", 0.0)))
	_expect(velocity_at_slip.distance_to(expected) < 0.05, "slip velocity is the 28 deg / 80 percent release (%s vs %s)" % [velocity_at_slip, expected])
	_expect(float(p.get("carry_slip_side", 0.0)) > 0.0, "positive tangent offset slips toward the positive side")
	_expect(float(p.get("ball_hit_cooldown", 0.0)) >= Ricochet.BALL_HIT_COOLDOWN - 1.0, "slip arms the full re-contact cooldown on that blade")
	for _frame in range(6):
		_ball_frame(f, scene)
	_expect(not bool(p.get("carrying", false)), "the same blade does not recapture the slipping ball right away")


func _edge_capture_holds_when_not_rolled() -> void:
	var found := _find_seed(Callable(self, "_fixture"), 60.0, false)
	_expect(not found.is_empty(), "some seed keeps the full carry for an edge capture")
	if found.is_empty():
		return
	var f: Dictionary = found.fixture
	var p: Dictionary = found.projectile
	var scene: Dictionary = found.scene
	var frames := 0
	while bool(p.get("carrying", false)) and frames < 200:
		_ball_frame(f, scene)
		frames += 1
	_expect(frames >= 20 and (p.pos as Vector2).y < -40.0 and not bool(p.get("carry_slipped", false)), "unrolled edge capture still rides until the blade leaves the field (%d frames)" % frames)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

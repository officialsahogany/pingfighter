extends SceneTree

# 조작 커브 봉인 (득점의 손맛 실험 B3, 2026-09-29, 기본 꺼짐).
#
# 계약:
#  1. 켜지면 플레이어 일반 타구의 꺾임은 접촉 순간 패들 가로 속도로 정해진다: 움직인 쪽으로
#     clamp(v/6, -1, 1) × 14°. 멀쩡한 타구에는 무작위가 없다(시드가 달라도 같은 방향).
#  2. 무작위(30% ±20°)는 빗맞음(|hit|>0.9)과 활주 중·복귀 중 타격에만 남는다. 중앙 옆(5~15%)은 두 번의
#     ±35° 대신 한 번의 ±10°.
#  3. 보스 반환·드라이브는 커브 입력을 무시한다. 온라인 시뮬레이션은 커브 입력을 넘기지 않는다.
#  4. 꺼져 있으면 velocity_step 은 예전 16인자 호출 그대로다: 결과·전역 RNG 소비가 같고, 16인자 가짜
#     resolve_velocity(기존 스모크 8곳)도 깨지지 않는다(GRT-048).

const Experiment := preload("res://scripts/core/scoring_feel_experiment.gd")
const Resolver := preload("res://scripts/ball/paddle_bounce_velocity_resolver.gd")
const BounceState := preload("res://scripts/ball/paddle_bounce_state.gd")
const VelocityStep := preload("res://scripts/ball/paddle_bounce_velocity_step.gd")

const SEEDS := 40

var _failures: Array[String] = []


class DashFake:
	extends RefCounted
	var active := false
	var recovering := false

	func is_active() -> bool:
		return active

	func is_recovering() -> bool:
		return recovering


class LegacyBounceState:
	extends RefCounted
	var calls := 0

	# 기존 스모크들의 가짜와 같은 16인자 서명.
	func resolve_velocity(
		ball_velocity: Vector2,
		_hit_pos: float,
		_is_player: bool,
		_incoming_dx: float,
		_outgoing_direction: float,
		_speed: float,
		_angle_rad: float,
		_drive_activated: bool,
		_accel_scale: float,
		_vertical_bounce_count: int,
		_ball_physics: Object,
		_drive_bounce_state: Object,
		_current_drive_speed_increase: float,
		_current_spin_strength: float,
		_min_ball_speed: float,
		_max_ball_speed: float
	) -> Dictionary:
		calls += 1
		return {"ball_vel": ball_velocity}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_controlled_direction_contract()
	_randomness_scope_contract()
	_mid_zone_contract()
	_boss_and_drive_ignore_contract()
	_velocity_step_contract()
	_online_untouched_contract()
	Experiment.reset_cache_for_test()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("scoring_feel_controlled_curve_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _controlled_direction_contract() -> void:
	var resolver: Object = Resolver.new()
	for case in [[6.0, 32.0], [3.0, 25.0], [0.0, 18.0], [-3.0, 11.0], [12.0, 32.0], [-12.0, 4.0]]:
		var speed: float = float(case[0])
		var expected: float = float(case[1])
		var angles: Array[float] = []
		for seed_value in range(SEEDS):
			angles.append(_player_angle(_resolve(resolver, 0.3, true, false, _control(speed, false), seed_value)))
		_expect(_spread(angles) < 0.01, "paddle speed %.0f: a clean hit has no random curve (spread %.3f)" % [speed, _spread(angles)])
		_expect(absf(angles[0] - expected) < 0.01, "paddle speed %.0f bends the ball to %.1f deg (got %.3f)" % [speed, expected, angles[0]])
	var default_angles: Array[float] = []
	for seed_value in range(SEEDS):
		default_angles.append(_player_angle(_resolve(resolver, 0.3, true, false, {}, seed_value)))
	_expect(_spread(default_angles) > 5.0, "negative control: the default path still rolls its 30%% random curve (spread %.2f)" % _spread(default_angles))


func _randomness_scope_contract() -> void:
	var resolver: Object = Resolver.new()
	var mishit: Array[float] = []
	var scramble: Array[float] = []
	var clean: Array[float] = []
	for seed_value in range(SEEDS):
		mishit.append(_player_angle(_resolve(resolver, 0.6, true, false, _control(0.0, false), seed_value, 0.95)))
		scramble.append(_player_angle(_resolve(resolver, 0.3, true, false, _control(0.0, true), seed_value)))
		clean.append(_player_angle(_resolve(resolver, 0.6, true, false, _control(0.0, false), seed_value)))
	_expect(_spread(mishit) > 5.0, "a mishit off the paddle tip keeps a random curve (spread %.2f)" % _spread(mishit))
	_expect(_spread(scramble) > 5.0, "a dash/recovery hit keeps a random curve (spread %.2f)" % _spread(scramble))
	_expect(_spread(clean) < 0.01, "the same angle hit cleanly has none (spread %.3f)" % _spread(clean))


func _mid_zone_contract() -> void:
	var resolver: Object = Resolver.new()
	var controlled: Array[float] = []
	var legacy: Array[float] = []
	for seed_value in range(SEEDS):
		controlled.append(_player_angle(_resolve(resolver, 0.1, true, false, _control(0.0, false), seed_value)))
		legacy.append(_player_angle(_resolve(resolver, 0.1, true, false, {}, seed_value)))
	var worst := 0.0
	for angle in controlled:
		worst = maxf(worst, absf(angle - 6.0))
	# ±10° 한 번 + 거의 수직일 때의 ±3° 정체 방지 넛지.
	_expect(worst <= 13.01, "controlled mid-zone rotation stays within one +-10 deg roll (worst %.2f)" % worst)
	var legacy_worst := 0.0
	for angle in legacy:
		legacy_worst = maxf(legacy_worst, absf(angle - 6.0))
	_expect(legacy_worst > 20.0, "negative control: the default mid zone still stacks two +-35 deg rolls (worst %.2f)" % legacy_worst)


func _boss_and_drive_ignore_contract() -> void:
	var resolver: Object = Resolver.new()
	for seed_value in range(8):
		var boss_plain: Vector2 = _resolve(resolver, 0.3, false, false, {}, seed_value)
		var boss_curved: Vector2 = _resolve(resolver, 0.3, false, false, _control(6.0, false), seed_value)
		_expect(boss_plain.is_equal_approx(boss_curved), "boss returns ignore the curve input (seed %d)" % seed_value)
		var drive_plain: Vector2 = _resolve(resolver, 0.3, true, true, {}, seed_value)
		var drive_curved: Vector2 = _resolve(resolver, 0.3, true, true, _control(6.0, false), seed_value)
		_expect(drive_plain.is_equal_approx(drive_curved), "drive hits ignore the curve input (seed %d)" % seed_value)


func _velocity_step_contract() -> void:
	var step: Object = VelocityStep.new()
	var state: Object = BounceState.new()
	var dash := DashFake.new()
	var context := {"player_speed": 6.0, "min_ball_speed": 3.0, "max_ball_speed": 20.0}

	Experiment.debug_set_features(["controlled_curve"])
	var on_angles: Array[float] = []
	for seed_value in range(SEEDS):
		seed(seed_value)
		on_angles.append(_player_angle(_step(step, state, 0.3, true, false, dash, context)))
	_expect(_spread(on_angles) < 0.01 and absf(on_angles[0] - 32.0) < 0.01, "on: the real velocity step bends by paddle speed (got %.3f)" % on_angles[0])
	dash.active = true
	var dash_angles: Array[float] = []
	for seed_value in range(SEEDS):
		seed(seed_value)
		dash_angles.append(_player_angle(_step(step, state, 0.3, true, false, dash, {"player_speed": 0.0, "min_ball_speed": 3.0, "max_ball_speed": 20.0})))
	_expect(_spread(dash_angles) > 5.0, "on: a dash hit is a scramble with a random curve")
	dash.active = false

	# 켜져 있어도 17번째 인자를 받지 못하는 덕타이핑 가짜(기존 스모크의 16인자 서명)에는 예전 호출로 돌아간다(GRT-048).
	var legacy_on := LegacyBounceState.new()
	_step(step, legacy_on, 0.3, true, false, dash, context)
	_expect(legacy_on.calls == 1, "on: a 16-argument fake still gets the legacy call (no arity crash)")

	Experiment.debug_set_features([])
	for seed_value in range(12):
		seed(seed_value)
		var off_vel: Vector2 = _step(step, state, 0.3, true, false, dash, context)
		var off_stream: int = randi()
		var reference: Vector2 = _resolve(Resolver.new(), 0.3, true, false, {}, seed_value)
		var reference_stream: int = randi()
		_expect(off_vel.is_equal_approx(reference), "off: the velocity step equals the legacy resolver (seed %d)" % seed_value)
		_expect(off_stream == reference_stream, "off: the global RNG is consumed exactly like the legacy call (seed %d)" % seed_value)
	var legacy := LegacyBounceState.new()
	_step(step, legacy, 0.3, true, false, dash, context)
	_expect(legacy.calls == 1, "off: a 16-argument fake resolve_velocity is still called without error")
	Experiment.debug_clear_override()


func _online_untouched_contract() -> void:
	var source: String = FileAccess.get_file_as_string("res://scripts/network/online_match_simulation.gd")
	_expect(not source.contains("curve_control") and not source.contains("ScoringFeel"), "the online simulation never passes a curve input")
	var step_source: String = FileAccess.get_file_as_string("res://scripts/ball/paddle_bounce_velocity_step.gd")
	_expect(
		step_source.contains("if curve_control.is_empty() or not _accepts_curve_control(paddle_bounce_state):"),
		"the velocity step keeps the legacy 16-argument call as the default branch"
	)


func _control(player_speed: float, scramble: bool) -> Dictionary:
	return {"enabled": true, "player_speed": player_speed, "scramble": scramble}


# 플레이어 쪽: angle_hit_pos 로 기본 각(×60°)을, contact_hit_pos 로 접점 구간을 정한다(기본은 같다).
func _resolve(
	resolver: Object,
	angle_hit_pos: float,
	is_player: bool,
	drive: bool,
	curve_control: Dictionary,
	seed_value: int,
	contact_hit_pos: float = INF
) -> Vector2:
	seed(seed_value)
	var hit: float = angle_hit_pos if contact_hit_pos == INF else contact_hit_pos
	var outgoing: float = -1.0 if is_player else 1.0
	var incoming := Vector2(0.0, 9.0) if is_player else Vector2(0.0, -9.0)
	var result: Dictionary
	if curve_control.is_empty():
		result = resolver.resolve_velocity(incoming, hit, is_player, 0.0, outgoing, 9.0, deg_to_rad(angle_hit_pos * 60.0), drive, 1.0, 0, null, null, 0.0, 0.0, 3.0, 20.0)
	else:
		result = resolver.resolve_velocity(incoming, hit, is_player, 0.0, outgoing, 9.0, deg_to_rad(angle_hit_pos * 60.0), drive, 1.0, 0, null, null, 0.0, 0.0, 3.0, 20.0, curve_control)
	return result.get("ball_vel", Vector2.ZERO)


func _step(step: Object, state: Object, hit_pos: float, is_player: bool, drive: bool, dash: Object, context: Dictionary) -> Vector2:
	var frame := {"accel_scale": 1.0, "vertical_bounce_count": 0, "drive_speed_increase": 0.0, "ball_spin_strength": 0.0}
	var result: Dictionary = step.apply(
		state,
		null,
		Vector2(0.0, 9.0),
		hit_pos,
		is_player,
		0.0,
		-1.0 if is_player else 1.0,
		9.0,
		deg_to_rad(hit_pos * 60.0),
		drive,
		frame,
		null,
		{"dash_state": dash},
		context
	)
	return result.get("ball_vel", Vector2.ZERO)


# 수직(위)에서 오른쪽으로 잰 각(도).
func _player_angle(velocity: Vector2) -> float:
	return rad_to_deg(atan2(velocity.x, -velocity.y))


func _spread(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var low: float = values[0]
	var high: float = values[0]
	for value in values:
		low = minf(low, value)
		high = maxf(high, value)
	return high - low


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append("scoring_feel_controlled_curve_smoke: " + label)

extends SceneTree

# 월영참/혈영참 관통(사용자 결정 2026-09-20 "두 초식은 상대가 가드를 너무 쉽게 한다"): 검기에 맞아 날아간 공은 보스 쪽
# HUD 장애물(활주구슬 boss_orb·스킬카드 boss_card_N·카드 트레이 캡 boss_tray_cap_*)을 관통한다 — 반사·페이로드·눌림 없음.
# 무장 = 검기가 공을 때리는 순간(viper_skill_blade_motion_runtime.apply_hit, air/dark 공통). 해제 = 패들 접촉(플레이어/보스)·
# 라운드 리셋. 플레이어 쪽 구슬·아이템 트레이는 무장 중에도 정상 반사. 검기탄(ricochet carry release)은 무장하지 않는다.
# 계약 문장 씰: 비무장 대조군은 같은 궤도에서 반사(hud_obstacle 이벤트)해야 한다(공허 GREEN 방지).
const BallFixture := preload("res://tests/support/hud_obstacle_fixture.gd")
const Support := preload("res://tests/wall_leap_test_support.gd")
const BallUpdate := preload("res://scripts/ball/ball_update_controller.gd")
const BallPhysics := preload("res://scripts/ball/ball_physics.gd")
const WallBounce := preload("res://scripts/ball/wall_bounce_controller.gd")
const PaddleBounceController := preload("res://scripts/ball/paddle_bounce_controller.gd")
const PaddleBounceState := preload("res://scripts/ball/paddle_bounce_state.gd")
const ViperRuntime := preload("res://scripts/characters/viper_skill_runtime.gd")
const Dwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")
const Layout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const FIELD_WIDTH := 1334.0
const BOSS_CARD_RECT := Rect2(24.0, 52.0, 40.0, 60.0)
const BOSS_TRAY_CAP_RECT := Rect2(24.0, 112.0, 40.0, 8.0)

var support := Support.new()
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


class CountingStepper:
	extends "res://scripts/ball/ball_motion_stepper.gd"
	var calls := 0
	func step(pos: Vector2, movement: Vector2, velocity: Vector2, context: Dictionary) -> Dictionary:
		calls += 1
		return super.step(pos, movement, velocity, context)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_classification()
	_blade_hit_arms_both_modes()
	_boss_orb_pierce_vs_reflect()
	_boss_card_pierce_vs_reflect()
	_player_side_still_reflects_while_armed()
	_boss_guard_clears()
	_player_hit_clears()
	_round_reset_clears()
	_ricochet_carry_release_does_not_arm()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("viper_blade_hud_pierce_smoke: ok")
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


# 검기가 공을 때리는 순간(apply_hit)을 실제 런타임 진입점(_apply_blade_hit)으로 구동한다.
func _apply_hit(dark_mode: bool) -> Object:
	var runtime: Object = ViperRuntime.new()
	var deps := _hit_deps(runtime)
	var scene := {"ball_pos": Vector2(380.0, 420.0), "ball_vel": Vector2(0.0, -8.0), "ball_impact_boost": 1.0, "player_collision_cooldown": 0.0}
	var context: Dictionary = _hit_context()
	context.merge(scene, true)
	var result: Dictionary = runtime.call("_apply_blade_hit", scene, context, deps, dark_mode, true, false, false, 1.0)
	_expect(result.has("ball_vel") and Vector2(result.ball_vel).y < 0.0, "%s hit launches the ball upward" % ("dark" if dark_mode else "air"))
	# 검기 벽 뱅크샷(2026-09-22)은 타격 뒤 120프레임 동안 공을 벽 쪽 포물선으로 돌린다. 이 씰은 관통 플래그 계약만 보므로
	# 합성 재발사 궤도가 휘지 않게 레인을 접는다(뱅크샷 자체는 viper_blade_wall_bank_shot_smoke 가 봉인).
	runtime.clear_blade_wall_bank_shot()
	return runtime


func _classification() -> void:
	for id in ["boss_orb", "boss_card_0", "boss_card_7", "boss_tray_cap_top", "boss_tray_cap_bottom", "boss_tray_cap_empty"]:
		_expect(Dwell.is_boss_side(id), "%s is a boss-side pierce target" % id)
	for id in ["player_gauge", "player_dash", "skill_orb_0", "item_slot_0", "item_tray_cap_top", "item_tray_cap_bottom", "left_test_tray", ""]:
		_expect(not Dwell.is_boss_side(id), "%s is not a pierce target" % id)


func _blade_hit_arms_both_modes() -> void:
	var fresh: Object = ViperRuntime.new()
	_expect(not fresh.is_blade_hud_pierce_armed(), "a fresh runtime is unarmed")
	_expect(_apply_hit(false).is_blade_hud_pierce_armed(), "Moon Shadow Slash (air) blade hit arms the HUD pierce")
	_expect(_apply_hit(true).is_blade_hud_pierce_armed(), "Blood-Shadow Slash (dark) blade hit arms the HUD pierce")


func _ball_fixture(runtime: Object) -> BallFixture:
	var ball := BallFixture.new(FIELD_WIDTH)
	ball.context["selected_character_type"] = "viper"
	ball.context["current_msec"] = 1000
	ball.deps["paddle_bounce_controller"] = PaddleBounceController.new()
	ball.deps["paddle_bounce_state"] = PaddleBounceState.new()
	ball.deps["runtime_perk_state"] = FakePerkState.new()
	ball.deps["viper_skill_runtime"] = runtime
	ball.registry.modules["viper_skill_runtime"] = runtime
	return ball


func _boss_orb_center() -> Vector2:
	return Vector2(FIELD_WIDTH - 91.0, Policy.get_boss_orb_y(FIELD_WIDTH))


# 공을 start 에서 수직 위로 쏘아 실제 컨트롤러→이벤트 프로세서→스테퍼→검출기 경로를 관통한다. hud_obstacle 또는
# 득점에서 멈춘다. 득점 이벤트가 hits.reset() 으로 펄스를 지우므로 관통 펄스(pulse_id)는 프레임마다 최대값을 기록한다.
# 반환: {"events": 관측 이벤트 목록, "min_y": 최소 y, "ball": 픽스처, "pulse": 관통 펄스 최대 밝기}
func _drive_upward(ball: BallFixture, start: Vector2, pulse_id: String, frames: int = 16) -> Dictionary:
	var events: Array[String] = []
	var min_y := start.y
	var pulse := 0.0
	var result: Dictionary = ball.launch(start, Vector2(0.0, -20.0))
	events.append(str(result.get("event", "none")))
	min_y = minf(min_y, float(ball.context.ball_pos.y))
	pulse = maxf(pulse, float(ball.hits.brightness(pulse_id, 1000)))
	for _frame in range(frames):
		if events[-1] in ["hud_obstacle", "player_scored"]:
			break
		result = ball.tick()
		events.append(str(result.get("event", "none")))
		min_y = minf(min_y, float(ball.context.ball_pos.y))
		pulse = maxf(pulse, float(ball.hits.brightness(pulse_id, 1000)))
	return {"events": events, "min_y": min_y, "ball": ball, "pulse": pulse}


func _drive_through_boss_orb(runtime: Object) -> Dictionary:
	var center := _boss_orb_center()
	var start := center + Vector2(0.0, Layout.PILLAR_ORB_RADIUS_BASE + 14.3 + 30.0)
	var result := _drive_upward(_ball_fixture(runtime), start, "boss_orb")
	result["center"] = center
	return result


func _boss_orb_pierce_vs_reflect() -> void:
	# 대조군(비무장 세린): 활주구슬 밑면에 닿아 반사(눌림 시작).
	var plain := _drive_through_boss_orb(ViperRuntime.new())
	var plain_events: Array[String] = plain.events
	_expect("hud_obstacle" in plain_events and plain.ball.stepper.last_result.get("obstacle_id", "") == "boss_orb", "unarmed control: the ball reflects off the boss dash orb (%s)" % [plain_events])
	_expect(plain.ball.dwell.is_active(), "unarmed control: the boss orb dwell begins at contact")
	_expect(float(plain.min_y) > float(plain.center.y), "unarmed control: the ball never passes the orb center (min_y=%.1f)" % float(plain.min_y))
	# 무장(월영참 타격 뒤): 같은 궤도에서 활주구슬을 관통해 위로 빠져나가 득점한다.
	var armed_runtime: Object = _apply_hit(false)
	var armed := _drive_through_boss_orb(armed_runtime)
	var armed_events: Array[String] = armed.events
	_expect(not ("hud_obstacle" in armed_events), "armed: no HUD obstacle event while passing through the boss dash orb (%s)" % [armed_events])
	_expect(armed_events[-1] == "player_scored", "armed: the ball passes the boss dash orb and scores (%s)" % [armed_events])
	_expect(not armed.ball.dwell.is_active(), "armed: no dwell is started by the pierced orb")
	_expect(int(armed.ball.hits.consecutive_hits) == 0, "armed: pierce contact does not count toward the cluster-escape streak")
	# 관통 접촉 표시: 겹친 프레임에 활주구슬 테두리 펄스만 남는다(반사 없이). 대조군은 반사 프레임 펄스(register_hit)를 갖는다.
	_expect(float(armed.pulse) > 0.0, "armed: passing through the boss orb leaves the contact pulse on it (pulse=%.2f)" % float(armed.pulse))
	# 혈영참(dark)도 같은 관통.
	var dark := _drive_through_boss_orb(_apply_hit(true))
	var dark_events: Array[String] = dark.events
	_expect(not ("hud_obstacle" in dark_events) and dark_events[-1] == "player_scored", "armed (dark): Blood-Shadow Slash ball also pierces the boss dash orb (%s)" % [dark_events])


func _with_boss_card(ball: BallFixture) -> void:
	var obstacles: Array = []
	for obstacle in ball.context.get("hud_obstacles", []):
		obstacles.append(obstacle)
	obstacles.append({"id": "boss_card_0", "shape": "rect", "rect": BOSS_CARD_RECT})
	obstacles.append({"id": "boss_tray_cap_bottom", "shape": "rect", "rect": BOSS_TRAY_CAP_RECT})
	ball.context.hud_obstacles = obstacles


func _drive_through_boss_card(runtime: Object) -> Dictionary:
	var ball := _ball_fixture(runtime)
	_with_boss_card(ball)
	var start := Vector2(BOSS_CARD_RECT.get_center().x, BOSS_TRAY_CAP_RECT.end.y + 14.3 + 30.0)
	return _drive_upward(ball, start, "boss_card_0")


func _boss_card_pierce_vs_reflect() -> void:
	# 대조군(비무장): 카드 트레이(카드 면 또는 아래 캡, 생산 배열 순서대로 먼저 겹친 쪽)에 닿아 반사한다.
	var plain := _drive_through_boss_card(ViperRuntime.new())
	var plain_events: Array[String] = plain.events
	var plain_id := str(plain.ball.stepper.last_result.get("obstacle_id", ""))
	_expect("hud_obstacle" in plain_events and Dwell.is_boss_side(plain_id) and plain_id != "boss_orb", "unarmed control: the ball reflects off the skill-card tray (%s / %s)" % [plain_events, plain_id])
	_expect(float(plain.min_y) > BOSS_CARD_RECT.end.y, "unarmed control: the ball never enters the card face (min_y=%.1f)" % float(plain.min_y))
	var armed := _drive_through_boss_card(_apply_hit(false))
	var armed_events: Array[String] = armed.events
	_expect(not ("hud_obstacle" in armed_events) and armed_events[-1] == "player_scored", "armed: the ball passes through the card tray cap and the skill card and scores (%s)" % [armed_events])
	_expect(float(armed.pulse) > 0.0, "armed: passing through the skill card leaves the contact pulse on it (pulse=%.2f)" % float(armed.pulse))


func _player_side_still_reflects_while_armed() -> void:
	# 무장 중에도 플레이어 쪽 기력구슬은 정상 반사(관통 범위는 보스 쪽만).
	var ball := _ball_fixture(_apply_hit(false))
	var hit: Dictionary = ball.launch(Vector2(227.0, 650.0), Vector2(-20.0, 0.0))
	_expect(str(hit.get("event", "")) == "hud_obstacle" and str(hit.get("obstacle_id", "")) == "player_gauge", "armed: the player gauge orb still reflects the ball (%s)" % [hit])
	_expect(ball.dwell.is_active(), "armed: the player gauge dwell still begins")


func _boss_hit(runtime: Object) -> String:
	var ball := _ball_fixture(runtime)
	var boss_pos: Vector2 = ball.context.boss_pos
	var result: Dictionary = ball.launch(Vector2(boss_pos.x + 50.0, boss_pos.y + 40.0 + 30.0), Vector2(1.0, -8.0))
	var event := str(result.get("event", ""))
	for _frame in range(12):
		if event == "boss_paddle":
			break
		result = ball.tick()
		event = str(result.get("event", ""))
	return event


func _boss_guard_clears() -> void:
	var runtime: Object = _apply_hit(true)
	_expect(runtime.is_blade_hud_pierce_armed(), "precondition: armed before the boss guard")
	var event := _boss_hit(runtime)
	_expect(event == "boss_paddle", "the boss paddle guards the blade ball (%s)" % event)
	_expect(not runtime.is_blade_hud_pierce_armed(), "a boss guard ends the pierce (the returning ball reflects off HUD obstacles again)")
	# 해제 뒤 같은 궤도는 다시 반사한다(되돌아오는 공은 정상).
	var after := _drive_through_boss_orb(runtime)
	var after_events: Array[String] = after.events
	_expect("hud_obstacle" in after_events, "after the boss guard the boss orb reflects again (%s)" % [after_events])


func _player_hit(runtime: Object) -> String:
	var ball := _ball_fixture(runtime)
	var player_pos: Vector2 = ball.context.player_pos
	var paddle_size: Vector2 = ball.context.get("player_paddle_size", Vector2(155.0, 50.0))
	var result: Dictionary = ball.launch(Vector2(player_pos.x + paddle_size.x * 0.5, player_pos.y - 14.3 - 30.0), Vector2(0.0, 8.0))
	var event := str(result.get("event", ""))
	for _frame in range(12):
		if event == "player_paddle":
			break
		result = ball.tick()
		event = str(result.get("event", ""))
	return event


func _player_hit_clears() -> void:
	var runtime: Object = _apply_hit(false)
	var event := _player_hit(runtime)
	_expect(event == "player_paddle", "the player paddle re-hits the ball (%s)" % event)
	_expect(not runtime.is_blade_hud_pierce_armed(), "a player re-hit ends the pierce")


func _round_reset_clears() -> void:
	var runtime: Object = _apply_hit(false)
	runtime.reset()
	_expect(not runtime.is_blade_hud_pierce_armed(), "round reset clears the pierce")
	var snapshot: Dictionary = runtime.get_snapshot() if runtime.has_method("get_snapshot") else {}
	_expect(snapshot.has("blade_hud_pierce_armed") and not bool(snapshot.blade_hud_pierce_armed), "the runtime snapshot publishes the pierce flag")


# 검기탄(ricochet) 캐리 방출은 guard-slow 는 무장하지만 관통은 무장하지 않는다(사용자가 이름 댄 두 초식만).
func _ricochet_fixture() -> Dictionary:
	var f := support.make_fixture(500.0)
	f.skill_config.equipped_skills = ["ricochet_slash", "blade_rush", "shadow_step", "dual_glitch", "wall_leap_raid"]
	return f


func _ricochet_ball_frame(f: Dictionary, scene: Dictionary) -> void:
	if not f.has("ball_update"):
		f.deps.motion_stepper = CountingStepper.new()
		f.deps.ball_physics = BallPhysics.new()
		f.deps.wall_bounce_controller = WallBounce.new()
		f.deps.audio = null
		f["ball_update"] = BallUpdate.new()
	var context: Dictionary = f.context.duplicate()
	context.merge(scene, true)
	var update: Dictionary = f.ball_update.update(1.0 / 60.0, context, f.deps)
	scene.merge(update.get("snapshot", {}), true)


func _ricochet_carry_release_does_not_arm() -> void:
	var f := _ricochet_fixture()
	var p := {"pos": Vector2(300, 450), "vel": Vector2(21.36115, -17.92413), "life_frames": 96.0, "ball_hit_cooldown": 0.0, "gauge_awarded": false, "boss_hit": false, "trail": []}
	f.runtime.ricochet_slash_state.projectiles.append(p)
	var direction: Vector2 = p.vel.normalized()
	var scene := {"ball_active": true, "ball_pos": p.pos + direction * (32.0 + 40.3), "ball_vel": direction * 8.0, "special_gauge": f.special_gauge, "max_ball_speed": 26.0}
	_ricochet_ball_frame(f, scene)
	_expect(bool(p.get("carrying", false)), "ricochet: the blade carries the ball")
	f.context.boss_pos = Vector2(scene.ball_pos) - Vector2(50, 20)
	_ricochet_ball_frame(f, scene)
	_expect(not f.runtime.ricochet_slash_state.has_carried_ball() and f.runtime.blade_carry_guard_slow_pending, "ricochet: the carry release at the boss arms the guard slow (control)")
	_expect(not f.runtime.is_blade_hud_pierce_armed(), "ricochet: the carry release does not arm the HUD pierce")

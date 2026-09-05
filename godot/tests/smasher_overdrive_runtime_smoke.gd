extends SceneTree

# 벽력유성(smasher_overdrive) 계약 봉인.
#
# ⚠️이 스킬의 발동은 컨트롤러가 아니라 **볼-패스 패들 접촉**에서 일어난다
# (파워스매싱과 동일). 그래서 상태 모듈 메서드를 직접 부르는 레그는 공허-GREEN
# 이다 — 발사/보스가드 레그는 반드시 BallMotionEventProcessor.step_motion 을
# 관통해야 한다.

const BallFrameMotionController := preload("res://scripts/ball/ball_frame_motion_controller.gd")
const BallMotionEventProcessor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const SmasherOverdriveState := preload("res://scripts/characters/smasher_overdrive_state.gd")
const SmasherSkillConfig := preload("res://scripts/characters/smasher_skill_config.gd")
const SmasherSkillState := preload("res://scripts/characters/smasher_skill_state.gd")
const SkillOrbTooltipEffectPreviewRenderer := preload("res://scripts/hud/skill_orb_tooltip_effect_preview_renderer.gd")

var _failed := false


class FakeSkillState:
	var triggered_skill := ""
	var triggered_cooldown := 0.0
	var remaining := 0.0

	func get_configured_cooldown_remaining(_skill_name: String, _current_msec: int, _skill_config: Object) -> float:
		return remaining

	func trigger_configured_cooldown(skill_name: String, _current_msec: int, skill_config: Object) -> void:
		triggered_skill = skill_name
		triggered_cooldown = float(skill_config.get_cooldown_seconds(skill_name))


class FakeBallPhysics:
	pass


class FakeActiveState:
	var active := true

	func is_active() -> bool:
		return active


class FakePowerSmashState:
	var parabola := false
	var freeze := false

	func is_parabola_active() -> bool:
		return parabola

	func is_freeze_active() -> bool:
		return freeze


class FakeInputReader:
	var snapshot: Dictionary = {}

	func get_snapshot() -> Dictionary:
		return snapshot.duplicate(true)


class FakeHolyBarrierMotionStepper:
	func step(ball_pos: Vector2, _effective_motion: Vector2, _ball_vel: Vector2, _context: Dictionary) -> Dictionary:
		return {
			"event": "holy_barrier",
			"ball_pos": ball_pos,
			"impact_pos": ball_pos,
		}


# 패들 이벤트를 그대로 흘려보내는 스테퍼. is_player 로 플레이어/보스를 가른다.
class FakePaddleMotionStepper:
	var is_player := true

	func step(ball_pos: Vector2, _effective_motion: Vector2, _ball_vel: Vector2, _context: Dictionary) -> Dictionary:
		return {
			"event": "player_paddle" if is_player else "boss_paddle",
			"ball_pos": ball_pos,
			"impact_pos": ball_pos,
			"is_player": is_player,
			"paddle_x": 300.0,
			"paddle_w": 155.0 if is_player else 100.0,
		}


# 실제 PaddleBounceController 를 대신해 "커밋된 반사 결과"만 돌려주는 스텁.
# normal_boss_bounce_committed 는 저장소의 커밋 표식이므로 보스 레그에서 반드시
# 실려야 한다(이벤트 문자열만으로 판정하지 않는다).
class FakePaddleBounceController:
	var out_vel := Vector2(6.0, -9.0)
	var commit_boss := true
	var empty_result := false

	func bounce(
		_paddle_x: float,
		_paddle_w: float,
		is_player: bool,
		_context: Dictionary,
		_deps: Dictionary,
		_callbacks: Dictionary
	) -> Dictionary:
		if empty_result:
			return {}
		var result: Dictionary = {"ball_vel": out_vel}
		if not is_player:
			result["normal_boss_bounce_committed"] = commit_boss
		return result


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_config_and_unlock()
	_test_arm_requires_hold_and_readiness()
	_test_launch_through_real_paddle_path()
	_test_launch_direction_picks_landing_side()
	_test_no_direction_breaks_against_hit_angle()
	_test_launch_blocked_without_hold_and_when_locked()
	_test_break_fires_late_and_reverses()
	_test_break_beats_boss_walk_coverage()
	_test_boss_guard_terminates_through_real_path()
	_test_boss_guard_requires_committed_bounce()
	_test_reflection_rearms_bait()
	_test_speed_cap_window_and_teardown()
	_test_conflicting_ball_control()

	if _failed:
		quit(1)
		return
	print("smasher_overdrive_runtime_smoke: ok")
	quit(0)


func _test_config_and_unlock() -> void:
	var config := SmasherSkillConfig.new()
	_expect(is_equal_approx(config.get_skill_cost("smasher_overdrive"), 220.0), "overdrive cost should be 220")
	_expect(is_equal_approx(float(config.get_skill_data("smasher_overdrive").get("cost", 0.0)), 220.0), "overdrive HUD data cost should be 220")
	_expect(is_equal_approx(config.get_cooldown_seconds("smasher_overdrive"), 28.0), "overdrive cooldown should be 28 seconds")
	_expect(config.unlock_and_equip_skill("smasher_overdrive"), "overdrive should use the normal active-skill equip path")
	var perk: Dictionary = RuntimePerkCatalog.new().get_perk_data("unlock_smasher_overdrive")
	_expect(str(perk.get("unlocks_skill", "")) == "smasher_overdrive", "unlock id should map to the collision-safe runtime id")
	# 툴팁 프리뷰 계약: 이 effect_type 은 전용 브랜치를 가져야 한다(없으면
	# 드라이브 커브 씬으로 조용히 폴백돼 다른 스킬 연출이 표시된다).
	var preview_renderer: Object = SkillOrbTooltipEffectPreviewRenderer.new()
	var effect_type: String = str(config.get_skill_data("smasher_overdrive").get("effect_type", ""))
	_expect(
		preview_renderer.get_effect_preview_family(effect_type) == "smasher",
		"overdrive effect_type must resolve to a real smasher preview family, not the silent fallback"
	)


func _test_arm_requires_hold_and_readiness() -> void:
	var state := SmasherOverdriveState.new()
	var deps := _build_deps()
	var config := {"ball_active": true, "player_skill_input_locked": false}

	state.update_input({}, 1000, 300.0, Vector2.ZERO, config, deps)
	_expect(not state.is_armed(), "no right-click means no arm")

	state.update_input({"secondary_action_pressed": true}, 1000, 300.0, Vector2.ZERO, config, deps)
	_expect(state.is_armed(), "holding right-click while ready should arm")
	_expect(not state.is_active(), "arming must not activate the trajectory on its own")

	# 무장은 무료다: 기력도 쿨타임도 소비하지 않는다.
	var armed_result: Dictionary = state.update_input(
		{"secondary_action_pressed": true}, 1000, 300.0, Vector2.ZERO, config, deps
	)
	_expect(is_equal_approx(float(armed_result.get("special_gauge", 0.0)), 300.0), "arming must not spend gauge")
	_expect(deps["skill_state"].triggered_skill == "", "arming must not trigger the cooldown")

	state.update_input({"secondary_action_pressed": true}, 1000, 10.0, Vector2.ZERO, config, deps)
	_expect(not state.is_armed(), "insufficient gauge must not arm")

	state.update_input({"secondary_action_pressed": true}, 1000, 300.0, Vector2.ZERO, {"ball_active": false}, deps)
	_expect(not state.is_armed(), "arming requires a live rally")

	deps["skill_state"].remaining = 4.0
	state.update_input({"secondary_action_pressed": true}, 1000, 300.0, Vector2.ZERO, config, deps)
	_expect(not state.is_armed(), "arming requires the shared cooldown to be ready")


# 실전 경로 관통: step_motion -> _process_paddle(player) -> try_launch_on_player_hit.
func _test_launch_through_real_paddle_path() -> void:
	var harness: Dictionary = _drive_player_paddle_hit({"secondary_action_pressed": true}, Vector2(5.0, -10.0))
	var state: Object = harness["state"]
	_expect(state.is_active(), "holding right-click through a player paddle hit must launch the trajectory")
	_expect(
		is_equal_approx(float(harness["scene"].get("special_gauge", -1.0)), 80.0),
		"launch must spend exactly 220 gauge INTO the snapshotted scene dict (owner writeback would refund it otherwise)"
	)
	_expect(
		harness["deps"]["skill_state"].triggered_skill == "smasher_overdrive",
		"launch must trigger the shared cooldown"
	)
	_expect(
		is_equal_approx(harness["deps"]["skill_state"].triggered_cooldown, 28.0),
		"cooldown stored for the HUD must be the final configured value"
	)


func _test_launch_direction_picks_landing_side() -> void:
	# ← 를 누르면 최종 낙하가 왼쪽 = break_sign -1, 기만은 오른쪽.
	var left: Dictionary = _drive_player_paddle_hit(
		{"secondary_action_pressed": true, "power_smash_direction": -1}, Vector2(5.0, -10.0)
	)
	var left_snapshot: Dictionary = left["state"].get_snapshot()
	_expect(int(left_snapshot.get("break_sign", 0)) == -1, "pressing left must make the ball LAND left")
	_expect(int(left_snapshot.get("glide_sign", 0)) == 1, "the bait glide must run opposite the pressed side")

	var right: Dictionary = _drive_player_paddle_hit(
		{"secondary_action_pressed": true, "power_smash_direction": 1}, Vector2(-5.0, -10.0)
	)
	var right_snapshot: Dictionary = right["state"].get_snapshot()
	_expect(int(right_snapshot.get("break_sign", 0)) == 1, "pressing right must make the ball LAND right")
	_expect(int(right_snapshot.get("glide_sign", 0)) == -1, "the bait glide must run opposite the pressed side")


func _test_no_direction_breaks_against_hit_angle() -> void:
	# 방향키 없이 = 맞은 각도 그대로 발사되고, 급전은 그 반대쪽.
	var rightward: Dictionary = _drive_player_paddle_hit({"secondary_action_pressed": true}, Vector2(7.0, -9.0))
	var rightward_state: Object = rightward["state"]
	_expect(
		int(rightward_state.get_snapshot().get("break_sign", 0)) == -1,
		"a rightward hit angle must break LEFT (against the angle it was struck at)"
	)
	# 발사 heading 은 실제 타구 각도 그대로여야 한다.
	var seeded: Vector2 = rightward_state.get_snapshot().get("base_heading", Vector2.ZERO)
	_expect(
		seeded.normalized().dot(Vector2(7.0, -9.0).normalized()) > 0.999,
		"with no direction key the launch heading must be the untouched hit angle"
	)

	var leftward: Dictionary = _drive_player_paddle_hit({"secondary_action_pressed": true}, Vector2(-7.0, -9.0))
	_expect(
		int(leftward["state"].get_snapshot().get("break_sign", 0)) == 1,
		"a leftward hit angle must break RIGHT"
	)


func _test_launch_blocked_without_hold_and_when_locked() -> void:
	var no_hold: Dictionary = _drive_player_paddle_hit({"secondary_action_pressed": false}, Vector2(5.0, -10.0))
	_expect(not no_hold["state"].is_active(), "a paddle hit without the right-click held must not launch")

	var locked: Dictionary = _drive_player_paddle_hit(
		{"secondary_action_pressed": true}, Vector2(5.0, -10.0), {"player_skill_input_locked": true}
	)
	_expect(
		not locked["state"].is_active(),
		"the ball path carries the RAW reader, so transform/stun locks must be re-checked at launch"
	)


func _test_break_fires_late_and_reverses() -> void:
	var state := _launched_state(-1, Vector2(4.0, -12.0))
	var context := _motion_context()
	# 보스 라인에서 멀리 있는 동안은 기만 활강만 — 급전 금지.
	var far: Dictionary = state.apply_ball_motion(Vector2(380.0, 600.0), Vector2(4.0, -12.0), 1.0, context)
	_expect(str(far.get("smasher_overdrive_phase", "")) == "glide", "far from the boss line the ball must still be gliding")
	_expect(int(state.get_snapshot().get("kink_serial", 0)) == 0, "no break may fire while the ball is far out")
	var glide_vel: Vector2 = far.get("ball_vel", Vector2.ZERO)
	_expect(glide_vel.x > 0.0, "the bait glide must run right when the player picked a LEFT landing")

	# 보스 라인까지 남은 비행이 BREAK_LEAD_FRAMES 이내면 급전.
	var intercept_y: float = 84.3
	var vy := -12.0
	var break_y: float = intercept_y + absf(vy) * (SmasherOverdriveState.BREAK_LEAD_FRAMES - 1.0)
	var broke: Dictionary = state.apply_ball_motion(Vector2(380.0, break_y), Vector2(4.0, vy), 1.0, context)
	_expect(str(broke.get("smasher_overdrive_phase", "")) == "break", "inside the lead window the break must fire")
	_expect(int(state.get_snapshot().get("kink_serial", 0)) == 1, "the break must emit exactly one break event")
	var break_vel: Vector2 = broke.get("ball_vel", Vector2.ZERO)
	_expect(break_vel.x < 0.0, "the break must REVERSE onto the pressed landing side")
	_expect(break_vel.y < 0.0, "the break must preserve upward travel")
	_expect(
		is_equal_approx(break_vel.length(), glide_vel.length()),
		"the break is a heading rotation, not a speed change"
	)
	# 발사 각도 상한: 수직 기준 40도를 넘으면 벽으로 흘러 오히려 막기 쉬워진다.
	var from_vertical: float = absf(atan2(break_vel.x, -break_vel.y))
	_expect(
		from_vertical <= deg_to_rad(40.0) + 0.001,
		"break angle must stay inside the 40-degree-from-vertical ceiling"
	)
	# 급전은 단발이다 — 이후 프레임에서 다시 꺾이지 않는다.
	state.apply_ball_motion(Vector2(380.0, break_y - 12.0), break_vel, 1.0, context)
	_expect(int(state.get_snapshot().get("kink_serial", 0)) == 1, "the break must be a SINGLE event, not a repeating kink")


# 결과 단언: 급전이 보스의 "정지 상태에서 남은 프레임 동안 커버 가능한 거리"를
# 실제로 넘기는가. 보스 미스 임계 69.3px / 커버 = 9.476*T - 37.5 (T>15.8),
# 그 아래는 0.5*1.197*T^2 (boss_ai_turn_inertia_resolver 상수).
func _test_break_beats_boss_walk_coverage() -> void:
	var state := _launched_state(-1, Vector2(4.0, -12.0))
	var context := _motion_context()
	var intercept_y := 84.3
	var vy := -12.0
	var start_y: float = intercept_y + absf(vy) * (SmasherOverdriveState.BREAK_LEAD_FRAMES - 1.0)

	var pos := Vector2(380.0, start_y)
	var vel := Vector2(4.0, vy)
	var bait_arrival_x: float = pos.x + vel.x * ((pos.y - intercept_y) / absf(vel.y))

	var frames := 0
	while pos.y > intercept_y and frames < 240:
		var motion: Dictionary = state.apply_ball_motion(pos, vel, 1.0, context)
		vel = motion.get("ball_vel", vel)
		pos += vel
		frames += 1
	_expect(frames < 240, "the ball must actually reach the boss line")

	var displacement: float = absf(pos.x - bait_arrival_x)
	var lead: float = float(SmasherOverdriveState.BREAK_LEAD_FRAMES)
	var coverage: float = 9.476 * lead - 37.5 if lead > 15.8 else 0.5 * 1.197 * lead * lead
	_expect(
		displacement > 69.3,
		"the break must displace the arrival past the 69.3px boss miss threshold (got %.1f)" % displacement
	)
	_expect(
		displacement > coverage,
		"the break must out-run the boss's from-rest coverage in the remaining lead (%.1f vs %.1f)" % [displacement, coverage]
	)


func _test_boss_guard_terminates_through_real_path() -> void:
	var state := _launched_state(-1, Vector2(4.0, -12.0))
	_expect(state.is_active(), "precondition: trajectory in flight")
	var scene := {"ball_pos": Vector2(380.0, 90.0), "ball_vel": Vector2(4.0, -12.0), "ball_impact_boost": 1.0}
	var stepper := FakePaddleMotionStepper.new()
	stepper.is_player = false
	BallMotionEventProcessor.new().step_motion(
		scene,
		1.0,
		{"ball_size": 28.6, "selected_character_type": "smasher"},
		{
			"motion_stepper": stepper,
			"paddle_bounce_controller": FakePaddleBounceController.new(),
			"smasher_overdrive_state": state,
		},
		{}
	)
	_expect(not state.is_active(), "a committed boss return must END 벽력유성")
	_expect(
		int(state.get_snapshot().get("smasher_overdrive_remaining_frames", -1)) == 0,
		"boss guard teardown must clear the duration state too"
	)


func _test_boss_guard_requires_committed_bounce() -> void:
	# 미커밋(빈 결과) 보스 접촉은 종료시키지 않는다 — 이벤트 문자열이 아니라
	# normal_boss_bounce_committed 표식이 판정 기준이다.
	var state := _launched_state(-1, Vector2(4.0, -12.0))
	var scene := {"ball_pos": Vector2(380.0, 90.0), "ball_vel": Vector2(4.0, -12.0), "ball_impact_boost": 1.0}
	var stepper := FakePaddleMotionStepper.new()
	stepper.is_player = false
	var controller := FakePaddleBounceController.new()
	controller.commit_boss = false
	BallMotionEventProcessor.new().step_motion(
		scene,
		1.0,
		{"ball_size": 28.6, "selected_character_type": "smasher"},
		{
			"motion_stepper": stepper,
			"paddle_bounce_controller": controller,
			"smasher_overdrive_state": state,
		},
		{}
	)
	_expect(state.is_active(), "an UNcommitted boss paddle event must not end the skill")


func _test_reflection_rearms_bait() -> void:
	var state := _launched_state(-1, Vector2(4.0, -12.0))
	var context := _motion_context()
	var intercept_y := 84.3
	var break_y: float = intercept_y + 12.0 * (SmasherOverdriveState.BREAK_LEAD_FRAMES - 1.0)
	state.apply_ball_motion(Vector2(380.0, break_y), Vector2(4.0, -12.0), 1.0, context)
	_expect(str(state.get_snapshot().get("smasher_overdrive_phase", "")) == "break", "precondition: broken")

	# 벽 반사 = 새 접근. 기만 사이클이 다시 열려야 한다.
	state.notify_ball_reflected(Vector2(-5.0, -9.0), Vector2(0.0, 300.0))
	_expect(
		str(state.get_snapshot().get("smasher_overdrive_phase", "")) == "glide",
		"a wall reflection must re-open the bait cycle instead of coasting in on a spent break"
	)
	_expect(
		_vec(state.get_snapshot(), "base_heading").dot(Vector2(-5.0, -9.0).normalized()) > 0.999,
		"reflection should refresh the base heading"
	)
	for event_name in [
		"wall", "sand_terrain", "brick_wall", "trampoline", "horn_strawberry_field",
		"lingpet_bone_barrier", "holy_barrier", "adversity_armor", "player_paddle", "boss_paddle",
	]:
		_expect(
			BallMotionEventProcessor.OVERDRIVE_REFLECTION_EVENTS.has(event_name),
			"%s should be sealed as an overdrive reflection event" % event_name
		)

	# 홀리 배리어 세이브(실전 경로) 후에도 상승 진행이 유지돼야 한다.
	var holy_state := _launched_state(0, Vector2(4.0, 8.0))
	var holy_scene := {"ball_pos": Vector2(300.0, 680.0), "ball_vel": Vector2(4.0, -8.0), "ball_impact_boost": 1.0}
	BallMotionEventProcessor.new().step_motion(
		holy_scene,
		1.0,
		{"ball_size": 28.6, "selected_character_type": "smasher"},
		{"motion_stepper": FakeHolyBarrierMotionStepper.new(), "smasher_overdrive_state": holy_state},
		{}
	)
	_expect(
		_vec(holy_state.get_snapshot(), "base_heading").y < 0.0,
		"holy barrier should refresh base heading to the reflected upward direction"
	)
	var post_holy: Vector2 = _vec(
		holy_state.apply_ball_motion(Vector2(300.0, 660.0), Vector2(4.0, -8.0), 1.0, _motion_context()),
		"ball_vel"
	)
	_expect(post_holy.y < 0.0, "the first glide frame after a holy-barrier save must preserve upward travel")


func _test_speed_cap_window_and_teardown() -> void:
	var state := _launched_state(-1, Vector2(8.0, -6.0))
	var motion_controller := BallFrameMotionController.new()
	var scene := {"ball_vel": Vector2(40.0, 0.0), "max_ball_speed": 26.0, "ball_impact_boost": 1.0}
	motion_controller.apply_ball_speed_limits(scene, {"ball_physics": FakeBallPhysics.new(), "smasher_overdrive_state": state})
	_expect(is_equal_approx(_vec(scene, "ball_vel").length(), 30.0), "active overdrive should open only the capped speed-30 window")
	scene["ball_vel"] = Vector2(40.0, 0.0)
	scene["ball_impact_boost"] = 2.0
	motion_controller.apply_ball_speed_limits(scene, {"ball_physics": FakeBallPhysics.new(), "smasher_overdrive_state": state})
	_expect(is_equal_approx(_vec(scene, "ball_vel").length(), 15.0), "speed 30 cap should apply to effective speed when impact boost is active")

	# 속도 부스트는 한 번만 적용되고 매 프레임 누적되지 않는다.
	var boost_state := _launched_state(0, Vector2(8.0, -6.0))
	var context := _motion_context()
	var first: Vector2 = _vec(boost_state.apply_ball_motion(Vector2(380.0, 600.0), Vector2(8.0, -6.0), 1.0, context), "ball_vel")
	_expect(is_equal_approx(first.length(), 13.0), "speed boost should apply once at +30 percent")
	var second: Vector2 = _vec(boost_state.apply_ball_motion(Vector2(380.0, 590.0), first, 1.0, context), "ball_vel")
	_expect(is_equal_approx(second.length(), 13.0), "speed boost must not compound every frame")

	state.reset_round()
	scene["ball_vel"] = Vector2(40.0, 0.0)
	scene["ball_impact_boost"] = 1.0
	motion_controller.apply_ball_speed_limits(scene, {"ball_physics": FakeBallPhysics.new(), "smasher_overdrive_state": state})
	_expect(is_equal_approx(_vec(scene, "ball_vel").length(), 26.0), "teardown should self-heal to the normal cap")
	_expect(
		not state.is_active() and int(state.get_snapshot().get("smasher_overdrive_remaining_frames", -1)) == 0,
		"round reset should clear all active duration state"
	)

	# 안전 백스톱: 보스가 끝내 가드하지 않아도 궤도장이 영원히 살아있지 않다.
	var duration_state := _launched_state(0, Vector2(8.0, -6.0))
	var deps := _build_deps()
	var config := {"ball_active": true, "player_skill_input_locked": false}
	var locked_config := {"ball_active": true, "player_skill_input_locked": true}
	duration_state.update_input({}, 2001, 20.0, Vector2.ZERO, locked_config, deps)
	_expect(
		int(duration_state.get_snapshot().get("smasher_overdrive_remaining_frames", 0)) == SmasherOverdriveState.DURATION_FRAMES,
		"temporary skill locks should pause instead of consuming the safety window"
	)
	for frame in SmasherOverdriveState.DURATION_FRAMES:
		duration_state.update_input({}, 2002 + frame, 20.0, Vector2.ZERO, config, deps)
	_expect(not duration_state.is_active(), "the safety backstop must expire the trajectory field")


func _test_conflicting_ball_control() -> void:
	var state := SmasherOverdriveState.new()
	var deps := _build_deps()
	deps["smasher_magnum_grip_state"] = FakeActiveState.new()
	state.update_input(
		{"secondary_action_pressed": true}, 3000, 300.0, Vector2.ZERO,
		{"ball_active": true, "player_skill_input_locked": false}, deps
	)
	_expect(not state.is_armed(), "overdrive should not arm while Magnum Grip owns continuous ball steering")

	# 양손 클릭: 파워스매싱이 같은 접촉에서 발동해 자기 포물선 속도장을 소유한다.
	# 벽력유성이 뒤에서 heading 을 덮으면 둘 다 망가지므로 발사가 막혀야 한다.
	for conflict_kind in ["freeze", "parabola"]:
		var power_state := FakePowerSmashState.new()
		if conflict_kind == "freeze":
			power_state.freeze = true
		else:
			power_state.parabola = true
		var harness: Dictionary = _drive_player_paddle_hit(
			{"secondary_action_pressed": true}, Vector2(5.0, -10.0), {}, {"power_state": power_state}
		)
		_expect(
			not harness["state"].is_active(),
			"a power-smash %s owning the ball must block the 벽력유성 launch on the same contact" % conflict_kind
		)


# --- helpers ---------------------------------------------------------------


func _build_deps() -> Dictionary:
	var config := SmasherSkillConfig.new()
	config.unlock_and_equip_skill("smasher_overdrive")
	return {"skill_config": config, "skill_state": FakeSkillState.new()}


func _motion_context() -> Dictionary:
	return {
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"hitbox_padding": 5.0,
		"ball_size": 28.6,
		"width": 760.0,
	}


# 실전 발사 경로를 그대로 태운다: step_motion -> _process_paddle(is_player).
func _drive_player_paddle_hit(
	input_snapshot: Dictionary,
	out_vel: Vector2,
	extra_context: Dictionary = {},
	extra_deps: Dictionary = {}
) -> Dictionary:
	var state := SmasherOverdriveState.new()
	var deps := _build_deps()
	deps.merge(extra_deps, true)
	var reader := FakeInputReader.new()
	reader.snapshot = input_snapshot
	deps["input_reader"] = reader
	deps["motion_stepper"] = FakePaddleMotionStepper.new()
	var controller := FakePaddleBounceController.new()
	controller.out_vel = out_vel
	deps["paddle_bounce_controller"] = controller
	deps["smasher_overdrive_state"] = state

	var scene := {
		"ball_pos": Vector2(380.0, 680.0),
		"ball_vel": Vector2(2.0, 9.0),
		"ball_impact_boost": 1.0,
		"special_gauge": 300.0,
	}
	var context := {
		"ball_size": 28.6,
		"selected_character_type": "smasher",
		"ball_active": true,
		"current_msec": 5000,
	}
	context.merge(extra_context, true)
	BallMotionEventProcessor.new().step_motion(scene, 1.0, context, deps, {})
	return {"state": state, "scene": scene, "deps": deps}


# 궤도 단언 전용: 발사 상태를 실전 경로로 만들어 돌려준다.
func _launched_state(direction: int, out_vel: Vector2) -> Object:
	var snapshot := {"secondary_action_pressed": true}
	if direction != 0:
		snapshot["power_smash_direction"] = direction
	return _drive_player_paddle_hit(snapshot, out_vel)["state"]


func _vec(source: Dictionary, key: String) -> Vector2:
	var value: Variant = source.get(key, Vector2.ZERO)
	return value if value is Vector2 else Vector2.ZERO


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)

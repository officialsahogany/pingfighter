extends SceneTree

# hud_bumper_dwell_state 단독 계약: 깊이 곡선(0 → 12 → 0), 8프레임 소유, 방출 프레임
# 위치/속도/skip, 반 프레임 스텝 누적, reset 취소, 시각 스냅샷, 방출 one-shot 게이트.

const Dwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")
var _failures: Array[String] = []


func _init() -> void:
	_expect(is_zero_approx(Dwell.get_depth_px(0.0)), "depth 0 at contact")
	_expect(is_equal_approx(Dwell.get_depth_px(3.0), Dwell.MAX_DEPTH_PX), "max depth at sink end")
	_expect(is_equal_approx(Dwell.get_depth_px(4.0), Dwell.MAX_DEPTH_PX), "held at hold end")
	_expect(is_zero_approx(Dwell.get_depth_px(8.0)), "depth 0 at release")
	_expect(Dwell.get_depth_px(1.5) > Dwell.get_depth_px(0.5) and Dwell.get_depth_px(6.0) > Dwell.get_depth_px(7.0), "monotone sink and spring")
	_expect(Dwell.get_phase_for(1.0) == "sink" and Dwell.get_phase_for(3.5) == "hold" and Dwell.get_phase_for(6.0) == "spring", "phase names")

	var dwell := Dwell.new()
	_expect(not dwell.is_active() and dwell.apply_dwell_ball_motion(1.0).is_empty(), "inactive returns nothing")
	var contact := Vector2(100.0, 650.0)
	var normal := Vector2(1.0, 0.0)
	var exit := Vector2(26.0, -4.0)
	dwell.begin("player_gauge", contact, normal, exit)
	_expect(dwell.is_active() and dwell.get_serial() == 1, "begin activates with serial 1")
	var snapshot: Dictionary = dwell.get_visual_snapshot()
	_expect(bool(snapshot.get("active", false)) and str(snapshot.get("obstacle_id", "")) == "player_gauge" and snapshot.get("normal") == normal, "visual snapshot carries identity")
	# 한 프레임씩: 위치는 법선 반대(-x)로 가라앉고, 속도 0, skip true.
	var result: Dictionary = dwell.apply_dwell_ball_motion(1.0)
	_expect(bool(result.get("skip_ball_motion_step", false)) and result.get("ball_vel") == Vector2.ZERO, "owned frame parks the ball")
	_expect(float(result.get("ball_pos", contact).x) < contact.x and is_equal_approx(float(result.get("ball_pos", contact).y), contact.y), "sinks against the normal")
	for _i in range(6):
		result = dwell.apply_dwell_ball_motion(1.0)
	_expect(bool(result.get("skip_ball_motion_step", false)), "frame 7 still owned")
	result = dwell.apply_dwell_ball_motion(1.0)
	_expect(not bool(result.get("skip_ball_motion_step", true)), "frame 8 releases")
	_expect(result.get("ball_pos") == contact and result.get("ball_vel") == exit, "release restores contact point and exit velocity")
	_expect(not dwell.is_active() and dwell.consume_release(0) and not dwell.consume_release(1), "release one-shot gate by serial")

	# 반 프레임 스텝(fps_scale 0.5): 16번째 스텝에 방출.
	dwell.begin("boss_orb", contact, Vector2(0.0, 1.0), exit)
	var released_step := -1
	for step in range(1, 20):
		var half: Dictionary = dwell.apply_dwell_ball_motion(0.5)
		if not bool(half.get("skip_ball_motion_step", true)):
			released_step = step
			break
	_expect(released_step == 16, "half-frame steps release on step 16 (got %d)" % released_step)

	# reset 은 소유를 취소하고 방출 게이트를 열지 않는다.
	dwell.begin("player_dash", contact, normal, exit)
	var serial_before := dwell.get_serial()
	dwell.reset()
	_expect(not dwell.is_active() and dwell.apply_dwell_ball_motion(1.0).is_empty(), "reset cancels ownership")
	_expect(not dwell.consume_release(serial_before - 1), "reset never marks a release")
	_expect(dwell.get_visual_snapshot().is_empty(), "no snapshot after reset")

	# 초식구슬 프로필: 6px·6f(sink 2·hold 1·spring 3), 스냅샷/방출 기록에 구슬 기하 동반.
	var spring := Dwell.new()
	spring.begin("skill_orb_4", Vector2(249.0, 580.0), Vector2.UP, Vector2(10.0, -10.0), Vector2(249.0, 604.0), 24.0)
	_expect(is_equal_approx(spring.get_max_depth_px(), Dwell.SKILL_ORB_MAX_DEPTH_PX) and is_equal_approx(spring.get_total_frames(), 6.0), "skill orb profile depth / 6f")
	var spring_snapshot: Dictionary = spring.get_visual_snapshot()
	_expect(spring_snapshot.get("obstacle_center") == Vector2(249.0, 604.0) and is_equal_approx(float(spring_snapshot.get("obstacle_radius", 0.0)), 24.0) and is_equal_approx(float(spring_snapshot.get("max_depth_px", 0.0)), Dwell.SKILL_ORB_MAX_DEPTH_PX), "snapshot carries orb centre, radius and profile depth")
	var spring_deepest := 0.0
	var spring_released := -1
	for frame in range(1, 8):
		var step: Dictionary = spring.apply_dwell_ball_motion(1.0)
		# 법선 UP 의 반대 = 아래(+y)로 가라앉는다.
		spring_deepest = maxf(spring_deepest, float(step.get("ball_pos", Vector2(0, 580)).y) - 580.0)
		if not bool(step.get("skip_ball_motion_step", true)) and spring_released < 0:
			spring_released = frame
	_expect(spring_released == 6 and is_equal_approx(spring_deepest, Dwell.SKILL_ORB_MAX_DEPTH_PX), "skill orb releases on frame 6 after sinking to the profile depth (frame %d, %.2f)" % [spring_released, spring_deepest])
	_expect(is_equal_approx(float(spring.get_last_release().get("max_depth_px", 0.0)), Dwell.SKILL_ORB_MAX_DEPTH_PX) and spring.get_last_release().get("obstacle_center") == Vector2(249.0, 604.0), "release record keeps the profile depth and orb centre")
	_expect(is_equal_approx(Dwell.get_depth_px_for_profile(2.0, 6.0, 6.0, 2.0, 3.0), 6.0) and is_zero_approx(Dwell.get_depth_px_for_profile(6.0, 6.0, 6.0, 2.0, 3.0)), "profile curve: max at sink end, zero at release")

	if _failures.is_empty():
		print("hud_bumper_dwell_state_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)

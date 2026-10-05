extends SceneTree

# 세린 월영참/혈영참 검기 벽 뱅크샷 씰(2026-09-22, 사용자 요청 "연환팽이와 동일한 메커니즘").
# 검기에 맞은 공은 연환팽이 레인(BallWallBankShotLane)을 탄다: 목표 벽까지 포물선(벽쪽 커브) → 첫 벽 반사 +30%
# (= 검기 최고 속도, 보스 쪽 상향) → 보스 가드 시 타격 전 속도 복원. 생산 경로(검기 타격 → 프레임 모션 커브 →
# _process_wall → _process_paddle 보스 가드)를 관통하고, 달지 연환팽이 레인이 추출 뒤에도 같은 수치를 내는지 대조한다.

const ViperSkillRuntime := preload("res://scripts/characters/viper_skill_runtime.gd")
const ViperSkillGeometry := preload("res://scripts/characters/viper_skill_geometry.gd")
const BallWallBankShotLane := preload("res://scripts/ball/ball_wall_bank_shot_lane.gd")
const BallFrameMotionController := preload("res://scripts/ball/ball_frame_motion_controller.gd")
const BallMotionEventProcessor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const WallBounceController := preload("res://scripts/ball/wall_bounce_controller.gd")
const DaljiVisionChosikState := preload("res://scripts/characters/dalji_vision_chosik_state.gd")
const BallFixture := preload("res://tests/support/hud_obstacle_fixture.gd")
const PaddleBounceController := preload("res://scripts/ball/paddle_bounce_controller.gd")
const PaddleBounceState := preload("res://scripts/ball/paddle_bounce_state.gd")

const FIELD_WIDTH := 760.0
const FIELD_HEIGHT := 750.0
const AIR_CAP := 40.0
const DARK_CAP := 50.0


class FakeInput:
	var snapshot := {"left_pressed": false, "right_pressed": false, "up_pressed": false, "down_pressed": false, "direction": 0.0}

	func get_snapshot() -> Dictionary:
		return snapshot


class FakeSkillConfig:
	func is_skill_equipped(skill_name: String) -> bool:
		return skill_name in ["blade_rush", "dark_blade"]

	func get_skill_cost(skill_name: String) -> float:
		if skill_name == "blade_rush":
			return 200.0
		if skill_name == "dark_blade":
			return 150.0
		return 0.0


class FakeSkillState:
	var triggered: Array = []

	func trigger_configured_cooldown(skill_name: String, _now_msec: int, _skill_config: Object) -> void:
		triggered.append(skill_name)

	func get_configured_cooldown_remaining(_skill_name: String, _now_msec: int, _skill_config: Object) -> float:
		return 0.0


class FakeAudio:
	func play_viper_blade_spin() -> void:
		pass

	func stop_viper_blade_spin() -> void:
		pass

	func play_viper_blade() -> void:
		pass

	func play_dash_start(_is_half: bool) -> void:
		pass

	func play_dash_delay() -> void:
		pass

	func stop_dash_delay() -> void:
		pass

	func play_dash_charge() -> void:
		pass


class FakeOrbHud:
	func trigger_gauge_spin(_now_msec: int) -> void:
		pass

	func trigger_dash_token_spin(_now_msec: int) -> void:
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
		var collision_pos: Vector2 = player_pos
		if player_pos != Vector2.ZERO:
			collision_pos = Vector2(player_pos.x, 680.0)
		return {"player_pos": collision_pos, "player_y": collision_pos.y, "viper_jetpack_offset_y": 0.0, "viper_jetpack_floor_y": 680.0}


class FakePerkState:
	var gold := 0

	func get_runtime_skill_level(_skill_id: String) -> int:
		return 0

	func award_gold(amount: int) -> int:
		gold += max(0, amount)
		return gold


class FakePaddleBounceController:
	extends RefCounted
	var result: Dictionary

	func _init(next_result: Dictionary) -> void:
		result = next_result

	func bounce(_paddle_x: float, _paddle_w: float, _is_player: bool, _context: Dictionary, _deps: Dictionary, _callbacks: Dictionary) -> Dictionary:
		return result.duplicate(true)


var _failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_lane_owner_lookup()
	_test_edge_offset_drives_curve_strength()
	_test_air_blade_bank_shot_full_production_path()
	_test_dark_blade_bank_shot_and_boss_guard_before_wall()
	_test_player_rehit_and_round_reset_clear_lane()
	_test_full_ball_controller_wall_boost_then_player_rehit()
	_test_item_slots_consume_bank_shot()
	_test_dalji_lane_parity_after_extraction()
	if _failed:
		quit(1)
		return
	print("viper_blade_wall_bank_shot_smoke: ok")
	quit(0)


# 굴곡 강도 = 검기 폭 안에서의 타격 위치(사용자 요청 2026-09-22 2차): 중앙은 기존처럼 직선, 가장자리로 갈수록 커브가 심해진다.
func _test_edge_offset_drives_curve_strength() -> void:
	var deadzone: float = ViperSkillRuntime.BLADE_BANK_SHOT_CENTER_DEADZONE
	var min_strength: float = ViperSkillRuntime.BLADE_BANK_SHOT_MIN_CURVE_STRENGTH
	_expect(deadzone > 0.0 and deadzone < 1.0 and min_strength > 0.0 and min_strength < 1.0, "fixture: the deadzone and minimum strength constants are in range")

	# 중앙 타격: 무장 없음, 발사 = 검기 타격 속도·방향 그대로(직선), 캡 창도 열리지 않는다.
	var incoming := Vector2(-14.0, -4.0)
	var straight_vel: Vector2 = ViperSkillGeometry.blade_hit_velocity(incoming, 1.0, AIR_CAP, 0, false, 1.0, ViperSkillRuntime.AIR_BLADE_HIT_SPEED_MULT, ViperSkillRuntime.DARK_BLADE_HIT_SPEED_MULT)
	var center: Dictionary = _fire_blade_and_hit(false, incoming, 0, 0.0)
	var center_runtime: Object = center["runtime"]
	_expect(_same_vector2(center["launch_vel"], straight_vel, 0.0001), "a centre hit should launch exactly like the plain blade hit (%s vs %s)" % [str(center["launch_vel"]), str(straight_vel)])
	_expect(not center_runtime.is_blade_wall_bank_shot_pending(), "a centre hit should not arm the wall bank shot")
	_expect(center_runtime.get_boosted_ball_speed_cap() == 0.0, "a centre hit should not open the lane speed-cap window")
	_expect(not bool(center_runtime.get_snapshot().get("shadow_curve_active", true)), "a centre hit should leave no curve lane armed at all")
	_expect(bool(center_runtime.is_blade_hud_pierce_armed()), "a centre hit still arms the HUD obstacle pierce")
	var straight_scene := {"ball_vel": center["launch_vel"]}
	var frame_motion := BallFrameMotionController.new()
	for _frame in range(24):
		frame_motion.update_dalji_vision_ball_modifiers(straight_scene, 1.0, {"viper_skill_runtime": center_runtime})
	_expect(_same_vector2(_get_vector2(straight_scene, "ball_vel", Vector2.ZERO), center["launch_vel"], 0.0001), "a centre hit should stay perfectly straight through 24 live motion ticks")

	# 경계: deadzone 안쪽은 직선, 바로 밖은 최소 강도로 무장.
	var inside: Dictionary = _fire_blade_and_hit(false, incoming, 0, deadzone - 0.02)
	_expect(not inside["runtime"].is_blade_wall_bank_shot_pending(), "just inside the deadzone stays straight")
	_expect(_same_vector2(inside["launch_vel"], straight_vel, 0.0001), "just inside the deadzone keeps the plain blade launch")
	var outside: Dictionary = _fire_blade_and_hit(false, incoming, 0, deadzone + 0.02)
	_expect(outside["runtime"].is_blade_wall_bank_shot_pending(), "just outside the deadzone arms the bank shot")
	var outside_strength: float = float(outside["runtime"].get_blade_wall_bank_shot_snapshot().get("curve_strength", 0.0))
	_expect(outside_strength >= min_strength - 0.001 and outside_strength <= min_strength + 0.08, "just outside the deadzone should use about the minimum curve strength (%.3f)" % outside_strength)

	# 가장자리로 갈수록 강도·굴곡·속도 배분이 단조 증가한다.
	var previous_strength := 0.0
	var previous_bend := -1.0
	var previous_launch_speed := straight_vel.length() + 1.0
	var full_edge: float = ViperSkillRuntime.BLADE_BANK_SHOT_FULL_CURVE_EDGE
	_expect(full_edge > deadzone and full_edge <= 1.0, "fixture: the full-strength plateau sits between the deadzone and the tip")
	for edge_t: float in [0.36, 0.48, 0.60, full_edge]:
		var leg: Dictionary = _fire_blade_and_hit(false, incoming, 0, edge_t)
		var runtime: Object = leg["runtime"]
		var lane: Dictionary = runtime.get_blade_wall_bank_shot_snapshot()
		var strength: float = float(lane.get("curve_strength", 0.0))
		var launch: Vector2 = leg["launch_vel"]
		var label := "edge_t=%.2f" % edge_t
		_expect(runtime.is_blade_wall_bank_shot_pending(), "%s: an off-centre hit arms the bank shot" % label)
		_expect(strength > previous_strength + 0.001, "%s: curve strength should grow toward the edge (%.3f > %.3f)" % [label, strength, previous_strength])
		_expect(launch.y < 0.0, "%s: the launch still climbs" % label)
		# 벽은 공이 가던 쪽(왼쪽)이고, 가장자리 위치는 굴곡의 세기만 정한다.
		_expect_eq(str(lane.get("pending_wall_boost_side", "")), "left", "%s: the armed wall follows the ball's own heading" % label)
		# 발사 방향이 직선에서 더 많이 벌어지고(굴곡), 발사 속도는 더 낮아진다(벽 가속 몫이 커진다).
		var bend: float = launch.normalized().angle_to(straight_vel.normalized())
		_expect(absf(bend) > previous_bend + 0.001, "%s: the launch should bend further off the straight line (%.4f rad)" % [label, absf(bend)])
		_expect(launch.length() < previous_launch_speed - 0.001, "%s: the launch speed should drop as the wall boost share grows (%.3f)" % [label, launch.length()])
		# 강도와 무관하게 "첫 벽 반사 뒤 = 검기 타격 속도" 불변식.
		var wall_mult: float = float(lane.get("wall_rebound_mult", 0.0))
		_expect_close(launch.length() * wall_mult, straight_vel.length(), "%s: launch speed times the wall multiplier should return the blade hit speed" % label)
		var wall_result: Dictionary = runtime.consume_wall_rebound_speed_boost(launch, "left", launch.length(), 1.0)
		_expect_close(_get_vector2(wall_result, "ball_vel", Vector2.ZERO).length(), straight_vel.length(), "%s: the real wall rebound lands on the blade hit speed" % label)
		previous_strength = strength
		previous_bend = absf(bend)
		previous_launch_speed = launch.length()
	_expect_close(previous_strength, 1.0, "the plateau edge should already use the full Linked Tops curve strength")
	# 평탄 구간(폭 72%~끝)은 전부 순수 연환팽이 커브와 동일해야 한다(실플레이 2026-09-22: "가장자리 끝도 예전보다 덜 휜다").
	var pure_curve_start := Vector2(-1.0, -BallWallBankShotLane.WALLWARD_CURVE_VERTICAL_RATIO).normalized()
	for plateau_t: float in [full_edge, 0.85, 1.0]:
		var plateau: Dictionary = _fire_blade_and_hit(false, incoming, 0, -plateau_t)
		var plateau_lane: Dictionary = plateau["runtime"].get_blade_wall_bank_shot_snapshot()
		_expect_close(float(plateau_lane.get("curve_strength", 0.0)), 1.0, "edge_t=-%.2f should use the full curve strength" % plateau_t)
		_expect_close(float(plateau_lane.get("wall_rebound_mult", 0.0)), BallWallBankShotLane.WALL_REBOUND_SPEED_MULT, "edge_t=-%.2f should use the full +30 percent wall boost" % plateau_t)
		_expect(_same_vector2(plateau["launch_vel"].normalized(), pure_curve_start, 0.0001), "edge_t=-%.2f should launch exactly along the pure Linked Tops arc (%s)" % [plateau_t, str(plateau["launch_vel"].normalized())])
		_expect_close(plateau["launch_vel"].length(), straight_vel.length() / BallWallBankShotLane.WALL_REBOUND_SPEED_MULT, "edge_t=-%.2f keeps the full-strength launch speed split" % plateau_t)

	# 좌우 어느 가장자리에 맞든 목표 벽은 공이 가던 쪽이고, 같은 거리면 굴곡 세기도 같다.
	# (맞은 가장자리 쪽 벽을 노리게 하면 반대로 날아가던 공이 중간 강도에서 아래로 꺾인다 — 구현 주석 참조.)
	var expected_side_strength: float = lerpf(min_strength, 1.0, clampf((0.9 - deadzone) / (full_edge - deadzone), 0.0, 1.0))
	for side_edge_t: float in [-0.9, 0.9]:
		var rightward: Dictionary = _fire_blade_and_hit(false, Vector2(16.0, -5.0), 0, side_edge_t)
		var rightward_lane: Dictionary = rightward["runtime"].get_blade_wall_bank_shot_snapshot()
		_expect_eq(str(rightward_lane.get("pending_wall_boost_side", "")), "right", "a right-travelling ball banks toward the right wall (edge_t=%.1f)" % side_edge_t)
		_expect(rightward["launch_vel"].x > 0.0 and rightward["launch_vel"].y < 0.0, "a right-travelling ball launches rightward and climbing (edge_t=%.1f)" % side_edge_t)
		_expect_close(float(rightward_lane.get("curve_strength", 0.0)), expected_side_strength, "both edges give the same curve strength at the same distance from centre (edge_t=%.1f)" % side_edge_t)

	# 굴곡의 크기 = 포물선 한 바퀴 동안 진행 방향이 휘는 총 각도. 중앙(0) < 중간(0.55) < 가장자리(1.0).
	# (경로 이탈 픽셀은 강도가 클수록 발사 속도가 낮아 호를 늦게 끝내므로 24틱 비교로는 뒤집힌다.)
	var sweeps: Array[float] = []
	for edge_t: float in [0.0, 0.45, full_edge]:
		var leg: Dictionary = _fire_blade_and_hit(false, incoming, 0, edge_t)
		var launch: Vector2 = leg["launch_vel"]
		var scene := {"ball_vel": launch}
		var motion := BallFrameMotionController.new()
		var arc_frames: int = ceili(maxf(1.0, float(leg["runtime"].get_blade_wall_bank_shot_snapshot().get("wall_curve_duration_frames", 1.0))))
		var sweep := 0.0
		for _frame in range(arc_frames):
			motion.update_dalji_vision_ball_modifiers(scene, 1.0, {"viper_skill_runtime": leg["runtime"]})
			sweep = maxf(sweep, absf(_get_vector2(scene, "ball_vel", Vector2.ZERO).angle_to(launch)))
		sweeps.append(rad_to_deg(sweep))
	_expect(sweeps[0] <= 0.01, "the centre shot never bends at all (%.3f deg)" % sweeps[0])
	_expect(sweeps[1] > 20.0, "the mid-edge shot bends visibly across its arc (%.1f deg)" % sweeps[1])
	_expect(sweeps[2] > sweeps[1] + 10.0, "the edge shot bends much harder than the mid-edge shot (%.1f vs %.1f deg)" % [sweeps[2], sweeps[1]])


func _test_lane_owner_lookup() -> void:
	var runtime: Object = ViperSkillRuntime.new()
	var dalji: Object = DaljiVisionChosikState.new()
	var owners: Array = BallWallBankShotLane.owners({"dalji_vision_chosik_state": dalji, "viper_skill_runtime": runtime, "other": RefCounted.new()}, "consume_wall_rebound_speed_boost")
	_expect(owners.size() == 2 and owners[0] == dalji and owners[1] == runtime, "both bank-shot owners should be discovered in BANK_SHOT_OWNER_DEP_KEYS order")
	_expect(BallWallBankShotLane.owners({"viper_skill_runtime": RefCounted.new()}, "apply_wallward_curve").is_empty(), "objects without the lane API must not be treated as owners")
	for method_name: String in ["apply_wallward_curve", "consume_wall_rebound_speed_boost", "advance_ball_motion_modifiers", "get_boosted_ball_speed_cap", "consume_boss_guard_wall_speed_restore_effective_speed", "end_pending_wall_bank_shot"]:
		_expect(runtime.has_method(method_name) and dalji.has_method(method_name), "both owners should expose the shared lane method %s" % method_name)
	_expect(not runtime.is_blade_wall_bank_shot_pending(), "a fresh Viper runtime has no pending bank shot")
	_expect(runtime.get_boosted_ball_speed_cap() == 0.0, "a fresh Viper runtime opens no bank-shot speed cap")
	# 대기 접기(end_pending_wall_bank_shot)는 커브·벽 가속만 끝낸다: 캡 창과 이미 저장된 가드 복원 속도는 남는다.
	# 통째로 비우는 clear_blade_wall_bank_shot 과 다르다(플레이어 재타격·라운드 리셋 전용).
	for owner: Object in [runtime, dalji]:
		var lane: Object = owner.get("blade_wall_bank_shot") if owner == runtime else owner.get("_bank_shot")
		lane.arm("left", 20.0, 10.0, 0.5, Vector2(300.0, 500.0), FIELD_WIDTH)
		var consumed: Dictionary = lane.consume_wall_rebound_speed_boost(Vector2(-20.0, 0.0), "left", 20.0, 1.0)
		_expect(not consumed.is_empty(), "fixture: the first arm is consumed at its wall")
		lane.arm("right", 18.0, 9.0, 0.5, Vector2(300.0, 500.0), FIELD_WIDTH)
		var cap_before: float = owner.get_boosted_ball_speed_cap()
		var restore_before: float = float(lane.get_snapshot().get("boss_guard_restore_effective_speed", 0.0))
		_expect(lane.is_pending() and cap_before > 0.0 and restore_before > 0.0, "fixture: a second arm is pending with an open cap and a stored restore")
		owner.end_pending_wall_bank_shot()
		_expect(not lane.is_pending(), "end_pending_wall_bank_shot folds the pending curve")
		_expect_close(owner.get_boosted_ball_speed_cap(), cap_before, "end_pending_wall_bank_shot keeps the cap window")
		_expect_close(float(lane.get_snapshot().get("boss_guard_restore_effective_speed", 0.0)), restore_before, "end_pending_wall_bank_shot keeps the stored boss-guard restore")
		_expect(lane.get_snapshot().get("last_curve_direction", Vector2.ONE) == Vector2.ZERO, "a folded lane forgets its backstop direction")


# 월영참(air): 왼쪽으로 낮게 날아온 공을 검기가 맞힘 → 왼쪽 벽으로 포물선 → 벽 +30% → 보스 가드 복원.
func _test_air_blade_bank_shot_full_production_path() -> void:
	# 가장자리 끝(-1.0) 타격 = 연환팽이 전부 강도. 왼쪽 가장자리라 왼쪽 벽으로 뱅크샷.
	var leg: Dictionary = _fire_blade_and_hit(false, Vector2(-14.0, -4.0), 0, -1.0)
	var runtime: Object = leg["runtime"]
	var launch_vel: Vector2 = leg["launch_vel"]
	var ball_pos: Vector2 = leg["ball_pos"]
	var pre_hit_speed: float = Vector2(-14.0, -4.0).length()
	var blade_hit_speed: float = ViperSkillGeometry.blade_hit_velocity(Vector2(-14.0, -4.0), 1.0, AIR_CAP, 0, false, 1.0, ViperSkillRuntime.AIR_BLADE_HIT_SPEED_MULT, ViperSkillRuntime.DARK_BLADE_HIT_SPEED_MULT).length()
	_expect(blade_hit_speed < AIR_CAP and absf(blade_hit_speed - pre_hit_speed * ViperSkillRuntime.AIR_BLADE_HIT_SPEED_MULT) <= 0.01, "fixture: a slow incoming ball takes the full air blade multiplier below the 40 cap")
	var expected_launch_speed: float = blade_hit_speed / BallWallBankShotLane.WALL_REBOUND_SPEED_MULT
	_expect_close(launch_vel.length(), expected_launch_speed, "air blade launch speed should be the blade hit speed divided by the wall rebound multiplier")
	_expect(launch_vel.x < 0.0, "a left-travelling ball should bank toward the left wall")
	_expect(launch_vel.y < 0.0, "the blade arc starts climbing")
	_expect(absf(launch_vel.normalized().dot(Vector2(-1.0, -BallWallBankShotLane.WALLWARD_CURVE_VERTICAL_RATIO).normalized()) - 1.0) <= 0.0001, "launch direction should be the lane curve start (side, ±0.85) normalized")
	var lane_snapshot: Dictionary = runtime.get_blade_wall_bank_shot_snapshot()
	_expect_eq(str(lane_snapshot.get("pending_wall_boost_side", "")), "left", "the hit should arm exactly the targeted wall")
	_expect_close(float(lane_snapshot.get("pending_pre_hit_speed", 0.0)), pre_hit_speed, "the lane should remember the pre-hit speed for the boss-guard restore")
	_expect_close(float(lane_snapshot.get("wall_curve_vertical_sign", 0.0)), -1.0, "the blade arc always rises first, then dives into the wall")
	var high: Dictionary = _fire_blade_and_hit(true, Vector2(-30.0, -10.0), 24, -1.0)
	_expect(float(high["ball_pos"].y) < FIELD_HEIGHT * 0.5, "fixture: the dark blade contact point sits in the upper half")
	_expect(high["launch_vel"].y < 0.0 and float(high["runtime"].get_blade_wall_bank_shot_snapshot().get("wall_curve_vertical_sign", 0.0)) == -1.0, "an upper-half blade hit still launches climbing (override of the Linked Tops dip-first rule)")
	_expect(runtime.is_blade_wall_bank_shot_pending(), "the hit should leave the bank shot pending")
	_expect(not bool(runtime.get_snapshot().get("shadow_curve_active", true)), "the bank shot replaces the shared outward-curve lane (no shadow curve armed)")
	_expect_close(float(runtime.get_blade_hit_speed_cap()), AIR_CAP, "the blade speed cap stays at 40 so the post-wall speed is allowed")
	_expect_close(runtime.get_boosted_ball_speed_cap(), expected_launch_speed, "arming opens the lane cap window at the launch speed")
	_expect(bool(runtime.is_blade_hud_pierce_armed()), "HUD obstacle pierce is still armed by the hit")
	var upward_ratio: float = float(lane_snapshot.get("pending_wall_upward_ratio", 0.0))
	var expected_height_t: float = clampf((ball_pos.y - FIELD_HEIGHT * 0.5) / (FIELD_HEIGHT * 0.5), 0.0, 1.0)
	_expect_close(upward_ratio, lerpf(BallWallBankShotLane.WALL_REBOUND_UPWARD_RATIO_MIN, BallWallBankShotLane.WALL_REBOUND_UPWARD_RATIO_MAX, expected_height_t), "the rebound climb ratio should follow the hit height (lower hit → steeper)")

	# 프레임 모션 커브: 생산 update_dalji_vision_ball_modifiers 가 세린 런타임을 소유자로 틱한다. 홀드 프레임은 커브를 안 돌린다.
	var frame_motion := BallFrameMotionController.new()
	var deps: Dictionary = {"viper_skill_runtime": runtime}
	var held_scene := {"ball_vel": launch_vel, "skip_ball_motion_step": true}
	frame_motion.update_dalji_vision_ball_modifiers(held_scene, 1.0, deps)
	_expect_eq(held_scene.get("ball_vel", Vector2.ZERO), launch_vel, "owner-controlled hold frames must not advance the blade arc")
	var curve_scene := {"ball_vel": launch_vel}
	var curve_duration: float = float(lane_snapshot.get("wall_curve_duration_frames", 10.0))
	_expect(curve_duration >= BallWallBankShotLane.WALLWARD_CURVE_MIN_FRAMES and curve_duration <= BallWallBankShotLane.WALLWARD_CURVE_MAX_FRAMES, "arc duration should stay inside the lane clamp")
	var descended := false
	for _frame in range(ceili(curve_duration)):
		frame_motion.update_dalji_vision_ball_modifiers(curve_scene, 1.0, deps)
		var vel: Vector2 = curve_scene.get("ball_vel", Vector2.ZERO)
		_expect_close(vel.length(), expected_launch_speed, "the arc preserves the launch speed")
		_expect(vel.x < 0.0, "the arc never turns away from the targeted wall")
		if vel.y > 0.0:
			descended = true
	_expect(descended, "the arc should dive toward the wall in its second half (parabola)")
	var curved_velocity: Vector2 = curve_scene.get("ball_vel", Vector2.ZERO)
	_expect(curved_velocity.normalized().dot(launch_vel.normalized()) < 0.75, "the pre-wall trajectory should form a strong curve instead of a nearly straight line")

	# 첫 벽: 생산 _process_wall → wall_bounce_controller 가 세린 런타임에서 +30% 를 소비. 반대 벽은 무시.
	_expect(runtime.consume_wall_rebound_speed_boost(curved_velocity, "right").is_empty(), "the opposite wall must not consume the armed rebound boost")
	_expect(runtime.is_blade_wall_bank_shot_pending(), "an ignored opposite-wall contact keeps the bank shot pending")
	var wall_scene := {"ball_pos": Vector2(14.0, ball_pos.y), "ball_vel": curved_velocity, "ball_impact_boost": 1.0}
	var wall_processor := BallMotionEventProcessor.new()
	var wall_controller := WallBounceController.new()
	var wall_deps: Dictionary = {"wall_bounce_controller": wall_controller, "viper_skill_runtime": runtime}
	_expect(not wall_processor._process_wall({"side": "left", "impact_pos": Vector2(0.0, ball_pos.y)}, wall_scene, {"height": FIELD_HEIGHT}, wall_deps), "the blade bank shot should not request a rematch")
	var wall_velocity: Vector2 = wall_scene.get("ball_vel", Vector2.ZERO)
	_expect_close(wall_velocity.length(), curved_velocity.length() * BallWallBankShotLane.WALL_REBOUND_SPEED_MULT, "the armed first wall rebound should leave the wall at exactly 30 percent more speed")
	_expect_close(wall_velocity.length(), blade_hit_speed, "after the wall the ball reaches exactly the blade hit speed the old straight launch had")
	_expect(wall_velocity.x > 0.0 and wall_velocity.y < 0.0, "the first wall rebound should leave the wall and travel bossward")
	_expect_close(absf(wall_velocity.y / wall_velocity.x), upward_ratio, "the rebound climb ratio should be the one armed at the hit")
	var capped: Dictionary = _fire_blade_and_hit(false, Vector2(-30.0, -10.0), 0, -1.0)
	var capped_launch: Vector2 = capped["launch_vel"]
	_expect_close(capped_launch.length(), AIR_CAP / BallWallBankShotLane.WALL_REBOUND_SPEED_MULT, "a fast incoming ball launches at the 40 cap divided by the wall multiplier")
	var capped_wall: Dictionary = capped["runtime"].consume_wall_rebound_speed_boost(capped_launch, "left", capped_launch.length(), 1.0)
	_expect_close(_get_vector2(capped_wall, "ball_vel", Vector2.ZERO).length(), AIR_CAP, "after the wall a capped launch lands exactly on the 40 blade cap")
	_expect(bool(wall_scene.get("viper_blade_wall_rebound_boosted", false)), "the production wall path should publish the one-shot blade boost")
	_expect(not bool(wall_scene.get("dalji_vision_wall_rebound_boosted", false)), "the blade boost must not masquerade as the Linked Tops boost")
	_expect(not runtime.is_blade_wall_bank_shot_pending(), "the wall contact consumes the pending bank shot")
	_expect_close(runtime.get_boosted_ball_speed_cap(), blade_hit_speed, "the wall rebound re-opens the lane cap window at the boosted speed")
	_expect(BallFrameMotionController.new()._get_effective_speed_cap({"max_ball_speed": 10.0}, 1.0, {"viper_skill_runtime": runtime}) >= blade_hit_speed, "the effective cap (lane window / blade cap) must let the boosted ball through a 10 base cap")
	runtime.clear_blade_hit_speed_cap()
	_expect_close(BallFrameMotionController.new()._get_effective_speed_cap({"max_ball_speed": 10.0}, 1.0, {"viper_skill_runtime": runtime}), blade_hit_speed, "with the blade cap cleared the lane window alone still carries the boosted speed")
	_expect_close(float(runtime.get_blade_wall_bank_shot_snapshot().get("boss_guard_restore_effective_speed", 0.0)), pre_hit_speed, "the wall hit should remember the effective pre-hit speed for the boss-guard restore")
	var straight_scene := {"ball_vel": wall_velocity}
	for _frame in range(8):
		frame_motion.update_dalji_vision_ball_modifiers(straight_scene, 1.0, deps)
	var straight_velocity: Vector2 = straight_scene.get("ball_vel", Vector2.ZERO)
	_expect(straight_velocity.normalized().dot(wall_velocity.normalized()) > 0.999, "after the wall the ball flies straight (curve released)")

	# 보스 가드: 생산 _process_paddle 이 세린 런타임에서 복원 속도를 소비해 타격 전 속도로 되돌린다.
	var guard_scene := wall_scene.duplicate(true)
	var guarded_direction := Vector2(0.25, 1.0).normalized()
	var guard_committed: bool = wall_processor._process_paddle({"is_player": false, "paddle_x": 330.0, "paddle_w": 100.0}, guard_scene, {"paddle_width": 100.0}, {
		"paddle_bounce_controller": FakePaddleBounceController.new({"ball_vel": guarded_direction * 27.0, "normal_boss_bounce_committed": true}),
		"viper_skill_runtime": runtime,
	}, {})
	_expect(guard_committed, "the production boss-guard path should commit the blade return")
	var restored_velocity: Vector2 = guard_scene.get("ball_vel", Vector2.ZERO)
	_expect_close(restored_velocity.length(), pre_hit_speed, "boss guard should remove the blade launch and the wall gain together (back to the pre-hit speed)")
	_expect(restored_velocity.normalized().dot(guarded_direction) > 0.999, "boss guard speed restore should preserve the committed rebound direction")
	_expect_close(float(runtime.get_blade_wall_bank_shot_snapshot().get("boss_guard_restore_effective_speed", -1.0)), 0.0, "boss guard should consume the stored speed exactly once")
	_expect_close(runtime.get_boosted_ball_speed_cap(), 0.0, "boss guard should close the lane speed cap window")


# 혈영참(dark): 오른쪽으로 날아온 공 → 오른쪽 벽. 벽 전에 보스가 가드하면 커브·벽 가속은 접히고 복원은 없다.
func _test_dark_blade_bank_shot_and_boss_guard_before_wall() -> void:
	# 오른쪽 가장자리 끝(+1.0) 타격 = 연환팽이 전부 강도.
	var leg: Dictionary = _fire_blade_and_hit(true, Vector2(12.0, -6.0), 0, 1.0)
	var runtime: Object = leg["runtime"]
	var launch_vel: Vector2 = leg["launch_vel"]
	var dark_hit_speed: float = ViperSkillGeometry.blade_hit_velocity(Vector2(12.0, -6.0), 1.0, DARK_CAP, 0, true, 1.0, ViperSkillRuntime.AIR_BLADE_HIT_SPEED_MULT, ViperSkillRuntime.DARK_BLADE_HIT_SPEED_MULT).length()
	_expect(dark_hit_speed < DARK_CAP and absf(dark_hit_speed - Vector2(12.0, -6.0).length() * ViperSkillRuntime.DARK_BLADE_HIT_SPEED_MULT) <= 0.01, "fixture: dark blade takes the full dark multiplier below the 50 cap")
	_expect_close(launch_vel.length(), dark_hit_speed / BallWallBankShotLane.WALL_REBOUND_SPEED_MULT, "dark blade launch speed should be the dark hit speed divided by the wall rebound multiplier")
	_expect(launch_vel.x > 0.0 and launch_vel.y < 0.0, "a right-travelling ball should bank toward the right wall, climbing first")
	_expect_eq(str(runtime.get_blade_wall_bank_shot_snapshot().get("pending_wall_boost_side", "")), "right", "dark blade arms the right wall")
	_expect(not bool(runtime.get_snapshot().get("shadow_curve_active", true)), "dark blade never arms the shared outward curve")
	var frame_motion := BallFrameMotionController.new()
	var curve_scene := {"ball_vel": launch_vel}
	for _frame in range(4):
		frame_motion.update_dalji_vision_ball_modifiers(curve_scene, 1.0, {"viper_skill_runtime": runtime})
	var processor := BallMotionEventProcessor.new()
	var guard_scene := {"ball_pos": Vector2(500.0, 120.0), "ball_vel": curve_scene.get("ball_vel", Vector2.ZERO), "ball_impact_boost": 1.0}
	var guarded_velocity := Vector2(0.3, 1.0).normalized() * 20.0
	var committed: bool = processor._process_paddle({"is_player": false, "paddle_x": 450.0, "paddle_w": 100.0}, guard_scene, {"paddle_width": 100.0}, {
		"paddle_bounce_controller": FakePaddleBounceController.new({"ball_vel": guarded_velocity, "normal_boss_bounce_committed": true}),
		"viper_skill_runtime": runtime,
	}, {})
	_expect(committed, "the boss-guard path should commit before the wall")
	_expect(not runtime.is_blade_wall_bank_shot_pending(), "a boss guard before the wall folds the pending arc and wall boost")
	_expect_eq(guard_scene.get("ball_vel", Vector2.ZERO), guarded_velocity, "without a wall contact there is no stored restore speed, so the guard velocity stands")
	_expect(runtime.consume_wall_rebound_speed_boost(guarded_velocity, "right").is_empty(), "the returning ball must not pick up the abandoned wall boost")
	var after_scene := {"ball_vel": guarded_velocity}
	frame_motion.update_dalji_vision_ball_modifiers(after_scene, 1.0, {"viper_skill_runtime": runtime})
	_expect_eq(after_scene.get("ball_vel", Vector2.ZERO), guarded_velocity, "no curve is applied once the bank shot is folded")


func _test_player_rehit_and_round_reset_clear_lane() -> void:
	var leg: Dictionary = _fire_blade_and_hit(false, Vector2(-14.0, -4.0), 0, -1.0)
	var runtime: Object = leg["runtime"]
	_expect(runtime.is_blade_wall_bank_shot_pending(), "precondition: the hit leaves the bank shot pending")
	runtime.clear_blade_wall_bank_shot()
	_expect(not runtime.is_blade_wall_bank_shot_pending() and runtime.get_boosted_ball_speed_cap() == 0.0, "clear_blade_wall_bank_shot folds the arc and the cap window")
	var reset_leg: Dictionary = _fire_blade_and_hit(true, Vector2(12.0, -6.0), 0, 1.0)
	var reset_runtime: Object = reset_leg["runtime"]
	reset_runtime.reset_round()
	_expect(not reset_runtime.is_blade_wall_bank_shot_pending(), "round reset clears the pending bank shot")
	_expect(reset_runtime.get_boosted_ball_speed_cap() == 0.0, "round reset closes the lane cap window")
	_expect(reset_runtime.consume_boss_guard_wall_speed_restore_effective_speed() == 0.0, "round reset drops any stored restore speed")


# 달지 연환팽이: 레인 추출 뒤에도 원래 수치(×1.5 → 벽 ×1.3 → 가드 복원)를 그대로 낸다.
func _test_dalji_lane_parity_after_extraction() -> void:
	var state: Object = DaljiVisionChosikState.new()
	state.set_reflection_roll_for_tests(func() -> float: return 1.0)
	state.tops = [{"x": 600.0, "y": 300.0, "vx": 0.0, "vy": 0.0, "launched": true, "collision_cooldown": 0.0, "tilt": 0.0, "age": 0.5, "lifetime": 7.0, "is_golden": false, "speed_boost": 0.0, "boost_timer": 0.0, "launch_boost": false}]
	var reflected: Dictionary = state.apply_ball_motion(Vector2(600.0, 300.0), Vector2(0.0, 10.0), 28.0, Vector2(330.0, 80.0), 100.0, 40.0, "boss")
	_expect(bool(reflected.get("dalji_vision_reflected", false)), "a top contact should still reflect")
	var reflected_velocity: Vector2 = reflected.get("ball_vel", Vector2.ZERO)
	_expect_close(reflected_velocity.length(), 15.0, "top contact should still increase the incoming ball speed by exactly 50 percent")
	_expect(reflected_velocity.x > 0.0 and reflected_velocity.y > 0.0, "an upper-half top should still start the arc dipping toward the field center")
	_expect_eq(str(state.get_snapshot().get("pending_wall_boost_side", "")), "right", "the deterministic right-bank roll should still arm the right wall")
	_expect_close(float(state.get_snapshot().get("pending_pre_top_speed", 0.0)), 10.0, "the Linked Tops snapshot still publishes the pre-top speed")
	var wall_result: Dictionary = state.consume_wall_rebound_speed_boost(reflected_velocity, "right", reflected_velocity.length(), 1.25)
	_expect_close(_get_vector2(wall_result, "ball_vel", Vector2.ZERO).length(), 19.5, "the Linked Tops wall rebound still adds exactly 30 percent")
	_expect(bool(wall_result.get("dalji_vision_wall_rebound_boosted", false)), "the Linked Tops wall result keeps its own tag")
	_expect_close(float(state.get_snapshot().get("boss_guard_restore_effective_speed", 0.0)), 12.5, "the Linked Tops boss-guard restore still stores the pre-top effective speed")
	_expect_close(state.consume_boss_guard_wall_speed_restore_effective_speed(), 12.5, "the Linked Tops restore is still consumed once")
	_expect_close(state.get_boosted_ball_speed_cap(), 0.0, "the Linked Tops cap window still closes on boss guard")
	state.reset_round()
	_expect_eq(str(state.get_snapshot().get("pending_wall_boost_side", "-")), "", "Linked Tops round reset still clears the lane")


# 실제 BallUpdateController 관통: 검기 타격으로 무장한 런타임을 공 픽스처에 넣고 벽까지 굴려 +30% 가 실 벽 경로에서
# 붙는지, 이어서 플레이어 패들 재타격이 실 paddle_bounce_post_hit_handler 경로에서 레인을 접는지 본다.
# 들어오는 공은 (-8, -2) 다. 월영참 가장자리(폭 420, 2026-10-05)에서 벽까지 170px 라 (-14, -4) 공은 발사 30.6px/f 로
# 호 길이가 레인 최소 10프레임에 잘려 내려꽂히기 전에 벽에 닿는다(예전 350·2.1배도 10.6프레임으로 경계였다). 지금은 약 12프레임.
func _test_full_ball_controller_wall_boost_then_player_rehit() -> void:
	var leg: Dictionary = _fire_blade_and_hit(false, Vector2(-8.0, -2.0), 0, -1.0)
	var runtime: Object = leg["runtime"]
	var launch_vel: Vector2 = leg["launch_vel"]
	var ball := BallFixture.new(FIELD_WIDTH)
	ball.context["selected_character_type"] = "viper"
	ball.context["current_msec"] = 1000
	ball.deps["paddle_bounce_controller"] = PaddleBounceController.new()
	ball.deps["paddle_bounce_state"] = PaddleBounceState.new()
	ball.deps["runtime_perk_state"] = FakePerkState.new()
	ball.deps["viper_skill_runtime"] = runtime
	ball.registry.modules["viper_skill_runtime"] = runtime
	var start: Vector2 = leg["ball_pos"]
	var result: Dictionary = ball.launch(start, launch_vel)
	var event := str(result.get("event", ""))
	var frames := 0
	var max_y_speed_seen := launch_vel.y
	while event != "wall" and frames < 90:
		result = ball.tick()
		event = str(result.get("event", ""))
		max_y_speed_seen = maxf(max_y_speed_seen, float(Vector2(ball.context.ball_vel).y))
		frames += 1
	_expect(event == "wall" and str(result.get("side", "")) == "left", "the full controller path should carry the blade ball into the left wall (%s/%s after %d frames)" % [event, str(result.get("side", "")), frames])
	_expect(max_y_speed_seen > 0.0, "the ball should have dived toward the wall along the arc before contact")
	var wall_velocity: Vector2 = ball.context.ball_vel
	_expect(wall_velocity.x > 0.0 and wall_velocity.y < 0.0, "the real wall path should send the ball bossward (%s)" % str(wall_velocity))
	_expect_close(wall_velocity.length(), launch_vel.length() * BallWallBankShotLane.WALL_REBOUND_SPEED_MULT, "the real wall path should apply the +30 percent boost (back to the blade hit speed)", 0.5)
	_expect(bool(ball.context.get("viper_blade_wall_rebound_boosted", false)), "the real wall path publishes the blade boost tag")
	_expect(not runtime.is_blade_wall_bank_shot_pending(), "the real wall contact consumes the pending bank shot")
	# 플레이어 재타격: 실 paddle_bounce_post_hit_handler 경로가 레인을 접는다(복원 속도·캡 창 포함).
	var player_pos: Vector2 = ball.context.player_pos
	var paddle_size: Vector2 = ball.context.get("player_paddle_size", Vector2(155.0, 50.0))
	_expect(runtime.get_boosted_ball_speed_cap() > 0.0, "precondition: the cap window is still open before the player re-hit")
	result = ball.launch(Vector2(player_pos.x + paddle_size.x * 0.5, player_pos.y - 14.3 - 30.0), Vector2(0.0, 8.0))
	event = str(result.get("event", ""))
	for _frame in range(12):
		if event == "player_paddle":
			break
		result = ball.tick()
		event = str(result.get("event", ""))
	_expect(event == "player_paddle", "the player paddle re-hits the ball (%s)" % event)
	_expect(not runtime.is_blade_wall_bank_shot_pending() and runtime.get_boosted_ball_speed_cap() == 0.0 and runtime.consume_boss_guard_wall_speed_restore_effective_speed() == 0.0, "a player re-hit folds the whole blade bank-shot lane")


# advance_frames > 0 이면 공을 멀리 두고 검기를 그만큼 올려보낸 뒤 맞힌다(혈영참 사거리 500 → 상반부 타격 픽스처).
# edge_t: 검기 폭 안에서의 타격 위치(-1 왼쪽 끝 ~ 0 중앙 ~ +1 오른쪽 끝). 뱅크샷 레그는 가장자리(±0.9)로 때려야 무장한다.
# extra_deps: 검기 타격 경로 deps 에 더할 항목(예: 대기 중인 연환팽이 상태 → 새 검기 무장이 그 대기를 접는지 본다).
func _fire_blade_and_hit(dark_mode: bool, incoming_ball_vel: Vector2, advance_frames: int = 0, edge_t: float = 0.9, field_width: float = FIELD_WIDTH, extra_deps: Dictionary = {}) -> Dictionary:
	var runtime: Object = ViperSkillRuntime.new()
	var input := FakeInput.new()
	var deps := {
		"input_reader": input,
		"skill_config": FakeSkillConfig.new(),
		"skill_state": FakeSkillState.new(),
		"audio": FakeAudio.new(),
		"orb_hud_state": FakeOrbHud.new(),
		"feedback": FakeFeedback.new(),
		"viper_jetpack_state": FakeJetpack.new(),
		"viper_skill_runtime": runtime,
		"runtime_perk_state": FakePerkState.new(),
	}
	deps.merge(extra_deps, true)
	var config := {
		"selected_character_type": "viper",
		"ball_active": true,
		"width": field_width,
		"height": FIELD_HEIGHT,
		"play_left": 0.0,
		"play_right": field_width,
		"paddle_width": 155.0,
		"paddle_height": 50.0,
		"player_floor_y": 680.0,
		"player_paddle_size": Vector2(155.0, 50.0),
		"ball_size": 28.6,
		"special_gauge": 500.0,
	}
	var player_pos := Vector2(field_width * 0.5 - 77.5, 560.0)
	input.snapshot["up_pressed"] = true
	var result: Dictionary = runtime.try_activate_before_movement(1.0 / 60.0, player_pos, 500.0, config, deps)
	_expect(bool(result.get("activated", false)) and str(result.get("skill_name", "")) == "blade_rush", "Moon Shadow Slash should activate on an airborne W edge")
	input.snapshot["up_pressed"] = false
	player_pos = _get_vector2(result, "player_pos", player_pos)
	for _i in range(36):
		result = runtime.try_activate_before_movement(1.0 / 60.0, player_pos, float(result.get("special_gauge", 300.0)), config, deps)
		player_pos = _get_vector2(result, "player_pos", player_pos)
	if dark_mode:
		# 월영참 발사 뒤 0.5초 후속 창에서 W 를 다시 눌러 혈영참으로 이어간다.
		var window_context: Dictionary = config.duplicate(true)
		for _i in range(30):
			runtime.update_effects(1.0, Time.get_ticks_msec(), window_context, deps)
		input.snapshot["up_pressed"] = true
		result = runtime.try_activate_before_movement(1.0 / 60.0, player_pos, 300.0, config, deps)
		_expect(bool(result.get("activated", false)) and str(result.get("skill_name", "")) == "dark_blade", "the follow-up W should chain into Blood Shadow Slash")
		input.snapshot["up_pressed"] = false
		player_pos = _get_vector2(result, "player_pos", player_pos)
		for _i in range(90):
			result = runtime.try_activate_before_movement(1.0 / 60.0, player_pos, float(result.get("special_gauge", 150.0)), config, deps)
			player_pos = _get_vector2(result, "player_pos", player_pos)
	for _i in range(advance_frames):
		var far_scene := {"ball_pos": Vector2(-800.0, -800.0), "ball_vel": Vector2.ZERO, "player_collision_cooldown": 0.0, "ball_impact_boost": 1.0}
		var far_context: Dictionary = config.duplicate(true)
		far_context.merge(far_scene, true)
		runtime.apply_blade_rush_ball_motion(1.0, far_scene, far_context, deps)
	var snap: Dictionary = runtime.get_snapshot()
	_expect(bool(snap.get("blade_projectile_active", false)), "the blade projectile should be live after the prep")
	var projectile_pos: Vector2 = _get_vector2(snap, "blade_projectile_pos", Vector2.ZERO)
	var half_width: float = maxf(1.0, float(snap.get("blade_projectile_width", 350.0))) * 0.5
	var ball_pos: Vector2 = projectile_pos + Vector2(clampf(edge_t, -1.0, 1.0) * half_width, -24.0)
	var scene := {"ball_pos": ball_pos, "ball_vel": incoming_ball_vel, "player_collision_cooldown": 0.0, "ball_impact_boost": 1.0}
	var motion_context: Dictionary = config.duplicate(true)
	motion_context.merge(scene, true)
	result = runtime.apply_blade_rush_ball_motion(1.0, scene, motion_context, deps)
	_expect(result.has("ball_vel"), "the blade hitbox should strike the ball")
	return {"runtime": runtime, "deps": deps, "config": config, "ball_pos": ball_pos, "launch_vel": _get_vector2(result, "ball_vel", Vector2.ZERO)}


# 액티브 아이템 슬롯 = 오른쪽 벽(사용자 요청 2026-09-22 "슬롯도 벽처럼", 코덱스 수정 2026-09-23): 대기 중인 뱅크샷은
# 슬롯 접촉에서 1회 벽 가속으로 소비되고, 다음 틱 커브가 공을 슬롯으로 되돌리지 않는다. 실궤적·다른 HUD 장애물 분류는
# wall_bank_shot_contact_fold_smoke 가 맡는다.
func _test_item_slots_consume_bank_shot() -> void:
	for dark_mode: bool in [false, true]:
		for edge_t: float in [0.0, 0.55, 1.0]:
			for slot_index in range(3):
				var leg := _fire_blade_and_hit(dark_mode, Vector2(14.0, -4.0), 0, edge_t, 1334.0)
				var runtime: Object = leg.runtime
				var ball := BallFixture.new(1334.0)
				ball.context.selected_character_type = "viper"
				ball.context.current_msec = 1000
				ball.deps.viper_skill_runtime = runtime
				var slot_id := "item_slot_%d" % slot_index
				var rect := Rect2()
				for obstacle: Dictionary in ball.context.hud_obstacles:
					if str(obstacle.id) == slot_id:
						rect = obstacle.rect
				_expect(rect.has_area(), "fixture: production slot rectangle exists")
				var label := "dark=%s edge=%.2f %s" % [dark_mode, edge_t, slot_id]
				var armed := edge_t != 0.0
				_expect(runtime.is_blade_wall_bank_shot_pending() == armed, "%s precondition: only an edge hit leaves the bank shot pending" % label)
				var armed_upward_ratio := float(runtime.get_blade_wall_bank_shot_snapshot().get("pending_wall_upward_ratio", 0.0))
				var launch: Vector2 = leg.launch_vel
				ball.stepper.last_result = {}
				var result := ball.launch(Vector2(rect.position.x - 14.3 - 2.0, rect.get_center().y), launch)
				_expect(str(result.get("event", "")) == "hud_obstacle" and str(result.get("obstacle_id", "")) == slot_id, "%s hits the actual slot through BallUpdateController" % label)
				var reflected: Vector2 = ball.context.ball_vel
				_expect(reflected.x < 0.0 and reflected.y < 0.0, "%s exits left and upward: %s" % [label, reflected])
				_expect(not runtime.is_blade_wall_bank_shot_pending(), "%s consumes the pending bank shot at the slot" % label)
				# 복원 속도는 접촉 직후 스냅샷에서 읽는다(뒤의 추가 소비 호출이 저장하는 값과 섞이지 않게).
				var restore_after_contact := float(runtime.get_blade_wall_bank_shot_snapshot().get("boss_guard_restore_effective_speed", 0.0))
				_expect_close(restore_after_contact, Vector2(14.0, -4.0).length() if armed else 0.0, "%s stores the pre-hit boss-guard restore at the slot itself" % label)
				var expected_mult := float(runtime.get_blade_wall_bank_shot_snapshot().wall_rebound_mult) if armed else 1.0
				_expect_close(reflected.length(), launch.length() * expected_mult, "%s applies the wall boost once" % label, 0.5)
				if armed:
					_expect(reflected.normalized().dot(Vector2(-1.0, -armed_upward_ratio).normalized()) > 0.9999, "%s leaves along the lane wall exit (-1, -%.2f): %s" % [label, armed_upward_ratio, reflected])
				var contacts := 1
				for _frame in range(8):
					ball.stepper.last_result = {}
					result = ball.tick()
					if str(result.get("event", "")) == "hud_obstacle":
						contacts += 1
					_expect(float(ball.context.ball_vel.x) < 0.0, "%s keeps moving away on subsequent ticks" % label)
				_expect(contacts == 1, "%s must not be curved back into the tray (%d contacts)" % [label, contacts])
				_expect(runtime.consume_wall_rebound_speed_boost(reflected, "right").is_empty(), "%s cannot boost again at the outer wall" % label)
				var restored: float = runtime.consume_boss_guard_wall_speed_restore_effective_speed()
				_expect_close(restored, Vector2(14.0, -4.0).length() if armed else 0.0, "%s retains the pre-hit boss-guard restore" % label)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)


func _expect_eq(actual: Variant, expected: Variant, message: String) -> void:
	_expect(actual == expected, "%s (expected %s, got %s)" % [message, str(expected), str(actual)])


func _expect_close(actual: float, expected: float, message: String, epsilon: float = 0.01) -> void:
	_expect(absf(actual - expected) <= epsilon, "%s (expected %.4f, got %.4f)" % [message, expected, actual])


func _same_vector2(left: Vector2, right: Vector2, epsilon: float = 0.01) -> bool:
	return left.distance_to(right) <= epsilon


func _get_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var value: Variant = source.get(key, fallback)
	if value is Vector2:
		return value
	return fallback

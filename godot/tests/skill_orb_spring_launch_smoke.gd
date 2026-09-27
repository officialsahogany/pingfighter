extends SceneTree

# 초식구슬 스프링(사용자 결정 2026-09-16): 군집 하단(맨 오른쪽 초식구슬)에 맞은 공이
# 아래로 떨어져 실점하던 경우를 없앤다. 초식구슬 접촉은 6px·6f 눌림을 타고, 방출
# 방향은 전장 중앙 쪽 대각선 위(45° ± 10°, 속력 보존)다. 발사 방향이 구슬 안쪽을 향하면
# (아래에서 올려친 공) 물리 반사를 유지한다(터널링 방지). 실제 owner→controller→stepper
# 경로로 판정한다.

const Fixture := preload("res://tests/support/hud_obstacle_fixture.gd")
const Dwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")
const Layout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")

var _failures: Array[String] = []


func _init() -> void:
	_unit_launch_contract()
	_rightmost_orb_no_drop()
	_underside_uses_current_route()
	_legacy_760_untouched()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("skill_orb_spring_launch_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _unit_launch_contract() -> void:
	var center := Vector2(249, 604)
	# 오른쪽 옆면 접촉(법선 +x): 45° 오른쪽 위, 속력 보존.
	var side := Dwell.compute_skill_orb_launch(Vector2(-14.0, 14.0), Vector2.RIGHT, center, 1334.0)
	_expect(is_equal_approx(side.length(), Vector2(-14.0, 14.0).length()), "launch keeps the incoming speed")
	_expect(side.x > 0.0 and side.y < 0.0 and absf(rad_to_deg(atan2(-side.y, side.x)) - 45.0) < 0.5, "side contact launches 45 degrees up-right (%.1f)" % rad_to_deg(atan2(-side.y, side.x)))
	# 위쪽 접촉(법선 -y): 더 가파르게 55°.
	var top := Dwell.compute_skill_orb_launch(Vector2(5.0, 20.0), Vector2.UP, center, 1334.0)
	_expect(absf(rad_to_deg(atan2(-top.y, top.x)) - 55.0) < 0.5, "top contact launches steeper, 55 degrees (%.1f)" % rad_to_deg(atan2(-top.y, top.x)))
	# 아래쪽 접촉(법선 +y): 발사 방향이 구슬 안쪽 → 물리 반사 그대로.
	var reflected := Vector2(3.0, 18.0)
	var bottom := Dwell.compute_skill_orb_launch(reflected, Vector2.DOWN, center, 1334.0)
	_expect(bottom == reflected, "underside contact keeps the physical reflection (launch would enter the orb)")
	# 전장 오른쪽 절반의 구슬은 왼쪽 위로.
	var mirrored := Dwell.compute_skill_orb_launch(Vector2(14.0, 14.0), Vector2.LEFT, Vector2(1100, 604), 1334.0)
	_expect(mirrored.x < 0.0 and mirrored.y < 0.0, "orb on the right half launches up-left")
	_expect(Dwell.is_dwell_target("skill_orb_4") and Dwell.is_dwell_target("player_gauge") and not Dwell.is_dwell_target("item_slot_0") and not Dwell.is_dwell_target("boss_card_0"), "dwell targets = big orbs + skill orbs")


func _rightmost_orb_no_drop() -> void:
	var fixture := Fixture.new()
	var centers: Array = Layout.get_field_anchors(1334.0, 750.0, "smasher").skill_orb_centers
	_expect(centers.size() == 5, "five skill orbs on the wide field")
	var orb: Vector2 = centers[4]
	var radius: float = Layout.PLAYER_SKILL_ORB_RADIUS
	# 오른쪽 위에서 왼쪽 아래로 내려오는 공: 옛 물리 반사라면 오른쪽 아래(실점 방향)로 갔다.
	var incoming := Vector2(-12.0, 12.0)
	var start := orb + Vector2(radius + 30.0, -(radius + 30.0)) * 0.7071 * 1.6
	var hit := fixture.launch(start, incoming)
	for _i in range(6):
		if str(hit.get("obstacle_id", "")) == "skill_orb_4":
			break
		hit = fixture.tick()
	_expect(hit.get("event") == "hud_obstacle" and hit.get("obstacle_id") == "skill_orb_4", "real stepper reaches the rightmost skill orb (%s)" % str(hit.get("obstacle_id", "none")))
	_expect(_as_vec2(hit.get("obstacle_center", Vector2.INF)) == orb and is_equal_approx(float(hit.get("obstacle_radius", 0.0)), radius), "collision result carries the orb geometry")
	_expect(fixture.dwell.is_active() and fixture.context.ball_vel == Vector2.ZERO, "skill orb contact parks the ball in the spring dwell")
	_expect(is_equal_approx(fixture.dwell.get_max_depth_px(), Dwell.SKILL_ORB_MAX_DEPTH_PX) and is_equal_approx(fixture.dwell.get_total_frames(), Dwell.SKILL_ORB_TOTAL_FRAMES), "skill orb uses the shallow 6px / 6f spring profile")
	var exit: Vector2 = fixture.dwell.get_exit_velocity()
	_expect(exit.y < 0.0 and exit.x > 0.0, "exit velocity goes up-right (%s)" % str(exit))
	_expect(is_equal_approx(exit.length(), incoming.length()), "skill orb keeps the speed (no +30 percent)")
	var contact: Vector2 = fixture.context.ball_pos
	var deepest := 0.0
	var released := -1
	for frame in range(1, 8):
		fixture.tick()
		deepest = maxf(deepest, (radius + float(fixture.context.ball_size) * 0.5) - fixture.context.ball_pos.distance_to(orb))
		if not fixture.dwell.is_active() and released < 0:
			released = frame
	_expect(released == int(Dwell.SKILL_ORB_TOTAL_FRAMES), "released on frame 6 (got %d)" % released)
	_expect(deepest >= Dwell.SKILL_ORB_MAX_DEPTH_PX - 1.0 and deepest <= Dwell.SKILL_ORB_MAX_DEPTH_PX + 1.0, "ball sank about 6px into the orb (%.2f)" % deepest)
	# 방출 뒤 10프레임: 계속 위로 간다(실점 방향 아님).
	var lowest_after: float = float(fixture.context.ball_pos.y)
	for _i in range(10):
		fixture.tick()
		lowest_after = maxf(lowest_after, fixture.context.ball_pos.y)
	_expect(fixture.context.ball_pos.y < contact.y - 40.0 and lowest_after <= contact.y + 0.5, "ball climbs away from the paddle line after the spring (y %.1f -> %.1f)" % [contact.y, fixture.context.ball_pos.y])
	_expect(fixture.context.ball_pos.x > contact.x + 40.0, "ball travels toward the field centre")


func _underside_uses_current_route() -> void:
	var fixture := Fixture.new()
	var centers: Array = Layout.get_field_anchors(1334.0, 750.0, "smasher").skill_orb_centers
	var orb: Vector2 = centers[4]
	var radius: float = Layout.PLAYER_SKILL_ORB_RADIUS
	var hit := fixture.launch(orb + Vector2(0.0, radius + 14.3 + 20.0), Vector2(0.0, -16.0))
	for _i in range(4):
		if str(hit.get("obstacle_id", "")) == "skill_orb_4":
			break
		hit = fixture.tick()
	_expect(hit.get("obstacle_id") == "skill_orb_4", "underside launch reaches the orb")
	var exit: Vector2 = fixture.dwell.get_exit_velocity()
	# c5854949d5: the rightmost underside follows the rim before exiting upward.
	_expect(exit.y < 0.0 and exit.x > 0.0 and is_equal_approx(exit.length(), 16.0), "rightmost underside rim roll exits up-right at conserved speed (%s)" % str(exit))
	_expect(fixture.dwell.get_total_frames() > Dwell.SKILL_ORB_TOTAL_FRAMES, "underside rim roll owns more than the short spring interval")
	var saw_roll := false
	for _frame in range(120):
		fixture.tick()
		saw_roll = saw_roll or fixture.dwell.get_visual_snapshot().get("phase", "") == Dwell.PHASE_ROLL
		if not fixture.dwell.is_active():
			break
	_expect(saw_roll and not fixture.dwell.is_active(), "rightmost underside completes the production rim roll")
	_expect(fixture.context.ball_pos.y < orb.y and fixture.context.ball_vel.y < 0.0, "rim roll releases above the orb without tunneling through it")
	_expect(fixture.context.ball_pos.distance_to(orb) >= radius + 14.3 - 0.1, "rim roll releases outside the expanded collider")

	# The leftmost orb retains the ordinary underside reflection. Keep the two
	# real end-orb geometries while isolating this contact from the central hub.
	var ordinary := Fixture.new()
	ordinary.context.hud_obstacles = ordinary.context.hud_obstacles.filter(func(o: Dictionary) -> bool: return o.id in ["skill_orb_0", "skill_orb_4"])
	var left_orb: Vector2 = centers[0]
	var ordinary_hit := ordinary.launch(left_orb + Vector2(0.0, radius + 14.3 + 20.0), Vector2(0.0, -16.0))
	for _i in range(4):
		if str(ordinary_hit.get("obstacle_id", "")) == "skill_orb_0":
			break
		ordinary_hit = ordinary.tick()
	_expect(ordinary_hit.get("obstacle_id") == "skill_orb_0", "reverse leg reaches a non-rightmost orb underside")
	var ordinary_exit: Vector2 = ordinary.dwell.get_exit_velocity()
	_expect(ordinary_exit.y > 0.0 and is_equal_approx(ordinary_exit.length(), 16.0), "non-rightmost underside keeps physical reflection")


func _legacy_760_untouched() -> void:
	var legacy := Fixture.new(760)
	var old := legacy.launch(Vector2(249, 580), Vector2(-12.0, 12.0))
	_expect(old.get("event", "none") != "hud_obstacle" and not legacy.dwell.is_active(), "760 field has no skill orb bumpers")


static func _as_vec2(value: Variant) -> Vector2:
	return value if value is Vector2 else Vector2.INF


func _expect(value: bool, label: String) -> void:
	if not value:
		_failures.append(label)

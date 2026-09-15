extends SceneTree

# 플레이어 쪽 큰 구슬(기력·활주) 상승 반사(사용자 결정 2026-09-16): 활주구슬 왼쪽 가운데에 맞은
# 공이 아래로 내려가 실점하던 경우를 없앤다. 물리 반사가 아래(+y)로 향할 때만 초식구슬과 같은
# 스프링 발사(전장 중앙 쪽 대각선 위, +30% 속력 보존)로 바꾸고, 위/옆 반사는 그대로 둔다.
# 보스 오브는 무변. 실제 owner→controller→stepper 경로로 판정한다.

const Fixture := preload("res://tests/support/hud_obstacle_fixture.gd")
const Dwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")
const Layout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")

var _failures: Array[String] = []


func _init() -> void:
	_unit_contract()
	_dash_orb_left_side_no_drop()
	_gauge_orb_top_keeps_reflection()
	_boss_orb_unchanged()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("player_orb_updraft_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _unit_contract() -> void:
	var dash_center := Vector2(1243, 653)
	# 아래로 향하는 반사(왼쪽 옆면 접촉, 공이 오른쪽 아래로 오던 중) → 왼쪽 위 45°.
	var down := Vector2(-18.0, 18.0)
	var up := Dwell.compute_player_orb_updraft(down, Vector2.LEFT, dash_center, 1334.0)
	_expect(up.y < 0.0 and up.x < 0.0 and is_equal_approx(up.length(), down.length()), "downward reflection off the dash orb becomes an up-left launch at the same speed (%s)" % str(up))
	# 이미 위로 가는 반사는 그대로.
	var rising := Vector2(-18.0, -6.0)
	_expect(Dwell.compute_player_orb_updraft(rising, Vector2.LEFT, dash_center, 1334.0) == rising, "upward reflection is untouched")
	# 수평 반사도 그대로(y == 0).
	var flat := Vector2(-20.0, 0.0)
	_expect(Dwell.compute_player_orb_updraft(flat, Vector2.LEFT, dash_center, 1334.0) == flat, "horizontal reflection is untouched")
	# 아래에서 올려친 공(법선 +y): 발사가 구슬 안쪽 → 물리 반사 유지.
	var from_below := Vector2(4.0, 20.0)
	_expect(Dwell.compute_player_orb_updraft(from_below, Vector2.DOWN, dash_center, 1334.0) == from_below, "ball hit from below keeps its downward reflection (launch would enter the orb)")
	_expect(Dwell.is_player_big_orb("player_gauge") and Dwell.is_player_big_orb("player_dash") and not Dwell.is_player_big_orb("boss_orb"), "updraft applies to the two player-side big orbs only")


func _dash_orb_left_side_no_drop() -> void:
	var fixture := Fixture.new()
	var dash_center: Vector2 = Layout.get_field_anchors(1334.0, 750.0, "smasher").player_dash_center
	var radius: float = Layout.PILLAR_ORB_RADIUS_BASE
	# 왼쪽 위에서 오른쪽 아래로 내려와 활주구슬 왼쪽 가운데에 맞는 공.
	var incoming := Vector2(14.0, 6.0)
	var start := dash_center + Vector2(-(radius + 14.3 + 40.0), -20.0)
	var hit := fixture.launch(start, incoming)
	for _i in range(8):
		if str(hit.get("obstacle_id", "")) == "player_dash":
			break
		hit = fixture.tick()
	_expect(hit.get("obstacle_id") == "player_dash", "real stepper reaches the player dash orb (%s)" % str(hit.get("obstacle_id", "none")))
	_expect(fixture.dwell.is_active(), "dash orb contact parks the ball in the dwell")
	var exit: Vector2 = fixture.dwell.get_exit_velocity()
	_expect(exit.y < 0.0 and exit.x < 0.0, "exit velocity goes up-left toward the field centre (%s)" % str(exit))
	_expect(is_equal_approx(exit.length(), incoming.length() * 1.3), "big orb keeps its +30 percent exit speed")
	var contact: Vector2 = fixture.context.ball_pos
	for _i in range(int(Dwell.DWELL_TOTAL_FRAMES) + 10):
		fixture.tick()
	_expect(not fixture.dwell.is_active() and fixture.context.ball_pos.y < contact.y - 40.0, "ball climbs away from the paddle line after release (y %.1f -> %.1f)" % [contact.y, fixture.context.ball_pos.y])


func _gauge_orb_top_keeps_reflection() -> void:
	var fixture := Fixture.new()
	var gauge: Vector2 = Layout.get_field_anchors(1334.0, 750.0, "smasher").gauge_center
	var radius: float = Layout.PILLAR_ORB_RADIUS_BASE
	# 위에서 수직으로 떨어져 기력구슬 꼭대기에 맞는 공: 물리 반사(위)가 그대로.
	var hit := fixture.launch(gauge + Vector2(0.0, -(radius + 14.3 + 30.0)), Vector2(0.0, 16.0))
	for _i in range(6):
		if str(hit.get("obstacle_id", "")) == "player_gauge":
			break
		hit = fixture.tick()
	_expect(hit.get("obstacle_id") == "player_gauge", "vertical drop reaches the gauge orb top")
	var exit: Vector2 = fixture.dwell.get_exit_velocity()
	_expect(exit.y < 0.0 and absf(exit.x) < 0.001 and is_equal_approx(exit.length(), 16.0 * 1.3), "top contact keeps the straight-up physical reflection (%s)" % str(exit))


func _boss_orb_unchanged() -> void:
	var fixture := Fixture.new()
	var boss_orb: Vector2 = Layout.get_field_anchors(1334.0, 750.0, "smasher").boss_orb_center
	var radius: float = Layout.PILLAR_ORB_RADIUS_BASE
	# 보스 오브 왼쪽 가운데에 오른쪽 위로 올라가며 맞는 공: 반사는 왼쪽 위(보스 쪽) 그대로.
	var hit := fixture.launch(boss_orb + Vector2(-(radius + 14.3 + 40.0), 20.0), Vector2(14.0, -6.0))
	for _i in range(8):
		if str(hit.get("obstacle_id", "")) == "boss_orb":
			break
		hit = fixture.tick()
	_expect(hit.get("obstacle_id") == "boss_orb", "real stepper reaches the boss orb")
	var exit: Vector2 = fixture.dwell.get_exit_velocity()
	_expect(exit.y < 0.0 and exit.x < 0.0, "boss orb keeps the physical reflection (%s)" % str(exit))


func _expect(value: bool, label: String) -> void:
	if not value:
		_failures.append(label)

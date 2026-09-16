extends SceneTree

# 맨 오른쪽 초식구슬 접촉은 어떤 식으로든 위로(피드백26-5, 2026-09-16): 고리의 열린 끝(전장 쪽) 구슬을
# 아래/바깥 아래에서 맞힌 공은 중앙 쪽 발사가 구슬 안쪽을 향해 물리 반사(아래)로 남던 경우였다. 이제 그
# 접촉은 구슬 테두리 굴림(dwell 소유)으로 바깥 위 45° 까지 굴러 대각선 위로 나간다. 다른 초식구슬·위에서
# 맞은 접촉·760 은 무변. 단위 계약 + 처리기 경로 + 실제 stepper 재현(아래에서 쏘아 올림)으로 판정한다.

const Fixture := preload("res://tests/support/hud_obstacle_fixture.gd")
const Dwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")
const Layout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const ObstacleLayout := preload("res://scripts/hud/battle_hud_obstacle_layout.gd")
const Processor := preload("res://scripts/ball/ball_motion_event_processor.gd")

const WIDTH := 1334.0
const HEIGHT := 750.0
const BALL_RADIUS := 14.3

var _failures: Array[String] = []


func _init() -> void:
	_rim_roll_contract()
	for character in ["smasher", "viper"]:
		_processor_rolls_from_below(character)
		_processor_keeps_upward_launch(character)
		_other_orbs_unchanged(character)
		_real_stepper_from_below(character)
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("hud_rightmost_skill_orb_upward_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _obstacles_for(character: String) -> Array:
	return ObstacleLayout.new().build_obstacles(WIDTH, HEIGHT, {"selected_character_type": character})


func _rightmost(obstacles: Array) -> Dictionary:
	var id := Dwell.rightmost_skill_orb_id(obstacles)
	for obstacle in obstacles:
		if str(obstacle.get("id", "")) == id:
			return obstacle
	return {}


func _rim_roll_contract() -> void:
	var center := Vector2(300.0, 600.0)
	var radius := 28.0
	# 아래에서 접촉: 출구는 바깥(오른쪽) 위 45°, 스윕은 짧은 쪽(각도 감소, 오른쪽 테두리 경유).
	var roll := Dwell.build_orb_rim_roll(center + Vector2(0.0, radius + BALL_RADIUS), 18.0, BALL_RADIUS, center, radius, WIDTH)
	_expect(not roll.is_empty(), "rim roll plan exists for a contact from below")
	if roll.is_empty():
		return
	var exit: Vector2 = roll.exit_velocity
	_expect(exit.x > 0.0 and exit.y < 0.0 and is_equal_approx(exit.length(), 18.0), "rim roll exits up-right at the contact speed (%s)" % str(exit))
	_expect(float(roll.sweep) < 0.0 and absf(float(roll.sweep)) < PI, "rim roll takes the short way round the outer side (sweep %.2f)" % float(roll.sweep))
	var release: Vector2 = roll.release_pos
	_expect(release.y < center.y and release.x > center.x, "release point sits on the orb's upper-right rim (%s)" % str(release))
	_expect(str(roll.hub_id) == "", "rim roll keeps the contacted orb as the pressed obstacle")
	# 오른쪽 절반 구슬(모바일/역배치 대비)은 왼쪽 위로.
	var mirrored := Dwell.build_orb_rim_roll(Vector2(1000.0, 628.3), 18.0, BALL_RADIUS, Vector2(1000.0, 600.0), radius, WIDTH)
	_expect((mirrored.exit_velocity as Vector2).x < 0.0 and (mirrored.exit_velocity as Vector2).y < 0.0, "right-half orb rolls out up-left")
	_expect(Dwell.build_orb_rim_roll(center, 0.0, BALL_RADIUS, center, radius, WIDTH).is_empty(), "zero speed has no plan")


func _processor_rolls_from_below(character: String) -> void:
	var f := Fixture.new()
	f.owner.set("selected_character_type", character)
	f.context = f.builder.build_update_context(f.owner)
	f.deps = f.builder.build_update_deps(f.registry, f.context)
	var orb := _rightmost(f.context.get("hud_obstacles", []))
	_expect(not orb.is_empty(), "%s: rightmost skill orb resolves" % character)
	if orb.is_empty():
		return
	var center: Vector2 = orb.center
	var radius := float(orb.radius)
	var contact := center + Vector2(0.0, radius + BALL_RADIUS)
	var scene := {"ball_pos": contact, "ball_vel": Vector2(0.0, -12.0)}
	Processor.new()._process_hud_obstacle({"obstacle_id": str(orb.id), "normal": Vector2.DOWN, "obstacle_center": center, "obstacle_radius": radius}, scene, f.context, f.deps)
	_expect(f.dwell.is_active() and f.dwell.is_pocket_roll(), "%s: contact from below starts the rim roll" % character)
	var exit: Vector2 = f.dwell.get_exit_velocity()
	_expect(exit.y < 0.0 and is_equal_approx(exit.length(), 12.0), "%s: planned exit goes upward at the contact speed (%s)" % [character, str(exit)])
	# 굴림을 끝까지 돌려 방출: 방출 자리는 구슬 위쪽, 속도는 위.
	var released := {}
	for frame in range(200):
		released = f.dwell.apply_dwell_ball_motion(1.0)
		if not bool(released.get("skip_ball_motion_step", true)):
			break
	_expect(not f.dwell.is_active(), "%s: rim roll releases within 200 frames" % character)
	var release_pos: Vector2 = released.get("ball_pos", Vector2.ZERO)
	_expect(release_pos.y < center.y and release_pos.distance_to(center) >= radius + BALL_RADIUS - 0.01, "%s: release position is above the orb centre and outside the orb (%s)" % [character, str(release_pos)])
	_expect((released.get("ball_vel", Vector2.ZERO) as Vector2).y < 0.0, "%s: released velocity is upward" % character)
	_expect(str(f.dwell.get_last_release().get("obstacle_id", "")) == str(orb.id), "%s: release record names the rightmost orb" % character)


func _processor_keeps_upward_launch(character: String) -> void:
	var f := Fixture.new()
	f.owner.set("selected_character_type", character)
	f.context = f.builder.build_update_context(f.owner)
	f.deps = f.builder.build_update_deps(f.registry, f.context)
	var orb := _rightmost(f.context.get("hud_obstacles", []))
	if orb.is_empty():
		return
	var center: Vector2 = orb.center
	var radius := float(orb.radius)
	# 위에서 맞은 접촉은 기존 스프링 발사(중앙 쪽 대각선 위) 그대로, 굴림 없음.
	var contact := center + Vector2(0.0, -(radius + BALL_RADIUS))
	var scene := {"ball_pos": contact, "ball_vel": Vector2(0.0, 12.0)}
	Processor.new()._process_hud_obstacle({"obstacle_id": str(orb.id), "normal": Vector2.UP, "obstacle_center": center, "obstacle_radius": radius}, scene, f.context, f.deps)
	_expect(f.dwell.is_active() and not f.dwell.is_pocket_roll(), "%s: contact from above keeps the plain spring dwell" % character)
	_expect(f.dwell.get_exit_velocity().y < 0.0, "%s: spring launch from above still goes up" % character)


func _other_orbs_unchanged(character: String) -> void:
	var f := Fixture.new()
	f.owner.set("selected_character_type", character)
	f.context = f.builder.build_update_context(f.owner)
	f.deps = f.builder.build_update_deps(f.registry, f.context)
	var rightmost_id := Dwell.rightmost_skill_orb_id(f.context.get("hud_obstacles", []))
	for obstacle in f.context.get("hud_obstacles", []):
		var id := str(obstacle.get("id", ""))
		if not Dwell.is_skill_orb(id) or id == rightmost_id:
			continue
		f.dwell.reset()
		var center: Vector2 = obstacle.center
		var radius := float(obstacle.radius)
		var scene := {"ball_pos": center + Vector2(0.0, radius + BALL_RADIUS), "ball_vel": Vector2(0.0, -12.0)}
		Processor.new()._process_hud_obstacle({"obstacle_id": id, "normal": Vector2.DOWN, "obstacle_center": center, "obstacle_radius": radius}, scene, f.context, f.deps)
		_expect(not f.dwell.is_pocket_roll(), "%s: %s below-contact never rim-rolls" % [character, id])
		break


func _real_stepper_from_below(character: String) -> void:
	var fixture := Fixture.new()
	fixture.owner.set("selected_character_type", character)
	fixture.context = fixture.builder.build_update_context(fixture.owner)
	fixture.deps = fixture.builder.build_update_deps(fixture.registry, fixture.context)
	var orb := _rightmost(fixture.context.get("hud_obstacles", []))
	if orb.is_empty():
		return
	var center: Vector2 = orb.center
	var radius := float(orb.radius)
	# 구슬 바로 아래에서 위로 쏘아 올린다(맨 오른쪽 구슬 아래는 전장 바닥 쪽 열린 공간).
	var start := Vector2(center.x + 6.0, minf(HEIGHT - BALL_RADIUS - 2.0, center.y + radius + BALL_RADIUS + 40.0))
	fixture.launch(start, Vector2(0.0, -10.0))
	var roll_seen := false
	var min_y_after_roll := INF
	var released := false
	var lowest_y := start.y
	for frame in range(300):
		roll_seen = roll_seen or fixture.dwell.is_pocket_roll()
		if roll_seen and not fixture.dwell.is_active():
			released = true
		var pos: Vector2 = fixture.context.ball_pos
		if released:
			min_y_after_roll = minf(min_y_after_roll, pos.y)
			if pos.y < center.y - radius - 60.0:
				break
		lowest_y = maxf(lowest_y, pos.y)
		fixture.tick()
	_expect(roll_seen, "%s: real stepper contact from below triggered the rim roll" % character)
	_expect(released and min_y_after_roll < center.y - radius - 60.0, "%s: ball climbs well above the orb after the roll (min y %.1f)" % [character, min_y_after_roll])
	_expect(lowest_y <= start.y + 1.0, "%s: ball never falls below its launch point (lowest %.1f vs %.1f)" % [character, lowest_y, start.y])
	print("HUD_RIGHTMOST_ORB character=", character, " orb=", orb.id, " center=", center, " min_y=", min_y_after_roll)


func _expect(value: bool, label: String) -> void:
	if not value:
		_failures.append(label)

extends SceneTree

# 군집 갇힘 탈출(사용자 결정 2026-09-16 "5번 정도 튕기다가 빠져나가게"): 공이 왼쪽 아래 기력구슬
# (허브)과 초식구슬 고리 사이 환대에 갇혀 계속 서로 튕기는 경우, 패들을 거치지 않은 HUD 장애물
# 연속 접촉 5회째의 눌림이 방출 대신 허브 테두리 굴림으로 고리의 열린 끝까지 나가 대각선 위로
# 튀어나온다(주머니 굴림). 환대 밖 군집(복도 등)은 전장 중앙 쪽 1회 발사.
# 단위 계약(방향·기하) + 처리기 경로(5회째·패들 리셋·비주머니) + 실제 stepper 덫 재현으로 판정한다.

const Fixture := preload("res://tests/support/hud_obstacle_fixture.gd")
const Dwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")
const Layout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const ObstacleLayout := preload("res://scripts/hud/battle_hud_obstacle_layout.gd")
const Processor := preload("res://scripts/ball/ball_motion_event_processor.gd")

const WIDTH := 1334.0
const HEIGHT := 750.0
const BALL_RADIUS := 14.3
const GAUGE_CONTACT := Vector2(147.0, 580.7)
const GAUGE_CENTER := Vector2(147.0, 650.0)

var _failures: Array[String] = []


func _init() -> void:
	_generic_escape_contract()
	for character in ["smasher", "viper"]:
		_pocket_roll_geometry(character)
	_pocket_roll_rejects_outside_contacts()
	_fifth_contact_rolls()
	_paddle_resets_streak()
	_non_pocket_fifth_contact_launches_to_centre()
	_real_trap_between_gauge_and_skill_orb()
	for initial_y in [-20.0, 20.0]:
		_real_vertical_corridor_boss_orb_item_tray(initial_y)
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("hud_cluster_escape_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _generic_escape_contract() -> void:
	_expect(Dwell.CLUSTER_ESCAPE_HITS == 5, "escape threshold is five consecutive HUD contacts")
	var centre := Vector2(WIDTH * 0.5, HEIGHT * 0.5)
	# 위쪽 접촉(법선 -y): 중앙 방향이 바깥쪽이고 들어온 축과 어긋나면 그대로 중앙으로.
	var contact := Vector2(147.0, 595.0)
	var launch := Dwell.compute_cluster_escape(Vector2(3.0, -18.0), Vector2.UP, Vector2(3.0, 18.0), contact, WIDTH, HEIGHT)
	var expected := (centre - contact).normalized()
	_expect(is_equal_approx(launch.length(), Vector2(3.0, 18.0).length()) and launch.normalized().dot(expected) > 0.999, "generic escape keeps speed and points at the field centre (%s)" % str(launch))
	# 중앙 방향이 방금 맞은 장애물 안쪽을 향하면(초식구슬 밑면) 바깥쪽으로, 들어온 축에서 ≥ 25° 비껴.
	var inward_normal := Vector2(-0.6, 0.8).normalized()
	var incoming := Vector2(0.0, -10.0)
	var flipped := Dwell.compute_cluster_escape(Vector2(0.0, 10.0), inward_normal, incoming, Vector2(147.0, 566.0), WIDTH, HEIGHT)
	_expect(flipped.normalized().dot(inward_normal) >= Dwell.SKILL_ORB_LAUNCH_MIN_OUTWARD_DOT and is_equal_approx(flipped.length(), 10.0), "generic escape never enters the obstacle it just hit (%s)" % str(flipped))
	_expect(absf(flipped.normalized().dot(incoming.normalized())) <= cos(deg_to_rad(Dwell.CLUSTER_ESCAPE_MIN_DEVIATION_DEG)) + 0.001, "generic escape leaves the incoming axis by at least 25 degrees (%s)" % str(flipped))
	# 수평 복도(마주 보는 두 면): 중앙이 복도 축 위라도 축에서 25° 비껴 중앙 쪽(위)으로.
	var corridor := Dwell.compute_cluster_escape(Vector2(-20.0, 0.0), Vector2.LEFT, Vector2(20.0, 0.0), Vector2(1250.0, 390.0), WIDTH, HEIGHT)
	_expect(corridor.x < 0.0 and corridor.y < -0.4 * corridor.length() and is_equal_approx(corridor.length(), 20.0), "corridor escape carries a vertical component toward the field centre (%s)" % str(corridor))


func _obstacles_for(character: String) -> Array:
	return ObstacleLayout.new().build_obstacles(WIDTH, HEIGHT, {"selected_character_type": character})


func _ring_centers(obstacles: Array) -> Array[Vector2]:
	var ring: Array[Vector2] = []
	for obstacle in obstacles:
		if Dwell.is_skill_orb(str(obstacle.get("id", ""))):
			ring.append(obstacle.center)
	return ring


func _pocket_roll_geometry(character: String) -> void:
	var obstacles := _obstacles_for(character)
	var ring := _ring_centers(obstacles)
	var hub: Vector2 = GAUGE_CENTER
	var hub_radius: float = Layout.PILLAR_ORB_RADIUS_BASE
	var orb_radius: float = Layout.PLAYER_SKILL_ORB_RADIUS
	var clearance := orb_radius + BALL_RADIUS
	var speed := 17.0
	var contact := hub + Vector2.UP * (hub_radius + BALL_RADIUS)
	var roll: Dictionary = Dwell.build_pocket_roll(contact, speed, BALL_RADIUS, obstacles)
	_expect(not roll.is_empty() and ring.size() >= 3, "%s: hub-top contact inside the ring builds a pocket roll" % character)
	if roll.is_empty():
		return
	var exit_velocity: Vector2 = roll.exit_velocity
	_expect(exit_velocity.x > 0.0 and exit_velocity.y < 0.0 and is_equal_approx(exit_velocity.length(), speed), "%s: roll exits toward +x diagonally upward at the incoming speed (%s)" % [character, str(exit_velocity)])
	var dwell := Dwell.new()
	dwell.begin_pocket_roll("player_gauge", contact, Vector2.UP, roll, hub, hub_radius)
	_expect(dwell.is_pocket_roll(), "%s: dwell reports the pocket roll" % character)
	var release := {}
	var roll_frames := 0
	var min_orb_gap := INF
	var min_hub_gap := INF
	var saw_hub_snapshot := false
	for frame in range(200):
		var motion: Dictionary = dwell.apply_dwell_ball_motion(1.0)
		if not bool(motion.get("skip_ball_motion_step", true)):
			release = motion
			break
		var snapshot: Dictionary = dwell.get_visual_snapshot()
		if str(snapshot.get("phase", "")) != Dwell.PHASE_ROLL:
			continue
		roll_frames += 1
		saw_hub_snapshot = saw_hub_snapshot or str(snapshot.get("obstacle_id", "")) == "player_gauge"
		var pos: Vector2 = motion.ball_pos
		_expect(pos.is_equal_approx(snapshot.ball_pos), "%s: roll snapshot ball_pos matches the physical ball_pos" % character)
		for center in ring:
			min_orb_gap = minf(min_orb_gap, pos.distance_to(center) - clearance)
		# 굴림 첫 4프레임은 방금 눌린 자리(24px)에서 굴림 반경으로 블렌드 중이라 제외.
		if float(snapshot.get("elapsed_frames", 0.0)) - Dwell.HOLD_END_FRAME >= Dwell.POCKET_ROLL_BLEND_FRAMES:
			min_hub_gap = minf(min_hub_gap, pos.distance_to(hub) - (hub_radius + BALL_RADIUS - Dwell.POCKET_ROLL_DEPTH_PX))
	_expect(roll_frames >= 4 and not release.is_empty(), "%s: roll phase runs and releases (%d frames)" % [character, roll_frames])
	_expect(saw_hub_snapshot, "%s: roll phase is presented as a hub (gauge) dent" % character)
	_expect(min_orb_gap >= -0.01, "%s: rolling ball never overlaps a ring orb (min gap %.2f)" % [character, min_orb_gap])
	_expect(min_hub_gap >= -0.01 and min_hub_gap <= 0.01, "%s: after the blend the ball rolls exactly at the roll depth on the hub (min gap %.2f)" % [character, min_hub_gap])
	if release.is_empty():
		return
	var release_pos: Vector2 = release.ball_pos
	var velocity: Vector2 = release.ball_vel
	_expect(velocity.is_equal_approx(exit_velocity), "%s: release carries the planned exit velocity" % character)
	_expect(release_pos.distance_to(hub) >= hub_radius + BALL_RADIUS - 0.01, "%s: release point sits on the hub surface, outside it" % character)
	var ray_gap := INF
	for step in range(60):
		var pos := release_pos + velocity * float(step)
		for center in ring:
			ray_gap = minf(ray_gap, pos.distance_to(center) - clearance)
	_expect(ray_gap >= 4.0, "%s: exit flight clears every ring orb by ≥ 4px (min %.2f)" % [character, ray_gap])
	_expect(not dwell.is_pocket_roll() and str(dwell.get_last_release().get("obstacle_id", "")) == "player_gauge", "%s: release history names the hub" % character)


func _pocket_roll_rejects_outside_contacts() -> void:
	var obstacles := _obstacles_for("smasher")
	var ring := _ring_centers(obstacles)
	var top_orb: Vector2 = ring[0]
	for center in ring:
		if center.y < top_orb.y:
			top_orb = center
	var above := top_orb + Vector2.UP * (Layout.PLAYER_SKILL_ORB_RADIUS + BALL_RADIUS)
	_expect(Dwell.build_pocket_roll(above, 17.0, BALL_RADIUS, obstacles).is_empty(), "contact on the ring's outer face is not a pocket")
	var below := GAUGE_CENTER + Vector2.DOWN * (Layout.PILLAR_ORB_RADIUS_BASE + BALL_RADIUS)
	_expect(Dwell.build_pocket_roll(below, 17.0, BALL_RADIUS, obstacles).is_empty(), "contact under the hub (outside the ring span) is not a pocket")
	var boss_orb := Vector2(WIDTH - 91.0, Policy.get_boss_orb_y(WIDTH) + Layout.PILLAR_ORB_RADIUS_BASE + BALL_RADIUS)
	_expect(Dwell.build_pocket_roll(boss_orb, 17.0, BALL_RADIUS, obstacles).is_empty(), "boss orb contact is not a pocket")
	_expect(Dwell.build_pocket_roll(GAUGE_CONTACT, 17.0, BALL_RADIUS, []).is_empty(), "no obstacle list → no pocket")


func _fifth_contact_rolls() -> void:
	var f := Fixture.new()
	f.context.max_ball_speed = 30.0
	var processor := Processor.new()
	for hit in range(1, 6):
		f.dwell.reset()
		var scene := {"ball_pos": GAUGE_CONTACT, "ball_vel": Vector2(1.0, 12.0)}
		f.context["current_msec"] = 1000 + hit * 100
		processor._process_hud_obstacle({"obstacle_id": "player_gauge", "normal": Vector2.UP, "obstacle_center": GAUGE_CENTER, "obstacle_radius": 55.0}, scene, f.context, f.deps)
		if hit < 5:
			_expect(int(f.hits.consecutive_hits) == hit and not f.dwell.is_pocket_roll(), "streak counts contact %d without a roll" % hit)
		_expect(bool(scene.get("skip_ball_motion_step", false)), "contact %d hands the ball to the dwell" % hit)
	_expect(f.dwell.is_pocket_roll(), "fifth consecutive gauge contact starts the pocket roll")
	_expect(int(f.hits.consecutive_hits) == 0, "streak restarts at the escape")
	var exit: Vector2 = f.dwell.get_exit_velocity()
	_expect(exit.x > 0.0 and exit.y < 0.0, "pocket roll exit velocity heads up-right into the field (%s)" % str(exit))


func _paddle_resets_streak() -> void:
	var f := Fixture.new()
	f.context.max_ball_speed = 30.0
	var processor := Processor.new()
	for hit in range(4):
		f.dwell.reset()
		processor._process_hud_obstacle({"obstacle_id": "player_gauge", "normal": Vector2.UP, "obstacle_center": GAUGE_CENTER, "obstacle_radius": 55.0}, {"ball_pos": GAUGE_CONTACT, "ball_vel": Vector2(1.0, 12.0)}, f.context, f.deps)
	f.hits.observe_event("player_paddle")
	f.dwell.reset()
	var scene := {"ball_pos": GAUGE_CONTACT, "ball_vel": Vector2(1.0, 12.0)}
	processor._process_hud_obstacle({"obstacle_id": "player_gauge", "normal": Vector2.UP, "obstacle_center": GAUGE_CENTER, "obstacle_radius": 55.0}, scene, f.context, f.deps)
	_expect(int(f.hits.consecutive_hits) == 1 and not f.dwell.is_pocket_roll(), "paddle contact resets the streak so the next contact is a normal dwell")


func _non_pocket_fifth_contact_launches_to_centre() -> void:
	var f := Fixture.new()
	f.context.max_ball_speed = 30.0
	var processor := Processor.new()
	var boss_orb := Vector2(WIDTH - 91.0, Policy.get_boss_orb_y(WIDTH))
	var contact := boss_orb + Vector2.DOWN * (Layout.PILLAR_ORB_RADIUS_BASE + BALL_RADIUS)
	var scene := {}
	for hit in range(1, 6):
		f.dwell.reset()
		scene = {"ball_pos": contact, "ball_vel": Vector2(-1.0, -12.0)}
		f.context["current_msec"] = 1000 + hit * 100
		processor._process_hud_obstacle({"obstacle_id": "boss_orb", "normal": Vector2.DOWN, "obstacle_center": boss_orb, "obstacle_radius": 55.0}, scene, f.context, f.deps)
	_expect(not f.dwell.is_pocket_roll(), "boss orb cluster never rolls")
	var exit: Vector2 = f.dwell.get_exit_velocity()
	var to_centre := (Vector2(WIDTH * 0.5, HEIGHT * 0.5) - contact).normalized()
	_expect(exit.dot(to_centre) > 0.7 * exit.length() and exit.y > 0.0, "fifth boss-orb contact launches toward the field centre (%s)" % str(exit))
	_expect(int(f.hits.consecutive_hits) == 0, "generic escape restarts the streak")


func _real_trap_between_gauge_and_skill_orb() -> void:
	var fixture := Fixture.new()
	var anchors: Dictionary = Layout.get_field_anchors(WIDTH, HEIGHT, "smasher")
	var gauge: Vector2 = anchors.gauge_center
	var centers: Array = anchors.skill_orb_centers
	# 기력구슬 꼭대기 바로 위 초식구슬(가장 위쪽) 밑면과의 틈에서 위로 쏘아 올린다.
	var top_orb: Vector2 = centers[0]
	for c: Vector2 in centers:
		if c.y < top_orb.y:
			top_orb = c
	var start := Vector2(top_orb.x, (top_orb.y + Layout.PLAYER_SKILL_ORB_RADIUS + gauge.y - Layout.PILLAR_ORB_RADIUS_BASE) * 0.5)
	fixture.launch(start, Vector2(0.0, -10.0))
	var max_streak := 0
	var escaped_frame := -1
	var roll_seen := false
	for frame in range(400):
		max_streak = maxi(max_streak, int(fixture.hits.consecutive_hits))
		roll_seen = roll_seen or fixture.dwell.is_pocket_roll()
		var pos: Vector2 = fixture.context.ball_pos
		if pos.x > gauge.x + 200.0 or pos.y < top_orb.y - 120.0:
			escaped_frame = frame
			break
		fixture.tick()
	var contacts := fixture.dwell.get_serial()
	_expect(contacts >= 2, "trap geometry produced repeated HUD contacts (%d)" % contacts)
	_expect(roll_seen, "the trap triggered the pocket roll")
	_expect(escaped_frame >= 0, "ball leaves the cluster within 400 frames (contacts=%d streak=%d)" % [contacts, max_streak])
	_expect(contacts <= Dwell.CLUSTER_ESCAPE_HITS, "no further contacts after the fifth (%d)" % contacts)
	_expect(max_streak <= Dwell.CLUSTER_ESCAPE_HITS, "streak never exceeds the escape threshold (max %d)" % max_streak)
	var velocity: Vector2 = fixture.context.ball_vel
	_expect(velocity.x > 0.0 and velocity.y < 0.0, "ball exits up-right into the field (%s)" % str(velocity))
	print("HUD_CLUSTER_ESCAPE trap contacts=", contacts, " escaped_frame=", escaped_frame, " velocity=", velocity)


# 환대 밖 실제 덫: 보스 오브(오른쪽 위) 밑면과 바로 아래 아이템 트레이 사이의 세로 복도에서
# 정확히 수직으로 왕복하는 공. 5회째 접촉의 중앙 발사가 복도를 왼쪽으로 벗어나게 한다.
func _real_vertical_corridor_boss_orb_item_tray(initial_y: float) -> void:
	var fixture := Fixture.new()
	var center := Vector2.ZERO
	var radius := 0.0
	var tray := Rect2()
	for obstacle: Dictionary in fixture.context.hud_obstacles:
		if obstacle.id == "boss_orb":
			center = obstacle.center
			radius = float(obstacle.radius)
		elif obstacle.id == "item_slot_0":
			tray = obstacle.rect
	var half := float(fixture.context.ball_size) * 0.5
	fixture.launch(Vector2(center.x, (center.y + radius + tray.position.y) * 0.5), Vector2(0.0, initial_y))
	var contacts := 0
	var max_streak := 0
	var escaped_frame := -1
	for frame in range(600):
		var previous: int = int(fixture.hits.consecutive_hits)
		fixture.tick()
		if int(fixture.hits.consecutive_hits) != previous:
			contacts += 1
		max_streak = maxi(max_streak, int(fixture.hits.consecutive_hits))
		if contacts < Dwell.CLUSTER_ESCAPE_HITS:
			_expect(is_zero_approx(float(fixture.context.ball_pos.x) - center.x), "vertical corridor stays exactly vertical before the fifth contact")
		if float(fixture.context.ball_pos.x) < minf(center.x - radius, tray.position.x) - half:
			escaped_frame = frame
			break
	_expect(contacts >= Dwell.CLUSTER_ESCAPE_HITS and contacts <= Dwell.CLUSTER_ESCAPE_HITS + 2, "vertical corridor escapes at the fifth contact (contacts=%d)" % contacts)
	_expect(escaped_frame >= 0 and max_streak <= Dwell.CLUSTER_ESCAPE_HITS, "vertical boss-orb / item-tray rally leaves the corridor toward the field (frame %d, streak %d)" % [escaped_frame, max_streak])
	print("HUD_CLUSTER_ESCAPE vertical initial_y=", initial_y, " contacts=", contacts, " escaped_frame=", escaped_frame, " position=", fixture.context.ball_pos)


func _expect(value: bool, label: String) -> void:
	if not value:
		_failures.append(label)

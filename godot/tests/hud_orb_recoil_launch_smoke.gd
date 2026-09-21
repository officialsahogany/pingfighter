extends SceneTree

# 활주 반동 발사(사용자 결정 2026-09-22): 활주구슬~오른쪽 벽 주머니에 갇힌 공을 플레이어 활주 접촉이 위로 튀겨 올린다.
#  - 기하: 주머니 판정, 수직 위 기본, 벽 쪽 접선 기울기(도달 원 클리어), 최소 앙각 클램프(clean=false), 속력 +30%·상한.
#  - 소비: 걷기 접촉은 요청 없음, 활주 요청은 1회 소비, 대상 구슬(player_dash)만, 자유 공/눌림 중 공(방출 교체)/다른
#    소유자/굴림 대체, reset 이 요청을 지움.
#  - 실 경로: ball_update_controller 한 틱에 공 속도가 위로 바뀌고(음향·펄스 1회) 이후 프레임에 구슬을 스치지 않고
#    상승한다. 반증 다리: 걷기 접촉은 공이 계속 떨어진다.

const Fixture := preload("res://tests/support/hud_obstacle_fixture.gd")
const Dwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")
const Hits := preload("res://scripts/hud/hud_obstacle_hit_state.gd")
const Layout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")

const FIELD_WIDTH := 1334.0
const BALL_RADIUS := 14.3
const MAX_SPEED := 26.0
var _failures: Array[String] = []

class Audio extends RefCounted:
	var calls := 0
	var speed := 0.0
	func play_wall_hit(value: float, _x: float = 0.0) -> void:
		calls += 1
		speed = value

class Effects extends RefCounted:
	var calls := 0
	var kind := ""
	var strength := 0.0
	var vel := Vector2.ZERO
	func register_hit_pulse(_pos: Vector2, velocity: Vector2, amount: float, type: String) -> void:
		calls += 1
		kind = type
		strength = amount
		vel = velocity


func _init() -> void:
	var anchors: Dictionary = Layout.get_field_anchors(FIELD_WIDTH, 750.0, "smasher")
	var center: Vector2 = anchors.player_dash_center
	var radius := float(Layout.PILLAR_ORB_RADIUS_BASE)
	_expect(center == Vector2(FIELD_WIDTH - 91.0, 653.0) and is_equal_approx(radius, 55.0), "live orb anchor (%s r%.1f)" % [center, radius])
	_check_geometry(center, radius)
	_check_consume(center, radius)
	_check_live_tick(center, radius)
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("hud_orb_recoil_launch_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


# 반직선(origin, direction)이 원(center, reach)을 지나는가.
func _ray_hits_circle(origin: Vector2, direction: Vector2, circle_center: Vector2, reach: float) -> bool:
	var to_center := circle_center - origin
	var along := to_center.dot(direction.normalized())
	if along <= 0.0:
		return to_center.length() < reach
	return absf(to_center.cross(direction.normalized())) < reach


func _elevation_deg(velocity: Vector2) -> float:
	return rad_to_deg(atan2(-velocity.y, absf(velocity.x)))


func _check_geometry(center: Vector2, radius: float) -> void:
	var reach := radius + BALL_RADIUS
	_expect(Dwell.is_recoil_launch_orb("player_dash") and not Dwell.is_recoil_launch_orb("player_gauge") and not Dwell.is_recoil_launch_orb("boss_orb"), "only the dash orb launches")
	_expect(Dwell.is_in_orb_wall_pocket(Vector2(1316, 653), center, radius, BALL_RADIUS, FIELD_WIDTH), "pocket: equator beside the wall")
	_expect(Dwell.is_in_orb_wall_pocket(Vector2(1316, 730), center, radius, BALL_RADIUS, FIELD_WIDTH), "pocket: bottom beside the wall")
	_expect(not Dwell.is_in_orb_wall_pocket(Vector2(1200, 700), center, radius, BALL_RADIUS, FIELD_WIDTH), "field side is not the pocket")
	_expect(not Dwell.is_in_orb_wall_pocket(Vector2(1300, 560), center, radius, BALL_RADIUS, FIELD_WIDTH), "above the orb top is not the pocket")
	# 왼쪽 구슬 기하는 대칭(대상은 아니지만 판정 부호가 벽 쪽을 따른다).
	_expect(Dwell.is_in_orb_wall_pocket(Vector2(60, 700), Vector2(147, 650), radius, BALL_RADIUS, FIELD_WIDTH) and not Dwell.is_in_orb_wall_pocket(Vector2(200, 700), Vector2(147, 650), radius, BALL_RADIUS, FIELD_WIDTH), "left orb pocket is wall side")

	# 적도: 수직 위, 속력 +30%.
	var equator: Dictionary = Dwell.compute_recoil_launch(Vector2(1316, 653), 10.0, BALL_RADIUS, center, radius, FIELD_WIDTH, MAX_SPEED)
	_expect(not equator.is_empty() and bool(equator.get("clean", false)), "equator launch is clean")
	_expect(equator.get("ball_vel", Vector2.ZERO).is_equal_approx(Vector2(0.0, -13.0)), "equator launch straight up at +30%% (%s)" % [equator.get("ball_vel", Vector2.ZERO)])
	# 주머니 아래쪽·구슬 가까이: 벽 쪽 접선으로 기울고 도달 원을 비껴간다.
	var low: Dictionary = Dwell.compute_recoil_launch(Vector2(1300, 700), 10.0, BALL_RADIUS, center, radius, FIELD_WIDTH, MAX_SPEED)
	var low_vel: Vector2 = low.get("ball_vel", Vector2.ZERO)
	_expect(not low.is_empty() and bool(low.get("clean", false)) and low_vel.x > 0.0 and low_vel.y < 0.0, "low pocket launch tilts toward the wall (%s)" % [low_vel])
	_expect(_elevation_deg(low_vel) >= Dwell.RECOIL_LAUNCH_MIN_ELEVATION_DEG, "low pocket launch keeps the minimum elevation (%.1f)" % _elevation_deg(low_vel))
	_expect(not _ray_hits_circle(Vector2(1300, 700), low_vel, center, reach), "low pocket launch clears the orb reach circle")
	_expect(_ray_hits_circle(Vector2(1300, 700), Vector2.UP, center, reach), "counter-proof: straight up from the low pocket would clip the orb")
	# 구슬 바로 밑 가까이: 접선이 최소 앙각보다 낮아 최소 앙각까지만 기울고 clean 이 아니다(호출자가 굴림으로 대체).
	var under_close: Dictionary = Dwell.compute_recoil_launch(Vector2(1250, 725), 10.0, BALL_RADIUS, center, radius, FIELD_WIDTH, MAX_SPEED)
	var under_close_vel: Vector2 = under_close.get("ball_vel", Vector2.ZERO)
	_expect(not under_close.is_empty() and not bool(under_close.get("clean", true)), "right under the orb is not a clean launch")
	_expect(is_equal_approx(_elevation_deg(under_close_vel), Dwell.RECOIL_LAUNCH_MIN_ELEVATION_DEG) and under_close_vel.x > 0.0, "right under the orb clamps to the minimum elevation (%.1f)" % _elevation_deg(under_close_vel))
	# 구슬 밑 조금 아래: 접선(36°)은 구슬을 비껴가지만 벽 반사 뒤 구슬 옆면에 되맞으므로 clean 이 아니다.
	var under: Dictionary = Dwell.compute_recoil_launch(Vector2(1250, 735), 10.0, BALL_RADIUS, center, radius, FIELD_WIDTH, MAX_SPEED)
	var under_vel: Vector2 = under.get("ball_vel", Vector2.ZERO)
	_expect(not under.is_empty() and not bool(under.get("clean", true)), "under the orb is not a clean launch (wall mirror)")
	_expect(_elevation_deg(under_vel) > Dwell.RECOIL_LAUNCH_MIN_ELEVATION_DEG and not _ray_hits_circle(Vector2(1250, 735), under_vel, center, reach), "under the orb: first leg clears the orb but the mirrored leg does not (%.1f)" % _elevation_deg(under_vel))
	var mirror_center := Vector2((FIELD_WIDTH - BALL_RADIUS) * 2.0 - center.x, center.y)
	_expect(_ray_hits_circle(Vector2(1250, 735), under_vel, mirror_center, reach), "counter-proof: the unfolded ray hits the wall-mirrored orb")
	_expect(not _ray_hits_circle(Vector2(1300, 700), low_vel, mirror_center, reach), "low pocket launch also clears the wall-mirrored orb")
	# 주머니 밖·속력 상한.
	_expect(Dwell.compute_recoil_launch(Vector2(1200, 700), 10.0, BALL_RADIUS, center, radius, FIELD_WIDTH, MAX_SPEED).is_empty(), "field side gives no launch")
	_expect(Dwell.compute_recoil_launch(Vector2(1316, 653), 0.0, BALL_RADIUS, center, radius, FIELD_WIDTH, MAX_SPEED).is_empty(), "zero speed gives no launch")
	var capped: Dictionary = Dwell.compute_recoil_launch(Vector2(1316, 653), 25.0, BALL_RADIUS, center, radius, FIELD_WIDTH, MAX_SPEED)
	_expect(is_equal_approx(capped.get("ball_vel", Vector2.ZERO).length(), MAX_SPEED), "launch speed caps at max_ball_speed")
	# 굴림 계획: 적도(0°) 출구, 수직 위 방출, 음의 스윕(구슬 밑에서 오른쪽 옆으로 올라온다).
	var roll: Dictionary = Dwell.build_recoil_rim_roll(Vector2(1250, 735), 10.0, BALL_RADIUS, center, radius, FIELD_WIDTH, MAX_SPEED)
	_expect(not roll.is_empty() and is_zero_approx(float(roll.get("exit_angle", 1.0))) and float(roll.get("sweep", 0.0)) < 0.0, "rim roll plan exits at the wall-side equator")
	_expect(roll.get("exit_velocity", Vector2.ZERO).is_equal_approx(Vector2(0.0, -13.0)) and roll.get("release_pos", Vector2.ZERO).is_equal_approx(center + Vector2(reach + 0.5, 0.0)), "rim roll releases straight up from the equator")


func _obstacles(center: Vector2, radius: float) -> Array:
	return [
		{"id": "player_gauge", "shape": "circle", "center": Vector2(147, 650), "radius": radius},
		{"id": "player_dash", "shape": "circle", "center": center, "radius": radius},
		{"id": "boss_orb", "shape": "circle", "center": Vector2(center.x, 104.0), "radius": radius},
		{"id": "item_slot_0", "shape": "rect", "rect": Rect2(1250, 300, 42, 42)},
	]


func _check_consume(center: Vector2, radius: float) -> void:
	var obstacles := _obstacles(center, radius)
	var hits := Hits.new()
	var dwell := Dwell.new()
	var pocket := Vector2(1316, 653)
	var falling := Vector2(2.0, 8.0)
	# 걷기 접촉은 요청을 내지 않는다.
	hits.register_paddle_hit("player_dash", "walk", -1, 1000)
	_expect(not hits.has_pending_paddle_dash_recoil(0) and hits.paddle_dash_recoil.is_empty(), "walk contact registers no recoil request")
	_expect(dwell.consume_paddle_dash_recoil(hits, pocket, falling, BALL_RADIUS, obstacles, FIELD_WIDTH, MAX_SPEED, false).is_empty(), "walk contact launches nothing")
	# 활주 접촉: 1회 소비, 자유 공 주머니 안 → 즉시 발사.
	hits.register_paddle_hit("player_dash", "dash", -1, 1100)
	_expect(hits.has_pending_paddle_dash_recoil(0) and int(hits.paddle_dash_recoil.get("serial", 0)) == 1, "dash contact registers recoil serial 1")
	var launched: Dictionary = dwell.consume_paddle_dash_recoil(hits, pocket, falling, BALL_RADIUS, obstacles, FIELD_WIDTH, MAX_SPEED, false)
	var expected_speed := minf(falling.length() * Dwell.RECOIL_LAUNCH_SPEED_SCALE, MAX_SPEED)
	_expect(launched.get("ball_vel", Vector2.ZERO).is_equal_approx(Vector2(0.0, -expected_speed)) and not launched.has("roll") and not launched.has("override"), "free ball in the pocket launches straight up (%s)" % [launched])
	_expect(dwell.get_recoil_serial_seen() == 1 and not hits.has_pending_paddle_dash_recoil(dwell.get_recoil_serial_seen()), "request consumed")
	_expect(dwell.consume_paddle_dash_recoil(hits, pocket, falling, BALL_RADIUS, obstacles, FIELD_WIDTH, MAX_SPEED, false).is_empty(), "second frame does not launch again")
	# 대상이 아닌 구슬(기력구슬) 활주 접촉: 소비만 하고 발사 없음.
	hits.register_paddle_hit("player_gauge", "dash", 1, 1200)
	_expect(dwell.consume_paddle_dash_recoil(hits, Vector2(60, 700), falling, BALL_RADIUS, obstacles, FIELD_WIDTH, MAX_SPEED, false).is_empty() and dwell.get_recoil_serial_seen() == 2, "gauge orb dash is consumed without a launch")
	# 주머니 밖 공: 소비만.
	hits.register_paddle_hit("player_dash", "dash", -1, 1300)
	_expect(dwell.consume_paddle_dash_recoil(hits, Vector2(700, 400), falling, BALL_RADIUS, obstacles, FIELD_WIDTH, MAX_SPEED, false).is_empty() and dwell.get_recoil_serial_seen() == 3, "ball outside the pocket is left alone")
	# 다른 소유자(skip) 중: 소비만.
	hits.register_paddle_hit("player_dash", "dash", -1, 1400)
	_expect(dwell.consume_paddle_dash_recoil(hits, pocket, falling, BALL_RADIUS, obstacles, FIELD_WIDTH, MAX_SPEED, true).is_empty() and dwell.get_recoil_serial_seen() == 4, "owned ball is left alone")
	# 장애물 목록에 구슬이 없으면(760 레거시) 소비만.
	hits.register_paddle_hit("player_dash", "dash", -1, 1450)
	_expect(dwell.consume_paddle_dash_recoil(hits, pocket, falling, BALL_RADIUS, [], FIELD_WIDTH, MAX_SPEED, false).is_empty() and dwell.get_recoil_serial_seen() == 5, "missing obstacle geometry launches nothing")
	# 이 구슬 눌림 중(오른쪽 접촉): 보관된 방출 속도가 발사로 바뀌고 방출 프레임에 실린다.
	var contact := center + Vector2(radius + BALL_RADIUS, 0.0)
	var stored := Vector2(18.0, 6.0)
	dwell.begin("player_dash", contact, Vector2.RIGHT, stored, center, radius)
	dwell.apply_dwell_ball_motion(1.0)
	hits.register_paddle_hit("player_dash", "dash", -1, 1500)
	var override: Dictionary = dwell.consume_paddle_dash_recoil(hits, dwell.get_current_ball_pos(), Vector2.ZERO, BALL_RADIUS, obstacles, FIELD_WIDTH, MAX_SPEED, true)
	var override_speed := minf(stored.length() * Dwell.RECOIL_LAUNCH_SPEED_SCALE, MAX_SPEED)
	_expect(bool(override.get("override", false)) and override.get("ball_vel", Vector2.ZERO).is_equal_approx(Vector2(0.0, -override_speed)), "dwell on the dash orb swaps the stored exit for the launch (%s)" % [override])
	_expect(dwell.get_exit_velocity().is_equal_approx(Vector2(0.0, -override_speed)) and dwell.is_active(), "dwell keeps owning with the new exit velocity")
	var release: Dictionary = {}
	for _frame in range(8):
		release = dwell.apply_dwell_ball_motion(1.0)
		if not bool(release.get("skip_ball_motion_step", true)):
			break
	_expect(not bool(release.get("skip_ball_motion_step", true)) and release.get("ball_vel", Vector2.ZERO).is_equal_approx(Vector2(0.0, -override_speed)) and release.get("ball_pos", Vector2.ZERO) == contact, "release frame carries the upward launch from the contact point")
	# 다른 구슬 눌림 중: 손대지 않는다.
	dwell.begin("boss_orb", Vector2(center.x + radius + BALL_RADIUS, 104.0), Vector2.RIGHT, stored, Vector2(center.x, 104.0), radius)
	hits.register_paddle_hit("player_dash", "dash", -1, 1600)
	_expect(dwell.consume_paddle_dash_recoil(hits, dwell.get_current_ball_pos(), Vector2.ZERO, BALL_RADIUS, obstacles, FIELD_WIDTH, MAX_SPEED, true).is_empty() and dwell.get_exit_velocity() == stored, "dwell on another orb keeps its exit velocity")
	dwell.reset()
	# 굴림 대체: 구슬 밑 자유 공은 테두리를 따라 적도까지 굴러 수직 위로 나간다.
	var under := Vector2(1250, 735)
	hits.register_paddle_hit("player_dash", "dash", -1, 1700)
	var rolled: Dictionary = dwell.consume_paddle_dash_recoil(hits, under, falling, BALL_RADIUS, obstacles, FIELD_WIDTH, MAX_SPEED, false)
	_expect(bool(rolled.get("roll", false)) and bool(rolled.get("skip_ball_motion_step", false)) and rolled.get("ball_vel", Vector2.ONE) == Vector2.ZERO, "under the orb starts a rim roll (%s)" % [rolled])
	_expect(dwell.is_active() and dwell.is_pocket_roll() and str(dwell.get_visual_snapshot().get("obstacle_id", "")) == "player_dash", "rim roll is owned by the dash orb dwell")
	var roll_release: Dictionary = {}
	var min_x := INF
	var roll_frames := 0
	for _frame in range(80):
		roll_release = dwell.apply_dwell_ball_motion(1.0)
		roll_frames += 1
		if not bool(roll_release.get("skip_ball_motion_step", true)):
			break
		min_x = minf(min_x, float(roll_release.get("ball_pos", Vector2.ZERO).x))
	_expect(not bool(roll_release.get("skip_ball_motion_step", true)) and roll_frames < 40, "rim roll releases within 40 frames (%d)" % roll_frames)
	_expect(roll_release.get("ball_vel", Vector2.ZERO).is_equal_approx(Vector2(0.0, -expected_speed)), "rim roll releases straight up at +30%% (%s)" % [roll_release.get("ball_vel", Vector2.ZERO)])
	_expect(roll_release.get("ball_pos", Vector2.ZERO).is_equal_approx(center + Vector2(radius + BALL_RADIUS + 0.5, 0.0)), "rim roll releases at the wall-side equator (%s)" % [roll_release.get("ball_pos", Vector2.ZERO)])
	_expect(min_x >= center.x - 0.5, "rim roll never crosses to the field side of the orb (min x %.1f)" % min_x)
	# reset 은 요청을 지운다(서브·득점 경계).
	hits.register_paddle_hit("player_dash", "dash", -1, 1800)
	hits.reset()
	_expect(hits.paddle_dash_recoil.is_empty() and not hits.has_pending_paddle_dash_recoil(dwell.get_recoil_serial_seen()), "reset clears the pending request")
	# reset 뒤 새 요청은 serial 이 이어져(단조) 다시 소비된다.
	hits.register_paddle_hit("player_dash", "dash", -1, 1900)
	_expect(int(hits.paddle_dash_recoil.get("serial", 0)) == 10 and hits.has_pending_paddle_dash_recoil(dwell.get_recoil_serial_seen()), "serial stays monotonic across reset")


func _check_live_tick(center: Vector2, radius: float) -> void:
	# 실 경로(ball_update_controller.update): 주머니에서 떨어지는 공이 활주 접촉 틱에 위로 바뀌고 이후 구슬을 스치지 않는다.
	var fixture := Fixture.new()
	var audio := Audio.new()
	var effects := Effects.new()
	fixture.deps.merge({"audio": audio, "ball_effects": effects}, true)
	var live_center := Vector2.INF
	for obstacle: Dictionary in fixture.context.hud_obstacles:
		if str(obstacle.get("id", "")) == "player_dash":
			live_center = obstacle.center
	_expect(live_center == center, "live layout publishes the dash orb (%s)" % [live_center])
	var start := Vector2(1316, 660)
	var falling := Vector2(2.0, 6.0)
	fixture.hits.register_paddle_hit("player_dash", "dash", -1, 1000)
	fixture.launch(start, falling)
	var vel: Vector2 = fixture.context.ball_vel
	_expect(vel.y < 0.0 and is_zero_approx(vel.x), "live tick turns the falling pocket ball upward (%s)" % [vel])
	_expect(vel.length() > falling.length(), "live launch is faster than the falling ball (%.2f > %.2f)" % [vel.length(), falling.length()])
	_expect(audio.calls == 1 and effects.calls == 1 and effects.kind == "hud_obstacle" and is_equal_approx(effects.strength, 0.8) and effects.vel.y < 0.0, "one wall cue and one upward hit pulse on the launch tick")
	_expect(not fixture.hits.has_pending_paddle_dash_recoil(fixture.dwell.get_recoil_serial_seen()), "live request consumed")
	var top_reach := center.y - radius - BALL_RADIUS
	var lowest_y := -INF
	var scored := ""
	for _frame in range(12):
		var result := fixture.controller.update(1.0 / 60.0, fixture.context, fixture.deps)
		fixture.context.merge(result.get("snapshot", {}), true)
		scored = str(result.get("score_event", ""))
		if not scored.is_empty():
			break
		lowest_y = maxf(lowest_y, float(fixture.context.ball_pos.y))
	var pos: Vector2 = fixture.context.ball_pos
	_expect(scored.is_empty(), "no score event while rising (%s)" % scored)
	_expect(pos.y < top_reach and float(fixture.context.ball_vel.y) < 0.0, "ball rises past the orb top without being turned (%s vel %s)" % [pos, fixture.context.ball_vel])
	_expect(lowest_y <= start.y + 0.01, "ball never drops below the launch point (%.1f)" % lowest_y)
	_expect(audio.calls == 1 and effects.calls == 1, "no extra bumper cue while clearing the orb")
	# 반증 다리: 걷기 접촉은 공을 그대로 떨어뜨린다.
	var walk := Fixture.new()
	walk.hits.register_paddle_hit("player_dash", "walk", -1, 1000)
	walk.launch(start, falling)
	var walk_vel: Vector2 = walk.context.ball_vel
	_expect(walk_vel.y > 0.0, "walk contact leaves the pocket ball falling (%s)" % [walk_vel])


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)

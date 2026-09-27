extends SceneTree

const Fixture := preload("res://tests/support/hud_obstacle_fixture.gd")
const Dwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")
var _failures: Array[String] = []

func _init() -> void:
	_legacy_signature()
	var fixture := Fixture.new()
	var hit := fixture.launch(Vector2(227, 650), Vector2(-20, 0))
	_expect(hit.get("event") == "hud_obstacle" and hit.get("obstacle_id") == "player_gauge", "7a owner->update->stepper reaches gauge")
	# 큰 구슬은 접촉 프레임에 즉시 반사되지 않는다: 눌림(dwell)이 공을 소유하고 확정
	# 반사 속도(+30%)는 방출 프레임(접촉 후 8프레임)에 실린다.
	_expect(fixture.dwell.is_active() and fixture.context.ball_vel == Vector2.ZERO, "PW3 big-orb dwell begins at contact")
	_expect(is_equal_approx(fixture.dwell.get_exit_velocity().length(), 26.0), "PW3 big-orb +30 percent exit speed")
	var deepest := 0.0
	for _frame in range(int(preload("res://scripts/ball/hud_bumper_dwell_state.gd").DWELL_TOTAL_FRAMES)):
		fixture.tick()
		deepest = maxf(deepest, 69.29 - fixture.context.ball_pos.distance_to(Vector2(147, 650)))
	_expect(not fixture.dwell.is_active(), "dwell released after 8 frames")
	_expect(deepest >= 11.0, "ball physically sank into the orb during the dwell (%.2f)" % deepest)
	_expect(is_equal_approx(fixture.context.ball_vel.length(), 26.0), "PW3 big-orb +30 percent speed after release")
	_expect(fixture.context.ball_vel.dot(hit.get("normal", Vector2.ZERO)) > 0.0, "7a outgoing velocity")
	_expect(fixture.context.ball_pos.distance_to(Vector2(147, 650)) >= 69.29, "7a outside expanded circle")
	var separating := Fixture.new()
	var outgoing := separating.launch(Vector2(207, 650), Vector2(1, 0))
	_expect(outgoing.get("event", "none") != "hud_obstacle", "7b separating ball ignored")
	var tray := fixture.launch(Vector2(1225, 390), Vector2(20, 0))
	_expect(tray.get("obstacle_id") == "item_slot_1" and fixture.context.ball_vel.x < 0.0, "7c rectangular side reflects x")
	var legacy := Fixture.new(760)
	_expect(not legacy.context.has("hud_obstacles"), "7d legacy key set unchanged")
	var old := legacy.launch(Vector2(227, 650), Vector2(-20, 0))
	_expect(old.get("event", "none") != "hud_obstacle" and legacy.context.ball_vel.x < 0.0, "7d no old-field bumper")
	_verify_corridor(false)
	_verify_corridor(true)
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("hud_obstacle_ball_bounce_smoke: ok")
	quit(0 if _failures.is_empty() else 1)

func _verify_corridor(with_side_stall: bool) -> void:
	# Explicit hostile corridor, resolved by the real ball/controller path.
	# The left test tray makes a horizontal trap opposite the real item-tray side.
	# 군집 탈출(사용자 결정 2026-09-16): 5회째 연속 범퍼 접촉에서 전장 중앙 쪽으로(복도 축에서
	# ≥ 25° 비껴) 발사돼 복도를 벗어난다. 그 전 4회는 순수 수평 왕복(y 보정 없음). 옛 A9
	# "20회째 y +1.5" 보정(hud_obstacle_hit_state.apply_escape)은 5회 탈출이 스트릭을 먼저
	# 되돌려 도달 불가라 처리기가 더는 부르지 않는다.
	var trap := Fixture.new()
	# e4abdb68ec adds an earlier HUD-side stall correction. Exercise that real
	# path, and retain the five-contact cluster fallback without the optional owner.
	if not with_side_stall:
		trap.deps.erase("wall_bounce_controller")
	trap.context.current_msec = 1000
	var trap_rect := Rect2(1100, 340, 50, 100)
	var trap_obstacles: Array = [{"id": "left_test_tray", "shape": "rect", "rect": trap_rect}]
	for obstacle in trap.context.get("hud_obstacles", []):
		if obstacle.id == "item_slot_1":
			trap_obstacles.append(obstacle)
	trap.context.hud_obstacles = trap_obstacles
	trap.context.ball_pos = Vector2(1200, 390)
	trap.context.ball_vel = Vector2(20, 0)
	var half_ball := float(trap.context.ball_size) * 0.5
	var contacts := 0
	var max_streak := 0
	var exit_frame := -1
	var first_vertical_contact := -1
	for frame in range(500):
		var result := trap.tick()
		if result.get("event") == "hud_obstacle":
			contacts += 1
		max_streak = maxi(max_streak, int(trap.hits.consecutive_hits))
		if not is_zero_approx(trap.context.ball_vel.y) and first_vertical_contact < 0:
			first_vertical_contact = contacts
		if not with_side_stall and contacts < Dwell.CLUSTER_ESCAPE_HITS:
			_expect(is_zero_approx(trap.context.ball_vel.y), "7e no vertical correction before the fifth contact")
		var y: float = trap.context.ball_pos.y
		if y + half_ball < trap_rect.position.y or y - half_ball > trap_rect.end.y:
			exit_frame = frame
			break
	if with_side_stall:
		_expect(first_vertical_contact == 2 and contacts < Dwell.CLUSTER_ESCAPE_HITS and exit_frame >= 0, "HUD side-stall starts at the second contact and escapes before the five-contact fallback (first=%d contacts=%d exit=%d)" % [first_vertical_contact, contacts, exit_frame])
	else:
		_expect(first_vertical_contact == Dwell.CLUSTER_ESCAPE_HITS and contacts >= Dwell.CLUSTER_ESCAPE_HITS and contacts <= Dwell.CLUSTER_ESCAPE_HITS + 2 and exit_frame >= 0, "7e fifth consecutive bumper contact steers the ball out of the corridor (contacts=%d exit=%d)" % [contacts, exit_frame])
	_expect(max_streak <= Dwell.CLUSTER_ESCAPE_HITS, "7e streak restarts at the escape (max %d)" % max_streak)
	_expect(trap.context.ball_vel.y < -0.4 * trap.context.ball_vel.length(), "7e escape carries a vertical component toward the field centre")
	print("PW2_B_ESCAPE side_stall=", with_side_stall, " contacts=", contacts, " exit_frame=", exit_frame, " velocity=", trap.context.ball_vel)

func _legacy_signature() -> void:
	seed(20260915)
	var legacy := Fixture.new(760)
	var keys: Array = legacy.context.keys()
	keys.sort()
	var trace: Array = [keys]
	for launch in [[Vector2(227, 650), Vector2(-20, 0)], [Vector2(740, 375), Vector2(12, -4)], [Vector2(300, 375), Vector2(-12, -4)]]:
		legacy.context.ball_pos = launch[0]
		legacy.context.ball_vel = launch[1]
		for frame in range(12):
			var result := legacy.tick()
			trace.append([legacy.context.ball_pos, legacy.context.ball_vel, result])
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(var_to_bytes(trace))
	var signature := hashing.finish().hex_encode()
	# Captured from f4862d8cb with its original four ball owners restored.
	_expect(signature == "3afce33d2fc2fd9b31527065c6e9b14a088c212f52fb6fb68a0fd86731980677", "7d baseline context keys and 36-step result bytes")
	print("PW2_B_760_SHA256 ", signature)

func _expect(value: bool, label: String) -> void:
	if not value:
		_failures.append(label)

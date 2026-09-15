extends SceneTree

const Fixture := preload("res://tests/support/hud_obstacle_fixture.gd")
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
	# Explicit hostile corridor, resolved by the real ball/controller path.
	# The left test tray makes a horizontal trap opposite the real item-tray side.
	var trap := Fixture.new()
	var trap_obstacles: Array = [{"id": "left_test_tray", "shape": "rect", "rect": Rect2(1100, 340, 50, 100)}]
	for obstacle in trap.context.get("hud_obstacles", []):
		if obstacle.id == "item_slot_1":
			trap_obstacles.append(obstacle)
	trap.context.hud_obstacles = trap_obstacles
	trap.context.ball_pos = Vector2(1200, 390)
	trap.context.ball_vel = Vector2(20, 0)
	var contacts := 0
	for frame in range(500):
		var result := trap.tick()
		if result.get("event") == "hud_obstacle":
			contacts += 1
		if trap.hits.escape_count > 0:
			break
		_expect(is_zero_approx(trap.context.ball_vel.y), "7e no early vertical correction")
	_expect(contacts == 20 and trap.hits.escape_count == 1, "7e escape after twenty actual bumper contacts")
	_expect(is_equal_approx(absf(trap.context.ball_vel.y), 1.5), "7e y correction magnitude")
	print("PW2_B_ESCAPE contacts=", contacts, " corrections=", trap.hits.escape_count, " velocity=", trap.context.ball_vel)
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("hud_obstacle_ball_bounce_smoke: ok")
	quit(0 if _failures.is_empty() else 1)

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

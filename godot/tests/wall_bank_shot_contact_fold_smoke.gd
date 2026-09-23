extends "res://tests/viper_blade_wall_bank_shot_smoke.gd"

# 벽 뱅크샷 대기 소유권 씰(2026-09-23). 대기 중인 벽쪽 커브(달지 연환팽이·세린 월영참/혈영참 검기)는 매 프레임 공의
# 방향을 '설정'하므로, 공이 자기 벽에 닿기 전에 다른 것에 반사되면 다음 틱이 공을 그 면으로 되돌려 같은 곳에 수십 번
# 다시 부딪혔다(사용자 보고 "액티브 아이템 슬롯에 맞으면 튕기지 않고 계속 미끄러진다", 코덱스 진단). 규칙:
# - 액티브 아이템 트레이(슬롯·캡·백월)는 사용자 요청("슬롯도 벽처럼")대로 그쪽 벽으로 친다: 그 쪽에 무장된 소유자 하나가
#   벽처럼 1회 벽 가속으로 소비(코덱스 수정의 해석), 다른 쪽에 무장됐으면 접기. 좌우 벽에 붙은 모래 둑도 그쪽 벽이다.
# - 그 밖의 HUD 장애물(기력·활주 구슬, 초식구슬, 보스 구슬·카드·캡)·패들·스텝 안 이벤트·스텝 뒤 충돌 = 대기만 접기.
#   연환팽이는 접힐 때 타격 전 속도를 다음 보스 가드 복원으로 넘긴다(누적 +50% 팽이 가속 제거), 세린 검기는 넘기지 않는다.
# - 공 하나에 뱅크샷 하나: 새 무장(팽이 타격·검기 타격)이 다른 소유자의 대기를 접고, 세린 중앙 타격은 자기 대기도 접는다.
# - 명시 경로가 없는 큰 방향 전환(25° 초과)은 커브 틱이 스스로 접는다(백스톱). 연속 힘(프레임당 몇 도)은 접지 않는다.
# 모든 레그는 실 BallUpdateController(hud_obstacle_fixture, 1334 전장)를 관통하고, 트레이·구슬 좌표는 픽스처의
# hud_obstacles 에서 읽는다. 세린 레그는 실 검기 타격(_fire_blade_and_hit)으로 무장한다. 스침 반사 레그(25° 미만)는
# 백스톱이 못 잡는 반사라 명시 접기가 물리적으로 필요함을 보인다.

const W := 1334.0
const HudDwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")
const SCORE_EVENTS: Array[String] = ["player_scored", "boss_scored"]


# 스텝 뒤 충돌 훅(stage_background.resolve_ball_collision: 6스테이지 테트로미노·수정 방패, 풍선, 보급 상자와 같은 자리).
class FakeFaceReflector:
	var hits := 0
	var face_x := 1000.0

	func resolve_ball_collision(scene: Dictionary, _context: Dictionary, _deps: Dictionary) -> void:
		var pos: Vector2 = scene.get("ball_pos", Vector2.ZERO)
		var vel: Vector2 = scene.get("ball_vel", Vector2.ZERO)
		if vel.x > 0.0 and pos.x + 14.3 >= face_x and pos.x < face_x + 40.0 and pos.y > 150.0 and pos.y < 650.0:
			scene["ball_vel"] = Vector2(-absf(vel.x), vel.y)
			scene["ball_pos"] = Vector2(face_x - 14.3, pos.y)
			hits += 1


# 스텝 안 이벤트: 액티브 아이템 충돌 컨텍스트의 금강결계(전폭 바닥 방벽)가 내려오는 공을 위로 반사한다.
class FakeHolyBarrierItems:
	var barrier_y := 520.0

	func get_ball_collision_context() -> Dictionary:
		return {"holy_barrier_active": true, "holy_barrier_y": barrier_y, "holy_barrier_height": 20.0}


# 스텝 뒤 충돌 훅 자리의 속력만 바꾸는 처리(방향 불변): 대기를 접으면 안 된다.
class FakeSpeedDamper:
	var calls := 0
	var damp_at_call := 2

	func resolve_ball_collision(scene: Dictionary, _context: Dictionary, _deps: Dictionary) -> void:
		if calls == damp_at_call:
			scene["ball_vel"] = Vector2(scene.get("ball_vel", Vector2.ZERO)) * 0.8
		calls += 1


# 날씨 모래 둑(weather_event_state.resolve_sand_ball_collision 자리): 오른쪽 벽 또는 바닥에 붙은 모래가 벽처럼 반사한다.
class FakeSandBank:
	var side := "right"
	var depth := 30.0
	var field_width := 760.0
	var field_floor := 690.0
	var contacts := 0

	func resolve_sand_ball_collision(ball_pos: Vector2, ball_vel: Vector2, ball_size: float, _context: Dictionary) -> Dictionary:
		var half := ball_size * 0.5
		if side == "right" and ball_vel.x > 0.0 and ball_pos.x + half >= field_width - depth and ball_pos.y > 60.0 and ball_pos.y < field_floor:
			contacts += 1
			var right_pos := Vector2(field_width - depth - half, ball_pos.y)
			return {"event": "sand_terrain", "ball_pos": right_pos, "ball_vel": Vector2(-ball_vel.x, ball_vel.y) * 0.95, "impact_pos": right_pos, "side": "right", "impact_speed": ball_vel.length()}
		if side == "bottom" and ball_vel.y > 0.0 and ball_pos.y + half >= field_floor - depth:
			contacts += 1
			var floor_pos := Vector2(ball_pos.x, field_floor - depth - half)
			return {"event": "sand_terrain", "ball_pos": floor_pos, "ball_vel": Vector2(ball_vel.x, -ball_vel.y) * 0.95, "impact_pos": floor_pos, "side": "bottom", "impact_speed": ball_vel.length()}
		return {}


# 스텝 전 수정자(날씨 운동 자리): 한 번 크게 꺾거나(turn_at_call) 매 프레임 조금씩 돌린다(per_frame_deg).
class FakeTurnWeather:
	var calls := 0
	var turn_at_call := -1
	var turn_deg := 0.0
	var per_frame_deg := 0.0

	func apply_ball_weather_motion(scene: Dictionary, _fps_scale: float) -> void:
		var vel: Vector2 = scene.get("ball_vel", Vector2.ZERO)
		if calls == turn_at_call:
			vel = vel.rotated(deg_to_rad(turn_deg))
		elif per_frame_deg != 0.0:
			vel = vel.rotated(deg_to_rad(per_frame_deg))
		scene["ball_vel"] = vel
		calls += 1


func _run() -> void:
	seed(20260923)
	_test_tray_consumes_real_blade_shots()
	_test_tray_consumes_dalji_underside()
	_test_tray_folds_opposite_side_lane()
	_test_dual_owner_single_boost()
	_test_skill_orbs_fold()
	_test_player_big_orbs_fold()
	_test_boss_side_dalji_folds_and_viper_pierces()
	_test_paddle_rehit_folds_dalji()
	_test_in_step_event_and_post_step_collision_fold()
	_test_grazing_contacts_need_explicit_folds()
	_test_sand_banks_pay_at_side_walls_and_fold_elsewhere()
	_test_newest_arm_owns_the_ball()
	_test_shared_player_bounce_folds_dalji()
	_test_orb_recoil_launch_folds()
	_test_backstop_folds_large_foreign_turn_only()
	_test_production_tick_rate()
	_test_unarmed_and_wall_controls_unchanged()
	if _failed:
		quit(1)
		return
	print("wall_bank_shot_contact_fold_smoke: ok")
	quit(0)


# ---------------------------------------------------------------- fixture helpers
func _make_ball(character: String = "viper", width: float = W) -> BallFixture:
	var ball := BallFixture.new(width)
	ball.context["selected_character_type"] = character
	ball.context["current_msec"] = 1000
	ball.context["last_hit_by"] = "player"
	ball.deps["paddle_bounce_controller"] = PaddleBounceController.new()
	ball.deps["paddle_bounce_state"] = PaddleBounceState.new()
	ball.deps["runtime_perk_state"] = FakePerkState.new()
	return ball


func _attach(ball: BallFixture, key: String, owner: Object) -> void:
	ball.deps[key] = owner
	ball.registry.modules[key] = owner


func _new_dalji(roll: float, top: Vector2) -> Object:
	var state: Object = DaljiVisionChosikState.new()
	state.set("_field_width", W)
	state.set_reflection_roll_for_tests(func() -> float: return roll)
	var tops: Array = []
	if top != Vector2.INF:
		tops.append({"x": top.x, "y": top.y, "vx": 0.0, "vy": 0.0, "launched": true, "collision_cooldown": 0.0, "tilt": 0.0, "age": 0.5, "lifetime": 7.0, "is_golden": false, "speed_boost": 0.0, "boost_timer": 0.0, "launch_boost": false})
	state.tops = tops
	return state


func _viper_lane(runtime: Object) -> Object:
	return runtime.get("blade_wall_bank_shot")


func _dalji_lane(state: Object) -> Object:
	return state.get("_bank_shot")


func _pending_sides(lanes: Array) -> String:
	var parts: Array[String] = []
	for lane: Object in lanes:
		parts.append(str(lane.get_pending_wall_side()))
	return ",".join(parts)


func _any_pending(lanes: Array) -> bool:
	for lane: Object in lanes:
		if bool(lane.is_pending()):
			return true
	return false


# 실 컨트롤러로 frames 틱 굴리며 프레임 기록을 남긴다. dwell skip 프레임에 지난 접촉이 다시 보고되지 않게 매 틱 전
# stepper.last_result 를 비운다. 득점 이벤트에서 멈춘다.
func _trace(ball: BallFixture, lanes: Array, start: Vector2, vel: Vector2, frames: int, restart: bool = true, delta: float = 1.0 / 60.0) -> Array:
	if restart:
		ball.context["ball_pos"] = start
		ball.context["ball_vel"] = vel
		ball.context["ball_impact_boost"] = 1.0
		ball.context["skip_ball_motion_step"] = false
	var rows: Array = []
	for f in range(frames):
		var lane_snapshots: Array = []
		for lane: Object in lanes:
			lane_snapshots.append(lane.get_snapshot())
		var pending_before := _any_pending(lanes)
		var vel_before: Vector2 = ball.context.ball_vel
		ball.stepper.last_result = {}
		var update: Dictionary = ball.controller.update(delta, ball.context, ball.deps)
		ball.context.merge(update.get("snapshot", {}), true)
		var res: Dictionary = ball.stepper.last_result
		var event := str(res.get("event", ""))
		var lane_snapshots_after: Array = []
		for lane: Object in lanes:
			lane_snapshots_after.append(lane.get_snapshot())
		rows.append({
			"f": f,
			"event": event,
			"id": str(res.get("obstacle_id", "")),
			"side": str(res.get("side", "")),
			"normal": res.get("normal", Vector2.ZERO),
			"vel_before": vel_before,
			"vel": Vector2(ball.context.ball_vel),
			"boost": float(ball.context.get("ball_impact_boost", 1.0)),
			"pos": Vector2(ball.context.ball_pos),
			"skip": bool(ball.context.get("skip_ball_motion_step", false)),
			"pending_before": pending_before,
			"pending_after": _any_pending(lanes),
			"lanes_before": lane_snapshots,
			"lanes_after": lane_snapshots_after,
			"score": str(update.get("score_event", "")),
		})
		if str(update.get("score_event", "")) != "" or SCORE_EVENTS.has(event):
			break
	return rows


func _is_tray(id: String) -> bool:
	return HudDwell.is_item_tray(id)


func _first_index(rows: Array, event: String, id_filter: Callable = Callable()) -> int:
	for index in range(rows.size()):
		var row: Dictionary = rows[index]
		if str(row.event) != event:
			continue
		if id_filter.is_valid() and not bool(id_filter.call(str(row.id))):
			continue
		return index
	return -1


func _count_from(rows: Array, from_index: int, event: String, id_filter: Callable = Callable()) -> int:
	var count := 0
	for index in range(maxi(0, from_index), rows.size()):
		var row: Dictionary = rows[index]
		if str(row.event) != event:
			continue
		if id_filter.is_valid() and not bool(id_filter.call(str(row.id))):
			continue
		count += 1
	return count


# 접촉 뒤 첫 '자유' 프레임(skip 아님, 공이 움직임)의 속도가 그 직전 자유 프레임과 같은 방향인지(커브 재조향 없음).
func _first_free_turn_deg(rows: Array, from_index: int) -> float:
	var previous := Vector2.ZERO
	for index in range(from_index, rows.size()):
		var row: Dictionary = rows[index]
		if bool(row.skip) or Vector2(row.vel).length() <= 0.01:
			continue
		if previous == Vector2.ZERO:
			previous = row.vel
			continue
		if str(row.event) != "none" and str(row.event) != "":
			return 0.0
		return rad_to_deg(absf(previous.angle_to(row.vel)))
	return 0.0


# 벽 이벤트 중 +30% 급 가속(>1.1배)이 있었는지. 일반 벽은 ×0.95 감쇠다.
func _boosted_walls_from(rows: Array, from_index: int) -> int:
	var count := 0
	for index in range(maxi(0, from_index), rows.size()):
		var row: Dictionary = rows[index]
		if str(row.event) == "wall" and Vector2(row.vel).length() > Vector2(row.vel_before).length() * 1.1:
			count += 1
	return count


func _row_label(rows: Array, index: int) -> String:
	if index < 0 or index >= rows.size():
		return "(no row)"
	var row: Dictionary = rows[index]
	return "f%d %s %s vel=%s" % [int(row.f), str(row.event), str(row.id), str(row.vel)]


# ---------------------------------------------------------------- L1 tray: real blade shots
func _test_tray_consumes_real_blade_shots() -> void:
	for spec: Array in [
		["air edge 1.0 in(14,-4) adv16", false, Vector2(14.0, -4.0), 16, 1.0],
		["dark edge 1.0 in(14,-4) adv24", true, Vector2(14.0, -4.0), 24, 1.0],
		["air edge 0.55 in(10,-9) adv16", false, Vector2(10.0, -9.0), 16, 0.55],
		["dark edge 0.55 in(10,-9) adv16", true, Vector2(10.0, -9.0), 16, 0.55],
	]:
		var label := "L1 %s" % str(spec[0])
		var leg: Dictionary = _fire_blade_and_hit(bool(spec[1]), spec[2], int(spec[3]), float(spec[4]), W)
		var runtime: Object = leg.runtime
		var lane := _viper_lane(runtime)
		_expect(bool(lane.is_pending()) and str(lane.get_pending_wall_side()) == "right", "%s precondition: the edge hit arms the right wall" % label)
		var ball := _make_ball()
		_attach(ball, "viper_skill_runtime", runtime)
		var rows := _trace(ball, [lane], leg.ball_pos, leg.launch_vel, 70)
		var first := _first_index(rows, "hud_obstacle")
		_expect(first >= 0 and _is_tray(str(rows[first].id)), "%s first HUD contact is the item tray (%s)" % [label, _row_label(rows, first)])
		if first < 0:
			continue
		var contact: Dictionary = rows[first]
		_expect(bool(contact.pending_before), "%s the lane is still pending on the frame of the tray contact" % label)
		_expect(not bool(contact.pending_after), "%s the tray contact consumes the bank shot on that frame" % label)
		var armed: Dictionary = (contact.lanes_before as Array)[0]
		var expected_speed := Vector2(contact.vel_before).length() * float(armed.wall_rebound_mult)
		_expect_close(Vector2(contact.vel).length(), expected_speed, "%s pays exactly one wall boost (x%.3f)" % [label, float(armed.wall_rebound_mult)], 0.05)
		var exit_dir := Vector2(-1.0, -float(armed.pending_wall_upward_ratio)).normalized()
		_expect(Vector2(contact.vel).normalized().dot(exit_dir) > 0.9999, "%s leaves along the lane wall exit %s (got %s)" % [label, str(exit_dir), str(contact.vel)])
		# 접촉 프레임 직후의 레인 스냅샷에서 읽는다(뒤따르는 보스 가드가 복원 속도를 소비하기 전).
		var after_contact: Dictionary = (contact.lanes_after as Array)[0]
		_expect_close(float(after_contact.get("boss_guard_restore_effective_speed", 0.0)), Vector2(spec[2]).length(), "%s stores the pre-hit boss-guard restore at the tray" % label, 0.05)
		_expect(_count_from(rows, first + 1, "hud_obstacle", Callable(self, "_is_tray")) == 0, "%s no further tray contact after the consume" % label)
		_expect(_first_free_turn_deg(rows, first) <= 0.5, "%s the next free tick keeps the exit direction (turn %.2f)" % [label, _first_free_turn_deg(rows, first)])
		_expect(_boosted_walls_from(rows, first + 1) == 0, "%s no second wall boost later" % label)


# ---------------------------------------------------------------- L3/L4 tray: Dalji owner through a real top, underside
func _test_tray_consumes_dalji_underside() -> void:
	seed(777)
	var dalji := _new_dalji(1.0, Vector2(900.0, 350.0))
	var lane := _dalji_lane(dalji)
	var ball := _make_ball("smasher")
	_attach(ball, "dalji_vision_chosik_state", dalji)
	var rows := _trace(ball, [lane], Vector2(870.0, 350.0), Vector2(12.0, 0.0), 70)
	_expect(_any_armed_side(rows, "right"), "L3 precondition: the real top contact armed the right wall")
	var first := _first_index(rows, "hud_obstacle")
	_expect(first >= 0 and _is_tray(str(rows[first].id)), "L3 Dalji's first HUD contact is the tray (%s)" % _row_label(rows, first))
	if first < 0:
		return
	var contact: Dictionary = rows[first]
	_expect(bool(contact.pending_before) and not bool(contact.pending_after), "L3 the tray consumes Dalji's pending bank shot on contact")
	var armed: Dictionary = (contact.lanes_before as Array)[0]
	var exit_dir := Vector2(-1.0, -float(armed.pending_wall_upward_ratio)).normalized()
	_expect(Vector2(contact.vel).normalized().dot(exit_dir) > 0.9999, "L3 Dalji leaves along the lane wall exit (got %s)" % str(contact.vel))
	_expect_close(Vector2(contact.vel).length(), Vector2(contact.vel_before).length() * BallWallBankShotLane.WALL_REBOUND_SPEED_MULT, "L3 Dalji pays exactly +30 percent at the tray", 0.05)
	_expect(bool(ball.context.get("dalji_vision_wall_rebound_boosted", false)), "L3 the Dalji boost tag is published at the tray")
	_expect(not bool(ball.context.get("viper_blade_wall_rebound_boosted", false)), "L3 no Viper tag on a Dalji-only consume")
	var tray := HudDwell.item_tray_union_rect(ball.context.hud_obstacles)
	_expect(Vector2(contact.normal) == Vector2.DOWN, "L3 fixture: the Dalji arc meets the tray from below (%s normal %s)" % [str(contact.id), str(contact.normal)])
	_expect(Vector2(contact.pos).y > tray.end.y, "L3 the underside consume keeps the ball below the tray (pos %s, tray bottom %.1f)" % [str(contact.pos), tray.end.y])
	_expect(_count_from(rows, first + 1, "hud_obstacle", Callable(self, "_is_tray")) == 0, "L3 no further tray contact")


func _any_armed_side(rows: Array, side: String) -> bool:
	for row: Dictionary in rows:
		for snapshot: Dictionary in row.lanes_before:
			if str(snapshot.get("pending_wall_boost_side", "")) == side:
				return true
	return false


# ---------------------------------------------------------------- L7 tray: lane armed for the other side folds
func _test_tray_folds_opposite_side_lane() -> void:
	for spec: Array in [
		["L7 left-armed underside climbing left", 0.0, Vector2(1318.0, 530.0)],
		["L7 left-armed tray top diving left", 0.72, Vector2(1318.0, 292.0)],
	]:
		var label := str(spec[0])
		var leg: Dictionary = _fire_blade_and_hit(false, Vector2(-14.0, -4.0), 0, -1.0, W)
		var runtime: Object = leg.runtime
		var lane := _viper_lane(runtime)
		_expect(str(lane.get_pending_wall_side()) == "left", "%s precondition: left wall armed" % label)
		var snapshot: Dictionary = lane.get_snapshot()
		var velocity: Vector2 = leg.launch_vel
		for _i in range(int(round(float(snapshot.wall_curve_duration_frames) * float(spec[1])))):
			velocity = runtime.apply_wallward_curve(velocity, 1.0)
		var ball := _make_ball()
		_attach(ball, "viper_skill_runtime", runtime)
		var tray := HudDwell.item_tray_union_rect(ball.context.hud_obstacles)
		var start: Vector2 = spec[2]
		start.y = tray.end.y + 30.0 if float(spec[1]) == 0.0 else tray.position.y - 20.0
		var rows := _trace(ball, [lane], start, velocity, 40)
		var first := _first_index(rows, "hud_obstacle")
		_expect(first >= 0 and _is_tray(str(rows[first].id)), "%s first HUD contact is the tray (%s)" % [label, _row_label(rows, first)])
		if first < 0:
			continue
		_expect(bool(rows[first].pending_before) and not bool(rows[first].pending_after), "%s the opposite-side lane is folded at the tray" % label)
		_expect(Vector2(rows[first].vel).length() <= Vector2(rows[first].vel_before).length() * 1.01, "%s folding pays no wall boost" % label)
		_expect(_count_from(rows, first + 1, "hud_obstacle", Callable(self, "_is_tray")) == 0, "%s no tray roll after the fold" % label)


# ---------------------------------------------------------------- L5/L6/L13 dual owners: one ball, one bank shot
func _test_dual_owner_single_boost() -> void:
	# 실 무장 경로(팽이 타격·검기 타격)는 서로의 대기를 접으므로 두 레인이 동시에 대기일 수 없다(_test_newest_arm_owns_the_ball).
	# 여기서는 레인을 직접 무장해 억지로 둘 다 대기로 만든 뒤, 실 컨트롤러의 트레이 소비가 한 번만 지불하고 나머지를
	# 접는지 본다: 세린 검기 샷이 트레이에 닿기 3틱 전에 연환팽이 레인을 지금 진행 방향 그대로(강도 0) 무장한다.
	# 먼저 같은 샷을 한 번 굴려 트레이 접촉 틱을 잰다(결정적 경로).
	var probe_leg: Dictionary = _fire_blade_and_hit(false, Vector2(14.0, -4.0), 16, 1.0, W)
	var probe_ball := _make_ball()
	_attach(probe_ball, "viper_skill_runtime", probe_leg.runtime)
	var probe_rows := _trace(probe_ball, [_viper_lane(probe_leg.runtime)], probe_leg.ball_pos, probe_leg.launch_vel, 70)
	var contact_frame := _first_index(probe_rows, "hud_obstacle", Callable(self, "_is_tray"))
	_expect(contact_frame >= 4, "L5 fixture: the probe shot reaches the tray after a few ticks (%d)" % contact_frame)
	if contact_frame >= 4:
		for cross: bool in [false, true]:
			var label := "L6 cross-side (Dalji left + Viper right)" if cross else "L5 same-side (Dalji right + Viper right)"
			var leg: Dictionary = _fire_blade_and_hit(false, Vector2(14.0, -4.0), 16, 1.0, W)
			var runtime: Object = leg.runtime
			var dalji := _new_dalji(1.0, Vector2.INF)
			var ball := _make_ball()
			_attach(ball, "viper_skill_runtime", runtime)
			_attach(ball, "dalji_vision_chosik_state", dalji)
			var lanes: Array = [_dalji_lane(dalji), _viper_lane(runtime)]
			_trace(ball, lanes, leg.ball_pos, leg.launch_vel, contact_frame - 3)
			var current: Vector2 = ball.context.ball_vel
			_dalji_lane(dalji).arm("left" if cross else "right", current.length(), current.length(), 0.5, ball.context.ball_pos, W, 0.0, current.normalized(), 0.0, BallWallBankShotLane.WALL_REBOUND_SPEED_MULT)
			var rows := _trace(ball, lanes, Vector2.ZERO, Vector2.ZERO, 60, false)
			var first := _first_index(rows, "hud_obstacle", Callable(self, "_is_tray"))
			_expect(first >= 0, "%s reaches the tray" % label)
			if first < 0:
				continue
			var both_pending := true
			for snapshot: Dictionary in rows[first].lanes_before:
				both_pending = both_pending and str(snapshot.get("pending_wall_boost_side", "")) != ""
			_expect(both_pending, "%s precondition: both owners are pending on the contact frame" % label)
			_expect(not bool(rows[first].pending_after), "%s every pending owner is cleared at the tray" % label)
			_expect_close(Vector2(rows[first].vel).length(), Vector2(rows[first].vel_before).length() * BallWallBankShotLane.WALL_REBOUND_SPEED_MULT, "%s pays one +30 percent, not a compounded x1.69" % label, 0.05)
			_expect(bool(ball.context.get("viper_blade_wall_rebound_boosted", false)) == cross, "%s the tray-side owner first in key order pays (viper tag %s)" % [label, str(cross)])
			_expect(bool(ball.context.get("dalji_vision_wall_rebound_boosted", false)) == (not cross), "%s Dalji pays only when it is armed for the tray side" % label)
			_expect(_count_from(rows, first + 1, "hud_obstacle", Callable(self, "_is_tray")) == 0, "%s no second tray contact" % label)
			_expect(_boosted_walls_from(rows, first + 1) == 0, "%s no second boost at a later wall" % label)
	# L13: the same pair at a real wall through wall_bounce_controller.
	for wall_cross: bool in [false, true]:
		var wall_label := "L13 wall cross-side" if wall_cross else "L13 wall same-side"
		var wall_runtime: Object = ViperSkillRuntime.new()
		var wall_dalji := _new_dalji(1.0, Vector2.INF)
		_viper_lane(wall_runtime).arm("right", 20.0, 10.0, 0.5, Vector2(600.0, 400.0), W)
		_dalji_lane(wall_dalji).arm("left" if wall_cross else "right", 20.0, 12.0, 0.5, Vector2(600.0, 400.0), W)
		var controller := WallBounceController.new()
		var response: Dictionary = controller.process(Vector2(20.0, 0.0), 1.0, "right", Vector2(W, 400.0), FIELD_HEIGHT, {"dalji_vision_chosik_state": wall_dalji, "viper_skill_runtime": wall_runtime})
		_expect_close(_get_vector2(response, "ball_vel", Vector2.ZERO).length(), 20.0 * BallWallBankShotLane.WALL_REBOUND_SPEED_MULT, "%s pays a single +30 percent" % wall_label, 0.01)
		_expect(not bool(_viper_lane(wall_runtime).is_pending()) and not bool(_dalji_lane(wall_dalji).is_pending()), "%s clears both owners" % wall_label)
		_expect(bool(response.get("viper_blade_wall_rebound_boosted", false)) == wall_cross, "%s the right-armed owner first in key order pays" % wall_label)
	# 헬퍼 직접: consume_at_wall 은 무장된 쪽 첫 소유자만 소비하고 나머지는 접는다. 무장된 쪽이 없으면 무변.
	var unit_runtime: Object = ViperSkillRuntime.new()
	var unit_dalji := _new_dalji(1.0, Vector2.INF)
	_viper_lane(unit_runtime).arm("left", 20.0, 10.0, 0.5, Vector2(600.0, 400.0), W)
	_dalji_lane(unit_dalji).arm("left", 20.0, 12.0, 0.5, Vector2(600.0, 400.0), W)
	var unit_deps := {"dalji_vision_chosik_state": unit_dalji, "viper_skill_runtime": unit_runtime}
	_expect(BallWallBankShotLane.consume_at_wall(unit_deps, Vector2(20.0, 0.0), "right", 20.0, 1.0).is_empty(), "H1 no owner armed for the right side: nothing consumed")
	_expect(bool(_viper_lane(unit_runtime).is_pending()) and bool(_dalji_lane(unit_dalji).is_pending()), "H1 an unmatched side leaves every lane pending (the caller decides to fold)")
	var unit_result := BallWallBankShotLane.consume_at_wall(unit_deps, Vector2(-20.0, 0.0), "left", 20.0, 1.0)
	_expect(bool(unit_result.get("dalji_vision_wall_rebound_boosted", false)) and not bool(unit_result.get("viper_blade_wall_rebound_boosted", false)), "H1 the first armed owner in key order consumes")
	_expect(not bool(_viper_lane(unit_runtime).is_pending()) and not bool(_dalji_lane(unit_dalji).is_pending()), "H1 every other owner is folded after the consume")
	_expect_close(float(_viper_lane(unit_runtime).get_snapshot().get("boss_guard_restore_effective_speed", -1.0)), 0.0, "H1 the folded owner stores no restore speed")


# ---------------------------------------------------------------- L8 skill orbs
func _test_skill_orbs_fold() -> void:
	for dark: bool in [false, true]:
		var label := "L8 %s blade left edge into the skill orbs" % ("dark" if dark else "air")
		seed(777)
		var leg: Dictionary = _fire_blade_and_hit(dark, Vector2(-14.0, -4.0), 0, -1.0, W)
		var runtime: Object = leg.runtime
		var lane := _viper_lane(runtime)
		var ball := _make_ball()
		_attach(ball, "viper_skill_runtime", runtime)
		_check_orb_fold(label, _trace(ball, [lane], leg.ball_pos, leg.launch_vel, 150), "skill_orb_")
	seed(777)
	var dalji := _new_dalji(1.0, Vector2.INF)
	var direction: Vector2 = _dalji_lane(dalji).arm("left", 18.0, 12.0, 0.5, Vector2(300.0, 600.0), W)
	var dball := _make_ball("smasher")
	_attach(dball, "dalji_vision_chosik_state", dalji)
	_check_orb_fold("L8 Dalji left-armed into the skill orbs", _trace(dball, [_dalji_lane(dalji)], Vector2(300.0, 600.0), direction * 18.0, 150), "skill_orb_")


func _check_orb_fold(label: String, rows: Array, id_prefix: String) -> void:
	var first := -1
	for index in range(rows.size()):
		if str(rows[index].event) == "hud_obstacle" and str(rows[index].id).begins_with(id_prefix):
			first = index
			break
	_expect(first >= 0, "%s reaches an %s obstacle (%d rows)" % [label, id_prefix, rows.size()])
	if first < 0:
		return
	_expect(bool(rows[first].pending_before), "%s precondition: the lane is pending when it meets the orb" % label)
	_expect(not bool(rows[first].pending_after), "%s the orb contact folds the pending bank shot" % label)
	var while_pending := 0
	for index in range(first, rows.size()):
		if str(rows[index].event) == "hud_obstacle" and bool(rows[index].pending_before):
			while_pending += 1
	_expect(while_pending == 1, "%s at most one HUD contact while pending (%d)" % [label, while_pending])
	# 눌림(dwell) 방출 뒤 첫 자유 프레임은 방출 속도 방향 그대로다(커브가 공을 구슬로 되돌리지 않는다).
	var released := -1
	for index in range(first + 1, rows.size()):
		if bool(rows[index - 1].skip) and not bool(rows[index].skip):
			released = index
			break
	if released >= 0 and released + 1 < rows.size() and str(rows[released + 1].event) in ["none", ""]:
		var turn := rad_to_deg(absf(Vector2(rows[released].vel).angle_to(rows[released + 1].vel)))
		_expect(turn <= 0.5, "%s the first free tick after the release keeps the release direction (turn %.2f)" % [label, turn])
	_expect(_boosted_walls_from(rows, first + 1) == 0, "%s no wall boost after the orb took the ball" % label)


# ---------------------------------------------------------------- L9 player big orbs
func _test_player_big_orbs_fold() -> void:
	for spec: Array in [
		["L9 direct right arm into player_dash", "right", Vector2(1100.0, 680.0), 30.0, "player_dash"],
		["L9 direct left arm into player_gauge", "left", Vector2(240.0, 720.0), 25.0, "player_gauge"],
	]:
		seed(777)
		var runtime: Object = ViperSkillRuntime.new()
		var lane := _viper_lane(runtime)
		var side_sign := 1.0 if str(spec[1]) == "right" else -1.0
		var speed := float(spec[3])
		var direction: Vector2 = lane.arm(str(spec[1]), speed, speed / 2.0, 0.5, spec[2], W, -1.0, Vector2(side_sign, -0.25).normalized(), 1.0, 1.3)
		var ball := _make_ball()
		_attach(ball, "viper_skill_runtime", runtime)
		var rows := _trace(ball, [lane], spec[2], direction * speed, 130)
		_check_orb_fold(str(spec[0]), rows, str(spec[4]))
		if str(spec[4]) == "player_gauge":
			_expect(_first_index(rows, "boss_scored") < 0, "L9 the gauge-orb updraft is not recaptured into a lost point")
	for dark: bool in [false, true]:
		seed(777)
		var leg: Dictionary = _fire_blade_and_hit(dark, Vector2(14.0, -4.0), 0, 1.0, W)
		var real_runtime: Object = leg.runtime
		var real_ball := _make_ball()
		_attach(real_ball, "viper_skill_runtime", real_runtime)
		_check_orb_fold("L9 %s blade right edge into player_dash" % ("dark" if dark else "air"), _trace(real_ball, [_viper_lane(real_runtime)], leg.ball_pos, leg.launch_vel, 90), "player_dash")


# ---------------------------------------------------------------- L10 boss side: Dalji folds, Viper pierces
func _test_boss_side_dalji_folds_and_viper_pierces() -> void:
	seed(777)
	var dalji := _new_dalji(1.0, Vector2(200.0, 70.0))
	var ball := _make_ball("smasher")
	_attach(ball, "dalji_vision_chosik_state", dalji)
	_check_orb_fold("L10 Dalji right-armed into boss_orb", _trace(ball, [_dalji_lane(dalji)], Vector2(200.0, 100.0), Vector2(0.0, -8.0), 140), "boss_orb")
	# Viper pierce control: the blade ball passes through the boss side untouched (no event, no fold needed).
	seed(777)
	var leg: Dictionary = _fire_blade_and_hit(true, Vector2(14.0, -4.0), 40, 1.0, W)
	var runtime: Object = leg.runtime
	_expect(bool(runtime.is_blade_hud_pierce_armed()) == bool(runtime.is_blade_wall_bank_shot_pending()), "L10 the Viper pierce is armed whenever its bank shot is pending")
	var vball := _make_ball()
	_attach(vball, "viper_skill_runtime", runtime)
	var rows := _trace(vball, [_viper_lane(runtime)], leg.ball_pos, leg.launch_vel, 60)
	var boss_side_contacts := 0
	for row: Dictionary in rows:
		if str(row.event) == "hud_obstacle" and HudDwell.is_boss_side(str(row.id)):
			boss_side_contacts += 1
	_expect(boss_side_contacts == 0, "L10 the pierced Viper ball never touches a boss-side obstacle (%d)" % boss_side_contacts)


# ---------------------------------------------------------------- L12 paddles fold Dalji (guard and re-hit)
func _test_paddle_rehit_folds_dalji() -> void:
	seed(777)
	var dalji := _new_dalji(1.0, Vector2(100.0, 400.0))
	var lane := _dalji_lane(dalji)
	var ball := _make_ball("smasher")
	_attach(ball, "dalji_vision_chosik_state", dalji)
	var rows := _trace(ball, [lane], Vector2(100.0, 430.0), Vector2(0.0, -12.0), 140)
	var guard := _first_index(rows, "boss_paddle")
	_expect(guard >= 0, "L12 the Dalji ball reaches the boss paddle (%d rows)" % rows.size())
	if guard >= 0:
		_expect(bool(rows[guard].pending_before), "L12 precondition: the lane is pending when the boss guards")
		_expect(not bool(rows[guard].pending_after), "L12 a boss guard before the wall folds Dalji's pending curve")
		# 연환팽이는 접힐 때 타격 전 속도(팽이 +50% 이전 12)를 복원으로 넘기고, 바로 이 가드가 그것을 소비한다(접기가 복원보다
		# 먼저 돈다). 순서가 거꾸로면 가드 프레임 뒤에 넘긴 복원 12 가 남는다. 실제 속력은 랠리 최저 속도 하한이 다시 올린다.
		var restore_after_guard := float((rows[guard].lanes_after as Array)[0].get("boss_guard_restore_effective_speed", -1.0))
		_expect_close(restore_after_guard, 0.0, "L12 the folding boss guard consumes the handed-over pre-top restore on the same frame", 0.001)
		# 가드 뒤 다음 패들 접촉 전까지(= 가드가 준 반사로 날아가는 동안) boss_orb 에 끌려가지 않는다.
		var boss_orb_after := 0
		for index in range(guard + 1, rows.size()):
			if str(rows[index].event) in ["player_paddle", "boss_paddle"]:
				break
			if str(rows[index].event) == "hud_obstacle" and str(rows[index].id) == "boss_orb":
				boss_orb_after += 1
		_expect(boss_orb_after == 0, "L12 the guarded return is not steered into boss_orb (%d contacts)" % boss_orb_after)
		var pending_after_guard := false
		for index in range(guard, rows.size()):
			pending_after_guard = pending_after_guard or bool(rows[index].pending_after)
		_expect(not pending_after_guard, "L12 nothing re-arms the folded lane after the guard")
		if guard + 1 < rows.size() and str(rows[guard + 1].event) in ["none", ""]:
			var turn := rad_to_deg(absf(Vector2(rows[guard].vel).angle_to(rows[guard + 1].vel)))
			_expect(turn <= 0.5, "L12 the tick after the guard keeps the guard's direction (turn %.2f)" % turn)
	# 플레이어 재타격: 무장된 연환팽이 공을 플레이어 패들로 떨어뜨린다.
	var rehit_dalji := _new_dalji(1.0, Vector2.INF)
	var rehit_lane := _dalji_lane(rehit_dalji)
	var rehit_ball := _make_ball("smasher")
	_attach(rehit_ball, "dalji_vision_chosik_state", rehit_dalji)
	var player_pos: Vector2 = rehit_ball.context.player_pos
	var drop_start := Vector2(player_pos.x + 30.0, player_pos.y - 60.0)
	# 먼저 파고드는 커브(+1)로 무장하고 그 발사 방향 그대로 떨어뜨린다(백스톱이 첫 틱에 접지 않게).
	var rehit_dir: Vector2 = rehit_lane.arm("right", 10.0, 8.0, 0.5, drop_start, W, 1.0)
	var rehit_rows := _trace(rehit_ball, [rehit_lane], drop_start, rehit_dir * 10.0, 20)
	var paddle := _first_index(rehit_rows, "player_paddle")
	_expect(paddle >= 0, "L12 the armed Dalji ball reaches the player paddle")
	if paddle >= 0:
		_expect(bool(rehit_rows[paddle].pending_before) and not bool(rehit_rows[paddle].pending_after), "L12 a player re-hit folds Dalji's pending curve")
		if paddle + 1 < rehit_rows.size():
			var rehit_turn := rad_to_deg(absf(Vector2(rehit_rows[paddle].vel).angle_to(rehit_rows[paddle + 1].vel)))
			_expect(rehit_turn <= 0.5, "L12 the tick after the re-hit keeps the paddle's reflection (turn %.2f)" % rehit_turn)


# ---------------------------------------------------------------- generic: in-step event and post-step collision
func _test_in_step_event_and_post_step_collision_fold() -> void:
	# 스텝 뒤 충돌: 세린 레인을 오른쪽 벽으로 직접 무장하고 x=1000 세로면에 맞힌다.
	for spec: Array in [
		["G1 post-step face from (700,420) v22", Vector2(700.0, 420.0), 22.0],
		["G2 post-step face from (820,300) v18", Vector2(820.0, 300.0), 18.0],
	]:
		var runtime: Object = ViperSkillRuntime.new()
		var lane := _viper_lane(runtime)
		var speed := float(spec[2])
		var direction: Vector2 = lane.arm("right", speed, speed / 2.0, 0.5, spec[1], W, -1.0, Vector2(1.0, -0.25).normalized(), 1.0, 1.3)
		var ball := _make_ball()
		_attach(ball, "viper_skill_runtime", runtime)
		var face := FakeFaceReflector.new()
		ball.deps["stage_background"] = face
		var rows := _trace(ball, [lane], spec[1], direction * speed, 90)
		_expect(face.hits == 1, "%s one face contact, not a recapture loop (%d)" % [str(spec[0]), face.hits])
		# 반사된 바로 그 프레임에 접혀야 한다(다음 틱 백스톱이 아니라 스텝 뒤 충돌 경로가 접는다).
		var hit_frame := -1
		for index in range(rows.size()):
			if str(rows[index].event) != "wall" and Vector2(rows[index].vel_before).x > 0.0 and Vector2(rows[index].vel).x < 0.0:
				hit_frame = index
				break
		_expect(hit_frame >= 0 and bool(rows[hit_frame].pending_before) and not bool(rows[hit_frame].pending_after), "%s the face reflection folds the pending curve on its own frame (%s)" % [str(spec[0]), _row_label(rows, hit_frame)])
		_expect(_boosted_walls_from(rows, 0) == 0, "%s no wall boost after another collider took the ball" % str(spec[0]))
	# 스텝 안 이벤트: 금강결계(바닥 방벽)가 먼저 파고드는 커브의 공을 위로 반사한다.
	var barrier_runtime: Object = ViperSkillRuntime.new()
	var barrier_lane := _viper_lane(barrier_runtime)
	var barrier_dir: Vector2 = barrier_lane.arm("right", 16.0, 8.0, 0.5, Vector2(400.0, 420.0), W, 1.0, Vector2.ZERO, 1.0, 1.3)
	var barrier_ball := _make_ball()
	_attach(barrier_ball, "viper_skill_runtime", barrier_runtime)
	barrier_ball.deps["active_item_runtime"] = FakeHolyBarrierItems.new()
	var barrier_rows := _trace(barrier_ball, [barrier_lane], Vector2(400.0, 420.0), barrier_dir * 16.0, 60)
	var first_barrier := _first_index(barrier_rows, "holy_barrier")
	_expect(first_barrier >= 0, "G3 the diving curve meets the floor barrier (%d rows)" % barrier_rows.size())
	if first_barrier >= 0:
		_expect(bool(barrier_rows[first_barrier].pending_before) and not bool(barrier_rows[first_barrier].pending_after), "G3 the in-step barrier reflection folds the pending curve")
		_expect(_count_from(barrier_rows, first_barrier + 1, "holy_barrier") == 0, "G3 the reflected ball is not pulled back into the barrier")


# ---------------------------------------------------------------- grazing contacts (< 25 deg): explicit folds are physically needed
func _test_grazing_contacts_need_explicit_folds() -> void:
	# 강도 0(기준 방향 고정) 레인: 백스톱이 못 잡는 얕은 반사(약 14~23°) 뒤에 대기가 남으면 다음 틱이 기준 방향으로 되돌려
	# 같은 면에 계속 부딪힌다. 명시 접기가 있으면 한 번만 닿는다.
	# G1b 스텝 뒤 충돌: x=1000 세로면을 거의 수직으로 오르는 공이 스친다(반사 회전 약 23°).
	var face_runtime: Object = ViperSkillRuntime.new()
	var face_lane := _viper_lane(face_runtime)
	var face_dir := Vector2(0.2, -1.0).normalized()
	var face_start := Vector2(1000.0 - 14.3 - 4.0, 600.0)
	face_lane.arm("right", 18.0, 9.0, 0.5, face_start, W, 0.0, face_dir, 0.0, BallWallBankShotLane.WALL_REBOUND_SPEED_MULT)
	var face_ball := _make_ball()
	_attach(face_ball, "viper_skill_runtime", face_runtime)
	var face := FakeFaceReflector.new()
	face_ball.deps["stage_background"] = face
	_trace(face_ball, [face_lane], face_start, face_dir * 18.0, 20)
	_expect(face.hits == 1, "G1b a grazing post-step reflection (about 23 degrees) is not recaptured (%d face contacts)" % face.hits)
	_expect(not bool(face_lane.is_pending()), "G1b the grazing post-step reflection folds the lane")
	# G3b 스텝 안 이벤트: 얕게(약 7°) 내려오는 공이 금강결계를 스친다(반사 회전 약 14°).
	var barrier_runtime: Object = ViperSkillRuntime.new()
	var barrier_lane := _viper_lane(barrier_runtime)
	var barrier_dir := Vector2(1.0, 0.12).normalized()
	var barrier := FakeHolyBarrierItems.new()
	var barrier_start := Vector2(300.0, barrier.barrier_y - 14.3 - 3.0)
	barrier_lane.arm("right", 16.0, 8.0, 0.5, barrier_start, W, 0.0, barrier_dir, 0.0, BallWallBankShotLane.WALL_REBOUND_SPEED_MULT)
	var barrier_ball := _make_ball()
	_attach(barrier_ball, "viper_skill_runtime", barrier_runtime)
	barrier_ball.deps["active_item_runtime"] = barrier
	var barrier_rows := _trace(barrier_ball, [barrier_lane], barrier_start, barrier_dir * 16.0, 20)
	var first_barrier := _first_index(barrier_rows, "holy_barrier")
	_expect(first_barrier >= 0 and bool(barrier_rows[first_barrier].pending_before), "G3b fixture: the pending ball grazes the floor barrier (%s)" % _row_label(barrier_rows, first_barrier))
	var barrier_contacts := _count_from(barrier_rows, 0, "holy_barrier")
	_expect(barrier_contacts == 1, "G3b a grazing in-step reflection (about 14 degrees) is not recaptured (%d contacts)" % barrier_contacts)
	# L7b HUD 트레이 윗면, 반대쪽(왼쪽) 무장: 얕게 내려오며 백월·트레이 위를 왼쪽으로 천천히 스친다.
	var tray_runtime: Object = ViperSkillRuntime.new()
	var tray_lane := _viper_lane(tray_runtime)
	var tray_ball := _make_ball()
	_attach(tray_ball, "viper_skill_runtime", tray_runtime)
	var tray := HudDwell.item_tray_union_rect(tray_ball.context.hud_obstacles)
	var tray_dir := Vector2(-1.0, 0.12).normalized()
	var tray_start := Vector2(1318.0, tray.position.y - 14.3 - 0.5)
	tray_lane.arm("left", 8.0, 4.0, 0.5, tray_start, W, 0.0, tray_dir, 0.0, BallWallBankShotLane.WALL_REBOUND_SPEED_MULT)
	var tray_rows := _trace(tray_ball, [tray_lane], tray_start, tray_dir * 8.0, 24)
	var first_tray := _first_index(tray_rows, "hud_obstacle", Callable(self, "_is_tray"))
	_expect(first_tray >= 0 and bool(tray_rows[first_tray].pending_before), "L7b fixture: the left-armed ball grazes the tray top (%s)" % _row_label(tray_rows, first_tray))
	var tray_contacts := _count_from(tray_rows, 0, "hud_obstacle", Callable(self, "_is_tray"))
	_expect(tray_contacts == 1, "L7b a grazing tray-top contact with an opposite-side lane is not rolled along the tray (%d contacts)" % tray_contacts)
	# G4 속력만 바꾸는 처리는 대기를 접지 않는다(방향 불변). 760 전장, 오른쪽 벽까지 가서 1회 가속.
	var damp_runtime: Object = ViperSkillRuntime.new()
	var damp_lane := _viper_lane(damp_runtime)
	var damp_dir: Vector2 = damp_lane.arm("right", 20.0, 10.0, 0.5, Vector2(300.0, 420.0), FIELD_WIDTH, -1.0, Vector2(1.0, -0.25).normalized(), 1.0, BallWallBankShotLane.WALL_REBOUND_SPEED_MULT)
	var damp_ball := _make_ball("viper", FIELD_WIDTH)
	_attach(damp_ball, "viper_skill_runtime", damp_runtime)
	var damper := FakeSpeedDamper.new()
	damp_ball.deps["stage_background"] = damper
	var damp_rows := _trace(damp_ball, [damp_lane], Vector2(300.0, 420.0), damp_dir * 20.0, 60)
	_expect(damp_rows.size() > 3 and bool(damp_rows[2].pending_after) and Vector2(damp_rows[2].vel).length() < Vector2(damp_rows[1].vel).length() - 1.0, "G4 a speed-only post-step change keeps the lane pending")
	var damp_wall := _first_index(damp_rows, "wall")
	_expect(damp_wall >= 0 and _boosted_walls_from(damp_rows, damp_wall) == 1, "G4 the damped ball still pays its one wall boost (%s)" % _row_label(damp_rows, damp_wall))


# ---------------------------------------------------------------- sand banks (weather): side walls pay, floor folds
func _test_sand_banks_pay_at_side_walls_and_fold_elsewhere() -> void:
	# S1 오른쪽 벽 모래 둑 = 오른쪽 벽: 무장된 뱅크샷이 모래에서 1회 벽 가속으로 소비된다(760 전장, HUD 장애물 없음).
	var runtime: Object = ViperSkillRuntime.new()
	var lane := _viper_lane(runtime)
	var start := Vector2(300.0, 420.0)
	var direction: Vector2 = lane.arm("right", 20.0, 10.0, 0.5, start, FIELD_WIDTH, -1.0, Vector2(1.0, -0.25).normalized(), 1.0, BallWallBankShotLane.WALL_REBOUND_SPEED_MULT)
	var ball := _make_ball("viper", FIELD_WIDTH)
	_attach(ball, "viper_skill_runtime", runtime)
	ball.deps["weather_event_state"] = FakeSandBank.new()
	var rows := _trace(ball, [lane], start, direction * 20.0, 60)
	var first := _first_index(rows, "sand_terrain")
	_expect(first >= 0 and bool(rows[first].pending_before), "S1 fixture: the pending ball meets the right-wall sand bank (%s)" % _row_label(rows, first))
	if first >= 0:
		var armed: Dictionary = (rows[first].lanes_before as Array)[0]
		_expect(not bool(rows[first].pending_after), "S1 the side sand bank consumes the bank shot like its wall")
		_expect_close(Vector2(rows[first].vel).length(), Vector2(rows[first].vel_before).length() * float(armed.wall_rebound_mult), "S1 the sand bank pays exactly one wall boost", 0.05)
		_expect(Vector2(rows[first].vel).normalized().dot(Vector2(-1.0, -float(armed.pending_wall_upward_ratio)).normalized()) > 0.9999, "S1 the sand bank sends the ball along the lane wall exit (%s)" % str(rows[first].vel))
		_expect(_boosted_walls_from(rows, first + 1) == 0, "S1 no second boost later")
	# S2 바닥 모래(벽 아님): 먼저 파고드는 커브의 공이 바닥 모래에 반사되면 대기만 접는다(가속 없음).
	var floor_runtime: Object = ViperSkillRuntime.new()
	var floor_lane := _viper_lane(floor_runtime)
	var floor_start := Vector2(120.0, 560.0)
	var floor_dir: Vector2 = floor_lane.arm("right", 16.0, 8.0, 0.5, floor_start, FIELD_WIDTH, 1.0, Vector2.ZERO, 1.0, BallWallBankShotLane.WALL_REBOUND_SPEED_MULT)
	var floor_ball := _make_ball("viper", FIELD_WIDTH)
	_attach(floor_ball, "viper_skill_runtime", floor_runtime)
	var floor_sand := FakeSandBank.new()
	floor_sand.side = "bottom"
	floor_ball.deps["weather_event_state"] = floor_sand
	var floor_rows := _trace(floor_ball, [floor_lane], floor_start, floor_dir * 16.0, 30)
	var floor_first := _first_index(floor_rows, "sand_terrain")
	_expect(floor_first >= 0 and bool(floor_rows[floor_first].pending_before), "S2 fixture: the diving ball meets the floor sand (%s)" % _row_label(floor_rows, floor_first))
	if floor_first >= 0:
		_expect(not bool(floor_rows[floor_first].pending_after), "S2 floor sand folds the pending bank shot")
		_expect(Vector2(floor_rows[floor_first].vel).length() <= Vector2(floor_rows[floor_first].vel_before).length() + 0.01, "S2 floor sand pays no wall boost")
		_expect(_count_from(floor_rows, floor_first + 1, "sand_terrain") == 0, "S2 the reflected ball is not pulled back into the floor sand")


# ---------------------------------------------------------------- newest arm owns the ball
func _test_newest_arm_owns_the_ball() -> void:
	# N1 세린 검기로 무장한 공이 연환팽이 팽이에 맞으면 팽이가 새 뱅크샷을 무장하고 검기 대기는 같은 프레임에 접힌다.
	var probe_leg: Dictionary = _fire_blade_and_hit(false, Vector2(14.0, -4.0), 16, 1.0, W)
	var probe_ball := _make_ball()
	_attach(probe_ball, "viper_skill_runtime", probe_leg.runtime)
	var probe_rows := _trace(probe_ball, [_viper_lane(probe_leg.runtime)], probe_leg.ball_pos, probe_leg.launch_vel, 6)
	var top_at: Vector2 = probe_rows[4].pos if probe_rows.size() > 4 else Vector2(W * 0.5, 300.0)
	var leg: Dictionary = _fire_blade_and_hit(false, Vector2(14.0, -4.0), 16, 1.0, W)
	var runtime: Object = leg.runtime
	var dalji := _new_dalji(0.0, top_at)
	var ball := _make_ball()
	_attach(ball, "viper_skill_runtime", runtime)
	_attach(ball, "dalji_vision_chosik_state", dalji)
	var lanes: Array = [_viper_lane(runtime), _dalji_lane(dalji)]
	var rows := _trace(ball, lanes, leg.ball_pos, leg.launch_vel, 20)
	var arm_frame := -1
	for index in range(rows.size()):
		if str((rows[index].lanes_after as Array)[1].get("pending_wall_boost_side", "")) != "":
			arm_frame = index
			break
	_expect(arm_frame >= 0, "N1 fixture: the blade-launched ball strikes the Linked Tops top")
	if arm_frame >= 0:
		_expect(str((rows[arm_frame].lanes_before as Array)[0].get("pending_wall_boost_side", "")) == "right", "N1 precondition: the blade bank shot is pending when the top strikes")
		_expect(str((rows[arm_frame].lanes_after as Array)[0].get("pending_wall_boost_side", "")) == "", "N1 the newer top strike folds the blade bank shot on the same frame")
		_expect(str((rows[arm_frame].lanes_after as Array)[1].get("pending_wall_boost_side", "")) == "left", "N1 the top owns the ball with its own left-wall bank shot")
	# N2 연환팽이 대기 중인 공을 세린 검기 가장자리가 치면 검기가 새로 무장하고 연환팽이 대기는 접힌다(복원은 넘긴다).
	var dalji2 := _new_dalji(1.0, Vector2.INF)
	_dalji_lane(dalji2).arm("right", 15.0, 10.0, 0.5, Vector2(600.0, 500.0), W)
	var hit: Dictionary = _fire_blade_and_hit(false, Vector2(14.0, -4.0), 0, 1.0, W, {"dalji_vision_chosik_state": dalji2})
	var hit_runtime: Object = hit.runtime
	_expect(bool(hit_runtime.is_blade_wall_bank_shot_pending()), "N2 the edge blade hit arms its own bank shot")
	_expect(not bool(_dalji_lane(dalji2).is_pending()), "N2 the newer blade hit folds the pending Linked Tops curve")
	_expect_close(float(_dalji_lane(dalji2).get_snapshot().get("boss_guard_restore_effective_speed", 0.0)), 10.0, "N2 the folded Linked Tops lane hands its pre-top speed to the next boss guard", 0.01)
	# N3 가장자리 타격으로 대기 중인 공을 다른 검기(후속·분신)가 중앙으로 치면 직선 발사가 소유하고 이전 대기는 접힌다.
	var edge: Dictionary = _fire_blade_and_hit(false, Vector2(14.0, -4.0), 0, 1.0, W)
	var edge_runtime: Object = edge.runtime
	_expect(bool(edge_runtime.is_blade_wall_bank_shot_pending()), "N3 precondition: the edge hit left the bank shot pending")
	var centre_pos: Vector2 = Vector2(edge.ball_pos) + Vector2(0.0, -40.0)
	var incoming: Vector2 = edge.launch_vel
	var centre_scene := {"ball_pos": centre_pos, "ball_vel": incoming, "player_collision_cooldown": 0.0, "ball_impact_boost": 1.0}
	var hit_context: Dictionary = (edge.config as Dictionary).duplicate(true)
	hit_context.merge(centre_scene, true)
	hit_context["blade_hit_center_x"] = centre_pos.x
	hit_context["blade_hit_half_width"] = 175.0
	var centre_hit: Dictionary = edge_runtime._apply_blade_hit(centre_scene, hit_context, edge.deps, false, false, false, false, 1.0)
	_expect(not bool(edge_runtime.is_blade_wall_bank_shot_pending()), "N3 a centre follow-up hit folds the earlier pending bank shot")
	var straight: Vector2 = ViperSkillGeometry.blade_hit_velocity(incoming, 1.0, AIR_CAP, 0, false, 1.0, 2.1, 2.4)
	_expect(_same_vector2(_get_vector2(centre_hit, "ball_vel", Vector2.ZERO).normalized(), straight.normalized(), 0.001), "N3 the centre follow-up launches straight (%s vs %s)" % [str(centre_hit.get("ball_vel", Vector2.ZERO)), str(straight)])


# ---------------------------------------------------------------- player bounces committed outside _process_paddle
func _test_shared_player_bounce_folds_dalji() -> void:
	# 혼돈창·홍련 가드·신경타격 방출은 _process_paddle 을 거치지 않고 패들 반사 컨트롤러를 직접 부른다. 그 공유 경로
	# (post-hit 핸들러)가 연환팽이 대기도 접어야 한다.
	var dalji := _new_dalji(1.0, Vector2.INF)
	var lane := _dalji_lane(dalji)
	var ball := _make_ball("smasher")
	_attach(ball, "dalji_vision_chosik_state", dalji)
	var player_pos: Vector2 = ball.context.player_pos
	var paddle_size: Vector2 = ball.context.get("player_paddle_size", Vector2(155.0, 50.0))
	var contact := Vector2(player_pos.x + paddle_size.x * 0.5, player_pos.y - 14.3)
	lane.arm("right", 10.0, 8.0, 0.5, contact, W, 1.0)
	var bounce_context: Dictionary = ball.context.duplicate()
	bounce_context["ball_pos"] = contact
	bounce_context["ball_vel"] = Vector2(0.0, 10.0)
	var controller: Object = ball.deps["paddle_bounce_controller"]
	var result: Dictionary = controller.bounce(player_pos.x, paddle_size.x, true, bounce_context, ball.deps, {})
	_expect(not result.is_empty(), "P2 fixture: the shared player bounce commits")
	_expect(not bool(lane.is_pending()), "P2 a player bounce through the shared bounce controller folds the Linked Tops curve")


# ---------------------------------------------------------------- orb recoil launch (HUD launch outside _process_hud_obstacle)
func _test_orb_recoil_launch_folds() -> void:
	# 활주구슬~오른쪽 벽 주머니에서 떨어지는 공 + 활주 대시 접촉 → 접촉 틱에 위로 발사된다. 레인은 떨어지는 방향 그대로
	# (강도 0) 대기로 두어, 발사 전까지는 커브가 공을 바꾸지 않게 한다.
	var runtime: Object = ViperSkillRuntime.new()
	var lane := _viper_lane(runtime)
	var start := Vector2(1316.0, 660.0)
	var falling := Vector2(2.0, 6.0)
	lane.arm("right", falling.length(), falling.length(), 0.5, start, W, 0.0, falling.normalized(), 0.0, BallWallBankShotLane.WALL_REBOUND_SPEED_MULT)
	var ball := _make_ball()
	_attach(ball, "viper_skill_runtime", runtime)
	ball.hits.register_paddle_hit("player_dash", "dash", -1, 1000)
	var rows := _trace(ball, [lane], start, falling, 8)
	_expect(rows.size() >= 2 and Vector2(rows[0].vel).y < 0.0, "R1 fixture: the dash recoil launches the pocket ball upward (%s)" % _row_label(rows, 0))
	if rows.size() >= 2:
		_expect(bool(rows[0].pending_before) and not bool(rows[0].pending_after), "R1 the recoil launch folds the pending curve on the launch tick")
		var turn := rad_to_deg(absf(Vector2(rows[0].vel).angle_to(rows[1].vel)))
		_expect(turn <= 0.5, "R1 the next tick keeps the recoil launch direction (turn %.2f)" % turn)


# ---------------------------------------------------------------- production tick (72 Hz)
func _test_production_tick_rate() -> void:
	var delta := 1.0 / 72.0
	var leg: Dictionary = _fire_blade_and_hit(false, Vector2(14.0, -4.0), 16, 1.0, W)
	var runtime: Object = leg.runtime
	var ball := _make_ball()
	_attach(ball, "viper_skill_runtime", runtime)
	var rows := _trace(ball, [_viper_lane(runtime)], leg.ball_pos, leg.launch_vel, 84, true, delta)
	var first := _first_index(rows, "hud_obstacle", Callable(self, "_is_tray"))
	_expect(first >= 0 and bool(rows[first].pending_before) and not bool(rows[first].pending_after), "T72 the tray consumes the bank shot at the 72 Hz tick (%s)" % _row_label(rows, first))
	_expect(first >= 0 and _count_from(rows, first + 1, "hud_obstacle", Callable(self, "_is_tray")) == 0, "T72 no tray recapture at 72 Hz")
	if first >= 0:
		var armed72: Dictionary = (rows[first].lanes_before as Array)[0]
		_expect_close(Vector2(rows[first].vel).length(), Vector2(rows[first].vel_before).length() * float(armed72.wall_rebound_mult), "T72 the tray pays exactly one wall boost at 72 Hz (a plain fold would not)", 0.05)
	seed(777)
	var orb_leg: Dictionary = _fire_blade_and_hit(false, Vector2(-14.0, -4.0), 0, -1.0, W)
	var orb_runtime: Object = orb_leg.runtime
	var orb_ball := _make_ball()
	_attach(orb_ball, "viper_skill_runtime", orb_runtime)
	_check_orb_fold("T72 air blade into the skill orbs", _trace(orb_ball, [_viper_lane(orb_runtime)], orb_leg.ball_pos, orb_leg.launch_vel, 180, true, delta), "skill_orb_")


# ---------------------------------------------------------------- backstop
func _test_backstop_folds_large_foreign_turn_only() -> void:
	# 큰 꺾임(40°) 한 번: 다음 커브 틱이 대기를 접고 꺾인 속도를 그대로 둔다.
	var runtime: Object = ViperSkillRuntime.new()
	var lane := _viper_lane(runtime)
	var direction: Vector2 = lane.arm("right", 18.0, 9.0, 0.5, Vector2(500.0, 450.0), W, -1.0, Vector2(1.0, -0.25).normalized(), 1.0, 1.3)
	var ball := _make_ball()
	_attach(ball, "viper_skill_runtime", runtime)
	var weather := FakeTurnWeather.new()
	weather.turn_at_call = 3
	weather.turn_deg = -40.0
	ball.deps["weather_event_state"] = weather
	var rows := _trace(ball, [lane], Vector2(500.0, 450.0), direction * 18.0, 12)
	_expect(rows.size() >= 6 and bool(rows[3].pending_after), "B1 precondition: still pending on the turn frame (the fold happens on the next curve tick)")
	_expect(rows.size() >= 6 and not bool(rows[4].pending_after), "B1 a 40 degree foreign turn folds the pending curve on the next tick")
	if rows.size() >= 6:
		var kept := rad_to_deg(absf(Vector2(rows[3].vel).angle_to(rows[4].vel)))
		_expect(kept <= 0.5, "B1 the fold leaves the foreign velocity untouched (turn %.2f)" % kept)
	# 연속 힘(프레임당 3°): 접지 않고 벽까지 가서 1회 가속을 받는다(HUD 장애물이 없는 760 전장).
	var steady_runtime: Object = ViperSkillRuntime.new()
	var steady_lane := _viper_lane(steady_runtime)
	var steady_dir: Vector2 = steady_lane.arm("right", 22.0, 11.0, 0.5, Vector2(400.0, 450.0), FIELD_WIDTH, -1.0, Vector2(1.0, -0.25).normalized(), 1.0, 1.3)
	var steady_ball := _make_ball("viper", FIELD_WIDTH)
	_attach(steady_ball, "viper_skill_runtime", steady_runtime)
	var drift := FakeTurnWeather.new()
	drift.per_frame_deg = 3.0
	steady_ball.deps["weather_event_state"] = drift
	var steady_rows := _trace(steady_ball, [steady_lane], Vector2(400.0, 450.0), steady_dir * 22.0, 60)
	var wall := _first_index(steady_rows, "wall")
	_expect(wall >= 0 and str(steady_rows[wall].side) == "right", "B2 a steady 3 degree drift keeps the lane until its wall (%s)" % _row_label(steady_rows, wall))
	if wall >= 0:
		_expect(bool(steady_rows[wall].pending_before) and _boosted_walls_from(steady_rows, wall) == 1, "B2 the drifting ball still pays its one wall boost")


# ---------------------------------------------------------------- L14 controls (no lane / unarmed / 760 wall path)
func _test_unarmed_and_wall_controls_unchanged() -> void:
	var ball := _make_ball()
	var runtime: Object = ViperSkillRuntime.new()
	_attach(ball, "viper_skill_runtime", runtime)
	var rows := _trace(ball, [_viper_lane(runtime)], Vector2(1100.0, 600.0), Vector2(18.0, 6.0), 40)
	var dash := _first_index(rows, "hud_obstacle")
	_expect(dash >= 0 and str(rows[dash].id) == "player_dash", "C1 no-lane ball meets player_dash (%s)" % _row_label(rows, dash))
	var tray_ball := _make_ball()
	var tray_runtime: Object = ViperSkillRuntime.new()
	_attach(tray_ball, "viper_skill_runtime", tray_runtime)
	var tray_rows := _trace(tray_ball, [_viper_lane(tray_runtime)], Vector2(1200.0, 380.0), Vector2(20.0, 5.0), 30)
	var slot := _first_index(tray_rows, "hud_obstacle")
	_expect(slot >= 0 and _is_tray(str(tray_rows[slot].id)), "C2 no-lane ball meets the tray (%s)" % _row_label(tray_rows, slot))
	if slot >= 0:
		_expect(_same_vector2(tray_rows[slot].vel, Vector2(-20.0, 5.0), 0.05), "C2 an unarmed slot contact stays a plain reflection (%s)" % str(tray_rows[slot].vel))
	var centre: Dictionary = _fire_blade_and_hit(false, Vector2(14.0, -4.0), 16, 0.0, W)
	var centre_runtime: Object = centre.runtime
	_expect(not bool(centre_runtime.is_blade_wall_bank_shot_pending()), "C3 a centre blade hit stays unarmed")
	var centre_ball := _make_ball()
	_attach(centre_ball, "viper_skill_runtime", centre_runtime)
	var centre_rows := _trace(centre_ball, [_viper_lane(centre_runtime)], centre.ball_pos, centre.launch_vel, 40)
	_expect(_boosted_walls_from(centre_rows, 0) == 0, "C3 an unarmed straight shot never gets a wall boost")
	# 760 벽 경로: 첫 벽 +30%, 다음 벽 일반 감쇠.
	var wall_leg: Dictionary = _fire_blade_and_hit(false, Vector2(-14.0, -4.0), 0, -1.0)
	var wall_runtime: Object = wall_leg.runtime
	var wall_ball := _make_ball("viper", FIELD_WIDTH)
	_attach(wall_ball, "viper_skill_runtime", wall_runtime)
	var wall_rows := _trace(wall_ball, [_viper_lane(wall_runtime)], wall_leg.ball_pos, wall_leg.launch_vel, 60)
	var first_wall := _first_index(wall_rows, "wall")
	_expect(first_wall >= 0 and str(wall_rows[first_wall].side) == "left", "C4 the 760 blade shot reaches the left wall")
	if first_wall >= 0:
		_expect_close(Vector2(wall_rows[first_wall].vel).length() / Vector2(wall_rows[first_wall].vel_before).length(), BallWallBankShotLane.WALL_REBOUND_SPEED_MULT, "C4 the first wall pays +30 percent", 0.01)
		_expect(_boosted_walls_from(wall_rows, first_wall + 1) == 0, "C4 later walls damp normally")

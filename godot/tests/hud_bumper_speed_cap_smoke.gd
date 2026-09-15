extends "res://tests/support/hud_bumper_test.gd"
const Processor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const Motion := preload("res://scripts/ball/ball_frame_motion_controller.gd")
const Dwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")

# 큰 구슬 3종: 접촉 프레임에 +30%(상한 안) 반사 속도를 확정하되 즉시 싣지 않고
# 8프레임 눌림(dwell)에 보관한다 — 접촉 프레임 공 속도 0·skip 소유, 방출 프레임에
# 접촉점·확정 속도·skip 해제. 전역 히트스톱은 더 이상 요청하지 않는다(dwell 이 대체).
# 초식구슬: 가속 없이 6px·6f 스프링 눌림(발사 방향은 skill_orb_spring_launch_smoke).
# 아이템·카드: 즉시 반사, 가속·눌림 없음.

func _init() -> void:
	for id in ["player_gauge", "player_dash", "boss_orb", "skill_orb_0", "item_slot_0", "boss_card_0"]:
		for speed in [20.0, 28.0]:
			var f := Fixture.new()
			f.context.max_ball_speed = 30.0
			var contact := Vector2(210, 650)
			var scene := {"ball_pos": contact, "ball_vel": Vector2(-speed, 0)}
			Processor.new()._process_hud_obstacle({"obstacle_id": id, "normal": Vector2.RIGHT}, scene, f.context, f.deps)
			var big: bool = Dwell.is_big_orb(id)
			var dwells: bool = Dwell.is_dwell_target(id)
			var total_frames: float = Dwell.DWELL_TOTAL_FRAMES if big else Dwell.SKILL_ORB_TOTAL_FRAMES
			var max_depth: float = Dwell.MAX_DEPTH_PX if big else Dwell.SKILL_ORB_MAX_DEPTH_PX
			var expected: float = minf(speed * 1.3, 30.0) if big else speed
			expect(f.round_state.get_hitstop_state().remaining_frames == 0.0, id + " no global hitstop")
			if dwells:
				expect(f.dwell.is_active(), id + " dwell begins")
				expect(scene.ball_vel == Vector2.ZERO and bool(scene.get("skip_ball_motion_step", false)), id + " contact frame: ball parked and skip owned")
				var exit_velocity: Vector2 = f.dwell.get_exit_velocity()
				expect(is_equal_approx(exit_velocity.length(), expected) and exit_velocity.x > 0, id + " exit speed/cap")
				# 8프레임 소유: 가라앉았다가(법선 반대 = 왼쪽) 접촉점으로 돌아온 뒤 방출.
				var motion := Motion.new()
				var deepest := 0.0
				var released_at := -1
				for frame in range(1, 10):
					motion.apply_hud_bumper_dwell(scene, 1.0, f.deps)
					var depth: float = contact.x - float(scene.ball_pos.x)
					deepest = maxf(deepest, depth)
					if not bool(scene.get("skip_ball_motion_step", true)) and released_at < 0:
						released_at = frame
				expect(released_at == int(total_frames), id + " released on frame %d (got %d)" % [int(total_frames), released_at])
				expect(is_equal_approx(deepest, max_depth), id + " sinks to max depth")
				expect(scene.ball_pos == contact, id + " release position is the contact point")
				expect(scene.ball_vel == exit_velocity, id + " release velocity is the stored exit velocity")
				expect(not f.dwell.is_active(), id + " dwell inactive after release")
			else:
				expect(not f.dwell.is_active(), id + " no dwell for small obstacles")
				expect(is_equal_approx(scene.ball_vel.length(), expected) and scene.ball_vel.x > 0, id + " instant reflect")
				expect(not bool(scene.get("skip_ball_motion_step", false)), id + " small obstacle keeps motion")
			print("PW3_SPEED ", id, " ", speed, " -> ", expected, " dwell=", ("%df" % int(total_frames)) if dwells else "none")
	finish("hud_bumper_speed_cap_smoke")

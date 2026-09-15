extends "res://tests/support/hud_bumper_test.gd"
const Processor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const Flow := preload("res://scripts/core/battle_frame_flow_controller.gd")

func _init() -> void:
	for id in ["player_gauge", "player_dash", "boss_orb", "skill_orb_0", "item_slot_0", "boss_card_0"]:
		for speed in [20.0, 28.0]:
			var f := Fixture.new()
			f.context.max_ball_speed = 30.0
			var scene := {"ball_pos": Vector2(210, 650), "ball_vel": Vector2(-speed, 0)}
			Processor.new()._process_hud_obstacle({"obstacle_id": id, "normal": Vector2.RIGHT}, scene, f.context, f.deps)
			var big: bool = id in ["player_gauge", "player_dash", "boss_orb"]
			var expected: float = minf(speed * 1.3, 30.0) if big else speed
			expect(is_equal_approx(scene.ball_vel.length(), expected) and scene.ball_vel.x > 0, id + " speed/cap")
			expect(f.round_state.get_hitstop_state().remaining_frames == (2.0 if big else 0.0), id + " hitstop")
			if big:
				var flow := Flow.new()
				expect(flow._process_hitstop(1.0 / 60, f.deps, {}), "first stopped frame")
				expect(flow._process_hitstop(1.0 / 60, f.deps, {}), "second stopped frame")
				expect(not flow._process_hitstop(1.0 / 60, f.deps, {}), "third frame resumes")
			print("PW3_SPEED ", id, " ", speed, " -> ", scene.ball_vel.length(), " stop=", 2 if big else 0)
	finish("hud_bumper_speed_cap_smoke")

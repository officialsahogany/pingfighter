extends SceneTree

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const Fixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
var _failures: Array[String] = []

func _init() -> void:
	var owner := Fixture.SelectionOwner.new()
	preload("res://scripts/core/battle_playfield_width_policy.gd").apply_stage_entry(owner)
	var ball := preload("res://scripts/ball/ball_update_context.gd").new()
	var context: Dictionary = ball.build_update_context(owner)
	var stepper := preload("res://scripts/ball/ball_motion_stepper.gd").new()
	var hit: Dictionary = stepper.step(Vector2(Policy.STAGE1_PLAYFIELD_WIDTH - 15.0, 375), Vector2(10, 0), Vector2(10, 0), context)
	_expect(hit.get("event") == "wall" and hit.get("impact_pos", Vector2.ZERO).x == Policy.STAGE1_PLAYFIELD_WIDTH, "new right wall")
	var controller := preload("res://scripts/ball/wall_bounce_controller.gd").new()
	var bounce: Dictionary = controller.process(Vector2(10, 0), 1.0, str(hit.get("side", "")), hit.get("impact_pos", Vector2.ZERO), 750.0, {})
	_expect(bounce.ball_vel.x < 0.0, "right wall reflects left")
	var open: Dictionary = stepper.step(Vector2(770, 375), Vector2(10, 0), Vector2(10, 0), context)
	_expect(open.get("event", "none") != "wall", "old right wall removed")
	var reset := preload("res://scripts/ball/ball_round_controller.gd").new()
	var positions: Dictionary = reset.reset_ball(ball.build_reset_config(owner), {}, {})
	_expect(positions.player_pos.x == Policy.STAGE1_PLAYFIELD_WIDTH * 0.5 - 155.0 * 0.5, "player reset center")
	_expect(positions.boss_pos.x == Policy.STAGE1_PLAYFIELD_WIDTH * 0.5 - 100.0 * 0.5, "boss reset center")
	var round_state := preload("res://scripts/ball/ball_round_state.gd").new()
	_expect(round_state.build_reset_snapshot(context.width, 750.0).ball_pos.x == Policy.STAGE1_PLAYFIELD_WIDTH * 0.5, "ball reset center")
	var registry := Fixture.Registry.new()
	var update := preload("res://scripts/core/battle_update_context.gd").new()
	var config: Dictionary = preload("res://scripts/core/battle_scene_player_control_config_builder.gd").new().build_config(owner, registry, "smasher", update)
	var player := preload("res://scripts/characters/smasher_player_controller.gd").new()
	var movement := preload("res://scripts/characters/player_movement_state.gd").new()
	var moved: Dictionary = player.update(1.0 / 60.0, 0, Vector2(Policy.STAGE1_PLAYFIELD_WIDTH + 100.0, 700), 10.0, config, {"movement_state": movement})
	_expect(moved.player_pos.x == Policy.STAGE1_PLAYFIELD_WIDTH - 155.0, "player clamp")
	var ai := preload("res://scripts/ai/boss_ai_state.gd").new()
	var boss_context: Dictionary = update.build_boss_ai_context(owner, registry)
	boss_context["ball_active"] = true
	boss_context["ball_pos"] = Vector2(Policy.STAGE1_PLAYFIELD_WIDTH + 200.0, 375)
	var boss: Dictionary = ai.update(1.0 / 60.0, Vector2(Policy.STAGE1_PLAYFIELD_WIDTH + 100.0, 25), 10.0, boss_context)
	_expect(boss.boss_pos.x == Policy.STAGE1_PLAYFIELD_WIDTH - 100.0, "boss clamp")
	owner.set("playfield_width", 760.0)
	var old: Dictionary = stepper.step(Vector2(770, 375), Vector2(10, 0), Vector2(10, 0), ball.build_update_context(owner))
	_expect(old.get("event") == "wall" and old.get("impact_pos", Vector2.ZERO).x == 760.0, "760 reverse wall")
	if _failures.is_empty():
		print("stage1_playfield_width_ball_wall_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

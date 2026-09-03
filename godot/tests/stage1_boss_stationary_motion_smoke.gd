extends SceneTree

const BossAiState := preload("res://scripts/ai/boss_ai_state.gd")
const BossAiTurnInertiaResolver := preload("res://scripts/ai/boss_ai_turn_inertia_resolver.gd")
const BattleUpdateBossAiContextBuilder := preload("res://scripts/core/battle_update_boss_ai_context_builder.gd")
const Stage1GaksitalBossSkillCooldownState := preload("res://scripts/stages/stage1/stage1_gaksital_boss_skill_cooldown_state.gd")
const Stage1GaksitalFanThrowSkillState := preload("res://scripts/stages/stage1/stage1_gaksital_fan_throw_skill_state.gd")
const Stage1GaksitalFanWindSkillState := preload("res://scripts/stages/stage1/stage1_gaksital_fan_wind_skill_state.gd")
const Stage1PododaejangArrestRopeSkillState := preload("res://scripts/stages/stage1/stage1_pododaejang_arrest_rope_skill_state.gd")
const Stage1PododaejangPatrolGuardsSkillState := preload("res://scripts/stages/stage1/stage1_pododaejang_patrol_guards_skill_state.gd")

var _failures: Array[String] = []


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		return instances.get(key, null)


class AlwaysReadyCooldown:
	extends RefCounted

	func consume_on_hit(_skill_id: String, _context: Dictionary, _deps: Dictionary) -> bool:
		return true


class ToggleParryRuntime:
	extends RefCounted

	var enabled := true
	var calls := 0

	func try_parry_perk_fusion_boss_skill(_skill_id: String, _label: String, _pos: Vector2) -> Dictionary:
		calls += 1
		return {"parried": enabled}


func _init() -> void:
	_verify_fan_throw_parry_gate_precedes_motion()
	_verify_exact_stationary_motion_windows()
	_verify_patrol_rng_entry_and_exit_contract()
	_verify_arrest_rope_truth_anchor_slow_and_cut_cleanup()

	if _failures.is_empty():
		print("stage1_boss_stationary_motion_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_fan_throw_parry_gate_precedes_motion() -> void:
	var cooldown := Stage1GaksitalBossSkillCooldownState.new()
	var fan_throw := Stage1GaksitalFanThrowSkillState.new()
	var parry := ToggleParryRuntime.new()
	var context := _gaksi_context()
	var deps := {
		"stage1_gaksital_fan_throw_skill_state": fan_throw,
		"runtime_perk_state": parry,
	}
	cooldown.update(960.0, context, deps)
	_expect(parry.calls == 1, "fan throw should traverse the production parry gate")
	_expect(not bool(fan_throw.get_ai_context().get("stage1_gaksital_fan_throw_stationary_active", false)), "parried fan throw must not start a stationary motion")
	parry.enabled = false
	cooldown.update(960.0, context, deps)
	_expect(bool(fan_throw.get_ai_context().get("stage1_gaksital_fan_throw_stationary_active", false)), "fan throw motion should begin only after the parry gate passes")


func _verify_exact_stationary_motion_windows() -> void:
	var fan_throw := Stage1GaksitalFanThrowSkillState.new()
	var gaksi_context := _gaksi_context()
	_expect(fan_throw.activate(gaksi_context), "fan throw should activate for the 0.8 second motion seal")
	_assert_stationary_window("fan throw", 48, "fan_throw", fan_throw, "stage1_gaksital_fan_throw_skill_state", "stage1_gaksital_fan_throw_stationary_active", gaksi_context)

	var fan_wind := Stage1GaksitalFanWindSkillState.new()
	_expect(fan_wind.try_consume_boss_hit(gaksi_context, {"stage1_gaksital_boss_skill_cooldown_state": AlwaysReadyCooldown.new()}), "fan wind should activate for the 1.2 second motion seal")
	_assert_stationary_window("fan wind", 72, "fan_wind", fan_wind, "stage1_gaksital_fan_wind_skill_state", "stage1_gaksital_fan_wind_stationary_active", gaksi_context)

	var patrol := Stage1PododaejangPatrolGuardsSkillState.new()
	var podo_context := _podo_context()
	patrol.set_rng_seed_for_test(19)
	_expect(patrol.activate(podo_context), "patrol guards should activate for the 1.0 second motion seal")
	_assert_stationary_window("patrol summon", 60, "patrol", patrol, "stage1_pododaejang_patrol_guards_skill_state", "stage1_pododaejang_patrol_guards_stationary_active", podo_context)

	var rope := Stage1PododaejangArrestRopeSkillState.new()
	_expect(rope.activate_for_test(podo_context), "arrest rope should activate for the 0.7 second motion seal")
	_assert_stationary_window("arrest rope", 42, "rope", rope, "stage1_pododaejang_arrest_rope_skill_state", "stage1_pododaejang_arrest_rope_stationary_active", podo_context)


func _assert_stationary_window(
	label: String,
	expected_frames: int,
	kind: String,
	state: Object,
	registry_key: String,
	stationary_key: String,
	state_context: Dictionary
) -> void:
	var registry := FakeRegistry.new()
	registry.instances[registry_key] = state
	var builder := BattleUpdateBossAiContextBuilder.new()
	var ai := BossAiState.new()
	ai.boss_dash_active = true
	ai.boss_dash_timer_frames = 20.0
	ai.boss_dash_direction = 1
	ai.boss_dash_stun_timer_frames = 12.0
	ai.boss_dash_stun_total_frames = 12.0
	var held_pos := Vector2(210.0, 25.0)
	for frame in range(expected_frames):
		var ai_context := _movement_context(str(state_context.get("stage1_boss_variant", "dalji")))
		builder._merge_stage_context(ai_context, registry, 1)
		_expect(bool(ai_context.get(stationary_key, false)), "%s should own movement on literal frame %d/%d" % [label, frame + 1, expected_frames])
		var result: Dictionary = ai.update(1.0 / 60.0, held_pos, 7.0, ai_context)
		_expect(_vector2(result.get("boss_pos", Vector2.ZERO)).is_equal_approx(held_pos), "%s should keep the exact boss position during its motion window" % label)
		_expect_close(float(result.get("boss_vel", -1.0)), 0.0, "%s stationary velocity" % label)
		_tick_motion_state(kind, state, state_context)
	_expect(not ai.boss_dash_active and ai.boss_dash_timer_frames == 0.0, "%s should cancel an in-flight dash" % label)
	_expect(ai.boss_dash_stun_timer_frames == 0.0 and ai.boss_dash_stun_total_frames == 0.0, "%s should clear stale dash recovery" % label)
	var released_context := _movement_context(str(state_context.get("stage1_boss_variant", "dalji")))
	builder._merge_stage_context(released_context, registry, 1)
	_expect(not bool(released_context.get(stationary_key, false)), "%s should release immediately after literal %d frames" % [label, expected_frames])
	var resumed: Dictionary = ai.update(1.0 / 60.0, held_pos, 0.0, released_context)
	_expect(absf(float(resumed.get("boss_vel", 0.0))) > 0.001 or not _vector2(resumed.get("boss_pos", held_pos)).is_equal_approx(held_pos), "%s should resume normal AI movement after the motion window" % label)


func _tick_motion_state(kind: String, state: Object, context: Dictionary) -> void:
	match kind:
		"fan_throw", "fan_wind", "patrol":
			state.update_and_collide(1.0, {}, context, {})
		"rope":
			state.update(1.0, context, {})


func _verify_patrol_rng_entry_and_exit_contract() -> void:
	var left_or_right_a := _spawn_side_for_seed(1)
	var left_or_right_b := _spawn_side_for_seed(2)
	_expect(left_or_right_a in [-1, 1] and left_or_right_b in [-1, 1], "patrol spawn side should be a gameplay left/right choice")
	_expect(left_or_right_a != left_or_right_b, "literal gameplay RNG seeds 1 and 2 should choose different patrol spawn sides")
	_expect(_spawn_side_for_seed(1) == left_or_right_a, "the same authoritative gameplay RNG seed should reproduce the patrol side")

	var patrol := Stage1PododaejangPatrolGuardsSkillState.new()
	var context := _podo_context()
	patrol.set_rng_seed_for_test(1)
	_expect(patrol.activate(context), "patrol should activate before entry/exit verification")
	var summoning: Dictionary = patrol.get_draw_context()
	_expect(str(summoning.get("stage1_pododaejang_patrol_guards_phase", "")) == "summoning", "patrol should begin with the one-second beckoning phase")
	_expect(not bool(summoning.get("stage1_pododaejang_patrol_guards_active", true)), "guards should remain offscreen during beckoning")
	patrol.update_and_collide(60.0, {}, context)
	var entering: Dictionary = patrol.get_draw_context()
	_expect(str(entering.get("stage1_pododaejang_patrol_guards_phase", "")) == "patrolling", "guards should begin their run-in after 60 frames")
	var guards: Array = entering.get("stage1_pododaejang_patrol_guards", [])
	_expect(guards.size() == 2 and bool((guards[0] as Dictionary).get("entering", false)), "both guards should enter from the chosen offscreen side")
	patrol.update_and_collide(300.0, {}, context)
	_expect(str(patrol.get_draw_context().get("stage1_pododaejang_patrol_guards_phase", "")) == "exiting", "patrol expiry should transition into a run-out phase")
	patrol.update_and_collide(180.0, {}, context)
	var exited: Dictionary = patrol.get_draw_context()
	_expect(not patrol.is_active(), "patrol should finish after guards run out")
	_expect((exited.get("stage1_pododaejang_patrol_guards", []) as Array).is_empty(), "patrol exit should leave zero guard actors")


func _spawn_side_for_seed(seed_value: int) -> int:
	var patrol := Stage1PododaejangPatrolGuardsSkillState.new()
	patrol.set_rng_seed_for_test(seed_value)
	patrol.activate(_podo_context())
	return int(patrol.get_draw_context().get("stage1_pododaejang_patrol_guards_spawn_side", 0))


func _verify_arrest_rope_truth_anchor_slow_and_cut_cleanup() -> void:
	var miss_rope := Stage1PododaejangArrestRopeSkillState.new()
	var miss_context := _podo_context()
	_expect(miss_rope.activate_for_test(miss_context), "rope should launch before the miss truth seal")
	miss_context["player_pos"] = Vector2(560.0, 650.0)
	miss_rope.update(42.0, miss_context)
	var miss_draw: Dictionary = miss_rope.get_draw_context()
	_expect(miss_rope.get_phase() == "miss", "evaded rope gameplay truth should resolve to miss")
	_expect(not bool(miss_draw.get("stage1_pododaejang_arrest_rope_visible", true)), "miss frame must not show a bound rope")
	_expect(not bool(miss_draw.get("stage1_pododaejang_arrest_rope_bound_visual_active", true)), "miss frame must not assert the bound visual state")

	var rope := Stage1PododaejangArrestRopeSkillState.new()
	var context := _podo_context()
	_expect(rope.activate_for_test(context), "rope should activate before anchor tracking")
	var original_origin := _vector2(rope.get_draw_context().get("stage1_pododaejang_arrest_rope_origin", Vector2.ZERO))
	context["boss_pos"] = _vector2(context.get("boss_pos", Vector2.ZERO)) + Vector2(73.0, 0.0)
	rope.update(1.0, context)
	var followed_origin := _vector2(rope.get_draw_context().get("stage1_pododaejang_arrest_rope_origin", Vector2.ZERO))
	_expect_close(followed_origin.x - original_origin.x, 73.0, "rope origin boss-follow delta")
	rope.update(41.0, context)
	_expect(rope.get_phase() == "bound", "unchanged target should be captured after literal 42 throw frames")
	_expect_close(rope.get_boss_speed_multiplier(), 0.70, "captured boss speed multiplier")
	_expect_close(BossAiTurnInertiaResolver.get_movement_slow_multiplier(rope.get_ai_context()), 0.70, "production boss movement slow")
	var normal_ai := BossAiState.new()
	var slowed_ai := BossAiState.new()
	var normal_motion_context := _movement_context("podo")
	var slowed_motion_context := normal_motion_context.duplicate(true)
	slowed_motion_context.merge(rope.get_ai_context(), true)
	var normal_motion: Dictionary = normal_ai.update(1.0 / 60.0, Vector2(210.0, 25.0), 0.0, normal_motion_context)
	var slowed_motion: Dictionary = slowed_ai.update(1.0 / 60.0, Vector2(210.0, 25.0), 0.0, slowed_motion_context)
	_expect_close(float(slowed_motion.get("boss_vel", 0.0)), float(normal_motion.get("boss_vel", 0.0)) * 0.70, "captured production AI velocity")

	context["dash_snapshot"] = {"active": true}
	var cut_result: Dictionary = rope.update(1.0, context)
	var cut_draw: Dictionary = rope.get_draw_context()
	_expect(bool(cut_result.get("stage1_pododaejang_arrest_rope_dash_break", false)), "player dash should report a rope cut")
	_expect(rope.get_phase() == "releasing" and bool(cut_draw.get("stage1_pododaejang_arrest_rope_broken", false)), "dash break should enter the visibly cut release state")
	_expect_close(rope.get_boss_speed_multiplier(), 1.0, "released boss speed multiplier")
	_expect_close(BossAiTurnInertiaResolver.get_movement_slow_multiplier(rope.get_ai_context()), 1.0, "released production boss movement slow")
	context["dash_snapshot"] = {"active": false}
	rope.update(28.0, context)
	_expect(not rope.is_active(), "dash-cut rope should finish its release state")
	_expect(not bool(rope.get_draw_context().get("stage1_pododaejang_arrest_rope_visible", true)), "dash-cut rope host should clean up completely")


func _movement_context(variant: String) -> Dictionary:
	return {
		"current_stage": 1,
		"stage1_boss_variant": variant,
		"width": 760.0,
		"height": 750.0,
		"play_left": 0.0,
		"play_right": 760.0,
		"boss_paddle_width": 100.0,
		"boss_max_speed": 9.0,
		"boss_movement_accel": 1.2,
		"boss_movement_decel": 1.2,
		"boss_movement_max_speed": 9.0,
		"boss_dash_enabled": false,
		"boss_mistake_chance": 0.0,
		"waiting_for_serve": false,
		"player_serves": true,
		"ball_active": true,
		"ball_pos": Vector2(650.0, 430.0),
		"ball_vel": Vector2(2.0, -7.0),
	}


func _gaksi_context() -> Dictionary:
	var context := _common_state_context()
	context["stage1_boss_variant"] = "gaksi"
	return context


func _podo_context() -> Dictionary:
	var context := _common_state_context()
	context["stage1_boss_variant"] = "podo"
	return context


func _common_state_context() -> Dictionary:
	return {
		"current_stage": 1,
		"width": 760.0,
		"height": 750.0,
		"play_left": 0.0,
		"play_right": 760.0,
		"boss_pos": Vector2(330.0, 40.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"boss_hitbox_height": 40.0,
		"player_pos": Vector2(330.0, 650.0),
		"player_paddle_size": Vector2(100.0, 50.0),
		"ball_active": true,
		"ball_pos": Vector2(380.0, 400.0),
		"ball_vel": Vector2(3.0, -4.0),
		"ball_size": 28.6,
		"dash_snapshot": {"active": false},
	}


func _vector2(value: Variant) -> Vector2:
	return value as Vector2 if value is Vector2 else Vector2.ZERO


func _expect_close(actual: float, expected: float, label: String) -> void:
	_expect(absf(actual - expected) <= 0.001, "%s should be %.3f (got %.3f)" % [label, expected, actual])


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

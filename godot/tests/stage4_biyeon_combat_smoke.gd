extends SceneTree

const Stage4State := preload("res://scripts/stages/stage4/stage4_boss_variant_skill_state.gd")
const MotionProcessor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const MotionStepper := preload("res://scripts/ball/ball_motion_stepper.gd")
const StatusState := preload("res://scripts/status/status_effect_state.gd")
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_wind_production_path()
	_test_blades_and_counterplay()
	_test_contact_trigger_and_lifecycle()
	if failures.is_empty():
		print("stage4_biyeon_combat_smoke: ok checks=%d" % checks)
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("stage4_biyeon_combat_smoke: FAIL count=%d" % failures.size())
		quit(1)


func _context() -> Dictionary:
	return {"current_stage": 4, "stage_boss_variant": "biyeon", "ball_active": true, "waiting_for_serve": false, "ball_pos": Vector2(380.0, 420.0), "ball_vel": Vector2(0.0, -10.0), "ball_size": 16.0, "width": 760.0, "height": 750.0, "player_pos": Vector2(302.5, 690.0), "player_paddle_size": Vector2(155.0, 50.0), "boss_pos": Vector2(330.0, 25.0), "boss_paddle_size": Vector2(100.0, 40.0)}


func _state(context: Dictionary, deps: Dictionary = {}) -> RefCounted:
	var state := Stage4State.new()
	state.update(0.0, context, deps)
	return state


func _advance(state: RefCounted, seconds: float, context: Dictionary, deps: Dictionary = {}) -> void:
	for index in range(int(ceil(seconds / 0.05))):
		state.update(0.05, context, deps)


func _test_wind_production_path() -> void:
	var context := _context()
	var state := _state(context)
	var deps := {"stage4_ponk_skill_state": state, "motion_stepper": MotionStepper.new()}
	var processor := MotionProcessor.new()
	state.biyeon.wind_cooldown = 0.0
	state.update(0.0, context, deps)
	_check(state.biyeon.wind_remaining == 4.0, "wind must begin with a full one-second warning")
	var warning_scene := {"ball_pos": Vector2(200.0, 300.0), "ball_vel": Vector2(0.0, 100.0)}
	processor.step_motion(warning_scene, 1.0, context, deps, {})
	_check((warning_scene["ball_vel"] as Vector2).x == 0.0, "warning cannot redirect the ball")
	_advance(state, 1.05, context, deps)
	var scene := {"ball_pos": Vector2(200.0, 300.0), "ball_vel": Vector2(0.0, 600.0)}
	processor.step_motion(scene, 1.0, context, deps, {})
	var velocity: Vector2 = scene["ball_vel"]
	_check(velocity.x > 0.0 and velocity.y > 0.0, "actual movement pipeline must redirect toward the wind")
	_check(is_equal_approx(velocity.length(), 600.0), "wind must preserve speed")
	_check(state.biyeon.wind_contacts == 1, "wind commit must occur exactly once")
	processor.step_motion(scene, 0.01, context, deps, {})
	_check(state.biyeon.wind_contacts == 1, "same crossing cannot apply again next tick")
	var reverse := {"ball_pos": Vector2(500.0, 400.0), "ball_vel": Vector2(0.0, -600.0)}
	processor.step_motion(reverse, 1.0, context, deps, {})
	_check((reverse["ball_vel"] as Vector2).x > 0.0 and (reverse["ball_vel"] as Vector2).y < 0.0, "upward returns keep their vertical direction")
	var edge: Dictionary = state.query_biyeon_collision(Vector2(200.0, 349.0), Vector2(200.0, 350.0), Vector2(0.0, 10.0), 16.0)
	_check(not edge.is_empty(), "landing exactly on the wind plane counts as a crossing")
	_check(state.query_biyeon_collision(Vector2(200.0, 350.0), Vector2(200.0, 351.0), Vector2(0.0, 10.0), 16.0).is_empty(), "starting on the plane cannot repeat the crossing")
	context["stopwatch_freeze_active"] = true
	var before: float = state.biyeon.wind_remaining
	state.update(0.1, context, deps)
	_check(state.biyeon.wind_remaining == before, "freeze must preserve active wind time")
	_check(state.query_biyeon_collision(Vector2(200.0, 300.0), Vector2(200.0, 400.0), Vector2(0.0, 10.0), 16.0).is_empty(), "freeze disables collision")
	context.erase("stopwatch_freeze_active")
	state.update(0.0, context, deps)
	_advance(state, 3.1, context, deps)
	_check(state.biyeon.wind_remaining == 0.0, "expired wind has no collider")


func _test_blades_and_counterplay() -> void:
	var context := _context()
	var status := StatusState.new()
	var deps := {"status_effect_state": status, "motion_stepper": MotionStepper.new()}
	var state := _state(context, deps)
	deps["stage4_ponk_skill_state"] = state
	state.biyeon.blades_cooldown = 0.0
	state.update(0.0, context, deps)
	_check(state.biyeon.blades.is_empty(), "blade warning cannot spawn projectiles immediately")
	var target: Vector2 = state.biyeon.get_actor_draw_context()["stage4_biyeon"]["blade_target"]
	context["player_pos"] = Vector2(0.0, 690.0)
	_advance(state, 0.65, context, deps)
	_check(state.biyeon.blades.size() == 3, "cast must emit three blades")
	_check(state.biyeon.get_actor_draw_context()["stage4_biyeon"]["blade_target"] == target, "cast target must stay locked after warning")
	var processor := MotionProcessor.new()
	state.biyeon.wind_cooldown = 999.0
	for index in range(3):
		state.biyeon.blades[index]["pos"] = Vector2(150.0 + 200.0 * index, 260.0)
	for index in range(3):
		var x := 150.0 + 200.0 * index
		var scene := {"ball_pos": Vector2(x, 600.0), "ball_vel": Vector2(0.0, -600.0)}
		processor.step_motion(scene, 1.0, context, deps, {})
		_check((scene["ball_vel"] as Vector2) == Vector2(0.0, -600.0), "blade interception cannot reflect or slow the real ball")
		_check(state.biyeon.blades.size() == 2 - index, "production sweep must remove precisely one blade")
	_check(state.biyeon.blades_blocked == 3, "all three interceptions must commit")
	_check(not state.commit_biyeon_collision({"event": "stage4_biyeon_blade", "cycle": state.biyeon.cycle_id, "blade_id": 0}), "consumed projectile cannot commit twice")
	context["player_pos"] = Vector2(302.5, 690.0)
	state.biyeon.blades.append({"id": 0, "cycle": 99, "pos": Vector2(380.0, 600.0), "velocity": Vector2(0.0, 2000.0), "age": 0.0})
	state.update(0.1, context, deps)
	_check(status.has_status("player", "slow"), "a fast blade crossing the paddle must apply real status")
	_check(state.biyeon.blades.is_empty(), "player contact consumes blade")
	state.reset_round(deps)
	_check(not status.has_status("player", "slow"), "round reset clears only Biyeon's owned status")
	state.update(0.0, context, deps)
	context["boss_skill_immune"] = true
	state.biyeon.blades.append({"id": 0, "cycle": 100, "pos": Vector2(380.0, 600.0), "velocity": Vector2(0.0, 2000.0), "age": 0.0})
	state.update(0.1, context, deps)
	_check(not status.has_status("player", "slow"), "skill immunity prevents slow")


func _test_contact_trigger_and_lifecycle() -> void:
	var context := _context()
	var state := _state(context)
	var ponk_start: float = state.magnetic_cooldown_seconds
	state.biyeon.slash_cooldown = 0.0
	state.update(0.1, context)
	_check(not state.biyeon.slash_pending, "ready strike must not auto-fire without boss contact")
	state.register_boss_hit(Vector2(0.0, 10.0), context)
	_check(state.biyeon.slash_pending, "boss contact arms exactly one fast return")
	var scene := {"ball_vel": Vector2(3.0, 10.0)}
	_check(state.apply_ball_motion(scene, context), "stage-background handoff must apply armed strike")
	_check((scene["ball_vel"] as Vector2).is_equal_approx(Vector2(3.0, 10.0) * 1.18), "strike applies the declared boost")
	_check(not state.apply_ball_motion(scene, context), "strike boost cannot compound next frame")
	_check(state.magnetic_cooldown_seconds == ponk_start and not state.magnetic_active, "Biyeon cannot tick or cast Ponk skills")
	var before: float = state.biyeon.slash_cooldown
	state.reset_round()
	_check(state.biyeon.slash_cooldown == before and state.biyeon.slash_remaining == 0.0, "round boundary preserves cooldown while clearing active strike")
	context["active_item_boss_skill_cooldown_paused"] = true
	state.update(0.1, context)
	_check(state.biyeon.slash_cooldown == before, "cooldown pause must preserve the timer")
	state.biyeon.slash_cooldown = 0.0
	state.register_boss_hit(Vector2(0.0, 10.0), context)
	_check(not state.biyeon.slash_pending, "cooldown pause also blocks an already-ready contact skill")
	_check(not bool(state.get_hud_context()["stage4_ponk_boss_skill_hud_skills"][2]["ready"]), "paused strike cannot publish a ready HUD marker")
	context.erase("active_item_boss_skill_cooldown_paused")
	context["boss_stun_timer"] = 1.0
	state.update(0.1, context)
	_check(not state.biyeon.collision_enabled, "real boss disable must cancel hazards")
	context.erase("boss_stun_timer")
	context["waiting_for_serve"] = true
	state.update(0.1, context)
	_check(not state.biyeon.collision_enabled and state.biyeon.blades.is_empty(), "serve wait has no hazards")
	context["stage_boss_variant"] = "ponk"
	state.update(0.0, context)
	_check(state.variant == "ponk" and not state.get_hud_context()["stage4_ponk_boss_skill_hud_skills"][0]["id"].begins_with("biyeon"), "variant switch restores Ponk HUD")


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

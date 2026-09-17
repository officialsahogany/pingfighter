extends SceneTree

const Stage5State := preload("res://scripts/stages/stage5/stage5_boss_state.gd")
const MotionProcessor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const MotionStepper := preload("res://scripts/ball/ball_motion_stepper.gd")
const StatusState := preload("res://scripts/status/status_effect_state.gd")

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_production_ball_breaks_ritual()
	_test_survivor_count_and_telegraphs()
	_test_mark_lock_and_cleanup()
	_test_freeze_pause_and_variant_isolation()
	if failures.is_empty():
		print("stage5_danhong_combat_smoke: ok checks=%d" % checks)
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("stage5_danhong_combat_smoke: FAIL count=%d" % failures.size())
		quit(1)


func _context() -> Dictionary:
	return {"current_stage": 5, "stage_boss_variant": "danhong", "ball_active": true, "waiting_for_serve": false, "ball_pos": Vector2(380.0, 400.0), "ball_vel": Vector2(0.0, -10.0), "ball_size": 16.0, "width": 760.0, "height": 750.0, "player_pos": Vector2(302.5, 690.0), "player_paddle_size": Vector2(155.0, 50.0), "boss_pos": Vector2(330.0, 80.0), "boss_paddle_size": Vector2(100.0, 40.0)}


func _open(state: RefCounted, context: Dictionary, deps: Dictionary = {}) -> void:
	state.set_variant("danhong")
	state.danhong.barrier_cooldown = 0.0
	state.danhong.mark_cooldown = 999.0
	state.update(0.01, context, deps)
	_check(state.danhong.alive_talisman_count() == 3, "barrier must open three unique talismans")


func _test_production_ball_breaks_ritual() -> void:
	var state := Stage5State.new()
	var status_state := StatusState.new()
	var deps := {"motion_stepper": MotionStepper.new(), "stage5_hongryun_state": state, "status_effect_state": status_state}
	var context := _context()
	_open(state, context, deps)
	var processor := MotionProcessor.new()
	for index in range(3):
		var x := 760.0 * (0.24 + float(index) * 0.26)
		var scene := {"ball_pos": Vector2(x, 400.0), "ball_vel": Vector2(0.0, -600.0), "ball_impact_boost": 1.0}
		var outcome := processor.step_motion(scene, 1.0, context, deps, {})
		_check(outcome == "", "a talisman interception must not score through the boss backline")
		_check((scene["ball_vel"] as Vector2).y > 0.0, "production motion processor must return the intercepted ball downward")
		_check(state.danhong.alive_talisman_count() == 2 - index, "production ball event must commit one break, including high-speed sweeps")
	_check(state.danhong.barrier_remaining == 0.0 and state.danhong.ritual_queue.is_empty(), "third break cancels all ritual reservations")
	_check(is_equal_approx(float(status_state.get_status("boss", "slow").get("multiplier", 0.0)), 0.55), "ritual break must apply the production medium slow")
	_check(is_equal_approx(float(status_state.get_boss_ai_context().get("active_item_spider_mine_slow_factor", 1.0)), 0.55), "weakness must reach the production boss movement contract")
	state.reset_round()
	_check(status_state.get_status("boss", "slow").is_empty(), "round cleanup removes only Danhong's owned weakness status")


func _test_survivor_count_and_telegraphs() -> void:
	for survivor_count in range(1, 4):
		var state := Stage5State.new()
		var context := _context()
		context["player_pos"] = Vector2(0.0, 690.0)
		_open(state, context)
		for index in range(3 - survivor_count):
			state.danhong.commit_talisman_hit({"talisman_index": index, "danhong_cycle_id": state.danhong.cycle_id})
		state.danhong.barrier_remaining = 0.02
		state.danhong.barrier_cooldown = 999.0
		var emissions := 0
		var previous_has_fire := false
		for frame in range(100):
			state.update(0.1, context)
			var has_fire: bool = not state.danhong.fires.is_empty()
			if has_fire:
				var skills: Array = state.get_hud_context(null, context)["stage5_boss_skill_hud_skills"]
				_check(bool(skills[2]["active"]) and not bool(skills[0]["active"]), "every ritual column must keep Samjae active without lighting the mark card")
			if has_fire and not previous_has_fire:
				emissions += 1
				_check(float(state.danhong.fires[0]["age"]) < 0.101, "each ritual fire starts with its own full warning")
			_check(state.danhong.fires.size() <= 1, "ritual attacks must not overlap into an unavoidable wall")
			previous_has_fire = has_fire
		_check(emissions == survivor_count, "exactly one ritual column per surviving talisman")


func _test_mark_lock_and_cleanup() -> void:
	var state := Stage5State.new()
	var status_state := StatusState.new()
	var deps := {"status_effect_state": status_state}
	var context := _context()
	state.set_variant("danhong")
	state.danhong.mark_cooldown = 0.0
	state.danhong.barrier_cooldown = 999.0
	state.update(0.01, context, deps)
	_check(state.danhong.fires.size() == 1, "mark creates one preview")
	var locked_x: float = state.danhong.fires[0]["x"]
	context["player_pos"] = Vector2(0.0, 690.0)
	for frame in range(11):
		state.update(0.1, context, deps)
	_check(is_equal_approx(float(state.danhong.fires[0]["x"]), locked_x), "mark never follows player after lock")
	_check(status_state.get_status("player", "stun").is_empty(), "moving away from warning evades fire")
	context["player_pos"] = Vector2(302.5, 690.0)
	state.update(0.01, context, deps)
	_check(not status_state.get_status("player", "stun").is_empty(), "live fire reaches the real status owner")
	var cooldown_before: float = state.danhong.mark_cooldown
	state.reset_round()
	_check(state.danhong.fires.is_empty() and state.danhong.talismans.is_empty(), "round reset cancels live hazards")
	_check(is_equal_approx(state.danhong.mark_cooldown, cooldown_before), "round transition preserves cooldown")


func _test_freeze_pause_and_variant_isolation() -> void:
	var state := Stage5State.new()
	var context := _context()
	_open(state, context)
	context["stopwatch_freeze_active"] = true
	var before: float = state.danhong.barrier_remaining
	state.update(0.1, context)
	_check(is_equal_approx(state.danhong.barrier_remaining, before), "stopwatch freezes active ritual deadline")
	_check(state.query_talisman_collision(Vector2(182.4, 400.0), Vector2(182.4, 100.0), Vector2(0.0, -300.0), 16.0).is_empty(), "frozen ball cannot break a talisman")
	context["stopwatch_freeze_active"] = false
	context["active_item_boss_skill_cooldown_paused"] = true
	var cooldown_before: float = state.danhong.barrier_cooldown
	state.update(0.1, context)
	_check(is_equal_approx(state.danhong.barrier_cooldown, cooldown_before), "cooldown pause stops cooldown")
	_check(state.danhong.barrier_remaining < before, "cooldown pause does not extend an already visible barrier")
	context["stage_boss_variant"] = "hongryun"
	state.update(0.1, context)
	_check(state.variant == "hongryun" and state.danhong.talismans.is_empty(), "same-floor variant switch cancels Danhong")
	_check(not state.get_actor_draw_context().get("stage5_danhong_active", false), "Hongryun renderer context contains no Danhong hazards")
	_check(state.get_hud_context().get("stage5_boss_skill_hud_boss_name", "") == "홍련", "Hongryun retains his original HUD")
	context["stage_boss_variant"] = "danhong"
	state.update(0.1, context)
	_check(not state.is_inferno_active() and state.dragon_orb_count == 0.0 and state.fireball_projectiles.is_empty(), "Danhong never inherits Hongryun projectiles or gauge")
	_check(not state.should_skip_ball_motion_step(), "Danhong does not hijack the real ball")
	context["waiting_for_serve"] = true
	state.update(0.1, context)
	_check(state.danhong.fires.is_empty() and state.danhong.talismans.is_empty(), "serve wait is a clean boundary")
	state.reset_for_result()
	_check(state.danhong.fires.is_empty(), "inherited result cleanup reaches the Danhong owner")


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

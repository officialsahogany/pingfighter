extends SceneTree

const Stage5State := preload("res://scripts/stages/stage5/stage5_boss_state.gd")
const MotionProcessor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const MotionStepper := preload("res://scripts/ball/ball_motion_stepper.gd")
const StatusState := preload("res://scripts/status/status_effect_state.gd")
const ControlInputProxy := preload("res://scripts/stages/stage3/stage3_curse_control_input_proxy.gd")
const DashBlockProxy := preload("res://scripts/stages/stage3/stage3_dash_block_input_proxy.gd")

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


class AudioSpy extends RefCounted:
	var talisman_break_steps: Array[int] = []
	var wall_hits: Array[float] = []

	func play_stage5_danhong_talisman_break(break_step: int = 0) -> void:
		talisman_break_steps.append(break_step)

	func play_wall_hit(speed: float = 0.0) -> void:
		wall_hits.append(speed)


func _run() -> void:
	_test_production_ball_breaks_ritual()
	_test_talisman_sway_vanish_and_audio()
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


func _test_talisman_sway_vanish_and_audio() -> void:
	var state := Stage5State.new()
	var status_state := StatusState.new()
	var audio_spy := AudioSpy.new()
	var deps := {"motion_stepper": MotionStepper.new(), "stage5_hongryun_state": state, "status_effect_state": status_state, "audio": audio_spy}
	var context := _context()
	_open(state, context, deps)
	var first_talisman: Dictionary = state.danhong.talismans[0]
	var base_center: Vector2 = first_talisman["base_center"]
	var center_before: Vector2 = (first_talisman["rect"] as Rect2).get_center()
	var tilt_before: float = float(first_talisman.get("tilt", 0.0))
	for _tick in range(4):
		state.update(0.1, context, deps)
	var center_after: Vector2 = (state.danhong.talismans[0]["rect"] as Rect2).get_center()
	var tilt_after: float = float(state.danhong.talismans[0].get("tilt", 0.0))
	_check(center_before.distance_to(center_after) > 0.5, "alive talismans must gently sway/bob in place over time")
	_check(absf(tilt_after - tilt_before) > 0.005, "alive talismans must gently tilt while hovering")
	_check(center_after.distance_to(base_center) <= 12.0, "talisman in-place sway must stay tightly anchored near its base center")

	var processor := MotionProcessor.new()
	for index in range(3):
		var target_center: Vector2 = (state.danhong.talismans[index]["rect"] as Rect2).get_center()
		var scene := {"ball_pos": Vector2(target_center.x, 400.0), "ball_vel": Vector2(20.0 * float(index - 1), -600.0), "ball_impact_boost": 1.0}
		processor.step_motion(scene, 1.0, context, deps, {})
		_check(not state.danhong.break_flashes.is_empty(), "breaking talisman must emit vanish dissolve flash payload")
		var flash: Dictionary = state.danhong.break_flashes[state.danhong.break_flashes.size() - 1]
		_check(is_equal_approx(float(flash.get("remaining", 0.0)), state.danhong.TALISMAN_VANISH_SEC), "vanish flash duration must match TALISMAN_VANISH_SEC")
		_check(int(flash.get("break_step", -1)) == index, "vanish break_step must ascend 0 -> 1 -> 2")
		_check(bool(flash.get("final_break", false)) == (index == 2), "final_break must be true only on the 3rd talisman")
		_check(status_state.is_player_confusion_active(), "breaking a talisman must inflict player confusion during vanish animation")
		var confusion_entry: Dictionary = status_state.get_status("player", "confusion")
		_check(is_equal_approx(float(confusion_entry.get("remaining_frames", 0.0)), state.danhong.TALISMAN_VANISH_SEC * 60.0), "player confusion duration must match talisman vanish animation")
	_check(audio_spy.talisman_break_steps == [0, 1, 2], "dedicated Danhong talisman break SFX must fire with ascending steps [0, 1, 2]")
	_check(audio_spy.wall_hits.is_empty(), "dedicated Danhong break SFX must be used instead of wall_hit fallback")

	var raw_input := {
		"left_pressed": false,
		"right_pressed": false,
		"up_pressed": true,
		"down_pressed": true,
		"action_pressed": true,
		"direction": 0.0,
	}
	var proxy := ControlInputProxy.new().configure(null, null, status_state)
	var confused_snap: Dictionary = proxy.transform_snapshot(raw_input)
	_check(not is_zero_approx(float(confused_snap.get("direction", 0.0))), "confused input proxy must force non-zero random horizontal movement even with no player input")
	_check(not bool(confused_snap.get("action_pressed", true)) and not bool(confused_snap.get("down_pressed", true)), "confused input proxy must lock manual action and dash inputs")
	_check(bool(confused_snap.get("status_player_confusion_active", false)), "confused snapshot must flag status_player_confusion_active")
	var dash_proxy := DashBlockProxy.new().configure(null, null, status_state)
	_check(bool(dash_proxy._is_player_dash_blocked()), "dash block proxy must block dash while confused")

	var draw_ctx: Dictionary = status_state.get_actor_draw_context()
	_check(bool(draw_ctx.get("status_player_confusion_active", false)), "status actor draw context must publish status_player_confusion_active for ? overhead icon")

	for _fade in range(7):
		state.update(0.1, context, deps)
		status_state.update(6.0, context, deps)
	_check(state.danhong.break_flashes.is_empty(), "vanish flashes must expire cleanly after TALISMAN_VANISH_SEC")
	_check(not status_state.is_player_confusion_active(), "player confusion must end once talisman vanish animation completes")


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

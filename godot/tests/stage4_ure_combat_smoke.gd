extends SceneTree

const State := preload("res://scripts/stages/stage4/stage4_boss_variant_skill_state.gd")
const Processor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const Stepper := preload("res://scripts/ball/ball_motion_stepper.gd")
const PostHit := preload("res://scripts/ball/paddle_bounce_boss_post_hit_handler.gd")
const Status := preload("res://scripts/status/status_effect_state.gd")
const Background := preload("res://scripts/stages/stage4/stage4_pillar_background.gd")
var failures: Array[String] = []
var checks := 0

class ShockAudio:
	extends RefCounted
	var plays := 0
	var stops := 0
	var playing := false
	func sync_electric_shock_loop(active: bool) -> void:
		if active:
			plays += 1
		else:
			stops += 1
		playing = active

class ParryRuntime:
	extends RefCounted
	var ids: Array[String] = []
	func try_parry_perk_fusion_boss_skill(id: String, _label: String, _pos: Vector2) -> Dictionary:
		ids.append(id)
		return {"parried": true}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_test_thunder()
	_test_wave_production()
	_test_counter_and_boundaries()
	if failures.is_empty():
		print("stage4_ure_combat_smoke: ok checks=%d" % checks)
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("stage4_ure_combat_smoke: FAIL count=%d" % failures.size())
		quit(1)

func _context() -> Dictionary:
	return {"current_stage": 4, "stage_boss_variant": "ure", "ball_active": true, "waiting_for_serve": false, "ball_pos": Vector2(380.0, 420.0), "ball_vel": Vector2(0.0, -10.0), "ball_size": 16.0, "width": 760.0, "height": 750.0, "player_pos": Vector2(302.5, 690.0), "player_paddle_size": Vector2(155.0, 50.0), "boss_pos": Vector2(330.0, 25.0), "boss_paddle_size": Vector2(100.0, 40.0)}

func _advance(state: RefCounted, seconds: float, context: Dictionary, deps: Dictionary) -> void:
	for index in range(int(ceil(seconds / 0.05))):
		state.update(minf(0.05, seconds - float(index) * 0.05), context, deps)

func _test_thunder() -> void:
	var context := _context()
	var status := Status.new()
	var audio := ShockAudio.new()
	var deps := {"status_effect_state": status, "audio": audio}
	var state := State.new()
	state.update(0.0, context, deps)
	var original_ponk := state.magnetic_cooldown_seconds
	var original_biyeon: float = state.biyeon.wind_cooldown
	state.ure.thunder_cooldown = 0.0
	state.update(0.0, context, deps)
	_check(state.ure.strikes.size() == 3, "three fixed preview positions")
	_check(not status.has_status("player", "stun"), "warning has no collision")
	var first_x: float = state.ure.strikes[0]["x"]
	context["player_pos"] = Vector2(0.0, 690.0)
	_advance(state, 1.05, context, deps)
	_check(float(state.ure.strikes[0]["x"]) == first_x, "preview never follows the player")
	_check(bool(state.ure.strikes[0]["fired"]) and not bool(state.ure.strikes[1]["fired"]), "three beats fire in sequence")
	_check(not status.has_status("player", "stun"), "escaping the marked lane avoids thunder")
	context["player_pos"] = Vector2(302.5, 690.0)
	_advance(state, 0.9, context, deps)
	_check(status.has_status("player", "stun"), "active thunder applies real status")
	var thunder_context: Dictionary = status.get_actor_draw_context()
	_check(bool(thunder_context.get("status_player_electric_stun_active", false)) and bool(thunder_context.get("status_player_stun_stars_suppressed", false)), "thunder stun publishes the electric read and suppresses stun stars")
	_check(not status.has_status("player", "slow"), "thunder is a stun, never a slow")
	_check(is_equal_approx(float(thunder_context.get("status_player_stun_remaining_frames", 0.0)), 30.0), "thunder hit stuns 0.5s")
	_check(audio.playing and audio.plays == 1 and audio.stops == 0, "thunder shock starts the shared electric loop once")
	state.update(0.05, context, deps)
	_check(audio.plays == 1, "loop is edge-triggered, not re-played per frame")
	# Ticking the real status clock past the stun must release the loop.
	status.update(31.0, context, deps)
	state.update(0.05, context, deps)
	_check(not audio.playing and audio.stops == 1, "loop stops when the shock status expires")
	state.update(0.05, context, deps)
	_check(audio.stops == 1, "stop is edge-triggered so a boss-side shock loop is not cut every frame")
	_check(state.magnetic_cooldown_seconds == original_ponk and state.biyeon.wind_cooldown == original_biyeon, "other floor 4 bosses remain idle")
	state.reset_round()
	_check(not status.has_status("player", "stun") and state.ure.strikes.is_empty(), "round reset clears owned thunder and status")
	context["active_item_boss_skill_immune"] = true
	state.ure.thunder_cooldown = 0.0
	state.update(0.0, context, deps)
	_advance(state, 2.0, context, deps)
	_check(not status.has_status("player", "stun"), "skill immunity blocks thunder")
	state.reset()
	var parry := ParryRuntime.new()
	deps["runtime_perk_state"] = parry
	state.ure.thunder_cooldown = 0.0
	state.ure.wave_cooldown = 0.0
	state.ure.counter_cooldown = 0.0
	state.update(0.0, context, deps)
	_check(parry.ids.size() == 3 and state.ure.strikes.is_empty() and state.ure.wave_warning == 0.0 and state.ure.counter_remaining == 0.0, "all three automatic activations traverse parry gate")

func _test_wave_production() -> void:
	var context := _context()
	var background := Background.new()
	var status := Status.new()
	var state := State.new()
	var deps := {"stage4_ponk_skill_state": state, "status_effect_state": status, "motion_stepper": Stepper.new()}
	state.update(0.0, context, deps)
	state.ure.wave_cooldown = 0.0
	state.update(0.0, context, deps)
	_check(state.ure.wave_warning == 0.7 and not state.ure.wave_active, "wave starts with full warning")
	_check(state.query_ure_wave_collision(Vector2(380.0, 300.0), Vector2(380.0, 0.0), Vector2(0.0, -600.0), 16.0).is_empty(), "warning cannot intercept ball")
	_advance(state, 0.75, context, deps)
	_check(state.ure.wave_active, "warning spawns real wave")
	state.ure.wave_y = 350.0
	state.ure.wave_prev_y = 350.0
	var pending: Dictionary = state.query_ure_wave_collision(Vector2(380.0, 600.0), Vector2(380.0, 200.0), Vector2(0.0, -600.0), 16.0)
	_check(not pending.is_empty() and state.ure.wave_active, "query is pure")
	var scene := {"ball_pos": Vector2(380.0, 600.0), "ball_vel": Vector2(0.0, -600.0)}
	Processor.new().step_motion(scene, 1.0, context, deps, {})
	_check(not state.ure.wave_active and state.ure.waves_blocked == 1, "real ball pipeline commits wave interception")
	_check((scene["ball_vel"] as Vector2).is_equal_approx(Vector2(0.0, -600.0)), "interception preserves ball speed and direction")
	_check(not state.commit_ure_wave_collision(pending), "consumed wave cannot commit twice")
	state.ure.wave_active = true
	state.ure.wave_y = 665.0
	state.ure.wave_prev_y = 665.0
	state.update(0.1, context, deps)
	_check(state.ure.wave_player_pending and not status.has_status("player", "stun"), "player impact waits for ball interception phase")
	scene = {"ball_pos": Vector2(380.0, 640.0), "ball_vel": Vector2(0.0, 100.0)}
	Processor.new().step_motion(scene, 1.0, context, deps, {})
	background.resolve_ball_collision(scene, context, deps)
	_check(not status.has_status("player", "stun"), "ball interception wins simultaneous player contact")
	state.ure.wave_active = true
	state.ure.wave_player_pending = true
	background.resolve_ball_collision({}, context, deps)
	_check(status.has_status("player", "stun") and not status.has_status("player", "slow") and not state.ure.wave_active, "unblocked wave applies player electric stun once, not a slow")
	var wave_context: Dictionary = status.get_actor_draw_context()
	_check(bool(wave_context.get("status_player_electric_stun_active", false)), "wave stun publishes the electric read")
	var wave_frames: float = float(wave_context.get("status_player_stun_remaining_frames", 0.0))
	_check(is_equal_approx(wave_frames, 48.0) and wave_frames > 30.0, "missed wave stuns 0.8s, longer than a thunder hit")
	var wave_audio := ShockAudio.new()
	deps["audio"] = wave_audio
	state.update(0.05, context, deps)
	_check(wave_audio.playing and wave_audio.plays == 1, "missed wave starts the shared electric loop")
	state.reset_round()
	_check(not status.has_status("player", "stun"), "reset clears owned electric stun")
	_check(not wave_audio.playing and wave_audio.stops == 1, "round reset stops the electric loop")
	# Negative leg: a plain stun from another source must not inherit the electric read.
	status.apply_status("player", "stun", 12.0, {"cleansable": true}, "plain_probe")
	var plain_context: Dictionary = status.get_actor_draw_context()
	_check(bool(plain_context.get("status_player_stun_active", false)) and not bool(plain_context.get("status_player_electric_stun_active", false)), "plain stun stays non-electric")
	status.clear_status("player", "stun", "plain_probe")
	background.reset()

func _test_counter_and_boundaries() -> void:
	var context := _context()
	var status := Status.new()
	var state := State.new()
	var deps := {"stage4_ponk_skill_state": state, "status_effect_state": status}
	state.update(0.0, context, deps)
	state.ure.counter_cooldown = 0.0
	state.update(0.0, context, deps)
	_check(state.ure.counter_remaining == 2.4 and state.ure.strikes.is_empty(), "counter stance waits for real contact")
	PostHit.new().apply(Vector2(380.0, 75.0), Vector2(0.0, 10.0), 0.0, 0.0, false, false, false, context, deps, null)
	_check(state.ure.counter_consumed and state.ure.strikes.size() == 1, "production boss hit schedules one counter thunder")
	var cards: Array = state.get_hud_context()["stage4_ponk_boss_skill_hud_skills"]
	_check(bool(cards[2]["active"]) and not bool(cards[0]["active"]), "counter retaliation stays on its own HUD card")
	state.register_boss_hit(Vector2(0.0, 10.0), context, deps)
	_check(state.ure.strikes.size() == 1, "counter cannot repeat on second contact")
	var remaining: float = state.ure.counter_cooldown
	state.reset_round()
	_check(state.ure.counter_cooldown == remaining, "round reset preserves cooldown")
	state.ure.counter_cooldown = 0.0
	state.update(0.0, context, deps)
	_advance(state, 2.45, context, deps)
	_check(state.ure.weakness_remaining > 0.0 and status.has_status("boss", "slow"), "unanswered stance creates real boss vulnerability")
	state.reset()
	state.update(0.0, context, deps)
	state.ure.wave_active = true
	for key in state.ure.FREEZE_KEYS:
		context[key] = true
		var before: float = state.ure.clock_sec
		state.update(0.1, context, deps)
		_check(state.ure.clock_sec == before and not state.ure.collision_enabled, "freeze preserves hazards and stops collision: " + key)
		context.erase(key)
		state.update(0.0, context, deps)
	context["active_item_boss_skill_cooldown_paused"] = true
	var cooldown: float = state.ure.thunder_cooldown
	state.update(0.1, context, deps)
	_check(state.ure.thunder_cooldown == cooldown, "cooldown pause preserves timer")
	context.erase("active_item_boss_skill_cooldown_paused")
	context["boss_stun_timer"] = 1.0
	state.update(0.1, context, deps)
	_check(not state.ure.wave_active and not state.ure.collision_enabled, "boss stun cancels hazards")
	context.erase("boss_stun_timer")
	context["waiting_for_serve"] = true
	state.update(0.1, context, deps)
	_check(not state.ure.collision_enabled, "serve wait disables collision")
	context["stage_boss_variant"] = "biyeon"
	state.update(0.0, context, deps)
	_check(state.variant == "biyeon" and state.ure.strikes.is_empty(), "switch restores Biyeon and retires Ure")

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

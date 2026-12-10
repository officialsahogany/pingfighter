extends SceneTree

const Stage4State := preload("res://scripts/stages/stage4/stage4_boss_variant_skill_state.gd")
const Stage4PonkAudio := preload("res://scripts/audio/stage4_ponk_audio.gd")
const GameAudio := preload("res://scripts/audio/game_audio.gd")
const MotionProcessor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const MotionStepper := preload("res://scripts/ball/ball_motion_stepper.gd")
const BallUpdateController := preload("res://scripts/ball/ball_update_controller.gd")
const BallPhysics := preload("res://scripts/ball/ball_physics.gd")
const Stage4PillarBackground := preload("res://scripts/stages/stage4/stage4_pillar_background.gd")
const StatusState := preload("res://scripts/status/status_effect_state.gd")
var failures: Array[String] = []
var checks := 0


class _WindAudioSpy:
	extends RefCounted
	var wind_curve_calls := 0
	var azure_vortex_calls := 0
	var vortex_toss_calls := 0
	var wind_veil_calls := 0
	var cutin_calls := 0
	func play_stage4_biyeon_wind_curve() -> void:
		wind_curve_calls += 1
	func play_stage4_biyeon_azure_vortex() -> void:
		azure_vortex_calls += 1
	func play_stage4_biyeon_vortex_toss() -> void:
		vortex_toss_calls += 1
	func play_stage4_biyeon_wind_veil() -> void:
		wind_veil_calls += 1
	func play_full_skill_cutin() -> void:
		cutin_calls += 1


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_wind_production_path()
	_test_azure_vortex_ultimate_path()
	_test_azure_vortex_real_ball_update_controller_no_freeze()
	_test_wind_veil_flight_and_lifecycle()
	_test_enraged_crimson_variants()
	if failures.is_empty():
		print("stage4_biyeon_combat_smoke: ok checks=%d" % checks)
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("stage4_biyeon_combat_smoke: FAIL count=%d" % failures.size())
		quit(1)


func _context() -> Dictionary:
	return {
		"current_stage": 4,
		"stage_boss_variant": "biyeon",
		"ball_active": true,
		"waiting_for_serve": false,
		"ball_pos": Vector2(380.0, 420.0),
		"ball_vel": Vector2(0.0, -10.0),
		"ball_size": 16.0,
		"width": 760.0,
		"height": 750.0,
		"player_pos": Vector2(302.5, 690.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
	}


func _state(context: Dictionary, deps: Dictionary = {}) -> RefCounted:
	var state := Stage4State.new()
	state.update(0.0, context, deps)
	return state


func _advance(state: RefCounted, seconds: float, context: Dictionary, deps: Dictionary = {}) -> void:
	for _index in range(int(ceil(seconds / 0.05))):
		state.update(0.05, context, deps)


func _test_wind_production_path() -> void:
	var context := _context()
	var state := _state(context)
	var audio_spy := _WindAudioSpy.new()
	var deps := {"stage4_ponk_skill_state": state, "motion_stepper": MotionStepper.new(), "audio": audio_spy}
	var processor := MotionProcessor.new()
	state.biyeon.wind_cooldown = 0.0
	state.update(0.0, context, deps)
	_check(state.biyeon.wind_remaining == 4.0, "wind must begin with a full one-second warning")
	var warning_scene := {"ball_pos": Vector2(200.0, 300.0), "ball_vel": Vector2(0.0, 100.0)}
	processor.step_motion(warning_scene, 1.0, context, deps, {})
	_check((warning_scene["ball_vel"] as Vector2).x == 0.0, "warning cannot redirect the ball")
	_check(audio_spy.wind_curve_calls == 0, "warning crossing must not play wind curve SFX")
	_advance(state, 1.05, context, deps)
	var scene := {"ball_pos": Vector2(200.0, 300.0), "ball_vel": Vector2(0.0, 600.0)}
	processor.step_motion(scene, 1.0, context, deps, {})
	var velocity: Vector2 = scene["ball_vel"]
	_check(velocity.x > 0.0 and velocity.y > 0.0, "actual movement pipeline must redirect toward the wind")
	_check(is_equal_approx(velocity.length(), 600.0), "wind must preserve speed")
	_check(state.biyeon.wind_contacts == 1, "wind commit must occur exactly once")
	_check(audio_spy.wind_curve_calls == 1, "active wind contact must play wind curve SFX exactly once")
	var s4_audio := Stage4PonkAudio.new()
	_check(s4_audio.get_cue_ids().has("biyeon_wind_curve"), "Stage4PonkAudio must register biyeon_wind_curve")
	_check(str(s4_audio.get_spec("biyeon_wind_curve").get("path", "")) == "res://assets/sounds/stage4_biyeon_wind_curve_v1.wav", "biyeon_wind_curve must point to v1 wav")
	_check(s4_audio.get_cue_ids().has("biyeon_azure_vortex"), "Stage4PonkAudio must register biyeon_azure_vortex")
	_check(str(s4_audio.get_spec("biyeon_azure_vortex").get("path", "")) == "res://assets/sounds/stage4_biyeon_azure_vortex_v1.wav", "biyeon_azure_vortex must point to v1 wav")
	_check(s4_audio.get_cue_ids().has("biyeon_vortex_toss"), "Stage4PonkAudio must register biyeon_vortex_toss")
	_check(str(s4_audio.get_spec("biyeon_vortex_toss").get("path", "")) == "res://assets/sounds/stage4_biyeon_vortex_toss_v1.wav", "biyeon_vortex_toss must point to v1 wav")
	_check(s4_audio.get_cue_ids().has("biyeon_wind_veil"), "Stage4PonkAudio must register biyeon_wind_veil")
	_check(str(s4_audio.get_spec("biyeon_wind_veil").get("path", "")) == "res://assets/sounds/stage4_biyeon_wind_veil_v1.wav", "biyeon_wind_veil must point to v1 wav")
	var game_audio := GameAudio.new()
	_check(game_audio.has_method("play_stage4_biyeon_wind_curve"), "GameAudio must expose play_stage4_biyeon_wind_curve")
	_check(game_audio.has_method("play_stage4_biyeon_azure_vortex"), "GameAudio must expose play_stage4_biyeon_azure_vortex")
	_check(game_audio.has_method("play_stage4_biyeon_vortex_toss"), "GameAudio must expose play_stage4_biyeon_vortex_toss")
	_check(game_audio.has_method("play_stage4_biyeon_wind_veil"), "GameAudio must expose play_stage4_biyeon_wind_veil")
	_check(state.biyeon.wind_curve_remaining > 0.0 and not state.biyeon.wind_deflections.is_empty(), "wind contact must arm billiard-spin curve and deflection FX")
	var pre_curve_angle := atan2(velocity.x, absf(velocity.y))
	var curve_scene := {"ball_pos": scene["ball_pos"], "ball_vel": velocity}
	for _tick in range(18):
		state.apply_ball_motion(curve_scene, context, {}, 1.0)
		curve_scene["ball_pos"] = (curve_scene["ball_pos"] as Vector2) + (curve_scene["ball_vel"] as Vector2) * (1.0 / 60.0)
	var curved_vel: Vector2 = curve_scene["ball_vel"]
	_check(atan2(curved_vel.x, absf(curved_vel.y)) > pre_curve_angle + deg_to_rad(18.0), "billiard-spin curve must bend trajectory further over flight")
	_check(is_equal_approx(curved_vel.length(), 600.0), "billiard-spin curve must preserve ball speed")
	_check(state.biyeon.wind_curve_trail.size() >= 2, "billiard-spin curve must record trail points for ribbon FX")
	var return_scene := {"ball_pos": Vector2(300.0, 680.0), "ball_vel": Vector2(100.0, -590.0)}
	state.apply_ball_motion(return_scene, context, {}, 1.0)
	_check(state.biyeon.wind_curve_remaining == 0.0, "reversing vertical direction on paddle hit must stop previous spin curve")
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


func _test_azure_vortex_ultimate_path() -> void:
	var context := _context()
	var audio_spy := _WindAudioSpy.new()
	var deps := {"motion_stepper": MotionStepper.new(), "audio": audio_spy}
	var state := _state(context, deps)
	deps["stage4_ponk_skill_state"] = state
	state.biyeon.wind_cooldown = 999.0
	state.biyeon.veil_cooldown = 999.0
	state.biyeon.vortex_cooldown = 0.0
	state.update(0.0, context, deps)
	_check(state.is_full_skill_cutin_active(), "Azure Vortex must open the boss ultimate skill cut-in")
	_check(audio_spy.cutin_calls == 1, "Azure Vortex must trigger full skill cut-in audio")
	_check(state.biyeon.vortex_slash_remaining > 0.0, "Azure Vortex must arm downward sword slash after cut-in")
	# Advance full skill cut-in to completion
	for _i in range(36):
		state.advance_full_skill_cutin(0.05)
	_check(not state.is_full_skill_cutin_active(), "boss cut-in must finish after duration")
	# Advance sword down-slash to spawn the lower tornado on left or right floor
	_advance(state, 0.35, context, deps)
	_check(state.biyeon.vortex_remaining > 0.0, "downward sword slash must spawn the bottom tornado")
	_check(audio_spy.azure_vortex_calls == 1, "spawning tornado must play dedicated Azure Vortex SFX")
	var start_pos: Vector2 = state.biyeon.vortex_pos
	var start_scale: float = state.biyeon.vortex_scale
	_check(start_scale < 0.6, "tornado must start small on left or right floor before growing")
	# Let the tornado grow and roam across the lower court
	context["player_pos"] = Vector2(-500.0, 690.0)
	_advance(state, 1.0, context, deps)
	_check(state.biyeon.vortex_scale > start_scale + 0.35, "tornado must grow larger as it roams")
	_check(state.biyeon.vortex_pos.distance_to(start_pos) > 80.0, "tornado must roam across the lower playfield")
	# Move player into the roaming tornado -> gentle wind-glide airborne toss with slow landing
	context["player_pos"] = Vector2(state.biyeon.vortex_pos.x - 77.5, 690.0)
	state.update(0.05, context, deps)
	_check(state.biyeon.vortex_player_toss_remaining > 0.0 and state.biyeon.vortex_player_toss_count == 1, "touching the tornado must launch the player airborne")
	_check(audio_spy.vortex_toss_calls == 1, "tossing player must play dedicated Vortex Toss SFX")
	var player_result := {"player_pos": context["player_pos"], "player_speed": 10.0}
	_advance(state, 0.45, context, deps)
	_check(state.apply_player_motion_override(player_result), "airborne toss must override player position")
	var mid_y: float = (player_result["player_pos"] as Vector2).y
	_check(mid_y < 600.0 and mid_y >= 555.0, "tossed player must follow a gentler gliding arc rather than a steep hop")
	_check(is_equal_approx(float(player_result["player_speed"]), 0.0), "tossed player loses direct horizontal speed control")
	# Verify slow, cushioned descent near landing (~0.90s into 1.05s glide)
	_advance(state, 0.40, context, deps)
	_check(state.apply_player_motion_override(player_result), "tossed player must still be gently descending near landing")
	var late_y: float = (player_result["player_pos"] as Vector2).y
	_check(late_y > mid_y and late_y < 689.5 and late_y > 650.0, "tossed player must settle down slowly near landing")
	# Ball entering tornado spins inside and launches back upward toward Biyeon
	var processor := MotionProcessor.new()
	var vpos: Vector2 = state.biyeon.vortex_pos
	var ball_scene := {"ball_pos": vpos - Vector2(0.0, 95.0), "ball_vel": Vector2(0.0, 140.0)}
	processor.step_motion(ball_scene, 1.0, context, deps, {})
	_check(state.biyeon.vortex_ball_contacts == 1 and state.biyeon.vortex_ball_spin_remaining > 0.0, "ball touching tornado must be captured into whirl spin")
	_check(audio_spy.vortex_toss_calls == 2, "capturing ball in tornado must play dedicated Vortex Toss SFX")
	var spin_scene := {"ball_pos": ball_scene["ball_pos"], "ball_vel": Vector2.ZERO}
	var saw_spinning := false
	var saw_launched := false
	for _step in range(35):
		state.apply_ball_motion(spin_scene, context, deps, 1.0)
		if bool(spin_scene.get("stage4_biyeon_vortex_spinning", false)):
			saw_spinning = true
		if bool(spin_scene.get("stage4_biyeon_vortex_launched", false)):
			saw_launched = true
			break
	_check(saw_spinning and saw_launched, "captured ball must whirl around and then launch out")
	_check((spin_scene["ball_vel"] as Vector2).y < 0.0, "tornado must relaunch the ball back upward toward Biyeon")
	_check(state.biyeon.vortex_ball_reentry_cd > 0.0, "reentry cooldown prevents instant recapture")
	# Skill immunity blocks player toss
	state.reset_round()
	state.update(0.0, context, deps)
	state.biyeon.vortex_remaining = 2.0
	state.biyeon.vortex_pos = Vector2(380.0, 620.0)
	context["boss_skill_immune"] = true
	state.update(0.05, context, deps)
	_check(state.biyeon.vortex_player_toss_remaining == 0.0, "skill immunity prevents vortex player toss")


func _test_azure_vortex_real_ball_update_controller_no_freeze() -> void:
	# Regression test for ball freezing permanently in mid-air after entering Azure Vortex:
	# runs the real production BallUpdateController.update_ball() across consecutive frames,
	# persisting snapshot.skip_ball_motion_step / ball_pos / ball_vel just like main.gd.
	var context := _context()
	context["player_pos"] = Vector2(-500.0, 690.0)
	context["ball_pos"] = Vector2(380.0, 500.0)
	context["previous_ball_pos"] = Vector2(380.0, 500.0)
	context["ball_vel"] = Vector2(0.0, 12.0)
	context["skip_ball_motion_step"] = false
	context["ball_impact_boost"] = 1.0
	var audio_spy := _WindAudioSpy.new()
	var state := _state(context, {"audio": audio_spy})
	var bg := Stage4PillarBackground.new()
	bg.set("stage4_ponk_skill_state", state)
	var controller := BallUpdateController.new()
	var deps := {
		"stage4_ponk_skill_state": state,
		"stage_background": bg,
		"ball_physics": BallPhysics.new(),
		"motion_stepper": MotionStepper.new(),
		"audio": audio_spy,
	}
	state.biyeon.wind_cooldown = 999.0
	state.biyeon.veil_cooldown = 999.0
	state.biyeon.vortex_cooldown = 999.0
	state.biyeon.vortex_remaining = 3.5
	state.biyeon.vortex_scale = 1.0
	state.biyeon.vortex_pos = Vector2(380.0, 610.0)
	state.update(0.0, context, deps)
	var saw_capture := false
	var spin_frames := 0
	var saw_skip_true := false
	var saw_launch := false
	for _frame in range(45):
		state.update(1.0 / 60.0, context, deps)
		var result: Dictionary = controller.update(1.0 / 60.0, context, deps, {})
		var snap: Dictionary = result.get("snapshot", {})
		for k in ["ball_pos", "previous_ball_pos", "ball_vel", "skip_ball_motion_step", "ball_impact_boost"]:
			if snap.has(k):
				context[k] = snap[k]
		if bool(snap.get("skip_ball_motion_step", false)):
			saw_skip_true = true
		if state.biyeon.vortex_ball_contacts > 0:
			saw_capture = true
		if bool(snap.get("stage4_biyeon_vortex_spinning", false)):
			spin_frames += 1
		if bool(snap.get("stage4_biyeon_vortex_launched", false)):
			saw_launch = true
			break
	_check(saw_capture, "real BallUpdateController must capture ball entering Azure Vortex")
	_check(not saw_skip_true, "Azure Vortex spin must never set skip_ball_motion_step=true (prevents BallUpdateController deadlock)")
	_check(spin_frames >= 10, "real BallUpdateController must advance spin across multiple frames without stalling")
	_check(saw_launch, "real BallUpdateController must release and launch the ball after vortex spin completes")
	var out_vel: Vector2 = context.get("ball_vel", Vector2.ZERO)
	_check(out_vel.y < 0.0 and out_vel.length() >= 10.0, "launched ball must have strong upward non-zero velocity")
	# Edge case 1: Boss stun mid-spin must force-release the captured ball instead of leaving velocity at ZERO
	state.biyeon.vortex_remaining = 3.0
	state.biyeon.vortex_ball_spin_remaining = 0.30
	state.biyeon.vortex_ball_saved_speed = 13.0
	state.biyeon.vortex_pos = Vector2(380.0, 610.0)
	context["boss_stun_timer"] = 1.0
	state.update(0.05, context, deps)
	var stun_scene := {"ball_pos": Vector2(380.0, 610.0), "ball_vel": Vector2.ZERO, "skip_ball_motion_step": false}
	_check(state.apply_ball_motion(stun_scene, context, deps, 1.0), "boss stun mid-spin must immediately release captured ball")
	_check((stun_scene["ball_vel"] as Vector2).length() >= 10.0 and not bool(stun_scene.get("skip_ball_motion_step", true)), "stun-released ball must resume moving with non-zero velocity")
	context.erase("boss_stun_timer")
	# Edge case 2: Tornado expiring mid-spin must immediately release the ball
	state.update(0.0, context, deps)
	state.biyeon.vortex_remaining = 0.0
	state.biyeon.vortex_ball_spin_remaining = 0.25
	state.biyeon.vortex_ball_saved_speed = 12.0
	var expire_scene := {"ball_pos": Vector2(380.0, 610.0), "ball_vel": Vector2.ZERO, "skip_ball_motion_step": false}
	_check(state.apply_ball_motion(expire_scene, context, deps, 1.0), "tornado expiry mid-spin must release captured ball")
	_check((expire_scene["ball_vel"] as Vector2).y < 0.0 and (expire_scene["ball_vel"] as Vector2).length() >= 10.0, "expiry-released ball must launch upward with non-zero velocity")


func _test_wind_veil_flight_and_lifecycle() -> void:
	var context := _context()
	var audio_spy := _WindAudioSpy.new()
	var deps := {"audio": audio_spy}
	var state := _state(context, deps)
	var ponk_start: float = state.magnetic_cooldown_seconds
	state.biyeon.wind_cooldown = 999.0
	state.biyeon.vortex_cooldown = 999.0
	state.biyeon.veil_cooldown = 0.0
	state.update(0.0, context, deps)
	_check(state.biyeon.veil_remaining > 0.0 and state.biyeon.cast_remaining > 0.0, "Wind Veil must activate with cast pose")
	_check(audio_spy.wind_veil_calls == 1, "Wind Veil must play dedicated Wind Veil SFX")
	_check(is_equal_approx(state.get_boss_ai_speed_multiplier(), 1.5), "Wind Veil must grant +50% boss movement speed while active")
	_advance(state, 0.45, context)
	_check(state.biyeon.veil_offset_y > 20.0 and state.biyeon.veil_offset_y <= 200.0, "Wind Veil must fly Biyeon vertically within Serin-class height range")
	var boss_result := {"boss_pos": Vector2(330.0, 25.0), "boss_vel": 0.0}
	_check(state.apply_boss_motion_override(boss_result), "active Wind Veil must apply vertical boss flight offset")
	_check((boss_result["boss_pos"] as Vector2).y > 45.0, "boss_pos.y must follow Wind Veil flight depth")
	_check(state.magnetic_cooldown_seconds == ponk_start and not state.magnetic_active, "Biyeon cannot tick or cast Ponk skills")
	var before_cd: float = state.biyeon.veil_cooldown
	state.reset_round()
	_check(is_equal_approx(state.get_boss_ai_speed_multiplier(), 1.0), "inactive Wind Veil restores normal 1.0x boss speed")
	_check(state.biyeon.veil_cooldown == before_cd and state.biyeon.veil_remaining == 0.0 and state.biyeon.veil_offset_y == 0.0, "round boundary preserves cooldown while landing Biyeon")
	context["active_item_boss_skill_cooldown_paused"] = true
	state.update(0.1, context)
	_check(state.biyeon.veil_cooldown == before_cd, "cooldown pause must preserve the timer")
	context.erase("active_item_boss_skill_cooldown_paused")
	context["boss_stun_timer"] = 1.0
	state.update(0.1, context)
	_check(not state.biyeon.collision_enabled, "real boss disable must cancel hazards")
	context.erase("boss_stun_timer")
	context["waiting_for_serve"] = true
	state.update(0.1, context)
	_check(not state.biyeon.collision_enabled and state.biyeon.vortex_remaining == 0.0, "serve wait has no hazards")
	context["stage_boss_variant"] = "ponk"
	state.update(0.0, context)
	_check(state.variant == "ponk" and not state.get_hud_context()["stage4_ponk_boss_skill_hud_skills"][0]["id"].begins_with("biyeon"), "variant switch restores Ponk HUD")


func _test_enraged_crimson_variants() -> void:
	# Enraged Biyeon (enraged_boss_active=true):
	# 1) Crimson Crosswind: wild 2-phase S-whip snake curve (breaks hard in wind dir, then whips sharply back)
	# 2) Crimson Azure Vortex: 1.5x larger radius + hurls player dramatically farther across the arena
	# 3) Crimson Wind Veil: extended 8.0s duration (vs calm 5.0s)
	var context := _context()
	context["width"] = 1334.0
	context["enraged_boss_active"] = true
	var audio_spy := _WindAudioSpy.new()
	var deps := {"motion_stepper": MotionStepper.new(), "audio": audio_spy}
	var state := _state(context, deps)
	deps["stage4_ponk_skill_state"] = state
	var processor := MotionProcessor.new()

	# 1) Enraged Crimson Crosswind S-whip snake curve
	state.biyeon.vortex_cooldown = 999.0
	state.biyeon.veil_cooldown = 999.0
	state.biyeon.wind_cooldown = 0.0
	state.update(0.0, context, deps)
	_check(state.biyeon.wind_enraged, "enraged crosswind must flag crimson wind_enraged")
	_advance(state, 1.05, context, deps)
	var wind_scene := {"ball_pos": Vector2(667.0, 300.0), "ball_vel": Vector2(0.0, 600.0)}
	processor.step_motion(wind_scene, 1.0, context, deps, {})
	_check(state.biyeon.wind_curve_enraged and is_equal_approx(state.biyeon.wind_curve_duration, 0.50), "enraged crosswind contact arms 0.50s crimson snake-whip curve")
	var peak_pos_angle := -999.0
	var final_angle := 0.0
	for _tick in range(32):
		state.apply_ball_motion(wind_scene, context, deps, 1.0)
		var v: Vector2 = wind_scene["ball_vel"]
		var ang := rad_to_deg(atan2(v.x, absf(v.y)))
		peak_pos_angle = maxf(peak_pos_angle, ang)
		final_angle = ang
		wind_scene["ball_pos"] = (wind_scene["ball_pos"] as Vector2) + v * (1.0 / 60.0)
	_check(peak_pos_angle >= 45.0, "enraged crimson crosswind phase 1 must break sharply in wind direction (got %.1f)" % peak_pos_angle)
	_check(final_angle <= -15.0 and (peak_pos_angle - final_angle) >= 65.0, "enraged crimson crosswind phase 2 must counter-whip back into a wild S-curve (peak=%.1f final=%.1f)" % [peak_pos_angle, final_angle])
	_check(is_equal_approx((wind_scene["ball_vel"] as Vector2).length(), 600.0), "enraged crimson crosswind must preserve ball speed")

	# 2) Enraged Crimson Vortex: 1.5x size + farther player toss
	state.biyeon.wind_remaining = 0.0
	state.biyeon.cast_remaining = 0.0
	state.biyeon.vortex_cooldown = 0.0
	state.update(0.0, context, deps)
	state.cancel_full_skill_cutin()
	_advance(state, 0.35, context, deps)
	context["player_pos"] = Vector2(-500.0, 690.0)
	_advance(state, 1.20, context, deps)
	var draw_ctx: Dictionary = state.get_actor_draw_context().get("stage4_biyeon", {})
	_check(bool(draw_ctx.get("vortex_enraged", false)), "enraged vortex must publish crimson flag to FX host")
	_check(is_equal_approx(float(draw_ctx.get("vortex_size_mult", 0.0)), 1.5), "enraged vortex must scale to 1.5x size")
	_check(float(draw_ctx.get("vortex_radius", 0.0)) >= 135.0, "enraged full-grown vortex radius must be ~141px (1.5x of 94px)")
	# Place tornado on left side of 1334px arena and step player in -> must throw far across to right side
	state.biyeon.vortex_pos = Vector2(280.0, 615.0)
	context["player_pos"] = Vector2(280.0 - 77.5, 688.0)
	state.update(0.05, context, deps)
	var toss_dist := absf((state.biyeon.vortex_player_toss_target_x + 77.5) - 280.0)
	_check(toss_dist >= 480.0, "enraged crimson vortex must hurl player dramatically farther across the arena (dist=%.1f)" % toss_dist)
	_check(is_equal_approx(state.biyeon.vortex_player_toss_duration, 1.25), "enraged vortex toss uses smoother 1.25s long-range glide")

	# 3) Enraged Wind Veil: 8.0s duration (vs calm 5.0s)
	state.biyeon.vortex_slash_remaining = 0.0
	state.biyeon.vortex_remaining = 0.0
	state.biyeon.cast_remaining = 0.0
	state.biyeon.veil_cooldown = 0.0
	state.update(0.0, context, deps)
	_check(state.biyeon.veil_enraged and is_equal_approx(state.biyeon.veil_remaining, 8.0), "enraged Wind Veil must last 8.0 seconds")
	_check(is_equal_approx(state.get_boss_ai_speed_multiplier(), 1.5), "enraged Wind Veil keeps 1.5x move speed multiplier")


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

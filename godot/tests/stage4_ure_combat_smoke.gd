extends SceneTree

const State := preload("res://scripts/stages/stage4/stage4_boss_variant_skill_state.gd")
const Status := preload("res://scripts/status/status_effect_state.gd")
const Background := preload("res://scripts/stages/stage4/stage4_pillar_background.gd")
const Stage4PonkAudio := preload("res://scripts/audio/stage4_ponk_audio.gd")
var failures: Array[String] = []
var checks := 0


class ShockAudio:
	extends RefCounted
	var plays := 0
	var stops := 0
	var playing := false
	var cast_plays := 0
	var strike_beats: Array[int] = []
	var res_cast_plays := 0
	var res_blink_plays := 0
	var res_blink_steps: Array[int] = []
	var dom_deploy_plays := 0
	var dom_pulse_beats: Array[int] = []
	var cutin_plays := 0
	func sync_electric_shock_loop(active: bool) -> void:
		if active:
			plays += 1
		else:
			stops += 1
		playing = active
	func play_stage4_ure_triple_thunder_cast() -> void:
		cast_plays += 1
	func play_stage4_ure_triple_thunder_strike(beat_index: int = -1) -> void:
		strike_beats.append(beat_index)
	func play_stage4_ure_resonance_cast() -> void:
		res_cast_plays += 1
	func play_stage4_ure_resonance_blink(chain_step: int = 0) -> void:
		res_blink_plays += 1
		res_blink_steps.append(chain_step)
	func play_stage4_ure_domain_deploy() -> void:
		dom_deploy_plays += 1
	func play_stage4_ure_domain_pulse(beat_index: int = -1) -> void:
		dom_pulse_beats.append(beat_index)
	func play_full_skill_cutin() -> void:
		cutin_plays += 1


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
	_test_thunder_homing_barrage()
	_test_resonance_production()
	_test_domain_and_boundaries()
	_test_enraged_ure_upgrades()
	if failures.is_empty():
		print("stage4_ure_combat_smoke: ok checks=%d" % checks)
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("stage4_ure_combat_smoke: FAIL count=%d" % failures.size())
		quit(1)


func _context() -> Dictionary:
	return {"current_stage": 4, "stage_boss_variant": "ure", "ball_active": true, "waiting_for_serve": false, "ball_pos": Vector2(380.0, 260.0), "ball_vel": Vector2(0.0, 10.0), "ball_size": 16.0, "width": 760.0, "height": 750.0, "player_pos": Vector2(302.5, 690.0), "player_paddle_size": Vector2(155.0, 50.0), "boss_pos": Vector2(330.0, 25.0), "boss_paddle_size": Vector2(100.0, 40.0)}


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
	state.ure.force_next_thunder_homing = -1
	state.ure.thunder_cooldown = 0.0
	state.update(0.0, context, deps)
	_check(state.ure.strikes.size() == 3, "three fixed preview positions")
	_check(is_equal_approx(state.ure.thunder_cast_remaining, 0.9) and state.get_boss_ai_speed_multiplier() == 0.0, "triple thunder locks Ure in place for 0.9s cast ritual")
	var boss_res := {"boss_pos": Vector2(450.0, 25.0), "boss_vel": 12.0}
	_check(state.apply_boss_motion_override(boss_res) and (boss_res["boss_pos"] as Vector2).is_equal_approx(Vector2(330.0, 25.0)) and float(boss_res["boss_vel"]) == 0.0, "boss motion override pins Ure at exact cast origin during 0.9s sheet")
	_check(audio.cast_plays == 1, "triple thunder cast triggers dedicated thunder drum SFX")
	_check(not status.has_status("player", "stun"), "warning has no collision")
	var first_x: float = state.ure.strikes[0]["x"]
	context["player_pos"] = Vector2(0.0, 690.0)
	_advance(state, 1.05, context, deps)
	_check(state.ure.thunder_cast_remaining == 0.0 and state.get_boss_ai_speed_multiplier() == 1.0, "movement lock releases cleanly after 0.9s cast sheet finishes")
	_check(float(state.ure.strikes[0]["x"]) == first_x, "preview never follows the player")
	_check(bool(state.ure.strikes[0]["fired"]) and not bool(state.ure.strikes[1]["fired"]), "three beats fire in sequence")
	_check(audio.strike_beats == [0], "first beat triggers dedicated thunder strike SFX with beat 0")
	_check(not status.has_status("player", "stun"), "escaping the marked lane avoids thunder")
	context["player_pos"] = Vector2(302.5, 690.0)
	_advance(state, 0.9, context, deps)
	_check(audio.strike_beats == [0, 1], "second beat triggers dedicated thunder strike SFX with beat 1")
	_check(Stage4PonkAudio.CUE_IDS.has("ure_triple_thunder_cast") and Stage4PonkAudio.CUE_IDS.has("ure_triple_thunder_strike"), "stage4 audio manifest registers Ure triple thunder cues")
	_check(status.has_status("player", "stun"), "active thunder applies real status")
	var thunder_context: Dictionary = status.get_actor_draw_context()
	_check(bool(thunder_context.get("status_player_electric_stun_active", false)) and bool(thunder_context.get("status_player_stun_stars_suppressed", false)), "thunder stun publishes the electric read and suppresses stun stars")
	_check(not status.has_status("player", "slow"), "thunder is a stun, never a slow")
	_check(is_equal_approx(float(thunder_context.get("status_player_stun_remaining_frames", 0.0)), 30.0), "thunder hit stuns 0.5s")
	_check(audio.playing and audio.plays == 1 and audio.stops == 0, "thunder shock starts the shared electric loop once")
	state.update(0.05, context, deps)
	_check(audio.plays == 1, "loop is edge-triggered, not re-played per frame")
	status.update(31.0, context, deps)
	state.update(0.05, context, deps)
	_check(not audio.playing and audio.stops == 1, "loop stops when the shock status expires")
	state.update(0.05, context, deps)
	_check(audio.stops == 1, "stop is edge-triggered so a boss-side shock loop is not cut every frame")
	_check(state.magnetic_cooldown_seconds == original_ponk and state.biyeon.wind_cooldown == original_biyeon, "other floor 4 bosses remain idle")
	state.reset_round()
	_check(not status.has_status("player", "stun") and state.ure.strikes.is_empty(), "round reset clears owned thunder and status")
	context["active_item_boss_skill_immune"] = true
	state.ure.force_next_thunder_homing = -1
	state.ure.thunder_cooldown = 0.0
	state.update(0.0, context, deps)
	_advance(state, 2.0, context, deps)
	_check(not status.has_status("player", "stun"), "skill immunity blocks thunder")
	state.reset()
	var parry := ParryRuntime.new()
	deps["runtime_perk_state"] = parry
	state.ure.thunder_cooldown = 0.0
	state.ure.resonance_cooldown = 0.0
	state.ure.domain_cooldown = 0.0
	state.update(0.0, context, deps)
	_check(parry.ids == ["ure_triple_thunder", "ure_thunder_resonance", "ure_storm_drum_domain"] and state.ure.strikes.is_empty() and state.ure.resonance_remaining == 0.0 and state.ure.domain_remaining == 0.0, "all three automatic activations traverse parry gate")


func _test_thunder_homing_barrage() -> void:
	var context := _context()
	var status := Status.new()
	var audio := ShockAudio.new()
	var deps := {"status_effect_state": status, "audio": audio}
	var state := State.new()
	state.update(0.0, context, deps)
	_check(is_equal_approx(state.ure.THUNDER_HOMING_CHANCE, 0.30) and state.ure.THUNDER_HOMING_TOTAL == 7 and is_equal_approx(state.ure.THUNDER_HOMING_INTERVAL, 0.15), "homing thunder barrage matches 30% chance, 7 strikes, 0.15s cadence")
	state.ure.force_next_thunder_homing = 1
	state.ure.thunder_cooldown = 0.0
	context["player_pos"] = Vector2(120.0, 690.0)
	state.update(0.0, context, deps)
	_check(state.ure.thunder_homing_active and state.ure.strikes.size() == 1 and state.ure.thunder_homing_remaining_spawns == 6, "homing proc plants 1st strike immediately and queues 6 more (7 total)")
	_check(is_equal_approx(float(state.ure.strikes[0]["x"]), 197.5), "1st homing strike tracks initial player center X")
	_check(is_equal_approx(state.ure.thunder_cast_remaining, 0.9) and state.get_boss_ai_speed_multiplier() == 0.0, "homing proc also holds 0.9s cast lock")

	var planted_xs: Array[float] = [float(state.ure.strikes[0]["x"])]
	for step_i in range(1, 7):
		var target_px := 120.0 + float(step_i) * 70.0
		context["player_pos"] = Vector2(target_px, 690.0)
		var prev_spawned: int = state.ure.thunder_homing_spawned_count
		_advance(state, 0.15, context, deps)
		_check(state.ure.thunder_homing_spawned_count == prev_spawned + 1, "homing strike %d plants on 0.15s cadence" % (step_i + 1))
		var newest: Dictionary = state.ure.strikes[state.ure.strikes.size() - 1]
		planted_xs.append(float(newest["x"]))
	_check(state.ure.thunder_homing_spawned_count == 7 and state.ure.thunder_homing_remaining_spawns == 0, "all 7 homing strikes planted cleanly")
	_check(planted_xs[6] > planted_xs[0] + 250.0, "homing strike positions actively chased moving player across court")
	_advance(state, 1.20, context, deps)
	_check(state.ure.strikes.is_empty() and not state.ure.thunder_homing_active and audio.strike_beats.size() == 7, "all 7 homing bolts fire and finish cleanly")

	state.ure.force_next_thunder_homing = 1
	state.ure.thunder_cooldown = 0.0
	state.update(0.0, context, deps)
	state.reset_round()
	_check(state.ure.thunder_homing_remaining_spawns == 0 and not state.ure.thunder_homing_active and state.ure.strikes.is_empty(), "round reset clears pending homing barrage")


func _test_resonance_production() -> void:
	var context := _context()
	var audio := ShockAudio.new()
	var background := Background.new()
	var state := State.new()
	var deps := {"stage4_ponk_skill_state": state, "audio": audio}
	state.update(0.0, context, deps)
	_check(state.ure.RESONANCE_MAX_CHAIN == 3 and is_equal_approx(state.ure.RESONANCE_CHAIN_CHANCE, 0.50), "resonance chain config matches 50% per step up to 3 blinks")
	state.ure.force_next_resonance_chain_count = 1
	state.ure.resonance_cooldown = 0.0
	state.update(0.0, context, deps)
	_check(state.ure.resonance_remaining > 0.0 and state.ure.resonance_blink_count == 0, "resonance arms lightning charge on ball")
	_check(audio.res_cast_plays == 1, "resonance arming triggers dedicated cast SFX")

	# Ascending ball should NOT trigger blink
	context["ball_pos"] = Vector2(380.0, 320.0)
	context["ball_vel"] = Vector2(0.0, -10.0)
	_advance(state, 0.35, context, deps)
	var up_scene := {"ball_pos": Vector2(380.0, 320.0), "ball_vel": Vector2(0.0, -10.0)}
	_check(not background.apply_ball_motion(up_scene, context, deps, 1.0) and state.ure.resonance_blink_count == 0, "ascending ball does not trigger downward zigzag blink")

	# Descending ball builds brief telegraph then snaps laterally with speed burst
	context["ball_pos"] = Vector2(380.0, 290.0)
	context["ball_vel"] = Vector2(1.0, 10.0)
	_advance(state, 0.35, context, deps)
	_check(state.ure.resonance_telegraph >= state.ure.RESONANCE_TELEGRAPH - 0.01, "descending ball completes blink telegraph")
	var down_scene := {"ball_pos": Vector2(380.0, 310.0), "ball_vel": Vector2(1.0, 10.0)}
	var blinked: bool = background.apply_ball_motion(down_scene, context, deps, 1.0)
	_check(blinked and state.ure.resonance_blink_count == 1 and state.ure.resonance_remaining == 0.0, "descending ball executes mid-court zigzag lightning blink")
	_check(audio.res_blink_plays == 1, "resonance blink triggers dedicated blink SFX")
	var dest: Vector2 = down_scene["ball_pos"]
	var new_vel: Vector2 = down_scene["ball_vel"]
	_check(absf(dest.x - 380.0) >= 120.0 and dest.x >= 95.0 and dest.x <= 665.0, "blink teleports laterally within safe court bounds")
	_check(new_vel.length() >= 13.5 and new_vel.y >= 8.0, "blink accelerates ball sharply downward without stall")
	_check(state.ure.resonance_flash_remaining > 0.4, "blink leaves glowing zigzag lightning trail")

	# Rally-by-rally 3-wave chain: 1 blink per descending wave -> waits for player return + Ure return -> Wave 2 -> Wave 3 (max 3)
	state.reset_round()
	state.update(0.0, context, deps)
	audio.res_blink_steps.clear()
	state.ure.force_next_resonance_chain_count = 3
	state.ure.resonance_cooldown = 0.0
	context["ball_pos"] = Vector2(380.0, 260.0)
	context["ball_vel"] = Vector2(0.5, 10.0)
	state.update(0.0, context, deps)
	_advance(state, 0.32, context, deps)
	var wave1_scene := {"ball_pos": Vector2(380.0, 300.0), "ball_vel": Vector2(0.5, 10.0)}
	_check(background.apply_ball_motion(wave1_scene, context, deps, 1.0), "rally wave 1 blink fires")
	_check(state.ure.resonance_waiting_return and state.ure.resonance_remaining > 0.0 and state.ure.resonance_chain_step == 1, "wave 1 keeps lightning charge waiting for rally return")
	# Must NOT blink a second time during the SAME downward wave
	var same_wave_scene := {"ball_pos": Vector2(380.0, 360.0), "ball_vel": Vector2(0.5, 11.0)}
	_advance(state, 0.32, context, deps)
	_check(not background.apply_ball_motion(same_wave_scene, context, deps, 1.0) and state.ure.resonance_chain_step == 1, "cannot double-blink within the same descending wave")

	# Player hits ball upward -> Ure returns ball downward -> Wave 2 blink fires!
	context["ball_pos"] = Vector2(380.0, 500.0)
	context["ball_vel"] = Vector2(0.0, -11.0)
	state.update(0.05, context, deps)
	_check(state.ure.resonance_saw_upward_return and state.ure.resonance_waiting_return, "upward player return arms rally transition")
	state.register_boss_hit(Vector2(0.0, 10.0), context, deps)
	_check(not state.ure.resonance_waiting_return and state.ure.resonance_remaining > 0.0, "Ure return re-arms resonance for rally wave 2")
	context["ball_pos"] = Vector2(380.0, 260.0)
	context["ball_vel"] = Vector2(0.5, 10.0)
	_advance(state, 0.32, context, deps)
	var wave2_scene := {"ball_pos": Vector2(380.0, 300.0), "ball_vel": Vector2(0.5, 10.0)}
	_check(background.apply_ball_motion(wave2_scene, context, deps, 1.0) and state.ure.resonance_chain_step == 2 and state.ure.resonance_waiting_return, "rally wave 2 blink fires and waits for wave 3")

	# Player returns upward -> Ure returns downward -> Wave 3 (final) blink fires and finishes!
	context["ball_pos"] = Vector2(380.0, 500.0)
	context["ball_vel"] = Vector2(0.0, -11.0)
	state.update(0.05, context, deps)
	context["ball_pos"] = Vector2(380.0, 260.0)
	context["ball_vel"] = Vector2(0.5, 10.0)
	_advance(state, 0.35, context, deps)
	var wave3_scene := {"ball_pos": Vector2(380.0, 300.0), "ball_vel": Vector2(0.5, 10.0)}
	_check(background.apply_ball_motion(wave3_scene, context, deps, 1.0) and state.ure.resonance_chain_step == 3, "rally wave 3 blink fires")
	_check(not state.ure.resonance_waiting_return and state.ure.resonance_remaining == 0.0 and audio.res_blink_steps == [0, 1, 2], "resonance terminates cleanly after max 3 rally blinks with ascending SFX")

	state.reset_round()
	_check(state.ure.resonance_remaining == 0.0 and state.ure.resonance_flash_remaining == 0.0 and state.ure.resonance_blink_bolts.is_empty(), "round reset clears resonance charge and trail")


func _test_domain_and_boundaries() -> void:
	var context := _context()
	var status := Status.new()
	var audio := ShockAudio.new()
	var background := Background.new()
	var state := State.new()
	var deps := {"stage4_ponk_skill_state": state, "status_effect_state": status, "audio": audio}
	state.update(0.0, context, deps)
	state.ure.domain_cooldown = 0.0
	state.update(0.0, context, deps)
	_check(state.is_full_skill_cutin_active() and audio.cutin_plays == 1, "storm drum domain opens full-screen boss skill cut-in and plays cut-in SFX")
	_check(state.ure.domain_remaining > 0.0 and state.ure.domain_pulses_fired == 0, "storm drum domain deploys cleanly")
	var cards: Array = state.get_hud_context()["stage4_ponk_boss_skill_hud_skills"]
	_check(bool(cards[2]["active"]) and str(cards[2]["id"]) == "ure_storm_drum_domain" and str(cards[1]["id"]) == "ure_thunder_resonance", "HUD publishes new Ure skill IDs and active state")
	for _ci in range(36):
		state.advance_full_skill_cutin(0.05)
	_check(not state.is_full_skill_cutin_active(), "storm drum domain cut-in completes cleanly")
	state.update(0.0, context, deps)
	_check(audio.dom_deploy_plays == 1, "domain deploy triggers dedicated deploy SFX as cut-in finishes")

	context["player_pos"] = Vector2(120.0, 690.0)
	_advance(state, 0.75, context, deps)
	var player_res := {"player_pos": Vector2(120.0, 690.0)}
	var pulled: bool = state.apply_player_motion_override(player_res)
	_check(pulled and (player_res["player_pos"] as Vector2).x > 120.0, "active domain magnetically pulls player toward center")

	var ball_scene := {"ball_pos": Vector2(260.0, 390.0), "ball_vel": Vector2(0.0, 11.0)}
	var ball_curved: bool = background.apply_ball_motion(ball_scene, context, deps, 1.0)
	_check(ball_curved and absf((ball_scene["ball_vel"] as Vector2).x) > 0.05 and (ball_scene["ball_vel"] as Vector2).y >= 5.6, "domain magnetically curves ball without vertical stall")

	_advance(state, 2.50, context, deps)
	_check(state.ure.domain_pulses_fired == 3, "storm drum domain fires all three rhythmic discharge pulses")
	_check(audio.dom_pulse_beats == [0, 1, 2], "domain pulses trigger dedicated pulse SFX for all 3 beats")
	_check(Stage4PonkAudio.CUE_IDS.has("ure_resonance_cast") and Stage4PonkAudio.CUE_IDS.has("ure_resonance_blink") and Stage4PonkAudio.CUE_IDS.has("ure_domain_deploy") and Stage4PonkAudio.CUE_IDS.has("ure_domain_pulse"), "stage4 audio manifest registers all 4 new Ure cues")
	var kick_scene := {"ball_pos": Vector2(380.0, 410.0), "ball_vel": Vector2(0.0, 11.0)}
	state.ure.domain_pending_ball_kick = 4.5
	background.apply_ball_motion(kick_scene, context, deps, 1.0)
	_check((kick_scene["ball_vel"] as Vector2).x > 3.0 and (kick_scene["ball_vel"] as Vector2).y >= 5.6, "pulse beat applies crisp horizontal ball deflection")

	var remaining: float = state.ure.domain_cooldown
	state.reset_round()
	_check(state.ure.domain_cooldown == remaining, "round reset preserves cooldown")
	_check(state.ure.domain_remaining == 0.0 and state.ure.domain_pulse_rings.is_empty(), "round reset clears domain")

	# Boundary checks: freeze, cooldown pause, boss stun, serve wait
	state.reset()
	state.update(0.0, context, deps)
	state.ure.domain_cooldown = 0.0
	state.update(0.0, context, deps)
	state.cancel_full_skill_cutin()
	state.update(0.0, context, deps)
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
	_check(state.ure.domain_remaining == 0.0 and not state.ure.collision_enabled, "boss stun cancels hazards")
	context.erase("boss_stun_timer")
	context["waiting_for_serve"] = true
	state.update(0.1, context, deps)
	_check(not state.ure.collision_enabled, "serve wait disables collision")
	background.reset()


func _test_enraged_ure_upgrades() -> void:
	var context := _context()
	context["enraged_boss_active"] = true
	var status := Status.new()
	var audio := ShockAudio.new()
	var background := Background.new()
	var state := State.new()
	var deps := {"stage4_ponk_skill_state": state, "status_effect_state": status, "audio": audio}
	state.update(0.0, context, deps)

	# 1) Enraged 삼박낙뢰: 100% guaranteed 7-strike homing barrage without any force override
	var homing_procs := 0
	for _trial in range(10):
		state.reset_round()
		state.ure.force_next_thunder_homing = 0
		state.ure.thunder_cooldown = 0.0
		state.update(0.0, context, deps)
		if state.ure.thunder_homing_active and state.ure.thunder_homing_remaining_spawns == 6:
			homing_procs += 1
	_check(homing_procs == 10, "enraged triple thunder always procs 7-strike homing barrage (10/10)")

	# 2) Enraged 뇌전공명: up to 4 consecutive alternating zigzag blinks inside a single descending wave
	state.reset_round()
	state.update(0.0, context, deps)
	audio.res_blink_steps.clear()
	state.ure.force_next_resonance_chain_count = 1
	state.ure.force_next_resonance_wave_blinks = 4
	state.ure.resonance_cooldown = 0.0
	context["ball_pos"] = Vector2(380.0, 210.0)
	context["ball_vel"] = Vector2(0.5, 9.0)
	state.update(0.0, context, deps)
	_check(state.ure.resonance_enraged and state.ure.resonance_wave_target == 4, "enraged resonance arms 4-blink intra-wave blitz")
	_advance(state, 0.25, context, deps)
	var wave_scene := {"ball_pos": Vector2(380.0, 230.0), "ball_vel": Vector2(0.5, 9.0)}
	var blink_xs: Array[float] = [380.0]
	for b_idx in range(4):
		if b_idx > 0:
			context["ball_pos"] = wave_scene["ball_pos"]
			context["ball_vel"] = wave_scene["ball_vel"]
			_advance(state, 0.12, context, deps)
		var fired: bool = background.apply_ball_motion(wave_scene, context, deps, 1.0)
		_check(fired, "enraged intra-wave blink %d fires" % (b_idx + 1))
		blink_xs.append((wave_scene["ball_pos"] as Vector2).x)
	_check(state.ure.resonance_blink_bolts.size() == 4, "all 4 intra-wave crimson lightning bolts are retained simultaneously")
	_check((wave_scene["ball_pos"] as Vector2).y <= state.ure.RESONANCE_ENRAGED_WAVE_MAX_Y, "all 4 intra-wave blinks finish cleanly above player paddle")
	_check(not state.ure.resonance_wave_chain_pending and state.ure.resonance_remaining == 0.0, "4-blink intra-wave blitz completes and clears charge")
	_check(audio.res_blink_steps == [0, 1, 2, 3], "4-blink intra-wave blitz fires ascending SFX steps [0,1,2,3]")
	var alternated := true
	for k in range(1, blink_xs.size() - 1):
		var d_prev := blink_xs[k] - blink_xs[k - 1]
		var d_next := blink_xs[k + 1] - blink_xs[k]
		if d_prev * d_next >= 0.0:
			alternated = false
	_check(alternated, "enraged intra-wave blinks alternate left/right in a true zigzag")

	# 3) Enraged 폭풍 뇌고진: +50% duration (6.30s), 5 beats, and explosive central drum-core ricochet
	state.reset_round()
	state.update(0.0, context, deps)
	audio.dom_pulse_beats.clear()
	state.ure.domain_cooldown = 0.0
	state.update(0.0, context, deps)
	_check(state.is_full_skill_cutin_active(), "enraged storm drum domain also opens full-screen cut-in")
	state.cancel_full_skill_cutin()
	_check(state.ure.domain_enraged and is_equal_approx(state.ure.domain_remaining, 6.30) and is_equal_approx(state.ure.domain_radius, 225.0), "enraged domain deploys with +50% duration (6.30s) and wider 225px radius")
	_advance(state, 0.70, context, deps)
	var core_scene := {"ball_pos": state.ure.domain_center + Vector2(18.0, -10.0), "ball_vel": Vector2(1.5, 11.0)}
	var ricocheted: bool = background.apply_ball_motion(core_scene, context, deps, 1.0)
	var r_vel: Vector2 = core_scene["ball_vel"]
	_check(ricocheted and state.ure.domain_core_bounce_count == 1 and r_vel.length() >= 13.0 and absf(r_vel.x) >= 5.0, "enraged domain triggers dynamic elastic ricochet off central drum core")
	_advance(state, 4.40, context, deps)
	_check(state.ure.domain_pulses_fired == 5, "enraged domain fires all 5 rhythmic discharge pulses across 6.30s")
	_check(state.ure.domain_remaining > 1.0, "enraged domain is still active past 5.1s (well beyond 4.2s calm duration)")
	background.reset()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

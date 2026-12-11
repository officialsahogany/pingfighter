extends RefCounted

const Parry := preload("res://scripts/stages/common/boss_skill_parry_gate.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const PlayerKnockbackImmunity := preload("res://scripts/stages/common/player_knockback_immunity.gd")
const BossFullSkillCutinState := preload("res://scripts/stages/common/boss_full_skill_cutin_state.gd")

# Skill 1: 삼박낙뢰 (Triple Thunder + 30% 7-Strike Homing Barrage)
const THUNDER_INITIAL := 3.0
const THUNDER_COOLDOWN := 14.0
const THUNDER_CAST_LOCK_DURATION := 0.9
const STRIKE_WARNING := 1.0
const THUNDER_HOMING_CHANCE := 0.30
const THUNDER_HOMING_TOTAL := 7
const THUNDER_HOMING_INTERVAL := 0.15
const THUNDER_HOMING_WARNING := 0.75
const STRIKE_DURATION := 0.22
const STRIKE_WIDTH := 58.0
# 낙뢰 지점은 전장 양 끝에서 이만큼 안쪽으로 붙는다(760 전장의 옛 60~700 클램프와 같은 여백).
const STRIKE_EDGE_MARGIN := 60.0
const THUNDER_STUN_FRAMES := 30.0

# Skill 2: 뇌전공명 (Thunder Resonance — 1 zigzag blink per descending rally; 50% chance to persist to next rally, max 3)
const RESONANCE_INITIAL := 6.5
const RESONANCE_COOLDOWN := 12.5
const RESONANCE_DURATION := 5.5
const RESONANCE_TELEGRAPH := 0.28
const RESONANCE_TRIGGER_MIN_Y := 220.0
const RESONANCE_ENRAGED_TRIGGER_MIN_Y := 165.0
const RESONANCE_TRIGGER_MAX_Y := 475.0
const RESONANCE_ENRAGED_WAVE_MAX_Y := 525.0
const RESONANCE_MAX_CHAIN := 3
const RESONANCE_CHAIN_CHANCE := 0.50
const RESONANCE_ENRAGED_WAVE_MIN := 1
const RESONANCE_ENRAGED_WAVE_MAX := 4
const RESONANCE_ENRAGED_WAVE_INTERVAL := 0.11
const RESONANCE_BLINK_MIN_DX := 135.0
const RESONANCE_BLINK_MAX_DX := 195.0
const RESONANCE_EDGE_MARGIN := 95.0
const RESONANCE_SPEED_MULT := 1.28
const RESONANCE_FLASH_DURATION := 0.62

# Skill 3: 폭풍 뇌고진 (Storm Drum Domain — Magnetic Pull + 3-Beat Discharge Pulses; Enraged: +50% duration + dynamic ricochet)
const DOMAIN_INITIAL := 11.0
const DOMAIN_COOLDOWN := 35.0
const DOMAIN_DEPLOY := 0.55
const DOMAIN_DURATION := 4.20
const DOMAIN_ENRAGED_DURATION := 6.30
const DOMAIN_COLLAPSE := 0.65
const DOMAIN_RADIUS := 190.0
const DOMAIN_ENRAGED_RADIUS := 225.0
const DOMAIN_BEAT_TIMES := [1.05, 2.05, 3.05]
const DOMAIN_ENRAGED_BEAT_TIMES := [0.95, 1.95, 2.95, 3.95, 4.95]
const DOMAIN_PULSE_DURATION := 0.55
const DOMAIN_CORE_BOUNCE_RADIUS := 68.0
const DOMAIN_CORE_BOUNCE_COOLDOWN := 0.22
const DOMAIN_PLAYER_PULL_SPEED := 115.0
const DOMAIN_PLAYER_PUSH_BASE := 540.0
const DOMAIN_PLAYER_PUSH_DECAY := 0.26

const SHOCK_SOURCES := ["ure_thunder"]
const ELECTRIC_STUN_DATA := {"cleansable": true, "electric_stun": true, "suppress_stun_stars": true, "visual": "ure_thunder"}
const FREEZE_KEYS := ["stopwatch_freeze_active", "active_item_stopwatch_freeze_active", "perk_resume_freeze_active", "power_smashing_freeze_active", "viper_dmk_freeze_active", "viper_nerve_strike_freeze_active"]

# 전장 폭(context.width). 모든 판정·좌표·FX 클립이 이 값을 쓴다(760 고정 금지).
var field_width := WidthPolicy.DEFAULT_PLAYFIELD_WIDTH
var thunder_cooldown := THUNDER_INITIAL
var resonance_cooldown := RESONANCE_COOLDOWN
var domain_cooldown := DOMAIN_INITIAL

# Skill 1 state: 삼박낙뢰
var strikes: Array[Dictionary] = []
var thunder_cast_remaining := 0.0
var thunder_cast_locked_pos := Vector2.ZERO
var thunder_cast_locked := false
var thunder_homing_active := false
var thunder_homing_remaining_spawns := 0
var thunder_homing_timer := 0.0
var thunder_homing_spawned_count := 0
# 0 = normal 30% RNG, 1 = force 7-strike homing barrage, -1 = force classic 3-beat (tests/capture)
var force_next_thunder_homing := 0

# Skill 2 state: 뇌전공명
var resonance_remaining := 0.0
var resonance_telegraph := 0.0
var resonance_blink_dir := 1.0
var resonance_ball_pos := Vector2.ZERO
var resonance_preview_target := Vector2.ZERO
var resonance_blink_start := Vector2.ZERO
var resonance_blink_mid := Vector2.ZERO
var resonance_blink_end := Vector2.ZERO
var resonance_flash_remaining := 0.0
var resonance_blink_count := 0
var resonance_chain_step := 0
var resonance_chain_target_total := 1
var resonance_waiting_return := false
var resonance_saw_upward_return := false
var resonance_enraged := false
var resonance_wave_step := 0
var resonance_wave_target := 1
var resonance_wave_chain_pending := false
var resonance_wave_chain_timer := 0.0
var resonance_blink_bolts: Array[Dictionary] = []
# 0 = normal 50% per-rally RNG (max 3), 1..3 = force exact total rally blinks (tests/capture)
var force_next_resonance_chain_count := 0
# 0 = normal (1 calm, 1..4 enraged), 1..4 = force exact intra-wave blinks (tests/capture)
var force_next_resonance_wave_blinks := 0

# Skill 3 state: 폭풍 뇌고진
var full_skill_cutin_state := BossFullSkillCutinState.new()
var domain_deploy_sfx_pending := false
var domain_remaining := 0.0
var domain_elapsed := 0.0
var domain_active_duration := DOMAIN_DURATION
var domain_enraged := false
var domain_center := Vector2(380.0, 405.0)
var domain_radius := DOMAIN_RADIUS
var domain_pulses_fired := 0
var domain_pulse_rings: Array[Dictionary] = []
var domain_pending_ball_kick := 0.0
var domain_pending_ball_kick_y := 0.0
var domain_ball_kick_flash := 0.0
var domain_core_bounce_cd := 0.0
var domain_core_bounce_count := 0
var domain_player_push_vel := 0.0
var domain_player_push_remaining := 0.0
var domain_player_delta_x := 0.0
var _last_player_width := 155.0

var cast_remaining := 0.0
var clock_sec := 0.0
var hit_immunity := 0.0
var enraged_active := false
var collision_enabled := false
var cooldowns_paused := false
var _status: Object
var _audio: Object
var _rng := RandomNumberGenerator.new()
# 감전 루프(electricshock.wav)는 보스 감전과 공유하는 플레이어 하나라 에지에서만 play/stop 한다.
var _shock_loop_active := false


func _init() -> void:
	_rng.randomize()
	resonance_cooldown = RESONANCE_INITIAL


func reset() -> void:
	reset_round()
	thunder_cooldown = THUNDER_INITIAL
	resonance_cooldown = RESONANCE_INITIAL
	domain_cooldown = DOMAIN_INITIAL
	clock_sec = 0.0
	resonance_blink_count = 0


func reset_round() -> void:
	strikes.clear()
	thunder_cast_remaining = 0.0
	thunder_cast_locked = false
	thunder_homing_active = false
	thunder_homing_remaining_spawns = 0
	thunder_homing_timer = 0.0
	thunder_homing_spawned_count = 0
	resonance_remaining = 0.0
	resonance_telegraph = 0.0
	resonance_flash_remaining = 0.0
	resonance_ball_pos = Vector2.ZERO
	resonance_preview_target = Vector2.ZERO
	resonance_chain_step = 0
	resonance_chain_target_total = 1
	resonance_waiting_return = false
	resonance_saw_upward_return = false
	resonance_enraged = false
	resonance_wave_step = 0
	resonance_wave_target = 1
	resonance_wave_chain_pending = false
	resonance_wave_chain_timer = 0.0
	resonance_blink_bolts.clear()
	full_skill_cutin_state.reset()
	domain_deploy_sfx_pending = false
	domain_remaining = 0.0
	domain_elapsed = 0.0
	domain_active_duration = DOMAIN_DURATION
	domain_enraged = false
	domain_pulses_fired = 0
	domain_pulse_rings.clear()
	domain_pending_ball_kick = 0.0
	domain_pending_ball_kick_y = 0.0
	domain_ball_kick_flash = 0.0
	domain_core_bounce_cd = 0.0
	domain_core_bounce_count = 0
	domain_player_push_vel = 0.0
	domain_player_push_remaining = 0.0
	domain_player_delta_x = 0.0
	cast_remaining = 0.0
	hit_immunity = 0.0
	collision_enabled = false
	if is_instance_valid(_status):
		_status.clear_status("player", "stun", "ure_thunder")
	_sync_shock_audio(false)


func is_full_skill_cutin_active() -> bool:
	return full_skill_cutin_state.is_active()


func advance_full_skill_cutin(delta: float) -> void:
	full_skill_cutin_state.advance(delta)


func cancel_full_skill_cutin() -> void:
	full_skill_cutin_state.reset()


func update(delta: float, context: Dictionary, deps: Dictionary = {}) -> Dictionary:
	if int(context.get("current_stage", 0)) != 4 or str(context.get("stage_boss_variant", "")) != "ure":
		reset()
		return {}
	_status = deps.get("status_effect_state", null) as Object
	_audio = deps.get("audio", deps.get("game_audio", null)) as Object
	field_width = width_of(context)
	enraged_active = bool(context.get("enraged_boss_active", false))
	var p_rect := player_rect(context)
	_last_player_width = maxf(20.0, p_rect.size.x)
	if not bool(context.get("ball_active", false)) or bool(context.get("waiting_for_serve", false)):
		reset_round()
		return {}
	if is_full_skill_cutin_active():
		collision_enabled = false
		return {"stage4_ure_active": true, "stage4_ure_cutin_active": true}
	if is_frozen(context):
		collision_enabled = false
		return {}
	if boss_disabled(context):
		reset_round()
		return {}
	collision_enabled = true
	cooldowns_paused = bool(context.get("active_item_boss_skill_cooldown_paused", context.get("active_item_tear_gas_cooldown_pause_active", false))) or bool(context.get("lingpet_star_coil_freeze_boss_skill_cd", false))
	var step := clampf(delta, 0.0, 0.1)
	clock_sec += step
	cast_remaining = maxf(0.0, cast_remaining - step)
	if thunder_cast_remaining > 0.0:
		thunder_cast_remaining = maxf(0.0, thunder_cast_remaining - step)
		if thunder_cast_remaining <= 0.0:
			thunder_cast_locked = false
	hit_immunity = maxf(0.0, hit_immunity - step)
	resonance_flash_remaining = maxf(0.0, resonance_flash_remaining - step)
	domain_ball_kick_flash = maxf(0.0, domain_ball_kick_flash - step)
	domain_core_bounce_cd = maxf(0.0, domain_core_bounce_cd - step)

	_update_strikes(step, context, deps)
	_update_resonance(step, context)
	_update_domain(step, context, deps)

	if not cooldowns_paused:
		# 분노 공통 강화(기획서 결정 1): 쿨타임이 줄어드는 속도만 효과 컨텍스트 배율로 키운다.
		var cooldown_step: float = step * float(context.get("boss_skill_cooldown_tick_scale", 1.0))
		thunder_cooldown = maxf(0.0, thunder_cooldown - cooldown_step)
		resonance_cooldown = maxf(0.0, resonance_cooldown - cooldown_step)
		domain_cooldown = maxf(0.0, domain_cooldown - cooldown_step)
		if thunder_cooldown <= 0.0 and _can_start():
			thunder_cooldown = THUNDER_COOLDOWN
			if not Parry.try_parry("ure_triple_thunder", "삼박낙뢰", context, deps):
				_start_triple_thunder(p_rect.get_center().x, context, deps)
		if resonance_cooldown <= 0.0 and _can_start():
			resonance_cooldown = RESONANCE_COOLDOWN
			if not Parry.try_parry("ure_thunder_resonance", "뇌전공명", context, deps):
				_start_resonance(context, deps)
		if domain_cooldown <= 0.0 and _can_start():
			domain_cooldown = DOMAIN_COOLDOWN
			if not Parry.try_parry("ure_storm_drum_domain", "폭풍 뇌고진", context, deps):
				_start_domain(deps)
	_sync_shock_audio(is_player_shocked())
	return {"stage4_ure_active": true}


func _start_triple_thunder(player_center_x: float, context: Dictionary, deps: Dictionary) -> void:
	var use_homing := false
	if force_next_thunder_homing > 0:
		use_homing = true
		force_next_thunder_homing = 0
	elif force_next_thunder_homing < 0:
		use_homing = false
		force_next_thunder_homing = 0
	else:
		# 광폭화 시 삼박낙뢰는 항상 7연 유도 낙뢰로 발동한다.
		use_homing = enraged_active or (_rng.randf() < THUNDER_HOMING_CHANCE)

	thunder_cast_remaining = THUNDER_CAST_LOCK_DURATION
	thunder_cast_locked_pos = context.get("boss_pos", Vector2(330.0, 25.0))
	thunder_cast_locked = true
	cast_remaining = maxf(cast_remaining, THUNDER_CAST_LOCK_DURATION)
	_play_or_fallback(deps, "play_stage4_ure_triple_thunder_cast", null, "play_throw_before", null)

	if use_homing:
		thunder_homing_active = true
		thunder_homing_spawned_count = 1
		thunder_homing_remaining_spawns = THUNDER_HOMING_TOTAL - 1
		thunder_homing_timer = THUNDER_HOMING_INTERVAL
		strikes.append({
			"x": clamp_strike_x(player_center_x),
			"remaining": THUNDER_HOMING_WARNING,
			"warning_total": THUNDER_HOMING_WARNING,
			"age": 0.0,
			"fired": false,
			"hit": false,
			"beat_index": 0,
			"homing": true,
		})
	else:
		thunder_homing_active = false
		thunder_homing_remaining_spawns = 0
		thunder_homing_timer = 0.0
		thunder_homing_spawned_count = 0
		for index in range(3):
			var x := clamp_strike_x(player_center_x + float(index - 1) * 180.0)
			strikes.append({
				"x": x,
				"remaining": STRIKE_WARNING + float(index) * 0.9,
				"warning_total": STRIKE_WARNING,
				"age": 0.0,
				"fired": false,
				"hit": false,
				"beat_index": index,
				"homing": false,
			})


func _roll_wave_blink_target(is_enraged: bool) -> int:
	if force_next_resonance_wave_blinks > 0:
		var forced := clampi(force_next_resonance_wave_blinks, 1, RESONANCE_ENRAGED_WAVE_MAX)
		force_next_resonance_wave_blinks = 0
		return forced
	if is_enraged:
		return _rng.randi_range(RESONANCE_ENRAGED_WAVE_MIN, RESONANCE_ENRAGED_WAVE_MAX)
	return 1


func _start_resonance(context: Dictionary, deps: Dictionary) -> void:
	resonance_remaining = RESONANCE_DURATION
	resonance_telegraph = 0.0
	resonance_chain_step = 0
	resonance_waiting_return = false
	resonance_saw_upward_return = false
	resonance_enraged = enraged_active
	resonance_wave_step = 0
	resonance_wave_target = _roll_wave_blink_target(resonance_enraged)
	resonance_wave_chain_pending = false
	resonance_wave_chain_timer = 0.0
	if force_next_resonance_chain_count > 0:
		resonance_chain_target_total = clampi(force_next_resonance_chain_count, 1, RESONANCE_MAX_CHAIN)
		force_next_resonance_chain_count = 0
	else:
		# 1st rally blink guaranteed; +50% to persist to 2nd rally; +50% again for 3rd rally (max 3).
		var total := 1
		if _rng.randf() < RESONANCE_CHAIN_CHANCE:
			total = 2
			if _rng.randf() < RESONANCE_CHAIN_CHANCE:
				total = 3
		resonance_chain_target_total = total
	resonance_ball_pos = context.get("ball_pos", Vector2(field_width * 0.5, 220.0))
	resonance_blink_dir = -1.0 if resonance_ball_pos.x > field_width * 0.5 else 1.0
	resonance_preview_target = _compute_blink_target(resonance_ball_pos, resonance_blink_dir)
	cast_remaining = 0.55
	_play_or_fallback(deps, "play_stage4_ure_resonance_cast", null, "play_throw_before", null)


func _start_domain(deps: Dictionary) -> void:
	domain_enraged = enraged_active
	domain_active_duration = DOMAIN_ENRAGED_DURATION if domain_enraged else DOMAIN_DURATION
	domain_remaining = domain_active_duration
	domain_elapsed = 0.0
	domain_center = Vector2(field_width * 0.5, 405.0)
	domain_radius = DOMAIN_ENRAGED_RADIUS if domain_enraged else DOMAIN_RADIUS
	domain_pulses_fired = 0
	domain_pulse_rings.clear()
	domain_pending_ball_kick = 0.0
	domain_pending_ball_kick_y = 0.0
	domain_ball_kick_flash = 0.0
	domain_core_bounce_cd = 0.0
	domain_core_bounce_count = 0
	domain_player_push_vel = 0.0
	domain_player_push_remaining = 0.0
	domain_player_delta_x = 0.0
	cast_remaining = DOMAIN_DEPLOY
	domain_deploy_sfx_pending = true
	full_skill_cutin_state.begin()
	_play(deps, "play_full_skill_cutin")


func is_player_shocked() -> bool:
	if not is_instance_valid(_status) or not _status.has_method("get_status_source"):
		return false
	for source: String in SHOCK_SOURCES:
		var entry: Dictionary = _status.get_status_source("player", "stun", source)
		if not entry.is_empty() and float(entry.get("remaining_frames", 0.0)) > 0.0:
			return true
	return false


func _sync_shock_audio(active: bool) -> void:
	if _shock_loop_active == active:
		return
	_shock_loop_active = active
	if _audio == null:
		return
	if _audio.has_method("sync_electric_shock_loop"):
		_audio.sync_electric_shock_loop(active)
	elif active and _audio.has_method("play_electric_shock_loop"):
		_audio.play_electric_shock_loop()
	elif not active and _audio.has_method("stop_electric_shock_loop"):
		_audio.stop_electric_shock_loop()


func _can_start() -> bool:
	return cast_remaining <= 0.0 and thunder_cast_remaining <= 0.0 and thunder_homing_remaining_spawns <= 0 and strikes.is_empty() and resonance_remaining <= 0.0 and not resonance_wave_chain_pending and domain_remaining <= 0.0 and not is_full_skill_cutin_active()


func _update_strikes(step: float, context: Dictionary, deps: Dictionary) -> void:
	if thunder_homing_remaining_spawns > 0:
		thunder_homing_timer -= step
		while thunder_homing_remaining_spawns > 0 and thunder_homing_timer <= 0.0001:
			var idx := thunder_homing_spawned_count
			thunder_homing_spawned_count += 1
			thunder_homing_remaining_spawns -= 1
			thunder_homing_timer += THUNDER_HOMING_INTERVAL
			var track_x := clamp_strike_x(player_rect(context).get_center().x)
			strikes.append({
				"x": track_x,
				"remaining": THUNDER_HOMING_WARNING,
				"warning_total": THUNDER_HOMING_WARNING,
				"age": 0.0,
				"fired": false,
				"hit": false,
				"beat_index": mini(2, idx % 3),
				"homing": true,
			})
	if thunder_homing_active and thunder_homing_remaining_spawns <= 0 and strikes.is_empty():
		thunder_homing_active = false
	for index in range(strikes.size() - 1, -1, -1):
		var strike: Dictionary = strikes[index]
		if not bool(strike["fired"]):
			strike["remaining"] = maxf(0.0, float(strike["remaining"]) - step)
			if float(strike["remaining"]) > 0.0:
				continue
			strike["fired"] = true
			_play_or_fallback(deps, "play_stage4_ure_triple_thunder_strike", int(strike.get("beat_index", -1)), "play_wall_hit", 12.0)
		else:
			strike["age"] = float(strike["age"]) + step
		if float(strike["age"]) >= STRIKE_DURATION:
			strikes.remove_at(index)
			continue
		var zone := Rect2(float(strike["x"]) - STRIKE_WIDTH * 0.5, 0.0, STRIKE_WIDTH, 750.0)
		if not bool(strike["hit"]) and zone.intersects(player_rect(context)):
			strike["hit"] = true
			if hit_immunity <= 0.0 and not player_immune(context, deps):
				hit_immunity = 0.8
				if is_instance_valid(_status):
					_status.apply_status("player", "stun", THUNDER_STUN_FRAMES, ELECTRIC_STUN_DATA.duplicate(), "ure_thunder")


func _update_resonance(step: float, context: Dictionary) -> void:
	for idx in range(resonance_blink_bolts.size() - 1, -1, -1):
		var bolt: Dictionary = resonance_blink_bolts[idx]
		bolt["remaining"] = maxf(0.0, float(bolt.get("remaining", 0.0)) - step)
		if float(bolt["remaining"]) <= 0.0:
			resonance_blink_bolts.remove_at(idx)
	if resonance_wave_chain_pending:
		resonance_wave_chain_timer = maxf(0.0, resonance_wave_chain_timer - step)
		var cbp: Vector2 = context.get("ball_pos", resonance_ball_pos)
		resonance_ball_pos = cbp
		resonance_preview_target = _compute_blink_target(cbp, resonance_blink_dir, true)
		return
	if resonance_remaining <= 0.0:
		resonance_telegraph = 0.0
		resonance_waiting_return = false
		resonance_saw_upward_return = false
		return
	resonance_remaining = maxf(0.0, resonance_remaining - step)
	var bp: Vector2 = context.get("ball_pos", resonance_ball_pos)
	var bv: Vector2 = context.get("ball_vel", Vector2.ZERO)
	resonance_ball_pos = bp
	if resonance_waiting_return:
		if bv.y < -0.5:
			resonance_saw_upward_return = true
		elif resonance_saw_upward_return and bv.y > 0.5:
			resonance_waiting_return = false
			resonance_saw_upward_return = false
			resonance_telegraph = 0.0
			resonance_remaining = RESONANCE_DURATION
			resonance_enraged = enraged_active or resonance_enraged
			resonance_wave_step = 0
			resonance_wave_target = _roll_wave_blink_target(resonance_enraged)
		else:
			resonance_telegraph = 0.0
			if resonance_remaining <= 0.0:
				resonance_waiting_return = false
				resonance_saw_upward_return = false
			return
	var tele_limit := 0.20 if (resonance_enraged and resonance_wave_target > 1) else RESONANCE_TELEGRAPH
	var min_scan_y := 135.0 if (resonance_enraged and resonance_wave_target > 1) else 160.0
	if bv.y > 0.5 and bp.y >= min_scan_y and bp.y <= RESONANCE_TRIGGER_MAX_Y:
		if resonance_telegraph <= 0.0:
			var left_room := bp.x - RESONANCE_EDGE_MARGIN
			var right_room := (field_width - RESONANCE_EDGE_MARGIN) - bp.x
			if right_room < RESONANCE_BLINK_MIN_DX:
				resonance_blink_dir = -1.0
			elif left_room < RESONANCE_BLINK_MIN_DX:
				resonance_blink_dir = 1.0
			else:
				resonance_blink_dir = -1.0 if (resonance_blink_count % 2 == 1) else 1.0
		resonance_telegraph = minf(tele_limit, resonance_telegraph + step)
		resonance_preview_target = _compute_blink_target(bp, resonance_blink_dir, false)
	else:
		resonance_telegraph = maxf(0.0, resonance_telegraph - step * 1.5)
	if resonance_remaining <= 0.0:
		resonance_telegraph = 0.0
		resonance_waiting_return = false
		resonance_saw_upward_return = false


func _compute_blink_target(origin: Vector2, dir: float, is_intra_wave: bool = false) -> Vector2:
	var dx := lerpf(RESONANCE_BLINK_MIN_DX, RESONANCE_BLINK_MAX_DX, clampf(field_width / 1334.0, 0.35, 1.0))
	if is_intra_wave:
		dx *= 1.03
	var next_x := clampf(origin.x + dir * dx, RESONANCE_EDGE_MARGIN, maxf(RESONANCE_EDGE_MARGIN, field_width - RESONANCE_EDGE_MARGIN))
	var step_y := 10.0 if is_intra_wave else (18.0 if (resonance_enraged and resonance_wave_target > 1) else 32.0)
	var min_y := RESONANCE_ENRAGED_TRIGGER_MIN_Y if (resonance_enraged and resonance_wave_target > 1) else RESONANCE_TRIGGER_MIN_Y
	var max_y := RESONANCE_ENRAGED_WAVE_MAX_Y if is_intra_wave else (RESONANCE_TRIGGER_MAX_Y + 20.0)
	var next_y := clampf(origin.y + step_y, min_y, max_y)
	return Vector2(next_x, next_y)


func _update_domain(step: float, context: Dictionary, deps: Dictionary) -> void:
	for idx in range(domain_pulse_rings.size() - 1, -1, -1):
		var ring: Dictionary = domain_pulse_rings[idx]
		ring["age"] = float(ring.get("age", 0.0)) + step
		if float(ring["age"]) >= DOMAIN_PULSE_DURATION:
			domain_pulse_rings.remove_at(idx)
	if domain_remaining <= 0.0:
		domain_deploy_sfx_pending = false
		domain_player_push_remaining = 0.0
		domain_player_push_vel = 0.0
		domain_player_delta_x = 0.0
		return
	if domain_deploy_sfx_pending:
		domain_deploy_sfx_pending = false
		_play_or_fallback(deps, "play_stage4_ure_domain_deploy", null, "play_throw_before", null)
	domain_elapsed += step
	domain_remaining = maxf(0.0, domain_remaining - step)
	domain_center.x = field_width * 0.5
	var p_rect := player_rect(context)
	var immune := player_immune(context, deps) or PlayerKnockbackImmunity.try_block_player_knockback(deps, context, "ure_storm_drum_domain")

	# Fire rhythmic drum-beat discharge pulses (3 calm / 5 enraged across +50% duration)
	var beat_times: Array = DOMAIN_ENRAGED_BEAT_TIMES if domain_enraged else DOMAIN_BEAT_TIMES
	while domain_pulses_fired < beat_times.size() and domain_elapsed >= float(beat_times[domain_pulses_fired]):
		var beat_idx := domain_pulses_fired
		domain_pulses_fired += 1
		domain_pulse_rings.append({"age": 0.0, "beat": beat_idx})
		cast_remaining = maxf(cast_remaining, 0.34)
		var beat_sign := 1.0 if (beat_idx % 2 == 0) else -1.0
		if domain_enraged:
			domain_pending_ball_kick = beat_sign * (6.2 + float(beat_idx) * 0.95)
			domain_pending_ball_kick_y = (2.4 if (beat_idx % 2 == 0) else -2.2)
		else:
			domain_pending_ball_kick = beat_sign * (3.6 + float(beat_idx) * 0.85)
			domain_pending_ball_kick_y = 0.0
		domain_ball_kick_flash = 0.32 if domain_enraged else 0.28
		if not immune:
			var push_dir := signf(p_rect.get_center().x - domain_center.x)
			if absf(push_dir) < 0.1:
				push_dir = beat_sign
			var base_push := (DOMAIN_PLAYER_PUSH_BASE + 90.0) if domain_enraged else DOMAIN_PLAYER_PUSH_BASE
			domain_player_push_vel = push_dir * (base_push + float(beat_idx) * 65.0)
			domain_player_push_remaining = DOMAIN_PLAYER_PUSH_DECAY
		_play_or_fallback(deps, "play_stage4_ure_domain_pulse", beat_idx, "play_wall_hit", 12.0)

	# Continuous magnetic pull toward center + decaying horizontal beat push
	var delta_x := 0.0
	if not immune and domain_elapsed >= DOMAIN_DEPLOY and domain_remaining > DOMAIN_COLLAPSE:
		var dx_to_center := domain_center.x - p_rect.get_center().x
		if absf(dx_to_center) > 12.0:
			delta_x += signf(dx_to_center) * minf(absf(dx_to_center), DOMAIN_PLAYER_PULL_SPEED * step)
	if domain_player_push_remaining > 0.0:
		var t_push := clampf(domain_player_push_remaining / DOMAIN_PLAYER_PUSH_DECAY, 0.0, 1.0)
		delta_x += domain_player_push_vel * t_push * step
		domain_player_push_remaining = maxf(0.0, domain_player_push_remaining - step)
	domain_player_delta_x += delta_x


func apply_player_motion_override(result: Dictionary, _owner: Object = null) -> bool:
	if domain_remaining <= 0.0 or absf(domain_player_delta_x) <= 0.0001:
		domain_player_delta_x = 0.0
		return false
	var ppos: Vector2 = result.get("player_pos", Vector2.ZERO)
	var max_x := maxf(0.0, field_width - _last_player_width)
	var next_x := clampf(ppos.x + domain_player_delta_x, 0.0, max_x)
	domain_player_delta_x = 0.0
	result["player_pos"] = Vector2(next_x, ppos.y)
	return true


func apply_boss_motion_override(result: Dictionary, _owner: Object = null) -> bool:
	if thunder_cast_remaining <= 0.0 or not thunder_cast_locked:
		return false
	result["boss_pos"] = thunder_cast_locked_pos
	result["boss_vel"] = 0.0
	return true


func get_boss_ai_speed_multiplier() -> float:
	return 0.0 if thunder_cast_remaining > 0.0 else 1.0


func apply_ball_motion(scene: Dictionary, context: Dictionary = {}, deps: Dictionary = {}, fps_scale: float = 1.0) -> bool:
	if not collision_enabled or is_frozen(context):
		return false
	var modified := false
	# 1) Skill 2: 뇌전공명 — Calm: 1 blink/wave (+50% rally carry up to 3); Enraged: 1..4 rapid blinks/wave (+50% rally carry)
	if (resonance_remaining > 0.0 and not resonance_waiting_return) or resonance_wave_chain_pending:
		var rpos: Vector2 = scene.get("ball_pos", Vector2.ZERO)
		var rvel: Vector2 = scene.get("ball_vel", Vector2.ZERO)
		resonance_ball_pos = rpos
		var tele_req := 0.20 if (resonance_enraged and resonance_wave_target > 1) else RESONANCE_TELEGRAPH
		var min_y_req := RESONANCE_ENRAGED_TRIGGER_MIN_Y if (resonance_enraged and resonance_wave_target > 1) else RESONANCE_TRIGGER_MIN_Y
		var fire_first := resonance_remaining > 0.0 and not resonance_waiting_return and not resonance_wave_chain_pending and rvel.y > 0.5 and rpos.y >= min_y_req and rpos.y <= RESONANCE_TRIGGER_MAX_Y and resonance_telegraph >= tele_req - 0.02
		var fire_intra := resonance_wave_chain_pending and resonance_wave_chain_timer <= 0.0001
		if resonance_wave_chain_pending and (rvel.y <= 0.0 or rpos.y > 560.0):
			resonance_wave_chain_pending = false
			fire_intra = false
			if resonance_chain_step < resonance_chain_target_total:
				resonance_waiting_return = true
				resonance_saw_upward_return = false
				resonance_remaining = RESONANCE_DURATION
			else:
				resonance_remaining = 0.0
		if fire_first or fire_intra:
			var is_intra := fire_intra
			var dest := _compute_blink_target(rpos, resonance_blink_dir, is_intra)
			var mid_x := lerpf(rpos.x, dest.x, 0.48) - resonance_blink_dir * 42.0
			var mid_y := lerpf(rpos.y, dest.y, 0.52) - 18.0
			var mid_pt := Vector2(clampf(mid_x, 40.0, maxf(40.0, field_width - 40.0)), mid_y)
			var sfx_step := mini(3, resonance_wave_step if (resonance_enraged and resonance_wave_target > 1) else resonance_chain_step)
			resonance_blink_start = rpos
			resonance_blink_mid = mid_pt
			resonance_blink_end = dest
			resonance_flash_remaining = RESONANCE_FLASH_DURATION
			resonance_blink_bolts.append({
				"start": rpos,
				"mid": mid_pt,
				"end": dest,
				"remaining": RESONANCE_FLASH_DURATION,
				"total": RESONANCE_FLASH_DURATION,
				"step": sfx_step,
			})
			if resonance_blink_bolts.size() > RESONANCE_ENRAGED_WAVE_MAX:
				resonance_blink_bolts.remove_at(0)
			resonance_telegraph = 0.0
			resonance_blink_count += 1
			resonance_wave_step += 1

			var has_more_in_wave := resonance_wave_step < resonance_wave_target and dest.y < RESONANCE_ENRAGED_WAVE_MAX_Y - 12.0
			var base_speed := maxf(10.5, rvel.length())
			var next_vel: Vector2
			if has_more_in_wave:
				# Rapid intra-wave crimson zigzag continuation (up to 4 blinks inside 1 wave!)
				resonance_wave_chain_pending = true
				resonance_wave_chain_timer = RESONANCE_ENRAGED_WAVE_INTERVAL
				resonance_blink_dir = -resonance_blink_dir
				var chain_vx := -resonance_blink_dir * clampf(absf(rvel.x) * 0.35 + 1.8, 1.5, 4.0)
				next_vel = Vector2(chain_vx, clampf(absf(rvel.y) * 0.42, 3.8, 4.8))
			else:
				resonance_wave_chain_pending = false
				resonance_wave_chain_timer = 0.0
				resonance_chain_step += 1
				if resonance_chain_step < resonance_chain_target_total:
					resonance_waiting_return = true
					resonance_saw_upward_return = false
					resonance_remaining = RESONANCE_DURATION
				else:
					resonance_waiting_return = false
					resonance_saw_upward_return = false
					resonance_remaining = 0.0
				var speed_bonus := RESONANCE_SPEED_MULT + float(mini(3, sfx_step)) * 0.035
				var next_speed := clampf(base_speed * speed_bonus, 14.0, 23.5)
				var next_vx := -resonance_blink_dir * clampf(absf(rvel.x) * 0.75 + 4.4, 4.2, 11.4)
				var next_vy := maxf(8.5, absf(rvel.y) * 1.15)
				next_vel = Vector2(next_vx, next_vy).normalized() * next_speed
			scene["ball_pos"] = dest
			scene["ball_prev"] = dest
			scene["ball_vel"] = next_vel
			var ball_effects: Object = deps.get("ball_effects", null) as Object
			if ball_effects != null and ball_effects.has_method("register_hit_pulse"):
				ball_effects.register_hit_pulse(dest, next_vel, 0.95, "electric")
			_play_or_fallback(deps, "play_stage4_ure_resonance_blink", sfx_step, "play_wall_hit", 12.0)
			modified = true

	# 2) Skill 3: 폭풍 뇌고진 — Smooth magnetic curve + beat discharge kicks (+ Enraged dynamic drum-core ricochet!)
	if domain_remaining > 0.0:
		var ball_pos: Vector2 = scene.get("ball_pos", Vector2.ZERO)
		var ball_vel: Vector2 = scene.get("ball_vel", Vector2.ZERO)
		var speed := ball_vel.length()
		if speed > 0.01:
			var domain_mod := false
			if domain_elapsed >= DOMAIN_DEPLOY and domain_remaining > DOMAIN_COLLAPSE * 0.5:
				var to_center := domain_center - ball_pos
				var dist := to_center.length()
				var influence_r := domain_radius * (2.35 if domain_enraged else 2.15)
				# Enraged dynamic elastic ricochet off the central Thunder Drum Core!
				if domain_enraged and dist < DOMAIN_CORE_BOUNCE_RADIUS and domain_core_bounce_cd <= 0.0:
					domain_core_bounce_cd = DOMAIN_CORE_BOUNCE_COOLDOWN
					domain_core_bounce_count += 1
					domain_ball_kick_flash = 0.34
					var out_dir := (ball_pos - domain_center).normalized() if dist > 2.0 else Vector2(1.0 if (domain_core_bounce_count % 2 == 0) else -1.0, 0.7).normalized()
					var whip_x := (1.0 if out_dir.x >= 0.0 else -1.0) * clampf(absf(out_dir.x) * 10.0 + 6.5, 7.5, 13.5)
					var whip_y := (1.0 if ball_vel.y >= 0.0 else -1.0) * clampf(absf(ball_vel.y) * 1.15, 7.0, 14.5)
					var next_spd := clampf(speed * 1.18, 13.5, 24.0)
					ball_vel = Vector2(whip_x, whip_y).normalized() * next_spd
					var ball_effects2: Object = deps.get("ball_effects", null) as Object
					if ball_effects2 != null and ball_effects2.has_method("register_hit_pulse"):
						ball_effects2.register_hit_pulse(ball_pos, ball_vel, 0.96, "electric")
					_play_or_fallback(deps, "play_stage4_ure_domain_pulse", mini(4, domain_pulses_fired), "play_wall_hit", 12.0)
					domain_mod = true
				elif dist > 8.0 and dist < influence_r:
					var falloff := clampf(1.0 - dist / influence_r, 0.14, 1.0)
					var inward := to_center / dist
					var swirl := Vector2(-inward.y, inward.x) * (1.0 if (domain_pulses_fired % 2 == 0) else -1.0)
					var pull_k := 0.34 if domain_enraged else 0.24
					var swirl_k := 0.26 if domain_enraged else 0.14
					var accel := (inward * pull_k + swirl * swirl_k) * falloff * clampf(fps_scale, 0.1, 2.5)
					ball_vel += accel
					domain_mod = true
			if absf(domain_pending_ball_kick) > 0.01:
				ball_vel.x += domain_pending_ball_kick
				ball_vel.y += domain_pending_ball_kick_y
				ball_vel *= (1.14 if domain_enraged else 1.07)
				domain_pending_ball_kick = 0.0
				domain_pending_ball_kick_y = 0.0
				domain_mod = true
			if domain_mod:
				var min_vy := 6.0 if domain_enraged else 5.6
				var vy_sign := 1.0 if ball_vel.y >= 0.0 else -1.0
				if absf(ball_vel.y) < min_vy:
					ball_vel.y = vy_sign * min_vy
				var max_spd := 24.0 if domain_enraged else 22.5
				var clamped_speed := clampf(ball_vel.length(), maxf(9.0, speed * 0.96), max_spd)
				ball_vel = ball_vel.normalized() * clamped_speed
				scene["ball_vel"] = ball_vel
				modified = true
	return modified


func register_boss_hit(_context: Dictionary, deps: Dictionary = {}) -> bool:
	if resonance_remaining > 0.0 and resonance_waiting_return and resonance_saw_upward_return:
		resonance_waiting_return = false
		resonance_saw_upward_return = false
		resonance_telegraph = 0.0
		resonance_remaining = RESONANCE_DURATION
		resonance_enraged = enraged_active or resonance_enraged
		resonance_wave_step = 0
		resonance_wave_target = _roll_wave_blink_target(resonance_enraged)
		cast_remaining = maxf(cast_remaining, 0.35)
		_play_or_fallback(deps, "play_stage4_ure_resonance_cast", null, "play_throw_before", null)
		return true
	return false


func resolve_ball_collision(_scene: Dictionary, _context: Dictionary, _deps: Dictionary = {}) -> bool:
	return false


func get_actor_draw_context() -> Dictionary:
	return {
		"stage4_ure_active": true,
		"stage4_ure": {
			"field_width": field_width,
			"strikes": strikes,
			"thunder_cast_remaining": thunder_cast_remaining,
			"thunder_cast_duration": THUNDER_CAST_LOCK_DURATION,
			"thunder_homing_active": thunder_homing_active,
			"resonance_remaining": resonance_remaining,
			"resonance_waiting_return": resonance_waiting_return,
			"resonance_wave_chain_pending": resonance_wave_chain_pending,
			"resonance_wave_chain_timer": resonance_wave_chain_timer,
			"resonance_telegraph": resonance_telegraph,
			"resonance_telegraph_total": 0.20 if (resonance_enraged and resonance_wave_target > 1) else RESONANCE_TELEGRAPH,
			"resonance_ball_pos": resonance_ball_pos,
			"resonance_preview_target": resonance_preview_target,
			"resonance_blink_start": resonance_blink_start,
			"resonance_blink_mid": resonance_blink_mid,
			"resonance_blink_end": resonance_blink_end,
			"resonance_blink_bolts": resonance_blink_bolts,
			"resonance_flash_remaining": resonance_flash_remaining,
			"resonance_flash_total": RESONANCE_FLASH_DURATION,
			"domain_remaining": domain_remaining,
			"domain_elapsed": domain_elapsed,
			"domain_duration": domain_active_duration,
			"domain_enraged": domain_enraged,
			"domain_deploy": DOMAIN_DEPLOY,
			"domain_collapse": DOMAIN_COLLAPSE,
			"domain_center": domain_center,
			"domain_radius": domain_radius,
			"domain_pulses_fired": domain_pulses_fired,
			"domain_pulse_rings": domain_pulse_rings,
			"domain_ball_kick_flash": domain_ball_kick_flash,
			"cast_remaining": cast_remaining,
			"clock_sec": clock_sec,
			"enraged_active": enraged_active,
		},
	}


func get_hud_context() -> Dictionary:
	return {
		"stage4_ponk_gauge_visible": false,
		"stage4_ponk_boss_skill_hud_active": true,
		"stage4_ponk_boss_skill_hud_boss_name": "뇌고장군 우레",
		"stage4_ponk_boss_skill_hud_skills": [
			_skill("ure_triple_thunder", "삼박낙뢰", "예고된 세 곳에 차례로 번개가 떨어집니다. 30% 확률로 0.15초마다 플레이어를 추격하는 7연 유도 낙뢰로 발동합니다. 맞으면 잠시 감전됩니다.", thunder_cooldown, THUNDER_COOLDOWN, not strikes.is_empty() or thunder_homing_remaining_spawns > 0),
			_skill("ure_thunder_resonance", "뇌전공명", "뇌고를 울려 공에 번개를 휘감습니다. 내려오는 공이 전장 중단에서 지그재그 점멸·급가속하며, 받아친 공을 우레가 되받아칠 때 50% 확률로 최대 3회까지 재발동합니다.", resonance_cooldown, RESONANCE_COOLDOWN, resonance_remaining > 0.0 or resonance_flash_remaining > 0.0),
			_skill("ure_storm_drum_domain", "폭풍 뇌고진", "중앙에 거대한 뇌고진을 전개해 자기장으로 끌어당기며, 북 3회 박자마다 전장 방전 펄스로 공의 궤도와 플레이어 위치를 강하게 흔듭니다.", domain_cooldown, DOMAIN_COOLDOWN, domain_remaining > 0.0 or is_full_skill_cutin_active()),
		],
	}


func _skill(id: String, title: String, description: String, remaining: float, total: float, active: bool) -> Dictionary:
	var ready := remaining <= 0.0 and not active and collision_enabled and not cooldowns_paused and _can_start()
	return {
		"id": id,
		"name": title,
		"label": title,
		"description": description,
		"trigger": "자동",
		"status": "casting" if active else ("ready" if ready else "charging"),
		"ready": ready,
		"active": active,
		"cooldown_remaining": remaining,
		"cooldown_total": total,
		"progress": 1.0 if active else clampf(1.0 - remaining / total, 0.0, 1.0),
		"color": Color("d4b572"),
		"cooldown_contract": "time",
		"initial_ready_allowed": false,
		"trigger_type": "instant",
		"trigger_chance": 1.0,
	}


static func width_of(context: Dictionary) -> float:
	return maxf(1.0, float(context.get("width", WidthPolicy.DEFAULT_PLAYFIELD_WIDTH)))


func clamp_strike_x(x: float) -> float:
	return clampf(x, STRIKE_EDGE_MARGIN, maxf(STRIKE_EDGE_MARGIN, field_width - STRIKE_EDGE_MARGIN))


func is_frozen(context: Dictionary) -> bool:
	for key in FREEZE_KEYS:
		if bool(context.get(key, false)):
			return true
	return false


func boss_disabled(context: Dictionary) -> bool:
	if is_instance_valid(_status) and bool(_status.has_status("boss", "stun")):
		return true
	return float(context.get("boss_stun_timer", 0.0)) > 0.0 or bool(context.get("status_boss_stunned", false)) or bool(context.get("active_item_boss_stun_active", false)) or bool(context.get("boss_confused", false)) or bool(context.get("boss_electric_stun_active", false)) or bool(context.get("ragnarok_hammer_boss_stun_active", false))


func player_immune(context: Dictionary, deps: Dictionary) -> bool:
	if Parry.is_active(context, deps) or bool(context.get("boss_skill_immune", false)) or bool(context.get("active_item_boss_skill_immune", false)):
		return true
	var runtime: Object = deps.get("active_item_runtime", null) as Object
	if runtime != null:
		for method in ["is_boss_skill_immune", "is_player_boss_skill_immune", "is_magic_anti_active"]:
			if runtime.has_method(method) and bool(runtime.call(method)):
				return true
	var cleanse: Object = deps.get("smasher_cleanse_state", null) as Object
	return cleanse != null and cleanse.has_method("is_active") and bool(cleanse.is_active())


func player_rect(context: Dictionary) -> Rect2:
	return Rect2(context.get("player_pos", Vector2(302.5, 690.0)), context.get("player_paddle_size", Vector2(155.0, 50.0)))


func _play(deps: Dictionary, method: String, value: Variant = null) -> void:
	var audio: Object = deps.get("audio", deps.get("game_audio", null)) as Object
	if audio == null:
		audio = _audio
	if audio == null or not audio.has_method(method):
		return
	if value == null:
		audio.call(method)
	else:
		audio.call(method, value)


func _play_or_fallback(deps: Dictionary, method: String, value: Variant, fallback_method: String, fallback_value: Variant) -> void:
	var audio: Object = deps.get("audio", deps.get("game_audio", null)) as Object
	if audio == null:
		audio = _audio
	if audio == null:
		return
	if audio.has_method(method):
		if value == null:
			audio.call(method)
		else:
			audio.call(method, value)
	elif audio.has_method(fallback_method):
		if fallback_value == null:
			audio.call(fallback_method)
		else:
			audio.call(fallback_method, fallback_value)

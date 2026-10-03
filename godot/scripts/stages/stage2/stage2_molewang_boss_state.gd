extends RefCounted
const Field := preload("res://scripts/stages/stage2/stage2_playfield_geometry.gd")
const MatchScoreRules := preload("res://scripts/core/match_score_state.gd")

const StageBossVariantCatalog := preload("res://scripts/stages/common/stage_boss_variant_catalog.gd")
const BossSkillTriggerClass := preload("res://scripts/stages/common/boss_skill_trigger_class.gd")
const BossSkillParryGate := preload("res://scripts/stages/common/boss_skill_parry_gate.gd")
const PlayerKnockbackImmunity := preload("res://scripts/stages/common/player_knockback_immunity.gd")
const Stage2CollisionGeometry := preload("res://scripts/stages/stage2/stage2_collision_geometry.gd")

const STAGE_ID := 2
const VARIANT_ID := "molewang"
const TUNNEL_COOLDOWN_SEC := 25.0
const TUNNEL_INITIAL_COOLDOWN_SEC := TUNNEL_COOLDOWN_SEC
const TUNNEL_DIG_SEC := 30.0 / 60.0
const TUNNEL_TRAVEL_SEC := 40.0 / 60.0
const TUNNEL_EMERGE_SEC := 30.0 / 60.0
const TUNNEL_RETURN_SEC := 50.0 / 60.0
const TUNNEL_MAX_MOUNDS := 10
const TUNNEL_MOUND_INTERVAL_SEC := TUNNEL_TRAVEL_SEC / float(TUNNEL_MAX_MOUNDS)
const TUNNEL_PLAYER_HIT_IFRAMES := 36.0
const TUNNEL_PLAYER_STUN_FRAMES := 60.0
const TUNNEL_PLAYER_KNOCKBACK_SPEED := 14.0
const BOSS_HOME_Y := Field.Policy.DEFAULT_BOSS_LANE_Y
const SPINNING_CLAW_COOLDOWN_SEC := 20.0
const SPINNING_CLAW_INITIAL_COOLDOWN_SEC := SPINNING_CLAW_COOLDOWN_SEC
const SPINNING_CLAW_DURATION_SEC := 30.0 / 60.0
const SPINNING_CLAW_BALL_SPEED_MULTIPLIER := 0.8
const SPINNING_CLAW_SPIN_STRENGTH := 0.55
const FRIEND_MOLE_SPAWN_SEC := 90.0 / 60.0
const FRIEND_MOLE_RADIUS := 18.0
const FRIEND_MOLE_RISE_SEC := 12.0 / 60.0
const FRIEND_MOLE_HOLD_SEC := 60.0 / 60.0
const FRIEND_MOLE_FALL_SEC := 12.0 / 60.0
const PHYSICS_TICKS_PER_SECOND := 72
const FRIEND_MOLES_DURATION_TICKS := PHYSICS_TICKS_PER_SECOND * 10
const FRIEND_MOLES_COOLDOWN_TICKS := PHYSICS_TICKS_PER_SECOND * 40
const FRIEND_MOLES_INITIAL_COOLDOWN_TICKS := FRIEND_MOLES_COOLDOWN_TICKS
const PARRY_ELIGIBLE_SKILL_IDS: Array[String] = ["tunnel_raid", "spinning_claw"]
const PARRY_EXCLUDED_SKILL_IDS: Array[String] = ["friend_moles"]

var rng := RandomNumberGenerator.new()
var tunnel_cooldown := TUNNEL_INITIAL_COOLDOWN_SEC
var tunnel_active := false
var tunnel_phase := "idle"
var tunnel_timer := 0.0
var tunnel_target_x := Field.Policy.DEFAULT_PLAYFIELD_WIDTH * 0.5
var tunnel_mound_accumulator := 0.0
var tunnel_mounds: Array = []
var tunnel_particles: Array = []
var tunnel_travel_pulse_count := 0
var tunnel_strike_applied := false
var tunnel_player_hit_consumed := false
var tunnel_home_pos := Vector2(330.0, BOSS_HOME_Y)
var tunnel_scripted_pos := Vector2(330.0, BOSS_HOME_Y)
var tunnel_travel_start_pos := Vector2(330.0, BOSS_HOME_Y)
var tunnel_emerge_pos := Vector2(330.0, 660.0)
var tunnel_player_hit_iframes_remaining := 0.0
var tunnel_burst_rock_count := 0
var _owns_boss := false
var _release_pending := false
var _release_adopts_context_position := false
var _last_tunnel_ball_active := false
var _last_tunnel_waiting_for_serve := true
var _last_competing_boss_script_active := false
var spinning_claw_timer := 0.0
var spinning_claw_cooldown := SPINNING_CLAW_INITIAL_COOLDOWN_SEC
var spinning_claw_direction := 1
var hit_emerge_timer := 0.0
var friend_moles_pending := false
var friend_moles_triggered := false
var friend_moles_active := false
var friend_moles_duration_ticks_remaining := 0
var friend_moles_cooldown_ticks_remaining := 0
var _friend_moles_cooldown_tick_carry := 0.0
var friend_moles_spawn_timer := 0.0
var friend_moles: Array = []
var friend_mole_particles: Array = []
var status := "charging"
var tunnel_fx_rng := RandomNumberGenerator.new()
var collision_geometry := Stage2CollisionGeometry.new()


func _init() -> void:
	rng.seed = 22041
	tunnel_fx_rng.seed = 22042


func reset() -> void:
	if _owns_boss:
		cancel(null)
	if _release_pending:
		_release_adopts_context_position = true
	tunnel_cooldown = TUNNEL_INITIAL_COOLDOWN_SEC
	tunnel_active = false
	tunnel_phase = "idle"
	tunnel_timer = 0.0
	tunnel_mound_accumulator = 0.0
	tunnel_mounds.clear()
	tunnel_particles.clear()
	tunnel_travel_pulse_count = 0
	tunnel_strike_applied = false
	tunnel_player_hit_consumed = false
	tunnel_player_hit_iframes_remaining = 0.0
	_last_tunnel_ball_active = false
	_last_tunnel_waiting_for_serve = true
	_last_competing_boss_script_active = false
	spinning_claw_timer = 0.0
	spinning_claw_cooldown = SPINNING_CLAW_INITIAL_COOLDOWN_SEC
	hit_emerge_timer = 0.0
	friend_moles_pending = false
	friend_moles_triggered = false
	friend_moles_active = false
	friend_moles_duration_ticks_remaining = 0
	friend_moles_cooldown_ticks_remaining = FRIEND_MOLES_INITIAL_COOLDOWN_TICKS
	friend_moles_spawn_timer = 0.0
	friend_moles.clear()
	friend_mole_particles.clear()
	status = "charging"


func reset_round() -> void:
	if _owns_boss:
		cancel(null)
	if _release_pending:
		_release_adopts_context_position = true
	tunnel_active = false
	tunnel_phase = "idle"
	tunnel_timer = 0.0
	tunnel_mound_accumulator = 0.0
	tunnel_mounds.clear()
	tunnel_particles.clear()
	tunnel_travel_pulse_count = 0
	tunnel_strike_applied = false
	tunnel_player_hit_consumed = false
	tunnel_player_hit_iframes_remaining = 0.0
	_last_tunnel_ball_active = false
	_last_tunnel_waiting_for_serve = true
	_last_competing_boss_script_active = false
	spinning_claw_timer = 0.0
	hit_emerge_timer = 0.0
	_stop_friend_moles()
	if friend_moles_pending:
		friend_moles_pending = false
		friend_moles_triggered = true
	status = "charging"


func update(delta: float, context: Dictionary, deps: Dictionary = {}) -> Dictionary:
	var pending_release := _consume_pending_release(context)
	if not pending_release.is_empty():
		status = _resolve_status()
		return pending_release
	if int(context.get("current_stage", STAGE_ID)) != STAGE_ID or str(context.get("stage_boss_variant", "")) != VARIANT_ID:
		if _owns_boss:
			cancel(null)
			return _consume_pending_release(context)
		return {}
	_record_tunnel_activation_context(context)
	var step := clampf(delta, 0.0, 0.05)
	# 분노 공통 강화(기획서 결정 1): 쿨타임이 줄어드는 속도만 효과 컨텍스트 배율로 키운다.
	var cooldown_step: float = step * float(context.get("boss_skill_cooldown_tick_scale", 1.0))
	tunnel_cooldown = maxf(0.0, tunnel_cooldown - cooldown_step)
	spinning_claw_cooldown = maxf(0.0, spinning_claw_cooldown - cooldown_step)
	spinning_claw_timer = maxf(0.0, spinning_claw_timer - step)
	hit_emerge_timer = maxf(0.0, hit_emerge_timer - step)
	tunnel_player_hit_iframes_remaining = maxf(0.0, tunnel_player_hit_iframes_remaining - step * 60.0)
	_update_tunnel_fx(step)
	_update_friend_moles_cycle(context)
	var result := _update_friend_moles(step, context, deps)
	if tunnel_active:
		result.merge(_update_tunnel(step, context, deps), true)
	elif can_activate_tunnel(context):
		result.merge(_try_activate_tunnel(context, deps), true)
	status = _resolve_status()
	return result


func register_boss_hit(ball_vel: Vector2, context: Dictionary, deps: Dictionary = {}) -> Dictionary:
	if int(context.get("current_stage", STAGE_ID)) != STAGE_ID or str(context.get("stage_boss_variant", "")) != VARIANT_ID:
		return {}
	hit_emerge_timer = 0.65
	# Tunnel Raid is auto-triggered from update() (user decision 2026-09-14).
	# A boss contact never starts it; the contact only owns Spinning Claw.
	var claw_triggered := false
	var parried_skill_id := ""
	if can_activate_spinning_claw():
		spinning_claw_cooldown = SPINNING_CLAW_COOLDOWN_SEC
		if BossSkillParryGate.try_parry("spinning_claw", "할퀴기", context, deps):
			parried_skill_id = "spinning_claw"
		else:
			spinning_claw_timer = SPINNING_CLAW_DURATION_SEC
			var ball_center_x := _as_vector2(context.get("ball_pos", Vector2.ZERO), Vector2.ZERO).x + float(context.get("ball_size", 0.0)) * 0.5
			var boss_center_x := _as_vector2(context.get("boss_pos", Vector2.ZERO), Vector2.ZERO).x + float(context.get("boss_paddle_width", 0.0)) * 0.5
			spinning_claw_direction = 1 if ball_center_x < boss_center_x else -1
			claw_triggered = true
			_play_audio(deps, "play_stage2_molewang_spinning_claw")
	var result := {
		"molewang_tunnel_triggered": false,
		"molewang_spinning_claw_triggered": claw_triggered,
		"molewang_parried_skill_id": parried_skill_id,
	}
	if claw_triggered:
		result["ball_vel"] = ball_vel * SPINNING_CLAW_BALL_SPEED_MULTIPLIER
		result["ball_spin_strength"] = SPINNING_CLAW_SPIN_STRENGTH
		result["ball_spin_direction"] = spinning_claw_direction
	return result


func handle_score_event(scoring_side: String, score_result: Dictionary, deps: Dictionary = {}) -> void:
	if _owns_boss:
		cancel(deps.get("owner", null))
	_stop_friend_moles()
	var phase_score := MatchScoreRules.boss_phase_trigger_score(score_result)
	if MatchScoreRules.is_boss_phase_terminal(score_result):
		friend_moles_pending = false
		return
	var trigger := phase_score >= 4 if bool(score_result.get("ember_mode", false)) else phase_score == 4
	if scoring_side == "player" and trigger and not friend_moles_triggered:
		friend_moles_pending = true


func get_boss_ai_context(_stage_background: Object = null) -> Dictionary:
	return {
		"stage2_boss_movement_locked": _owns_boss,
		"stage2_molewang_tunnel_scripted_active": _owns_boss,
		"stage2_water_cannon_phase": "idle",
		"stage2_boss_skill_status": status,
		"stage2_speed_defense_active": false,
		"stage2_speed_defense_status_immunity_active": false,
		"stage2_speed_defense_speed_multiplier": 1.0,
		"stage2_speed_defense_turn_multiplier": 1.0,
		"stage2_speed_defense_initial_speed_ratio": 0.0,
	}


func get_hud_context(_stage_background: Object = null, context: Dictionary = {}) -> Dictionary:
	return {
		"stage2_boss_skill_hud_active": true,
		"stage2_boss_skill_hud_boss_name": str(
			StageBossVariantCatalog.get_entry(STAGE_ID, VARIANT_ID).get("display_name", "보스")
		),
		"stage2_boss_skill_hud_speech": _get_speech(),
		"stage2_boss_skill_hud_status": status,
		"stage2_boss_skill_hud_skills": [
			_build_tunnel_skill(context),
			_build_spinning_claw_skill(),
			_build_skill("friend_moles", "지굴원군", friend_moles_active, _get_friend_moles_hud_cooldown_sec(), float(FRIEND_MOLES_COOLDOWN_TICKS) / float(PHYSICS_TICKS_PER_SECOND), Color(0.94, 0.72, 0.16), "event_cycle"),
		],
	}


# HUD 범퍼 페이로드: 선택 카드만 준비. 지굴원군은 점수 이벤트로 열리는 사이클이라 열린 뒤에만 남은 대기를 비운다.
func reset_slot_cooldown(skill_id: String) -> bool:
	match skill_id:
		"tunnel_raid":
			tunnel_cooldown = 0.0
		"spinning_claw":
			spinning_claw_cooldown = 0.0
		"friend_moles":
			if not friend_moles_triggered:
				return false
			friend_moles_cooldown_ticks_remaining = 0
		_:
			return false
	return true


func get_pressure_snapshot(_context: Dictionary = {}) -> Dictionary:
	return {
		"tunnel_cooldown": tunnel_cooldown,
		"spinning_claw_cooldown": spinning_claw_cooldown,
	}


func can_activate_spinning_claw() -> bool:
	return (
		not tunnel_active
		and not _owns_boss
		and spinning_claw_cooldown <= 0.0
	)


func can_activate_tunnel(context: Dictionary) -> bool:
	var ball_active := bool(context.get("ball_active", _last_tunnel_ball_active))
	var waiting_for_serve := bool(context.get("waiting_for_serve", _last_tunnel_waiting_for_serve))
	return (
		not tunnel_active
		and not _owns_boss
		and tunnel_cooldown <= 0.0
		and spinning_claw_timer <= 0.0
		and ball_active
		and not waiting_for_serve
		and not _is_competing_boss_script_active(context)
	)


func get_actor_draw_context() -> Dictionary:
	return {
		"stage_boss_variant": VARIANT_ID,
		"molewang_tunnel_active": tunnel_active,
		"molewang_tunnel_phase": tunnel_phase,
		"molewang_tunnel_warning_active": tunnel_active and tunnel_phase == "dig",
		"molewang_tunnel_boss_collision_blocked": tunnel_active and tunnel_phase == "return",
		"molewang_tunnel_progress": _phase_progress(),
		"molewang_tunnel_target_x": tunnel_target_x,
		"molewang_tunnel_scripted_boss_pos": tunnel_scripted_pos,
		"molewang_tunnel_mounds": tunnel_mounds.duplicate(true),
		"molewang_tunnel_particles": tunnel_particles.duplicate(true),
		"molewang_tunnel_spikes": [],
		"molewang_spinning_claw_active": spinning_claw_timer > 0.0,
		"molewang_spinning_claw_progress": 1.0 - spinning_claw_timer / SPINNING_CLAW_DURATION_SEC if spinning_claw_timer > 0.0 else 0.0,
		"molewang_spinning_claw_direction": spinning_claw_direction,
		"molewang_hit_emerge_progress": hit_emerge_timer / 0.65,
		"molewang_friend_moles": friend_moles.duplicate(true),
		"molewang_friend_mole_particles": friend_mole_particles.duplicate(true),
	}


func get_status() -> String:
	return status


func has_scripted_boss_ownership() -> bool:
	return tunnel_active or _owns_boss or _release_pending


func is_speed_defense_active() -> bool:
	return false


func is_boss_status_immune() -> bool:
	return false


func get_quake_cooldown() -> float:
	return tunnel_cooldown


func get_water_cannon_delay() -> float:
	return 0.0


func get_water_cannon_delay_total() -> float:
	return 0.0


func defer_water_cannon_after_rock_spawn(_delay_sec: float = 7.0) -> void:
	pass


func cancel(owner: Object = null) -> Dictionary:
	var had_ownership := _owns_boss or tunnel_active or _release_pending
	tunnel_active = false
	tunnel_phase = "idle"
	tunnel_timer = 0.0
	tunnel_mound_accumulator = 0.0
	tunnel_travel_pulse_count = 0
	tunnel_strike_applied = false
	tunnel_player_hit_consumed = false
	tunnel_player_hit_iframes_remaining = 0.0
	tunnel_mounds.clear()
	tunnel_particles.clear()
	status = "charging"
	if not had_ownership:
		return {}
	_owns_boss = true
	_release_pending = true
	_release_adopts_context_position = false
	if owner == null:
		return {}
	var result := _build_release_boss_result()
	owner.set("boss_pos", result["boss_pos"])
	owner.set("boss_vel", 0.0)
	owner.set("stage2_molewang_tunnel_scripted_active", false)
	_owns_boss = false
	_release_pending = false
	_release_adopts_context_position = false
	return result


func _try_activate_tunnel(context: Dictionary, deps: Dictionary) -> Dictionary:
	# Auto trigger (user decision 2026-09-14): the first production update on
	# which the shared readiness predicate holds starts the dig by itself. The
	# parry gate consumes the same 25-second reload so a guarded boss cannot
	# retry every frame.
	if BossSkillParryGate.try_parry("tunnel_raid", "땅굴파기", context, deps):
		tunnel_cooldown = TUNNEL_COOLDOWN_SEC
		return {
			"molewang_tunnel_triggered": false,
			"molewang_tunnel_burst_rock_count": 0,
			"molewang_parried_skill_id": "tunnel_raid",
		}
	_activate_tunnel(context, deps)
	# The normal contact emerge pose and the tunnel dig pose share the same
	# renderer channel. The tunnel owns the pose from the activation frame.
	hit_emerge_timer = 0.0
	var result := _build_scripted_boss_result(true)
	result["molewang_tunnel_triggered"] = true
	result["molewang_tunnel_burst_rock_count"] = tunnel_burst_rock_count
	result["molewang_parried_skill_id"] = ""
	return result


func _activate_tunnel(context: Dictionary, deps: Dictionary) -> void:
	tunnel_active = true
	tunnel_phase = "dig"
	tunnel_timer = 0.0
	tunnel_mound_accumulator = 0.0
	tunnel_mounds.clear()
	tunnel_particles.clear()
	tunnel_travel_pulse_count = 0
	tunnel_strike_applied = false
	tunnel_player_hit_consumed = false
	tunnel_player_hit_iframes_remaining = 0.0
	var live_boss_pos := Field.boss_pos(context)
	var home_y := Field.boss_y(context)
	tunnel_home_pos = Vector2(live_boss_pos.x, home_y)
	tunnel_scripted_pos = tunnel_home_pos
	tunnel_travel_start_pos = tunnel_home_pos
	tunnel_emerge_pos = _resolve_tunnel_emerge_pos(context)
	tunnel_target_x = tunnel_emerge_pos.x + float(context.get("boss_paddle_width", 100.0)) * 0.5
	tunnel_cooldown = TUNNEL_COOLDOWN_SEC
	_owns_boss = true
	_release_pending = false
	_release_adopts_context_position = false
	status = _resolve_status()
	_spawn_tunnel_mound(_boss_ground_point(context), 0.85)
	_spawn_tunnel_particles(_boss_ground_point(context), 8, "dust", Color("a66a32"), 1.5, 4.0, 3.0, 7.0)
	_spawn_tunnel_particles(_boss_ground_point(context), 6, "debris", Color("75451f"), 2.5, 6.0, 2.0, 5.0)
	tunnel_burst_rock_count = _spawn_tunnel_burst_rocks(context, deps)
	_play_audio(deps, "play_stage2_molewang_tunnel_start")


func _spawn_tunnel_burst_rocks(context: Dictionary, deps: Dictionary) -> int:
	# The dig point throws a short-lived defensive rock wall onto the boss row,
	# mirroring the Cheongringwi crisis wall while the boss is underground. The
	# stage background owns count, scatter, arc, and the timed crumble.
	var stage_background: Object = deps.get("stage_background", null)
	if stage_background == null or not stage_background.has_method("spawn_tunnel_burst_rocks"):
		return 0
	if stage_background.has_method("sync_playfield_context"):
		stage_background.sync_playfield_context(context)
	return int(stage_background.spawn_tunnel_burst_rocks(_boss_ground_point(context), deps))


func _update_tunnel(step: float, context: Dictionary, deps: Dictionary) -> Dictionary:
	tunnel_timer += step
	var result := _build_scripted_boss_result(true)
	match tunnel_phase:
		"dig":
			var dig_ratio := clampf(tunnel_timer / TUNNEL_DIG_SEC, 0.0, 1.0)
			var boss_height := float(context.get("boss_hitbox_height", 40.0))
			tunnel_scripted_pos = tunnel_home_pos + Vector2(0.0, boss_height * 0.70 * _ease_in_out(dig_ratio))
			if tunnel_timer >= TUNNEL_DIG_SEC:
				tunnel_travel_start_pos = tunnel_scripted_pos
				tunnel_phase = "travel"
				tunnel_timer = 0.0
				tunnel_mound_accumulator = 0.0
		"travel":
			var travel_ratio := clampf(tunnel_timer / TUNNEL_TRAVEL_SEC, 0.0, 1.0)
			tunnel_scripted_pos = tunnel_travel_start_pos.lerp(tunnel_emerge_pos, _ease_in_out(travel_ratio))
			tunnel_mound_accumulator += step
			while tunnel_mound_accumulator >= TUNNEL_MOUND_INTERVAL_SEC and tunnel_travel_pulse_count < TUNNEL_MAX_MOUNDS:
				tunnel_mound_accumulator -= TUNNEL_MOUND_INTERVAL_SEC
				_spawn_tunnel_travel_pulse(context, deps)
			if tunnel_timer >= TUNNEL_TRAVEL_SEC:
				while tunnel_travel_pulse_count < TUNNEL_MAX_MOUNDS:
					_spawn_tunnel_travel_pulse(context, deps)
				tunnel_scripted_pos = tunnel_emerge_pos
				tunnel_phase = "emerge"
				tunnel_timer = 0.0
				result.merge(_enter_tunnel_emerge(context, deps), true)
		"emerge":
			tunnel_scripted_pos = tunnel_emerge_pos
			if not tunnel_strike_applied:
				result.merge(_enter_tunnel_emerge(context, deps), true)
			else:
				# The visible paddle remains a hostile overlap throughout emerge.
				# Re-check the live AABB so the explicit repeat-hit i-frame branch is
				# production-reachable instead of being dead state after the entry hit.
				result.merge(_apply_tunnel_emergence_hit(context, deps), true)
			if tunnel_timer >= TUNNEL_EMERGE_SEC:
				tunnel_phase = "return"
				tunnel_timer = 0.0
				_spawn_tunnel_particles(_boss_ground_point(context), 10, "dust", Color("875126"), 1.5, 4.5, 2.0, 5.0)
		"return":
			var return_ratio := clampf(tunnel_timer / TUNNEL_RETURN_SEC, 0.0, 1.0)
			tunnel_scripted_pos = tunnel_emerge_pos.lerp(tunnel_home_pos, _ease_in_out(return_ratio))
			if tunnel_timer >= TUNNEL_RETURN_SEC:
				return _finish_tunnel()
	result.merge(_build_scripted_boss_result(true), true)
	return result


func _spawn_tunnel_travel_pulse(context: Dictionary, deps: Dictionary) -> void:
	tunnel_travel_pulse_count += 1
	var pulse_ratio := float(tunnel_travel_pulse_count) / float(TUNNEL_MAX_MOUNDS)
	var pulse_pos := tunnel_travel_start_pos.lerp(tunnel_emerge_pos, _ease_in_out(pulse_ratio))
	var boss_width := float(context.get("boss_paddle_width", 100.0))
	var boss_height := float(context.get("boss_hitbox_height", 40.0))
	var ground_pos := pulse_pos + Vector2(boss_width * 0.5, boss_height)
	_spawn_tunnel_mound(ground_pos, 0.55 + pulse_ratio * 0.45)
	_spawn_tunnel_particles(ground_pos, 5, "dust", Color("96602d"), 1.0, 3.5, 1.5, 4.0)
	_play_audio(deps, "play_stage2_molewang_tunnel_spike")


func _enter_tunnel_emerge(context: Dictionary, deps: Dictionary) -> Dictionary:
	if tunnel_strike_applied:
		return {}
	tunnel_strike_applied = true
	var impact_pos := _boss_ground_point(context)
	_spawn_tunnel_mound(impact_pos, 1.35)
	_spawn_tunnel_particles(impact_pos, 18, "dust", Color("bd7a38"), 2.0, 6.5, 3.0, 8.0)
	_spawn_tunnel_particles(impact_pos, 18, "debris", Color("6f4225"), 3.0, 8.5, 2.5, 7.5)
	_spawn_tunnel_particles(impact_pos, 4, "spark", Color("f1bd5c"), 4.5, 9.0, 1.5, 3.0)
	var feedback: Object = deps.get("feedback", null)
	if feedback != null and feedback.has_method("max_screen_shake"):
		feedback.max_screen_shake(0.10, 4.0)
	_play_audio(deps, "play_stage2_molewang_tunnel_impact")
	return _apply_tunnel_emergence_hit(context, deps)


func _apply_tunnel_emergence_hit(context: Dictionary, deps: Dictionary) -> Dictionary:
	var boss_size := Vector2(
		maxf(1.0, float(context.get("boss_paddle_width", 100.0))),
		maxf(1.0, float(context.get("boss_hitbox_height", 40.0)))
	)
	var boss_rect := Rect2(tunnel_scripted_pos, boss_size)
	var player_rects: Array[Rect2] = collision_geometry.get_player_interaction_rects_from_context(
		context,
		deps,
		Vector2(155.0, 50.0)
	)
	var hit_rect := Rect2()
	for player_rect in player_rects:
		if boss_rect.intersects(player_rect):
			hit_rect = player_rect
			break
	if hit_rect.size.x <= 0.0 or hit_rect.size.y <= 0.0:
		return {"molewang_tunnel_emerged": true}
	if tunnel_player_hit_consumed:
		if tunnel_player_hit_iframes_remaining > 0.0:
			return {
				"molewang_tunnel_player_hit": false,
				"molewang_tunnel_player_hit_blocked_by_iframes": true,
			}
		return {
			"molewang_tunnel_player_hit": false,
			"molewang_tunnel_player_hit_blocked_by_single_strike": true,
		}
	if tunnel_player_hit_iframes_remaining > 0.0:
		return {
			"molewang_tunnel_player_hit": false,
			"molewang_tunnel_player_hit_blocked_by_iframes": true,
		}
	tunnel_player_hit_consumed = true
	tunnel_player_hit_iframes_remaining = TUNNEL_PLAYER_HIT_IFRAMES
	var hit_result := {"molewang_tunnel_player_hit": true}
	if PlayerKnockbackImmunity.is_cleanse_immune(deps, context):
		hit_result["molewang_tunnel_player_hit_blocked_by_cleanse"] = true
		return hit_result
	if PlayerKnockbackImmunity.try_block_player_stun(deps, context, "molewang_tunnel_raid"):
		hit_result["molewang_tunnel_player_hit_blocked_by_armor"] = true
		return hit_result
	var player_center_x := hit_rect.position.x + hit_rect.size.x * 0.5
	var boss_center_x := tunnel_scripted_pos.x + boss_size.x * 0.5
	var direction := 1.0 if player_center_x >= boss_center_x else -1.0
	var status_effect_state: Object = deps.get("status_effect_state", null)
	if status_effect_state != null and status_effect_state.has_method("apply_status"):
		status_effect_state.apply_status(
			"player",
			"stun",
			TUNNEL_PLAYER_STUN_FRAMES,
			{"source": "molewang_tunnel_raid", "cleansable": true},
			"molewang_tunnel_raid"
		)
	var movement_state: Object = deps.get("movement_state", null)
	if movement_state != null and movement_state.has_method("start_knockback"):
		movement_state.start_knockback(
			direction * TUNNEL_PLAYER_KNOCKBACK_SPEED,
			18.0,
			0.90,
			true,
			true
		)
	hit_result["molewang_tunnel_player_stunned"] = true
	hit_result["molewang_tunnel_player_knockback_vel"] = direction * TUNNEL_PLAYER_KNOCKBACK_SPEED
	return hit_result


func _resolve_tunnel_emerge_pos(context: Dictionary) -> Vector2:
	var player_pos := Field.player_pos(context)
	var player_size := _as_vector2(context.get("player_paddle_size", Vector2(155.0, 50.0)), Vector2(155.0, 50.0))
	var boss_width := maxf(1.0, float(context.get("boss_paddle_width", 100.0)))
	var boss_height := maxf(1.0, float(context.get("boss_hitbox_height", 40.0)))
	var play_left := Field.Bounds.get_left(context)
	var play_right := Field.Bounds.get_right(context)
	var field_height := float(context.get("height", 750.0))
	var target_x := player_pos.x + player_size.x * 0.5 - boss_width * 0.5
	# Surface close enough to the player paddle for the attack to read as a
	# committed lower emerge instead of stopping in the shallow mid-field band.
	var target_y := player_pos.y - boss_height * 0.25
	return Vector2(
		clampf(target_x, play_left, play_right - boss_width),
		clampf(target_y, Field.boss_y(context), field_height - boss_height)
	)


func _boss_ground_point(context: Dictionary) -> Vector2:
	return tunnel_scripted_pos + Vector2(
		float(context.get("boss_paddle_width", 100.0)) * 0.5,
		float(context.get("boss_hitbox_height", 40.0))
	)


func _spawn_tunnel_mound(pos: Vector2, intensity: float) -> void:
	tunnel_mounds.append({
		"pos": pos,
		"age": 0.0,
		"life": 1.25,
		"intensity": intensity,
	})
	while tunnel_mounds.size() > TUNNEL_MAX_MOUNDS:
		tunnel_mounds.pop_front()


func _spawn_tunnel_particles(
	pos: Vector2,
	count: int,
	kind: String,
	color: Color,
	min_speed: float,
	max_speed: float,
	min_size: float,
	max_size: float
) -> void:
	for _index in range(count):
		var angle := tunnel_fx_rng.randf_range(PI * 1.08, PI * 1.92)
		var speed := tunnel_fx_rng.randf_range(min_speed, max_speed)
		tunnel_particles.append({
			"kind": kind,
			"pos": pos + Vector2(tunnel_fx_rng.randf_range(-12.0, 12.0), tunnel_fx_rng.randf_range(-3.0, 3.0)),
			"vel": Vector2(cos(angle) * speed, sin(angle) * speed),
			"size": tunnel_fx_rng.randf_range(min_size, max_size),
			"age": 0.0,
			"life": tunnel_fx_rng.randf_range(0.35, 0.75),
			"color": color,
		})
	while tunnel_particles.size() > 96:
		tunnel_particles.pop_front()


func _update_tunnel_fx(step: float) -> void:
	for index in range(tunnel_mounds.size() - 1, -1, -1):
		var mound: Dictionary = tunnel_mounds[index]
		mound["age"] = float(mound.get("age", 0.0)) + step
		if float(mound["age"]) >= float(mound.get("life", 1.0)):
			tunnel_mounds.remove_at(index)
		else:
			tunnel_mounds[index] = mound
	var frame_step := step * 60.0
	for index in range(tunnel_particles.size() - 1, -1, -1):
		var particle: Dictionary = tunnel_particles[index]
		particle["age"] = float(particle.get("age", 0.0)) + step
		if float(particle["age"]) >= float(particle.get("life", 0.5)):
			tunnel_particles.remove_at(index)
			continue
		var velocity := _as_vector2(particle.get("vel", Vector2.ZERO), Vector2.ZERO)
		particle["pos"] = _as_vector2(particle.get("pos", Vector2.ZERO), Vector2.ZERO) + velocity * frame_step
		velocity.y += 0.18 * frame_step
		velocity *= pow(0.94, frame_step)
		particle["vel"] = velocity
		tunnel_particles[index] = particle


func _finish_tunnel() -> Dictionary:
	tunnel_active = false
	tunnel_phase = "idle"
	tunnel_timer = 0.0
	tunnel_scripted_pos = tunnel_home_pos
	_owns_boss = false
	_release_pending = false
	_release_adopts_context_position = false
	return _build_release_boss_result()


func _consume_pending_release(context: Dictionary) -> Dictionary:
	if not _release_pending:
		return {}
	if not context.has("boss_pos") and not context.has("boss_y"):
		return {}
	if _release_adopts_context_position:
		var reset_boss_pos := _as_vector2(context.get("boss_pos", tunnel_home_pos), tunnel_home_pos)
		tunnel_home_pos = Vector2(reset_boss_pos.x, float(context.get("boss_y", reset_boss_pos.y)))
	tunnel_scripted_pos = tunnel_home_pos
	_owns_boss = false
	_release_pending = false
	_release_adopts_context_position = false
	return _build_release_boss_result()


func _build_scripted_boss_result(active: bool) -> Dictionary:
	return {
		"boss_pos": tunnel_scripted_pos,
		"boss_vel": 0.0,
		"stage2_molewang_tunnel_scripted_active": active,
		# The homeward dive is underground: no ball contact with the boss body.
		"stage2_molewang_tunnel_boss_collision_blocked": active and tunnel_phase == "return",
	}


func _build_release_boss_result() -> Dictionary:
	return {
		"boss_pos": tunnel_home_pos,
		"boss_vel": 0.0,
		"stage2_molewang_tunnel_scripted_active": false,
		"stage2_molewang_tunnel_boss_collision_blocked": false,
	}


func _ease_in_out(value: float) -> float:
	var normalized := clampf(value, 0.0, 1.0)
	return normalized * normalized * (3.0 - 2.0 * normalized)


func _is_competing_boss_script_active(context: Dictionary) -> bool:
	if context.has("lingpet_puppet_grab_active") or context.has("stage2_molewang_tunnel_scripted_active"):
		return (
			bool(context.get("lingpet_puppet_grab_active", false))
			or bool(context.get("stage2_molewang_tunnel_scripted_active", false))
		)
	var owner: Object = context.get("owner", null) as Object
	if owner == null:
		return _last_competing_boss_script_active
	return (
		bool(owner.get("lingpet_puppet_grab_active"))
		or bool(owner.get("stage2_molewang_tunnel_scripted_active"))
	)


func _record_tunnel_activation_context(context: Dictionary) -> void:
	_last_tunnel_ball_active = bool(context.get("ball_active", false))
	_last_tunnel_waiting_for_serve = bool(context.get("waiting_for_serve", true))
	_last_competing_boss_script_active = _is_competing_boss_script_active(context)


func _update_friend_moles_cycle(context: Dictionary) -> void:
	if not bool(context.get("ball_active", false)) or bool(context.get("waiting_for_serve", false)):
		return
	if friend_moles_cooldown_ticks_remaining > 0:
		# 정수 틱이라 분노 배율의 소수 나머지를 넘겨 평균 감소량을 맞춘다(1.25배 = 4틱에 5틱).
		_friend_moles_cooldown_tick_carry += float(context.get("boss_skill_cooldown_tick_scale", 1.0))
		var cooldown_ticks := int(_friend_moles_cooldown_tick_carry)
		_friend_moles_cooldown_tick_carry -= float(cooldown_ticks)
		friend_moles_cooldown_ticks_remaining = maxi(0, friend_moles_cooldown_ticks_remaining - cooldown_ticks)
	if friend_moles_active:
		friend_moles_duration_ticks_remaining -= 1
		if friend_moles_duration_ticks_remaining <= 0:
			_stop_friend_moles()
	if not friend_moles_active and friend_moles_triggered and friend_moles_cooldown_ticks_remaining <= 0:
		_activate_friend_moles()


func _activate_friend_moles() -> void:
	friend_moles_active = true
	friend_moles_duration_ticks_remaining = FRIEND_MOLES_DURATION_TICKS
	friend_moles_cooldown_ticks_remaining = FRIEND_MOLES_COOLDOWN_TICKS
	friend_moles_spawn_timer = 0.0


func _stop_friend_moles() -> void:
	friend_moles_active = false
	friend_moles_duration_ticks_remaining = 0
	friend_moles_spawn_timer = 0.0
	friend_moles.clear()
	friend_mole_particles.clear()


func _update_friend_moles(step: float, context: Dictionary, deps: Dictionary) -> Dictionary:
	_update_friend_mole_particles(step)
	if friend_moles_active:
		friend_moles_spawn_timer += step
		while friend_moles_spawn_timer >= FRIEND_MOLE_SPAWN_SEC:
			friend_moles_spawn_timer -= FRIEND_MOLE_SPAWN_SEC
			friend_moles.append({
				"pos": Vector2(rng.randf_range(Field.x(30.0, context), Field.x(730.0, context)), rng.randf_range(150.0, 600.0)),
				"age": 0.0,
				"phase": "rising",
				"phase_age": 0.0,
				"golden": true,
				"hit": false,
			})
			var spawned_mole: Dictionary = friend_moles.back()
			var spawn_pos := _as_vector2(spawned_mole.get("pos", Vector2.ZERO), Vector2.ZERO)
			_spawn_friend_mole_particles(spawn_pos, 8, "dirt", Color("8b5a2b"), 1.0, 3.0, 2.0, 4.0, 15.0 / 60.0, 25.0 / 60.0, -1.0)
			_play_audio(deps, "play_stage2_friend_mole_spawn")
	var result := {}
	var ball_pos := _as_vector2(context.get("ball_pos", Vector2.ZERO), Vector2.ZERO)
	var ball_vel := _as_vector2(context.get("ball_vel", Vector2.ZERO), Vector2.ZERO)
	var ball_radius := maxf(1.0, float(context.get("ball_size", 28.6)) * 0.5)
	for idx in range(friend_moles.size() - 1, -1, -1):
		var mole: Dictionary = friend_moles[idx]
		mole["age"] = float(mole.get("age", 0.0)) + step
		mole["phase_age"] = float(mole.get("phase_age", 0.0)) + step
		var center := _as_vector2(mole.get("pos", Vector2.ZERO), Vector2.ZERO)
		var phase := str(mole.get("phase", "rising"))
		if phase in ["rising", "hold"] and not bool(mole.get("hit", false)) and _is_point_in_smoke(center, context, deps):
			mole["phase"] = "falling"
			mole["phase_age"] = 0.0
			_spawn_friend_mole_particles(center, 6, "smoke", Color("b4b4b4"), 1.5, 3.5, 3.0, 6.0, 12.0 / 60.0, 20.0 / 60.0, -1.0)
			friend_moles[idx] = mole
			continue
		match phase:
			"rising":
				if float(mole["phase_age"]) >= FRIEND_MOLE_RISE_SEC:
					mole["phase"] = "hold"
					mole["phase_age"] = 0.0
			"hold":
				if float(mole["phase_age"]) >= FRIEND_MOLE_HOLD_SEC:
					mole["phase"] = "falling"
					mole["phase_age"] = 0.0
				if not bool(mole.get("hit", false)) and ball_pos.distance_to(center) <= FRIEND_MOLE_RADIUS + ball_radius:
					ball_vel.y = -ball_vel.y
					ball_vel.x += rng.randf_range(-1.5, 1.5)
					mole["hit"] = true
					mole["phase"] = "falling"
					mole["phase_age"] = 0.0
					result["ball_vel"] = ball_vel
					_spawn_friend_mole_particles(center, 10, "hit", Color("ffd73c"), 2.0, 5.0, 2.0, 5.0, 15.0 / 60.0, 30.0 / 60.0, -1.5)
					_spawn_friend_mole_particles(center, 6, "star", Color("fff2a3"), 2.0, 4.0, 3.0, 5.0, 18.0 / 60.0, 28.0 / 60.0, -1.2)
					_play_audio(deps, "play_stage2_friend_mole_hit")
					_spawn_starpoint(center, deps, context)
			"falling":
				if float(mole["phase_age"]) >= FRIEND_MOLE_FALL_SEC:
					friend_moles.remove_at(idx)
					continue
		friend_moles[idx] = mole
	return result


func _update_friend_mole_particles(step: float) -> void:
	var frame_step := step * 60.0
	for idx in range(friend_mole_particles.size() - 1, -1, -1):
		var particle: Dictionary = friend_mole_particles[idx]
		particle["age"] = float(particle.get("age", 0.0)) + step
		if float(particle["age"]) >= float(particle.get("life", 0.25)):
			friend_mole_particles.remove_at(idx)
			continue
		var velocity := _as_vector2(particle.get("vel", Vector2.ZERO), Vector2.ZERO)
		particle["pos"] = _as_vector2(particle.get("pos", Vector2.ZERO), Vector2.ZERO) + velocity * frame_step
		velocity.y += 0.1 * frame_step
		velocity *= pow(0.95, frame_step)
		particle["vel"] = velocity
		friend_mole_particles[idx] = particle


func _spawn_friend_mole_particles(
	pos: Vector2,
	count: int,
	kind: String,
	color: Color,
	min_speed: float,
	max_speed: float,
	min_size: float,
	max_size: float,
	min_life: float,
	max_life: float,
	vertical_bias: float
) -> void:
	for _index in range(count):
		var angle := rng.randf_range(0.0, TAU)
		var speed := rng.randf_range(min_speed, max_speed)
		friend_mole_particles.append({
			"kind": kind,
			"pos": pos,
			"vel": Vector2(cos(angle) * speed, sin(angle) * speed + vertical_bias),
			"size": rng.randf_range(min_size, max_size),
			"age": 0.0,
			"life": rng.randf_range(min_life, max_life),
			"color": color,
		})


func _is_point_in_smoke(pos: Vector2, context: Dictionary, deps: Dictionary) -> bool:
	for value in _get_smoke_zones(context, deps):
		if not (value is Dictionary):
			continue
		var zone: Dictionary = value
		var opacity := float(zone.get("opacity", 0.0))
		var threshold := 50.0 if opacity > 1.0 else 0.20
		if opacity <= threshold:
			continue
		var fallback_center := Vector2(float(zone.get("x", 0.0)), float(zone.get("y", 0.0)))
		var center := _as_vector2(zone.get("position", zone.get("center", zone.get("pos", fallback_center))), fallback_center)
		var radius_y := float(zone.get("radius_y", zone.get("radius", 0.0)))
		var radius_x := float(zone.get("radius_x", radius_y))
		if radius_x <= 0.0 or radius_y <= 0.0:
			continue
		var relative := pos - center
		if relative.x * relative.x / (radius_x * radius_x) + relative.y * relative.y / (radius_y * radius_y) <= 1.0:
			return true
	return false


func _get_smoke_zones(context: Dictionary, deps: Dictionary) -> Array:
	for key in ["smoke_zones", "active_item_tear_gas_zones", "tear_gas_zones"]:
		var value: Variant = context.get(key, [])
		if value is Array and not value.is_empty():
			return value
	var runtime: Object = deps.get("active_item_runtime", null)
	if runtime != null:
		if runtime.has_method("get_tear_gas_zones"):
			var runtime_zones: Variant = runtime.get_tear_gas_zones()
			if runtime_zones is Array and not runtime_zones.is_empty():
				return runtime_zones
		var throw_controller: Object = runtime.get("throw_controller")
		if throw_controller != null and throw_controller.has_method("get_tear_gas_zones"):
			var controller_zones: Variant = throw_controller.get_tear_gas_zones()
			if controller_zones is Array:
				return controller_zones
	return []


func _spawn_starpoint(pos: Vector2, deps: Dictionary, context: Dictionary) -> void:
	var stage_background: Object = deps.get("stage_background", null)
	if stage_background != null and stage_background.has_method("spawn_starpoint_drop"):
		stage_background.spawn_starpoint_drop(pos, "golden_mole", deps, context)


func _resolve_status() -> String:
	if tunnel_active:
		return "tunnel_%s" % tunnel_phase
	if spinning_claw_timer > 0.0:
		return "spinning_claw"
	if friend_moles_active:
		return "friend_moles"
	return "charging"


func _phase_progress() -> float:
	match tunnel_phase:
		"dig":
			return clampf(tunnel_timer / TUNNEL_DIG_SEC, 0.0, 1.0)
		"travel":
			return clampf(tunnel_timer / TUNNEL_TRAVEL_SEC, 0.0, 1.0)
		"emerge":
			return clampf(tunnel_timer / TUNNEL_EMERGE_SEC, 0.0, 1.0)
		"return":
			return clampf(tunnel_timer / TUNNEL_RETURN_SEC, 0.0, 1.0)
	return 0.0


func _get_speech() -> String:
	if tunnel_active:
		return "땅굴파기!"
	if spinning_claw_timer > 0.0:
		return "할퀴기!"
	if friend_moles_active:
		return "친구들! 도와줘!"
	return ""


func _get_friend_moles_hud_cooldown_sec() -> float:
	if friend_moles_active:
		return 0.0
	if not friend_moles_triggered:
		return float(FRIEND_MOLES_COOLDOWN_TICKS) / float(PHYSICS_TICKS_PER_SECOND)
	return float(friend_moles_cooldown_ticks_remaining) / float(PHYSICS_TICKS_PER_SECOND)


func _build_skill(
	id: String,
	label: String,
	active: bool,
	cooldown: float,
	total: float,
	color: Color,
	cooldown_contract: String = "time",
	trigger_type: String = BossSkillTriggerClass.TRIGGER_INSTANT
) -> Dictionary:
	var normalized_cooldown: float = maxf(0.0, cooldown)
	var normalized_total: float = maxf(0.001, total)
	var ready: bool = not active and normalized_cooldown <= 0.0
	var skill_status := "casting" if active else ("ready" if ready else "charging")
	var progress := clampf(1.0 - normalized_cooldown / normalized_total, 0.0, 1.0)
	return {
		"id": id,
		"label": label,
		"active": active,
		"cooldown": normalized_cooldown,
		"cooldown_remaining": normalized_cooldown,
		"cooldown_total": normalized_total,
		"cooldown_progress": progress,
		"status": skill_status,
		"ready": ready,
		"cooldown_contract": cooldown_contract,
		"trigger_type": trigger_type,
		"initial_ready_allowed": false,
		"progress": progress,
		"color": color,
	}


func _build_spinning_claw_skill() -> Dictionary:
	var active := spinning_claw_timer > 0.0
	var skill := _build_skill(
		"spinning_claw",
		"할퀴기",
		active,
		spinning_claw_cooldown,
		SPINNING_CLAW_COOLDOWN_SEC,
		Color(0.96, 0.78, 0.28),
		"time",
		BossSkillTriggerClass.TRIGGER_ON_BOSS_HIT
	)
	var ready := can_activate_spinning_claw()
	skill["ready"] = ready
	skill["status"] = "casting" if active else ("ready" if ready else "charging")
	skill["progress"] = 1.0 if active else float(skill["cooldown_progress"])
	return skill


func _build_tunnel_skill(context: Dictionary) -> Dictionary:
	var skill := _build_skill(
		"tunnel_raid",
		"땅굴파기",
		tunnel_active,
		tunnel_cooldown,
		TUNNEL_COOLDOWN_SEC,
		Color(0.72, 0.43, 0.20),
		"time",
		BossSkillTriggerClass.TRIGGER_INSTANT
	)
	var ready := can_activate_tunnel(context)
	skill["ready"] = ready
	skill["status"] = "casting" if tunnel_active else ("ready" if ready else "charging")
	return skill


func _play_audio(deps: Dictionary, method_name: String) -> void:
	var audio: Object = deps.get("audio", null)
	if audio != null and audio.has_method(method_name):
		audio.call(method_name)


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback

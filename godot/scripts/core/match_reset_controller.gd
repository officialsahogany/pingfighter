extends RefCounted

const BattleSceneConfig := preload("res://scripts/core/battle_scene_config.gd")
const GameplayLoopAudioCleanup := preload("res://scripts/audio/gameplay_loop_audio_cleanup.gd")
const BossElectrocutionFieldHost := preload("res://scripts/effects/boss_electrocution_field_fx_host.gd")
const Stage4PonkAwakenAuraFxHost := preload("res://scripts/stages/stage4/stage4_ponk_awaken_aura_fx_host.gd")
const AngelBlessingRollOverlayHost := preload("res://scripts/hud/angel_blessing_roll_overlay_host.gd")
const EmberRoundPresentation := preload("res://scripts/hud/ember_round_presentation.gd")


# Runs on the physics tick that closes a match (scoreboard UPDATE_RESET_GAME),
# so every sub-step is labeled: a 370ms reset was once visible only as one
# opaque physics.scoreboard_result.reset_game_callback sample.
func reset_game(deps: Dictionary, callbacks: Dictionary) -> Dictionary:
	var perf_logger: Object = deps.get("perf_logger", null)
	_reset_runtime_perk_round_visuals(deps, false)
	var sample_start: int = _perf_begin(perf_logger)
	_reset_match_state(deps)
	_perf_end(perf_logger, "physics.match_reset.match_state", sample_start)
	sample_start = _perf_begin(perf_logger)
	var orb_hud_state: Object = _reset_hud_state(deps)
	_perf_end(perf_logger, "physics.match_reset.hud_state", sample_start)
	sample_start = _perf_begin(perf_logger)
	var active_item_slots: Array = _reset_item_runtimes(deps)
	_perf_end(perf_logger, "physics.match_reset.item_runtimes", sample_start)
	sample_start = _perf_begin(perf_logger)
	_reset_player_skill_state(deps)
	_perf_end(perf_logger, "physics.match_reset.player_skill_state", sample_start)
	sample_start = _perf_begin(perf_logger)
	_call_callback(callbacks, "reset_drive_input")
	_perf_end(perf_logger, "physics.match_reset.drive_input", sample_start)
	sample_start = _perf_begin(perf_logger)
	_reset_dash_state(deps, orb_hud_state)
	_perf_end(perf_logger, "physics.match_reset.dash_state", sample_start)
	sample_start = _perf_begin(perf_logger)
	_stop_reset_audio(deps)
	_perf_end(perf_logger, "physics.match_reset.audio_stop", sample_start)
	sample_start = _perf_begin(perf_logger)
	reset_stage_state(deps)
	_perf_end(perf_logger, "physics.match_reset.stage_state", sample_start)
	sample_start = _perf_begin(perf_logger)
	_call_callback(callbacks, "reset_ball")
	_perf_end(perf_logger, "physics.match_reset.reset_ball", sample_start)
	sample_start = _perf_begin(perf_logger)
	var result: Dictionary = _build_reset_result(active_item_slots, deps)
	_perf_end(perf_logger, "physics.match_reset.build_result", sample_start)
	return result


func reset_for_stage_transition(deps: Dictionary, callbacks: Dictionary) -> Dictionary:
	_reset_runtime_perk_round_visuals(deps, true)
	_reset_match_state(deps)
	_normalize_match_boundary_item_selections(deps)
	var orb_hud_state: Object = _reset_hud_state(deps)
	_reset_drive_input_cooldowns(deps)
	_call_callback(callbacks, "reset_drive_input")
	_reset_dash_state(deps, orb_hud_state)
	_stop_reset_audio(deps)
	reset_stage_state(deps)
	_call_callback(callbacks, "reset_ball")
	return _build_stage_transition_reset_result()


# Stage transition intentionally skips _reset_item_runtimes (equipment / perks /
# mythic progression must survive the boundary), so any per-match reward window
# parked inside those runtimes has to be normalized explicitly here. Pandora
# Legacy's queued selection is one: it is consumed at the next serve, and a serve
# that never came leaves it to open in the next stage after any round outcome.
# This is the stage half of the rule — match_score_event_controller normalizes on
# the match-ending point itself. Never move this into reset_round(): an ordinary
# won round must keep its pending across that round boundary.
func _normalize_match_boundary_item_selections(deps: Dictionary) -> void:
	var mythic_item_runtime: Object = deps.get("mythic_item_runtime", null)
	if mythic_item_runtime == null:
		return
	if mythic_item_runtime.has_method("normalize_pandora_legacy_selection_for_boundary"):
		mythic_item_runtime.normalize_pandora_legacy_selection_for_boundary()


func _reset_drive_input_cooldowns(deps: Dictionary) -> void:
	var drive_input_state: Object = deps.get("drive_input_state", null)
	if drive_input_state != null and drive_input_state.has_method("reset_cooldowns"):
		drive_input_state.reset_cooldowns()


func _reset_runtime_perk_round_visuals(deps: Dictionary, stage_transition: bool = false) -> void:
	var runtime_perk_state: Object = deps.get("runtime_perk_state", null)
	if runtime_perk_state != null and runtime_perk_state.has_method("reset_mystic_dice_round_visuals"):
		runtime_perk_state.reset_mystic_dice_round_visuals()
	if runtime_perk_state == null:
		return
	if stage_transition and runtime_perk_state.has_method("on_angel_blessing_stage_transition"):
		runtime_perk_state.on_angel_blessing_stage_transition(int(deps.get("next_stage", 0)))
	elif runtime_perk_state.has_method("on_angel_blessing_round_boundary"):
		runtime_perk_state.on_angel_blessing_round_boundary()


func _build_stage_transition_reset_result() -> Dictionary:
	# Stage transition only resets round-level / per-stage transient state.
	# Perks, items, equipment, mythic state, character skill state, paddle
	# scaling, and gear flags (sage_ring / megingjord / baal_boots / commando
	# bowling-trap-guard / suicide-drone) are intentionally NOT included so
	# the result applier reads from the owner and preserves currently
	# acquired progression across the stage boundary.
	return {
		"special_gauge": 0.0,
		"drive_text_timer_frames": 0.0,
		"optimus_energy_initialized": false,
	}


func _reset_match_state(deps: Dictionary) -> void:
	_call_reset(deps.get("scoreboard_state", null))
	_call_reset(deps.get("victory_highlight_playback_state", null))
	_call_reset(deps.get("boss_soul_ascension_state", null))
	_call_reset(deps.get("victory_highlight_recorder", null))
	# 승리 전리품 페이즈가 살아있는 채로 매치/스테이지가 리셋되면(F9 등)
	# 다음 매치의 프레임 플로우를 하이재킹하므로 매치 상태와 함께 정리한다.
	_call_reset(deps.get("victory_loot_phase_state", null))
	_call_reset(deps.get("score_state", null))
	var round_state: Object = deps.get("round_state", null)
	if round_state != null and round_state.has_method("reset_game"):
		round_state.reset_game()


func _reset_hud_state(deps: Dictionary) -> Object:
	var orb_hud_state: Object = deps.get("orb_hud_state", null)
	if orb_hud_state != null and orb_hud_state.has_method("reset_gauge"):
		orb_hud_state.reset_gauge(0)
	_call_reset(deps.get("active_hud_state", null))
	return orb_hud_state


func _reset_item_runtimes(deps: Dictionary) -> Array:
	var active_item_runtime: Object = deps.get("active_item_runtime", null)
	var active_item_slots: Array = []
	if active_item_runtime != null:
		if active_item_runtime.has_method("reset"):
			active_item_runtime.reset()
		if active_item_runtime.has_method("build_starting_slots"):
			var slots: Variant = active_item_runtime.build_starting_slots()
			if slots is Array:
				active_item_slots = slots

	_call_reset(deps.get("mythic_item_runtime", null))
	return active_item_slots


func _reset_player_skill_state(deps: Dictionary) -> void:
	var skill_states_value: Variant = deps.get("skill_states", [])
	if skill_states_value is Array:
		for skill_state in skill_states_value:
			_call_reset(skill_state)
	else:
		_call_reset(deps.get("skill_state", null))

	var drive_input_state: Object = deps.get("drive_input_state", null)
	if drive_input_state != null and drive_input_state.has_method("reset_cooldowns"):
		drive_input_state.reset_cooldowns()

	for key in [
		"smasher_plasma_state",
		"smasher_recovery_state",
		"smasher_cleanse_state",
		"status_effect_state",
		"smasher_warp_gate_state",
		"smasher_wheel_state",
		"smasher_overdrive_state",
		"smasher_void_phantom_state",
		"smasher_nimbus_ride_state",
		"smasher_nimbus_skill_runtime",
		"smasher_magnum_grip_state",
		"smasher_dash_spirit_state",
		"smasher_shield_kiting_state",
		"blacksmith_thor_shield_state",
		"blacksmith_turret_state",
		"laurel_leaf_shield_state",
		"monkey_blessing_delivery_state",
		"commando_reload_delivery_state",
		"runtime_perk_state",
		"dalji_vision_chosik_state",
		"gaksital_vision_chosik_state",
		"cheongringwi_vision_chosik_state",
		"yeonmyo_vision_chosik_state",
		"molewang_vision_chosik_state",
		"optimus_energy_state",
	]:
		_call_reset(deps.get(key, null))

	var skill_configs_value: Variant = deps.get("skill_configs", [])
	if skill_configs_value is Array:
		for skill_config in skill_configs_value:
			if skill_config != null and skill_config.has_method("reset_runtime_skills"):
				skill_config.reset_runtime_skills()

	var skill_runtimes_value: Variant = deps.get("skill_runtimes", [])
	if skill_runtimes_value is Array:
		for skill_runtime in skill_runtimes_value:
			_call_reset(skill_runtime)


func _reset_dash_state(deps: Dictionary, orb_hud_state: Object) -> void:
	var dash_state: Object = deps.get("dash_state", null)
	if dash_state == null:
		return
	if dash_state.has_method("reset_full"):
		dash_state.reset_full(_get_dash_token_capacity(deps))
	if orb_hud_state != null and dash_state.has_method("get_snapshot") and orb_hud_state.has_method("reset_dash_tokens"):
		var dash_snapshot: Dictionary = dash_state.get_snapshot()
		orb_hud_state.reset_dash_tokens(int(dash_snapshot.get("tokens", 0)))


func _get_dash_token_capacity(deps: Dictionary) -> int:
	var base_tokens: int = max(
		1,
		int(deps.get("starting_dash_tokens", BattleSceneConfig.DEFAULT_STARTING_DASH_TOKENS))
	)
	var runtime_perk_state: Object = deps.get("runtime_perk_state", null)
	var mythic_item_runtime: Object = deps.get("mythic_item_runtime", null)
	if mythic_item_runtime != null and mythic_item_runtime.has_method("get_dash_token_capacity"):
		return max(1, int(mythic_item_runtime.get_dash_token_capacity(base_tokens, runtime_perk_state)))
	if runtime_perk_state != null and runtime_perk_state.has_method("get_runtime_skill_bonus"):
		base_tokens += int(runtime_perk_state.get_runtime_skill_bonus("dash_amplification"))
	return max(1, base_tokens)


func _stop_reset_audio(deps: Dictionary) -> void:
	var audio: Object = deps.get("audio", null)
	if audio == null:
		return
	GameplayLoopAudioCleanup.stop_all(audio)


func reset_stage_state(deps: Dictionary) -> void:
	for key in [
		"stage1_dalji_whip_skill_state",
		"stage1_dalji_spinning_top_skill_state",
		"stage1_dalji_boss_skill_cooldown_state",
		"stage1_gaksital_fan_throw_skill_state",
		"stage1_gaksital_fan_wind_skill_state",
		"stage1_gaksital_boss_skill_cooldown_state",
		"stage1_pododaejang_patrol_guards_skill_state",
		"stage1_pododaejang_arrest_rope_skill_state",
		"stage1_pododaejang_boss_skill_cooldown_state",
		"tower_sanjeok_combat_state",
		"weather_event_state",
		"stage2_boss_skill_state",
		"tower_monkey_combat_state",
		"stage3_boss_skill_state",
		"stage2_monkey_banana_event",
		"stage4_map_state",
		"stage4_temple_destruction_event",
		"stage4_moon_event",
		"stage4_bird_event",
		"stage4_brazier_monk_event",
		"stage4_ponk_skill_state",
		"stage4_ponk_boss_skill_hud_renderer",
		"stage4_ponk_gauge_hud_renderer",
		"stage5_hongryun_state",
		"stage5_hongryun_fire_machine_event",
		"stage5_hongryun_actor_renderer",
		"stage5_hongryun_boss_skill_hud_renderer",
		"stage6_tetriser_state",
		"stage7_akamu_state",
		"stage7_akamu_prebattle_presentation",
		"stage1_balloon_event",
		"stage_background",
	]:
		_call_reset(deps.get(key, null))
	# The shared boss electrocution field is a canvas-parented node host driven
	# per-frame by the boss renderer; force-hide any live host on round / stage
	# reset so a stun caught mid-transition cannot linger across the boundary.
	BossElectrocutionFieldHost.hide_all_existing_hosts()
	# Stage 4 Ponk's textured awaken aura is also a detached canvas child; hide
	# orphaned hosts here so stage-clear / stage-transition paths cannot carry
	# the mandala ring into the result or loading screen.
	Stage4PonkAwakenAuraFxHost.hide_all_existing_hosts()
	AngelBlessingRollOverlayHost.hide_all_existing_hosts()
	# 불씨 표현은 정적 상태 머신이라 리셋·취소·스테이지 전환에서 직접 0 으로 내린다
	# (GRT-062: 남은 포락이 다음 랠리·다음 전투로 새면 안 된다).
	EmberRoundPresentation.clear()
	# 실점 파단도 같은 경계에서 내린다. 득점 직후의 서브 리셋(ball_round_cleanup)에는
	# 절대 넣지 않는다 — 그 경계는 이 연출이 막 시작한 프레임이라 거기서 지우면
	# 한 프레임도 보이지 않는다. 여기(리셋·취소·스테이지 전환)만이 진짜 불연속이다.
	var concede_breach: Object = deps.get("score_concede_breach_state", null)
	if concede_breach != null and concede_breach.has_method("clear"):
		concede_breach.clear()
	# 즉살 연출도 같은 이유로 이 경계에서만 내린다(득점 직후 서브 리셋 전에 두루마리를 세워 둔 동안 이미 끝난다).
	var instant_kill: Object = deps.get("instant_kill_state", null)
	if instant_kill != null and instant_kill.has_method("clear"):
		instant_kill.clear()
	# 득점의 손맛 실험(B): 흔들림 게이지·무너짐 대기·결정타 연출도 전투 경계에서만 0 으로 내린다
	# (득점 직후 서브 리셋에서 지우면 결정타 연출이 첫 프레임에 사라지고 게이지가 랠리마다 초기화된다).
	var scoring_feel: Object = deps.get("scoring_feel_runtime", null)
	if scoring_feel != null and scoring_feel.has_method("reset"):
		scoring_feel.reset()


func _build_reset_result(active_item_slots: Array, deps: Dictionary = {}) -> Dictionary:
	var league_player_paddle_scale: float = max(0.1, float(deps.get("league_player_paddle_scale", 1.0)))
	var league_boss_paddle_scale: float = max(0.1, float(deps.get("league_boss_paddle_scale", 1.0)))
	var player_paddle_width: float = 155.0 * league_player_paddle_scale
	var player_paddle_height: float = 50.0 * league_player_paddle_scale
	var boss_paddle_width: float = 100.0 * league_boss_paddle_scale
	var player_paddle_visual_scale_override: float = 1.0 if not is_equal_approx(league_player_paddle_scale, 1.0) else -1.0
	return {
		"special_gauge": 0.0,
		"special_gauge_max": 500.0,
		"drive_text_timer_frames": 0.0,
		"player_paddle_width": player_paddle_width,
		"player_paddle_height": player_paddle_height,
		"player_paddle_scale": max(0.1, player_paddle_width / 155.0),
		"player_paddle_visual_scale_override": player_paddle_visual_scale_override,
		"runtime_paddle_base_width": player_paddle_width,
		"runtime_paddle_base_height": player_paddle_height,
		"runtime_paddle_scale": 1.0,
		"boss_paddle_width": boss_paddle_width,
		"boss_hitbox_height": 40.0,
		"optimus_energy_initialized": false,
		"optimus_energy_ratio": 1.0,
		"optimus_paddle_scale": 1.0,
		"optimus_speed_multiplier": 1.0,
		"optimus_charge_active": false,
		"optimus_charge_hold_seconds": 0.0,
		"optimus_charge_hold_ratio": 0.0,
		"optimus_charge_lock_seconds": 0.0,
		"optimus_charge_movement_locked": false,
		"runtime_perk_levels": {},
		"runtime_perk_pending_choices": 0,
		"runtime_perk_starpoints": 0,
		"runtime_perk_gold": 0,
		"runtime_perk_choice_active": false,
		"runtime_accessory_slot_bonus": 0,
		"runtime_laurel_leaf_count": 0,
		"item_perk_level_bonus": 0,
		"active_item_slots": active_item_slots,
		"equipment_slots": {},
		"passive_item_inventory": [],
		"passive_item_slots": {},
		"equipped_passive_items": {},
		"mythic_item_state": {},
		"weather_type": "",
		"weather_event_active": false,
		"weather_event_context": {},
		"baal_boots_equipped": false,
		"baal_boots_active": false,
		"baal_boots_context": {},
		"megingjord_equipped": false,
		"sage_ring_equipped": false,
		"sage_ring_active": false,
		"sage_ring_count": 0,
		"sage_ring_perk_level_bonus": 0,
		"sage_ring_speed_penalty_pct": 0.0,
		"sage_ring_body_penalty_pct": 0.0,
		"sage_ring_speed_multiplier": 1.0,
		"commando_bowling_trap_guard_armed": false,
		"commando_bowling_trap_guard_source": "",
		"commando_bowling_trap_guard_knockback_power": 0.0,
		"commando_bowling_trap_guard_stun_frames": 0.0,
		"commando_bowling_trap_guard_restore_speed": 0.0,
		"commando_suicide_drone_ball_boost_active": false,
		"commando_suicide_drone_ball_restore_speed": 0.0,
		"commando_suicide_drone_ball_boosted_speed": 0.0,
		"lingpet_wild_roar_ball_boost_active": false,
		"lingpet_wild_roar_ball_restore_speed": 0.0,
		"trampoline_launch_speed_cap": 0.0,
		"trampoline_launch_speed_cap_frames": 0.0,
	}


func _call_reset(target: Variant) -> void:
	if target != null and target.has_method("reset"):
		target.reset()


func _call_callback(callbacks: Dictionary, key: String) -> void:
	var callback: Callable = callbacks.get(key, Callable())
	if callback.is_valid():
		callback.call()


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)

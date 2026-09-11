extends RefCounted

const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")

# Observed family revisions: compare projection INPUTS before invoking stat and
# context getters. This also catches direct debug writes and in-place equipment
# edits. Hashes are never used as equality proof. The manifest/test audits inputs.
const FAMILIES := ["sensor", "hermes", "celestial", "baal", "rainbow", "adversity", "shrapnel", "poseidon", "horn_strawberry", "odins_eye", "venom", "simple"]

var _inputs: Dictionary = {}
var _configuration: Array = []
var _equipment: Dictionary = {}
var _inventory: Array = []
var _levels: Dictionary = {}
var _epoch := 0
var _configuration_revision := 0
var _projection_revision := 0
var _family_revisions: Dictionary = {}
var build_count := 0


func invalidate() -> void:
	_inputs.clear()
	_configuration.clear()
	_equipment.clear()
	_inventory.clear()
	_levels.clear()
	_family_revisions.clear()
	_configuration_revision += 1


func collect_changes(runtime: Object) -> Array:
	_epoch += 1
	_refresh_configuration(runtime)
	var state_values: Dictionary = {}
	var owner_values: Dictionary = {}
	for family: String in FAMILIES:
		var inputs: Array = _family_inputs(runtime, family)
		if _inputs.has(family) and _inputs[family] == inputs:
			continue
		var values: Array = _build_family(runtime, family)
		state_values.merge(values[0], true)
		owner_values.merge(values[1], true)
		# Some legacy getters normalize token capacity/equipment as a side effect.
		# Cache the completed values, as M4 does after migration.
		_inputs[family] = _family_inputs(runtime, family)
		_projection_revision += 1
		_family_revisions[family] = _projection_revision
		build_count += 1
	return [state_values, owner_values]


func _refresh_configuration(runtime: Object) -> void:
	var perk: Object = runtime.runtime_perk_state_ref
	var levels: Dictionary = {}
	var inputs: Array = [PerkConversionFlags.is_enabled(), perk, runtime.catalog]
	if is_instance_valid(perk):
		# Unknown test/adaptor schemas take the conservative rebuild path.
		if "runtime_skill_levels" in perk and "item_perk_level_bonus" in perk and "viper_ignition_aura_active" in perk and perk.has_method("get_perk_fusion_revision"):
			levels = perk.runtime_skill_levels
			inputs.append(perk.item_perk_level_bonus)
			inputs.append(perk.viper_ignition_aura_active)
			inputs.append(perk.get_perk_fusion_revision())
		else:
			inputs.append(_epoch)
	if inputs == _configuration and levels == _levels and runtime.equipped_items == _equipment and runtime.inventory_items == _inventory:
		return
	_configuration = inputs
	_levels = levels.duplicate(true)
	_equipment = runtime.equipped_items.duplicate(true)
	_inventory = runtime.inventory_items.duplicate(true)
	_configuration_revision += 1


func _family_inputs(runtime: Object, family: String) -> Array:
	match family:
		"sensor":
			return [
				_configuration_revision,
				runtime.sensor_enabled,
				runtime.sensor_cooldown_timer_frames,
				runtime.sensor_auto_dash_tokens,
				runtime.sensor_auto_dash_token_max,
				runtime.sensor_auto_dash_recharge_timer_frames,
				runtime.sensor_last_dash_direction,
				runtime.sensor_auto_dash_effect_timer_frames,
			]
		"hermes":
			return [
				_configuration_revision,
				runtime.hermes_shoes_state,
				runtime.hermes_shoes_state.trails.size(),
				runtime.hermes_shoes_state.player_center,
				runtime.hermes_shoes_state.player_size,
			]
		"celestial":
			return [
				_configuration_revision,
				runtime.celestial_armor_state,
				runtime.celestial_armor_state.wave_timer_frames,
				runtime.celestial_armor_state.last_blocked_source,
				runtime.celestial_armor_state.last_blocked_effect_type,
			]
		"baal":
			return [
				_configuration_revision,
				runtime.baal_boots_weather_state,
				runtime.baal_boots_weather_state.pending_weather_type,
				runtime.baal_boots_weather_state.trigger_timer_frames,
				runtime.baal_boots_weather_state.activated_this_round,
				runtime.baal_boots_weather_state.cinematic_active,
				runtime.baal_boots_weather_state.cinematic_timer_frames,
				runtime.baal_boots_weather_state.cinematic_total_frames,
				runtime.baal_boots_weather_state.absorbed_weather_type,
				runtime.baal_boots_weather_state.round_weather_type,
				runtime.baal_boots_weather_state.round_effect_active,
				runtime.baal_boots_weather_state.absorb_center,
				runtime.baal_boots_weather_state.sand_absorbed_total,
				runtime.baal_boots_weather_state.gauge_given,
				runtime.baal_boots_combat_state,
				runtime.baal_boots_combat_state.boss_slow_timer_frames,
				runtime.baal_boots_combat_state.boss_knockback_timer_frames,
				runtime.baal_boots_combat_state.boss_knockback_vel,
				runtime.baal_boots_combat_state.ball_mark_type,
				runtime.baal_boots_combat_state.ball_mark_timer_frames,
			]
		"rainbow":
			return [
				_configuration_revision,
				runtime.rainbow_fur_glove_aura_timer_frames,
				runtime.rainbow_fur_glove_last_reduction_pct,
				runtime.rainbow_fur_glove_particles.size(),
			]
		"adversity":
			return [
				_configuration_revision,
				runtime.adversity_armor_pending_invincible,
				runtime.adversity_armor_serve_speed_boost_pending,
				runtime.adversity_armor_invincible_timer_frames,
				runtime.adversity_armor_invincible_total_frames,
				runtime.adversity_armor_flash_timer_frames,
				runtime.adversity_armor_phase,
				runtime.adversity_armor_last_trigger_roll_pct,
				runtime.adversity_armor_last_triggered,
				runtime.adversity_armor_last_reflect_center,
			]
		"shrapnel":
			return [
				_configuration_revision,
				runtime.shrapnel_armor_shards.size(),
				runtime.shrapnel_armor_dust_particles.size(),
				runtime.shrapnel_armor_flash_timer_frames,
				runtime.shrapnel_armor_boss_impact_timer_frames,
				runtime.shrapnel_armor_boss_knockback_timer_frames,
				runtime.shrapnel_armor_boss_knockback_vel,
				runtime.shrapnel_armor_boss_stun_timer_frames,
				runtime.shrapnel_armor_last_proc_shard_count,
				runtime.shrapnel_armor_last_gauge_cost,
			]
		"poseidon":
			return [
				_configuration_revision,
				runtime.poseidon_effect_cooldown_frames,
				runtime.poseidon_vortex_active,
				runtime.poseidon_capture_active,
				runtime.poseidon_capture_timer_frames,
				runtime.poseidon_capture_duration_frames,
				runtime.poseidon_water_trail_active,
			]
		"horn_strawberry":
			return [
				_configuration_revision,
				runtime.horn_strawberry_mask_state,
				runtime.horn_strawberry_mask_state.active,
				runtime.horn_strawberry_mask_state.state,
				runtime.horn_strawberry_mask_state.transform_timer_sec,
				runtime.horn_strawberry_mask_state.event_timer_sec,
				runtime.horn_strawberry_mask_state.used_this_stage,
				runtime.horn_strawberry_mask_state.transform_duration_sec,
				runtime.horn_strawberry_mask_state.paddle_size_bonus_pct,
				runtime.horn_strawberry_mask_state.eat_paddle_growth_bonus_pct,
				runtime.horn_strawberry_eat_state,
				runtime.horn_strawberry_eat_state.eating,
				runtime.horn_strawberry_eat_state.eat_timer_sec,
				runtime.horn_strawberry_eat_state.cooldown_sec,
				runtime.horn_strawberry_eat_state.projectiles.size(),
				_epoch if not runtime.horn_strawberry_eat_state.projectiles.is_empty() else 0,
				runtime.horn_strawberry_eat_state.head_bob_timer_sec,
				runtime.horn_strawberry_eat_state.last_hit_count,
				runtime.horn_strawberry_eat_state._queued_stem_shots,
				runtime.horn_strawberry_eat_state._stem_burst_timer_sec,
				runtime.horn_strawberry_eat_state._stem_burst_origin,
				runtime.horn_strawberry_eat_state._input_prev_down,
				runtime.horn_strawberry_eat_state._next_projectile_id,
				runtime.horn_strawberry_field_state,
				runtime.horn_strawberry_field_state.holding,
				runtime.horn_strawberry_field_state.hold_timer_sec,
				runtime.horn_strawberry_field_state.cooldown_sec,
				runtime.horn_strawberry_field_state.gauge_consumed,
				runtime.horn_strawberry_field_state.barriers.size(),
				_epoch if not runtime.horn_strawberry_field_state.barriers.is_empty() else 0,
				runtime.horn_strawberry_field_state.last_reflect_count,
				runtime.horn_strawberry_field_state._next_barrier_id,
				runtime.horn_strawberry_horn_charge_state,
				runtime.horn_strawberry_horn_charge_state.active,
				runtime.horn_strawberry_horn_charge_state.phase,
				runtime.horn_strawberry_horn_charge_state.phase_timer_sec,
				runtime.horn_strawberry_horn_charge_state.phase_duration_sec,
				runtime.horn_strawberry_horn_charge_state.cooldown_sec,
				runtime.horn_strawberry_horn_charge_state.player_origin,
				runtime.horn_strawberry_horn_charge_state.player_center,
				runtime.horn_strawberry_horn_charge_state.target_center,
				runtime.horn_strawberry_horn_charge_state.current_offset,
				runtime.horn_strawberry_horn_charge_state.trails.size(),
				_epoch if not runtime.horn_strawberry_horn_charge_state.trails.is_empty() else 0,
				runtime.horn_strawberry_horn_charge_state.impact_flash_timer_sec,
				runtime.horn_strawberry_horn_charge_state.last_hit_count,
				runtime.horn_strawberry_horn_charge_state.suppress_paddle_hit_knockback_frames,
				runtime.horn_strawberry_horn_charge_state.suppress_boss_vel,
				runtime.horn_strawberry_horn_charge_state._input_prev_down,
				runtime.horn_strawberry_bomb_state,
				runtime.horn_strawberry_bomb_state.holding,
				runtime.horn_strawberry_bomb_state.hold_timer_sec,
				runtime.horn_strawberry_bomb_state.throwing,
				runtime.horn_strawberry_bomb_state.throw_timer_sec,
				runtime.horn_strawberry_bomb_state.throw_accumulator_sec,
				runtime.horn_strawberry_bomb_state.thrown_count,
				runtime.horn_strawberry_bomb_state.cooldown_sec,
				runtime.horn_strawberry_bomb_state.cooldown_pending,
				runtime.horn_strawberry_bomb_state.anchor_center_x,
				runtime.horn_strawberry_bomb_state.bombs.size(),
				_epoch if not runtime.horn_strawberry_bomb_state.bombs.is_empty() else 0,
				runtime.horn_strawberry_bomb_state.explosions.size(),
				_epoch if not runtime.horn_strawberry_bomb_state.explosions.is_empty() else 0,
				runtime.horn_strawberry_bomb_state.paint_splatters.size(),
				_epoch if not runtime.horn_strawberry_bomb_state.paint_splatters.is_empty() else 0,
				runtime.horn_strawberry_bomb_state.last_explosion_count,
				runtime.horn_strawberry_bomb_state.last_boss_hit_count,
				runtime.horn_strawberry_bomb_state.suppress_paddle_hit_knockback_frames,
				runtime.horn_strawberry_bomb_state.suppress_boss_vel,
				runtime.horn_strawberry_bomb_state._next_bomb_id,
				runtime.horn_strawberry_bomb_state._vision_exclusive_guard_enabled,
				runtime.horn_strawberry_mask_state.command_listener,
				runtime.horn_strawberry_mask_state.command_listener.command_buffer.size(),
				_epoch if not runtime.horn_strawberry_mask_state.command_listener.command_buffer.is_empty() else 0,
				runtime.horn_strawberry_mask_state.command_listener.command_timer_sec,
				runtime.horn_strawberry_mask_state.command_listener._prev_left_pressed,
				runtime.horn_strawberry_mask_state.command_listener._prev_right_pressed,
			]
		"odins_eye":
			return [
				_configuration_revision,
				runtime.odins_eye_state,
				runtime.odins_eye_state.active,
				runtime.odins_eye_state.state,
				runtime.odins_eye_state.revival_used,
				runtime.odins_eye_state.penalty_active,
				runtime.odins_eye_state.revival_timer_sec,
				runtime.odins_eye_state.death_timer_sec,
				runtime.odins_eye_state.last_loss_type,
				runtime.odins_eye_state.last_trigger_roll_pct,
				runtime.odins_eye_state.last_triggered,
				runtime.odins_eye_state.revival_finalize_ready,
				runtime.odins_eye_state.death_finalize_ready,
				runtime.odins_eye_state.death_explosion_edge_ready,
				runtime.odins_eye_state.death_disintegration_edge_ready,
				runtime.odins_eye_state.death_explosion_edge_triggered,
				runtime.odins_eye_state.death_disintegration_edge_triggered,
				runtime.odins_eye_state.death_hide_player_paddle,
				runtime.odins_eye_afterimage_state,
				runtime.odins_eye_afterimage_state.afterimages.size(),
				_epoch if not runtime.odins_eye_afterimage_state.afterimages.is_empty() else 0,
				runtime.odins_eye_afterimage_state.soul_particles.size(),
				_epoch if not runtime.odins_eye_afterimage_state.soul_particles.is_empty() else 0,
				runtime.odins_eye_afterimage_state.afterimage_spawn_cooldown_frames,
				runtime.odins_eye_afterimage_state.afterimage_hit_cooldown_frames,
				runtime.odins_eye_afterimage_state.last_afterimage_pos,
				runtime.odins_eye_afterimage_state.dive_active,
				runtime.odins_eye_afterimage_state.dive_sink_phase,
				runtime.odins_eye_afterimage_state.dive_underground_phase,
				runtime.odins_eye_afterimage_state.dive_emerge_phase,
				runtime.odins_eye_afterimage_state.dive_sink_timer_frames,
				runtime.odins_eye_afterimage_state.dive_emerge_timer_frames,
				runtime.odins_eye_afterimage_state.dive_sink_pos,
				runtime.odins_eye_afterimage_state.dive_trail.size(),
				_epoch if not runtime.odins_eye_afterimage_state.dive_trail.is_empty() else 0,
				runtime.odins_eye_afterimage_state.dive_trail_spawn_cooldown_frames,
				runtime.odins_eye_afterimage_state.dive_ground_cracks.size(),
				_epoch if not runtime.odins_eye_afterimage_state.dive_ground_cracks.is_empty() else 0,
				runtime.odins_eye_afterimage_state.dive_burst_particles.size(),
				_epoch if not runtime.odins_eye_afterimage_state.dive_burst_particles.is_empty() else 0,
				runtime.odins_eye_afterimage_state.dive_ground_ripples.size(),
				_epoch if not runtime.odins_eye_afterimage_state.dive_ground_ripples.is_empty() else 0,
				runtime.odins_eye_afterimage_state.ambient_particles.size(),
				_epoch if not runtime.odins_eye_afterimage_state.ambient_particles.is_empty() else 0,
				runtime.odins_eye_afterimage_state._prev_dash_active,
				runtime.odins_eye_afterimage_state._frame_accumulator_frames,
				runtime.odins_eye_afterimage_state._ambient_clock_frames,
				runtime.odins_eye_afterimage_state._last_player_center,
				runtime.odins_eye_afterimage_state._has_last_player_center,
				runtime.odins_eye_dark_swamp_state,
				runtime.odins_eye_dark_swamp_state.enabled,
				runtime.odins_eye_dark_swamp_state.active,
				runtime.odins_eye_dark_swamp_state.revival_blocked,
				runtime.odins_eye_dark_swamp_state.death_blocked,
				runtime.odins_eye_dark_swamp_state.cooldown_remaining_frames,
				runtime.odins_eye_dark_swamp_state.path_start,
				runtime.odins_eye_dark_swamp_state.path_end,
				runtime.odins_eye_dark_swamp_state.wave_active,
				runtime.odins_eye_dark_swamp_state.wave_progress,
				runtime.odins_eye_dark_swamp_state.boss_stun_timer_frames,
				runtime.odins_eye_dark_swamp_state.boss_knockback_timer_frames,
				runtime.odins_eye_dark_swamp_state.boss_knockback_vel,
				runtime.odins_eye_dark_swamp_state._boss_gate_release_grace,
				runtime.odins_eye_dark_swamp_state._freeze_gate_this_tick,
				runtime.odins_eye_dark_swamp_state._spikes.size(),
				_epoch if not runtime.odins_eye_dark_swamp_state._spikes.is_empty() else 0,
				runtime.odins_eye_dark_swamp_state._fragments.size(),
				_epoch if not runtime.odins_eye_dark_swamp_state._fragments.is_empty() else 0,
				runtime.odins_eye_dark_swamp_state._spawn_timer_frames,
				runtime.odins_eye_dark_swamp_state._spawned_spike_count,
				runtime.odins_eye_dark_swamp_state._frame_accumulator_frames,
				runtime.odins_eye_dark_swamp_state._next_spike_id,
				runtime.odins_eye_dark_swamp_state._next_fragment_id,
				runtime.odins_eye_dark_swamp_state._pending_spawned_spike_count,
				runtime.odins_eye_dark_swamp_state._pending_activation_gauge_cost,
			]
		"venom":
			return [
				_configuration_revision,
				runtime.venom_mist_ball_poisoned,
				runtime.venom_mist_field_active,
				runtime.venom_mist_timer_frames,
				runtime.venom_mist_center,
				runtime.venom_mist_boss_in_field,
			]
		"simple":
			return [
				_configuration_revision,
				runtime.is_activation_effect_active(),
				runtime.is_revival_effect_active(),
				runtime.knee_pads_flash_timer_frames,
				runtime.smartphone_cooldown_frames,
				runtime.smartphone_last_auto_item,
				runtime.foul_whistle_state.animation_active,
				runtime.foul_whistle_state.pending_round_reset,
				runtime.soul_burst_dash_active,
				runtime.soul_burst_effect_timer_frames,
				runtime.ragnarok_stun_ball_active,
				runtime.ragnarok_boss_stun_timer_frames,
			]
	return []


func _build_family(runtime: Object, family: String) -> Array:
	var contexts: Dictionary = {}
	match family:
		"sensor":
			contexts["sensor"] = runtime.get_sensor_context()
			return [{
				"sensor_ready": runtime.is_sensor_auto_dash_ready(),
				"sensor_cooldown_remaining_sec": runtime.get_sensor_cooldown_remaining_seconds(),
				"sensor_cooldown_progress": runtime.get_sensor_cooldown_progress(),
				"sensor_auto_dash_effect_active": runtime.sensor_auto_dash_effect_timer_frames > 0.0,
				"sensor_last_dash_direction": runtime.sensor_last_dash_direction,
				"sensor_context": contexts["sensor"],
			}, {
				"sensor_ready": runtime.is_sensor_auto_dash_ready(),
				"sensor_cooldown_remaining_sec": runtime.get_sensor_cooldown_remaining_seconds(),
				"sensor_cooldown_progress": runtime.get_sensor_cooldown_progress(),
				"sensor_auto_dash_effect_active": runtime.sensor_auto_dash_effect_timer_frames > 0.0,
				"sensor_last_dash_direction": runtime.sensor_last_dash_direction,
				"sensor_context": contexts["sensor"],
			}]
		"hermes":
			contexts["hermes"] = runtime.get_hermes_shoes_context()
			return [{
				"hermes_shoes_context": contexts["hermes"],
			}, {
			}]
		"celestial":
			contexts["celestial"] = runtime.get_celestial_armor_context()
			return [{
				"celestial_armor_wave_active": runtime.celestial_armor_state.is_wave_active(),
				"celestial_armor_last_blocked_source": runtime.celestial_armor_state.last_blocked_source,
				"celestial_armor_last_blocked_effect_type": runtime.celestial_armor_state.last_blocked_effect_type,
				"celestial_armor_context": contexts["celestial"],
			}, {
				"celestial_armor_context": contexts["celestial"],
				"celestial_armor_wave_active": runtime.celestial_armor_state.is_wave_active(),
			}]
		"baal":
			contexts["baal"] = runtime.get_baal_boots_context()
			return [{
				"baal_boots_pending_weather_type": runtime.baal_boots_weather_state.pending_weather_type,
				"baal_boots_cinematic_active": runtime.baal_boots_weather_state.cinematic_active,
				"baal_boots_round_effect_active": runtime.baal_boots_weather_state.round_effect_active,
				"baal_boots_round_weather_type": runtime.baal_boots_weather_state.round_weather_type,
				"baal_boots_ball_mark_type": runtime.baal_boots_combat_state.ball_mark_type,
				"baal_boots_context": contexts["baal"],
			}, {
				"baal_boots_context": contexts["baal"],
			}]
		"rainbow":
			contexts["rainbow"] = runtime.get_rainbow_fur_glove_context()
			return [{
				"rainbow_fur_glove_effect_active": runtime.rainbow_fur_glove_aura_timer_frames > 0.0 or not runtime.rainbow_fur_glove_particles.is_empty(),
				"rainbow_fur_glove_aura_timer_frames": runtime.rainbow_fur_glove_aura_timer_frames,
			}, {
				"rainbow_fur_glove_context": contexts["rainbow"],
			}]
		"adversity":
			contexts["adversity"] = runtime.get_adversity_armor_context()
			return [{
				"adversity_armor_pending_invincible": runtime.adversity_armor_pending_invincible,
				"adversity_armor_serve_speed_boost_pending": runtime.adversity_armor_serve_speed_boost_pending,
				"adversity_armor_invincible": runtime.is_adversity_armor_invincible(),
				"adversity_armor_timer_ratio": runtime.adversity_armor_runtime.get_timer_ratio(runtime),
				"adversity_armor_context": contexts["adversity"],
			}, {
				"adversity_armor_context": contexts["adversity"],
				"adversity_armor_invincible": runtime.is_adversity_armor_invincible(),
			}]
		"shrapnel":
			contexts["shrapnel"] = runtime.get_shrapnel_armor_context()
			return [{
				"shrapnel_armor_effect_active": runtime.shrapnel_armor_runtime.is_effect_active(runtime),
				"shrapnel_armor_active_shards": runtime.shrapnel_armor_shards.size(),
				"shrapnel_armor_boss_stun_active": runtime.shrapnel_armor_boss_stun_timer_frames > 0.0,
				"shrapnel_armor_boss_knockback_active": runtime.shrapnel_armor_boss_knockback_timer_frames > 0.0 and abs(runtime.shrapnel_armor_boss_knockback_vel) > 0.0,
				"shrapnel_armor_boss_knockback_vel": runtime.shrapnel_armor_boss_knockback_vel,
			}, {
				"shrapnel_armor_context": contexts["shrapnel"],
			}]
		"poseidon":
			contexts["poseidon"] = runtime.get_poseidon_context()
			return [{
				"poseidon_trident_cooldown_remaining": max(0.0, runtime.poseidon_effect_cooldown_frames / 60.0),
				"poseidon_trident_vortex_active": runtime.poseidon_vortex_active,
				"poseidon_trident_capture_active": runtime.poseidon_capture_active,
				"poseidon_trident_capture_progress": clamp(runtime.poseidon_capture_timer_frames / max(1.0, runtime.poseidon_capture_duration_frames), 0.0, 1.0) if runtime.poseidon_capture_active else 0.0,
			}, {
				"poseidon_trident_context": contexts["poseidon"],
			}]
		"horn_strawberry":
			contexts["horn_strawberry"] = runtime.get_horn_strawberry_context()
			return [{
				"horn_strawberry_mask_equipped": runtime.is_horn_strawberry_mask_equipped(),
				"horn_strawberry_transformed": runtime.is_horn_strawberry_transformed(),
				"horn_strawberry_event_playing": runtime.is_horn_strawberry_event_playing(),
				"horn_strawberry_context": contexts["horn_strawberry"],
			}, {
				"horn_strawberry_transformed": runtime.is_horn_strawberry_transformed(),
				"horn_strawberry_event_playing": runtime.is_horn_strawberry_event_playing(),
				"horn_strawberry_skills_locked": runtime.is_horn_strawberry_skills_locked(),
				"horn_strawberry_control_locked": runtime.is_horn_strawberry_control_locked(),
				"horn_strawberry_context": contexts["horn_strawberry"],
			}]
		"odins_eye":
			contexts["odins_eye"] = runtime.get_odins_eye_context()
			return [{
				"odins_eye_revival_animation_active": runtime.is_odins_eye_revival_animation_active(),
				"odins_eye_death_animation_active": runtime.is_odins_eye_death_animation_active(),
				"odins_eye_effect_active": runtime.is_odins_eye_effect_active(),
				"odins_eye_penalty_active": runtime.is_odins_eye_penalty_active(),
				"odins_eye_transformed": runtime.is_odins_eye_transformed(),
				"odins_eye_context": contexts["odins_eye"],
				"odins_eye_death_phase": runtime.get_odins_eye_death_phase(),
				"odins_eye_death_overall_progress": runtime.get_odins_eye_death_overall_progress(),
				"odins_eye_death_phase_progress": runtime.get_odins_eye_death_phase_progress(),
				"odins_eye_death_energy_buildup": runtime.get_odins_eye_death_energy_buildup(),
				"odins_eye_death_disintegrate_progress": runtime.get_odins_eye_death_disintegrate_progress(),
				"odins_eye_death_shake_intensity": runtime.get_odins_eye_death_shake_intensity(),
				"odins_eye_hide_player_paddle": runtime.should_hide_odins_eye_player_paddle(),
			}, {
				"odins_eye_revival_animation_active": runtime.is_odins_eye_revival_animation_active(),
				"odins_eye_death_animation_active": runtime.is_odins_eye_death_animation_active(),
				"odins_eye_effect_active": runtime.is_odins_eye_effect_active(),
				"odins_eye_penalty_active": runtime.is_odins_eye_penalty_active(),
				"odins_eye_transformed": runtime.is_odins_eye_transformed(),
				"odins_eye_skills_locked": runtime.is_odins_eye_skills_locked(),
				"odins_eye_control_locked": runtime.is_odins_eye_control_locked(),
				"odins_eye_context": contexts["odins_eye"],
				"odins_eye_death_phase": runtime.get_odins_eye_death_phase(),
				"odins_eye_death_overall_progress": runtime.get_odins_eye_death_overall_progress(),
				"odins_eye_death_phase_progress": runtime.get_odins_eye_death_phase_progress(),
				"odins_eye_death_energy_buildup": runtime.get_odins_eye_death_energy_buildup(),
				"odins_eye_death_disintegrate_progress": runtime.get_odins_eye_death_disintegrate_progress(),
				"odins_eye_death_shake_intensity": runtime.get_odins_eye_death_shake_intensity(),
				"odins_eye_hide_player_paddle": runtime.should_hide_odins_eye_player_paddle(),
			}]
		"venom":
			return [{
				"venom_mist_ball_poisoned": runtime.venom_mist_ball_poisoned,
				"venom_mist_field_active": runtime.venom_mist_field_active,
				"venom_mist_field_center": runtime.venom_mist_center,
				"venom_mist_field_timer_frames": runtime.venom_mist_timer_frames,
				"venom_mist_boss_in_field": runtime.venom_mist_boss_in_field,
				"venom_mist_boss_slow_multiplier": runtime.get_venom_mist_boss_slow_multiplier(),
			}, {
				"venom_mist_field_active": runtime.venom_mist_field_active,
				"venom_mist_field_center": runtime.venom_mist_center,
				"venom_mist_field_timer_frames": runtime.venom_mist_timer_frames,
				"venom_mist_boss_in_field": runtime.venom_mist_boss_in_field,
				"venom_mist_boss_slow_multiplier": runtime.get_venom_mist_boss_slow_multiplier(),
			}]
		"simple":
			return [{
				"megingjord_activation_active": runtime.is_activation_effect_active(),
				"revival_effect_active": runtime.is_revival_effect_active(),
				"knee_pads_effect_active": runtime.knee_pads_flash_timer_frames > 0.0,
				"smartphone_auto_cooldown_frames": runtime.smartphone_cooldown_frames,
				"smartphone_last_auto_item": runtime.smartphone_last_auto_item,
				"foul_whistle_effect_active": runtime.foul_whistle_state.animation_active,
				"foul_whistle_pending_round_reset": runtime.foul_whistle_state.pending_round_reset,
				"soul_burst_dash_active": runtime.soul_burst_dash_active,
				"soul_burst_effect_active": runtime.soul_burst_effect_timer_frames > 0.0,
				"ragnarok_hammer_stun_ball_active": runtime.ragnarok_stun_ball_active,
				"ragnarok_hammer_boss_stun_active": runtime.ragnarok_boss_stun_timer_frames > 0.0,
			}, {
				"revival_effect_active": runtime.is_revival_effect_active(),
				"foul_whistle_effect_active": runtime.foul_whistle_state.animation_active,
				"foul_whistle_pending_round_reset": runtime.foul_whistle_state.pending_round_reset,
				"soul_burst_dash_active": runtime.soul_burst_dash_active,
				"smartphone_auto_cooldown_frames": runtime.smartphone_cooldown_frames,
				"smartphone_last_auto_item": runtime.smartphone_last_auto_item,
			}]
	return [{}, {}]

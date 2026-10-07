#requires -Version 5.1
<#
.SYNOPSIS
    Local pre-push gate for the Godot project (환격전).

.DESCRIPTION
    Runs the same checks as .github/workflows/godot-ci.yml so regressions are
    caught locally instead of waiting on (or paying LFS quota for) GitHub
    Actions: redacted project-secret scan, headless load check, GDScript warning
    scan, smoke-runner classifier regression, and the focused smoke set. Reuses
    the existing tools/run_*.ps1 scripts and resolves the Godot binary once so
    every step shares it.

    Invoked automatically by .git/hooks/pre-push (only when the pushed commits
    touch godot/). Can also be run on demand:

        powershell -ExecutionPolicy Bypass -File godot\tools\run_pre_push_checks.ps1

.PARAMETER GodotExe
    Explicit Godot console exe. Falls back to $env:GODOT_CONSOLE_EXE /
    $env:GODOT_EXE / PATH / disk search via resolve_godot_exe.ps1.

.PARAMETER Mode
    full  (default) -> load check + warning scan + focused smokes ($focusedSmoke)
    all              -> load check + warning scan + FULL smoke suite (all
                        tests/*_smoke.gd discovered by run_smoke_tests.ps1;
                        slow, opt-in -- intended for big refactors before a push)
    light            -> load check + focused smokes (skip warning scan)
    load             -> load check only
    Also read from $env:GODOT_PREPUSH_MODE.
#>
param(
    [string]$GodotExe = "",
    [string]$Mode = ""
)

$ErrorActionPreference = "Stop"
$tools = $PSScriptRoot
$repoRoot = Split-Path (Split-Path $tools -Parent) -Parent

if ([string]::IsNullOrWhiteSpace($Mode)) { $Mode = $env:GODOT_PREPUSH_MODE }
if ([string]::IsNullOrWhiteSpace($Mode)) { $Mode = "full" }
$Mode = $Mode.ToLowerInvariant()
if ($Mode -notin @("full", "all", "light", "load")) {
    throw "Unknown GODOT_PREPUSH_MODE '$Mode' (expected full | all | light | load)"
}

# Keep this list in lockstep with FOCUSED_SMOKE_TESTS in
# .github/workflows/godot-ci.yml. The two are separate literal copies; if you
# add/remove a focused smoke, edit BOTH.
$focusedSmoke = @(
    "res://tests/battle_playfield_width_policy_smoke.gd",
    "res://tests/all_stages_width_policy_smoke.gd",
    "res://tests/stage6_wide_grid_smoke.gd",
    "res://tests/stage6_wide_mobile_parity_smoke.gd",
    "res://tests/stage6_wide_boss_guard_rate_smoke.gd",
    "res://tests/stage7_wide_geometry_smoke.gd",
    "res://tests/stage7_wide_mobile_parity_smoke.gd",
    "res://tests/stage7_wide_boss_guard_rate_smoke.gd",
    "res://tests/stage2_wide_geometry_smoke.gd",
    "res://tests/stage2_wide_boss_guard_rate_smoke.gd",
    "res://tests/wide_context_width_audit_smoke.gd",
    "res://tests/wide_floor_extension_smoke.gd",
    "res://tests/wide_letterbox_band_grade_smoke.gd",
    "res://tests/stage3_wide_geometry_smoke.gd",
    "res://tests/stage3_wide_hud_smoke.gd",
    "res://tests/boss_card_collider_all_stages_smoke.gd",
    "res://tests/lingpet_companion_orb_bounds_smoke.gd",
    "res://tests/ember_top_bar_band_smoke.gd",
    "res://tests/hud_rightmost_skill_orb_upward_smoke.gd",
    "res://tests/stage2_banana_slip_orb_bounce_smoke.gd",
    "res://tests/fb26_floor_ember_max_bonus_smoke.gd",
    "res://tests/fb26_guardian_vitality_tooltip_smoke.gd",
    "res://tests/fb26_power_smash_angle_mistake_smoke.gd",
    "res://tests/fb26_nimbus_skill_cards_smoke.gd",
    "res://tests/fb26_review_refill_capacity_smoke.gd",
    "res://tests/ice_weather_floor_smoke.gd",
    "res://tests/smasher_power_smash_shockwave_smoke.gd",
    "res://tests/stage3_wide_boss_guard_rate_smoke.gd",
    "res://tests/stage4_wide_geometry_smoke.gd",
    "res://tests/stage4_wide_hud_smoke.gd",
    "res://tests/stage4_wide_boss_guard_rate_smoke.gd",
    "res://tests/stage4_ure_combat_smoke.gd",
    "res://tests/stage4_ure_integration_smoke.gd",
    "res://tests/stage4_biyeon_combat_smoke.gd",
    "res://tests/stage4_biyeon_integration_smoke.gd",
    "res://tests/stage4_variant_wide_field_smoke.gd",
    "res://tests/stage4_variant_card_localization_smoke.gd",
    "res://tests/stage1_playfield_width_context_parity_smoke.gd",
    "res://tests/stage1_playfield_width_ball_wall_smoke.gd",
    "res://tests/stage1_playfield_width_stage_entry_smoke.gd",
    "res://tests/stage1_playfield_width_layout_smoke.gd",
    "res://tests/stage1_floor_art_extension_smoke.gd",
    "res://tests/stage1_playfield_width_fx_clip_smoke.gd",
    "res://tests/stage1_playfield_width_highlight_smoke.gd",
    "res://tests/stage1_playfield_width_shared_bounds_smoke.gd",
    "res://tests/stage1_playfield_full_bleed_layout_smoke.gd",
    "res://tests/full_bleed_frame_layout_smoke.gd",
    "res://tests/ball_spawn_pillar_overlay_width_smoke.gd",
    "res://tests/stage1_wide_boss_movement_profile_smoke.gd",
    "res://tests/stage1_wide_player_movement_scale_smoke.gd",
    "res://tests/wide_player_movement_scale_smoke.gd",
    "res://tests/stage1_wide_boss_guard_rate_smoke.gd",
    "res://tests/stage5_wide_guard_rate_smoke.gd",
    "res://tests/stage5_wide_runtime_smoke.gd",
    "res://tests/stage5_wide_clip_pixel_smoke.gd",
    "res://tests/stage5_mukhyeon_wide_geometry_smoke.gd",
    "res://tests/stage5_variant_boss_skill_card_hud_smoke.gd",
    "res://tests/stage5_variant_card_localization_smoke.gd",
    "res://tests/perk_hud_strip_disabled_smoke.gd",
    "res://tests/stage1_wide_boss_row_smoke.gd",
    "res://tests/stage1_wide_player_row_smoke.gd",
    "res://tests/battle_hud_obstacle_layout_smoke.gd",
    "res://tests/hud_obstacle_ball_bounce_smoke.gd",
    "res://tests/hud_obstacle_event_processor_smoke.gd",
    "res://tests/hud_bumper_payload_resolver_smoke.gd",
    "res://tests/hud_bumper_speed_cap_smoke.gd",
    "res://tests/hud_bumper_dwell_state_smoke.gd",
    "res://tests/hud_orb_dent_presentation_smoke.gd",
    "res://tests/skill_orb_spring_launch_smoke.gd",
    "res://tests/player_orb_updraft_smoke.gd",
    "res://tests/hud_cluster_escape_smoke.gd",
    "res://tests/hud_item_tray_underside_launch_smoke.gd",
    "res://tests/hud_orb_recoil_launch_smoke.gd",
    "res://tests/hud_dash_pocket_alert_smoke.gd",
    "res://tests/scoring_feel_experiment_smoke.gd",
    "res://tests/boss_stagger_gauge_smoke.gd",
    "res://tests/scoring_feel_score_beat_smoke.gd",
    "res://tests/scoring_feel_controlled_curve_smoke.gd",
    "res://tests/boss_hit_telegraph_smoke.gd",
    "res://tests/boss_next_skill_gauge_smoke.gd",
    "res://tests/boss_skill_emblem_catalog_smoke.gd",
    "res://tests/guardian_next_skill_gauge_smoke.gd",
    "res://tests/guardian_skill_emblem_catalog_smoke.gd",
    "res://tests/hud_bumper_gauge_refund_smoke.gd",
    "res://tests/skill_orb_orbit_rotation_smoke.gd",
    "res://tests/boss_card_per_slot_bumper_smoke.gd",
    "res://tests/hud_rope_bounce_resolver_smoke.gd",
    "res://tests/player_rope_bounce_smoke.gd",
    "res://tests/boss_rope_bounce_smoke.gd",
    "res://tests/hud_obstacle_frame_cache_smoke.gd",
    "res://tests/route_aim_full_bleed_smoke.gd",
    "res://tests/route_aim_bumper_payload_gate_smoke.gd",
    "res://tests/stage1_playfield_full_bleed_border_smoke.gd",
    "res://tests/stage1_playfield_direct_floor_smoke.gd",
    "res://tests/stage2_playfield_direct_floor_smoke.gd",
    "res://tests/stage3_playfield_floor_seam_smoke.gd",
    "res://tests/stage3_center_seal_statue_smoke.gd",
    "res://tests/stage_transition_prewarm_smoke.gd",
    "res://tests/stage3_poungui_prewarm_slicing_smoke.gd",
    "res://tests/stage2_monkey_module_script_gate_smoke.gd",
    "res://tests/feedback28_hud_wall_parity_smoke.gd",
    "res://tests/feedback28_command_timing_smoke.gd",
    "res://tests/feedback28_ice_slide_hud_wall_smoke.gd",
    "res://tests/feedback28_spider_web_lifetime_smoke.gd",
    "res://tests/feedback28_nimbus_glide_card_smoke.gd",
    "res://tests/feedback28_ember_charge_snap_smoke.gd",
    "res://tests/feedback28_drop_hud_bounce_smoke.gd",
    "res://tests/feedback28_orb_counter_bounce_smoke.gd",
    "res://tests/feedback28_blade_guard_slow_smoke.gd",
    "res://tests/viper_dark_blade_guard_slow_smoke.gd",
    "res://tests/viper_blade_hud_pierce_smoke.gd",
    "res://tests/viper_blade_wall_bank_shot_smoke.gd",
    "res://tests/wall_bank_shot_contact_fold_smoke.gd",
    "res://tests/feedback28_currency_gain_rise_smoke.gd",
    "res://tests/feedback28_samra_mansang_smoke.gd",
    "res://tests/feedback28_bitmap_wiring_smoke.gd",
    "res://tests/active_item_hud_vertical_layout_smoke.gd",
    "res://tests/boss_skill_card_wide_anchor_smoke.gd",
    "res://tests/stutter_m5_mythic_sync_smoke.gd",
    "res://tests/stutter_m5_arity_cache_smoke.gd",
    "res://tests/stutter_m7_viper_revision_smoke.gd",
    "res://tests/release_parser_compatibility_smoke.gd",
    "res://tests/fb24_d_chrome_smoke.gd",
    "res://tests/character_info_passive_ui_retire_smoke.gd",
    "res://tests/viper_shadow_step_lockon_smoke.gd",
    "res://tests/short_hitstop_smoke.gd",
    "res://tests/viper_shadow_step_angled_kick_smoke.gd",
    "res://tests/viper_marshal_kick_jetpack_landing_smoke.gd",
    "res://tests/character_info_chukjisin_haeng_attribution_smoke.gd",
    "res://tests/character_info_stat_source_attribution_smoke.gd",
    "res://tests/runtime_perk_debug_grants_smoke.gd",
    "res://tests/runtime_perk_debug_picker_tabs_smoke.gd",
    "res://tests/perk_tooltip_dual_panel_smoke.gd",
    "res://tests/perk_status_owned_tooltip_smoke.gd",
    "res://tests/feedback16_t2_perk_hud_layout_smoke.gd",
    "res://tests/runtime_perk_hud_activation_state_smoke.gd",
    "res://tests/feedback16_t3_runtime_perk_activation_hooks_smoke.gd",
    "res://tests/feedback17_t3_activation_expansion_smoke.gd",
    "res://tests/feedback17_shop_misc_y_copy_effect_smoke.gd",
    "res://tests/feedback17_y_approved_icon_wiring_smoke.gd",
    "res://tests/active_item_hq_icon_collection_smoke.gd",
    "res://tests/feedback17_ad_leftovers_smoke.gd",
    "res://tests/feedback16_t3_perk_hud_activation_fx_smoke.gd",
    "res://tests/feedback16_t4_perk_hud_hover_tooltip_smoke.gd",
    "res://tests/feedback16_t5_active_item_duration_gauge_smoke.gd",
    "res://tests/active_item_chukjibu_rebrand_smoke.gd",
    "res://tests/active_item_yosul_pocket_watch_rebrand_smoke.gd",
    "res://tests/active_item_gyeongsinhwan_renderer_smoke.gd",
    "res://tests/active_item_heupinjin_rebrand_smoke.gd",
    "res://tests/active_item_geumgang_barrier_renderer_smoke.gd",
    "res://tests/perk_choice_per_card_description_smoke.gd",
    "res://tests/perk_overlay_dash_token_slot_cells_smoke.gd",
    "res://tests/angel_blessing_status_tooltip_smoke.gd",
    "res://tests/mythic_perk_offer_chance_smoke.gd",
    "res://tests/perk_offer_owned_upgrade_priority_smoke.gd",
    "res://tests/perk_status_panel_render_capture_smoke.gd",
    "res://tests/mythic_reveal_backdrop_smoke.gd",
    "res://tests/mythic_reveal_render_capture_smoke.gd",
    "res://tests/perk_conversion_overflow_scaling_smoke.gd",
    "res://tests/runtime_perk_overflow_description_smoke.gd",
    "res://tests/runtime_perk_display_surface_smoke.gd",
    "res://tests/runtime_perk_progression_equivalence_smoke.gd",
    "res://tests/perk_polish_amplify_smoke.gd",
    "res://tests/project_resource_loader_import_preference_smoke.gd",
    "res://tests/large_texture_raw_decode_audit_smoke.gd",
    "res://tests/character_selection_viper_start_smoke.gd",
    "res://tests/stage2_bgm_smoke.gd",
    "res://tests/game_audio_stage_bgm_audio_owner_smoke.gd",
    "res://tests/battle_boot_resource_prewarm_smoke.gd",
    "res://tests/battle_skill_cutin_equipped_prewarm_smoke.gd",
    "res://tests/battle_skill_cutin_unlock_resume_smoke.gd",
    "res://tests/venom_mist_boot_prewarm_smoke.gd",
    "res://tests/stutter_b_boot_warmup_smoke.gd",
    "res://tests/sound_work1_ui_cues_smoke.gd",
    "res://tests/match_defeat_floor_reveal_audio_smoke.gd",
    "res://tests/lingpet_guardian_summon_stow_audio_smoke.gd",
    "res://tests/stutter_e_loading_wallclock_smoke.gd",
    "res://tests/stutter_e_rev1_loading_pacing_smoke.gd",
    "res://tests/stutter_g_loading_diagnostics_smoke.gd",
    "res://tests/stutter_h_loading_frame_count_smoke.gd",
    "res://tests/stutter_h_rev1_loading_requests_smoke.gd",
    "res://tests/stutter_h_rev2_transition_smoke.gd",
    "res://tests/loading_i_budget_tripwire_smoke.gd",
    "res://tests/stutter_l_live_gate_smoke.gd",
    "res://tests/battle_result_texture_prewarm_controller_owner_smoke.gd",
    "res://tests/stage1_result_texture_variant_smoke.gd",
    "res://tests/battle_scene_ready_lifecycle_smoke.gd",
    "res://tests/frame_flow_deps_builder_smoke.gd",
    "res://tests/battle_frame_flow_perf_labels_smoke.gd",
    "res://tests/battle_perf_frame_ring_smoke.gd",
    "res://tests/stutter_f_victory_start_smoke.gd",
    "res://tests/ember_run_life_rules_smoke.gd",
    "res://tests/fb25_b_floor_ember_charge_smoke.gd",
    "res://tests/feedback24_a_numbers_rules_smoke.gd",
    "res://tests/stutter_f_lingpet_transition_smoke.gd",
    "res://tests/battle_intro_first_draw_cache_seal_smoke.gd",
    "res://tests/battle_shader_pso_coverage_seal_smoke.gd",
    "res://tests/update_callbacks_stateless_smoke.gd",
    "res://tests/stage2_molewang_boss_port_smoke.gd",
    "res://tests/feedback22_boss_skill_parry_coverage_smoke.gd",
    "res://tests/feedback19_cc_boss_status_smoke.gd",
    "res://tests/stage2_monkey_banana_visual_contract_smoke.gd",
    "res://tests/stage2_golden_banana_muhon_smoke.gd",
    "res://tests/boss_skill_card_cooldown_contract_smoke.gd",
    "res://tests/boss_gauge_to_cooldown_conversion_smoke.gd",
    "res://tests/boss_skill_card_fill_smoothing_smoke.gd",
    "res://tests/boss_skill_card_continuous_fill_motion_smoke.gd",
    "res://tests/serve_wait_indicator_localization_smoke.gd",
    "res://tests/boss_skill_card_pity_gate_contract_smoke.gd",
    "res://tests/boss_skill_card_trigger_marker_contract_smoke.gd",
    "res://tests/stage2_arachne_boss_port_smoke.gd",
    "res://tests/feedback20_dd1_arachne_web_wiring_smoke.gd",
    "res://tests/variant_boss_ball_path_snapshot_smoke.gd",
    "res://tests/tower_currency_display_term_ban_smoke.gd",
    "res://tests/ingame_gold_hud_smoke.gd",
    "res://tests/smasher_walk_motion_drive_smoke.gd",
    "res://tests/smasher_overdrive_cutin_smoke.gd",
    "res://tests/smasher_overdrive_voice_smoke.gd",
    "res://tests/tower_ascent_map_hint_smoke.gd",
    "res://tests/tower_ascent_boss_registry_smoke.gd",
    "res://tests/tower_ascent_snapshot_recovery_smoke.gd",
    "res://tests/tower_ascent_flow_owner_refactor_smoke.gd",
    "res://tests/tower_ascent_restore_validator_smoke.gd",
    "res://tests/tower_ascent_run_save_store_smoke.gd",
    "res://tests/tower_ascent_run_save_async_smoke.gd",
    "res://tests/tower_ascent_run_save_fanout_smoke.gd",
    "res://tests/tower_ascent_resume_entry_smoke.gd",
    "res://tests/tower_route_resume_serve_smoke.gd",
    "res://tests/tower_route_resume_geometry_smoke.gd",
    "res://tests/tower_route_resume_checkpoint_smoke.gd",
    "res://tests/tower_ascent_run_end_discard_smoke.gd",
    "res://tests/tower_ascent_settlement_no_resume_smoke.gd",
    "res://tests/tower_ascent_equipped_chosik_resume_smoke.gd",
    "res://tests/tower_ascent_resume_entry_polish_smoke.gd",
    "res://tests/tower_combat_checkpoint_smoke.gd",
    "res://tests/tower_combat_checkpoint_degrade_smoke.gd",
    "res://tests/tower_ascent_run_stats_smoke.gd",
    "res://tests/tower_ascent_settlement_renderer_smoke.gd",
    "res://tests/tower_combat_capture_budget_smoke.gd",
    "res://tests/combat_capture_score_labels_smoke.gd",
    "res://tests/victory_highlight_promotion_budget_smoke.gd",
    "res://tests/victory_highlight_score_route_smoke.gd",
    "res://tests/frame_cost_p1_context_smoke.gd",
    "res://tests/battle_perf_loadout_entry_smoke.gd",
    "res://tests/tower_ascent_localization_complete_smoke.gd",
    "res://tests/battle_ui_localization_complete_smoke.gd",
    "res://tests/lingpet_localization_complete_smoke.gd",
    "res://tests/tower_map_iconography_contract_smoke.gd",
    "res://tests/tower_route_serve_wind_target_smoke.gd",
    "res://tests/feedback18_ba_active_campfire_visibility_smoke.gd",
    "res://tests/feedback19_cb_dokungong_smoke.gd",
    "res://tests/active_item_effect_controller_reset_smoke.gd",
    "res://tests/active_item_field_spawn_scheduler_smoke.gd",
    "res://tests/tower_map_camera_tracking_smoke.gd",
    "res://tests/tower_fullscreen_map_content_scale_smoke.gd",
    "res://tests/tower_fullscreen_map_cover_contract_smoke.gd",
    "res://tests/tower_map_camera_drag_contract_smoke.gd",
    "res://tests/tower_map_wheel_zoom_contract_smoke.gd",
    "res://tests/tower_map_floor_reveal_cloud_contract_smoke.gd",
    "res://tests/tower_floor_entry_title_production_smoke.gd",
    "res://tests/floor_reveal_presentation_smoke.gd",
    "res://tests/feedback23_d_chrome_smoke.gd",
    "res://tests/feedback23_r1_static_cache_smoke.gd",
    "res://tests/sustained_timer_gauge_unified_smoke.gd",
    "res://tests/tower_character_exclusive_item_acquisition_smoke.gd",
    "res://tests/tower_guardian_spring_chosik_bridge_smoke.gd",
    "res://tests/tower_map_walker_zoom_intro_smoke.gd",
    "res://tests/tower_noncombat_node_background_retention_smoke.gd",
    "res://tests/runtime_perk_choice_stats_band_smoke.gd",
    "res://tests/tower_card_chosik_tooltip_smoke.gd",
    "res://tests/mugong_card_copy_style_smoke.gd",
    "res://tests/mugong_card_fine_print_smoke.gd",
    "res://tests/tower_card_mugong_tooltip_smoke.gd",
    "res://tests/skill_tooltip_chrome_preview_rework_smoke.gd",
    "res://tests/mugong_card_terms_tuning_smoke.gd",
    "res://tests/tower_card_absorption_direction_smoke.gd",
    "res://tests/runtime_perk_description_emphasis_smoke.gd",
    "res://tests/tower_noncombat_node_background_contract_smoke.gd",
    "res://tests/stage7_akamu_superspeed_unlock_cooldown_smoke.gd",
    "res://tests/stage7_akamu_golden_clone_starpoint_smoke.gd",
    "res://tests/tower_boss_routing_smoke.gd",
    "res://tests/tower_node_modal_pointer_smoke.gd",
    "res://tests/tower_training_screen_layout_smoke.gd",
    "res://tests/tower_training_strike_presentation_smoke.gd",
    "res://tests/tower_training_lucky_bonus_smoke.gd",
    "res://tests/training_card_accumulated_copy_smoke.gd",
    "res://tests/tower_training_timing_judgment_smoke.gd",
    "res://tests/tower_training_dummy_bitmap_smoke.gd",
    "res://tests/tower_node_modal_feedback_smoke.gd",
    "res://tests/tower_ascent_vertical_slice_smoke.gd",
    "res://tests/tower_node_bgm_lifecycle_smoke.gd",
    "res://tests/tower_start_card_smoke.gd",
    "res://tests/tower_battle_muhon_hud_smoke.gd",
    "res://tests/default_dash_token_baseline_smoke.gd",
    "res://tests/pillar_liquid_fast_lod_polygon_smoke.gd",
    "res://tests/pillar_hud_retained_smoke.gd",
    "res://tests/pillar_hud_wide_single_draw_smoke.gd",
    "res://tests/top_bar_frame_cost_smoke.gd",
    "res://tests/tower_ascent_route_serve_smoke.gd",
    "res://tests/tower_ascent_route_wrap_escape_smoke.gd",
    "res://tests/tower_ascent_map_overlay_render_smoke.gd",
    "res://tests/tower_ascent_map_overlay_input_smoke.gd",
    "res://tests/tower_node_modal_side_overlay_shortcut_smoke.gd",
    "res://tests/character_info_lingpet_duration_bar_smoke.gd",
    "res://tests/character_info_lingpet_stat_gauge_smoke.gd",
    "res://tests/lingpet_defense_descent_reach_smoke.gd",
    "res://tests/lingpet_debug_override_lifetime_smoke.gd",
    "res://tests/lingpet_one_guardian_roster_smoke.gd",
    "res://tests/audio_import_uid_pair_smoke.gd",
    "res://tests/tower_ascent_12_floor_map_smoke.gd",
    "res://tests/tower_ascent_map_topology_smoke.gd",
    "res://tests/tower_ascent_map_distribution_contract_smoke.gd",
    "res://tests/tower_optional_extra_boss_distribution_smoke.gd",
    "res://tests/tower_ascent_floor_one_expansion_contract_smoke.gd",
    "res://tests/floor_one_boss_identity_smoke.gd",
    "res://tests/tower_map_seed_authority_smoke.gd",
    "res://tests/tower_arrived_boss_identity_smoke.gd",
    "res://tests/tower_ascent_boss_floor_contract_smoke.gd",
    "res://tests/tower_reward_pick_smoke.gd",
    "res://tests/stutter_f_mastery_apply_smoke.gd",
    "res://tests/stutter_f_stage2_web_retirement_smoke.gd",
    "res://tests/stutter_f_throw_stage2_lookup_smoke.gd",
    "res://tests/stutter_f_live_pillar_cache_smoke.gd",
    "res://tests/stutter_f_dynamite_audio_prewarm_smoke.gd",
    "res://tests/stutter_f_round_restart_scope_smoke.gd",
    "res://tests/stutter_f_boot_split_smoke.gd",
    "res://tests/stutter_f_debug_loading_smoke.gd",
    "res://tests/stutter_f6_boot_owners_smoke.gd",
    "res://tests/runtime_perk_mystic_dice_runtime_state_refactor_smoke.gd",
    "res://tests/active_item_regeneration_potion_runtime_smoke.gd",
    "res://tests/tower_reward_pick_v3_offer_smoke.gd",
    "res://tests/tower_reward_pick_fusion_weight_smoke.gd",
    "res://tests/tower_reward_pick_dowsing_goggles_smoke.gd",
    "res://tests/tower_reward_runtime_mutations_smoke.gd",
    "res://tests/tower_reward_pick_upgrade_renderer_smoke.gd",
    "res://tests/feedback18_bd1_reward_upgrade_raw_projection_smoke.gd",
    "res://tests/feedback19_cd_samjaegaemun_muhon_waiver_smoke.gd",
    "res://tests/feedback19_cd2_rare_ascension_icon_wiring_smoke.gd",
    "res://tests/feedback12_r3_victory_reward_freeze_smoke.gd",
    "res://tests/feedback12_r4_chosik_ready_glow_contract_smoke.gd",
    "res://tests/feedback15_n1_heavenly_cape_slot_clearance_smoke.gd",
    "res://tests/feedback15_n4_boss_dash_orb_round_fallback_smoke.gd",
    "res://tests/backlog_ei2_dash_orb_state_atlas_smoke.gd",
    "res://tests/pillar_orb_liquid_shader_smoke.gd",
    "res://tests/feedback12_r5_soul_slot_state_contract_smoke.gd",
    "res://tests/feedback14_h4_soul_cooldown_ring_unification_smoke.gd",
    "res://tests/feedback15_n5_guardian_duration_icon_fill_smoke.gd",
    "res://tests/feedback12_r6_laurel_leaf_projection_smoke.gd",
    "res://tests/feedback14_j1_scoreboard_deduction_presentation_smoke.gd",
    "res://tests/feedback19_ca_result_display_smoke.gd",
    "res://tests/feedback13_v2_alice_mirror_modular_fx_smoke.gd",
    "res://tests/feedback14_h2_alice_mirror_identity_cleanup_smoke.gd",
    "res://tests/feedback14_h2_alice_mirror_shader_fallback_smoke.gd",
    "res://tests/feedback22_cc_alice_mirror_redesign_smoke.gd",
    "res://tests/feedback13_v3_upgrade_modal_interaction_smoke.gd",
    "res://tests/feedback13_v4_upgrade_success_flame_smoke.gd",
    "res://tests/feedback14_h3_upgrade_success_replay_smoke.gd",
    "res://tests/feedback13_v5_poungui_modular_skill_fx_smoke.gd",
    "res://tests/feedback14_h1_poungui_legacy_fx_cleanup_smoke.gd",
    "res://tests/feedback13_v6_yangui_wave_sheet_boundary_smoke.gd",
    "res://tests/feedback14_upgrade_card_ui_smoke.gd",
    "res://tests/tower_reward_pick_unique_upgrade_gate_smoke.gd",
    "res://tests/tower_reward_pick_upgrade_rework_smoke.gd",
    "res://tests/chosik_socket_seonpunggak_smoke.gd",
    "res://tests/tower_reward_pick_chosik_socket_smoke.gd",
    "res://tests/tower_victory_margin_muhon_reward_smoke.gd",
    "res://tests/battle_scene_victory_modal_draw_order_smoke.gd",
    "res://tests/battle_scene_modal_overlap_input_smoke.gd",
    "res://tests/battle_overlay_input_priority_preservation_smoke.gd",
    "res://tests/battle_reward_modal_input_router_owner_smoke.gd",
    "res://tests/mythic_perk_acquisition_cinematic_smoke.gd",
    "res://tests/mythic_acquisition_modal_gate_progress_smoke.gd",
    "res://tests/active_item_cooldown_modal_pause_smoke.gd",
    "res://tests/tower_ascent_chest_contract_smoke.gd",
    "res://tests/tower_ascent_shop_node_smoke.gd",
    "res://tests/tower_shop_item_price_table_smoke.gd",
    "res://tests/tower_shop_owned_slot_capacity_smoke.gd",
    "res://tests/tower_ascent_training_node_smoke.gd",
    "res://tests/tower_route_screen_cleanup_smoke.gd",
    "res://tests/variant_boss_skill_name_rebrand_smoke.gd",
    "res://tests/stage2_variant_skillcard_art_smoke.gd",
    "res://tests/stage3_boss_skillcard_atlas_contract_smoke.gd",
    "res://tests/tower_route_wind_and_pickup_smoke.gd",
    "res://tests/stage2_variant_crisis_rockfall_smoke.gd",
    "res://tests/tower_battle_gold_hud_live_sync_smoke.gd",
    "res://tests/ember_scoreboard_currency_smoke.gd",
    "res://tests/ember_scoreboard_flame_panel_smoke.gd",
    "res://tests/scoreboard_scroll_single_window_smoke.gd",
    "res://tests/scoreboard_overlay_letterbox_band_smoke.gd",
    "res://tests/scoreboard_victory_azalea_petals_smoke.gd",
    "res://tests/full_bleed_cover_band_smoke.gd",
    "res://tests/feedback29_nimbus_dash_recharge_smoke.gd",
    "res://tests/feedback29_dash_orb_readability_smoke.gd",
    "res://tests/feedback29_first_strike_copy_smoke.gd",
    "res://tests/feedback29_route_stall_autopick_smoke.gd",
    "res://tests/feedback29_dark_blade_windup_slow_smoke.gd",
    "res://tests/feedback29_ricochet_carry_slip_smoke.gd",
    "res://tests/feedback29_nimbus_trail_gauge_smoke.gd",
    "res://tests/feedback29_cloud_drop_spread_smoke.gd",
    "res://tests/feedback30_character_select_smoke.gd",
    "res://tests/ember_scoreboard_burn_out_audio_smoke.gd",
    "res://tests/tower_route_ball_contact_audio_smoke.gd",
    "res://tests/tower_reward_upgrade_forge_audio_smoke.gd",
    "res://tests/tower_campfire_ignition_audio_smoke.gd",
    "res://tests/tower_route_magnet_orb_smoke.gd",
    "res://tests/tower_route_magnet_orb_audio_smoke.gd",
    "res://tests/tower_route_wind_sway_smoke.gd",
    "res://tests/stage7_akamu_wind_aura_body_center_smoke.gd",
    "res://tests/stage7_akamu_superspeed_ink_trail_smoke.gd",
    "res://tests/stage6_dolmuji_sprite_runtime_smoke.gd",
    "res://tests/tower_map_scroll_wiring_contract_smoke.gd",
    "res://tests/stage3_variant_boss_renderer_transform_smoke.gd",
    "res://tests/playfield_draw_transform_retention_pixel_smoke.gd",
    "res://tests/physique_training_display_apply_parity_smoke.gd",
    "res://tests/feedback22_eb_numbers_copy_smoke.gd",
    "res://tests/training_card_stat_preview_smoke.gd",
    "res://tests/tower_ascent_phase_c_node_visual_qa_contract_smoke.gd",
    "res://tests/tower_ascent_fallen_monk_node_smoke.gd",
    "res://tests/tower_ascent_taiji_elder_node_smoke.gd",
    "res://tests/tower_ascent_question_node_pool_smoke.gd",
    "res://tests/tower_ascent_scripted_event_smoke.gd",
    "res://tests/tower_event_combat_lifecycle_smoke.gd",
    "res://tests/tower_event_encounter_catalog_smoke.gd",
    "res://tests/tower_event_encounter_registry_smoke.gd",
    "res://tests/tower_event_encounter_display_name_smoke.gd",
    "res://tests/tower_scripted_event_dialogue_line_smoke.gd",
    "res://tests/tower_scripted_event_reply_array_smoke.gd",
    "res://tests/tower_sanjeok_event_smoke.gd",
    "res://tests/tower_monkey_combat_smoke.gd",
    "res://tests/tower_monkey_combat_pipeline_smoke.gd",
    "res://tests/tower_monkey_ember_persistence_smoke.gd",
    "res://tests/tower_monkey_guest_save_smoke.gd",
    "res://tests/lingpet_guest_companion_smoke.gd",
    "res://tests/tower_monkey_guest_lifecycle_smoke.gd",
    "res://tests/feedback24_c_art_wiring_smoke.gd",
    "res://tests/tower_sanjeok_ember_smoke.gd",
    "res://tests/tower_sanjeok_club_strike_smoke.gd",
    "res://tests/tower_sanjeok_bomb_scale_smoke.gd",
    "res://tests/tower_sanjeok_bomb_smoke.gd",
    "res://tests/feedback28_b7_sanjeok_bomb_windup_smoke.gd",
    "res://tests/feedback28_floor_plaque_smoke.gd",
    "res://tests/tower_sanjeok_combat_art_smoke.gd",
    "res://tests/tower_sanjeok_highframe_sprite_smoke.gd",
    "res://tests/stage1_gaksital_highframe_sprite_smoke.gd",
    "res://tests/stage1_pododaejang_highframe_sprite_smoke.gd",
    "res://tests/tower_sanjeok_map_smoke.gd",
    "res://tests/tower_monkey_forest_event_smoke.gd",
    "res://tests/tower_scripted_portrait_kinds_smoke.gd",
    "res://tests/tower_scripted_event_currency_fx_smoke.gd",
    "res://tests/tower_scripted_event_shadow_portrait_smoke.gd",
    "res://tests/tower_taiji_elder_rpg_dialogue_smoke.gd",
    "res://tests/feedback16_u1_npc_dialogue_chrome_smoke.gd",
    "res://tests/npc_dialogue_scroll_chrome_v2_smoke.gd",
    "res://tests/feedback17_v_npc_dialogue_typing_smoke.gd",
    "res://tests/tower_ascent_rest_node_smoke.gd",
    "res://tests/tower_npc_zero_cost_label_policy_smoke.gd",
    "res://tests/tower_feedback13_question_node_integration_smoke.gd",
    "res://tests/tower_ascent_guardian_spring_node_smoke.gd",
    "res://tests/tower_guardian_spring_slot_and_prayer_smoke.gd",
    "res://tests/tower_guardian_spring_stage2_smoke.gd",
    "res://tests/feedback20_df_guardian_vitality_spring_options_smoke.gd",
    "res://tests/feedback20_df4_guardian_star_fallback_smoke.gd",
    "res://tests/feedback20_df4_guardian_star_live_recalc_smoke.gd",
    "res://tests/tower_guardian_spring_stage3_smoke.gd",
    "res://tests/tower_guardian_spring_runtime_path_smoke.gd",
    "res://tests/tower_guardian_spring_presentation_smoke.gd",
    "res://tests/tower_guardian_spring_ritual_fx_smoke.gd",
    "res://tests/tower_guardian_spring_prayer_result_smoke.gd",
    "res://tests/feedback24_e_spring_origin_smoke.gd",
    "res://tests/feedback24_e_ember_victory_smoke.gd",
    "res://tests/fb25_e3_boss_soul_ascension_smoke.gd",
    "res://tests/fx_particle_layer_compat_fallback_smoke.gd",
    "res://tests/fb25_e1_floor_ember_charge_fx_smoke.gd",
    "res://tests/fb25_c_forbidden_casket_smoke.gd",
    "res://tests/fb25_e2_casket_open_fx_smoke.gd",
    "res://tests/ember_victory_muhon_row_smoke.gd",
    "res://tests/tower_guardian_spring_rest_card_adapter_smoke.gd",
    "res://tests/treasure_map_fusion_cost_smoke.gd",
    "res://tests/treasure_map_perk_port_smoke.gd",
    "res://tests/common_mugong_item_rebrand_smoke.gd",
    "res://tests/feedback20_dc_serin_chosik_smoke.gd",
    "res://tests/feedback20_dc2_dc3_art_wiring_smoke.gd",
    "res://tests/feedback21_chaos_spear_approved_art_wiring_smoke.gd",
    "res://tests/feedback21_blackhole_invariance_smoke.gd",
    "res://tests/match_player_skill_deps_builder_smoke.gd",
    "res://tests/online_match_mvp_smoke.gd",
    "res://tests/online_enet_loopback_smoke.gd",
    "res://tests/online_session_loopback_smoke.gd",
    "res://tests/battle_scene_overlay_frame_perf_smoke.gd",
    "res://tests/lingpet_duration_field_gauge_smoke.gd",
    "res://tests/weather_event_render_budget_smoke.gd",
    "res://tests/weather_rift_event_smoke.gd",
    "res://tests/weather_rift_handoff_production_smoke.gd",
    "res://tests/foul_whistle_reversal_presentation_smoke.gd",
    "res://tests/instant_kill_presentation_smoke.gd",
    "res://tests/player_rain_wetness_lifecycle_smoke.gd",
    "res://tests/battle_fx_scope_contract_smoke.gd",
    "res://tests/battle_fx_map_boundary_smoke.gd",
    "res://tests/ember_round_presentation_smoke.gd",
    "res://tests/ember_top_mini_row_smoke.gd",
    "res://tests/feedback24_b_bugfix_smoke.gd",
    "res://tests/ember_top_bar_chrome_smoke.gd",
    "res://tests/ember_top_bar_map_hint_smoke.gd",
    "res://tests/ember_top_bar_info_hint_smoke.gd",
    "res://tests/ember_top_bar_currency_tooltip_smoke.gd",
    "res://tests/ember_top_bar_node_modal_smoke.gd",
    "res://tests/ember_top_bar_node_modal_over_surface_smoke.gd",
    "res://tests/ember_top_bar_noncombat_surfaces_smoke.gd",
    "res://tests/energy_ball_fx_host_lifecycle_smoke.gd",
    "res://tests/stage4_ponk_fx_host_lifecycle_smoke.gd",
    "res://tests/stage_ball_spawn_intro_map_boundary_lifecycle_smoke.gd",
    "res://tests/limit_league_tier_smoke.gd",
    "res://tests/stage1_boss_card_reencounter_prewarm_smoke.gd",
    "res://tests/stage1_han_miryang_prologue_smoke.gd",
    "res://tests/stage1_boss_stationary_motion_smoke.gd",
    "res://tests/stage1_variant_boss_routing_smoke.gd",
    "res://tests/stage7_akamu_prebattle_video_smoke.gd",
    "res://tests/victory_highlight_replay_smoke.gd",
    "res://tests/victory_highlight_frame_product_smoke.gd",
    "res://tests/victory_highlight_frame_failure_recovery_smoke.gd",
    "res://tests/victory_highlight_frame_lane_revival_smoke.gd",
    "res://tests/victory_highlight_recording_guarantee_smoke.gd",
    "res://tests/stage7_akamu_prebattle_live_frame_smoke.gd",
    "res://tests/stage7_akamu_slice6_result_loading_smoke.gd",
    "res://tests/stage7_akamu_result_scene_smoke.gd",
    "res://tests/boss_skill_hud_gauge_cover_smoke.gd",
    "res://tests/odins_eye_afterimage_dive_smoke.gd",
    "res://tests/odins_eye_actor_context_merge_smoke.gd",
    "res://tests/odins_eye_audio_smoke.gd",
    "res://tests/odins_eye_catalog_smoke.gd",
    "res://tests/odins_eye_chance_gem_floor_smoke.gd",
    "res://tests/odins_eye_dark_swamp_state_smoke.gd",
    "res://tests/odins_eye_dark_swamp_runtime_smoke.gd",
    "res://tests/odins_eye_death_cinematic_smoke.gd",
    "res://tests/odins_eye_finalize_paddle_land_smoke.gd",
    "res://tests/odins_eye_presentation_fx_host_smoke.gd",
    "res://tests/odins_eye_presentation_renderer_smoke.gd",
    "res://tests/odins_eye_revival_penalty_smoke.gd",
    "res://tests/odins_eye_skill_hud_smoke.gd",
    "res://tests/stage_debug_picker_runtime_reset_smoke.gd",
    "res://tests/stage_debug_picker_floor_grouping_smoke.gd",
    "res://tests/stage_debug_picker_npc_tab_smoke.gd",
    "res://tests/stage_debug_picker_ember_rules_smoke.gd",
    "res://tests/lingpet_debug_picker_smoke.gd",
    "res://tests/battle_playfield_effects_drawer_character_gate_smoke.gd",
    "res://tests/perk_slot_limit_smoke.gd",
    "res://tests/mobile_touch_accept_channel_smoke.gd",
    "res://tests/perk_fusion_state_smoke.gd",
    "res://tests/perk_fusion_outcome_rules_smoke.gd",
    "res://tests/perk_fusion_result_builder_smoke.gd",
    "res://tests/perk_fusion_dowsing_goggles_bonus_smoke.gd",
    "res://tests/perk_fusion_penalty_lane_builder_smoke.gd",
    "res://tests/perk_fusion_byproduct_catalog_smoke.gd",
    "res://tests/perk_fusion_triumph_kindle_smoke.gd",
    "res://tests/perk_fusion_dual_catalyst_muhon_cost_smoke.gd",
    "res://tests/perk_fusion_spectral_twin_throw_smoke.gd",
    "res://tests/active_item_throw_molotov_draw_rng_smoke.gd",
    "res://tests/active_item_throw_pointer_aim_smoke.gd",
    "res://tests/pause_menu_game_tab_smoke.gd",
    "res://tests/game_audio_throw_rng_smoke.gd",
    "res://tests/battle_qa_save_isolation_smoke.gd",
    "res://tests/perk_fusion_byproduct_runtime_smoke.gd",
    "res://tests/perk_fusion_spellbreaker_ward_fx_smoke.gd",
    "res://tests/perk_fusion_reverb_vfx_smoke.gd",
    "res://tests/perk_fusion_reverb_fx_host_smoke.gd",
    "res://tests/perk_fusion_offer_planner_smoke.gd",
    "res://tests/perk_fusion_modal_flow_smoke.gd",
    "res://tests/perk_fusion_modal_input_smoke.gd",
    "res://tests/perk_fusion_localization_smoke.gd",
    "res://tests/perk_fusion_display_projection_smoke.gd",
    "res://tests/perk_fusion_projection_cache_smoke.gd",
    "res://tests/perk_fusion_display_consumer_smoke.gd",
    "res://tests/perk_fusion_tooltip_worst_case_smoke.gd",
    "res://tests/perk_fusion_icon_runtime_smoke.gd",
    "res://tests/perk_fusion_overlay_renderer_smoke.gd",
    "res://tests/feedback16_q3_unified_button_smoke.gd",
    "res://tests/ui007_node_modal_unified_button_smoke.gd",
    "res://tests/feedback17_w_campfire_rework_smoke.gd",
    "res://tests/feedback20_dg_campfire_ignition_gather_point_smoke.gd",
    "res://tests/feedback17_ab1_training_ui_wiring_smoke.gd",
    "res://tests/tower_training_dojo_polish_smoke.gd",
    "res://tests/feedback15_ascension_result_redesign_smoke.gd",
    "res://tests/perk_fusion_confirm_readability_smoke.gd",
    "res://tests/perk_fusion_result_icon_prepare_smoke.gd",
    "res://tests/perk_fusion_value_hooks_smoke.gd",
    "res://tests/mystic_dice_state_smoke.gd",
    "res://tests/mystic_dice_offer_rotation_smoke.gd",
    "res://tests/mystic_dice_modal_flow_smoke.gd",
    "res://tests/mystic_dice_modal_input_smoke.gd",
    "res://tests/mystic_dice_modal_commit_smoke.gd",
    "res://tests/mystic_dice_stat_apply_smoke.gd",
    "res://tests/mystic_dice_paddle_effect_smoke.gd",
    "res://tests/mystic_dice_display_projection_smoke.gd",
    "res://tests/mystic_dice_overlay_renderer_smoke.gd",
    "res://tests/runtime_perk_modal_input_smoke.gd",
    "res://tests/perk_fusion_ball_event_hooks_smoke.gd",
    "res://tests/perk_fusion_character_skill_edge_smoke.gd",
    "res://tests/perk_fusion_commando_skill_edge_smoke.gd",
    "res://tests/commando_supply_drop_hud_drop_zone_smoke.gd",
    "res://tests/perk_fusion_round_boundary_integration_smoke.gd",
    "res://tests/runtime_perk_fusion_integration_smoke.gd",
    "res://tests/runtime_perk_fusion_modal_integration_smoke.gd",
    "res://tests/runtime_perk_fusion_offer_integration_smoke.gd",
    "res://tests/perk_fusion_cold_boot_timeline_smoke.gd",
    "res://tests/perk_fusion_cold_boot_presentation_smoke.gd",
    "res://tests/perk_fusion_cold_boot_cinematic_smoke.gd",
    "res://tests/smasher_plasma_fx_host_smoke.gd",
    "res://tests/smasher_plasma_charge_size_speed_smoke.gd",
    "res://tests/smasher_plasma_visual_render_smoke.gd",
    "res://tests/smasher_plasma_playfield_clip_smoke.gd",
    "res://tests/smasher_plasma_clip_letterbox_pixel_smoke.gd",
    "res://tests/smasher_plasma_cooldown_tooltip_text_smoke.gd",
    "res://tests/pause_menu_audio_controller_owner_smoke.gd",
    "res://tests/pause_menu_content_catalog_owner_smoke.gd",
    "res://tests/pause_menu_controls_settings_controller_owner_smoke.gd",
    "res://tests/pause_menu_display_settings_controller_owner_smoke.gd",
    "res://tests/pause_menu_input_command_router_smoke.gd",
    "res://tests/pause_menu_language_settings_controller_owner_smoke.gd",
    "res://tests/pause_menu_options_renderer_owner_smoke.gd",
    "res://tests/pause_menu_overlay_layout_owner_smoke.gd",
    "res://tests/pause_menu_pointer_command_router_smoke.gd",
    "res://tests/pause_menu_selection_feedback_renderer_owner_smoke.gd",
    "res://tests/plaza_status_snapshot_builder_owner_smoke.gd",
    "res://tests/lingpet_overflow_guardian_snapshot_builder_owner_smoke.gd",
    "res://tests/lingpet_rail_card_surface_builder_owner_smoke.gd",
    "res://tests/lingpet_egg_runtime_smoke.gd",
    "res://tests/guardian_spirit_skill_rebrand_smoke.gd",
    "res://tests/lingpet_acquisition_lifecycle_coordinator_owner_smoke.gd",
    "res://tests/lingpet_companion_motion_coordinator_refactor_smoke.gd",
    "res://tests/lingpet_companion_player_runtime_resolver_smoke.gd",
    "res://tests/lingpet_guardian_duration_lifecycle_coordinator_owner_smoke.gd",
    "res://tests/guardian_active_unlock_absorption_smoke.gd",
    "res://tests/feedback22_ec_guardian_egg_smoke.gd",
    "res://tests/guardian_enhance_cutin_lifecycle_smoke.gd",
    "res://tests/guardian_enhance_modal_time_freeze_smoke.gd",
    "res://tests/feedback22_ec_guardian_egg_loading_prewarm_smoke.gd",
    "res://tests/feedback22_ec5_guardian_hatch_chrome_smoke.gd",
    "res://tests/lingpet_guardian_enhance_flow_coordinator_owner_smoke.gd",
    "res://tests/lingpet_guardian_enhance_presentation_coordinator_owner_smoke.gd",
    "res://tests/lingpet_egg_crack_capture_smoke.gd",
    "res://tests/player_socket_glow_smoke.gd",
    "res://tests/player_socket_part_overlay_smoke.gd",
    "res://tests/lingpet_mount_state_smoke.gd",
    "res://tests/perk_resume_player_bounce_speed_restore_smoke.gd",
    "res://tests/soul_burst_dash_boost_free_dash_smoke.gd",
    "res://tests/smasher_dash_spirit_laser_geometry_smoke.gd",
    "res://tests/battle_feedback_screen_shake_envelope_smoke.gd",
    "res://tests/screen_shake_caller_parity_smoke.gd",
    "res://tests/smasher_power_smash_screen_shake_parity_smoke.gd",
    "res://tests/smasher_ghost_shot_teleport_anchor_smoke.gd",
    "res://tests/smasher_ghost_shot_wide_roam_smoke.gd",
    "res://tests/smasher_void_phantom_smoke.gd",
    "res://tests/smasher_nimbus_ride_smoke.gd",
    "res://tests/smasher_warp_gate_portal_suction_smoke.gd",
    "res://tests/language_settings_smoke.gd",
    "res://tests/language_settings_locale_policy_smoke.gd",
    "res://tests/runtime_perk_unlock_showcase_smoke.gd",
    "res://tests/smasher_nimbus_cloud_trail_render_smoke.gd",
    "res://tests/smasher_nimbus_launch_fx_smoke.gd",
    "res://tests/smasher_ghost_shot_read_failure_smoke.gd",
    "res://tests/wall_leap_entry_gate_smoke.gd",
    "res://tests/wall_leap_mount_arbitration_smoke.gd",
    "res://tests/wall_leap_ball_passthrough_smoke.gd",
    "res://tests/wall_leap_ball_speed_scope_smoke.gd",
    "res://tests/wall_leap_slash_facing_smoke.gd",
    "res://tests/viper_ricochet_slash_smoke.gd",
    "res://tests/viper_ricochet_slash_fx_smoke.gd",
    "res://tests/viper_blade_fan_fx_smoke.gd",
    "res://tests/wall_leap_blast_status_smoke.gd",
    "res://tests/wall_leap_forced_return_smoke.gd",
    "res://tests/wall_leap_reset_paths_smoke.gd",
    "res://tests/wall_leap_modal_pause_smoke.gd",
    "res://tests/wall_leap_perk_acquisition_smoke.gd",
    "res://tests/wall_leap_floor_save_scope_smoke.gd",
    "res://tests/wall_leap_blade_projectile_smoke.gd",
    "res://tests/wall_leap_facing_smoke.gd",
    "res://tests/viper_kick_contact_timing_smoke.gd",
    "res://tests/player_dash_recovery_return_smoke.gd",
    "res://tests/commando_twin_stick_aim_smoke.gd",
    "res://tests/battle_aim_cursor_smoke.gd",
    "res://tests/commando_hwangyeok_field_art_smoke.gd",
    "res://tests/wall_leap_blast_vfx_smoke.gd",
    "res://tests/wall_leap_ball_return_target_smoke.gd",
    "res://tests/lingpet_mokrin_transform_registration_smoke.gd",
    "res://tests/lingpet_mokrin_transform_render_guard_smoke.gd",
    "res://tests/lingpet_static_front_presentation_smoke.gd",
    "res://tests/lingpet_baekrin_static_activation_smoke.gd",
    "res://tests/lingpet_mount_saddle_gate_smoke.gd",
    "res://tests/lingpet_rail_card_permit_branch_smoke.gd",
    "res://tests/battle_scene_state_horn_strawberry_schema_smoke.gd",
    "res://tests/lingpet_mount_topdown_readiness_smoke.gd",
    "res://tests/lingpet_mount_body_presentation_reconcile_smoke.gd",
    "res://tests/lingpet_topdown_mount_render_smoke.gd",
    "res://tests/gaksital_vision_fan_throw_smoke.gd",
    "res://tests/gaksital_vision_input_exclusivity_smoke.gd",
    "res://tests/yangui_hoechun_wave_contract_smoke.gd",
    "res://tests/vision_modifier_movement_latch_smoke.gd",
    "res://tests/molewang_vision_tunnel_raid_smoke.gd",
    "res://tests/molewang_vision_tunnel_raid_icon_smoke.gd",
    "res://tests/runtime_perk_stage_start_item_grant_smoke.gd",
    "res://tests/guardian_active_cooldown_scale_smoke.gd",
    "res://tests/mika_hanmiryang_max_idle_runtime_smoke.gd",
    "res://tests/mika_hanmiryang_fullmotion_runtime_smoke.gd",
    "res://tests/serin_max_idle_runtime_smoke.gd",
    "res://tests/serin_click_runtime_smoke.gd",
    "res://tests/serin_chest_click_runtime_smoke.gd",
    "res://tests/byeori_moe_upperbody_live2d_smoke.gd",
    "res://tests/character_select_live2d_touch_cursor_smoke.gd",
    "res://tests/feedback19_guardian_star_compression_smoke.gd",
    "res://tests/feedback23_a_character_text_smoke.gd",
    "res://tests/feedback23_a_pillar_and_badge_smoke.gd",
    "res://tests/feedback23_a_dialogue_pointer_smoke.gd",
    "res://tests/warp_gate_entry_flash_smoke.gd",
    "res://tests/warp_gate_hud_anchor_smoke.gd",
    "res://tests/stage2_molewang_tunnel_burst_rocks_smoke.gd"
)

# Resolve Godot once and reuse for every step (avoids 3x disk search).
. (Join-Path $tools "resolve_godot_exe.ps1")
$godot = Resolve-GodotConsolePath -GodotExe $GodotExe

$started = Get-Date
Write-Host "=== Godot pre-push checks (mode=$Mode) ==="
Write-Host "Godot: $godot"

function Invoke-Step {
    param([string]$Name, [scriptblock]$Body)
    Write-Host ""
    Write-Host "--- $Name ---"
    $t0 = Get-Date
    & $Body
    $dt = [int]((Get-Date) - $t0).TotalSeconds
    Write-Host ("--- $Name OK ({0}s) ---" -f $dt)
}

try {
    Invoke-Step "pre-push mode dispatch regression" {
        & (Join-Path $tools "tests\verify_pre_push_full_dispatch.ps1")
    }
    Invoke-Step "project secret scanner regression" {
        & (Join-Path $repoRoot "tools\verify_project_secret_scanner.ps1")
    }
    Invoke-Step "redacted project secret scan" {
        & (Join-Path $repoRoot "tools\verify_no_project_secrets.ps1") -RepoRoot $repoRoot
    }
    if ($Mode -ne "load") {
        Invoke-Step "focused smoke inventory regression" {
            & (Join-Path $tools "tests\verify_focused_smoke_inventory.ps1")
        }
        Invoke-Step "committed focused smoke inventory" {
            & (Join-Path $tools "verify_focused_smoke_inventory.ps1")
        }
        Invoke-Step "stutter F external IO admission guard" {
            & (Join-Path $tools "tests\stutter_f_external_io_guard.ps1")
        }
    }
    if ($Mode -eq "full" -or $Mode -eq "all") {
        Invoke-Step "committed symbol integrity gate regression" {
            & (Join-Path $tools "verify_committed_symbol_integrity_gate.ps1") -GodotExe $godot
        }
    } else {
        Write-Host ""
        Write-Host "--- committed symbol integrity gate regression SKIPPED (mode=$Mode) ---"
    }
    if ($Mode -ne "load") {
        Invoke-Step "committed symbol integrity gate" {
            & (Join-Path $tools "verify_committed_symbol_integrity.ps1") -GodotExe $godot
        }
    } else {
        Write-Host ""
        Write-Host "--- committed symbol integrity gate SKIPPED (mode=load) ---"
    }
    Invoke-Step "interactive-play validation guard regression" {
        & (Join-Path $tools "verify_interactive_play_validation_guard.ps1") -ProjectPath (Join-Path $repoRoot "godot")
    }
    Invoke-Step "headless load check" {
        & (Join-Path $tools "run_headless_load_check.ps1") -GodotExe $godot
    }

    Invoke-Step "stage7 asset tool regression (python, 13 cases)" {
        # 코덱스 2026-07-14: 수동 게이트였던 자산 도구 봉인(스테이징 검증·
        # 정책 씰·승격/QA 우회 진입점 가드·E2E 라이브 센티널)을 프리푸시에 등재.
        $python = "C:\Users\woduq\AppData\Local\Programs\Python\Python312\python.exe"
        if (-not (Test-Path -LiteralPath $python)) { $python = "python" }
        & $python (Join-Path $repoRoot "tools\test_prepare_stage7_akamu_promotion.py")
        if ($LASTEXITCODE -ne 0) { throw "stage7 asset tool regression failed ($LASTEXITCODE)" }
    }

    if ($Mode -ne "load") {
        Invoke-Step "frame cost P1 numeric counterproofs" {
            & py -3 (Join-Path $tools "tests\test_frame_cost_p1.py")
            if ($LASTEXITCODE -ne 0) { throw "P1 numeric counterproofs failed" }
            & py -3 -B (Join-Path $tools "tests\test_analyze_live_play.py")
            if ($LASTEXITCODE -ne 0) { throw "D2 live play report counterproofs failed" }
        }
    }

    if ($Mode -eq "full" -or $Mode -eq "all") {
        Invoke-Step "warning scan" {
            & (Join-Path $tools "run_warning_scan.ps1") -GodotExe $godot
        }
    } else {
        Write-Host ""
        Write-Host "--- warning scan SKIPPED (mode=$Mode) ---"
    }

    if ($Mode -ne "load") {
        Invoke-Step "smoke runner classifier regression" {
            & (Join-Path $tools "verify_smoke_runner_classifier.ps1") -GodotExe $godot
        }
        Invoke-Step "nightly smoke status regression" {
            & (Join-Path $tools "verify_nightly_smoke_status.ps1")
        }
        Invoke-Step "storage lifecycle regression" {
            & (Join-Path $tools "tests\verify_nightly_snapshot_unique_backing.ps1")
            & (Join-Path $repoRoot "tools\verify_storage_cleanup.ps1")
            & (Join-Path $repoRoot "tools\verify_agent_storage_budget.ps1")
        }
        Invoke-Step "Release export gate regression (no templates required)" {
            & (Join-Path $tools "verify_release_export_gate.ps1")
        }
    } else {
        Write-Host ""
        Write-Host "--- smoke runner classifier regression SKIPPED (mode=load) ---"
        Write-Host "--- nightly smoke status regression SKIPPED (mode=load) ---"
    }

    if ($Mode -eq "all") {
        Invoke-Step "full smoke suite (all *_smoke.gd)" {
            # No -Tests -> run_smoke_tests.ps1 globs every tests/*_smoke.gd.
            & (Join-Path $tools "run_smoke_tests.ps1") -GodotExe $godot
        }
    } elseif ($Mode -ne "load") {
        Invoke-Step ("focused smoke ({0})" -f $focusedSmoke.Count) {
            & (Join-Path $tools "run_smoke_tests.ps1") -GodotExe $godot -Tests $focusedSmoke
        }
    } else {
        Write-Host ""
        Write-Host "--- focused smoke SKIPPED (mode=load) ---"
    }
}
catch {
    $elapsed = [int]((Get-Date) - $started).TotalSeconds
    Write-Host ""
    Write-Host ("=== Godot pre-push checks FAILED after {0}s ===" -f $elapsed) -ForegroundColor Red
    Write-Host ("    {0}" -f $_.Exception.Message) -ForegroundColor Red
    Write-Host "    (bypass once with: SKIP_GODOT_PREPUSH=1 git push   or   git push --no-verify)"
    exit 1
}

$elapsed = [int]((Get-Date) - $started).TotalSeconds
Write-Host ""
Write-Host ("=== Godot pre-push checks PASSED ({0}s) ===" -f $elapsed) -ForegroundColor Green
exit 0

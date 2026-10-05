extends RefCounted

const ScoringFeelExperiment := preload("res://scripts/core/scoring_feel_experiment.gd")

# The PSO node is instantiated only at its existing final render barrier.
const BATTLE_PSO_PREWARMER_SCRIPT_PATH := "res://scripts/core/battle_pso_prewarmer.gd"
const INPUT_ENTRY_REVERSE_FIXTURE_ENV := "STUTTER_F_REV4_INPUT_ENTRY_REVERSE"
const INPUT_ENTRY_MODULE_KEYS := [
	"battle_scene_input_controller",
	"battle_scene_overlay_input_controller",
	"battle_scene_intro_input_controller",
	"commando_input_reader",
]

# These are the actual debug switch/open consumers, prepared before input.
const DEBUG_MENU_PREWARM_REVERSE_FIXTURE_ENV := "STUTTER_F5_DEBUG_BOOT_REVERSE"
const DEBUG_MENU_MODULE_KEYS := [
	"battle_scene_modal_gate_controller",
	"character_debug_picker", "stage_debug_picker", "weather_debug_picker",
	"lingpet_debug_picker", "runtime_perk_debug_picker",
	"runtime_perk_catalog", "runtime_perk_icon_renderer",
	"active_item_runtime", "mythic_item_runtime",
]

# Character-info text preparation reads all three combat skill catalogues,
# including the two that are not the selected character's runtime consumers.
const CHARACTER_INFO_SKILL_TEXT_MODULE_KEYS := [
	"smasher_skill_config", "viper_skill_config", "commando_skill_config",
]

# Only these lanes may execute ahead of the ordered boot frontier. Startup
# and item initialization build detached module graphs and do not consume the
# battle texture cache. Update/ball/draw keep their existing group order and
# wait for resource finalization. Intro requires the complete draw group;
# stage presentation, including its final PSO capture, still waits for intro.
# Initialization (19), redraw (20), and all unlisted steps remain strict barriers.
const INDEPENDENT_STEP_DEPENDENCIES := {
	11: [0, 1],
	12: [11],
	13: [10, 12],
	14: [13],
	15: [14],
	16: [10, 15],
}

const MODULE_GROUPS := {
	"battle_startup": [
		"battle_scene_config",
		"battle_scene_bootstrap",
		"battle_scene_lifecycle",
		"battle_view_layout",
		"battle_scene_update_driver",
		"battle_scene_update_prewarm_driver",
	],
	"item_runtime": [
		"active_item_runtime",
		"mythic_item_runtime",
	],
	"update_runtime": [
		"battle_frame_flow_controller",
		"battle_frame_flow_deps_builder",
		"battle_scene_actor_update_driver",
		"battle_scene_actor_update_result_applier",
		"battle_scene_player_control_config_builder",
		"battle_scene_item_update_driver",
		"battle_scene_skill_tooltip_driver",
		"battle_scene_runtime_perk_update_driver",
		"battle_scene_scoreboard_update_driver",
		"battle_scene_match_event_driver",
		"battle_scene_boss_health_flow",
		"battle_scene_effects_update_driver",
		"battle_scene_effects_update_result_applier",
		"battle_scene_match_flow_driver",
		"battle_scene_match_reset_result_applier",
		"battle_update_context",
		"serve_flow_controller",
		"boss_ai_state",
		"stage2_boss_skill_state",
		"stage3_boss_skill_state",
		"stage4_map_state",
		"stage4_temple_destruction_event",
		"stage4_moon_event",
		"stage4_bird_event",
		"stage4_brazier_monk_event",
		"stage4_ponk_skill_state",
		"stage5_hongryun_state",
		"stage5_hongryun_fire_machine_event",
		"round_flow_state",
		"match_flow_controller",
		"match_score_event_controller",
		"match_scoreboard_flow_controller",
		"match_round_restart_controller",
		"match_reset_controller",
		"scoreboard_state",
	],
	"ball_runtime": [
		"battle_scene_ball_update_driver",
		"ball_update_controller",
		"ball_update_context",
		"ball_scene_bridge",
		"ball_round_controller",
		"ball_renderer",
		"ball_motion_stepper",
		"ball_physics",
		"ball_effects",
		"ball_intensity",
		"ball_round_state",
		"ball_spin_state",
		"paddle_bounce_state",
		"wall_bounce_controller",
		"paddle_bounce_controller",
		"status_effect_state",
		"laurel_leaf_shield_state",
		"player_movement_state",
		"round_flow_state",
		"smasher_dash_state",
		"orb_hud_state",
		"hud_obstacle_hit_state",
		"hud_obstacle_frame_cache",
		"hud_bumper_dwell_state",
		"impact_effects",
		"weather_event_state",
		"runtime_perk_state",
		"actor_animation_state",
		"battle_feedback_state",
	],
	"draw_runtime": [
		# Every module consulted by the first visible frame must already exist.
		# battle_scene_frame_controller.draw() is cache-peek-only; adding a new
		# draw consumer without adding it here intentionally leaves it absent.
		"online_match_runtime",
		"battle_scene_intro_frame_controller",
		"battle_scene_overlay_frame_controller",
		"stage_clear_result_screen",
		"defeat_chance_gems_continue_screen",
		"defeat_settlement_screen",
		"grip_style_selection_overlay",
		"junior_mika_tutorial_hint",
		"skill_orb_tooltip_tutorial_hint",
		"commando_firearm_tutorial_hint",
		"viper_jetpack_tutorial_hint",
		"viper_practice_mode",
		"active_item_use_tutorial_hint",
		"character_info_tutorial_hint",
		"guardian_spring_chosik_swap_overlay_host",
		"battle_scene_drawer",
		"battle_playfield_scene_drawer",
		"battle_draw_context",
		"stage_runtime_router",
		"stage1_actor_renderer",
		"stage1_pillar_scene_drawer",
		"stage2_actor_renderer",
		"stage2_pillar_background",
		"stage2_pillar_scene_drawer",
		"stage2_boss_skill_hud_renderer",
		"stage3_actor_renderer",
		"stage3_pillar_scene_drawer",
		"stage3_boss_skill_hud_renderer",
		"stage4_actor_renderer",
		"stage4_pillar_scene_drawer",
		"stage4_pillar_background",
		"stage4_ponk_skill_state",
		"stage4_ponk_boss_skill_hud_renderer",
		"stage4_ponk_gauge_hud_renderer",
		"stage5_pillar_scene_drawer",
		"stage5_hongryun_boss_skill_hud_renderer",
		"stage1_pillar_ui_renderer",
		"active_item_hud_renderer",
		"runtime_perk_icon_renderer",
		"runtime_perk_debug_picker",
		"ball_effects_renderer",
		"smasher_skill_feedback_renderer",
		"smasher_skill_orb_renderer",
		"skill_cutin_overlay_host",
		"lingpet_acquire_cutin_overlay_host",
		"lingpet_guardian_enhance_cutin_overlay_host",
		"scoreboard_renderer",
		"serve_wait_indicator_renderer",
		"ember_round_presentation",
		"battle_feedback_state",
		"battle_effects_update_controller",
		"impact_effects",
		"impact_effects_renderer",
	],
}


func get_module_group(group_name: String) -> Array:
	return get_effective_module_group(group_name)


static func get_effective_module_group(group_name: String) -> Array:
	var keys: Array = MODULE_GROUPS.get(group_name, []).duplicate()
	# The early script queue and object construction must share this decision.
	# Reversing only object creation leaves the new cold scripts precompiled.
	if group_name == "battle_startup" and OS.get_environment(INPUT_ENTRY_REVERSE_FIXTURE_ENV) != "1":
		keys.append_array(INPUT_ENTRY_MODULE_KEYS)
	return keys


static func get_selected_character_runtime_module_keys(character_type: String) -> Array[String]:
	var keys: Array[String] = [
		"monkey_blessing_delivery_state",
		"commando_reload_delivery_state",
		"hud_orb_dent_presentation",
		"currency_gain_rise_state",
	]
	match character_type:
		"smasher":
			keys.append_array([
				"smasher_input_reader",
				"smasher_power_smash_state",
				"skill_cutin_overlay_host",
				"lingpet_acquire_cutin_overlay_host",
				"smasher_drive_input_state",
				"smasher_combo_state",
				"smasher_skill_state",
				"smasher_skill_config",
				"smasher_plasma_state",
				"smasher_drive_bounce_state",
				"smasher_drive_counter_state",
				"smasher_drive_activation_controller",
				"smasher_power_smash_activation_controller",
				"smasher_power_smash_motion_controller",
				"smasher_magnum_grip_state",
				"smasher_recovery_state",
				"smasher_cleanse_state",
				"smasher_warp_gate_state",
				"smasher_wheel_state",
				"smasher_overdrive_state",
				"smasher_void_phantom_state",
				"smasher_nimbus_launch_fx_presentation",
				"smasher_nimbus_skill_runtime",
				"smasher_dash_spirit_state",
				"smasher_shield_kiting_state",
				"smasher_dash_state",
			])
		"soldier":
			keys.append_array([
				"commando_input_reader",
				"commando_skill_state",
				"commando_skill_config",
				"commando_firearm_runtime",
				"commando_supply_drop_state",
				"commando_weapon_controller",
				"commando_emergency_supply_state",
				"commando_aim_state",
			])
		"viper":
			keys.append_array([
				"viper_input_reader",
				"viper_skill_runtime",
				"skill_cutin_overlay_host",
				"viper_skill_state",
				"viper_skill_config",
				"viper_jetpack_state",
			])
		"blacksmith":
			keys.append_array([
				"blacksmith_input_reader",
				"blacksmith_player_controller",
				"blacksmith_thor_shield_state",
				"blacksmith_skill_state",
				"blacksmith_skill_config",
				"smasher_dash_state",
			])
	# 활주구슬 주머니 경고(2026-09-27): 모든 캐릭터 공통이지만 목록 끝에 붙인다. 공통 머리에 끼우면 형제 씰이 고정한
	# 캐릭터 모듈 번호(예: 06_skill_cutin_overlay_host 계측 라벨)가 밀린다(GRT-035). 프리웜 순서 의존은 없다.
	keys.append("hud_dash_pocket_alert_presentation")
	# 즉살(2026-10-05): 공이 보스를 뚫고 지나간 득점의 연출. 지맥진동(공용 비전초식) 바위로도 나므로 모든 캐릭터가 텍스처·재질·
	# 호스트를 부트에서 만든다(GRT-003/063). 활주구슬 경고 뒤에 붙여 형제 씰이 고정한 모듈 번호를 밀지 않는다(GRT-035).
	# 득점의 손맛 실험은 여전히 맨 끝이다.
	keys.append("instant_kill_state")
	# 벼리 화차(2026-10-06): 건설 HUD·청사진·화차·미사일 그림 부품(ArrayMesh)을 모듈과 함께 부트에서 굽는다(GRT-003).
	# 즉살 뒤에 붙여 형제 씰이 고정한 모듈 번호를 밀지 않는다(GRT-035). 득점의 손맛 실험은 여전히 맨 끝이다.
	if character_type == "blacksmith":
		keys.append("blacksmith_turret_state")
	# 득점의 손맛 실험(2026-09-29): 켜져 있을 때만 부트 7단계가 스위치 판정·글리프를 미리 만든다(GRT-003/063).
	# 꺼져 있으면(기본값) 확정 경로 스크립트 수·형제 씰의 모듈 번호가 그대로다.
	if ScoringFeelExperiment.is_any_enabled():
		keys.append("scoring_feel_runtime")
	return keys



const STAGE_RUNTIME_LOOKAHEAD_COMMON_MODULE_KEYS := [
	"weather_event_renderer",
	"active_item_runtime",
	"mythic_item_runtime",
	"runtime_perk_overlay_renderer",
	"character_info_overlay",
	"ball_renderer",
	"lingpet_egg_runtime",
	"lingpet_acquire_cutin_overlay_host",
	"lingpet_overflow_choice_overlay_host",
]


const STAGE_RUNTIME_LOOKAHEAD_MODULE_KEYS_BY_STAGE := {
	1: [
		"stage1_han_miryang_prologue_presentation",
		"stage1_pillar_background",
		"stage1_pillar_scene_drawer",
		"stage1_balloon_event",
		"stage1_pododaejang_boss_skill_hud_renderer",
		"stage1_dalji_boss_skill_hud_renderer",
		"stage1_gaksital_boss_skill_hud_renderer",
		"commando_firearm_selector_renderer",
		"stage1_actor_renderer",
	],
	2: [
		"stage2_pillar_background", "stage2_pillar_scene_drawer",
		"stage2_playfield_renderer", "stage2_boss_skill_hud_renderer",
		"stage2_monkey_banana_event",
	],
	3: [
		"stage3_pillar_background", "stage3_playfield_renderer",
		"stage3_boss_skill_hud_renderer",
	],
	4: [
		"stage4_pillar_background", "stage4_playfield_renderer",
		"stage4_actor_renderer", "stage4_ponk_gauge_hud_renderer",
		"stage4_bird_event", "stage4_brazier_monk_event", "stage4_moon_event",
		"stage4_ponk_skill_state", "stage4_ponk_boss_skill_hud_renderer",
	],
	5: [
		"stage5_hongryun_pillar_background", "stage5_hongryun_actor_renderer",
		"stage5_hongryun_pillar_scene_drawer",
		"stage5_hongryun_boss_skill_hud_renderer",
	],
	6: [
		"stage6_tetriser_pillar_background", "stage6_tetriser_actor_renderer",
		"stage6_tetriser_pillar_scene_drawer",
		"stage6_tetriser_boss_skill_hud_renderer",
	],
	7: [
		"stage7_akamu_pillar_background", "stage7_akamu_actor_renderer",
		"stage7_akamu_pillar_scene_drawer", "stage7_akamu_boss_skill_hud_renderer",
	],
	8: [
		"stage8_minotaur_pillar_background", "stage8_minotaur_actor_renderer",
		"stage8_minotaur_pillar_scene_drawer", "stage8_minotaur_boss_skill_hud_renderer",
	],
}

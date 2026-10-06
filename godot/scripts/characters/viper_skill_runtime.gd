extends RefCounted

const M7Cost := preload("res://scripts/characters/viper_frame_cost_policy.gd")

const TimerGaugeStack := preload("res://scripts/hud/horizontal_timer_gauge_stack.gd")
const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const ImpactShockwaveTextureCache := preload("res://scripts/effects/impact_shockwave_texture_cache.gd")
const ChaosSpearFxHost := preload("res://scripts/characters/viper_chaos_spear_fx_host.gd")
const EmpStrikeFxHost := preload("res://scripts/characters/viper_emp_strike_fx_host.gd")
const ViperSkillAudioRouter := preload("res://scripts/characters/viper_skill_audio_router.gd")
const ViperSkillActivationRuntime := preload("res://scripts/characters/viper_skill_activation_runtime.gd")
const RuntimePerkActivationNotifier := preload(
	"res://scripts/characters/runtime_perk_activation_notifier.gd"
)
const ViperSkillBladeEffectRenderer := preload("res://scripts/characters/viper_skill_blade_effect_renderer.gd")
const BladeFanTextureCache := preload("res://scripts/characters/viper_blade_fan_texture_cache.gd")
const ViperSkillBladeBallMotionRuntime := preload("res://scripts/characters/viper_skill_blade_ball_motion_runtime.gd")
const ViperSkillBladeMotionRuntime := preload("res://scripts/characters/viper_skill_blade_motion_runtime.gd")
const BallSpeedPolicy := preload("res://scripts/ball/ball_speed_policy.gd")
const BallWallBankShotLane := preload("res://scripts/ball/ball_wall_bank_shot_lane.gd")
const ViperSkillBladeWindowRuntime := preload("res://scripts/characters/viper_skill_blade_window_runtime.gd")
const ViperSkillChaosSpearEffectRenderer := preload("res://scripts/characters/viper_skill_chaos_spear_effect_renderer.gd")
const ViperSkillChaosSpearBallMotionRuntime := preload("res://scripts/characters/viper_skill_chaos_spear_ball_motion_runtime.gd")
const ViperSkillChaosSpearRuntime := preload("res://scripts/characters/viper_skill_chaos_spear_runtime.gd")
const ViperChaosBlackholeOverlapRegistry := preload("res://scripts/characters/viper_chaos_blackhole_overlap_registry.gd")
const ViperSkillCommandTracker := preload("res://scripts/characters/viper_skill_command_tracker.gd")
const ViperSkillContextBuilder := preload("res://scripts/characters/viper_skill_context_builder.gd")
const ViperSkillContactRuntime := preload("res://scripts/characters/viper_skill_contact_runtime.gd")
const ViperSkillCoreFlipRuntime := preload("res://scripts/characters/viper_skill_core_flip_runtime.gd")
const ViperSkillDrawRuntime := preload("res://scripts/characters/viper_skill_draw_runtime.gd")
const ViperSkillDualGlitchCloneRuntime := preload("res://scripts/characters/viper_skill_dual_glitch_clone_runtime.gd")
const ViperSkillDualGlitchEffectRenderer := preload("res://scripts/characters/viper_skill_dual_glitch_effect_renderer.gd")
const ViperSkillEmpStrikeBallMotionRuntime := preload("res://scripts/characters/viper_skill_emp_strike_ball_motion_runtime.gd")
const ViperSkillEmpStrikeRuntime := preload("res://scripts/characters/viper_skill_emp_strike_runtime.gd")
const ViperSkillFloatingTextRenderer := preload("res://scripts/characters/viper_skill_floating_text_renderer.gd")
const ViperSkillFxHostController := preload("res://scripts/characters/viper_skill_fx_host_controller.gd")
const ViperSkillIgnitionAuraRuntime := preload("res://scripts/characters/viper_skill_ignition_aura_runtime.gd")
const ViperSkillMarshalKickRuntime := preload("res://scripts/characters/viper_skill_marshal_kick_runtime.gd")
const ViperSkillMarshalWindowRuntime := preload("res://scripts/characters/viper_skill_marshal_window_runtime.gd")
const ViperSkillNerveCloneRuntime := preload("res://scripts/characters/viper_skill_nerve_clone_runtime.gd")
const ViperSkillNerveStrikeRuntime := preload("res://scripts/characters/viper_skill_nerve_strike_runtime.gd")
const ViperSkillKickEffectRenderer := preload("res://scripts/characters/viper_skill_kick_effect_renderer.gd")
const ViperMarshalRopeFxRecipe := preload("res://scripts/characters/viper_marshal_rope_fx_recipe.gd")
const ViperSkillParticleDrawer := preload("res://scripts/characters/viper_skill_particle_drawer.gd")
const ViperSkillResetRuntime := preload("res://scripts/characters/viper_skill_reset_runtime.gd")
const ViperSkillRuntimeActionRouter := preload("res://scripts/characters/viper_skill_runtime_action_router.gd")
const ViperSkillShadowEffectRenderer := preload("res://scripts/characters/viper_skill_shadow_effect_renderer.gd")
const ViperSkillShadowStepBallMotionRuntime := preload("res://scripts/characters/viper_skill_shadow_step_ball_motion_runtime.gd")
const ViperSkillShadowStepRuntime := preload("res://scripts/characters/viper_skill_shadow_step_runtime.gd")
const ViperSkillSnapshotBuilder := preload("res://scripts/characters/viper_skill_snapshot_builder.gd")
const ViperSkillScaling := preload("res://scripts/characters/viper_skill_scaling.gd")
const ViperSkillTimerGaugeRenderer := preload("res://scripts/characters/viper_skill_timer_gauge_renderer.gd")
const ViperSkillTransientEffectRuntime := preload("res://scripts/characters/viper_skill_transient_effect_runtime.gd")
const ViperSkillVisibilityQuery := preload("res://scripts/characters/viper_skill_visibility_query.gd")
const ViperSkillWallLeapRuntime := preload("res://scripts/characters/viper_skill_wall_leap_runtime.gd")
const ViperSkillRicochetSlashRuntime := preload("res://scripts/characters/viper_skill_ricochet_slash_runtime.gd")
const ViperSkillGeometry := preload("res://scripts/characters/viper_skill_geometry.gd")
const ViperPhantomKickCutinState := preload("res://scripts/characters/viper_phantom_kick_cutin_state.gd")
const RuntimePerkModalTimeShift := preload("res://scripts/core/runtime_perk_modal_time_shift.gd")
const RuntimePerkProgression := preload("res://scripts/characters/runtime_perk_progression.gd")
const CMD_BUFFER_MODAL_TIME_KEYS: Array[String] = ["time"]
const CHAOS_FX_DISK_HEIGHT := 220.0
const SHADOW_STEP := "shadow_step"; const MARSHAL_KICK := "marshal_kick"; const PHANTOM_KICK := "phantom_kick"; const DOUBLE_MARSHAL_KICK := "double_marshal_kick"
const BLADE_RUSH := "blade_rush"; const DARK_BLADE := "dark_blade"; const NERVE_STRIKE := "nerve_strike"; const CHAOS_SPEAR := "chaos_spear"; const CORE_FLIP := "core_flip"
const DIVE_STRIKE := "dive_strike"; const DUAL_GLITCH := "dual_glitch"; const IGNITION_AURA := "ignition_aura"
const WALL_LEAP_RAID := "wall_leap_raid"
const SHADOW_STEP_DASH_GRACE_FRAMES := 36.0; const SHADOW_STEP_READY_FRAMES := 60.0
const ShadowDashDistance := preload("res://scripts/characters/smasher_dash_active_motion_resolver.gd")
# Default 15-frame dash integral: 28 + 26 + ... + 2 + 0 = 210.
const SHADOW_STEP_LOCKON_MAX_DISTANCE := 210.0
const MARSHAL_KICK_READY_FRAMES := 90.0; const MARSHAL_KICK_JUMP_FRAMES := 24.72; const MARSHAL_KICK_CLING_FRAMES := 15.0; const MARSHAL_KICK_CHARGE_FRAMES := 23.4
const MARSHAL_KICK_RECLIMB_FRAMES := 10.8; const MARSHAL_KICK_RETURN_FRAMES := 21.0; const MARSHAL_KICK_HIT_RADIUS := 90.0; const MARSHAL_KICK_RECLIMB_THRESHOLD := 120.0
const MARSHAL_KICK_WALL_INSET := 15.0; const MARSHAL_KICK_SPEED_MULT := 2.2; const MARSHAL_KICK_MIN_SPEED := 11.0
const MARSHAL_KICK_DOUBLE_SPEED_MULT := 2.8; const MARSHAL_KICK_DOUBLE_MIN_SPEED := 14.0; const MARSHAL_KICK_DOUBLE_FAST_MULT := 1.3; const MARSHAL_KICK_SHADOW_CHAIN_PREP_MULT := 0.8; const MARSHAL_KICK_PHANTOM_CHAIN_PREP_MULT := 0.8
const MARSHAL_KICK_PHANTOM_DELAY_FRAMES := 12.0; const MARSHAL_KICK_DMK_FREEZE_FRAMES := 99.0; const MARSHAL_KICK_DMK_TEXT_FRAMES := 80.0  # 99f = 1.65s wall-brace freeze, matches Smasher power-smash cut-in length (POWER_SMASH_FREEZE_DURATION); the phantom-kick cut-in is synced to this freeze (dmk_freeze_frames/60).
const MARSHAL_KICK_CURVE_FRAMES := 50.0; const MARSHAL_DOUBLE_HIT_CURVE_FRAMES_MULT := 2.5; const MARSHAL_KICK_CURVE_FORCE := 2.0; const MARSHAL_KICK_IMPACT_OBJECT_RADIUS := 150.0; const MARSHAL_KICK_TRAIL_MAX := 60
const CHAOS_CMD_WINDOW_MSEC := 600; const CHAOS_CMD_BUFFER_MAX := 6; const CHAOS_STARTUP_FRAMES := 45.0; const CHAOS_TRAVEL_FRAMES := 16.8; const CHAOS_IMPACT_FRAMES := 21.6
const CHAOS_BLACKHOLE_FRAMES := 180.0; const CHAOS_FADE_FRAMES := 25.2; const CHAOS_PULL_RADIUS := 175.0; const CHAOS_INGRESS_FRAMES := 31.2; const CHAOS_VISUAL_LENGTH := 78.0
const CHAOS_GOLD_TICK_FRAMES := 6.0; const CHAOS_GOLD_PER_TICK := 1; const CHAOS_OBJECT_GOLD := 5
const SHADOW_STEP_HOLOGRAM_FRAMES := 30.0; const SHADOW_STEP_WAVE_SPEED := 25.0; const SHADOW_STEP_WAVE_TRAIL_MAX := 12
const SHADOW_STEP_WAVE_COLLISION_SIZE := Vector2(110.0, 90.0); const SHADOW_STEP_WAVE_GRADIENT_SIZE := Vector2(280.0, 220.0)
const SHADOW_STEP_HIT_SPEED_MIN := 1.48; const SHADOW_STEP_HIT_SPEED_MAX := 1.96; const SHADOW_STEP_HIT_CURVE_MIN := 10.0; const SHADOW_STEP_HIT_CURVE_MAX := 50.0
const SHADOW_STEP_HIT_FORCE_MIN := 0.4; const SHADOW_STEP_HIT_FORCE_MAX := 2.0; const SHADOW_STEP_MIN_HIT_SPEED := 10.0; const SHADOW_STEP_KICK_READY_FRAMES := 300.0
const SHADOW_STEP_PHANTOM_FRAMES := 18.0; const SHADOW_STEP_MARSHAL_DELAY_FRAMES := 18.0; const SHADOW_STEP_PADDLE_HIT_PADDING := 40.0
const SHADOW_STEP_PADDLE_HIT_SOURCE := "paddle"; const SHADOW_STEP_PADDLE_HIT_WINDOW_MSEC := 5000; const SHADOW_STEP_ACTIVATION_VALID_AFTER_MSEC := -99999
const CORE_FLIP_MARSHAL_DELAY_FRAMES := 6.0; const SHADOW_STEP_HIT_GOLD := 16; const SHADOW_STEP_AIRBORNE_GOLD_MULT := 1.5
const SHADOW_STEP_STARBURST_FRAMES := 5; const SHADOW_STEP_STARBURST_FRAME_DURATION := 3.0
const BLADE_SPIN_FRAMES := 24.0; const BLADE_DECEL_FRAMES := 12.0; const BLADE_REST_FRAMES := 66.0; const BLADE_DARK_REST_FRAMES := 90.0
const BLADE_DARK_SPIN_MULT := 2.5; const BLADE_DARK_TIME_MULT := 1.5; const BLADE_NORMAL_SPIN_TURNS := 2.0; const BLADE_DARK_SPIN_TURNS := 3.0
const BLADE_PROJECTILE_SPEED := 12.0; const BLADE_BASE_WIDTH := 350.0; const BLADE_BASE_RANGE := 250.0; const BLADE_HITBOX_HEIGHT := 55.0; const BLADE_DARK_HITBOX_HEIGHT := 83.0
const BLADE_FADEOUT_FRAMES := 30.0; const BLADE_TRAIL_MAX := 20; const BLADE_FOLLOWUP_TRAIL_MAX := 16; const BLADE_FOLLOWUP_START_Y_OFFSET := -20.0
# DARK_BLADE_WINDOW_FRAMES: intentional divergence from the Python original (180f / 3s) —
# tightened to 60f (1s) for a continuous-combo chain feel (2026-06-11 design decision).
const BLADE_COMBO_DELAY_FRAMES := 30.0; const BLADE_DASH_RELEASE_DELAY_FRAMES := 18.0; const DARK_BLADE_WINDOW_FRAMES := 60.0; const DARK_BLADE_DEFAULT_BALL_SIZE := 28.6; const BLADE_HIT_GOLD := 30
# 피드백29-4 (2026-09-18): 혈영참 발동(회전·감속 준비)부터 검기 발사(phase 2 진입)까지 공의 진행을 50% 로 늦춘다. 속도 벡터는
# 그대로 두고 월담야습 잠입 감속과 같은 스텝 배율 채널(ball_motion_step_multiplier)만 쓰므로 발사 프레임에 곧바로 원상복구되고,
# 보스 예측(battle_update_boss_ai_context_builder)도 같은 배율을 읽는다.
const DARK_BLADE_WINDUP_BALL_MOTION_MULTIPLIER := 0.5
# 검기 타격 공속 배율 ×1.3(사용자 요청 2026-10-05 "검기가 공에 닿았을때 공속증가도 30%증가" → "혈영참도 같은비율로"):
# 월영참 2.1 → 2.73, 혈영참 2.4 → 3.12. 상한 40/50 은 그대로라, 들어온 공의 유효 속도가 월영참 40/2.73 ≈ 14.7,
# 혈영참 50/3.12 ≈ 16.0 이상이면 결과는 예전처럼 상한에서 멈춘다.
const AIR_BLADE_MAX_BALL_SPEED := 40.0; const DARK_BLADE_MAX_BALL_SPEED := 50.0; const AIR_BLADE_HIT_SPEED_MULT := 2.73; const DARK_BLADE_HIT_SPEED_MULT := 3.12
const AIR_BLADE_CURVE_FRAMES := 24.0; const AIR_BLADE_CURVE_FORCE := 4.0
# 월영참 휨 상승각 바닥(2026-09-21): 검기 타격은 입사각을 유지한 채 위로만 뒤집으므로 낮게 날아간 공을
# 바깥쪽으로 더 눕히면 수평선을 넘어 플레이어 쪽으로 내려온다. 패들 최소 반사각 아래로는 휘지 않는다.
const AIR_BLADE_CURVE_MIN_CLIMB_DEG := BallSpeedPolicy.MIN_BOUNCE_ANGLE_DEG
# 검기 벽 뱅크샷(사용자 요청 2026-09-22 "연환팽이와 동일한 메커니즘"): 월영참/혈영참 검기에 맞은 공은 위로 곧장 가지
# 않고 연환팽이 레인(BallWallBankShotLane)을 탄다 — 목표 벽까지 포물선, 첫 벽 반사 +30%, 보스 가드 시 타격 전 속도 복원.
# 발사 속도는 검기 타격 속도(blade_hit_velocity, 캡 40/50)를 벽 가속 배율로 나눈 값이라 벽을 맞은 뒤에야 검기 최고 속도가
# 된다. 목표 벽은 타격 속도의 가로 방향(없으면 가까운 벽), 벽 반사 상향비는 타격 높이(낮을수록 가파르게).
const BLADE_BANK_SHOT_LAUNCH_SPEED_DIVISOR := BallWallBankShotLane.WALL_REBOUND_SPEED_MULT
const BLADE_BANK_SHOT_UPWARD_RATIO_MIN := BallWallBankShotLane.WALL_REBOUND_UPWARD_RATIO_MIN
const BLADE_BANK_SHOT_UPWARD_RATIO_MAX := BallWallBankShotLane.WALL_REBOUND_UPWARD_RATIO_MAX
# 굴곡 강도 = 검기 폭 안에서의 타격 위치(사용자 요청 2026-09-22): 중앙 ±30% 는 기존처럼 직선으로 나가고, 그 밖은
# 가장자리로 갈수록 연환팽이 커브가 세진다(경계 바로 밖도 눈에 보이게 최소 강도 0.25 부터). 벽 가속 배율도 같은
# 강도로 lerp 해 "발사 속도 × 벽 배율 = 검기 타격 속도" 를 모든 강도에서 유지한다.
const BLADE_BANK_SHOT_CENTER_DEADZONE := 0.30
# 실플레이 2026-09-22: 가장자리 끝도 예전보다 덜 휘었다 → 최대 굴곡이 폭 100% 지점(공 중심이 부채 끝선과 정확히
# 일치)에서만 나와 실전에서 도달하지 않았다. 폭 72% 부터는 연환팽이 전부 강도로 평탄화하고 최소 강도도 올린다.
const BLADE_BANK_SHOT_FULL_CURVE_EDGE := 0.72
const BLADE_BANK_SHOT_MIN_CURVE_STRENGTH := 0.38
const AIR_BLADE_HIT_SHAKE_AMOUNT := 0.15; const DARK_BLADE_HIT_SHAKE_AMOUNT := 0.20; const AIR_BLADE_HIT_SHAKE_INTENSITY := 4.8; const DARK_BLADE_HIT_SHAKE_INTENSITY := 6.0
const AIR_BLADE_HIT_PULSE_KIND := "viper_blade"; const DARK_BLADE_HIT_PULSE_KIND := "viper_dark_blade"; const AIR_BLADE_HIT_PULSE_INTENSITY := 0.86; const DARK_BLADE_HIT_PULSE_INTENSITY := 1.0
const AIR_BLADE_FALLBACK_HIT_COLOR := Color(1.0, 0.38, 1.0, 1.0); const DARK_BLADE_FALLBACK_HIT_COLOR := Color(1.0, 0.16, 0.24, 1.0)
const AIR_BLADE_FALLBACK_PARTICLE_INTENSITY := 1.25; const DARK_BLADE_FALLBACK_PARTICLE_INTENSITY := 1.6; const AIR_BLADE_FALLBACK_EXPLOSION_SCALE := 0.82; const DARK_BLADE_FALLBACK_EXPLOSION_SCALE := 1.05
const AIR_BLADE_FALLBACK_EXPLOSION_INTENSITY := 0.95; const DARK_BLADE_FALLBACK_EXPLOSION_INTENSITY := 1.15; const BLADE_HIT_PLAYER_COLLISION_COOLDOWN := 6.0
const BLADE_AMP_FOLLOWUP_WIDTH_SCALE := 0.72; const BLADE_AMP_FOLLOWUP_RANGE_SCALE := 0.88; const BLADE_AMP_FOLLOWUP_HIT_SPEED_SCALE := 0.55; const BLADE_AMP_FOLLOWUP_MIN_WIDTH := 80.0
const BLADE_DUAL_GLITCH_REPLICA_MIN_SCALE := 0.1; const BLADE_DUAL_GLITCH_REPLICA_HIT_SPEED_SCALE := 1.0; const BLADE_PREP_FALL_SPEED := 3.0; const BLADE_AIRBORNE_MOVE_BONUS_MAX := 2.15; const BLADE_JETPACK_MAX_HEIGHT := 200.0
# Dark Blade post-fire (phase 2) lateral steering is reduced 50%: the airborne jump
# (BLADE_DARK_JUMP_PEAK 320 > jetpack max 200) stacks the airborne bonus (x3.15) with the
# dark x3.0 multiplier, which made left/right movement read ~9x base right after the slash fires.
const BLADE_DARK_POST_FIRE_LATERAL_SCALE := 0.5
const DEBUG_EMP := false
const DIVE_HOLD_REQUIRED_MSEC := 300; const DIVE_PREP_FRAMES := 24.0; const DIVE_SPEED := 15.0; const DIVE_GAUGE_COST := 250.0; const DIVE_JETPACK_MAX_HEIGHT := 200.0
const DIVE_SHOCKWAVE_HEIGHT := 120.0; const DIVE_SHOCKWAVE_FRAMES := 60.0; const DIVE_SHOCKWAVE_START_RADIUS := 34.0; const DIVE_SHOCKWAVE_BASE_MAX_RADIUS := 300.0; const DIVE_SHOCKWAVE_RING_HALF_THICKNESS := 24.0
const DIVE_SLIP_DURATION_MIN := 54.0; const DIVE_SLIP_DURATION_MAX := 90.0; const DIVE_SLIP_SPEED := 4.0; const DIVE_PARTICLE_LIMIT := 150; const DIVE_CHARGE_PARTICLE_LIMIT := 80
const DIVE_PLAYER_COLLISION_COOLDOWN := 6.0; const DIVE_HIT_TEXT_FRAMES := 50.0; const DIVE_HIT_TEXT_FLOAT_Y := 36.0
const DUAL_GLITCH_CMD_WINDOW_MSEC := 1200; const DUAL_GLITCH_MAX_KEY_GAP_MSEC := 260; const DUAL_GLITCH_STARTUP_FRAMES := 48.0; const DUAL_GLITCH_SPAWN_FRAMES := 22.8; const DUAL_GLITCH_ACTIVE_FRAMES := 900.0
const DUAL_GLITCH_FADE_FRAMES := 18.0; const DUAL_GLITCH_EVAPORATION_FRAMES := 13.2; const DUAL_GLITCH_OFFSET_PADDING := -15.0; const DUAL_GLITCH_ALPHA := 0.63; const DUAL_GLITCH_WIGGLE_AMPLITUDE := 3.0
const DUAL_GLITCH_DIVE_STAGGER_FRAMES := 12.0; const DUAL_GLITCH_DIVE_TELEGRAPH_FRAMES := 6.0; const DUAL_GLITCH_TIMER_BAR_SIZE := TimerGaugeStack.TIMER_BAR_SIZE; const DUAL_GLITCH_TIMER_BAR_MARGIN := TimerGaugeStack.TIMER_BAR_MARGIN
const DUAL_GLITCH_TIMER_STACK_SPACING := TimerGaugeStack.TIMER_STACK_SPACING; const DUAL_GLITCH_TIMER_STACK_KEY := "dual_glitch"
const IGNITION_HOLD_REQUIRED_MSEC := 500; const IGNITION_DURATION_FRAMES := 1500.0; const IGNITION_GAUGE_COST := 230.0; const IGNITION_PARTICLE_LIMIT := 180; const IGNITION_CHARGE_PARTICLE_LIMIT := 80
const IGNITION_EMBER_LIMIT := 54; const IGNITION_EMBER_INTERVAL_FRAMES := 8.4; const IGNITION_TIMER_BAR_SIZE := TimerGaugeStack.TIMER_BAR_SIZE; const IGNITION_TIMER_BAR_MARGIN := TimerGaugeStack.TIMER_BAR_MARGIN
const IGNITION_TIMER_STACK_SPACING := TimerGaugeStack.TIMER_STACK_SPACING; const IGNITION_TIMER_STACK_KEY := "ignition_aura"; const IGNITION_AURA_EFFECT_SHEET_PATH := "res://assets/sprites/effects/viper_ignition_aura_effect_sheet.png"
const IGNITION_AURA_EFFECT_SHEET_COLS := 4; const IGNITION_AURA_EFFECT_SHEET_ROWS := 4; const IGNITION_AURA_EFFECT_FRAME_INTERVAL_MSEC := 70
const BLADE_COMBO_POP_MIN_OFFSET := -40.0; const BLADE_COMBO_POP_EXTRA := 80.0; const DARK_BLADE_AUTO_FIRE_START_FRAMES := 48.0; const DARK_BLADE_AUTO_FIRE_END_FRAMES := 84.0; const DARK_BLADE_AUTO_FIRE_NEAR_Y := 150.0
const BLADE_AIR_RISE_FRAMES := 18.0; const BLADE_DARK_RISE_FRAMES := 27.0; const BLADE_AIR_JUMP_PEAK := 80.0; const BLADE_DARK_JUMP_PEAK := 320.0
# Moon Shadow Slash follow-up windows after the projectile fires (W press time): Moon Shadow Slash W+0.6.
# Sequential chain (2026-06-26): when BOTH Venom Edge + Dark Blade are equipped,
# Moon Shadow Slash W resolves to Dark Blade across the whole window; Venom Edge is reached
# from Dark Blade's own phase-2 follow-up window after the combo delay.
# Window ownership is resolved in ViperSkillBladeMotionRuntime.try_phase2_followup_activation.
const NERVE_STRIKE_WINDOW_START_FRAMES := 66.0; const NERVE_STRIKE_WINDOW_END_FRAMES := 102.0; const NERVE_STRIKE_DARK_BLADE_SPLIT_FRAMES := 84.0
const NERVE_STRIKE_DASH_FRAMES := 30.0; const NERVE_STRIKE_SLASH_HIT_FRAMES := 138.0; const NERVE_STRIKE_SLASH_MISS_FRAMES := 18.0; const NERVE_STRIKE_RETURN_HIT_FRAMES := 15.0; const NERVE_STRIKE_RETURN_MISS_FRAMES := 9.0
const NERVE_STRIKE_HIT_RADIUS := 120.0; const NERVE_STRIKE_CONFUSION_FRAMES := 150.0; const NERVE_STRIKE_HIT_GOLD := 60; const NERVE_STRIKE_MISS_TEXT_FRAMES := 60.0; const NERVE_STRIKE_MISS_TEXT_FLOAT_Y := 34.0
const NERVE_STRIKE_SLASH_TRIGGER_RATIO := 0.45
# Keep dash behind the boss body; the strike sheet owns the high eye-slash read.
const NERVE_STRIKE_TARGET_Y_OFFSET := 0.0; const NERVE_STRIKE_TRACKING_END_RATIO := 0.80; const NERVE_STRIKE_TRACKING_STRENGTH := 0.12; const NERVE_STRIKE_SLASH_VFX_FRAMES := 30.0
const DUAL_GLITCH_NERVE_STAGGER_FRAMES := 12.0; const DUAL_GLITCH_NERVE_TRAVEL_FRAMES := 13.2; const DUAL_GLITCH_NERVE_SLASH_FRAMES := 12.0
static var FOUR_POISONS_PREP_REDUCTION_PCT_BY_LEVEL: Array = _build_four_poisons_legacy_lane("prep_reduction_pct"); static var FOUR_POISONS_PREP_REDUCTION_PCT_PER_EXTRA_LEVEL: int = _four_poisons_legacy_step("prep_reduction_pct"); static var FOUR_POISONS_PREP_REDUCTION_PCT_CAP: int = _four_poisons_legacy_cap("prep_reduction_pct")
static var FOUR_POISONS_EMP_SLEEP_PCT_BY_LEVEL: Array = _build_four_poisons_legacy_lane("sleep_pct"); static var FOUR_POISONS_EMP_SLEEP_PCT_PER_EXTRA_LEVEL: int = _four_poisons_legacy_step("sleep_pct"); static var FOUR_POISONS_EMP_SLEEP_PCT_CAP: int = _four_poisons_legacy_cap("sleep_pct")
static var FOUR_POISONS_COOLDOWN_REDUCTION_PCT_BY_LEVEL: Array = _build_four_poisons_legacy_lane("cooldown_reduction_pct"); static var FOUR_POISONS_COOLDOWN_REDUCTION_PCT_PER_EXTRA_LEVEL: int = _four_poisons_legacy_step("cooldown_reduction_pct"); static var FOUR_POISONS_COOLDOWN_REDUCTION_PCT_CAP: int = _four_poisons_legacy_cap("cooldown_reduction_pct")
static var FOUR_POISONS_VENOM_CONFUSION_PCT_BY_LEVEL: Array = _build_four_poisons_legacy_lane("confusion_pct"); static var FOUR_POISONS_VENOM_CONFUSION_PCT_PER_EXTRA_LEVEL: int = _four_poisons_legacy_step("confusion_pct"); static var FOUR_POISONS_VENOM_CONFUSION_PCT_CAP: int = _four_poisons_legacy_cap("confusion_pct")
static var FOUR_POISONS_DUAL_GLITCH_DURATION_PCT_BY_LEVEL: Array = _build_four_poisons_legacy_lane("dual_duration_pct"); static var FOUR_POISONS_DUAL_GLITCH_DURATION_PCT_PER_EXTRA_LEVEL: int = _four_poisons_legacy_step("dual_duration_pct"); static var FOUR_POISONS_DUAL_GLITCH_DURATION_PCT_CAP: int = _four_poisons_legacy_cap("dual_duration_pct")
static var FOUR_POISONS_DUAL_GLITCH_CLONE_HP_BY_LEVEL: Array = _build_four_poisons_legacy_clone_hp_lane(); static var FOUR_POISONS_DUAL_GLITCH_CLONE_HP_CAP: int = RuntimePerkProgression.get_int_value("four_poisons", "clone_hp", 10000)
const CORE_FLIP_READY_WINDOW_MSEC := 700; const CORE_FLIP_DASH_SUCCESS_WINDOW_MSEC := 400; const CORE_FLIP_DASH_START_UNSET_MSEC := -100000; const CORE_FLIP_DASH_START_VALID_AFTER_MSEC := -99999
const CORE_FLIP_INPUT_FRAME_UNSET := -999999; const CORE_FLIP_INPUT_FRAME_GAP := 4; const CORE_FLIP_INPUT_MAX_AGE_FRAMES := 16; const CORE_FLIP_DEFAULT_PADDLE_SIZE := Vector2(155.0, 50.0)
const CORE_FLIP_PHASE0_FRAMES := 24.0; const CORE_FLIP_PHASE1_FRAMES := 105.3; const CORE_FLIP_PHASE2_FRAMES := 23.4; const CORE_FLIP_PHASE3_FRAMES := 9.0
const CORE_FLIP_ZIGZAG_LEG_FRAMES := 28.08; const CORE_FLIP_ZIGZAG_CLING_FRAMES := 11.7; const CORE_FLIP_KICK_TRIGGER_Y := 200.0; const CORE_FLIP_APEX_OFFSET_Y := -30.0
const CORE_FLIP_HIT_RADIUS := 60.0; const CORE_FLIP_SPEED_MULT := 2.2; const CORE_FLIP_MIN_SPEED := 11.0; const CORE_FLIP_HIT_GOLD := 30
const CORE_FLIP_START_SHAKE_AMOUNT := 0.14; const CORE_FLIP_START_SHAKE_INTENSITY := 4.5; const CORE_FLIP_HIT_SHAKE_AMOUNT := 14.0 / 60.0; const CORE_FLIP_HIT_SHAKE_INTENSITY := 6.0
const CORE_FLIP_HIT_PULSE_INTENSITY := 0.92; const CORE_FLIP_HIT_PULSE_KIND := "viper_core_flip"; const CORE_FLIP_DARK_BLADE_HANDOFF_FRAMES := 30.0; const CORE_FLIP_MISS_TEXT_FRAMES := 50.0; const CORE_FLIP_MISS_TEXT_FLOAT_Y := 34.0
static var KICK_ENHANCE_KNOCKBACK_BALL_CHANCE_CAP: int = int(round(RuntimePerkProgression.get_value("kick_enhance", "furnace_knockback_chance", 10000) * 100.0)); static var KICK_ENHANCE_KNOCKBACK_BALL_FIXED_PCT: int = RuntimePerkProgression.get_int_value("kick_enhance", "guard_fire_knockback_pct", RuntimePerkProgression.get_milestone_level("kick_enhance", "guard_fire_knockback_pct", "starts"))
const PHANTOM_KICK_KNOCKBACK_DISTANCE := 18.0; const PHANTOM_KICK_KNOCKBACK_FRAMES := 36.0; const PHANTOM_KICK_KNOCKBACK_DECAY := 0.88
const KICK_GUARD_KNOCKBACK_FIRE_BASE := 22.0; const KICK_GUARD_KNOCKBACK_FRAMES := 18.0; const KICK_GUARD_KNOCKBACK_DECAY := 0.85; const KICK_GUARD_DISTANCE_MULTIPLIER := 1.56
const KICK_GUARD_BALL_SPEED_REDUCTION_PCT := 50
const VIPER_HOLOGRAM_ATTACK_LEFT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_attack_left_kick_p2p_v2_4x4_160.png"; const VIPER_HOLOGRAM_ATTACK_RIGHT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_attack_right_kick_p2p_v2_4x4_160.png"
const VIPER_HOLOGRAM_FRAME_SIZE := Vector2(160.0, 160.0); const VIPER_HOLOGRAM_BASE_VISUAL_SIZE := Vector2(160.0, 160.0); const VIPER_HOLOGRAM_ATTACK_GRID_COLS := 4; const VIPER_HOLOGRAM_ATTACK_FRAME_COUNT := 16
const VIPER_HOLOGRAM_BASE_PADDLE_WIDTH := 155.0; const VIPER_HOLOGRAM_FEET_OFFSET := 12.0
const SHADOW_HIT_SHAKE_AMOUNT_BASE := 0.09; const SHADOW_HIT_SHAKE_AMOUNT_CENTER_BONUS := 0.07; const SHADOW_HIT_SHAKE_INTENSITY_BASE := 3.2; const SHADOW_HIT_SHAKE_INTENSITY_CENTER_BONUS := 1.8
const SHADOW_HIT_PARTICLE_INTENSITY_BASE := 0.72; const SHADOW_HIT_PARTICLE_INTENSITY_CENTER_BONUS := 0.36; const SHADOW_HIT_ENERGY_SCALE_BASE := 0.48; const SHADOW_HIT_ENERGY_SCALE_CENTER_BONUS := 0.22
const SHADOW_HIT_ENERGY_INTENSITY_BASE := 0.62; const SHADOW_HIT_ENERGY_INTENSITY_CENTER_BONUS := 0.30
const MARSHAL_HIT_SHAKE_AMOUNT := 12.0 / 60.0; const MARSHAL_DOUBLE_HIT_SHAKE_AMOUNT := 20.0 / 60.0; const MARSHAL_HIT_SHAKE_INTENSITY := 5.0; const MARSHAL_DOUBLE_HIT_SHAKE_INTENSITY := 8.0
const MARSHAL_HIT_PARTICLE_INTENSITY := 0.86; const MARSHAL_DOUBLE_HIT_PARTICLE_INTENSITY := 1.30; const MARSHAL_HIT_ENERGY_SCALE := 0.58; const MARSHAL_DOUBLE_HIT_ENERGY_SCALE := 0.82
const MARSHAL_HIT_PULSE_KIND := "viper_marshal"; const MARSHAL_DOUBLE_HIT_PULSE_KIND := "viper_double_marshal"; const MARSHAL_HIT_ENERGY_INTENSITY := 0.72; const MARSHAL_DOUBLE_HIT_ENERGY_INTENSITY := 0.96
const MARSHAL_FALLBACK_HIT_COLOR := Color(0.72, 0.0, 1.0, 1.0); const MARSHAL_HIT_PLAYER_COLLISION_COOLDOWN := 6.0; const MARSHAL_HIT_GOLD := 30; const MARSHAL_DOUBLE_HIT_GOLD := 50
const MARSHAL_HIT_MOTION_PARTICLE_COUNT := 14; const MARSHAL_DOUBLE_HIT_MOTION_PARTICLE_COUNT := 22; const MARSHAL_HIT_MOTION_PARTICLE_SPREAD := 10.0
const MARSHAL_HIT_MOTION_PARTICLE_LIFE_MIN := 18.0; const MARSHAL_HIT_MOTION_PARTICLE_LIFE_MAX := 34.0; const MARSHAL_HIT_MOTION_PARTICLE_KIND := "impact"; const MARSHAL_HIT_MOTION_PARTICLE_CHANCE := 1.0
const CORE_FLIP_HIT_MOTION_PARTICLE_COUNT := 18; const CORE_FLIP_HIT_MOTION_PARTICLE_SPREAD := 12.0; const CORE_FLIP_HIT_MOTION_PARTICLE_LIFE_MIN := 20.0; const CORE_FLIP_HIT_MOTION_PARTICLE_LIFE_MAX := 38.0
const CORE_FLIP_HIT_MOTION_PARTICLE_KIND := "impact"; const CORE_FLIP_HIT_MOTION_PARTICLE_CHANCE := 1.0; const PHANTOM_HIT_PARTICLE_COUNT := 85; const PHANTOM_HIT_PARTICLE_MAX_COUNT := 90; const VIPER_HIT_PARTICLE_GLOW_SIZE_THRESHOLD := 3.2
var previous_down_pressed := false; var previous_left_pressed := false; var previous_up_pressed := false; var previous_right_pressed := false
var input_sequence_frame := 0; var core_flip_left_press_frame := CORE_FLIP_INPUT_FRAME_UNSET; var core_flip_right_press_frame := CORE_FLIP_INPUT_FRAME_UNSET
var previous_dash_active := false; var previous_dash_recovering := false
var audio_router: Object = ViperSkillAudioRouter.new(); var blade_effect_renderer: Object = ViperSkillBladeEffectRenderer.new(); var chaos_spear_effect_renderer: Object = ViperSkillChaosSpearEffectRenderer.new(); var command_tracker: Object = ViperSkillCommandTracker.new()
var context_builder: Object = ViperSkillContextBuilder.new(); var dual_glitch_effect_renderer: Object = ViperSkillDualGlitchEffectRenderer.new(); var floating_text_renderer: Object = ViperSkillFloatingTextRenderer.new()
var fx_host_controller: Object = ViperSkillFxHostController.new(); var kick_effect_renderer: Object = ViperSkillKickEffectRenderer.new(); var particle_drawer: Object = ViperSkillParticleDrawer.new()
var runtime_action_router: Object = ViperSkillRuntimeActionRouter.new(); var shadow_effect_renderer: Object = ViperSkillShadowEffectRenderer.new(); var snapshot_builder: Object = ViperSkillSnapshotBuilder.new()
var skill_scaling: Object = ViperSkillScaling.new(); var timer_gauge_renderer: Object = ViperSkillTimerGaugeRenderer.new(); var visibility_query: Object = ViperSkillVisibilityQuery.new()
var cutin_state: Object = ViperPhantomKickCutinState.new()
var wall_leap_state: Object = ViperSkillWallLeapRuntime.new()
var ricochet_slash_state: Object = ViperSkillRicochetSlashRuntime.new()
var dash_origin_pos := Vector2.ZERO; var dash_origin_valid := false; var dash_grace_frames := 0.0
var shadow_lockon_active := false
var shadow_lockon_radius := 0.0
var shadow_lockon_in_range := false
var shadow_lockon_ball_pos := Vector2.ZERO
var shadow_lockon_target_x := 0.0
var shadow_lockon_max_distance := SHADOW_STEP_LOCKON_MAX_DISTANCE
var shadow_step_homing := false
var shadow_windup_frames := 0.0
# 이번 발동의 전개 길이(초식 소켓 강화 섬영계가 준비 동작을 줄인다). 발동 때마다 다시 정한다.
var shadow_windup_total_frames: float = ViperSkillGeometry.SHADOW_STEP_WINDUP_FRAMES
var shadow_windup_origin := Vector2.ZERO
var shadow_windup_target := Vector2.ZERO
var shadow_homing_radius := 0.0
var shadow_kick_angle := 0.0
var shadow_step_ready_frames := 0.0; var shadow_step_activation_msec := -100000
var shadow_hologram_active := false; var shadow_hologram_frames := 0.0; var shadow_hologram_origin := Vector2.ZERO; var shadow_hologram_target := Vector2.ZERO
var shadow_hologram_kick_dir := 1; var shadow_hologram_kick_hit := false; var shadow_hologram_dest_shock_spawned := false; var shadow_paddle_size := Vector2(155.0, 50.0)
var shadow_wave_active := false; var shadow_wave_pos := Vector2.ZERO; var shadow_wave_target_x := 0.0; var shadow_wave_dir := 1; var shadow_wave_hit_ball := false
var shadow_wave_trail: Array = []; var shadow_kick_ready := false; var shadow_kick_ready_frames := 0.0
var shadow_hit_consumed := false; var shadow_was_airborne := false; var shadow_marshal_delay_frames := 0.0; var shadow_marshal_delay_from_shadow_step := false; var shadow_marshal_delay_from_core_flip := false
var shadow_curve_active := false; var shadow_curve_timer := 0.0; var shadow_curve_total := 0.0; var shadow_curve_force := 0.0; var shadow_curve_dir := 1; var shadow_curve_min_climb_ratio := 0.0
var shadow_starburst_active := false; var shadow_starburst_pos := Vector2.ZERO; var shadow_starburst_frame := 0; var shadow_starburst_timer := 0.0; var shadow_starburst_is_double := false
var phantom_strike_active := false; var phantom_strike_frames := 0.0; var phantom_strike_curve_dir := 1
var blade_motion_active := false; var blade_motion_phase := 0; var blade_motion_frames := 0.0; var blade_motion_total_frames := 0.0; var blade_spin_angle := 0.0; var blade_dark_mode := false
var blade_motion_start_pos := Vector2.ZERO; var blade_motion_pos := Vector2.ZERO; var blade_phase2_base_y := 0.0; var blade_paddle_size := Vector2(155.0, 50.0)
var blade_projectile_active := false; var blade_projectile_pos := Vector2.ZERO; var blade_projectile_start_y := 0.0; var blade_projectile_target_y := 0.0
var blade_projectile_width := BLADE_BASE_WIDTH; var blade_projectile_hit_ball := false; var blade_projectile_trail: Array = []
var blade_projectile_fadeout := false; var blade_projectile_fadeout_frames := 0.0; var blade_air_combo_window := false; var blade_air_fire_frames := 0.0
var blade_dark_combo_window := false; var blade_dark_fire_frames := 0.0; var blade_hit_speed_cap_active := 0.0
# 피드백28 B1(2026-09-17): 검기탄이 끌고 간 공을 보스가 가드하면 되돌아오는 공 속도를 한 번 −40%. 방출 시 무장, 보스 타격
# 1회에 소비, 플레이어 타격·라운드 리셋에 해제. 혈영참(2026-09-19)도 검기가 공을 때리는 순간 같은 플래그를 무장한다
# (viper_skill_blade_motion_runtime.apply_hit, dark_mode 만).
var blade_carry_guard_slow_pending := false
# 소비 뒤 다음 플레이어 타격까지 유효속도 캡도 0.6배(보스 반사가 임팩트 부스트로 캡에 붙는 경우까지 −40%).
var blade_guard_return_slow_active := false
# 월영참/혈영참 관통(사용자 결정 2026-09-20 "두 초식은 상대가 가드를 너무 쉽게 한다"): 검기에 맞아 날아간 공은 보스 쪽 HUD
# 장애물(스킬카드·활주구슬·카드 캡)을 관통한다. 검기 타격(apply_hit, air/dark 공통)에 무장, 패들 접촉(플레이어/보스)·
# 라운드 리셋에 해제. 검기탄(ricochet)은 대상이 아니다. 공 경로 소비=ball_motion_event_processor → collision_detector.
var blade_hud_pierce_armed := false
# 월영참/혈영참 검기 벽 뱅크샷 레인(연환팽이와 공유하는 BallWallBankShotLane). 공 경로는 BANK_SHOT_OWNER_DEP_KEYS 로
# 이 런타임을 조회하므로 아래 위임 메서드 이름은 달지 비전 상태와 같아야 한다.
var blade_wall_bank_shot: RefCounted = BallWallBankShotLane.new()
var dark_blade_window := false; var dark_blade_window_frames := 0.0; var blade_spin_sound_active := false; var blade_spin_audio: Object = null; var blade_followup_projectiles: Array = []
var nerve_strike_active := false; var nerve_strike_phase := 0; var nerve_strike_phase_frames := 0.0
var nerve_strike_start_pos := Vector2.ZERO; var nerve_strike_pos := Vector2.ZERO; var nerve_strike_dash_target_pos := Vector2.ZERO
var nerve_strike_return_start_pos := Vector2.ZERO; var nerve_strike_return_target_pos := Vector2.ZERO; var nerve_strike_paddle_size := Vector2(155.0, 50.0); var nerve_strike_floor_y := 700.0
var nerve_strike_hit_confirmed := false; var nerve_strike_combo_used := false; var nerve_strike_freeze_active := false; var nerve_strike_slash_triggered := false
var nerve_strike_release_ball_hit_pending := false; var nerve_strike_release_ball_hit_paddle_x := 0.0; var nerve_strike_release_ball_hit_paddle_w := 155.0; var nerve_strike_release_ball_hit_pos := Vector2.ZERO
var nerve_strike_slash_vfx_frames := 0.0; var nerve_strike_slash_center := Vector2.ZERO; var nerve_strike_cast_id := 0
var nerve_strike_miss_text_timer := 0.0; var nerve_strike_miss_text_pos := Vector2.ZERO; var nerve_strike_clone_slashes: Array = []
var dive_hold_start_msec := 0; var dive_hold_ratio := 0.0; var dive_hold_player_pos := Vector2.ZERO; var dive_hold_paddle_size := Vector2(155.0, 50.0); var dive_charge_particles: Array = []
var dive_active := false; var dive_phase := 0; var dive_phase_frames := 0.0; var dive_player_pos := Vector2.ZERO; var dive_paddle_size := Vector2(155.0, 50.0); var dive_floor_y := 700.0
var dive_height_snapshot := 0.0; var dive_prep_frames_snapshot := DIVE_PREP_FRAMES; var dive_shockwave_timer := 0.0; var dive_shockwave_pos := Vector2.ZERO
var dive_shockwave_max_radius := DIVE_SHOCKWAVE_BASE_MAX_RADIUS; var dive_shockwave_boss_effect_applied := false; var dive_ball_boosted := false; var dive_particles: Array = []
var dive_slip_timer := 0.0; var dive_slip_duration := 0.0; var dive_slip_vel := 0.0
var dive_hit_text_timer := 0.0; var dive_hit_text_pos := Vector2.ZERO; var dive_hit_text_height_ratio := 0.0
var dive_effect_start_msec := 0; var dive_shockwave_spawn_msec := 0; var dive_hit_feedback_msec := 0
var ignition_hold_start_msec := 0; var ignition_hold_ratio := 0.0; var ignition_hold_player_pos := Vector2.ZERO; var ignition_hold_paddle_size := Vector2(155.0, 50.0)
var ignition_active := false; var ignition_remaining_frames := 0.0; var ignition_total_frames := IGNITION_DURATION_FRAMES; var ignition_player_pos := Vector2.ZERO; var ignition_paddle_size := Vector2(155.0, 50.0)
var ignition_burst_particles: Array = []; var ignition_charge_particles: Array = []; var ignition_live_embers: Array = []; var ignition_ember_timer := 0.0; var ignition_start_msec := 0
var ignition_aura_effect_texture: Texture2D = null; var ignition_aura_effect_load_attempted := false
var dual_glitch_cmd_buffer: Array = []; var dual_glitch_state := "idle"; var dual_glitch_phase_frames := 0.0; var dual_glitch_active_total_frames := DUAL_GLITCH_ACTIVE_FRAMES
var dual_glitch_locked_player_x := 0.0; var dual_glitch_locked_player_x_valid := false; var dual_glitch_base_pos := Vector2.ZERO; var dual_glitch_paddle_size := Vector2(155.0, 50.0)
var dual_glitch_clones: Array = []; var dual_glitch_clone_dive_entries: Array = []; var dual_glitch_fade_reason := ""; var dual_glitch_start_msec := 0
var marshal_ready := false; var marshal_ready_frames := 0.0; var marshal_phantom_allowed := false; var marshal_ready_from_shadow_step_chain := false; var marshal_ready_from_core_flip_chain := false
var double_marshal_ready := false; var double_marshal_ready_frames := 0.0; var marshal_first_hit_pending := false; var marshal_first_hit_delay_frames := 0.0
var marshal_is_double := false; var marshal_from_shadow_step_chain := false; var marshal_from_core_flip_chain := false; var phantom_kick_knockback_pending := false; var phantom_kick_speed_limit_disabled := false; var kick_skill_knockback_pending_pct := 0; var kick_guard_speed_reduction_pending_pct := 0
var phantom_aura_active := false; var dmk_freeze_active := false; var dmk_freeze_frames := 0.0; var dmk_text_active := false; var dmk_text_frames := 0.0
# Venom Edge strike: front-view eye-slash sheet at the boss back position.
var venom_edge_strike_active := false; var venom_edge_strike_elapsed_frames := 0.0
const VENOM_EDGE_STRIKE_TOTAL_FRAMES := 36.0  # ~0.6s at 60fps, 8 cells -> ~4.5 frames per cell
# Venom Edge stationary: hold Cell 1 behind boss until runtime clears it.
var venom_edge_stationary_active := false; var core_flip_ready_msec := 0; var core_flip_consumed := true; var core_flip_buffered_until_msec := 0; var core_flip_last_dash_start_msec := CORE_FLIP_DASH_START_UNSET_MSEC
var core_flip_attack_active := false; var core_flip_attack_phase := 0; var core_flip_phase_frames := 0.0; var core_flip_paddle_size := CORE_FLIP_DEFAULT_PADDLE_SIZE
var core_flip_origin_center := Vector2.ZERO; var core_flip_target_center := Vector2.ZERO; var core_flip_apex_center := Vector2.ZERO; var core_flip_visual_pos := Vector2.ZERO; var core_flip_return_start_center := Vector2.ZERO
var core_flip_kick_dir := 1; var core_flip_ball_hit := false; var core_flip_spin_angle_degrees := 0.0; var core_flip_spin_sound_started := false; var core_flip_kick_sound_played := false
var core_flip_dark_blade_handoff_frames := 0.0; var core_flip_web_lines: Array = []; var core_flip_miss_text_timer := 0.0; var core_flip_miss_text_pos := Vector2.ZERO
var marshal_active := false; var marshal_phase := 0; var marshal_phase_frames := 0.0; var marshal_paddle_size := Vector2(155.0, 50.0)
var marshal_start_pos := Vector2.ZERO; var marshal_visual_pos := Vector2.ZERO; var marshal_wall_pos := Vector2.ZERO
var marshal_wall_side := 0  # +1 if wall is to viewer-right of start, -1 to viewer-left, 0 inactive
var marshal_reclimb_start_pos := Vector2.ZERO; var marshal_charge_start_pos := Vector2.ZERO; var marshal_return_start_pos := Vector2.ZERO
var marshal_ball_hit := false; var marshal_activation_msec := -100000; var marshal_hit_msec := -100000
# 킥 읽기 실패 이벤트: 선풍각 / 무영발이 공을 실제로 때린 순간마다 1씩
# 올라가는 **단조 serial**(라운드/매치 리셋에도 되감지 않는다 — 되감으면 ABA로
# 다음 라운드 첫 킥의 판정이 생략된다). 보스 AI 예측은 id 차이를 보고 '못 본 사이
# 들어온 킥 수'만큼 굴린다(프레임 재굴림 금지 = per-opportunity 계약).
var kick_read_event_id: int = 0; var kick_read_chained_event_id: int = 0
# 초식 소켓 강화(염암계) 경직 보너스 전용 단조 serial 과 그 확률(보스 AI 가 보너스 이벤트에만 더한다).
var kick_read_bonus_event_id: int = 0; var kick_read_bonus_chance: float = 0.0
var marshal_last_hit_pos := Vector2.ZERO; var marshal_charge_target_pos := Vector2.ZERO; var marshal_web_lines: Array = []; var marshal_particles: Array = []; var phantom_hit_particles: Array = []
var chaos_cmd_buffer: Array = []; var chaos_state := "idle"; var chaos_phase_frames := 0.0
var chaos_origin := Vector2.ZERO; var chaos_target := Vector2.ZERO; var chaos_current := Vector2.ZERO
var chaos_prev_ball_center := Vector2.ZERO; var chaos_prev_ball_valid := false; var chaos_blackhole_ball_origin := Vector2.ZERO; var chaos_blackhole_origin_valid := false
var chaos_base_radius := 52.0; var chaos_orbit_seed := 0.0; var chaos_flight_angle := 0.0; var chaos_impact_seed := 0.0
var chaos_locked_player_x := 0.0; var chaos_locked_player_x_valid := false; var chaos_absorb_pulses: Array = []
var chaos_cancel_flash_frames := 0.0; var chaos_absorb_poll_frames := 0.0; var chaos_gold_ticks_paid := 0; var chaos_explosion_shaken := false
var chaos_fx_host: Node = null; var chaos_fx_host_add_pending := false; var chaos_fx_spawn_msec_seed: int = 0
var emp_fx_host: Node = null; var emp_fx_host_add_pending := false; var chaos_release_pending := false; var chaos_release_velocity := Vector2.ZERO
# 블랙홀이 공유 skip_ball_motion_step 플래그를 잡은 뒤 아직 ball 패스에서 풀지 못한 상태.
# 연출 일시정지(신화 획득 시네마틱 등) 동안 update_effects만 돌아 만료->fade->reset이
# pending 해제를 와이프해도, 이 플래그가 reset을 살아남아 다음 ball 패스가 자가 해제한다.
var chaos_ball_motion_owned := false
var viper_hologram_attack_left_sheet: Texture2D; var viper_hologram_attack_right_sheet: Texture2D
var _asset_prewarm_step_index := 0
var _runtime_perk_modal_pause_started_msec := -1
# Observed revisions include direct debug/restore writes, not only setters.
var m7_jetpack_revision := 0
var m7_ball_revision := 0
var _m7_jetpack_inputs: Array = []
var _m7_jetpack_context: Dictionary = {}
var _m7_ball_inputs: Array = []
var _m7_ball_context: Dictionary = {}
var _m7_activation_constants: Dictionary = {}

func get_jetpack_control_context() -> Dictionary:
	var inputs := [shadow_windup_frames, dive_active, marshal_active, core_flip_attack_active, blade_motion_active, dive_hold_start_msec > 0, dive_hold_ratio]
	if inputs != _m7_jetpack_inputs:
		_m7_jetpack_inputs = inputs
		m7_jetpack_revision += 1
		_m7_jetpack_context = {"shadow_windup_frames": shadow_windup_frames, "dive_active": dive_active, "marshal_active": marshal_active, "core_flip_attack_active": core_flip_attack_active, "blade_motion_active": blade_motion_active, "dive_hold_active": dive_hold_start_msec > 0, "dive_hold_ratio": dive_hold_ratio}
	return _m7_jetpack_context.duplicate()


func _init() -> void:
	pass
func prewarm_assets() -> void:
	while not prewarm_assets_step():
		pass
func prewarm_assets_step() -> bool:
	match _asset_prewarm_step_index:
		0:
			ImpactFlareTextureCache.prewarm()
		1:
			ImpactShockwaveTextureCache.prewarm()
		2:
			if not bool(ChaosSpearFxHost.prewarm_assets_step()):
				return false
		3:
			if not bool(EmpStrikeFxHost.prewarm_assets_step()):
				return false
		4:
			if not bool(particle_drawer.prewarm_ignition_aura_assets(self, IGNITION_AURA_EFFECT_SHEET_PATH)):
				return false
		5:
			if not bool(wall_leap_state.prewarm_assets_step()):
				return false
			ricochet_slash_state.bind_prewarmed_assets(wall_leap_state)
		6:
			# RS-FX-1: 검기파 칼날 조각 베이크 + 파티클 기본 머티리얼(슬라이스).
			if not bool(ricochet_slash_state.prewarm_assets_step()):
				return false
		7:
			# BF-FX-1: 월영참/혈영참 부채꼴 검기 극좌표 조각 베이크(행 밴드 슬라이스).
			if not bool(BladeFanTextureCache.prewarm_step()):
				return false
		8:
			# 무영발·연환무영각 벽 타기 줄·갈고리 추·먼지 조각 베이크(2026-10-06).
			ViperMarshalRopeFxRecipe.prewarm_textures()
		_:
			_asset_prewarm_step_index = 0
			return true
	_asset_prewarm_step_index += 1
	return false
func prewarm_runtime_nodes(owner: Object = null) -> void:
	fx_host_controller.prewarm_viper_fx_hosts(self, owner)
	wall_leap_state.prewarm_runtime_nodes(owner)
	ricochet_slash_state.prewarm_runtime_nodes(owner)
func prewarm_runtime_nodes_step(owner: Object = null) -> bool:
	prewarm_runtime_nodes(owner)
	return true
func reset() -> void: reset_round({"preserve_ignition_aura": false, "preserve_dual_glitch": false})
func reset_round(deps: Dictionary = {}) -> void:
	# 라운드가 끝나면 밀어 줄 살아있는 앵커가 없다 — 마커를 남기면 다음 resume 이
	# 새 라운드 상태를 엉뚱하게 민다.
	_runtime_perk_modal_pause_started_msec = -1
	ViperSkillResetRuntime.reset_round(self, deps, {"core_flip_input_frame_unset": CORE_FLIP_INPUT_FRAME_UNSET, "shadow_step_activation_unset_msec": -100000, "ignition_duration_frames": IGNITION_DURATION_FRAMES})


# 퍽 모달 동안 벽시계 앵커 동결. 규칙은 runtime_perk_modal_time_shift.gd 참조.
func pause_runtime_perk_modal_time(current_msec: int) -> void:
	_runtime_perk_modal_pause_started_msec = RuntimePerkModalTimeShift.begin_pause(_runtime_perk_modal_pause_started_msec, current_msec)
func resume_runtime_perk_modal_time(current_msec: int) -> void:
	if _runtime_perk_modal_pause_started_msec < 0:
		return
	var pause_started_msec: int = _runtime_perk_modal_pause_started_msec
	_runtime_perk_modal_pause_started_msec = -1
	shift_runtime_perk_modal_time(pause_started_msec, current_msec)
func shift_runtime_perk_modal_time(pause_started_msec: int, resumed_msec: int) -> void:
	var delta_msec: int = RuntimePerkModalTimeShift.resolve_paused_duration(pause_started_msec, resumed_msec)
	if delta_msec <= 0:
		return
	shadow_step_activation_msec = RuntimePerkModalTimeShift.shift_anchor(shadow_step_activation_msec, delta_msec)
	dive_hold_start_msec = RuntimePerkModalTimeShift.shift_anchor(dive_hold_start_msec, delta_msec)
	dive_effect_start_msec = RuntimePerkModalTimeShift.shift_anchor(dive_effect_start_msec, delta_msec)
	dive_shockwave_spawn_msec = RuntimePerkModalTimeShift.shift_anchor(dive_shockwave_spawn_msec, delta_msec)
	dive_hit_feedback_msec = RuntimePerkModalTimeShift.shift_anchor(dive_hit_feedback_msec, delta_msec)
	ignition_hold_start_msec = RuntimePerkModalTimeShift.shift_anchor(ignition_hold_start_msec, delta_msec)
	ignition_start_msec = RuntimePerkModalTimeShift.shift_anchor(ignition_start_msec, delta_msec)
	dual_glitch_start_msec = RuntimePerkModalTimeShift.shift_anchor(dual_glitch_start_msec, delta_msec)
	marshal_activation_msec = RuntimePerkModalTimeShift.shift_anchor(marshal_activation_msec, delta_msec)
	marshal_hit_msec = RuntimePerkModalTimeShift.shift_anchor(marshal_hit_msec, delta_msec)
	core_flip_ready_msec = RuntimePerkModalTimeShift.shift_anchor(core_flip_ready_msec, delta_msec)
	core_flip_buffered_until_msec = RuntimePerkModalTimeShift.shift_anchor(core_flip_buffered_until_msec, delta_msec)
	core_flip_last_dash_start_msec = RuntimePerkModalTimeShift.shift_anchor(core_flip_last_dash_start_msec, delta_msec)
	# 커맨드 버퍼 항목의 나이(now - time)로 시퀀스 유효성을 재므로 같이 밀지 않으면
	# 모달을 닫는 순간 입력 시퀀스가 통째로 만료된다.
	RuntimePerkModalTimeShift.shift_dict_array_anchors(dual_glitch_cmd_buffer, CMD_BUFFER_MODAL_TIME_KEYS, delta_msec)
	RuntimePerkModalTimeShift.shift_dict_array_anchors(chaos_cmd_buffer, CMD_BUFFER_MODAL_TIME_KEYS, delta_msec)
# 모달 중에도 HUD 스냅샷 / 툴팁은 계속 그려지며 실시간 `Time.get_ticks_msec()` 로
# 창 판정을 묻는다. 그 질의가 만료로 떨어지면 `_is_core_flip_ready_window_active`
# 가 창을 **영구히 지워버리므로**(읽기가 상태를 바꾼다) 정지 중에는 얼어붙은
# 시각으로 답한다.
func _resolve_runtime_perk_modal_effective_msec(now_msec: int) -> int:
	if _runtime_perk_modal_pause_started_msec < 0:
		return now_msec
	return mini(now_msec, _runtime_perk_modal_pause_started_msec)
func _clear_dmk_presentation_state() -> void: dmk_freeze_active = false; dmk_freeze_frames = 0.0; dmk_text_active = false; dmk_text_frames = 0.0
func open_marshal_kick_window(from_shadow_step_chain: bool = false, from_core_flip_chain: bool = false) -> void:
	if marshal_active:
		return
	marshal_ready = true; marshal_ready_frames = MARSHAL_KICK_READY_FRAMES; marshal_phantom_allowed = true; marshal_ready_from_shadow_step_chain = from_shadow_step_chain; marshal_ready_from_core_flip_chain = from_core_flip_chain
	_clear_double_marshal_ready_window()
func _clear_marshal_ready_window() -> void: marshal_ready = false; marshal_ready_frames = 0.0; marshal_ready_from_shadow_step_chain = false; marshal_ready_from_core_flip_chain = false
func _clear_double_marshal_ready_window() -> void: double_marshal_ready = false; double_marshal_ready_frames = 0.0
func _clear_marshal_first_hit_pending() -> void: marshal_first_hit_pending = false; marshal_first_hit_delay_frames = 0.0
func try_activate_before_movement(delta: float, player_pos: Vector2, special_gauge: float, config: Dictionary, deps: Dictionary) -> Dictionary:
	var m7_started := M7Cost.begin(deps) if M7Cost.profile else 0
	ViperSkillShadowStepRuntime.update_lockon(self, player_pos, config)
	if m7_started > 0:
		M7Cost.end(deps, "skill_runner.lockon_pre", m7_started)
		m7_started = M7Cost.begin(deps)
	var activation_constants := _get_activation_runtime_constants()
	if m7_started > 0:
		M7Cost.end(deps, "skill_runner.constants", m7_started)
	var result: Dictionary = ViperSkillActivationRuntime.try_activate_before_movement(
		self,
		delta,
		player_pos,
		special_gauge,
		config,
		deps,
		activation_constants
	)
	if not bool(result.get("activated", false)):
		return result
	var skill_name := str(result.get("skill_name", ""))
	if skill_name == BLADE_RUSH or skill_name == DARK_BLADE:
		RuntimePerkActivationNotifier.notify_from_deps(
			deps,
			"blade_amp",
			"blood_shadow_slash_started" if skill_name == DARK_BLADE else "air_blade_started",
			{"skill_name": skill_name}
		)
	if skill_name in [NERVE_STRIKE, DIVE_STRIKE, CHAOS_SPEAR, DUAL_GLITCH]:
		RuntimePerkActivationNotifier.notify_from_deps(
			deps,
			"four_poisons",
			"chosik_effect_applied",
			{"skill_name": skill_name}
		)
	return result
func _get_activation_runtime_constants() -> Dictionary:
	if M7Cost.baseline or _m7_activation_constants.is_empty():
		_m7_activation_constants = {"shadow_step": SHADOW_STEP, "marshal_kick": MARSHAL_KICK, "phantom_kick": PHANTOM_KICK, "blade_rush": BLADE_RUSH, "dark_blade": DARK_BLADE, "nerve_strike": NERVE_STRIKE, "chaos_spear": CHAOS_SPEAR, "core_flip": CORE_FLIP, "dive_strike": DIVE_STRIKE, "dual_glitch": DUAL_GLITCH, "ignition_aura": IGNITION_AURA, "shadow_step_ready_frames": SHADOW_STEP_READY_FRAMES, "shadow_step_kick_ready_frames": SHADOW_STEP_KICK_READY_FRAMES, "shadow_step_phantom_frames": SHADOW_STEP_PHANTOM_FRAMES, "chaos_cmd_window_msec": CHAOS_CMD_WINDOW_MSEC, "chaos_cmd_buffer_max": CHAOS_CMD_BUFFER_MAX, "chaos_cooldown_seconds": 30.0, "core_flip_ready_window_msec": CORE_FLIP_READY_WINDOW_MSEC, "core_flip_input_frame_gap": CORE_FLIP_INPUT_FRAME_GAP, "core_flip_input_max_age_frames": CORE_FLIP_INPUT_MAX_AGE_FRAMES, "core_flip_fallback_cost": 120.0, "core_flip_start_shake_amount": CORE_FLIP_START_SHAKE_AMOUNT, "core_flip_start_shake_intensity": CORE_FLIP_START_SHAKE_INTENSITY, "core_flip_apex_offset_y": CORE_FLIP_APEX_OFFSET_Y, "dual_glitch_window_msec": DUAL_GLITCH_CMD_WINDOW_MSEC, "dual_glitch_max_key_gap_msec": DUAL_GLITCH_MAX_KEY_GAP_MSEC, "dual_glitch_active_frames": DUAL_GLITCH_ACTIVE_FRAMES, "dual_glitch_duration_pct_values": FOUR_POISONS_DUAL_GLITCH_DURATION_PCT_BY_LEVEL, "dual_glitch_duration_pct_cap": FOUR_POISONS_DUAL_GLITCH_DURATION_PCT_CAP, "dual_glitch_duration_pct_per_extra": FOUR_POISONS_DUAL_GLITCH_DURATION_PCT_PER_EXTRA_LEVEL, "dual_glitch_clone_hp_values": FOUR_POISONS_DUAL_GLITCH_CLONE_HP_BY_LEVEL, "dual_glitch_clone_hp_cap": FOUR_POISONS_DUAL_GLITCH_CLONE_HP_CAP, "dual_glitch_cooldown_seconds": 40.0, "nerve_window_start_frames": NERVE_STRIKE_WINDOW_START_FRAMES, "nerve_window_end_frames": NERVE_STRIKE_WINDOW_END_FRAMES, "nerve_dark_blade_split_frames": NERVE_STRIKE_DARK_BLADE_SPLIT_FRAMES, "nerve_fallback_cost": 90.0, "nerve_cooldown_base": 35.0, "ignition_hold_required_msec": IGNITION_HOLD_REQUIRED_MSEC, "ignition_duration_frames": IGNITION_DURATION_FRAMES, "ignition_gauge_cost": IGNITION_GAUGE_COST, "ignition_particle_limit": IGNITION_PARTICLE_LIMIT, "ignition_charge_particle_limit": IGNITION_CHARGE_PARTICLE_LIMIT, "ignition_fallback_cooldown_seconds": 70.0, "dive_gauge_cost": DIVE_GAUGE_COST, "dive_hold_required_msec": DIVE_HOLD_REQUIRED_MSEC, "dive_charge_particle_limit": DIVE_CHARGE_PARTICLE_LIMIT, "dive_min_airborne_height": 20.0, "debug_emp": DEBUG_EMP}
	return _m7_activation_constants.duplicate()
func observe_after_movement(delta: float, before_player_pos: Vector2, _after_player_pos: Vector2, deps: Dictionary, config: Dictionary = {}) -> void:
	if dual_glitch_state in ["spawn", "active", "fade"]:
		dual_glitch_base_pos = _after_player_pos
	var dash_snapshot: Dictionary = visibility_query.get_dash_snapshot(deps.get("dash_state", null)); var dash_active: bool = bool(dash_snapshot.get("active", false)); var dash_recovering: bool = bool(dash_snapshot.get("recovering", false))
	if dash_active and not previous_dash_active:
		# Reconstruct actual launch duration (half-dash and effective perks
		# included). Integrate the production curve only once at dash start.
		shadow_lockon_max_distance = ShadowDashDistance.compute_total_dash_distance(float(dash_snapshot.get("timer", 15.0)) + float(dash_snapshot.get("elapsed_frames", 0.0)), float(dash_snapshot.get("dash_distance_multiplier", 1.0)))
		dash_origin_pos = before_player_pos; dash_origin_valid = true; core_flip_last_dash_start_msec = Time.get_ticks_msec(); core_flip_consumed = bool(dash_snapshot.get("is_half", false)); core_flip_ready_msec = 0; core_flip_buffered_until_msec = 0
	if dash_active or dash_recovering:
		dash_grace_frames = SHADOW_STEP_DASH_GRACE_FRAMES
	else:
		dash_grace_frames = max(0.0, dash_grace_frames - delta * 60.0)
		if dash_grace_frames <= 0.0:
			dash_origin_valid = false
	previous_dash_active = dash_active; previous_dash_recovering = dash_recovering
	ViperSkillShadowStepRuntime.update_lockon(self, _after_player_pos, config)
func get_snapshot() -> Dictionary:
	var snapshot: Dictionary = snapshot_builder.build(self)
	snapshot.merge(wall_leap_state.get_snapshot(), true)
	snapshot.merge(ricochet_slash_state.get_snapshot(), true)
	return snapshot
func is_air_blade_dash_window_open(deps: Dictionary = {}) -> bool: return (blade_motion_active and blade_motion_phase == 2) and not blade_dark_mode and blade_motion_frames >= BLADE_DASH_RELEASE_DELAY_FRAMES and not visibility_query.is_control_locked(deps)
func is_dark_blade_rising_contact_active() -> bool: return blade_motion_active and blade_dark_mode and blade_motion_phase == 2 and blade_motion_frames <= BLADE_DARK_RISE_FRAMES
func sync_blade_motion_position(player_pos: Vector2) -> void:
	if blade_motion_active:
		blade_motion_pos = player_pos
func get_actor_draw_context() -> Dictionary:
	var context: Dictionary = context_builder.build_actor_draw_context(self)
	context.merge(wall_leap_state.get_actor_draw_context(), true)
	context.merge(ricochet_slash_state.get_actor_draw_context(), true)
	return context
func get_ball_collision_context() -> Dictionary:
	# A nonempty clone collection remains live, including same-size edits to its
	# nested entries. No hash/size-based early return for moving collision boxes.
	var inputs := [dmk_freeze_active, dmk_freeze_frames, nerve_strike_freeze_active, nerve_strike_phase_frames, core_flip_attack_active, kick_skill_knockback_pending_pct, dual_glitch_state, phantom_kick_speed_limit_disabled, dive_active, dive_phase, dive_player_pos, dive_floor_y, blade_motion_active, blade_motion_phase, blade_motion_pos, blade_paddle_size, blade_dark_mode, blade_motion_frames, wall_leap_state.state, not dual_glitch_clones.is_empty()]
	if M7Cost.baseline or inputs != _m7_ball_inputs or not dual_glitch_clones.is_empty():
		_m7_ball_inputs = inputs
		m7_ball_revision += 1
		_m7_ball_context = context_builder.build_ball_collision_context(self)
		_m7_ball_context.merge(wall_leap_state.get_ball_collision_context(), true)
		# 피드백29-4: 월담야습 배율(비활성 1.0) 뒤에 곱해 혈영참 준비 감속이 덮어써지지 않게 한다.
		var windup_multiplier := get_dark_blade_windup_ball_motion_multiplier()
		if windup_multiplier != 1.0:
			_m7_ball_context["ball_motion_step_multiplier"] = float(_m7_ball_context.get("ball_motion_step_multiplier", 1.0)) * windup_multiplier
	# Callers receive independent nested containers, as they did before caching.
	return _m7_ball_context.duplicate(true)
func is_dark_blade_windup_active() -> bool: return blade_motion_active and blade_dark_mode and blade_motion_phase < 2
func get_dark_blade_windup_ball_motion_multiplier() -> float: return DARK_BLADE_WINDUP_BALL_MOTION_MULTIPLIER if is_dark_blade_windup_active() else 1.0
func get_blade_hit_speed_cap() -> float: return max(0.0, blade_hit_speed_cap_active)
func clear_blade_hit_speed_cap() -> void: blade_hit_speed_cap_active = 0.0
func arm_blade_carry_guard_slow() -> void: blade_carry_guard_slow_pending = true
func clear_blade_carry_guard_slow() -> void:
	blade_carry_guard_slow_pending = false
	blade_guard_return_slow_active = false
func consume_blade_carry_guard_slow() -> bool:
	var armed := blade_carry_guard_slow_pending
	blade_carry_guard_slow_pending = false
	blade_guard_return_slow_active = armed
	return armed
func is_blade_guard_return_slow_active() -> bool: return blade_guard_return_slow_active
func arm_blade_hud_pierce() -> void: blade_hud_pierce_armed = true
func clear_blade_hud_pierce() -> void: blade_hud_pierce_armed = false
func is_blade_hud_pierce_armed() -> bool: return blade_hud_pierce_armed
func apply_wallward_curve(ball_vel: Vector2, fps_scale: float) -> Vector2: return blade_wall_bank_shot.apply_wallward_curve(ball_vel, fps_scale)
func consume_wall_rebound_speed_boost(ball_vel: Vector2, side: String, pre_wall_speed: float = -1.0, impact_boost: float = 1.0) -> Dictionary:
	var result: Dictionary = blade_wall_bank_shot.consume_wall_rebound_speed_boost(ball_vel, side, pre_wall_speed, impact_boost)
	if not result.is_empty():
		result["viper_blade_wall_rebound_boosted"] = true
	return result
func advance_ball_motion_modifiers(fps_scale: float) -> void: blade_wall_bank_shot.advance_ball_motion_modifiers(fps_scale)
func get_boosted_ball_speed_cap() -> float: return blade_wall_bank_shot.get_boosted_ball_speed_cap()
# 보스 가드: 벽 도달 전이면 커브·벽 가속을 접고(되돌아오는 공이 대기 중인 벽에서 다시 튀어 오르지 않게), 벽을 이미 맞았으면
# 연환팽이처럼 타격 전 속도를 돌려준다. 순서는 paddle_bounce_post_hit_handler(가드) → ball_motion_event_processor(복원).
func consume_boss_guard_wall_speed_restore_effective_speed() -> float:
	blade_wall_bank_shot.clear_pending()
	return blade_wall_bank_shot.consume_boss_guard_wall_speed_restore_effective_speed()
func is_blade_wall_bank_shot_pending() -> bool: return blade_wall_bank_shot.is_pending()
func get_blade_wall_bank_shot_snapshot() -> Dictionary: return blade_wall_bank_shot.get_snapshot()
func clear_blade_wall_bank_shot() -> void: blade_wall_bank_shot.clear()
# 벽 전에 다른 접촉이 공을 소유하면(HUD 구슬·보스 쪽 장애물·패들·스테이지 장애물) 커브·벽 가속만 접는다. 복원 속도·캡 창 유지.
func end_pending_wall_bank_shot() -> void: blade_wall_bank_shot.fold_pending()
func is_phantom_kick_speed_limit_disabled() -> bool: return phantom_kick_speed_limit_disabled
func get_boss_ai_context() -> Dictionary:
	var context: Dictionary = context_builder.build_boss_ai_context(self)
	context.merge(wall_leap_state.get_boss_ai_context(), true)
	return context

# 킥이 공을 실제로 때린 프레임에만 호출한다(발동/모션 시작이 아니라 적중).
# chained = 선풍각에서 곧바로 이어진 연계 킥인지.
func mark_kick_read_event(chained: bool) -> void:
	kick_read_event_id += 1
	# 연계 이벤트도 별도 단조 serial로 센다 — 소비자가 밀린 이벤트를 몰아 굴릴 때
	# 연계 가산을 '연계였던 굴림'에만 붙이려면 최신 플래그 하나로는 부족하다
	# (하나면 쉐도우 12% + 마샬 16%가 16% 두 번으로 부푼다). 불리언은 두 번째
	# 진실 소스가 되므로 두지 않는다.
	if chained:
		kick_read_chained_event_id += 1


# 초식 소켓 강화(염암계): 선풍각 킥 이벤트와 같은 프레임에 한 번 발행한다.
func mark_kick_read_bonus_event(chance: float) -> void:
	kick_read_bonus_event_id += 1
	kick_read_bonus_chance = clampf(chance, 0.0, 1.0)

func is_command_armable(owner: Object, registry: Object) -> bool: return wall_leap_state.is_command_armable_from_owner(owner, registry)
func is_wall_leap_input_owned() -> bool: return wall_leap_state.is_input_owned()

func apply_ricochet_slash_ball_motion(fps_scale: float, scene: Dictionary, context: Dictionary, deps: Dictionary) -> Dictionary:
	return ricochet_slash_state.apply_ball_motion(self, fps_scale, scene, context, deps)
func consume_ricochet_slash_ball_release() -> Dictionary:
	return ricochet_slash_state.consume_ball_release(self)
func is_player_guard_available() -> bool: return not wall_leap_state.is_active()
func observe_wall_leap_ball_availability(context: Dictionary, deps: Dictionary) -> bool:
	if ricochet_slash_state.has_visible_effects() and ricochet_slash_state.is_ball_unavailable(self, context, deps):
		ricochet_slash_state.reset()
	return wall_leap_state.observe_ball_availability(context, deps)
func observe_wall_leap_ball_availability_from_owner(owner: Object, registry: Object) -> bool:
	if ricochet_slash_state.has_visible_effects() and wall_leap_state.is_ball_unavailable_from_owner(owner, registry):
		ricochet_slash_state.reset()
	return wall_leap_state.observe_ball_availability_from_owner(owner, registry)
func get_emp_shockwave_progress() -> float: return ViperSkillGeometry.emp_strike_shockwave_progress(dive_shockwave_timer, dive_shockwave_pos, DIVE_SHOCKWAVE_FRAMES)
func get_emp_shockwave_radius() -> float: return ViperSkillGeometry.emp_strike_shockwave_radius(dive_shockwave_timer, dive_shockwave_pos, DIVE_SHOCKWAVE_FRAMES, DIVE_SHOCKWAVE_START_RADIUS, dive_shockwave_max_radius)
func is_kick_skill_knockback_ball_active() -> bool: return visibility_query.is_kick_skill_knockback_ball_active(self)
func is_dmk_freeze_active() -> bool: return visibility_query.is_dmk_freeze_active(self)
func begin_phantom_kick_cutin(duration: float) -> void: cutin_state.begin(duration, PHANTOM_KICK)
func is_cutin_active() -> bool: return cutin_state.is_active()
func get_cutin_progress() -> float: return cutin_state.get_progress()
func get_cutin_phase() -> String: return cutin_state.get_phase()
func has_visible_effects() -> bool: return visibility_query.has_visible_effects(self)
func needs_ball_motion_update() -> bool: return visibility_query.needs_ball_motion_update(self)
var field_width := 760.0


func needs_effect_update() -> bool: return visibility_query.needs_effect_update(self)
func is_chaos_blackhole_audio_active() -> bool: return visibility_query.is_chaos_blackhole_audio_active(self)
func update_hitstop_particles(fps_scale: float) -> void:
	particle_drawer.update_dive_particle_array(dive_charge_particles, fps_scale)
	particle_drawer.update_dive_particle_array(dive_particles, fps_scale)
	particle_drawer.update_particle_list(marshal_particles, fps_scale, 0.985, 0.0)
	particle_drawer.update_particle_list(phantom_hit_particles, fps_scale, 0.97, 0.04)
	particle_drawer.update_ignition_particle_array(ignition_charge_particles, fps_scale)
	particle_drawer.update_ignition_particle_array(ignition_burst_particles, fps_scale)
	particle_drawer.update_ignition_particle_array(ignition_live_embers, fps_scale)


func update_effects(fps_scale: float, _current_msec: int, context: Dictionary, deps: Dictionary) -> Dictionary:
	ViperSkillShadowStepRuntime.update_effects(self, fps_scale, context, deps, {"hologram_frames": SHADOW_STEP_HOLOGRAM_FRAMES, "marshal_kick": MARSHAL_KICK, "phantom_kick": PHANTOM_KICK, "starburst_frames": SHADOW_STEP_STARBURST_FRAMES, "starburst_frame_duration": SHADOW_STEP_STARBURST_FRAME_DURATION})
	ViperSkillBladeWindowRuntime.update_windows(self, fps_scale, context, deps, {"combo_delay_frames": BLADE_COMBO_DELAY_FRAMES})
	ViperSkillTransientEffectRuntime.update_nerve_transients(self, fps_scale)
	ViperSkillNerveCloneRuntime.update_clone_slashes(self, fps_scale, context, deps, {"travel_frames": DUAL_GLITCH_NERVE_TRAVEL_FRAMES, "hit_radius": NERVE_STRIKE_HIT_RADIUS, "slash_frames": DUAL_GLITCH_NERVE_SLASH_FRAMES})
	ViperSkillTransientEffectRuntime.update_dive_and_core_transients(self, fps_scale)
	ViperSkillMarshalWindowRuntime.update_windows(self, fps_scale, context, deps, {"marshal_kick": MARSHAL_KICK, "phantom_kick": PHANTOM_KICK, "double_marshal_kick": DOUBLE_MARSHAL_KICK, "marshal_ready_frames": MARSHAL_KICK_READY_FRAMES})
	ViperSkillTransientEffectRuntime.update_venom_and_marshal_transients(self, fps_scale, VENOM_EDGE_STRIKE_TOTAL_FRAMES)
	if cutin_state.is_active():
		cutin_state.update(fps_scale / 60.0)
	ViperSkillIgnitionAuraRuntime.update_effects(self, fps_scale, context, deps, {"ember_interval_frames": IGNITION_EMBER_INTERVAL_FRAMES, "ember_limit": IGNITION_EMBER_LIMIT})
	ViperSkillDualGlitchCloneRuntime.update_clone_lifecycle(self, fps_scale, context, deps, {"startup_frames": DUAL_GLITCH_STARTUP_FRAMES, "spawn_frames": DUAL_GLITCH_SPAWN_FRAMES, "fade_frames": DUAL_GLITCH_FADE_FRAMES, "evaporation_frames": DUAL_GLITCH_EVAPORATION_FRAMES})
	ViperSkillDualGlitchCloneRuntime.update_clone_dive_entries(self, fps_scale, deps, {"telegraph_frames": DUAL_GLITCH_DIVE_TELEGRAPH_FRAMES, "shockwave_frames": DIVE_SHOCKWAVE_FRAMES, "particle_limit": DIVE_PARTICLE_LIMIT})
	return ViperSkillChaosSpearRuntime.update_effects(self, fps_scale, context, deps, {"startup_frames": CHAOS_STARTUP_FRAMES, "travel_frames": CHAOS_TRAVEL_FRAMES, "impact_frames": CHAOS_IMPACT_FRAMES, "blackhole_frames": CHAOS_BLACKHOLE_FRAMES, "fade_frames": CHAOS_FADE_FRAMES, "overlap_radius": CHAOS_PULL_RADIUS, "prep_reduction_values": FOUR_POISONS_PREP_REDUCTION_PCT_BY_LEVEL, "prep_reduction_cap": FOUR_POISONS_PREP_REDUCTION_PCT_CAP, "prep_reduction_per_extra": FOUR_POISONS_PREP_REDUCTION_PCT_PER_EXTRA_LEVEL})
func apply_shadow_step_ball_motion(fps_scale: float, scene: Dictionary, context: Dictionary, deps: Dictionary) -> Dictionary:
	return ViperSkillShadowStepBallMotionRuntime.apply_motion(self, fps_scale, scene, context, deps, {"wave_speed": SHADOW_STEP_WAVE_SPEED, "wave_trail_max": SHADOW_STEP_WAVE_TRAIL_MAX, "wave_collision_size": SHADOW_STEP_WAVE_COLLISION_SIZE, "wave_gradient_size": SHADOW_STEP_WAVE_GRADIENT_SIZE, "hologram_frames": SHADOW_STEP_HOLOGRAM_FRAMES})
func _get_shadow_step_hit_constants() -> Dictionary: return {"lockon_max_distance": SHADOW_STEP_LOCKON_MAX_DISTANCE, "dark_blade": DARK_BLADE, "core_flip_dash_start_valid_after_msec": CORE_FLIP_DASH_START_VALID_AFTER_MSEC, "marshal_delay_frames": SHADOW_STEP_MARSHAL_DELAY_FRAMES, "hit_speed_min": SHADOW_STEP_HIT_SPEED_MIN, "hit_speed_max": SHADOW_STEP_HIT_SPEED_MAX, "hit_curve_min": SHADOW_STEP_HIT_CURVE_MIN, "hit_curve_max": SHADOW_STEP_HIT_CURVE_MAX, "hit_force_min": SHADOW_STEP_HIT_FORCE_MIN, "hit_force_max": SHADOW_STEP_HIT_FORCE_MAX, "min_hit_speed": SHADOW_STEP_MIN_HIT_SPEED, "hit_gold": SHADOW_STEP_HIT_GOLD, "airborne_gold_mult": SHADOW_STEP_AIRBORNE_GOLD_MULT, "shake_amount_base": SHADOW_HIT_SHAKE_AMOUNT_BASE, "shake_amount_center_bonus": SHADOW_HIT_SHAKE_AMOUNT_CENTER_BONUS, "shake_intensity_base": SHADOW_HIT_SHAKE_INTENSITY_BASE, "shake_intensity_center_bonus": SHADOW_HIT_SHAKE_INTENSITY_CENTER_BONUS, "particle_intensity_base": SHADOW_HIT_PARTICLE_INTENSITY_BASE, "particle_intensity_center_bonus": SHADOW_HIT_PARTICLE_INTENSITY_CENTER_BONUS, "energy_scale_base": SHADOW_HIT_ENERGY_SCALE_BASE, "energy_scale_center_bonus": SHADOW_HIT_ENERGY_SCALE_CENTER_BONUS, "energy_intensity_base": SHADOW_HIT_ENERGY_INTENSITY_BASE, "energy_intensity_center_bonus": SHADOW_HIT_ENERGY_INTENSITY_CENTER_BONUS}
func apply_blade_rush_ball_motion(fps_scale: float, scene: Dictionary, context: Dictionary, deps: Dictionary) -> Dictionary:
	return ViperSkillBladeBallMotionRuntime.apply_motion(self, fps_scale, scene, context, deps, {"projectile_speed": BLADE_PROJECTILE_SPEED, "trail_max": BLADE_TRAIL_MAX, "followup_trail_max": BLADE_FOLLOWUP_TRAIL_MAX, "hitbox_height": BLADE_HITBOX_HEIGHT, "dark_hitbox_height": BLADE_DARK_HITBOX_HEIGHT, "fadeout_frames": BLADE_FADEOUT_FRAMES, "base_width": BLADE_BASE_WIDTH})
func apply_chaos_spear_ball_motion(fps_scale: float, scene: Dictionary, context: Dictionary, deps: Dictionary) -> Dictionary:
	return ViperSkillChaosSpearBallMotionRuntime.apply_motion(self, fps_scale, scene, context, deps, {"blackhole_frames": CHAOS_BLACKHOLE_FRAMES, "ingress_frames": CHAOS_INGRESS_FRAMES, "gold_tick_frames": CHAOS_GOLD_TICK_FRAMES, "gold_per_tick": CHAOS_GOLD_PER_TICK, "object_gold": CHAOS_OBJECT_GOLD, "pull_radius": CHAOS_PULL_RADIUS, "absorb_poll_frames": 5.4})
func apply_emp_strike_ball_motion(_fps_scale: float, scene: Dictionary, context: Dictionary, deps: Dictionary) -> Dictionary:
	return ViperSkillEmpStrikeBallMotionRuntime.apply_motion(self, scene, context, deps, _get_emp_strike_runtime_constants())
func _get_contact_runtime_constants() -> Dictionary: return {"core_flip": CORE_FLIP, "core_flip_dash_start_valid_after_msec": CORE_FLIP_DASH_START_VALID_AFTER_MSEC, "core_flip_dash_success_window_msec": CORE_FLIP_DASH_SUCCESS_WINDOW_MSEC, "phantom_kick_knockback_distance": PHANTOM_KICK_KNOCKBACK_DISTANCE, "phantom_kick_knockback_frames": PHANTOM_KICK_KNOCKBACK_FRAMES, "phantom_kick_knockback_decay": PHANTOM_KICK_KNOCKBACK_DECAY, "kick_guard_knockback_fire_base": KICK_GUARD_KNOCKBACK_FIRE_BASE, "kick_guard_distance_multiplier": KICK_GUARD_DISTANCE_MULTIPLIER, "kick_guard_knockback_frames": KICK_GUARD_KNOCKBACK_FRAMES, "kick_guard_knockback_decay": KICK_GUARD_KNOCKBACK_DECAY, "kick_guard_speed_reduction_pct": KICK_GUARD_BALL_SPEED_REDUCTION_PCT, "shadow_step_activation_valid_after_msec": SHADOW_STEP_ACTIVATION_VALID_AFTER_MSEC, "shadow_step_paddle_hit_window_msec": SHADOW_STEP_PADDLE_HIT_WINDOW_MSEC, "shadow_step_paddle_hit_padding": SHADOW_STEP_PADDLE_HIT_PADDING, "shadow_step_paddle_hit_source": SHADOW_STEP_PADDLE_HIT_SOURCE}
func register_player_ball_contact(deps: Dictionary = {}, _context: Dictionary = {}) -> void: ViperSkillContactRuntime.register_player_ball_contact(self, deps, _get_contact_runtime_constants())
func release_chaos_blackhole_from_hit(deps: Dictionary = {}, context: Dictionary = {}) -> bool:
	return _release_chaos_blackhole_from_hit_result(deps, context)
func _reset_core_flip_runtime(clear_window: bool = false) -> void:
	if clear_window:
		core_flip_consumed = true; core_flip_ready_msec = 0; core_flip_buffered_until_msec = 0; core_flip_last_dash_start_msec = CORE_FLIP_DASH_START_UNSET_MSEC
	core_flip_attack_active = false; core_flip_attack_phase = 0; core_flip_phase_frames = 0.0; core_flip_paddle_size = CORE_FLIP_DEFAULT_PADDLE_SIZE; core_flip_origin_center = Vector2.ZERO; core_flip_target_center = Vector2.ZERO; core_flip_apex_center = Vector2.ZERO; core_flip_visual_pos = Vector2.ZERO; core_flip_return_start_center = Vector2.ZERO; core_flip_kick_dir = 1; core_flip_ball_hit = false; core_flip_spin_angle_degrees = 0.0; core_flip_spin_sound_started = false; core_flip_kick_sound_played = false
	if clear_window:
		core_flip_dark_blade_handoff_frames = 0.0; core_flip_miss_text_timer = 0.0; core_flip_miss_text_pos = Vector2.ZERO
	core_flip_web_lines.clear()
func _is_core_flip_ready_window_active(now_msec: int) -> bool:
	var effective_msec: int = _resolve_runtime_perk_modal_effective_msec(now_msec)
	if core_flip_ready_msec <= 0 or core_flip_consumed or (core_flip_last_dash_start_msec > CORE_FLIP_DASH_START_VALID_AFTER_MSEC and core_flip_ready_msec < core_flip_last_dash_start_msec):
		return false
	if effective_msec > core_flip_ready_msec + CORE_FLIP_READY_WINDOW_MSEC:
		core_flip_ready_msec = 0; core_flip_buffered_until_msec = 0
		return false
	return true
func _has_viper_attack_motion_active(include_dive: bool = false) -> bool: return shadow_windup_frames > 0.0 or (include_dive and dive_active) or core_flip_attack_active or marshal_active or blade_motion_active or blade_projectile_active
func _get_skill_cost_with_fallback(skill_config: Object, skill_name: String, fallback_cost: float) -> float: var configured_cost: float = visibility_query.get_skill_cost(skill_config, skill_name); return configured_cost if configured_cost > 0.0 else fallback_cost
func _get_skill_cooldown_seconds_with_fallback(skill_config: Object, skill_name: String, fallback_seconds: float, reject_nonpositive: bool = true) -> float: var cooldown_seconds: float = float(skill_config.get_cooldown_seconds(skill_name)) if skill_config != null and skill_config.has_method("get_cooldown_seconds") else fallback_seconds; return fallback_seconds if reject_nonpositive and cooldown_seconds <= 0.0 else cooldown_seconds
func _can_activate_configured_skill(skill_config: Object, special_gauge: float, deps: Dictionary, skill_name: String, now_msec: int = -1) -> bool: return visibility_query.is_skill_equipped(skill_config, skill_name) and special_gauge >= visibility_query.get_skill_cost(skill_config, skill_name) and visibility_query.is_configured_skill_ready(skill_name, deps, now_msec)
func _has_lateral_skill_input(input_snapshot: Dictionary) -> bool: return bool(input_snapshot.get("left_pressed", false)) or bool(input_snapshot.get("right_pressed", false)) or abs(float(input_snapshot.get("direction", 0.0))) > 0.01
func _update_core_flip(delta: float, _player_pos: Vector2, special_gauge: float, config: Dictionary, deps: Dictionary) -> Dictionary:
	return ViperSkillCoreFlipRuntime.update_motion(self, delta, special_gauge, config, deps, {"core_flip": CORE_FLIP, "dark_blade": DARK_BLADE, "phase0_frames": CORE_FLIP_PHASE0_FRAMES, "phase1_frames": CORE_FLIP_PHASE1_FRAMES, "phase2_frames": CORE_FLIP_PHASE2_FRAMES, "phase3_frames": CORE_FLIP_PHASE3_FRAMES, "zigzag_leg_frames": CORE_FLIP_ZIGZAG_LEG_FRAMES, "zigzag_cling_frames": CORE_FLIP_ZIGZAG_CLING_FRAMES, "kick_trigger_y": CORE_FLIP_KICK_TRIGGER_Y, "hit_radius": CORE_FLIP_HIT_RADIUS, "speed_mult": CORE_FLIP_SPEED_MULT, "min_speed": CORE_FLIP_MIN_SPEED, "marshal_curve_frames": MARSHAL_KICK_CURVE_FRAMES, "marshal_curve_force": MARSHAL_KICK_CURVE_FORCE, "marshal_delay_frames": CORE_FLIP_MARSHAL_DELAY_FRAMES, "hit_shake_amount": CORE_FLIP_HIT_SHAKE_AMOUNT, "hit_shake_intensity": CORE_FLIP_HIT_SHAKE_INTENSITY, "hit_pulse_intensity": CORE_FLIP_HIT_PULSE_INTENSITY, "hit_pulse_kind": CORE_FLIP_HIT_PULSE_KIND, "hit_motion_count": CORE_FLIP_HIT_MOTION_PARTICLE_COUNT, "hit_motion_spread": CORE_FLIP_HIT_MOTION_PARTICLE_SPREAD, "hit_motion_kind": CORE_FLIP_HIT_MOTION_PARTICLE_KIND, "hit_motion_chance": CORE_FLIP_HIT_MOTION_PARTICLE_CHANCE, "hit_motion_life_min": CORE_FLIP_HIT_MOTION_PARTICLE_LIFE_MIN, "hit_motion_life_max": CORE_FLIP_HIT_MOTION_PARTICLE_LIFE_MAX, "hit_gold": CORE_FLIP_HIT_GOLD, "dark_blade_handoff_frames": CORE_FLIP_DARK_BLADE_HANDOFF_FRAMES, "miss_text_frames": CORE_FLIP_MISS_TEXT_FRAMES, "apex_offset_y": CORE_FLIP_APEX_OFFSET_Y})
func consume_phantom_kick_knockback(ball_pos: Vector2, boss_pos: Vector2, boss_width: float, deps: Dictionary = {}) -> Dictionary: return ViperSkillContactRuntime.consume_phantom_kick_knockback(self, ball_pos, boss_pos, boss_width, deps, _get_contact_runtime_constants())
func consume_kick_skill_knockback(ball_pos: Vector2, boss_pos: Vector2, boss_width: float, context: Dictionary, deps: Dictionary = {}) -> Dictionary: return ViperSkillContactRuntime.consume_kick_skill_knockback(self, ball_pos, boss_pos, boss_width, context, deps, _get_contact_runtime_constants())
func consume_kick_guard_speed_reduction(ball_vel: Vector2, context: Dictionary, deps: Dictionary = {}) -> Dictionary: return ViperSkillContactRuntime.consume_kick_guard_speed_reduction(self, ball_vel, context, deps, _get_contact_runtime_constants())
func _is_stage2_speed_defense_boss_immune(context: Dictionary = {}, deps: Dictionary = {}) -> bool:
	return visibility_query.is_stage2_speed_defense_boss_immune(context, deps)
func apply_shadow_step_paddle_hit(ball_vel: Vector2, context: Dictionary, deps: Dictionary = {}) -> Dictionary: return ViperSkillContactRuntime.apply_shadow_step_paddle_hit(self, ball_vel, context, deps, _get_contact_runtime_constants())
func _clear_shadow_kick_ready() -> void: shadow_kick_ready = false; shadow_kick_ready_frames = 0.0
func _get_draw_runtime_constants() -> Dictionary: return {"dive_shockwave_frames": DIVE_SHOCKWAVE_FRAMES, "dive_jetpack_max_height": DIVE_JETPACK_MAX_HEIGHT, "dive_hit_text_frames": DIVE_HIT_TEXT_FRAMES, "dual_glitch_dive_telegraph_frames": DUAL_GLITCH_DIVE_TELEGRAPH_FRAMES, "dive_hit_text_float_y": DIVE_HIT_TEXT_FLOAT_Y, "ignition_aura_effect_sheet_path": IGNITION_AURA_EFFECT_SHEET_PATH, "ignition_aura_effect_sheet_cols": IGNITION_AURA_EFFECT_SHEET_COLS, "ignition_aura_effect_sheet_rows": IGNITION_AURA_EFFECT_SHEET_ROWS, "ignition_aura_effect_frame_interval_msec": IGNITION_AURA_EFFECT_FRAME_INTERVAL_MSEC, "ignition_timer_bar_size": IGNITION_TIMER_BAR_SIZE, "ignition_timer_bar_margin": IGNITION_TIMER_BAR_MARGIN, "ignition_timer_stack_spacing": IGNITION_TIMER_STACK_SPACING, "ignition_timer_stack_key": IGNITION_TIMER_STACK_KEY, "dual_glitch_startup_frames": DUAL_GLITCH_STARTUP_FRAMES, "dual_glitch_spawn_frames": DUAL_GLITCH_SPAWN_FRAMES, "dual_glitch_fade_frames": DUAL_GLITCH_FADE_FRAMES, "dual_glitch_evaporation_frames": DUAL_GLITCH_EVAPORATION_FRAMES, "dual_glitch_offset_padding": DUAL_GLITCH_OFFSET_PADDING, "dual_glitch_alpha": DUAL_GLITCH_ALPHA, "dual_glitch_wiggle_amplitude": DUAL_GLITCH_WIGGLE_AMPLITUDE, "dual_glitch_timer_bar_size": DUAL_GLITCH_TIMER_BAR_SIZE, "dual_glitch_timer_bar_margin": DUAL_GLITCH_TIMER_BAR_MARGIN, "dual_glitch_timer_stack_spacing": DUAL_GLITCH_TIMER_STACK_SPACING, "dual_glitch_timer_stack_key": DUAL_GLITCH_TIMER_STACK_KEY, "blade_base_width": BLADE_BASE_WIDTH, "blade_hitbox_height": BLADE_HITBOX_HEIGHT, "blade_dark_hitbox_height": BLADE_DARK_HITBOX_HEIGHT, "blade_fadeout_frames": BLADE_FADEOUT_FRAMES, "blade_rest_frames": BLADE_REST_FRAMES, "blade_dark_rest_frames": BLADE_DARK_REST_FRAMES, "nerve_dash_frames": NERVE_STRIKE_DASH_FRAMES, "nerve_return_hit_frames": NERVE_STRIKE_RETURN_HIT_FRAMES, "nerve_return_miss_frames": NERVE_STRIKE_RETURN_MISS_FRAMES, "nerve_slash_vfx_frames": NERVE_STRIKE_SLASH_VFX_FRAMES, "dual_glitch_nerve_stagger_frames": DUAL_GLITCH_NERVE_STAGGER_FRAMES, "dual_glitch_nerve_slash_frames": DUAL_GLITCH_NERVE_SLASH_FRAMES, "nerve_miss_text_frames": NERVE_STRIKE_MISS_TEXT_FRAMES, "nerve_miss_text_float_y": NERVE_STRIKE_MISS_TEXT_FLOAT_Y, "core_flip_phase0_frames": CORE_FLIP_PHASE0_FRAMES, "core_flip_phase2_frames": CORE_FLIP_PHASE2_FRAMES, "core_flip_miss_text_frames": CORE_FLIP_MISS_TEXT_FRAMES, "core_flip_miss_text_float_y": CORE_FLIP_MISS_TEXT_FLOAT_Y, "viper_hit_particle_glow_size_threshold": VIPER_HIT_PARTICLE_GLOW_SIZE_THRESHOLD, "marshal_dmk_freeze_frames": MARSHAL_KICK_DMK_FREEZE_FRAMES, "marshal_dmk_text_frames": MARSHAL_KICK_DMK_TEXT_FRAMES, "shadow_step_hologram_frames": SHADOW_STEP_HOLOGRAM_FRAMES, "viper_hologram_base_visual_size": VIPER_HOLOGRAM_BASE_VISUAL_SIZE, "viper_hologram_base_paddle_width": VIPER_HOLOGRAM_BASE_PADDLE_WIDTH, "viper_hologram_feet_offset": VIPER_HOLOGRAM_FEET_OFFSET, "shadow_step_starburst_frames": SHADOW_STEP_STARBURST_FRAMES, "chaos_startup_frames": CHAOS_STARTUP_FRAMES, "chaos_travel_frames": CHAOS_TRAVEL_FRAMES, "chaos_impact_frames": CHAOS_IMPACT_FRAMES, "chaos_blackhole_frames": CHAOS_BLACKHOLE_FRAMES, "chaos_fade_frames": CHAOS_FADE_FRAMES, "chaos_fx_disk_height": CHAOS_FX_DISK_HEIGHT, "chaos_visual_length": CHAOS_VISUAL_LENGTH}
func draw(canvas: CanvasItem, shake_offset: Vector2 = Vector2.ZERO, node_fx_layout: Dictionary = {}, timer_stack: Object = null, perf_logger: Object = null, effect_lod_scale: float = 1.0) -> void: ViperSkillDrawRuntime.draw(self, canvas, shake_offset, node_fx_layout, timer_stack, perf_logger, effect_lod_scale, _get_draw_runtime_constants())
# Venom Edge runtime trigger for the behind-boss eye-slash strike.
func trigger_venom_edge_strike() -> void: venom_edge_strike_active = true; venom_edge_strike_elapsed_frames = 0.0
# Post-arrival stationary hold; strike state overrides it in the renderer.
func start_venom_edge_stationary() -> void: venom_edge_stationary_active = true
func end_venom_edge_stationary() -> void: venom_edge_stationary_active = false
func _clear_phantom_kick_chain_window() -> void: marshal_phantom_allowed = false; marshal_from_shadow_step_chain = false; marshal_from_core_flip_chain = false; _clear_double_marshal_ready_window(); _clear_marshal_first_hit_pending()
func _can_start_chaos_spear(special_gauge: float, config: Dictionary, deps: Dictionary, now_msec: int) -> bool: return ViperSkillChaosSpearRuntime.can_start(self, special_gauge, config, deps, now_msec, {"skill_name": CHAOS_SPEAR})
func _start_chaos_spear(player_pos: Vector2, special_gauge: float, config: Dictionary, deps: Dictionary, now_msec: int) -> Dictionary: return ViperSkillChaosSpearRuntime.start(self, player_pos, special_gauge, config, deps, now_msec, {"skill_name": CHAOS_SPEAR, "cooldown_seconds": 30.0})
func _release_chaos_blackhole(early_hit: bool, context: Dictionary, deps: Dictionary) -> void:
	if chaos_state != "blackhole":
		return
	ViperChaosBlackholeOverlapRegistry.unregister_blackhole(self)
	if early_hit:
		# 히트 경로가 이 프레임에 skip=false와 공 속도를 직접 쓰므로 소유권을 즉시 끊는다.
		# 남겨두면 같은 프레임에 다른 시스템(포세이돈 캡처 등)이 플래그를 잡았을 때
		# 다음 ball 패스의 자가 해제가 남의 홀드를 풀어버릴 수 있다.
		chaos_release_pending = false; chaos_release_velocity = Vector2.ZERO; chaos_ball_motion_owned = false
	else:
		var current_vel: Vector2 = _get_vector2(context.get("ball_vel", Vector2.ZERO), Vector2.ZERO); var release_speed: float = max(max(16.0, 8.0 * 2.0), current_vel.length() * 1.6); var release_angle: float = randf_range(0.0, TAU)
		chaos_release_velocity = Vector2(cos(release_angle), sin(release_angle)) * release_speed; chaos_release_pending = true
	chaos_prev_ball_valid = false; chaos_blackhole_origin_valid = false; chaos_state = "fade"; chaos_phase_frames = 0.0
	if early_hit:
		chaos_cancel_flash_frames = 16.0
	audio_router.stop_chaos_phase_sounds(deps)
func register_chaos_blackhole_overlap(total_frames: float, overlap_radius: float) -> Dictionary:
	return ViperChaosBlackholeOverlapRegistry.register_blackhole(self, total_frames, overlap_radius)
func consume_overlapping_chaos_blackhole() -> void:
	if chaos_state != "blackhole":
		return
	chaos_release_pending = false; chaos_release_velocity = Vector2.ZERO; chaos_ball_motion_owned = false
	chaos_prev_ball_valid = false; chaos_blackhole_origin_valid = false; chaos_state = "fade"; chaos_phase_frames = 0.0
func _release_chaos_blackhole_from_hit_result(deps: Dictionary, context: Dictionary = {}) -> bool:
	if chaos_state != "blackhole":
		return false
	_release_chaos_blackhole(true, context, deps)
	return true
func _mark_result_released_chaos_hit(result: Dictionary, released: bool) -> Dictionary:
	if released:
		result["skip_ball_motion_step"] = false
	return result
func _reset_dual_glitch_runtime(clear_command: bool = false) -> void:
	dual_glitch_state = "idle"; dual_glitch_phase_frames = 0.0; dual_glitch_active_total_frames = DUAL_GLITCH_ACTIVE_FRAMES; dual_glitch_locked_player_x = 0.0; dual_glitch_locked_player_x_valid = false; dual_glitch_base_pos = Vector2.ZERO; dual_glitch_paddle_size = Vector2(155.0, 50.0)
	dual_glitch_clones.clear(); dual_glitch_clone_dive_entries.clear(); dual_glitch_fade_reason = ""; dual_glitch_start_msec = 0
	if clear_command:
		dual_glitch_cmd_buffer.clear()
func _reset_chaos_spear_runtime(clear_command: bool = false, deps: Dictionary = {}) -> void:
	ViperChaosBlackholeOverlapRegistry.unregister_blackhole(self)
	# 소유권 토큰은 "미소비 pending 해제를 와이프하는 fade-end 자연 reset"에서만
	# 살아남는다(clear_command=false + pending 잔존) — 연출 일시정지 창에서 update_ball이
	# 멈춘 채 만료->fade가 끝난 케이스로, 그때만 chaos가 공유 skip 플래그의 유일한
	# 소유자임이 보장된다. 명시적 라운드/컨텍스트 reset(clear_command=true)은 pending이
	# 막 armed된 직후라도 토큰을 끊어 자가 해제가 다른 소유자의 홀드나 새 서브를
	# 건드리지 못하게 하고, 잔류 플래그는 라운드 스냅샷 정규화(ball_round_state)가 치운다.
	if clear_command or not chaos_release_pending:
		chaos_ball_motion_owned = false
	audio_router.stop_all_chaos_spear_sounds(deps)
	chaos_state = "idle"; chaos_phase_frames = 0.0; chaos_origin = Vector2.ZERO; chaos_target = Vector2.ZERO; chaos_current = Vector2.ZERO; chaos_prev_ball_center = Vector2.ZERO; chaos_prev_ball_valid = false; chaos_blackhole_ball_origin = Vector2.ZERO; chaos_blackhole_origin_valid = false; chaos_base_radius = 52.0
	chaos_orbit_seed = 0.0; chaos_flight_angle = 0.0; chaos_impact_seed = 0.0; chaos_locked_player_x = 0.0; chaos_locked_player_x_valid = false; chaos_absorb_pulses.clear(); chaos_cancel_flash_frames = 0.0; chaos_absorb_poll_frames = 0.0; chaos_gold_ticks_paid = 0
	chaos_explosion_shaken = false; chaos_release_pending = false; chaos_release_velocity = Vector2.ZERO
	if clear_command:
		chaos_cmd_buffer.clear()
	fx_host_controller.hide_fx_host(chaos_fx_host)


static func _build_four_poisons_legacy_lane(lane_id: String) -> Array:
	var values: Array = [0]
	for level in range(1, RuntimePerkProgression.get_authored_max_level("four_poisons") + 1):
		values.append(RuntimePerkProgression.get_int_value("four_poisons", lane_id, level))
	return values


static func _build_four_poisons_legacy_clone_hp_lane() -> Array:
	var values: Array = [RuntimePerkProgression.get_int_value("four_poisons", "clone_hp", 0)]
	for level in range(1, RuntimePerkProgression.get_authored_max_level("four_poisons") + 1):
		values.append(RuntimePerkProgression.get_int_value("four_poisons", "clone_hp", level))
	return values


static func _four_poisons_legacy_step(lane_id: String) -> int:
	var authored_max := RuntimePerkProgression.get_authored_max_level("four_poisons")
	return RuntimePerkProgression.get_int_value("four_poisons", lane_id, authored_max + 1) - RuntimePerkProgression.get_int_value("four_poisons", lane_id, authored_max)


static func _four_poisons_legacy_cap(lane_id: String) -> int:
	return RuntimePerkProgression.get_int_value("four_poisons", lane_id, 10000)


func _get_four_poisons_scaled_pct(deps: Dictionary, values: Array, cap: int, per_extra_level: int) -> int: return skill_scaling.get_four_poisons_scaled_pct(visibility_query.get_runtime_skill_level(deps, "four_poisons"), values, cap, per_extra_level)
func _is_dual_glitch_clone_replication_active(deps: Dictionary) -> bool: return dual_glitch_state == "active" and RuntimePerkProgression.get_int_value("four_poisons", "clone_replication", visibility_query.get_runtime_skill_level(deps, "four_poisons")) > 0
func _enter_dual_glitch_fade(reason: String) -> void:
	if dual_glitch_state == "fade":
		return
	dual_glitch_state = "fade"; dual_glitch_phase_frames = 0.0; dual_glitch_locked_player_x_valid = false; dual_glitch_fade_reason = reason
func get_dual_glitch_clone_rects(context: Dictionary = {}, collision_only: bool = true) -> Array:
	if not context.is_empty():
		dual_glitch_base_pos = _get_vector2(context.get("player_pos", dual_glitch_base_pos), dual_glitch_base_pos); dual_glitch_paddle_size = _get_vector2(context.get("player_paddle_size", dual_glitch_paddle_size), dual_glitch_paddle_size)
	var rects: Array = []
	for entry_value in _get_dual_glitch_clone_rect_entries(collision_only, not collision_only):
		if entry_value is Dictionary:
			var entry: Dictionary = entry_value
			rects.append(entry.get("rect", Rect2()))
	return rects
func _get_dual_glitch_clone_rect_entries(collision_only: bool, include_evaporating: bool) -> Array:
	return visibility_query.get_dual_glitch_clone_rect_entries(self, collision_only, include_evaporating, DUAL_GLITCH_EVAPORATION_FRAMES, DUAL_GLITCH_OFFSET_PADDING)
func apply_dual_glitch_clone_ball_hit(context: Dictionary = {}, _deps: Dictionary = {}) -> Dictionary:
	if not (dual_glitch_state in ["active", "fade"]):
		return {"hit": false}
	var clone_index: int = int(context.get("viper_dual_glitch_clone_index", -1))
	if clone_index < 0 or clone_index >= dual_glitch_clones.size():
		return {"hit": false}
	var clone_value: Variant = dual_glitch_clones[clone_index]
	if not (clone_value is Dictionary):
		return {"hit": false}
	var clone: Dictionary = clone_value
	if not visibility_query.is_dual_glitch_clone_alive(clone):
		return {"hit": false}
	var hp: int = max(0, int(clone.get("hp", 0)) - 1)
	clone["hp"] = hp
	var destroyed := hp <= 0
	if destroyed:
		clone["collision_enabled"] = false; clone["evaporation_frames"] = 0.0
	dual_glitch_clones[clone_index] = clone
	if destroyed and not visibility_query.has_living_dual_glitch_clone(dual_glitch_clones):
		_enter_dual_glitch_fade("destroyed")
	return {"hit": true, "clone_destroyed": destroyed, "clone_hp": hp}
func _reset_ignition_aura_hold() -> void: ignition_hold_start_msec = 0; ignition_hold_ratio = 0.0; ignition_hold_player_pos = Vector2.ZERO; ignition_hold_paddle_size = Vector2(155.0, 50.0)
func _set_runtime_ignition_aura_bonus(deps: Dictionary, active: bool) -> void:
	var runtime_perk_state: Object = deps.get("runtime_perk_state", null)
	if runtime_perk_state != null and runtime_perk_state.has_method("set_viper_ignition_aura_active"):
		var state_changed := not runtime_perk_state.has_method("is_viper_ignition_aura_active") or bool(runtime_perk_state.is_viper_ignition_aura_active()) != active
		runtime_perk_state.set_viper_ignition_aura_active(active)
		if state_changed and runtime_perk_state.has_method("refresh_viper_ignition_aura_dynamic_effects"):
			runtime_perk_state.refresh_viper_ignition_aura_dynamic_effects(deps.get("registry", null), deps.get("owner", null))
func _get_emp_strike_runtime_constants() -> Dictionary: return {"skill_name": DIVE_STRIKE, "gauge_cost": DIVE_GAUGE_COST, "cooldown_seconds": 70.0, "prep_frames": DIVE_PREP_FRAMES, "speed": DIVE_SPEED, "shockwave_height": DIVE_SHOCKWAVE_HEIGHT, "shockwave_frames": DIVE_SHOCKWAVE_FRAMES, "shockwave_base_max_radius": DIVE_SHOCKWAVE_BASE_MAX_RADIUS, "shockwave_ring_half_thickness": DIVE_SHOCKWAVE_RING_HALF_THICKNESS, "particle_limit": DIVE_PARTICLE_LIMIT, "jetpack_max_height": DIVE_JETPACK_MAX_HEIGHT, "player_collision_cooldown": DIVE_PLAYER_COLLISION_COOLDOWN, "hit_text_frames": DIVE_HIT_TEXT_FRAMES, "hit_gold": 20, "slip_duration_min": DIVE_SLIP_DURATION_MIN, "slip_duration_max": DIVE_SLIP_DURATION_MAX, "slip_speed": DIVE_SLIP_SPEED, "dual_glitch_dive_stagger_frames": DUAL_GLITCH_DIVE_STAGGER_FRAMES, "prep_reduction_values": FOUR_POISONS_PREP_REDUCTION_PCT_BY_LEVEL, "prep_reduction_cap": FOUR_POISONS_PREP_REDUCTION_PCT_CAP, "prep_reduction_per_extra": FOUR_POISONS_PREP_REDUCTION_PCT_PER_EXTRA_LEVEL, "sleep_pct_values": FOUR_POISONS_EMP_SLEEP_PCT_BY_LEVEL, "sleep_pct_cap": FOUR_POISONS_EMP_SLEEP_PCT_CAP, "sleep_pct_per_extra": FOUR_POISONS_EMP_SLEEP_PCT_PER_EXTRA_LEVEL, "debug_emp": DEBUG_EMP}
func _start_dive_strike(player_pos: Vector2, special_gauge: float, config: Dictionary, deps: Dictionary, now_msec: int) -> Dictionary:
	return ViperSkillEmpStrikeRuntime.start_strike(self, player_pos, special_gauge, config, deps, now_msec, _get_emp_strike_runtime_constants())
func _update_dive_strike(delta: float, player_pos: Vector2, special_gauge: float, config: Dictionary, deps: Dictionary) -> Dictionary:
	return ViperSkillEmpStrikeRuntime.update_strike(self, delta, player_pos, special_gauge, config, deps, _get_emp_strike_runtime_constants())
func _start_dive_slip_for_height(ball_pos: Vector2, context: Dictionary, deps: Dictionary, height_snapshot: float, max_refresh: bool) -> void:
	ViperSkillEmpStrikeRuntime.start_slip_for_height(self, ball_pos, context, deps, height_snapshot, max_refresh, _get_emp_strike_runtime_constants())
func apply_emp_slip_boss_motion(boss_pos: Vector2, context: Dictionary, fps_scale: float) -> Dictionary: return ViperSkillEmpStrikeRuntime.apply_slip_boss_motion(self, boss_pos, context, fps_scale)
func _reset_dive_runtime(clear_hold: bool = false) -> void:
	ViperSkillEmpStrikeRuntime.reset_runtime(self, clear_hold, _get_emp_strike_runtime_constants())
func _reset_dive_hold() -> void: ViperSkillEmpStrikeRuntime.reset_hold(self)
func _play_dive_prep_sound(deps: Dictionary) -> void: audio_router.play_dive_prep_sound(deps)
func _play_dive_strike_sound(deps: Dictionary) -> void: audio_router.play_dive_strike_sound(deps)
func _get_nerve_strike_runtime_constants() -> Dictionary: return {"skill_name": NERVE_STRIKE, "gauge_cost": 90.0, "cooldown_base": 35.0, "target_y_offset": NERVE_STRIKE_TARGET_Y_OFFSET, "dash_frames": NERVE_STRIKE_DASH_FRAMES, "tracking_end_ratio": NERVE_STRIKE_TRACKING_END_RATIO, "tracking_strength": NERVE_STRIKE_TRACKING_STRENGTH, "hit_radius": NERVE_STRIKE_HIT_RADIUS, "hit_gold": NERVE_STRIKE_HIT_GOLD, "miss_text_frames": NERVE_STRIKE_MISS_TEXT_FRAMES, "slash_hit_frames": NERVE_STRIKE_SLASH_HIT_FRAMES, "slash_miss_frames": NERVE_STRIKE_SLASH_MISS_FRAMES, "slash_trigger_ratio": NERVE_STRIKE_SLASH_TRIGGER_RATIO, "slash_vfx_frames": NERVE_STRIKE_SLASH_VFX_FRAMES, "return_hit_frames": NERVE_STRIKE_RETURN_HIT_FRAMES, "return_miss_frames": NERVE_STRIKE_RETURN_MISS_FRAMES, "confusion_frames": NERVE_STRIKE_CONFUSION_FRAMES, "venom_confusion_values": FOUR_POISONS_VENOM_CONFUSION_PCT_BY_LEVEL, "venom_confusion_cap": FOUR_POISONS_VENOM_CONFUSION_PCT_CAP, "venom_confusion_per_extra": FOUR_POISONS_VENOM_CONFUSION_PCT_PER_EXTRA_LEVEL, "dual_glitch_nerve_stagger_frames": DUAL_GLITCH_NERVE_STAGGER_FRAMES}
func _start_nerve_strike(player_pos: Vector2, special_gauge: float, config: Dictionary, deps: Dictionary, now_msec: int) -> Dictionary:
	return ViperSkillNerveStrikeRuntime.start_strike(self, player_pos, special_gauge, config, deps, now_msec, _get_nerve_strike_runtime_constants())
func _update_nerve_strike(delta: float, player_pos: Vector2, special_gauge: float, config: Dictionary, deps: Dictionary) -> Dictionary:
	return ViperSkillNerveStrikeRuntime.update_strike(self, delta, player_pos, special_gauge, config, deps, _get_nerve_strike_runtime_constants())
func _enter_nerve_strike_return_phase(config: Dictionary, deps: Dictionary) -> void: ViperSkillNerveStrikeRuntime.enter_return_phase(self, config, deps)
func _reset_nerve_strike_runtime(clear_clones: bool = false) -> void: ViperSkillNerveStrikeRuntime.reset_runtime(self, clear_clones)
func _get_four_poisons_additive_cooldown_seconds(skill_name: String, skill_config: Object, deps: Dictionary, fallback_base_seconds: float) -> float: return skill_scaling.get_four_poisons_additive_cooldown_seconds(skill_name, skill_config, fallback_base_seconds, visibility_query.get_runtime_skill_level(deps, "four_poisons"), FOUR_POISONS_COOLDOWN_REDUCTION_PCT_BY_LEVEL, FOUR_POISONS_COOLDOWN_REDUCTION_PCT_CAP, FOUR_POISONS_COOLDOWN_REDUCTION_PCT_PER_EXTRA_LEVEL, NERVE_STRIKE, DIVE_STRIKE, CHAOS_SPEAR, DUAL_GLITCH)
func _apply_nerve_strike_confusion(deps: Dictionary) -> void: ViperSkillNerveStrikeRuntime.apply_confusion(self, deps, _get_nerve_strike_runtime_constants())
func _get_nerve_strike_boss_center(config: Dictionary) -> Vector2: return ViperSkillNerveStrikeRuntime.get_boss_center(config)
func _spawn_nerve_strike_slash_feedback(center: Vector2, deps: Dictionary) -> void: ViperSkillNerveStrikeRuntime.spawn_slash_feedback(self, center, deps)
func _can_start_dark_blade_from_window(special_gauge: float, config: Dictionary, deps: Dictionary) -> bool:
	if not dark_blade_window or blade_motion_active or blade_projectile_active or chaos_state == "startup" or not bool(config.get("ball_active", true)) or not (visibility_query.is_viper_airborne(deps) or (core_flip_attack_active and core_flip_ball_hit) or core_flip_dark_blade_handoff_frames > 0.0 or marshal_active) or visibility_query.is_control_locked(deps):
		return false
	var skill_config: Object = visibility_query.get_viper_skill_config(deps)
	return visibility_query.is_skill_equipped(skill_config, DARK_BLADE) and special_gauge >= _get_blade_skill_cost(skill_config, deps, DARK_BLADE) and visibility_query.is_configured_skill_ready(DARK_BLADE, deps, -1)
func _trigger_orb_gauge_spin(deps: Dictionary, now_msec: int) -> void:
	var orb_hud_state: Object = deps.get("orb_hud_state", null)
	if orb_hud_state != null and orb_hud_state.has_method("trigger_gauge_spin"):
		orb_hud_state.trigger_gauge_spin(now_msec)
func _trigger_configured_skill_cooldown(skill_name: String, skill_config: Object, deps: Dictionary, now_msec: int) -> void:
	var skill_state: Object = visibility_query.get_viper_skill_state(deps)
	if skill_state != null and skill_state.has_method("trigger_configured_cooldown"):
		skill_state.trigger_configured_cooldown(skill_name, now_msec, skill_config)
func _get_blade_motion_runtime_constants() -> Dictionary: return {"blade_rush": BLADE_RUSH, "dark_blade": DARK_BLADE, "marshal_kick": MARSHAL_KICK, "phantom_kick": PHANTOM_KICK, "spin_frames": BLADE_SPIN_FRAMES, "decel_frames": BLADE_DECEL_FRAMES, "rest_frames": BLADE_REST_FRAMES, "dark_rest_frames": BLADE_DARK_REST_FRAMES, "dark_spin_mult": BLADE_DARK_SPIN_MULT, "dark_time_mult": BLADE_DARK_TIME_MULT, "normal_spin_turns": BLADE_NORMAL_SPIN_TURNS, "dark_spin_turns": BLADE_DARK_SPIN_TURNS, "projectile_speed": BLADE_PROJECTILE_SPEED, "base_width": BLADE_BASE_WIDTH, "base_range": BLADE_BASE_RANGE, "hitbox_height": BLADE_HITBOX_HEIGHT, "dark_hitbox_height": BLADE_DARK_HITBOX_HEIGHT, "fadeout_frames": BLADE_FADEOUT_FRAMES, "trail_max": BLADE_TRAIL_MAX, "followup_trail_max": BLADE_FOLLOWUP_TRAIL_MAX, "followup_start_y_offset": BLADE_FOLLOWUP_START_Y_OFFSET, "combo_delay_frames": BLADE_COMBO_DELAY_FRAMES, "dark_window_frames": DARK_BLADE_WINDOW_FRAMES, "dark_default_ball_size": DARK_BLADE_DEFAULT_BALL_SIZE, "hit_gold": BLADE_HIT_GOLD, "air_max_ball_speed": AIR_BLADE_MAX_BALL_SPEED, "dark_max_ball_speed": DARK_BLADE_MAX_BALL_SPEED, "air_hit_speed_mult": AIR_BLADE_HIT_SPEED_MULT, "dark_hit_speed_mult": DARK_BLADE_HIT_SPEED_MULT, "air_curve_frames": AIR_BLADE_CURVE_FRAMES, "air_curve_force": AIR_BLADE_CURVE_FORCE, "air_curve_min_climb_deg": AIR_BLADE_CURVE_MIN_CLIMB_DEG, "bank_shot_launch_speed_divisor": BLADE_BANK_SHOT_LAUNCH_SPEED_DIVISOR, "bank_shot_upward_ratio_min": BLADE_BANK_SHOT_UPWARD_RATIO_MIN, "bank_shot_upward_ratio_max": BLADE_BANK_SHOT_UPWARD_RATIO_MAX, "bank_shot_center_deadzone": BLADE_BANK_SHOT_CENTER_DEADZONE, "bank_shot_full_curve_edge": BLADE_BANK_SHOT_FULL_CURVE_EDGE, "bank_shot_min_curve_strength": BLADE_BANK_SHOT_MIN_CURVE_STRENGTH, "air_hit_shake_amount": AIR_BLADE_HIT_SHAKE_AMOUNT, "dark_hit_shake_amount": DARK_BLADE_HIT_SHAKE_AMOUNT, "air_hit_shake_intensity": AIR_BLADE_HIT_SHAKE_INTENSITY, "dark_hit_shake_intensity": DARK_BLADE_HIT_SHAKE_INTENSITY, "air_hit_pulse_kind": AIR_BLADE_HIT_PULSE_KIND, "dark_hit_pulse_kind": DARK_BLADE_HIT_PULSE_KIND, "air_hit_pulse_intensity": AIR_BLADE_HIT_PULSE_INTENSITY, "dark_hit_pulse_intensity": DARK_BLADE_HIT_PULSE_INTENSITY, "air_fallback_hit_color": AIR_BLADE_FALLBACK_HIT_COLOR, "dark_fallback_hit_color": DARK_BLADE_FALLBACK_HIT_COLOR, "air_fallback_particle_intensity": AIR_BLADE_FALLBACK_PARTICLE_INTENSITY, "dark_fallback_particle_intensity": DARK_BLADE_FALLBACK_PARTICLE_INTENSITY, "air_fallback_explosion_scale": AIR_BLADE_FALLBACK_EXPLOSION_SCALE, "dark_fallback_explosion_scale": DARK_BLADE_FALLBACK_EXPLOSION_SCALE, "air_fallback_explosion_intensity": AIR_BLADE_FALLBACK_EXPLOSION_INTENSITY, "dark_fallback_explosion_intensity": DARK_BLADE_FALLBACK_EXPLOSION_INTENSITY, "player_collision_cooldown": BLADE_HIT_PLAYER_COLLISION_COOLDOWN, "amp_followup_width_scale": BLADE_AMP_FOLLOWUP_WIDTH_SCALE, "amp_followup_range_scale": BLADE_AMP_FOLLOWUP_RANGE_SCALE, "amp_followup_hit_speed_scale": BLADE_AMP_FOLLOWUP_HIT_SPEED_SCALE, "amp_followup_min_width": BLADE_AMP_FOLLOWUP_MIN_WIDTH, "dual_glitch_replica_min_scale": BLADE_DUAL_GLITCH_REPLICA_MIN_SCALE, "dual_glitch_replica_hit_speed_scale": BLADE_DUAL_GLITCH_REPLICA_HIT_SPEED_SCALE, "prep_fall_speed": BLADE_PREP_FALL_SPEED, "airborne_move_bonus_max": BLADE_AIRBORNE_MOVE_BONUS_MAX, "jetpack_max_height": BLADE_JETPACK_MAX_HEIGHT, "dark_post_fire_lateral_scale": BLADE_DARK_POST_FIRE_LATERAL_SCALE, "combo_pop_min_offset": BLADE_COMBO_POP_MIN_OFFSET, "combo_pop_extra": BLADE_COMBO_POP_EXTRA, "dark_auto_fire_start_frames": DARK_BLADE_AUTO_FIRE_START_FRAMES, "dark_auto_fire_end_frames": DARK_BLADE_AUTO_FIRE_END_FRAMES, "dark_auto_fire_near_y": DARK_BLADE_AUTO_FIRE_NEAR_Y, "air_rise_frames": BLADE_AIR_RISE_FRAMES, "dark_rise_frames": BLADE_DARK_RISE_FRAMES, "air_jump_peak": BLADE_AIR_JUMP_PEAK, "dark_jump_peak": BLADE_DARK_JUMP_PEAK, "marshal_ready_frames": MARSHAL_KICK_READY_FRAMES}
func _start_blade_motion(player_pos: Vector2, special_gauge: float, config: Dictionary, deps: Dictionary, dark_mode: bool, now_msec: int, trigger_cooldown: bool = true, pop_up_from_combo: bool = false) -> Dictionary: return ViperSkillBladeMotionRuntime.start_motion(self, player_pos, special_gauge, config, deps, dark_mode, now_msec, trigger_cooldown, pop_up_from_combo, _get_blade_motion_runtime_constants())
func _enter_blade_spin_phase() -> void: ViperSkillBladeMotionRuntime.enter_spin_phase(self)
func _reset_blade_motion_combo_windows() -> void: ViperSkillBladeMotionRuntime.reset_combo_windows(self)
func _open_dark_blade_start_window() -> void: ViperSkillBladeMotionRuntime.open_dark_blade_start_window(self, _get_blade_motion_runtime_constants())
func _update_blade_motion(delta: float, player_pos: Vector2, special_gauge: float, config: Dictionary, deps: Dictionary) -> Dictionary: return ViperSkillBladeMotionRuntime.update_motion(self, delta, player_pos, special_gauge, config, deps, _get_blade_motion_runtime_constants())
func _launch_blade_projectile(player_pos: Vector2, config: Dictionary, deps: Dictionary) -> void: ViperSkillBladeMotionRuntime.launch_projectile(self, player_pos, config, deps, _get_blade_motion_runtime_constants())
func _reset_primary_blade_projectile_runtime_state() -> void: ViperSkillBladeMotionRuntime.reset_primary_projectile_runtime_state(self)
func _apply_blade_hit(scene: Dictionary, context: Dictionary, deps: Dictionary, dark_mode: bool, allow_gold: bool, allow_followup: bool, allow_combo: bool, hit_speed_scale: float) -> Dictionary: return ViperSkillBladeMotionRuntime.apply_hit(self, scene, context, deps, dark_mode, allow_gold, allow_followup, allow_combo, hit_speed_scale, _get_blade_motion_runtime_constants())
func _append_blade_followup_projectile(pos: Vector2, start_y: float, target_y: float, width: float, dark_mode: bool, hit_speed_scale: float, extra_fields: Dictionary) -> void: ViperSkillBladeMotionRuntime.append_followup_projectile(self, pos, start_y, target_y, width, dark_mode, hit_speed_scale, extra_fields)
func _destroy_blade_stage2_rocks(blade_rect: Rect2, deps: Dictionary, context: Dictionary) -> int: return ViperSkillBladeMotionRuntime.destroy_stage2_rocks(blade_rect, deps, context)
func _get_blade_skill_cost(skill_config: Object, deps: Dictionary, skill_name: String) -> float: return ViperSkillBladeMotionRuntime.get_skill_cost(self, skill_config, deps, skill_name, _get_blade_motion_runtime_constants())
func _register_ball_hit_pulse(ball_pos: Vector2, ball_vel: Vector2, deps: Dictionary, intensity: float, kind: String) -> bool: return particle_drawer.register_ball_hit_pulse(ball_pos, ball_vel, deps.get("ball_effects", null), intensity, kind)
func _spawn_fallback_hit_impact(ball_pos: Vector2, impact_velocity: Vector2, deps: Dictionary, hit_color: Color, particle_intensity: float, explosion_scale: float, explosion_intensity: float) -> void: particle_drawer.spawn_fallback_hit_impact(ball_pos, impact_velocity, deps.get("impact_effects", null), hit_color, particle_intensity, explosion_scale, explosion_intensity)
func _reset_blade_motion_only(deps: Dictionary = {}) -> void: ViperSkillBladeMotionRuntime.reset_motion_only(self, deps, _get_blade_motion_runtime_constants())
func _clear_blade_projectile() -> void: ViperSkillBladeMotionRuntime.clear_projectile(self, _get_blade_motion_runtime_constants())
func _get_marshal_kick_runtime_constants() -> Dictionary: return {"marshal_kick": MARSHAL_KICK, "phantom_kick": PHANTOM_KICK, "double_marshal_kick": DOUBLE_MARSHAL_KICK, "dark_blade": DARK_BLADE, "jump_frames": MARSHAL_KICK_JUMP_FRAMES, "cling_frames": MARSHAL_KICK_CLING_FRAMES, "charge_frames": MARSHAL_KICK_CHARGE_FRAMES, "reclimb_frames": MARSHAL_KICK_RECLIMB_FRAMES, "return_frames": MARSHAL_KICK_RETURN_FRAMES, "hit_radius": MARSHAL_KICK_HIT_RADIUS, "reclimb_threshold": MARSHAL_KICK_RECLIMB_THRESHOLD, "wall_inset": MARSHAL_KICK_WALL_INSET, "speed_mult": MARSHAL_KICK_SPEED_MULT, "min_speed": MARSHAL_KICK_MIN_SPEED, "double_speed_mult": MARSHAL_KICK_DOUBLE_SPEED_MULT, "double_min_speed": MARSHAL_KICK_DOUBLE_MIN_SPEED, "double_fast_mult": MARSHAL_KICK_DOUBLE_FAST_MULT, "shadow_chain_prep_mult": MARSHAL_KICK_SHADOW_CHAIN_PREP_MULT, "phantom_chain_prep_mult": MARSHAL_KICK_PHANTOM_CHAIN_PREP_MULT, "phantom_delay_frames": MARSHAL_KICK_PHANTOM_DELAY_FRAMES, "dmk_freeze_frames": MARSHAL_KICK_DMK_FREEZE_FRAMES, "dmk_text_frames": MARSHAL_KICK_DMK_TEXT_FRAMES, "curve_frames": MARSHAL_KICK_CURVE_FRAMES, "double_hit_curve_frames_mult": MARSHAL_DOUBLE_HIT_CURVE_FRAMES_MULT, "curve_force": MARSHAL_KICK_CURVE_FORCE, "impact_object_radius": MARSHAL_KICK_IMPACT_OBJECT_RADIUS, "trail_max": MARSHAL_KICK_TRAIL_MAX, "hit_shake_amount": MARSHAL_HIT_SHAKE_AMOUNT, "double_hit_shake_amount": MARSHAL_DOUBLE_HIT_SHAKE_AMOUNT, "hit_shake_intensity": MARSHAL_HIT_SHAKE_INTENSITY, "double_hit_shake_intensity": MARSHAL_DOUBLE_HIT_SHAKE_INTENSITY, "hit_particle_intensity": MARSHAL_HIT_PARTICLE_INTENSITY, "double_hit_particle_intensity": MARSHAL_DOUBLE_HIT_PARTICLE_INTENSITY, "hit_energy_scale": MARSHAL_HIT_ENERGY_SCALE, "double_hit_energy_scale": MARSHAL_DOUBLE_HIT_ENERGY_SCALE, "hit_pulse_kind": MARSHAL_HIT_PULSE_KIND, "double_hit_pulse_kind": MARSHAL_DOUBLE_HIT_PULSE_KIND, "hit_energy_intensity": MARSHAL_HIT_ENERGY_INTENSITY, "double_hit_energy_intensity": MARSHAL_DOUBLE_HIT_ENERGY_INTENSITY, "fallback_hit_color": MARSHAL_FALLBACK_HIT_COLOR, "player_collision_cooldown": MARSHAL_HIT_PLAYER_COLLISION_COOLDOWN, "hit_gold": MARSHAL_HIT_GOLD, "double_hit_gold": MARSHAL_DOUBLE_HIT_GOLD, "hit_motion_particle_count": MARSHAL_HIT_MOTION_PARTICLE_COUNT, "double_hit_motion_particle_count": MARSHAL_DOUBLE_HIT_MOTION_PARTICLE_COUNT, "hit_motion_spread": MARSHAL_HIT_MOTION_PARTICLE_SPREAD, "hit_motion_life_min": MARSHAL_HIT_MOTION_PARTICLE_LIFE_MIN, "hit_motion_life_max": MARSHAL_HIT_MOTION_PARTICLE_LIFE_MAX, "hit_motion_kind": MARSHAL_HIT_MOTION_PARTICLE_KIND, "hit_motion_chance": MARSHAL_HIT_MOTION_PARTICLE_CHANCE, "phantom_hit_particle_count": PHANTOM_HIT_PARTICLE_COUNT, "phantom_hit_particle_max_count": PHANTOM_HIT_PARTICLE_MAX_COUNT, "knockback_chance_cap": KICK_ENHANCE_KNOCKBACK_BALL_CHANCE_CAP, "knockback_fixed_pct": KICK_ENHANCE_KNOCKBACK_BALL_FIXED_PCT, "shadow_airborne_gold_mult": SHADOW_STEP_AIRBORNE_GOLD_MULT}
func _start_marshal_kick(skill_name: String, player_pos: Vector2, special_gauge: float, config: Dictionary, deps: Dictionary) -> Dictionary: return ViperSkillMarshalKickRuntime.start_kick(self, skill_name, player_pos, special_gauge, config, deps, _get_marshal_kick_runtime_constants())
func _update_marshal_kick(delta: float, player_pos: Vector2, special_gauge: float, config: Dictionary, deps: Dictionary) -> Dictionary: return ViperSkillMarshalKickRuntime.update_kick(self, delta, player_pos, special_gauge, config, deps, _get_marshal_kick_runtime_constants())
func _update_marshal_charge_phase(config: Dictionary, deps: Dictionary, result: Dictionary) -> Vector2: return ViperSkillMarshalKickRuntime.update_charge_phase(self, config, deps, result, _get_marshal_kick_runtime_constants())
func _enter_marshal_charge(config: Dictionary, deps: Dictionary) -> void: ViperSkillMarshalKickRuntime.enter_charge(self, config, deps)
func _enter_marshal_return(return_start_pos: Vector2) -> void: ViperSkillMarshalKickRuntime.enter_return(self, return_start_pos)
func _enter_marshal_freeze_phase(next_phase: int, deps: Dictionary) -> void: ViperSkillMarshalKickRuntime.enter_freeze_phase(self, next_phase, deps, _get_marshal_kick_runtime_constants())
func _reset_marshal_runtime_fields() -> void: ViperSkillMarshalKickRuntime.reset_runtime(self)
func _apply_shadow_step_hit(hit_center: Vector2, hit_size: Vector2, curve_dir: int, source: String, scene: Dictionary, context: Dictionary, deps: Dictionary) -> Dictionary: return ViperSkillShadowStepRuntime.apply_hit(self, hit_center, hit_size, curve_dir, source, scene, context, deps, _get_shadow_step_hit_constants())
func _set_shadow_curve(frames: float, force: float, curve_dir: int, min_climb_ratio: float = 0.0) -> void: shadow_curve_active = frames > 0.0; shadow_curve_timer = max(0.0, frames); shadow_curve_total = max(1.0, frames); shadow_curve_force = max(0.0, force); shadow_curve_dir = 1 if curve_dir >= 0 else -1; shadow_curve_min_climb_ratio = clampf(min_climb_ratio, 0.0, 1.0)
func _spawn_marshal_motion_particle(pos: Vector2, kind: String, chance: float = 1.0, life_override: float = -1.0) -> void: ViperSkillMarshalKickRuntime.spawn_motion_particle(self, pos, kind, chance, life_override, _get_marshal_kick_runtime_constants())
func _destroy_marshal_impact_objects(center: Vector2, deps: Dictionary) -> void: ViperSkillMarshalKickRuntime.destroy_impact_objects(center, deps, _get_marshal_kick_runtime_constants())
func _set_marshal_web_line_to_wall(from_pos: Vector2, config: Dictionary) -> void: ViperSkillMarshalKickRuntime.set_web_line_to_wall(self, from_pos, config)
func _cancel_dash_until_key_release(dash_state: Object) -> void: ViperSkillMarshalKickRuntime.cancel_dash_until_key_release(dash_state)
func _get_marshal_duration_frames(base_frames: float, deps: Dictionary, double_fast: bool = false) -> float: return ViperSkillMarshalKickRuntime.get_duration_frames(self, base_frames, deps, double_fast, _get_marshal_kick_runtime_constants())
func _get_marshal_prep_duration_frames(base_frames: float, deps: Dictionary, double_fast: bool = false, config: Dictionary = {}) -> float: return ViperSkillMarshalKickRuntime.get_prep_duration_frames(self, base_frames, config, deps, double_fast, _get_marshal_kick_runtime_constants())
func _get_marshal_prep_duration_mult(deps: Dictionary, config: Dictionary = {}) -> float: return ViperSkillMarshalKickRuntime.get_prep_duration_mult(self, deps, _get_marshal_kick_runtime_constants(), config)
func _mark_kick_skill_knockback_pending(deps: Dictionary) -> void: ViperSkillMarshalKickRuntime.mark_kick_skill_knockback_pending(self, deps, _get_marshal_kick_runtime_constants())
func _mark_kick_skill_knockback_pending_with(chance_pct: int, fixed_pct: int) -> void: ViperSkillMarshalKickRuntime.mark_kick_skill_knockback_pending_with(self, chance_pct, fixed_pct)
func _mark_kick_guard_speed_reduction_pending() -> void: ViperSkillMarshalKickRuntime.mark_kick_guard_speed_reduction_pending(self, _get_contact_runtime_constants())
func _get_viper_hologram_attack_sheet(kick_dir: int) -> Texture2D: return shadow_effect_renderer.get_viper_hologram_attack_sheet(self, kick_dir, VIPER_HOLOGRAM_ATTACK_LEFT_SHEET_PATH, VIPER_HOLOGRAM_ATTACK_RIGHT_SHEET_PATH)
func _get_viper_hologram_attack_source_region(progress: float) -> Rect2: return shadow_effect_renderer.get_viper_hologram_attack_source_region(progress, VIPER_HOLOGRAM_ATTACK_FRAME_COUNT, VIPER_HOLOGRAM_ATTACK_GRID_COLS, VIPER_HOLOGRAM_FRAME_SIZE)
func _draw_chaos_spear(canvas: CanvasItem, tip: Vector2, angle: float, alpha: float, scale: float) -> void:
	chaos_spear_effect_renderer.draw_chaos_spear(canvas, tip, angle, alpha, scale, CHAOS_VISUAL_LENGTH)


func _get_vector2(value: Variant, fallback: Vector2) -> Vector2: return value if value is Vector2 else fallback

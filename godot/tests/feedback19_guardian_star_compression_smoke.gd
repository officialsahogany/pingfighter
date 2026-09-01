extends SceneTree

const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
const LingpetLoadoutState := preload("res://scripts/lingpet/lingpet_loadout_state.gd")
const LingpetGuardianRunState := preload("res://scripts/lingpet/lingpet_guardian_run_state.gd")
const LingpetEnhancementBuffStore := preload("res://scripts/lingpet/lingpet_enhancement_buff_store.gd")
const LingpetEggRuntime := preload("res://scripts/lingpet/lingpet_egg_runtime.gd")
const GuardianEnhanceOfferEngine := preload("res://scripts/lingpet/lingpet_guardian_enhance_offer_engine.gd")
const LingpetOverflowGuardianSnapshotBuilder := preload("res://scripts/lingpet/lingpet_overflow_guardian_snapshot_builder.gd")
const CharacterInfoOverlayLingpetCardSpecs := preload("res://scripts/hud/character_info_overlay_lingpet_card_specs.gd")
const LingpetOverflowChoiceOverlayHost := preload("res://scripts/hud/lingpet_overflow_choice_overlay_host.gd")
const LingpetRailCard := preload("res://scripts/stages/common/lingpet_rail_card.gd")
const TowerGuardianSpringOfferBuilder := preload("res://scripts/tower_ascent/tower_guardian_spring_offer_builder.gd")
const TowerAscentGuardianSpringNode := preload("res://scripts/tower_ascent/tower_ascent_guardian_spring_node.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const LingpetBananaSliceSkill := preload("res://scripts/lingpet/lingpet_banana_slice_skill.gd")
const LingpetBombSurpriseSkill := preload("res://scripts/lingpet/lingpet_bomb_surprise_skill.gd")
const LingpetBoneBarrierSkill := preload("res://scripts/lingpet/lingpet_bone_barrier_skill.gd")
const LingpetBubbleTrapSkill := preload("res://scripts/lingpet/lingpet_bubble_trap_skill.gd")
const LingpetDollCurseSkill := preload("res://scripts/lingpet/lingpet_doll_curse_skill.gd")
const LingpetDurationState := preload("res://scripts/lingpet/lingpet_duration_state.gd")
const LingpetDwarfMagicSkill := preload("res://scripts/lingpet/lingpet_dwarf_magic_skill.gd")
const LingpetGhostSummonSkill := preload("res://scripts/lingpet/lingpet_ghost_summon_skill.gd")
const LingpetGravityAccelSkill := preload("res://scripts/lingpet/lingpet_gravity_accel_skill.gd")
const LingpetHeadbuttSkill := preload("res://scripts/lingpet/lingpet_headbutt_skill.gd")
const LingpetHydroSphereSkill := preload("res://scripts/lingpet/lingpet_hydro_sphere_skill.gd")
const LingpetMilkProductionSkill := preload("res://scripts/lingpet/lingpet_milk_production_skill.gd")
const LingpetMilkShotSkill := preload("res://scripts/lingpet/lingpet_milk_shot_skill.gd")
const LingpetSandPrisonSkill := preload("res://scripts/lingpet/lingpet_sand_prison_skill.gd")
const LingpetSkeletonArcherSkill := preload("res://scripts/lingpet/lingpet_skeleton_archer_skill.gd")
const LingpetSoulCloneSkill := preload("res://scripts/lingpet/lingpet_soul_clone_skill.gd")
const LingpetStarCoilSkill := preload("res://scripts/lingpet/lingpet_star_coil_skill.gd")
const LingpetThunderOrbSkill := preload("res://scripts/lingpet/lingpet_thunder_orb_skill.gd")
const LingpetWildRoarSkill := preload("res://scripts/lingpet/lingpet_wild_roar_skill.gd")

const HATCH_SAMPLE_COUNT := 16000
const HATCH_BUCKET_TOLERANCE := 650

const EXPECTED_CATALOG_TABLES := {
	"lingpet_resonance_boost": {"gauge_gain_bonus_pct_by_level": [4.0, 9.28, 16.0]},
	"lingpet_afterglow_leak": {
		"afterglow_total_gauge_by_level": [20.0, 55.2, 100.0],
		"afterglow_duration_seconds_by_level": [2.4, 2.752, 3.2],
		"afterglow_absorb_radius_by_level": [52.0, 59.04, 68.0],
	},
	"lingpet_tailwind_steps": {"player_speed_bonus_pct_by_level": [4.0, 9.28, 16.0]},
	"lingpet_starlight_tracking": {
		"starpoint_tracking_chance_pct_by_level": [20.0, 37.6, 60.0],
		"starpoint_tracking_chase_speed_by_level": [420.0, 516.8, 640.0],
		"starpoint_tracking_collect_radius_by_level": [24.0, 29.28, 36.0],
	},
	"lingpet_ring_dash": {
		"ring_dash_chance_pct_by_level": [25.0, 38.2, 55.0],
		"ring_dash_reappear_delay_seconds_by_level": [0.08, 0.0624, 0.04],
		"ring_dash_cooldown_seconds_by_level": [13.0, 11.24, 9.0],
		"ring_dash_min_distance_by_level": [150.0, 128.88, 102.0],
		"ring_dash_lookahead_gap_by_level": [72.0, 93.12, 120.0],
	},
	"lingpet_light_eater": {"duration_drain_reduction_pct_by_level": [10.0, 22.32, 38.0]},
	"lunabi_headbutt": {
		"knockback_scale_by_level": [1.10, 1.232, 1.40],
		"headbutt_count_by_level": [1, 2, 3],
		"mega_chance_by_level": [0.0, 0.20, 0.25],
		"mega_knockback_bonus_pct_by_level": [0.0, 0.30, 0.50],
		"mega_stun_seconds_by_level": [0.0, 1.0, 1.5],
	},
	"milkring_milk_production": {
		"cooldown_by_level": [50.0, 44.28, 37.0],
		"paddle_scale_multiplier_by_level": [1.12, 1.1552, 1.20],
		"cheese_chance_by_level": [0.0, 0.30, 0.30],
	},
	"milkring_milk_shot": {
		"cooldown_by_level": [30.0, 25.6, 20.0],
		"stun_duration_seconds_by_level": [0.3, 0.476, 0.7],
		"knockback_power_by_level": [8.0, 11.52, 16.0],
		"projectile_count_by_level": [8, 10, 12],
		"fire_duration_seconds_by_level": [0.8, 1.02, 1.3],
		"mega_chance_by_level": [0.0, 0.30, 0.30],
		"mega_projectile_count_by_level": [0, 30, 50],
		"mega_duration_seconds_by_level": [0.0, 1.0, 1.5],
	},
	"volty_bomb_surprise": {"cooldown_by_level": [60.0, 52.08, 42.0]},
	"lumion_thunder_orb": {
		"stun_duration_seconds_by_level": [0.8, 1.152, 1.6],
		"explosion_radius_by_level": [136.0, 150.96, 170.0],
	},
	"orbi_gravity_accel": {
		"duration_seconds_by_level": [2.0, 2.88, 4.0],
		"gravity_strength_by_level": [28.8, 41.472, 57.6],
	},
	"orbi_dwarf_magic": {
		"shrink_scale_by_level": [0.70, 0.612, 0.50],
		"shrink_duration_by_level": [2.4, 3.104, 4.0],
		"boss_slow_multiplier_by_level": [0.65, 0.562, 0.45],
		"proj_speed_by_level": [416.0, 514.56, 640.0],
		"proj_homing_by_level": [2.4, 3.456, 4.8],
	},
	"koyora_doll_curse": {"beam_homing_chance_pct_by_level": [35.0, 61.4, 95.0]},
	"nekuring_skeleton_archer": {
		"arrow_draw_time_by_level": [1.0, 0.8592, 0.68],
		"arrow_cooldown_min_by_level": [1.56, 1.2168, 0.78],
		"arrow_cooldown_max_by_level": [4.68, 3.6504, 2.34],
		"golden_chance_pct_by_level": [0.0, 20.0, 30.0],
		"bonus_summon_chance_pct_by_level": [0.0, 0.0, 30.0],
	},
	"nekuring_bone_barrier": {
		"barrier_width_by_level": [72.0, 93.12, 120.0],
		"bonus_barrier_chance_pct_by_level": [0.0, 20.0, 40.0],
	},
	"monkeyring_banana_slice": {
		"banana_count_by_level": [1, 2, 2],
		"slip_seconds_by_level": [0.45, 0.604, 0.80],
		"slip_speed_by_level": [15.0, 17.2, 20.0],
	},
	"monkeyring_wild_roar": {
		"roar_radius_by_level": [180.0, 211.68, 252.0],
		"ball_boost_by_level": [2.6, 3.04, 3.6],
	},
	"rabi_soul_clone": {
		"clone_count_by_level": [1, 2, 3],
		"duration_seconds_by_level": [15.0, 17.2, 20.0],
	},
	"onimaru_headbutt": {
		"headbutt_count_by_level": [1, 1, 1],
		"knockback_scale_by_level": [5.6, 5.6, 5.6],
		"mega_chance_by_level": [0.0, 0.0, 0.0],
		"dash_radius_by_level": [31.0, 40.24, 52.0],
		"slam_radius_by_level": [80.0, 115.2, 160.0],
		"hit_stun_seconds_by_level": [2.0, 2.66, 3.5],
		"self_stun_seconds_by_level": [5.0, 3.68, 2.0],
	},
	"rahoset_sand_prison": {
		"cooldown_by_level": [30.0, 30.0, 30.0],
		"windup_seconds_by_level": [0.4, 0.4, 0.4],
	},
	"orosha_star_coil": {
		"cooldown_by_level": [40.0, 35.6, 30.0],
		"slow_duration_by_level": [1.5, 2.38, 3.5],
	},
}
const EXPECTED_REBRANDED_NAMES := {
	"lingpet_resonance_boost": "기맥공명",
	"lingpet_afterglow_leak": "잔광영액",
	"lingpet_tailwind_steps": "순풍보법",
	"lingpet_starlight_tracking": "무혼추적",
	"lingpet_ring_dash": "축지호위",
	"lingpet_light_eater": "장생호흡",
	"maribo_hydro_sphere": "창해수창",
	"maribo_bubble_trap": "수옥결계",
	"lunabi_headbutt": "월각돌진",
	"milkring_milk_production": "백유영약",
	"milkring_milk_shot": "백유연포",
	"volty_bomb_surprise": "벽력화탄",
	"volty_gatling_burst": "벽력연환포",
	"lumion_thunder_orb": "뇌령주",
	"lumion_solar_bolt": "천뢰반격",
	"orbi_gravity_accel": "지맥역류",
	"orbi_dwarf_magic": "축신주",
	"red_dragon_dragon_breath": "용염토식",
	"red_dragon_dragon_wing": "비룡풍진",
	"baekrin_mokrin_transform": "목린변신",
	"baekrin_saddle": "백린의안장",
	"koyora_puppet_control": "홍사조종술",
	"koyora_doll_curse": "목우저주진",
	"nekuring_skeleton_archer": "백골궁수진",
	"nekuring_bone_barrier": "백골호신진",
	"monkeyring_banana_slice": "파초미끄럼",
	"monkeyring_wild_roar": "산왕호령",
	"rabi_soul_clone": "혼령분신술",
	"rabi_ghost_summon": "쌍혼소환",
	"onimaru_headbutt": "귀각충",
	"rahoset_sand_prison": "황사진옥",
	"orosha_star_coil": "별똬리",
}

var _failures: Array[String] = []


class DecreasingLaneOwner:
	extends RefCounted
	var boss_pos := Vector2(330.0, 25.0)
	var boss_paddle_width := 100.0
	var boss_hitbox_height := 40.0
	var lingpet_sand_prison_clamp_active := false
	var lingpet_sand_prison_cage_left := 0.0
	var lingpet_sand_prison_cage_right := 760.0


class RuntimeInstallOwner:
	extends RefCounted

	var values := {
		"ai_mode": "champion",
		"selected_character_type": "smasher",
		"player_pos": Vector2(263.75, 675.0),
		"player_paddle_width": 232.5,
		"player_paddle_height": 75.0,
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
		"lingpet_slots": ["", "", ""],
		"ringpet_slots": ["", "", ""],
		"lingpet_slot_pet_ids": ["", "", ""],
		"ringpet_slot_pet_ids": ["", "", ""],
		"lingpet_owned_pet_ids": [],
		"owned_lingpet_ids": [],
		"owned_ringpet_ids": [],
		"lingpet_collection": {},
		"ringpet_collection": {},
		"owned_lingpets": {},
		"owned_ringpets": {},
		"lingpet_loadouts": {},
		"ringpet_loadouts": {},
		"owned_lingpet_loadouts": {},
		"owned_ringpet_loadouts": {},
	}

	func _get(property: StringName) -> Variant:
		return values.get(str(property), null)

	func _set(property: StringName, value: Variant) -> bool:
		values[str(property)] = value
		return true


func _init() -> void:
	_verify_catalog_and_runtime_tables()
	_verify_decreasing_lane_floors()
	_verify_hatch_distribution_and_empty_roll()
	_verify_spring_offer_caps()
	_verify_tower_spring_runtime_install()
	_verify_save_migration_round_trip()
	_verify_effective_overcap_runtime()
	_verify_all_display_consumers_and_locales()
	LanguageSettings.set_test_locale_override("")
	if _failures.is_empty():
		print("feedback19_guardian_star_compression_smoke: ok RAW_MAX=3 CURVE=ENDPOINT+0.44 TABLES=73 NAMES=32 ICONS=30 HATCH=16000 SPRING_E2E=RAW+BONUS_ONCE SAVE=4,5->3 EFFECTIVE=5 SLOTS=2 LOCALES=7")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_catalog_and_runtime_tables() -> void:
	_expect(LingpetCatalog.SKILL_LEVEL_MAX == 3, "catalog authored maximum must be 3")
	_expect(LingpetEnhancementBuffStore.SKILL_LEVEL_MAX == 3, "enhancement cap must share catalog maximum")
	_expect_array(LingpetCatalog.ACTIVE_COOLDOWN_REDUCTION_PCT_BY_LEVEL, [0.0, 5.28, 12.0], "generic active cooldown")
	_expect_array(LingpetCatalog.ACTIVE_WINDUP_REDUCTION_PCT_BY_LEVEL, [0.0, 3.52, 8.0], "generic active windup")
	for raw_skill_id in EXPECTED_CATALOG_TABLES.keys():
		var skill_id := str(raw_skill_id)
		var entry := LingpetCatalog.get_passive_skill_entry(skill_id)
		if entry.is_empty():
			entry = LingpetCatalog.get_active_skill_entry(skill_id)
		_expect(not entry.is_empty(), "%s must resolve through the production catalog" % skill_id)
		var fields: Dictionary = EXPECTED_CATALOG_TABLES[raw_skill_id]
		for raw_field in fields.keys():
			var field := str(raw_field)
			_expect_array(entry.get(field, []), fields[raw_field], "%s/%s" % [skill_id, field])
	var hwangyeok_icon_count := 0
	for raw_skill_id in EXPECTED_REBRANDED_NAMES.keys():
		var skill_id := str(raw_skill_id)
		var entry := LingpetCatalog.get_passive_skill_entry(skill_id)
		if entry.is_empty():
			entry = LingpetCatalog.get_active_skill_entry(skill_id)
		_expect(not entry.is_empty(), "%s must resolve for the rebranded-name seal" % skill_id)
		_expect(str(entry.get("name", "")) == str(EXPECTED_REBRANDED_NAMES[raw_skill_id]), "%s must expose its approved Korean name" % skill_id)
		if str(entry.get("icon_texture_path", "")).ends_with("_icon_hwangyeok_v2.png"):
			hwangyeok_icon_count += 1
	_expect(hwangyeok_icon_count == 30, "catalog must keep all 30 approved Hwangyeokjeon skill-icon paths, got %d" % hwangyeok_icon_count)
	_verify_every_catalog_level_table_has_three_values()

	_expect_array(LingpetBananaSliceSkill.BANANA_COUNT_BY_LEVEL, [1, 2, 2], "banana/count")
	_expect_array(LingpetBananaSliceSkill.SLIP_SECONDS_BY_LEVEL, [0.45, 0.604, 0.8], "banana/duration")
	_expect_array(LingpetBananaSliceSkill.SLIP_SPEED_BY_LEVEL, [15.0, 17.2, 20.0], "banana/speed")
	_expect_array(LingpetBombSurpriseSkill.BOSS_STUN_SECONDS_BY_LEVEL, [3.0, 3.704, 4.6], "bomb/boss stun")
	_expect_array(LingpetBombSurpriseSkill.BOSS_KNOCKBACK_VELOCITY_BY_LEVEL, [52.0, 60.8, 72.0], "bomb/boss knockback")
	_expect_array(LingpetBombSurpriseSkill.PLAYER_STUN_SECONDS_BY_LEVEL, [0.8, 0.624, 0.4], "bomb/player stun lower")
	_expect_array(LingpetBombSurpriseSkill.PLAYER_KNOCKBACK_SCALE_BY_LEVEL, [0.3, 0.2472, 0.18], "bomb/player knockback lower")
	_expect_array(LingpetBombSurpriseSkill.SELF_RESCUE_CHANCE_BY_LEVEL, [0.0, 0.176, 0.4], "bomb/self rescue milestone")
	_expect_array(LingpetBoneBarrierSkill.BARRIER_WIDTH_BY_LEVEL, [72.0, 93.12, 120.0], "barrier/width")
	_expect_array(LingpetBoneBarrierSkill.BONUS_BARRIER_CHANCE_BY_LEVEL, [0.0, 0.2, 0.4], "barrier/bonus")
	_expect_array(LingpetBubbleTrapSkill.PROJECTILE_SPEED_BY_LEVEL, [185.0, 229.0, 285.0], "bubble/speed")
	_expect_array(LingpetBubbleTrapSkill.EXTRA_SHOT_MAX_BY_LEVEL, [1, 2, 3], "bubble/extra shots")
	_expect_array(LingpetBubbleTrapSkill.RAINBOW_CHANCE_BY_LEVEL, [0.0, 0.2, 0.2], "bubble/rainbow chance")
	_expect_array(LingpetBubbleTrapSkill.RAINBOW_SIZE_MULT_BY_LEVEL, [0.0, 2.0, 2.5], "bubble/rainbow size")
	_expect_array(LingpetBubbleTrapSkill.CAPTURE_MIN_BY_LEVEL, [2.0, 2.44, 3.0], "bubble/capture min")
	_expect_array(LingpetBubbleTrapSkill.CAPTURE_MAX_BY_LEVEL, [3.0, 3.44, 4.0], "bubble/capture max")
	_expect_array(LingpetDollCurseSkill.BEAM_HOMING_CHANCE_PCT_BY_LEVEL, [35.0, 61.4, 95.0], "doll/homing chance")
	_expect_array(LingpetDollCurseSkill.BEAM_HOMING_FOCUS_HALF_ANGLE_DEG_BY_LEVEL, [18.0, 11.4, 3.0], "doll/focus lower")
	_expect_array(LingpetDurationState.DURATION_DRAIN_REDUCTION_PCT_BY_LEVEL, [10.0, 22.32, 38.0], "passive/duration drain")
	_expect_array(LingpetDwarfMagicSkill.DEFAULT_PROJ_SPEED_BY_LEVEL, [416.0, 514.56, 640.0], "dwarf/speed")
	_expect_array(LingpetDwarfMagicSkill.DEFAULT_PROJ_HOMING_BY_LEVEL, [2.4, 3.456, 4.8], "dwarf/homing")
	_expect_array(LingpetDwarfMagicSkill.DEFAULT_SHRINK_SCALE_BY_LEVEL, [0.7, 0.612, 0.5], "dwarf/shrink lower")
	_expect_array(LingpetDwarfMagicSkill.DEFAULT_HOLD_SECONDS_BY_LEVEL, [2.4, 3.104, 4.0], "dwarf/duration")
	_expect_array(LingpetDwarfMagicSkill.DEFAULT_SLOW_MULTIPLIER_BY_LEVEL, [0.65, 0.562, 0.45], "dwarf/slow lower")
	_expect_array(LingpetGhostSummonSkill.RELEASE_SPEED_MULTIPLIER_BY_LEVEL, [1.0, 1.55, 2.25], "ghost/release multiplier")
	_expect_array(LingpetGhostSummonSkill.TELEPORT_FAR_FROM_BOSS_CHANCE_BY_LEVEL, [0.15, 0.524, 1.0], "ghost/teleport chance")
	_expect_array(LingpetGhostSummonSkill.TELEPORT_FAR_FROM_BOSS_MIN_DISTANCE_BY_LEVEL, [150.0, 198.4, 260.0], "ghost/teleport distance")
	_expect_array(LingpetGravityAccelSkill.DEFAULT_DURATION_BY_LEVEL, [2.0, 2.88, 4.0], "gravity/duration")
	_expect_array(LingpetGravityAccelSkill.DEFAULT_STRENGTH_BY_LEVEL, [28.8, 41.472, 57.6], "gravity/strength")
	_expect_array(LingpetHeadbuttSkill.COMBO_COUNT_BY_LEVEL, [1, 2, 3], "headbutt/count")
	_expect_array(LingpetHeadbuttSkill.KNOCKBACK_SCALE_BY_LEVEL, [1.10, 1.232, 1.40], "headbutt/knockback")
	_expect_array(LingpetHeadbuttSkill.MEGA_CHANCE_BY_LEVEL, [0.0, 0.20, 0.25], "headbutt/mega chance")
	_expect_array(LingpetHeadbuttSkill.MEGA_KNOCKBACK_BONUS_PCT_BY_LEVEL, [0.0, 0.30, 0.50], "headbutt/mega knockback")
	_expect_array(LingpetHeadbuttSkill.MEGA_STUN_SECONDS_BY_LEVEL, [0.0, 1.0, 1.5], "headbutt/mega stun")
	_expect_array(LingpetHydroSphereSkill.PUDDLE_HALF_WIDTH_BY_LEVEL, [94.08, 129.5616, 174.72], "hydro/puddle width")
	_expect_array(LingpetHydroSphereSkill.SLOW_MULTIPLIER_BY_LEVEL, [0.80, 0.65, 0.45], "hydro/slow milestones")
	_expect_array(LingpetMilkProductionSkill.PADDLE_SCALE_MULTIPLIER_BY_LEVEL, [1.12, 1.1552, 1.20], "milk production/scale")
	_expect_array(LingpetMilkProductionSkill.CHEESE_CHANCE_BY_LEVEL, [0.0, 0.30, 0.30], "milk production/cheese chance")
	_expect_array(LingpetMilkProductionSkill.CHEESE_ITEM_BY_LEVEL, ["", "cheddar_cheese", "emmental_cheese"], "milk production/cheese milestone")
	_expect_array(LingpetMilkShotSkill.STUN_SECONDS_BY_LEVEL, [0.3, 0.476, 0.7], "milk shot/stun")
	_expect_array(LingpetMilkShotSkill.KNOCKBACK_POWER_BY_LEVEL, [8.0, 11.52, 16.0], "milk shot/knockback")
	_expect_array(LingpetMilkShotSkill.PROJECTILE_COUNT_BY_LEVEL, [8, 10, 12], "milk shot/projectiles")
	_expect_array(LingpetMilkShotSkill.FIRE_DURATION_SECONDS_BY_LEVEL, [0.8, 1.02, 1.3], "milk shot/fire duration")
	_expect_array(LingpetMilkShotSkill.MEGA_CHANCE_BY_LEVEL, [0.0, 0.30, 0.30], "milk shot/mega chance")
	_expect_array(LingpetMilkShotSkill.MEGA_PROJECTILE_COUNT_BY_LEVEL, [0, 30, 50], "milk shot/mega projectiles")
	_expect_array(LingpetMilkShotSkill.MEGA_DURATION_SECONDS_BY_LEVEL, [0.0, 1.0, 1.5], "milk shot/mega duration")
	_expect_array(LingpetSandPrisonSkill.CREATION_SECONDS_BY_LEVEL, [1.5, 1.148, 0.7], "sand/creation lower")
	_expect_array(LingpetSandPrisonSkill.IMPRISON_SECONDS_BY_LEVEL, [2.3, 3.048, 4.0], "sand/imprison")
	_expect_array(LingpetSkeletonArcherSkill.ARROW_DRAW_TIME_BY_LEVEL, [1.0, 0.8592, 0.68], "archer/draw lower")
	_expect_array(LingpetSkeletonArcherSkill.ARROW_COOLDOWN_MIN_BY_LEVEL, [1.56, 1.2168, 0.78], "archer/cooldown min lower")
	_expect_array(LingpetSkeletonArcherSkill.ARROW_COOLDOWN_MAX_BY_LEVEL, [4.68, 3.6504, 2.34], "archer/cooldown max lower")
	_expect_array(LingpetSkeletonArcherSkill.GOLDEN_CHANCE_BY_LEVEL, [0.0, 0.20, 0.30], "archer/golden milestone")
	_expect_array(LingpetSkeletonArcherSkill.BONUS_SUMMON_CHANCE_BY_LEVEL, [0.0, 0.0, 0.30], "archer/bonus summon milestone")
	_expect_array(LingpetSoulCloneSkill.ACTIVE_DURATION_BY_LEVEL, [15.0, 17.2, 20.0], "soul clone/duration")
	_expect_array(LingpetSoulCloneSkill.CLONE_COUNT_BY_LEVEL, [1, 2, 3], "soul clone/count")
	_expect_array(LingpetStarCoilSkill.SLOW_DURATION_BY_LEVEL, [1.5, 2.38, 3.5], "star coil/duration")
	_expect_array(LingpetThunderOrbSkill.MINI_SPARK_TOTAL_BY_LEVEL, [0, 3, 5], "thunder/mini spark milestones")
	_expect_array(LingpetWildRoarSkill.ROAR_RADIUS_BY_LEVEL, [180.0, 211.68, 252.0], "wild roar/radius")
	_expect_array(LingpetWildRoarSkill.BALL_BOOST_BY_LEVEL, [2.6, 3.04, 3.60], "wild roar/boost multiplier")

	var generic_lv1 := LingpetCatalog.get_active_skill("volty", "volty_gatling_burst", 1)
	var generic_lv2 := LingpetCatalog.get_active_skill("volty", "volty_gatling_burst", 2)
	var generic_lv3 := LingpetCatalog.get_active_skill("volty", "volty_gatling_burst", 3)
	_expect_array([
		float(generic_lv1.get("cooldown", 0.0)),
		float(generic_lv2.get("cooldown", 0.0)),
		float(generic_lv3.get("cooldown", 0.0)),
	], [50.0, 47.36, 44.0], "generic cooldown production path")


func _verify_every_catalog_level_table_has_three_values() -> void:
	for passive in LingpetCatalog.get_passive_skill_pool(LingpetCatalog.DEFAULT_PET_ID):
		_verify_entry_level_table_sizes(passive)
	for raw_pet_id in LingpetCatalog.get_pet_ids():
		for active in LingpetCatalog.get_active_skill_pool(str(raw_pet_id)):
			_verify_entry_level_table_sizes(active)


func _verify_decreasing_lane_floors() -> void:
	for effective_level in range(4, 13):
		var ring_dash := LingpetCatalog.get_passive_skill("maribo", "lingpet_ring_dash", effective_level)
		_expect(float(ring_dash.get("ring_dash_reappear_delay_seconds", -1.0)) >= LingpetCatalog.MIN_RING_DASH_REAPPEAR_DELAY_SECONDS, "Ring Dash reappear delay must keep its named floor through effective rank %d" % effective_level)
		_expect(float(ring_dash.get("ring_dash_cooldown_seconds", -1.0)) >= LingpetCatalog.MIN_ACTIVE_COOLDOWN_SECONDS, "Ring Dash cooldown must keep its named floor through effective rank %d" % effective_level)
		_expect(float(ring_dash.get("ring_dash_min_distance", -1.0)) >= LingpetCatalog.MIN_RING_DASH_DISTANCE, "Ring Dash distance must remain nonnegative through effective rank %d" % effective_level)

		for skill_spec in [
			["milkring", "milkring_milk_production"],
			["milkring", "milkring_milk_shot"],
			["volty", "volty_bomb_surprise"],
			["rahoset", "rahoset_sand_prison"],
			["orosha", "orosha_star_coil"],
		]:
			var cooldown_skill := LingpetCatalog.get_active_skill(str(skill_spec[0]), str(skill_spec[1]), effective_level)
			_expect(float(cooldown_skill.get("cooldown", -1.0)) >= LingpetCatalog.MIN_ACTIVE_COOLDOWN_SECONDS, "%s cooldown must keep its named floor through effective rank %d" % [str(skill_spec[1]), effective_level])

		var dwarf_catalog := LingpetCatalog.get_active_skill("orbi", "orbi_dwarf_magic", effective_level)
		_expect(float(dwarf_catalog.get("shrink_scale", -1.0)) >= LingpetCatalog.MIN_DWARF_SHRINK_SCALE, "Dwarf Magic shrink scale must keep its named floor through effective rank %d" % effective_level)
		_expect(float(dwarf_catalog.get("boss_slow_multiplier", -1.0)) >= LingpetCatalog.MIN_BOSS_SLOW_MULTIPLIER, "Dwarf Magic slow multiplier must keep its named floor through effective rank %d" % effective_level)
		var skeleton_catalog := LingpetCatalog.get_active_skill("nekuring", "nekuring_skeleton_archer", effective_level)
		for timing_key in ["arrow_draw_time", "arrow_cooldown_min", "arrow_cooldown_max"]:
			_expect(float(skeleton_catalog.get(timing_key, -1.0)) >= LingpetCatalog.MIN_SKELETON_ARCHER_TIMING_SECONDS, "Skeleton Archer %s must keep its named floor through effective rank %d" % [timing_key, effective_level])
		var onimaru := LingpetCatalog.get_active_skill("onimaru", "onimaru_headbutt", effective_level)
		_expect(float(onimaru.get("self_stun_seconds", -1.0)) >= LingpetCatalog.MIN_SELF_STUN_SECONDS, "Onimaru self-stun must remain nonnegative through effective rank %d" % effective_level)

		var bomb := LingpetBombSurpriseSkill.new()
		_expect(bomb.launch(Vector2(380.0, 640.0), null, {"active_skill_level": effective_level}), "Bomb Surprise floor fixture must launch at effective rank %d" % effective_level)
		var bomb_snapshot: Dictionary = bomb.get_snapshot()
		_expect(float(bomb_snapshot.get("bomb_surprise_player_stun_seconds", -1.0)) >= LingpetBombSurpriseSkill.MIN_PLAYER_STUN_SECONDS, "Bomb Surprise player stun must keep its named floor through effective rank %d" % effective_level)
		_expect(float(bomb_snapshot.get("bomb_surprise_player_knockback_scale", -1.0)) >= LingpetBombSurpriseSkill.MIN_PLAYER_KNOCKBACK_SCALE, "Bomb Surprise player knockback must keep its named floor through effective rank %d" % effective_level)

		var doll := LingpetDollCurseSkill.new()
		_expect(doll.launch(Vector2(380.0, 640.0), null, {"active_skill_level": effective_level}), "Doll Curse floor fixture must launch at effective rank %d" % effective_level)
		_expect(float(doll.get_snapshot().get("doll_curse_beam_homing_focus_half_angle_deg", -1.0)) >= LingpetDollCurseSkill.MIN_BEAM_HOMING_FOCUS_HALF_ANGLE_DEG, "Doll Curse focus angle must keep its named floor through effective rank %d" % effective_level)

		var dwarf := LingpetDwarfMagicSkill.new()
		_expect(dwarf.launch(Vector2(380.0, 640.0), null, {"active_skill_level": effective_level}), "Dwarf Magic floor fixture must launch at effective rank %d" % effective_level)
		var dwarf_snapshot: Dictionary = dwarf.get_snapshot()
		_expect(float(dwarf_snapshot.get("dwarf_magic_shrink_target", -1.0)) >= LingpetDwarfMagicSkill.MIN_SHRINK_SCALE, "Dwarf Magic runtime shrink must keep its named floor through effective rank %d" % effective_level)
		_expect(float(dwarf_snapshot.get("dwarf_magic_slow_multiplier", -1.0)) >= LingpetDwarfMagicSkill.MIN_BOSS_SLOW_MULTIPLIER, "Dwarf Magic runtime slow must keep its named floor through effective rank %d" % effective_level)

		var hydro := LingpetHydroSphereSkill.new()
		hydro.launch(Vector2(380.0, 640.0), {"active_skill_level": effective_level})
		_expect(float(hydro.get_snapshot().get("hydro_sphere_slow_multiplier", -1.0)) >= LingpetHydroSphereSkill.MIN_SLOW_MULTIPLIER, "Hydro Sphere slow must keep its named floor through effective rank %d" % effective_level)

		var skeleton := LingpetSkeletonArcherSkill.new()
		_expect(skeleton.launch(Vector2(380.0, 640.0), null, {"active_skill_level": effective_level, "spawn_x": 380.0, "spawn_y": 640.0}), "Skeleton Archer floor fixture must launch at effective rank %d" % effective_level)
		var skeleton_snapshot: Dictionary = skeleton.get_snapshot()
		_expect(float(skeleton_snapshot.get("skeleton_archer_arrow_draw_time", -1.0)) >= LingpetSkeletonArcherSkill.MIN_ARROW_DRAW_SECONDS, "Skeleton Archer runtime draw time must keep its named floor through effective rank %d" % effective_level)
		_expect(float(skeleton_snapshot.get("skeleton_archer_arrow_cooldown_min", -1.0)) >= LingpetSkeletonArcherSkill.MIN_ARROW_COOLDOWN_SECONDS, "Skeleton Archer runtime min cooldown must keep its named floor through effective rank %d" % effective_level)
		_expect(float(skeleton_snapshot.get("skeleton_archer_arrow_cooldown_max", -1.0)) >= LingpetSkeletonArcherSkill.MIN_ARROW_COOLDOWN_SECONDS, "Skeleton Archer runtime max cooldown must keep its named floor through effective rank %d" % effective_level)

		var sand := LingpetSandPrisonSkill.new()
		var sand_owner := DecreasingLaneOwner.new()
		_expect(sand.launch(Vector2(380.0, 640.0), sand_owner, {"active_skill_level": effective_level}), "Sand Prison floor fixture must launch at effective rank %d" % effective_level)
		_expect(float(sand.get_snapshot().get("sand_prison_creation_seconds", -1.0)) >= LingpetSandPrisonSkill.MIN_CREATION_SECONDS, "Sand Prison creation denominator must keep its named positive floor through effective rank %d" % effective_level)

		_expect(is_equal_approx(float(LingpetCatalog.get_active_skill("milkring", "milkring_milk_production", effective_level).get("cheese_chance", -1.0)), 0.30), "Milk Production flat cheese milestone must hold through effective rank %d" % effective_level)
		_expect(is_equal_approx(float(LingpetCatalog.get_active_skill("milkring", "milkring_milk_shot", effective_level).get("mega_chance", -1.0)), 0.30), "Milk Shot flat mega milestone must hold through effective rank %d" % effective_level)
		_expect(is_equal_approx(float(LingpetCatalog.resolve_level_array_value(LingpetBubbleTrapSkill.RAINBOW_CHANCE_BY_LEVEL, effective_level, -1.0)), 0.20), "Bubble Trap flat rainbow milestone must hold through effective rank %d" % effective_level)


func _verify_entry_level_table_sizes(entry: Dictionary) -> void:
	for raw_key in entry.keys():
		var key := str(raw_key)
		if not key.ends_with("_by_level"):
			continue
		var values: Variant = entry.get(raw_key, [])
		_expect(values is Array and (values as Array).size() == 3, "%s/%s must expose exactly three authored values" % [str(entry.get("id", "?")), key])


func _verify_hatch_distribution_and_empty_roll() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 190319
	var active_counts := [0, 0, 0, 0]
	var passive_counts := [0, 0, 0, 0]
	var empty_fixture: Dictionary = {}
	for _index in range(HATCH_SAMPLE_COUNT):
		var loadout := LingpetCatalog.pick_skill_loadout("maribo", rng)
		var active_level := int(loadout.get("active_skill_level", -1))
		var passive_level := int(loadout.get("passive_skill_level", -1))
		_expect(active_level >= 0 and active_level <= 3, "hatch active roll must stay in 0..3")
		_expect(passive_level >= 0 and passive_level <= 3, "hatch passive roll must stay in 0..3")
		if active_level >= 0 and active_level <= 3:
			active_counts[active_level] += 1
		if passive_level >= 0 and passive_level <= 3:
			passive_counts[passive_level] += 1
		if empty_fixture.is_empty() and (active_level == 0 or passive_level == 0):
			empty_fixture = loadout.duplicate(true)
	var expected_per_bucket := HATCH_SAMPLE_COUNT / 4
	for level in range(4):
		_expect(absi(int(active_counts[level]) - expected_per_bucket) <= HATCH_BUCKET_TOLERANCE, "active hatch bucket %d must remain statistically uniform: %s" % [level, str(active_counts)])
		_expect(absi(int(passive_counts[level]) - expected_per_bucket) <= HATCH_BUCKET_TOLERANCE, "passive hatch bucket %d must remain statistically uniform: %s" % [level, str(passive_counts)])
	_expect(not empty_fixture.is_empty(), "distribution fixture must observe roll 0")
	var loadout_state := LingpetLoadoutState.new()
	loadout_state.set_loadouts({"maribo": empty_fixture})
	var stored := loadout_state.get_stored_loadout("maribo")
	if int(empty_fixture.get("active_skill_level", -1)) == 0:
		_expect(int(stored.get("active_skill_level", -1)) == 0 and str(stored.get("active_skill_id", "")) == "", "active roll 0 must round-trip as an empty slot")
	if int(empty_fixture.get("passive_skill_level", -1)) == 0:
		_expect(int(stored.get("passive_skill_level", -1)) == 0 and str(stored.get("passive_skill_id", "")) == "", "passive roll 0 must round-trip as an empty slot")


func _verify_spring_offer_caps() -> void:
	var builder := TowerGuardianSpringOfferBuilder.new()
	var offer_count := 0
	var saw_effective_overcap := false
	for seed_value in range(1, 97):
		var offers := builder.build_browse_offers(seed_value, "feedback19-cf", 0, 99, [])
		for offer in offers:
			offer_count += 1
			var loadout: Dictionary = offer.get("loadout", {})
			_verify_loadout_level_cap(loadout, "spring seed %d" % seed_value)
			var base_loadout: Dictionary = offer.get("base_loadout", {})
			var counts: Dictionary = offer.get("reward_counts", {})
			for fields in [
				["active_skill_level", "active_skill_bonus", "active_skill_id"],
				["passive_skill_level", "passive_skill_bonus", "passive_skill_id"],
				["second_active_skill_level", "second_active_skill_bonus", "second_active_skill_id"],
				["second_passive_skill_level", "second_passive_skill_bonus", "second_passive_skill_id"],
			]:
				if str(loadout.get(str(fields[2]), "")) == "":
					continue
				var base_level := int(base_loadout.get(str(fields[0]), 1))
				var installed_raw_level := int(loadout.get(str(fields[0]), base_level))
				_expect(installed_raw_level == base_level, "spring installed loadout must keep %s raw while reward counts carry its bonus" % str(fields[0]))
				var effective_level := LingpetEnhancementBuffStore.get_effective_skill_level(
					installed_raw_level,
					counts,
					str(fields[1])
				)
				_expect(effective_level == base_level + int(counts.get(str(fields[1]), 0)), "spring installed %s must apply its bonus exactly once" % str(fields[0]))
				saw_effective_overcap = saw_effective_overcap or effective_level > 3
	_expect(offer_count == 96 * TowerGuardianSpringOfferBuilder.OFFER_COUNT, "spring statistical seal must inspect all three offers per seed")
	_expect(saw_effective_overcap, "spring rolls must retain bonus stacks that can raise effective rank above authored 3")


func _verify_tower_spring_runtime_install() -> void:
	var owner := RuntimeInstallOwner.new()
	var runtime: Object = LingpetEggRuntime.new()
	_expect(
		runtime.debug_grant_and_activate_pet(
			"lunabi",
			owner,
			false,
			"lunabi_headbutt",
			"lingpet_resonance_boost"
		),
		"tower spring runtime fixture must start with one live guardian"
	)
	var offers := TowerGuardianSpringOfferBuilder.new().build_browse_offers(
		190319,
		"feedback19-cf-runtime-install",
		0,
		99,
		["lunabi"]
	)
	_expect(not offers.is_empty(), "tower spring runtime fixture must build a replacement offer")
	if offers.is_empty():
		return
	var offer: Dictionary = offers[0]
	_expect(
		runtime.begin_tower_spring_overflow_compare(offer, owner),
		"tower spring runtime must accept the generated replacement offer"
	)
	var pet_id := str(offer.get("pet_id", ""))
	var installed_loadouts: Dictionary = runtime.build_save_snapshot().get("lingpet_loadouts", {})
	var installed: Dictionary = installed_loadouts.get(pet_id, {})
	var expected_raw: Dictionary = offer.get("loadout", {})
	var runtime_counts: Dictionary = runtime.get_guardian_enhancement_rewards_for_tests(pet_id)
	for fields in [
		["active_skill_level", "active_skill_bonus", "active_skill_id"],
		["passive_skill_level", "passive_skill_bonus", "passive_skill_id"],
		["second_active_skill_level", "second_active_skill_bonus", "second_active_skill_id"],
		["second_passive_skill_level", "second_passive_skill_bonus", "second_passive_skill_id"],
	]:
		var level_key := str(fields[0])
		var bonus_key := str(fields[1])
		if not expected_raw.has(level_key) or str(expected_raw.get(str(fields[2]), "")) == "":
			continue
		var raw_level := int(expected_raw.get(level_key, 0))
		var installed_level := int(installed.get(level_key, -1))
		_expect(installed_level == raw_level, "tower spring runtime must install %s as raw rank" % level_key)
		_expect(
			LingpetEnhancementBuffStore.get_effective_skill_level(
				installed_level,
				runtime_counts,
				bonus_key
			) == raw_level + int(runtime_counts.get(bonus_key, 0)),
			"tower spring installed %s must apply its reward bonus exactly once" % level_key
		)


func _verify_save_migration_round_trip() -> void:
	var legacy_loadouts := {
		"maribo": {
			"active_skill_id": "maribo_hydro_sphere",
			"active_skill_level": 5,
			"second_active_skill_id": "maribo_bubble_trap",
			"second_active_skill_level": 4,
			"active_slot_count": 2,
			"active_skill_ids": ["maribo_hydro_sphere", "maribo_bubble_trap"],
			"active_skill_levels": {"maribo_hydro_sphere": 5, "maribo_bubble_trap": 4},
			"passive_skill_id": "lingpet_resonance_boost",
			"passive_skill_level": 4,
			"second_passive_skill_id": "lingpet_afterglow_leak",
			"second_passive_skill_level": 5,
			"passive_slot_count": 2,
			"passive_skill_ids": ["lingpet_resonance_boost", "lingpet_afterglow_leak"],
			"passive_skill_levels": {"lingpet_resonance_boost": 4, "lingpet_afterglow_leak": 5},
		},
	}
	var loadout_state := LingpetLoadoutState.new()
	loadout_state.set_loadouts(legacy_loadouts)
	var migrated_loadouts := loadout_state.get_loadouts()
	_verify_loadout_level_cap(migrated_loadouts.get("maribo", {}), "legacy loadout migration")
	var loadout_round_trip := LingpetLoadoutState.new()
	loadout_round_trip.set_loadouts(migrated_loadouts)
	_expect(loadout_round_trip.get_loadouts() == migrated_loadouts, "loadout 4/5->3 migration must be stable after round-trip")

	var legacy_run_state := {
		"pets": {
			"maribo": {
				"pet_id": "maribo",
				"active_skill_base_level": 5,
				"passive_skill_base_level": 4,
				"reward_counts": {
					"active_unlocked": true,
					"passive_unlocked": true,
					"second_active_unlocked": true,
					"second_passive_unlocked": true,
					"active_skill_bonus": 4,
					"passive_skill_bonus": 3,
					"second_active_skill_bonus": 4,
					"second_passive_skill_bonus": 4,
				},
			},
		},
	}
	var guardian_state := LingpetGuardianRunState.new()
	guardian_state.import_run_state(legacy_run_state)
	var migrated_run := guardian_state.export_run_state()
	var pet: Dictionary = (migrated_run.get("pets", {}) as Dictionary).get("maribo", {})
	var counts: Dictionary = pet.get("reward_counts", {})
	_expect(int(pet.get("active_skill_base_level", 0)) == 3 and int(pet.get("passive_skill_base_level", 0)) == 3, "run-state base levels 4/5 must saturate to 3")
	_expect(int(counts.get("active_skill_bonus", -1)) == 4 and int(counts.get("passive_skill_bonus", -1)) == 3, "primary effective bonuses must survive raw-rank migration")
	_expect(int(counts.get("second_active_skill_bonus", -1)) == 4 and int(counts.get("second_passive_skill_bonus", -1)) == 4, "GRT-024 second-slot effective bonuses must survive raw-rank migration")
	_expect(LingpetEnhancementBuffStore.get_effective_skill_level(3, counts, "second_active_skill_bonus") == 7, "GRT-024 raw 3 plus four second-active bonuses must produce effective rank 7 exactly once")
	var guardian_round_trip := LingpetGuardianRunState.new()
	guardian_round_trip.import_run_state(migrated_run)
	_expect(guardian_round_trip.export_run_state() == migrated_run, "guardian run-state migration must be stable after round-trip")


func _verify_effective_overcap_runtime() -> void:
	var counts := LingpetEnhancementBuffStore.normalize_reward_counts({
		"active_unlocked": true,
		"passive_unlocked": true,
		"second_active_unlocked": true,
		"second_passive_unlocked": true,
		"active_skill_bonus": 2,
		"passive_skill_bonus": 2,
		"second_active_skill_bonus": 3,
		"second_passive_skill_bonus": 3,
	})
	_expect(LingpetEnhancementBuffStore.get_effective_skill_level(3, counts, "active_skill_bonus") == 5, "primary active effective rank must exceed authored 3")
	_expect(LingpetEnhancementBuffStore.get_effective_skill_level(3, counts, "passive_skill_bonus") == 5, "primary passive effective rank must exceed authored 3")
	_expect(LingpetEnhancementBuffStore.get_effective_skill_level(3, counts, "second_active_skill_bonus") == 6, "second active effective rank must exceed authored 3")
	_expect(LingpetEnhancementBuffStore.get_effective_skill_level(3, counts, "second_passive_skill_bonus") == 6, "second passive effective rank must exceed authored 3")
	var afterglow_lv3 := LingpetCatalog.get_passive_skill("maribo", "lingpet_afterglow_leak", 3)
	var afterglow_lv4 := LingpetCatalog.get_passive_skill("maribo", "lingpet_afterglow_leak", 4)
	_expect(int(afterglow_lv4.get("level", 0)) == 4, "catalog must publish effective rank 4")
	_expect(float(afterglow_lv4.get("afterglow_duration_seconds", 0.0)) > float(afterglow_lv3.get("afterglow_duration_seconds", 0.0)), "continuous effects must keep scaling above authored rank 3")
	var clone_lv5 := LingpetCatalog.get_active_skill("rabi", "rabi_soul_clone", 5)
	_expect(int(clone_lv5.get("level", 0)) == 5 and int(clone_lv5.get("clone_count", 0)) == 3, "structural endpoints must hold while the effective rank label overcaps")
	var pet_data := {
		"active_skill_base_level": 3,
		"passive_skill_base_level": 3,
		"reward_counts": counts,
	}
	_expect(LingpetEnhancementBuffStore.can_apply_reward_card(pet_data, {"type": LingpetEnhancementBuffStore.REWARD_TYPE_ACTIVE_SKILL, "skill_slot": 1}), "Guardian Enhance must remain applicable above authored rank 3")


func _verify_all_display_consumers_and_locales() -> void:
	var expected_lv5_labels := {
		LanguageSettings.LANGUAGE_KOREAN: "극성 +2",
		LanguageSettings.LANGUAGE_ENGLISH: "Lv.3 +2",
		LanguageSettings.LANGUAGE_CHINESE: "Lv.3 +2",
		LanguageSettings.LANGUAGE_JAPANESE: "Lv.3 +2",
		LanguageSettings.LANGUAGE_SPANISH: "Nv.3 +2",
		LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL: "Nv.3 +2",
		LanguageSettings.LANGUAGE_RUSSIAN: "Ур.3 +2",
	}
	var expected_lv4_labels := {
		LanguageSettings.LANGUAGE_KOREAN: "극성 +1",
		LanguageSettings.LANGUAGE_ENGLISH: "Lv.3 +1",
		LanguageSettings.LANGUAGE_CHINESE: "Lv.3 +1",
		LanguageSettings.LANGUAGE_JAPANESE: "Lv.3 +1",
		LanguageSettings.LANGUAGE_SPANISH: "Nv.3 +1",
		LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL: "Nv.3 +1",
		LanguageSettings.LANGUAGE_RUSSIAN: "Ур.3 +1",
	}
	var expected_raw_max_labels := {
		LanguageSettings.LANGUAGE_KOREAN: "3성",
		LanguageSettings.LANGUAGE_ENGLISH: "Lv.3",
		LanguageSettings.LANGUAGE_CHINESE: "Lv.3",
		LanguageSettings.LANGUAGE_JAPANESE: "Lv.3",
		LanguageSettings.LANGUAGE_SPANISH: "Nv.3",
		LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL: "Nv.3",
		LanguageSettings.LANGUAGE_RUSSIAN: "Ур.3",
	}
	for raw_locale in expected_lv5_labels.keys():
		var locale := str(raw_locale)
		var expected_lv5 := str(expected_lv5_labels[raw_locale])
		var expected_lv4 := str(expected_lv4_labels[raw_locale])
		var expected_raw_max := str(expected_raw_max_labels[raw_locale])
		LanguageSettings.set_test_locale_override(locale)
		var catalog_skill := LingpetCatalog.get_active_skill("maribo", "maribo_hydro_sphere", 5)
		_expect(int(catalog_skill.get("level", 0)) == 5 and str(catalog_skill.get("level_label", "")) == expected_lv5, "catalog label must preserve/localize effective rank 5 for %s" % locale)

		var snapshot := {
			"pet_id": "maribo",
			"companion_skill_id": "maribo_hydro_sphere",
			"companion_skill_name": "창해수창",
			"companion_skill_cooldown_duration": 40.0,
			"companion_skill_level": 5,
			"companion_skill_id_1": "maribo_bubble_trap",
			"companion_skill_name_1": "수옥결계",
			"companion_skill_cooldown_duration_1": 30.0,
			"companion_skill_level_1": 4,
			"companion_passive_skill_id": "lingpet_resonance_boost",
			"companion_passive_skill_name": "기맥공명",
			"companion_passive_skill_level": 5,
			"companion_passive_skill_id_1": "lingpet_afterglow_leak",
			"companion_passive_skill_name_1": "잔광영액",
			"companion_passive_skill_level_1": 4,
		}
		var specs := CharacterInfoOverlayLingpetCardSpecs.get_skill_specs(snapshot, Color.GREEN)
		_expect(specs.size() == 4, "TAB must expose primary/second active and passive slots for %s" % locale)
		if specs.size() == 4:
			_expect(str(specs[0].get("subtitle", "")).find(expected_lv5) >= 0, "TAB primary active must show effective rank 5 for %s" % locale)
			_expect(str(specs[1].get("subtitle", "")).find(expected_lv4) >= 0, "TAB second active _1 must show effective rank 4 for %s" % locale)
			_expect(str(specs[2].get("subtitle", "")).find(expected_lv5) >= 0, "TAB primary passive must show effective rank 5 for %s" % locale)
			_expect(str(specs[3].get("subtitle", "")).find(expected_lv4) >= 0, "TAB second passive _1 must show effective rank 4 for %s" % locale)

		var rail_primary := LingpetRailCard._build_entry_from_snapshot(snapshot, "")
		var rail_second := LingpetRailCard._build_entry_from_snapshot(snapshot, "_1")
		_expect(int(rail_primary.get("skill_level", 0)) == 5 and str(rail_primary.get("skill_level_label", "")) == expected_lv5, "battle rail primary must show effective rank 5 for %s" % locale)
		_expect(int(rail_second.get("skill_level", 0)) == 4 and str(rail_second.get("skill_level_label", "")) == expected_lv4, "battle rail second active _1 must show effective rank 4 for %s" % locale)
		_expect(str(LingpetRailCard.tooltip_info(rail_primary).get("name", "")).find(expected_lv5) >= 0, "battle rail tooltip must show effective rank 5 for %s" % locale)
		for rail_entry in [rail_primary, rail_second]:
			var card_rect := Rect2(Vector2.ZERO, Vector2(38.0, 12.0))
			var badge_layout := LingpetRailCard.get_level_badge_layout_for_tests(card_rect, rail_entry, 1.0)
			var badge_rect: Rect2 = badge_layout.get("badge_rect", Rect2())
			var baseline: Vector2 = badge_layout.get("baseline", Vector2(-1.0, -1.0))
			_expect(not badge_layout.is_empty() and card_rect.encloses(badge_rect), "actual 38x12 battle rail badge must stay inside its card for %s" % locale)
			_expect(badge_rect.has_point(baseline) or is_equal_approx(baseline.y, badge_rect.end.y), "battle rail badge baseline must stay inside its frame for %s" % locale)

		var compare_entry := LingpetOverflowChoiceOverlayHost._build_skill_entry("active", "창해수창", 5, 40.0, "", "")
		_expect(str(compare_entry.get("title", "")).find(expected_lv5) >= 0, "replacement comparison must show effective rank 5 for %s" % locale)
		var snapshot_entry := LingpetOverflowGuardianSnapshotBuilder.build_skill_entry(catalog_skill, 4)
		_expect(int(snapshot_entry.get("level", 0)) == 4, "replacement snapshot must preserve second-slot effective rank 4 for %s" % locale)
		var result_feedback := GuardianEnhanceOfferEngine.format_result_feedback(
			{"type": LingpetEnhancementBuffStore.REWARD_TYPE_ACTIVE_SKILL},
			{
				"kind": "skill_level",
				"skill_display_name": "창해수창",
				"previous_level": 3,
				"new_level": 4,
			}
		)
		_expect(result_feedback.find(expected_raw_max) >= 0 and result_feedback.find(expected_lv4) >= 0, "Guardian Enhance result text must share the Guardian level formatter for %s: %s" % [locale, result_feedback])

		var fake_offer := {
			"pet_id": "maribo",
			"display_name": "마리보",
			"price_gold": 0,
			"applied_roll_count": 4,
			"reward_summary": [],
			"loadout": {
				"active_skill_id": "maribo_hydro_sphere",
				"active_skill_level": 3,
				"second_active_skill_id": "maribo_bubble_trap",
				"second_active_skill_level": 3,
				"passive_skill_id": "lingpet_resonance_boost",
				"passive_skill_level": 3,
				"second_passive_skill_id": "lingpet_afterglow_leak",
				"second_passive_skill_level": 3,
			},
			"reward_counts": {
				"active_skill_bonus": 2,
				"second_active_skill_bonus": 1,
				"passive_skill_bonus": 2,
				"second_passive_skill_bonus": 1,
			},
		}
		var typed_offers: Array[Dictionary] = [fake_offer]
		var spring_actions: Array[Dictionary] = TowerAscentGuardianSpringNode.new()._build_browse_candidate_actions(typed_offers, {"gold": 99999})
		var spring_description := str((((spring_actions[0] as Dictionary).get("payload", {}) as Dictionary).get("choice", {}) as Dictionary).get("description", "")) if not spring_actions.is_empty() else ""
		_expect(spring_description.count(expected_lv5) == 2 and spring_description.count(expected_lv4) == 2, "spring offer must show all four effective ranks with bonus applied once for %s: %s" % [locale, spring_description])
	LanguageSettings.set_test_locale_override("")


func _verify_loadout_level_cap(loadout: Dictionary, context: String) -> void:
	for key in ["active_skill_level", "second_active_skill_level", "passive_skill_level", "second_passive_skill_level"]:
		var level := int(loadout.get(key, 0))
		_expect(level >= 0 and level <= 3, "%s/%s must stay at or below 3, got %d" % [context, key, level])
	for map_key in ["active_skill_levels", "passive_skill_levels"]:
		var levels: Dictionary = loadout.get(map_key, {})
		for raw_skill_id in levels.keys():
			var level := int(levels.get(raw_skill_id, 0))
			_expect(level >= 1 and level <= 3, "%s/%s/%s must stay in 1..3, got %d" % [context, map_key, str(raw_skill_id), level])


func _expect_array(actual_value: Variant, expected_value: Variant, context: String) -> void:
	if not (actual_value is Array) or not (expected_value is Array):
		_expect(false, "%s must compare arrays" % context)
		return
	var actual: Array = actual_value
	var expected: Array = expected_value
	if actual.size() != expected.size():
		_expect(false, "%s size mismatch: expected=%s actual=%s" % [context, str(expected), str(actual)])
		return
	for index in range(expected.size()):
		var expected_item: Variant = expected[index]
		var actual_item: Variant = actual[index]
		if expected_item is float or expected_item is int:
			_expect(is_equal_approx(float(actual_item), float(expected_item)), "%s[%d] expected=%s actual=%s" % [context, index, str(expected_item), str(actual_item)])
		else:
			_expect(actual_item == expected_item, "%s[%d] expected=%s actual=%s" % [context, index, str(expected_item), str(actual_item)])


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

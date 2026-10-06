extends RefCounted

# Reused circular geometry: no image readback/masking or cache construction in draw.
var _circle_points := PackedVector2Array()
var _circle_uvs := PackedVector2Array()
var _circle_unit := PackedVector2Array()
var _circle_colors := PackedColorArray([Color.WHITE])
var _circular_skill_sources: Dictionary = {}


func _init() -> void:
	_circle_points.resize(48)
	_circle_uvs.resize(48)
	_circle_unit.resize(48)
	for index in range(48):
		_circle_unit[index] = Vector2.from_angle(TAU * index / 48.0)


func draw_icon_circular(canvas: CanvasItem, skill_id: String, rect: Rect2, alpha: float = 1.0) -> bool:
	# The boot source jobs populate this cache. A missing prewarm fails closed.
	var source: Dictionary = _circular_skill_sources.get(_resolve_skill_icon_id(skill_id), {})
	var texture: Texture2D = source.get("texture")
	if texture == null:
		return false
	var region: Rect2 = source.get("region", Rect2())
	var texture_size := texture.get_size()
	if not region.has_area():
		region = Rect2(Vector2.ZERO, texture_size)
	for index in range(48):
		_circle_points[index] = rect.get_center() + _circle_unit[index] * rect.size * 0.5
		_circle_uvs[index] = (region.position + (_circle_unit[index] * 0.5 + Vector2.ONE * 0.5) * region.size) / texture_size
	_circle_colors[0] = Color(1.0, 1.0, 1.0, alpha)
	canvas.draw_polygon(_circle_points, _circle_colors, _circle_uvs, texture)
	return true


func prewarm_settlement_icon(skill_id: String) -> void:
	# Loading-stage entry only. Reuse the source owner, including sheet regions.
	_prewarm_circular_skill_source(skill_id)

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const ChosikSocketIconColorize := preload("res://scripts/characters/chosik_socket_icon_colorize.gd")
const ChosikSocketCatalog := preload("res://scripts/characters/chosik_socket_catalog.gd")
const SkillOrbTextureNormalizer := preload("res://scripts/resources/skill_orb_texture_normalizer.gd")
const BattleSkillIconPaths := preload("res://scripts/resources/battle_skill_icon_paths.gd")
const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")

const PERK_ICON_PATHS := {
	"guardian_spirit_egg": "res://assets/sprites/lingpet/guardian_spirit_egg_traditional_item_icon_v1.png",
	# 신비의 주사위는 더 이상 무공/퍽 카드가 아니라 액티브 아이템이다.
	# 능력치 원인표기처럼 이 호환 ID를 그리는 곳도 아이템 정본 아이콘을 쓴다.
	"mystic_dice": "res://assets/sprites/items/mystic_dice_icon_hq_v1.png",
	"physique_dash_recharge": "res://assets/sprites/perks/physique_training/physique_dash_recharge_training_icon.png",
	"physique_dash_recovery": "res://assets/sprites/perks/physique_training/physique_dash_recovery_training_icon.png",
	"physique_dash_distance": "res://assets/sprites/perks/physique_training/physique_dash_distance_training_icon.png",
	"physique_move_speed": "res://assets/sprites/perks/physique_training/physique_move_speed_training_icon.png",
	"physique_posture": "res://assets/sprites/perks/physique_training/physique_posture_training_icon.png",
	"physique_paddle_size": "res://assets/sprites/perks/physique_training/physique_paddle_size_training_icon.png",
	"physique_max_gauge": "res://assets/sprites/perks/physique_training/physique_max_gauge_training_icon.png",
	"physique_hit_gauge": "res://assets/sprites/perks/physique_training/physique_hit_gauge_training_icon.png",
	"physique_active_item_cooldown": "res://assets/sprites/perks/physique_training/physique_active_item_cooldown_training_icon.png",
	"physique_chosik_cooldown": "res://assets/sprites/perks/physique_training/physique_chosik_cooldown_training_icon.png",
	# 수련 카드는 무공과 구분되는 여성형 수련 교본 메달리온을 사용한다.
	"physique_storage": "res://assets/sprites/perks/physique_training/physique_storage_training_icon.png",
	"dash_lightweight": "res://assets/sprites/perks/dash_lightweight_perk_icon.png",
	"dash_module_control": "res://assets/sprites/perks/dash_module_control_perk_icon.png",
	"dash_jump": "res://assets/sprites/perks/dash_jump_perk_icon.png",
	"dash_amplification": "res://assets/sprites/perks/dash_amplification_perk_icon.png",
	"dash_acceleration": "res://assets/sprites/perks/dash_acceleration_perk_icon.png",
	"item_luck": "res://assets/sprites/perks/item_luck_perk_icon.png",
	"item_cooldown_mastery": "res://assets/sprites/perks/item_cooldown_mastery_perk_icon.png",
	"item_gauge_mastery": "res://assets/sprites/perks/item_gauge_mastery_perk_icon.png",
	"item_caffeine": "res://assets/sprites/perks/item_caffeine_perk_icon.png",
	"item_polish": "res://assets/sprites/perks/item_polish_perk_icon.png",
	"item_recycle": "res://assets/sprites/perks/item_recycle_perk_icon.png",
	# 모닥불 바나나 요리의 정확 습득형 무공. 승인된 원형 오브는 그리드의
	# 공용 황동 금테가 전경 패스로 한 번 덮이므로 에셋 자체에 금테를 굽지 않는다.
	"banana_master": "res://assets/sprites/perks/banana_master_perk_icon.png",
	"tower_bag_expansion": "res://assets/sprites/perks/item_bag_expansion_perk_icon.png",
	"common_swiftness": "res://assets/sprites/perks/common_swiftness_perk_icon.png",
	"common_expansion": "res://assets/sprites/perks/common_expansion_perk_icon.png",
	"common_bulk_up": "res://assets/sprites/perks/common_bulk_up_perk_icon.png",
	"training_mastery": "res://assets/sprites/perks/training_mastery_perk_icon.png",
	"common_training": "res://assets/sprites/perks/common_training_perk_icon.png",
	"common_refresh": "res://assets/sprites/perks/common_refresh_perk_icon_traditional_v2.png",
	"tower_ember_capacity": "res://assets/sprites/perks/tower_ember_capacity_perk_icon_traditional_v1.png",
	"perk_boost_charge": "res://assets/sprites/perks/perk_boost_charge_perk_icon_v2.png",
	"perk_laurel_shield": "res://assets/sprites/perks/perk_laurel_shield_perk_icon.png",
	"downtown_treasure_map": "res://assets/sprites/perks/downtown_treasure_map_perk_icon.png",
	"downtown_gamble": "res://assets/sprites/perks/downtown_gamble_perk_icon.png",
	"downtown_bargain": "res://assets/sprites/perks/downtown_bargain_perk_icon.png",
	"convert_to_gold": "res://assets/sprites/perks/convert_to_gold_perk_icon_traditional_v2.png",
	"instant_gauge_full": "res://assets/sprites/perks/instant_gauge_full_perk_icon.png",
	"instant_dimension_gate": "res://assets/sprites/perks/instant_dimension_gate_dokkaebi_perk_icon_imagegen_v1.png",
	"instant_monkey_blessing": "res://assets/sprites/perks/instant_monkey_blessing_perk_icon.png",
	"dash_spirit": "res://assets/sprites/perks/dash_spirit_mugong_icon.png",
	"extension_gear": "res://assets/sprites/perks/extension_gear_mugong_icon.png",
	"combo_amplifier_chip": "res://assets/sprites/perks/combo_amplifier_chip_mugong_icon.png",
	"jetpack_enhance": "res://assets/sprites/perks/jetpack_enhance_mugong_icon.png",
	"kick_enhance": "res://assets/sprites/perks/kick_enhance_mugong_icon.png",
	"blade_amp": "res://assets/sprites/perks/blade_amp_mugong_icon.png",
	"four_poisons": "res://assets/sprites/perks/four_poisons_mugong_icon.png",
	"pistol_enhance": "res://assets/sprites/perks/pistol_enhance_mugong_icon.png",
	"star_detector": "res://assets/sprites/perks/star_detector_mugong_icon.png",
	"adversity_armor": "res://assets/sprites/perks/adversity_armor_mugong_icon.png",
	"reinforced_boomerang_gauntlet": "res://assets/sprites/perks/reinforced_boomerang_gauntlet_mugong_icon.png",
	"sensor": "res://assets/sprites/perks/sensor_mugong_icon.png",
	"gravitybelt": "res://assets/sprites/perks/gravitybelt_mugong_icon.png",
	"dowsing_pendulum": "res://assets/sprites/perks/dowsing_pendulum_mugong_icon.png",
	"dowsing_goggles": "res://assets/sprites/perks/dowsing_goggles_mugong_icon.png",
	"chargebag": "res://assets/sprites/perks/chargebag_mugong_icon.png",
	"battery": "res://assets/sprites/perks/battery_mugong_icon.png",
	"master": "res://assets/sprites/perks/master_mugong_icon.png",
	"gold_digger": "res://assets/sprites/perks/gold_digger_mugong_icon.png",
	"lucky_coin": "res://assets/sprites/perks/lucky_coin_mugong_icon.png",
	"shrapnel_armor": "res://assets/sprites/perks/shrapnel_armor_mugong_icon.png",
	"fuel_pouch": "res://assets/sprites/perks/fuel_pouch_mugong_icon.png",
	"bluetooth_ring": "res://assets/sprites/perks/bluetooth_ring_mugong_icon.png",
	"foul_whistle": "res://assets/sprites/perks/foul_whistle_mugong_icon.png",
	"smartphone": "res://assets/sprites/perks/smartphone_mugong_icon.png",
	"neural_helmet": "res://assets/sprites/perks/neural_helmet_mugong_icon.png",
	"commando_arm": "res://assets/sprites/perks/commando_arm_mugong_icon.png",
	"rainbow_fur_glove": "res://assets/sprites/perks/rainbow_fur_glove_mugong_icon.png",
	"knee_pads": "res://assets/sprites/perks/knee_pads_mugong_icon.png",
	"soul_burst": "res://assets/sprites/perks/soul_burst_mugong_icon.png",
	"bulletproof_hat": "res://assets/sprites/perks/bulletproof_hat_mugong_icon.png",
	"venom_mist_gauntlet": "res://assets/sprites/perks/venom_mist_gauntlet_mugong_icon.png",
	"sage_ring": "res://assets/sprites/perks/sage_ring_mugong_icon.png",
	# 은퇴/병합된 호환 ID도 저장 데이터나 진단 화면에서 요청될 수 있다.
	# 에셋이 존재하는 동안 같은 신세대 인장을 사용하고, 미지 ID 절차 폴백은 유지한다.
	"revival": "res://assets/sprites/perks/revival_mugong_icon.png",
	"speedgear": "res://assets/sprites/perks/speedgear_mugong_icon.png",
	"spiked_helmet": "res://assets/sprites/perks/spiked_helmet_mugong_icon.png",
	"pandora_legacy": "res://assets/sprites/perks/pandora_legacy_perk_icon.png",
	"ragnarok_hammer": "res://assets/sprites/perks/ragnarok_hammer_perk_icon.png",
	"transcendent_crown": "res://assets/sprites/perks/transcendent_crown_perk_icon.png",
	"odins_eye": "res://assets/sprites/perks/odins_eye_perk_icon.png",
	"heavenly_cape": "res://assets/sprites/perks/heavenly_cape_perk_icon.png",
	"baal_boots": "res://assets/sprites/perks/baal_boots_perk_icon.png",
	"megingjord": "res://assets/sprites/perks/megingjord_perk_icon.png",
	"hermes_shoes": "res://assets/sprites/perks/hermes_shoes_perk_icon.png",
	"horn_strawberry_mask": "res://assets/sprites/perks/horn_strawberry_mask_perk_icon.png",
	"poseidon_trident": "res://assets/sprites/perks/poseidon_trident_perk_icon.png",
	"sacred_laurel": "res://assets/sprites/perks/sacred_laurel_perk_icon.png",
	"celestial_armor": "res://assets/sprites/perks/celestial_armor_perk_icon.png",
	"angel_blessing": "res://assets/sprites/perks/angel_blessing_perk_icon.png",
	"yangui_hoechun": "res://assets/sprites/perks/yangui_hoechun_perk_icon.png",
	# 피드백28 D1: 삼라만상 인장(코덱스 승격 accepted/feedback28, 128×128 정적 + 8×1 시트).
	"samra_mansang": "res://assets/sprites/perks/accepted/feedback28/samra_mansang_perk_icon.png",
	# 무공 합일 부산물 구슬. 예약 6종과 은퇴 1종(sleeve_cosmos)도 같은 경로를
	# 선등록해 카탈로그 전수 아이콘 봉인과 폴백 회귀를 막는다.
	"overload_circuit": "res://assets/sprites/perks/fusion_byproducts/overload_circuit_orb.png",
	"reverb": "res://assets/sprites/perks/fusion_byproducts/reverb_orb.png",
	"golden_trajectory": "res://assets/sprites/perks/fusion_byproducts/golden_trajectory_orb.png",
	"static_field": "res://assets/sprites/perks/fusion_byproducts/static_field_orb.png",
	"triumph_kindle": "res://assets/sprites/perks/fusion_byproducts/triumph_kindle_orb.png",
	"recycle_protocol": "res://assets/sprites/perks/fusion_byproducts/recycle_protocol_orb.png",
	"meridian_expand": "res://assets/sprites/perks/fusion_byproducts/meridian_expand_orb.png",
	"sleeve_cosmos": "res://assets/sprites/perks/fusion_byproducts/sleeve_cosmos_orb.png",
	"core_stabilize": "res://assets/sprites/perks/fusion_byproducts/core_stabilize_orb.png",
	"limit_break": "res://assets/sprites/perks/fusion_byproducts/limit_break_orb.png",
	"dual_catalyst": "res://assets/sprites/perks/fusion_byproducts/dual_catalyst_orb.png",
	"linked_arsenal": "res://assets/sprites/perks/fusion_byproducts/linked_arsenal_orb.png",
	"returning_light_step": "res://assets/sprites/perks/fusion_byproducts/returning_light_step_orb.png",
	"spellbreaker_guard": "res://assets/sprites/perks/fusion_byproducts/spellbreaker_guard_orb.png",
	"spectral_twin_throw": "res://assets/sprites/perks/fusion_byproducts/spectral_twin_throw_orb.png",
	"overflow": "res://assets/sprites/perks/fusion_byproducts/overflow_orb.png",
	"magnet_burst": "res://assets/sprites/perks/fusion_byproducts/magnet_burst_orb.png",
	"lingpet_resonance": "res://assets/sprites/perks/fusion_byproducts/lingpet_resonance_orb.png",
	"weather_adapt": "res://assets/sprites/perks/fusion_byproducts/weather_adapt_orb.png",
	"mutation_factor": "res://assets/sprites/perks/fusion_byproducts/mutation_factor_orb.png",
	"twin_roulette": "res://assets/sprites/perks/fusion_byproducts/twin_roulette_orb.png",
}

const VRAM_COMPRESSED_ICON_PATHS := {
	"res://assets/sprites/perks/banana_master_perk_icon.png": true,
}

# 융합 제안 카드 아트: 명시 PNG 경로 테이블(공유 텍스처 캐시 진입).
const FUSION_OFFER_ICON_PATHS := {
	"perk_fusion": "res://assets/sprites/perks/perk_fusion_offer_0.png",
	"perk_fusion_0": "res://assets/sprites/perks/perk_fusion_offer_0.png",
	"perk_fusion_1": "res://assets/sprites/perks/perk_fusion_offer_1.png",
	"perk_fusion_2": "res://assets/sprites/perks/perk_fusion_offer_2.png",
	"perk_fusion_3": "res://assets/sprites/perks/perk_fusion_offer_3.png",
	"perk_fusion_4": "res://assets/sprites/perks/perk_fusion_offer_4.png",
}
const FUSION_PAIR_KEY_PREFIX := "perk_fusion_pair:"
# The reveal screen presents the completed pair at roughly 117 px on the
# canonical 760x750 canvas. Compose once near that display size so the enlarged
# reward stays crisp; smaller consumers draw the same cached texture downscaled.
const FUSION_PAIR_DEFAULT_SIZE := Vector2(120.0, 120.0)
const PerkFusionIconKey := preload("res://scripts/characters/perk_fusion_icon_key.gd")

const PERK_SHEET_PATHS := {
	# The previous animated sheet used a saturated neon-blue treatment. Keep the
	# sheet-first lookup contract, but source the restrained traditional seal as a
	# single-frame sheet so every runtime route resolves to the same art direction.
	"common_refresh": "res://assets/sprites/perks/common_refresh_perk_icon_traditional_v2.png",
	"instant_gauge_full": "res://assets/sprites/perks/instant_gauge_full_perk_icon_sheet.png",
	"instant_dimension_gate": "res://assets/sprites/perks/instant_dimension_gate_dokkaebi_perk_icon_sheet_imagegen_v1.png",
	"instant_monkey_blessing": "res://assets/sprites/perks/instant_monkey_blessing_perk_icon_sheet.png",
	"pandora_legacy": "res://assets/sprites/perks/pandora_legacy_perk_icon_sheet.png",
	"ragnarok_hammer": "res://assets/sprites/perks/ragnarok_hammer_perk_icon_sheet.png",
	"transcendent_crown": "res://assets/sprites/perks/transcendent_crown_perk_icon_sheet.png",
	"odins_eye": "res://assets/sprites/perks/odins_eye_perk_icon_sheet.png",
	"heavenly_cape": "res://assets/sprites/perks/heavenly_cape_perk_icon_sheet.png",
	"baal_boots": "res://assets/sprites/perks/baal_boots_perk_icon_sheet.png",
	"megingjord": "res://assets/sprites/perks/megingjord_perk_icon_sheet.png",
	"hermes_shoes": "res://assets/sprites/perks/hermes_shoes_perk_icon_sheet.png",
	"horn_strawberry_mask": "res://assets/sprites/perks/horn_strawberry_mask_perk_icon_sheet.png",
	"poseidon_trident": "res://assets/sprites/perks/poseidon_trident_perk_icon_sheet.png",
	"sacred_laurel": "res://assets/sprites/perks/sacred_laurel_perk_icon_sheet.png",
	"celestial_armor": "res://assets/sprites/perks/celestial_armor_perk_icon_sheet.png",
	"angel_blessing": "res://assets/sprites/perks/angel_blessing_perk_icon_sheet.png",
	"yangui_hoechun": "res://assets/sprites/perks/yangui_hoechun_perk_icon_sheet.png",
	"samra_mansang": "res://assets/sprites/perks/accepted/feedback28/samra_mansang_perk_icon_sheet.png",
	"core_stabilize": "res://assets/sprites/perks/fusion_byproducts/core_stabilize_orb_sheet.png",
	"limit_break": "res://assets/sprites/perks/fusion_byproducts/limit_break_orb_sheet.png",
	"dual_catalyst": "res://assets/sprites/perks/fusion_byproducts/dual_catalyst_orb_sheet.png",
	"linked_arsenal": "res://assets/sprites/perks/fusion_byproducts/linked_arsenal_orb_sheet.png",
	"returning_light_step": "res://assets/sprites/perks/fusion_byproducts/returning_light_step_orb_sheet.png",
	"spellbreaker_guard": "res://assets/sprites/perks/fusion_byproducts/spellbreaker_guard_orb_sheet.png",
	"spectral_twin_throw": "res://assets/sprites/perks/fusion_byproducts/spectral_twin_throw_orb_sheet.png",
}

# The peerless-Mugong seals use two-second AutoSprite internal-motion loops.
# Their outer hanji shell is fixed, so a slower cadence lets the ink/light read
# without recreating the old rapid whole-icon breathing pulse.
const DEFAULT_PERK_SHEET_FRAME_INTERVAL_MSEC := 110.0
const PERK_SHEET_FRAME_INTERVAL_MSEC := {
	"megingjord": 250.0,
	"transcendent_crown": 250.0,
	"ragnarok_hammer": 250.0,
	"hermes_shoes": 250.0,
	"poseidon_trident": 250.0,
	"sacred_laurel": 250.0,
	"heavenly_cape": 250.0,
	"horn_strawberry_mask": 250.0,
	"odins_eye": 250.0,
	"celestial_armor": 250.0,
	"baal_boots": 250.0,
	"pandora_legacy": 250.0,
	"angel_blessing": 250.0,
	"yangui_hoechun": 250.0,
	"samra_mansang": 250.0,
	"core_stabilize": 250.0,
	"limit_break": 250.0,
	"dual_catalyst": 250.0,
	"linked_arsenal": 250.0,
	"returning_light_step": 250.0,
	"spellbreaker_guard": 250.0,
	"spectral_twin_throw": 250.0,
}

const SKILL_ICON_PATHS := {
	"soul_summon_art": "res://assets/sprites/skills/soul_summon_art_skill_orb_imagegen_v1.png",
	"dalji_vision_chain_top": "res://assets/sprites/skills/dalji_vision_chain_top_skill_orb_imagegen_v1.png",
	# TEMP placeholder: boss projectile reused until dedicated skill art exists.
	"gaksital_vision_fan_throw": "res://assets/sprites/stage1/gaksital/gaksital_fan_projectile_imagegen_v1.png",
	"cheongringwi_vision_dragon_torrent": "res://assets/sprites/skills/cheongringwi_vision_earth_vein_quake_skill_orb_imagegen_v1.png",
	"yeonmyo_vision_bonghongwe": "res://assets/sprites/skills/yeonmyo_vision_bonghongwe_skill_orb_imagegen_v1.png",
	"molewang_vision_tunnel_raid": BattleSkillIconPaths.SMASHER_SKILL_ICON_PATHS["molewang_vision_tunnel_raid"],
	"drive": "res://assets/sprites/skills/smasher_drive_skill_orb.png",
	"power_smashing": "res://assets/sprites/skills/smasher_power_smashing_skill_orb.png",
	"plasma": "res://assets/sprites/skills/smasher_hanryeongtan_skill_orb.png",
	"recovery": "res://assets/sprites/skills/smasher_recovery_skill_orb.png",
	"cleanse": "res://assets/sprites/skills/smasher_cleanse_skill_orb.png",
	"shield_kiting": "res://assets/sprites/skills/smasher_shield_kiting_skill_orb.png",
	"magnum_grip": "res://assets/sprites/skills/smasher_magnum_grip_skill_orb.png",
	"ghost_shot": "res://assets/sprites/skills/smasher_ghost_shot_skill_orb.png",
	"warp_gate": "res://assets/sprites/skills/smasher_warp_gate_skill_orb.png",
	"smasher_wheel": "res://assets/sprites/skills/smasher_wheel_skill_orb.png",
	"smasher_overdrive": "res://assets/sprites/skills/smasher_byeokryeok_yuseong_skill_orb.png",
	"void_phantom": "res://assets/sprites/skills/smasher_void_phantom_skill_orb.png",
	"nimbus_ride": "res://assets/sprites/skills/smasher_nimbus_ride_skill_orb.png",
	"shadow_step": "res://assets/sprites/skills/viper_shadow_step_skill_orb.png",
	"wall_leap_raid": "res://assets/sprites/skills/viper_wall_leap_raid_skill_orb_imagegen_v1.png",
	"ricochet_slash": "res://assets/sprites/skills/viper_ricochet_slash_skill_orb_imagegen_v2.png",
	"blade_rush": "res://assets/sprites/skills/viper_blade_rush_skill_orb.png",
	"nerve_strike": "res://assets/sprites/skills/viper_nerve_strike_skill_orb.png",
	"dive_strike": "res://assets/sprites/skills/viper_emp_strike_skill_orb.png",
	"marshal_kick": "res://assets/sprites/skills/viper_marshal_kick_skill_orb.png",
	"phantom_kick": "res://assets/sprites/skills/viper_phantom_kick_skill_orb.png",
	"dark_blade": "res://assets/sprites/skills/viper_dark_blade_skill_orb.png",
	"chaos_spear": "res://assets/sprites/skills/viper_chaos_spear_skill_orb.png",
	"core_flip": "res://assets/sprites/skills/viper_core_flip_skill_orb.png",
	"dual_glitch": "res://assets/sprites/skills/viper_dual_glitch_skill_orb.png",
	"ignition_aura": "res://assets/sprites/skills/viper_ignition_aura_skill_orb.png",
	"supply_drop": BattleSkillIconPaths.COMMANDO_SKILL_ICON_PATHS["supply_drop"],
	"emergency_supply": BattleSkillIconPaths.COMMANDO_SKILL_ICON_PATHS["emergency_supply"],
	"commando_pistol": BattleSkillIconPaths.COMMANDO_SKILL_ICON_PATHS["commando_pistol"],
	"net_gun": BattleSkillIconPaths.COMMANDO_SKILL_ICON_PATHS["net_gun"],
	"fire_support": BattleSkillIconPaths.COMMANDO_SKILL_ICON_PATHS["fire_support"],
	"bowling_trap": BattleSkillIconPaths.COMMANDO_SKILL_ICON_PATHS["bowling_trap"],
	"suicide_drone": BattleSkillIconPaths.COMMANDO_SKILL_ICON_PATHS["suicide_drone"],
	"bazooka": BattleSkillIconPaths.COMMANDO_SKILL_ICON_PATHS["bazooka"],
	"ak47": BattleSkillIconPaths.COMMANDO_SKILL_ICON_PATHS["ak47"],
}

# 비급 획득 카드 전용 표지. 전투 중 장착 초식은 SKILL_ICON_PATHS의
# 즉시 판독 가능한 술법 인장을 유지하고, 아래에 명시한 획득 카드 ID만
# 책 표지를 쓴다. 전용 표지가 없으면 UNLOCK_ALIASES의 초식 인장으로 폴백한다.
const MANUAL_ICON_PATHS := {
	"unlock_soul_summon_art": "res://assets/sprites/perks/soul_summon_art_manual_icon.png",
	"unlock_dalji_vision_chain_top": "res://assets/sprites/perks/dalji_vision_chain_top_manual_icon_imagegen_v1.png",
	# TEMP placeholder: boss projectile reused until dedicated manual art exists.
	"unlock_gaksital_vision_fan_throw": "res://assets/sprites/stage1/gaksital/gaksital_fan_projectile_imagegen_v1.png",
	"unlock_cheongringwi_vision_dragon_torrent": "res://assets/sprites/perks/cheongringwi_vision_earth_vein_quake_manual_icon_imagegen_v1.png",
	"unlock_yeonmyo_vision_bonghongwe": "res://assets/sprites/perks/yeonmyo_vision_bonghongwe_manual_icon_imagegen_v1.png",
	"unlock_molewang_vision_tunnel_raid": "res://assets/sprites/perks/molewang_vision_tunnel_raid_manual_icon_imagegen_v1.png",
	"unlock_wall_leap_raid": "res://assets/sprites/perks/viper_wall_leap_raid_manual_icon_imagegen_v1.png",
	"unlock_ricochet_slash": "res://assets/sprites/perks/viper_ricochet_slash_manual_icon_imagegen_v2.png",
	"unlock_magnum_grip": "res://assets/sprites/perks/smasher_heubinjang_manual_icon.png",
	"unlock_plasma": "res://assets/sprites/perks/smasher_hanryeongtan_manual_icon.png",
	"unlock_recovery_skill": "res://assets/sprites/perks/smasher_gyeongsinbo_manual_icon.png",
	"unlock_cleanse": "res://assets/sprites/perks/smasher_cheongsimgyeol_manual_icon.png",
	"unlock_shield_kiting": "res://assets/sprites/perks/smasher_hoecheon_biryun_manual_icon.png",
	"unlock_ghost_shot": "res://assets/sprites/perks/smasher_binghon_bigyeok_manual_icon.png",
	"unlock_warp_gate": "res://assets/sprites/perks/smasher_geongon_hwanmun_manual_icon.png",
	"unlock_smasher_wheel": "res://assets/sprites/perks/smasher_pungun_cheonseonmu_manual_icon.png",
	"unlock_smasher_overdrive": "res://assets/sprites/perks/smasher_byeokryeok_yuseong_manual_icon.png",
	"unlock_void_phantom": "res://assets/sprites/perks/smasher_void_phantom_manual_icon.png",
	# 피드백28 C6: 근두운비행 비급책(책 + 구름 전체 그림, 코덱스 승격). 전리품 보상 카드·파계승 카드가 공유한다.
	"unlock_nimbus_ride": "res://assets/sprites/perks/accepted/feedback28/smasher_nimbus_ride_manual_icon.png",
	"unlock_nerve_strike": "res://assets/sprites/perks/viper_dokyeong_jeolmaek_manual_icon.png",
	"unlock_dive_strike": "res://assets/sprites/perks/viper_cheonroe_jingak_manual_icon.png",
	"unlock_chaos_spear": "res://assets/sprites/perks/viper_honcheon_heukchang_manual_icon.png",
	"unlock_dual_glitch": "res://assets/sprites/perks/viper_ssangyeong_bunsin_manual_icon.png",
	"unlock_ignition_aura": "res://assets/sprites/perks/viper_yeomhwa_gaemaek_manual_icon.png",
	"double_marshal_kick": "res://assets/sprites/perks/viper_hwanyeong_yeongak_manual_icon.png",
	"core_flip": "res://assets/sprites/perks/viper_hwarang_bicheongak_manual_icon.png",
	"dark_blade": "res://assets/sprites/perks/viper_hyeolyeong_cham_manual_icon.png",
}

const UNLOCK_ALIASES := {
	"unlock_wall_leap_raid": "wall_leap_raid",
	"unlock_ricochet_slash": "ricochet_slash",
	"unlock_plasma": "plasma",
	"unlock_recovery_skill": "recovery",
	"unlock_cleanse": "cleanse",
	"unlock_shield_kiting": "shield_kiting",
	"unlock_magnum_grip": "magnum_grip",
	"unlock_ghost_shot": "ghost_shot",
	"unlock_warp_gate": "warp_gate",
	"unlock_smasher_wheel": "smasher_wheel",
	"unlock_smasher_overdrive": "smasher_overdrive",
	"unlock_void_phantom": "void_phantom",
	"unlock_nimbus_ride": "nimbus_ride",
	"unlock_nerve_strike": "nerve_strike",
	"unlock_dive_strike": "dive_strike",
	"unlock_chaos_spear": "chaos_spear",
	"unlock_dual_glitch": "dual_glitch",
	"unlock_ignition_aura": "ignition_aura",
	"double_marshal_kick": "phantom_kick",
	"soldier_unlock_net_gun": "net_gun",
	"soldier_unlock_fire_support": "fire_support",
	"soldier_unlock_bowling_trap": "bowling_trap",
	"soldier_unlock_suicide_drone": "suicide_drone",
	"soldier_unlock_bazooka": "bazooka",
	"soldier_unlock_ak47": "ak47",
	"soldier_pistol_perk": "commando_pistol",
}

const COMMANDO_UNLOCK_BADGE_IDS := {
	"soldier_unlock_net_gun": true,
	"soldier_unlock_fire_support": true,
	"soldier_unlock_bowling_trap": true,
	"soldier_unlock_suicide_drone": true,
	"soldier_unlock_bazooka": true,
	"soldier_unlock_ak47": true,
	"soldier_pistol_perk": true,
}

const DRAW_SCALE := {
	"dash_module_control": 1.08,
	"dash_lightweight": 1.07,
	"dash_acceleration": 1.08,
	"perk_boost_charge": 1.07,
	"perk_laurel_shield": 1.06,
	"dash_spirit": 1.06,
	"jetpack_enhance": 1.06,
	"kick_enhance": 1.06,
	"blade_amp": 1.06,
	"four_poisons": 1.06,
	"pistol_enhance": 1.06,
	"angel_blessing": 0.96,
}

const PREWARM_ASSET_TIME_BUDGET_USEC := 4000

var _texture_cache: Dictionary = {}
var _sheet_cache: Dictionary = {}
var _static_source_cache: Dictionary = {}
# 초식 이름공간 소스(draw_skill_icon). 무공 표가 같은 ID 를 가로채지 않게 _static_source_cache 와 나눈다.
var _skill_source_cache: Dictionary = {}
var _sheet_region_cache: Dictionary = {}
var _prewarm_asset_jobs: Array = []
var _prewarm_asset_index := 0
var _prewarm_asset_jobs_built := false
var _prewarm_assets_complete := false
var _prewarm_assets_debug_label := "build_jobs"


func prewarm_assets() -> void:
	while not prewarm_assets_step(PREWARM_ASSET_TIME_BUDGET_USEC):
		pass


# 초식 소켓 강화 카드 아이콘의 밝기 사본을 굽는다(보상 화면 시작 프리웜). 그리기에서는 굽지 않는다.
func prewarm_chosik_colorize() -> int:
	var baked := 0
	for skill_id: String in ChosikSocketCatalog.get_supported_skill_ids():
		var source: Dictionary = _get_icon_source(skill_id)
		if ChosikSocketIconColorize.prewarm_texture(source.get("texture", null)):
			baked += 1
	return baked


func get_prewarm_assets_debug_label() -> String:
	return _prewarm_assets_debug_label


func prewarm_assets_step(time_budget_usec: int = PREWARM_ASSET_TIME_BUDGET_USEC) -> bool:
	if _prewarm_assets_complete:
		return true
	if not _prewarm_asset_jobs_built:
		var jobs_were_injected := not _prewarm_asset_jobs.is_empty()
		if not jobs_were_injected:
			_prewarm_asset_jobs = _build_prewarm_asset_jobs()
		_prewarm_asset_index = 0
		_prewarm_asset_jobs_built = true
		if _prewarm_asset_jobs.is_empty():
			_prewarm_assets_complete = true
			_prewarm_assets_debug_label = "done"
			return true
		_update_prewarm_assets_debug_label()
		# Job-list construction can itself touch catalog data. Keep it under its
		# own sample so the first cold texture/source job is timed separately.
		if not jobs_were_injected:
			return false
	var deadline_usec: int = Time.get_ticks_usec() + maxi(0, time_budget_usec)
	while _prewarm_asset_index < _prewarm_asset_jobs.size():
		_update_prewarm_assets_debug_label()
		if not _run_prewarm_asset_job(_prewarm_asset_jobs[_prewarm_asset_index]):
			return false
		_prewarm_asset_index += 1
		if _prewarm_asset_index < _prewarm_asset_jobs.size():
			_update_prewarm_assets_debug_label()
			if Time.get_ticks_usec() >= deadline_usec:
				return false
	if _prewarm_asset_index >= _prewarm_asset_jobs.size():
		_prewarm_asset_jobs.clear()
		_prewarm_asset_index = 0
		_prewarm_assets_complete = true
		_prewarm_assets_debug_label = "done"
		return true
	return false


func _update_prewarm_assets_debug_label() -> void:
	if _prewarm_asset_index >= _prewarm_asset_jobs.size():
		_prewarm_assets_debug_label = "done"
		return
	var job_value: Variant = _prewarm_asset_jobs[_prewarm_asset_index]
	var job_type := "unknown"
	if job_value is Dictionary:
		job_type = str((job_value as Dictionary).get("type", "unknown"))
	var prefix := "first_job" if _prewarm_asset_index == 0 else "job_%03d" % _prewarm_asset_index
	_prewarm_assets_debug_label = "%s.%s" % [prefix, job_type]


# 초식 소켓 강화 카드처럼 아이콘 경로를 알아야 하는 소비자(소켓 좌표가 그림마다 다르다).
func get_icon_path(skill_id: String) -> String:
	return _get_static_path(skill_id)


# 초식 소켓 강화 종파 선택 화면처럼 아이콘의 일부만 잘라 그리는 소비자. 보상 화면 시작 프리웜(prewarm_chosik_colorize)이
# 먼저 읽어 두므로 그리기에서는 캐시만 돌려준다.
func get_icon_texture(skill_id: String) -> Texture2D:
	return _get_icon_source(skill_id).get("texture", null) as Texture2D


func draw_icon(canvas: CanvasItem, skill_id: String, rect: Rect2, alpha: float = 1.0, active: bool = true, tint: Color = Color.WHITE) -> bool:
	if canvas == null or skill_id == "":
		return false
	if skill_id == "lingpet_guardian_enhance":
		_draw_guardian_enhance_placeholder_icon(canvas, rect, alpha, active)
		return true
	# 융합 재료쌍: 조회 전용 캐시 소비+소유 절차 폴백 — 캐시 미스 프레임도
	# 융합 아이콘으로 렌더되고, 합성은 프리웜(엔트리 빌드/씬 구성) 소유라
	# 드로우 핫패스 재합성이 없다.
	if skill_id.begins_with(FUSION_PAIR_KEY_PREFIX):
		_draw_perk_fusion_pair_icon(canvas, skill_id, rect, active, alpha)
		return true
	if not _draw_icon_source(canvas, skill_id, _get_icon_source(skill_id), rect, alpha, active, tint):
		return false
	if _needs_unlock_badge(skill_id):
		_draw_unlock_badge(canvas, rect, alpha)
	return true


# 장착 초식 칸(캐릭터 정보창)은 초식 이름공간으로 그린다. 혈영참(dark_blade)·화랑비천각(core_flip)은
# 비급 무공 ID 가 초식 ID 와 같아서, draw_icon(무공 이름공간)은 그 ID 로 비급 책 표지와 획득 "+" 표식을
# 고른다. 초식 구슬 그림이 있는 초식은 늘 그 구슬을 그리고, 없는 초식만 draw_icon 조회로 넘긴다.
func draw_skill_icon(canvas: CanvasItem, skill_id: String, rect: Rect2, alpha: float = 1.0, active: bool = true, tint: Color = Color.WHITE) -> bool:
	if not SKILL_ICON_PATHS.has(skill_id):
		return draw_icon(canvas, skill_id, rect, alpha, active, tint)
	if canvas == null:
		return false
	return _draw_icon_source(canvas, skill_id, _get_skill_icon_source(skill_id), rect, alpha, active, tint)


func _draw_icon_source(canvas: CanvasItem, skill_id: String, source: Dictionary, rect: Rect2, alpha: float, active: bool, tint: Color) -> bool:
	var texture: Texture2D = source.get("texture", null)
	if texture == null:
		return false

	var draw_rect: Rect2 = _get_draw_rect(rect, skill_id, texture)
	var modulate := Color(1.0, 1.0, 1.0, alpha) if active else Color(0.48, 0.48, 0.48, 0.78 * alpha)
	var region: Rect2 = source.get("region", Rect2())
	var colorize := ChosikSocketIconColorize.is_colorize_tint(tint)
	if region.size.x > 0.0 and region.size.y > 0.0:
		if colorize:
			ChosikSocketIconColorize.draw_texture_rect_region(canvas, texture, draw_rect, region, modulate, tint)
		else:
			canvas.draw_texture_rect_region(texture, draw_rect, region, modulate)
	elif colorize:
		ChosikSocketIconColorize.draw_texture_rect(canvas, texture, draw_rect, modulate, tint)
	else:
		canvas.draw_texture_rect(texture, draw_rect, false, modulate)
	return true


func has_icon(skill_id: String) -> bool:
	if skill_id == "lingpet_guardian_enhance":
		return true
	# 융합 재료쌍 키는 파싱만 유효하면 항상 렌더 가능하다(합성 텍스처 미스
	# 프레임도 소유 절차 폴백이 담당) — 캐시 상태에 따라 has/hasn't가
	# 흔들리면 소비자 폴백 분기가 프레임마다 튄다.
	if skill_id.begins_with(FUSION_PAIR_KEY_PREFIX):
		return not PerkFusionIconKey.parse(skill_id).is_empty()
	return _get_icon_source(skill_id).get("texture", null) != null


func get_guardian_portrait_path(pet_id: String) -> String:
	var normalized := pet_id.strip_edges().to_lower()
	if normalized.is_empty() or not LingpetCatalog.has_pet(normalized):
		return ""
	return LingpetCatalog.get_visual_path(normalized, "cutin_art")


func draw_guardian_portrait(
	canvas: CanvasItem,
	pet_id: String,
	rect: Rect2,
	alpha: float = 1.0,
	active: bool = true
) -> bool:
	if canvas == null or not rect.has_area():
		return false
	var path := get_guardian_portrait_path(pet_id)
	if path.is_empty():
		return false
	# Draw is cache-only. Missing prewarm falls through to the card's procedural
	# guardian symbol instead of synchronously loading a portrait in the hot path.
	var texture: Texture2D = _texture_cache.get(path, null) as Texture2D
	if texture == null:
		return false
	var source_size := Vector2(
		maxf(1.0, float(texture.get_width())),
		maxf(1.0, float(texture.get_height()))
	)
	var fit_scale := minf(rect.size.x / source_size.x, rect.size.y / source_size.y)
	var draw_size := source_size * fit_scale
	var draw_rect := Rect2(rect.get_center() - draw_size * 0.5, draw_size)
	var tint := (
		Color(1.0, 1.0, 1.0, alpha)
		if active
		else Color(0.52, 0.52, 0.52, 0.80 * alpha)
	)
	canvas.draw_texture_rect(texture, draw_rect, false, tint)
	return true


func _draw_guardian_enhance_placeholder_icon(
	canvas: CanvasItem,
	rect: Rect2,
	alpha: float,
	active: bool
) -> void:
	var center := rect.get_center()
	var radius := minf(rect.size.x, rect.size.y) * 0.5
	var brightness := 1.0 if active else 0.5
	var jade := Color(0.28 * brightness, 0.92 * brightness, 0.68 * brightness, alpha)
	var gold := Color(1.0 * brightness, 0.80 * brightness, 0.30 * brightness, alpha)
	var ink := Color(0.03 * brightness, 0.14 * brightness, 0.12 * brightness, alpha)
	canvas.draw_circle(center, radius * 0.40, Color(jade.r, jade.g, jade.b, alpha * 0.25))
	canvas.draw_circle(center, radius * 0.26, Color(jade.r, jade.g, jade.b, alpha * 0.92))
	canvas.draw_arc(center, radius * 0.28, 0.0, TAU, 32, ink, maxf(1.2, radius * 0.05), true)
	var arrow := PackedVector2Array([
		center + Vector2(0.0, -radius * 0.42),
		center + Vector2(radius * 0.17, -radius * 0.19),
		center + Vector2(radius * 0.07, -radius * 0.19),
		center + Vector2(radius * 0.07, radius * 0.12),
		center + Vector2(-radius * 0.07, radius * 0.12),
		center + Vector2(-radius * 0.07, -radius * 0.19),
		center + Vector2(-radius * 0.17, -radius * 0.19),
	])
	canvas.draw_colored_polygon(arrow, gold)


# 애니메이션(시트) 아이콘 여부. 융합 재료쌍 합성은 항상 정적 경로 — 시트
# 재료도 임의 프레임을 얼리는 대신 결정적 정적 companion으로 합성한다.
func has_animated_icon(skill_id: String) -> bool:
	if skill_id.begins_with(FUSION_PAIR_KEY_PREFIX):
		return false
	return PERK_SHEET_PATHS.has(skill_id)


func is_icon_animation_active(skill_id: String) -> bool:
	return has_animated_icon(skill_id) and not is_static_icon_lod_active()


func is_static_icon_lod_active() -> bool:
	return (
		BattleRenderQuality.is_fps_cap_lod_active()
		or BattleRenderQuality.is_high_refresh_lod_active()
	)


# 재료쌍 합성 텍스처 준비(드로우 핫패스 밖). 슬롯 키=fusion_id — 복수
# 융합(A/B)이 동시에 표시돼도 서로의 텍스처를 몰아내지 않는다. 슬롯 안의
# cache_key=pair_id(리비전·소스 포함)/size/active — 같은 fusion_id의 키
# 변경(리비전·소스·크기)만 그 슬롯을 교체 재합성한다.
var _fusion_pair_texture_cache: Dictionary = {}
var _fusion_pair_compositions := 0
var _fusion_pair_cache_hits := 0


func prepare_fusion_pair_icon(pair_id: String, icon_size: Vector2, active: bool) -> bool:
	var cache_key := "%s|%dx%d|%d" % [pair_id, int(icon_size.x), int(icon_size.y), int(active)]
	# 히트 경로는 parse/합성 없이 슬롯 키 대조만 — 프레임 안 반복 호출 무비용.
	for slot_value: Variant in _fusion_pair_texture_cache.values():
		if slot_value is Dictionary and str((slot_value as Dictionary).get("key", "")) == cache_key:
			_fusion_pair_cache_hits += 1
			return true
	var parsed: Dictionary = PerkFusionIconKey.parse(pair_id)
	if parsed.is_empty():
		return false
	var texture: Texture2D = _compose_fusion_pair_texture(parsed, icon_size, active)
	if texture == null:
		return false
	_fusion_pair_texture_cache[str(parsed.get("fusion_id", pair_id))] = {
		"key": cache_key,
		"texture": texture,
	}
	_fusion_pair_compositions += 1
	return true


func get_fusion_pair_cache_stats() -> Dictionary:
	return {
		"textures": _fusion_pair_texture_cache.size(),
		"compositions": _fusion_pair_compositions,
		"hits": _fusion_pair_cache_hits,
	}


# 스테이지드 프리웜(업데이트/오픈 경로 소유 — CanvasItem draw 밖): 상태의
# 융합 projection을 읽어 재료쌍 텍스처를 미리 합성한다. 마커=리비전×캐시
# 서명×크기 — 무변경 재호출은 O(1) 문자열 비교로 끝나고, 드로우 소비자는
# 조회 전용(미스=절차 폴백)을 유지하므로 draw 프레임에서 합성이 없다.
var _fusion_pair_prewarm_marker := ""


func prewarm_fusion_pair_icons_for_state(runtime_state: Object, icon_size: Vector2 = FUSION_PAIR_DEFAULT_SIZE) -> int:
	if runtime_state == null or not runtime_state.has_method("get_perk_fusion_display_projection"):
		return 0
	var projection: Dictionary = runtime_state.get_perk_fusion_display_projection()
	var marker := "%s|%s|%dx%d" % [
		str(projection.get("fusion_revision", 0)),
		str(projection.get("cache_signature", 0)),
		int(icon_size.x),
		int(icon_size.y),
	]
	if marker == _fusion_pair_prewarm_marker:
		return 0
	var prepared := 0
	var complete := true
	for entry_value: Variant in projection.get("entries", []) as Array:
		if not (entry_value is Dictionary):
			continue
		var entry: Dictionary = entry_value
		if str(entry.get("type", "")) != "fusion":
			continue
		var pair_id: String = PerkFusionIconKey.build(
			str(entry.get("fusion_id", "")),
			int(entry.get("fusion_revision", 0)),
			entry.get("sources", []) as Array
		)
		if prepare_fusion_pair_icon(pair_id, icon_size, true):
			prepared += 1
		else:
			complete = false
	if complete:
		_fusion_pair_prewarm_marker = marker
	return prepared


# 드로우 경로 소비자: 조회 전용(합성·parse 없음). 저장된 cache_key가 요청
# pair_id(리비전·소스 포함)와 맞아야만 히트 — stale 리비전 텍스처를 그리지
# 않는다.
func _get_fusion_pair_cached_texture(pair_id: String) -> Texture2D:
	var wanted_prefix := pair_id + "|"
	for slot_value: Variant in _fusion_pair_texture_cache.values():
		if not (slot_value is Dictionary):
			continue
		var slot: Dictionary = slot_value
		if str(slot.get("key", "")).begins_with(wanted_prefix):
			return slot.get("texture", null) as Texture2D
	return null


# 두 재료 아이콘을 대각 분할 합성(§5 계약: 반대각 경계 — 좌상 삼각=첫
# 재료, 우하 삼각=둘째 재료, 경계 1.5px AA + 잉크 위 골드 씸 틴트).
# 각 재료는 풀사이즈로 스케일 후 마스크(반폭 압착 금지 — 모티프 보존).
# Image 합성 — 드로우 경로의 폴리곤 삼각분할·뷰포트 캡처 비용을 피한다.
# 프리웜 소유 경로 전용이라 per-pixel 루프 비용(<80x80)은 핫패스 무관.
func _compose_fusion_pair_texture(parsed: Dictionary, icon_size: Vector2, active: bool) -> Texture2D:
	var sources: Array = parsed.get("sources", []) as Array
	if sources.size() != 2:
		return null
	var width: int = maxi(8, int(round(icon_size.x)))
	var height: int = maxi(8, int(round(icon_size.y)))
	var left_image: Image = _get_fusion_source_icon(str(sources[0]), Vector2(width, height))
	var right_image: Image = _get_fusion_source_icon(str(sources[1]), Vector2(width, height))
	if left_image == null and right_image == null:
		return null
	if not active:
		if left_image != null:
			left_image.adjust_bcs(0.72, 1.0, 0.55)
		if right_image != null:
			right_image.adjust_bcs(0.72, 1.0, 0.55)
	var composed := Image.create(width, height, false, Image.FORMAT_RGBA8)
	composed.fill(Color(0.0, 0.0, 0.0, 0.0))
	var transparent := Color(0.0, 0.0, 0.0, 0.0)
	var seam_tint := Color(1.0, 0.92, 0.62)
	for y in range(height):
		for x in range(width):
			# 반대각 부호거리(px 단위): <0 = 좌상 삼각(첫 재료), >0 = 우하
			# 삼각(둘째 재료). 정사각이 아니면 y를 폭 비율로 정규화.
			var diagonal_px: float = float(x) + 0.5 + (float(y) + 0.5) * float(width) / float(height) - float(width)
			var blend: float = smoothstep(-0.75, 0.75, diagonal_px)
			var left_px: Color = left_image.get_pixel(x, y) if left_image != null else transparent
			var right_px: Color = right_image.get_pixel(x, y) if right_image != null else transparent
			var px: Color = left_px.lerp(right_px, blend)
			if absf(diagonal_px) < 0.9 and px.a > 0.05:
				# 씸은 잉크 위 RGB 틴트만 — 알파를 새로 만들지 않는다
				# (코너 투명 계약, perk_fusion_icon_runtime_smoke).
				px = Color(
					lerpf(px.r, seam_tint.r, 0.35),
					lerpf(px.g, seam_tint.g, 0.35),
					lerpf(px.b, seam_tint.b, 0.35),
					px.a
				)
			composed.set_pixel(x, y, px)
	return ImageTexture.create_from_image(composed)


# 재료 소스 아이콘의 결정적 정적 이미지. 정적 PNG가 있으면 그 텍스처를,
# 시트만 있으면(임의 프레임 얼림 금지) 아이콘 id 해시 기반의 결정적
# 그라디언트 플레이스홀더를 쓴다.
func _get_fusion_source_icon(perk_id: String, target_size: Vector2) -> Image:
	var width: int = maxi(1, int(round(target_size.x)))
	var height: int = maxi(1, int(round(target_size.y)))
	var static_path: String = _get_static_path(perk_id)
	if static_path != "":
		var texture: Texture2D = _get_texture(static_path)
		if texture != null:
			var image: Image = texture.get_image()
			if image != null and not image.is_empty():
				image = image.duplicate()
				if image.is_compressed():
					image.decompress()
				image.convert(Image.FORMAT_RGBA8)
				image.resize(width, height, Image.INTERPOLATE_LANCZOS)
				return image
	var seed_hash: int = hash(perk_id)
	var base_color := Color.from_hsv(float(seed_hash % 360) / 360.0, 0.55, 0.85, 1.0)
	var placeholder := Image.create(width, height, false, Image.FORMAT_RGBA8)
	for y in range(height):
		var row_shade: float = 0.75 + 0.25 * (1.0 - float(y) / maxf(1.0, float(height - 1)))
		var row_color := Color(base_color.r * row_shade, base_color.g * row_shade, base_color.b * row_shade, 1.0)
		for x in range(width):
			placeholder.set_pixel(x, y, row_color)
	return placeholder


# 소유 폴백 아트: PNG가 전부 실패해도 융합 아이콘은 렌더 가능해야 한다.
# 원/링 기반 절차 드로우 — draw_colored_polygon 삼각분할 위험 회피.
func _draw_perk_fusion_icon(canvas: CanvasItem, rect: Rect2, active: bool) -> void:
	var center: Vector2 = rect.get_center()
	var radius: float = minf(rect.size.x, rect.size.y) * 0.42
	var body_color := Color(0.72, 0.46, 0.98, 1.0 if active else 0.6)
	canvas.draw_circle(center, radius, Color(0.16, 0.10, 0.24, 0.9))
	canvas.draw_arc(center, radius * 0.92, 0.0, TAU, 24, body_color, 2.0, true)
	canvas.draw_circle(center + Vector2(-radius * 0.3, 0.0), radius * 0.34, Color(0.5, 0.75, 1.0, 0.85))
	canvas.draw_circle(center + Vector2(radius * 0.3, 0.0), radius * 0.34, Color(1.0, 0.62, 0.42, 0.85))
	canvas.draw_arc(center, radius * 0.45, 0.0, TAU, 16, Color(1.0, 0.9, 0.6, 0.9), 1.5, true)


# 재료쌍 표시 아이콘의 소유 드로우 진입점(합성 텍스처 캐시 소비). 미스는
# 저비용 절차 폴백 — 드로우 핫패스에서 합성하지 않는다(프리웜은 엔트리
# 빌드/씬 구성 시점 소유).
func _draw_perk_fusion_pair_icon(canvas: CanvasItem, pair_id: String, rect: Rect2, active: bool, alpha: float = 1.0) -> void:
	var cached: Texture2D = _get_fusion_pair_cached_texture(pair_id)
	if cached != null:
		var modulate := Color(1.0, 1.0, 1.0, alpha) if active else Color(0.48, 0.48, 0.48, 0.78 * alpha)
		canvas.draw_texture_rect(cached, rect, false, modulate)
		return
	_draw_perk_fusion_icon(canvas, rect, active)


func covered_ids() -> Array:
	var ids: Array = []
	for key in FUSION_OFFER_ICON_PATHS.keys():
		ids.append(str(key))
	for key in PERK_ICON_PATHS.keys():
		ids.append(str(key))
	for key in SKILL_ICON_PATHS.keys():
		ids.append(str(key))
	for key in UNLOCK_ALIASES.keys():
		ids.append(str(key))
	return ids


func _build_prewarm_asset_jobs() -> Array:
	var jobs: Array = []
	for key in PERK_ICON_PATHS.keys():
		jobs.append({"type": "texture", "path": str(PERK_ICON_PATHS[key])})
	for key in SKILL_ICON_PATHS.keys():
		jobs.append({"type": "texture", "path": str(SKILL_ICON_PATHS[key])})
	for key in MANUAL_ICON_PATHS.keys():
		jobs.append({"type": "texture", "path": str(MANUAL_ICON_PATHS[key])})
	for key in PERK_SHEET_PATHS.keys():
		jobs.append({"type": "sheet", "path": str(PERK_SHEET_PATHS[key])})
	for skill_id in covered_ids():
		jobs.append({"type": "source", "id": str(skill_id)})
	var guardian_paths := {}
	for pet_id in LingpetCatalog.get_debug_pet_ids():
		var portrait_path := LingpetCatalog.get_visual_path(pet_id, "cutin_art")
		if not portrait_path.is_empty():
			guardian_paths[portrait_path] = true
	var sorted_guardian_paths: Array = guardian_paths.keys()
	sorted_guardian_paths.sort()
	for portrait_path_value in sorted_guardian_paths:
		jobs.append({"type": "guardian_portrait", "path": str(portrait_path_value)})
	return jobs


func _run_prewarm_asset_job(job_value: Variant) -> bool:
	if not (job_value is Dictionary):
		return true
	var job: Dictionary = job_value
	match str(job.get("type", "")):
		"texture":
			_touch_texture(_get_texture(str(job.get("path", ""))))
		"sheet":
			_touch_texture(_get_sheet_texture(str(job.get("path", ""))))
		"source":
			var source: Dictionary = _get_icon_source(str(job.get("id", "")))
			_static_source_cache[str(job.get("id", ""))] = source
			_prewarm_circular_skill_source(str(job.get("id", "")))
			# 장착 초식 칸 소스. 구슬 텍스처는 앞선 texture 작업이 이미 읽었다(파일 읽기 없음).
			if SKILL_ICON_PATHS.has(str(job.get("id", ""))):
				_get_skill_icon_source(str(job.get("id", "")))
			_touch_texture(source.get("texture", null))
		"guardian_portrait":
			# The imported artifact is preferred, but its terminal ResourceLoader
			# harvest can still finalize GPU data for hundreds of ms. Keep request,
			# LOADED barrier, worker harvest, and cache commit as separate calls.
			var path := str(job.get("path", ""))
			var result := ProjectResourceLoader.prewarm_texture_threaded_step(
				path,
				"Missing imported runtime perk portrait at %s",
				"Failed to load imported runtime perk portrait at %s",
				15_000,
				1200,
				true,
				true,
				false,
				true
			)
			if not bool(result.get("done", true)):
				_prewarm_assets_debug_label += ".%s" % str(result.get("phase", "status_poll"))
				return false
			var portrait_texture: Texture2D = result.get("texture", null) as Texture2D
			if portrait_texture != null:
				_texture_cache[path] = portrait_texture
			_touch_texture(portrait_texture)
	return true


func _prewarm_circular_skill_source(skill_id: String) -> void:
	var resolved := _resolve_skill_icon_id(skill_id)
	if _circular_skill_sources.has(resolved):
		return
	var source: Dictionary = {}
	if SKILL_ICON_PATHS.has(resolved):
		# Preserve circular skill HUD identity even when an unlock alias has a
		# different rectangular manual icon. Ordinary mugong use their source/atlas.
		var skill_texture := _get_texture(str(SKILL_ICON_PATHS[resolved]))
		if skill_texture != null:
			source = {"texture": SkillOrbTextureNormalizer.normalize(resolved, skill_texture), "region": Rect2()}
	else:
		source = _get_icon_source(skill_id)
	var texture: Texture2D = source.get("texture")
	if texture == null:
		return
	var filtered := CanvasTexture.new()
	filtered.diffuse_texture = texture
	filtered.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_circular_skill_sources[resolved] = {"texture": filtered, "region": source.get("region", Rect2())}
	_touch_texture(filtered)


func _get_icon_source(skill_id: String) -> Dictionary:
	# 융합 재료쌍 키: 조회 전용(드로우 핫패스 — 합성 금지). 미스={} →
	# 소비자 폴백 심볼이 그 프레임을 담당하고, 프리웜(엔트리 빌드/씬 구성
	# 시점)이 다음 표시 전에 채운다.
	if skill_id.begins_with(FUSION_PAIR_KEY_PREFIX):
		var pair_texture: Texture2D = _get_fusion_pair_cached_texture(skill_id)
		if pair_texture != null:
			return {"texture": pair_texture, "region": Rect2(Vector2.ZERO, pair_texture.get_size())}
		return {}
	var sheet_path: String = str(PERK_SHEET_PATHS.get(skill_id, ""))
	if sheet_path != "":
		var sheet_texture: Texture2D = _get_sheet_texture(sheet_path)
		if sheet_texture != null:
			return {
				"texture": sheet_texture,
				"region": _get_sheet_region(sheet_texture, skill_id),
			}

	if _static_source_cache.has(skill_id):
		var cached_source: Variant = _static_source_cache[skill_id]
		if cached_source is Dictionary:
			return cached_source
		_static_source_cache.erase(skill_id)

	var path: String = _get_static_path(skill_id)
	if path == "":
		return {}
	var texture: Texture2D = _get_texture(path)
	if texture == null:
		return {}
	# 비급책은 완성된 투명 실루엣이므로 원형 초식 구슬의 crop/zoom 정규화를
	# 적용하지 않는다. 같은 plasma 호환 id를 쓰더라도 책 외곽을 보존해야 한다.
	if not MANUAL_ICON_PATHS.has(skill_id):
		texture = SkillOrbTextureNormalizer.normalize(_resolve_skill_icon_id(skill_id), texture)
	var source := {"texture": texture, "region": Rect2()}
	_static_source_cache[skill_id] = source
	return source


# SKILL_ICON_PATHS 에 있는 초식만 부른다. 무공·비급 표를 거치지 않고 그 초식의 구슬을 쓴다.
func _get_skill_icon_source(skill_id: String) -> Dictionary:
	var cached_source: Variant = _skill_source_cache.get(skill_id, null)
	if cached_source is Dictionary:
		return cached_source
	var texture: Texture2D = _get_texture(str(SKILL_ICON_PATHS[skill_id]))
	if texture == null:
		return {}
	var source := {"texture": SkillOrbTextureNormalizer.normalize(skill_id, texture), "region": Rect2()}
	_skill_source_cache[skill_id] = source
	return source


func _get_static_path(skill_id: String) -> String:
	if FUSION_OFFER_ICON_PATHS.has(skill_id):
		return str(FUSION_OFFER_ICON_PATHS[skill_id])
	if PERK_ICON_PATHS.has(skill_id):
		return str(PERK_ICON_PATHS[skill_id])
	if MANUAL_ICON_PATHS.has(skill_id):
		return str(MANUAL_ICON_PATHS[skill_id])
	var resolved_id: String = _resolve_skill_icon_id(skill_id)
	if SKILL_ICON_PATHS.has(resolved_id):
		return str(SKILL_ICON_PATHS[resolved_id])
	return ""


func _resolve_skill_icon_id(skill_id: String) -> String:
	return str(UNLOCK_ALIASES.get(skill_id, skill_id))


func _get_texture(path: String) -> Texture2D:
	if _texture_cache.has(path):
		return _texture_cache[path]
	var texture: Texture2D = null
	if bool(VRAM_COMPRESSED_ICON_PATHS.get(path, false)) or path in BattleSkillIconPaths.PAINTERLY_ICON_PATHS:
		texture = ProjectResourceLoader.load_imported_texture(
			path,
			"Missing VRAM-compressed runtime perk icon at %s",
			"Failed to load VRAM-compressed runtime perk icon at %s"
		)
	else:
		texture = ProjectResourceLoader.load_texture(
			path,
			"Missing runtime perk icon at %s",
			"Failed to load runtime perk icon at %s"
		)
	_texture_cache[path] = texture
	return texture


func _get_imported_texture(path: String) -> Texture2D:
	if _texture_cache.has(path):
		return _texture_cache[path]
	var texture := ProjectResourceLoader.load_imported_texture(
		path,
		"Missing imported runtime perk portrait at %s",
		"Failed to load imported runtime perk portrait at %s"
	)
	_texture_cache[path] = texture
	return texture


func _get_sheet_texture(path: String) -> Texture2D:
	if _sheet_cache.has(path):
		return _sheet_cache[path]
	var texture: Texture2D = ProjectResourceLoader.load_texture(
		path,
		"Missing runtime perk icon sheet at %s",
		"Failed to load runtime perk icon sheet at %s"
	)
	_sheet_cache[path] = texture
	return texture


func _get_sheet_region(texture: Texture2D, skill_id: String) -> Rect2:
	var cache_key: String = str(texture.get_rid().get_id())
	var region_data: Dictionary = {}
	if _sheet_region_cache.has(cache_key):
		var cached_region_data: Variant = _sheet_region_cache[cache_key]
		if cached_region_data is Dictionary:
			region_data = cached_region_data
	if region_data.is_empty():
		var frame_size_new: int = max(1, texture.get_height())
		var frame_count_new: int = max(1, int(floor(float(texture.get_width()) / float(frame_size_new))))
		region_data = {
			"frame_size": frame_size_new,
			"frame_count": frame_count_new,
		}
		_sheet_region_cache[cache_key] = region_data
	var frame_size: int = int(region_data.get("frame_size", max(1, texture.get_height())))
	var frame_count: int = int(region_data.get("frame_count", 1))
	var frame_index := get_icon_frame_index_for_time(
		skill_id,
		frame_count,
		Time.get_ticks_msec(),
		is_static_icon_lod_active()
	)
	return Rect2(Vector2(float(frame_index * frame_size), 0.0), Vector2(float(frame_size), float(frame_size)))


func get_icon_frame_interval_msec(skill_id: String) -> float:
	return get_icon_frame_interval_msec_for_id(skill_id)


static func get_icon_frame_interval_msec_for_id(skill_id: String) -> float:
	return maxf(
		1.0,
		float(PERK_SHEET_FRAME_INTERVAL_MSEC.get(skill_id, DEFAULT_PERK_SHEET_FRAME_INTERVAL_MSEC))
	)


static func get_icon_frame_index_for_time(
	skill_id: String,
	frame_count: int,
	ticks_msec: int,
	static_lod_active: bool
) -> int:
	if static_lod_active or frame_count <= 1:
		return 0
	var frame_interval_msec := get_icon_frame_interval_msec_for_id(skill_id)
	return int(floor(float(maxi(0, ticks_msec)) / frame_interval_msec)) % frame_count


func _get_draw_rect(rect: Rect2, skill_id: String, texture: Texture2D) -> Rect2:
	var scale: float = float(DRAW_SCALE.get(skill_id, 1.0))
	if UNLOCK_ALIASES.has(skill_id):
		scale = min(scale, 0.98)
	var size: Vector2 = rect.size * scale
	var source_w: float = max(1.0, float(texture.get_width()))
	var source_h: float = max(1.0, float(texture.get_height()))
	if source_w > source_h * 1.5:
		source_w = source_h
	var aspect: float = source_w / source_h
	if aspect > 1.0:
		size.y = size.x / aspect
	else:
		size.x = size.y * aspect
	return Rect2(rect.get_center() - size * 0.5, size)


func _needs_unlock_badge(skill_id: String) -> bool:
	return MANUAL_ICON_PATHS.has(skill_id) or skill_id.begins_with("unlock_") or bool(COMMANDO_UNLOCK_BADGE_IDS.get(skill_id, false))


func _draw_unlock_badge(canvas: CanvasItem, rect: Rect2, alpha: float) -> void:
	var radius: float = max(6.0, min(rect.size.x, rect.size.y) * 0.17)
	var center: Vector2 = rect.end - Vector2(radius * 0.9, radius * 0.9)
	canvas.draw_circle(center, radius + 1.5, Color(4.0 / 255.0, 12.0 / 255.0, 18.0 / 255.0, 0.92 * alpha))
	canvas.draw_circle(center, radius, Color(0.0, 215.0 / 255.0, 1.0, 0.95 * alpha))
	canvas.draw_line(center + Vector2(-radius * 0.45, 0.0), center + Vector2(radius * 0.45, 0.0), Color.WHITE, 2.0)
	canvas.draw_line(center + Vector2(0.0, -radius * 0.45), center + Vector2(0.0, radius * 0.45), Color.WHITE, 2.0)


func _touch_texture(texture: Texture2D) -> void:
	if texture == null:
		return
	texture.get_width()
	texture.get_height()

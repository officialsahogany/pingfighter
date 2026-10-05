extends RefCounted

const SMASHER_SKILL_ICON_PATHS := {
	"soul_summon_art": "res://assets/sprites/skills/soul_summon_art_skill_orb_imagegen_v1.png",
	"dalji_vision_chain_top": "res://assets/sprites/skills/dalji_vision_chain_top_skill_orb_imagegen_v1.png",
	# TEMP placeholder: replace with commissioned Gaksital Vision skill art.
	"gaksital_vision_fan_throw": "res://assets/sprites/stage1/gaksital/gaksital_fan_projectile_imagegen_v1.png",
	"cheongringwi_vision_dragon_torrent": "res://assets/sprites/skills/cheongringwi_vision_earth_vein_quake_skill_orb_imagegen_v1.png",
	"yeonmyo_vision_bonghongwe": "res://assets/sprites/skills/yeonmyo_vision_bonghongwe_skill_orb_imagegen_v1.png",
	"molewang_vision_tunnel_raid": "res://assets/sprites/skills/molewang_vision_tunnel_raid_skill_orb_watercolor_unified_v1.png",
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
	# 피드백26-2: 근두운비행 중 초식 3장(벼락여우 아이콘 차용, 운폭낙하는 근두운 아이콘 임시).
	# 실플레이 9차(2026-09-16): 벼락여우 카드 아트(정사각)를 근두운 구슬 테(금테·원형 알파)에 담은 파생 비트맵.
	"nimbus_solar_bolt": "res://assets/sprites/skills/smasher_nimbus_solar_bolt_skill_orb.png",
	"nimbus_thunder_orb": "res://assets/sprites/skills/smasher_nimbus_thunder_orb_skill_orb.png",
	# 피드백28 C8 후속: 근두운활주 전용 구슬(코덱스 승격 accepted/feedback28, 수평 활주 구름).
	"nimbus_glide_dash": "res://assets/sprites/skills/accepted/feedback28/smasher_nimbus_glide_dash_skill_orb.png",
	"nimbus_cloud_drop": "res://assets/sprites/skills/smasher_nimbus_ride_skill_orb.png",
}

const VIPER_SKILL_ICON_PATHS := {
	"soul_summon_art": "res://assets/sprites/skills/soul_summon_art_skill_orb_imagegen_v1.png",
	"dalji_vision_chain_top": "res://assets/sprites/skills/dalji_vision_chain_top_skill_orb_imagegen_v1.png",
	# TEMP placeholder: replace with commissioned Gaksital Vision skill art.
	"gaksital_vision_fan_throw": "res://assets/sprites/stage1/gaksital/gaksital_fan_projectile_imagegen_v1.png",
	"cheongringwi_vision_dragon_torrent": "res://assets/sprites/skills/cheongringwi_vision_earth_vein_quake_skill_orb_imagegen_v1.png",
	"yeonmyo_vision_bonghongwe": "res://assets/sprites/skills/yeonmyo_vision_bonghongwe_skill_orb_imagegen_v1.png",
	"molewang_vision_tunnel_raid": "res://assets/sprites/skills/molewang_vision_tunnel_raid_skill_orb_watercolor_unified_v1.png",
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
}

const COMMANDO_SKILL_ICON_PATHS := {
	"soul_summon_art": "res://assets/sprites/skills/soul_summon_art_skill_orb_imagegen_v1.png",
	"dalji_vision_chain_top": "res://assets/sprites/skills/dalji_vision_chain_top_skill_orb_imagegen_v1.png",
	# TEMP placeholder: replace with commissioned Gaksital Vision skill art.
	"gaksital_vision_fan_throw": "res://assets/sprites/stage1/gaksital/gaksital_fan_projectile_imagegen_v1.png",
	"cheongringwi_vision_dragon_torrent": "res://assets/sprites/skills/cheongringwi_vision_earth_vein_quake_skill_orb_imagegen_v1.png",
	"yeonmyo_vision_bonghongwe": "res://assets/sprites/skills/yeonmyo_vision_bonghongwe_skill_orb_imagegen_v1.png",
	"molewang_vision_tunnel_raid": "res://assets/sprites/skills/molewang_vision_tunnel_raid_skill_orb_watercolor_unified_v1.png",
	"supply_drop": "res://assets/sprites/skills/commando_supply_drop_skill_orb_hwangyeok_v1.png",
	"emergency_supply": "res://assets/sprites/skills/commando_emergency_supply_skill_orb_hwangyeok_v1.png",
	"commando_pistol": "res://assets/sprites/skills/commando_pistol_skill_orb_hwangyeok_v1.png",
	"net_gun": "res://assets/sprites/skills/commando_net_gun_skill_orb_hwangyeok_v1.png",
	"fire_support": "res://assets/sprites/skills/commando_fire_support_skill_orb_hwangyeok_v1.png",
	"bowling_trap": "res://assets/sprites/skills/commando_bowling_trap_skill_orb_hwangyeok_v1.png",
	"suicide_drone": "res://assets/sprites/skills/commando_suicide_drone_skill_orb_hwangyeok_v1.png",
	"ak47": "res://assets/sprites/skills/commando_ak47_skill_orb_hwangyeok_v1.png",
	"bazooka": "res://assets/sprites/skills/commando_bazooka_skill_orb_hwangyeok_v1.png",
}

# Imported watercolor sources must keep their bounded VRAM representation in
# battle, background prewarm and perk UI, including a cold first consumer.
const PAINTERLY_ICON_PATHS := [
	SMASHER_SKILL_ICON_PATHS["molewang_vision_tunnel_raid"],
]

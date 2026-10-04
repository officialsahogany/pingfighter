extends RefCounted

const SMASHER_POWER_SMASHING_CUTIN_FALLBACK_SHEET_PATH := "res://assets/ui/skill_cutin/smasher_cheolloegyeok_cutin_mika_v2.png"
const SMASHER_POWER_SMASHING_CUTIN_SHEET_PATH := SMASHER_POWER_SMASHING_CUTIN_FALLBACK_SHEET_PATH
const SMASHER_POWER_SMASHING_CUTIN_SHEET_PAGE_PATHS := [
	"res://assets/ui/skill_cutin/smasher_cheolloegyeok_cutin_mika_v3_page_01.png",
	"res://assets/ui/skill_cutin/smasher_cheolloegyeok_cutin_mika_v3_page_02.png",
	"res://assets/ui/skill_cutin/smasher_cheolloegyeok_cutin_mika_v3_page_03.png",
	"res://assets/ui/skill_cutin/smasher_cheolloegyeok_cutin_mika_v3_page_04.png",
]
const SMASHER_GHOST_SMASHING_CUTIN_FALLBACK_SHEET_PATH := "res://assets/ui/skill_cutin/smasher_ghost_smashing_cutin_sheet.png"
const SMASHER_GHOST_SMASHING_CUTIN_SHEET_PATH := SMASHER_GHOST_SMASHING_CUTIN_FALLBACK_SHEET_PATH
const SMASHER_GHOST_SMASHING_CUTIN_SHEET_PAGE_PATHS := [
	"res://assets/ui/skill_cutin/smasher_binghon_bigeok_cutin_miryang_v2_page_01.png",
	"res://assets/ui/skill_cutin/smasher_binghon_bigeok_cutin_miryang_v2_page_02.png",
	"res://assets/ui/skill_cutin/smasher_binghon_bigeok_cutin_miryang_v2_page_03.png",
	"res://assets/ui/skill_cutin/smasher_binghon_bigeok_cutin_miryang_v2_page_04.png",
]
const SMASHER_VOID_PHANTOM_CUTIN_FALLBACK_SHEET_PATH := SMASHER_GHOST_SMASHING_CUTIN_FALLBACK_SHEET_PATH
const SMASHER_VOID_PHANTOM_CUTIN_SHEET_PATH := SMASHER_VOID_PHANTOM_CUTIN_FALLBACK_SHEET_PATH
const SMASHER_VOID_PHANTOM_CUTIN_SHEET_PAGE_PATHS := [
	"res://assets/ui/skill_cutin/smasher_void_phantom_cutin_miryang_v1_page_01.png",
	"res://assets/ui/skill_cutin/smasher_void_phantom_cutin_miryang_v1_page_02.png",
	"res://assets/ui/skill_cutin/smasher_void_phantom_cutin_miryang_v1_page_03.png",
	"res://assets/ui/skill_cutin/smasher_void_phantom_cutin_miryang_v1_page_04.png",
]
const SMASHER_PUNGUN_CHEONSEONMU_CUTIN_FALLBACK_SHEET_PATH := "res://assets/ui/skill_cutin/smasher_pungun_cheonseonmu_cutin_miryang_sheet_v1.png"
const SMASHER_PUNGUN_CHEONSEONMU_CUTIN_SHEET_PATH := SMASHER_PUNGUN_CHEONSEONMU_CUTIN_FALLBACK_SHEET_PATH
const SMASHER_PUNGUN_CHEONSEONMU_CUTIN_SHEET_PAGE_PATHS := [
	"res://assets/ui/skill_cutin/smasher_pungun_cheonseonmu_cutin_miryang_sheet_v3_page_01.png",
	"res://assets/ui/skill_cutin/smasher_pungun_cheonseonmu_cutin_miryang_sheet_v3_page_02.png",
	"res://assets/ui/skill_cutin/smasher_pungun_cheonseonmu_cutin_miryang_sheet_v3_page_03.png",
	"res://assets/ui/skill_cutin/smasher_pungun_cheonseonmu_cutin_miryang_sheet_v3_page_04.png",
]
const VIPER_PHANTOM_KICK_CUTIN_SHEET_PATH := "res://assets/ui/skill_cutin/viper_phantom_kick_cutin_sheet.png"
const VIPER_PHANTOM_KICK_CUTIN_SHEET_PAGE_PATHS := [
	"res://assets/ui/skill_cutin/viper_serin_phantom_kick_v14_page_01.png",
	"res://assets/ui/skill_cutin/viper_serin_phantom_kick_v14_page_02.png",
	"res://assets/ui/skill_cutin/viper_serin_phantom_kick_v14_page_03.png",
	"res://assets/ui/skill_cutin/viper_serin_phantom_kick_v14_page_04.png",
]
const SMASHER_DRIVE_CUTIN_BACKPLATE_PATH := "res://assets/ui/skill_cutin/drive/drive_cutin_backplate.png"
const SMASHER_DRIVE_CUTIN_ARC_PATH := "res://assets/ui/skill_cutin/drive/drive_cutin_arc.png"
const SMASHER_DRIVE_CUTIN_CHARACTER_PATH := "res://assets/ui/skill_cutin/drive/drive_cutin_byeokryeok_mika_v1.png"
const SMASHER_DRIVE_CUTIN_PARTICLE_PATH := "res://assets/ui/skill_cutin/drive/drive_cutin_particle.png"
const SMASHER_SHIELD_KITING_CUTIN_CHARACTER_PATH := "res://assets/ui/skill_cutin/smasher_hoecheon_biryun_cutin_mika_v1.png"
const SMASHER_OVERDRIVE_CUTIN_CHARACTER_PATH := "res://assets/ui/skill_cutin/smasher_byeokryeok_yuseong_cutin_miryang_still_v1.png"
const LINGPET_ACQUIRE_RESONANCE_PORTAL_PATH := "res://assets/sprites/lingpet/effects/lingpet_acquire_resonance_backplate_imagegen_v1.png"


# Profiles and both prewarm consumers
# resolve the same skill identity here. Legacy fallback paths remain compatible,
# but paged skills never include them in entry or unlock requests.
const SKILL_SHEET_PROFILES := {
	"power_smashing": {"sheet_path": SMASHER_POWER_SMASHING_CUTIN_FALLBACK_SHEET_PATH, "sheet_paths": SMASHER_POWER_SMASHING_CUTIN_SHEET_PAGE_PATHS},
	"ghost_shot": {"sheet_path": SMASHER_GHOST_SMASHING_CUTIN_FALLBACK_SHEET_PATH, "sheet_paths": SMASHER_GHOST_SMASHING_CUTIN_SHEET_PAGE_PATHS},
	"void_phantom": {"sheet_path": SMASHER_VOID_PHANTOM_CUTIN_FALLBACK_SHEET_PATH, "sheet_paths": SMASHER_VOID_PHANTOM_CUTIN_SHEET_PAGE_PATHS},
	"smasher_wheel": {"sheet_path": SMASHER_PUNGUN_CHEONSEONMU_CUTIN_FALLBACK_SHEET_PATH, "sheet_paths": SMASHER_PUNGUN_CHEONSEONMU_CUTIN_SHEET_PAGE_PATHS},
	"phantom_kick": {"sheet_path": VIPER_PHANTOM_KICK_CUTIN_SHEET_PATH, "sheet_paths": VIPER_PHANTOM_KICK_CUTIN_SHEET_PAGE_PATHS},
}
const SMASHER_MAGNUM_GRIP_CUTIN_CHARACTER_PATH := "res://assets/ui/skill_cutin/smasher_magnum_grip_cutin_miryang_still_v1.png"
const SMASHER_HANRYEONGTAN_CUTIN_CHARACTER_PATH := "res://assets/ui/skill_cutin/smasher_hanryeongtan_cutin_miryang_still_v1.png"
const SMASHER_ALWAYS_TEXTURE_PATHS := [
	SMASHER_DRIVE_CUTIN_BACKPLATE_PATH,
	SMASHER_DRIVE_CUTIN_ARC_PATH,
	SMASHER_DRIVE_CUTIN_CHARACTER_PATH,
	SMASHER_DRIVE_CUTIN_PARTICLE_PATH,
	SMASHER_SHIELD_KITING_CUTIN_CHARACTER_PATH,
	SMASHER_MAGNUM_GRIP_CUTIN_CHARACTER_PATH,
	SMASHER_HANRYEONGTAN_CUTIN_CHARACTER_PATH,
	SMASHER_OVERDRIVE_CUTIN_CHARACTER_PATH,
]


static func get_skill_sheet_profile(skill: String) -> Dictionary:
	return SKILL_SHEET_PROFILES.get(skill, {})


static func get_skill_sheet_paths(skill: String) -> Array:
	var profile := get_skill_sheet_profile(skill)
	var pages: Array = profile.get("sheet_paths", [])
	if not pages.is_empty(): return pages.duplicate()
	var fallback := str(profile.get("sheet_path", ""))
	return [] if fallback.is_empty() else [fallback]


static func get_equipped_sheet_paths(character: String, equipped: Array) -> Array:
	var result: Array = []
	for value in equipped:
		var skill := str(value)
		if character == "viper" and skill != "phantom_kick": continue
		if character == "smasher" and skill == "phantom_kick": continue
		if character not in ["smasher", "viper"]: continue
		for path in get_skill_sheet_paths(skill):
			if not result.has(path): result.append(path)
	return result


static func get_always_texture_paths(character: String) -> Array:
	return SMASHER_ALWAYS_TEXTURE_PATHS.duplicate() if character == "smasher" else []


static func get_asset_prewarm_paths(character: String, equipped: Array) -> Array:
	var result := get_equipped_sheet_paths(character, equipped)
	result.append_array(get_always_texture_paths(character))
	return result

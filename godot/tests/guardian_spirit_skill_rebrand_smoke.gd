extends SceneTree

const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const ACTIVE_SKILLS := {
	"maribo_hydro_sphere": ["창해수창", "res://assets/sprites/lingpet/maribo_hydro_sphere_skill_icon_hwangyeok_v2.png"],
	"maribo_bubble_trap": ["수옥결계", "res://assets/sprites/lingpet/maribo_bubble_trap_skill_icon_hwangyeok_v2.png"],
	"lunabi_headbutt": ["월각돌진", "res://assets/sprites/lingpet/lunabi_headbutt_skill_icon_hwangyeok_v2.png"],
	"milkring_milk_production": ["백유영약", "res://assets/sprites/lingpet/milkring_milk_production_skill_icon_hwangyeok_v2.png"],
	"milkring_milk_shot": ["백유연포", "res://assets/sprites/lingpet/milkring_milk_shot_skill_icon_hwangyeok_v2.png"],
	"volty_bomb_surprise": ["벽력화탄", "res://assets/sprites/lingpet/volty_bomb_surprise_skill_icon_hwangyeok_v2.png"],
	"volty_gatling_burst": ["벽력연환포", "res://assets/sprites/lingpet/volty_gatling_burst_skill_icon_hwangyeok_v2.png"],
	"lumion_thunder_orb": ["뇌령주", "res://assets/sprites/lingpet/lumion_thunder_orb_skill_icon_hwangyeok_v2.png"],
	"lumion_solar_bolt": ["천뢰반격", "res://assets/sprites/lingpet/lumion_solar_bolt_skill_icon_hwangyeok_v2.png"],
	"orbi_gravity_accel": ["지맥역류", "res://assets/sprites/lingpet/orbi_gravity_accel_skill_icon_hwangyeok_v2.png"],
	"orbi_dwarf_magic": ["축신주", "res://assets/sprites/lingpet/orbi_dwarf_magic_skill_icon_hwangyeok_v2.png"],
	"red_dragon_dragon_breath": ["용염토식", "res://assets/sprites/lingpet/red_dragon_dragon_breath_skill_icon_hwangyeok_v2.png"],
	"red_dragon_dragon_wing": ["비룡풍진", "res://assets/sprites/lingpet/red_dragon_dragon_wing_skill_icon_hwangyeok_v2.png"],
	"baekrin_mokrin_transform": ["목린변신", "res://assets/sprites/lingpet/baekrin_mokrin_transform_skill_icon_hwangyeok_v2.png"],
	"baekrin_saddle": ["백린의안장", "res://assets/sprites/lingpet/baekrin_saddle_skill_icon_hwangyeok_v2.png"],
	"koyora_puppet_control": ["홍사조종술", "res://assets/sprites/lingpet/koyora_puppet_control_skill_icon_hwangyeok_v2.png"],
	"koyora_doll_curse": ["목우저주진", "res://assets/sprites/lingpet/koyora_doll_curse_skill_icon_hwangyeok_v2.png"],
	"nekuring_skeleton_archer": ["백골궁수진", "res://assets/sprites/lingpet/nekuring_skeleton_archer_skill_icon_imagegen_v1.png"],
	"nekuring_bone_barrier": ["백골호신진", "res://assets/sprites/lingpet/nekuring_bone_barrier_skill_icon_imagegen_v1.png"],
	"monkeyring_banana_slice": ["파초미끄럼", "res://assets/sprites/lingpet/monkeyring_banana_slice_skill_icon_hwangyeok_v2.png"],
	"monkeyring_wild_roar": ["산왕호령", "res://assets/sprites/lingpet/monkeyring_wild_roar_skill_icon_hwangyeok_v2.png"],
	"rabi_soul_clone": ["혼령분신술", "res://assets/sprites/lingpet/rabi_soul_clone_skill_icon_hwangyeok_v2.png"],
	"rabi_ghost_summon": ["쌍혼소환", "res://assets/sprites/lingpet/rabi_ghost_summon_skill_icon_hwangyeok_v2.png"],
	"onimaru_headbutt": ["귀각충", "res://assets/sprites/lingpet/onimaru_headbutt_skill_icon_hwangyeok_v2.png"],
	"rahoset_sand_prison": ["황사진옥", "res://assets/sprites/lingpet/rahoset_sand_prison_skill_icon_hwangyeok_v2.png"],
	"orosha_star_coil": ["별똬리", "res://assets/sprites/lingpet/orosha_star_coil_skill_icon_hwangyeok_v2.png"],
}

const PASSIVE_SKILLS := {
	"lingpet_resonance_boost": ["기맥공명", "res://assets/sprites/lingpet/lingpet_resonance_boost_passive_icon_hwangyeok_v2.png"],
	"lingpet_afterglow_leak": ["잔광영액", "res://assets/sprites/lingpet/lingpet_afterglow_leak_passive_icon_hwangyeok_v2.png"],
	"lingpet_tailwind_steps": ["순풍보법", "res://assets/sprites/lingpet/lingpet_tailwind_steps_passive_icon_hwangyeok_v2.png"],
	"lingpet_starlight_tracking": ["무혼추적", "res://assets/sprites/lingpet/lingpet_starlight_tracking_passive_icon_hwangyeok_v2.png"],
	"lingpet_ring_dash": ["축지호위", "res://assets/sprites/lingpet/lingpet_ring_dash_passive_icon_hwangyeok_v2.png"],
	"lingpet_light_eater": ["장생호흡", "res://assets/sprites/lingpet/lingpet_light_eater_passive_icon_hwangyeok_v2.png"],
}

const LEGACY_REBRANDED_NAMES := [
	"공명 증폭", "잔광 유출", "순풍 발산", "별빛 추적", "링크포트", "오래 머무는 숨결",
	"하이드로 스피어", "물방울트랩", "박치기", "우유생산", "우유발사", "폭탄 서프라이즈",
	"개틀링 버스트", "천둥 뇌구", "천둥 낙뢰", "중력가속", "난쟁이마술", "드래곤 브레스",
	"용의 날개", "묵린변신", "묵린현신", "백린기승", "꼭두각시 조종", "인형의 저주", "바나나 슬라이스",
	"야생의 포효", "영혼분신", "유령소환", "뿔박치기", "모래감옥",
]

const REBRANDED_NAMES := [
	"기맥공명", "잔광영액", "순풍보법", "무혼추적", "축지호위", "장생호흡",
	"창해수창", "수옥결계", "월각돌진", "백유영약", "백유연포", "벽력화탄", "벽력연환포",
	"뇌령주", "천뢰반격", "지맥역류", "축신주", "용염토식", "비룡풍진", "목린변신", "백린의안장",
	"홍사조종술", "목우저주진", "파초미끄럼", "산왕호령", "혼령분신술", "쌍혼소환", "귀각충", "황사진옥",
]

const NON_KOREAN_LOCALES := [
	LanguageSettings.LANGUAGE_ENGLISH,
	LanguageSettings.LANGUAGE_CHINESE,
	LanguageSettings.LANGUAGE_JAPANESE,
	LanguageSettings.LANGUAGE_SPANISH,
	LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL,
	LanguageSettings.LANGUAGE_RUSSIAN,
]

const MISSING_ICON := "res://assets/sprites/lingpet/__missing_guardian_skill_rebrand_icon.png"

var _failures: Array[String] = []


func _init() -> void:
	_verify_active_skill_contract()
	_verify_passive_skill_contract()
	_verify_star_rank_display_contract()
	_verify_legacy_display_names_are_retired()
	_verify_localized_names()
	_verify_missing_icon_is_rejected()
	LanguageSettings.set_test_locale_override("")
	if _failures.is_empty():
		print("guardian_spirit_skill_rebrand_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_active_skill_contract() -> void:
	var discovered_ids := {}
	for pet_id in LingpetCatalog.get_pet_ids(true):
		for skill in LingpetCatalog.get_active_skill_pool(pet_id):
			discovered_ids[str(skill.get("id", ""))] = true
	_expect(discovered_ids.size() == ACTIVE_SKILLS.size(), "active skill count should stay locked to the rebrand manifest")
	for skill_id in ACTIVE_SKILLS:
		var expected: Array = ACTIVE_SKILLS[skill_id]
		var skill := LingpetCatalog.get_active_skill_entry(str(skill_id))
		_expect(not skill.is_empty(), "%s should remain registered" % skill_id)
		_expect(str(skill.get("id", "")) == str(skill_id), "%s compatibility id should remain stable" % skill_id)
		_expect(str(skill.get("name", "")) == str(expected[0]), "%s should expose %s" % [skill_id, expected[0]])
		_verify_icon(str(skill.get("icon_texture_path", "")), str(expected[1]), str(skill_id))
		_expect(discovered_ids.has(skill_id), "%s should remain reachable from its guardian's active pool" % skill_id)


func _verify_passive_skill_contract() -> void:
	var pool := LingpetCatalog.get_passive_skill_pool(LingpetCatalog.DEFAULT_PET_ID)
	_expect(pool.size() == PASSIVE_SKILLS.size(), "common passive skill count should stay locked to the rebrand manifest")
	for passive_id in PASSIVE_SKILLS:
		var expected: Array = PASSIVE_SKILLS[passive_id]
		var passive := LingpetCatalog.get_passive_skill_entry(str(passive_id))
		_expect(str(passive.get("id", "")) == str(passive_id), "%s compatibility id should remain stable" % passive_id)
		_expect(str(passive.get("name", "")) == str(expected[0]), "%s should expose %s" % [passive_id, expected[0]])
		_verify_icon(str(passive.get("icon_texture_path", "")), str(expected[1]), str(passive_id))
	var legacy_alias := LingpetCatalog.get_passive_skill("maribo", "maribo_resonance_boost")
	_expect(str(legacy_alias.get("id", "")) == "lingpet_resonance_boost", "legacy guardian-specific passive id should still normalize")
	_expect(str(legacy_alias.get("name", "")) == "기맥공명", "legacy passive alias should resolve to the rebranded display name")


func _verify_star_rank_display_contract() -> void:
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	_expect(LanguageSettings.format_guardian_skill_level(1) == "1성", "guardian skill Lv.1 should display as 1성 in Korean")
	_expect(LanguageSettings.format_guardian_skill_level(3) == "3성" and LanguageSettings.format_guardian_skill_level(5) == "극성 +2", "guardian skill effective Lv.5 should display as 극성 +2 above the authored 3-star max (CF-1)")
	var active := LingpetCatalog.get_active_skill("maribo", "maribo_hydro_sphere", 1)
	var passive := LingpetCatalog.get_passive_skill("maribo", "lingpet_resonance_boost", 2)
	_expect(str(active.get("level_label", "")) == "1성", "resolved active skill should carry the Korean star-rank label")
	_expect(str(passive.get("level_label", "")) == "2성", "resolved passive skill should carry the Korean star-rank label")
	for pet_id in LingpetCatalog.get_pet_ids(true):
		var pet := LingpetCatalog.get_entry(str(pet_id))
		_expect(str(pet.get("effect_text", "")).find("Lv.") < 0, "%s effect copy should not retain a Korean Lv. label" % pet_id)
		for skill in LingpetCatalog.get_active_skill_pool(str(pet_id)):
			_expect(str((skill as Dictionary).get("description", "")).find("Lv.") < 0, "%s active description should not retain a Korean Lv. label" % skill.get("id", ""))
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_ENGLISH)
	_expect(LanguageSettings.format_guardian_skill_level(2) == "Lv.2", "non-Korean guardian display should preserve the existing level convention")
	LanguageSettings.set_test_locale_override("")


func _verify_icon(actual_path: String, expected_path: String, skill_id: String) -> void:
	_expect(actual_path == expected_path, "%s should use its approved icon path" % skill_id)
	_expect(FileAccess.file_exists(expected_path), "%s approved icon file should exist" % skill_id)
	_expect(ResourceLoader.exists(expected_path, "Texture2D"), "%s approved icon should import as Texture2D" % skill_id)


func _verify_legacy_display_names_are_retired() -> void:
	var visible_names: Array[String] = []
	for skill_id in ACTIVE_SKILLS:
		visible_names.append(str(LingpetCatalog.get_active_skill_entry(str(skill_id)).get("name", "")))
	for passive_id in PASSIVE_SKILLS:
		visible_names.append(str(LingpetCatalog.get_passive_skill_entry(str(passive_id)).get("name", "")))
	for legacy_name in LEGACY_REBRANDED_NAMES:
		_expect(not visible_names.has(str(legacy_name)), "legacy display name should be retired: %s" % legacy_name)


func _verify_localized_names() -> void:
	for locale in NON_KOREAN_LOCALES:
		LanguageSettings.set_test_locale_override(str(locale))
		for korean_name in REBRANDED_NAMES:
			var localized := LanguageSettings.translate_text(str(korean_name))
			_expect(localized != "", "%s translation should not be empty in %s" % [korean_name, locale])
			_expect(localized != str(korean_name), "%s should not leak Korean in %s" % [korean_name, locale])


func _verify_missing_icon_is_rejected() -> void:
	_expect(not FileAccess.file_exists(MISSING_ICON), "negative-leg icon fixture must stay absent")
	var entries: Dictionary = LingpetCatalog.PETS.duplicate(true)
	var maribo: Dictionary = entries.get("maribo", {})
	var active_pool: Array = maribo.get("active_skill_pool", [])
	var broken_skill: Dictionary = (active_pool[0] as Dictionary).duplicate(true)
	broken_skill["icon_texture_path"] = MISSING_ICON
	active_pool[0] = broken_skill
	maribo["active_skill_pool"] = active_pool
	entries["maribo"] = maribo
	var issues := LingpetCatalog.validate_entries(entries, true)
	var rejected := false
	for issue in issues:
		if str(issue).contains(MISSING_ICON):
			rejected = true
			break
	_expect(rejected, "catalog validation should reject a missing rebranded skill icon")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

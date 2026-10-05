extends RefCounted

const CooldownFloorPolicy := preload("res://scripts/characters/cooldown_floor_policy.gd")
const CommonSkillCatalog := preload("res://scripts/characters/common_skill_catalog.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const MAX_SKILL_SLOTS := 5
# 벼리 화차(2026-10-06): 건설도 초식 슬롯(5구슬) 안에 든다. 처음부터 첫 칸에 장착되어 있고 빼거나
# 바꿀 수 없으며, 공용 초식은 남은 4칸을 쓴다. 발동은 구슬 키가 아니라 아래 홀드 건설 창이다
# (blacksmith_turret_state.gd).
const TURRET_SKILL_ID := "blacksmith_turret"
const TURRET_SKILL_COLOR := Color(242.0 / 255.0, 182.0 / 255.0, 62.0 / 255.0)
const TURRET_SKILL_DATA := {
	"name": TURRET_SKILL_ID,
	"korean": "화차",
	"cost": 220.0,
	"color": TURRET_SKILL_COLOR,
	"cooldown": 0.0,
	"show_cooldown": false,
	"description": "건설 창에서 청사진을 놓고 곁에서 망치질해 기력으로 화차를 세웁니다.\n화차는 5초마다 보스를 기절시키는 유도 화전을 쏘고 보스가 친 공을 3번 막습니다.",
	"how_to_use": "S/↓ 또는 우클릭 0.5초 홀드로 건설 창, 1 또는 클릭으로 청사진, 청사진 곁에서 ↓ 홀드",
	"motion_hint": "망치질로 화차를 세운다",
	"effect_type": "blacksmith_turret",
}

var runtime_cooldown_multiplier := 1.0
var item_cooldown_multiplier := 1.0
var equipped_skills: Array[String] = [TURRET_SKILL_ID]


func get_snapshot() -> Dictionary:
	_ensure_turret_slot()
	var cooldown_reduction_skill_ids := get_cooldown_reduction_skill_ids()
	var skill_costs: Dictionary = CommonSkillCatalog.get_skill_costs()
	# 구슬 밝힘은 화차 상태가 준다(stage1_pillar_hud_scene_drawer 의 skill_ready_overrides). 비용 표시는 skill_data.
	skill_costs[TURRET_SKILL_ID] = 0.0
	var skill_colors: Dictionary = CommonSkillCatalog.get_skill_colors()
	skill_colors[TURRET_SKILL_ID] = TURRET_SKILL_COLOR
	var skill_data: Dictionary = CommonSkillCatalog.get_all_skill_data()
	skill_data[TURRET_SKILL_ID] = get_skill_data(TURRET_SKILL_ID)
	return {
		"max_slots": get_max_skill_slots(),
		"equipped_skills": equipped_skills.duplicate(),
		"skill_costs": skill_costs,
		"skill_colors": skill_colors,
		"runtime_cooldown_multiplier": runtime_cooldown_multiplier,
		"item_cooldown_multiplier": item_cooldown_multiplier,
		"cooldown_multiplier": get_effective_cooldown_multiplier(),
		"cooldown_reduction_eligible": not cooldown_reduction_skill_ids.is_empty(),
		"cooldown_reduction_skill_ids": cooldown_reduction_skill_ids,
		"cooldown_seconds": _get_equipped_cooldown_seconds_map(),
		"skill_data": skill_data,
	}


func get_max_skill_slots() -> int:
	return MAX_SKILL_SLOTS


func get_equipped_skills() -> Array:
	_ensure_turret_slot()
	return equipped_skills.duplicate()


func get_cooldown_seconds(skill_name: String) -> float:
	return float(CommonSkillCatalog.get_cooldown_seconds_map(get_effective_cooldown_multiplier()).get(skill_name, 0.0))


func get_cooldown_reduction_skill_ids() -> Array[String]:
	var result: Array[String] = []
	for skill_id: String in equipped_skills:
		if get_cooldown_seconds(skill_id) > 0.0:
			result.append(skill_id)
	return result


func _get_equipped_cooldown_seconds_map() -> Dictionary:
	var result: Dictionary = {}
	for skill_id: String in get_cooldown_reduction_skill_ids():
		result[skill_id] = get_cooldown_seconds(skill_id)
	return result


func get_effective_cooldown_multiplier() -> float:
	return CooldownFloorPolicy.floor_final_multiplier(
		max(0.0, runtime_cooldown_multiplier) * max(0.0, item_cooldown_multiplier)
	)


func set_runtime_cooldown_multiplier(multiplier: float) -> void:
	runtime_cooldown_multiplier = max(0.0, multiplier)


func set_item_cooldown_multiplier(multiplier: float) -> void:
	item_cooldown_multiplier = max(0.0, multiplier)



func get_skill_data(skill_name: String) -> Dictionary:
	if CommonSkillCatalog.is_common_skill(skill_name):
		var data := CommonSkillCatalog.get_skill_data(skill_name)
		data["cooldown"] = get_cooldown_seconds(skill_name)
		return data
	if skill_name == TURRET_SKILL_ID:
		var turret_data: Dictionary = TURRET_SKILL_DATA.duplicate(true)
		_localize_turret_skill_data(turret_data)
		return turret_data
	return {}


static func _localize_turret_skill_data(data: Dictionary) -> void:
	var language := LanguageSettings.get_language()
	if language == LanguageSettings.LANGUAGE_KOREAN:
		return
	if language == LanguageSettings.LANGUAGE_ENGLISH:
		data["korean"] = "Hwacha"
		data["description"] = "Place a blueprint from the build menu and hammer beside it to raise a Hwacha with spirit.\nThe Hwacha fires homing fire arrows that stun the boss every 5 seconds and blocks boss shots 3 times."
		data["how_to_use"] = "Hold S/Down or right-click 0.5s for the build menu, 1 or click for a blueprint, then hold Down beside it"
		data["motion_hint"] = "Hammer the Hwacha into place"
		return
	LanguageSettings.localize_skill_config_data(data, TURRET_SKILL_ID)


func is_skill_equipped(skill_name: String) -> bool:
	return equipped_skills.has(skill_name)


func is_shared_slot_full() -> bool:
	return equipped_skills.size() >= get_max_skill_slots()


func get_shared_slot_swap_candidates(skill_name: String) -> Array:
	if not CommonSkillCatalog.is_common_skill(skill_name) or equipped_skills.has(skill_name):
		return []
	var candidates: Array = equipped_skills.duplicate()
	candidates.erase(TURRET_SKILL_ID)
	return candidates


func unlock_and_equip_skill(skill_name: String) -> bool:
	if skill_name == TURRET_SKILL_ID:
		_ensure_turret_slot()
		return equipped_skills.has(TURRET_SKILL_ID)
	if not CommonSkillCatalog.is_common_skill(skill_name):
		return false
	if equipped_skills.has(skill_name):
		return true
	if is_shared_slot_full():
		return false
	equipped_skills.append(skill_name)
	return true


func unequip_skill(skill_name: String) -> bool:
	if skill_name == TURRET_SKILL_ID:
		return false
	if not equipped_skills.has(skill_name):
		return false
	equipped_skills.erase(skill_name)
	return true


func reset_runtime_skills() -> void:
	runtime_cooldown_multiplier = 1.0
	item_cooldown_multiplier = 1.0
	equipped_skills.clear()
	equipped_skills.append(TURRET_SKILL_ID)


# 화차 칸은 늘 첫 칸이다. 화차 전 저장(공용 초식만)을 되살린 목록에도 빈칸이 있으면 앞에 다시 넣는다.
# 공용 초식이 5칸을 다 채운 옛 저장은 그 판 동안 그대로 둔다(건설 자체는 구슬과 무관하게 된다).
func _ensure_turret_slot() -> void:
	if equipped_skills.has(TURRET_SKILL_ID):
		return
	if equipped_skills.size() >= get_max_skill_slots():
		return
	equipped_skills.insert(0, TURRET_SKILL_ID)

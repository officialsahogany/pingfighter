extends RefCounted

const Catalog := preload("res://scripts/lingpet/lingpet_catalog.gd")

# Cursor movement never equips a skill. Selection order is runtime slot order.
var active_ids: Array[String] = []
var passive_ids: Array[String] = []
var levels: Dictionary = {}
var active_column := true
var feedback := ""


func reset() -> void:
	active_ids.clear()
	passive_ids.clear()
	levels.clear()
	active_column = true
	feedback = ""


func toggle_skill(skill_id: String, active: bool) -> bool:
	active_column = active
	var ids: Array[String] = active_ids if active else passive_ids
	feedback = ""
	if skill_id.is_empty():
		return false
	if ids.has(skill_id):
		ids.erase(skill_id)
		return true
	if ids.size() >= 2:
		feedback = "스킬은 각 종류별 최대 2개까지 선택할 수 있습니다."
		return false
	ids.append(skill_id)
	return true


func get_level(skill_id: String) -> int:
	if skill_id.is_empty():
		return 0
	return Catalog.clamp_skill_level(int(levels.get(skill_id, 1)))


func set_level(skill_id: String, value: int) -> void:
	if not skill_id.is_empty():
		levels[skill_id] = Catalog.clamp_skill_level(value)


func get_id(active: bool, slot: int) -> String:
	var ids: Array[String] = active_ids if active else passive_ids
	return ids[slot] if slot >= 0 and slot < ids.size() else ""

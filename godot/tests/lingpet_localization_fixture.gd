extends RefCounted

const CATALOG := preload("res://scripts/lingpet/lingpet_catalog.gd")
const PANEL := preload("res://scripts/hud/character_info_overlay_lingpet_snapshot_builder.gd")


static func build_panel(pet_id: String, active_id: String = "", passive_id: String = "", level: int = 3) -> Dictionary:
	var owner := RefCounted.new()
	var active_pool := CATALOG.get_active_skill_pool(pet_id)
	var passive_pool := CATALOG.get_passive_skill_pool(pet_id)
	var primary_active := active_id if not active_id.is_empty() else str(active_pool[0].get("id", ""))
	var primary_passive := passive_id if not passive_id.is_empty() else str(passive_pool[0].get("id", ""))
	var values := {
		"lingpet_id": pet_id, "lingpet_state": "companion",
		"lingpet_slots": [pet_id], "lingpet_active_slot_index": 0,
		"lingpet_active_skill_id": primary_active, "lingpet_active_skill_level": level,
		"lingpet_passive_skill_id": primary_passive, "lingpet_passive_skill_level": level,
		"lingpet_guardian_star_rating": 3,
		"lingpet_effect_text": CATALOG.get_effect_text(pet_id),
	}
	for entry: Dictionary in active_pool:
		if str(entry.get("id", "")) != primary_active:
			values["lingpet_second_skill_id"] = str(entry.get("id", ""))
			values["lingpet_second_active_skill_level"] = level
			break
	for entry: Dictionary in passive_pool:
		if str(entry.get("id", "")) != primary_passive:
			values["lingpet_second_passive_skill_id"] = str(entry.get("id", ""))
			values["lingpet_second_passive_skill_level"] = level
			break
	for key: String in values:
		owner.set_meta(key, values[key])
	return PANEL.build_panel_snapshot(owner, Callable(_safe_get), 1)


static func _safe_get(owner: Object, key: String, fallback: Variant) -> Variant:
	return owner.get_meta(key, fallback) if owner.has_meta(key) else fallback

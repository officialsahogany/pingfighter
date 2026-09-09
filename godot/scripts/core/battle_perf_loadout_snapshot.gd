extends RefCounted

# M1R-2: called ONLY by the pre-combat ball-spawn entry lifecycle. No registry
# get_instance, image work, resources, RNG, save writes, or hot-path polling.
static func build(owner: Object, registry: Object, entry_sequence: int) -> Dictionary:
	var missing: Array[String] = []
	var items := _cached(registry, "mythic_item_runtime", missing)
	var perks := _cached(registry, "runtime_perk_state", missing)
	var guardian := _cached(registry, "lingpet_egg_runtime", missing)
	var character := str(owner.get("selected_character_type"))
	var skill_character := "commando" if character == "soldier" else character
	var skills := _cached(registry, skill_character + "_skill_config", missing)
	var inventory: Array = []
	if items != null:
		for item: Dictionary in items.get("inventory_items"):
			inventory.append({
				"id": str(item.get("name", "")),
				"equipped": bool(item.get("equipped", false)),
				"slot": str(item.get("_equipped_slot", "")),
			})
	var active_slots: Array = []
	for item: Dictionary in owner.get("active_item_slots"):
		active_slots.append({"id": str(item.get("name", "")), "count": int(item.get("count", 1))})
	var perk_save: Dictionary = perks.build_unlock_save_snapshot() if perks != null else {}
	var fusion: Dictionary = perks.get_perk_fusion_snapshot() if perks != null else {}
	var guardian_save: Dictionary = guardian.get_save_snapshot() if guardian != null else {}
	var equipped_skills: Array = []
	if skills != null:
		# Commando's read-only accessor combines fixed and permanent skill IDs.
		# Smasher/Viper expose the equipment array directly.
		if skills.has_method("get_equipped_skills"):
			equipped_skills = skills.get_equipped_skills()
		else:
			equipped_skills = skills.get("equipped_skills").duplicate()
	var snapshot := {
		"schema": 1, "entry_sequence": entry_sequence, "phase": "before_ball_spawn_intro",
		"stage": int(owner.get("current_stage")), "character": character,
		"inventory_count": inventory.size(), "inventory": inventory,
		"active_slot_count": active_slots.size(), "active_slots": active_slots,
		"perks": perk_save, "fusion": fusion, "guardian": guardian_save,
		"equipped_player_skills": equipped_skills,
		"growth": {
			"tower_spring_prayer_count": int(perks.get("tower_spring_prayer_count")) if perks != null else 0,
			"item_perk_level_bonus": int(perks.get("item_perk_level_bonus")) if perks != null else 0,
		},
		"missing_owners": missing, "complete": missing.is_empty(),
	}
	return snapshot


static func _cached(registry: Object, key: String, missing: Array[String]) -> Object:
	var value: Object = registry.get_cached_instance(key) if registry != null else null
	if value == null:
		missing.append(key)
	return value

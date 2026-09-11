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
	var equipped_mythic_ids: Array[String] = []
	var owned_passive_ids: Array[String] = []
	if items != null:
		for item: Dictionary in items.get("inventory_items"):
			var item_id := str(item.get("name", ""))
			var item_type := str(item.get("type", item.get("rarity", "")))
			# Equipment-index authority accepts either the flag or an occupied slot.
			var equipped := bool(item.get("equipped", false)) or not str(item.get("_equipped_slot", "")).is_empty()
			if not item_id.is_empty():
				if item_type == "mythic" and equipped and not equipped_mythic_ids.has(item_id):
					equipped_mythic_ids.append(item_id)
				if item_type == "passive" and not owned_passive_ids.has(item_id):
					owned_passive_ids.append(item_id)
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
	var effective_perk_levels: Dictionary = perks.get_effective_runtime_skill_levels() if perks != null else {}
	var guardian_summary := _guardian_summary(guardian, guardian_save)
	equipped_mythic_ids.sort()
	owned_passive_ids.sort()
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
		"equipped_mythic_ids": equipped_mythic_ids, "owned_passive_ids": owned_passive_ids,
		"guardian_summary": guardian_summary, "effective_perk_levels": effective_perk_levels,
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


static func _guardian_summary(guardian: Object, saved: Dictionary) -> Dictionary:
	if guardian == null:
		return {}
	var pet_id := str(saved.get("active_pet_id", ""))
	if pet_id.is_empty():
		return {"id": "", "skills": []}
	# Display projection preserves effective ranks even while the pet is stowed.
	# Read once at entry; never add per-frame snapshot work or invent a pet level.
	var runtime: Dictionary = guardian.get_snapshot()
	var display: Dictionary = runtime.get("character_info_display_snapshot", {})
	var skill_rows: Array = []
	for prefix: String in ["companion_skill", "companion_passive_skill"]:
		for suffix: String in ["", "_1"]:
			var skill_id := str(display.get(prefix + "_id" + suffix, ""))
			if not skill_id.is_empty():
				skill_rows.append({"slot": prefix + suffix, "id": skill_id, "level": int(display.get(prefix + "_level" + suffix, 0))})
	return {"id": pet_id, "stowed": bool(saved.get("guardian_stowed", false)), "skills": skill_rows}


static func _cached(registry: Object, key: String, missing: Array[String]) -> Object:
	var value: Object = registry.get_cached_instance(key) if registry != null else null
	if value == null:
		missing.append(key)
	return value

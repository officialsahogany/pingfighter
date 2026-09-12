extends RefCounted

# Eagerly owned by settlement state. Only data and localized strings cross to draw.
const Loc := preload("res://scripts/tower_ascent/tower_ascent_settlement_localization.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const Perks := preload("res://scripts/characters/runtime_perk_catalog.gd")
const Policy := preload("res://scripts/tower_ascent/tower_ascent_perk_candidate_policy.gd")
const Items := preload("res://scripts/items/active_item_catalog.gd")
const Bosses := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd")
const Events := preload("res://scripts/tower_ascent/tower_event_encounter_catalog.gd")
const Guardians := preload("res://scripts/lingpet/lingpet_catalog.gd")
const Stars := preload("res://scripts/lingpet/lingpet_guardian_star_presentation.gd")
static var _guardian_profile := preload("res://scripts/lingpet/lingpet_current_profile.gd").new()
var _perks := Perks.new()
var _items := Items.new()
var _bosses := Bosses.new()
var _configs := {
	"smasher": preload("res://scripts/characters/smasher_skill_config.gd").new(),
	"viper": preload("res://scripts/characters/viper_skill_config.gd").new(),
	"soldier": preload("res://scripts/characters/commando_skill_config.gd").new(),
	"blacksmith": preload("res://scripts/characters/blacksmith_skill_config.gd").new(),
	"optimus": preload("res://scripts/characters/optimus_skill_config.gd").new(),
}


func held_mugong(build: Dictionary, start_card: Dictionary, history: Array) -> Array[String]:
	var result: Array[String] = []
	var snapshot: Dictionary = build.get("runtime_perk_snapshot", {})
	if not snapshot.has("runtime_skill_levels"):
		for entry: Variant in build.get("mugong", []):
			var id := str(entry.get("id", "")) if entry is Dictionary else str(entry)
			if not id.is_empty() and not result.has(id):
				result.append(id)
		return result
	var levels: Dictionary = snapshot.get("runtime_skill_levels", {})
	var ordered: Array[String] = [str(start_card.get("picked_perk_id", ""))]
	for entry: Variant in history:
		if entry is Dictionary:
			ordered.append(str(entry.get("choice_id", "")))
	var catalog := _perks.get_all_perk_data()
	for key: String in catalog:
		ordered.append(key)
	for id: String in ordered:
		if result.has(id) or int(levels.get(id, 0)) <= 0:
			continue
		var data: Dictionary = catalog.get(id, {}).duplicate()
		data["id"] = id
		if Policy.is_mugong_kind(data):
			result.append(id)
	return result


func build(lost: Dictionary, income: Dictionary, run_floor: int = 0) -> Dictionary:
	var mugong: Array[Dictionary] = []
	for entry: Variant in lost.get("mugong", []):
		var id := str(entry.get("id", "")) if entry is Dictionary else str(entry)
		var data: Dictionary = _perks.get_perk_data(id)
		mugong.append({"id": id, "name": str(data.get("name", id))})
	var items: Array[Dictionary] = []
	for entry: Dictionary in lost.get("item_uses", []):
		if int(entry.get("count", 0)) <= 0:
			continue
		var id := str(entry.get("id", ""))
		var data := _items.build_item_by_name(id)
		# Icon path only; save envelopes must never contain Texture/Color objects.
		items.append({"id": id, "name": _items.get_display_name(id), "count": int(entry.count),
			"item_data": {"name": id, "icon_path": str(data.get("icon_path", ""))}})
	var chosik: Array[Dictionary] = []
	var character := str(lost.get("character_type", "smasher"))
	var config: Object = _configs.get(character, _configs.smasher)
	for entry: Dictionary in lost.get("chosik_uses", []):
		if int(entry.get("count", 0)) <= 0:
			continue
		var id := str(entry.get("id", ""))
		var data: Dictionary = config.get_skill_data(id)
		var name := str(data.get("korean", id))
		chosik.append({"id": id, "name": Language.translate_text(name), "count": int(entry.count)})
	items.sort_custom(_usage_before)
	chosik.sort_custom(_usage_before)
	var records: Dictionary = income.get("record_snapshot", {})
	var floor_number := maxi(0, int(records.get("highest_floor", 0)))
	var boss_id := str(income.get("highest_floor_boss_id", records.get("highest_floor_boss_id", "")))
	var boss := _boss_presentation(boss_id, str(income.get("highest_floor_boss_name", records.get("highest_floor_boss_name", ""))))
	var boss_name := str(boss.name)
	var best_text := ""
	if floor_number > 0:
		best_text = _text("best_record_format", {"floor": floor_number, "boss": boss_name}) if not boss_name.is_empty() else Loc.text(Loc.KEY_FLOOR, {"floor": floor_number})
	var defeated: Array[Dictionary] = []
	for entry: Dictionary in lost.get("defeated", []):
		var presentation := _boss_presentation(str(entry.get("boss_id", "")), str(entry.get("display_name", "")))
		var icon_id := str(entry.get("icon_id", ""))
		if icon_id.is_empty():
			continue
		var reached := maxi(0, int(entry.get("floor", 0)))
		defeated.append({"floor": reached, "boss_id": str(entry.get("boss_id", "")),
			"display_name": str(presentation.name), "icon_id": icon_id,
			"tooltip": _text("record_tooltip_format", {"floor": reached, "name": presentation.name})})
	var all_time_text := _text("all_time_best_format", {"floor": floor_number})
	if not boss_name.is_empty():
		all_time_text += " ~ " + boss_name
	var discovery_names: Array[String] = []
	for discovery: Dictionary in income.get("codex_new_discoveries", []):
		var name := str(discovery.get("display_name", discovery.get("pet_id", "")))
		if not name.is_empty() and not discovery_names.has(name):
			discovery_names.append(Language.translate_text(name))
	var model := {
		"guardian": _guardian_presentation(lost.get("guardian", {})),
		"summary_title": _text("summary_title"), "gold_gained": int(lost.get("gold_gained", 0)),
		"muhon_gained": int(lost.get("muhon_gained", 0)), "ball_hits": int(lost.get("ball_hits", 0)),
		"mugong": mugong, "item_uses": items, "chosik_uses": chosik, "character_type": character,
		"best_record": {"floor": floor_number, "boss_id": boss_id, "boss_name": boss_name,
			"boss_icon_id": str(boss.icon_id) if floor_number > 0 else "", "text": best_text},
		"run_record": {"floor": run_floor, "text": Loc.text(Loc.KEY_FLOOR, {"floor": run_floor}),
			"defeated": defeated, "new_best": bool(lost.get("new_best", run_floor >= floor_number)),
			"all_time_floor": floor_number, "all_time_text": all_time_text},
		"new_record_text": _text("new_record"),
		"codex_discovery_line": "" if discovery_names.is_empty() else Loc.text(Loc.KEY_DISCOVERIES, {"count": discovery_names.size(), "names": ", ".join(discovery_names)}),
		"undefeated_medal": bool(records.get("undefeated_true_ending_medal", false)),
		"medal_text": Loc.text(Loc.KEY_UNDEFEATED_MEDAL),
		"closing_line": _text("closing_line"), "confirm_label": _text("confirm"),
		"empty_items_text": _text("items_used_empty"), "empty_chosik_text": _text("chosik_uses_empty"),
		"empty_mugong_text": _text("mugong_empty"), "empty_record_text": _text("best_record_empty"),
	}
	for key in ["gold_gained", "muhon_gained", "mugong_gained", "ball_hits", "items_used", "best_record", "run_record", "chosik_uses"]:
		model[key + "_label"] = _text(key)
	return model


static func capture_guardian(source: Dictionary) -> Dictionary:
	var guardian: Dictionary = source.get("active_guardian", {}).duplicate(true)
	var sealed := false
	if guardian.is_empty():
		var archive: Array = source.get("sealed_guardians", [])
		if not archive.is_empty() and archive.back() is Dictionary:
			guardian = archive.back().duplicate(true)
		else:
			# Retired Spring sealing records remain readable without reviving seals.
			var history: Array = source.get("history", [])
			for index in range(history.size() - 1, -1, -1):
				var record: Dictionary = history[index]
				if str(record.get("operation", "")) in ["seal", "seal_guardian"]:
					var effect: Dictionary = record.get("effect_result", {})
					guardian = effect.get("guardian", record.get("guardian", record)).duplicate(true)
					break
		sealed = not guardian.is_empty()
	var id := str(guardian.get("pet_id", "")).strip_edges()
	if id.is_empty():
		return {}
	var snapshot: Dictionary = guardian.get("runtime_snapshot", {}) if sealed else source.get("runtime_snapshot", {})
	var run: Dictionary = guardian.get("guardian_run_state", snapshot.get("guardian_run_state", {}))
	var roll: Dictionary = run.get("hatch_stat_rolls", {}).get(id, {})
	var offer: Dictionary = roll.get("guardian_offer_profile", {})
	var loadout: Dictionary = snapshot.get("lingpet_loadouts", snapshot.get("ringpet_loadouts", {})).get(id, guardian.get("loadout", {}))
	_guardian_profile.set_pet_id(id)
	_guardian_profile.set_loadout_from_data(loadout)
	_guardian_profile.set_enhancement_rewards(run.get("pets", {}).get(id, {}).get("reward_counts", {}))
	_guardian_profile.set_hatch_stat_roll(float(roll.get("mobility", 0)), float(roll.get("defense", 0)))
	_guardian_profile.set_guardian_offer_profile(offer)
	var rating := int(offer.get("guardian_star_rating", guardian.get("guardian_star_rating", 0)))
	if rating <= 0:
		rating = int(Stars.compute_from_profile(_guardian_profile, float(run.get("duration_pool_max", 100))).guardian_star_rating)
	var active: Array[String] = []
	var passive: Array[String] = []
	for slot in range(2):
		var suffix := "" if slot == 0 else "_1"
		for is_active: bool in [true, false]:
			var prefix := "companion_skill" if is_active else "companion_passive_skill"
			var skill_id := str(snapshot.get(prefix + "_id" + suffix, _guardian_profile.get_skill_id(slot) if is_active else _guardian_profile.get_passive_skill_id_for_slot(slot)))
			if skill_id.is_empty():
				continue
			var skill := Guardians.get_active_skill(id, skill_id) if is_active else Guardians.get_passive_skill(id, skill_id)
			# Explicit empty slots never borrow the catalog's default passive.
			if str(skill.get("id", "")) != skill_id:
				continue
			var names := active if is_active else passive
			names.append(str(skill.get("name", skill_id)))
	return {"pet_id": id, "display_name": str(guardian.get("display_name", Guardians.get_display_name(id))),
		"star_rating": clampi(rating, 1, 5), "sealed": sealed,
		"active_skill_names": active, "passive_skill_names": passive}


func _guardian_presentation(saved: Dictionary) -> Dictionary:
	if saved.is_empty() or str(saved.get("pet_id", "")).is_empty():
		return {}
	var guardian := saved.duplicate(true)
	var id := str(saved.pet_id)
	var name := Guardians.get_display_name(id) if Guardians.has_pet(id) else str(saved.get("display_name", id))
	guardian["display_name"] = Language.translate_text(name)
	guardian["title_text"] = Stars.format_name(guardian.display_name, int(saved.get("star_rating", 1)))
	guardian["with_text"] = _text("guardian_with")
	guardian["sealed_text"] = _text("guardian_sealed") if bool(saved.get("sealed", false)) else ""
	var lines: Array[String] = [guardian.title_text]
	for category: String in ["active", "passive"]:
		var names: Array[String] = []
		for skill_name: String in saved.get(category + "_skill_names", []):
			names.append(Language.translate_text(skill_name))
		guardian[category + "_skill_names"] = names
		if not names.is_empty():
			lines.append(_text("guardian_" + category + "_skills", {"names": ", ".join(names)}))
	guardian["tooltip_lines"] = lines
	return guardian


func _boss_presentation(id: String, saved_name: String) -> Dictionary:
	if not id.is_empty():
		if id.begins_with("event:"):
			var event := Events.resolve(id.trim_prefix("event:"))
			return {"name": str(event.get("display_name", Language.translate_text(saved_name))), "icon_id": ""}
		for floor_number in range(1, 13):
			for slot: Dictionary in _bosses.get_floor_slots(floor_number):
				var node := {"boss_slot_id": slot.get("slot_id", "")}
				var entry := _bosses.resolve_battle_encounter_for_node(node)
				if str(entry.get("boss_id", "")) == id:
					return {"name": Language.translate_text(str(entry.get("display_name", saved_name))),
						"icon_id": _bosses.resolve_boss_icon_id_for_node(node)}
	return {"name": Language.translate_text(saved_name), "icon_id": ""}


func _usage_before(a: Dictionary, b: Dictionary) -> bool:
	if a.count != b.count:
		return a.count > b.count
	return str(a.id) < str(b.id) if a.name == b.name else str(a.name) < str(b.name)


func _text(key: String, params: Dictionary = {}) -> String:
	return Loc.text("tower_ascent.settlement." + key, params)

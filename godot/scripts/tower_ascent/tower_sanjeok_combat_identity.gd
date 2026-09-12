extends RefCounted


# Gameplay keeps the established stage/variant save IDs. Skill ownership is
# resolved independently and never creates a Tower flow from an update/draw.
static func skill_variant(registry: Object, stage: int, variant: String) -> String:
	if stage != 1 or variant not in ["podo", "sanjeok"]:
		return variant
	if registry != null and registry.has_method("get_cached_instance"):
		var flow: Object = registry.get_cached_instance("tower_ascent_flow_owner")
		if flow != null and flow.has_method("get_event_combat_encounter"):
			var encounter: Dictionary = flow.get_event_combat_encounter()
			if str(encounter.get("encounter_id", "")) == "sanjeok":
				return "sanjeok"
	return "podo"


static func route_legacy_deps(deps: Dictionary, registry: Object) -> Dictionary:
	if skill_variant(registry, 1, "podo") == "sanjeok":
		for key in ["stage1_pododaejang_patrol_guards_skill_state", "stage1_pododaejang_arrest_rope_skill_state", "stage1_pododaejang_boss_skill_cooldown_state"]:
			deps.erase(key)
		deps["tower_sanjeok_combat_state"] = registry.get_instance("tower_sanjeok_combat_state")
	return deps

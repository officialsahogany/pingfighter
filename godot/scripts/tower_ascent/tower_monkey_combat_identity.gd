extends RefCounted

# Encounter identity is independent of the saved stage 2 / cheongringwi IDs.
const ENCOUNTER_ID := "monkey_forest"
const LEGACY_SKILL_KEYS := [
	"stage2_boss_skill_state", "stage2_boss_variant_skill_state",
	"stage2_boss_rage_state", "stage2_boss_rage_coordinator",
	"stage2_earthquake_state", "stage2_earthquake_coordinator",
	"stage2_water_cannon_state", "stage2_water_cannon_coordinator",
]


static func encounter_id(registry: Object) -> String:
	if registry != null and registry.has_method("get_cached_instance"):
		var flow: Object = registry.get_cached_instance("tower_ascent_flow_owner")
		if flow != null and flow.has_method("get_event_combat_encounter"):
			return str(flow.get_event_combat_encounter().get("encounter_id", ""))
	return ""


static func skill_variant(registry: Object, stage: int, variant: String) -> String:
	return "monkey" if stage == 2 and encounter_id(registry) == ENCOUNTER_ID else variant


static func theme_for_encounter(id: String) -> String:
	return "jungle_legacy" if id == ENCOUNTER_ID else "cheongringwi"


static func theme_for_registry(registry: Object) -> String:
	return theme_for_encounter(encounter_id(registry))


static func route_legacy_deps(deps: Dictionary, registry: Object) -> Dictionary:
	if encounter_id(registry) == ENCOUNTER_ID:
		for key: String in LEGACY_SKILL_KEYS:
			deps.erase(key)
		deps["tower_monkey_combat_state"] = registry.get_instance("tower_monkey_combat_state")
	return deps

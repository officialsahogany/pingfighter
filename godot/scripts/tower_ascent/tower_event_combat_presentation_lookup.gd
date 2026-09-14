extends RefCounted

# Shared read of the active event encounter for draw, skin and skill-owner
# identity. Prefers the flow's presentation getter so the event boss keeps its
# identity while the outcome is pending (victory_pending / defeat_pending);
# older flow fakes that only expose the narrow lifecycle getter still resolve.
# Never creates a Tower flow: the caller supplies an already cached instance.
static func encounter(flow: Object) -> Dictionary:
	if flow == null:
		return {}
	if flow.has_method("get_event_combat_presentation_encounter"):
		return flow.get_event_combat_presentation_encounter()
	if flow.has_method("get_event_combat_encounter"):
		return flow.get_event_combat_encounter()
	return {}


static func encounter_from_registry(registry: Object) -> Dictionary:
	if registry == null or not registry.has_method("get_cached_instance"):
		return {}
	return encounter(registry.get_cached_instance("tower_ascent_flow_owner"))

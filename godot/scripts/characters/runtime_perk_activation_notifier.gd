extends RefCounted


static func notify(
	registry: Object,
	perk_id: String,
	event_kind: String = "",
	metadata: Dictionary = {}
) -> bool:
	if registry == null or not registry.has_method("get_instance"):
		return false
	var runtime_perk_state: Object = registry.get_instance("runtime_perk_state")
	if (
		runtime_perk_state == null
		or not runtime_perk_state.has_method("notify_runtime_perk_activated")
	):
		return false
	return bool(runtime_perk_state.notify_runtime_perk_activated(
		perk_id,
		event_kind,
		metadata
	))

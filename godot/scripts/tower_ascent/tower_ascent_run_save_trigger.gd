extends RefCounted

const SERVICE_NAME := "TowerRunSaveCoordinator"


static func after_scripted_event(flow: Object, before: Dictionary, result: Dictionary) -> Dictionary:
	if not bool(result.get("accepted", false)):
		return {"accepted": false, "reason": "action_rejected"}
	var event_owner: Object = flow.get("_scripted_event_node")
	if event_owner.export_state() == before:
		return {"accepted": false, "reason": "state_unchanged"}
	var source: Node = flow.get("_active_owner") as Node
	if source == null or not source.is_inside_tree():
		return {"accepted": false, "reason": "no_live_scene"}
	var tree := source.get_tree()
	# Production Flow owns the current battle scene. Headless fixture Flows must
	# not silently write the real user's slot just because autoloads are present.
	if tree.current_scene != source:
		return {"accepted": false, "reason": "not_current_scene"}
	var service := tree.root.get_node_or_null(SERVICE_NAME)
	var selection := tree.root.get_node_or_null("GameSelectionState")
	if service == null or selection == null:
		return {"accepted": false, "reason": "save_context_missing"}
	var snapshot: Dictionary = flow.export_persistable_snapshot()
	if snapshot.is_empty(): return {"accepted": false, "reason": "empty_snapshot"}
	return service.request_snapshot(snapshot, selection.get_selection(), source)

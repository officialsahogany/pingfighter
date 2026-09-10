extends RefCounted

const SERVICE_NAME := "TowerRunSaveCoordinator"

var _depth := 0
var _changed := false
var _source: Node
var _suspended := 0


func without_requests(action: Callable) -> Variant:
	_suspended += 1
	var result: Variant = action.call()
	_suspended -= 1
	return result


# Collect semantic commits, not snapshots, until synchronous outer feedback and
# presentation have finished. There is no timer or global registry of Flows.
func run(flow: Object, action: Callable, source: Node = null) -> Variant:
	if _depth == 0:
		_source = source if source != null else flow.get("_active_owner") as Node
	_depth += 1
	var result: Variant = action.call()
	_depth -= 1
	if _depth == 0:
		var changed := _changed
		var captured_source := _source
		_changed = false
		_source = null
		if changed:
			var accepted := true
			if result is Dictionary:
				accepted = bool(result.get("accepted", false))
			elif result is bool:
				accepted = result
			after_action(flow, true, {"accepted": accepted}, captured_source)
	return result


func request(flow: Object, changed: bool, result: Dictionary, source: Node = null) -> Dictionary:
	if _suspended > 0:
		return {"accepted": false, "reason": "restoring_snapshot"}
	if not bool(result.get("accepted", false)):
		return {"accepted": false, "reason": "action_rejected"}
	if not changed:
		return {"accepted": false, "reason": "state_unchanged"}
	if _depth > 0:
		_changed = true
		if is_instance_valid(source):
			_source = source
		return {"accepted": true, "reason": "outer_action_pending", "durable": false}
	return after_action(flow, changed, result, source)


static func after_scripted_event(flow: Object, before: Dictionary, result: Dictionary) -> Dictionary:
	var event_owner: Object = flow.get("_scripted_event_node")
	return after_action(flow, event_owner.export_state() != before, result)


static func after_action(flow: Object, changed: bool, result: Dictionary, source: Node = null) -> Dictionary:
	if not bool(result.get("accepted", false)):
		return {"accepted": false, "reason": "action_rejected"}
	if not changed:
		return {"accepted": false, "reason": "state_unchanged"}
	if source == null:
		source = flow.get("_active_owner") as Node
	if not is_instance_valid(source) or not source.is_inside_tree():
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

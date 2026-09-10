extends RefCounted

const Coordinator := preload("res://scripts/tower_ascent/tower_ascent_run_save_coordinator.gd")
const Localization := preload("res://scripts/tower_ascent/tower_ascent_settlement_localization.gd")

var busy := false
var failed := false
var reason := ""
var _receipt: RefCounted
var _run_id := ""


func prompt_key() -> String:
	if busy: return Localization.KEY_DISCARD_PENDING
	if failed: return Localization.KEY_DISCARD_FAILED
	return ""


func discard(source: Node, run_id: String) -> bool:
	if busy: return false
	# Match the autosave trigger's ownership boundary. Detached model/preview
	# Flows cannot touch the player's slot; a live battle must have its writer.
	if not is_instance_valid(source) or not source.is_inside_tree(): return true
	var tree := source.get_tree()
	if tree.current_scene != source: return _fail("not_current_scene")
	var service := tree.root.get_node_or_null("TowerRunSaveCoordinator")
	if service == null: return _fail("save_context_missing")
	if not _run_id.is_empty() and _run_id != run_id:
		return _fail("discard_run_changed")
	_run_id = run_id
	busy = true
	failed = false
	if _receipt == null:
		var admitted: Dictionary = service.request_delete(run_id)
		if not bool(admitted.get("accepted", false)):
			_run_id = ""
			return _fail(str(admitted.get("reason", "delete_rejected")))
		_receipt = admitted.completion
	elif str(_receipt.get_status().state) == "retrying":
		service.retry()
	var deadline := Time.get_ticks_msec() + _timeout_msec()
	while is_instance_valid(source) and source.is_inside_tree() and tree.current_scene == source:
		var status: Dictionary = _receipt.get_status()
		if bool(status.get("durable", false)):
			busy = false
			failed = false
			reason = "deleted"
			_receipt = null
			_run_id = ""
			print("TOWER_RUN_END_DISCARD durable=true run_id=%s" % run_id)
			return true
		if str(status.state) in ["retrying", "superseded", "cancelled", "unknown"]:
			return _fail(str(status.get("reason", status.state)))
		if Time.get_ticks_msec() >= deadline: return _fail("delete_timeout")
		await tree.process_frame
	return _fail("source_scene_left")


func _timeout_msec() -> int:
	return Coordinator.DRAIN_TIMEOUT_MSEC


func _fail(failure_reason: String) -> bool:
	busy = false
	failed = true
	reason = failure_reason
	print("TOWER_RUN_END_DISCARD durable=false reason=%s retry_on_confirm=true" % reason)
	return false

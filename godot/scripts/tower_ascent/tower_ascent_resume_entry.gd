extends RefCounted

# Menu-owned disk inspection becomes a one-shot handoff in GameSelectionState.
# No character selection, start-card request, seed roll, or consumed flag replay.
const Store := preload("res://scripts/tower_ascent/tower_ascent_run_save_store.gd")
const Codec := preload("res://scripts/tower_ascent/tower_ascent_run_save_codec.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const FlowState := preload("res://scripts/tower_ascent/tower_ascent_flow_state.gd")

var state := "idle"
var failure_reason := ""
var fallback_count := 0
var activation_count := 0
var _loaded := {}
var _previous_session := {}
var _selection: WeakRef
var _tower: WeakRef


func inspect_slot(path: String) -> Dictionary:
	if state != "idle":
		return {"found": false, "reason": "entry_in_progress"}
	_loaded.clear()
	if not Flags.is_vertical_slice_enabled():
		return {"found": false, "reason": "feature_disabled"}
	var store := Store.new()
	if not store.set_save_path(path):
		return {"found": false, "reason": "invalid_save_path"}
	_loaded = store.load()
	# Keep the legacy disk format readable so its exact run can be tombstoned.
	# Do not expose a resumable snapshot or installable session for an ended run.
	if bool(_loaded.get("found", false)) and int(_loaded.get("snapshot", {}).get("phase", -1)) == FlowState.PHASE_RUN_SETTLEMENT:
		_loaded = {"found": false, "reason": "run_ended", "ended_run_id": str(_loaded.snapshot.run_id)}
	return _loaded.duplicate(true)


func has_save() -> bool:
	return bool(_loaded.get("found", false))


func get_run_id() -> String:
	return str(_loaded.get("snapshot", {}).get("run_id", ""))


func get_snapshot() -> Dictionary:
	return (_loaded.get("snapshot", {}) as Dictionary).duplicate(true)


func get_session() -> Dictionary:
	return (_loaded.get("session", {}) as Dictionary).duplicate(true)


func install(selection: Object) -> bool:
	if state != "idle" or not has_save() or selection == null:
		return false
	var session := get_session()
	var snapshot := get_snapshot()
	if Codec.select_session(session).is_empty() or not Codec.validate_snapshot(snapshot, session).is_empty():
		return false
	_previous_session = Codec.select_session(selection.get_selection())
	if _previous_session.is_empty() or selection.get("tower_resume_entry") != null:
		return false
	_selection = weakref(selection)
	# Set the marker before publishing the session and before any bootstrap.
	selection.set("tower_resume_entry", self)
	state = "installed"
	# These are entry commands, not saved state. A cancelled online/fresh entry
	# in this process must not steal bootstrap or replay a start-card/prologue.
	selection.cancel_online_match_request()
	selection.consume_tower_start_card_entry_request()
	selection.consume_character_prologue_entry_request()
	selection.consume_skip_battle_logo_once()
	_assign_session(selection, session)
	if selection is Node and selection.is_inside_tree():
		var service: Node = selection.get_tree().root.get_node_or_null("TowerRunSaveCoordinator")
		if service != null:
			service.adopt_loaded_snapshot(snapshot, int(_loaded.get("generation", 0)))
	return true


func prepare_step(tower: Object, owner: Object, registry: Object) -> bool:
	if state in ["ready", "failed"]:
		return true
	if state not in ["installed", "preparing"] or tower == null:
		fail("missing_resume_owner")
		return true
	if state == "installed":
		_tower = weakref(tower)
		if not tower.prepare_resume_snapshot(get_snapshot(), owner, registry):
			fail("restore_prepare_failed")
			return true
		state = "preparing"
	# The shared Tower loader warms the saved graph, never a replacement graph.
	if not tower.prewarm_resume_render_step(owner, registry):
		return false
	var preparation_failure: String = tower.get_resume_prepare_failure()
	if not preparation_failure.is_empty():
		fail(preparation_failure)
		return true
	state = "ready"
	return true


func claim_activation() -> bool:
	if state != "ready":
		return false
	state = "activating"
	activation_count += 1
	return true


func finish_activation() -> void:
	if state != "activating":
		return
	state = "active"
	var selection: Object = _selection.get_ref() if _selection != null else null
	if selection != null and selection.get("tower_resume_entry") == self:
		selection.set("tower_resume_entry", null)
	_previous_session.clear()
	_tower = null
	_selection = null


func fail(reason: String) -> bool:
	if state == "failed" or state == "active":
		return false
	failure_reason = reason
	state = "failed"
	var tower: Object = _tower.get_ref() if _tower != null else null
	if tower != null:
		tower.cancel_prepared_resume()
	var selection: Object = _selection.get_ref() if _selection != null else null
	if selection != null:
		selection.consume_skip_battle_logo_once()
		_assign_session(selection, _previous_session)
		selection.set("tower_resume_failure_reason", reason)
	# Keep the failed marker until the menu takes it; no fresh-run bootstrap may
	# slip through between this failure and the deferred scene change.
	return true


func fallback_once(tree: SceneTree) -> bool:
	if state != "failed" or fallback_count != 0 or tree == null:
		return false
	var selection: Object = _selection.get_ref() if _selection != null else null
	if selection != null:
		selection.consume_skip_battle_logo_once()
	fallback_count += 1
	print("TOWER_RESUME_FALLBACK reason=%s count=%d" % [failure_reason, fallback_count])
	tree.call_deferred("change_scene_to_file", "res://scenes/main_menu.tscn")
	return true


func _assign_session(selection: Object, session: Dictionary) -> void:
	for key: String in Codec.SESSION_TYPES:
		if session.has(key):
			selection.set(key, session[key])
	selection.emit_signal("selection_changed", selection.get_selection())

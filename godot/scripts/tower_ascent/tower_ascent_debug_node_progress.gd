extends "res://scripts/tower_ascent/tower_ascent_flow_runtime.gd"

# F5 enters the production arrival transaction with a synthetic lookup-only node.
# It never inserts that node in the generated graph or consumes the question pool.
var _debug_npc_node: Dictionary = {}
var _debug_npc_return_progress: Dictionary = {}
var _debug_npc_saved_run: Object = null
var _debug_npc_saved_snapshot: Dictionary = {}


func debug_open_npc_node(kind: String, event_id: String, owner: Object, registry: Object) -> bool:
	if not _debug_npc_node.is_empty():
		if is_debug_npc_preview_fight():
			# A preview event fight is still running; it ends without a route.
			_restore_debug_npc_preview()
		elif not _try_enter_route_aim_from_node_modal():
			return false
	var graph_kind := kind
	if not event_id.is_empty():
		var spec: Dictionary = TowerAscentQuestionNodePool.EVENT_REGISTRY.get(event_id, {})
		if spec.is_empty() or str(spec.get("modal_kind", "")) != kind:
			return false
		graph_kind = "question"
	elif kind not in TowerAscentMapGenerator.GENERATED_NONCOMBAT_NODE_KINDS or kind == "question":
		return false
	if _graph_nodes.is_empty():
		var seed_status := _get_selection_map_seed_status(owner)
		var prepare_context := {"registry": registry,
			"current_stage": _get_owner_int(owner, "current_stage", 1),
			"map_seed": int(seed_status["map_seed"]) if bool(seed_status.get("found", false))
				else (_map_seed if _map_seed_available else 2302)}
		# This creates a preview graph, not a victory for the battle's boss.
		# Preserve the selected seed explicitly, without matching an arbitrary
		# F5/legacy battle variant against the generated opening boss identity.
		if not prepare_vertical_slice_combat(null, prepare_context):
			return false
		prewarm_scripted_event_currency_fx(owner)
		# Preparation normally journals a future victory. F5 did not win a battle.
		_remove_pending_reward(_prepared_resolution_id)
		_prepared_resolution_id = ""
		_prepared = false
	if not bool(_modal_lifecycle.enter(owner, registry).get("accepted", false)):
		return false
	_debug_npc_return_progress = _capture_reentry_progress()
	_debug_npc_saved_snapshot = export_persistable_snapshot()
	_debug_npc_saved_run = _run_state
	var preview_run := TowerAscentRunState.new()
	if not preview_run.restore_snapshot(_run_state.export_snapshot_fields()):
		_debug_npc_saved_run = null
		_modal_lifecycle.leave()
		return false
	_run_state = preview_run
	_debug_npc_node = {"id": "debug:npc:" + (event_id if not event_id.is_empty() else kind),
		"kind": graph_kind, "debug_modal_kind": kind, "event_id": event_id,
		"floor": _run_state.get_revealed_floor(), "position": _node_position(_current_node_id)}
	_active_owner = owner
	_active_registry = registry
	_active = true
	_map_overlay_active = false
	_map_overlay_closing = false
	if not _finish_callback.is_valid():
		var driver := _get_registry_instance(registry, "battle_scene_match_flow_driver")
		if driver != null:
			_finish_callback = Callable(driver, "_finish_tower_boss_route").bind(registry, owner, Callable())
	begin_node_modal_render_module_prewarm(registry)
	_route_serve_runtime.finish_selection()
	_route_pickup_state.clear_route()
	_route_pickup_feedback_state.clear()
	_route_arrival_flash_state.reset()
	_selected_target_id = str(_debug_npc_node["id"])
	_prewarm_noncombat_node_background(_resolve_background_kind_for_graph_node(_debug_npc_node))
	_phase = PHASE_MAP_TRANSITION
	_map_transition_progress = 1.0
	_transition_fade_state.begin_map_transition()
	_start_tower_node_bgm(registry)
	_complete_map_transition()
	_request_redraw(owner)
	return true


func _get_node(node_id: String) -> Dictionary:
	if not _debug_npc_node.is_empty() and node_id == str(_debug_npc_node["id"]):
		return _debug_npc_node
	return super._get_node(node_id)


func debug_close_npc_node() -> bool:
	if _debug_npc_node.is_empty():
		return false
	# A direct F5 combat selection owns its next battle; do not dispatch a route.
	_finish_callback = Callable()
	if is_debug_npc_preview_fight():
		# A preview event fight already left the modal; only the run returns.
		_restore_debug_npc_preview()
		return true
	_finish_vertical_slice()
	return true


# The battle of an event fight started from an F5 preview node. Its node is not
# in the saved graph, so the run must not journal, settle or save from it.
func is_debug_npc_preview_fight() -> bool:
	return not _active and not _debug_npc_node.is_empty()


# A preview fight's defeat stays in the preview: the event's defeat reply and
# retry, without a run defeat, chance-gem spend or Ember settlement.
func resolve_defeat_scoped(
	registry: Object,
	owner: Object,
	continue_callback: Callable,
	exit_callback: Callable,
	resume_recorded_event: bool = false
) -> bool:
	if resume_recorded_event or not is_debug_npc_preview_fight():
		return super.resolve_defeat_scoped(
			registry, owner, continue_callback, exit_callback, resume_recorded_event
		)
	if not _defeat_resolver.is_scoreboard_player_defeat(registry):
		return false
	var defeat: Dictionary = _scripted_event_node.record_combat_defeat(_current_node_id)
	if not bool(defeat.get("accepted", false)):
		return false
	if bool(defeat.get("changed", false)):
		_resume_event_combat_after_defeat(owner, registry, continue_callback)
	return true


func _outgoing_target_ids(node_id: String) -> Array[String]:
	if not _debug_npc_node.is_empty() and node_id == str(_debug_npc_node["id"]):
		return super._outgoing_target_ids(str(_debug_npc_return_progress["current_node_id"]))
	return super._outgoing_target_ids(node_id)


func _resolve_modal_kind_for_graph_node(node: Dictionary) -> String:
	if node.has("debug_modal_kind"):
		return str(node["debug_modal_kind"])
	return super._resolve_modal_kind_for_graph_node(node)


func _resolve_background_kind_for_graph_node(node: Dictionary) -> String:
	if node.has("debug_modal_kind"):
		var kind := str(node["debug_modal_kind"])
		if kind == "scripted_event":
			return str(_scripted_event_catalog.get_descriptor(str(node["event_id"])).get("background_kind", kind))
		return kind
	return super._resolve_background_kind_for_graph_node(node)


func _current_scripted_event_id() -> String:
	if not _debug_npc_node.is_empty():
		return str(_debug_npc_node.get("event_id", ""))
	return super._current_scripted_event_id()


func _complete_map_transition() -> void:
	super._complete_map_transition()
	if not _debug_npc_node.is_empty():
		_gameplay_rng_state = _dictionary_copy(_debug_npc_return_progress["gameplay_rng_state"])
		_route_history.assign(_debug_npc_return_progress["route_history"])


func _try_enter_route_aim_from_node_modal() -> bool:
	if _debug_npc_node.is_empty():
		return super._try_enter_route_aim_from_node_modal()
	_node_modal_state.close()
	_run_state = _debug_npc_saved_run
	_debug_npc_saved_run = null
	_debug_npc_node.clear()
	var progress := _debug_npc_return_progress
	_debug_npc_return_progress = {}
	_debug_npc_saved_snapshot.clear()
	if not _restore_reentry_progress(progress):
		return false
	_guardian_spring_auto_route_pending = false
	var accepted := _enter_route_aim(true)
	# Route presentation uses the ordinary hooks, without spending a real roll.
	_gameplay_rng_state = _dictionary_copy(progress["gameplay_rng_state"])
	_route_history.assign(progress["route_history"])
	_request_redraw(_active_owner)
	return accepted


func export_persistable_snapshot() -> Dictionary:
	if not _debug_npc_node.is_empty():
		return _debug_npc_saved_snapshot.duplicate(true)
	return super.export_persistable_snapshot()


func _finish_vertical_slice(encounter: Dictionary = {}) -> void:
	# Another debug picker can end the modal without its end_work action.
	# An event fight keeps the preview: its combat state lives on the synthetic
	# node, and the victory/defeat result returns to that node's modal. Leaving
	# that modal restores the run (_try_enter_route_aim_from_node_modal).
	if not _debug_npc_node.is_empty() and not _is_debug_npc_event_combat(encounter):
		_restore_debug_npc_preview()
	super._finish_vertical_slice(encounter)


func _is_debug_npc_event_combat(encounter: Dictionary) -> bool:
	return (
		encounter.has("encounter_id")
		and str(encounter.get("source_node_id", "")) == str(_debug_npc_node["id"])
	)


func _restore_debug_npc_preview() -> void:
	_run_state = _debug_npc_saved_run
	_debug_npc_saved_run = null
	_debug_npc_node.clear()
	_restore_reentry_progress(_debug_npc_return_progress)
	_debug_npc_return_progress.clear()
	_debug_npc_saved_snapshot.clear()


func _reset_runtime_state(preserve_static_assets: bool = false) -> void:
	if _debug_npc_saved_run != null:
		_run_state = _debug_npc_saved_run
	_debug_npc_saved_run = null
	_debug_npc_node.clear()
	_debug_npc_return_progress.clear()
	_debug_npc_saved_snapshot.clear()
	super._reset_runtime_state(preserve_static_assets)

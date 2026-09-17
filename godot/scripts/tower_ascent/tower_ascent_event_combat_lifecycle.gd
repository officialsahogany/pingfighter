extends "res://scripts/tower_ascent/tower_ascent_flow_node_progress.gd"

const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")


func set_event_combat_encounter_resolver(resolver: Callable) -> void:
	_scripted_event_node.set_encounter_resolver(resolver)


func get_event_combat_state() -> Dictionary:
	return _scripted_event_node.get_combat_state(_current_node_id)


func get_event_combat_encounter() -> Dictionary:
	return _resolve_event_combat_encounter(["in_combat"])


# Battle-scene draw/skin/skill-owner identity. The event boss on screen stays
# itself while its outcome is still pending (victory margin, soul ascension,
# loot, defeat pose); prepare_combat_victory/record_combat_defeat move the
# status off in_combat before that presentation starts. The lifecycle getter
# above keeps the narrow in_combat read for routing, resume and ember setup.
func get_event_combat_presentation_encounter() -> Dictionary:
	return _resolve_event_combat_encounter(["in_combat", "victory_pending", "defeat_pending"])


func _resolve_event_combat_encounter(statuses: Array) -> Dictionary:
	var combat := get_event_combat_state()
	if str(combat.get("status", "")) not in statuses:
		return {}
	var encounter: Dictionary = _scripted_event_node.resolve_encounter(str(combat.get("encounter_id", "")), _current_node_id)
	if not encounter.is_empty():
		encounter["source_node_id"] = _current_node_id
		encounter["node_resolution_id"] = str(combat.get("node_resolution_id", ""))
	return encounter


func _start_scripted_event_combat() -> bool:
	return bool(_run_save_action(Callable(self, "_start_scripted_event_combat_scoped")))


func _start_scripted_event_combat_scoped() -> bool:
	if not _finish_callback.is_valid():
		return false
	var save_before := get_event_combat_state()
	var encounter: Dictionary = _scripted_event_node.request_combat(_current_node_id)
	if encounter.is_empty():
		return false
	# Identical cleanup/loading callback to an arrived boss, without route commit.
	call("_finish_vertical_slice", encounter)
	_request_run_autosave(get_event_combat_state() != save_before, {"accepted": true})
	return true


func _prepare_event_combat_victory(context: Dictionary) -> bool:
	if not _scripted_event_node.prepare_combat_victory(
		_current_node_id, _dictionary_copy(context.get("node_reward_bundle", {}))
	):
		return false
	_prepared_resolution_id = str(get_event_combat_state().get("node_resolution_id", ""))
	_prepared = true
	_last_prepare_status = {"accepted": true, "reason": "event_combat_prepared", "map_seed": _map_seed}
	return true


func _begin_event_combat_victory(owner: Object, finish_callback: Callable, context: Dictionary) -> bool:
	return bool(_run_save_action(Callable(self, "_begin_event_combat_victory_scoped").bind(owner, finish_callback, context), owner as Node))


func _begin_event_combat_victory_scoped(owner: Object, finish_callback: Callable, context: Dictionary) -> bool:
	var save_before := get_event_combat_state()
	var registry: Object = context.get("registry", null)
	if not _enter_event_combat_modal(owner, registry, finish_callback):
		return false
	# Retire the previous guest before this encounter's receipt can queue another.
	call("end_guest_guardian_battle", owner, registry)
	var result: Dictionary = _scripted_event_node.complete_combat_victory(_current_node_id, _run_state, _resolution_ids)
	_refresh_floor_ember_preview()
	if not bool(result.get("accepted", false)):
		return false
	_prepared = false
	_prepared_resolution_id = ""
	_open_node_modal()
	_node_modal_state.begin_scripted_event_action_result(result, _scripted_event_node.get_modal_snapshot(_current_node_id))
	_request_redraw(owner)
	_request_run_autosave(get_event_combat_state() != save_before, result)
	return true


func _enter_event_combat_modal(owner: Object, registry: Object, finish_callback: Callable) -> bool:
	var combat := get_event_combat_state()
	if combat.is_empty() or str(combat.get("source_node_id", "")) != _current_node_id or _get_node(_current_node_id).is_empty():
		return false
	var entered: Dictionary = _modal_lifecycle.enter(owner, registry)
	if not bool(entered.get("accepted", false)):
		return false
	_active_owner = owner
	_active_registry = registry
	_finish_callback = finish_callback
	_active = true
	_phase = PHASE_NODE_MODAL
	_node_modal_kind = "scripted_event"
	# The source row, route candidates, graph and floor remain authoritative.
	_retain_noncombat_node_background(_resolve_background_kind_for_graph_node(_get_node(_current_node_id)))
	begin_node_modal_render_module_prewarm(registry)
	prewarm_scripted_event_currency_fx(owner)
	_start_tower_node_bgm(registry)
	BattleFxRegistry.suspend_from_canvas(owner)
	return true


func _resume_event_combat_after_defeat(owner: Object, registry: Object, continue_callback: Callable) -> void:
	_run_save_action(Callable(self, "_resume_event_combat_after_defeat_scoped").bind(owner, registry, continue_callback), owner as Node)


func _resume_event_combat_after_defeat_scoped(owner: Object, registry: Object, continue_callback: Callable) -> void:
	if not _enter_event_combat_modal(owner, registry, continue_callback):
		return
	if not _scripted_event_node.rearm_combat(_current_node_id, true):
		return
	_open_node_modal()
	_node_modal_state.begin_scripted_event_action_result({
		"accepted": true,
		"presentation_lines": _scripted_event_node.get_combat_result_lines(_current_node_id),
	}, _scripted_event_node.get_modal_snapshot(_current_node_id))
	_request_redraw(owner)
	_request_run_autosave(true, {"accepted": true})


func _recover_event_combat_arrival(owner: Object, registry: Object, finish_callback: Callable) -> bool:
	return bool(_run_save_action(Callable(self, "_recover_event_combat_arrival_scoped").bind(owner, registry, finish_callback), owner as Node))


func _recover_event_combat_arrival_scoped(owner: Object, registry: Object, finish_callback: Callable) -> bool:
	if not _enter_event_combat_modal(owner, registry, finish_callback):
		return false
	var save_before := get_event_combat_state()
	_scripted_event_node.rearm_combat(_current_node_id)
	_open_node_modal()
	_node_modal_state.set_status_text(TowerAscentNodeModalLocalization.text(TowerAscentNodeModalLocalization.KEY_STATUS_DISABLED))
	_request_redraw(owner)
	_request_run_autosave(get_event_combat_state() != save_before, {"accepted": true})
	return true


func _restart_restored_event_combat(finish_callback: Callable) -> void:
	_finish_callback = finish_callback
	var encounter := get_event_combat_encounter()
	if not encounter.is_empty():
		call("_finish_vertical_slice", encounter)


func _exit_restored_event_combat(finish_callback: Callable) -> void:
	_finish_callback = finish_callback
	call("_finish_vertical_slice")

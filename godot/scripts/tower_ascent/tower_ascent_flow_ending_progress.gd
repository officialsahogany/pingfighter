extends "res://scripts/tower_ascent/tower_ascent_event_combat_lifecycle.gd"

const RunEndDiscard := preload("res://scripts/tower_ascent/tower_ascent_run_end_discard.gd")
const GuestGuardian := preload("res://scripts/tower_ascent/tower_guest_guardian_lifecycle.gd")
var _settlement_discard: RefCounted = RunEndDiscard.new()
var _settlement_entry_pending := false
var _settlement_entry_admission: Dictionary = {}
var _guest_registry_ref: WeakRef = null
var _guest_owner_ref: WeakRef = null


func begin_guest_guardian_battle(owner: Object, registry: Object) -> bool:
	if not GuestGuardian.begin_battle(_run_state, owner, registry):
		return false
	_guest_registry_ref = weakref(registry)
	_guest_owner_ref = weakref(owner) if owner != null else null
	return true


func end_guest_guardian_battle(owner: Object = null, registry: Object = null, run_ended: bool = false) -> bool:
	if registry == null and _guest_registry_ref != null:
		registry = _guest_registry_ref.get_ref()
	if owner == null and _guest_owner_ref != null:
		owner = _guest_owner_ref.get_ref()
	var ended := GuestGuardian.finish_battle(_run_state, owner, registry, run_ended)
	if ended:
		_guest_registry_ref = null
		_guest_owner_ref = null
	return ended


func _reset_runtime_state(preserve_static_assets: bool = false) -> void:
	end_guest_guardian_battle(null, null, true)
	# A pending coroutine may finish after reset; its captured owner below must
	# never confirm a later run. The coordinator retains the authorized delete.
	_settlement_discard = RunEndDiscard.new()
	_settlement_entry_pending = false
	_settlement_entry_admission = {}
	super._reset_runtime_state(preserve_static_assets)

func resolve_defeat(
	registry: Object,
	owner: Object,
	continue_callback: Callable,
	exit_callback: Callable,
	resume_recorded_event: bool = false
) -> bool:
	return bool(_run_save_action(Callable(self, "resolve_defeat_scoped").bind(registry, owner, continue_callback, exit_callback, resume_recorded_event), owner as Node))


func resolve_defeat_scoped(
	registry: Object,
	owner: Object,
	continue_callback: Callable,
	exit_callback: Callable,
	resume_recorded_event: bool = false
) -> bool:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return false
	var restoring_event := resume_recorded_event and str(get_event_combat_state().get("status", "")) == "defeat_pending"
	if not restoring_event and not _defeat_resolver.is_scoreboard_player_defeat(registry):
		return false
	if not ensure_run_started(owner):
		return false
	var event_defeat: Dictionary = {}
	if _scripted_event_node.has_unresolved_combat(_current_node_id):
		event_defeat = _scripted_event_node.record_combat_defeat(_current_node_id)
		if not bool(event_defeat.get("accepted", false)):
			return false
		if not bool(event_defeat.get("changed", false)) and not restoring_event:
			return true
	var defeat_result := record_run_defeat(str(event_defeat.get("event_id", "")))
	if not bool(defeat_result.get("accepted", false)):
		return false
	if _gauntlet_state.is_active():
		_gauntlet_state.record_defeat(
			str(defeat_result.get("event_id", ""))
		)
	if TowerAscentFeatureFlags.is_ember_rules_enabled() or _run_state.get_chance_gems() <= 0:
		# The player-facing floor is the node's segment floor (the floor title and
		# ember rules use the same rule); an optional route row before the N층 gate
		# still belongs to N-1층. The battle stage id is only a fallback when the
		# current node is unknown, never a maximum: a stage-3 encounter on 2층 must
		# settle as 2층.
		var floor := _settlement_floor_for_node(_get_node(_current_node_id), owner)
		var settlement_result := _request_run_settlement(
			TowerAscentSettlementState.RESULT_DEFEAT,
			floor,
			_make_resolution_id("floor_%02d" % floor, "defeat_settlement"),
			exit_callback,
			owner,
			registry
		)
		return bool(settlement_result.get("accepted", false))
	var resolved: bool = _defeat_resolver.resolve_recorded_defeat(
		registry,
		owner,
		_run_state,
		Callable(self, "_resume_event_combat_after_defeat").bind(owner, registry, continue_callback) if not event_defeat.is_empty() else continue_callback,
		exit_callback
	)
	_request_run_autosave(bool(event_defeat.get("changed", false)), {"accepted": resolved}, owner as Node)
	return resolved

func set_record_store_path_for_tests(path: String) -> void:
	_record_store.set_save_path(path)

func get_record_snapshot() -> Dictionary:
	return _record_store.get_snapshot()

func begin_floor_nine_resolution(
	resolution_id: String = "",
	finish_callback: Callable = Callable(),
	owner: Object = null,
	registry: Object = null
) -> Dictionary:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return {"accepted": false, "reason": "feature_disabled"}
	if not ensure_run_started(owner):
		return {"accepted": false, "reason": "run_unavailable"}
	var normalized_resolution_id := resolution_id.strip_edges()
	var clear_floor: int = TowerAuditionBuildConfig.get_clear_floor()
	if normalized_resolution_id.is_empty():
		normalized_resolution_id = _make_resolution_id(
			"floor_%02d_standard_clear" % clear_floor,
			"ending_judgment"
		)
	var save_before := [_ending_state.export_state(), _phase]
	var result: Dictionary = _ending_state.resolve_floor_nine(
		_run_state.get_run_id(),
		normalized_resolution_id,
		_record_store,
		clear_floor
	)
	if not bool(result.get("accepted", false)):
		return result
	var ending_state: Dictionary = _ending_state.export_state()
	var target_phase := PHASE_COMBAT
	if _ending_state.is_teaser_pending():
		target_phase = PHASE_FAKE_ENDING_TEASER
	elif bool(ending_state.get("choice_required", false)):
		target_phase = PHASE_ENDING_CHOICE
	else:
		return result
	if not _modal_lifecycle.is_active():
		var lifecycle_result: Dictionary = _modal_lifecycle.enter(owner, registry)
		if not bool(lifecycle_result.get("accepted", false)):
			return {"accepted": false, "reason": lifecycle_result.get("reason", "modal_enter_failed")}
	_active_owner = owner
	_active_registry = registry
	_finish_callback = finish_callback
	_active = true
	_phase = target_phase
	_node_modal_state.close()
	_request_redraw(owner)
	_request_run_autosave(save_before != [_ending_state.export_state(), _phase], result)
	return result

func get_ending_state_snapshot() -> Dictionary:
	return _ending_state.export_state()

func get_ending_view_model() -> Dictionary:
	return _ending_state.build_teaser_view_model()

func get_ending_choice_view_model() -> Dictionary:
	return _ending_state.build_choice_view_model()

func get_settlement_state_snapshot() -> Dictionary:
	return _settlement_state.export_state()

func get_settlement_view_model() -> Dictionary:
	var model: Dictionary = _settlement_state.build_view_model()
	var prompt_key: String = _settlement_discard.prompt_key()
	if not prompt_key.is_empty():
		model["prompt"] = RunEndDiscard.Localization.text(prompt_key)
		model["closing_line"] = model["prompt"]
	# PW-11: 등정 종료 화면은 전투 폭을 유지한다. 렌더러가 760 저작 패널을 이 폭 위에 중앙 정렬한다.
	model["field_width"] = PlayfieldWidthPolicy.get_width(_active_owner)
	return model

func get_gauntlet_state_snapshot() -> Dictionary:
	return _gauntlet_state.export_state()

func get_gauntlet_transition_view_model() -> Dictionary:
	return _gauntlet_state.build_transition_view_model()

func get_run_defeat_count() -> int:
	return _run_defeat_count

func record_run_defeat(event_id: String = "") -> Dictionary:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled() or not _run_state.has_started():
		return {"accepted": false, "changed": false, "reason": "run_unavailable"}
	var normalized_id := event_id.strip_edges()
	if normalized_id.is_empty():
		normalized_id = "%s:defeat:%d" % [_run_state.get_run_id(), _run_defeat_count + 1]
	if _defeat_event_ids.has(normalized_id):
		return {
			"accepted": true,
			"changed": false,
			"reason": "already_committed",
			"event_id": normalized_id,
			"defeat_count": _run_defeat_count,
		}
	_defeat_event_ids.append(normalized_id)
	_run_defeat_count += 1
	return {
		"accepted": true,
		"changed": true,
		"reason": "recorded",
		"event_id": normalized_id,
		"defeat_count": _run_defeat_count,
	}

func begin_floor_eleven_gauntlet(node_resolution_id: String = "") -> Dictionary:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return {"accepted": false, "reason": "feature_disabled"}
	var group_node := _find_floor_eleven_gauntlet_node()
	if group_node.is_empty():
		return {"accepted": false, "reason": "missing_floor_eleven_group"}
	var slot_ids := _string_array(group_node.get("boss_sequence_slot_ids", []))
	var standins := _dictionary_array(group_node.get("standin_sequence", []))
	if slot_ids.size() != TowerAscentGauntletState.ENCOUNTER_COUNT or standins.size() != slot_ids.size():
		return {"accepted": false, "reason": "invalid_floor_eleven_sequence"}
	var sequence: Array[Dictionary] = []
	for index in range(slot_ids.size()):
		var slot := TowerAscentBossRegistry.new().get_slot(slot_ids[index])
		sequence.append({
			"slot_id": slot_ids[index],
			"display_name": str(slot.get("display_name", "4천왕 슬롯")),
			"standin": standins[index].duplicate(true),
		})
	var normalized_id := node_resolution_id.strip_edges()
	if normalized_id.is_empty():
		normalized_id = _make_resolution_id(
			str(group_node.get("id", "floor_11_four_kings_group")),
			"four_kings_gauntlet"
		)
	var save_before: Dictionary = _gauntlet_state.export_state()
	var result: Dictionary = _gauntlet_state.start(normalized_id, sequence)
	if bool(result.get("accepted", false)):
		_set_floor_eleven_encounter_locked(false)
	_request_run_autosave(_gauntlet_state.export_state() != save_before, result)
	return result

func resolve_gauntlet_victory(
	transition_callback: Callable = Callable(),
	owner: Object = null,
	registry: Object = null,
	event_id: String = ""
) -> Dictionary:
	return _run_save_action(Callable(self, "resolve_gauntlet_victory_scoped").bind(transition_callback, owner, registry, event_id), owner as Node) as Dictionary


func resolve_gauntlet_victory_scoped(
	transition_callback: Callable = Callable(),
	owner: Object = null,
	registry: Object = null,
	event_id: String = ""
) -> Dictionary:
	if not _gauntlet_state.is_active():
		var start_result := begin_floor_eleven_gauntlet()
		if not bool(start_result.get("accepted", false)):
			return start_result
	var encounter_index := int(_gauntlet_state.export_state().get("encounter_index", 0))
	var normalized_event_id := event_id.strip_edges()
	if normalized_event_id.is_empty():
		normalized_event_id = "%s:encounter:%d:victory" % [
			str(_gauntlet_state.export_state().get("node_resolution_id", "")),
			encounter_index,
		]
	var result: Dictionary = _gauntlet_state.resolve_victory(normalized_event_id)
	if not bool(result.get("accepted", false)) or not bool(result.get("changed", false)):
		return result
	if str(result.get("reason", "")) == "gauntlet_completed":
		return result
	if not _modal_lifecycle.is_active():
		var lifecycle_result: Dictionary = _modal_lifecycle.enter(owner, registry)
		if not bool(lifecycle_result.get("accepted", false)):
			return {
				"accepted": false,
				"reason": lifecycle_result.get("reason", "modal_enter_failed"),
			}
	_active_owner = owner
	_active_registry = registry
	_gauntlet_transition_callback = transition_callback
	_active = true
	_phase = PHASE_GAUNTLET_TRANSITION
	_node_modal_state.close()
	_request_redraw(owner)
	_request_run_autosave(bool(result.get("changed", false)), result)
	return result

func begin_floor_twelve_true_ending(
	resolution_id: String = "",
	finish_callback: Callable = Callable(),
	owner: Object = null,
	registry: Object = null
) -> Dictionary:
	return _run_save_action(Callable(self, "begin_floor_twelve_true_ending_scoped").bind(resolution_id, finish_callback, owner, registry), owner as Node) as Dictionary


func begin_floor_twelve_true_ending_scoped(
	resolution_id: String = "",
	finish_callback: Callable = Callable(),
	owner: Object = null,
	registry: Object = null
) -> Dictionary:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return {"accepted": false, "reason": "feature_disabled"}
	if not ensure_run_started(owner):
		return {"accepted": false, "reason": "run_unavailable"}
	if not bool(_ending_state.export_state().get("route_unlocked", false)):
		return {"accepted": false, "reason": "true_route_locked"}
	if not bool(_gauntlet_state.export_state().get("completed", false)):
		return {"accepted": false, "reason": "gauntlet_incomplete"}
	var normalized_id := resolution_id.strip_edges()
	if normalized_id.is_empty():
		normalized_id = _make_resolution_id("floor_12_true_ending", "true_ending")
	var record_result: Dictionary = _record_store.record_clear(
		12,
		TowerAscentRecordStore.ENDING_TRUE,
		_run_defeat_count == 0,
		"%s:true_clear" % normalized_id
	)
	if not bool(record_result.get("accepted", false)):
		return record_result
	var settlement_result := _request_run_settlement(
		TowerAscentSettlementState.RESULT_TRUE_ENDING,
		12,
		"%s:settlement" % normalized_id,
		finish_callback,
		owner,
		registry
	)
	settlement_result["record_result"] = record_result.duplicate(true)
	settlement_result["undefeated"] = _run_defeat_count == 0
	return settlement_result

func begin_run_settlement(
	result_kind: String,
	floor: int,
	resolution_id: String,
	finish_callback: Callable = Callable(),
	owner: Object = null,
	registry: Object = null
) -> Dictionary:
	if _settlement_entry_pending:
		return {"accepted": false, "reason": "settlement_entry_pending"}
	var entry_started_msec := Time.get_ticks_msec()
	_settlement_entry_admission = _prepare_run_settlement(result_kind, floor, resolution_id, finish_callback, owner, registry)
	var result := _settlement_entry_admission
	if not bool(result.get("accepted", false)) or not bool(result.get("changed", false)):
		return result
	var retained_flow: RefCounted = self
	var discard_owner := _settlement_discard
	var run_id: String = _run_state.get_run_id()
	var source := owner as Node
	var source_tree := source.get_tree() if is_instance_valid(source) and source.is_inside_tree() else null
	_settlement_entry_pending = true
	# Records and the modal lease are ready; the dashboard is still hidden.
	_begin_settlement_discard()
	# Prepare under the draw gate so its cost also consumes the entry budget.
	_renderer.prepare_settlement(get_settlement_view_model(), true, get_node_modal_render_context().get("icon_renderer"))
	await discard_owner.wait_for_entry(source, entry_started_msec)
	if discard_owner != _settlement_discard or run_id != _run_state.get_run_id():
		return {"accepted": false, "reason": "settlement_entry_cancelled"}
	_settlement_entry_pending = false
	if owner != null and not is_instance_valid(owner):
		return {"accepted": false, "reason": "source_scene_left"}
	if source_tree != null and (not source.is_inside_tree() or source_tree.current_scene != source):
		return {"accepted": false, "reason": "source_scene_left"}
	_renderer.update_settlement(0.0, get_settlement_view_model())
	retained_flow.call("_request_redraw", owner)
	return result


func _request_run_settlement(
	result_kind: String, floor: int, resolution_id: String,
	finish_callback: Callable, owner: Object, registry: Object
) -> Dictionary:
	if _settlement_entry_pending:
		return {"accepted": true, "changed": false, "reason": "settlement_entry_pending"}
	# Scoreboard/restore/ending facades return synchronous admission. This owned
	# coroutine completes entry only after the bounded durable wait, before draw.
	begin_run_settlement(result_kind, floor, resolution_id, finish_callback, owner, registry)
	return _settlement_entry_admission


func _prepare_run_settlement(
	result_kind: String,
	floor: int,
	resolution_id: String,
	finish_callback: Callable = Callable(),
	owner: Object = null,
	registry: Object = null
) -> Dictionary:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return {"accepted": false, "reason": "feature_disabled"}
	if not ensure_run_started(owner):
		return {"accepted": false, "reason": "run_unavailable"}
	if registry != null:
		_active_registry = registry
	end_guest_guardian_battle(owner, registry, true)
	_capture_runtime_perk_build_state()
	_build_state["mugong"] = _settlement_state.build_held_mugong(
		_build_state, _run_state.get_start_card_result(), _reward_pick_history
	)
	# Refresh the Spring projection from the already-cached runtime before freezing
	# current equipment into settlement. No resource loads or new runtime owner.
	if _get_cached_node_modal_render_module("lingpet_egg_runtime") != null:
		_guardian_spring_node._capture_committed_runtime_snapshot(owner, _active_registry)
	var lost_build := TowerAscentSettlementState.build_lost_build_summary(
		_run_state.export_economy(),
		_build_state,
		_guardian_spring_node.export_state(),
		_run_stats.build_summary()
	)
	var encounter := _resolve_settlement_encounter(result_kind)
	# Capture before this entry's durable record update; keep the decision on resume.
	lost_build["new_best"] = floor >= int(_record_store.get_snapshot().get("highest_floor", 0))
	lost_build["defeated"] = _build_settlement_defeated()
	var floor_result: Dictionary = _record_store.record_floor_reached(
		floor,
		"%s:floor_reached" % resolution_id.strip_edges(),
		str(encounter.get("boss_id", "")),
		str(encounter.get("display_name", ""))
	)
	if not bool(floor_result.get("accepted", false)):
		return floor_result
	var persistent_income := TowerAscentSettlementState.build_persistent_income(
		_record_store.get_snapshot(),
		_codex_discoveries
	)
	var open_result: Dictionary = _settlement_state.open(
		result_kind,
		resolution_id,
		floor,
		lost_build,
		persistent_income
	)
	if not bool(open_result.get("accepted", false)):
		return open_result
	if not _modal_lifecycle.is_active():
		var lifecycle_result: Dictionary = _modal_lifecycle.enter(owner, registry)
		if not bool(lifecycle_result.get("accepted", false)):
			_settlement_state.reset()
			return {
				"accepted": false,
				"reason": lifecycle_result.get("reason", "modal_enter_failed"),
			}
	_active_owner = owner
	_active_registry = registry
	_stop_tower_node_bgm_for_run_exit()
	if finish_callback.is_valid():
		_finish_callback = finish_callback
	_active = true
	_phase = PHASE_RUN_SETTLEMENT
	_run_stats_closed = true
	_run_stats_bindings.clear()
	_node_modal_state.close()
	return open_result


func _build_settlement_defeated() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	_refresh_floor_ember_preview()
	for entry: Dictionary in _floor_combat_entries:
		var node: Dictionary = entry.node
		# The group is represented by its actually defeated members below.
		if str(node.get("boss_slot_id", "")) == "floor_11_four_kings_group":
			continue
		var combat: Dictionary = entry.combat
		var before := result.size()
		_append_settlement_defeated(result, node, int(entry.floor))
		if result.size() > before and not combat.is_empty():
			var event: Dictionary = _scripted_event_node.resolve_encounter(str(combat.get("encounter_id", "")))
			result[-1]["boss_id"] = "event:" + str(combat.get("encounter_id", ""))
			result[-1]["display_name"] = str(event.get("display_name", ""))
	var gauntlet: Dictionary = _gauntlet_state.export_state()
	var sequence: Array = gauntlet.get("sequence", [])
	var completed := sequence.size() if bool(gauntlet.get("completed", false)) else clampi(int(gauntlet.get("encounter_index", 0)), 0, sequence.size())
	for index in range(completed):
		var opponent: Dictionary = sequence[index]
		_append_settlement_defeated(result, {"boss_slot_id": opponent.get("slot_id", ""),
			"standin": opponent.get("standin", {})}, int(opponent.get("floor", TowerAscentGauntletState.FINAL_FLOOR)))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.floor) < int(b.floor))
	return result


func _append_settlement_defeated(result: Array[Dictionary], node: Dictionary, floor: int) -> void:
	var encounter := _settlement_boss_registry.resolve_battle_encounter_for_node(node)
	var icon_id := _settlement_boss_registry.resolve_boss_icon_id_for_node(node)
	# Noncombat/scripted nodes without their own map identity must not borrow a socket.
	if floor <= 0 or encounter.is_empty() or icon_id.is_empty():
		return
	result.append({"floor": floor, "boss_id": str(encounter.get("boss_id", "")),
		"display_name": str(encounter.get("display_name", "")), "icon_id": icon_id})


func _settlement_floor_for_node(node: Dictionary, owner: Object) -> int:
	if node.is_empty():
		return maxi(1, _get_owner_int(owner, "current_stage", 1))
	return TowerAscentTuning.ember_floor(node)


func _resolve_settlement_encounter(result_kind: String) -> Dictionary:
	# Event defeat is already defeat_pending here, after the in_combat boundary.
	var combat := get_event_combat_state()
	if not combat.is_empty():
		var event: Dictionary = _scripted_event_node.resolve_encounter(str(combat.get("encounter_id", "")))
		if not event.is_empty():
			# Event display identity differs from the reused stage/variant boss.
			event["boss_id"] = "event:" + str(event.encounter_id)
			return event
	var gauntlet: Dictionary = _gauntlet_state.export_state()
	if _gauntlet_state.is_active() or (result_kind == TowerAscentSettlementState.RESULT_TRUE_ENDING and bool(gauntlet.get("completed", false))):
		var opponent: Dictionary = _gauntlet_state.get_current_opponent()
		if not opponent.is_empty():
			return _settlement_boss_registry.resolve_battle_encounter_for_node({
				"id": _current_node_id, "boss_slot_id": opponent.get("slot_id", ""),
				"standin": opponent.get("standin", {})
			})
	return _settlement_boss_registry.resolve_battle_encounter_for_node(_get_node(_current_node_id))

func choose_ending_route(choice: String) -> Dictionary:
	return _run_save_action(Callable(self, "choose_ending_route_scoped").bind(choice)) as Dictionary


func choose_ending_route_scoped(choice: String) -> Dictionary:
	var result: Dictionary = _ending_state.commit_choice(choice, _record_store)
	if not bool(result.get("accepted", false)) or not bool(result.get("changed", false)):
		return result
	if choice.strip_edges().to_lower() == TowerAscentEndingState.CHOICE_DESCEND:
		var clear_floor: int = _ending_state.get_clear_floor()
		return _request_run_settlement(
			TowerAscentSettlementState.RESULT_STANDARD_CLEAR,
			clear_floor,
			_make_resolution_id("floor_%02d" % clear_floor, "standard_clear_settlement"),
			_finish_callback,
			_active_owner,
			_active_registry
		)
	_unlock_true_ending_route()
	_enter_true_route_transition()
	_request_redraw(_active_owner)
	_request_run_autosave(bool(result.get("changed", false)), result)
	return result

func _finish_vertical_slice(encounter: Dictionary = {}) -> void:
	_release_scripted_event_currency_fx()
	var callback := _finish_callback
	_finish_callback = Callable()
	if encounter.is_empty():
		_stop_tower_node_bgm_for_run_exit()
	else:
		_stop_tower_node_bgm_for_combat()
	_map_drag_state.reset_surface()
	_floor_reveal_state.cancel()
	_route_serve_runtime.cancel()
	_route_pickup_state.clear_route()
	_route_pickup_feedback_state.clear()
	_route_arrival_flash_state.reset()
	_modal_lifecycle.leave()
	_node_modal_state.close()
	_clear_retained_noncombat_node_background()
	_active_owner = null
	_active_registry = null
	_active = false
	_phase = PHASE_COMBAT
	if callback.is_valid():
		# Route callbacks consume the encounter dictionary while settlement and
		# node-exit callbacks consume no arguments. Dispatch by the Callable's
		# remaining arity; method-name strings are not a contract and silently break
		# when a production callback is renamed (GRT-048).
		var callback_argument_count := callback.get_argument_count()
		if callback_argument_count == 0:
			callback.call()
		elif callback_argument_count == 1:
			callback.call(encounter)
		else:
			push_warning(
				"[TowerAscent] finish callback rejected: unsupported arity %d"
				% callback_argument_count
			)

func _complete_map_transition() -> void:
	# Arrival consumes the target. Production/debug callers may confirm before
	# the phase projection changes; only an already-consumed arrival is a no-op.
	if _selected_target_id.is_empty():
		return
	_run_save_action(Callable(self, "_complete_map_transition_scoped"))


func _complete_map_transition_scoped() -> void:
	_floor_reveal_state.cancel()
	_map_drag_state.reset_surface()
	var arrived_node := _get_node(_selected_target_id)
	if arrived_node.is_empty():
		_finish_vertical_slice()
		return
	var arrived_kind := str(arrived_node.get("kind", ""))
	var encounter: Dictionary = {}
	if arrived_kind not in TowerAscentMapGenerator.NONCOMBAT_NODE_KINDS:
		_warn_boss_identity_mismatch(arrived_node)
		encounter = TowerAscentBossRegistry.new().resolve_battle_encounter_for_node(
			arrived_node
		)
		if encounter.is_empty():
			push_error(
				"[TowerAscent] blocked combat arrival with no visible boss identity: %s"
				% str(arrived_node.get("id", ""))
			)
			_selected_target_id = ""
			_map_transition_progress = 0.0
			_phase = PHASE_ROUTE_AIM
			_refresh_route_target_cache()
			_reset_selector()
			_request_redraw(_active_owner)
			return
	if (
		arrived_kind in TowerAscentMapGenerator.NONCOMBAT_NODE_KINDS
		and not is_node_modal_render_context_ready()
	):
		# Keep the transition visible until the creating prewarm has completed.
		# The following node-modal frame can then stay cache-only.
		return
	_current_node_id = _selected_target_id
	_run_state.try_grant_floor_transition_ember(TowerAscentTuning.ember_floor(arrived_node),
		TowerAscentTuning.floor_ember_amount(count_floor_combat_victories(_run_state.ember_gameplay_floor)))
	_floor_ember_charge.finish()
	_route_source_node_id = _current_node_id
	_route_target_ids.assign(_outgoing_target_ids(_current_node_id))
	_selected_target_id = ""
	_refresh_route_target_cache()
	if arrived_kind in TowerAscentMapGenerator.NONCOMBAT_NODE_KINDS:
		_node_modal_kind = _resolve_modal_kind_for_graph_node(arrived_node)
		_retain_noncombat_node_background(
			_resolve_background_kind_for_graph_node(arrived_node)
		)
		_phase = PHASE_NODE_MODAL
		_open_node_modal()
		_transition_fade_state.begin_node_modal_fade()
		# Includes first-visit generation and floor Ember, after every arrival effect.
		_request_run_autosave(true, {"accepted": true})
		return
	if bool(encounter.get("identity_corrected", false)):
		push_warning(
			"[TowerAscent] corrected arrived boss to visible identity node=%s visible=%s slot=%s"
			% [
				str(encounter.get("node_id", "")),
				str(encounter.get("canonical_key", "")),
				str(encounter.get("slot_key", "")),
			]
		)
	if bool(encounter.get("fallback_used", false)):
		push_warning(
			"[TowerAscent] boss slot %s uses stand-in stage %d boss %s"
			% [
				str(encounter.get("boss_slot_id", "")),
				int(encounter.get("stage", 0)),
				str(encounter.get("boss_id", "")),
			]
		)
	_finish_vertical_slice(encounter)

func _dismiss_fake_ending_teaser() -> void:
	_run_save_action(Callable(self, "_dismiss_fake_ending_teaser_scoped"))


func _dismiss_fake_ending_teaser_scoped() -> void:
	var result: Dictionary = _ending_state.mark_teaser_presented()
	if not bool(result.get("accepted", false)) or not bool(result.get("changed", false)):
		return
	var clear_floor: int = _ending_state.get_clear_floor()
	_request_run_settlement(
		TowerAscentSettlementState.RESULT_STANDARD_CLEAR,
		clear_floor,
		_make_resolution_id("floor_%02d" % clear_floor, "standard_clear_settlement"),
		_finish_callback,
		_active_owner,
		_active_registry
	)

func _confirm_run_settlement() -> void:
	if _settlement_entry_pending or not _settlement_state.is_active():
		return
	var retained_flow: RefCounted = self
	var discard_owner := _settlement_discard
	var run_id: String = _run_state.get_run_id()
	_request_redraw(_active_owner)
	# Join entry's receipt (or retry its failure) before leaving the dashboard.
	var discarded := await _discard_settlement_save()
	if discard_owner != _settlement_discard or run_id != _run_state.get_run_id() or not is_instance_valid(_active_owner):
		return
	retained_flow.call("_request_redraw", _active_owner)
	if not discarded:
		return
	var result: Dictionary = _settlement_state.confirm()
	if not bool(result.get("accepted", false)) or not bool(result.get("changed", false)):
		return
	_finish_vertical_slice()


func _begin_settlement_discard() -> void:
	# A registry/reset may release this RefCounted Flow while its child is
	# awaiting process_frame. Retain it until the child coroutine has returned.
	var retained_flow: RefCounted = self
	var discard_owner := _settlement_discard
	var run_id: String = _run_state.get_run_id()
	await _discard_settlement_save()
	if discard_owner == _settlement_discard and run_id == _run_state.get_run_id() and is_instance_valid(_active_owner):
		retained_flow.call("_request_redraw", _active_owner)


func _discard_settlement_save() -> bool:
	return await _settlement_discard.discard(_active_owner as Node, _run_state.get_run_id())

func _confirm_gauntlet_transition() -> void:
	var result: Dictionary = _gauntlet_state.acknowledge_transition()
	if not bool(result.get("accepted", false)) or not bool(result.get("changed", false)):
		return
	var callback := _gauntlet_transition_callback
	_gauntlet_transition_callback = Callable()
	_stop_tower_node_bgm_for_combat()
	_modal_lifecycle.leave()
	_node_modal_state.close()
	_active_owner = null
	_active_registry = null
	_active = false
	_phase = PHASE_COMBAT
	if callback.is_valid():
		callback.call(result.get("transition_plan", {}))

func _handle_ending_choice_input(event: InputEvent) -> void:
	# 확정 계약(tower_ascent_ending_state): 첫 확정 입력은 그 선택지를 지정만 하고, 같은 선택지에
	# 한 번 더 와야 커밋한다. 진입 유예 동안의 확정 입력은 버린다. 선택 이동·호버·취소는 늘 받는다.
	# 전에는 첫 좌클릭·첫 Enter/Space 가 곧바로 커밋해, 기본 선택(하산 = 런 종료)이 전투에서 넘어온
	# Space 한 번이나 호버 표시 없는 오클릭 한 번에 확정될 수 있었다.
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return
		if key_event.keycode in [KEY_UP, KEY_LEFT, KEY_W, KEY_A]:
			_ending_state.move_choice_selection(-1)
			_request_redraw(_active_owner)
		elif key_event.keycode in [KEY_DOWN, KEY_RIGHT, KEY_S, KEY_D]:
			_ending_state.move_choice_selection(1)
			_request_redraw(_active_owner)
		elif key_event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_request_ending_choice_confirm(_ending_state.get_selected_choice_index())
		elif key_event.keycode == KEY_ESCAPE:
			if _ending_state.disarm_choice():
				_request_redraw(_active_owner)
		return
	if event is InputEventMouseMotion:
		_hover_ending_choice_at((event as InputEventMouseMotion).position)
		return
	if event is InputEventScreenDrag:
		_hover_ending_choice_at((event as InputEventScreenDrag).position)
		return
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if not mouse_event.pressed:
			return
		if mouse_event.button_index == MOUSE_BUTTON_LEFT:
			_request_ending_choice_confirm(_ending_choice_index_at(mouse_event.position))
		elif mouse_event.button_index == MOUSE_BUTTON_RIGHT:
			if _ending_state.disarm_choice():
				_request_redraw(_active_owner)
		return
	if event is InputEventScreenTouch:
		var touch_event := event as InputEventScreenTouch
		if touch_event.pressed:
			_request_ending_choice_confirm(_ending_choice_index_at(touch_event.position))

# 호버는 키보드와 같은 선택을 옮긴다(그 선택지가 강조된다). 선택이 옮겨 가면 지정은 풀린다.
func _hover_ending_choice_at(position: Vector2) -> void:
	var index := _ending_choice_index_at(position)
	if index < 0 or index == _ending_state.get_selected_choice_index():
		return
	_ending_state.select_choice_index(index)
	_request_redraw(_active_owner)

func _request_ending_choice_confirm(index: int) -> void:
	var outcome := str(_ending_state.request_choice_confirm(index))
	if outcome == TowerAscentEndingState.CHOICE_CONFIRM_COMMIT:
		choose_ending_route(_ending_state.get_selected_choice())
	elif outcome == TowerAscentEndingState.CHOICE_CONFIRM_ARMED:
		_request_redraw(_active_owner)

func _ending_choice_index_at(position: Vector2) -> int:
	# PW-11: 760 저작 선택지 rect 는 그리기(battle_scene_drawer 의 중앙 정렬 변환)와 같은 x 오프셋을 받는다.
	var offset_x := PlayfieldWidthPolicy.get_legacy_panel_offset_x(PlayfieldWidthPolicy.get_width(_active_owner))
	for index in range(2):
		if Rect2(158.0 + offset_x, 382.0 + float(index) * 64.0, 444.0, 50.0).has_point(position):
			return index
	return -1

func _unlock_true_ending_route() -> void:
	_sync_run_state_phases()
	for phase_index in range(_graph_phases.size()):
		var phase := _graph_phases[phase_index].duplicate(true)
		var nodes: Array = phase.get("nodes", [])
		for node_variant in nodes:
			if node_variant is Dictionary and int((node_variant as Dictionary).get("floor", 0)) >= 10:
				(node_variant as Dictionary)["route_locked"] = false
		var hints: Array = phase.get("locked_phase_hints", [])
		for hint_variant in hints:
			if hint_variant is Dictionary:
				(hint_variant as Dictionary)["locked"] = false
		phase["nodes"] = nodes
		phase["locked_phase_hints"] = hints
		_graph_phases[phase_index] = phase
	_activate_graph_phase(_active_graph_phase_index, false)
	_sync_run_state_phases()

func _enter_true_route_transition() -> void:
	var source_id := _find_floor_node_id(9, false)
	if not _activate_graph_phase(1):
		return
	var target_id := _find_floor_node_id(10, true)
	if not source_id.is_empty():
		_route_source_node_id = source_id
		_current_node_id = source_id
	if not target_id.is_empty():
		_route_target_ids.assign([target_id])
		_selected_target_id = target_id
		_route_history.append({"from": _route_source_node_id, "to": target_id})
		_floor_reveal_state.begin_if_needed(
			int(_get_node(target_id).get("segment_floor", _get_node(target_id).get("floor", 0))),
			_run_state.get_revealed_floor()
		)
	_phase = PHASE_MAP_TRANSITION
	_map_transition_progress = 0.0
	_transition_fade_state.begin_map_transition()
	_selector_launched = false
	_selector_velocity = Vector2.ZERO

extends "res://scripts/tower_ascent/tower_ascent_flow_ending_progress.gd"

const TowerAscentSnapshotRestoreRollback := preload("res://scripts/tower_ascent/tower_ascent_snapshot_restore_rollback.gd")
const CombatCheckpoint := preload("res://scripts/tower_ascent/tower_combat_checkpoint.gd")
const CombatGate := preload("res://scripts/tower_ascent/tower_combat_checkpoint_gate.gd")
const EquippedSkillSnapshot := preload("res://scripts/tower_ascent/tower_ascent_equipped_skill_snapshot.gd")

var _resume_activation: Dictionary = {}
var _resume_prepare_failure := ""
var combat_checkpoint_gate: RefCounted = CombatGate.new()


func _reset_runtime_state(preserve_static_assets: bool = false) -> void:
	_resume_prepare_failure = ""
	_resume_activation.clear()
	combat_checkpoint_gate.detach_scene()
	combat_checkpoint_gate = CombatGate.new()
	super._reset_runtime_state(preserve_static_assets)


func is_combat_save_failure_active() -> bool:
	return combat_checkpoint_gate.wait_state == "failed"


func prewarm_resume_render_step(owner: Object, registry: Object) -> bool:
	# Same catalogs, ritual owner and graph render caches as new-run entry. Only
	# graph generation/publication is omitted: prepare_resume_snapshot installed it.
	if _resume_activation.is_empty(): return false
	# Shared entry steps remain on the derived runtime facade.
	if not bool(call("prewarm_entry_map_assets_step")): return false
	if not bool(call("prewarm_new_run_map_render_step", owner, registry)): return false
	if not bool(get_tower_node_bgm_debug_state().get("prepared", false)):
		var bgm: Dictionary = _prepare_tower_node_bgm(registry)
		if not bool(bgm.get("accepted", false)):
			_resume_prepare_failure = "resume_bgm_unavailable"
			return true
	prewarm_rpg_dialogue_chrome_assets()
	prewarm_guardian_spring_presentation_assets(owner)
	prewarm_scripted_event_currency_fx(owner)
	if str(get_event_combat_state().get("status", "")) == "victory_pending":
		var loot: Object = registry.get_instance("victory_loot_phase_state") if registry != null else null
		if loot == null or not loot.prepare_restored_event_victory(owner, registry):
			_resume_prepare_failure = "resume_victory_cards_unavailable"
			return true
	return true


func get_resume_prepare_failure() -> String:
	return _resume_prepare_failure


func prepare_resume_snapshot(snapshot: Dictionary, owner: Object, registry: Object) -> bool:
	if not _resume_activation.is_empty(): return false
	return bool(_run_save_trigger.without_requests(Callable(self, "_restore_snapshot_without_save").bind(
		snapshot, Callable(), owner, registry, Callable(), true
	)))


func cancel_prepared_resume() -> void:
	if _resume_activation.is_empty(): return
	var pending := _resume_activation.duplicate()
	_resume_activation.clear()
	var registry: Object = pending.registry
	if registry != null and registry.has_method("get_cached_instance"):
		var loot: Object = registry.get_cached_instance("victory_loot_phase_state")
		if loot != null:
			loot.reset(pending.owner)
	_reject_snapshot_restore(pending.rollback, pending.owner, pending.registry)


func activate_prepared_resume(
	finish_callback: Callable, gauntlet_callback: Callable,
	event_victory_dispatch: Callable
) -> bool:
	if _resume_activation.is_empty(): return false
	var pending := _resume_activation.duplicate()
	# Consume before calling any phase callback: event combat can synchronously
	# start a transition and re-enter the match-flow driver.
	_resume_activation.clear()
	_finish_callback = finish_callback
	_gauntlet_transition_callback = gauntlet_callback
	return bool(_run_save_trigger.without_requests(Callable(self, "_activate_restored_snapshot").bind(
		pending.snapshot, bool(pending.retired_event_modal), pending.rollback,
		pending.owner, pending.registry, finish_callback, event_victory_dispatch
	)))

func restore_snapshot(
	snapshot: Dictionary,
	finish_callback: Callable = Callable(),
	owner: Object = null,
	registry: Object = null,
	gauntlet_transition_callback: Callable = Callable()
) -> bool:
	# Reused production transitions during restore are not new player commits.
	return bool(_run_save_trigger.without_requests(Callable(self, "_restore_snapshot_without_save").bind(
		snapshot, finish_callback, owner, registry, gauntlet_transition_callback
	)))


func _restore_snapshot_without_save(
	snapshot: Dictionary,
	finish_callback: Callable,
	owner: Object,
	registry: Object,
	gauntlet_transition_callback: Callable,
	defer_activation: bool = false
) -> bool:
	var combat: Dictionary = {}
	if snapshot.has("combat_checkpoint"):
		if not CombatCheckpoint.validate(snapshot).is_empty(): return false
		combat = snapshot.combat_checkpoint.duplicate(true)
		snapshot = combat.live_snapshot.duplicate(true)
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return false
	if (
		TowerAscentRunState.snapshot_restore_policy(snapshot)
		!= TowerAscentRunState.SNAPSHOT_POLICY_CURRENT
	):
		return false
	if not bool(snapshot.get("stable_boundary", false)) and combat.is_empty():
		return false
	if not snapshot.has("phase") or typeof(snapshot["phase"]) != TYPE_INT:
		return false
	var snapshot_phase: int = snapshot["phase"]
	if snapshot_phase not in [
		PHASE_NODE_MODAL, PHASE_MAP_TRANSITION, PHASE_FAKE_ENDING_TEASER,
		PHASE_ENDING_CHOICE, PHASE_GAUNTLET_TRANSITION,
		PHASE_COMBAT, # Its unresolved-event condition is checked after event restore.
	]:
		return false
	if str(snapshot.get("map_graph_storage", "")) != MAP_GRAPH_STORAGE_FULL:
		return false
	# v20 changes roster identities only. Keep the v19 full graph and its selected
	# bosses; the existing identity repair below migrates retired shell gates.
	if str(snapshot.get("map_generator_version", "")) not in [
		MAP_GENERATOR_VERSION,
		"tower_map_v19_question_event_pool",
	]:
		return false
	if not snapshot.has("map_seed"):
		return false
	_reset_runtime_state()
	if not combat.is_empty(): combat_checkpoint_gate.prepare_restore(combat)
	if not _run_state.restore_snapshot(snapshot):
		return false
	var phases: Array[Dictionary] = _run_state.get_phases()
	if phases.size() != 2:
		return false
	_graph_phases.assign(phases.duplicate(true))
	if not _repair_restored_boss_node_identities(int(snapshot.get("map_seed", 0))):
		_reset_runtime_state()
		return false
	_active_graph_phase_index = _run_state.get_active_phase_index()
	if _active_graph_phase_index < 0 or _active_graph_phase_index >= phases.size():
		return false
	var graph: Dictionary = _graph_phases[_active_graph_phase_index]
	var nodes_variant: Variant = graph.get("nodes", [])
	var edges_variant: Variant = graph.get("edges", [])
	if not (nodes_variant is Array) or (nodes_variant as Array).size() < 4:
		return false
	if not (edges_variant is Array) or (edges_variant as Array).size() < 3:
		return false
	_map_seed = int(snapshot.get("map_seed", 0))
	_map_seed_available = true
	if not _question_node_pool.restore_state(
		snapshot.get("question_node_pool_state", {}),
		_map_seed
	):
		_reset_runtime_state()
		return false
	_header_subtitle = "생성 지도 검증판"
	_graph_nodes.assign((nodes_variant as Array).duplicate(true))
	_graph_edges.assign((edges_variant as Array).duplicate(true))
	_rebuild_graph_indices()
	_map_render_revision += 1
	_current_node_id = str(snapshot.get("current_node_id", ""))
	var restored_current_node := _get_node(_current_node_id)
	# A restore reveals existing progress; it is not a floor-arrival reward.
	_run_state.ember_gameplay_floor = maxi(_run_state.ember_gameplay_floor, TowerAscentTuning.ember_floor(restored_current_node))
	_run_state.reveal_floor(int(restored_current_node.get(
		"segment_floor",
		restored_current_node.get("floor", 0)
	)))
	_completed_nodes.assign(_dictionary_array(snapshot.get("completed_nodes", [])))
	for entry in _completed_nodes:
		_resolution_ids[str(entry.get("node_resolution_id", ""))] = true
	_pending_rewards.assign(_dictionary_array(snapshot.get("pending_rewards", [])))
	_generated_shop_inventory.assign(_dictionary_array(snapshot.get("generated_shop_inventory", [])))
	_purchase_history.assign(_dictionary_array(snapshot.get("purchase_history", [])))
	for purchase in _purchase_history:
		var purchase_resolution_id := str(purchase.get("node_resolution_id", ""))
		if not purchase_resolution_id.is_empty():
			_resolution_ids[purchase_resolution_id] = true
	_generated_training_offers.assign(_dictionary_array(snapshot.get("generated_training_offers", [])))
	_training_history.assign(_dictionary_array(snapshot.get("training_history", [])))
	for training_record in _training_history:
		var training_resolution_id := str(training_record.get("node_resolution_id", ""))
		if not training_resolution_id.is_empty():
			_resolution_ids[training_resolution_id] = true
	_reward_pick_history.assign(_dictionary_array(snapshot.get("reward_pick_history", [])))
	_add_history_resolution_ids(_reward_pick_history)
	_victory_margin_reward_history.assign(_dictionary_array(
		snapshot.get("victory_margin_reward_history", [])
	))
	_add_history_resolution_ids(_victory_margin_reward_history)
	_triumph_kindle_history.assign(_dictionary_array(snapshot.get("triumph_kindle_history", [])))
	_add_history_resolution_ids(_triumph_kindle_history)
	_fallen_monk_node.restore_state(
		snapshot.get("generated_fallen_monk_offers", []),
		snapshot.get("fallen_monk_history", []),
		snapshot.get("fallen_monk_runtime_snapshot", {}),
		snapshot.get("fallen_monk_skill_config_snapshot", {})
	)
	for monk_record in _fallen_monk_node.get_history():
		var monk_resolution_id := str(monk_record.get("node_resolution_id", ""))
		if not monk_resolution_id.is_empty():
			_resolution_ids[monk_resolution_id] = true
	var rollback := TowerAscentSnapshotRestoreRollback.new()
	if not rollback.capture(owner, registry, snapshot):
		_reset_runtime_state()
		return false
	_build_state = _dictionary_copy(snapshot.get("build_state", {}))
	# The general run image supersedes the monk's older committed build. Keep
	# its offer/history data for the node, but never install both skill images.
	if _build_state.has(EquippedSkillSnapshot.KEY):
		if not EquippedSkillSnapshot.validate(_build_state[EquippedSkillSnapshot.KEY], owner, registry):
			return _reject_snapshot_restore(rollback, owner, registry)
		if not _fallen_monk_node.get_history().is_empty() and _dictionary_copy(_build_state.get("runtime_perk_snapshot", {})).is_empty():
			return _reject_snapshot_restore(rollback, owner, registry)
	elif not _fallen_monk_node.restore_runtime(owner, registry):
		return _reject_snapshot_restore(rollback, owner, registry)
	_claimed_decoration_ids.assign(_string_array(snapshot.get("claimed_decoration_ids", [])))
	if not _run_stats.restore_state(snapshot.get("run_stats", {})):
		return _reject_snapshot_restore(rollback, owner, registry)
	_add_history_resolution_ids(_dictionary_array(_build_state.get("shop_sale_history", [])))
	_guardian_state = _dictionary_copy(snapshot.get("guardian_state", {}))
	_guardian_spring_node.restore_state(_guardian_state)
	for guardian_record in _guardian_spring_node.get_history():
		var guardian_resolution_id := str(guardian_record.get("node_resolution_id", ""))
		if not guardian_resolution_id.is_empty():
			_resolution_ids[guardian_resolution_id] = true
	if not _guardian_spring_node.restore_runtime(owner, registry):
		return _reject_snapshot_restore(rollback, owner, registry)
	_rest_node.restore_state(snapshot.get(
		"rest_state",
		snapshot.get("rest_history", [])
	))
	for rest_record in _rest_node.get_history():
		var rest_resolution_id := str(rest_record.get("node_resolution_id", ""))
		if not rest_resolution_id.is_empty():
			_resolution_ids[rest_resolution_id] = true
	_taiji_elder_node.reset()
	if snapshot.has("taiji_elder_state"):
		var taiji_restore: Dictionary = _taiji_elder_node.restore_save_snapshot(
			snapshot.get("taiji_elder_state", {})
		)
		if not bool(taiji_restore.get("accepted", false)):
			return _reject_snapshot_restore(rollback, owner, registry)
	_add_history_resolution_ids(_taiji_elder_node.get_history())
	_scripted_event_node.reset()
	if snapshot.has("scripted_event_state"):
		if not _scripted_event_node.restore_state(
			snapshot.get("scripted_event_state", {}),
			snapshot.get("scripted_event_history", [])
		):
			return _reject_snapshot_restore(rollback, owner, registry)
	_add_history_resolution_ids(_scripted_event_node.get_history())
	if not _ending_state.restore_state(snapshot.get("ending_state", {})):
		return _reject_snapshot_restore(rollback, owner, registry)
	if snapshot_phase == PHASE_RUN_SETTLEMENT:
		_run_stats_closed = true
		var settlement_snapshot: Variant = snapshot.get("settlement_state", {})
		if not _settlement_state.restore_state(settlement_snapshot):
			return _reject_snapshot_restore(rollback, owner, registry)
	var gauntlet_snapshot: Variant = snapshot.get("gauntlet_state", {})
	if gauntlet_snapshot is Dictionary and not (gauntlet_snapshot as Dictionary).is_empty():
		var gauntlet_has_identity := not str(
			(gauntlet_snapshot as Dictionary).get("node_resolution_id", "")
		).is_empty()
		if gauntlet_has_identity and not _gauntlet_state.restore_state(gauntlet_snapshot):
			return _reject_snapshot_restore(rollback, owner, registry)
	_codex_discoveries.assign(_dictionary_array(snapshot.get("codex_discoveries", [])))
	_run_defeat_count = maxi(0, int(snapshot.get("run_defeat_count", 0)))
	_defeat_event_ids.assign(_string_array(snapshot.get("defeat_event_ids", [])))
	if _run_defeat_count != _defeat_event_ids.size():
		return _reject_snapshot_restore(rollback, owner, registry)
	_gameplay_rng_state = _dictionary_copy(snapshot.get("gameplay_rng_state", {}))
	_training_timing_roll_count = maxi(0, int(snapshot.get(
		"training_timing_roll_count",
		0
	)))
	_route_history.assign(_dictionary_array(snapshot.get("route_history", [])))
	_route_source_node_id = str(snapshot.get("route_source_node_id", ""))
	_route_target_ids.assign(_string_array(snapshot.get("route_target_ids", [])))
	if _route_source_node_id.is_empty() or not _snapshot_route_target_count_valid(snapshot_phase, _route_target_ids.size()):
		return _reject_snapshot_restore(rollback, owner, registry)
	_refresh_route_target_cache()
	_selected_target_id = str(snapshot.get("selected_target_id", ""))
	_node_modal_kind = _normalize_node_modal_kind(str(snapshot.get(
		"node_modal_kind",
		"guardian_spring"
	)))
	if snapshot_phase == PHASE_COMBAT and combat.is_empty() and not _scripted_event_node.has_unresolved_combat(_current_node_id):
		return _reject_snapshot_restore(rollback, owner, registry)
	_phase = snapshot_phase
	# A removed descriptor may have been the saved active modal. Its visit and
	# history were discarded above; resume the same graph node without a reward.
	var retired_event_modal: bool = (
		_phase == PHASE_NODE_MODAL
		and _node_modal_kind == "scripted_event"
		and _scripted_event_node.get_modal_snapshot(_current_node_id).is_empty()
	)
	_retained_noncombat_background_kind = _normalize_retained_noncombat_background_kind(
		str(snapshot.get("retained_noncombat_background_kind", ""))
	)
	if _phase == PHASE_MAP_TRANSITION:
		var reveal_target_node := _get_node(_selected_target_id)
		_floor_reveal_state.begin_if_needed(
			int(reveal_target_node.get(
				"segment_floor",
				reveal_target_node.get("floor", 0)
			)),
			_run_state.get_revealed_floor()
		)
		var selected_node := _get_node(_selected_target_id)
		var selected_kind := str(selected_node.get("kind", ""))
		if selected_kind in TowerAscentMapGenerator.NONCOMBAT_NODE_KINDS:
			if _retained_noncombat_background_kind.is_empty():
				var current_node := _get_node(_current_node_id)
				_retain_noncombat_node_background(
					_resolve_background_kind_for_graph_node(current_node)
				)
			_prewarm_noncombat_node_background(
				_resolve_background_kind_for_graph_node(selected_node)
			)
		else:
			_clear_retained_noncombat_node_background()
	elif _phase == PHASE_NODE_MODAL and not retired_event_modal:
		var current_node := _get_node(_current_node_id)
		var current_kind := str(current_node.get("kind", ""))
		if current_kind in TowerAscentMapGenerator.NONCOMBAT_NODE_KINDS:
			var background_kind := _resolve_background_kind_for_graph_node(current_node)
			_retain_noncombat_node_background(background_kind)
			_prewarm_noncombat_node_background(background_kind)
	else:
		_clear_retained_noncombat_node_background()
	_selector_position = snapshot.get("selector_position", SELECTOR_ORIGIN)
	_selector_velocity = snapshot.get("selector_velocity", Vector2.ZERO)
	_selector_launched = bool(snapshot.get("selector_launched", false))
	_aim_target_x = clampf(float(snapshot.get("aim_target_x", 220.0)), SELECTOR_LEFT_WALL, SELECTOR_RIGHT_WALL)
	_map_transition_progress = clampf(float(snapshot.get("map_transition_progress", 0.0)), 0.0, 1.0)
	if _phase == PHASE_MAP_TRANSITION:
		_transition_fade_state.begin_map_transition()
		_transition_fade_state.set_floor_charge_callbacks(Callable(self, "_prepare_floor_ember_charge"), Callable(self, "_grant_floor_ember_charge"))
		_transition_fade_state.set_map_transition_progress_for_qa(_map_transition_progress)
	_refresh_floor_ember_preview()
	_finish_callback = finish_callback
	_gauntlet_transition_callback = gauntlet_transition_callback
	if not _restore_runtime_perk_build_state(owner, registry):
		return _reject_snapshot_restore(rollback, owner, registry)
	if not _restore_active_item_build_state(owner, registry):
		return _reject_snapshot_restore(rollback, owner, registry)
	# Perk/item synchronization may change slot budgets and weapon projection.
	# Install the already-consumed choices last, without replaying unlocks.
	if _build_state.has(EquippedSkillSnapshot.KEY) and not EquippedSkillSnapshot.restore(_build_state[EquippedSkillSnapshot.KEY], owner, registry):
		return _reject_snapshot_restore(rollback, owner, registry)
	if defer_activation:
		_prepared = _phase == PHASE_COMBAT and str(get_event_combat_state().get("status", "")) == "victory_pending"
		_prepared_resolution_id = str(get_event_combat_state().get("node_resolution_id", "")) if _prepared else ""
		_active_owner = owner
		_active_registry = registry
		_active = false
		_resume_activation = {"snapshot": snapshot.duplicate(true), "retired_event_modal": retired_event_modal,
			"rollback": rollback, "owner": owner, "registry": registry}
		return true
	return _activate_restored_snapshot(snapshot, retired_event_modal, rollback, owner, registry, finish_callback)


func _activate_restored_snapshot(
	snapshot: Dictionary, retired_event_modal: bool,
	rollback: TowerAscentSnapshotRestoreRollback, owner: Object, registry: Object,
	finish_callback: Callable, event_victory_dispatch: Callable = Callable()
) -> bool:
	if _phase == PHASE_COMBAT:
		if combat_checkpoint_gate.has_restore():
			if not finish_callback.is_valid(): return _reject_snapshot_restore(rollback, owner, registry)
			_active_owner = owner
			_active_registry = registry
			_active = false
			_finish_vertical_slice(combat_checkpoint_gate.encounter)
			return true
		_active = false
		_prepared = str(get_event_combat_state().get("status", "")) == "victory_pending"
		_prepared_resolution_id = str(get_event_combat_state().get("node_resolution_id", "")) if _prepared else ""
		if _prepared:
			if event_victory_dispatch.is_valid():
				var entered: Dictionary = _modal_lifecycle.enter(owner, registry)
				if not bool(entered.get("accepted", false)):
					return _reject_snapshot_restore(rollback, owner, registry)
				_active_owner = owner
				_active_registry = registry
				_start_tower_node_bgm(registry)
				return _finish_snapshot_restore(bool(event_victory_dispatch.call()), rollback, owner, registry)
			return _finish_snapshot_restore(_begin_event_combat_victory(owner, finish_callback, {"registry": registry}), rollback, owner, registry)
		if str(get_event_combat_state().get("status", "")) == "defeat_pending" and owner != null:
			# The route callback resumes the saved encounter. Its empty encounter
			# branch retains the existing run-exit handling if no gems remain.
			return _finish_snapshot_restore(resolve_defeat(registry, owner, Callable(self, "_restart_restored_event_combat").bind(finish_callback), Callable(self, "_exit_restored_event_combat").bind(finish_callback), true), rollback, owner, registry)
		# Snapshots contain encounter progress, not live ball/score physics. A
		# supplied production route callback reloads the same encounter on resume.
		if str(get_event_combat_state().get("status", "")) == "in_combat" and finish_callback.is_valid():
			var encounter := get_event_combat_encounter()
			if encounter.is_empty():
				return _reject_snapshot_restore(rollback, owner, registry)
			_finish_vertical_slice(encounter)
		return true
	var lifecycle_result: Dictionary = _modal_lifecycle.enter(owner, registry)
	if not bool(lifecycle_result.get("accepted", false)):
		return _reject_snapshot_restore(rollback, owner, registry)
	_active_owner = owner
	_active_registry = registry
	begin_node_modal_render_module_prewarm(_active_registry)
	_guardian_spring_node.sync_owner_projection(owner, _run_state, _active_registry)
	# restore_snapshot bypasses the normal stage-entry prepare path. Rewarm the
	# shared imported bundle before a restored or later NPC modal can draw.
	prewarm_rpg_dialogue_chrome_assets()
	prewarm_guardian_spring_presentation_assets(owner)
	prewarm_scripted_event_currency_fx(owner)
	_active = true
	_prepared = false
	_prepared_resolution_id = ""
	if retired_event_modal:
		_clear_retained_noncombat_node_background()
		return _finish_snapshot_restore(_enter_route_aim(true), rollback, owner, registry)
	if _phase == PHASE_NODE_MODAL:
		_open_node_modal()
		if _node_modal_kind == "rest":
			_node_modal_state.restore_campfire_presentation_state(
				snapshot.get("campfire_presentation_state", {})
			)
		elif (
			_node_modal_kind == "taiji_elder"
			and snapshot.has("taiji_elder_presentation_state")
		):
			if not _node_modal_state.restore_taiji_elder_presentation_state(
				snapshot.get("taiji_elder_presentation_state", {})
			):
				return _reject_snapshot_restore(rollback, owner, registry)
		elif (
			_node_modal_kind == "scripted_event"
			and snapshot.has("scripted_event_presentation_state")
		):
			if not _node_modal_state.restore_scripted_event_presentation_state(
				snapshot.get("scripted_event_presentation_state", {})
			):
				return _reject_snapshot_restore(rollback, owner, registry)
		elif _node_modal_kind == "guardian_spring":
			_rearm_guardian_spring_auto_route_after_restore()
	else:
		_node_modal_state.close()
	if _phase == PHASE_FAKE_ENDING_TEASER and not _ending_state.is_teaser_pending():
		return _reject_snapshot_restore(rollback, owner, registry)
	if (
		_phase == PHASE_ENDING_CHOICE
		and not bool(_ending_state.export_state().get("choice_required", false))
	):
		return _reject_snapshot_restore(rollback, owner, registry)
	if _phase == PHASE_RUN_SETTLEMENT and not _settlement_state.is_active():
		return _reject_snapshot_restore(rollback, owner, registry)
	if _phase == PHASE_GAUNTLET_TRANSITION and not _gauntlet_state.is_transition_pending():
		return _reject_snapshot_restore(rollback, owner, registry)
	if _phase == PHASE_MAP_TRANSITION and _selected_target_id == _current_node_id:
		# The initial saved-map boundary points at its own authored source node.
		# Restore its fullscreen map explicitly; no schema/stable-boundary change
		# and no replacement graph or start-card token is needed.
		if not bool(call("open_map_overlay", owner, registry)):
			return _reject_snapshot_restore(rollback, owner, registry)
		_new_run_map_intro_active = true
		_floor_reveal_state.begin_if_needed(maxi(1, int(_get_node(_current_node_id).get("floor", 1))), 0)
	_start_tower_node_bgm(registry)
	if _phase == PHASE_RUN_SETTLEMENT:
		_renderer.prepare_settlement(get_settlement_view_model(), true, get_node_modal_render_context().get("icon_renderer"))
	return true


func _snapshot_route_target_count_valid(phase: int, count: int) -> bool:
	match phase:
		PHASE_NODE_MODAL, PHASE_MAP_TRANSITION, PHASE_COMBAT, PHASE_GAUNTLET_TRANSITION:
			return count in [1, 2]
		PHASE_FAKE_ENDING_TEASER, PHASE_ENDING_CHOICE, PHASE_RUN_SETTLEMENT:
			# Actual floor-nine terminal exports have no outgoing route. Earlier
			# defeat/ending entry points may retain one or two route candidates.
			return count in [0, 1, 2]
	return false


func _reject_snapshot_restore(rollback: TowerAscentSnapshotRestoreRollback, owner: Object, registry: Object) -> bool:
	# Close modal/FX/audio ownership before reinstalling the pre-restore build.
	_reset_runtime_state()
	if not rollback.restore(owner, registry):
		push_error("[TowerAscent] snapshot rollback failed; live runtime restoration incomplete")
	return false


func _finish_snapshot_restore(accepted: bool, rollback: TowerAscentSnapshotRestoreRollback, owner: Object, registry: Object) -> bool:
	_floor_ember_charge.clear()
	if accepted:
		_refresh_floor_ember_preview()
	return true if accepted else _reject_snapshot_restore(rollback, owner, registry)


func _repair_restored_boss_node_identities(map_seed: int) -> bool:
	var boss_registry := TowerAscentBossRegistry.new()
	for phase_index in range(_graph_phases.size()):
		var phase := _graph_phases[phase_index].duplicate(true)
		var nodes_variant: Variant = phase.get("nodes", [])
		if not (nodes_variant is Array):
			return false
		var nodes := nodes_variant as Array
		for node_index in range(nodes.size()):
			if not (nodes[node_index] is Dictionary):
				continue
			var node := nodes[node_index] as Dictionary
			if (
				str(node.get("kind", "")) not in TowerAscentBossRegistry.COMBAT_NODE_KINDS
				or (
					str(node.get("content_state", "")) == TowerAscentBossRegistry.CONTENT_REGISTRY_ONLY
					and not bool(node.get("gatekeeper", false))
				)
				or (not node.has("boss_slot_id") and not bool(node.get("gatekeeper", false)))
				or node.has("boss_sequence_slot_ids")
			):
				continue
			var repair := boss_registry.repair_boss_node_identity(node)
			if not bool(repair.get("valid", false)):
				if bool(node.get("gatekeeper", false)):
					var reseed := boss_registry.reseed_gatekeeper_boss_node_identity(
						node,
						map_seed
					)
					if bool(reseed.get("valid", false)):
						nodes[node_index] = reseed.get("node", node)
						push_warning(
							"[TowerAscent] snapshot gatekeeper identity reseeded node=%s slot=%s"
							% [
								str(node.get("id", "")),
								str((nodes[node_index] as Dictionary).get("boss_slot_id", "")),
							]
						)
						continue
					var npc_gate := _convert_unresolved_snapshot_gatekeeper_to_npc(node)
					nodes[node_index] = npc_gate
					push_warning(
						"[TowerAscent] snapshot gatekeeper converted to NPC node=%s floor=%d"
						% [
							str(node.get("id", "")),
							int(node.get("segment_floor", node.get("floor", 0))),
						]
					)
					continue
				var downgraded := _downgrade_unresolved_snapshot_boss_node(node)
				nodes[node_index] = downgraded
				push_warning(
					"[TowerAscent] snapshot boss identity downgraded node=%s slot=%s"
					% [
						str(node.get("id", "")),
						str(node.get("boss_slot_id", "")),
					]
				)
				continue
			if bool(repair.get("changed", false)):
				push_warning(
					"[TowerAscent] snapshot boss identity repaired node=%s slot=%s"
					% [
						str(node.get("id", "")),
						str(node.get("boss_slot_id", "")),
					]
				)
				nodes[node_index] = repair.get("node", node)
		phase["nodes"] = nodes
		_graph_phases[phase_index] = phase
	return _run_state.set_phases(_graph_phases)


func _downgrade_unresolved_snapshot_boss_node(node: Dictionary) -> Dictionary:
	var downgraded := node.duplicate(true)
	downgraded["content_state"] = TowerAscentBossRegistry.CONTENT_REGISTRY_ONLY
	downgraded["boss_assignment_state"] = "snapshot_identity_unresolved"
	downgraded["route_disabled"] = true
	downgraded.erase("skipped")
	downgraded.erase("standin")
	downgraded.erase("boss_encounter_key")
	downgraded.erase("map_icon_boss_id")
	return downgraded


func _convert_unresolved_snapshot_gatekeeper_to_npc(node: Dictionary) -> Dictionary:
	var converted := node.duplicate(true)
	for metadata_key in [
		"boss_slot_id",
		"boss_pool_slot_ids",
		"boss_port_status",
		"boss_encounter_key",
		"standin",
		"standin_duplicate_gate",
		"encounter_locked",
		"map_icon_boss_id",
		"route_disabled",
		"skipped",
	]:
		converted.erase(metadata_key)
	converted["kind"] = "rest"
	converted["label"] = "모닥불"
	converted["content_state"] = TowerAscentBossRegistry.CONTENT_GENERATED
	converted["boss_assignment_state"] = "snapshot_gatekeeper_npc_fallback"
	return converted

func export_snapshot(sync_phases: bool = true, combat_graph: Dictionary = {}) -> Dictionary:
	# Combat capture supplies its budgeted graph image and revalidates the
	# scoreboard boundary and graph revision before each subsequent stage.
	# Active items remain owner-owned during the run. Refresh their versioned
	# Tower projection on every export so a later stable save cannot replay the
	# older campfire transaction image over unrelated inventory changes.
	_capture_active_item_build_state()
	_capture_runtime_perk_build_state()
	var equipped := EquippedSkillSnapshot.capture(_active_owner, _active_registry)
	if not equipped.is_empty(): _build_state[EquippedSkillSnapshot.KEY] = equipped
	if sync_phases: _sync_run_state_phases()
	_guardian_state = _guardian_spring_node.export_state()
	var snapshot: Dictionary = _run_state.export_snapshot_fields(combat_graph)
	# guest_guardian is run-owned and travels through both snapshot paths above.
	snapshot.merge({
		"map_generator_version": MAP_GENERATOR_VERSION,
		"map_graph_storage": MAP_GRAPH_STORAGE_FULL,
		"map_seed": _map_seed,
		"current_node_id": _current_node_id,
		"completed_nodes": _completed_nodes.duplicate(true),
		"pending_rewards": _pending_rewards.duplicate(true),
		"generated_shop_inventory": _generated_shop_inventory.duplicate(true),
		"purchase_history": _purchase_history.duplicate(true),
		"generated_training_offers": _generated_training_offers.duplicate(true),
		"training_history": _training_history.duplicate(true),
		"reward_pick_history": _reward_pick_history.duplicate(true),
		"victory_margin_reward_history": _victory_margin_reward_history.duplicate(true),
		"triumph_kindle_history": _triumph_kindle_history.duplicate(true),
		"generated_fallen_monk_offers": _fallen_monk_node.get_generated_offers(),
		"fallen_monk_history": _fallen_monk_node.get_history(),
		"fallen_monk_runtime_snapshot": _fallen_monk_node.get_runtime_snapshot(),
		"fallen_monk_skill_config_snapshot": _fallen_monk_node.get_skill_config_snapshot(),
		"claimed_decoration_ids": _claimed_decoration_ids.duplicate(),
		"build_state": _build_state.duplicate(true),
		"run_stats": _run_stats.export_state(),
		"guardian_state": _guardian_state.duplicate(true),
		"rest_state": _rest_node.export_state(),
		"rest_history": _rest_node.get_history(),
		"question_node_pool_state": _question_node_pool.export_state(),
		"taiji_elder_state": _taiji_elder_node.build_save_snapshot(),
		"taiji_elder_history": _taiji_elder_node.get_history(),
		"scripted_event_state": _scripted_event_node.export_state(),
		"scripted_event_history": _scripted_event_node.get_history(),
		"campfire_presentation_state": (
			_node_modal_state.export_campfire_presentation_state()
			if _phase == PHASE_NODE_MODAL and _node_modal_kind == "rest"
			else {}
		),
		"taiji_elder_presentation_state": (
			_node_modal_state.export_taiji_elder_presentation_state()
			if _phase == PHASE_NODE_MODAL and _node_modal_kind == "taiji_elder"
			else {}
		),
		"scripted_event_presentation_state": (
			_node_modal_state.export_scripted_event_presentation_state()
			if _phase == PHASE_NODE_MODAL and _node_modal_kind == "scripted_event"
			else {}
		),
		"ending_state": _ending_state.export_state(),
		"settlement_state": _settlement_state.export_state(),
		"gauntlet_state": _gauntlet_state.export_state(),
		"codex_discoveries": _codex_discoveries.duplicate(true),
		"run_defeat_count": _run_defeat_count,
		"defeat_event_ids": _defeat_event_ids.duplicate(),
		"gameplay_rng_state": _gameplay_rng_state.duplicate(true),
		"training_timing_roll_count": _training_timing_roll_count,
		"route_history": _route_history.duplicate(true),
		"route_source_node_id": _route_source_node_id,
		"route_target_ids": _route_target_ids.duplicate(),
		"selected_target_id": _selected_target_id,
		"node_modal_kind": _node_modal_kind,
		"retained_noncombat_background_kind": _retained_noncombat_background_kind,
		"phase": _phase,
		"selector_position": _selector_position,
		"selector_velocity": _selector_velocity,
		"selector_launched": _selector_launched,
		"aim_target_x": _aim_target_x,
		"map_transition_progress": _map_transition_progress,
		"stable_boundary": (_phase == PHASE_COMBAT and _scripted_event_node.has_unresolved_combat(_current_node_id)) or _phase in [
			PHASE_NODE_MODAL,
			PHASE_MAP_TRANSITION,
			PHASE_FAKE_ENDING_TEASER,
			PHASE_ENDING_CHOICE,
			PHASE_GAUNTLET_TRANSITION,
		],
	}, true)
	if _floor_ember_charge.granted and _phase == PHASE_MAP_TRANSITION:
		snapshot["stable_boundary"] = false
	return snapshot

func export_persistable_snapshot() -> Dictionary:
	if _floor_ember_charge.granted and _phase == PHASE_MAP_TRANSITION:
		return {} # Mid-charge economy is intentionally not a restore boundary.
	var snapshot := export_snapshot()
	if not bool(snapshot.get("stable_boundary", false)) or not _pending_rewards.is_empty():
		return {}
	return snapshot

func export_pending_reward_journal() -> Dictionary:
	return {
		"run_id": _run_state.get_run_id(),
		"pending_rewards": _pending_rewards.duplicate(true),
	}

func recover_pending_reward_journal(journal: Dictionary) -> Dictionary:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return {"accepted": false, "reason": "feature_disabled"}
	if str(journal.get("run_id", "")) != _run_state.get_run_id():
		return {"accepted": false, "reason": "run_id_mismatch"}
	var pending_entries := _dictionary_array(journal.get("pending_rewards", []))
	var applied_count := 0
	var committed_count := 0
	var skipped_count := 0
	for pending in pending_entries:
		var validation: Dictionary = _resolution_transaction.validate_pending(
			pending,
			_run_state.get_run_id()
		)
		if not bool(validation.get("accepted", false)):
			return {"accepted": false, "reason": validation.get("reason", "invalid_pending")}
		var resolution_id := str(pending.get("node_resolution_id", ""))
		if _resolution_ids.has(resolution_id):
			skipped_count += 1
			continue
		var apply_result: Dictionary = _resolution_transaction.apply_once(
			pending,
			_run_state,
			_resolution_ids
		)
		if not bool(apply_result.get("accepted", false)):
			return {"accepted": false, "reason": apply_result.get("reason", "reward_apply_failed")}
		if bool(apply_result.get("applied", false)):
			applied_count += 1
		if _commit_node_resolution(
			str(pending.get("node_id", "")),
			str(pending.get("resolution_kind", "")),
			{"reward_source": pending.get("reward_source", ""), "reward_bundle": pending.get("reward_bundle", {})},
			resolution_id
		):
			committed_count += 1
		_resolution_transaction.mark_committed(resolution_id)
	return {
		"accepted": true,
		"applied_count": applied_count,
		"committed_count": committed_count,
		"skipped_count": skipped_count,
	}

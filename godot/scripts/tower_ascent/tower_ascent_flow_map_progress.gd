extends "res://scripts/tower_ascent/tower_ascent_flow_state.gd"

const PerkConversionValues := preload("res://scripts/characters/perk_conversion_values.gd")
const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

# 취금결(gold)·낙성결(muhon) 종류별 경로 흩뿌리기 개수 레인(+40/80/150%, +30/70/120%).
# 사용자 2026-09-22: 종전 "접촉 시 개당 지급량 보너스"(피드백20 db)를 삼라만상과 같은 "흩뿌려지는 개수 증가"로 변경.
# 레인 id 는 융합 기록·저장 호환 식별자라 `route_contact_*` 이름을 유지한다(의미만 개수).
const ROUTE_SCATTER_KIND_COUNT_LANES := {
	"gold": {
		"perk_id": "gold_digger",
		"lane_id": "route_contact_gold_bonus_pct",
	},
	"muhon": {
		"perk_id": "star_detector",
		"lane_id": "route_contact_muhon_bonus_pct",
	},
}

# 피드백28 D1: 절세무공 삼라만상 — 경로에 흩뿌려지는 픽업(무혼·금화·불씨) 개수 +300%(4배). 개당 양은 그대로.
const SAMRA_MANSANG_PERK_ID := "samra_mansang"
const SAMRA_MANSANG_LANE_ID := "route_scatter_count_bonus_pct"

# 오색 영기 구슬(무지개 자석 구체) 등장 확률 덮어쓰기. 테스트·QA 전용이며 음수면 튜닝 값을 쓴다.
var _route_magnet_orb_chance_override := -1.0
# 끌려온 보너스를 지급하는 동안만 Vector2(플레이어 자리), 평소엔 null(파열은 픽업 자리).
var _route_magnet_feedback_position: Variant = null
# 바람 부는 경로의 보너스 흔들림 덮어쓰기(테스트·QA 전용): -1 = 소유자 규칙, 0 = 끔, 1 = 켬.
var _route_wind_sway_override := -1

const REENTRY_PROGRESS_FIELDS: Array[String] = [
	"active_phase_index",
	"current_node_id",
	"completed_nodes",
	"generated_shop_inventory",
	"purchase_history",
	"generated_training_offers",
	"training_history",
	"generated_fallen_monk_offers",
	"fallen_monk_history",
	"fallen_monk_runtime_snapshot",
	"fallen_monk_skill_config_snapshot",
	"claimed_decoration_ids",
	"build_state",
	"guardian_state",
	"rest_state",
	"rest_history",
	"question_node_pool_state",
	"taiji_elder_state",
	"taiji_elder_history",
	"scripted_event_state",
	"scripted_event_history",
	"ending_state",
	"gauntlet_state",
	"codex_discoveries",
	"run_defeat_count",
	"defeat_event_ids",
	"gameplay_rng_state",
	"training_timing_roll_count",
	"route_history",
	"reward_pick_history",
	"victory_margin_reward_history",
	"triumph_kindle_history",
]

func prepare_vertical_slice_combat(owner: Object, context: Dictionary = {}) -> bool:
	var perf_registry: Object = context.get("registry", null)
	var perf_logger: Object = (
		perf_registry.get_instance("battle_perf_logger")
		if perf_registry != null and perf_registry.has_method("get_instance") else null
	)
	var prepare_start := _meta_prepare_begin(perf_logger)
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		_last_prepare_status = {"accepted": false, "reason": "feature_disabled"}
		push_warning("[TowerAscent] prepare rejected: feature_disabled")
		return false
	if _active:
		_last_prepare_status = {"accepted": false, "reason": "flow_active"}
		push_warning("[TowerAscent] prepare rejected: flow_active")
		return false
	if not _scripted_event_node.get_combat_state(_current_node_id).is_empty():
		var save_before: Dictionary = _scripted_event_node.get_combat_state(_current_node_id)
		var accepted := bool(call("_prepare_event_combat_victory", context))
		_request_run_autosave(_scripted_event_node.get_combat_state(_current_node_id) != save_before, {"accepted": accepted}, owner as Node)
		return accepted
	var reuse_existing_run: bool = bool(
		_run_state.has_started() and not context.has("run_id")
	)
	var map_seed_resolution := _resolve_prepare_map_seed(
		owner,
		context,
		reuse_existing_run
	)
	if not bool(map_seed_resolution.get("accepted", false)):
		_last_prepare_status = map_seed_resolution.duplicate(true)
		return false
	if _prepared:
		_last_prepare_status = map_seed_resolution.duplicate(true)
		return true
	var requested_map_seed := int(map_seed_resolution.get("map_seed", 0))
	# Boot prewarm starts the run-local economy before any map exists. That is
	# not a combat re-entry: trying to restore its empty current_node_id rejects
	# the first live victory while RefCounted fixtures (which skip boot prewarm)
	# remain green.
	var restore_existing_progress: bool = bool(
		reuse_existing_run
		and not _current_node_id.is_empty()
		and not _graph_nodes.is_empty()
	)
	var existing_run_id: String = str(_run_state.get_run_id())
	var existing_economy: Dictionary = _run_state.export_economy()
	var existing_run_stats: Dictionary = _run_stats.export_state() if reuse_existing_run else {}
	var existing_start_card: Dictionary = (
		_run_state.get_start_card_result()
		if reuse_existing_run
		else {}
	)
	var existing_progress := _capture_reentry_progress() if restore_existing_progress else {}
	var existing_combat_node_id := str(existing_progress.get("current_node_id", ""))
	_meta_prepare_end(perf_logger, "capture_reentry", prepare_start)
	prepare_start = _meta_prepare_begin(perf_logger)
	# Run-state reset still releases event FX/audio and all modal ownership.
	# Imported, immutable presentation resources survive combat re-entry.
	_reset_runtime_state(true)
	var run_id := str(context.get(
		"run_id",
		existing_run_id if reuse_existing_run else _new_run_id("vertical-slice-")
	))
	var economy_variant: Variant = context.get(
		"run_state",
		existing_economy if reuse_existing_run else {}
	)
	var economy: Dictionary = economy_variant if economy_variant is Dictionary else {}
	var run_progress_variant: Variant = existing_progress.get("run_progress", {})
	var progress: Dictionary = run_progress_variant if run_progress_variant is Dictionary else {}
	if reuse_existing_run:
		progress["start_card"] = existing_start_card.duplicate(true)
	if not _run_state.begin(run_id, economy, [], progress):
		_last_prepare_status = {"accepted": false, "reason": "run_state_begin_failed"}
		push_warning("[TowerAscent] prepare rejected: run_state_begin_failed")
		return false
	_run_stats.restore_state(existing_run_stats)
	var current_stage := int(context.get("current_stage", _get_owner_int(owner, "current_stage", 1)))
	_map_seed = requested_map_seed
	_map_seed_available = true
	_question_node_pool.begin_run(_map_seed)
	_node_modal_kind = _normalize_node_modal_kind(str(context.get(
		"node_modal_kind",
		"guardian_spring"
	)))
	_header_subtitle = "생성 지도 검증판"
	_meta_prepare_end(perf_logger, "reset_run", prepare_start)
	prepare_start = _meta_prepare_begin(perf_logger)
	if not _build_generated_graph(current_stage):
		_last_prepare_status = {"accepted": false, "reason": "generated_graph_invalid"}
		push_warning("[TowerAscent] prepare rejected: generated_graph_invalid")
		return false
	_meta_prepare_end(perf_logger, "graph", prepare_start)
	prepare_start = _meta_prepare_begin(perf_logger)
	if not restore_existing_progress and current_stage == 1 and owner != null:
		var opening_variant_value: Variant = owner.get("stage1_boss_variant")
		if opening_variant_value != null:
			var opening_identity_mismatch := _warn_boss_identity_mismatch(
				_get_node(_route_source_node_id),
				str(opening_variant_value)
			)
			if opening_identity_mismatch:
				_reset_runtime_state()
				_last_prepare_status = {
					"accepted": false,
					"reason": "opening_boss_identity_mismatch",
					"map_seed": requested_map_seed,
				}
				return false
	_prewarm_map_scroll_assets()
	_meta_prepare_end(perf_logger, "scroll_assets", prepare_start)
	prepare_start = _meta_prepare_begin(perf_logger)
	var node_bgm_prepare_result := _prepare_tower_node_bgm(
		context.get("registry", null)
	)
	_meta_prepare_end(perf_logger, "bgm", prepare_start)
	prepare_start = _meta_prepare_begin(perf_logger)
	# S5: the rich Spring scene is warmed at Tower stage entry, not on the first
	# guardian-spring node frame. Its catalog is all-or-nothing and the modal keeps
	# the existing card v1 path when any member is unavailable (GRT-004/GRT-042).
	prewarm_guardian_spring_presentation_assets(owner)
	_meta_prepare_end(perf_logger, "spring_assets", prepare_start)
	prepare_start = _meta_prepare_begin(perf_logger)
	# W1/W3: the approved campfire background, dormant hearth, three wisps, and
	# fixed-grid flame atlas are one atomic bundle. Warm the six imported
	# textures at Tower entry so arrival, click ignition, and the first loop frame
	# perform no lookup, decode, or atlas work (GRT-042).
	prewarm_campfire_presentation_assets()
	_meta_prepare_end(perf_logger, "campfire_assets", prepare_start)
	prepare_start = _meta_prepare_begin(perf_logger)
	# U1: the shared Taiji/campfire dialogue chrome is a complete three-texture
	# bundle. Resolve it at Tower entry so neither consumer performs file or
	# resource work on its first visible line (GRT-028/GRT-057).
	prewarm_rpg_dialogue_chrome_assets()
	_route_pickup_state.prewarm_candidates()
	_meta_prepare_end(perf_logger, "dialogue_pickup_assets", prepare_start)
	prepare_start = _meta_prepare_begin(perf_logger)
	if restore_existing_progress and not _restore_reentry_progress(existing_progress):
		_last_prepare_status = {"accepted": false, "reason": "reentry_progress_invalid"}
		push_warning("[TowerAscent] prepare rejected: reentry_progress_invalid")
		return false
	_current_node_id = (
		existing_combat_node_id
		if restore_existing_progress and not existing_combat_node_id.is_empty()
		else _route_source_node_id
	)
	_sync_run_state_phases()
	_meta_prepare_end(perf_logger, "restore_progress", prepare_start)
	_refresh_floor_ember_preview()
	if bool(context.get("new_run_map", false)):
		# The authored entry boss is still unresolved. Its first arrival needs
		# neither a route selection nor a fabricated victory transaction.
		_new_run_map_pending = true
		_last_prepare_status = {"accepted": true, "reason": "new_run_map_prepared", "map_seed": _map_seed}
		return true
	prepare_start = _meta_prepare_begin(perf_logger)
	_prepared_resolution_id = _make_resolution_id(_current_node_id, "combat_victory")
	var reward_bundle_variant: Variant = context.get("node_reward_bundle", {})
	var reward_bundle: Dictionary = reward_bundle_variant if reward_bundle_variant is Dictionary else {}
	var pending: Dictionary = _resolution_transaction.prepare(
		_run_state.get_run_id(),
		_current_node_id,
		"combat_victory",
		"victory_loot_phase",
		reward_bundle,
		_prepared_resolution_id
	)
	if pending.is_empty():
		_last_prepare_status = {"accepted": false, "reason": "resolution_prepare_failed"}
		push_warning("[TowerAscent] prepare rejected: resolution_prepare_failed")
		return false
	_pending_rewards.append(pending)
	_meta_prepare_end(perf_logger, "resolution", prepare_start)
	prepare_start = _meta_prepare_begin(perf_logger)
	prewarm_scripted_event_currency_fx(owner)
	_meta_prepare_end(perf_logger, "currency_fx", prepare_start)
	_prepared = true
	# Settlement precedes the reward modal; borrow its battle registry without
	# creating a flow -> registry -> flow RefCounted cycle.
	_prepared_battle_registry = weakref(perf_registry) if perf_registry != null else null
	_last_prepare_status = {
		"accepted": true,
		"reason": "prepared",
		"map_seed": _map_seed,
		"node_bgm": node_bgm_prepare_result,
	}
	return true


func _meta_prepare_begin(logger: Object) -> int:
	return int(logger.begin_sample()) if logger != null else 0


func _meta_prepare_end(logger: Object, label: String, started: int) -> void:
	if logger != null and started > 0:
		logger.finish_sample("tower.prepare." + label, started)


func _capture_reentry_progress() -> Dictionary:
	var all_progress := {
		"active_phase_index": _run_state.get_active_phase_index(),
		"current_node_id": _current_node_id,
		"completed_nodes": _completed_nodes,
		"generated_shop_inventory": _generated_shop_inventory,
		"purchase_history": _purchase_history,
		"generated_training_offers": _generated_training_offers,
		"training_history": _training_history,
		"generated_fallen_monk_offers": _fallen_monk_node.get_generated_offers(),
		"fallen_monk_history": _fallen_monk_node.get_history(),
		"fallen_monk_runtime_snapshot": _fallen_monk_node.get_runtime_snapshot(),
		"fallen_monk_skill_config_snapshot": _fallen_monk_node.get_skill_config_snapshot(),
		"claimed_decoration_ids": _claimed_decoration_ids,
		"build_state": _build_state,
		"guardian_state": _guardian_spring_node.export_state(),
		"rest_state": _rest_node.export_state(),
		"rest_history": _rest_node.get_history(),
		"question_node_pool_state": _question_node_pool.export_state(),
		"taiji_elder_state": _taiji_elder_node.build_save_snapshot(),
		"taiji_elder_history": _taiji_elder_node.get_history(),
		"scripted_event_state": _scripted_event_node.export_state(),
		"scripted_event_history": _scripted_event_node.get_history(),
		"ending_state": _ending_state.export_state(),
		"gauntlet_state": _gauntlet_state.export_state(),
		"codex_discoveries": _codex_discoveries,
		"run_defeat_count": _run_defeat_count,
		"defeat_event_ids": _defeat_event_ids,
		"gameplay_rng_state": _gameplay_rng_state,
		"training_timing_roll_count": _training_timing_roll_count,
		"route_history": _route_history,
		"reward_pick_history": _reward_pick_history,
		"victory_margin_reward_history": _victory_margin_reward_history,
		"triumph_kindle_history": _triumph_kindle_history,
	}
	var result := {
		"run_progress": {
			"active_phase_index": _run_state.get_active_phase_index(),
			"revealed_floor": _run_state.get_revealed_floor(),
			"skipped_boss_ids": _run_state.get_skipped_boss_ids(),
			"burned_vision_boss_ids": _run_state.get_burned_vision_boss_ids(),
			"start_card": _run_state.get_start_card_result(),
		},
	}
	for field_name in REENTRY_PROGRESS_FIELDS:
		if all_progress.has(field_name):
			result[field_name] = _copy_progress_value(all_progress[field_name])
	return result


func _restore_reentry_progress(progress: Dictionary) -> bool:
	var phase_index := int(progress.get("active_phase_index", 0))
	if phase_index != _active_graph_phase_index and not _activate_graph_phase(phase_index, false):
		return false
	_completed_nodes.assign(_dictionary_array(progress.get("completed_nodes", [])))
	_resolution_ids.clear()
	for entry in _completed_nodes:
		var resolution_id := str(entry.get("node_resolution_id", ""))
		if not resolution_id.is_empty():
			_resolution_ids[resolution_id] = true
		_mark_node_completed(str(entry.get("node_id", "")))
	_generated_shop_inventory.assign(_dictionary_array(progress.get("generated_shop_inventory", [])))
	_purchase_history.assign(_dictionary_array(progress.get("purchase_history", [])))
	_add_history_resolution_ids(_purchase_history)
	_generated_training_offers.assign(_dictionary_array(progress.get("generated_training_offers", [])))
	_training_history.assign(_dictionary_array(progress.get("training_history", [])))
	_add_history_resolution_ids(_training_history)
	_fallen_monk_node.restore_state(
		progress.get("generated_fallen_monk_offers", []),
		progress.get("fallen_monk_history", []),
		progress.get("fallen_monk_runtime_snapshot", {}),
		progress.get("fallen_monk_skill_config_snapshot", {})
	)
	_add_history_resolution_ids(_fallen_monk_node.get_history())
	_claimed_decoration_ids.assign(_string_array(progress.get("claimed_decoration_ids", [])))
	_build_state = _dictionary_copy(progress.get("build_state", {}))
	_add_history_resolution_ids(_dictionary_array(_build_state.get("shop_sale_history", [])))
	_guardian_state = _dictionary_copy(progress.get("guardian_state", {}))
	_guardian_spring_node.restore_state(_guardian_state)
	_add_history_resolution_ids(_guardian_spring_node.get_history())
	_rest_node.restore_state(progress.get(
		"rest_state",
		progress.get("rest_history", [])
	))
	_add_history_resolution_ids(_rest_node.get_history())
	if not _question_node_pool.restore_state(
		progress.get("question_node_pool_state", {}),
		_map_seed
	):
		return false
	_taiji_elder_node.reset()
	if progress.has("taiji_elder_state"):
		var taiji_restore: Dictionary = _taiji_elder_node.restore_save_snapshot(
			progress.get("taiji_elder_state", {})
		)
		if not bool(taiji_restore.get("accepted", false)):
			return false
	_add_history_resolution_ids(_taiji_elder_node.get_history())
	_scripted_event_node.reset()
	if progress.has("scripted_event_state"):
		if not _scripted_event_node.restore_state(
			progress.get("scripted_event_state", {}),
			progress.get("scripted_event_history", [])
		):
			return false
	_add_history_resolution_ids(_scripted_event_node.get_history())
	if not _ending_state.restore_state(progress.get("ending_state", {})):
		return false
	var gauntlet_value: Variant = progress.get("gauntlet_state", {})
	if (
		gauntlet_value is Dictionary
		and not str((gauntlet_value as Dictionary).get("node_resolution_id", "")).is_empty()
	):
		if not _gauntlet_state.restore_state(gauntlet_value):
			return false
	_codex_discoveries.assign(_dictionary_array(progress.get("codex_discoveries", [])))
	_run_defeat_count = maxi(0, int(progress.get("run_defeat_count", 0)))
	_defeat_event_ids.assign(_string_array(progress.get("defeat_event_ids", [])))
	_gameplay_rng_state = _dictionary_copy(progress.get("gameplay_rng_state", {}))
	_training_timing_roll_count = maxi(0, int(progress.get(
		"training_timing_roll_count",
		0
	)))
	_route_history.assign(_dictionary_array(progress.get("route_history", [])))
	_reward_pick_history.assign(_dictionary_array(progress.get("reward_pick_history", [])))
	_add_history_resolution_ids(_reward_pick_history)
	_victory_margin_reward_history.assign(_dictionary_array(
		progress.get("victory_margin_reward_history", [])
	))
	_add_history_resolution_ids(_victory_margin_reward_history)
	_triumph_kindle_history.assign(_dictionary_array(progress.get("triumph_kindle_history", [])))
	_add_history_resolution_ids(_triumph_kindle_history)
	_current_node_id = str(progress.get("current_node_id", _route_source_node_id))
	if _get_node(_current_node_id).is_empty():
		return false
	_route_source_node_id = _current_node_id
	_route_target_ids.assign(_outgoing_target_ids(_current_node_id))
	_refresh_route_target_cache()
	return true


func _mark_node_completed(node_id: String) -> void:
	var node := _get_node(node_id)
	if not node.is_empty():
		node["completed"] = true


func _add_history_resolution_ids(entries: Array) -> void:
	for entry_variant in entries:
		if not (entry_variant is Dictionary):
			continue
		var resolution_id := str((entry_variant as Dictionary).get("node_resolution_id", ""))
		if not resolution_id.is_empty():
			_resolution_ids[resolution_id] = true


func _copy_progress_value(value: Variant) -> Variant:
	if value is Dictionary:
		return (value as Dictionary).duplicate(true)
	if value is Array:
		return (value as Array).duplicate(true)
	return value

func debug_advance_to_route_aim() -> void:
	if _active and _phase == PHASE_NODE_MODAL:
		_enter_route_aim(true)


func debug_reenter_route_aim() -> bool:
	if not _active or _route_arrival_flash_state.is_active():
		return false
	return _enter_route_aim(true)

func debug_launch_at_target(target_index: int) -> void:
	if (
		not _active
		or _phase != PHASE_ROUTE_AIM
		or _route_arrival_flash_state.is_active()
	):
		return
	if target_index < 0 or target_index >= _route_aim_targets_cache.size():
		return
	var target: Dictionary = _route_aim_targets_cache[target_index]
	_route_serve_runtime.debug_serve_toward(_vector2(target.get("position", Vector2.ZERO)))

func debug_launch_miss() -> void:
	if (
		not _active
		or _phase != PHASE_ROUTE_AIM
		or _route_arrival_flash_state.is_active()
	):
		return
	_route_serve_runtime.debug_serve_miss()

func get_graph_nodes() -> Array[Dictionary]:
	return _graph_nodes

func get_graph_phases() -> Array[Dictionary]:
	_sync_run_state_phases()
	return _graph_phases.duplicate(true)

func get_graph_floors() -> Array:
	if _graph_phases.is_empty():
		return []
	return _graph_phases[_active_graph_phase_index].get("floors", [])

func get_active_graph_phase_index() -> int:
	return _active_graph_phase_index

func get_active_graph_phase() -> Dictionary:
	if _graph_phases.is_empty():
		return {}
	var phase := _graph_phases[_active_graph_phase_index].duplicate(true)
	phase["nodes"] = _graph_nodes.duplicate(true)
	phase["edges"] = _graph_edges.duplicate(true)
	return phase


func peek_active_graph_phase() -> Dictionary:
	if _graph_phases.is_empty():
		return {}
	return _graph_phases[_active_graph_phase_index]


func get_map_render_revision() -> int:
	return _map_render_revision


func get_combat_graph_revision() -> Vector2i:
	return Vector2i(_map_render_revision, _graph_sync_revision)


func get_combat_graph_view() -> Dictionary:
	# Borrowed only while the scoreboard holds the validated combat boundary.
	# The gate copies this view with a budget before caching or publishing it.
	var phases := _graph_phases.duplicate(false)
	if _active_graph_phase_index >= 0 and _active_graph_phase_index < phases.size():
		var phase: Dictionary = phases[_active_graph_phase_index].duplicate(false)
		phase["nodes"] = _graph_nodes
		phase["edges"] = _graph_edges
		phases[_active_graph_phase_index] = phase
	return {"phases": phases}

func get_locked_phase_hints() -> Array:
	return get_active_graph_phase().get("locked_phase_hints", [])

func get_route_target_ids() -> Array[String]:
	return _available_route_target_ids


func get_route_history() -> Array[Dictionary]:
	return _route_history.duplicate(true)

func get_current_node_id() -> String:
	return _current_node_id

func get_route_aim_targets() -> Array[Dictionary]:
	return _route_aim_targets_cache

func get_route_aim_gauge_model() -> Dictionary:
	return _route_serve_runtime.get_aim_gauge_model()


func suppress_route_primary_pointer_until_release() -> bool:
	if not _active or _phase != PHASE_ROUTE_AIM:
		return false
	return bool(_route_serve_runtime.suppress_primary_pointer_until_release())

func get_skipped_boss_ids() -> Array[String]:
	return _run_state.get_skipped_boss_ids()


func get_reward_pick_context() -> Dictionary:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled() or not _prepared:
		return {}
	var context := get_current_node_risk_context()
	var event_combat: Dictionary = call("get_event_combat_state")
	if str(event_combat.get("status", "")) == "victory_pending":
		context["event_encounter_id"] = str(event_combat.get("encounter_id", ""))
	context.merge({
		"ember_card_available": _run_state.can_buy_ember_card(_prepared_resolution_id),
		"ember_card_purchases": _run_state.ember_card_purchases,
		"run_id": _run_state.get_run_id(),
		"node_id": _current_node_id,
		"node_resolution_id": _prepared_resolution_id,
		"map_seed": _map_seed,
		"balances": _run_state.export_economy(),
		"skipped_boss_ids": _run_state.get_skipped_boss_ids(),
		"burned_vision_boss_ids": _run_state.get_burned_vision_boss_ids(),
		"victory_margin_reward": _get_prepared_victory_margin_reward(),
	}, true)
	return context


func _get_prepared_victory_margin_reward() -> Dictionary:
	var resolution_id := "%s:victory_margin_muhon" % _prepared_resolution_id
	for record in _victory_margin_reward_history:
		if str(record.get("node_resolution_id", "")) == resolution_id:
			return record.duplicate(true)
	return {}

func get_current_node_risk_context() -> Dictionary:
	var node := _get_node(_current_node_id)
	if node.is_empty():
		node = _get_node(_route_source_node_id)
	return {
		"floor": maxi(1, int(node.get("floor", 1))),
		"is_elite": bool(node.get("elite", false)),
		"is_enraged": bool(node.get("enraged", false)),
		"is_gatekeeper": bool(node.get("gatekeeper", false)),
		"boss_slot_id": str(node.get("boss_slot_id", "")),
	}

func get_run_id() -> String:
	return _run_state.get_run_id()


func record_start_card_result(result: Dictionary) -> bool:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return false
	var save_before: Dictionary = _run_state.get_start_card_result()
	var accepted: bool = _run_state.record_start_card_result(result)
	_request_run_autosave(_run_state.get_start_card_result() != save_before, {"accepted": accepted})
	return accepted


func get_start_card_result() -> Dictionary:
	return _run_state.get_start_card_result()

func get_map_seed() -> int:
	return _map_seed


func get_last_prepare_status() -> Dictionary:
	return _last_prepare_status.duplicate(true)

func get_graph_edges() -> Array[Dictionary]:
	return _graph_edges


func get_graph_index_debug_state() -> Dictionary:
	return {
		"build_count": _graph_index_build_count,
		"node_count": _graph_node_by_id.size(),
		"all_phase_node_count": _graph_all_phase_node_by_id.size(),
		"outgoing_source_count": _graph_outgoing_target_ids_by_id.size(),
	}


func get_selected_target_id() -> String:
	return _selected_target_id

func get_route_source_node_id() -> String:
	return _route_source_node_id

func is_phase_entry_transition() -> bool:
	return (
		_phase == PHASE_MAP_TRANSITION
		and _active_graph_phase_index == 1
		and _get_node(_route_source_node_id).is_empty()
		and not _selected_target_id.is_empty()
	)

func get_selector_origin() -> Vector2:
	return SELECTOR_ORIGIN

func get_selector_position() -> Vector2:
	return _route_serve_runtime.get_ball_position()

func get_aim_preview_point() -> Vector2:
	return Vector2(_aim_target_x, SELECTOR_TARGET_Y)

func is_selector_launched() -> bool:
	return _route_serve_runtime.is_ball_in_flight()

func get_map_transition_progress() -> float:
	return _map_transition_progress

func get_rest_node_position() -> Vector2:
	return _node_position(_route_source_node_id)

func get_selected_target_position() -> Vector2:
	return _node_position(_selected_target_id)

func _build_generated_graph(_current_stage: int) -> bool:
	var active_clear_floor := TowerAuditionBuildConfig.get_clear_floor()
	var generated: Dictionary = _map_generator.generate_tower(
		_map_seed,
		_run_state.get_skipped_boss_ids()
	)
	var phases_variant: Variant = generated.get("phases", [])
	if not (phases_variant is Array) or (phases_variant as Array).size() != 2:
		return false
	_graph_phases.assign(_dictionary_array(phases_variant))
	if not _activate_graph_phase(0, false):
		return false
	var phase_variant: Variant = _graph_phases[0]
	if not (phase_variant is Dictionary):
		return false
	var phase := phase_variant as Dictionary
	_route_source_node_id = str(phase.get("entry_node_id", ""))
	_run_state.reveal_floor(int(_get_node(_route_source_node_id).get(
		"segment_floor",
		_get_node(_route_source_node_id).get("floor", 1)
	)))
	_route_target_ids.assign(_string_array(phase.get("initial_route_candidate_ids", [])))
	var immortal_phase: Dictionary = _graph_phases[1]
	var valid: bool = (
		str(phase.get("id", "")) == TowerAscentMapGenerator.HUMAN_REALM_PHASE_ID
		and int(phase.get("floor_start", 0)) == 1
		and int(phase.get("floor_end", 0)) == active_clear_floor
		and int(phase.get("total_floors", 0)) == active_clear_floor
		and str(immortal_phase.get("id", "")) == TowerAscentMapGenerator.IMMORTAL_REALM_PHASE_ID
		and int(immortal_phase.get("floor_start", 0)) == active_clear_floor + 1
		and int(immortal_phase.get("floor_end", 0)) == TowerAscentMapGenerator.TOWER_FLOOR_COUNT
		and int(immortal_phase.get("total_floors", 0)) == TowerAscentMapGenerator.TOWER_FLOOR_COUNT - active_clear_floor
		and not _route_source_node_id.is_empty()
		and _route_target_ids.size() == 2
		and _get_node(_route_source_node_id).get("kind", "") == "boss"
	)
	if valid:
		_refresh_route_target_cache()
	return valid

func _enter_route_aim(finish_on_empty: bool = false) -> bool:
	# Node re-entry may still carry the modal's 760 width. Promote before caching
	# targets, rolling pickups or resetting the selector's serve position.
	if _active_owner != null:
		PlayfieldWidthPolicy.apply_stage_entry(_active_owner)
		# 경로 픽업 광원 가산 호스트(지도 국면 스코프)를 드로우 경로 밖에서 만든다(GRT-003/063).
		if _renderer != null and _renderer.has_method("prewarm_route_collision_fx_host"):
			_renderer.prewarm_route_collision_fx_host(_active_owner)
	_refresh_route_target_cache()
	if _available_route_target_ids.is_empty() or _route_aim_targets_cache.is_empty():
		push_warning("[TowerAscent] route aim rejected: no_available_targets")
		if finish_on_empty:
			call("_finish_vertical_slice")
		return false
	_node_modal_state.close()
	_map_drag_state.reset_surface()
	_route_arrival_flash_state.reset()
	_phase = PHASE_ROUTE_AIM
	_reset_selector()
	var wind_roll: Dictionary = TowerAscentRouteWindPolicy.roll_from_gameplay_state(
		_gameplay_rng_state
	)
	_gameplay_rng_state = _dictionary_copy(wind_roll.get("gameplay_rng_state", {}))
	_route_wind_roll_count += 1
	var pickup_roll: Dictionary = _route_pickup_state.begin(
		_gameplay_rng_state,
		_route_aim_targets_cache,
		_route_pickup_state.build_active_candidates(_active_registry, _active_owner),
		_run_state,
		PlayfieldWidthPolicy.get_width(_active_owner),
		_route_scatter_count_scale(),
		_route_scatter_kind_count_scales(),
		_route_magnet_orb_chance()
	)
	if not bool(pickup_roll.get("accepted", false)):
		push_warning(
			"[TowerAscent] route pickup rejected: %s"
			% str(pickup_roll.get("reason", "unknown"))
		)
		return false
	_gameplay_rng_state = _dictionary_copy(pickup_roll.get("gameplay_rng_state", {}))
	# Feedback owns a dedicated RNG seeded from a read-only snapshot. It never
	# advances or writes the authoritative placement/reward stream.
	_route_pickup_feedback_state.begin_route(_gameplay_rng_state)
	_route_arrival_flash_state.begin_route(_gameplay_rng_state)
	var result: Dictionary = _route_serve_runtime.begin(
		_active_owner,
		_active_registry,
		wind_roll.get("wind", {}),
		Callable(self, "_pick_stalled_route_target")
	)
	if not bool(result.get("accepted", false)):
		_route_pickup_state.clear_route()
		_route_pickup_feedback_state.clear()
		_route_arrival_flash_state.reset()
		push_warning("[TowerAscent] route aim rejected: %s" % str(result.get("reason", "unknown")))
	return bool(result.get("accepted", false))

func _update_route_serve(delta: float) -> void:
	_route_pickup_feedback_state.advance(delta)
	# 경로 보너스는 늘 제자리에 살랑이고, 바람이 불면 바람에 밀려 계속 움직이며 바람 쪽 벽에서 튕긴다(사용자 2026-10-07).
	# 이번 틱의 위치를 공 이동·자석 진행보다 먼저 정해 공 접촉·그리기·자석 출발점이 같은 자리를 읽는다. 바람은 서브
	# 런타임의 지금 값(진입 굴림·이어하기 복원값), 벽은 지금 플레이필드 폭이다.
	_route_pickup_state.advance_wind_sway(
		delta,
		_route_serve_runtime.get_wind_model(),
		_route_wind_sway_enabled(),
		_route_aim_targets_cache,
		PlayfieldWidthPolicy.get_width(_active_owner)
	)
	# 오색 영기 구슬의 끌림은 공 비행·노드 도착 섬광과 무관하게 같은 틱 시계로 돌고, 도착한 보너스는 이 틱에 지급된다.
	# 끌림이 남아 있어도 경로는 평소처럼 섬광이 끝나는 틱에 정해진다(사용자 2026-10-05: 다 빨아들일 때까지 기다리지
	# 않고 노드에 닿고 약 1초 뒤 넘어간다). 그때 아직 날아오던 보너스는 _resolve_route_target 이 한꺼번에 지급한다.
	_advance_route_magnet(delta)
	if _route_arrival_flash_state.is_active():
		# The ball owner has already finished selection. Keep only its route-local
		# audio cooldown clock alive while input and physics remain fully locked.
		_route_serve_runtime.update_finished_selection_audio_maintenance(delta)
		var arrival_target_id: String = str(
			_route_arrival_flash_state.get_target_id()
		)
		if _route_arrival_flash_state.advance(delta):
			_resolve_route_target(arrival_target_id)
		return
	var result: Dictionary = _route_serve_runtime.update(
		delta,
		_route_aim_targets_cache,
		_route_pickup_state.get_pickups()
	)
	_collect_route_pickup_contacts(result.get("pickup_ids", []))
	var status := str(result.get("status", ""))
	if status == TowerAscentRouteServeRuntime.STATUS_HIT:
		_begin_route_target_arrival_flash(str(result.get("target_id", "")))


func get_route_wind_model() -> Dictionary:
	return _route_serve_runtime.get_wind_model()


func get_route_wind_visual_state() -> Object:
	return _route_serve_runtime.get_wind_visual_state()


func get_route_wind_visual_snapshot() -> Dictionary:
	return _route_serve_runtime.get_wind_visual_snapshot()


func has_visible_route_wind_indicator() -> bool:
	return _route_serve_runtime.has_visible_wind_indicator()


func get_route_wind_roll_count() -> int:
	return _route_wind_roll_count


func get_route_pickups() -> Array[Dictionary]:
	return _route_pickup_state.get_pickups()


func get_route_pickup_roll_count() -> int:
	return _route_pickup_state.get_roll_count()


func get_route_pickup_feedback_draw_models() -> Array[Dictionary]:
	return _route_pickup_feedback_state.get_draw_models()


func get_route_pickup_feedback_debug_snapshot() -> Dictionary:
	return _route_pickup_feedback_state.get_debug_snapshot()


# 오색 영기 구슬(떠 있는 구슬·끌림) 표시 모델. 경로 픽업 상태가 소유하고 렌더러는 읽기만 한다.
func get_route_magnet_visual_model() -> Dictionary:
	return _route_pickup_state.get_magnet_visual_model()


func get_route_magnet_debug_snapshot() -> Dictionary:
	return _route_pickup_state.get_magnet_debug_snapshot()


func is_route_magnet_active() -> bool:
	return _route_pickup_state.is_magnet_active()


# 테스트·QA 전용: 다음 경로 진입부터 오색 영기 구슬 등장 확률을 덮어쓴다(음수 = 튜닝 값으로 복귀).
func debug_set_route_magnet_orb_chance(chance: float) -> void:
	_route_magnet_orb_chance_override = chance


func is_route_wind_sway_active() -> bool:
	return _route_pickup_state.is_wind_sway_active()


func get_route_wind_sway_debug_snapshot() -> Dictionary:
	return _route_pickup_state.get_wind_sway_debug_snapshot()


# 테스트·QA 전용: 바람 흔들림 켜기 규칙 덮어쓰기(-1 = 소유자 규칙, 0 = 끔, 1 = 켬). 다음 경로 틱부터 적용된다.
func debug_set_route_wind_sway_override(value: int) -> void:
	_route_wind_sway_override = clampi(value, -1, 1)


# 실제 전투 소유자(Node)에서만 흔든다. 소유자가 없거나 Node 가 아닌 픽스처 흐름은 바람이 불어도 보너스가 제자리라
# 기존 시드 테스트의 조준(보너스 자리로 쏘기)이 그대로다(오색 영기 구슬 등장 확률과 같은 규칙).
func _route_wind_sway_enabled() -> bool:
	if _route_wind_sway_override >= 0:
		return _route_wind_sway_override > 0
	return _active_owner != null and _active_owner is Node


func is_route_arrival_flash_active() -> bool:
	return _route_arrival_flash_state.is_active()


func get_route_arrival_flash_visual_model() -> Dictionary:
	return _route_arrival_flash_state.get_visual_model()


func get_route_arrival_flash_debug_snapshot() -> Dictionary:
	return _route_arrival_flash_state.get_debug_snapshot()


func _begin_route_target_arrival_flash(target_id: String) -> bool:
	if (
		_route_arrival_flash_state.is_active()
		or not get_route_target_ids().has(target_id)
	):
		return false
	var arrival_target: Dictionary = {}
	for target in _route_aim_targets_cache:
		if str(target.get("id", "")) == target_id:
			arrival_target = target
			break
	if arrival_target.is_empty():
		return false
	var begin_result: Dictionary = _route_arrival_flash_state.begin(
		target_id,
		_vector2(arrival_target.get("position", Vector2.ZERO)),
		float(arrival_target.get(
			"draw_radius",
			TowerAscentTuning.TEMP_ROUTE_TARGET_DRAW_RADIUS
		)),
		bool(arrival_target.get("enraged", false))
	)
	if not bool(begin_result.get("accepted", false)):
		return false
	# The accepted flash begin is the one frame where the selector ball has
	# physically touched a node; the cue fires here, never on the flash tick.
	_play_route_node_hit_sound()
	_map_drag_state.reset_surface()
	var target_node := _get_node(target_id)
	if str(target_node.get("kind", "")) in TowerAscentMapGenerator.NONCOMBAT_NODE_KINDS:
		# The stage-entry catalog should already be warm; this idempotent lookup
		# seals that the one-second presentation cannot end on a first-use load.
		_prewarm_noncombat_node_background(
			_resolve_background_kind_for_graph_node(target_node)
		)
	_route_serve_runtime.finish_selection()
	_route_pickup_state.clear_route()
	_selected_target_id = target_id
	return true


# 피드백29-6: 벽에 붙어 무한 낙하하는 선택 공의 자동 선택. 게임플레이 RNG 스트림(바람·픽업 굴림과 같은 시드/상태)을
# 한 번 전진시켜 노드 하나를 고른다(표시 RNG 는 쓰지 않는다).
func _pick_stalled_route_target(target_ids: Array) -> String:
	var roll: Dictionary = TowerAscentRouteServeRuntime.roll_stalled_target(_gameplay_rng_state, target_ids)
	_gameplay_rng_state = _dictionary_copy(roll.get("gameplay_rng_state", {}))
	return str(roll.get("target_id", ""))


func _collect_route_pickup_contacts(pickup_ids: Variant) -> void:
	if not pickup_ids is Array:
		return
	for pickup_id_value in pickup_ids as Array:
		var pickup_id := str(pickup_id_value)
		var pickup: Dictionary = _route_pickup_state.get_pickup(pickup_id)
		if pickup.is_empty() or bool(pickup.get("consumed", false)):
			continue
		var accepted := false
		# 개당 양은 흩뿌릴 때 정해진 그대로다(금화 100·무혼 1). 취금결·낙성결·삼라만상은 전부 개수에만 걸린다.
		var awarded_amount := int(pickup.get("amount", 0))
		var pickup_kind := str(pickup.get("kind", ""))
		match pickup_kind:
			TowerAscentRoutePickupState.KIND_EMBER:
				_run_state.apply_ember_delta(1, "pickup")
				var ember_projection := _get_registry_instance(_active_registry, "ember_run_life_state")
				if ember_projection != null:
					ember_projection.sync()
				accepted = true
			TowerAscentRoutePickupState.KIND_GOLD:
				var gold_result: Variant = call("collect_gold", awarded_amount)
				accepted = (
					gold_result is Dictionary
					and bool((gold_result as Dictionary).get("accepted", false))
				)
			TowerAscentRoutePickupState.KIND_MUHON:
				var muhon_result: Variant = call(
					"collect_muhon",
					awarded_amount,
					_active_owner
				)
				accepted = (
					muhon_result is Dictionary
					and bool((muhon_result as Dictionary).get("accepted", false))
				)
			TowerAscentRoutePickupState.KIND_ACTIVE_ITEM:
				var active_item_runtime := _get_registry_instance(
					_active_registry,
					"active_item_runtime"
				)
				if (
					active_item_runtime != null
					and active_item_runtime.has_method("collect_item_by_name")
				):
					# 획득 연출(슬롯으로 날아가는 아이콘)의 출발점: 공 접촉은 꾸러미 자리, 구슬에 끌려온 꾸러미는 플레이어 자리.
					accepted = bool(active_item_runtime.call(
						"collect_item_by_name",
						str(pickup.get("item_name", "")),
						_route_contact_feedback_position(pickup),
						_active_owner,
						_active_registry
					))
			TowerAscentRoutePickupState.KIND_MAGNET_ORB:
				# 구슬 자체는 재화를 주지 않는다. 남은 무혼·불씨·금화·꾸러미를 플레이어에게 끌어오는 것이 보상이다.
				accepted = true
		if accepted and _route_pickup_state.consume(pickup_id):
			if pickup_kind in [
				TowerAscentRoutePickupState.KIND_GOLD,
				TowerAscentRoutePickupState.KIND_MUHON,
			]:
				_route_pickup_feedback_state.spawn(
					pickup_kind,
					_route_contact_feedback_position(pickup),
					awarded_amount
				)
				_play_route_currency_collect_sound()
				_play_currency_gain_rise(pickup_kind)
			elif pickup_kind == TowerAscentRoutePickupState.KIND_EMBER:
				_play_route_ember_pickup_sound()
				_play_currency_gain_rise(pickup_kind)
			elif pickup_kind == TowerAscentRoutePickupState.KIND_MAGNET_ORB:
				_begin_route_magnet_pull(_vector2(pickup.get("position", Vector2.ZERO)))


# 오색 영기 구슬(무지개 자석 구체, 사용자 2026-10-05): 공이 구슬을 지나간 접촉에서 한 번. 경로에 남은 무혼·불씨·금화·
# 아이템 꾸러미가 플레이어에게 천천히 끌려오기 시작한다(지급은 도착 틱마다 접촉 소유자가 한다).
func _begin_route_magnet_pull(orb_position: Vector2) -> void:
	if int(_route_pickup_state.start_magnet_pull(orb_position, _route_magnet_anchor())) < 0:
		return
	_play_route_magnet_orb_sound()


# 경로 틱마다: 끌림 시계를 돌리고, 이번 틱에 플레이어에게 닿은 보너스를 공 접촉과 같은 소유자로 지급한다
# (도착 자리 = 플레이어라 파열·보상 문구·솟구침이 플레이어에서 터진다).
func _advance_route_magnet(delta: float) -> void:
	_collect_route_magnet_arrivals(
		_route_pickup_state.advance_magnet(maxf(0.0, delta), _route_magnet_anchor())
	)


func _collect_route_magnet_arrivals(arrivals: Array[Dictionary]) -> void:
	if arrivals.is_empty():
		return
	var arrival_ids: Array[String] = []
	for arrival in arrivals:
		arrival_ids.append(str(arrival.get("id", "")))
	# 도착 지급 동안만 파열 자리를 플레이어로 덮어쓴다(픽업 좌표는 저장 검증을 위해 원래 자리 그대로).
	_route_magnet_feedback_position = arrivals[0].get("position", null)
	_collect_route_pickup_contacts(arrival_ids)
	_route_magnet_feedback_position = null


# 공 접촉은 픽업 자리, 오색 영기 구슬 도착은 플레이어 자리에서 파열·보상 문구가 터진다.
func _route_contact_feedback_position(pickup: Dictionary) -> Vector2:
	if _route_magnet_feedback_position is Vector2:
		return _route_magnet_feedback_position
	return _vector2(pickup.get("position", Vector2.ZERO))


# 끌려오는 보너스가 모이는 자리: 플레이어 패들 가운데에서 살짝 위(몸 쪽). 소유자가 없는 픽스처는 경로 획득 기준점.
func _route_magnet_anchor() -> Vector2:
	var fallback := TowerAscentTuning.route_acquisition_target(PlayfieldWidthPolicy.get_width(_active_owner))
	if _active_owner == null:
		return fallback
	var player_pos: Variant = _active_owner.get("player_pos")
	if not player_pos is Vector2:
		return fallback
	var width_value: Variant = _active_owner.get("player_paddle_width")
	var height_value: Variant = _active_owner.get("player_paddle_height")
	var paddle_size := Vector2(
		maxf(1.0, float(width_value)) if (width_value is float or width_value is int) else 155.0,
		maxf(1.0, float(height_value)) if (height_value is float or height_value is int) else 50.0
	)
	return (player_pos as Vector2) + paddle_size * 0.5 + TowerAscentTuning.ROUTE_MAGNET_ANCHOR_OFFSET


func _route_magnet_orb_chance() -> float:
	if _route_magnet_orb_chance_override >= 0.0:
		return clampf(_route_magnet_orb_chance_override, 0.0, 1.0)
	# 소유자가 없거나 Node 가 아닌 픽스처 흐름은 기존 경로 픽업 구성을 결정적으로 유지한다(경로 픽업 상태의 픽스처 레인과
	# 같은 규칙). 구슬은 실제 전투 소유자에서 굴리고, 테스트는 debug_set_route_magnet_orb_chance 로 명시적으로 켠다.
	if _active_owner == null or not (_active_owner is Node):
		return 0.0
	return TowerAscentTuning.ROUTE_MAGNET_ORB_CHANCE


# 구슬 전용 효과음(사용자 2026-10-05 "전용 효과음만들어"): 오색 방울로 터지고 남은 보너스가 빨려 들기 시작하는 2.4 s 단발.
func _play_route_magnet_orb_sound() -> void:
	var game_audio := _get_registry_instance(_active_registry, "game_audio")
	if game_audio != null and game_audio.has_method("play_tower_route_magnet_orb"):
		game_audio.call("play_tower_route_magnet_orb")


# 취금결(gold)·낙성결(muhon) 종류별 개수 배율 {"gold": 1+pct/100, "muhon": 1+pct/100}. 미보유·미등록이면 항목을 넣지 않는다.
# 경로 진입(_route_pickup_state.begin)에 한 번 넘기며 삼라만상 공통 배율과 곱으로 겹친다.
func _route_scatter_kind_count_scales() -> Dictionary:
	var scales := {}
	var runtime_perk_state := _get_registry_instance(_active_registry, "runtime_perk_state")
	if runtime_perk_state == null or not runtime_perk_state.has_method("get_converted_perk_option_value"):
		return scales
	for pickup_kind: String in ROUTE_SCATTER_KIND_COUNT_LANES.keys():
		var lane_spec: Dictionary = ROUTE_SCATTER_KIND_COUNT_LANES[pickup_kind]
		var bonus_pct := maxf(0.0, float(runtime_perk_state.call(
			"get_converted_perk_option_value",
			str(lane_spec.get("perk_id", "")),
			str(lane_spec.get("lane_id", ""))
		)))
		if bonus_pct > 0.0:
			scales[pickup_kind] = 1.0 + bonus_pct / 100.0
	return scales


# 삼라만상 개수 배율(1 + pct/100). 미보유·미등록이면 1.0. 경로 진입(_route_pickup_state.begin)에 한 번 넘긴다.
func _route_scatter_count_scale() -> float:
	var runtime_perk_state := _get_registry_instance(_active_registry, "runtime_perk_state")
	if runtime_perk_state == null or not runtime_perk_state.has_method("get_converted_perk_effect_level"):
		return 1.0
	if int(runtime_perk_state.call("get_converted_perk_effect_level", SAMRA_MANSANG_PERK_ID)) <= 0:
		return 1.0
	return 1.0 + maxf(0.0, PerkConversionValues.get_mythic_value(SAMRA_MANSANG_PERK_ID, SAMRA_MANSANG_LANE_ID)) / 100.0


func _play_route_currency_collect_sound() -> void:
	var game_audio := _get_registry_instance(_active_registry, "game_audio")
	if game_audio != null and game_audio.has_method("play_starpoint_collect"):
		game_audio.call("play_starpoint_collect")


func _play_route_node_hit_sound() -> void:
	var game_audio := _get_registry_instance(_active_registry, "game_audio")
	if game_audio != null and game_audio.has_method("play_tower_route_node_hit"):
		game_audio.call("play_tower_route_node_hit")


# 피드백28 D2: 경로 선택 공 발사로 얻은 무혼/금화/불씨 — 플레이어 패들 가운데에서 솟구침(종류별 색).
func _play_currency_gain_rise(kind: String) -> void:
	var rise := _get_registry_instance(_active_registry, "currency_gain_rise_state")
	if rise == null or not rise.has_method("play") or _active_owner == null:
		return
	var pos := _vector2(_active_owner.get("player_pos"))
	var size := Vector2(maxf(1.0, float(_active_owner.get("player_paddle_width"))), maxf(1.0, float(_active_owner.get("player_paddle_height"))))
	rise.play(kind, pos + size * 0.5)


func _play_route_ember_pickup_sound() -> void:
	var game_audio := _get_registry_instance(_active_registry, "game_audio")
	if game_audio != null and game_audio.has_method("play_tower_route_ember_pickup"):
		game_audio.call("play_tower_route_ember_pickup")


func _resolve_route_target(target_id: String) -> void:
	if _phase == PHASE_MAP_TRANSITION and _selected_target_id == target_id:
		return
	if not get_route_target_ids().has(target_id):
		return
	_route_arrival_flash_state.reset()
	_map_drag_state.reset_surface()
	var target_node := _get_node(target_id)
	var target_kind := str(target_node.get("kind", ""))
	if target_kind in TowerAscentMapGenerator.NONCOMBAT_NODE_KINDS:
		var target_modal_kind := _resolve_background_kind_for_graph_node(target_node)
		# Entry is authoritative once the selector commits the target. Warm before
		# MAP_TRANSITION begins so its arrival frame never performs filesystem IO.
		_prewarm_noncombat_node_background(target_modal_kind)
	else:
		# A combat selection restores the stage-owned background before the first
		# transition frame. The departed noncombat arena must never bleed into battle.
		_clear_retained_noncombat_node_background()
	# 끌리는 도중 노드에 닿아 섬광(1초) 뒤 경로가 정해지면, 아직 날아오던 보너스는 기다리지 않고 지금 한꺼번에 지급한다.
	_collect_route_magnet_arrivals(_route_pickup_state.flush_magnet())
	_route_serve_runtime.finish_selection()
	_route_pickup_state.clear_route()
	_route_pickup_feedback_state.clear()
	_selected_target_id = target_id
	_floor_reveal_state.begin_if_needed(
		int(target_node.get("segment_floor", target_node.get("floor", 0))),
		_run_state.get_revealed_floor()
	)
	_commit_node_resolution(_route_source_node_id, "route_selected", {"target_node_id": target_id})
	for candidate_id in _route_target_ids:
		if candidate_id == target_id:
			continue
		var skipped_node := _get_node(candidate_id)
		var skipped_slot_id := str(skipped_node.get("boss_slot_id", ""))
		if (
			str(skipped_node.get("kind", "")) in TowerAscentRouteCandidatePolicy.COMBAT_NODE_KINDS
			and _run_state.mark_boss_skipped(skipped_slot_id)
		):
			_mark_boss_slot_skipped_in_graph(skipped_slot_id)
	_route_history.append({"from": _route_source_node_id, "to": target_id})
	_phase = PHASE_MAP_TRANSITION
	_start_tower_node_bgm(_active_registry)
	_map_transition_progress = 0.0
	_transition_fade_state.begin_map_transition()
	_transition_fade_state.set_floor_charge_callbacks(Callable(self, "_prepare_floor_ember_charge"), Callable(self, "_grant_floor_ember_charge"))
	_selector_launched = false
	_selector_velocity = Vector2.ZERO
	_request_run_autosave(true, {"accepted": true})

func _outgoing_target_ids(node_id: String) -> Array[String]:
	var result: Array[String] = []
	var cached_variant: Variant = _graph_outgoing_target_ids_by_id.get(node_id, [])
	if cached_variant is Array:
		for target_id_variant in cached_variant as Array:
			result.append(str(target_id_variant))
	return result

func _commit_node_resolution(
	node_id: String,
	resolution_kind: String,
	payload: Dictionary,
	requested_resolution_id: String = ""
) -> bool:
	var resolution_id := requested_resolution_id
	if resolution_id.is_empty():
		resolution_id = _make_resolution_id(node_id, resolution_kind)
	if _resolution_ids.has(resolution_id):
		return false
	_resolution_ids[resolution_id] = true
	_completed_nodes.append({
		"node_id": node_id,
		"node_resolution_id": resolution_id,
		"resolution_kind": resolution_kind,
		"payload": payload.duplicate(true),
	})
	_refresh_floor_ember_preview()
	var node := _get_node(node_id)
	if not node.is_empty():
		node["completed"] = true
		_map_render_revision += 1
	return true

func _complete_prepared_combat_resolution() -> bool:
	var pending := _find_pending_reward(_prepared_resolution_id)
	if pending.is_empty():
		return false
	var apply_result: Dictionary = _resolution_transaction.apply_once(
		pending,
		_run_state,
		_resolution_ids
	)
	if not bool(apply_result.get("accepted", false)):
		return false
	var committed := _commit_node_resolution(
		str(pending.get("node_id", _route_source_node_id)),
		str(pending.get("resolution_kind", "combat_victory")),
		{
			"reward_source": pending.get("reward_source", "victory_loot_phase"),
			"reward_status": apply_result.get("reason", "reward_applied"),
			"reward_bundle": pending.get("reward_bundle", {}),
		},
		_prepared_resolution_id
	)
	if not committed and not _resolution_ids.has(_prepared_resolution_id):
		return false
	_resolution_transaction.mark_committed(_prepared_resolution_id)
	_remove_pending_reward(_prepared_resolution_id)
	return true

func _find_pending_reward(resolution_id: String) -> Dictionary:
	for pending in _pending_rewards:
		if str(pending.get("node_resolution_id", "")) == resolution_id:
			return pending
	return {}

func _remove_pending_reward(resolution_id: String) -> void:
	for index in range(_pending_rewards.size() - 1, -1, -1):
		if str(_pending_rewards[index].get("node_resolution_id", "")) == resolution_id:
			_pending_rewards.remove_at(index)

func _find_floor_node_id(floor: int, first_row: bool) -> String:
	var selected_id := ""
	var selected_row := 2147483647 if first_row else -2147483648
	for node in _graph_nodes:
		if int(node.get("floor", 0)) != floor:
			continue
		var row := int(node.get("row_index", node.get("row", 0)))
		if (first_row and row < selected_row) or (not first_row and row > selected_row):
			selected_row = row
			selected_id = str(node.get("id", ""))
	return selected_id

func _find_floor_eleven_gauntlet_node() -> Dictionary:
	for node in _graph_nodes:
		if (
			int(node.get("floor", 0)) == 11
			and str(node.get("boss_slot_id", "")) == "floor_11_four_kings_group"
		):
			return node.duplicate(true)
	return {}

func _set_floor_eleven_encounter_locked(locked: bool) -> void:
	for node in _graph_nodes:
		if (
			int(node.get("floor", 0)) == 11
			and str(node.get("boss_slot_id", "")) == "floor_11_four_kings_group"
		):
			node["encounter_locked"] = locked
			break
	_sync_run_state_phases()

func _node_position(node_id: String) -> Vector2:
	var node := _get_node(node_id)
	if node.is_empty():
		node = _get_node_in_all_phases(node_id)
	if not node.is_empty():
		return _vector2(node.get("position", Vector2.ZERO))
	return Vector2.ZERO

func _get_node(node_id: String) -> Dictionary:
	var node_variant: Variant = _graph_node_by_id.get(node_id, {})
	return node_variant as Dictionary if node_variant is Dictionary else {}

func _get_node_in_all_phases(node_id: String) -> Dictionary:
	var node_variant: Variant = _graph_all_phase_node_by_id.get(node_id, {})
	return (node_variant as Dictionary).duplicate(true) if node_variant is Dictionary else {}

func _route_target_aim_position(target_index: int, target_count: int = 2, width: float = PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH) -> Vector2:
	if target_count <= 1:
		return Vector2(
			width * TowerAscentTuning.ROUTE_TARGET_CENTER_FRACTION,
			TowerAscentTuning.TEMP_ROUTE_TARGET_Y
		)
	return Vector2(
			width * TowerAscentTuning.ROUTE_TARGET_LEFT_FRACTION
			if target_index <= 0
			else width * TowerAscentTuning.ROUTE_TARGET_RIGHT_FRACTION,
		TowerAscentTuning.TEMP_ROUTE_TARGET_Y
	)

func _mark_boss_slot_skipped_in_graph(boss_slot_id: String) -> void:
	if boss_slot_id.is_empty():
		return
	_sync_run_state_phases()
	for phase_index in range(_graph_phases.size()):
		var phase := _graph_phases[phase_index].duplicate(true)
		var nodes: Array = phase.get("nodes", [])
		for node_variant in nodes:
			if not (node_variant is Dictionary):
				continue
			var node := node_variant as Dictionary
			if str(node.get("boss_slot_id", "")) == boss_slot_id:
				node["route_disabled"] = true
				node["skipped"] = true
		phase["nodes"] = nodes
		_graph_phases[phase_index] = phase
	_activate_graph_phase(_active_graph_phase_index, false)
	_refresh_route_target_cache()

func _refresh_route_target_cache() -> void:
	_available_route_target_ids.assign(_route_candidate_policy.filter_available_indexed(
		_graph_node_by_id,
		_route_target_ids,
		_run_state.get_skipped_boss_ids()
	))
	_route_aim_targets_cache.clear()
	var available_target_count := _available_route_target_ids.size()
	var display_index := 0
	for raw_index in range(_route_target_ids.size()):
		var target_id := _route_target_ids[raw_index]
		if not _available_route_target_ids.has(target_id):
			continue
		var node := _get_node(target_id)
		var icon_presentation: Dictionary = _renderer.build_map_icon_presentation(node)
		_route_aim_targets_cache.append({
			"id": target_id,
			"label": _route_target_display_label(node),
			"kind": str(node.get("kind", "")),
			"enraged": bool(node.get("enraged", false)),
			"icon_presentation": icon_presentation,
			"position": _route_target_aim_position(display_index, available_target_count, PlayfieldWidthPolicy.get_width(_active_owner)),
			"draw_radius": TowerAscentTuning.TEMP_ROUTE_TARGET_DRAW_RADIUS,
			"hit_radius": TowerAscentTuning.TEMP_ROUTE_TARGET_HIT_RADIUS,
			"map_position": _node_position(target_id),
		})
		display_index += 1

func _route_target_display_label(node: Dictionary) -> String:
	var kind := str(node.get("kind", ""))
	if kind in TowerAscentMapGenerator.NONCOMBAT_NODE_KINDS:
		return TowerAscentNodeModalLocalization.node_title(kind)
	return str(node.get("label", "행로"))

func _sync_run_state_phases() -> void:
	_graph_sync_revision += 1
	if _graph_nodes.is_empty():
		return
	if _graph_phases.is_empty() or _active_graph_phase_index >= _graph_phases.size():
		return
	var phase := _graph_phases[_active_graph_phase_index].duplicate(true)
	phase["nodes"] = _graph_nodes.duplicate(true)
	phase["edges"] = _graph_edges.duplicate(true)
	_graph_phases[_active_graph_phase_index] = phase
	_run_state.set_phases(_graph_phases)
	_run_state.set_active_phase_index(_active_graph_phase_index)

func _activate_graph_phase(phase_index: int, sync_current: bool = true) -> bool:
	if phase_index < 0 or phase_index >= _graph_phases.size():
		return false
	if sync_current and not _graph_nodes.is_empty():
		_sync_run_state_phases()
	var phase_variant: Variant = _graph_phases[phase_index]
	if not (phase_variant is Dictionary):
		return false
	var phase := phase_variant as Dictionary
	var nodes := _dictionary_array(phase.get("nodes", []))
	var edges := _dictionary_array(phase.get("edges", []))
	if nodes.is_empty():
		return false
	_active_graph_phase_index = phase_index
	_graph_nodes.assign(nodes)
	_graph_edges.assign(edges)
	_rebuild_graph_indices()
	_map_render_revision += 1
	_run_state.set_phases(_graph_phases)
	_run_state.set_active_phase_index(_active_graph_phase_index)
	return true


func _rebuild_graph_indices() -> void:
	_graph_node_by_id.clear()
	_graph_all_phase_node_by_id.clear()
	_graph_outgoing_target_ids_by_id.clear()
	for node in _graph_nodes:
		var node_id := str(node.get("id", ""))
		if not node_id.is_empty():
			_graph_node_by_id[node_id] = node
	for edge in _graph_edges:
		var from_id := str(edge.get("from", ""))
		var to_id := str(edge.get("to", ""))
		if from_id.is_empty() or to_id.is_empty():
			continue
		var targets: Array = _graph_outgoing_target_ids_by_id.get(from_id, [])
		if not targets.has(to_id):
			targets.append(to_id)
		_graph_outgoing_target_ids_by_id[from_id] = targets
	for phase_variant in _graph_phases:
		if not (phase_variant is Dictionary):
			continue
		for node_variant in (phase_variant as Dictionary).get("nodes", []):
			if not (node_variant is Dictionary):
				continue
			var node := node_variant as Dictionary
			var node_id := str(node.get("id", ""))
			if not node_id.is_empty():
				_graph_all_phase_node_by_id[node_id] = node
	_graph_index_build_count += 1

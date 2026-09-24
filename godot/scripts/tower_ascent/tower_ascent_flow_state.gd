extends RefCounted

const RunSaveTrigger := preload("res://scripts/tower_ascent/tower_ascent_run_save_trigger.gd")
const TowerAscentRunIdentity := preload("res://scripts/tower_ascent/tower_ascent_run_identity.gd")
const BootScripts := preload("res://scripts/resources/boot_script_request_queue.gd")
const SpringCharacterContext := preload("res://scripts/characters/runtime_perk_character_context.gd")

const TowerScriptedEventCurrencyFxHost := preload(
	"res://scripts/tower_ascent/tower_scripted_event_currency_fx_host.gd"
)

const TowerAscentFeatureFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const TowerAuditionBuildConfig := preload(
	"res://scripts/tower_ascent/tower_audition_build_config.gd"
)
const TowerAscentFlowRenderer := preload("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")
const TowerAscentMapDragState := preload(
	"res://scripts/tower_ascent/tower_ascent_map_drag_state.gd"
)
const TowerAscentMapCameraModel := preload(
	"res://scripts/tower_ascent/tower_ascent_map_camera_model.gd"
)
const TowerAscentFloorRevealState := preload(
	"res://scripts/tower_ascent/tower_ascent_floor_reveal_state.gd"
)
const TowerAscentMapGenerator := preload("res://scripts/tower_ascent/tower_ascent_map_generator.gd")
const TowerAscentBossRegistry := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd")
const TowerAscentRouteCandidatePolicy := preload(
	"res://scripts/tower_ascent/tower_ascent_route_candidate_policy.gd"
)
const TowerAscentRouteServeRuntime := preload(
	"res://scripts/tower_ascent/tower_ascent_route_serve_runtime.gd"
)
const TowerAscentRouteWindPolicy := preload(
	"res://scripts/tower_ascent/tower_ascent_route_wind_policy.gd"
)
const TowerAscentRoutePickupState := preload(
	"res://scripts/tower_ascent/tower_ascent_route_pickup_state.gd"
)
const TowerAscentRoutePickupFeedbackState := preload(
	"res://scripts/tower_ascent/tower_ascent_route_pickup_feedback_state.gd"
)
const TowerAscentRouteArrivalFlashState := preload(
	"res://scripts/tower_ascent/tower_ascent_route_arrival_flash_state.gd"
)
const TowerAscentRunState := preload("res://scripts/tower_ascent/tower_ascent_run_state.gd")
const TowerAscentTuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const TowerAscentNodeResolutionTransaction := preload(
	"res://scripts/tower_ascent/tower_ascent_node_resolution_transaction.gd"
)
const TowerAscentDefeatResolver := preload(
	"res://scripts/tower_ascent/tower_ascent_defeat_resolver.gd"
)
const TowerAscentNodeModalState := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_state.gd"
)
const TowerAscentModalLifecycle := preload(
	"res://scripts/tower_ascent/tower_ascent_modal_lifecycle.gd"
)
const TowerAscentNodeActionTransaction := preload(
	"res://scripts/tower_ascent/tower_ascent_node_action_transaction.gd"
)
const TowerAscentShopInventory := preload(
	"res://scripts/tower_ascent/tower_ascent_shop_inventory.gd"
)
const TowerAscentTrainingOfferBuilder := preload(
	"res://scripts/tower_ascent/tower_ascent_training_offer_builder.gd"
)
const TowerAscentFallenMonkNode := preload(
	"res://scripts/tower_ascent/tower_ascent_fallen_monk_node.gd"
)
const TowerAscentGuardianSpringNode := preload(
	"res://scripts/tower_ascent/tower_ascent_guardian_spring_node.gd"
)
const TowerAscentRestNode := preload(
	"res://scripts/tower_ascent/tower_ascent_rest_node.gd"
)
const TowerAscentQuestionNodePool := preload(
	"res://scripts/tower_ascent/tower_ascent_question_node_pool.gd"
)
const TowerAscentTaijiElderNode := preload(
	"res://scripts/tower_ascent/tower_ascent_taiji_elder_node.gd"
)
const TowerScriptedEventCatalog := preload(
	"res://scripts/tower_ascent/tower_scripted_event_catalog.gd"
)
const TowerEventEncounterCatalog := preload(
	"res://scripts/tower_ascent/tower_event_encounter_catalog.gd"
)
const TowerAscentScriptedEventNode := preload(
	"res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd"
)
const TowerAscentRecordStore := preload(
	"res://scripts/tower_ascent/tower_ascent_record_store.gd"
)
const TowerAscentEndingState := preload(
	"res://scripts/tower_ascent/tower_ascent_ending_state.gd"
)
const TowerAscentSettlementState := preload(
	"res://scripts/tower_ascent/tower_ascent_settlement_state.gd"
)
const TowerAscentGauntletState := preload(
	"res://scripts/tower_ascent/tower_ascent_gauntlet_state.gd"
)
const TowerAscentNodeModalLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd"
)
const TowerAscentTransitionFadeState := preload(
	"res://scripts/tower_ascent/tower_ascent_transition_fade_state.gd"
)
const TowerNoncombatNodeBackgroundCatalog := preload(
	"res://scripts/tower_ascent/tower_noncombat_node_background_catalog.gd"
)
const TowerMapScrollAssetCatalog := preload(
	"res://scripts/tower_ascent/tower_map_scroll_asset_catalog.gd"
)
const TowerGuardianSpringPresentationAssetCatalog := preload(
	"res://scripts/tower_ascent/tower_guardian_spring_presentation_asset_catalog.gd"
)
const TowerCampfirePresentationAssetCatalog := preload(
	"res://scripts/tower_ascent/tower_campfire_presentation_asset_catalog.gd"
)
const TowerRpgDialogueChromeAssetCatalog := preload(
	"res://scripts/tower_ascent/tower_rpg_dialogue_chrome_asset_catalog.gd"
)
const TowerCardAbsorptionTargetResolver := preload(
	"res://scripts/tower_ascent/tower_card_absorption_target_resolver.gd"
)
const TowerNodeBgmController := preload(
	"res://scripts/tower_ascent/tower_node_bgm_controller.gd"
)

const SNAPSHOT_SCHEMA_VERSION := TowerAscentRunState.SNAPSHOT_SCHEMA_VERSION
const MAP_GENERATOR_VERSION := TowerAscentMapGenerator.GENERATOR_VERSION
const MAP_GRAPH_STORAGE_FULL := "full_graph"
const PHASE_COMBAT := 0
const PHASE_NODE_MODAL := 1
const PHASE_ROUTE_AIM := 2
const PHASE_MAP_TRANSITION := 3
const PHASE_FAKE_ENDING_TEASER := 4
const PHASE_ENDING_CHOICE := 5
const PHASE_RUN_SETTLEMENT := 6
const PHASE_GAUNTLET_TRANSITION := 7
const SELECTOR_RADIUS := 11.0
const SELECTOR_SPEED := 520.0
const SELECTOR_ORIGIN := Vector2(380.0, 665.0)
const SELECTOR_TARGET_Y := 165.0
const SELECTOR_LEFT_WALL := 52.0
const SELECTOR_RIGHT_WALL := 708.0
const SELECTOR_RESET_Y := 92.0
const NODE_MODAL_RENDER_MODULE_KEYS: Array[String] = [
	"runtime_perk_overlay_renderer",
	"runtime_perk_icon_renderer",
	"active_item_hud_visuals",
]

var _active := false
var _map_seed := 0
var _map_seed_available := false
var _prepared := false
var _prepared_battle_registry: WeakRef = null
var _last_prepare_status: Dictionary = {}
var _prepared_resolution_id := ""
var _phase := PHASE_COMBAT
var _graph_phases: Array[Dictionary] = []
var _active_graph_phase_index := 0
var _graph_nodes: Array[Dictionary] = []
var _graph_edges: Array[Dictionary] = []
var _graph_node_by_id: Dictionary = {}
var _graph_all_phase_node_by_id: Dictionary = {}
var _graph_outgoing_target_ids_by_id: Dictionary = {}
var _graph_index_build_count := 0
var _current_node_id := ""
var _completed_nodes: Array[Dictionary] = []
var _resolution_ids: Dictionary = {}
var _reward_pick_history: Array[Dictionary] = []
var _victory_margin_reward_history: Array[Dictionary] = []
var _triumph_kindle_history: Array[Dictionary] = []
var _pending_rewards: Array[Dictionary] = []
var _run_state: Object = TowerAscentRunState.new()
var _run_stats := preload("res://scripts/tower_ascent/tower_ascent_run_stats.gd").new()
var _run_stats_closed := false
var _run_stats_bindings := preload("res://scripts/tower_ascent/tower_ascent_run_stats_bindings.gd").new()
var _settlement_boss_registry := TowerAscentBossRegistry.new()
var _resolution_transaction: Object = TowerAscentNodeResolutionTransaction.new()
var _node_action_transaction: Object = TowerAscentNodeActionTransaction.new()
var _defeat_resolver: Object = TowerAscentDefeatResolver.new()
var _generated_shop_inventory: Array[Dictionary] = []
var _purchase_history: Array[Dictionary] = []
var _generated_training_offers: Array[Dictionary] = []
var _training_history: Array[Dictionary] = []
var _claimed_decoration_ids: Array[String] = []
var _build_state := {
	"mugong": [],
	"chosik": [],
	"active_items": [],
	"mythic": {},
}
var _guardian_state := {
	"soul_summoning_owned": false,
	"active_guardian": {},
	"sealed_guardians": [],
}
var _gameplay_rng_state := {"seed": 140913, "state": 140913}
var _training_timing_roll_count := 0
var _route_history: Array[Dictionary] = []
var _route_source_node_id := ""
var _route_target_ids: Array[String] = []
var _available_route_target_ids: Array[String] = []
var _route_aim_targets_cache: Array[Dictionary] = []
var _route_wind_roll_count := 0
var _route_pickup_state: Object = TowerAscentRoutePickupState.new()
var _route_pickup_feedback_state: Object = TowerAscentRoutePickupFeedbackState.new()
var _route_arrival_flash_state: Object = TowerAscentRouteArrivalFlashState.new()
var _selected_target_id := ""
var _selector_position := SELECTOR_ORIGIN
var _selector_velocity := Vector2.ZERO
var _selector_launched := false
var _aim_target_x := 220.0
var _map_transition_progress := 0.0
# 피드백2 5항: 구름 상시 드리프트 앰비언트 클록. 표현 전용이며 게임플레이
# 상태·RNG에 절대 쓰지 않는다.
var _map_ambient_drift_sec := 0.0
# FB23-C: first map entry has no completed graph node yet. Its floor title
# uses the same visibility-gated reveal state as subsequent floor entries.
var _new_run_map_pending := false
var _new_run_map_intro_active := false
var _map_render_revision := 0
var _graph_sync_revision := 0
var _finish_callback := Callable()
# The enabled Tower boot stage owns renderer readiness while loading.
var _renderer: Object = TowerAscentFlowRenderer.new(
	not (BootScripts.active and TowerAscentFeatureFlags.is_vertical_slice_enabled())
)
var _map_drag_state: Object = TowerAscentMapDragState.new()
var _floor_reveal_state: Object = TowerAscentFloorRevealState.new()
var _map_generator: Object = TowerAscentMapGenerator.new()
var _boss_registry: Object = TowerAscentBossRegistry.new()
var _route_candidate_policy: Object = TowerAscentRouteCandidatePolicy.new()
var _route_serve_runtime: Object = TowerAscentRouteServeRuntime.new()
var _shop_inventory_builder: Object = TowerAscentShopInventory.new()
var _training_offer_builder: Object = TowerAscentTrainingOfferBuilder.new()
var _fallen_monk_node: Object = TowerAscentFallenMonkNode.new()
var _guardian_spring_node: Object = TowerAscentGuardianSpringNode.new()
var _rest_node: Object = TowerAscentRestNode.new()
var _question_node_pool: Object = TowerAscentQuestionNodePool.new()
var _taiji_elder_node: Object = TowerAscentTaijiElderNode.new()
var _scripted_event_catalog: Object = TowerScriptedEventCatalog.new()
var _scripted_event_node: Object = _create_scripted_event_node()
var _record_store: Object = TowerAscentRecordStore.new()
var _ending_state: Object = TowerAscentEndingState.new()
var _settlement_state: Object = TowerAscentSettlementState.new()
var _gauntlet_state: Object = TowerAscentGauntletState.new()
var _node_modal_state: Object = TowerAscentNodeModalState.new()
var _modal_lifecycle: Object = TowerAscentModalLifecycle.new()
var _node_modal_kind := "guardian_spring"
var _retained_noncombat_background_kind := ""
var _map_overlay_active := false
var _map_overlay_closing := false
var _map_overlay_read_only := false
var _map_overlay_lifecycle_owned := false
var _map_overlay_owner: Object = null
var _map_overlay_registry: Object = null
var _active_owner: Object = null
var _scripted_event_currency_layer: CanvasLayer
var _scripted_event_currency_host: TowerScriptedEventCurrencyFxHost
var _active_registry: Object = null
var _node_modal_render_prewarm_registry: Object = null
var _node_modal_render_prewarm_modules: Dictionary = {}
var _node_modal_render_prewarm_step_index := 0
var _node_modal_render_prewarm_complete := false
var _pending_runtime_perk_rollback_snapshot: Dictionary = {}
const GUARDIAN_SPRING_AUTO_ROUTE_HOLD_SEC := 0.45
var _guardian_spring_auto_route_pending := false
var _guardian_spring_auto_route_elapsed_sec := 0.0
var _guardian_spring_auto_route_update_count := 0
var _codex_discoveries: Array[Dictionary] = []
var _gauntlet_transition_callback := Callable()
var _run_defeat_count := 0
var _defeat_event_ids: Array[String] = []
var _header_subtitle := ""
var _transition_fade_state: Object = TowerAscentTransitionFadeState.new()
var _noncombat_node_background_catalog: Object = TowerNoncombatNodeBackgroundCatalog.new()
var _map_scroll_asset_catalog: Object = TowerMapScrollAssetCatalog.new()
var _guardian_spring_presentation_asset_catalog: Object = (
	TowerGuardianSpringPresentationAssetCatalog.new()
)
var _campfire_presentation_asset_catalog: Object = (
	TowerCampfirePresentationAssetCatalog.new()
)
var _campfire_presentation_asset_bundle: Dictionary = {}
var _rpg_dialogue_chrome_asset_catalog: Object = (
	TowerRpgDialogueChromeAssetCatalog.new()
)
var _rpg_dialogue_chrome_asset_bundle: Dictionary = {}
var _guardian_spring_absorption_target_resolver: Object = (
	TowerCardAbsorptionTargetResolver.new()
)
var _tower_node_bgm_controller: Object = TowerNodeBgmController.new()

const FloorCombatLedger := preload("res://scripts/tower_ascent/tower_ascent_floor_combat_ledger.gd")
const FloorEmberCharge := preload("res://scripts/tower_ascent/tower_ascent_floor_ember_charge.gd")
var _run_save_trigger: RefCounted = RunSaveTrigger.new()
var _floor_ember_charge := FloorEmberCharge.new()
var _floor_ember_preview: Dictionary = {}
var _empty_floor_ember_preview: Dictionary = {}
var _floor_combat_entries: Array[Dictionary] = []


func _floor_combat_lookup(node_id: String) -> Dictionary:
	var node: Dictionary = call("_get_node", node_id)
	return call("_get_node_in_all_phases", node_id) if node.is_empty() else node


func _refresh_floor_ember_preview() -> void:
	_floor_combat_entries = FloorCombatLedger.collect(_completed_nodes,
		_scripted_event_node.export_state().get("visits", []), Callable(self, "_floor_combat_lookup"))
	_floor_ember_preview.clear()
	if not _run_state.has_started() or not TowerAscentFeatureFlags.is_ember_rules_enabled():
		return
	var next_floor: int = _run_state.ember_gameplay_floor + 1
	if _run_state.ember_floor_grant_history.has(next_floor):
		return
	var fights := count_floor_combat_victories(_run_state.ember_gameplay_floor)
	var grant := TowerAscentTuning.floor_ember_grant(next_floor, fights, _run_state.get_ember(), _run_state.get_ember_max(), _run_state.EMBER_CAP)
	_floor_ember_preview.merge({"floor": next_floor, "fights": fights, "amount": int(grant.amount), "max_bonus": int(grant.max_bonus)})


func count_floor_combat_victories(floor_number: int) -> int:
	return FloorCombatLedger.count_floor(_floor_combat_entries, floor_number)


func get_pending_floor_ember_preview() -> Dictionary:
	if not _run_state.has_started() or not TowerAscentFeatureFlags.is_ember_rules_enabled() \
		or _run_state.ember_floor_grant_history.has(int(_floor_ember_preview.get("floor", 0))):
		return _empty_floor_ember_preview
	return _floor_ember_preview


func _run_save_action(action: Callable, source: Node = null) -> Variant:
	return _run_save_trigger.run(self, action, source)


func _request_run_autosave(changed: bool, result: Dictionary, source: Node = null) -> void:
	if _floor_ember_charge.granted and _phase == PHASE_MAP_TRANSITION:
		return # Only arrival completion may publish the already granted economy.
	_run_save_trigger.request(self, changed, result, source)


func prewarm_boot_renderer_assets_step() -> bool:
	return _renderer == null or bool(_renderer.prewarm_boot_assets_step())


func _get_registry_instance(registry: Object, key: String) -> Object:
	if registry == null:
		return null
	for method_name in ["get_instance", "get_cached_instance"]:
		if registry.has_method(method_name):
			var value: Variant = registry.call(method_name, key)
			if value is Object and value != null:
				return value as Object
	return null


func _get_cached_registry_instance(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_cached_instance"):
		return null
	var value: Variant = registry.call("get_cached_instance", key)
	return value as Object if value is Object and value != null else null


func _tower_node_game_audio(registry: Object = null) -> Object:
	var source_registry: Object = registry if registry != null else _active_registry
	return _get_registry_instance(source_registry, "game_audio")


func prewarm_scripted_event_currency_fx(owner: Object) -> Dictionary:
	if is_instance_valid(_scripted_event_currency_host):
		return get_scripted_event_currency_fx_status()
	if not (owner is Node) or not (owner as Node).is_inside_tree():
		return {"host_present": false, "reason": "owner_not_in_tree"}
	_scripted_event_currency_layer = CanvasLayer.new()
	_scripted_event_currency_layer.name = "TowerScriptedEventCurrencyFx"
	_scripted_event_currency_layer.layer = 110
	(owner as Node).add_child(_scripted_event_currency_layer)
	_scripted_event_currency_host = TowerScriptedEventCurrencyFxHost.new()
	_scripted_event_currency_layer.add_child(_scripted_event_currency_host)
	_scripted_event_currency_host.prepare()
	if not _node_modal_state.closed.is_connected(_stop_scripted_event_currency_fx):
		_node_modal_state.closed.connect(_stop_scripted_event_currency_fx)
	return get_scripted_event_currency_fx_status()


func get_scripted_event_currency_fx_status() -> Dictionary:
	if not is_instance_valid(_scripted_event_currency_host):
		return {"host_present": false}
	var status := _scripted_event_currency_host.get_status()
	status["host_present"] = true
	return status


func _play_scripted_event_currency_fx(result: Dictionary) -> bool:
	if not bool(result.get("applied", false)) or not is_instance_valid(_scripted_event_currency_host):
		return false
	var currency_value: Variant = result.get("currency_fx", {})
	if not (currency_value is Dictionary):
		return false
	return _scripted_event_currency_host.play_change(str((currency_value as Dictionary).get("kind", "")))


func _stop_scripted_event_currency_fx() -> void:
	if is_instance_valid(_scripted_event_currency_host):
		_scripted_event_currency_host.stop()


func _release_scripted_event_currency_fx() -> void:
	if is_instance_valid(_scripted_event_currency_host):
		_scripted_event_currency_host.release()
	if _node_modal_state.closed.is_connected(_stop_scripted_event_currency_fx):
		_node_modal_state.closed.disconnect(_stop_scripted_event_currency_fx)
	if is_instance_valid(_scripted_event_currency_layer):
		_scripted_event_currency_layer.queue_free()
	_scripted_event_currency_host = null
	_scripted_event_currency_layer = null


func _prepare_tower_node_bgm(registry: Object) -> Dictionary:
	return _tower_node_bgm_controller.prepare_after_combat(
		_tower_node_game_audio(registry)
	)


func _start_tower_node_bgm(registry: Object = null) -> bool:
	return _tower_node_bgm_controller.start_node_map(
		_tower_node_game_audio(registry)
	)


func _resume_tower_node_bgm_after_failed_combat_arrival() -> bool:
	return _tower_node_bgm_controller.resume_after_failed_combat_arrival(
		_tower_node_game_audio()
	)


func _stop_tower_node_bgm_for_combat() -> void:
	_tower_node_bgm_controller.stop_for_combat(_tower_node_game_audio())


func _stop_tower_node_bgm_for_run_exit() -> void:
	_tower_node_bgm_controller.stop_for_run_exit(_tower_node_game_audio())


func set_tower_node_bgm_presentation_rng_seed_for_tests(seed_value: int) -> void:
	_tower_node_bgm_controller.set_presentation_rng_seed_for_tests(seed_value)


func get_tower_node_bgm_debug_state() -> Dictionary:
	return _tower_node_bgm_controller.get_debug_state()

func _make_resolution_id(node_id: String, resolution_kind: String) -> String:
	return "%s:%s:%s" % [_run_state.get_run_id(), node_id, resolution_kind]

func _create_scripted_event_node() -> Object:
	var node := TowerAscentScriptedEventNode.new(_scripted_event_catalog)
	node.set_encounter_resolver(TowerEventEncounterCatalog.resolve)
	return node


func _reset_selector() -> void:
	_selector_position = SELECTOR_ORIGIN
	_selector_velocity = Vector2.ZERO
	_selector_launched = false
	_aim_target_x = 220.0

func _reset_runtime_state(preserve_static_assets: bool = false) -> void:
	_floor_ember_charge.clear()
	_floor_ember_preview.clear()
	_floor_combat_entries.clear()
	_run_stats_bindings.clear()
	_release_scripted_event_currency_fx()
	_tower_node_bgm_controller.reset(_tower_node_game_audio())
	_route_serve_runtime.cancel()
	_route_pickup_state.reset()
	_route_pickup_feedback_state.reset()
	_route_arrival_flash_state.reset()
	_modal_lifecycle.leave()
	_node_modal_state.close()
	_active_owner = null
	_active_registry = null
	_node_modal_render_prewarm_registry = null
	_node_modal_render_prewarm_modules.clear()
	_node_modal_render_prewarm_step_index = 0
	_node_modal_render_prewarm_complete = false
	_active = false
	_map_seed = 0
	_map_seed_available = false
	_prepared = false
	_prepared_battle_registry = null
	_new_run_map_pending = false
	_new_run_map_intro_active = false
	_prepared_resolution_id = ""
	_phase = PHASE_COMBAT
	_run_state.reset()
	# 캐릭터·리그 신원은 런 단위다. 다음 런이나 복원된 런에 이전 값이 남지 않게 비운다.
	_record_store.set_run_identity({})
	_run_stats.reset()
	_run_stats_closed = false
	_header_subtitle = ""
	_graph_phases.clear()
	_active_graph_phase_index = 0
	_graph_nodes.clear()
	_graph_edges.clear()
	_graph_node_by_id.clear()
	_graph_all_phase_node_by_id.clear()
	_graph_outgoing_target_ids_by_id.clear()
	_graph_index_build_count = 0
	_map_render_revision += 1
	_current_node_id = ""
	_completed_nodes.clear()
	_resolution_ids.clear()
	_reward_pick_history.clear()
	_victory_margin_reward_history.clear()
	_triumph_kindle_history.clear()
	_resolution_transaction.reset()
	_pending_rewards.clear()
	_generated_shop_inventory.clear()
	_purchase_history.clear()
	_generated_training_offers.clear()
	_training_history.clear()
	_fallen_monk_node.reset()
	_guardian_spring_node.reset()
	_rest_node.reset()
	_question_node_pool.reset()
	_taiji_elder_node.reset()
	_scripted_event_node.reset()
	_ending_state.reset()
	_settlement_state.reset()
	_gauntlet_state.reset()
	_pending_runtime_perk_rollback_snapshot.clear()
	_guardian_spring_auto_route_pending = false
	_guardian_spring_auto_route_elapsed_sec = 0.0
	_guardian_spring_auto_route_update_count = 0
	_codex_discoveries.clear()
	_gauntlet_transition_callback = Callable()
	_run_defeat_count = 0
	_defeat_event_ids.clear()
	_claimed_decoration_ids.clear()
	_build_state = {
		"mugong": [],
		"chosik": [],
		"active_items": [],
		"mythic": {},
	}
	_guardian_state = {
		"soul_summoning_owned": false,
		"soul_summoning_node_id": "",
		"active_guardian": {},
		"sealed_guardians": [],
		"history": [],
		"runtime_snapshot": {},
	}
	_gameplay_rng_state = {"seed": 140913, "state": 140913}
	_training_timing_roll_count = 0
	_route_history.clear()
	_route_source_node_id = ""
	_route_target_ids.clear()
	_available_route_target_ids.clear()
	_route_aim_targets_cache.clear()
	_route_wind_roll_count = 0
	_node_modal_kind = "guardian_spring"
	_retained_noncombat_background_kind = ""
	_map_overlay_active = false
	_map_overlay_closing = false
	_map_overlay_read_only = false
	_map_overlay_lifecycle_owned = false
	_map_overlay_owner = null
	_map_overlay_registry = null
	_map_drag_state.reset_surface()
	_floor_reveal_state.cancel()
	_selected_target_id = ""
	_map_transition_progress = 0.0
	_transition_fade_state.reset()
	if not preserve_static_assets:
		_noncombat_node_background_catalog.clear_cache()
		_map_scroll_asset_catalog.clear_cache()
		_guardian_spring_presentation_asset_catalog.clear_cache()
		_campfire_presentation_asset_catalog.clear_cache()
		_campfire_presentation_asset_bundle = {}
		_rpg_dialogue_chrome_asset_catalog.clear_cache()
		_rpg_dialogue_chrome_asset_bundle = {}
	if _renderer != null and _renderer.has_method("invalidate_map_icon_node_cache"):
		_renderer.invalidate_map_icon_node_cache()
	_finish_callback = Callable()
	_reset_selector()


func _prewarm_noncombat_node_background(node_kind: String) -> Dictionary:
	if node_kind.strip_edges().to_lower() == "rest":
		var campfire_resolution := _get_campfire_background_resolution()
		if not campfire_resolution.is_empty():
			return campfire_resolution
	return _noncombat_node_background_catalog.prewarm_node_kind(node_kind)


func get_noncombat_node_background_resolution(node_kind: String) -> Dictionary:
	if node_kind.strip_edges().to_lower() == "rest":
		var campfire_resolution := _get_campfire_background_resolution()
		if not campfire_resolution.is_empty():
			return campfire_resolution
	return _noncombat_node_background_catalog.get_cached_resolution(node_kind)


func get_noncombat_node_background_debug_state() -> Dictionary:
	return _noncombat_node_background_catalog.get_debug_state()


func _prewarm_map_scroll_assets() -> Dictionary:
	return _map_scroll_asset_catalog.prewarm_all()


func prewarm_guardian_spring_presentation_assets(owner: Object = null) -> Dictionary:
	# CF: 승인된 imagegen 번들과 함께 의식 절차 FX(조각 베이크 · 셰이더 ·
	# 파티클 노드)도 타워 진입에서 굽는다. 첫 의식 프레임은 굽기가 없어야 한다
	# (GRT-003/GRT-042).
	if _node_modal_state != null and _node_modal_state.has_method(
		"prewarm_guardian_spring_ritual_fx"
	):
		_node_modal_state.prewarm_guardian_spring_ritual_fx()
		# prepare() precedes modal entry, so its owner is authoritative before _active_owner binds.
		var portrait_owner: Object = owner if owner != null else _active_owner
		var character_type: String = SpringCharacterContext.new().get_owner_character_type(portrait_owner)
		# Yeonhwa has canonical art while the perk context still aliases her to Smasher.
		if portrait_owner != null and str(portrait_owner.get("selected_character_type")) == "yeonhwa":
			character_type = "yeonhwa"
		_node_modal_state.prewarm_guardian_spring_prayer_portrait(character_type)
	return _guardian_spring_presentation_asset_catalog.prewarm_all()


func get_guardian_spring_ritual_fx_status() -> Dictionary:
	if _node_modal_state == null or not _node_modal_state.has_method(
		"get_guardian_spring_ritual_fx_status"
	):
		return {}
	return _node_modal_state.get_guardian_spring_ritual_fx_status()


func get_guardian_spring_presentation_asset_bundle() -> Dictionary:
	return _guardian_spring_presentation_asset_catalog.get_cached_bundle()


func get_guardian_spring_presentation_asset_debug_state() -> Dictionary:
	return _guardian_spring_presentation_asset_catalog.get_debug_state()


func prewarm_campfire_presentation_assets() -> Dictionary:
	_campfire_presentation_asset_bundle = (
		_campfire_presentation_asset_catalog.prewarm_all()
	)
	return _campfire_presentation_asset_bundle


func get_campfire_presentation_asset_bundle() -> Dictionary:
	return _campfire_presentation_asset_bundle


func get_campfire_presentation_asset_debug_state() -> Dictionary:
	return _campfire_presentation_asset_catalog.get_debug_state()


func _get_campfire_background_resolution() -> Dictionary:
	if not bool(_campfire_presentation_asset_bundle.get("ready", false)):
		return {}
	var textures_value: Variant = _campfire_presentation_asset_bundle.get(
		"textures",
		{}
	)
	if not (textures_value is Dictionary):
		return {}
	var background: Texture2D = (textures_value as Dictionary).get(
		"background",
		null
	) as Texture2D
	if background == null:
		return {}
	var resolutions_value: Variant = _campfire_presentation_asset_bundle.get(
		"resolutions",
		{}
	)
	var background_path := ""
	if resolutions_value is Dictionary:
		var background_resolution_value: Variant = (
			resolutions_value as Dictionary
		).get("background", {})
		if background_resolution_value is Dictionary:
			background_path = str(
				(background_resolution_value as Dictionary).get("path", "")
			)
	return {
		"kind": "rest",
		"source": "bitmap",
		"background_path": background_path,
		"texture": background,
		"cached": true,
		"cache_hit": true,
		"ready": true,
		"fallback_to_stage_background": false,
		"fallback_kind": "",
		"reason": "campfire_bundle_ready",
		"cold_prewarm_usec": 0,
	}


func prewarm_rpg_dialogue_chrome_assets() -> Dictionary:
	_rpg_dialogue_chrome_asset_bundle = (
		_rpg_dialogue_chrome_asset_catalog.prewarm_all()
	)
	return _rpg_dialogue_chrome_asset_bundle


func get_rpg_dialogue_chrome_asset_bundle() -> Dictionary:
	return _rpg_dialogue_chrome_asset_bundle


func get_rpg_dialogue_chrome_asset_debug_state() -> Dictionary:
	return _rpg_dialogue_chrome_asset_catalog.get_debug_state()


func debug_set_rpg_dialogue_chrome_asset_catalog(catalog: Object) -> void:
	if catalog == null:
		return
	_rpg_dialogue_chrome_asset_catalog = catalog
	_rpg_dialogue_chrome_asset_bundle = {}


func get_last_rpg_dialogue_draw_receipt() -> Dictionary:
	if (
		_renderer == null
		or not _renderer.has_method("get_last_rpg_dialogue_draw_receipt")
	):
		return {}
	var receipt_value: Variant = _renderer.call(
		"get_last_rpg_dialogue_draw_receipt"
	)
	return (
		receipt_value as Dictionary
		if receipt_value is Dictionary
		else {}
	)


func get_last_campfire_button_draw_receipts() -> Array[Dictionary]:
	if (
		_renderer == null
		or not _renderer.has_method("get_last_campfire_button_draw_receipts")
	):
		return []
	var receipts_value: Variant = _renderer.call(
		"get_last_campfire_button_draw_receipts"
	)
	var receipts: Array[Dictionary] = []
	if receipts_value is Array:
		for receipt_value: Variant in receipts_value:
			if receipt_value is Dictionary:
				receipts.append((receipt_value as Dictionary).duplicate(true))
	return receipts


func get_last_campfire_art_draw_receipt() -> Dictionary:
	if (
		_renderer == null
		or not _renderer.has_method("get_last_campfire_art_draw_receipt")
	):
		return {}
	var receipt_value: Variant = _renderer.call(
		"get_last_campfire_art_draw_receipt"
	)
	return (
		(receipt_value as Dictionary).duplicate(true)
		if receipt_value is Dictionary
		else {}
	)


func get_map_scroll_asset_resolution(asset_key: String) -> Dictionary:
	return _map_scroll_asset_catalog.get_cached_resolution(asset_key)


func get_map_scroll_asset_debug_state() -> Dictionary:
	return _map_scroll_asset_catalog.get_debug_state()


func _retain_noncombat_node_background(node_kind: String) -> void:
	_retained_noncombat_background_kind = _normalize_retained_noncombat_background_kind(
		node_kind
	)


func _clear_retained_noncombat_node_background() -> void:
	_retained_noncombat_background_kind = ""


func get_retained_noncombat_node_background_kind() -> String:
	return _retained_noncombat_background_kind if _active else ""


func get_retained_noncombat_node_background_resolution() -> Dictionary:
	var kind := get_retained_noncombat_node_background_kind()
	if kind.is_empty():
		return {}
	if kind == "rest":
		var campfire_resolution := _get_campfire_background_resolution()
		if not campfire_resolution.is_empty():
			return campfire_resolution
	return _noncombat_node_background_catalog.get_cached_resolution(kind)


func has_renderable_retained_noncombat_node_background() -> bool:
	var resolution := get_retained_noncombat_node_background_resolution()
	if (
		resolution.is_empty()
		or not bool(resolution.get("ready", false))
		or bool(resolution.get("fallback_to_stage_background", false))
	):
		return false
	var source := str(resolution.get("source", ""))
	if source == "procedural":
		return true
	return source == "bitmap" and resolution.get("texture", null) is Texture2D


func _dictionary_copy(value: Variant) -> Dictionary:
	if value is Dictionary:
		return (value as Dictionary).duplicate(true)
	return {}

func _dictionary_array(value: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if value is Array:
		for entry in value as Array:
			if entry is Dictionary:
				result.append((entry as Dictionary).duplicate(true))
	return result

func _string_array(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if value is Array:
		for entry in value as Array:
			result.append(str(entry))
	return result

func _get_owner_int(owner: Object, property_name: String, fallback: int) -> int:
	if owner == null:
		return fallback
	var value: Variant = owner.get(property_name)
	return fallback if value == null else int(value)


func _resolve_prepare_map_seed(
	owner: Object,
	context: Dictionary,
	reuse_existing_run: bool
) -> Dictionary:
	var selection_status := _get_selection_map_seed_status(owner)
	var selection_has_seed := bool(selection_status.get("found", false))
	var selection_seed := int(selection_status.get("map_seed", 0))
	var context_has_seed := context.has("map_seed")
	var context_seed := int(context.get("map_seed", 0))
	if context_has_seed and selection_has_seed and context_seed != selection_seed:
		return {
			"accepted": false,
			"reason": "context_selection_map_seed_mismatch",
			"requested_seed": context_seed,
			"selection_seed": selection_seed,
		}
	var requested_seed := context_seed if context_has_seed else selection_seed
	var source := "context" if context_has_seed else "selection"
	var requested_seed_available := context_has_seed or selection_has_seed
	if not requested_seed_available and reuse_existing_run and _map_seed_available:
		requested_seed = _map_seed
		source = "existing_run"
		requested_seed_available = true
	if not requested_seed_available:
		return {
			"accepted": false,
			"reason": "missing_authoritative_map_seed",
			"requested_seed": requested_seed,
			"selection_seed": selection_seed,
		}
	if _prepared and requested_seed != _map_seed:
		return {
			"accepted": false,
			"reason": "prepared_map_seed_mismatch",
			"requested_seed": requested_seed,
			"prepared_seed": _map_seed,
			"selection_seed": selection_seed,
		}
	if reuse_existing_run and _map_seed_available and requested_seed != _map_seed:
		return {
			"accepted": false,
			"reason": "run_map_seed_mismatch",
			"requested_seed": requested_seed,
			"prepared_seed": _map_seed,
			"selection_seed": selection_seed,
		}
	return {
		"accepted": true,
		"reason": "resolved",
		"map_seed": requested_seed,
		"source": source,
	}


func _get_selection_map_seed_status(owner: Object) -> Dictionary:
	if owner == null or not owner.has_method("get_node_or_null"):
		return {"found": false, "map_seed": 0}
	if owner is Node and not (owner as Node).is_inside_tree():
		return {"found": false, "map_seed": 0}
	var selection_state: Object = owner.call("get_node_or_null", "/root/GameSelectionState")
	if selection_state == null or not selection_state.has_method("get_selection"):
		return {"found": false, "map_seed": 0}
	var selection_value: Variant = selection_state.call("get_selection")
	if not (selection_value is Dictionary):
		return {"found": false, "map_seed": 0}
	var selection := selection_value as Dictionary
	return {
		"found": bool(selection.get(
			"tower_map_seed_available",
			selection.has("tower_map_seed")
		)),
		"map_seed": int(selection.get("tower_map_seed", 0)),
	}


func _warn_boss_identity_mismatch(
	node: Dictionary,
	opening_stage1_variant: String = ""
) -> bool:
	var report: Dictionary = _boss_registry.analyze_boss_node_identity(
		node,
		opening_stage1_variant
	)
	if bool(report.get("valid", false)):
		return false
	push_warning(
		"[TowerAscent] boss identity mismatch node=%s issues=%s"
		% [str(report.get("node_id", "")), str(report.get("issues", []))]
	)
	return true

func _is_confirm_event(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		return key_event.pressed and not key_event.echo and key_event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		return mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).pressed
	return false

func _request_redraw(owner: Object) -> void:
	if owner == null:
		return
	if owner.has_method("request_battle_redraw"):
		owner.call("request_battle_redraw")
	elif owner.has_method("queue_redraw"):
		owner.call("queue_redraw")

func _sync_owner_chance_gems(owner: Object) -> void:
	if owner == null:
		return
	owner.set("chance_gems_count", _run_state.get_chance_gems())
	owner.set("chance_gems_max", TowerAscentRunState.MAX_CHANCE_GEMS)

func _normalize_node_modal_kind(value: String) -> String:
	var normalized := value.strip_edges().to_lower()
	if normalized in [
		"shop",
		"training",
		"fallen_monk",
		"guardian_spring",
		"rest",
		"taiji_elder",
		"scripted_event",
		"common_shell",
	]:
		return normalized
	return "common_shell"


func _resolve_modal_kind_for_graph_node(node: Dictionary) -> String:
	var graph_kind := str(node.get("kind", "")).strip_edges().to_lower()
	if graph_kind != "question":
		return _normalize_node_modal_kind(graph_kind)
	var resolution: Dictionary = _question_node_pool.resolve_node(
		str(node.get("id", "")), _active_owner, _active_registry
	)
	return _normalize_node_modal_kind(str(resolution.get("modal_kind", "rest")))


func _resolve_background_kind_for_graph_node(node: Dictionary) -> String:
	var modal_kind := _resolve_modal_kind_for_graph_node(node)
	if modal_kind != TowerScriptedEventCatalog.MODAL_KIND:
		return modal_kind
	var resolution: Dictionary = _question_node_pool.get_resolved_node(str(node.get("id", "")))
	if resolution.is_empty():
		resolution = _question_node_pool.resolve_node(str(node.get("id", "")), _active_owner, _active_registry)
	var descriptor: Dictionary = _scripted_event_catalog.get_descriptor(
		str(resolution.get("event_id", ""))
	)
	return str(descriptor.get("background_kind", modal_kind))


func _normalize_retained_noncombat_background_kind(value: String) -> String:
	var normalized := value.strip_edges().to_lower()
	return normalized if TowerNoncombatNodeBackgroundCatalog.NODE_BACKGROUND_SPECS.has(
		normalized
	) else ""


func _vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value as Vector2
	if value is Vector2i:
		return Vector2(value as Vector2i)
	if value is Array and (value as Array).size() >= 2:
		return Vector2(float((value as Array)[0]), float((value as Array)[1]))
	return Vector2.ZERO


func _new_run_id(prefix: String) -> String:
	return TowerAscentRunIdentity.generate(prefix)

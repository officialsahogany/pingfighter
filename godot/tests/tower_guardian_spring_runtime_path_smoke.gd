extends SceneTree

const BattleSceneInputController := preload(
	"res://scripts/core/battle_scene_input_controller.gd"
)
const BattleSceneModalGateController := preload(
	"res://scripts/core/battle_scene_modal_gate_controller.gd"
)
const BattleSceneOverlayInputController := preload(
	"res://scripts/core/battle_scene_overlay_input_controller.gd"
)
const BattleSceneState := preload("res://scripts/core/battle_scene_state.gd")
const CharacterInfoOverlayLingpetPresenter := preload(
	"res://scripts/hud/character_info_overlay_lingpet_presenter.gd"
)
const CharacterInfoOverlayValueUtils := preload(
	"res://scripts/hud/character_info_overlay_value_utils.gd"
)
const LingpetEggRuntime := preload("res://scripts/lingpet/lingpet_egg_runtime.gd")
const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
const LingpetEnhancementBuffStore := preload(
	"res://scripts/lingpet/lingpet_enhancement_buff_store.gd"
)
const LingpetRailCard := preload("res://scripts/stages/common/lingpet_rail_card.gd")
const LingpetUnlockLoadoutReconciler := preload(
	"res://scripts/lingpet/lingpet_unlock_loadout_reconciler.gd"
)
const LingpetMainEggOverflowSmoke := preload(
	"res://tests/lingpet_main_egg_overflow_smoke.gd"
)
const LingpetOverflowChoiceOverlayHost := preload(
	"res://scripts/hud/lingpet_overflow_choice_overlay_host.gd"
)
const TowerAscentGuardianSpringNode := preload(
	"res://scripts/tower_ascent/tower_ascent_guardian_spring_node.gd"
)
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const TowerAscentNodeActionTransaction := preload(
	"res://scripts/tower_ascent/tower_ascent_node_action_transaction.gd"
)
const TowerAscentNodeModalState := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_state.gd"
)
const TowerAscentRunState := preload(
	"res://scripts/tower_ascent/tower_ascent_run_state.gd"
)

const S7_REMOVED_PRICE_ROUTE_FIXTURE_ENV := "FEEDBACK13_S7_REMOVED_PRICE_ROUTE_FIXTURE"

var _failures: Array[String] = []
var _s7_price_seal: Dictionary = {}


class SchemaGatedOwner:
	extends RefCounted

	var scene_state: Object = BattleSceneState.new()
	var rejected_keys: Array[String] = []

	func _init() -> void:
		scene_state.reset()
		for pair in [
			["selected_character_type", "smasher"],
			["current_stage", 1],
			["player_pos", Vector2(300.0, 700.0)],
			["player_paddle_width", 155.0],
			["player_paddle_height", 50.0],
			["special_gauge", 100.0],
			["special_gauge_max", 500.0],
		]:
			scene_state.set_value(str(pair[0]), pair[1])

	func _get(property: StringName) -> Variant:
		var key := str(property)
		return scene_state.get_value(key) if scene_state.has_key(key) else null

	func _set(property: StringName, value: Variant) -> bool:
		var key := str(property)
		if not scene_state.has_key(key):
			rejected_keys.append(key)
			return false
		scene_state.set_value(key, value)
		return true

	func request_battle_redraw() -> void:
		pass

	func value_of(key: String) -> Variant:
		return scene_state.get_value(key) if scene_state.has_key(key) else null


class Registry:
	extends RefCounted
	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		var value: Variant = instances.get(key, null)
		return value as Object if value is Object else null

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


class ModuleTable:
	extends RefCounted
	var modules: Dictionary = {}

	func get_module(key: String) -> Object:
		var value: Variant = modules.get(key, null)
		return value as Object if value is Object else null


class RejectingEconomy:
	extends RefCounted
	var prayer_count := 2
	var prayer_locked := true

	func can_afford(_costs: Dictionary) -> Dictionary:
		return {"accepted": true, "balances": {"gold": 9999, "muhon": 0}}

	func apply_economy_transaction(_costs: Dictionary, _rewards: Dictionary) -> Dictionary:
		return {"accepted": false, "reason": "forced_economy_failure"}

	func get_prayer_count() -> int:
		return prayer_count

	func is_guardian_prayer_locked() -> bool:
		return prayer_locked

	func restore_guardian_prayer_state(count: int, locked: bool) -> void:
		prayer_count = count
		prayer_locked = locked


class TowerFlowBridge:
	extends RefCounted
	var spring: Object = null
	var run_state: Object = null
	var transaction: Object = null
	var resolution_ids: Dictionary = {}
	var owner: Object = null
	var registry: Object = null
	var input_calls := 0
	var discovery_calls: Array[String] = []
	var modal_state: Object = null
	var last_released_action: Dictionary = {}
	var last_browse_purchase_result: Dictionary = {}

	func is_active() -> bool:
		return true

	func get_phase_name() -> String:
		return "NODE_MODAL"

	func handle_input(event: InputEvent) -> void:
		input_calls += 1
		if modal_state == null:
			return
		if event is InputEventMouseMotion:
			modal_state.update_hover_at_position((event as InputEventMouseMotion).position)
		elif event is InputEventMouseButton:
			var mouse_event := event as InputEventMouseButton
			if mouse_event.button_index != MOUSE_BUTTON_LEFT:
				return
			if mouse_event.pressed:
				modal_state.begin_pointer_press(mouse_event.position)
			else:
				last_released_action = modal_state.release_pointer_at_position(mouse_event.position)

	func has_pending_guardian_spring_browse_compare(pet_id: String = "") -> bool:
		return spring != null and bool(spring.has_pending_browse_compare(pet_id))

	func cancel_guardian_spring_browse_compare() -> Dictionary:
		return spring.cancel_browse_compare()

	func commit_guardian_spring_browse_purchase(
		slot_index: int,
		commit_owner: Object = null,
		commit_registry: Object = null
	) -> Dictionary:
		last_browse_purchase_result = spring.commit_browse_purchase(
			slot_index,
			run_state,
			resolution_ids,
			transaction,
			commit_owner if commit_owner != null else owner,
			commit_registry if commit_registry != null else registry
		)
		return last_browse_purchase_result.duplicate(true)

	func record_guardian_identity_reveal(
		pet_id: String,
		_registry: Object = null
	) -> Dictionary:
		discovery_calls.append(pet_id)
		return {
			"accepted": true,
			"handled": true,
			"tower_sealed": false,
			"pet_id": pet_id,
		}


func _initialize() -> void:
	_verify_actual_runtime_and_input_route()
	_verify_first_pick_cutin_input_route()
	_verify_spring_first_pick_unlock_reconcile_and_restore()
	_verify_browse_back_production_input_and_persistence()
	_verify_single_candidate_level_one_rolls()
	call_deferred("_finish_after_resource_release")


func _finish_after_resource_release() -> void:
	await process_frame
	await process_frame
	if _failures.is_empty():
		print("tower_guardian_spring_runtime_path_smoke: INPUT_DELEGATION_CONFIRM_CANCEL_OK")
		print("tower_guardian_spring_runtime_path_smoke: ACTUAL_RUNTIME_REPLACE_ROLLBACK_OK")
		print("tower_guardian_spring_runtime_path_smoke: ACQUIRE_CUTIN_DISMISS_OK")
		print("tower_guardian_spring_runtime_path_smoke: FIRST_PICK_LOADOUT_OK")
		print("tower_guardian_spring_runtime_path_smoke: FIRST_PICK_SINGLE_CANDIDATE_OK")
		print("tower_guardian_spring_runtime_path_smoke: FIRST_PICK_LEVEL_ONE_OK")
		print("tower_guardian_spring_runtime_path_smoke: FIRST_PICK_RNG_ISOLATION_OK")
		print("tower_guardian_spring_runtime_path_smoke: FIRST_PICK_SECOND_SLOTS_SAVE_RESET_OK")
		print("tower_guardian_spring_runtime_path_smoke: BROWSE_LOADOUT_CONTROL_OK")
		print("tower_guardian_spring_runtime_path_smoke: BROWSE_BACK_3X_INPUT_SAVE_LOAD_NO_REROLL_OK")
		print("tower_guardian_spring_runtime_path_smoke: BROWSE_HOVER_NAME_ONLY_CLICK_DETAIL_OK")
		print(
			"[GuardianSpringS7PriceProductionSeal] production_input=BattleSceneInputController screen_model=TowerAscentNodeModalState offer_price=%d action_cost_gold=%d payload_cost=%d gold_delta=%d transaction_cost=%d"
			% [
				int(_s7_price_seal.get("offer_price", -1)),
				int(_s7_price_seal.get("action_cost_gold", -1)),
				int(_s7_price_seal.get("payload_cost", -1)),
				int(_s7_price_seal.get("gold_delta", -1)),
				int(_s7_price_seal.get("transaction_cost", -1)),
			]
		)
		print("tower_guardian_spring_runtime_path_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_first_pick_cutin_input_route() -> void:
	var owner := LingpetMainEggOverflowSmoke.FakeOwner.new()
	var runtime := LingpetEggRuntime.new()
	var spring := TowerAscentGuardianSpringNode.new()
	var run_state := TowerAscentRunState.new()
	var transaction := TowerAscentNodeActionTransaction.new()
	var registry := Registry.new()
	var flow := TowerFlowBridge.new()
	var modal_gate := BattleSceneModalGateController.new()
	var overlay_input := BattleSceneOverlayInputController.new()
	var input_controller := BattleSceneInputController.new()
	var modules := ModuleTable.new()
	registry.instances = {
		"lingpet_egg_runtime": runtime,
		"tower_ascent_flow_owner": flow,
	}
	modules.modules = {
		"battle_scene_modal_gate_controller": modal_gate,
		"battle_scene_overlay_input_controller": overlay_input,
		"lingpet_egg_runtime": runtime,
	}
	var module_getter := Callable(modules, "get_module")
	flow.spring = spring
	flow.run_state = run_state
	flow.transaction = transaction
	flow.owner = owner
	flow.registry = registry
	var duration_rng := RandomNumberGenerator.new()
	duration_rng.seed = 7301
	runtime.set_duration_roll_rng_for_tests(duration_rng)
	_expect(run_state.begin("spring-first-pick-path", {"gold": 0, "muhon": 0}), "first-pick run must start")
	spring.restore_state({"soul_summoning_owned": true})
	var actions := spring.build_actions("spring-first-pick", 91281, run_state, owner, registry)
	var first_pick := _find_operation(actions, "first_pick")
	var selected_pet_id := str(first_pick.get("payload", {}).get("pet_id", ""))
	seed(92041)
	var expected_global_first := randi()
	var expected_global_second := randi()
	seed(92041)
	var observed_global_first := randi()
	var result := spring.execute_action(
		str(first_pick.get("id", "")),
		"spring-first-pick:commit",
		"spring-first-pick",
		91281,
		run_state,
		flow.resolution_ids,
		transaction,
		owner,
		registry
	)
	var observed_global_second := randi()
	_expect(bool(result.get("applied", false)), "first pick must commit through real Lingpet runtime")
	var first_pick_loadout := _runtime_loadout(runtime, selected_pet_id)
	_expect_first_pick_loadout_contract(first_pick_loadout, "first-pick real runtime")
	var active_candidates: Array[String] = (
		LingpetUnlockLoadoutReconciler.new().get_active_unlock_candidate_ids(selected_pet_id)
	)
	_expect(
		active_candidates.has(str(first_pick_loadout.get("active_skill_id", ""))),
		"first pick must choose its active skill from the reconciler's first raw candidates"
	)
	_expect(
		_passive_pool_ids(selected_pet_id).has(str(first_pick_loadout.get("passive_skill_id", ""))),
		"first pick must choose its passive skill from the shared catalog pool"
	)
	_expect(
		observed_global_first == expected_global_first
		and observed_global_second == expected_global_second,
		"first-pick loadout roll must not advance the global gameplay RNG stream"
	)
	_expect(
		str(runtime.get_snapshot().get("cutin_pet_id", "")) == selected_pet_id,
		"first-pick cut-in must display the selected guardian"
	)
	runtime.advance_acquire_cutin(10.0, registry)
	_dispatch_key(input_controller, KEY_ENTER, owner, registry, module_getter)
	_expect(runtime.is_acquire_cutin_dismissing(), "Tower-active input must dismiss first-pick cut-in")
	_expect(flow.input_calls == 0, "Tower flow must not swallow first-pick cut-in input")
	runtime.reset_for_tests()
	registry.instances.clear()
	modules.modules.clear()
	flow.spring = null
	flow.run_state = null
	flow.transaction = null
	flow.owner = null
	flow.registry = null


func _verify_spring_first_pick_unlock_reconcile_and_restore() -> void:
	const PET_ID := "maribo"
	var owner := SchemaGatedOwner.new()
	var runtime := LingpetEggRuntime.new()
	var spring := TowerAscentGuardianSpringNode.new()
	var run_state := TowerAscentRunState.new()
	var registry := Registry.new()
	registry.instances = {"lingpet_egg_runtime": runtime}
	_expect(
		run_state.begin("spring-unlock-reconcile", {"gold": 0, "muhon": 8}),
		"Spring unlock-reconcile run must start"
	)
	_expect(
		runtime.grant_and_activate_tower_spring_guardian(
			PET_ID,
			owner,
			registry,
			91282
		),
		"production Spring first-pick runtime must activate Maribo"
	)
	runtime.dismiss_acquire_cutin()
	spring.restore_state({
		"soul_summoning_owned": true,
		"first_pick_completed": true,
		"active_guardian": {"pet_id": PET_ID},
	})
	_expect(
		not runtime.build_guardian_enhance_live_candidates(owner).is_empty(),
		"Spring enhance entry must configure the live guardian reward context"
	)
	var active_unlock: Dictionary = runtime.apply_guardian_enhancement_candidate(
		{"type": LingpetEnhancementBuffStore.REWARD_TYPE_SECOND_ACTIVE_UNLOCK},
		owner,
		registry,
		PET_ID
	)
	var passive_unlock: Dictionary = runtime.apply_guardian_enhancement_candidate(
		{"type": LingpetEnhancementBuffStore.REWARD_TYPE_SECOND_PASSIVE_UNLOCK},
		owner,
		registry,
		PET_ID
	)
	_expect(
		bool(active_unlock.get("accepted", false))
		and bool(passive_unlock.get("accepted", false)),
		"extra active and passive Spring enhancements must both apply"
	)
	var loadout := _runtime_loadout(runtime, PET_ID)
	var second_active_id := str(loadout.get("second_active_skill_id", ""))
	var second_passive_id := str(loadout.get("second_passive_skill_id", ""))
	var runtime_snapshot := runtime.get_snapshot()
	var character_info_snapshot: Dictionary = runtime_snapshot.get(
		"character_info_display_snapshot",
		{}
	) as Dictionary
	var current_profile: Object = runtime.get("_current_profile") as Object
	var usable_active: Dictionary = current_profile.call("get_active_skill", 1)
	var usable_passive: Dictionary = current_profile.call("get_passive_skill", 1)
	_expect(
		not second_active_id.is_empty()
		and not second_passive_id.is_empty()
		and str(runtime_snapshot.get("companion_skill_id_1", "")) == second_active_id
		and str(character_info_snapshot.get(
			"companion_passive_skill_id_1",
			""
		)) == second_passive_id,
		"unlock labels must immediately become real suffixed runtime slots"
	)
	_expect(
		str(usable_active.get("id", "")) == second_active_id
		and str(usable_passive.get("id", "")) == second_passive_id
		and bool(usable_active.get("enabled", true))
		and bool(usable_passive.get("enabled", true)),
		"both extra slots must pass the actual current-profile usability gate"
	)
	_expect(
		str(owner.value_of("lingpet_second_active_skill_id")) == second_active_id
		and str(owner.value_of("ringpet_second_active_skill_id")) == second_active_id
		and str(owner.value_of("lingpet_second_passive_skill_id")) == second_passive_id
		and str(owner.value_of("ringpet_second_passive_skill_id")) == second_passive_id,
		"GRT-017 schema-gated owner must retain both lingpet/ringpet second-slot projections"
	)
	var tab_snapshot := CharacterInfoOverlayLingpetPresenter.build_panel_snapshot(
		owner,
		Callable(CharacterInfoOverlayValueUtils, "safe_owner_get"),
		3
	)
	var tab_specs: Array = CharacterInfoOverlayLingpetPresenter.get_skill_specs(
		tab_snapshot,
		Color(0.45, 1.0, 0.68, 1.0)
	)
	var active_tab_cards := 0
	for spec_value in tab_specs:
		if spec_value is Dictionary and str((spec_value as Dictionary).get("badge", "")) == "A":
			active_tab_cards += 1
	var rail_entries: Array = LingpetRailCard.build_entries(registry)
	var comparison: Dictionary = runtime.get_overflow_choice_snapshot().get(
		"current_guardian",
		{}
	) as Dictionary
	_expect(
		active_tab_cards == 2 and rail_entries.size() == 2,
		"TAB and in-battle rail must immediately expose both active slots"
	)
	_expect(
		(comparison.get("active_skills", []) as Array).size() == 2
		and (comparison.get("passive_skills", []) as Array).size() == 2,
		"guardian comparison data must immediately expose both extra slots"
	)
	var trigger_count_before := int(runtime_snapshot.get("companion_skill_trigger_count_1", 0))
	var skill_states: Array = runtime.get("_companion_skill_states") as Array
	if skill_states.size() >= 2:
		(skill_states[0] as Object).set("cooldown", 10.0)
	owner.scene_state.set_value("ball_active", true)
	owner.scene_state.set_value("ball_pos", Vector2(380.0, 360.0))
	owner.scene_state.set_value("ball_vel", Vector2(0.0, -400.0))
	runtime.update(0.0, owner, registry)
	var armed_snapshot := runtime.get_snapshot()
	_expect(
		bool(armed_snapshot.get("companion_skill_winding_up_1", false)),
		"second active must arm through the real slot-1 runtime gate"
	)
	runtime.update(2.0, owner, registry)
	var cast_snapshot := runtime.get_snapshot()
	_expect(
		int(cast_snapshot.get("companion_skill_trigger_count_1", 0))
		== trigger_count_before + 1
		and float(cast_snapshot.get("companion_skill_cooldown_1", 0.0)) > 0.0,
		"second active must cross the real slot-1 cast gate and enter cooldown"
	)
	spring.call("_capture_committed_runtime_snapshot", owner, registry)
	spring.sync_owner_projection(owner, run_state, registry)
	var spring_snapshot := spring.export_state()
	var restored_owner := SchemaGatedOwner.new()
	var restored_runtime := LingpetEggRuntime.new()
	var restored_registry := Registry.new()
	restored_registry.instances = {"lingpet_egg_runtime": restored_runtime}
	var restored_spring := TowerAscentGuardianSpringNode.new()
	restored_spring.restore_state(spring_snapshot)
	var restore_result: Dictionary = restored_runtime.apply_save_snapshot(
		spring_snapshot.get("runtime_snapshot", {}) as Dictionary,
		restored_owner,
		restored_registry
	)
	_expect(
		bool(restore_result.get("restored", false)),
		"Spring save snapshot must restore through its production runtime owner"
	)
	var restored_loadout := _runtime_loadout(restored_runtime, PET_ID)
	_expect(
		str(restored_loadout.get("second_active_skill_id", "")) == second_active_id
		and str(restored_loadout.get("second_passive_skill_id", "")) == second_passive_id,
		"save roundtrip must retain both unlocked second slots"
	)
	_expect(
		owner.rejected_keys.is_empty() and restored_owner.rejected_keys.is_empty(),
		"GRT-017 owner schema must accept every first-pick, unlock, cast, and restore projection"
	)
	restored_runtime.reset_for_tests()
	_expect(
		restored_runtime._loadout_state.get_stored_loadout(PET_ID).is_empty()
		and not bool(restored_runtime.get_guardian_enhancement_rewards_for_tests(
			PET_ID
		).get("second_active_unlocked", false))
		and not bool(restored_runtime.get_guardian_enhancement_rewards_for_tests(
			PET_ID
		).get("second_passive_unlocked", false)),
		"runtime reset must clear the restored second-slot run state"
	)
	runtime.reset_for_tests()
	registry.instances.clear()
	restored_registry.instances.clear()


func _verify_browse_back_production_input_and_persistence() -> void:
	var owner := LingpetMainEggOverflowSmoke.FakeOwner.new()
	var runtime := LingpetEggRuntime.new()
	var spring := TowerAscentGuardianSpringNode.new()
	var run_state := TowerAscentRunState.new()
	var transaction := TowerAscentNodeActionTransaction.new()
	var registry := Registry.new()
	registry.instances = {"lingpet_egg_runtime": runtime}
	_expect(
		run_state.begin("spring-browse-back", {"gold": 4000, "muhon": 4}),
		"browse-back run must start"
	)
	run_state.reveal_floor(5)
	_expect(
		runtime.debug_grant_and_activate_pet("maribo", owner, false, "", "", registry),
		"browse-back fixture must activate a guardian"
	)
	spring.restore_state({
		"soul_summoning_owned": true,
		"first_pick_completed": true,
		"active_guardian": {"pet_id": "maribo"},
	})
	var resolution_ids: Dictionary = {}
	var root_actions := spring.build_actions(
		"spring-browse-back",
		88052,
		run_state,
		owner,
		registry
	)
	var modal := TowerAscentNodeModalState.new()
	modal.open("spring-browse-back", "guardian_spring", {"gold": 4000}, root_actions)
	modal.configure_guardian_spring_presentation(true)
	modal.reveal_guardian_spring_menu()
	var actual_flow := TowerAscentFlowOwner.new()
	actual_flow.set("_active", true)
	actual_flow.set("_phase", 1)
	actual_flow.set("_node_modal_kind", "guardian_spring")
	actual_flow.set("_current_node_id", "spring-browse-back")
	actual_flow.set("_map_seed", 88052)
	actual_flow.set("_active_owner", owner)
	actual_flow.set("_active_registry", registry)
	actual_flow.set("_run_state", run_state)
	actual_flow.set("_guardian_spring_node", spring)
	actual_flow.set("_node_action_transaction", transaction)
	actual_flow.set("_resolution_ids", resolution_ids)
	actual_flow.set("_node_modal_state", modal)
	var original_offer_bytes := PackedByteArray()
	var browse_action_ids: Array[String] = []
	for cycle_index in range(3):
		var menu_actions: Array = modal.build_view_model().get("actions", [])
		var browse_action := _find_operation(menu_actions, "browse")
		browse_action_ids.append(str(browse_action.get("id", "")))
		_click_flow_modal_action(
			actual_flow,
			modal,
			modal.get_action_index_by_id(str(browse_action.get("id", ""))),
			"browse cycle %d" % (cycle_index + 1)
		)
		_expect(
			spring.is_browse_view_active("spring-browse-back", 88052),
			"production browse input cycle %d must open the offer screen" % (cycle_index + 1)
		)
		var browse_actions: Array = modal.build_view_model().get("actions", [])
		var current_offer_bytes := var_to_bytes(
			spring.export_state().get("browse_offers", [])
		)
		if cycle_index == 0:
			original_offer_bytes = current_offer_bytes
		_expect(
			_count_operation(browse_actions, "browse_candidate") == 3
			and current_offer_bytes == original_offer_bytes,
			"browse cycle %d must show the same three cached offers" % (cycle_index + 1)
		)
		var footer_index := modal.get_action_index_by_id(
			TowerAscentNodeModalState.ACTION_END_WORK
		)
		_expect(
			footer_index >= 0
			and str((browse_actions[footer_index] as Dictionary).get("label", ""))
			== "돌아가기",
			"browse cycle %d footer must say 돌아가기" % (cycle_index + 1)
		)
		_click_flow_modal_action(
			actual_flow,
			modal,
			footer_index,
			"browse back cycle %d" % (cycle_index + 1)
		)
		_expect(
			actual_flow.get_phase_name() == "NODE_MODAL"
			and not spring.is_browse_view_active("spring-browse-back", 88052),
			"production back cycle %d must return without leaving the node" % (cycle_index + 1)
		)
		var returned_actions: Array = modal.build_view_model().get("actions", [])
		var returned_footer_index := modal.get_action_index_by_id(
			TowerAscentNodeModalState.ACTION_END_WORK
		)
		_expect(
			not _find_operation(returned_actions, "enhance").is_empty()
			and not _find_operation(returned_actions, "browse").is_empty()
			and str((returned_actions[returned_footer_index] as Dictionary).get("label", ""))
			== "샘터를 떠난다",
			"returned cycle %d must restore enhance, browse, and the real leave action"
			% (cycle_index + 1)
		)
		if cycle_index == 1:
			var saved_state := spring.export_state()
			var restored_spring := TowerAscentGuardianSpringNode.new()
			restored_spring.restore_state(saved_state)
			spring = restored_spring
			actual_flow.set("_guardian_spring_node", spring)
			actual_flow.set("_guardian_state", saved_state)
			actual_flow.set(
				"_resolution_ids",
				(actual_flow.get("_resolution_ids") as Dictionary).duplicate(true)
			)
			modal.set_actions(spring.build_actions(
				"spring-browse-back",
				88052,
				run_state,
				owner,
				registry
			))
			_expect(
				var_to_bytes(spring.export_state().get("browse_offers", []))
				== original_offer_bytes,
				"save/load between browse cycles must preserve the exact offers"
			)
	var unique_browse_action_ids: Dictionary = {}
	for action_id in browse_action_ids:
		unique_browse_action_ids[action_id] = true
	var browse_history_count := 0
	for record in spring.get_history():
		if str(record.get("operation", "")) == "browse":
			browse_history_count += 1
	_expect(
		unique_browse_action_ids.size() == 3
		and browse_history_count == 3
		and int(spring.export_state().get("browse_sequence", -1)) == 1,
		"three production browse roundtrips must use unique entry IDs without rerolling"
	)
	runtime.reset_for_tests()
	registry.instances.clear()


func _click_flow_modal_action(
	flow: Object,
	modal: Object,
	action_index: int,
	label: String
) -> void:
	var action_rects: Array = modal.get_action_rects()
	_expect(
		action_index >= 0 and action_index < action_rects.size(),
		"%s must resolve a production action rectangle" % label
	)
	if action_index < 0 or action_index >= action_rects.size():
		return
	var center := (action_rects[action_index] as Rect2).get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = center
	flow.handle_input(motion)
	_expect(modal.get_hovered_index() == action_index, "%s must expose hover feedback" % label)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = center
	press.pressed = true
	flow.handle_input(press)
	_expect(modal.get_pressed_index() == action_index, "%s must expose press feedback" % label)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = center
	release.pressed = false
	flow.handle_input(release)


func _verify_actual_runtime_and_input_route() -> void:
	var owner := LingpetMainEggOverflowSmoke.FakeOwner.new()
	var runtime := LingpetEggRuntime.new()
	var spring := TowerAscentGuardianSpringNode.new()
	var run_state := TowerAscentRunState.new()
	var transaction := TowerAscentNodeActionTransaction.new()
	var registry := Registry.new()
	var flow := TowerFlowBridge.new()
	var overflow_host := LingpetOverflowChoiceOverlayHost.new()
	var modal_gate := BattleSceneModalGateController.new()
	var overlay_input := BattleSceneOverlayInputController.new()
	var input_controller := BattleSceneInputController.new()
	var modules := ModuleTable.new()
	registry.instances = {
		"lingpet_egg_runtime": runtime,
		"lingpet_overflow_choice_overlay_host": overflow_host,
		"tower_ascent_flow_owner": flow,
	}
	modules.modules = {
		"battle_scene_modal_gate_controller": modal_gate,
		"battle_scene_overlay_input_controller": overlay_input,
		"lingpet_egg_runtime": runtime,
	}
	var runtime_module_getter := Callable(modules, "get_module")
	flow.spring = spring
	flow.run_state = run_state
	flow.transaction = transaction
	flow.owner = owner
	flow.registry = registry
	_expect(run_state.begin("spring-runtime-path", {"gold": 4000, "muhon": 10}), "real-path run must start")
	run_state.reveal_floor(5)
	_expect(
		runtime.debug_grant_and_activate_pet("maribo", owner, false, "", "", registry),
		"real Lingpet runtime must start with Maribo active"
	)
	spring.restore_state({
		"soul_summoning_owned": true,
		"first_pick_completed": true,
		"active_guardian": {"pet_id": "maribo", "display_name": "물보라"},
	})
	_seed_old_companion_skill_state(runtime, owner, registry, "maribo")

	var actions := spring.build_actions("spring-runtime", 88051, run_state, owner, registry)
	var browse_action := _find_operation(actions, "browse")
	_expect(not browse_action.is_empty(), "active Spring menu must expose browse")
	var browse_result := spring.execute_action(
		str(browse_action.get("id", "")),
		"spring-runtime:browse:1",
		"spring-runtime",
		88051,
		run_state,
		flow.resolution_ids,
		transaction,
		owner,
		registry
	)
	_expect(bool(browse_result.get("applied", false)), "browse must build real elite offers")
	actions = spring.build_actions("spring-runtime", 88051, run_state, owner, registry)
	_expect(actions.size() == 3, "elite screen must keep exactly the three guardian offers")
	_expect(_find_operation(actions, "browse").is_empty(), "elite screen must not retain its own browse action")
	var candidate := _find_operation(actions, "browse_candidate")
	var candidate_payload: Dictionary = candidate.get("payload", {}) as Dictionary
	var offer: Dictionary = candidate_payload.get("offer", {}) as Dictionary
	_expect(not offer.is_empty(), "real-path seal requires an elite offer")
	var offer_price := int(offer.get("price_gold", -1))
	if OS.get_environment(S7_REMOVED_PRICE_ROUTE_FIXTURE_ENV) == "1":
		print(
			"[GuardianSpringS7PriceCounterproof] removed=offer.price_gold->action.cost_text/action.cost_gold/payload.cost expected_red=true"
		)
		candidate.erase("cost_text")
		candidate.erase("cost_gold")
		candidate_payload.erase("cost")
		candidate["payload"] = candidate_payload
		var removed_index := actions.find(candidate)
		if removed_index >= 0:
			actions[removed_index] = candidate
	_expect(offer_price > 0, "production offer must publish a positive price_gold")
	_expect(
		int(candidate.get("cost_gold", -1)) == offer_price
		and int(candidate_payload.get("cost", -1)) == offer_price
		and str(candidate.get("cost_text", "")).contains(str(offer_price)),
		"offer.price_gold must reach the production Spring action display and payload unchanged"
	)
	var browse_modal := TowerAscentNodeModalState.new()
	browse_modal.open("spring-runtime", "guardian_spring", {"gold": 4000}, actions)
	browse_modal.configure_guardian_spring_presentation(true)
	browse_modal.reveal_guardian_spring_menu()
	flow.modal_state = browse_modal
	var browse_offers_before: Array = spring.export_state().get("browse_offers", [])
	var browse_modal_actions: Array = browse_modal.build_view_model().get("actions", [])
	var back_action := _find_action_by_id(browse_modal_actions, "end_work")
	var back_index := browse_modal_actions.find(back_action)
	_expect(
		str(back_action.get("label", "")) == "돌아가기",
		"the three-offer screen footer must replace leave-Spring copy with 돌아가기"
	)
	var back_rect: Rect2 = browse_modal.get_action_rects()[back_index]
	browse_modal.update_hover_at_position(back_rect.get_center())
	_expect(browse_modal.get_hovered_index() == back_index, "Spring back must expose hover feedback")
	browse_modal.begin_pointer_press(back_rect.get_center())
	_expect(browse_modal.get_pressed_index() == back_index, "Spring back must expose press feedback")
	browse_modal.cancel_pointer_press()
	if OS.get_environment("FEEDBACK19_CE_RESTORE_SPRING_BROWSE_EXIT") != "1":
		var production_flow := TowerAscentFlowOwner.new()
		production_flow.set("_current_node_id", "spring-runtime")
		production_flow.set("_map_seed", 88051)
		production_flow.set("_node_modal_kind", "guardian_spring")
		production_flow.set("_node_modal_state", browse_modal)
		production_flow.set("_guardian_spring_node", spring)
		production_flow.set("_run_state", run_state)
		production_flow.set("_active_owner", owner)
		production_flow.set("_active_registry", registry)
		production_flow.call("_confirm_node_modal_action", back_action)
		_expect(
			not spring.is_browse_view_active("spring-runtime", 88051),
			"production footer confirmation must return to the Spring initial menu"
		)
		var initial_actions := spring.build_actions(
			"spring-runtime", 88051, run_state, owner, registry
		)
		_expect(
			not _find_operation(initial_actions, "enhance").is_empty()
			and not _find_operation(initial_actions, "browse").is_empty(),
			"returned Spring menu must keep both enhance and browse entry routes"
		)
		_expect(
			var_to_bytes(spring.export_state().get("browse_offers", []))
			== var_to_bytes(browse_offers_before),
			"returning to the Spring menu must preserve the exact three cached offers"
		)
		var saved_spring := TowerAscentGuardianSpringNode.new()
		saved_spring.restore_state(spring.export_state())
		_expect(
			not saved_spring.is_browse_view_active("spring-runtime", 88051)
			and var_to_bytes(saved_spring.export_state().get("browse_offers", []))
			== var_to_bytes(browse_offers_before),
			"Spring back state and cached offers must survive a save roundtrip"
		)
		var reenter_action := _find_operation(initial_actions, "browse")
		var reenter_result := spring.execute_action(
			str(reenter_action.get("id", "")),
			"spring-runtime:browse:reenter",
			"spring-runtime",
			88051,
			run_state,
			flow.resolution_ids,
			transaction,
			owner,
			registry
		)
		_expect(
			bool(reenter_result.get("applied", false))
			and bool(reenter_result.get("record", {}).get("effect_result", {}).get("cached", false)),
			"re-entering browse must reuse the cached offer set"
		)
		actions = spring.build_actions("spring-runtime", 88051, run_state, owner, registry)
		_expect(
			var_to_bytes(spring.export_state().get("browse_offers", []))
			== var_to_bytes(browse_offers_before)
			and _count_operation(actions, "browse_candidate") == 3,
			"re-entry must show the same three offers without a reroll"
		)
		candidate = _find_operation(actions, "browse_candidate")
		candidate_payload = candidate.get("payload", {}) as Dictionary
		offer = candidate_payload.get("offer", {}) as Dictionary
		offer_price = int(offer.get("price_gold", -1))
		browse_modal.set_actions(actions)
	var candidate_index := actions.find(candidate)
	var candidate_rect: Rect2 = browse_modal.get_action_rects()[candidate_index]
	_dispatch_pointer_motion(input_controller, candidate_rect.get_center(), owner, registry, runtime_module_getter)
	_expect(browse_modal.get_hovered_index() == candidate_index, "production battle input routes browse hover into the Spring modal")
	var browse_model := browse_modal.build_view_model()
	var hover_tooltip := TowerAscentFlowRenderer.new().build_guardian_spring_capsule_tooltip_model(
		candidate,
		browse_model
	)
	_expect(bool(hover_tooltip.get("name_only", false)), "production browse hover resolves a name-only tooltip")
	_expect((hover_tooltip.get("detail_lines", []) as Array).is_empty(), "production browse hover contains no guardian detail")
	_dispatch_pointer_button(input_controller, candidate_rect.get_center(), true, owner, registry, runtime_module_getter)
	_dispatch_pointer_button(input_controller, candidate_rect.get_center(), false, owner, registry, runtime_module_getter)
	_expect(
		str(flow.last_released_action.get("payload", {}).get("operation", "")) == "browse_candidate",
		"production battle press and release resolves the clicked guardian candidate"
	)
	var released_payload: Dictionary = flow.last_released_action.get("payload", {}) as Dictionary
	_expect(
		int(flow.last_released_action.get("cost_gold", -1)) == offer_price
		and int(released_payload.get("cost", -1)) == offer_price
		and str(flow.last_released_action.get("cost_text", "")).contains(str(offer_price)),
		"production modal press/release must retain the displayed offer price payload"
	)
	flow.modal_state = null
	flow.input_calls = 0
	var compare_result := spring.execute_action(
		str(candidate.get("id", "")),
		"spring-runtime:compare:1",
		"spring-runtime",
		88051,
		run_state,
		flow.resolution_ids,
		transaction,
		owner,
		registry
	)
	_expect(str(compare_result.get("reason", "")) == "compare_opened", "candidate must open actual overflow compare")
	_expect(runtime.is_overflow_choice_active(), "actual runtime overflow state must be active")
	_expect(
		not (runtime.get_overflow_choice_snapshot().get("replacement_guardian", {}) as Dictionary).is_empty(),
		"click-only overflow comparison exposes the incoming guardian details"
	)
	_expect(flow.discovery_calls.is_empty(), "viewing a comparison must not record first_seen")

	# Cancel fixture runs before the purchase: a purchase ends the visit, so no
	# second comparison can open afterwards.
	var module_getter := Callable(modules, "get_module")
	_dispatch_key(input_controller, KEY_ESCAPE, owner, registry, module_getter)
	_expect(not spring.has_pending_browse_compare(), "Tower-active ESC must clear Spring pending compare")
	_expect(not runtime.is_overflow_choice_active(), "Tower-active ESC must clear runtime overflow gate")
	actions = spring.build_actions("spring-runtime", 88051, run_state, owner, registry)
	_expect(
		_count_operation(actions, "browse_candidate") == 3
		and _find_operation(actions, "browse").is_empty(),
		"cancelled comparison keeps the same three cached node offers"
	)
	_expect(
		not modal_gate.is_lingpet_overflow_choice_active(module_getter),
		"next battle gate evaluation must not see a stale comparison"
	)
	_expect(flow.input_calls == 0, "Tower flow must not close its node modal before compare cancellation")
	compare_result = spring.execute_action(
		str(candidate.get("id", "")),
		"spring-runtime:compare:2",
		"spring-runtime",
		88051,
		run_state,
		flow.resolution_ids,
		transaction,
		owner,
		registry
	)
	_expect(str(compare_result.get("reason", "")) == "compare_opened", "cancelled candidate must reopen the comparison")
	_expect(runtime.is_overflow_choice_active(), "reopened comparison must reactivate the runtime overflow state")

	var rollback_before := runtime.build_tower_spring_replace_rollback_snapshot()
	var reject_result := spring.commit_browse_purchase(
		0,
		RejectingEconomy.new(),
		{},
		transaction,
		owner,
		registry
	)
	_expect(not bool(reject_result.get("accepted", false)), "forced economy failure must reject")
	_expect(spring.has_pending_browse_compare(), "rollback must restore the pending comparison")
	_expect(runtime.is_overflow_choice_active(), "rollback must reopen actual overflow compare")
	_expect(
		not runtime.is_acquire_cutin_active(),
		"rollback must clear the uncommitted purchase cut-in"
	)
	_expect(
		runtime.build_tower_spring_replace_rollback_snapshot() == rollback_before,
		"rollback must restore runtime, loadout, run data, and companion-skill persistence"
	)

	_dispatch_key(input_controller, KEY_ENTER, owner, registry, module_getter)
	_expect(
		overflow_host.get_phase_for_tests() == LingpetOverflowChoiceOverlayHost.PHASE_CONFIRM,
		"Tower-active Enter must reach actual overlay compare and open confirmation"
	)
	_expect(flow.input_calls == 0, "Tower flow must not swallow comparison confirmation input")
	var gold_before_confirm := int(run_state.export_economy().get("gold", -1))
	_dispatch_key(input_controller, KEY_ENTER, owner, registry, module_getter)
	var gold_after_confirm := int(run_state.export_economy().get("gold", -1))
	var purchase_costs: Dictionary = flow.last_browse_purchase_result.get("costs", {}) as Dictionary
	var transaction_cost := int(purchase_costs.get("gold", -1))
	_s7_price_seal = {
		"offer_price": offer_price,
		"action_cost_gold": int(candidate.get("cost_gold", -1)),
		"payload_cost": int(candidate_payload.get("cost", -1)),
		"gold_delta": gold_before_confirm - gold_after_confirm,
		"transaction_cost": transaction_cost,
	}
	_expect(
		gold_before_confirm - gold_after_confirm == offer_price
		and transaction_cost == offer_price,
		"production overflow confirmation must debit exactly the displayed offer.price_gold"
	)
	var new_pet_id := str(offer.get("pet_id", ""))
	var committed_snapshot: Dictionary = runtime.build_save_snapshot()
	_expect(str(committed_snapshot.get("pet_id", "")) == new_pet_id, "actual replacement must activate offered guardian")
	_expect_nonempty_loadout_contract(
		_loadout_from_snapshot(committed_snapshot, new_pet_id),
		"paid browse replacement control"
	)
	_expect(
		_loadout_contract(committed_snapshot, new_pet_id) == _loadout_contract_from_offer(offer),
		"committed real runtime loadout must equal the deterministic offer"
	)
	_expect(_old_guardian_forgotten(runtime, committed_snapshot, "maribo"), "replacement must forget all three old-guardian stores")
	_expect(flow.discovery_calls == [new_pet_id], "first_seen must record exactly once on purchase commit")
	_expect(not runtime.is_overflow_choice_active(), "confirmed replacement must clear overflow state")

	var cutin_snapshot: Dictionary = runtime.get_snapshot()
	_expect(
		str(cutin_snapshot.get("cutin_pet_id", "")) == new_pet_id,
		"purchase acquire cut-in must display the purchased guardian"
	)
	runtime.advance_acquire_cutin(10.0, registry)
	_expect(runtime.is_acquire_cutin_awaiting_dismiss(), "purchase cut-in must reach input-waiting hold")
	_dispatch_key(input_controller, KEY_ENTER, owner, registry, module_getter)
	_expect(runtime.is_acquire_cutin_dismissing(), "Tower-active Enter must dismiss purchase cut-in through overlay input")
	_expect(flow.input_calls == 0, "Tower flow must not swallow acquire cut-in input")
	runtime.advance_acquire_cutin(10.0, registry)
	_expect(not runtime.is_acquire_cutin_active(), "dismiss animation must finish")

	actions = spring.build_actions("spring-runtime", 88051, run_state, owner, registry)
	_expect(_find_operation(actions, "browse").is_empty(), "post-purchase reentry must reuse the cached node offers without a reroll action")
	_expect(
		_count_operation(actions, "browse_candidate") == 3,
		"post-purchase receipt view keeps the three cached cards drawable"
	)
	var enabled_after_purchase := 0
	for post_action in actions:
		if bool(post_action.get("enabled", false)):
			enabled_after_purchase += 1
	_expect(enabled_after_purchase == 0, "a Gold purchase ends the visit: no spring card may stay enabled (enabled=%d)" % enabled_after_purchase)
	candidate = _find_browse_candidate_excluding(actions, new_pet_id)
	_expect(not candidate.is_empty(), "cached offers retain another guardian for the post-purchase rejection fixture")
	compare_result = spring.execute_action(
		str(candidate.get("id", "")),
		"spring-runtime:compare:3",
		"spring-runtime",
		88051,
		run_state,
		flow.resolution_ids,
		transaction,
		owner,
		registry
	)
	_expect(
		not bool(compare_result.get("accepted", false))
		and str(compare_result.get("reason", "")) == "guardian_spring_visit_action_committed",
		"a second candidate click after purchase must be rejected without opening a comparison"
	)
	_expect(not spring.has_pending_browse_compare(), "rejected post-purchase click must leave no pending comparison")
	_expect(not runtime.is_overflow_choice_active(), "rejected post-purchase click must not touch the runtime overflow gate")
	_expect(
		not modal_gate.is_lingpet_overflow_choice_active(module_getter),
		"next battle gate evaluation must not see a stale comparison"
	)
	_expect(flow.input_calls == 0, "Tower flow must not close its node modal through the fixture's own input path")
	runtime.reset_for_tests()
	registry.instances.clear()
	modules.modules.clear()
	flow.spring = null
	flow.run_state = null
	flow.transaction = null
	flow.owner = null
	flow.registry = null


func _verify_single_candidate_level_one_rolls() -> void:
	const PET_ID := "lunabi"
	var active_candidates: Array[String] = (
		LingpetUnlockLoadoutReconciler.new().get_active_unlock_candidate_ids(PET_ID)
	)
	_expect(active_candidates.size() == 1, "Lunabi fixture must expose exactly one active candidate")
	var seen_passive_ids: Dictionary = {}
	for roll_index in range(24):
		var owner := LingpetMainEggOverflowSmoke.FakeOwner.new()
		var runtime := LingpetEggRuntime.new()
		var registry := Registry.new()
		var duration_rng := RandomNumberGenerator.new()
		duration_rng.seed = 8100 + roll_index
		runtime.set_duration_roll_rng_for_tests(duration_rng)
		var accepted := runtime.grant_and_activate_tower_spring_guardian(
			PET_ID,
			owner,
			registry,
			30000 + roll_index
		)
		_expect(accepted, "single-candidate first-pick fixture must grant through real runtime")
		var loadout := _runtime_loadout(runtime, PET_ID)
		_expect_first_pick_loadout_contract(loadout, "single-candidate seed %d" % roll_index)
		_expect(
			str(loadout.get("active_skill_id", "")) == str(active_candidates[0]),
			"single active candidate must be selected without assuming a two-entry pool"
		)
		seen_passive_ids[str(loadout.get("passive_skill_id", ""))] = true
		runtime.reset_for_tests()
	_expect(seen_passive_ids.size() > 1, "repeated private seeds must vary the random shared passive pick")


func _seed_old_companion_skill_state(
	runtime: Object,
	owner: Object,
	registry: Object,
	pet_id: String
) -> void:
	var snapshot: Dictionary = runtime.build_save_snapshot()
	var restored: bool = bool(runtime.restore_tower_spring_replace_rollback_snapshot({
		"save_snapshot": snapshot,
		"companion_skill_persistence": {
			"state_by_pet_id": {
				pet_id: {
					"trigger_count": 7,
					"slot_0": {"skill_id": "fixture", "cooldown": 4.5},
				},
			},
			"trigger_count": 7,
			"shared_cooldown": 2.5,
			"last_seen_stage": 4,
		},
	}, owner, registry))
	_expect(restored, "companion-skill rollback fixture must seed through the runtime owner")


func _old_guardian_forgotten(runtime: Object, snapshot: Dictionary, pet_id: String) -> bool:
	var loadouts: Dictionary = snapshot.get("lingpet_loadouts", {}) as Dictionary
	var guardian_run: Dictionary = snapshot.get("guardian_run_state", {}) as Dictionary
	var pets: Dictionary = guardian_run.get("pets", {}) as Dictionary
	var rollback_snapshot: Dictionary = runtime.build_tower_spring_replace_rollback_snapshot()
	var persistence: Dictionary = rollback_snapshot.get("companion_skill_persistence", {}) as Dictionary
	var state_by_pet_id: Dictionary = persistence.get("state_by_pet_id", {}) as Dictionary
	return not loadouts.has(pet_id) and not pets.has(pet_id) and not state_by_pet_id.has(pet_id)


func _loadout_contract(snapshot: Dictionary, pet_id: String) -> Dictionary:
	var loadouts: Dictionary = snapshot.get("lingpet_loadouts", {}) as Dictionary
	return _normalize_loadout(loadouts.get(pet_id, {}) as Dictionary)


func _loadout_contract_from_offer(offer: Dictionary) -> Dictionary:
	return _normalize_loadout(offer.get("loadout", {}) as Dictionary)


func _runtime_loadout(runtime: Object, pet_id: String) -> Dictionary:
	return _loadout_from_snapshot(runtime.get_snapshot(), pet_id)


func _loadout_from_snapshot(snapshot: Dictionary, pet_id: String) -> Dictionary:
	var loadouts: Dictionary = snapshot.get("lingpet_loadouts", {}) as Dictionary
	var loadout_value: Variant = loadouts.get(pet_id, {})
	return (loadout_value as Dictionary).duplicate(true) if loadout_value is Dictionary else {}


func _expect_first_pick_loadout_contract(loadout: Dictionary, label: String) -> void:
	var active_ids: Array = loadout.get("active_skill_ids", []) as Array
	var passive_ids: Array = loadout.get("passive_skill_ids", []) as Array
	var active_slot_count := int(loadout.get("active_slot_count", 0))
	var passive_slot_count := int(loadout.get("passive_slot_count", 0))
	var active_level := int(loadout.get("active_skill_level", 0))
	var passive_level := int(loadout.get("passive_skill_level", 0))
	_expect(active_ids.size() == 1, "%s must store exactly one active skill; actual=%d" % [label, active_ids.size()])
	_expect(passive_ids.size() == 1, "%s must store exactly one passive skill; actual=%d" % [label, passive_ids.size()])
	_expect(active_slot_count == 1, "%s must open one active slot; actual=%d" % [label, active_slot_count])
	_expect(passive_slot_count == 1, "%s must open one passive slot; actual=%d" % [label, passive_slot_count])
	_expect(active_level == 1, "%s active skill must always start at Lv.1; actual=%d" % [label, active_level])
	_expect(passive_level == 1, "%s passive skill must always start at Lv.1; actual=%d" % [label, passive_level])


func _expect_nonempty_loadout_contract(loadout: Dictionary, label: String) -> void:
	var active_ids: Array = loadout.get("active_skill_ids", []) as Array
	var passive_ids: Array = loadout.get("passive_skill_ids", []) as Array
	_expect(not active_ids.is_empty(), "%s must retain at least one active skill" % label)
	_expect(not passive_ids.is_empty(), "%s must retain at least one passive skill" % label)
	_expect(int(loadout.get("active_slot_count", 0)) > 0, "%s must retain an active slot" % label)
	_expect(int(loadout.get("passive_slot_count", 0)) > 0, "%s must retain a passive slot" % label)


func _passive_pool_ids(pet_id: String) -> Array[String]:
	var result: Array[String] = []
	for passive in LingpetCatalog.get_passive_skill_pool(pet_id):
		var passive_id := str(passive.get("id", "")).strip_edges()
		if not passive_id.is_empty():
			result.append(passive_id)
	return result


func _normalize_loadout(loadout: Dictionary) -> Dictionary:
	var result := {}
	for key in [
		"active_skill_id",
		"passive_skill_id",
		"active_skill_level",
		"passive_skill_level",
		"second_active_skill_id",
		"second_passive_skill_id",
		"second_active_skill_level",
		"second_passive_skill_level",
	]:
		result[key] = loadout.get(key, "" if str(key).ends_with("_id") else 0)
	return result


func _find_operation(actions: Array, operation: String) -> Dictionary:
	for action_value in actions:
		if not (action_value is Dictionary):
			continue
		var action := action_value as Dictionary
		var payload: Dictionary = action.get("payload", {}) as Dictionary
		if str(payload.get("operation", "")) == operation:
			return action
	return {}


func _find_action_by_id(actions: Array, action_id: String) -> Dictionary:
	for action_value in actions:
		if action_value is Dictionary and str((action_value as Dictionary).get("id", "")) == action_id:
			return action_value as Dictionary
	return {}


func _find_browse_candidate_excluding(actions: Array, excluded_pet_id: String) -> Dictionary:
	for action_value in actions:
		if not (action_value is Dictionary):
			continue
		var action := action_value as Dictionary
		var payload_value: Variant = action.get("payload", {})
		if not (payload_value is Dictionary):
			continue
		var payload := payload_value as Dictionary
		if (
			str(payload.get("operation", "")) == "browse_candidate"
			and str(payload.get("pet_id", "")) != excluded_pet_id
		):
			return action
	return {}


func _count_operation(actions: Array, operation: String) -> int:
	var count := 0
	for action_value in actions:
		if not (action_value is Dictionary):
			continue
		var payload_value: Variant = (action_value as Dictionary).get("payload", {})
		if payload_value is Dictionary and str((payload_value as Dictionary).get("operation", "")) == operation:
			count += 1
	return count


func _dispatch_key(
	controller: Object,
	keycode: int,
	owner: Object,
	registry: Object,
	module_getter: Callable
) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	controller.handle_unhandled_input(event, owner, registry, module_getter, {})


func _dispatch_pointer_motion(
	controller: Object,
	position: Vector2,
	owner: Object,
	registry: Object,
	module_getter: Callable
) -> void:
	var event := InputEventMouseMotion.new()
	event.position = position
	event.global_position = position
	controller.handle_unhandled_input(event, owner, registry, module_getter, {})


func _dispatch_pointer_button(
	controller: Object,
	position: Vector2,
	pressed: bool,
	owner: Object,
	registry: Object,
	module_getter: Callable
) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.global_position = position
	event.pressed = pressed
	controller.handle_unhandled_input(event, owner, registry, module_getter, {})


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

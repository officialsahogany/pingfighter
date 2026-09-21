extends SceneTree

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const MythicItemCatalog := preload("res://scripts/items/mythic_item_catalog.gd")
const PerkConversionFlags := preload(
	"res://scripts/characters/perk_conversion_flags.gd"
)
const MythicItemActivationEffectRuntime := preload(
	"res://scripts/items/mythic_item_activation_effect_runtime.gd"
)
const MythicItemRuntime := preload("res://scripts/items/mythic_item_runtime.gd")
const RuntimePerkCatalog := preload(
	"res://scripts/characters/runtime_perk_catalog.gd"
)
const RuntimePerkMuhonWaiverPolicy := preload(
	"res://scripts/characters/runtime_perk_muhon_waiver_policy.gd"
)
const RuntimePerkState := preload(
	"res://scripts/characters/runtime_perk_state.gd"
)
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerAscentTrainingOfferBuilder := preload(
	"res://scripts/tower_ascent/tower_ascent_training_offer_builder.gd"
)
const TowerAscentUnlockFilter := preload(
	"res://scripts/tower_ascent/tower_ascent_unlock_filter.gd"
)
const TowerRewardPickLocalization := preload(
	"res://scripts/tower_ascent/tower_reward_pick_localization.gd"
)
const TowerRewardPickState := preload(
	"res://scripts/tower_ascent/tower_reward_pick_state.gd"
)

const SAMPLE_COUNT := 5000
const RATE_TOLERANCE := 0.03
const REMOVED_ROUTE_ENV := "FEEDBACK19_CD_REMOVED_ROUTE_RED"

var _failures: Array[String] = []
var _removed_route_fixture := false


class FakeRegistry:
	extends RefCounted
	var instances: Dictionary = {}

	func get_instance(key: String) -> Variant:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Variant:
		return instances.get(key, null)


class FakeOwner:
	extends RefCounted
	var values: Dictionary = {
		"selected_character_type": "smasher",
		"special_gauge_max": 500.0,
		"player_paddle_width": 155.0,
		"player_paddle_height": 50.0,
		"player_pos": Vector2(302.5, 700.0),
	}

	func _get(property: StringName) -> Variant:
		return values.get(str(property), null)

	func _set(property: StringName, value: Variant) -> bool:
		values[str(property)] = value
		return true


class FakeUnlockStore:
	extends RefCounted

	func is_unlocked(_content_type: String, _content_id: String) -> bool:
		return true


class FakeMythicItemRuntime:
	extends RefCounted
	var activation_starts: Array = []

	func refresh_runtime_perk_scaling(
		_owner: Object = null,
		_registry: Object = null
	) -> void:
		pass

	# 객체가 아니라 instance id 를 보관한다: registry.instances 가 이 fake 를 들고 있어
	# 객체를 잡으면 RefCounted 순환으로 종료 시 ObjectDB 누수(RED)가 난다.
	func start_activation_effect(owner: Object = null, registry: Object = null) -> void:
		activation_starts.append({
			"owner_id": owner.get_instance_id() if owner != null else 0,
			"registry_id": registry.get_instance_id() if registry != null else 0,
		})


class FakeGameAudio:
	extends RefCounted
	var megingjord_plays := 0

	func play_megingjord() -> void:
		megingjord_plays += 1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_removed_route_fixture = OS.get_environment(REMOVED_ROUTE_ENV) == "1"
	var conversion_was_enabled := PerkConversionFlags.is_enabled()
	PerkConversionFlags.debug_set_enabled(true)
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	_verify_named_rate_and_opportunity_lock()
	_verify_payment_opportunity_save_restore_lock()
	_verify_no_owned_control_and_retired_extra_pick()
	_verify_node_scoped_single_use_rate()
	_verify_zero_balance_probe_lock()
	_verify_three_production_payment_paths()
	_verify_live_victory_prepare_path()
	_verify_real_mythic_runtime_activation_effect()
	_verify_seven_locale_tooltip_copy()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	PerkConversionFlags.debug_set_enabled(conversion_was_enabled)
	LanguageSettings.set_test_locale_override("")
	if _failures.is_empty():
		print("feedback19_cd_samjaegaemun_muhon_waiver_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	if _removed_route_fixture:
		print("feedback19_cd_removed_route: RED failures=%d" % _failures.size())
	quit(1)


func _verify_named_rate_and_opportunity_lock() -> void:
	var policy := RuntimePerkMuhonWaiverPolicy.new()
	var waived_count := 0
	for sample_index in range(SAMPLE_COUNT):
		var receipt: Dictionary = policy.resolve(
			true,
			731,
			"seeded-payment-%d" % sample_index,
			3
		)
		waived_count += int(bool(receipt.get("waived", false)))
	var observed_rate := float(waived_count) / float(SAMPLE_COUNT)
	var expected_rate := RuntimePerkMuhonWaiverPolicy.WAIVER_CHANCE_PERCENT / 100.0
	_expect(
		absf(observed_rate - expected_rate) <= RATE_TOLERANCE,
		"seeded repeated trials must stay near the named waiver rate: %.4f" % observed_rate
	)
	var winning_seed := _find_seed("locked-winning-payment", 3, true)
	var locked_policy := RuntimePerkMuhonWaiverPolicy.new()
	var first := locked_policy.resolve(true, winning_seed, "locked-winning-payment", 3)
	var second := locked_policy.resolve(true, winning_seed, "locked-winning-payment", 7)
	_expect(
		bool(first.get("waived", false))
		and bool(second.get("waived", false))
		and int(second.get("base_cost", -1)) == 7
		and int(second.get("effective_cost", -1)) == 0
		and int(first.get("roll_bucket", -1)) == int(second.get("roll_bucket", -2))
		and int(locked_policy.get_debug_snapshot().get("roll_count", -1)) == 1,
		"one winning payment opportunity must retain one cached roll even if quoted cost changes"
	)
	var losing_seed := _find_seed("locked-losing-payment", 3, false)
	var losing_policy := RuntimePerkMuhonWaiverPolicy.new()
	var miss_first := losing_policy.resolve(true, losing_seed, "locked-losing-payment", 3)
	var miss_second := losing_policy.resolve(true, losing_seed, "locked-losing-payment", 3)
	_expect(
		not bool(miss_first.get("waived", true))
		and miss_first == miss_second
		and int(losing_policy.get_debug_snapshot().get("roll_count", -1)) == 1,
		"one failed payment opportunity must not reroll into a later success"
	)


func _verify_no_owned_control_and_retired_extra_pick() -> void:
	var runtime := RuntimePerkState.new()
	var no_owned: Dictionary = runtime.resolve_samjaegaemun_muhon_waiver(
		17,
		"no-owned-control",
		3
	)
	_expect(
		not bool(no_owned.get("eligible", true))
		and not bool(no_owned.get("waived", true))
		and int(no_owned.get("effective_cost", -1)) == 3
		and int(runtime.get_samjaegaemun_muhon_waiver_debug_snapshot().get(
			"roll_count",
			-1
		)) == 0,
		"not owning Samjaegaemun must produce zero waiver rolls and zero waivers"
	)
	var mythic_runtime_source := FileAccess.get_file_as_string(
		"res://scripts/items/mythic_item_runtime.gd"
	)
	var legacy_helper_source := FileAccess.get_file_as_string(
		"res://scripts/items/mythic_item_perk_choice_runtime.gd"
	)
	var roll_catalog_source := FileAccess.get_file_as_string(
		"res://scripts/items/mythic_item_catalog_roll_definitions.gd"
	)
	_expect(
		not runtime.is_samjaegaemun_muhon_waiver_eligible(3)
		and mythic_runtime_source.find("megingjord_extra_pick") < 0
		and mythic_runtime_source.find("try_after_perk_choice") < 0
		and legacy_helper_source.find("extra_pick") < 0
		and roll_catalog_source.find("MEGINGJORD_ROLL_OPTIONS") < 0
		and roll_catalog_source.find("extra_pick_chance") < 0,
		"the retired chained extra-choice runtime, state, and roll option must stay removed"
	)


func _verify_payment_opportunity_save_restore_lock() -> void:
	var runtime := _owned_runtime()
	var opportunity_id := "save-locked-winning-payment"
	var seed := _find_seed(opportunity_id, 3, true)
	var first: Dictionary = runtime.resolve_samjaegaemun_muhon_waiver(
		seed,
		opportunity_id,
		3
	)
	var restored := RuntimePerkState.new()
	var restore_result: Dictionary = restored.apply_unlock_save_snapshot(
		runtime.build_unlock_save_snapshot()
	)
	var second: Dictionary = restored.resolve_samjaegaemun_muhon_waiver(
		seed,
		opportunity_id,
		7
	)
	_expect(
		bool(restore_result.get("restored", false))
		and bool(first.get("waived", false))
		and bool(second.get("waived", false))
		and int(first.get("roll_bucket", -1)) == int(second.get("roll_bucket", -2))
		and int(second.get("base_cost", -1)) == 7
		and int(second.get("effective_cost", -1)) == 0
		and int(restored.get_samjaegaemun_muhon_waiver_debug_snapshot().get(
			"roll_count",
			-1
		)) == 1,
		"run save restore must preserve the one-roll payment opportunity receipt"
	)


# 사용자 결정(2026-09-16): 노드당 1회가 아니라 결제마다 독립 굴림. 같은 결제 id 는 같은 결과(재굴림 불가).
func _verify_node_scoped_single_use_rate() -> void:
	var waived_payment_count := 0
	var payment_count := 0
	var nodes_with_two_or_more := 0
	for seed in range(1, SAMPLE_COUNT + 1):
		var policy := RuntimePerkMuhonWaiverPolicy.new()
		var node_waivers := 0
		var payment_ids: Array[String] = [
			"node-%d:reward_pick:slot_0" % seed,
			"node-%d:reward_pick:slot_1" % seed,
			"node-%d:reward_pick:slot_2" % seed,
			"node-%d:reward_pick:slot_3" % seed,
			"node-%d:reward_pick:reroll_1:slot_0" % seed,
			"node-%d:reward_pick:reroll_1:slot_1" % seed,
			"node-%d:reward_pick:upgrade_0" % seed,
			"node-%d:training:choice_a" % seed,
		]
		for payment_id: String in payment_ids:
			var first_preview: Dictionary = policy.preview(true, seed, payment_id, payment_id, 3)
			var retry_preview: Dictionary = policy.preview(true, seed, payment_id, payment_id, 3)
			_expect(
				bool(first_preview.get("waived", false)) == bool(retry_preview.get("waived", false)),
				"the same payment id must preview the same result before commit (no re-roll)"
			)
			var receipt: Dictionary = policy.commit(seed, first_preview)
			var after_commit: Dictionary = policy.preview(true, seed, payment_id, payment_id, 3)
			_expect(
				bool(after_commit.get("waived", false)) == bool(receipt.get("waived", false))
				and bool(after_commit.get("opportunity_consumed", false)),
				"a committed payment keeps its own result and is consumed"
			)
			node_waivers += int(bool(receipt.get("waived", false)))
			payment_count += 1
		waived_payment_count += node_waivers
		nodes_with_two_or_more += int(node_waivers >= 2)
		_expect(
			int(policy.get_debug_snapshot().get("roll_count", -1)) == payment_ids.size(),
			"every payment in a node rolls once (%d)" % int(policy.get_debug_snapshot().get("roll_count", -1))
		)
	var observed_rate := float(waived_payment_count) / float(payment_count)
	var expected_rate := RuntimePerkMuhonWaiverPolicy.WAIVER_CHANCE_PERCENT / 100.0
	_expect(
		absf(observed_rate - expected_rate) <= RATE_TOLERANCE,
		"per-payment waiver rate must stay at the named contract: %.4f" % observed_rate
	)
	_expect(
		nodes_with_two_or_more > SAMPLE_COUNT / 4,
		"many nodes waive two or more payments (no node-scoped single use): %d" % nodes_with_two_or_more
	)
	print(
		(
			"feedback19_cd_per_payment_rate: samples=%d payments=%d observed=%.4f "
			+ "nodes_with_2plus=%d"
		) % [SAMPLE_COUNT, payment_count, observed_rate, nodes_with_two_or_more]
	)


func _verify_zero_balance_probe_lock() -> void:
	var runtime := _owned_runtime()
	var registry := _registry_for(runtime)
	var flow := _payment_flow(
		runtime,
		registry,
		17,
		"feedback19-zero-probe-run",
		"feedback19-zero-probe",
		0
	)
	var state := TowerRewardPickState.new()
	state.set("_flow_owner", flow)
	state.set("_runtime_state", runtime)
	state.set("_registry", registry)
	state.set("_owner", FakeOwner.new())
	state.choices.assign([
		_reward_choice("zero_0", 0),
		_reward_choice("zero_1", 0),
		_reward_choice("zero_2", 0),
		_reward_choice("zero_3", 0),
	])
	state.spent_flags.assign([false, false, false, false])
	state.active = true
	var view_model: Dictionary = state.build_view_model()
	var visible_choices: Array = view_model.get("choices", [])
	for slot_index in range(4):
		state.call("_purchase", slot_index)
		flow.apply_reward_pick_purchase(
			slot_index,
			_reward_choice("direct_zero_%d" % slot_index, 0),
			1,
			Callable(self, "_accept_effect")
		)
		flow.apply_reward_pick_purchase(
			slot_index,
			_reward_choice("direct_zero_reroll_%d" % slot_index, 1),
			1,
			Callable(self, "_accept_effect"),
			Callable(),
			1
		)
	var disabled_count := 0
	for choice_value: Variant in visible_choices:
		if choice_value is Dictionary and not bool(
			(choice_value as Dictionary).get("reward_pick_enabled", true)
		):
			disabled_count += 1
	_expect(
		disabled_count == 4
		and flow.get_reward_pick_history().is_empty()
		and int(runtime.get_samjaegaemun_muhon_waiver_debug_snapshot().get(
			"roll_count",
			-1
		)) == 0
		and bool(state.call("_has_no_affordable_unspent_card")),
		"zero Muhon must disable all four slots, auto-finish eligibility, and consume no roll"
	)
	runtime.runtime_skill_levels["common_swiftness"] = 1
	var upgrade_state := TowerRewardPickState.new()
	upgrade_state.set("_flow_owner", flow)
	upgrade_state.set("_runtime_state", runtime)
	upgrade_state.set("_registry", registry)
	upgrade_state.set("_owner", FakeOwner.new())
	upgrade_state.set("_catalog", RuntimePerkCatalog.new())
	upgrade_state.set("_upgrade_perk_id", "common_swiftness")
	upgrade_state.set("_mode", "upgrade")
	var upgrade_model: Dictionary = upgrade_state.call("_build_upgrade_modal_model")
	for upgrade_sequence in range(4):
		flow.apply_reward_pick_upgrade(
			upgrade_sequence,
			{"id": "common_swiftness"},
			2,
			3,
			Callable(self, "_accept_effect")
		)
	_expect(
		not bool(upgrade_model.get("confirm_enabled", true))
		and int(runtime.get_samjaegaemun_muhon_waiver_debug_snapshot().get(
			"roll_count",
			-1
		)) == 0,
		"zero Muhon upgrade must keep confirm disabled and consume no roll"
	)
	print(
		"feedback19_cd_r2_zero_probe: cards=4 reroll_slots=4 upgrade=blocked "
		+ "roll_count=0"
	)


func _verify_three_production_payment_paths() -> void:
	_verify_reward_card_payment_path()
	_verify_upgrade_payment_path()
	_verify_training_payment_path()
	print(
		"feedback19_cd_r2_payment_seal: charged_reverse=reward+upgrade+training "
		+ "effect_rejection_consumes_roll=false"
	)


func _verify_reward_card_payment_path() -> void:
	var runtime := _owned_runtime()
	var registry := _registry_for(runtime)
	var resolution_root := "feedback19-reward"
	# 결제마다 굴림: 기회 id = 결제 id(슬롯 0, 세대 0).
	var opportunity_id := "%s:reward_pick:slot_0" % resolution_root
	var seed := _find_seed(opportunity_id, 3, true)
	var flow := _payment_flow(runtime, registry, seed, "feedback19-reward-run", resolution_root)
	var state := TowerRewardPickState.new()
	var choice := {
		"id": "tower_bag_expansion",
		"name": "가방확장",
		"reward_pick_kind": "bag_expansion",
		"reward_pick_cost": 3,
		"reward_pick_offer_generation": 0,
	}
	state.set("_flow_owner", flow)
	state.set("_runtime_state", runtime)
	state.set("_registry", registry)
	state.set("_owner", FakeOwner.new())
	state.choices.assign([choice])
	state.spent_flags.assign([false])
	state.active = true
	var view_model: Dictionary = {}
	for _draw_index in range(4):
		view_model = state.build_view_model()
	var visible_choice: Dictionary = (view_model.get("choices", []) as Array)[0]
	_expect(
		int(visible_choice.get("reward_pick_cost", -1)) == 3
		and bool(visible_choice.get("reward_pick_enabled", false))
		and str(visible_choice.get("reward_pick_price_text", ""))
		== TowerRewardPickLocalization.text("price", {"amount": 3})
		and not bool(visible_choice.get("reward_pick_muhon_waived", false))
		and int(runtime.get_samjaegaemun_muhon_waiver_debug_snapshot().get(
			"roll_count",
			-1
		)) == 0,
		"victory reward redraws must show the listed price without consuming or exposing a roll"
	)
	state.call("_purchase", 0)
	var history: Array[Dictionary] = flow.get_reward_pick_history()
	var record: Dictionary = history[0] if history.size() == 1 else {}
	_expect(
		state.spent_flags[0]
		and int(flow.get_run_state_snapshot().get("muhon", -1)) == 3
		and int(record.get("base_cost", -1)) == 3
		and int(record.get("cost", -1)) == 0
		and bool(record.get("muhon_waived", false))
		and int(runtime.get_samjaegaemun_muhon_waiver_debug_snapshot().get(
			"roll_count",
			-1
		)) == 1
		and _latest_activation_event_kind(runtime) == "reward_pick_purchase"
		and str(state.get("_status_text"))
		== TowerRewardPickLocalization.text("samjaegaemun_waiver_receipt"),
		"victory reward purchase must commit its effect with zero Muhon and visible feedback"
	)

	var grouped_runtime := _owned_runtime()
	var grouped_registry := _registry_for(grouped_runtime)
	var grouped_root := "feedback19-reward-group"
	# 슬롯 0 은 면제, 슬롯 1 은 비면제인 시드를 골라 결제마다 독립 굴림임을 본다.
	var grouped_seed := 0
	for candidate_seed in range(1, 10000):
		var probe := RuntimePerkMuhonWaiverPolicy.new()
		var slot0 := bool(probe.resolve(true, candidate_seed, "%s:reward_pick:slot_0" % grouped_root, 1).get("waived", false))
		var slot1 := bool(probe.resolve(true, candidate_seed, "%s:reward_pick:slot_1" % grouped_root, 1).get("waived", false))
		if slot0 and not slot1:
			grouped_seed = candidate_seed
			break
	_expect(grouped_seed > 0, "grouped fixture must find a seed with slot 0 waived and slot 1 charged")
	var grouped_expected_waivers := 0
	var grouped_probe := RuntimePerkMuhonWaiverPolicy.new()
	for expected_id in ["%s:reward_pick:slot_0" % grouped_root, "%s:reward_pick:slot_1" % grouped_root, "%s:reward_pick:slot_2" % grouped_root, "%s:reward_pick:slot_3" % grouped_root, "%s:reward_pick:reroll_1:slot_0" % grouped_root]:
		grouped_expected_waivers += int(bool(grouped_probe.resolve(true, grouped_seed, expected_id, 1).get("waived", false)))
	var grouped_flow := _payment_flow(
		grouped_runtime,
		grouped_registry,
		grouped_seed,
		"feedback19-reward-group-run",
		grouped_root,
		8
	)
	for slot_index in range(4):
		grouped_flow.apply_reward_pick_purchase(
			slot_index,
			_reward_choice("group_%d" % slot_index, 0),
			1,
			Callable(self, "_accept_effect"),
			Callable(),
			0
		)
	grouped_flow.apply_reward_pick_purchase(
		0,
		_reward_choice("group_reroll", 1),
		1,
		Callable(self, "_accept_effect"),
		Callable(),
		1
	)
	var grouped_history: Array[Dictionary] = grouped_flow.get_reward_pick_history()
	var grouped_waivers := 0
	for grouped_record: Dictionary in grouped_history:
		grouped_waivers += int(bool(grouped_record.get("muhon_waived", false)))
	_expect(
		grouped_history.size() == 5
		and grouped_waivers == grouped_expected_waivers
		and grouped_waivers >= 1
		and grouped_waivers < 5
		and int(grouped_flow.get_run_state_snapshot().get("muhon", -1)) == 8 - (5 - grouped_waivers)
		and int(grouped_runtime.get_samjaegaemun_muhon_waiver_debug_snapshot().get(
			"roll_count",
			-1
		)) == 5,
		"four reward slots and a reroll generation each roll their own waiver (waived %d of 5, expected %d)" % [grouped_waivers, grouped_expected_waivers]
	)

	var charged_runtime := _owned_runtime()
	var charged_registry := _registry_for(charged_runtime)
	var charged_root := "feedback19-reward-charged"
	var charged_seed := _find_seed(
		"%s:reward_pick:slot_0" % charged_root,
		3,
		false
	)
	var charged_flow := _payment_flow(
		charged_runtime,
		charged_registry,
		charged_seed,
		"feedback19-reward-charged-run",
		charged_root,
		3
	)
	var charged_result: Dictionary = charged_flow.apply_reward_pick_purchase(
		0,
		_reward_choice("charged_reward", 0),
		3,
		Callable(self, "_accept_effect")
	)
	_expect(
		bool(charged_result.get("applied", false))
		and not bool(charged_result.get("muhon_waived", true))
		and int(charged_flow.get_run_state_snapshot().get("muhon", -1)) == 0,
		"non-waived reward payment must charge its full listed Muhon cost"
	)

	var rejected_runtime := _owned_runtime()
	var rejected_registry := _registry_for(rejected_runtime)
	var rejected_root := "feedback19-reward-effect-rejected"
	var rejected_seed := _find_seed(
		"%s:reward_pick:slot_0" % rejected_root,
		3,
		true
	)
	var rejected_flow := _payment_flow(
		rejected_runtime,
		rejected_registry,
		rejected_seed,
		"feedback19-reward-effect-rejected-run",
		rejected_root,
		3
	)
	var rejected_result: Dictionary = rejected_flow.apply_reward_pick_purchase(
		0,
		_reward_choice("effect_rejected", 0),
		3,
		Callable(self, "_reject_effect")
	)
	var retried_result: Dictionary = rejected_flow.apply_reward_pick_purchase(
		0,
		_reward_choice("effect_retried", 0),
		3,
		Callable(self, "_accept_effect")
	)
	_expect(
		not bool(rejected_result.get("applied", true))
		and bool(retried_result.get("applied", false))
		and bool(retried_result.get("muhon_waived", false))
		and int(rejected_runtime.get_samjaegaemun_muhon_waiver_debug_snapshot().get(
			"roll_count",
			-1
		)) == 1,
		"effect rejection must consume no roll; only the successful retry commits it"
	)


func _verify_upgrade_payment_path() -> void:
	var runtime := _owned_runtime()
	runtime.runtime_skill_levels["common_swiftness"] = 1
	var registry := _registry_for(runtime)
	var resolution_root := "feedback19-upgrade"
	var opportunity_id := "%s:reward_pick:upgrade_0" % resolution_root
	var seed := _find_seed(opportunity_id, 3, true)
	var flow := _payment_flow(runtime, registry, seed, "feedback19-upgrade-run", resolution_root)
	var state := TowerRewardPickState.new()
	state.set("_flow_owner", flow)
	state.set("_runtime_state", runtime)
	state.set("_registry", registry)
	state.set("_owner", FakeOwner.new())
	state.set("_catalog", RuntimePerkCatalog.new())
	state.set("_upgrade_perk_id", "common_swiftness")
	state.set("_mode", "upgrade")
	var model: Dictionary = {}
	for _draw_index in range(4):
		model = state.call("_build_upgrade_modal_model")
	_expect(
		int(model.get("cost", -1)) == 3
		and bool(model.get("confirm_enabled", false))
		and str(model.get("cost_text", ""))
		== TowerRewardPickLocalization.text("upgrade_cost", {"amount": 3})
		and not bool(model.get("muhon_waived", false))
		and int(runtime.get_samjaegaemun_muhon_waiver_debug_snapshot().get(
			"roll_count",
			-1
		)) == 0,
		"upgrade redraws must show the listed price and keep the payment roll unopened"
	)
	state.call("_try_purchase_upgrade")
	var history: Array[Dictionary] = flow.get_reward_pick_history()
	var record: Dictionary = history[0] if history.size() == 1 else {}
	_expect(
		int(runtime.runtime_skill_levels.get("common_swiftness", 0)) == 2
		and int(flow.get_run_state_snapshot().get("muhon", -1)) == 3
		and str(record.get("choice_kind", "")) == "upgrade"
		and int(record.get("base_cost", -1)) == 3
		and int(record.get("cost", -1)) == 0
		and bool(record.get("muhon_waived", false))
		and int(runtime.get_samjaegaemun_muhon_waiver_debug_snapshot().get(
			"roll_count",
			-1
		)) == 1
		and _latest_activation_event_kind(runtime) == "reward_pick_upgrade"
		and str(state.get("_status_text"))
		== TowerRewardPickLocalization.text("samjaegaemun_waiver_receipt"),
		"upgrade must apply its target level with a journaled zero-Muhon waiver"
	)

	var charged_runtime := _owned_runtime()
	var charged_registry := _registry_for(charged_runtime)
	var charged_root := "feedback19-upgrade-charged"
	var charged_seed := _find_seed(
		"%s:reward_pick:upgrade_0" % charged_root,
		3,
		false
	)
	var charged_flow := _payment_flow(
		charged_runtime,
		charged_registry,
		charged_seed,
		"feedback19-upgrade-charged-run",
		charged_root,
		3
	)
	var charged_result: Dictionary = charged_flow.apply_reward_pick_upgrade(
		0,
		{"id": "common_swiftness"},
		2,
		3,
		Callable(self, "_accept_effect")
	)
	_expect(
		bool(charged_result.get("applied", false))
		and not bool(charged_result.get("muhon_waived", true))
		and int(charged_flow.get_run_state_snapshot().get("muhon", -1)) == 0,
		"non-waived upgrade payment must charge its full listed Muhon cost"
	)


func _verify_training_payment_path() -> void:
	var runtime := _owned_runtime()
	var registry := _registry_for(runtime)
	var run_id := "feedback19-training-run"
	var node_id := "feedback19-training-node"
	var owner := FakeOwner.new()
	var offer_builder := TowerAscentTrainingOfferBuilder.new()
	var seed := 0
	var offer: Dictionary = {}
	var choice: Dictionary = {}
	var action_id := ""
	for candidate_seed in range(1, 10000):
		var candidate_offer: Dictionary = offer_builder.build_offer(
			node_id,
			candidate_seed,
			owner,
			registry,
			TowerAscentTrainingOfferBuilder.OFFER_KIND_TRAINING
		)
		var candidate_choices: Array = candidate_offer.get("stat_choices", [])
		if candidate_choices.is_empty():
			continue
		var candidate_choice: Dictionary = candidate_choices[0]
		var candidate_action_id := "training_stat:%s" % str(
			candidate_choice.get("id", "")
		)
		var opportunity_id := "%s:%s:%s:0" % [
			run_id,
			node_id,
			candidate_action_id,
		]
		var policy := RuntimePerkMuhonWaiverPolicy.new()
		if bool(policy.resolve(true, candidate_seed, opportunity_id, 1).get(
			"waived",
			false
		)):
			seed = candidate_seed
			offer = candidate_offer
			choice = candidate_choice
			action_id = candidate_action_id
			break
	_expect(
		seed > 0 and not offer.is_empty() and not choice.is_empty(),
		"training waiver fixture must find one seeded production offer"
	)
	var zero_runtime := _owned_runtime()
	var zero_registry := _registry_for(zero_runtime)
	var zero_flow := TowerAscentFlowOwner.new()
	zero_flow.set("_active", true)
	zero_flow.set("_phase", 1)
	zero_flow.set("_node_modal_kind", "training")
	zero_flow.set("_current_node_id", node_id)
	zero_flow.set("_map_seed", seed)
	zero_flow.set("_active_owner", owner)
	zero_flow.set("_active_registry", zero_registry)
	_expect(
		zero_flow.get("_run_state").begin("feedback19-training-zero-run", {"muhon": 0}),
		"zero-Muhon training fixture must begin"
	)
	zero_flow.set("_generated_training_offers", [offer])
	var zero_action: Dictionary = zero_flow.call(
		"_build_training_action",
		"stat",
		choice,
		1,
		{"muhon": 0}
	)
	var zero_prepared: Dictionary = zero_flow.call(
		"_prepare_training_timing_action",
		action_id
	)
	var zero_execute: Dictionary = zero_flow.call("_execute_training_action", action_id)
	_expect(
		not bool(zero_action.get("enabled", true))
		and str(zero_action.get("disabled_reason", "")) == "insufficient_muhon"
		and not bool(zero_prepared.get("prepared", true))
		and not bool(zero_execute.get("accepted", true))
		and int(zero_runtime.get_samjaegaemun_muhon_waiver_debug_snapshot().get(
			"roll_count",
			-1
		)) == 0,
		"zero Muhon training display, prepare, and execute paths must consume no roll"
	)
	var flow := TowerAscentFlowOwner.new()
	flow.set("_active", true)
	flow.set("_phase", 1)
	flow.set("_node_modal_kind", "training")
	flow.set("_current_node_id", node_id)
	flow.set("_map_seed", seed)
	flow.set("_active_owner", owner)
	flow.set("_active_registry", registry)
	_expect(
		flow.get("_run_state").begin(run_id, {"muhon": 1}),
		"training waiver fixture must begin with the listed Muhon cost"
	)
	flow.set("_generated_training_offers", [offer])
	var action: Dictionary = {}
	for _draw_index in range(4):
		action = flow.call(
			"_build_training_action",
			"stat",
			choice,
			1,
			{"muhon": 1}
		)
	_expect(
		bool(action.get("enabled", false))
		and int(action.get("cost", -1)) == 1
		and not bool(action.get("muhon_waived", false))
		and str(action.get("cost_text", "")).contains("무혼")
		and int(runtime.get_samjaegaemun_muhon_waiver_debug_snapshot().get(
			"roll_count",
			-1
		)) == 0,
		"training redraws must show the listed price without consuming or exposing a roll"
	)
	var prepared: Dictionary = flow.call("_prepare_training_timing_action", action_id)
	_expect(
		bool(prepared.get("prepared", false))
		and int(runtime.get_samjaegaemun_muhon_waiver_debug_snapshot().get(
			"roll_count",
			-1
		)) == 0,
		"opening the timing interaction must not consume the payment roll"
	)
	var result: Dictionary = flow.call(
		"_execute_training_action",
		action_id,
		str(prepared.get("node_resolution_id", "")),
		{"judgment_kind": "base", "target_roll_count": 1}
	)
	var history: Array[Dictionary] = flow.get_training_history()
	var record: Dictionary = history[0] if history.size() == 1 else {}
	_expect(
		bool(result.get("applied", false))
		and int(flow.get_run_state_snapshot().get("muhon", -1)) == 1
		and int(record.get("base_cost", -1)) == 1
		and int(record.get("cost", -1)) == 0
		and bool(record.get("muhon_waived", false))
		and int(runtime.get_samjaegaemun_muhon_waiver_debug_snapshot().get(
			"roll_count",
			-1
		)) == 1
		and _latest_activation_event_kind(runtime) == "training_choice"
		and str(result.get("message", "")).contains("삼재개문 발동"),
		(
			"training transaction must grant the selected training with a visible "
			+ "zero-Muhon receipt: result=%s record=%s" % [result, record]
		)
	)
	var training_mythic: FakeMythicItemRuntime = registry.instances["mythic_item_runtime"]
	_expect(
		training_mythic.activation_starts.size() == 1
		and int((training_mythic.activation_starts[0] as Dictionary).get("owner_id", 0)) == owner.get_instance_id()
		and int((training_mythic.activation_starts[0] as Dictionary).get("registry_id", 0)) == registry.get_instance_id(),
		"waived training choice must start the activation effect once with the node-modal owner and registry"
	)

	var charged_runtime := _owned_runtime()
	var charged_registry := _registry_for(charged_runtime)
	var charged_run_id := "feedback19-training-charged-run"
	# 결제마다 굴림: 같은 첫 선택이 나오는 시드 중 그 결제 id 가 비면제인 시드를 고른다(오퍼는 시드에 묶임).
	var charged_seed := 0
	var charged_offer: Dictionary = {}
	for candidate_seed in range(1, 10000):
		var candidate_offer: Dictionary = offer_builder.build_offer(
			node_id,
			candidate_seed,
			owner,
			registry,
			TowerAscentTrainingOfferBuilder.OFFER_KIND_TRAINING
		)
		var candidate_choices: Array = candidate_offer.get("stat_choices", [])
		if candidate_choices.is_empty() or "training_stat:%s" % str((candidate_choices[0] as Dictionary).get("id", "")) != action_id:
			continue
		var charged_policy := RuntimePerkMuhonWaiverPolicy.new()
		if not bool(charged_policy.resolve(true, candidate_seed, "%s:%s:%s:0" % [charged_run_id, node_id, action_id], 1).get("waived", false)):
			charged_seed = candidate_seed
			charged_offer = candidate_offer
			break
	_expect(charged_seed > 0, "charged training fixture must find a non-waived seed with the same first choice")
	var charged_flow := TowerAscentFlowOwner.new()
	charged_flow.set("_active", true)
	charged_flow.set("_phase", 1)
	charged_flow.set("_node_modal_kind", "training")
	charged_flow.set("_current_node_id", node_id)
	charged_flow.set("_map_seed", charged_seed)
	charged_flow.set("_active_owner", owner)
	charged_flow.set("_active_registry", charged_registry)
	_expect(
		charged_flow.get("_run_state").begin(charged_run_id, {"muhon": 1}),
		"charged training fixture must begin with its listed Muhon cost"
	)
	charged_flow.set("_generated_training_offers", [charged_offer])
	var charged_prepared: Dictionary = charged_flow.call(
		"_prepare_training_timing_action",
		action_id
	)
	var charged_result: Dictionary = charged_flow.call(
		"_execute_training_action",
		action_id,
		str(charged_prepared.get("node_resolution_id", "")),
		{"judgment_kind": "base", "target_roll_count": 1}
	)
	_expect(
		bool(charged_prepared.get("prepared", false))
		and bool(charged_result.get("applied", false))
		and not bool(charged_result.get("muhon_waived", true))
		and int(charged_flow.get_run_state_snapshot().get("muhon", -1)) == 0,
		"non-waived training payment must charge its full listed Muhon cost"
	)


# 실전 승리 결제 경로 씰 (2026-09-22). 위 _payment_flow 픽스처는 _active_registry 를 직접
# 대입하므로 "실전에서 그 레지스트리가 비어 있다" 는 축을 보지 못했고, 실제로는 착지 이후
# 삼재개문이 보상 카드·강화 결제에서 한 번도 굴려지지 않았다. 실전 순서는
# prepare_vertical_slice_combat -> _reset_runtime_state(_active_registry = null) -> 보상 카드이므로,
# 결제 헬퍼는 준비 시점에 빌린 배틀 레지스트리(_prepared_battle_registry)로 폴백해야 한다.
func _verify_live_victory_prepare_path() -> void:
	var seed_count := 24
	var card_eligible := 0
	var card_waived := 0
	var upgrade_eligible := 0
	var upgrade_waived := 0
	var registry_empty_after_prepare := 0
	for seed in range(1, seed_count + 1):
		var runtime := _owned_runtime()
		var registry := _registry_for(runtime)
		var flow := TowerAscentFlowOwner.new()
		var prepared := bool(flow.prepare_vertical_slice_combat(FakeOwner.new(), {
			"registry": registry,
			"run_id": "feedback19-live-victory-%d" % seed,
			"current_stage": 1,
			"map_seed": seed,
			"run_state": {"muhon": 4, "gold": 0, "chance_gems": 0},
		}))
		_expect(
			prepared,
			"live victory fixture must prepare through prepare_vertical_slice_combat (seed %d)" % seed
		)
		if not prepared:
			continue
		# 이 씰이 덮는 축: 준비 직후 _active_registry 는 비어 있어야 실전 상태다. 여기서 RED 가
		# 나면 prepare 계약이 바뀐 것이므로 씰 축을 다시 잡아라(폴백 자체는 그대로 필요할 수 있다).
		registry_empty_after_prepare += int(flow.get("_active_registry") == null)
		var purchase: Dictionary = flow.apply_reward_pick_purchase(
			0,
			_reward_choice("tower_bag_expansion", 0),
			1,
			Callable(self, "_accept_effect"),
			Callable(),
			0
		)
		var purchase_waiver: Dictionary = purchase.get("muhon_waiver", {})
		var purchase_waived := bool(purchase.get("muhon_waived", false))
		card_eligible += int(bool(purchase_waiver.get("eligible", false)))
		card_waived += int(purchase_waived)
		var expected_after_purchase := 4 if purchase_waived else 3
		_expect(
			bool(purchase.get("applied", false))
			and int(flow.get_run_state_snapshot().get("muhon", -1)) == expected_after_purchase,
			"live reward-card payment must charge 0 when waived and the listed cost otherwise (seed %d)" % seed
		)
		var upgrade: Dictionary = flow.apply_reward_pick_upgrade(
			0,
			{"id": "common_swiftness"},
			2,
			1,
			Callable(self, "_accept_effect")
		)
		var upgrade_waiver: Dictionary = upgrade.get("muhon_waiver", {})
		var upgrade_was_waived := bool(upgrade.get("muhon_waived", false))
		upgrade_eligible += int(bool(upgrade_waiver.get("eligible", false)))
		upgrade_waived += int(upgrade_was_waived)
		var expected_after_upgrade := expected_after_purchase - (0 if upgrade_was_waived else 1)
		_expect(
			bool(upgrade.get("applied", false))
			and int(flow.get_run_state_snapshot().get("muhon", -1)) == expected_after_upgrade,
			"live upgrade payment must charge 0 when waived and the listed cost otherwise (seed %d)" % seed
		)
		_expect(
			int(runtime.get_samjaegaemun_muhon_waiver_debug_snapshot().get("roll_count", -1)) == 2,
			"live victory payments must each consume exactly one Samjaegaemun roll (seed %d)" % seed
		)
		# 발동 연출: 면제된 결제마다 정확히 한 번, 청구된 결제에는 없음. 원본 메긴교르드 번개가
		# CD-1 이후 시작점을 잃었던 결함의 씰(2026-09-22).
		var fake_mythic: FakeMythicItemRuntime = registry.instances["mythic_item_runtime"]
		var expected_starts := int(purchase_waived) + int(upgrade_was_waived)
		_expect(
			fake_mythic.activation_starts.size() == expected_starts,
			"live victory payments must start the activation effect once per waived payment: %d != %d (seed %d)"
			% [fake_mythic.activation_starts.size(), expected_starts, seed]
		)
		for start_value: Variant in fake_mythic.activation_starts:
			_expect(
				int((start_value as Dictionary).get("registry_id", 0)) == registry.get_instance_id(),
				"activation effect must be started with the prepared battle registry so megin.wav can resolve game_audio (seed %d)" % seed
			)
	_expect(
		registry_empty_after_prepare == seed_count,
		"prepare_vertical_slice_combat must leave _active_registry empty; this seal's axis moved: %d/%d"
		% [registry_empty_after_prepare, seed_count]
	)
	_expect(
		card_eligible == seed_count and upgrade_eligible == seed_count,
		"every live reward-card and upgrade payment must reach the owned Samjaegaemun policy: card %d/%d upgrade %d/%d"
		% [card_eligible, seed_count, upgrade_eligible, seed_count]
	)
	_expect(
		card_waived > 0 and card_waived < seed_count
		and upgrade_waived > 0 and upgrade_waived < seed_count,
		"live victory payments must both waive and charge across seeds: card %d/%d upgrade %d/%d"
		% [card_waived, seed_count, upgrade_waived, seed_count]
	)
	print(
		"feedback19_cd_live_victory_seal: prepare_registry_empty=%d/%d card_waived=%d/%d upgrade_waived=%d/%d"
		% [registry_empty_after_prepare, seed_count, card_waived, seed_count, upgrade_waived, seed_count]
	)


# 실제 mythic 런타임 레그: start_activation_effect 가 원본 메긴교르드 연출(파티클·볼트 빌드,
# 활성 창, megin.wav 를 game_audio 로 라우팅)을 실제로 켜는지. 흐름 레그의 fake 는 호출만 세므로
# 이 레그가 호출 뒤 실제 상태 전이를 잠근다.
func _verify_real_mythic_runtime_activation_effect() -> void:
	var mythic: Object = MythicItemRuntime.new()
	while not mythic.prewarm_initialization_step(false):
		pass
	var audio := FakeGameAudio.new()
	var registry := FakeRegistry.new()
	registry.instances = {"game_audio": audio}
	_expect(
		not bool(mythic.is_activation_effect_active()),
		"fresh mythic runtime must start with the activation effect idle"
	)
	mythic.start_activation_effect(null, registry)
	_expect(
		bool(mythic.is_activation_effect_active()),
		"start_activation_effect must open the activation window without an owner"
	)
	_expect(
		audio.megingjord_plays == 1,
		"start_activation_effect must route megin.wav through game_audio exactly once"
	)
	_expect(
		mythic.activation_particles.size() == MythicItemActivationEffectRuntime.PARTICLE_COUNT
		and mythic.activation_bolts.size() == MythicItemActivationEffectRuntime.BOLT_COUNT,
		"start_activation_effect must build the ported particle and bolt sets"
	)
	print(
		"feedback19_cd_activation_effect_seal: real_runtime_active=true megin_plays=%d particles=%d bolts=%d"
		% [audio.megingjord_plays, mythic.activation_particles.size(), mythic.activation_bolts.size()]
	)


func _verify_seven_locale_tooltip_copy() -> void:
	var catalog := RuntimePerkCatalog.new()
	var mythic_catalog := MythicItemCatalog.new()
	for locale: String in LanguageSettings.SUPPORTED_LANGUAGES:
		LanguageSettings.set_test_locale_override(locale)
		var perk: Dictionary = catalog.get_perk_data("megingjord")
		var combined := "%s %s" % [
			str((perk.get("descriptions", {}) as Dictionary).get(1, "")),
			str(perk.get("detail", "")),
		]
		var mythic_description := str(
			mythic_catalog.build_item_by_name("megingjord").get("description", "")
		)
		_expect(
			combined.contains("%d%%" % int(
				RuntimePerkMuhonWaiverPolicy.WAIVER_CHANCE_PERCENT
			))
			and not combined.contains("{chance}")
			and not combined.contains("—"),
			"%s tooltip must expose the named waiver rate with no em dash: %s"
			% [locale, combined]
		)
		_expect(
			mythic_description.contains(
				RuntimePerkMuhonWaiverPolicy.chance_percent_text()
			)
			and not mythic_description.contains("{chance}")
			and not mythic_description.contains("extra")
			and not mythic_description.contains("추가 선택"),
			"%s mythic description must describe the fixed Muhon waiver: %s"
			% [locale, mythic_description]
		)


func _owned_runtime() -> Object:
	var runtime := RuntimePerkState.new()
	if not _removed_route_fixture:
		runtime.runtime_skill_levels = {RuntimePerkMuhonWaiverPolicy.PERK_ID: 1}
	return runtime


func _latest_activation_event_kind(runtime: Object) -> String:
	var snapshot: Dictionary = runtime.get_runtime_perk_hud_activation_snapshot()
	var events_value: Variant = snapshot.get("events", [])
	var events: Array = events_value if events_value is Array else []
	if events.is_empty() or not (events[-1] is Dictionary):
		return ""
	return str((events[-1] as Dictionary).get("event_kind", ""))


func _registry_for(runtime: Object) -> Object:
	var registry := FakeRegistry.new()
	registry.instances = {
		"runtime_perk_state": runtime,
		"runtime_perk_catalog": RuntimePerkCatalog.new(),
		"mythic_item_runtime": FakeMythicItemRuntime.new(),
		TowerAscentUnlockFilter.STORE_KEY: FakeUnlockStore.new(),
	}
	return registry


func _payment_flow(
	runtime: Object,
	registry: Object,
	map_seed: int,
	run_id: String,
	resolution_root: String,
	starting_muhon: int = 3
) -> Object:
	var flow := TowerAscentFlowOwner.new()
	flow.set("_prepared", true)
	flow.set("_prepared_resolution_id", resolution_root)
	flow.set("_current_node_id", "feedback19-payment-node")
	flow.set("_map_seed", map_seed)
	flow.set("_active_registry", registry)
	_expect(
		flow.get("_run_state").begin(run_id, {"muhon": maxi(0, starting_muhon)}),
		"%s payment fixture must begin" % run_id
	)
	_expect(
		runtime.get_runtime_skill_level(RuntimePerkMuhonWaiverPolicy.PERK_ID) > 0,
		"%s payment fixture must own Samjaegaemun" % run_id
	)
	return flow


func _reward_choice(choice_id: String, generation: int) -> Dictionary:
	return {
		"id": choice_id,
		"name": choice_id,
		"reward_pick_kind": "bag_expansion",
		"reward_pick_cost": 1,
		"reward_pick_offer_generation": maxi(0, generation),
	}


func _accept_effect() -> bool:
	return true


func _reject_effect() -> bool:
	return false


func _find_seed(opportunity_id: String, base_cost: int, expected_waived: bool) -> int:
	for seed in range(1, 10000):
		var policy := RuntimePerkMuhonWaiverPolicy.new()
		if bool(policy.resolve(true, seed, opportunity_id, base_cost).get(
			"waived",
			false
		)) == expected_waived:
			return seed
	_failures.append("could not find deterministic seed for %s" % opportunity_id)
	return 1


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

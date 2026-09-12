extends SceneTree

const Fixture := preload("res://tests/dual_catalyst_muhon_cost_fixture.gd")
const Policy := preload("res://scripts/characters/perk_fusion_muhon_cost_policy.gd")
const Rules := preload("res://scripts/characters/perk_fusion_outcome_rules.gd")
const ResultBuilder := preload("res://scripts/characters/perk_fusion_result_builder.gd")
const FusionState := preload("res://scripts/characters/perk_fusion_state.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Conversion := preload("res://scripts/characters/perk_conversion_flags.gd")
const Locale := preload("res://scripts/core/language_settings.gd")
const FusionLocale := preload("res://scripts/characters/perk_fusion_localization.gd")
const NodeLocale := preload("res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd")
const NodeModal := preload("res://scripts/tower_ascent/tower_ascent_node_modal_state.gd")
const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")

var _failures: Array[String] = []
var _checks := 0


class EnhanceRuntime:
	extends RefCounted
	func build_guardian_enhance_live_candidates(_owner: Object) -> Array:
		return [{"type": "duration", "weight": 1.0}]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var conversion_before := Conversion.is_enabled()
	Conversion.debug_set_enabled(true)
	Flags.debug_set_vertical_slice_enabled(true)
	Locale.set_test_locale_override("ko")
	_verify_policy_and_retirement()
	for owned: bool in [false, true]:
		_verify_rewards(owned)
		_verify_training(owned)
		_verify_nodes(owned)
	_verify_immediate_acquisition_and_restore()
	_verify_locales()
	Flags.debug_clear_vertical_slice_override()
	Conversion.debug_set_enabled(conversion_before)
	Locale.set_test_locale_override("")
	for failure: String in _failures:
		push_error(failure)
	print("DC1 checks=%d failures=%d" % [_checks, _failures.size()])
	if _failures.is_empty():
		print("perk_fusion_dual_catalyst_muhon_cost_smoke: ok")
		quit(0)
	else:
		print("perk_fusion_dual_catalyst_muhon_cost_smoke: RED")
		quit(1)


func _verify_policy_and_retirement() -> void:
	for base: int in [0, 1, 3]:
		_expect(Policy.apply(base, ["dual_catalyst"]) == maxi(0, base - 1), "policy owned base=%d" % base)
		_expect(Policy.apply(base, []) == base, "policy unowned base=%d" % base)
	_expect(Policy.get_reduction(["dual_catalyst", "dual_catalyst"]) == 1, "ownership is not stack count")
	for owned: bool in [false, true]:
		var result := ResultBuilder.build_result({
			"owned_byproducts": ["dual_catalyst"] if owned else [],
			"available_byproducts": ["reverb"],
		}, {"outcome": 0.7})
		var weights: Dictionary = result.get("weights", {})
		_expect(weights == Rules.build_final_outcome_weights(false, 0.0, 1), "ownership must not change probabilities")
		_expect(weights.success == 20.0 and weights.side_effect == 10.0 and weights.byproduct == 70.0, "20/10/70 remains")
		_expect(not result.has("dual_catalyst_consumed") and not result.token_consumption.has("dual_catalyst"), "retired token fields absent")
	var state := FusionState.new()
	state.restore_snapshot({"next_fusion_dual_catalyst": true}, null, {})
	_expect(not state.get_snapshot().has("next_fusion_dual_catalyst"), "legacy armed key ignored")


func _verify_rewards(owned: bool) -> void:
	var fixture := Fixture.new()
	fixture.setup(owned, 30)
	var reduction := int(owned)
	for sequence: int in range(2):
		fixture.reward.set("_upgrade_purchase_count", sequence)
		var model: Dictionary = fixture.reward.call("_build_upgrade_modal_model")
		_expect(int(model.get("cost", -1)) == 3 + sequence - reduction, "reward upgrade display owned=%s sequence=%d" % [owned, sequence])
		var before := fixture.balance()
		var result: Dictionary = fixture.flow.apply_reward_pick_upgrade(sequence, {"id": "common_swiftness"}, 2 + sequence, 3 + sequence, Callable(self, "_accept"))
		_verify_record(result, before - fixture.balance(), 3 + sequence, reduction, "upgrade")
	var purchase_generation := 0
	for entry: Array in [["mugong", 2], ["chosik", 4], ["refresh", 1], ["bag_expansion", 2], ["dash", 3], ["fusion", 3]]:
		purchase_generation += 1
		var kind := str(entry[0])
		var base := int(entry[1])
		var choice := {"id": "dc1_%s" % kind, "reward_pick_kind": kind, "reward_pick_cost": base}
		fixture.reward.choices.assign([choice])
		fixture.reward.spent_flags.assign([false])
		var model: Dictionary = fixture.reward.build_view_model()
		var visible: Dictionary = (model.get("choices", []) as Array)[0]
		_expect(int(visible.get("reward_pick_cost", -1)) == base - reduction, "reward %s display owned=%s" % [kind, owned])
		var before := fixture.balance()
		var result: Dictionary = fixture.flow.apply_reward_pick_purchase(0, choice, base, Callable(self, "_accept"), Callable(), purchase_generation)
		_verify_record(result, before - fixture.balance(), base, reduction, "reward %s" % kind)
	for map_level: int in [1, 5, 20]:
		fixture.runtime.runtime_skill_levels["downtown_treasure_map"] = map_level
		var map_cost: int = fixture.runtime.get_downtown_treasure_map_fusion_muhon_cost(3)
		var choice := {"id": "perk_fusion", "reward_pick_kind": "fusion", "reward_pick_cost": 3}
		var expected := maxi(0, map_cost - reduction)
		_expect(int(fixture.reward.call("_get_effective_reward_pick_cost", choice)) == expected, "treasure map + catalyst additive level=%d" % map_level)
		var before := fixture.balance()
		var result: Dictionary = fixture.flow.apply_reward_pick_purchase(1, choice, 3, Callable(self, "_accept"), Callable(), map_level)
		_verify_record(result, before - fixture.balance(), 3, 3 - expected, "fusion combined")
	print("DC1 rewards owned=%s" % owned)


func _verify_training(owned: bool) -> void:
	var fixture := Fixture.new()
	fixture.setup(owned, 0)
	fixture.runtime.runtime_skill_levels["megingjord"] = 1
	var actions: Array = fixture.configure_training()
	_expect(not actions.is_empty(), "production training offers exist")
	if actions.is_empty():
		return
	var action: Dictionary = actions[0]
	_expect(int(action.get("cost_muhon", -1)) == 1 - int(owned), "training first numeric cost owned=%s" % owned)
	_expect(bool(action.get("enabled", false)) == owned, "training zero balance affordability owned=%s" % owned)
	var policy_before: Dictionary = fixture.runtime.get_samjaegaemun_muhon_waiver_debug_snapshot()
	var prepared: Dictionary = fixture.flow.call("_prepare_training_timing_action", str(action.id))
	var result: Dictionary = fixture.flow.call("_execute_training_action", str(action.id))
	_expect(bool(prepared.get("prepared", false)) == owned and bool(result.get("applied", false)) == owned, "training actual transaction owned=%s" % owned)
	_expect(fixture.balance() == 0, "training cannot overdraw zero balance")
	_expect(fixture.runtime.get_samjaegaemun_muhon_waiver_debug_snapshot() == policy_before, "zero effective cost must not roll waiver")
	if owned:
		_expect(NodeModal.normalize_node_choice_cost_text(action).is_empty(), "free training uses existing zero-text folding")
		var history: Array = fixture.flow.get_training_history()
		_verify_record({"applied": true, "record": history[0]}, 0, 1, 1, "training")
		_expect(not bool(result.get("muhon_waived", true)), "free training is not a waiver")
		var next_actions: Array = fixture.flow.call("_build_training_actions")
		_expect(int(next_actions[0].cost_muhon) == 1, "second training cost is one")
	print("DC1 training owned=%s" % owned)


func _verify_nodes(owned: bool) -> void:
	var fixture := Fixture.new()
	fixture.setup(owned, 10)
	var reduction := int(owned)
	var spring: Object = fixture.flow.get("_guardian_spring_node")
	for count: int in [0, 1, 2]:
		fixture.flow.get("_run_state").restore_guardian_prayer_state(count, false)
		var actions: Array = fixture.flow.call("_build_guardian_spring_actions")
		var prayer: Dictionary = {}
		for action: Dictionary in actions:
			if str(action.id).begins_with("guardian_spring:prayer"):
				prayer = action
		var expected := maxi(0, count * 2 - reduction)
		_expect(int(prayer.get("cost_muhon", -1)) == expected, "spring prayer cost owned=%s count=%d" % [owned, count])
		_expect(bool(prayer.get("enabled", false)), "spring prayer enabled")
		if expected == 0:
			_expect(str(prayer.get("cost_text", "")) == NodeLocale.text(NodeLocale.KEY_COST_FREE), "spring existing free copy")
		else:
			_expect(str(prayer.get("cost_text", "")) == NodeLocale.text(NodeLocale.KEY_COST_MUHON, {"amount": expected}), "spring prayer cost text")
	var enhance: Dictionary = spring.call("_build_enhance_action", "dc1-node", 731, {"muhon": 10}, fixture.owner, EnhanceRuntime.new(), fixture.flow)
	_expect(int(enhance.get("cost_muhon", -1)) == Tuning.guardian_spring_enhance_cost(0) - reduction and bool(enhance.get("enabled", false)), "spring enhance listed cost and availability")
	_expect(str(enhance.get("cost_text", "")) == NodeLocale.text(NodeLocale.KEY_COST_MUHON, {"amount": Tuning.guardian_spring_enhance_cost(0) - reduction}), "spring enhancement cost text")
	fixture.flow.get("_run_state").restore_guardian_prayer_state(1, false)
	var spring_before := fixture.balance()
	var prayer_result: Dictionary = spring.execute_action("guardian_spring:prayer:1", "dc1:prayer", "dc1-node", 731, fixture.flow.get("_run_state"), {}, fixture.flow.get("_node_action_transaction"), fixture.owner, fixture.registry, fixture.flow)
	_verify_record(prayer_result, spring_before - fixture.balance(), 2, reduction, "spring prayer transaction")
	var monk: Object = fixture.flow.get("_fallen_monk_node")
	var actions: Array = fixture.flow.call("_build_fallen_monk_actions")
	_expect(not actions.is_empty(), "production monk offers exist")
	for action: Dictionary in actions:
		_expect(int(action.get("cost_muhon", -1)) == 4 - reduction and bool(action.get("enabled", false)), "monk cost and availability")
		_expect(str(action.get("cost_text", "")) == NodeLocale.text(NodeLocale.KEY_COST_MUHON, {"amount": 4 - reduction}), "monk cost text")
	if not actions.is_empty():
		var before := fixture.balance()
		var result: Dictionary = monk.execute_action(str(actions[0].id), "dc1:monk", "dc1-node", 731, fixture.flow.get("_run_state"), {}, fixture.flow.get("_node_action_transaction"), fixture.owner, fixture.registry, fixture.flow)
		_verify_record(result, before - fixture.balance(), 4, reduction, "monk transaction")
	print("DC1 nodes owned=%s" % owned)


func _verify_immediate_acquisition_and_restore() -> void:
	var fixture := Fixture.new()
	fixture.setup(false)
	_expect(int(fixture.flow.call("_get_effective_muhon_cost", 3)) == 3, "before acquisition full price")
	_expect(not fixture.acquire().is_empty(), "production fusion commit acquires catalyst")
	_expect(int(fixture.flow.call("_get_effective_muhon_cost", 3)) == 2, "acquisition immediately changes next quote")
	var snapshot: Dictionary = fixture.runtime.get_perk_fusion_snapshot()
	snapshot["next_fusion_dual_catalyst"] = true
	fixture.runtime.restore_perk_fusion_snapshot(snapshot, fixture.catalog)
	_expect(fixture.runtime.get_effective_muhon_cost(3) == 2, "save restore retains owned passive")
	fixture.runtime.get_perk_fusion_state().reset()
	_expect(fixture.runtime.get_effective_muhon_cost(3) == 3, "run reset removes passive")


func _verify_locales() -> void:
	for locale: String in Locale.SUPPORTED_LANGUAGES:
		Locale.set_test_locale_override(locale)
		var detail := FusionLocale.byproduct_detail("dual_catalyst")
		_expect(detail.contains("1") and not detail.contains("15") and not detail.contains("%"), "%s passive copy" % locale)


func _verify_record(result: Dictionary, charged: int, base: int, reduction: int, label: String) -> void:
	var record: Dictionary = result.get("record", {})
	_expect(bool(result.get("applied", false)), "%s applied" % label)
	_expect(charged == base - reduction and int(record.get("cost", -1)) == charged, "%s charged agrees with journal" % label)
	_expect(int(record.get("base_cost", -1)) == base and int(record.get("muhon_cost_reduction", -1)) == reduction, "%s journal base/reduction" % label)


func _accept() -> bool:
	return true


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)

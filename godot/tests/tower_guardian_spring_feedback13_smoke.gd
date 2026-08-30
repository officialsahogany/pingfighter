extends SceneTree

const TowerAscentGuardianSpringNode := preload(
	"res://scripts/tower_ascent/tower_ascent_guardian_spring_node.gd"
)
const TowerAscentNodeActionTransaction := preload(
	"res://scripts/tower_ascent/tower_ascent_node_action_transaction.gd"
)
const TowerAscentRunState := preload(
	"res://scripts/tower_ascent/tower_ascent_run_state.gd"
)
const LingpetOverflowChoiceOverlayHost := preload(
	"res://scripts/hud/lingpet_overflow_choice_overlay_host.gd"
)
const TowerGuardianSpringOfferBuilder := preload(
	"res://scripts/tower_ascent/tower_guardian_spring_offer_builder.gd"
)
const GuardianSpringFixtureTypes := preload(
	"res://tests/tower_ascent_guardian_spring_node_smoke.gd"
)

var _failures: Array[String] = []


class BrowseRuntime:
	extends RefCounted
	var snapshot := {
		"state": "companion",
		"pet_id": "lunabi",
		"owned_pet_ids": ["lunabi"],
		"lingpet_slots": ["lunabi"],
		"battle_slot_pet_ids": ["lunabi"],
	}
	var opened_offer: Dictionary = {}

	func build_save_snapshot() -> Dictionary:
		return snapshot.duplicate(true)

	func begin_tower_spring_overflow_compare(
		offer: Dictionary,
		_owner: Object = null,
		_registry: Object = null
	) -> bool:
		opened_offer = offer.duplicate(true)
		return not opened_offer.is_empty()


func _initialize() -> void:
	_verify_s2_enhance_arithmetic_restore_and_node_reset()
	_verify_s3_browse_screen_has_no_self_action()
	_verify_s5_compare_layout_and_typography()
	_verify_s6_deterministic_cached_offers()
	if _failures.is_empty():
		print("tower_guardian_spring_feedback13_smoke: S2_COSTS=1,2,3 RESTORE=3 NEXT_NODE=1")
		print("tower_guardian_spring_feedback13_smoke: S3_CANDIDATES=3 SELF_BROWSE_ACTIONS=0")
		print("tower_guardian_spring_feedback13_smoke: S5_TARGET_WIDTH=880 VIEW_760_WIDTH=732 BODY_FONT_BONUS=2")
		print("tower_guardian_spring_feedback13_smoke: S6_REENTRIES=100 MAP_SEED_NODE_CACHE_RESTORE_RESET_OK")
		print("tower_guardian_spring_feedback13_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_s2_enhance_arithmetic_restore_and_node_reset() -> void:
	var owner := GuardianSpringFixtureTypes.FakeOwner.new()
	var runtime := GuardianSpringFixtureTypes.FakeLingpetRuntime.new()
	var registry := GuardianSpringFixtureTypes.FakeRegistry.new()
	registry.instances["lingpet_egg_runtime"] = runtime
	runtime.snapshot["state"] = "companion"
	runtime.snapshot["pet_id"] = "lunabi"
	runtime.snapshot["owned_pet_ids"] = ["lunabi"]
	runtime.snapshot["lingpet_slots"] = ["lunabi"]
	runtime.snapshot["battle_slot_pet_ids"] = ["lunabi"]
	runtime._publish_owner(owner)
	var run_state := TowerAscentRunState.new()
	_expect(run_state.begin("feedback13-s2", {"muhon": 10}), "S2 run state starts")
	var transaction := TowerAscentNodeActionTransaction.new()
	var resolution_ids: Dictionary = {}
	var spring := TowerAscentGuardianSpringNode.new()
	spring.restore_state({
		"soul_summoning_owned": true,
		"first_pick_completed": true,
		"active_guardian": {"pet_id": "lunabi", "display_name": "루나비"},
	})
	var first := _find_operation(
		spring.build_actions("spring-s2", 82013, run_state, owner, registry),
		"enhance"
	)
	_expect(_prepared_cost(first) == 1 and str(first.get("cost_text", "")).contains("1"), "S2 first display and prepare both cost one")
	var first_result := spring.execute_action(
		str(first.get("id", "")),
		"feedback13-s2:enhance:1",
		"spring-s2",
		82013,
		run_state,
		resolution_ids,
		transaction,
		owner,
		registry
	)
	_expect(bool(first_result.get("applied", false)), "S2 first enhancement executes")
	_expect(int(run_state.export_economy().get("muhon", -1)) == 9, "S2 first execution charges one")

	var second := _find_operation(
		spring.build_actions("spring-s2", 82013, run_state, owner, registry),
		"enhance"
	)
	_expect(_prepared_cost(second) == 2 and str(second.get("cost_text", "")).contains("2"), "S2 second display and prepare both cost two")
	var second_result := spring.execute_action(
		str(second.get("id", "")),
		"feedback13-s2:enhance:2",
		"spring-s2",
		82013,
		run_state,
		resolution_ids,
		transaction,
		owner,
		registry
	)
	_expect(bool(second_result.get("applied", false)), "S2 second enhancement executes")
	_expect(int(run_state.export_economy().get("muhon", -1)) == 7, "S2 second execution charges two")

	var restored := TowerAscentGuardianSpringNode.new()
	restored.restore_state(spring.export_state())
	var third := _find_operation(
		restored.build_actions("spring-s2", 82013, run_state, owner, registry),
		"enhance"
	)
	_expect(_prepared_cost(third) == 3 and str(third.get("cost_text", "")).contains("3"), "S2 saved same-node state restores the third cost")
	var third_result := restored.execute_action(
		str(third.get("id", "")),
		"feedback13-s2:enhance:3",
		"spring-s2",
		82013,
		run_state,
		resolution_ids,
		transaction,
		owner,
		registry
	)
	_expect(bool(third_result.get("applied", false)), "S2 restored third enhancement executes")
	_expect(int(run_state.export_economy().get("muhon", -1)) == 4, "S2 restored third execution charges three")

	var next_node := _find_operation(
		restored.build_actions("spring-s2-next", 82013, run_state, owner, registry),
		"enhance"
	)
	_expect(_prepared_cost(next_node) == 1, "S2 a different Spring node resets the cost to one")
	registry.instances.clear()


func _verify_s5_compare_layout_and_typography() -> void:
	var host := LingpetOverflowChoiceOverlayHost.new()
	var narrow := host.get_compare_layout_for_tests(Vector2(760.0, 750.0))
	var wide := host.get_compare_layout_for_tests(Vector2(1280.0, 900.0))
	var narrow_panel: Rect2 = narrow.get("panel", Rect2())
	var wide_panel: Rect2 = wide.get("panel", Rect2())
	var narrow_current: Rect2 = narrow.get("current_card", Rect2())
	var narrow_replacement: Rect2 = narrow.get("replacement_card", Rect2())
	var wide_current: Rect2 = wide.get("current_card", Rect2())
	_expect(is_equal_approx(wide_panel.size.x, 880.0), "S5 wide viewport applies the exact 1.25x panel-width target")
	_expect(is_equal_approx(wide_current.size.x, 392.5), "S5 wide viewport applies the exact 1.25x card-width target")
	_expect(is_equal_approx(narrow_panel.size.x, 732.0), "S5 760 canvas caps the enlarged panel at the safe 14px margins")
	_expect(Rect2(Vector2.ZERO, Vector2(760.0, 750.0)).encloses(narrow_panel), "S5 enlarged panel stays inside the 760x750 canvas")
	_expect(narrow_current.size.x > 314.0, "S5 narrow current card still grows beyond the old width")
	_expect(narrow_replacement.size.x > 314.0, "S5 narrow replacement card still grows beyond the old width")
	_expect(narrow_panel.encloses(narrow_current) and narrow_panel.encloses(narrow_replacement), "S5 both comparison cards remain inside the capped panel")
	var typography := LingpetOverflowChoiceOverlayHost.get_compare_typography_for_tests()
	_expect(int(typography.get("body_font_bonus", 0)) == 2, "S5 comparison body typography applies the requested +2pt")
	_expect(int(typography.get("stat", 0)) == 12, "S5 stat rows grow from 10pt to 12pt")
	_expect(int(typography.get("skill", 0)) == 13, "S5 skill rows grow from 11pt to 13pt")
	_expect(int(typography.get("description", 0)) == 12, "S5 descriptions grow from 10pt to 12pt")


func _verify_s6_deterministic_cached_offers() -> void:
	const MAP_SEED := 86013
	const NODE_ID := "spring-s6"
	var owner := GuardianSpringFixtureTypes.FakeOwner.new()
	var runtime := BrowseRuntime.new()
	var registry := GuardianSpringFixtureTypes.FakeRegistry.new()
	registry.instances["lingpet_egg_runtime"] = runtime
	var run_state := TowerAscentRunState.new()
	_expect(run_state.begin("feedback13-s6", {"gold": 10000}), "S6 run state starts")
	var transaction := TowerAscentNodeActionTransaction.new()
	var spring := TowerAscentGuardianSpringNode.new()
	spring.restore_state({
		"soul_summoning_owned": true,
		"first_pick_completed": true,
		"active_guardian": {"pet_id": "lunabi", "display_name": "루나비"},
	})
	var browse := _find_operation(
		spring.build_actions(NODE_ID, MAP_SEED, run_state, owner, registry),
		"browse"
	)
	var browse_result := spring.execute_action(
		str(browse.get("id", "")),
		"feedback13-s6:browse:1",
		NODE_ID,
		MAP_SEED,
		run_state,
		{},
		transaction,
		owner,
		registry
	)
	_expect(bool(browse_result.get("applied", false)), "S6 first node browse creates its single cached roll")
	var actions := spring.build_actions(NODE_ID, MAP_SEED, run_state, owner, registry)
	var initial_fingerprint := _browse_offer_fingerprint(actions)
	_expect(initial_fingerprint.size() == 3, "S6 initial browse cache owns three complete offer fingerprints")
	var candidate := _find_operation(actions, "browse_candidate")
	var compare_result := spring.execute_action(
		str(candidate.get("id", "")),
		"feedback13-s6:compare:1",
		NODE_ID,
		MAP_SEED,
		run_state,
		{},
		transaction,
		owner,
		registry
	)
	_expect(str(compare_result.get("reason", "")) == "compare_opened", "S6 production candidate opens comparison before exit")
	_expect(bool(spring.cancel_browse_compare().get("accepted", false)), "S6 exiting comparison clears only the pending selection")
	_expect(
		_browse_offer_fingerprint(
			spring.build_actions(NODE_ID, MAP_SEED, run_state, owner, registry)
		) == initial_fingerprint,
		"S6 immediate reentry reuses the exact cached guardian and options"
	)

	for reentry_index in range(100):
		var restored := TowerAscentGuardianSpringNode.new()
		restored.restore_state(spring.export_state())
		var restored_actions := restored.build_actions(
			NODE_ID,
			MAP_SEED,
			run_state,
			owner,
			registry
		)
		if _browse_offer_fingerprint(restored_actions) != initial_fingerprint:
			_expect(
				false,
				"S6 save/restore reentry %d changed the cached offers" % (reentry_index + 1)
			)
			break
		spring = restored

	var builder := TowerGuardianSpringOfferBuilder.new()
	var sequence_one := builder.build_browse_offers(
		MAP_SEED,
		NODE_ID,
		1,
		1,
		["lunabi"]
	)
	var sequence_hundred := builder.build_browse_offers(
		MAP_SEED,
		NODE_ID,
		100,
		1,
		["lunabi"]
	)
	var different_map_seed := builder.build_browse_offers(
		MAP_SEED + 1,
		NODE_ID,
		1,
		1,
		["lunabi"]
	)
	_expect(
		_offer_fingerprint(sequence_one) == _offer_fingerprint(sequence_hundred),
		"S6 builder seed depends on map_seed plus node_id, never reentry sequence"
	)
	_expect(
		_offer_fingerprint(sequence_one) != _offer_fingerprint(different_map_seed),
		"S6 map_seed participates in the deterministic offer seed"
	)

	spring.reset()
	var reset_snapshot := spring.export_state()
	_expect(
		(reset_snapshot.get("browse_offers", []) as Array).is_empty()
		and int(reset_snapshot.get("browse_sequence", -1)) == 0,
		"S6 run reset clears the cached offers and sequence"
	)
	spring.restore_state({
		"soul_summoning_owned": true,
		"first_pick_completed": true,
		"active_guardian": {"pet_id": "lunabi", "display_name": "루나비"},
	})
	browse = _find_operation(
		spring.build_actions(NODE_ID, MAP_SEED, run_state, owner, registry),
		"browse"
	)
	browse_result = spring.execute_action(
		str(browse.get("id", "")),
		"feedback13-s6:browse:reset",
		NODE_ID,
		MAP_SEED,
		run_state,
		{},
		transaction,
		owner,
		registry
	)
	_expect(bool(browse_result.get("applied", false)), "S6 reset fixture can build a fresh cache")
	_expect(
		_browse_offer_fingerprint(
			spring.build_actions(NODE_ID, MAP_SEED, run_state, owner, registry)
		) == initial_fingerprint,
		"S6 deterministic reset rebuilds the same map/node offer set"
	)

	var next_node_actions := spring.build_actions(
		"spring-s6-next",
		MAP_SEED,
		run_state,
		owner,
		registry
	)
	var next_node_browse := _find_operation(next_node_actions, "browse")
	_expect(not next_node_browse.is_empty(), "S6 a different node invalidates the prior node cache")
	var next_node_result := spring.execute_action(
		str(next_node_browse.get("id", "")),
		"feedback13-s6:browse:next",
		"spring-s6-next",
		MAP_SEED,
		run_state,
		{},
		transaction,
		owner,
		registry
	)
	_expect(bool(next_node_result.get("applied", false)), "S6 the next node receives its own one-time cache")
	_expect(
		_browse_offer_fingerprint(
			spring.build_actions("spring-s6-next", MAP_SEED, run_state, owner, registry)
		) != initial_fingerprint,
		"S6 node_id participates in the deterministic offer seed"
	)
	registry.instances.clear()


func _verify_s3_browse_screen_has_no_self_action() -> void:
	var owner := GuardianSpringFixtureTypes.FakeOwner.new()
	var runtime := GuardianSpringFixtureTypes.FakeLingpetRuntime.new()
	var registry := GuardianSpringFixtureTypes.FakeRegistry.new()
	registry.instances["lingpet_egg_runtime"] = runtime
	runtime.snapshot["state"] = "companion"
	runtime.snapshot["pet_id"] = "lunabi"
	runtime.snapshot["owned_pet_ids"] = ["lunabi"]
	runtime.snapshot["lingpet_slots"] = ["lunabi"]
	runtime.snapshot["battle_slot_pet_ids"] = ["lunabi"]
	runtime._publish_owner(owner)
	var run_state := TowerAscentRunState.new()
	_expect(run_state.begin("feedback13-s3", {"gold": 10000}), "S3 run state starts")
	var spring := TowerAscentGuardianSpringNode.new()
	spring.restore_state({
		"soul_summoning_owned": true,
		"first_pick_completed": true,
		"active_guardian": {"pet_id": "lunabi", "display_name": "루나비"},
	})
	var initial_actions := spring.build_actions("spring-s3", 83013, run_state, owner, registry)
	var browse := _find_operation(initial_actions, "browse")
	_expect(not browse.is_empty(), "S3 active guardian screen exposes the initial browse action")
	var result := spring.execute_action(
		str(browse.get("id", "")),
		"feedback13-s3:browse:1",
		"spring-s3",
		83013,
		run_state,
		{},
		TowerAscentNodeActionTransaction.new(),
		owner,
		registry
	)
	_expect(bool(result.get("applied", false)), "S3 production transaction enters the browse screen")
	var browse_actions := spring.build_actions("spring-s3", 83013, run_state, owner, registry)
	_expect(_count_operation(browse_actions, "browse_candidate") == 3, "S3 browse screen keeps exactly three guardian cards")
	_expect(_count_operation(browse_actions, "browse") == 0, "S3 browse screen contains zero self browse actions")
	registry.instances.clear()


func _find_operation(actions: Array, operation: String) -> Dictionary:
	for action_value in actions:
		if not (action_value is Dictionary):
			continue
		var action := action_value as Dictionary
		var payload_value: Variant = action.get("payload", {})
		if payload_value is Dictionary and str((payload_value as Dictionary).get("operation", "")) == operation:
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


func _browse_offer_fingerprint(actions: Array) -> Array:
	var offers: Array = []
	for action_value in actions:
		if not (action_value is Dictionary):
			continue
		var payload_value: Variant = (action_value as Dictionary).get("payload", {})
		if not (payload_value is Dictionary):
			continue
		var payload := payload_value as Dictionary
		if str(payload.get("operation", "")) != "browse_candidate":
			continue
		var offer_value: Variant = payload.get("offer", {})
		if offer_value is Dictionary:
			offers.append(offer_value)
	return _offer_fingerprint(offers)


func _offer_fingerprint(offers: Array) -> Array:
	var result: Array = []
	for offer_value in offers:
		if not (offer_value is Dictionary):
			continue
		var offer := offer_value as Dictionary
		result.append({
			"pet_id": str(offer.get("pet_id", "")),
			"offer_seed": int(offer.get("offer_seed", 0)),
			"loadout": (offer.get("loadout", {}) as Dictionary).duplicate(true),
			"reward_counts": (offer.get("reward_counts", {}) as Dictionary).duplicate(true),
			"price_gold": int(offer.get("price_gold", -1)),
		})
	return result


func _prepared_cost(action: Dictionary) -> int:
	var payload_value: Variant = action.get("payload", {})
	return int((payload_value as Dictionary).get("cost", -1)) if payload_value is Dictionary else -1


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

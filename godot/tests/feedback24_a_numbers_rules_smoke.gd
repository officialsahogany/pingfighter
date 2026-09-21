extends SceneTree

const OfferFixtures := preload("res://tests/tower_reward_pick_v3_offer_smoke.gd")
const Offer := preload("res://scripts/tower_ascent/tower_reward_pick_offer_builder.gd")
const Run := preload("res://scripts/tower_ascent/tower_ascent_run_state.gd")
const Economy := preload("res://scripts/tower_ascent/tower_ascent_flow_economy_progress.gd")
const Training := preload("res://scripts/characters/physique_training_catalog.gd")
const Progression := preload("res://scripts/characters/runtime_perk_progression.gd")
const Duration := preload("res://scripts/lingpet/lingpet_duration_state.gd")
const Copy := preload("res://scripts/tower_ascent/ember_localization.gd")
var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var old := OS.get_environment("TOWER_ASCENT_EMBER_RULES")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "1")
	_check_names()
	_check_capacity()
	_check_training()
	_check_knee()
	_check_recovery()
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", old)
	for failure in _failures:
		push_error(failure)
	print("feedback24_a_numbers_rules_smoke: %s count=%d" % ["ok" if _failures.is_empty() else "FAILED", _failures.size()])
	quit(0 if _failures.is_empty() else 1)


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)


func _check_names() -> void:
	var names := {"ko": "승자의 여유", "en": "Victor's Respite", "zh": "胜者余裕", "ja": "勝者の余裕",
		"es": "Respiro del vencedor", "pt-BR": "Respiro do vencedor", "ru": "Передышка победителя"}
	for locale in names:
		_check(Copy.text(2, locale) == names[locale], "A1 locale " + locale)


func _check_capacity() -> void:
	var run := Run.new()
	run.begin("fb24-costs", {}, [{"floor_start": 1, "floor_end": 12}])
	run.apply_ember_delta(-1, "round_lost")
	var registry := OfferFixtures.FakeRegistry.new()
	registry.instances = {
		"tower_ascent_unlock_store": OfferFixtures.FakeUnlockStore.new(),
		"smasher_skill_config": OfferFixtures.FakeSkillConfig.new(),
		"runtime_perk_state": OfferFixtures.FakeRuntimeState.new(),
		"runtime_perk_catalog": OfferFixtures.FakeCatalog.new(),
	}
	var builder := Offer.new()
	for purchases in range(6):
		run.ember_card_purchases = purchases
		var context := {"node_resolution_id": "fb24-%d" % purchases, "boss_slot_id": "floor_01_dalji", "floor": 1,
			"ember_card_available": run.can_buy_ember_card("fb24-%d" % purchases), "ember_card_purchases": purchases,
			"roll_overrides": {"ember": 0.0}}
		var found := false
		# Different deterministic seeds guarantee a rolled offer without bypassing its owner.
		for seed_index in range(100):
			context.node_resolution_id = "fb24-%d-%d" % [purchases, seed_index]
			var offer := builder.build_offer(context, OfferFixtures.FakeOwner.new(), registry)
			for choice in offer.get("choices", []):
				if str(choice.get("reward_pick_kind", "")) == "ember_capacity":
					found = true
					_check(int(choice.reward_pick_cost) == purchases + 1, "A2 purchase %d cost %d" % [purchases, purchases + 1])
			if found:
				break
		_check(found == (purchases < 5), "A2 fifth purchase retires offer %d" % purchases)
	run.ember_card_purchases = 2
	var restored := Run.new()
	_check(restored.restore_snapshot(run.export_snapshot_fields()), "A2 restore run")
	_check(restored.ember_card_purchases == 2 and restored.get_ember() < restored.get_ember_max(), "A2 saved purchases restore next cost three")
	var restored_offer := builder.build_offer({
		"node_resolution_id": "fb24-restored", "boss_slot_id": "floor_01_dalji", "floor": 2,
		"ember_card_available": restored.can_buy_ember_card("fb24-restored"),
		"ember_card_purchases": restored.ember_card_purchases,
	}, OfferFixtures.FakeOwner.new(), registry, {"ember": 0.0})
	var restored_cost := -1
	for choice in restored_offer.get("choices", []):
		if str(choice.get("reward_pick_kind", "")) == "ember_capacity":
			restored_cost = int(choice.get("reward_pick_cost", -1))
	_check(restored_cost == 3, "A2 restored production offer costs three")


func _check_training() -> void:
	var economy := Economy.new()
	economy.set("_current_node_id", "fb24-training")
	var history: Array[Dictionary] = []
	for count in range(5):
		economy.set("_training_history", history.duplicate(true))
		_check(int(economy.call("_get_current_training_cost")) == count + 1, "A3 cost %d" % count)
		history.append({"node_id": "fb24-training"})
	var catalog := Training.new()
	_check(is_equal_approx(catalog.get_amount("physique_dash_distance"), 4.5), "A3 fractional amount")
	_check(str(catalog.build_card("physique_dash_distance", 0).get("description", "")).contains("4.5"), "A3 fractional display")
	_check(catalog.get_amount("physique_storage") == 1.0, "A3 storage remains one")


func _check_knee() -> void:
	for index in range(4):
		_check(is_equal_approx(Progression.get_value("knee_pads", "knee_charge_pct", index + 1),
			[120.0, 180.0, 300.0, 360.0][index]), "A4 knee level %d" % (index + 1))


func _check_recovery() -> void:
	for maximum in [35.0, 50.0, 60.0, 150.0, 200.0]:
		var state := Duration.new()
		state.ensure_initial_roll(null, 35)
		state.set_pool_for_tests(0.0, maximum)
		state.advance_pool(25.0, false)
		_check(is_equal_approx(state.get_pool_current() / maximum, 0.25), "A5 equal fraction max=%s" % maximum)
		state.advance_pool(75.0, false)
		_check(is_equal_approx(state.get_pool_current(), maximum), "A5 full in 100s max=%s" % maximum)
		state.set_pool_for_tests(0.0, maximum)
		state.advance_pool(50.0, false, false, 1.0, 2.0)
		_check(is_equal_approx(state.get_pool_current(), maximum), "A5 recovery multiplier max=%s" % maximum)

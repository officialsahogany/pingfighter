extends "res://tools/stutter_f_battle_perf_probe.gd"

# Reuse the production MainScene bootstrap, isolated user data and Vulkan
# capture wrapper. Score events/arrivals are deterministic QA fixtures; every
# grant and the reward-card input still passes through its production owner.
const EmberTuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const EmberOffer := preload("res://scripts/tower_ascent/tower_reward_pick_offer_builder.gd")
const EmberRest := preload("res://scripts/tower_ascent/tower_ascent_rest_node.gd")
const EmberInput := preload("res://scripts/core/battle_scene_input_controller.gd")
var _qa_checks: Array[Dictionary] = []
var _qa_captures: Array[Dictionary] = []
var _qa_failed := false


func _measure_steady() -> void:
	_ember_rules_fixture = true
	create_timer(150.0).timeout.connect(func() -> void: _finish("ember QA watchdog", false), CONNECT_ONE_SHOT)
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(2020, 1246)
	await process_frame
	var score: Object = _registry.get_instance("match_score_state")
	_qa_check(_registry.get_cached_instance("ember_run_life_state") != null, "rev1 ember prewarmed before Tower preparation")
	_qa_check(not score.is_ember_mode() and score.get_win_goal() == 7, "F5 without run token keeps seven points")
	_scene.set("ball_active", false)
	var tower: Object = _registry.get_instance("tower_ascent_flow_owner")
	var fixture_seed := _qa_route_seed()
	_result["fixture_seed"] = fixture_seed
	_qa_check(preload("res://tools/stutter_f_ember_rules_fixture.gd").prepare(_registry, _scene, fixture_seed), "Tower battle entry")
	var run: Object = tower.get_ember_run_state()
	var ember: Object = _registry.get_instance("ember_run_life_state")
	var draw_builder := preload("res://scripts/core/battle_draw_scene_context.gd").new()
	var full_deps := draw_builder.build_scene_deps(_registry, null, null)
	var selected_deps := draw_builder.build_scene_deps(_registry, null, null, {
		"current_stage": 1, "selected_character_type": "smasher",
	})
	_qa_check(full_deps.get("ember_run_life_state") == ember and ember.rules_active, "rev1 full draw deps hold live ember projection")
	_qa_check(selected_deps.get("ember_run_life_state") == ember and ember.rules_active, "rev1 selected draw deps hold live ember projection")
	_qa_check(ember.boss_max in [3, 4] and ember.player_current == 7, "floor one representative seeded goal")
	# Exact asymmetric outcome is a fixture inside the allowed floor-one range.
	score.configure_ember_goal(7, 3)
	ember.begin_battle(run, score)
	run.apply_reward_bundle({"gold": 2000, "muhon": 10})
	var starting_muhon: int = int(run.export_economy().muhon)
	var event_driver: Object = _registry.get_instance("battle_scene_match_event_driver")
	for point in range(4):
		event_driver.handle_score_event("boss", _scene, _registry)
	for point in range(3):
		event_driver.handle_score_event("player", _scene, _registry)
	_qa_check(score.is_match_won() and run.get_ember() == 3, "3:4 confirmed victory and carry")
	var board: Object = _registry.get_instance("scoreboard_state")
	board.timer = 1.5
	await _qa_capture("01_score_3_4.png")
	board.active = false
	_registry.get_instance("victory_highlight_recorder").release_match_clips()
	var driver: Object = _registry.get_instance("battle_scene_match_flow_driver")
	_qa_check(driver._try_start_victory_presentation(_registry, _scene, Callable()), "victory presentation entry")
	var loot: Object = _registry.get_instance("victory_loot_phase_state")
	_qa_check(loot.is_reward_pick_active(), "3:4 reward cards active")
	if not loot.is_reward_pick_active():
		_qa_finish(run)
		return
	var bonus: int = int(run.export_economy().muhon) - starting_muhon
	var reward: Object = loot.get("_reward_pick_state")
	# Deterministic positive roll; the unforced final-exposure distribution is
	# separately sealed by ember_run_life_rules_smoke (1000 generated boards).
	var offer := EmberOffer.new().build_offer(tower.get_reward_pick_context(), _scene, _registry, {"ember": 0.0})
	reward._install_refreshed_offer(offer, 0)
	var capacity_index := -1
	for index in range(reward.choices.size()):
		if str(reward.choices[index].get("reward_pick_kind", "")) == "ember_capacity":
			capacity_index = index
	_qa_check(capacity_index >= 0, "capacity card visible")
	await _qa_capture("02_capacity_card.png")
	if capacity_index >= 0:
		reward.selected_index = capacity_index
		_qa_press(KEY_ENTER)
		loot.update(3.0)
		_qa_check(run.get_ember_max() == 8 and run.get_ember() == 3, "input router purchases capacity only")
	var card_spend: int = starting_muhon + bonus - int(run.export_economy().muhon)
	_qa_press(KEY_SPACE)
	_qa_check(tower.get_phase_name() == "ROUTE_AIM" and not loot.is_active(), "input router cards to route")
	# Contact the actual generated route pickups, including the production
	# currency/multiplier owner. An ember-positive route is a seeded fixture.
	var pickup_state: Object = tower.get("_route_pickup_state")
	var candidates: Array[Dictionary] = pickup_state.build_active_candidates(_registry, _scene)
	var pickups: Array = []
	for route_seed in range(1, 100):
		pickup_state.begin({"seed": route_seed, "state": route_seed}, tower.get_route_aim_targets(),
			candidates, run)
		pickups = pickup_state.get_pickups()
		if pickups.any(func(p: Dictionary) -> bool: return str(p.get("kind", "")) == "ember"):
			break
	await _qa_capture("03_route_pickup.png")
	var route_before: int = int(run.export_economy().muhon)
	for pickup in pickups:
		if str(pickup.get("kind", "")) in ["ember", "muhon"]:
			tower._collect_route_pickup_contacts([str(pickup.get("id", ""))])
	_qa_check(run.get_ember() == 4, "route ember contact plus one")
	var route_muhon: int = int(run.export_economy().muhon) - route_before
	var rest_id := _qa_node(tower, "rest", 1)
	_qa_arrive(tower, rest_id)
	var modal: Object = tower.get("_node_modal_state")
	for beat in range(20):
		modal.advance_campfire_dialogue()
		modal.ignite_campfire()
		modal.advance_campfire_presentation(2.0)
		if modal.is_campfire_choice_ready():
			break
	var purified: Dictionary = tower.execute_node_action(EmberRest.ACTION_REST)
	_qa_check(bool(purified.get("applied", false)) and run.get_ember() == 6, "purify plus two")
	await _qa_capture("04_purify.png")
	var shop_id := _qa_node(tower, "shop", 1)
	_qa_arrive(tower, shop_id)
	var purchase: Dictionary = tower._execute_shop_purchase("ember_1")
	_qa_check(bool(purchase.get("applied", false)) and run.get_ember() == 7, "shop 1000 gold plus one")
	await _qa_capture("05_shop.png")
	var floor_two := _qa_node(tower, "boss", 2)
	_qa_arrive(tower, floor_two)
	_qa_check(run.get_ember() == 8 and run.ember_floor_grant_history == [2], "floor two heal clamps once")
	var transition_deadline := Time.get_ticks_msec() + 60000
	while event_driver.is_stage_transition_loading_active() and Time.get_ticks_msec() < transition_deadline:
		await process_frame
	_qa_check(not event_driver.is_stage_transition_loading_active() and score.is_ember_mode(), "second battle configures carried ember")
	_qa_check(score.get_loss_goal() == 8, "second battle retains max and current")
	for point in range(8):
		event_driver.handle_score_event("boss", _scene, _registry)
	_qa_check(score.is_player_defeated() and run.get_ember() == 0, "zero ember defeat")
	# Explicitly retain three gems to prove the mode bypass, independent of
	# zero-default/import/bundle contracts covered by the headless seal.
	run.set("_chance_gems", 3)
	var settled: bool = tower.resolve_defeat(_registry, _scene, Callable(), Callable())
	_qa_check(settled and not _registry.get_instance("defeat_chance_gems_continue_screen").is_active(), "three gems cannot continue ember defeat")
	await _qa_capture("06_defeat.png")
	_result["muhon_observed"] = {"clear_bonus": bonus, "battle_stars": 0,
		"route_muhon": route_muhon, "card_spend": card_spend,
		"segment_net": bonus + route_muhon - card_spend,
		"fixture": "paused deterministic score/contact boundaries; no battle object hits"}
	_result["seven_point_comparison"] = _qa_legacy_economy(tower.get_map_seed(), pickups)
	_result["seven_point_comparison_complete"] = bool(_result["seven_point_comparison"].get("accepted", false))
	_qa_check(_result["seven_point_comparison_complete"], "same path seven point economy replay")
	var previous_flag := OS.get_environment("TOWER_ASCENT_EMBER_RULES")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
	score.reset()
	for point in range(6):
		score.player_scored()
	_qa_check(not score.is_match_won() and score.get_win_goal() == 7, "flag off six points incomplete")
	score.player_scored()
	_qa_check(score.is_match_won() and not score.is_ember_mode(), "flag off seventh point wins")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", previous_flag)
	_qa_finish(run)


func _qa_legacy_economy(map_seed: int, pickups: Array) -> Dictionary:
	var previous_flag := OS.get_environment("TOWER_ASCENT_EMBER_RULES")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
	var legacy := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd").new()
	var prepared := legacy.prepare_vertical_slice_combat(null, {"run_id": "ember-qa-legacy-comparison",
		"current_stage": 1, "map_seed": map_seed, "registry": _registry, "run_state": {"muhon": 10}})
	legacy.set("_active_owner", _scene)
	legacy.set("_active_registry", _registry)
	var rules := preload("res://scripts/core/match_score_state.gd").new()
	for point in range(4):
		rules.boss_scored()
	for point in range(7):
		rules.player_scored()
	var bonus_result := legacy.apply_victory_margin_reward(rules.player_score, rules.boss_score)
	var legacy_pickups: Array = legacy.get("_route_pickup_state").get("_pickups")
	legacy_pickups.assign(pickups.duplicate(true))
	var run: Object = legacy.get_ember_run_state()
	var before: int = int(run.export_economy().muhon)
	for pickup in legacy_pickups:
		pickup["consumed"] = false
		if str(pickup.get("kind", "")) == "muhon":
			legacy._collect_route_pickup_contacts([str(pickup.get("id", ""))])
	var route: int = int(run.export_economy().muhon) - before
	var bonus: int = int(bonus_result.get("amount", 0))
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", previous_flag)
	return {"accepted": prepared and rules.is_match_won() and bool(bonus_result.get("applied", false)),
		"clear_bonus": bonus, "battle_stars": 0, "route_muhon": route, "card_spend": 0,
		"segment_net": bonus + route, "map_seed": map_seed,
		"fixture": "same owner/build and route contact payload replay; no battle object hits or legacy card purchase"}


func _qa_press(key: int) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	EmberInput.new().handle_unhandled_input(event, _scene, _registry,
		Callable(_registry, "get_instance"), {"battle_initialized": true, "stage_landing_intro_started": true})


func _qa_route_seed() -> int:
	# Pick an existing generated route containing the two recovery consumers;
	# never insert a synthetic node or change an event after it is rolled.
	var generator := preload("res://scripts/tower_ascent/tower_ascent_map_generator.gd").new()
	for candidate in range(1, 257):
		var graph := generator.generate_tower(candidate)
		var pool := preload("res://scripts/tower_ascent/tower_ascent_question_node_pool.gd").new()
		pool.begin_run(candidate)
		var has_shop := false
		var has_rest := false
		for phase in graph.get("phases", []):
			for node in phase.get("nodes", []):
				if EmberTuning.ember_floor(node) != 1:
					continue
				if str(node.get("kind", "")) == "shop":
					has_shop = true
				if str(node.get("kind", "")) == "question":
					var event: Dictionary = pool.resolve_node(str(node.get("id", "")))
					has_rest = has_rest or str(event.get("modal_kind", "")) == "rest"
		if has_rest and has_shop:
			return candidate
	_qa_check(false, "generated recovery route seed unavailable")
	return 20260907


func _qa_node(tower: Object, kind: String, floor_number: int) -> String:
	for node in tower.get_graph_nodes():
		if EmberTuning.ember_floor(node) != floor_number:
			continue
		var node_id := str(node.get("id", ""))
		var graph_kind := str(node.get("kind", ""))
		if kind == "rest" and graph_kind == "question":
			var pool: Object = tower.get("_question_node_pool")
			var resolved: Dictionary = pool.resolve_node(node_id)
			if str(resolved.get("modal_kind", "")) == "rest":
				return node_id
		elif graph_kind == kind:
			return node_id
	_qa_check(false, "missing route fixture %s floor %d" % [kind, floor_number])
	return ""


func _qa_arrive(tower: Object, node_id: String) -> void:
	if node_id.is_empty():
		return
	tower.set("_selected_target_id", node_id)
	tower._complete_map_transition()
	_qa_check(tower.get_current_node_id() == node_id, "confirmed arrival " + node_id)


func _qa_check(accepted: bool, label: String) -> void:
	_qa_checks.append({"accepted": accepted, "label": label})
	_qa_failed = _qa_failed or not accepted
	print("EMBER_QA %s %s" % ["PASS" if accepted else "FAIL", label])


func _qa_capture(name: String) -> void:
	await _observe_seconds(0.7)
	_scene.request_battle_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var capture := _save_capture(name)
	_qa_captures.append(capture)
	_qa_check(bool(capture.get("captured", false)) and capture.get("size", []) == [2020, 1246], "Vulkan " + name)


func _qa_finish(run: Object) -> void:
	_result["ember_checks"] = _qa_checks
	_result["ember_captures"] = _qa_captures
	_result["ember_history"] = run.get_ember_history()
	_result["ember_economy"] = run.export_economy()
	_qa_check(_qa_captures.size() == 6, "six captures complete")
	_finish("ember production boundary QA", not _qa_failed)
	if bool(_result.get("collected", false)):
		print("stutter_f_ember_rules_perf_probe: ok")

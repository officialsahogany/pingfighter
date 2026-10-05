extends SceneTree

const Score := preload("res://scripts/core/match_score_state.gd")
const Run := preload("res://scripts/tower_ascent/tower_ascent_run_state.gd")
const Ember := preload("res://scripts/core/ember_run_life_state.gd")
const ScoreEvent := preload("res://scripts/core/match_score_event_controller.gd")
const Board := preload("res://scripts/hud/scoreboard_state.gd")
const Round := preload("res://scripts/core/round_flow_state.gd")
const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const Map := preload("res://scripts/tower_ascent/tower_ascent_map_generator.gd")
const Rest := preload("res://scripts/tower_ascent/tower_ascent_rest_node.gd")
const Pickup := preload("res://scripts/tower_ascent/tower_ascent_route_pickup_state.gd")
const Transaction := preload("res://scripts/tower_ascent/tower_ascent_node_action_transaction.gd")
const Probe := preload("res://tools/stutter_f_ember_rules_fixture.gd")
const Copy := preload("res://scripts/tower_ascent/ember_localization.gd")
const RowPresentation := preload("res://scripts/hud/ember_round_presentation.gd")
const Rating := preload("res://scripts/ui/stage_clear_result_summary_builder.gd")
const RewardFixtures := preload("res://tests/tower_reward_pick_smoke.gd")
const OfferFixtures := preload("res://tests/tower_reward_pick_v3_offer_smoke.gd")
const Offer := preload("res://scripts/tower_ascent/tower_reward_pick_offer_builder.gd")
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const MatchFlow := preload("res://scripts/core/battle_scene_match_flow_driver.gd")
const Loot := preload("res://scripts/core/victory_loot_phase_state.gd")
const InputController := preload("res://scripts/core/battle_scene_input_controller.gd")
const Tips := preload("res://scripts/core/battle_loading_tips.gd")
const DrawSceneContext := preload("res://scripts/core/battle_draw_scene_context.gd")
const PrewarmPlan := preload("res://scripts/core/battle_scene_update_prewarm_plan.gd")
const Ponk := preload("res://scripts/stages/stage4/stage4_ponk_skill_state.gd")
const Illusion := preload("res://scripts/stages/stage4/stage4_ponk_illusion_state.gd")
var _failures: Array[String] = []


class Registry:
	extends RefCounted
	var entries: Dictionary = {}
	var requested_keys: Array[String] = []
	func get_instance(key: String) -> Object:
		requested_keys.append(key)
		return entries.get(key, null)


class Presentation:
	extends RefCounted
	func is_final_extinguish_active() -> bool:
		return true


class CancelScore:
	extends RefCounted
	var foul := true
	func try_trigger_foul_whistle(_loss_type: String, _deps: Dictionary) -> bool:
		return foul
	func try_trigger_revival(_loss_type: String, _deps: Dictionary) -> bool:
		return not foul


class RewardRuntime:
	extends "res://tests/tower_reward_pick_smoke.gd".FakeRuntimeState
	func _capture_resume_pre_choice_velocity(_owner: Object) -> void:
		pass
	func _pause_skill_cooldowns_for_choice(_owner: Object, _registry: Object) -> void:
		pass
	func _resume_skill_cooldowns_for_choice() -> void:
		pass
	func _try_arm_resume_safety(_owner: Object, _registry: Object) -> void:
		pass


class RejectDebitRun:
	extends "res://scripts/tower_ascent/tower_ascent_run_state.gd"
	func apply_economy_transaction(_costs: Dictionary, _rewards: Dictionary = {}) -> Dictionary:
		return {"accepted": false, "reason": "fixture_debit_rejected"}


class TransitionFixture:
	extends "res://scripts/core/battle_scene_match_event_driver.gd"
	# Replace heavyweight asset/weather resets only. The production work-step
	# still installs the next encounter's ember goals after the score reset.
	func begin_tower_boss_transition(owner: Object, registry: Object, encounter: Dictionary, _resume_gauntlet_plan: Dictionary = {}) -> bool:
		_tower_transition_encounter = encounter
		_stage_transition_loading_work_step = 2
		_run_stage_transition_loading_work_step(owner, registry, int(encounter.stage))
		return true
	func _reset_match_for_stage_transition(_owner: Object, registry: Object) -> void:
		registry.get_instance("match_score_state").reset()
		registry.get_instance("scoreboard_state").reset()
	func _clear_owner_weather(_owner: Object) -> void:
		pass
	func _clear_weather_runtime_state_for_stage_transition(_registry: Object) -> void:
		pass
	func _sync_selection_stage(_owner: Object, _stage: int) -> void:
		pass


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var previous := OS.get_environment("TOWER_ASCENT_EMBER_RULES")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "")
	_check(preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd").is_ember_rules_enabled(), "default ember flag enabled")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "1")
	for fights in [0, 1, 2, 3, 5]:
		var floor_run := Run.new()
		floor_run.begin("fb25-floor-rule-%d" % fights)
		floor_run.ember_current = 1
		var amount: int = [2, 2, 3, 4, 4][[0, 1, 2, 3, 5].find(fights)]
		_check(floor_run.try_grant_floor_transition_ember(2, Tuning.floor_ember_amount(fights)) and floor_run.get_ember() == 1 + amount,
			"fb25 previous fights %d grant %d" % [fights, amount])
		_check(not floor_run.try_grant_floor_transition_ember(2, amount) and floor_run.ember_history.size() == 1,
			"fb25 duplicate floor never pays twice %d" % fights)
	_test_score_and_carry()
	_test_draw_deps_and_prewarm()
	_test_save_heal_economy()
	_test_nodes_pickups()
	_test_offer_exposure()
	_test_production_reward_input()
	_test_capacity_rollback()
	_test_cancel_deuce_stakes()
	_test_production_phase_and_copy()
	_test_terminal_phase_consumers()
	_test_ponk_illusion_last_ember_unlock()
	_test_stage2_pressure_last_ember_both()
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
	_test_legacy()
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", previous)
	if not _failures.is_empty():
		for failure in _failures:
			push_error(failure)
		print("ember_run_life_rules_smoke: FAILED count=%d" % _failures.size())
		quit(1)
		return
	print("ember_run_life_rules_smoke: ok")
	quit(0)


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
	else:
		print("EMBER_SEAL %s" % label)


func _test_draw_deps_and_prewarm() -> void:
	var run := Run.new()
	run.begin("draw-deps-rev1")
	var score := Score.new()
	score.configure_ember_goal(7, 3)
	var ember := Ember.new()
	ember.begin_battle(run, score)
	var registry := Registry.new()
	registry.entries["ember_run_life_state"] = ember
	var builder := DrawSceneContext.new()
	var full := builder.build_scene_deps(registry, null, null)
	_check(full.has("ember_run_life_state") and full.get("ember_run_life_state") == ember and ember.rules_active, "rev1 full draw deps expose active ember owner")
	_check(registry.requested_keys.count("ember_run_life_state") == 1, "rev1 full draw requests ember exactly once")
	var owner := RewardFixtures.FakeOwner.new()
	var plan := PrewarmPlan.new()
	var routes := 0
	for stage in range(1, 8):
		for character in ["smasher", "viper", "optimus", "soldier", "blacksmith"]:
			owner.current_stage = stage
			owner.selected_character_type = character
			registry.requested_keys.clear()
			var deps := builder.build_scene_deps(registry, null, null, {
				"current_stage": stage, "selected_character_type": character,
			})
			_check(deps.has("ember_run_life_state") and deps.get("ember_run_life_state") == ember, "rev1 common draw deps expose ember stage=%d character=%s" % [stage, character])
			var warm_keys := plan.get_match_flow_context_keys(owner)
			_check(registry.requested_keys.count("ember_run_life_state") == 1 and warm_keys.count("ember_run_life_state") == 1, "rev1 ember draw/prewarm key equality stage=%d character=%s" % [stage, character])
			routes += 1
	_check(routes == 35 and run.get_ember_history().is_empty(), "rev1 draw routes and run-owned get_ember_history contract")


func _test_offer_exposure() -> void:
	var registry := OfferFixtures.FakeRegistry.new()
	registry.instances = {
		"runtime_perk_state": OfferFixtures.FakeRuntimeState.new(),
		"runtime_perk_catalog": OfferFixtures.FakeCatalog.new(),
		"tower_ascent_unlock_store": OfferFixtures.FakeUnlockStore.new(),
		"smasher_skill_config": OfferFixtures.FakeSkillConfig.new(),
	}
	var builder := Offer.new()
	var exposed := 0
	for sample in range(1000):
		var context := {"node_resolution_id": "ember-offer-%d" % sample,
			"boss_slot_id": "floor_01_dalji", "floor": 1, "ember_card_available": true}
		var result := builder.build_offer(context, OfferFixtures.FakeOwner.new(), registry)
		var count := 0
		for choice in result.get("choices", []):
			if str(choice.get("reward_pick_kind", "")) == "ember_capacity":
				count += 1
				if int(choice.get("reward_pick_cost", 0)) != 1:
					_failures.append("ember offer cost")
		if count > 1:
			_failures.append("ember offer duplicate")
		exposed += count
	_check(exposed >= 210 and exposed <= 290, "j final card exposure=%d/1000" % exposed)
	# 2026-09-14: the loading tips 13 / 17 carry the ember win/loss copy
	# themselves (battle_loading_tips.gd) instead of swapping in the generic
	# Copy.text(4) line. ember_mode=true (tower loading) must read that copy in
	# every locale; ember_mode=false (online route, classic 7-point play) must
	# swap to the classic copy with no ember term at all.
	for locale in Copy.COPY:
		var ember_word: String = Copy.text(0, locale).to_lower()
		var win_tip: String = Tips.tip_text_for_language(13, locale, {}, "", {"ember_mode": true})
		var loss_tip: String = Tips.tip_text_for_language(17, locale, {}, "", {"ember_mode": true})
		var classic_win: String = Tips.tip_text_for_language(13, locale, {}, "", {"ember_mode": false})
		_check(win_tip == Tips.tip_text_for_language(13, locale) and loss_tip == Tips.tip_text_for_language(17, locale)
			and win_tip.to_lower().contains(ember_word) and loss_tip.to_lower().contains(ember_word)
			and classic_win.contains("7") and not classic_win.to_lower().contains(ember_word), "ember tips " + locale)
	# GRT-053 개정(2026-09-13): 비종료 득점 반올림·6 캡·보스 마지막 불씨 = 6. 옛 임계 3/4/6 은
	# 모든 보스 불씨에서 승리 전 발동 기회가 있고(표 값 그대로), 7 은 종료 득점 전용이다.
	var phase_score := Score.new()
	var first_hit := {2: [1, 1, 1], 3: [2, 2, 2], 4: [2, 2, 3], 5: [2, 3, 4], 6: [3, 3, 5], 7: [3, 4, 6], 8: [3, 4, 7]}
	for boss_goal in first_hit.keys():
		phase_score.configure_ember_goal(7, boss_goal)
		var expected: Array = first_hit[boss_goal]
		for index in range(3):
			var old_threshold: int = [3, 4, 6][index]
			var first_point: int = expected[index]
			phase_score.force_score(first_point - 1, 0)
			_check(phase_score.get_boss_phase_score() < old_threshold, "n phase below %d/%d" % [boss_goal, old_threshold])
			phase_score.force_score(first_point, 0)
			_check(phase_score.get_boss_phase_score() >= old_threshold and Score.boss_phase_trigger_score(phase_score.get_snapshot()) >= old_threshold,
				"n phase crosses %d/%d at point %d" % [boss_goal, old_threshold, first_point])
		phase_score.force_score(boss_goal - 1, 0)
		_check(phase_score.get_boss_phase_score() == Score.BOSS_PHASE_LAST_EMBER_SCORE
			and Score.boss_phase_trigger_score(phase_score.get_snapshot()) < 7, "n last ember projects 6 and never 7 for %d" % boss_goal)
		phase_score.force_score(boss_goal, 0)
		_check(phase_score.get_boss_phase_score() == 7 and Score.boss_phase_trigger_score(phase_score.get_snapshot()) == -1, "n terminal projects 7 and trigger -1 for %d" % boss_goal)
	phase_score.configure_ember_goal(7, 7)
	for point in range(0, 7):
		phase_score.force_score(point, 0)
		_check(phase_score.get_boss_phase_score() == point, "n seven-ember projection is identity at %d" % point)


func _test_capacity_rollback() -> void:
	var flow := Flow.new()
	var run := RejectDebitRun.new()
	flow.set("_run_state", run)
	flow.prepare_vertical_slice_combat(RewardFixtures.FakeOwner.new(), {
		"run_id": "ember-rollback", "map_seed": 919, "run_state": {"muhon": 10}})
	var before := run.export_economy()
	var result := flow.apply_reward_pick_purchase(0,
		{"id": "tower_ember_capacity", "reward_pick_kind": "ember_capacity"}, 2, Callable())
	_check(not bool(result.get("applied", false)) and run.export_economy() == before,
		"j production debit failure rolls capacity history and balance back")


func _test_cancel_deuce_stakes() -> void:
	var score := Score.new()
	var run := Run.new()
	run.begin("cancel-and-stakes")
	score.configure_ember_goal(7, 7)
	var ember := Ember.new()
	ember.begin_battle(run, score)
	var board := Board.new()
	var round_state := Round.new()
	var registry := Registry.new()
	var ball := preload("res://scripts/ball/ball_intensity.gd").new()
	registry.entries = {"ember_run_life_state": ember, "match_score_state": score, "ball_intensity": ball}
	var deps := {"registry": registry, "score_state": score, "scoreboard_state": board,
		"round_state": round_state, "current_stage": 1}
	var events := ScoreEvent.new()
	for point in range(6):
		events.handle_score_event("boss", deps, {})
	for point in range(6):
		events.handle_score_event("player", deps, {})
	_check(not score.deuce_mode and not round_state.has_pending_deuce_entry_announcement(),
		"deuce entry absent at actual six-six ember boundary")
	var builder := preload("res://scripts/core/battle_frame_flow_deps_builder.gd").new()
	builder._sync_ball_intensity_stakes(registry)
	_check(ball.stakes_deuce_mode and ball.stakes_player_can_win and ball.stakes_boss_can_win,
		"n production ball stakes both last ember")
	score.configure_ember_goal(3, 6)
	score.force_score(5, 0)
	builder._sync_ball_intensity_stakes(registry)
	_check(not ball.stakes_deuce_mode and ball.stakes_player_can_win and not ball.stakes_boss_can_win,
		"n production ball stakes asymmetric match point")
	score.configure_ember_goal(7, 7)
	score.force_score(3, 6)
	var cancel := CancelScore.new()
	deps["mythic_item_runtime"] = cancel
	var before := run.export_economy()
	events.handle_score_event("boss", deps, {})
	_check(run.export_economy() == before and score.boss_score == 6,
		"b cancelled foul leaves run and score unchanged")
	cancel.foul = false
	events.handle_score_event("boss", deps, {})
	_check(run.export_economy() == before and score.boss_score == 6 and score.player_score == 0 and score.is_ember_mode(),
		"b cancelled lethal revival retains confirmed losses and run")


func _test_production_phase_and_copy() -> void:
	var score := Score.new()
	score.configure_ember_goal(7, 3)
	var map_state := preload("res://scripts/stages/stage4/stage4_map_state.gd").new()
	var awakening := preload("res://scripts/stages/stage7/stage7_akamu_awakening_state.gd").new()
	var first := score.player_scored()
	map_state.handle_score_event("player", first)
	awakening.handle_score_event(first)
	_check(not map_state.destruction_pending_next_round and not awakening.trigger_armed,
		"n production phase below fraction after first of three")
	var second := score.player_scored()
	map_state.handle_score_event("player", second)
	awakening.handle_score_event(second)
	_check(map_state.destruction_pending_next_round and awakening.trigger_armed,
		"n production map and awakening cross fraction at second of three")
	var rage := preload("res://scripts/stages/stage2/stage2_boss_rage_state.gd").new()
	_check(not rage.reserve_crisis({"current_stage": 2, "ember_mode": true, "last_ember_both": false, "player_score": 6}, 6),
		"n production crisis ignores raw six in ember mode")
	_check(rage.reserve_crisis({"current_stage": 2, "ember_mode": true, "last_ember_both": true, "player_score": 1}, 6),
		"n production crisis consumes last ember both")
	var language := preload("res://scripts/core/language_settings.gd")
	var old_override := str(language._test_locale_override)
	var footer := preload("res://scripts/hud/scoreboard_overlay_footer_renderer.gd").new()
	for locale in Copy.COPY:
		language.set_test_locale_override(locale)
		var actions := Rest.new().build_actions("localized-rest", Run.new())
		_check(str(actions[0].get("label", "")) == "[%s]" % Copy.text(1, locale),
			"g production rest action renamed " + locale)
		_check(footer.resolve_rule_copy(false, 3, true).right == Copy.finish_rule(locale),
			"production ember footer " + locale)
	language.set_test_locale_override(old_override)


func _test_production_reward_input() -> void:
	var owner := RewardFixtures.FakeOwner.new()
	var registry := RewardFixtures.FakeRegistry.new()
	var flow := Flow.new()
	var score := Score.new()
	var ember := Ember.new()
	var board := Board.new()
	var loot := Loot.new()
	registry.instances = {
		"tower_ascent_flow_owner": flow, "match_score_state": score,
		"battle_scene_readiness_controller": preload("res://scripts/core/battle_scene_readiness_controller.gd").new(),
		"battle_scene_match_event_driver": TransitionFixture.new(),
		"ember_run_life_state": ember, "scoreboard_state": board, "victory_loot_phase_state": loot,
		"runtime_perk_state": RewardRuntime.new(),
		"runtime_perk_catalog": RewardFixtures.FakeCatalog.new(),
		"smasher_skill_config": RewardFixtures.FakeSkillConfig.new(),
		"tower_ascent_unlock_store": RewardFixtures.FakeUnlockStore.new(),
		"runtime_perk_overlay_renderer": RewardFixtures.FakeCardRenderer.new(),
		"runtime_perk_icon_renderer": RewardFixtures.FakeIconRenderer.new(),
	}
	_check(flow.prepare_vertical_slice_combat(owner, {"run_id": "ember-production", "current_stage": 1,
		"map_seed": 919, "registry": registry, "run_state": {"muhon": 10}}), "production combat prepared")
	_check(flow.configure_ember_battle(registry), "production ember configured")
	var run: Object = flow.get_ember_run_state()
	score.configure_ember_goal(7, 3)
	ember.begin_battle(run, score)
	var deps := {"score_state": score, "scoreboard_state": board, "registry": registry, "round_state": Round.new()}
	var events := ScoreEvent.new()
	for point in range(4):
		events.handle_score_event("boss", deps, {})
	for point in range(3):
		events.handle_score_event("player", deps, {})
	var driver := MatchFlow.new()
	var started: bool = driver._try_start_victory_presentation(registry, owner, Callable())
	_check(started and loot.is_reward_pick_active(), "production 3:4 victory enters reward cards")
	_check(run.get_ember() == 3 and int(run.export_economy().muhon) == 13, "production loss carry and boss maximum bonus three")
	var reward_history: Array = flow.get("_victory_margin_reward_history")
	_check(reward_history.size() == 1 and int(reward_history[0].amount) == 3
		and int(reward_history[0].boss_ember_total) == 3, "A7 history includes boss total and exact reward")
	if not loot.is_reward_pick_active():
		return
	var reward_model: Dictionary = loot.get("_reward_pick_state").build_view_model()
	_check(str(reward_model.get("balance_text", "")) == "13", "A7 reward screen uses updated balance")
	var balance_renderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd").new()
	var balance_rows := balance_renderer.build_tower_reward_balance_rows(Vector2(2020, 1246), Vector2(600, 100), 1.0, str(reward_model.balance_text))
	_check(balance_rows.size() == 1 and str(balance_rows[0].text) == "13", "A7 production balance row carries updated amount")
	var choice := {"id": "tower_ember_capacity", "reward_pick_kind": "ember_capacity"}
	var bought := flow.apply_reward_pick_purchase(0, choice, 1, Callable())
	_check(bool(bought.get("applied", false)) and run.get_ember_max() == 7
		and run.get_ember() == 4 and int(run.export_economy().muhon) == 12, "production charge transaction debits one")
	_check(int(flow.get_reward_pick_context().get("ember_card_purchases", -1)) == 1, "A2 production context carries completed purchase count")
	# 실제 흐름은 최종 승리 핸드오프(release_final_victory_handoff)로 스코어보드를 닫은 뒤
	# 보상 카드에 들어가므로 매-프레임 ember.sync() 가 돌지 않는다. 승자의 여유 구매 경로가
	# 전투 표시 투영을 직접 동기화해야 상단 띠 불씨 줄이 즉시 4 를 보여준다(경로 픽업과 동일).
	_check(int(ember.player_current) == 4 and str(ember.last_event.get("kind", "")) == "card",
		"reward ember card syncs the battle life projection immediately")
	var relight_now := int(ember.last_event.get("msec", 0)) + 10
	RowPresentation.update_presentation({"ember_run_life_state": ember, "round_state": Round.new()}, relight_now)
	var relight: Dictionary = RowPresentation.get_row_payload(ember).get("envelope", {})
	_check(float(relight.get("pickup_elapsed", -1.0)) >= 0.0 and int(relight.get("pickup_from", -1)) == 3
		and int(relight.get("pickup_to", -1)) == 4 and bool(relight.get("animating", false)),
		"reward ember card relights the fourth top-bar flame like a route pickup")
	var duplicate := flow.apply_reward_pick_purchase(1, choice, 2, Callable(), Callable(), 1)
	_check(not bool(duplicate.get("applied", false)), "production refreshed board cannot repeat capacity")
	var press := InputEventKey.new()
	press.keycode = KEY_SPACE
	press.pressed = true
	InputController.new().handle_unhandled_input(press, owner, registry,
		Callable(registry, "get_instance"), {"battle_initialized": true, "stage_landing_intro_started": true})
	_check(not loot.is_active() and flow.get_phase_name() == "ROUTE_AIM", "production input router cards to next route")
	var snapshot: Dictionary = flow.export_snapshot()
	var restored := Run.new()
	_check(restored.restore_snapshot(snapshot) and restored.export_economy() == run.export_economy(), "p run economy serialization retains ember fields")
	_check(flow.export_persistable_snapshot().is_empty(), "p ROUTE_AIM is not a stable save boundary")
	var floor_two := ""
	for node in flow.get_graph_nodes():
		if Tuning.ember_floor(node) == 2 and bool(node.get("gatekeeper", false)):
			floor_two = str(node.get("id", ""))
			break
	_check(not floor_two.is_empty(), "production floor two target exists")
	if not floor_two.is_empty():
		flow.set("_selected_target_id", floor_two)
		flow._complete_map_transition()
		_check(run.get_ember() == 6 and run.ember_floor_grant_history == [2], "production confirmed arrival heals once")
		_check(score.is_ember_mode() and score.get_loss_goal() == 6 and score.boss_score == 0,
			"production transition reset installs carried goals")
		var arrival_snapshot: Dictionary = flow.export_snapshot()
		var arrival_economy: Dictionary = arrival_snapshot.get("run_state", {})
		_check(arrival_economy.get("ember_floor_grant_history", []) == [2], "p floor history serialized in run economy")
		var carried := Run.new()
		carried.restore_snapshot(arrival_snapshot)
		_check(not carried.try_grant_floor_transition_ember(2) and carried.get_ember() == 6,
			"p restored arrival cannot pay twice")
	registry.instances.clear()


func _test_terminal_phase_consumers() -> void:
	var variants := preload("res://scripts/stages/stage2/stage2_boss_variant_skill_state.gd").new()
	var ponk := preload("res://scripts/stages/stage4/stage4_ponk_skill_state.gd").new()
	var map_state := preload("res://scripts/stages/stage4/stage4_map_state.gd").new()
	var akamu := preload("res://scripts/stages/stage7/stage7_akamu_state.gd").new()
	var tetriser := preload("res://scripts/stages/stage6/stage6_tetriser_state.gd").new()
	var shield: Object = tetriser.get("_crystal_shield")
	var minotaur := preload("res://scripts/stages/stage8/stage8_minotaur_state.gd").new()
	var stage3: Object = preload("res://scripts/stages/stage3/stage3_boss_skill_state.gd").new()
	var effects := preload("res://scripts/effects/battle_effects_update_controller.gd").new()
	var run := Run.new()
	run.begin("terminal-phase-rev1")
	var score := Score.new()
	var board := Board.new()
	var ember := Ember.new()
	var registry := Registry.new()
	registry.entries = {"match_score_state": score, "scoreboard_state": board, "ember_run_life_state": ember}
	registry.entries.merge({"stage2_boss_skill_state": variants, "stage3_boss_skill_state": stage3,
		"stage4_map_state": map_state, "stage4_ponk_skill_state": ponk, "stage6_tetriser_state": tetriser,
		"stage7_akamu_state": akamu, "stage8_minotaur_state": minotaur})
	var events := ScoreEvent.new()
	var deps := {"score_state": score, "scoreboard_state": board, "round_state": Round.new(), "registry": registry,
		"stage2_boss_skill_state": variants, "stage3_boss_skill_state": stage3, "stage4_map_state": map_state,
		"stage4_ponk_skill_state": ponk, "stage6_tetriser_state": tetriser, "stage7_akamu_state": akamu,
		"stage8_minotaur_state": minotaur}
	var result_owner := RewardFixtures.FakeOwner.new()
	var result_context := preload("res://scripts/core/stage_clear_result_runtime_context_handler.gd").new()
	for stage in [2, 3, 4, 6, 7, 8]:
		for variant in (["arachne", "molewang", "cheongringwi"] if stage == 2 else (["yeonmyo", "alice", "teddy_bear"] if stage == 3 else ["default"])):
			if stage == 3:
				stage3 = (preload("res://scripts/stages/stage3/stage3_alice_boss_state.gd").new() if variant == "alice"
					else (preload("res://scripts/stages/stage3/stage3_teddy_bear_boss_state.gd").new() if variant == "teddy_bear"
					else preload("res://scripts/stages/stage3/stage3_boss_skill_state.gd").new()))
				registry.entries["stage3_boss_skill_state"] = stage3
				deps["stage3_boss_skill_state"] = stage3
			variants.reset()
			variants.active_variant = variant
			ponk.reset()
			map_state.reset()
			akamu.reset()
			stage3.reset()
			shield.reset(true)
			score.configure_ember_goal(7, 2)
			score.force_score(1, 0)
			if stage == 3:
				stage3.handle_score_event("player", score.get_snapshot(), {})
				_check(stage3.is_kuromi_awakening_active(), "two-ember first point can start Kuromi before terminal score")
			ember.begin_battle(run, score)
			deps.current_stage = stage
			events.handle_score_event("player", deps, {})
			_check(score.is_match_won() and board.is_match_won(), "terminal phase production final score stage=%d variant=%s" % [stage, variant])
			var context := {"current_stage": stage, "stage_boss_variant": variant, "waiting_for_serve": true, "ball_active": false}
			effects._merge_score_context(context, score)
			_check(Score.is_boss_phase_terminal(context), "terminal phase reaches live effects context stage=%d" % stage)
			if stage == 3:
				context["enraged_boss_active"] = true
				stage3.update(0.01, context, {})
			if stage == 8:
				minotaur.update(0.01, context, {})
			if variant == "cheongringwi":
				context["enraged_boss_active"] = true
				_check(int(variants.call("_get_pressure_level", context)) == 0
					and not bool(variants.call("_is_water_cannon_unlocked", context)), "terminal Cheongringwi suppresses crisis and cannon even when enraged")
			variants.reset_round()
			shield.update(0.0, context)
			ponk.reset_round()
			var awakening: Object = akamu.get("_awakening_state")
			awakening.sync_trigger(context)
			_check(not variants.arachne_state.rage_pending and not variants.arachne_state.rage_active
				and not variants.molewang_state.friend_moles_pending, "terminal variants cannot launch at scoreboard reset %s" % variant)
			var ponk_snapshot: Dictionary = ponk.get_debug_snapshot()
			_check(not map_state.destruction_pending_next_round and not bool(ponk_snapshot.get("illusion_unlocked", false))
				and not bool(ponk_snapshot.get("illusion_active", false)), "terminal Ponk has no map or illusion reservation")
			_check(shield.phase == "idle" and not shield.pending_activation and shield.shield_blocks.is_empty(), "terminal shield has no pending phase or blocks")
			_check(not awakening.trigger_armed and not awakening.intro_pending and not awakening.try_begin_intro(false), "terminal Akamu cannot start delayed intro")
			var kuromi: Object = stage3.get("_kuromi_awakening_state")
			_check(not kuromi.is_active() and not bool(kuromi.get("kuromi_awakened")), "terminal Kuromi cannot newly awaken including forced update")
			_check(not minotaur.awakened and not minotaur.try_begin_pending_awakening(), "terminal Minotaur retains inactive phase policy")
			# Production result cleanup and next-battle reset must also discard
			# reservations. Reusing the same owners detects cross-battle carry.
			result_owner.current_stage = stage
			var shown := preload("res://scripts/core/stage_clear_result_show_state_data.gd").build_show_state(
				result_owner, registry, Callable(), Callable(), {}, null, result_context, null, null, null, null)
			_check(bool(shown.get("shown", false)) and int(shown.get("player_score", 0)) == 2, "terminal two-ember score opens production result show state")
			_check(not variants.arachne_state.rage_pending and not variants.molewang_state.friend_moles_pending
				and not kuromi.is_active() and not bool(ponk.get_debug_snapshot().get("illusion_active", false))
				and not shield.has_runtime_state() and not awakening.intro_pending, "terminal production result has no pending phase or active phase FX")
			preload("res://scripts/core/match_reset_controller.gd").new().reset_for_stage_transition(deps, {})
			score.configure_ember_goal(7, 2)
			context.clear()
			effects._merge_score_context(context, score)
			_check(not Score.is_boss_phase_terminal(context) and not variants.arachne_state.rage_pending and not variants.molewang_state.friend_moles_pending
				and not awakening.has_runtime_state() and not bool(ponk.get_debug_snapshot().get("illusion_unlocked", false)), "terminal result to next battle clears phase state")
	# Positive controls: nonterminal 3-ember unlocks remain, and a pending map
	# request from the first point is cancelled by the two-ember terminal point.
	for variant in ["arachne", "molewang"]:
		variants.reset()
		variants.active_variant = variant
		score.configure_ember_goal(7, 3)
		score.force_score(1, 0)
		deps.current_stage = 2
		events.handle_score_event("player", deps, {})
		_check(variants.arachne_state.rage_pending if variant == "arachne" else variants.molewang_state.friend_moles_pending, "nonterminal phase still reserves %s" % variant)
		variants.reset()
	score.configure_ember_goal(7, 2)
	deps.current_stage = 4
	events.handle_score_event("player", deps, {})
	_check(map_state.destruction_pending_next_round, "first of two Ponk points reserves map phase")
	events.handle_score_event("player", deps, {})
	_check(not map_state.destruction_pending_next_round, "terminal Ponk clears earlier unconsumed map reservation")
	ponk.reset_for_result()
	registry.entries.clear()
	print("EMBER_PHASE terminal_score_to_result_to_next=10 effect_context=1 result_show_owner=1 next_reset_owner=1 nonterminal_controls=3")


func _test_ponk_illusion_last_ember_unlock() -> void:
	# 2026-09-13 퐁크 몽환포영 불씨 재튜닝: 보스 마지막 불씨(남은 1)가 되는 득점에 각성.
	# 옛 floor 환산은 층 보스 불씨 2~6 에서 6/7 에 닿지 못해 영구 잠김이었다. 환산기 개정
	# (마지막 불씨 = 6) 뒤에는 투영도 같은 지점에서 열린다 — 두 규칙이 어긋나지 않음을 봉인.
	var deps := {"current_stage": 4}
	var score := Score.new()
	for boss_ember in range(2, 8):
		var ponk := Ponk.new()
		score.configure_ember_goal(7, boss_ember)
		ponk.handle_score_event("boss", score.boss_scored(), deps)
		_check(not bool(ponk.get("illusion_unlocked")), "ponk illusion boss point keeps lock boss_ember=%d" % boss_ember)
		for point in range(1, boss_ember):
			var result: Dictionary = score.player_scored()
			ponk.handle_score_event("player", result, deps)
			var remaining := boss_ember - point
			if remaining > Illusion.ILLUSION_UNLOCK_BOSS_EMBER_REMAINING:
				_check(not bool(ponk.get("illusion_unlocked")), "ponk illusion locked at remaining=%d boss_ember=%d" % [remaining, boss_ember])
				continue
			_check(bool(ponk.get("illusion_unlocked")) and int(ponk.get("illusion_awaken_stage")) == Illusion.ILLUSION_AWAKEN_STAGE_WAIT_SERVE,
				"ponk illusion unlocks at last ember boss_ember=%d" % boss_ember)
			_check(Score.boss_phase_trigger_score(result) >= Illusion.ILLUSION_UNLOCK_PLAYER_SCORE,
				"ponk illusion owner rule agrees with the last-ember projection boss_ember=%d" % boss_ember)
		var fresh := Ponk.new()
		score.configure_ember_goal(7, boss_ember)
		score.force_score(boss_ember - 1, 0)
		var terminal: Dictionary = score.player_scored()
		_check(Score.is_boss_phase_terminal(terminal) and not Illusion.is_unlock_reached(terminal), "ponk illusion terminal snapshot is not an unlock boss_ember=%d" % boss_ember)
		fresh.handle_score_event("player", terminal, deps)
		_check(not bool(fresh.get("illusion_unlocked")), "ponk illusion terminal point does not unlock boss_ember=%d" % boss_ember)
	var ember_ponk := Ponk.new()
	score.configure_ember_goal(7, 3)
	ember_ponk.handle_score_event("player", score.player_scored(), deps)
	_check(str(_ponk_illusion_card(ember_ponk).get("trigger", "")) == "보스 마지막 불씨에 각성", "ponk illusion card copy follows ember rules")
	var live_ponk := Ponk.new()
	live_ponk.update(1.0 / 60.0, {"current_stage": 4, "ball_active": true, "serve_wait_active": false, "scoreboard_active": false, "round_serve_prepare_active": false}, {"score_state": score})
	_check(str(_ponk_illusion_card(live_ponk).get("trigger", "")) == "보스 마지막 불씨에 각성", "ponk illusion card copy syncs from live score state before any point")
	var legacy_ponk := Ponk.new()
	var legacy := Score.new()
	legacy.force_score(4, 0)
	legacy_ponk.handle_score_event("player", legacy.player_scored(), deps)
	_check(not bool(legacy_ponk.get("illusion_unlocked")), "ponk illusion seven-point rules keep five points locked")
	legacy_ponk.handle_score_event("player", legacy.player_scored(), deps)
	_check(bool(legacy_ponk.get("illusion_unlocked")), "ponk illusion seven-point rules unlock at six points")
	_check(str(_ponk_illusion_card(legacy_ponk).get("trigger", "")) == "플레이어 6점에 각성", "ponk illusion card copy keeps seven-point rules")


func _test_stage2_pressure_last_ember_both() -> void:
	# 임계 7(듀스 전용 고압 티어)은 불씨 투영이 종료 득점 전용이라 닿지 않는다 → 양쪽 마지막 불씨가 연다.
	# 이 level 은 get_pressure_snapshot() 진단값이며 낙석 수·쿨다운 동작 소비자는 없다(범위 정정 2026-09-13).
	var variants := preload("res://scripts/stages/stage2/stage2_boss_skill_state.gd").new()
	var calm := {"current_stage": 2, "ember_mode": true, "ai_mode": "champion", "boss_phase_score": 6, "player_score": 2, "match_finished": false, "last_ember_both": false}
	_check(int(variants.call("_get_pressure_level", calm)) == 1, "stage2 diagnostic pressure level: last-ember projection alone reaches cannon tier only")
	var both := calm.duplicate()
	both["last_ember_both"] = true
	_check(int(variants.call("_get_pressure_level", both)) == 2, "stage2 diagnostic pressure level: last ember both projects the high tier under ember rules")
	var enraged := both.duplicate()
	enraged["enraged_boss_active"] = true
	_check(int(variants.call("_get_pressure_level", enraged)) == 3, "stage2 diagnostic pressure level: enraged still outranks the last-ember tier")
	var terminal := both.duplicate()
	terminal["match_finished"] = true
	_check(int(variants.call("_get_pressure_level", terminal)) == 0, "stage2 diagnostic pressure level: terminal context suppresses the last-ember tier")
	var legacy := both.duplicate()
	legacy["ember_mode"] = false
	_check(int(variants.call("_get_pressure_level", legacy)) == 1, "stage2 diagnostic pressure level: seven-point rules ignore last_ember_both")


func _ponk_illusion_card(ponk: Object) -> Dictionary:
	for card in ponk.get_skill_card_hud_context().get("stage4_ponk_boss_skill_hud_skills", []):
		if str(card.get("id", "")) == "illusion_ripple":
			return card
	return {}


func _test_score_and_carry() -> void:
	var run := Run.new()
	run.begin("ember-seal", {}, [{"floor_start": 1, "floor_end": 12}])
	var score := Score.new()
	score.configure_ember_goal(7, 3)
	var ember := Ember.new()
	ember.begin_battle(run, score)
	var board := Board.new()
	var round_state := Round.new()
	var registry := Registry.new()
	registry.entries = {"ember_run_life_state": ember}
	var deps := {"registry": registry, "score_state": score, "scoreboard_state": board, "round_state": round_state, "current_stage": 1}
	var events := ScoreEvent.new()
	for index in range(4):
		events.handle_score_event("boss", deps, {})
		_check(run.get_ember() == 6 - index, "b accepted loss %d deducts once" % index)
	for index in range(3):
		events.handle_score_event("player", deps, {})
		_check(run.get_ember() == 3, "b player score leaves run unchanged %d" % index)
	_check(score.is_match_won() and not score.is_player_defeated() and board.is_match_won(), "a asymmetric 3:4 victory")
	_check(not score.deuce_mode and not round_state.has_pending_deuce_entry_announcement(), "a ember deuce disabled")
	_check(ember.boss_max == 3, "k reward source is boss maximum")
	run.raise_ember_max(1, "card")
	_check(ember.boss_max == 3, "k player capacity does not change boss reward")
	_check(ember.should_hold_final(Presentation.new(), 1000) and not ember.should_hold_final(Presentation.new(), 1900), "final hold capped 900ms")
	_check(not ember.should_hold_final(RefCounted.new(), 1000), "missing presentation zero hold")
	score.configure_ember_goal(run.get_ember(), 2)
	ember.begin_battle(run, score)
	_check(score.get_loss_goal() == 3 and ember.player_current == 3, "c second battle carries 3")
	events.handle_score_event("boss", deps, {})
	_check(run.get_ember() == 2, "c second battle loss carries")
	score.force_score(1, 2)
	_check(score.is_last_ember_both(), "last ember both asymmetric goals")
	_check(Probe.should_rearm(score), "stutter_f rearm before two ember goal")
	Probe.rearm(score, ember, run)
	_check(score.is_ember_mode() and score.player_score == 0 and score.boss_score == 0, "stutter_f rearm retains rules")
	score.force_score(score.get_win_goal() - 1, 0)
	_check(bool(score.player_scored().match_finished) and score.is_match_won(), "stutter_f clear target finishes new rule")
	score.configure_ember_goal(2, 6)
	score.force_score(0, 2)
	_check(score.is_player_defeated() and not score.is_match_won(), "a two ember defeat")
	for boss_goal in range(2, 8):
		score.configure_ember_goal(7, boss_goal)
		var last_phase := 0
		for point in range(boss_goal + 1):
			score.force_score(point, 0)
			_check(score.get_boss_phase_score() >= last_phase, "n monotone phase %d:%d" % [boss_goal, point])
			last_phase = score.get_boss_phase_score()
	_check(Rating.calculate_score_rating(3, 1, true, 3) == 3 and Rating.calculate_score_rating(6, 3, true, 6) == 2 and Rating.calculate_score_rating(3, 4, true, 3) == 1, "k rating tiers")


func _test_save_heal_economy() -> void:
	var run := Run.new()
	run.begin("save-seal", {"gold": 5000, "muhon": 10}, [{"floor_start": 1, "floor_end": 12}])
	run.apply_ember_delta(-4, "round_lost")
	_check(not run.try_grant_floor_transition_ember(1), "e no floor one heal")
	_check(run.try_grant_floor_transition_ember(2) and run.get_ember() == 5, "e floor two plus two")
	_check(not run.try_grant_floor_transition_ember(2), "e same floor no repeat")
	var snapshot := run.export_snapshot_fields()
	var restored := Run.new()
	_check(restored.restore_snapshot(snapshot) and restored.export_snapshot_fields() == snapshot, "d v11 exact roundtrip")
	_check(not restored.try_grant_floor_transition_ember(2) and restored.get_ember() == 5, "e restore no repeat")
	var legacy := snapshot.duplicate(true)
	legacy.schema_version = 10
	legacy.run_state = {"gold": 5000, "chance_gems": 3}
	_check(restored.restore_snapshot(legacy) and restored.get_ember() == 7 and restored.get_ember_max() == 7, "d v10 migration 7 of 7")
	_check(restored.get_chance_gems() == 0, "l restored gems zero")
	restored.apply_reward_bundle({"chance_gems": 3})
	_check(restored.get_chance_gems() == 0, "l bundle gems zero")
	var rest := Rest.new()
	var ids := {}
	var result: Dictionary = rest.execute_action(Rest.ACTION_REST, "rest-1", "node-rest", run, ids, Transaction.new())
	_check(bool(result.get("applied", false)) and run.get_ember() == 7 and rest.has_next_battle_full_gauge(), "g purify plus two clamp and gauge")
	_check(not bool(rest.execute_action(Rest.ACTION_TAKE_CAMPFIRE, "rest-other", "node-rest", run, ids, Transaction.new()).get("accepted", false)), "g mutually exclusive")
	run.apply_ember_delta(-5, "round_lost")
	run.ember_gameplay_floor = 5
	rest.execute_action(Rest.ACTION_REST, "rest-5", "node-rest-5", run, ids, Transaction.new())
	_check(run.get_ember() == 5, "g floor five purify plus three")
	var tx := Transaction.new()
	var shop_result := tx.apply_once("shop-1", {"gold": 1000}, {}, run, ids, Callable(run, "grant_shop_ember").bind(5))
	_check(shop_result.applied and run.get_ember() == 6 and run.export_economy().gold == 4000, "i shop one ember 1000 gold")
	_check(not run.can_buy_shop_ember(5), "i one purchase per floor")
	run.apply_ember_delta(99, "heal")
	_check(not run.can_buy_shop_ember(6), "i full cannot buy")
	_check(not run.can_buy_ember_card("full"), "j full cannot buy card")
	run.apply_ember_delta(-6, "round_lost")
	var max_before := run.get_ember_max()
	for index in range(5):
		var before := run.get_ember()
		_check(run.grant_ember_card("battle-%d" % index) and run.get_ember() == before + 1 and run.get_ember_max() == max_before, "j charge only %d" % index)
		_check(not run.grant_ember_card("battle-%d" % index), "j no reroll duplicate %d" % index)
	_check(run.get_ember() == max_before - 1 and not run.can_buy_ember_card("six"), "j five purchases retire card")
	var rollback := run.export_economy()
	run.apply_ember_delta(-3, "round_lost")
	run.restore_ember_state(rollback)
	_check(run.get_ember() == int(rollback.ember_current) and run.ember_card_purchases == 5, "j rollback restores charge and history")
	for locale in Copy.COPY:
		_check(not Copy.text(1, locale).is_empty() and not Copy.text(3, locale).is_empty(), "g seven locale %s" % locale)


func _test_nodes_pickups() -> void:
	var graph := Map.new().generate_tower(20260907)
	_check(not graph.is_empty(), "f generated map")
	var node_count := 0
	for phase in graph.get("phases", []):
		for node in phase.get("nodes", []):
			if str(node.get("kind", "")) not in ["boss", "combat"]:
				continue
			node_count += 1
			var limits := Tuning.ember_range_for_node(node)
			_check(node.has("boss_ember") and Tuning.ember_for_node(node) >= limits.x and Tuning.ember_for_node(node) <= limits.y, "f node %s range" % node.id)
	_check(node_count > 0 and graph == Map.new().generate_tower(20260907), "f seeded node amounts stable")
	var stripped_graph := graph.duplicate(true)
	for phase in stripped_graph.get("phases", []):
		for node in phase.get("nodes", []):
			node.erase("boss_ember")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
	var legacy_graph := Map.new().generate_tower(20260907)
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "1")
	_check(stripped_graph == legacy_graph, "f ember RNG leaves original map stream unchanged")
	_check(Tuning.ember_range_for_node({"floor": 9, "segment_floor": 2, "gatekeeper": true}) == Vector2i(3, 4), "f segment floor authoritative")
	# 사용자 2026-10-05: 층 대표·중간 보스 구분 없이 층별 표. 9~12층은 7~8.
	var floor_ember_table := {1: Vector2i(3, 4), 2: Vector2i(3, 4), 3: Vector2i(3, 5), 4: Vector2i(4, 5),
		5: Vector2i(4, 6), 6: Vector2i(5, 6), 7: Vector2i(5, 6), 8: Vector2i(6, 7), 9: Vector2i(7, 8), 10: Vector2i(7, 8), 12: Vector2i(7, 8)}
	for floor_number: int in floor_ember_table:
		for gatekeeper: bool in [true, false]:
			var node := {"segment_floor": floor_number, "gatekeeper": gatekeeper}
			_check(Tuning.ember_range_for_node(node) == floor_ember_table[floor_number] and Tuning.ember_for_node(node) == floor_ember_table[floor_number].x, "f floor %d boss ember range gatekeeper=%s" % [floor_number, gatekeeper])
	var run := Run.new()
	run.begin("pickup-seal")
	var pickups := Pickup.new()
	var candidates: Array[Dictionary] = pickups.build_active_candidates(null, null)
	var total := 0
	for seed_value in range(1, 1001):
		run.ember_current = 6
		pickups.begin({"seed": seed_value}, [], candidates, run)
		var count := 0
		for pickup in pickups.get_pickups():
			if pickup.kind == Pickup.KIND_EMBER:
				count += 1
		total += count
		if count > 1:
			_failures.append("h more than one ember pickup")
	_check(total >= 250 and total <= 350, "h pickup 30 percent sample=%d/1000" % total)
	run.ember_current = 7
	pickups.begin({"seed": 9}, [], candidates, run)
	for pickup in pickups.get_pickups():
		_check(pickup.kind != Pickup.KIND_EMBER, "h full suppresses ember")


func _test_legacy() -> void:
	var run := Run.new()
	run.begin("legacy")
	_check(run.get_chance_gems() == 3, "m off legacy gems")
	var score := Score.new()
	for index in range(7):
		var result := score.player_scored()
		_check(bool(result.match_finished) == (index == 6), "m legacy seven goal %d" % index)
	score.force_score(6, 6)
	_check(score.deuce_mode and score.deuce_goal == 8, "m legacy deuce eight")
	score.force_score(7, 7)
	_check(score.deuce_goal == 9, "m legacy deuce nine")
	score.force_score(9, 9)
	_check(score.deuce_goal == 10, "m legacy ladder cap ten")

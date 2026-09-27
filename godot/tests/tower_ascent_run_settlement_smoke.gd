extends SceneTree

const MatchScoreState := preload("res://scripts/core/match_score_state.gd")
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerAscentSettlementState := preload(
	"res://scripts/tower_ascent/tower_ascent_settlement_state.gd"
)
const TowerAscentSettlementLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_settlement_localization.gd"
)
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

var _failures: Array[String] = []
var _exit_calls := 0


class FakeScoreboard:
	extends RefCounted
	func get_player_points() -> int:
		return 0
	func get_boss_points() -> int:
		return MatchScoreState.WIN_GOAL
	func get_win_goal() -> int:
		return MatchScoreState.WIN_GOAL
	func get_last_scoring_side() -> String:
		return "boss"


class FakeRuntimeState:
	extends RefCounted
	var pause_calls := 0
	var resume_calls := 0
	var arm_calls := 0
	func _capture_resume_pre_choice_velocity(_owner: Object) -> void:
		pass
	func _pause_skill_cooldowns_for_choice(_owner: Object, _registry: Object) -> void:
		pause_calls += 1
	func _resume_skill_cooldowns_for_choice() -> void:
		resume_calls += 1
	func _try_arm_resume_safety(_owner: Object, _registry: Object) -> void:
		arm_calls += 1


class TrapLegacySettlement:
	extends RefCounted
	var show_calls := 0
	func show(_owner: Object, _registry: Object, _callback: Callable) -> bool:
		show_calls += 1
		return true


class FakeRegistry:
	extends RefCounted
	var scoreboard := FakeScoreboard.new()
	var runtime := FakeRuntimeState.new()
	var legacy_settlement := TrapLegacySettlement.new()
	var guardian := preload("res://tests/support/tower_settlement_dashboard_fixture.gd").GuardianRuntime.new()
	func get_instance(key: String) -> Object:
		if key == "lingpet_egg_runtime":
			return guardian
		if key == "scoreboard_state":
			return scoreboard
		if key == "runtime_perk_state":
			return runtime
		if key == "defeat_settlement_screen":
			return legacy_settlement
		return null
	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


class FakeOwner:
	extends RefCounted
	var current_stage := 6
	var chance_gems_count := 0
	var chance_gems_max := 0
	var redraws := 0
	func request_battle_redraw() -> void:
		redraws += 1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var save_path := "user://tower_ascent_run_settlement_%d.cfg" % Time.get_ticks_usec()
	_cleanup(save_path)
	_verify_summary_assembly_contract()
	_verify_dashboard_model()
	_verify_guardian()
	await _verify_run_record()
	_verify_currency_summary_locales()
	await _verify_zero_gem_defeat_routes_to_shared_settlement(save_path)
	_cleanup(save_path)
	_verify_defeat_floor_uses_segment_floor(save_path)
	_cleanup(save_path)
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	if _failures.is_empty():
		print("tower_ascent_run_settlement_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_dashboard_model() -> void:
	var state := TowerAscentSettlementState.new()
	var fixture := preload("res://tests/support/tower_settlement_dashboard_fixture.gd")
	state.open("defeat", "overflow", 4, fixture.lost(7, 6, 9), fixture.income())
	var overflow := state.build_view_model()
	_expect(overflow.mugong.size() == 7 and overflow.item_uses.size() == 6 and overflow.chosik_uses.size() == 9, "overflow model retains every entry for bounded rendering")
	state.reset()
	var summary := TowerAscentSettlementState.build_lost_build_summary(
		{"gold": 3, "muhon": 1, "gold_gained_total": 1957, "muhon_gained_total": 8},
		{"mugong": ["dash_lightweight"], "stats_character_type": "smasher"}, {},
		{"ball_hits": 128, "item_uses": [{"id": "speedboots", "count": 2}],
		"chosik_uses": [{"id": "drive", "count": 6}, {"id": "recovery", "count": 0}]}
	)
	var income := TowerAscentSettlementState.build_persistent_income(
		{"highest_floor": 7, "highest_floor_boss_name": "흑월검객", "undefeated_true_ending_medal": true},
		[{"pet_id": "baekrin", "display_name": "백린"}])
	state.open("defeat", "dashboard", 4, summary, income)
	var model := state.build_view_model()
	_expect(model.gold_gained == 1957 and model.muhon_gained == 8 and model.ball_hits == 128, "KPI uses earned totals and event counts")
	_expect(model.mugong.size() == 1 and model.item_uses[0].count == 2 and model.chosik_uses.size() == 1, "icon rows include real use; zero forms hidden")
	_expect(model.best_record.text == "7층 ~ 흑월검객" and model.undefeated_medal, "named permanent best and medal")
	_expect(not str(model.codex_discovery_line).is_empty(), "only new discoveries have a line")
	for key in ["summary_title", "closing_line", "confirm_label", "empty_items_text", "empty_chosik_text", "empty_mugong_text", "empty_record_text"]:
		_expect(not str(model.get(key, "")).is_empty(), "dashboard string " + key)
	var restored := TowerAscentSettlementState.new()
	_expect(restored.restore_state(state.export_state()) and restored.build_view_model() == model, "settlement source data restores identical model")
	for best_floor in [0, 7]:
		state.reset()
		state.open("standard_clear", "empty", 1, {}, TowerAscentSettlementState.build_persistent_income({"highest_floor": best_floor}, []))
		var empty := state.build_view_model()
		_expect(empty.mugong.is_empty() and empty.item_uses.is_empty() and empty.chosik_uses.is_empty(), "empty categories")
		_expect(empty.best_record.text == ("" if best_floor == 0 else "7층"), "unnamed / zero best record")
		_expect(empty.codex_discovery_line.is_empty() and not empty.undefeated_medal, "optional record decorations absent")
	_expect(TowerAscentSettlementLocalization.get_missing_translation_locales().is_empty(), "all seven locale blocks complete")
	state.reset()
	state.open("defeat", "event-record", 1, {}, TowerAscentSettlementState.build_persistent_income(
		{"highest_floor": 1, "highest_floor_boss_id": "event:sanjeok", "highest_floor_boss_name": "stale locale"}, []))
	for locale in LanguageSettings.SUPPORTED_LANGUAGES:
		LanguageSettings.set_test_locale_override(locale)
		var expected: Dictionary = preload("res://scripts/tower_ascent/tower_event_encounter_catalog.gd").resolve("sanjeok")
		_expect(state.build_view_model().best_record.boss_name == expected.display_name, "event identity resolves current locale without reused boss name: " + locale)
	LanguageSettings.set_test_locale_override("")


func _verify_guardian() -> void:
	var fixture := preload("res://tests/support/tower_settlement_dashboard_fixture.gd")
	var catalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
	var source := fixture.guardian_source()
	var lost := TowerAscentSettlementState.build_lost_build_summary({}, {}, source)
	var guardian: Dictionary = lost.guardian
	if OS.get_environment("TOWER_SETTLEMENT_GUARDIAN_REVERSE") == "1":
		guardian.active_skill_names.resize(1)
	_expect(guardian.star_rating == 3 and guardian.active_skill_names.size() == 2 and guardian.passive_skill_names.size() == 1, "G1 canonical rating and both equipped active slots")
	_expect(guardian.keys().size() == 6 and not guardian.sealed, "guardian save shape contains six data-only fields")
	for value: Variant in guardian.values():
		if value is Array:
			for name: Variant in value:
				_expect(name is String, "guardian saved names are strings")
		else:
			_expect(value is String or value is int or value is bool, "guardian has no resource or float payload")
	var state := TowerAscentSettlementState.new()
	state.open("defeat", "guardian", 3, lost, fixture.income())
	var restored := TowerAscentSettlementState.new()
	_expect(restored.restore_state(state.export_state()), "guardian settlement restores")
	source.active_guardian.clear()
	for locale: String in LanguageSettings.SUPPORTED_LANGUAGES:
		LanguageSettings.set_test_locale_override(locale)
		var model := state.build_view_model()
		_expect(model.guardian == restored.build_view_model().guardian, "guardian locale restore identical: " + locale)
		_expect(model.guardian.title_text == LanguageSettings.translate_text(catalog.get_display_name("rabi")) + " ★★★", "guardian current catalog name and star glyph: " + locale)
		_expect(model.guardian.tooltip_lines.size() == 3, "guardian tooltip has name, active and passive lines")
		for key in ["guardian_with", "guardian_sealed", "guardian_active_skills", "guardian_passive_skills"]:
			var text := TowerAscentSettlementLocalization.text("tower_ascent.settlement." + key)
			_expect(not text.is_empty() and not text.contains("—"), "guardian locale copy: " + key)
	LanguageSettings.set_test_locale_override("")
	var sealed_source := fixture.guardian_source()
	var last: Dictionary = sealed_source.active_guardian.duplicate(true)
	last["runtime_snapshot"] = sealed_source.runtime_snapshot
	sealed_source["sealed_guardians"] = [{"pet_id": "baekrin"}, last]
	sealed_source["active_guardian"] = {}
	var sealed: Dictionary = TowerAscentSettlementState.build_lost_build_summary({}, {}, sealed_source).guardian
	_expect(sealed.pet_id == "rabi" and sealed.sealed and sealed.active_skill_names.size() == 2, "last sealed guardian retains its own snapshot")
	sealed_source["sealed_guardians"] = []
	sealed_source["history"] = [{"operation": "seal", "effect_result": {"guardian": last}}]
	_expect(TowerAscentSettlementState.build_lost_build_summary({}, {}, sealed_source).guardian == sealed, "legacy sealed history projection")
	_expect(TowerAscentSettlementState.build_lost_build_summary({}, {}, {}).guardian.is_empty(), "absent guardian is an empty dictionary")
	var dual := fixture.guardian_source()
	dual.runtime_snapshot["companion_skill_id"] = ""
	dual.runtime_snapshot["companion_skill_id_1"] = "rabi_ghost_summon"
	var slots: Dictionary = TowerAscentSettlementState.build_lost_build_summary({}, {}, dual).guardian
	_expect(slots.active_skill_names == [catalog.get_active_skill("rabi", "rabi_ghost_summon").name], "GRT-024 explicit empty primary keeps only second active")
	var fallback := fixture.guardian_source()
	fallback.active_guardian.guardian_run_state.clear()
	var calculated: Dictionary = TowerAscentSettlementState.build_lost_build_summary({}, {}, fallback).guardian
	_expect(calculated.star_rating >= 1 and calculated.star_rating <= 5, "missing offer rating computes from profile")


func _verify_run_record() -> void:
	var fixture := preload("res://tests/support/tower_settlement_dashboard_fixture.gd")
	var record_type := preload("res://scripts/tower_ascent/tower_ascent_record_store.gd")
	for prior in [0, 3, 7]:
		var path := "user://run_record_%d_%d.cfg" % [Time.get_ticks_usec(), prior]
		var store := record_type.new()
		store.set_save_path(path)
		if prior > 0:
			store.record_floor_reached(prior, "prior", "akamu_rigo", "아카무 리고")
		var flow := TowerAscentFlowOwner.new()
		flow.set_record_store_path_for_tests(path)
		var owner := FakeOwner.new()
		owner.current_stage = 3
		var registry := FakeRegistry.new()
		_expect(flow.prepare_vertical_slice_combat(owner, {"run_id": "run-record", "map_seed": 4303, "current_stage": 3, "registry": registry}), "run record production preparation")
		_expect(flow.begin_vertical_slice(owner, Callable(), {"registry": registry}), "run record flow entry")
		fixture.seed_record_victories(flow, 2)
		flow._guardian_spring_node.restore_state(fixture.guardian_source())
		registry.guardian.snapshot = fixture.guardian_source().runtime_snapshot
		# Out-of-order and repeated history must not duplicate a defeated node.
		flow._completed_nodes.reverse()
		flow._completed_nodes.append(flow._completed_nodes[0].duplicate(true))
		flow._graph_all_phase_node_by_id["qa_bypass"] = {"id": "qa_bypass", "floor": 2, "boss_slot_id": "floor_02_arachne"}
		flow.call("_commit_node_resolution", "qa_bypass", "boss_skipped", {})
		flow._graph_all_phase_node_by_id["qa_unfinished"] = {"id": "qa_unfinished", "floor": 3, "boss_slot_id": "floor_03_yeonmyo"}
		flow._graph_all_phase_node_by_id["qa_event"] = {"id": "qa_event", "floor": 2, "kind": "scripted_event", "encounter_id": "sanjeok"}
		flow.call("_commit_node_resolution", "qa_event", "combat_victory", {})
		# The settled floor comes from the current node's player-facing floor, so
		# stand on a real third-floor node of the generated map (stage id stays 3
		# only as the fallback for an unknown node).
		var third_floor_node: Dictionary = {}
		for node_value in flow._graph_nodes:
			if preload("res://scripts/tower_ascent/tower_ascent_tuning.gd").ember_floor(node_value) == 3:
				third_floor_node = node_value
				break
		_expect(not third_floor_node.is_empty(), "generated map must expose a third-floor node")
		flow._current_node_id = str(third_floor_node.get("id", ""))
		_expect(flow.resolve_defeat(registry, owner, Callable(), Callable()), "production defeat opens settlement")
		var model: Dictionary = flow.get_settlement_view_model()
		_expect(model.guardian.star_rating == 3 and model.guardian.active_skill_names.size() == 2, "production settlement captures guardian")
		print("RUN_RECORD prior=%d record=%s" % [prior, JSON.stringify(model.run_record)])
		if OS.get_environment("TOWER_SETTLEMENT_RECORD_REVERSE") == "1" and prior == 7:
			# Counterproof: reintroduce the exact all-time/current-run regression.
			model.run_record.floor = model.best_record.floor
			model.run_record.new_best = model.run_record.all_time_floor >= 3
		_expect(model.run_record.floor == 3 and model.run_record.text == "3층", "record must show this run's third floor, never all-time seventh")
		_expect(model.run_record.new_best == (prior <= 3), "new/tied/below record decision uses reached >= previous best")
		_expect(model.run_record.all_time_floor == maxi(prior, 3), "all-time retained only as context")
		_expect(model.run_record.defeated.size() == 2, "only actual victories, no bypass, unfinished, unknown event or duplicate")
		_expect(model.run_record.defeated[0].floor == 1 and model.run_record.defeated[1].floor == 2, "history sorted across streamed graph phases")
		_expect(model.run_record.defeated[0].tooltip == "1층 - 달지", "tooltip uses ordinary hyphen and current boss name")
		var snapshot: Dictionary = flow.export_persistable_snapshot()
		# 281f71d3b9: settlement ends the run; its display state is serializable,
		# but it must never become a gameplay resume boundary.
		_expect(snapshot.is_empty(), "settlement must not publish a persistable run")
		var rejected := TowerAscentFlowOwner.new()
		_expect(not rejected.restore_snapshot(snapshot, Callable(), FakeOwner.new(), FakeRegistry.new()), "settlement resume must be rejected")
		var restored := TowerAscentSettlementState.new()
		_expect(restored.restore_state(flow.get_settlement_state_snapshot()), "settlement display state restores")
		_expect(restored.build_view_model().run_record == flow.get_settlement_view_model().run_record, "restored display retains record and defeated history")
		_expect(restored.build_view_model().guardian == flow.get_settlement_view_model().guardian, "restored display retains guardian independently of live runtime")
		var raw: Array = flow.get_settlement_state_snapshot().lost_build.defeated
		for entry: Dictionary in raw:
			for value: Variant in entry.values():
				_expect(value is int or value is String, "saved defeated entries contain only strings and ints")
		for locale: String in LanguageSettings.SUPPORTED_LANGUAGES:
			LanguageSettings.set_test_locale_override(locale)
			var localized: Dictionary = restored.build_view_model()
			var name: String = preload("res://scripts/tower_ascent/tower_ascent_settlement_dashboard_model.gd").new()._boss_presentation("dalji", "stale").name
			_expect(localized.run_record.defeated[0].display_name == name, "restored boss name follows locale " + locale)
			for key in ["run_record", "new_record", "all_time_best_format", "record_tooltip_format"]:
				_expect(TowerAscentSettlementLocalization.TEXT_BY_LOCALE[locale].has("tower_ascent.settlement." + key), "rev2 locale key " + locale + key)
		LanguageSettings.set_test_locale_override("")
		_cleanup(path)
	var gauntlet_path := "user://run_record_gauntlet_%d.cfg" % Time.get_ticks_usec()
	var gauntlet_flow := TowerAscentFlowOwner.new()
	gauntlet_flow.set_record_store_path_for_tests(gauntlet_path)
	gauntlet_flow.prepare_vertical_slice_combat(null, {"run_id": "record-gauntlet", "current_stage": 11, "map_seed": 81111})
	gauntlet_flow.begin_vertical_slice(null, Callable())
	gauntlet_flow._completed_nodes.clear()
	_expect(bool(gauntlet_flow.call("_activate_graph_phase", 1)), "stream second map for gauntlet")
	_expect(bool(gauntlet_flow.begin_floor_eleven_gauntlet().get("accepted", false)), "begin real four kings sequence")
	gauntlet_flow._graph_all_phase_node_by_id["qa_floor10"] = {"id": "qa_floor10", "floor": 10, "boss_slot_id": "floor_10_shell_01"}
	gauntlet_flow.call("_commit_node_resolution", "qa_floor10", "combat_victory", {})
	gauntlet_flow._gauntlet_state.resolve_victory("king0")
	gauntlet_flow._gauntlet_state.acknowledge_transition()
	var gauntlet_settlement: Dictionary = await gauntlet_flow.begin_run_settlement("defeat", 11, "gauntlet-defeat")
	_expect(bool(gauntlet_settlement.accepted), "eleventh floor defeat settlement")
	var partial: Dictionary = gauntlet_flow.get_settlement_view_model().run_record
	print("RUN_RECORD_GAUNTLET %s" % JSON.stringify(partial))
	_expect(partial.floor == 11 and partial.defeated.size() == 2, "floor10 plus defeated king only, not current/unfought kings")
	_expect(partial.defeated[0].floor == 10 and partial.defeated[1].floor == 11, "gauntlet floor follows actual floor11 contract")
	for index in range(1, 4):
		gauntlet_flow._gauntlet_state.resolve_victory("king%d" % index)
		if index < 3:
			gauntlet_flow._gauntlet_state.acknowledge_transition()
	var complete: Array = gauntlet_flow.call("_build_settlement_defeated")
	_expect(complete.size() == 5, "completed gauntlet includes all four members including final index")
	gauntlet_flow._graph_all_phase_node_by_id["qa_event_visit"] = {"id": "qa_event_visit", "floor": 2, "kind": "scripted_event"}
	gauntlet_flow._scripted_event_node._visits_by_node_id["qa_event_visit"] = {"node_id": "qa_event_visit",
		"combat": {"encounter_id": "sanjeok", "status": "resolved", "result": "victory"}}
	_expect(gauntlet_flow.call("_build_settlement_defeated").size() == 5, "actual scripted victory ledger omits an event without its own map icon")
	# Future authored event map identity: include it, retaining event display identity.
	gauntlet_flow._graph_all_phase_node_by_id["qa_event_visit"]["boss_slot_id"] = "floor_01_dalji"
	var with_event: Array = gauntlet_flow.call("_build_settlement_defeated")
	_expect(with_event.size() == 6 and with_event[0].boss_id == "event:sanjeok" and with_event[0].icon_id == "dalji", "resolved scripted map icon uses event identity rather than reused battle identity")
	gauntlet_flow._scripted_event_node._visits_by_node_id["qa_event_visit"].combat.status = "victory_pending"
	_expect(gauntlet_flow.call("_build_settlement_defeated").size() == 5, "uncommitted scripted victory excluded")
	_cleanup(gauntlet_path)


func _verify_currency_summary_locales() -> void:
	var expected := {
		LanguageSettings.LANGUAGE_KOREAN: "무혼 17 · 금화 91",
		LanguageSettings.LANGUAGE_ENGLISH: "Muhon 17 · Gold 91",
		LanguageSettings.LANGUAGE_CHINESE: "武魂 17 · 金币 91",
		LanguageSettings.LANGUAGE_JAPANESE: "武魂 17 · 金貨 91",
		LanguageSettings.LANGUAGE_SPANISH: "Muhon 17 · Oro 91",
		LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL: "Muhon 17 · Ouro 91",
		LanguageSettings.LANGUAGE_RUSSIAN: "Мухон 17 · Золото 91",
	}
	for locale in LanguageSettings.SUPPORTED_LANGUAGES:
		LanguageSettings.set_test_locale_override(locale)
		var summary := TowerAscentSettlementState.build_lost_build_summary(
			{"muhon": 17, "gold": 91}, {}, {}
		)
		var rows: Array = summary.get("rows", [])
		_expect(rows.size() == 1, "%s settlement fixture must append one currency row" % locale)
		if rows.size() == 1:
			_expect(str(rows[0]) == str(expected.get(locale, "")), "%s settlement currency row must use its locale block" % locale)
		var locale_text: Dictionary = TowerAscentSettlementLocalization.TEXT_BY_LOCALE.get(locale, {})
		_expect(locale_text.has(TowerAscentSettlementLocalization.KEY_LOST_BUILD_CURRENCY_ROW), "%s settlement catalog must register the currency row" % locale)
	LanguageSettings.set_test_locale_override("")


func _verify_summary_assembly_contract() -> void:
	var lost_build := TowerAscentSettlementState.build_lost_build_summary(
		{"muhon": 17, "gold": 91},
		{
			"mugong": [{"id": "mugong_a"}],
			"chosik": [{"id": "chosik_a"}, {"id": "chosik_b"}],
			"active_items": [{"id": "active_a"}],
			"mythic": {"mythic_a": 2},
		},
		{
			"active_guardian": {"pet_id": "baekrin"},
			"sealed_guardians": [{"pet_id": "mokrin"}],
		}
	)
	_expect(int(lost_build.get("mugong_count", 0)) == 1, "lost build should summarize mugong")
	_expect(int(lost_build.get("chosik_count", 0)) == 2, "lost build should summarize chosik")
	_expect(int(lost_build.get("active_item_count", 0)) == 1, "lost build should summarize active items")
	_expect((lost_build.get("rows", []) as Array).has("수호령 1종"), "settlement must count only the active guardian after sealed-roster retirement")
	var sealed_only := TowerAscentSettlementState.build_lost_build_summary(
		{},
		{},
		{"sealed_guardians": [{"pet_id": "mokrin"}]}
	)
	_expect(not (sealed_only.get("rows", []) as Array).any(func(row: Variant) -> bool: return str(row).begins_with("수호령 ")), "legacy sealed guardians must not contribute to settlement counts")
	var income := TowerAscentSettlementState.build_persistent_income(
		{"highest_floor": 9, "clear_count": 2},
		[{"pet_id": "baekrin", "display_name": "백린", "discovery_id": "first:baekrin"}]
	)
	var state := TowerAscentSettlementState.new()
	var result: Dictionary = state.open("defeat", "settlement:assembly", 9, lost_build, income)
	_expect(bool(result.get("accepted", false)), "settlement fixture should open")
	var snapshot: Dictionary = state.export_state()
	_expect(snapshot.get("assembly_order", []) == ["lost_build", "persistent_income"], "lost build must be assembled above persistent income")
	var view_model: Dictionary = state.build_view_model()
	_expect((view_model.get("lost_build_rows", []) as Array).size() >= 5, "lost build rows should retain all run-only categories")
	_expect((view_model.get("persistent_income_rows", []) as Array).size() == 3, "persistent income should show discovery and record updates")
	_expect(not view_model.has("unlock_currency"), "unresolved unlock currency must not create a settlement slot")


func _verify_zero_gem_defeat_routes_to_shared_settlement(save_path: String) -> void:
	_exit_calls = 0
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var flow := TowerAscentFlowOwner.new()
	flow.set_record_store_path_for_tests(save_path)
	_expect(flow.prepare_vertical_slice_combat(owner, {
		"run_id": "settlement-defeat",
		"current_stage": owner.current_stage,
		"map_seed": 4606,
		"run_state": {"chance_gems": 0},
		"registry": registry,
	}), "defeat fixture should prepare a generated run")
	_expect(flow.begin_vertical_slice(owner, Callable(), {"registry": registry}), "defeat fixture should enter the generated flow")
	_expect(flow.resolve_defeat(registry, owner, Callable(), Callable(self, "_record_exit")), "zero-gem defeat should be handled")
	_expect(flow.get_phase_name() == "RUN_SETTLEMENT", "zero-gem defeat should open the tower shared settlement")
	_expect(registry.legacy_settlement.show_calls == 0, "tower settlement must not fall through to the legacy defeat settlement")
	# The fixture owner reports battle stage 6 while the fresh run stands on its first node.
	# The settled floor is the node's player-facing floor, never the stage id.
	_expect(int(flow.get_settlement_state_snapshot().get("floor", 0)) == 1, "defeat settles on the current node's floor, not the battle stage id")
	_expect(int(flow.get_record_snapshot().get("highest_floor", 0)) == 1, "defeat should persist the reached floor immediately")
	_expect(owner.current_stage != 1, "fixture stage id must differ from the node floor for this leg to discriminate")
	var model: Dictionary = flow.get_settlement_view_model()
	_expect(str(model.get("result_kind", "")) == "defeat", "defeat settlement should use the defeat variant")
	_expect(not model.has("unlock_currency"), "defeat variant must not invent unlock currency")
	var snapshot: Dictionary = flow.export_persistable_snapshot()
	_expect(snapshot.is_empty(), "open settlement must not become a resume boundary")
	var rejected := TowerAscentFlowOwner.new()
	_expect(not rejected.restore_snapshot(snapshot, Callable(), FakeOwner.new(), FakeRegistry.new()), "defeat settlement resume must be rejected")
	# Exercise confirmation on the live settled run, after its durable entry.
	var restored := flow
	while restored._settlement_entry_pending:
		await process_frame
	_expect(restored.get_phase_name() == "RUN_SETTLEMENT", "live settlement remains open until confirmation")
	_expect(restored.get_settlement_view_model() == model, "entry wait retains the dashboard")
	var right_click := InputEventMouseButton.new()
	right_click.button_index = MOUSE_BUTTON_RIGHT
	right_click.pressed = true
	restored.handle_input(right_click)
	_expect(restored.is_active() and _exit_calls == 0, "non-confirm input does not close")
	var confirm := InputEventKey.new()
	confirm.pressed = true
	confirm.keycode = KEY_SPACE
	_expect(restored.handle_input(confirm), "settlement should consume confirm")
	_expect(_exit_calls == 1 and not restored.is_active(), "settlement should invoke the exit callback once")
	_expect(registry.runtime.resume_calls == 1 and registry.runtime.arm_calls == 1, "settlement close should restore modal lifecycle once")
	var enter := InputEventKey.new()
	enter.pressed = true
	enter.keycode = KEY_ENTER
	var keypad := InputEventKey.new()
	keypad.pressed = true
	keypad.keycode = KEY_KP_ENTER
	var outside_click := InputEventMouseButton.new()
	outside_click.pressed = true
	outside_click.button_index = MOUSE_BUTTON_LEFT
	outside_click.position = Vector2(1, 1)
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = Vector2(1, 1)
	for event: InputEvent in [enter, keypad, outside_click, touch]:
		var next := TowerAscentFlowOwner.new()
		next.set_record_store_path_for_tests(save_path)
		var next_owner := FakeOwner.new()
		var next_registry := FakeRegistry.new()
		_expect(next.prepare_vertical_slice_combat(next_owner, {"map_seed": 4606, "registry": next_registry}), "fresh settlement preparation")
		_expect(next.begin_vertical_slice(next_owner, Callable(), {"registry": next_registry}), "fresh settlement flow entry")
		var entered: Dictionary = await next.begin_run_settlement("defeat", 1, "confirm:%d" % event.get_instance_id(), Callable(self, "_record_exit"), next_owner, next_registry)
		_expect(bool(entered.accepted), "fresh first-visible-frame confirmation fixture")
		var calls_before := _exit_calls
		next.handle_input(event)
		_expect(not next.is_active() and _exit_calls == calls_before + 1, "Enter/keypad/any-left-click/touch confirm from first frame")


func _record_exit() -> void:
	_exit_calls += 1


func _cleanup(save_path: String) -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _verify_defeat_floor_uses_segment_floor(save_path: String) -> void:
	# An optional route row placed before the N층 gate belongs to N-1층 (segment
	# floor) while its graph row index reads N. The player sees the segment floor
	# in the floor title, so the settlement and the permanent record must use it.
	_exit_calls = 0
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var flow := TowerAscentFlowOwner.new()
	flow.set_record_store_path_for_tests(save_path)
	_expect(flow.prepare_vertical_slice_combat(owner, {
		"run_id": "settlement-segment-floor",
		"current_stage": owner.current_stage,
		"map_seed": 4606,
		"run_state": {"chance_gems": 0},
		"registry": registry,
	}), "segment-floor fixture should prepare a generated run")
	_expect(flow.begin_vertical_slice(owner, Callable(), {"registry": registry}), "segment-floor fixture should enter the generated flow")
	var split_node: Dictionary = {}
	for node_value in flow.get("_graph_nodes"):
		var node: Dictionary = node_value
		if node.has("segment_floor") and int(node.segment_floor) < int(node.get("floor", 0)):
			split_node = node
			break
	_expect(not split_node.is_empty(), "generated map must contain a route-row node whose segment floor is below its row floor")
	if split_node.is_empty():
		return
	flow.set("_current_node_id", str(split_node.id))
	_expect(flow.resolve_defeat(registry, owner, Callable(), Callable(self, "_record_exit")), "segment-floor defeat should be handled")
	var settled_floor := int(flow.get_settlement_state_snapshot().get("floor", 0))
	_expect(settled_floor == int(split_node.segment_floor), "defeat on a pre-gate route row settles as the segment floor (%d), not the row floor (%d) or stage %d" % [int(split_node.segment_floor), int(split_node.get("floor", 0)), owner.current_stage])
	_expect(int(flow.get_record_snapshot().get("highest_floor", 0)) == int(split_node.segment_floor), "permanent record follows the segment floor")
	var record: Dictionary = flow.get_settlement_view_model().get("run_record", {})
	_expect(int(record.get("floor", 0)) == int(split_node.segment_floor), "dashboard run record shows the segment floor")

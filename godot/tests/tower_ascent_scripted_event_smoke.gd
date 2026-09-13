extends SceneTree

const EventFixture := preload("res://tests/support/tower_scripted_event_test_fixture.gd")
const QuestionPool := preload("res://scripts/tower_ascent/tower_ascent_question_node_pool.gd")
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Arrival := preload("res://tests/tower_ascent_node_arrival_test_fixture.gd")

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerAscentFlowEconomyProgress := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_economy_progress.gd"
)
const TowerAscentNodeModalLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd"
)
const TowerAscentNodeModalState := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_state.gd"
)
const TowerAscentRunState := preload(
	"res://scripts/tower_ascent/tower_ascent_run_state.gd"
)
const TowerAscentScriptedEventNode := preload(
	"res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd"
)
const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const TowerRpgDialogueState := preload(
	"res://scripts/tower_ascent/tower_rpg_dialogue_state.gd"
)
const TowerScriptedEventCatalog := preload(
	"res://scripts/tower_ascent/tower_scripted_event_catalog.gd"
)
const TowerScriptedEventPresentationState := preload(
	"res://scripts/tower_ascent/tower_scripted_event_presentation_state.gd"
)

const EVENT_ID := "taiji_elder"
const ACTION_PREFIX := "scripted_event:taiji_elder:"

var _failures: Array[String] = []
var _checks := 0
var _second_descriptor_output := ""


class FakeOwner:
	extends RefCounted

	var selected_character_type := "smasher"


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Variant:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Variant:
		return get_instance(key)


func _initialize() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	_verify_schema_and_extension_seal()
	_verify_action_payload_cost_and_conditions()
	_verify_intro_typewriter_and_branches()
	_verify_context_variants_and_rng_isolation()
	_verify_all_answer_combinations()
	_verify_receipts_duplicate_revisit_and_snapshot()
	_verify_margin_reward_formula_and_reverse()
	_verify_localization_completeness()
	_verify_removed_event_save_compatibility()
	LanguageSettings.set_test_locale_override("")
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	if _failures.is_empty():
		print(_second_descriptor_output)
		print("tower_scripted_event_seal: schema_red=3 action_prefix=1 payload_roundtrip=1 free_cost_empty=1 condition_open=1 condition_block=1 second_descriptor=1 intro_lines=6 typing_skip=1 typing_advance=1 q2_branches=2 converged_combinations=8 fixture_accept=1 fixture_decline=1 margin_default=0,0,1,2,3,7 pool_v4=1 retired_v2_drop=1 exhausted_rest_sanjeok=1 duplicate_red=1 completed_revisit=1 snapshot_roundtrip=1 gameplay_rng_unchanged=1 differential_context_seeds=1 locales=7")
		print("tower_ascent_scripted_event_checks: %d" % _checks)
		print("tower_ascent_scripted_event_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_schema_and_extension_seal() -> void:
	var catalog := TowerScriptedEventCatalog.new()
	_expect(catalog.get_descriptor_ids() == ["monkey_forest", "sanjeok"], "the production catalog contains only approved authored events")
	var descriptor := EventFixture.descriptor()
	_expect(
		bool(TowerScriptedEventCatalog.validate_descriptor(descriptor).get("accepted", false)),
		"the injected Taiji fixture must satisfy the shared schema"
	)
	var missing := descriptor.duplicate(true)
	missing.erase("speaker_key")
	_expect(
		not bool(TowerScriptedEventCatalog.validate_descriptor(missing).get("accepted", true)),
		"schema RED: a missing required field must be rejected"
	)
	var unknown := descriptor.duplicate(true)
	unknown["consumer_hook"] = "arbitrary_code"
	_expect(
		not bool(TowerScriptedEventCatalog.validate_descriptor(unknown).get("accepted", true)),
		"schema RED: an unknown descriptor key must be rejected"
	)
	var empty_intro := descriptor.duplicate(true)
	empty_intro["intro_line_keys"] = []
	_expect(
		not bool(TowerScriptedEventCatalog.validate_descriptor(empty_intro).get("accepted", true)),
		"schema RED: an empty intro must be rejected"
	)

	var second := descriptor.duplicate(true)
	second["id"] = "temporary_second"
	second["background_kind"] = "temporary_second_background"
	var expanded := TowerScriptedEventCatalog.new({
		EVENT_ID: descriptor,
		"temporary_second": second,
	})
	_expect(
		expanded.get_descriptor_ids() == [EVENT_ID, "temporary_second"],
		"a second descriptor must register without a second modal kind"
	)
	var renderer := TowerAscentFlowRenderer.new(false)
	renderer.set("_scripted_event_catalog", expanded)
	var second_backdrop: Dictionary = renderer.build_node_modal_backdrop_model(
		"temporary_second_background",
		Rect2(Vector2.ZERO, Vector2(760.0, 750.0))
	)
	_expect(
		bool(second_backdrop.get("scripted_event", false)),
		"the shared renderer branch must accept a second descriptor background"
	)
	var flow_source := FileAccess.get_file_as_string(
		"res://scripts/tower_ascent/tower_ascent_flow_state.gd"
	)
	var renderer_source := FileAccess.get_file_as_string(
		"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
	)
	var map_source := FileAccess.get_file_as_string(
		"res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd"
	)
	var modal_kind_entries := flow_source.count("\t\t\"scripted_event\",")
	var renderer_dispatch_entries := renderer_source.count(
		"model.get(\n\t\t\"scripted_event_presentation\""
	)
	var state_field_entries := map_source.count("\t\"scripted_event_state\",")
	var history_field_entries := map_source.count("\t\"scripted_event_history\",")
	_expect(
		modal_kind_entries == 1
		and renderer_dispatch_entries == 1
		and state_field_entries == 1
		and history_field_entries == 1
		and "temporary_second" not in flow_source
		and "temporary_second" not in renderer_source
		and "temporary_second" not in map_source,
		"a second descriptor must not grow modal, renderer, or reentry dispatch lists"
	)
	_second_descriptor_output = (
		"tower_scripted_event_second_descriptor: descriptors=2 modal_allowlist_entries=%d renderer_dispatch_entries=%d reentry_state_fields=%d reentry_history_fields=%d dummy_source_mentions=0"
		% [modal_kind_entries, renderer_dispatch_entries, state_field_entries, history_field_entries]
	)


func _verify_action_payload_cost_and_conditions() -> void:
	var node: Object = EventFixture.node()
	node.begin_visit(EVENT_ID, "payload-node", 1701, null, null, {}, _context("none", ""))
	var actions: Array[Dictionary] = node.build_actions("payload-node")
	_expect(actions.size() == 2, "the first question must expose two actions")
	if actions.is_empty():
		return
	var action := actions[0]
	_expect(
		str(action.get("id", "")) == "%sremain" % ACTION_PREFIX,
		"action IDs must use the exact scripted_event descriptor prefix"
	)
	var payload: Dictionary = action.get("payload", {})
	var modal := TowerAscentNodeModalState.new()
	modal.open("payload-node", "scripted_event", {}, actions)
	var normalized_actions: Array = modal.build_view_model().get("actions", [])
	var normalized: Dictionary = normalized_actions[0] if not normalized_actions.is_empty() else {}
	_expect(
		normalized_actions.size() == actions.size()
		and normalized.get("payload", {}) == payload
		and payload.has("descriptor_id")
		and payload.has("effect")
		and payload.has("conditions")
		and not normalized.has("effect"),
		"scripted choices must add no generic exit and derived data must survive only through payload"
	)
	_expect(
		str(action.get("cost_text", "")) == ""
		and str(normalized.get("cost_text", "")) == ""
		and "KEY_COST_FREE" not in FileAccess.get_file_as_string(
			"res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd"
		),
		"free scripted options must never carry the free-cost label"
	)

	var conditional := EventFixture.descriptor()
	conditional["id"] = "conditional"
	conditional["phases"] = []
	var final_options: Array = (conditional.get("final_options", []) as Array).duplicate(true)
	(final_options[0] as Dictionary)["conditions"] = {
		"open_all": [{
			"source": "context",
			"key": "insight",
			"equals": true,
			"reason_key": "tower_ascent.node_modal.status.disabled",
		}],
	}
	(final_options[1] as Dictionary)["conditions"] = {
		"block_any": [{
			"source": "context",
			"key": "sealed",
			"equals": true,
			"reason_key": "tower_ascent.node_modal.status.disabled",
		}],
	}
	conditional["final_options"] = final_options
	var conditional_node := TowerAscentScriptedEventNode.new(
		TowerScriptedEventCatalog.new({"conditional": conditional})
	)
	conditional_node.begin_visit("conditional", "conditions", 9)
	var closed: Array[Dictionary] = conditional_node.build_actions(
		"conditions",
		{"insight": false, "sealed": true}
	)
	var opened: Array[Dictionary] = conditional_node.build_actions(
		"conditions",
		{"insight": true, "sealed": false}
	)
	_expect(
		closed.size() == 2
		and not bool(closed[0].get("enabled", true))
		and not bool(closed[1].get("enabled", true)),
		"opening and blocking conditions must both close their action"
	)
	_expect(
		opened.size() == 2
		and bool(opened[0].get("enabled", false))
		and bool(opened[1].get("enabled", false)),
		"opening and blocking conditions must both reopen their action"
	)


func _verify_intro_typewriter_and_branches() -> void:
	var node: Object = EventFixture.node()
	var snapshot: Dictionary = node.begin_visit(
		EVENT_ID,
		"intro-node",
		1702,
		null,
		null,
		{},
		_context("none", "")
	)
	_expect(snapshot.get("intro_lines", []).size() == EventFixture.INTRO_KEYS.size(), "all six existing Taiji lines must reach the typewriter")
	var presentation := TowerScriptedEventPresentationState.new()
	presentation.configure(true, snapshot)
	_expect(
		presentation.activate_dialogue() == TowerRpgDialogueState.ACTIVATION_SKIPPED_TYPING,
		"the first activation must reveal the current typed line"
	)
	_expect(
		presentation.activate_dialogue() == TowerRpgDialogueState.ACTIVATION_ADVANCED_LINE,
		"the next activation must advance exactly one intro line"
	)

	var remain := EventFixture.node()
	remain.begin_visit(EVENT_ID, "remain", 17, null, null, {}, _context("none", ""))
	_execute_suffix(remain, "remain", "remain")
	var remain_question := str(remain.get_modal_snapshot("remain").get("question", ""))
	var lost := EventFixture.node()
	lost.begin_visit(EVENT_ID, "lost", 17, null, null, {}, _context("none", ""))
	_execute_suffix(lost, "lost", "lost")
	var lost_question := str(lost.get_modal_snapshot("lost").get("question", ""))
	_expect(
		not remain_question.is_empty()
		and not lost_question.is_empty()
		and remain_question != lost_question,
		"remain and lost must open different second-question copy"
	)


func _verify_context_variants_and_rng_isolation() -> void:
	var runtime_state := RuntimePerkState.new()
	runtime_state.runtime_skill_levels = {
		"common_swiftness": 2,
		"item_luck": 2,
		"dash_acceleration": 2,
	}
	var registry := FakeRegistry.new()
	registry.instances = {
		"runtime_perk_state": runtime_state,
		"runtime_perk_catalog": RuntimePerkCatalog.new(),
	}
	var authoritative_rng := RandomNumberGenerator.new()
	authoritative_rng.seed = 991827
	var rng_before := authoritative_rng.state
	var observed_names: Dictionary = {}
	for seed_offset in range(24):
		var seeded_node := EventFixture.node()
		var seeded_id := "rng-context"
		seeded_node.begin_visit(
			EVENT_ID,
			seeded_id,
			5501 + seed_offset * 3571,
			FakeOwner.new(),
			registry
		)
		var context: Dictionary = seeded_node.get_modal_snapshot(seeded_id).get("context", {})
		_expect(
			str(context.get("kind", "")) == "perk",
			"the production Taiji source-reader path must win over guardian fallback"
		)
		observed_names[str(context.get("name", ""))] = true
	var repeated_a := EventFixture.node()
	var repeated_b := EventFixture.node()
	repeated_a.begin_visit(EVENT_ID, "same-node", 8701, FakeOwner.new(), registry)
	repeated_b.begin_visit(EVENT_ID, "same-node", 8701, FakeOwner.new(), registry)
	_expect(
		repeated_a.get_modal_snapshot("same-node").get("context", {})
		== repeated_b.get_modal_snapshot("same-node").get("context", {}),
		"the same map seed and node id must select the same owned name"
	)
	_expect(
		observed_names.size() >= 2,
		"differential map seeds must exercise more than one owned-name result"
	)
	_expect(
		authoritative_rng.state == rng_before,
		"owned-name selection must not advance authoritative gameplay RNG"
	)


func _verify_all_answer_combinations() -> void:
	var signatures: Dictionary = {}
	for q1 in ["remain", "lost"]:
		for q2 in ["afraid", "calm"]:
			for q3 in ["deep", "spare"]:
				var node: Object = EventFixture.node()
				var node_id := "combo-%s-%s-%s" % [q1, q2, q3]
				node.begin_visit(EVENT_ID, node_id, 101, null, null, {}, _context("none", ""))
				_execute_suffix(node, node_id, q1)
				_execute_suffix(node, node_id, q2)
				_execute_suffix(node, node_id, q3)
				var snapshot: Dictionary = node.get_modal_snapshot(node_id)
				var actions: Array[Dictionary] = node.build_actions(node_id)
				var suffixes: Array[String] = []
				for action in actions:
					suffixes.append(str((action.get("payload", {}) as Dictionary).get("action_suffix", "")))
				var signature := JSON.stringify({
					"phase": snapshot.get("phase_id", ""),
					"question": snapshot.get("question", ""),
					"card": (snapshot.get("presentation", {}) as Dictionary).get("card_title", ""),
					"suffixes": suffixes,
				})
				signatures[signature] = true
				_expect(
					str((snapshot.get("presentation", {}) as Dictionary).get("portrait_pose", ""))
					== "sleeve_raised",
					"the third answer must raise the fixture sleeve"
				)
	_expect(signatures.size() == 1, "all eight answer combinations must converge on one offer")


func _verify_receipts_duplicate_revisit_and_snapshot() -> void:
	var accepted := _completed_node("accept-node", "accept", "accept-resolution")
	var accepted_node: Object = accepted.get("node", null)
	var accepted_result: Dictionary = accepted.get("result", {})
	_expect(
		bool(accepted_result.get("accepted", false))
		and bool(accepted_result.get("applied", false))
		and accepted_node.has_history_flag("fixture_choice", true),
		"accepting the card must commit the fixture record in history"
	)
	for receipt_key in [
		"accepted",
		"applied",
		"reason",
		"node_resolution_id",
		"costs",
		"rewards",
		"balances_before",
		"balances",
		"record",
		"message",
		"presentation_lines",
	]:
		_expect(accepted_result.has(receipt_key), "accepted receipt must preserve %s" % receipt_key)
	var duplicate: Dictionary = accepted_node.execute_action(
		"%saccept" % ACTION_PREFIX,
		"accept-resolution",
		"accept-node",
		accepted.get("run_state", null),
		accepted.get("resolution_ids", {})
	)
	_expect(
		bool(duplicate.get("accepted", false))
		and not bool(duplicate.get("applied", true))
		and str(duplicate.get("reason", "")) == "already_committed"
		and str(duplicate.get("node_resolution_id", "")) == "accept-resolution",
		"the same node_resolution_id must be rejected as already committed"
	)
	var revisit: Dictionary = accepted_node.begin_visit(
		EVENT_ID,
		"accept-node",
		999,
		null,
		null,
		{},
		_context("none", "")
	)
	_expect(
		bool(revisit.get("completed", false))
		and accepted_node.build_actions("accept-node").is_empty(),
		"a completed scripted event revisit must expose completed-only state"
	)

	var declined := _completed_node("decline-node", "decline", "decline-resolution")
	var declined_node: Object = declined.get("node", null)
	_expect(
		not declined_node.has_history_flag("fixture_choice", true),
		"declining the card must not activate the fixture record"
	)

	var restored := EventFixture.node()
	_expect(
		restored.restore_state(accepted_node.export_state(), accepted_node.get_history()),
		"scripted event state and history must restore"
	)
	_expect(
		restored.get_history() == accepted_node.get_history()
		and restored.has_history_flag("fixture_choice", true),
		"snapshot roundtrip must preserve history and the fixture record"
	)


func _verify_margin_reward_formula_and_reverse() -> void:
	for margin in [-2, 0, 1, 2, 3, 7]:
		_expect(
			TowerAscentFlowEconomyProgress.calculate_victory_margin_reward_amount(10 + margin, 10) == maxi(0, margin),
			"the single margin formula must clamp negative and tied scores: %d" % margin
		)
	var flow := Flow.new()
	_expect(flow.prepare_vertical_slice_combat(null, {"run_id": "margin-removal", "map_seed": 719}), "production battle preparation must accept the margin probe")
	var balance_before := int(flow.get_run_state_snapshot().get("muhon", 0))
	var reward: Dictionary = flow.apply_victory_margin_reward(10, 7)
	_expect(bool(reward.get("applied", false)) and int(reward.get("amount", -1)) == 3, "production victory caller must apply the single margin formula")
	_expect(int(flow.get_run_state_snapshot().get("muhon", 0)) == balance_before + 3, "production margin reward must reach the run balance")
	var duplicate: Dictionary = flow.apply_victory_margin_reward(10, 7)
	_expect(not bool(duplicate.get("applied", true)) and int(flow.get_run_state_snapshot().get("muhon", 0)) == balance_before + 3, "duplicate victory resolution must never pay twice")
	flow.call("_reset_runtime_state")


func _verify_localization_completeness() -> void:
	var event_keys: Array[String] = [
		"tower_ascent.node_modal.scripted_event.title",
		"tower_ascent.node_modal.scripted_event.description",
	]
	for key in TowerAscentNodeModalLocalization.get_registered_keys():
		if key.begins_with("tower_ascent.node_modal.taiji_elder."):
			event_keys.append(key)
	_expect(event_keys.size() == 19, "the shared and Taiji locale key set must stay complete")
	for locale in LanguageSettings.SUPPORTED_LANGUAGES:
		var locale_text: Dictionary = TowerAscentNodeModalLocalization.TEXT_BY_LOCALE.get(
			locale,
			{}
		)
		var missing_event_keys: Array[String] = []
		for event_key in event_keys:
			if not locale_text.has(event_key):
				missing_event_keys.append(event_key)
		_expect(
			missing_event_keys.is_empty(),
			"all scripted-event keys must exist for %s: %s"
			% [locale, str(missing_event_keys)]
		)
		LanguageSettings.set_test_locale_override(locale)
		_expect(
			TowerAscentNodeModalLocalization.text(
				"tower_ascent.node_modal.taiji_elder.title"
			) != "tower_ascent.node_modal.taiji_elder.title",
			"the Taiji title must be translated for %s" % locale
		)
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)


func _completed_node(
	node_id: String,
	final_suffix: String,
	resolution_id: String
) -> Dictionary:
	var node: Object = EventFixture.node()
	node.begin_visit(EVENT_ID, node_id, 701, null, null, {}, _context("none", ""))
	_execute_suffix(node, node_id, "remain")
	_execute_suffix(node, node_id, "afraid")
	_execute_suffix(node, node_id, "deep")
	var run_state := _new_run_state("run-%s" % node_id)
	var resolution_ids: Dictionary = {}
	var result: Dictionary = node.execute_action(
		"%s%s" % [ACTION_PREFIX, final_suffix],
		resolution_id,
		node_id,
		run_state,
		resolution_ids
	)
	return {
		"node": node,
		"run_state": run_state,
		"resolution_ids": resolution_ids,
		"result": result,
	}


func _execute_suffix(node: Object, node_id: String, suffix: String) -> Dictionary:
	var action_id := ""
	for action in node.build_actions(node_id):
		var payload: Dictionary = action.get("payload", {})
		if str(payload.get("action_suffix", "")) == suffix:
			action_id = str(action.get("id", ""))
			break
	if action_id.is_empty():
		_expect(false, "missing action suffix %s at %s" % [suffix, node_id])
		return {}
	return node.execute_action(
		action_id,
		"unused-%s-%s" % [node_id, suffix],
		node_id,
		_new_run_state("phase-%s-%s" % [node_id, suffix]),
		{}
	)


func _verify_removed_event_save_compatibility() -> void:
	const RETIRED_ID := "removed_event_fixture"
	var pool := QuestionPool.new()
	pool.begin_run(719)
	var registered: Array[String] = ["monkey_forest", "rest", "sanjeok", "taiji_elder"]
	_expect(pool.get_registered_event_ids() == registered, "the production pool contains all four approved events")
	var first_unique: Array[String] = []
	for index in range(6):
		var resolution := pool.resolve_node("question-%d" % index)
		if index < registered.size():
			first_unique.append(str(resolution["event_id"]))
			_expect(not bool(resolution["exhausted_fallback"]), "the first four nodes consume distinct entries")
		else:
			_expect(resolution["event_id"] in ["rest", "sanjeok"] and bool(resolution["exhausted_fallback"]), "exhausted question nodes use repeatable events")
	first_unique.sort()
	_expect(first_unique == registered, "all eligible approved events consumed before fallback")
	var saved := pool.export_state()
	_expect(saved["version"] == 4 and saved["registry_size"] == 4, "new snapshots declare pool v4 and size four")
	var restored := QuestionPool.new()
	_expect(restored.restore_state(saved, 719) and restored.export_state() == saved, "v4 roundtrips after repeated exhaustion")

	var legacy := saved.duplicate(true)
	legacy["version"] = 2
	legacy["registry_size"] = 5
	legacy["consumed_event_ids"].append(RETIRED_ID)
	legacy["resolved_nodes"].insert(1, {"node_id": "retired-node", "event_id": RETIRED_ID, "modal_kind": "scripted_event", "generation": 2, "exhausted_fallback": false})
	for index in range(legacy["resolved_nodes"].size()):
		legacy["resolved_nodes"][index]["generation"] = index + 1
	legacy["generation"] = legacy["resolved_nodes"].size()
	_expect(restored.restore_state(legacy, 719), "v2 unknown consumed and resolved ids must be discarded without rejecting the run")
	_expect(restored.export_state() == saved and restored.get_resolved_node("retired-node").is_empty(), "v2 migration must preserve every known resolution and drop retired state")
	_expect(restored.resolve_node("after-v2")["event_id"] in ["rest", "sanjeok"], "migrated exhaustion must use repeatable entries")
	var empty := QuestionPool.new().export_state()
	empty["version"] = 2
	empty["registry_size"] = 3
	empty["consumed_event_ids"] = [RETIRED_ID]
	_expect(QuestionPool.new().restore_state(empty, 0), "a retired consumed id without a visit must also be discarded")
	var malformed := saved.duplicate(true)
	malformed["consumed_event_ids"].append("rest")
	var before := restored.export_state()
	_expect(not restored.restore_state(malformed, 719) and restored.export_state() == before, "known duplicate ids must still reject atomically")
	var v1 := {
		"version": 1, "run_seed": 719, "generation": 3,
		"consumed_event_ids": ["rest", "taiji_elder"],
		"resolved_nodes": [
			{"node_id": "v1-rest", "event_id": "rest", "modal_kind": "rest", "generation": 1, "exhausted_fallback": false},
			{"node_id": "v1-taiji", "event_id": "taiji_elder", "modal_kind": "taiji_elder", "generation": 2, "exhausted_fallback": false},
			{"node_id": "v1-repeat", "event_id": "rest", "modal_kind": "rest", "generation": 3, "exhausted_fallback": true},
		],
	}
	_expect(QuestionPool.new().restore_state(v1, 719), "legacy v1 two-event exhaustion must remain compatible")

	var completed := _completed_node("retired-node", "accept", "retired-choice")
	var obsolete_state: Dictionary = completed["node"].export_state()
	var obsolete_history: Array = completed["node"].get_history()
	obsolete_state["visits"][0]["descriptor_id"] = RETIRED_ID
	obsolete_history[0]["descriptor_id"] = RETIRED_ID
	var production_node := TowerAscentScriptedEventNode.new()
	_expect(production_node.restore_state(obsolete_state, obsolete_history), "removed descriptor visits and record fields must not reject an old run")
	_expect(production_node.export_state()["visits"].is_empty() and production_node.get_history().is_empty(), "removed descriptor state and history must be purged together")
	_verify_retired_modal_restore(obsolete_state, obsolete_history)
	print("tower_event_removal_compatibility: v1=1 v2_consumed_only=1 v2_resolved_drop=1 v4_roundtrip=1 exhausted_nodes=2 known_duplicate_red=1 retired_history_drop=1")


func _verify_retired_modal_restore(obsolete_state: Dictionary, obsolete_history: Array) -> void:
	var flow := Flow.new()
	var seed_value := Arrival.find_initial_question_route_seed("taiji_elder")
	_expect(flow.begin_vertical_slice(null, Callable(), {"run_id": "retired-modal", "map_seed": seed_value}), "production route must start for the restore probe")
	_expect(Arrival.advance_to_node_modal(flow, "question", null, "taiji_elder"), "production selector must arrive before save migration")
	var snapshot: Dictionary = flow.export_persistable_snapshot()
	var node_id: String = snapshot["current_node_id"]
	var pool_state: Dictionary = snapshot["question_node_pool_state"]
	pool_state["version"] = 2
	pool_state["registry_size"] = 3
	pool_state["consumed_event_ids"] = ["removed_event_fixture"]
	pool_state["resolved_nodes"][0]["event_id"] = "removed_event_fixture"
	pool_state["resolved_nodes"][0]["modal_kind"] = "scripted_event"
	snapshot["node_modal_kind"] = "scripted_event"
	snapshot["scripted_event_state"] = obsolete_state.duplicate(true)
	snapshot["scripted_event_state"]["visits"][0]["node_id"] = node_id
	snapshot["scripted_event_history"] = obsolete_history.duplicate(true)
	snapshot["scripted_event_history"][0]["node_id"] = node_id
	var restored := Flow.new()
	_expect(restored.restore_snapshot(snapshot), "a full saved run inside a removed event must restore")
	_expect(restored.get_phase_name() == "ROUTE_AIM" and restored.get_current_node_id() == node_id, "a removed modal must resume the route at the same graph node")
	_expect(restored.get_run_state_snapshot() == flow.get_run_state_snapshot(), "retiring the modal must grant or spend no currency")
	# ROUTE_AIM is deliberately not a save boundary. Reach the ordinary next
	# MAP_TRANSITION before testing a persisted roundtrip. Keep this save probe's
	# fixture flight calm; wind trajectory has its own production seals.
	restored.get("_route_serve_runtime").set("_wind_model", {})
	restored.debug_launch_at_target(0)
	for _step in range(200):
		restored.update_selective(0.05)
		if restored.get_phase_name() == "MAP_TRANSITION":
			break
	var resaved: Dictionary = restored.export_persistable_snapshot()
	var phase_before := str(restored.get_phase_name())
	var accepted_again: bool = restored.restore_snapshot(resaved)
	_expect(accepted_again and restored.get_phase_name() == "MAP_TRANSITION", "the migrated full run must save and restore at the next stable boundary: phase=%s keys=%d accepted=%s" % [phase_before, resaved.size(), str(accepted_again)])
	flow.call("_reset_runtime_state")
	restored.call("_reset_runtime_state")


func _new_run_state(run_id: String) -> Object:
	var run_state := TowerAscentRunState.new()
	_expect(run_state.begin(run_id, {}), "run state %s must begin" % run_id)
	return run_state


func _context(kind: String, name: String) -> Dictionary:
	return {"kind": kind, "id": name.to_lower(), "name": name, "rng_seed": 1}


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition and _failures.size() < 40 and not _failures.has(message):
		_failures.append(message)

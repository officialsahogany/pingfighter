extends RefCounted

const TowerScriptedEventCatalog := preload(
	"res://scripts/tower_ascent/tower_scripted_event_catalog.gd"
)
const TowerAscentNodeActionTransaction := preload(
	"res://scripts/tower_ascent/tower_ascent_node_action_transaction.gd"
)
const TowerAscentNodeModalLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd"
)
const TowerAscentTaijiElderNode := preload(
	"res://scripts/tower_ascent/tower_ascent_taiji_elder_node.gd"
)
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const StageBossVariantCatalog := preload("res://scripts/stages/common/stage_boss_variant_catalog.gd")

const STATE_VERSION := 1
const ACTION_PREFIX := "scripted_event:"
const CONTEXT_LINE_OWNED_SOURCE := "owned_source"
const CONTEXT_KIND_PERK := "perk"
const CONTEXT_KIND_GUARDIAN := "guardian"
const CONTEXT_KIND_NONE := "none"

var _catalog: Object
var _transaction: Object = TowerAscentNodeActionTransaction.new()
var _taiji_source_reader: Object = TowerAscentTaijiElderNode.new()
var _visits_by_node_id: Dictionary = {}
var _history: Array[Dictionary] = []
var _encounter_resolver := Callable()


func _init(catalog: Object = null) -> void:
	_catalog = catalog if catalog != null else TowerScriptedEventCatalog.new()


func reset() -> void:
	_visits_by_node_id.clear()
	_history.clear()


func begin_visit(
	descriptor_id: String,
	node_id: String,
	map_seed: int,
	owner: Object = null,
	registry: Object = null,
	guardian_state: Dictionary = {},
	context_override: Dictionary = {}
) -> Dictionary:
	var normalized_descriptor_id := descriptor_id.strip_edges()
	var normalized_node_id := node_id.strip_edges()
	var descriptor: Dictionary = _catalog.get_descriptor(normalized_descriptor_id)
	if descriptor.is_empty():
		return _rejected("unknown_scripted_event")
	if normalized_node_id.is_empty():
		return _rejected("invalid_node_id")
	if _visits_by_node_id.has(normalized_node_id):
		return get_modal_snapshot(normalized_node_id)
	var prior_record: Dictionary = _find_history_record(normalized_node_id)
	if not prior_record.is_empty():
		var completed_visit := {
			"descriptor_id": normalized_descriptor_id,
			"node_id": normalized_node_id,
			"map_seed": map_seed,
			"current_phase_id": TowerScriptedEventCatalog.COMPLETE_PHASE_ID,
			"answers": _dictionary(prior_record.get("answers", {})),
			"context": _dictionary(prior_record.get("context", {})),
			"presentation": _dictionary(prior_record.get("presentation", {})),
			"choice_committed": true,
			"completed": true,
		}
		_visits_by_node_id[normalized_node_id] = completed_visit
		return get_modal_snapshot(normalized_node_id)
	var phases_value: Variant = descriptor.get("phases", [])
	var phases := phases_value as Array if phases_value is Array else []
	var first_phase_id := (
		str((phases[0] as Dictionary).get("id", ""))
		if not phases.is_empty() and phases[0] is Dictionary
		else TowerScriptedEventCatalog.FINAL_PHASE_ID
	)
	var visit := {
		"descriptor_id": normalized_descriptor_id,
		"node_id": normalized_node_id,
		"map_seed": map_seed,
		"current_phase_id": first_phase_id,
		"answers": {},
		"context": _build_visit_context(
			map_seed,
			normalized_node_id,
			owner,
			registry,
			guardian_state,
			context_override
		),
		"presentation": {
			"portrait_pose": str(
				_dictionary(descriptor.get("presentation", {})).get(
					"portrait_pose",
					"closed_sleeve"
				)
			),
		},
		"choice_committed": false,
		"completed": false,
	}
	var encounter_embers := _roll_visit_encounter_embers(descriptor, map_seed, normalized_node_id)
	if not encounter_embers.is_empty():
		visit["encounter_embers"] = encounter_embers
	_visits_by_node_id[normalized_node_id] = visit
	return get_modal_snapshot(normalized_node_id)


func _roll_visit_encounter_embers(descriptor: Dictionary, map_seed: int, node_id: String) -> Dictionary:
	var rolls: Dictionary = {}
	var ranges := _encounter_ember_ranges_for_descriptor(descriptor)
	for id: String in ranges:
		var limits: Vector2i = ranges[id]
		# Same run-local ember namespace as TowerAscentTuning.seed_node_embers,
		# salted by arrived node/encounter: no topology or gameplay RNG advances.
		var rng := RandomNumberGenerator.new()
		rng.seed = absi(hash("%d:ember_nodes_v1:%s:%s" % [map_seed, node_id, id]))
		rolls[id] = rng.randi_range(limits.x, limits.y)
	return rolls


func _encounter_ember_ranges_for_descriptor(descriptor: Dictionary) -> Dictionary:
	var ranges: Dictionary = {}
	var options: Array = descriptor.get("final_options", []).duplicate()
	for phase: Dictionary in descriptor.get("phases", []):
		options.append_array(phase.get("options", []))
	for option: Dictionary in options:
		var combat := _dictionary(_dictionary(option.get("effect", {})).get("combat", {}))
		var id := str(combat.get("encounter_id", ""))
		if id.is_empty() or ranges.has(id):
			continue
		var encounter := resolve_encounter(id)
		if not encounter.has("boss_ember_max"):
			continue
		ranges[id] = Vector2i(int(encounter["boss_ember"]), int(encounter["boss_ember_max"]))
	return ranges


func get_modal_snapshot(node_id: String) -> Dictionary:
	var visit: Dictionary = _get_visit(node_id)
	if visit.is_empty():
		return {}
	var descriptor: Dictionary = _catalog.get_descriptor(str(visit.get("descriptor_id", "")))
	if descriptor.is_empty():
		return {}
	var phase: Dictionary = _get_current_phase(descriptor, visit)
	var context := _dictionary(visit.get("context", {}))
	var context_line := ""
	if str(phase.get("context_line_kind", "")) == CONTEXT_LINE_OWNED_SOURCE:
		var context_kind := str(context.get("kind", CONTEXT_KIND_NONE))
		var context_line_keys := _dictionary(descriptor.get("context_line_keys", {}))
		context_line = TowerAscentNodeModalLocalization.text(
			str(context_line_keys.get(context_kind, context_line_keys.get(CONTEXT_KIND_NONE, ""))),
			{"name": str(context.get("name", ""))}
		).replace("~", str(context.get("name", "")))
	var presentation := _dictionary(descriptor.get("presentation", {}))
	presentation.merge(_dictionary(visit.get("presentation", {})), true)
	presentation["card_title"] = TowerAscentNodeModalLocalization.text(
		str(presentation.get("card_title_key", ""))
	)
	presentation["card_description"] = TowerAscentNodeModalLocalization.text(
		str(presentation.get("card_description_key", ""))
	)
	return {
		"accepted": true,
		"descriptor_id": str(descriptor.get("id", "")),
		"node_id": str(visit.get("node_id", "")),
		"background_kind": str(descriptor.get("background_kind", "")),
		"speaker": TowerAscentNodeModalLocalization.text(str(descriptor.get("speaker_key", ""))),
		"title": TowerAscentNodeModalLocalization.text(str(descriptor.get("title_key", ""))),
		"description": TowerAscentNodeModalLocalization.text(
			str(descriptor.get("description_key", ""))
		),
		"intro_lines": _localized_lines(
			descriptor.get("intro_line_keys", []),
			str(descriptor.get("speaker_key", ""))
		),
		"phase_id": str(visit.get("current_phase_id", "")),
		"question": TowerAscentNodeModalLocalization.text(str(phase.get("question_key", ""))),
		"context_line": context_line,
		"context": context,
		"answers": _dictionary(visit.get("answers", {})),
		"presentation": presentation,
		"choice_committed": bool(visit.get("choice_committed", false)),
		"completed": bool(visit.get("completed", false)),
		"combat": get_combat_state(node_id),
		"combat_route_pending": str(get_combat_state(node_id).get("status", "")) in ["entry_pending", "retry_ready"],
	}


func build_actions(node_id: String, condition_context: Dictionary = {}, economy_owner: Object = null, run_state: Object = null) -> Array[Dictionary]:
	var visit: Dictionary = _get_visit(node_id)
	if visit.is_empty() or bool(visit.get("completed", false)) or has_unresolved_combat(node_id):
		return []
	var descriptor: Dictionary = _catalog.get_descriptor(str(visit.get("descriptor_id", "")))
	var phase: Dictionary = _get_current_phase(descriptor, visit)
	var options_value: Variant = phase.get("options", [])
	if not (options_value is Array):
		return []
	var actions: Array[Dictionary] = []
	for option_value: Variant in options_value as Array:
		if not (option_value is Dictionary):
			continue
		var option := option_value as Dictionary
		actions.append(_build_action(descriptor, visit, option, condition_context, economy_owner, run_state))
	return actions


func execute_action(
	action_id: String,
	resolution_id: String,
	node_id: String,
	run_state: Object,
	committed_resolution_ids: Dictionary,
	condition_context: Dictionary = {},
	economy_owner: Object = null,
	owner: Object = null,
	registry: Object = null
) -> Dictionary:
	var visit: Dictionary = _get_visit(node_id)
	if visit.is_empty():
		return _rejected("scripted_event_visit_missing")
	var descriptor: Dictionary = _catalog.get_descriptor(str(visit.get("descriptor_id", "")))
	var expected_prefix := "%s%s:" % [ACTION_PREFIX, str(descriptor.get("id", ""))]
	if not action_id.begins_with(expected_prefix):
		return _rejected("unknown_scripted_event_action")
	var normalized_resolution_id := resolution_id.strip_edges()
	if (
		bool(visit.get("choice_committed", false))
		and committed_resolution_ids.has(normalized_resolution_id)
	):
		var duplicate: Dictionary = _transaction.apply_once(
			normalized_resolution_id,
			{},
			{},
			run_state,
			committed_resolution_ids
		)
		var committed_record := _find_history_resolution(normalized_resolution_id)
		if not committed_record.is_empty():
			duplicate["record"] = committed_record
		return duplicate
	if has_unresolved_combat(node_id):
		return _rejected("already_committed")
	var phase: Dictionary = _get_current_phase(descriptor, visit)
	var option: Dictionary = _find_option(phase, action_id.trim_prefix(expected_prefix))
	if option.is_empty():
		return _rejected("unknown_scripted_event_action")
	var built_action: Dictionary = _build_action(descriptor, visit, option, condition_context, economy_owner, run_state)
	if not bool(built_action.get("enabled", false)):
		return {
			"accepted": false,
			"applied": false,
			"reason": str(built_action.get("disabled_reason", "condition_failed")),
			"message": str(built_action.get("unavailable_reason", "")),
			"presentation_lines": [str(built_action.get("unavailable_reason", ""))],
		}
	var phase_id := str(visit.get("current_phase_id", ""))
	if phase_id != TowerScriptedEventCatalog.FINAL_PHASE_ID and not _dictionary(option.get("effect", {})).has("combat"):
		var answers := _dictionary(visit.get("answers", {}))
		answers[phase_id] = str(option.get("action_suffix", ""))
		visit["answers"] = answers
		_apply_presentation_effect(visit, _dictionary(option.get("effect", {})))
		visit["current_phase_id"] = str(option.get("next_phase", ""))
		_visits_by_node_id[str(visit.get("node_id", ""))] = visit
		var reply_lines := _localized_lines(
			option.get("reply_key", ""),
			str(descriptor.get("speaker_key", ""))
		)
		var reply := _dialogue_line_text(reply_lines.back()) if not reply_lines.is_empty() else ""
		return {
			"accepted": true,
			"applied": false,
			"reason": "phase_advanced",
			"record": {
				"descriptor_id": str(descriptor.get("id", "")),
				"node_id": str(visit.get("node_id", "")),
				"phase_id": phase_id,
				"answer": str(option.get("action_suffix", "")),
			},
			"message": reply,
			"presentation_lines": reply_lines,
			"presentation_effect": _dictionary(_dictionary(option.get("effect", {})).get("presentation", {})),
			"modal_snapshot": get_modal_snapshot(node_id),
		}
	var base_cost := _dictionary(option.get("cost", {}))
	var cost := _get_effective_cost(base_cost, economy_owner)
	var effect := _dictionary(option.get("effect", {}))
	var item_runtime: Object = null
	if effect.has("items"):
		item_runtime = _get_registry_instance(registry, "active_item_runtime")
		if owner == null or item_runtime == null or not item_runtime.has_method("fill_empty_slots_with_item"):
			return _rejected("active_item_runtime_unavailable")
	var result: Dictionary = _transaction.apply_once(
		normalized_resolution_id,
		cost,
		{} if effect.has("combat") else _dictionary(effect.get("rewards", {})),
		run_state,
		committed_resolution_ids
	)
	var existing_record: Dictionary = _find_history_resolution(normalized_resolution_id)
	if bool(result.get("applied", false)):
		_apply_presentation_effect(visit, effect)
		var currency_fx := _dictionary(_dictionary(effect.get("presentation", {})).get("currency_fx", {}))
		var currency_kind := str(currency_fx.get("kind", ""))
		var currency_amounts := cost if currency_kind == "spend" else _dictionary(result.get("rewards", {}))
		# Only a committed transaction with an actual matching currency delta emits
		# this transient cue. It never enters history or the modal snapshot.
		if currency_kind in ["spend", "gain"] and (
			int(currency_amounts.get("gold", 0)) > 0 or int(currency_amounts.get("muhon", 0)) > 0
		):
			result["currency_fx"] = currency_fx
		var effect_record := _dictionary(effect.get("record", {}))
		var record := {
			"descriptor_id": str(descriptor.get("id", "")),
			"base_cost": maxi(0, int(base_cost.get("muhon", 0))),
			"cost": maxi(0, int(cost.get("muhon", 0))),
			"muhon_cost_reduction": maxi(0, int(base_cost.get("muhon", 0))) - maxi(0, int(cost.get("muhon", 0))),
			"node_id": str(visit.get("node_id", "")),
			"node_resolution_id": str(result.get("node_resolution_id", normalized_resolution_id)),
			"action_id": action_id,
			"answers": _dictionary(visit.get("answers", {})),
			"context": _dictionary(visit.get("context", {})),
			"presentation": _dictionary(visit.get("presentation", {})),
		}
		record.merge(effect_record, true)
		if effect.has("items"):
			# The shop and event share the registry's existing inventory runtime.
			# A full inventory grants zero, but the successful choice still completes.
			record["items_granted"] = int(item_runtime.fill_empty_slots_with_item(
				str(_dictionary(effect["items"]).get("fill_active_slots", "")), owner, registry
			))
		_history.append(record)
		existing_record = record
		visit["choice_committed"] = true
		visit["completed"] = not effect.has("combat")
		if effect.has("combat"):
			visit["combat"] = {
				"encounter_id": str(_dictionary(effect["combat"]).get("encounter_id", "")).strip_edges(),
				"source_node_id": node_id,
				"resume_phase_id": str(option.get("next_phase", "")),
				"result": "unprocessed",
				"status": "entry_pending",
				"attempt": 0,
				"node_resolution_id": normalized_resolution_id + ":event_combat",
				"rewards": _dictionary(effect.get("rewards", {})),
				"dialogue": _dictionary(effect["combat"]),
			}
		else:
			visit["current_phase_id"] = TowerScriptedEventCatalog.COMPLETE_PHASE_ID
		_visits_by_node_id[str(visit.get("node_id", ""))] = visit
	if not existing_record.is_empty():
		result["record"] = existing_record.duplicate(true)
	var message_line: Variant = (
		option.get("reply_key", "")
		if bool(result.get("accepted", false))
		else option.get("fail_key", "")
	)
	var message_lines := _localized_lines(
		message_line,
		str(descriptor.get("speaker_key", "")),
		result
	)
	var message := _dialogue_line_text(message_lines.back()) if not message_lines.is_empty() else ""
	result["message"] = message
	result["presentation_lines"] = message_lines
	result["presentation_effect"] = _dictionary(effect.get("presentation", {})) if bool(result.get("applied", false)) else {}
	result["modal_snapshot"] = get_modal_snapshot(node_id)
	return result


func set_encounter_resolver(resolver: Callable) -> void:
	# Batch B owns id lookup and installs this dependency. No default encounter.
	_encounter_resolver = resolver


func resolve_encounter(encounter_id: String, node_id: String = "") -> Dictionary:
	var normalized_id := encounter_id.strip_edges()
	if normalized_id.is_empty() or not _encounter_resolver.is_valid():
		return {}
	var value: Variant = _encounter_resolver.call(normalized_id)
	if not (value is Dictionary):
		return {}
	var encounter := (value as Dictionary).duplicate(true)
	if str(encounter.get("encounter_id", "")) != normalized_id:
		return {}
	if not StageBossVariantCatalog.is_ported_variant(int(encounter.get("stage", 0)), encounter.get("variant", "")):
		return {}
	var rolls := _dictionary(_get_visit(node_id).get("encounter_embers", {})) if not node_id.is_empty() else {}
	if rolls.has(normalized_id):
		encounter["boss_ember"] = int(rolls[normalized_id])
	return encounter


func get_combat_state(node_id: String) -> Dictionary:
	return _dictionary(_get_visit(node_id).get("combat", {}))


func has_unresolved_combat(node_id: String) -> bool:
	var combat := get_combat_state(node_id)
	return not combat.is_empty() and str(combat.get("status", "")) != "resolved"


func request_combat(node_id: String) -> Dictionary:
	var combat := get_combat_state(node_id)
	if str(combat.get("status", "")) not in ["entry_pending", "retry_ready"]:
		return {}
	var encounter := resolve_encounter(str(combat.get("encounter_id", "")), node_id)
	if encounter.is_empty():
		return {}
	combat["status"] = "in_combat"
	combat["result"] = "unprocessed"
	combat["attempt"] = int(combat.get("attempt", 0)) + 1
	_store_combat(node_id, combat)
	encounter["source_node_id"] = node_id
	encounter["node_resolution_id"] = str(combat.get("node_resolution_id", ""))
	return encounter


func rearm_combat(node_id: String, retry: bool = false) -> bool:
	var combat := get_combat_state(node_id)
	if str(combat.get("status", "")) not in ["in_combat", "defeat_pending"]:
		return false
	combat["status"] = "retry_ready" if retry else "entry_pending"
	_store_combat(node_id, combat)
	return true


func prepare_combat_victory(node_id: String, rewards: Dictionary) -> bool:
	var combat := get_combat_state(node_id)
	if str(combat.get("status", "")) == "victory_pending":
		return true
	if str(combat.get("status", "")) != "in_combat":
		return false
	var bundle := _dictionary(combat.get("rewards", {}))
	for key in rewards:
		bundle[key] = int(bundle.get(key, 0)) + int(rewards[key])
	combat["rewards"] = bundle
	combat["status"] = "victory_pending"
	combat["result"] = "victory"
	_store_combat(node_id, combat)
	return true


func record_combat_defeat(node_id: String) -> Dictionary:
	var combat := get_combat_state(node_id)
	if str(combat.get("status", "")) not in ["in_combat", "defeat_pending"]:
		return _rejected("event_combat_not_running")
	var changed := str(combat.get("status", "")) == "in_combat"
	combat["status"] = "defeat_pending"
	combat["result"] = "defeat"
	_store_combat(node_id, combat)
	return {"accepted": true, "changed": changed, "event_id": "%s:defeat:%d" % [str(combat.get("node_resolution_id", "")), int(combat.get("attempt", 0))]}


func complete_combat_victory(node_id: String, run_state: Object, resolution_ids: Dictionary) -> Dictionary:
	var combat := get_combat_state(node_id)
	if str(combat.get("status", "")) not in ["victory_pending", "resolved"]:
		return _rejected("event_combat_victory_missing")
	if str(combat.get("status", "")) == "resolved":
		# The persisted outcome is itself a receipt even if a caller reconstructs
		# its transaction-id projection later than the visit state.
		resolution_ids[str(combat.get("node_resolution_id", ""))] = true
	var result: Dictionary = _transaction.apply_once(
		str(combat.get("node_resolution_id", "")), {},
		_dictionary(combat.get("rewards", {})), run_state, resolution_ids
	)
	if not bool(result.get("applied", false)):
		return result
	combat["status"] = "resolved"
	combat["result"] = "victory"
	# The encounter receipt, not a descriptor effect, owns this one-time grant.
	# MF-A/B may be absent; their lookup is not needed at result commit.
	if str(combat.get("encounter_id", "")) == "monkey_forest" and run_state != null:
		run_state.call("queue_monkey_guest")
	_store_combat(node_id, combat)
	var visit := _get_visit(node_id)
	visit["current_phase_id"] = str(combat.get("resume_phase_id", ""))
	visit["completed"] = str(visit["current_phase_id"]) == TowerScriptedEventCatalog.COMPLETE_PHASE_ID
	_visits_by_node_id[node_id] = visit
	_history.append({
		"descriptor_id": str(visit.get("descriptor_id", "")), "node_id": node_id,
		"node_resolution_id": str(combat.get("node_resolution_id", "")),
		"combat": combat.duplicate(true),
	})
	result["presentation_lines"] = get_combat_result_lines(node_id)
	var result_lines: Array = result["presentation_lines"]
	result["message"] = _dialogue_line_text(result_lines.back()) if not result_lines.is_empty() else ""
	return result


func get_combat_result_lines(node_id: String) -> Array:
	var visit := _get_visit(node_id)
	var combat := get_combat_state(node_id)
	var result := str(combat.get("result", "unprocessed"))
	if result not in ["victory", "defeat"]:
		return []
	var descriptor: Dictionary = _catalog.get_descriptor(str(visit.get("descriptor_id", "")))
	return _localized_lines(_dictionary(combat.get("dialogue", {})).get(result + "_reply_key", ""), str(descriptor.get("speaker_key", "")))


func _store_combat(node_id: String, combat: Dictionary) -> void:
	var visit := _get_visit(node_id)
	visit["combat"] = combat.duplicate(true)
	_visits_by_node_id[node_id] = visit


func has_committed_choice(node_id: String) -> bool:
	var visit: Dictionary = _get_visit(node_id)
	return bool(visit.get("choice_committed", false)) if not visit.is_empty() else false


func has_history_flag(key: String, expected: Variant = true) -> bool:
	for record in _history:
		if record.get(key, null) == expected:
			return true
	return false


func get_history() -> Array[Dictionary]:
	return _history.duplicate(true)


func export_state() -> Dictionary:
	var visits: Array[Dictionary] = []
	var node_ids: Array[String] = []
	for node_id_value: Variant in _visits_by_node_id.keys():
		node_ids.append(str(node_id_value))
	node_ids.sort()
	for node_id in node_ids:
		visits.append((_visits_by_node_id[node_id] as Dictionary).duplicate(true))
	return {"version": STATE_VERSION, "visits": visits}


func restore_state(state_value: Variant, history_value: Variant = []) -> bool:
	if not (state_value is Dictionary) or not (history_value is Array):
		return false
	var state := state_value as Dictionary
	if int(state.get("version", 0)) != STATE_VERSION:
		return false
	var visits_value: Variant = state.get("visits", [])
	if not (visits_value is Array):
		return false
	var restored_visits: Dictionary = {}
	for visit_value: Variant in visits_value as Array:
		if not (visit_value is Dictionary):
			return false
		var visit := (visit_value as Dictionary).duplicate(true)
		var node_id := str(visit.get("node_id", "")).strip_edges()
		var descriptor_id := str(visit.get("descriptor_id", "")).strip_edges()
		# Drop visits for removed descriptors, including their retired record fields.
		if _catalog.get_descriptor(descriptor_id).is_empty():
			continue
		if (
			node_id.is_empty()
			or restored_visits.has(node_id)
		):
			return false
		if visit.has("combat") and not _valid_combat_state(visit):
			return false
		if not visit.has("encounter_embers"):
			# Older visits may predate the ranged encounter registration. Recover
			# the same arrival roll from their persisted seed without rerolling it.
			var recovered_rolls := _roll_visit_encounter_embers(
				_catalog.get_descriptor(descriptor_id), int(visit.get("map_seed", 0)), node_id
			)
			if not recovered_rolls.is_empty():
				visit["encounter_embers"] = recovered_rolls
		if visit.has("encounter_embers"):
			if not visit["encounter_embers"] is Dictionary:
				return false
			var ranges := _encounter_ember_ranges_for_descriptor(_catalog.get_descriptor(descriptor_id))
			# A present field is a complete arrival receipt. Missing/foreign keys
			# must not turn a saved 4 into the unresolved catalog default of 3.
			if visit["encounter_embers"].size() != ranges.size():
				return false
			for id: Variant in visit["encounter_embers"]:
				var ember_value: Variant = visit["encounter_embers"][id]
				if not id is String or not ranges.has(id) or not ember_value is int:
					return false
				var limits: Vector2i = ranges[id]
				if int(ember_value) < limits.x or int(ember_value) > limits.y:
					return false
		restored_visits[node_id] = visit
	var restored_history: Array[Dictionary] = []
	var resolution_ids: Dictionary = {}
	for record_value: Variant in history_value as Array:
		if not (record_value is Dictionary):
			return false
		var record := (record_value as Dictionary).duplicate(true)
		var resolution_id := str(record.get("node_resolution_id", "")).strip_edges()
		if _catalog.get_descriptor(str(record.get("descriptor_id", ""))).is_empty():
			continue
		if (
			resolution_id.is_empty()
			or resolution_ids.has(resolution_id)
		):
			return false
		resolution_ids[resolution_id] = true
		restored_history.append(record)
	_visits_by_node_id = restored_visits
	_history.assign(restored_history)
	return true


func _valid_combat_state(visit: Dictionary) -> bool:
	var combat := _dictionary(visit.get("combat", {}))
	if (
		str(combat.get("encounter_id", "")).strip_edges().is_empty()
		or str(combat.get("source_node_id", "")) != str(visit.get("node_id", ""))
		or str(combat.get("node_resolution_id", "")).strip_edges().is_empty()
		or str(combat.get("resume_phase_id", "")).strip_edges().is_empty()
		or str(combat.get("status", "")) not in ["entry_pending", "in_combat", "victory_pending", "defeat_pending", "retry_ready", "resolved"]
		or str(combat.get("result", "")) not in ["unprocessed", "victory", "defeat"]
	):
		return false
	var status := str(combat["status"])
	var result := str(combat["result"])
	return (status not in ["victory_pending", "resolved"] or result == "victory") and (status not in ["defeat_pending", "retry_ready"] or result == "defeat")


func _build_action(
	descriptor: Dictionary,
	visit: Dictionary,
	option: Dictionary,
	condition_context: Dictionary,
	economy_owner: Object = null,
	run_state: Object = null
) -> Dictionary:
	var conditions := _dictionary(option.get("conditions", {}))
	var condition_result: Dictionary = _evaluate_conditions(conditions, visit, condition_context)
	var combat := _dictionary(_dictionary(option.get("effect", {})).get("combat", {}))
	if _dictionary(option.get("effect", {})).has("combat") and resolve_encounter(str(combat.get("encounter_id", ""))).is_empty():
		condition_result = {
			"enabled": false, "reason": "unknown_event_encounter",
			"message": TowerAscentNodeModalLocalization.text(TowerAscentNodeModalLocalization.KEY_STATUS_DISABLED),
		}
	var cost := _get_effective_cost(_dictionary(option.get("cost", {})), economy_owner)
	if cost.has("muhon") and run_state != null and bool(condition_result.get("enabled", true)):
		var affordability: Dictionary = run_state.call("can_afford", cost)
		if not bool(affordability.get("accepted", false)):
			condition_result = {"enabled": false, "reason": str(affordability.get("reason", "")), "message": ""}
	var suffix := str(option.get("action_suffix", ""))
	var enabled := bool(condition_result.get("enabled", true))
	return {
		"id": "%s%s:%s" % [ACTION_PREFIX, str(descriptor.get("id", "")), suffix],
		"label": TowerAscentNodeModalLocalization.text(str(option.get("label_key", ""))),
		"cost_text": _cost_text(cost),
		"price_text": "",
		"cost_gold": maxi(0, int(cost.get("gold", 0))),
		"cost_muhon": maxi(0, int(cost.get("muhon", 0))),
		"enabled": enabled,
		"disabled_reason": str(condition_result.get("reason", "")),
		"unavailable_reason": str(condition_result.get("message", "")),
		"first_visit_spoiler_gate": false,
		"payload": {
			"descriptor_id": str(descriptor.get("id", "")),
			"action_suffix": suffix,
			"phase_id": str(visit.get("current_phase_id", "")),
			"cost": cost,
			"conditions": conditions,
			"reply_key": _dialogue_line_copy(option.get("reply_key", "")),
			"fail_key": _dialogue_line_copy(option.get("fail_key", "")),
			"next_phase": str(option.get("next_phase", "")),
			"effect": _dictionary(option.get("effect", {})),
		},
	}


func _evaluate_conditions(
	conditions: Dictionary,
	visit: Dictionary,
	condition_context: Dictionary
) -> Dictionary:
	for term_value: Variant in conditions.get("open_all", []):
		if not (term_value is Dictionary):
			continue
		var term := term_value as Dictionary
		if not _condition_matches(term, visit, condition_context):
			return _condition_rejection("opening_condition_unmet", term)
	for term_value: Variant in conditions.get("block_any", []):
		if not (term_value is Dictionary):
			continue
		var term := term_value as Dictionary
		if _condition_matches(term, visit, condition_context):
			return _condition_rejection("blocking_condition_met", term)
	return {"enabled": true, "reason": "", "message": ""}


func _condition_matches(
	term: Dictionary,
	visit: Dictionary,
	condition_context: Dictionary
) -> bool:
	var source := str(term.get("source", ""))
	var key := str(term.get("key", ""))
	var expected: Variant = term.get("equals", true)
	match source:
		"context":
			return condition_context.get(key, null) == expected
		"answers":
			return _dictionary(visit.get("answers", {})).get(key, null) == expected
		"history":
			return has_history_flag(key, expected)
	return false


func _condition_rejection(reason: String, term: Dictionary) -> Dictionary:
	var reason_key := str(term.get("reason_key", ""))
	return {
		"enabled": false,
		"reason": reason,
		"message": TowerAscentNodeModalLocalization.text(reason_key),
	}


func _get_current_phase(descriptor: Dictionary, visit: Dictionary) -> Dictionary:
	var phase_id := str(visit.get("current_phase_id", ""))
	if phase_id == TowerScriptedEventCatalog.FINAL_PHASE_ID:
		return {
			"id": TowerScriptedEventCatalog.FINAL_PHASE_ID,
			"question_key": str(descriptor.get("final_question_key", "")),
			"options": descriptor.get("final_options", []),
		}
	var phases_value: Variant = descriptor.get("phases", [])
	if phases_value is Array:
		for phase_value: Variant in phases_value as Array:
			if (
				phase_value is Dictionary
				and str((phase_value as Dictionary).get("id", "")) == phase_id
			):
				return (phase_value as Dictionary).duplicate(true)
	return {}


func _find_option(phase: Dictionary, action_suffix: String) -> Dictionary:
	var options_value: Variant = phase.get("options", [])
	if options_value is Array:
		for option_value: Variant in options_value as Array:
			if (
				option_value is Dictionary
				and str((option_value as Dictionary).get("action_suffix", "")) == action_suffix
			):
				return (option_value as Dictionary).duplicate(true)
	return {}


func _build_visit_context(
	map_seed: int,
	node_id: String,
	owner: Object,
	registry: Object,
	guardian_state: Dictionary,
	context_override: Dictionary
) -> Dictionary:
	if not context_override.is_empty():
		return context_override.duplicate(true)
	var candidate_ids: Array[String] = _taiji_source_reader.build_visible_source_candidate_ids(
		owner,
		registry
	)
	if not candidate_ids.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = _stable_context_seed(map_seed, node_id)
		var source_id := candidate_ids[rng.randi_range(0, candidate_ids.size() - 1)]
		var runtime_catalog: Object = _get_registry_instance(registry, "runtime_perk_catalog")
		if runtime_catalog == null:
			runtime_catalog = RuntimePerkCatalog.new()
		var source_data: Dictionary = {}
		if runtime_catalog.has_method("get_perk_data"):
			var source_value: Variant = runtime_catalog.call("get_perk_data", source_id)
			if source_value is Dictionary:
				source_data = source_value as Dictionary
		return {
			"kind": CONTEXT_KIND_PERK,
			"id": source_id,
			"name": str(source_data.get("name", source_id)),
			"rng_seed": rng.seed,
		}
	var active_guardian := _dictionary(guardian_state.get("active_guardian", {}))
	if not active_guardian.is_empty():
		return {
			"kind": CONTEXT_KIND_GUARDIAN,
			"id": str(active_guardian.get("pet_id", "")),
			"name": str(active_guardian.get(
				"display_name",
				active_guardian.get("pet_id", "")
			)),
			"rng_seed": _stable_context_seed(map_seed, node_id),
		}
	return {
		"kind": CONTEXT_KIND_NONE,
		"id": "",
		"name": "",
		"rng_seed": _stable_context_seed(map_seed, node_id),
	}


func _stable_context_seed(map_seed: int, node_id: String) -> int:
	var mixed := (int(map_seed) ^ 0x51ED270B) & 0x7fffffff
	for index in range(node_id.length()):
		mixed = (mixed * 1664525 + node_id.unicode_at(index) + 1013904223) & 0x7fffffff
	return maxi(1, mixed)


func _get_effective_cost(base_cost: Dictionary, economy_owner: Object) -> Dictionary:
	var cost := base_cost.duplicate(true)
	if cost.has("muhon") and economy_owner != null and economy_owner.has_method("_get_effective_muhon_cost"):
		cost["muhon"] = int(economy_owner.call("_get_effective_muhon_cost", int(cost["muhon"])))
	return cost


func _cost_text(cost: Dictionary) -> String:
	var parts: Array[String] = []
	var gold := maxi(0, int(cost.get("gold", 0)))
	var muhon := maxi(0, int(cost.get("muhon", 0)))
	if gold > 0:
		parts.append(TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_COST_GOLD,
			{"amount": gold}
		))
	if muhon > 0:
		parts.append(TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_COST_MUHON,
			{"amount": muhon}
		))
	for currency_value: Variant in cost.keys():
		var currency := str(currency_value)
		if currency in ["gold", "muhon"]:
			continue
		var amount := maxi(0, int(cost[currency_value]))
		if amount > 0:
			parts.append("%s %d" % [currency, amount])
	return " / ".join(parts)


func _apply_presentation_effect(visit: Dictionary, effect: Dictionary) -> void:
	var effect_presentation := _dictionary(effect.get("presentation", {}))
	effect_presentation.erase("currency_fx")
	if effect_presentation.is_empty():
		return
	var presentation := _dictionary(visit.get("presentation", {}))
	presentation.merge(effect_presentation, true)
	visit["presentation"] = presentation


func _localized_lines(keys_value: Variant, default_speaker_key: String = "", values: Dictionary = {}) -> Array:
	var result: Array = []
	if keys_value is String or keys_value is Dictionary:
		keys_value = [keys_value]
	if keys_value is Array:
		for key_value: Variant in keys_value as Array:
			if key_value is Dictionary:
				var source := key_value as Dictionary
				var style := str(source.get("style", "normal"))
				var speaker_key := str(source.get("speaker_key", default_speaker_key))
				var localized := {
					"text": TowerAscentNodeModalLocalization.text(str(source.get("text_key", "")), values),
					"speaker_name": (
						""
						if style == "monologue"
						else TowerAscentNodeModalLocalization.text(speaker_key)
					),
					"style": style,
				}
				if source.has("portrait_pose"):
					localized["portrait_pose"] = str(source.get("portrait_pose", ""))
				result.append(localized)
			else:
				result.append(TowerAscentNodeModalLocalization.text(str(key_value), values))
	return result


func _dialogue_line_text(line_value: Variant) -> String:
	return str((line_value as Dictionary).get("text", "")) if line_value is Dictionary else str(line_value)


func _dialogue_line_copy(line_value: Variant) -> Variant:
	if line_value is Array:
		return (line_value as Array).duplicate(true)
	return (line_value as Dictionary).duplicate(true) if line_value is Dictionary else line_value


func _get_visit(node_id: String) -> Dictionary:
	var normalized_node_id := node_id.strip_edges()
	if not _visits_by_node_id.has(normalized_node_id):
		return {}
	return (_visits_by_node_id[normalized_node_id] as Dictionary).duplicate(true)


func _find_history_record(node_id: String) -> Dictionary:
	for record in _history:
		if str(record.get("node_id", "")) == node_id:
			return record.duplicate(true)
	return {}


func _find_history_resolution(resolution_id: String) -> Dictionary:
	for record in _history:
		if str(record.get("node_resolution_id", "")) == resolution_id:
			return record.duplicate(true)
	return {}


func _get_registry_instance(registry: Object, key: String) -> Object:
	if registry == null:
		return null
	for method_name in ["get_cached_instance", "get_instance"]:
		if registry.has_method(method_name):
			var value: Variant = registry.call(method_name, key)
			if value is Object and value != null:
				return value as Object
	return null


func _dictionary(value: Variant) -> Dictionary:
	return (value as Dictionary).duplicate(true) if value is Dictionary else {}


func _rejected(reason: String) -> Dictionary:
	return {"accepted": false, "applied": false, "reason": reason}

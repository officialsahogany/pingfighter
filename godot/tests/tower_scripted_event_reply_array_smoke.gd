extends SceneTree
# expect-zero-object-leaks

const Fixture := preload("res://tests/support/tower_scripted_event_test_fixture.gd")
const Catalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")
const EventNode := preload("res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd")
const Presentation := preload("res://scripts/tower_ascent/tower_scripted_event_presentation_state.gd")
const RunState := preload("res://scripts/tower_ascent/tower_ascent_run_state.gd")
const Text := preload("res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const Encounters := preload("res://scripts/tower_ascent/tower_event_encounter_catalog.gd")
var _failures: Array[String] = []
var _checks := 0


func _initialize() -> void:
	Language.set_test_locale_override("ko")
	_verify_schema()
	for shape in range(3):
		_verify_runtime(shape)
	Language.set_test_locale_override("")
	if _failures.is_empty():
		print("tower_scripted_event_reply_array: shapes=3 channels=4 narrative=3 final=3 failure=3 victory=3 defeat=3 deep_copy=1 typing_restore=1 message_last=1 presentation_fields=5 typing_fields=4 line_fields=4 checks=%d" % _checks)
		print("tower_scripted_event_reply_array_smoke: ok")
		quit(0)
	else:
		for failure in _failures: push_error(failure)
		quit(1)


func _reply(shape: int) -> Variant:
	if shape == 0: return Fixture.INTRO_KEYS[0]
	if shape == 1: return {"text_key": Fixture.INTRO_KEYS[1], "speaker_key": Text.KEY_TAIJI_ELDER_TITLE}
	return [
		Fixture.INTRO_KEYS[0],
		{"text_key": Fixture.INTRO_KEYS[1], "speaker_key": Text.KEY_TAIJI_ELDER_TITLE},
		{"text_key": Fixture.INTRO_KEYS[2], "style": "monologue"},
	]


func _descriptor(shape: int, combat: bool = false) -> Dictionary:
	var descriptor := Fixture.descriptor()
	descriptor.phases = []
	var option: Dictionary = descriptor.final_options[0]
	option.reply_key = _reply(shape)
	option.fail_key = _reply(shape)
	if combat:
		option.effect = {"combat": {"encounter_id": "sanjeok", "victory_reply_key": _reply(shape), "defeat_reply_key": _reply(shape)}}
	descriptor.final_options = [option]
	return descriptor


func _verify_schema() -> void:
	for shape in range(3):
		_expect(Catalog.validate_descriptor(_descriptor(shape, true)).accepted, "schema accepts shape %d in all four channels" % shape)
	for channel in ["reply_key", "fail_key", "victory_reply_key", "defeat_reply_key"]:
		for malformed: Variant in [[], [["nested"]], [{"style": "normal"}], [{"text_key": Fixture.INTRO_KEYS[0], "unknown": 1}], [null], [3]]:
			var descriptor := _descriptor(0, true)
			var option: Dictionary = descriptor.final_options[0]
			if channel in ["reply_key", "fail_key"]: option[channel] = malformed
			else: option.effect.combat[channel] = malformed
			_expect(not Catalog.validate_descriptor(descriptor).accepted, "schema rejects %s malformed %s" % [channel, str(malformed)])
	var intro := _descriptor(0)
	intro.intro_line_keys = [[Fixture.INTRO_KEYS[0]]]
	_expect(not Catalog.validate_descriptor(intro).accepted, "intro lines must not gain nested arrays")


func _verify_runtime(shape: int) -> void:
	var descriptor := _descriptor(shape)
	var catalog := Catalog.new({Fixture.EVENT_ID: descriptor})
	if catalog.get_descriptor(Fixture.EVENT_ID).is_empty():
		_expect(false, "runtime catalog rejected response shape %d" % shape)
		return
	var node := EventNode.new(catalog)
	var snapshot := node.begin_visit(Fixture.EVENT_ID, "final", 19)
	if shape == 2:
		descriptor.final_options[0].reply_key[1].text_key = "mutated_source"
		var copy := catalog.get_descriptor(Fixture.EVENT_ID)
		copy.final_options[0].reply_key[1].text_key = "mutated_return"
		var action: Dictionary = node.build_actions("final")[0]
		action.payload.reply_key[1].text_key = "mutated_payload"
		action.payload.fail_key[1].text_key = "mutated_failure"
		_expect(catalog.get_descriptor(Fixture.EVENT_ID).final_options[0].reply_key == _reply(shape), "source, catalog return and payload must be deep copies")
		_expect(node.build_actions("final")[0].payload.fail_key == _reply(shape), "failure payload must be a deep copy")
	var run := RunState.new()
	run.begin("reply-array-%d" % shape, {"gold": 1000})
	var result := node.execute_action(Fixture.ACTION_PREFIX + "accept", "final-choice", "final", run, {})
	_expect(result.accepted, "final response accepted")
	_verify_lines(result, shape, "final")
	_verify_presentation(snapshot, result, shape)
	var narrative := _descriptor(shape)
	narrative.phases = [{"id": "q1", "question_key": Text.KEY_TAIJI_ELDER_QUESTION, "options": [narrative.final_options[0].duplicate(true)]}]
	narrative.phases[0].options[0].next_phase = Catalog.FINAL_PHASE_ID
	var phase_node := EventNode.new(Catalog.new({Fixture.EVENT_ID: narrative}))
	phase_node.begin_visit(Fixture.EVENT_ID, "phase", 19)
	_verify_lines(phase_node.execute_action(Fixture.ACTION_PREFIX + "accept", "phase-choice", "phase", run, {}), shape, "narrative")
	var failure := _descriptor(shape)
	failure.final_options[0].cost = {"gold": 1001}
	var fail_node := EventNode.new(Catalog.new({Fixture.EVENT_ID: failure}))
	var fail_snapshot := fail_node.begin_visit(Fixture.EVENT_ID, "fail", 19)
	var fail_result := fail_node.execute_action(Fixture.ACTION_PREFIX + "accept", "fail-choice", "fail", run, {})
	_expect(not fail_result.accepted and int(run.export_economy().gold) == 1000, "failure must debit zero")
	_verify_lines(fail_result, shape, "failure")
	_verify_presentation(fail_snapshot, fail_result, shape)
	for outcome in ["victory", "defeat"]:
		var battle_node := EventNode.new(Catalog.new({Fixture.EVENT_ID: _descriptor(shape, true)}))
		battle_node.set_encounter_resolver(Encounters.resolve)
		battle_node.begin_visit(Fixture.EVENT_ID, outcome, 19)
		var chosen := battle_node.execute_action(Fixture.ACTION_PREFIX + "accept", outcome + "-choice", outcome, run, {})
		_expect(chosen.accepted and not battle_node.request_combat(outcome).is_empty(), "combat response enters real encounter")
		if outcome == "victory":
			_expect(battle_node.prepare_combat_victory(outcome, {}), "victory prepared")
			_verify_lines(battle_node.complete_combat_victory(outcome, run, {}), shape, outcome)
		else:
			_expect(battle_node.record_combat_defeat(outcome).accepted, "defeat recorded")
			var lines := battle_node.get_combat_result_lines(outcome)
			_expect(lines.size() == (3 if shape == 2 else 1) and _line_text(lines.back()) == _expected_last(shape), "defeat localizes its full response")


func _verify_lines(result: Dictionary, shape: int, label: String) -> void:
	var lines: Array = result.get("presentation_lines", [])
	_expect(lines.size() == (3 if shape == 2 else 1), "%s response length for shape %d" % [label, shape])
	_expect(result.get("message") == _expected_last(shape), "%s status uses last response line for shape %d" % [label, shape])
	if shape == 2 and lines.size() == 3:
		_expect(lines[0] == Text.text(Fixture.INTRO_KEYS[0]) and lines[1].text == Text.text(Fixture.INTRO_KEYS[1]) and lines[2].style == "monologue", "%s preserves mixed line order" % label)


func _verify_presentation(snapshot: Dictionary, result: Dictionary, shape: int) -> void:
	var state := Presentation.new()
	state.configure(true, snapshot)
	_expect(state.begin_action_result(result, result.get("modal_snapshot", snapshot)), "success and failure responses enter shared typewriter")
	for index in range(3 if shape == 2 else 1):
		state.advance_dialogue_typing(0.1)
		var saved := state.export_state()
		var restored := Presentation.new()
		restored.configure(true, snapshot)
		_expect(restored.restore_state(saved), "response typing restores")
		_expect(restored.export_state() == saved, "response snapshot roundtrip exact")
		_expect(saved.size() == 5 and saved.rpg_dialogue_state.size() == 4, "save keys unchanged")
		for line: Dictionary in saved.dialogue_lines:
			_expect(line.size() == 4, "normalized line keys unchanged")
		_expect(restored.activate_dialogue() == "skipped_typing", "first click finishes current line")
		_expect(restored.activate_dialogue() == ("advanced_line" if shape == 2 and index < 2 else "completed"), "second click advances exactly one line")
		state = restored
	if not bool(result.get("accepted", false)):
		_expect(state.is_decision_phase(), "failure returns to choices without exhausting node")


func _expected_last(shape: int) -> String:
	return Text.text(Fixture.INTRO_KEYS[2 if shape == 2 else shape])


func _line_text(value: Variant) -> String:
	return str(value.text) if value is Dictionary else str(value)


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition: _failures.append(label)

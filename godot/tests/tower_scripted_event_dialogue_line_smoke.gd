extends SceneTree

const EventFixture := preload("res://tests/support/tower_scripted_event_test_fixture.gd")

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const TowerAscentScriptedEventNode := preload(
	"res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd"
)
const TowerRpgDialogueRenderer := preload(
	"res://scripts/tower_ascent/tower_rpg_dialogue_renderer.gd"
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

const EVENT_ID := "line_descriptor_fixture"
const NODE_ID := "line-descriptor-node"
const VIEW_SIZE := Vector2(760.0, 750.0)

var _failures: Array[String] = []
var _checks := 0


func _initialize() -> void:
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	_verify_schema_green_and_red()
	_verify_mixed_runtime_lines_and_snapshot()
	_verify_qna_line_descriptor()
	_verify_legacy_activation_and_nameplate_contracts()
	_verify_reentry_and_palette_seals()
	LanguageSettings.set_test_locale_override("")
	if _failures.is_empty():
		print("tower_scripted_event_dialogue_line_seal: mixed=6 schema_red=5 speaker_switch=1 empty_nameplate=1 monologue=1 pose_carry=1 pose_switch=1 snapshot_equivalence=1 qna_descriptor=1 legacy_activation=1 cps=30 long_name_shrink=1 reentry_fields=32 scripted_pairs=2")
		print("tower_scripted_event_dialogue_line_checks: %d" % _checks)
		print("tower_scripted_event_dialogue_line_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _fixture_descriptor() -> Dictionary:
	var descriptor := EventFixture.descriptor()
	var production_intro: Array = descriptor.get("intro_line_keys", [])
	descriptor["id"] = EVENT_ID
	descriptor["background_kind"] = EVENT_ID
	descriptor["intro_line_keys"] = [
		production_intro[0],
		{
			"text_key": production_intro[1],
			"speaker_key": descriptor.get("title_key", ""),
			"portrait_pose": "neutral",
		},
		{"text_key": production_intro[2], "speaker_key": ""},
		{"text_key": production_intro[3], "style": "monologue"},
		{"text_key": production_intro[4]},
		{"text_key": production_intro[5], "portrait_pose": "sleeve_raised"},
	]
	var phases: Array = (descriptor.get("phases", []) as Array).duplicate(true)
	var options: Array = ((phases[0] as Dictionary).get("options", []) as Array).duplicate(true)
	(options[0] as Dictionary)["reply_key"] = {
		"text_key": production_intro[1],
		"speaker_key": descriptor.get("title_key", ""),
		"portrait_pose": "closed_sleeve",
	}
	(options[0] as Dictionary)["fail_key"] = {
		"text_key": production_intro[2],
		"style": "monologue",
	}
	(phases[0] as Dictionary)["options"] = options
	descriptor["phases"] = phases
	return descriptor


func _verify_schema_green_and_red() -> void:
	var descriptor := _fixture_descriptor()
	_expect(
		bool(TowerScriptedEventCatalog.validate_descriptor(descriptor).get("accepted", false)),
		"mixed legacy and structured dialogue lines must satisfy the schema"
	)
	var unknown_key := descriptor.duplicate(true)
	unknown_key["intro_line_keys"] = [{"text_key": "fixture", "runtime_hook": "forbidden"}]
	_expect(_schema_rejects(unknown_key), "schema RED: unknown structured-line keys must reject")
	var missing_text := descriptor.duplicate(true)
	missing_text["intro_line_keys"] = [{"style": "normal"}]
	_expect(_schema_rejects(missing_text), "schema RED: missing text_key must reject")
	var unknown_style := descriptor.duplicate(true)
	unknown_style["intro_line_keys"] = [{"text_key": "fixture", "style": "shout"}]
	_expect(_schema_rejects(unknown_style), "schema RED: unknown dialogue styles must reject")
	var invalid_pose := descriptor.duplicate(true)
	invalid_pose["intro_line_keys"] = [{"text_key": "fixture", "portrait_pose": ""}]
	_expect(_schema_rejects(invalid_pose), "schema RED: an empty explicit pose must reject")
	var invalid_speaker := descriptor.duplicate(true)
	invalid_speaker["intro_line_keys"] = [{"text_key": "fixture", "speaker_key": 7}]
	_expect(_schema_rejects(invalid_speaker), "schema RED: speaker_key must remain a string")


func _verify_mixed_runtime_lines_and_snapshot() -> void:
	var descriptor := _fixture_descriptor()
	var catalog := TowerScriptedEventCatalog.new({EVENT_ID: descriptor})
	var node := TowerAscentScriptedEventNode.new(catalog)
	var snapshot: Dictionary = node.begin_visit(
		EVENT_ID,
		NODE_ID,
		2105,
		null,
		null,
		{},
		{"kind": "none", "id": "", "name": "", "rng_seed": 2105}
	)
	var lines: Array = snapshot.get("intro_lines", [])
	_expect(lines.size() == 6, "all mixed intro lines must reach the runtime")
	if lines.size() != 6:
		return
	_expect(lines[0] is String, "legacy intro strings must remain strings at runtime")
	_expect(lines[1] is Dictionary, "structured intro lines must remain structured at runtime")
	_expect(
		str((lines[1] as Dictionary).get("speaker_name", "")) == str(snapshot.get("title", "")),
		"speaker_key must localize independently for its line"
	)
	_expect(
		str((lines[2] as Dictionary).get("speaker_name", "missing")) == "",
		"an explicit empty speaker_key must stay empty"
	)
	_expect(
		str((lines[3] as Dictionary).get("style", "")) == "monologue"
		and str((lines[3] as Dictionary).get("speaker_name", "missing")) == "",
		"monologue localization must force an empty speaker"
	)

	var presentation := TowerScriptedEventPresentationState.new()
	presentation.configure(true, snapshot)
	var initial := presentation.build_visual_model([], 0, VIEW_SIZE)
	_expect(
		str(initial.get("speaker", "")) == str(snapshot.get("speaker", ""))
		and str(initial.get("dialogue_style", "")) == "normal"
		and str(initial.get("portrait_pose", "")) == "closed_sleeve",
		"legacy lines must inherit the descriptor speaker, normal style, and base pose"
	)
	_advance_one_line(presentation, "legacy_to_speaker")
	var speaker_line := presentation.build_visual_model([], 0, VIEW_SIZE)
	_expect(
		str(speaker_line.get("speaker", "")) == str(snapshot.get("title", ""))
		and str(speaker_line.get("portrait_pose", "")) == "neutral",
		"a structured line must switch speaker and pose together"
	)
	_advance_one_line(presentation, "speaker_to_empty")
	var empty_line := presentation.build_visual_model([], 0, VIEW_SIZE)
	var empty_dialogue: Dictionary = empty_line.get("rpg_dialogue", {})
	_expect(
		str(empty_line.get("speaker", "missing")) == ""
		and not (empty_dialogue.get("nameplate_rect", Rect2()) as Rect2).has_area()
		and not (empty_dialogue.get("nameplate_chrome_rect", Rect2()) as Rect2).has_area(),
		"an empty speaker must remove both nameplate content and chrome"
	)
	_advance_one_line(presentation, "empty_to_monologue")
	presentation.advance_dialogue_typing(0.1)
	var monologue := presentation.build_visual_model([], 0, VIEW_SIZE)
	_expect(
		str(monologue.get("dialogue_style", "")) == "monologue"
		and str(monologue.get("speaker", "missing")) == ""
		and str(monologue.get("portrait_pose", "")) == "neutral",
		"monologue must hide the speaker while retaining the last explicit pose"
	)
	var exported := presentation.export_state()
	_expect(
		exported.size() == 5 and (exported.get("rpg_dialogue_state", {}) as Dictionary).size() == 4,
		"presentation and typewriter snapshot keys must stay at the SE baseline counts 5 and 4"
	)
	var restored := TowerScriptedEventPresentationState.new()
	restored.configure(true, snapshot)
	_expect(restored.restore_state(exported), "structured dialogue presentation state must restore")
	var restored_export := restored.export_state()
	var restored_model := restored.build_visual_model([], 0, VIEW_SIZE)
	_expect(
		restored_export.get("rpg_dialogue_state", {}) == exported.get("rpg_dialogue_state", {})
		and str(restored_model.get("speaker", "missing")) == str(monologue.get("speaker", ""))
		and str(restored_model.get("dialogue_style", "")) == str(monologue.get("dialogue_style", ""))
		and str(restored_model.get("portrait_pose", "")) == str(monologue.get("portrait_pose", "")),
		"snapshot restore must preserve line index, speaker, style, pose, and reveal progress"
	)
	_advance_one_line(restored, "monologue_to_carried_pose")
	var carried := restored.build_visual_model([], 0, VIEW_SIZE)
	_expect(
		str(carried.get("speaker", "")) == str(snapshot.get("speaker", ""))
		and str(carried.get("dialogue_style", "")) == "normal"
		and str(carried.get("portrait_pose", "")) == "neutral",
		"an omitted line pose must carry the last explicit pose"
	)
	_advance_one_line(restored, "carried_to_switched_pose")
	_expect(
		str(restored.build_visual_model([], 0, VIEW_SIZE).get("portrait_pose", "")) == "sleeve_raised",
		"the next explicit line pose must replace the carried pose"
	)
	restored.advance_dialogue_typing(10.0)
	restored.activate_dialogue()
	var decision_snapshot := restored.export_state()
	var decision_restored := TowerScriptedEventPresentationState.new()
	decision_restored.configure(true, snapshot)
	_expect(
		decision_restored.restore_state(decision_snapshot)
		and str(decision_restored.build_visual_model([], 0, VIEW_SIZE).get("portrait_pose", "")) == "sleeve_raised",
		"the last line pose must also persist through a decision snapshot"
	)
	decision_restored.begin_action_result({
		"accepted": true,
		"presentation_lines": [lines[0]],
		"presentation_effect": {"portrait_pose": "closed_sleeve"},
	}, snapshot)
	_expect(
		str(decision_restored.build_visual_model([], 0, VIEW_SIZE).get("portrait_pose", "")) == "closed_sleeve",
		"an explicit choice effect must override a line pose even when it repeats the descriptor base pose"
	)


func _verify_qna_line_descriptor() -> void:
	var descriptor := _fixture_descriptor()
	var catalog := TowerScriptedEventCatalog.new({EVENT_ID: descriptor})
	var node := TowerAscentScriptedEventNode.new(catalog)
	node.begin_visit(
		EVENT_ID,
		"qna-node",
		2106,
		null,
		null,
		{},
		{"kind": "none", "id": "", "name": "", "rng_seed": 2106}
	)
	var actions: Array[Dictionary] = node.build_actions("qna-node")
	_expect(not actions.is_empty(), "the fixture question must expose its existing actions")
	if actions.is_empty():
		return
	var payload: Dictionary = actions[0].get("payload", {})
	_expect(
		payload.get("reply_key", null) is Dictionary
		and payload.get("fail_key", null) is Dictionary,
		"Q&A structured line descriptors must survive the action payload"
	)
	var result: Dictionary = node.execute_action(
		str(actions[0].get("id", "")),
		"line-qna-resolution",
		"qna-node",
		null,
		{}
	)
	var result_lines: Array = result.get("presentation_lines", [])
	_expect(
		bool(result.get("accepted", false))
		and result_lines.size() == 1
		and result_lines[0] is Dictionary
		and str((result_lines[0] as Dictionary).get("portrait_pose", "")) == "closed_sleeve",
		"an accepted Q&A reply must localize to one structured runtime line"
	)


func _verify_legacy_activation_and_nameplate_contracts() -> void:
	var dialogue := TowerRpgDialogueState.new()
	dialogue.configure("기본 화자", ["첫 줄", "둘째 줄"], "neutral")
	_expect(
		dialogue.activate() == TowerRpgDialogueState.ACTIVATION_SKIPPED_TYPING
		and dialogue.activate() == TowerRpgDialogueState.ACTIVATION_ADVANCED_LINE,
		"legacy skip-then-advance activation strings must remain unchanged"
	)
	dialogue.reveal_current_line()
	_expect(
		dialogue.activate() == TowerRpgDialogueState.ACTIVATION_COMPLETED
		and TowerRpgDialogueState.CHARACTERS_PER_SECOND == 30.0,
		"legacy completion semantics and 30 cps must remain unchanged"
	)
	var long_name := "가나다라마바사아자차카타파하"
	dialogue.configure(long_name, ["이름표 폭 검증"])
	var layout := TowerRpgDialogueRenderer.build_nameplate_text_layout(
		dialogue.build_visual_model(VIEW_SIZE)
	)
	_expect(
		bool(layout.get("enabled", false))
		and bool(layout.get("fits", false))
		and int(layout.get("font_size", TowerRpgDialogueRenderer.NAMEPLATE_BASE_FONT_SIZE))
		< TowerRpgDialogueRenderer.NAMEPLATE_BASE_FONT_SIZE,
		"a long Korean speaker name must shrink and remain inside the measured content window"
	)


func _verify_reentry_and_palette_seals() -> void:
	var map_source := FileAccess.get_file_as_string(
		"res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd"
	)
	var fields_start := map_source.find("const REENTRY_PROGRESS_FIELDS")
	var fields_end := map_source.find("\n]", fields_start)
	var fields_block := map_source.substr(fields_start, fields_end - fields_start)
	_expect(
		fields_block.count("\t\"") == 32
		and fields_block.count("\t\"scripted_event_state\",") == 1
		and fields_block.count("\t\"scripted_event_history\",") == 1,
		"line metadata must not grow the 32 top-level reentry fields (31 + triumph_kindle_history) or two scripted fields"
	)
	var renderer_source := FileAccess.get_file_as_string(
		"res://scripts/tower_ascent/tower_event_presentation_renderer.gd"
	)
	_expect(
		renderer_source.count("const SCRIPTED_EVENT_MONOLOGUE_TEXT_COLOR :=") == 1
		and renderer_source.count("SCRIPTED_EVENT_MONOLOGUE_TEXT_COLOR") == 2
		and renderer_source.contains("str(dialogue_model.get(\"style\", \"normal\")) == \"monologue\""),
		"the event presenter must own and route exactly one named monologue gray palette entry"
	)


func _advance_one_line(presentation: Object, scope: String) -> void:
	_expect(
		str(presentation.activate_dialogue()) == TowerRpgDialogueState.ACTIVATION_SKIPPED_TYPING,
		"%s must reveal before advancing" % scope
	)
	_expect(
		str(presentation.activate_dialogue()) == TowerRpgDialogueState.ACTIVATION_ADVANCED_LINE,
		"%s must advance exactly one line" % scope
	)


func _schema_rejects(descriptor: Dictionary) -> bool:
	return not bool(TowerScriptedEventCatalog.validate_descriptor(descriptor).get("accepted", true))


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)

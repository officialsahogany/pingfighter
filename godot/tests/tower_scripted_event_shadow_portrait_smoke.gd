extends SceneTree

const EventFixture := preload("res://tests/support/tower_scripted_event_test_fixture.gd")

const Catalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")
const EventNode := preload("res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd")
const Modal := preload("res://scripts/tower_ascent/tower_ascent_node_modal_state.gd")
const Renderer := preload("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const FIXTURE_ID := "shadow_portrait_test_only"
const NODE_ID := "shadow-portrait-test-node"
const VIEW_SIZE := Vector2(760.0, 750.0)

var _failures: Array[String] = []
var _checks := 0


func _initialize() -> void:
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	_verify_runtime_and_reentry()
	_verify_schema()
	_verify_shared_dispatch()
	LanguageSettings.set_test_locale_override("")
	if not _failures.is_empty():
		for failure in _failures:
			push_error(failure)
		quit(1)
		return
	print("tower_shadow_portrait_seal: line_entry=1 carry=1 reveal=1 reverse_normal=1 sleeve_raised=1 combinations=4 snapshot_roundtrips=7 schema_red=5 save_keys_unchanged=1")
	print("tower_scripted_event_shadow_portrait_checks: %d" % _checks)
	print("tower_scripted_event_shadow_portrait_smoke: ok")
	quit(0)


func _descriptor() -> Dictionary:
	var descriptor := EventFixture.descriptor()
	var keys: Array = descriptor["intro_line_keys"]
	descriptor["id"] = FIXTURE_ID
	descriptor["background_kind"] = FIXTURE_ID
	descriptor["intro_line_keys"] = [
		{"text_key": keys[0], "portrait_pose": "shadow"},
		{"text_key": keys[1], "speaker_key": ""},
		{"text_key": keys[2], "portrait_pose": "closed_sleeve"},
		{"text_key": keys[3], "speaker_key": ""},
		{"text_key": keys[4], "portrait_pose": "sleeve_raised"},
		{"text_key": keys[5], "portrait_pose": "shadow", "style": "monologue"},
	]
	return descriptor


func _snapshot(descriptor: Dictionary) -> Dictionary:
	var catalog := Catalog.new({str(descriptor["id"]): descriptor})
	var node := EventNode.new(catalog)
	return node.begin_visit(str(descriptor["id"]), NODE_ID, 2105, null, null, {}, {
		"kind": "none", "id": "", "name": "", "rng_seed": 2105,
	})


func _open(snapshot: Dictionary) -> Object:
	var modal := Modal.new()
	modal.open(NODE_ID, "scripted_event", {}, [])
	modal.configure_scripted_event_presentation(snapshot)
	return modal


func _presentation(modal: Object) -> Dictionary:
	return modal.build_view_model(VIEW_SIZE).get("scripted_event_presentation", {})


func _verify_runtime_and_reentry() -> void:
	var snapshot := _snapshot(_descriptor())
	_expect(not snapshot.is_empty(), "injected descriptor must traverse the production event node")
	if snapshot.is_empty():
		return
	var modal := _open(snapshot)
	var poses := ["shadow", "shadow", "closed_sleeve", "closed_sleeve", "sleeve_raised", "shadow"]
	var plates := [true, false, true, false, true, false]
	for index in range(poses.size()):
		var model := _presentation(modal)
		var dialogue: Dictionary = model.get("rpg_dialogue", {})
		_expect(str(model.get("portrait_pose", "")) == poses[index], "line %d must apply or carry its pose immediately" % index)
		_expect(int(dialogue.get("line_index", -1)) == index and int(dialogue.get("visible_character_count", -1)) == 0, "pose changes must coincide with an unrevealed line boundary")
		var named := not str(model.get("speaker", "")).is_empty()
		var chrome: Rect2 = dialogue.get("nameplate_chrome_rect", Rect2())
		_expect(named == plates[index] and chrome.has_area() == plates[index], "portrait mode must not determine nameplate visibility")
		if index < 4:
			print("tower_shadow_nameplate: shadow=%d nameplate=%d line=%d" % [int(poses[index] == "shadow"), int(named), index])
		modal.advance_scripted_event_typing(0.1)
		var saved: Dictionary = modal.export_scripted_event_presentation_state()
		_verify_save_keys(saved)
		var restored := _open(snapshot)
		_expect(restored.restore_scripted_event_presentation_state(saved), "mid-line snapshot must restore")
		_expect(restored.export_scripted_event_presentation_state() == saved and _presentation(restored) == _presentation(modal), "restored line, typing, portrait and nameplate must be identical")
		modal = restored
		modal.advance_scripted_event_typing(10.0)
		var expected := "advanced_line" if index < poses.size() - 1 else "completed"
		_expect(modal.advance_scripted_event_dialogue() == expected, "production modal must advance exactly one line")
	var decision: Dictionary = modal.export_scripted_event_presentation_state()
	var restored_decision := _open(snapshot)
	_expect(restored_decision.restore_scripted_event_presentation_state(decision) and str(_presentation(restored_decision).get("portrait_pose", "")) == "shadow", "last shadow must persist through decision save/restore")
	var legacy := _open(_snapshot(EventFixture.descriptor()))
	_expect(str(_presentation(legacy).get("portrait_pose", "")) == "closed_sleeve", "reverse: removing shadow directives must retain the original portrait")
	print("tower_shadow_save_keys: reentry=32 presentation=5 typewriter=4 normalized_line=4 unchanged=1")
	print("tower_shadow_reverse: shadow_directives=0 portrait_pose=closed_sleeve")


func _verify_save_keys(saved: Dictionary) -> void:
	var source := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd")
	var start := source.find("const REENTRY_PROGRESS_FIELDS")
	var finish := source.find("\n]", start)
	# SE-C 31 → 32: 개선점화(TK-1, 5974c695d) 가 triumph_kindle_history 재진입 필드를 추가했다(스냅샷 키 57→58).
	_expect(source.substr(start, finish - start).count("\t\"") == 32, "reentry key count must remain SE-C 32 (31 + triumph_kindle_history)")
	_expect(saved.size() == 5 and (saved.get("rpg_dialogue_state", {}) as Dictionary).size() == 4, "presentation/typewriter save keys must remain SE-C 5/4")
	for line: Dictionary in saved.get("dialogue_lines", []):
		_expect(line.size() == 4, "normalized saved line keys must also remain SE-C 4")


func _verify_schema() -> void:
	for pose in ["neutral", "closed_sleeve", "sleeve_raised", "shadow"]:
		var supported := _descriptor()
		supported["intro_line_keys"][0]["portrait_pose"] = pose
		_expect(bool(Catalog.validate_descriptor(supported).get("accepted", false)), "supported portrait pose must validate: %s" % pose)
	for invalid: Variant in ["unknown_shadow_mode", "", 7]:
		var descriptor := _descriptor()
		descriptor["intro_line_keys"][0]["portrait_pose"] = invalid
		_expect(not bool(Catalog.validate_descriptor(descriptor).get("accepted", true)), "unknown, empty or non-string line pose must reject")
	var base_invalid := _descriptor()
	base_invalid["presentation"]["portrait_pose"] = "unknown_shadow_mode"
	_expect(not bool(Catalog.validate_descriptor(base_invalid).get("accepted", true)), "unknown descriptor base pose must reject")
	var effect_invalid := _descriptor()
	effect_invalid["phases"][0]["options"][0]["effect"] = {"presentation": {"portrait_pose": "unknown_shadow_mode"}}
	_expect(not bool(Catalog.validate_descriptor(effect_invalid).get("accepted", true)), "unknown effect pose must reject")


func _verify_shared_dispatch() -> void:
	var renderer := Renderer.new(false)
	renderer.set("_scripted_event_catalog", Catalog.new({FIXTURE_ID: _descriptor()}))
	_expect(bool(renderer.build_node_modal_backdrop_model(FIXTURE_ID, Rect2(Vector2.ZERO, VIEW_SIZE)).get("scripted_event", false)), "injected shadow descriptor must use the shared production renderer dispatch")
	var flow := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_flow_state.gd")
	var draw := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")
	var progress := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd")
	var catalog := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")
	var pool := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_question_node_pool.gd")
	var allowlist := flow.count("\t\t\"scripted_event\",")
	var dispatch := draw.count("model.get(\n\t\t\"scripted_event_presentation\"")
	var fields := progress.count("\t\"scripted_event_state\",")
	var dummy := (flow + draw + progress + catalog + pool).count(FIXTURE_ID)
	_expect(allowlist == 1 and dispatch == 1 and fields == 1 and dummy == 0, "SE1 shared dispatch and production source must not acquire fixture-specific entries")
	print("tower_shadow_se1: modal_allowlist_entries=%d renderer_dispatch_entries=%d reentry_state_fields=%d dummy_source_mentions=%d" % [allowlist, dispatch, fields, dummy])


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)

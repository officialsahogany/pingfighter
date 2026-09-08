extends SceneTree

const LS := preload("res://scripts/core/language_settings.gd")
const MAP := preload("res://scripts/tower_ascent/tower_ascent_map_overlay_localization.gd")
const NODE := preload("res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd")
const SETTLEMENT := preload("res://scripts/tower_ascent/tower_ascent_settlement_localization.gd")
const NODE_STATE := preload("res://scripts/tower_ascent/tower_ascent_node_modal_state.gd")
const SETTLEMENT_STATE := preload("res://scripts/tower_ascent/tower_ascent_settlement_state.gd")
const FLAGS := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const EMBER := preload("res://scripts/tower_ascent/ember_localization.gd")

var _failures: Array[String] = []
var _checked := 0


func _init() -> void:
	for catalog: Script in [MAP, NODE, SETTLEMENT]:
		_verify_catalog(catalog)
	_verify_consumers()
	_verify_removed_translation_red()
	_verify_campfire_rule_variants()
	LS.set_test_locale_override("")
	if not _failures.is_empty():
		for failure in _failures:
			push_error(failure)
		quit(1)
		return
	print("tower_ascent_localization_complete_smoke: ok outputs=%d locales=7 removed_translation_red=detected" % _checked)
	quit(0)


func _verify_catalog(catalog: Script) -> void:
	var tables: Dictionary = catalog.get_script_constant_map()["TEXT_BY_LOCALE"]
	var original: Dictionary = tables[LS.LANGUAGE_KOREAN]
	for locale: String in LS.SUPPORTED_LANGUAGES:
		LS.set_test_locale_override(locale)
		var localized: Dictionary = tables.get(locale, {})
		_expect(localized.size() == original.size(), "%s: %s key count" % [catalog.resource_path, locale])
		for key: String in original:
			var context := "%s %s" % [locale, key]
			_expect(localized.has(key), context + " missing direct translation")
			var raw := str(localized.get(key, ""))
			_expect(not raw.strip_edges().is_empty(), context + " empty translation")
			_expect(_fields(raw) == _fields(str(original[key])), context + " placeholder mismatch")
			var output: String = catalog.call("text", key)
			var expected := raw
			if catalog == NODE and key == NODE.KEY_CAMPFIRE_REST_OPTION and FLAGS.is_ember_rules_enabled():
				expected = "[%s]" % EMBER.text(1)
			_expect(output == expected, context + " runtime output differs from locale table or active rules")
			_expect(locale == LS.LANGUAGE_KOREAN or not _has_hangul(output), context + " Korean leakage")
			if catalog != MAP:
				var substitutions: Dictionary = {}
				for field: String in _fields(raw):
					substitutions[field] = "sentinel_" + field
				var formatted: String = catalog.call("text", key, substitutions)
				_expect(_fields(formatted).is_empty(), context + " unresolved placeholders")
				for value: String in substitutions.values():
					_expect(formatted.contains(value), context + " lost substitution: " + value)
			_checked += 1


func _verify_consumers() -> void:
	for locale: String in LS.SUPPORTED_LANGUAGES:
		LS.set_test_locale_override(locale)
		for kind: String in ["shop", "training", "fallen_monk", "guardian_spring", "rest", "taiji_elder"]:
			var state := NODE_STATE.new()
			state.open("localization-fixture", kind, {"gold": 91, "muhon": 12, "chance_gems": 2}, [])
			var model: Dictionary = state.build_view_model()
			_expect(str(model.get("title", "")) == NODE.node_title(kind), locale + " node title consumer")
			_expect(str(model.get("gold_text", "")).contains("91"), locale + " gold amount preserved")
			var actions: Array = model.get("actions", [])
			if kind != "taiji_elder":
				_expect(not actions.is_empty(), locale + " " + kind + " end action exists")
				var end_key: String = NODE.KEY_SHOP_EXIT if kind == "shop" else NODE.KEY_SPRING_EXIT if kind == "guardian_spring" else NODE.KEY_END_WORK
				if not actions.is_empty():
					_expect(str(actions.back().get("label", "")) == NODE.text(end_key), locale + " " + kind + " end action consumer")
			_expect(MAP.node_kind_label(kind) != kind, locale + " map kind consumer")
		_expect(MAP.realm_label("immortal_realm") == MAP.text(MAP.KEY_REALM_IMMORTAL), locale + " realm consumer")
		_expect(MAP.node_state_label(true, false, false, false) == MAP.text(MAP.KEY_STATE_CURRENT), locale + " state consumer")
		var lost := SETTLEMENT_STATE.build_lost_build_summary(
			{"muhon": 17, "gold": 231},
			{"mugong": ["fixture"], "chosik": ["fixture"], "active_items": ["fixture"], "mythic": {"fixture": 1}},
			{"active_guardian": {"pet_id": "fixture"}}
		)
		var income := SETTLEMENT_STATE.build_persistent_income(
			{"highest_floor": 12, "clear_count": 3, "undefeated_true_ending_medal": true},
			[{"display_name": "Guardian Sentinel"}]
		)
		var settlement := SETTLEMENT_STATE.new()
		settlement.open(SETTLEMENT_STATE.RESULT_TRUE_ENDING, "localization-fixture", 12, lost, income)
		var settlement_model := settlement.build_view_model()
		_expect(lost.rows.size() == 6 and income.rows.size() == 4, locale + " settlement nonempty branches")
		_expect(str(settlement_model.floor_text).contains("12"), locale + " settlement floor preserved")
		_expect(str(income.rows[0]).contains("Guardian Sentinel"), locale + " discovery name preserved")
		if locale != LS.LANGUAGE_KOREAN:
			_expect(not _has_hangul(JSON.stringify(settlement_model)), locale + " settlement dynamic copy leakage")


func _verify_removed_translation_red() -> void:
	# Compile a private copy of the production script with exactly one entry removed.
	# The checked-out source and shared script constants remain untouched.
	var production_script: Script = MAP
	var source := FileAccess.get_file_as_string(production_script.resource_path)
	var removed := source.replace('\t\tKEY_TITLE: "Map",\n', "")
	_expect(removed != source, "RED fixture must remove the actual English title")
	var fixture := GDScript.new()
	fixture.source_code = removed
	_expect(fixture.reload() == OK, "RED fixture must compile")
	LS.set_test_locale_override(LS.LANGUAGE_ENGLISH)
	var output: String = fixture.call("text", MAP.KEY_TITLE)
	_expect(_has_hangul(output), "RED must expose production Korean fallback")
	_expect(fixture.call("get_missing_translation_locales").has(LS.LANGUAGE_ENGLISH), "RED must detect missing locale coverage")
	_expect(not _has_hangul(MAP.text(MAP.KEY_TITLE)), "RED must leave production translation intact")
	_expect(_fields("{amount} {name}") != _fields("{amount}"), "placeholder checker must reject a dropped name")


func _fields(value: String) -> Array[String]:
	var pattern := RegEx.new()
	pattern.compile("\\{([A-Za-z_][A-Za-z_0-9]*)\\}")
	var result: Array[String] = []
	for found: RegExMatch in pattern.search_all(value):
		result.append(found.get_string(1))
	result.sort()
	return result


func _verify_campfire_rule_variants() -> void:
	var had_override := OS.has_environment("TOWER_ASCENT_EMBER_RULES")
	var previous := OS.get_environment("TOWER_ASCENT_EMBER_RULES")
	for locale: String in LS.SUPPORTED_LANGUAGES:
		LS.set_test_locale_override(locale)
		OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
		var legacy := NODE.text(NODE.KEY_CAMPFIRE_REST_OPTION)
		_expect(legacy == NODE.TEXT_BY_LOCALE[locale][NODE.KEY_CAMPFIRE_REST_OPTION], locale + " legacy campfire translation")
		OS.set_environment("TOWER_ASCENT_EMBER_RULES", "1")
		var current := NODE.text(NODE.KEY_CAMPFIRE_REST_OPTION)
		_expect(current == "[%s]" % EMBER.text(1) and current != legacy, locale + " ember campfire translation")
		_expect(locale == LS.LANGUAGE_KOREAN or not _has_hangul(current), locale + " ember campfire leakage")
	if had_override:
		OS.set_environment("TOWER_ASCENT_EMBER_RULES", previous)
	else:
		OS.unset_environment("TOWER_ASCENT_EMBER_RULES")


func _has_hangul(value: String) -> bool:
	for index in value.length():
		var code := value.unicode_at(index)
		if (code >= 0xAC00 and code <= 0xD7A3) or (code >= 0x3131 and code <= 0x318E):
			return true
	return false


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

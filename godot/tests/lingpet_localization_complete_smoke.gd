extends SceneTree

const LS := preload("res://scripts/core/language_settings.gd")
const LOCALIZATION := preload("res://scripts/lingpet/lingpet_localization.gd")
const CATALOG := preload("res://scripts/lingpet/lingpet_catalog.gd")
const CARDS := preload("res://scripts/hud/character_info_overlay_lingpet_card_specs.gd")
const FIXTURE := preload("res://tests/lingpet_localization_fixture.gd")
const TEXT_UTILS := preload("res://scripts/hud/character_info_overlay_text_utils.gd")

var _failures: Array[String] = []
var _outputs := 0
var _cards := 0


func _init() -> void:
	_verify_catalog_and_cards()
	_verify_fallback_cards()
	_verify_removed_translation_red()
	_verify_cjk_breaks()
	LS.set_test_locale_override("")
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("lingpet_localization_complete_smoke: ok outputs=%d cards=%d locales=7 removed_translation_red=detected" % [_outputs, _cards])
	quit(0)


func _verify_catalog_and_cards() -> void:
	var active_ids: Dictionary = {}
	var passive_ids: Dictionary = {}
	for locale: String in LS.SUPPORTED_LANGUAGES:
		LS.set_test_locale_override(locale)
		for pet_id: String in CATALOG.get_pet_ids():
			var raw_name := CATALOG.get_display_name(pet_id)
			var raw_body := CATALOG.get_effect_text(pet_id)
			_verify_translation(raw_name, LS.translate_text(raw_name), locale, pet_id + " name")
			_verify_translation(raw_body, LS.translate_text(raw_body), locale, pet_id + " introduction")
			_expect(CARDS.get_display_name(pet_id) == LS.translate_text(raw_name), locale + " card name facade " + pet_id)
			var default_panel := FIXTURE.build_panel(pet_id)
			_verify_visible(default_panel, locale, pet_id + " panel")
			_expect(str(default_panel["title"]).contains(LS.translate_text(raw_name)), locale + " translated name before star suffix " + pet_id)
			for skill: Dictionary in CATALOG.get_active_skill_pool(pet_id):
				var skill_id := str(skill.get("id", ""))
				if not active_ids.has(locale + skill_id):
					_verify_translation(str(skill["name"]), LS.translate_text(str(skill["name"])), locale, skill_id + " name")
					_verify_translation(str(skill["description"]), LS.translate_text(str(skill["description"])), locale, skill_id + " description")
					active_ids[locale + skill_id] = true
				_verify_panel_cards(FIXTURE.build_panel(pet_id, skill_id), locale, skill_id)
				_verify_visible(CARDS.unlock_candidate_spec(pet_id, "active", skill_id, Color.GREEN, Color.CYAN), locale, skill_id + " unlock")
			for skill: Dictionary in CATALOG.get_passive_skill_pool(pet_id):
				var skill_id := str(skill.get("id", ""))
				if not passive_ids.has(locale + skill_id):
					_verify_translation(str(skill["name"]), LS.translate_text(str(skill["name"])), locale, skill_id + " name")
					_verify_translation(str(skill["description"]), LS.translate_text(str(skill["description"])), locale, skill_id + " description")
					passive_ids[locale + skill_id] = true
				_verify_panel_cards(FIXTURE.build_panel(pet_id, "", skill_id, 5), locale, skill_id)
				_verify_visible(CARDS.unlock_candidate_spec(pet_id, "second_passive", skill_id, Color.GREEN, Color.CYAN), locale, skill_id + " unlock")
	_expect(CATALOG.get_pet_ids().size() == 15, "pet inventory changed; review localization coverage")
	_expect(active_ids.size() == 26 * 7 and passive_ids.size() == 6 * 7, "skill inventory changed; review localization coverage")
	# Locale changes must not alter the authoritative Korean catalog or skill IDs.
	LS.set_test_locale_override("ru")
	_expect(CATALOG.get_display_name("baekrin") == "백린", "raw catalog names must remain stable across locales")
	LS.set_test_locale_override("ko")
	_expect(str(FIXTURE.build_panel("baekrin")["title"]).contains("백린"), "switching back restores Korean presentation")


func _verify_panel_cards(panel: Dictionary, locale: String, context: String) -> void:
	var original := panel.duplicate(true)
	var cards := CARDS.get_skill_specs(panel, Color.GREEN)
	_expect(panel == original, context + " card projection mutated source snapshot")
	_expect(cards.size() >= 2, context + " missing projected cards")
	for card: Dictionary in cards:
		_verify_visible(card, locale, context + " card " + str(card["id"]))
		var active := str(card.get("badge", "")) == "A"
		var source := CATALOG.get_active_skill_entry(str(card["id"])) if active else CATALOG.get_passive_skill_entry(str(card["id"]))
		_expect(str(card["body"]) == LS.translate_text(str(source.get("description", ""))), context + " description changed during card projection")
		_expect(str(card["title"]) == LS.translate_text(str(source.get("name", ""))), context + " title changed during card projection")
		_cards += 1


func _verify_fallback_cards() -> void:
	for locale: String in LS.SUPPORTED_LANGUAGES:
		LS.set_test_locale_override(locale)
		var fallback := {
			"companion_skill_id": "unlisted_active", "companion_skill_id_1": "unlisted_active_2",
			"companion_passive_skill_id": "unlisted_passive", "companion_passive_skill_id_1": "unlisted_passive_2",
			"companion_skill_level": 5, "companion_skill_level_1": 5,
			"companion_skill_cooldown_duration": 12.5, "companion_skill_cooldown_duration_1": 2.5,
			"gauge_gain_bonus_pct": 12.5, "companion_player_speed_bonus_pct": 8.0,
			"companion_starpoint_tracking_chance_pct": 6.0, "companion_ring_dash_chance_pct": 4.0,
		}
		var cards := CARDS.get_skill_specs(fallback, Color.GREEN)
		_expect(cards.size() == 4, locale + " fallback slots")
		for card: Dictionary in cards:
			_verify_visible(card, locale, "fallback")
		_expect(str(cards[0]["subtitle"]).contains("12.5") and str(cards[1]["subtitle"]).contains("2.5"), locale + " cooldown numeric values")
		for value: String in ["12.5", "8", "6", "4"]:
			_expect(str(cards[2]["subtitle"]).contains(value), locale + " passive bonus numeric value " + value)
		for card: Dictionary in CARDS.get_skill_specs({"pet_id": "maribo", "gauge_gain_bonus_pct": 12.5}, Color.GREEN):
			_verify_visible(card, locale, "legacy passive fallback")
		_expect(LS.translate_text("미등록_현지화_SENTINEL") == "미등록_현지화_SENTINEL", locale + " unknown text must not be silently lost")


func _verify_removed_translation_red() -> void:
	LS.set_test_locale_override("en")
	var source_script: Script = CARDS
	var source := FileAccess.get_file_as_string(source_script.resource_path)
	var translated := 'spec["body"] = LanguageSettings.translate_text(str(spec.get("body", "")))'
	_expect(source.contains(translated), "RED projection seam missing")
	var unlocalized := GDScript.new()
	unlocalized.source_code = source.replace(translated, 'spec["body"] = str(spec.get("body", ""))')
	_expect(unlocalized.reload() == OK, "RED production copy failed to compile")
	var panel := FIXTURE.build_panel("onimaru")
	var red_cards: Array = unlocalized.call("get_skill_specs", panel, Color.GREEN)
	_expect(_has_hangul(str(red_cards[0]["body"])), "removing body localization was not detected")
	_expect(not _has_hangul(str(CARDS.get_skill_specs(panel, Color.GREEN)[0]["body"])), "RED must not mutate production")
	var data_script: Script = LOCALIZATION
	var data_source := FileAccess.get_file_as_string(data_script.resource_path)
	var missing := GDScript.new()
	missing.source_code = data_source.replace('["Baekrin",', '["",')
	_expect(missing.reload() == OK, "RED missing-entry copy failed to compile")
	_expect(str(missing.call("translate_text", "백린", "en")).is_empty(), "missing name entry not detected")
	_expect(LS.translate_text("백린") == "Baekrin", "missing-entry RED must leave live language owner intact")


func _verify_translation(source: String, output: String, locale: String, context: String) -> void:
	_expect(not output.strip_edges().is_empty(), locale + " " + context + " empty")
	_expect(locale == "ko" or not _has_hangul(output), locale + " " + context + " untranslated Korean")
	_expect(locale == "ko" or output != source, locale + " " + context + " unchanged source")
	var numbers := RegEx.new()
	numbers.compile("[0-9]+(?:[.,][0-9]+)?")
	var target_values: Array[float] = []
	for found: RegExMatch in numbers.search_all(output):
		target_values.append(float(found.get_string().replace(",", ".")))
	for found: RegExMatch in numbers.search_all(source):
		var value := float(found.get_string())
		var spelled_out := false
		if context == "baekrin_saddle description" and is_equal_approx(value, 2.0):
			var twice_by_locale := {"en": "twice as fast", "zh": "加倍", "es": "el doble de rápido", "pt-BR": "duas vezes mais rápido", "ru": "вдвое быстрее"}
			spelled_out = twice_by_locale.has(locale) and output.contains(str(twice_by_locale[locale]))
		if context == "koyora_puppet_control description" and locale == "en" and is_equal_approx(value, 1.0):
			spelled_out = output.contains("one retry")
		_expect(target_values.has(value) or spelled_out, locale + " " + context + " lost numeric value " + found.get_string())
	_outputs += 1


func _verify_cjk_breaks() -> void:
	var font := ThemeDB.fallback_font
	var measure := func(test_font: Font, value: String, size: int) -> Vector2:
		return test_font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	var examples := ["首领留在原地，则会眩晕。离开后（约两秒）效果结束。", "球を防ぎます。ボスが残っていれば「気絶」させます。"]
	var widths := [50.0, 84.0, 120.0, 180.0]
	for example: String in examples:
		for width: float in widths:
			var lines := TEXT_UTILS.split_unbroken_text_to_width(font, example, 14, width, measure)
			_expect("".join(lines) == example, "CJK wrapping must preserve every source character")
			for line: String in lines:
				_expect(not TEXT_UTILS.CJK_LINE_START_PROHIBITED.contains(line.left(1)), "CJK closing punctuation starts a line")
				_expect(not TEXT_UTILS.CJK_LINE_END_PROHIBITED.contains(line.right(1)), "CJK opening bracket ends a line")
				_expect(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x <= width, "CJK corrected line exceeds width")
	var text_script: Script = TEXT_UTILS
	var original := FileAccess.get_file_as_string(text_script.resource_path)
	var red := GDScript.new()
	red.source_code = original.replace("_unbroken_break_index(candidate, chunk.length())", "chunk.length()")
	_expect(red.reload() == OK, "CJK RED compile")
	var triggered := false
	for width in range(40, 160):
		var lines: Array = red.call("split_unbroken_text_to_width", font, str(examples[0]), 14, float(width), measure)
		for line: String in lines:
			triggered = triggered or TEXT_UTILS.CJK_LINE_START_PROHIBITED.contains(line.left(1))
	_expect(triggered, "CJK reverse must reproduce forbidden punctuation at line start")


func _verify_visible(value: Dictionary, locale: String, context: String) -> void:
	for key: String in ["title", "subtitle", "body"]:
		var output := str(value.get(key, ""))
		_expect(not output.strip_edges().is_empty(), locale + " " + context + " empty " + key)
		_expect(locale == "ko" or not _has_hangul(output), locale + " " + context + " Korean in " + key)


func _has_hangul(value: String) -> bool:
	for index in value.length():
		var code := value.unicode_at(index)
		if code >= 0xAC00 and code <= 0xD7A3:
			return true
	return false


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

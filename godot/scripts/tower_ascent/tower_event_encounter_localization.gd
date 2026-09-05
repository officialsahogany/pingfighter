extends RefCounted

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const KEY_ENCOUNTER_SANJEOK := "tower_ascent.encounter.sanjeok.name"
const TEXT_BY_LOCALE := {
	"ko": {KEY_ENCOUNTER_SANJEOK: "산적"},
	"en": {KEY_ENCOUNTER_SANJEOK: "Bandit"},
	"zh": {KEY_ENCOUNTER_SANJEOK: "山贼"},
	"ja": {KEY_ENCOUNTER_SANJEOK: "山賊"},
	"es": {KEY_ENCOUNTER_SANJEOK: "Bandido"},
	"pt-BR": {KEY_ENCOUNTER_SANJEOK: "Bandido"},
	"ru": {KEY_ENCOUNTER_SANJEOK: "Разбойник"},
}


static func text(key: String) -> String:
	var locale_text: Dictionary = TEXT_BY_LOCALE.get(LanguageSettings.get_language(), {})
	return str(locale_text.get(key, TEXT_BY_LOCALE["ko"].get(key, key)))


static func get_registered_keys() -> Array[String]:
	var keys: Array[String] = []
	for key: String in TEXT_BY_LOCALE["ko"]:
		keys.append(key)
	keys.sort()
	return keys


static func get_missing_translation_locales() -> Array[String]:
	var missing: Array[String] = []
	for locale in LanguageSettings.SUPPORTED_LANGUAGES:
		var translations: Dictionary = TEXT_BY_LOCALE.get(locale, {})
		for key in get_registered_keys():
			if str(translations.get(key, "")).strip_edges().is_empty():
				missing.append(locale)
				break
	return missing

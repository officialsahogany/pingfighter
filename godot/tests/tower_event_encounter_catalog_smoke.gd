extends SceneTree
# expect-zero-object-leaks

const Catalog := preload("res://scripts/tower_ascent/tower_event_encounter_catalog.gd")
const Localization := preload("res://scripts/tower_ascent/tower_event_encounter_localization.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const Header := preload("res://scripts/hud/scoreboard_overlay_header_renderer.gd")

var _failures: Array[String] = []


func _initialize() -> void:
	_expect(Catalog.validate_registry().accepted, "registered schema must pass")
	var entry: Dictionary = Catalog.ENCOUNTERS.sanjeok.duplicate(true)
	for key in Catalog.REQUIRED_KEYS:
		var missing := entry.duplicate(true)
		missing.erase(key)
		_expect(not Catalog.validate_entry(missing).accepted, "missing key must reject: %s" % key)
	for unknown in ["portrait", "background", "extra"]:
		var invalid := entry.duplicate(true)
		invalid[unknown] = "forbidden"
		_expect(not Catalog.validate_entry(invalid).accepted, "unknown key must reject: %s" % unknown)
	for variant in ["sanjeok", "unregistered_variant", "molewang"]:
		var invalid := entry.duplicate(true)
		invalid.variant = variant
		_expect(not Catalog.validate_entry(invalid).accepted, "unported stage/variant must reject")
	for id in ["", "   "]:
		var invalid := entry.duplicate(true)
		invalid.encounter_id = id
		_expect(not Catalog.validate_entry(invalid).accepted, "blank identity must reject")
	_expect(not Catalog.validate_registry({"other": entry}).accepted, "registry identity mismatch must reject")
	_expect(not Catalog.validate_registry({"sanjeok": 1}).accepted, "non-dictionary must reject")
	var bad_type := entry.duplicate(true)
	for invalid_ember: Variant in [null, "3", 3.0, true, 0, -1]:
		var invalid := entry.duplicate(true)
		invalid.boss_ember = invalid_ember
		_expect(not Catalog.validate_entry(invalid).accepted, "invalid boss ember must reject: %s" % str(invalid_ember))
	_expect(Catalog.resolve("sanjeok").get("boss_ember") == 3, "sanjeok boss ember is explicitly three")
	bad_type.stage = "1"
	_expect(not Catalog.validate_entry(bad_type).accepted, "stage type must reject")
	for id in ["", "missing", " sanjeok", "SANJEOK"]:
		_expect(Catalog.resolve(id).is_empty(), "unknown exact identity must not fall back: %s" % id)
	var names := ["산적", "Bandit", "山贼", "山賊", "Bandido", "Bandido", "Разбойник"]
	var locales := ["ko", "en", "zh", "ja", "es", "pt-BR", "ru"]
	var header := Header.new()
	for index in range(locales.size()):
		Language.set_test_locale_override(locales[index])
		var resolved := Catalog.resolve("sanjeok")
		_expect(resolved.get("encounter_id") == "sanjeok" and resolved.get("stage") == 1 and resolved.get("variant") == "podo", "exact encounter identity and runtime reference")
		_expect(resolved.get("display_name") == names[index], "locale name: %s" % locales[index])
		_expect(header.resolve_boss_name({"boss_display_name": resolved.get("display_name", "")}) == names[index], "header must not translate the localized name twice: %s" % locales[index])
		resolved["variant"] = "mutated"
		_expect(Catalog.resolve("sanjeok").get("variant") == "podo", "returned entries must be independent")
	_expect(Localization.get_missing_translation_locales().is_empty(), "all Korean-registered keys need seven locales")
	Language.set_test_locale_override("")
	if _failures.is_empty():
		print("tower_event_encounter_catalog_seal: exact_id=1 unknown_empty=1 missing_keys=5 boss_ember_invalid=6 unknown_keys=3 unported_rejected=3 blank_id=2 boot_schema=1 locales=7 header_idempotent=7")
		print("tower_event_encounter_catalog_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

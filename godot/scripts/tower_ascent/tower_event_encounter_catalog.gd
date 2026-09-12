extends RefCounted

const StageBossVariantCatalog := preload("res://scripts/stages/common/stage_boss_variant_catalog.gd")
const Localization := preload("res://scripts/tower_ascent/tower_event_encounter_localization.gd")

const REQUIRED_KEYS: Array[String] = ["encounter_id", "display_name_key", "stage", "variant", "boss_ember"]
const OPTIONAL_KEYS: Array[String] = ["boss_ember_max"]

# Pure encounter entries. Event descriptors, roster slots and runtime owners
# do not grow with this dictionary. Display identity is separate from reuse.
const ENCOUNTERS := {
	"sanjeok": {
		"encounter_id": "sanjeok",
		"display_name_key": Localization.KEY_ENCOUNTER_SANJEOK,
		"stage": 1,
		"variant": "podo",
		"boss_ember": 3,
	},
	"monkey_forest": {
		"encounter_id": "monkey_forest",
		"display_name_key": Localization.KEY_ENCOUNTER_MONKEY_FOREST,
		"stage": 2,
		"variant": "cheongringwi",
		"boss_ember": 3,
		"boss_ember_max": 4,
	},
}

static var _registry_valid := false


static func _static_init() -> void:
	var report := validate_registry()
	_registry_valid = bool(report.accepted)
	if not _registry_valid:
		push_error("TowerEventEncounterCatalog: invalid registry: %s" % str(report.errors))


static func resolve(encounter_id: String) -> Dictionary:
	if not _registry_valid or not ENCOUNTERS.has(encounter_id):
		return {}
	var encounter: Dictionary = ENCOUNTERS[encounter_id].duplicate(true)
	encounter["encounter_id"] = encounter_id
	# As with other Tower display names, resolve the locale before building
	# a view context. The header's translate_text leaves this text unchanged.
	encounter["display_name"] = Localization.text(str(encounter.display_name_key))
	return encounter


static func validate_registry(entries: Dictionary = ENCOUNTERS) -> Dictionary:
	var errors: Array[String] = []
	for locale in Localization.get_missing_translation_locales():
		errors.append("missing_translation:%s" % locale)
	for id: Variant in entries:
		var value: Variant = entries[id]
		if not value is Dictionary:
			errors.append("%s:entry_not_dictionary" % str(id))
			continue
		var report := validate_entry(value)
		for error: String in report.errors:
			errors.append("%s:%s" % [str(id), error])
		if not id is String or value.get("encounter_id") != id:
			errors.append("%s:registry_id_mismatch" % str(id))
	return {"accepted": errors.is_empty(), "errors": errors}


static func validate_entry(entry: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	for key in REQUIRED_KEYS:
		if not entry.has(key):
			errors.append("missing_key:%s" % key)
	for key: Variant in entry:
		if key not in REQUIRED_KEYS and key not in OPTIONAL_KEYS:
			errors.append("unknown_key:%s" % str(key))
	for key in ["encounter_id", "display_name_key", "variant"]:
		var value: Variant = entry.get(key)
		if not value is String or str(value).strip_edges().is_empty():
			errors.append("invalid_string:%s" % key)
	var stage: Variant = entry.get("stage")
	var boss_ember: Variant = entry.get("boss_ember")
	if not boss_ember is int or int(boss_ember) < 1:
		errors.append("invalid_boss_ember")
	if entry.has("boss_ember_max"):
		var boss_ember_max: Variant = entry["boss_ember_max"]
		if not boss_ember_max is int or not boss_ember is int or int(boss_ember_max) < int(boss_ember):
			errors.append("invalid_boss_ember_max")
	if not stage is int:
		errors.append("invalid_stage")
	elif not StageBossVariantCatalog.is_ported_variant(stage, entry.get("variant", "")):
		errors.append("unported_variant")
	var name_key := str(entry.get("display_name_key", ""))
	if name_key not in Localization.get_registered_keys():
		errors.append("unknown_display_name_key")
	return {"accepted": errors.is_empty(), "errors": errors}

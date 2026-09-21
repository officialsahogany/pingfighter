extends SceneTree

const Catalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const Progression := preload("res://scripts/characters/runtime_perk_progression.gd")
const Overflow := preload("res://scripts/characters/runtime_perk_overflow_descriptions.gd")
const RuntimeState := preload("res://scripts/characters/runtime_perk_state.gd")
const RouteOwner := preload("res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd")
const PickupState := preload("res://scripts/tower_ascent/tower_ascent_route_pickup_state.gd")
const Flags := preload("res://scripts/characters/perk_conversion_flags.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const EXPECTED := [0.0, 40.0, 80.0, 150.0, 220.0, 290.0]
var _failures: Array[String] = []

class Registry:
	extends RefCounted
	var state: Object
	func get_instance(key: String) -> Object:
		return state if key == "runtime_perk_state" else null

class OldLaneCopy:
	extends RefCounted
	var level := 0
	var authored := [15.0, 30.0, 45.0]
	func get_converted_perk_option_value(perk_id: String, option: String) -> float:
		if perk_id != "gold_digger" or option != "route_contact_gold_bonus_pct" or level <= 0:
			return 0.0
		return float(authored[level - 1]) if level <= 3 else 45.0 + 15.0 * float(level - 3)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	Flags.debug_set_enabled(true)
	LanguageSettings.set_test_locale_override("ko")
	var registry := Registry.new()
	var runtime := RuntimeState.new()
	var old_copy := OldLaneCopy.new()
	var route := RouteOwner.new()
	registry.state = old_copy if OS.get_environment("MC_TUNING_REVERSE") == "1" else runtime
	route._active_registry = registry
	for rank in range(EXPECTED.size()):
		runtime.runtime_skill_levels = {"gold_digger": rank}
		old_copy.level = rank
		var actual := Progression.get_value("gold_digger", "route_contact_gold_bonus_pct", rank)
		# Converted lane lookup retains its legacy level-zero-first convention;
		# the effective runtime owner gates unowned perks to zero.
		_expect(is_equal_approx(actual, EXPECTED[maxi(1, rank)]), "gold route-scatter progression rank %d" % rank)
		# 2026-09-22: the lane is a route scatter COUNT scale (×(1 + pct/100)) fed into begin(), not a contact award.
		var kind_scales: Dictionary = route._route_scatter_kind_count_scales()
		if rank == 0:
			_expect(kind_scales.is_empty(), "unowned gold lane must add no scatter scale entry")
		else:
			_expect(is_equal_approx(float(kind_scales.get("gold", 0.0)), 1.0 + EXPECTED[rank] / 100.0), "production route gold scatter scale rank %d must use approved lane (%s)" % [rank, str(kind_scales)])
		_expect(not kind_scales.has("muhon"), "gold lane must not add a Muhon scatter scale")
		_expect(PickupState.scaled_pickup_count(2, float(kind_scales.get("gold", 1.0))) == int(round(2.0 * (1.0 + EXPECTED[rank] / 100.0))), "2 base gold pickups scale to round(2 × (1 + pct/100)) at rank %d" % rank)
	_expect(PickupState.scaled_pickup_count(0, 2.5) == 0, "zero base count must remain zero")
	var snapshots: Array = []
	var hangul := RegEx.new()
	hangul.compile("[가-힣]")
	var terms := {"dash_spirit": "운기장막", "jetpack_enhance": "능공허도", "commando_arm": "폭발 범위"}
	for locale: String in ["ko", "en", "zh", "ja", "es", "pt_BR", "ru"]:
		LanguageSettings.set_test_locale_override(locale)
		var catalog := Catalog.new()
		for perk_id: String in ["dash_spirit", "jetpack_enhance", "commando_arm", "gold_digger"]:
			var data := catalog.get_perk_data(perk_id)
			var rows: Array[String] = []
			for rank in range(1, 6):
				var text := Overflow.resolve_stats_text(perk_id, data["descriptions"], rank)
				rows.append(text)
				if locale == "ko":
					if terms.has(perk_id):
						_expect(text.contains(str(terms[perk_id])), "new term must reach authored/overflow rows: " + perk_id)
					_expect(not text.contains("레이저 잔상") and not text.contains("제트팩") and not text.contains("폭발 +"), "old terms must be absent")
				else:
					_expect(hangul.search(text) == null, "localized authored/overflow row must not leak Korean: " + locale + "/" + perk_id)
					if perk_id == "gold_digger":
						_expect(text.contains("40%") and text.contains("80%") and text.contains("150%") and not text.contains("15%"), "localized gold summary must carry approved contact tuning")
			if locale != "ko":
				_expect(hangul.search(str(data["detail"])) == null and not data.has("fine_print"), "localized tooltip must use summary fallback without Korean fine_print")
			snapshots.append({"locale": locale, "id": perk_id, "detail": data["detail"], "ranks_1_to_5": rows})
	var output_dir := "res://.godot/codex_captures/mugong_card_copy"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	var snapshot_name := "locale_snapshot_reverse.json" if OS.get_environment("MC_TUNING_REVERSE") == "1" else "locale_snapshot.json"
	var output := FileAccess.open(output_dir.path_join(snapshot_name), FileAccess.WRITE)
	output.store_string(JSON.stringify(snapshots, "  "))
	output.close()
	route._active_registry = null
	LanguageSettings.set_test_locale_override("")
	Flags.debug_set_enabled(false)
	ProjectResourceLoader.clear_caches()
	if _failures.is_empty():
		print("mugong_card_terms_tuning_smoke: ok ranks=0..5 production_route=6 locales=7 rows=140")
		quit(0)
	else:
		for failure: String in _failures:
			push_error(failure)
		quit(1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

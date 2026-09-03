extends SceneTree
# expect-zero-object-leaks -- every runtime fixture is explicitly reset and released.

const CharacterInfoOverlayLingpetSnapshotBuilder := preload(
	"res://scripts/hud/character_info_overlay_lingpet_snapshot_builder.gd"
)
const CharacterInfoOverlayValueUtils := preload(
	"res://scripts/hud/character_info_overlay_value_utils.gd"
)
const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
const LingpetEggRuntime := preload("res://scripts/lingpet/lingpet_egg_runtime.gd")
const LingpetGuardianStarPresentation := preload(
	"res://scripts/lingpet/lingpet_guardian_star_presentation.gd"
)
const LingpetOverflowChoiceOverlayHost := preload(
	"res://scripts/hud/lingpet_overflow_choice_overlay_host.gd"
)
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const Smoke := preload("res://tests/lingpet_egg_runtime_smoke.gd")

const LANGUAGES := ["ko", "en", "zh", "ja", "es", "pt-BR", "ru"]

var _failures: Array[String] = []


class SnapshotOwner:
	extends RefCounted
	var data: Dictionary = {}

	func _init(values: Dictionary = {}) -> void:
		data = values.duplicate(true)

	func _get(property: StringName) -> Variant:
		return data.get(str(property), null)

	func _set(property: StringName, value: Variant) -> bool:
		data[str(property)] = value
		return true


func _init() -> void:
	_verify_character_info_star_title()
	_verify_absorb_copy_all_locales()
	_verify_absorption_batch_gameplay_rng()
	_verify_loading_owner_dispatch()
	if _failures.is_empty():
		print("feedback22_ec_guardian_egg_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_character_info_star_title() -> void:
	var owner := SnapshotOwner.new({
		"lingpet_state": "companion",
		"lingpet_id": "maribo",
		"lingpet_guardian_star_rating": 4,
		"lingpet_slots": ["maribo", "", ""],
		"lingpet_active_slot_index": 0,
	})
	var snapshot: Dictionary = CharacterInfoOverlayLingpetSnapshotBuilder.build_panel_snapshot(
		owner,
		Callable(CharacterInfoOverlayValueUtils, "safe_owner_get"),
		3
	)
	var expected_title := LingpetGuardianStarPresentation.format_name(
		LingpetCatalog.get_display_name("maribo"),
		4
	)
	_expect(str(snapshot.get("title", "")) == expected_title, "character-info title must carry the actual four-star rating beside the name")
	_expect(int(snapshot.get("guardian_star_rating", 0)) == 4, "character-info render model must retain the numeric star rating")
	var presenter_source := FileAccess.get_file_as_string(
		"res://scripts/hud/character_info_overlay_lingpet_presenter.gd"
	)
	_expect(
		presenter_source.find('var title: String = str(snapshot.get("title", "수호령"))') >= 0
		and presenter_source.find("_draw_centered_text(canvas, font, title") >= 0,
		"companion presenter must render the snapshot title on the production panel"
	)
	var empty_owner := SnapshotOwner.new({
		"lingpet_state": "none",
		"lingpet_id": "",
	})
	var empty_snapshot: Dictionary = CharacterInfoOverlayLingpetSnapshotBuilder.build_panel_snapshot(
		empty_owner,
		Callable(CharacterInfoOverlayValueUtils, "safe_owner_get"),
		3
	)
	_expect(str(empty_snapshot.get("title", "")).find(LingpetGuardianStarPresentation.STAR_GLYPH) < 0, "no-guardian state must not fabricate star glyphs")
	_expect(not empty_snapshot.has("guardian_star_rating"), "no-guardian render model must not fabricate a star rating")


func _verify_absorb_copy_all_locales() -> void:
	for language in LANGUAGES:
		var copy: Dictionary = LingpetOverflowChoiceOverlayHost.get_copy_for_language_for_tests(language)
		var text := str(copy.get("absorb_desc", ""))
		_expect(text.find("5") >= 0, "%s absorb copy must advertise the maximum of five enhancements" % language)
	_expect(
		str(LingpetOverflowChoiceOverlayHost.get_copy_for_language_for_tests("ko").get("absorb_desc", ""))
		== "수호령강화 최대 5회",
		"Korean absorb copy must use the approved exact wording"
	)


func _verify_absorption_batch_gameplay_rng() -> void:
	var same_a := _run_absorption(44021)
	var same_b := _run_absorption(44021)
	_expect(
		int(same_a.get("rolled_enhancement_count", 0)) == int(same_b.get("rolled_enhancement_count", -1))
		and _result_types(same_a) == _result_types(same_b),
		"identical gameplay RNG seeds must reproduce the full absorption batch"
	)
	var observed_counts: Dictionary = {}
	for seed in [111, 222, 333, 444, 555]:
		var result := _run_absorption(seed)
		var count := int(result.get("rolled_enhancement_count", 0))
		observed_counts[count] = true
		_expect(count >= 1 and count <= 5, "absorption enhancement count must stay inside 1..5 (seed=%d count=%d)" % [seed, count])
		var results: Array = result.get("enhancement_results", []) as Array
		_expect(results.size() == count, "batch result must retain every applied enhancement (seed=%d)" % seed)
		for result_index in range(results.size()):
			var entry: Dictionary = results[result_index] as Dictionary
			_expect(bool(entry.get("accepted", false)), "every batch entry must use the accepted production apply path")
			_expect(int(entry.get("sequence_index", 0)) == result_index + 1, "batch entries must preserve sequential presentation order")
			_expect(int(entry.get("sequence_total", 0)) == count, "batch entries must carry the shared sequence total")
	_expect(observed_counts.size() >= 2, "different gameplay RNG seeds must produce a differential absorption count")
	var source := FileAccess.get_file_as_string(
		"res://scripts/lingpet/lingpet_guardian_enhance_flow_coordinator.gd"
	)
	_expect(
		source.find("ABSORPTION_ENHANCE_ROLL_MAX := 5") >= 0
		and source.find("_roll_absorption_enhancement_count(gameplay_rng)") >= 0
		and source.count("apply_random_roll(") >= 3,
		"absorption must draw 1..5 and reuse the existing production reward roll path"
	)


func _verify_loading_owner_dispatch() -> void:
	var source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_boot_resource_prewarm_controller.gd"
	)
	_expect(
		source.find("_prewarm_guardian_egg_cutin_assets_step(") >= 0
		and source.find("LINGPET_ACQUIRE_CUTIN_OVERLAY_HOST_MODULE_KEY") >= 0,
		"stage loading owner must dispatch Guardian Egg cut-in texture prewarm"
	)


func _run_absorption(seed: int) -> Dictionary:
	var owner := _make_runtime_owner()
	var runtime: Object = LingpetEggRuntime.new()
	var registry := Smoke.FakeRegistry.new({"lingpet_egg_runtime": runtime})
	if not runtime.debug_grant_and_activate_pet("maribo", owner, false, "", "", registry):
		_failures.append("absorption seed fixture must activate one production Guardian")
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	runtime.set_guardian_enhance_roll_rng_for_tests(rng)
	var result: Dictionary = runtime.trigger_guardian_enhancement_from_absorption(owner, registry)
	runtime.reset_for_tests()
	registry.instances.clear()
	ProjectResourceLoader.clear_caches()
	return result


func _make_runtime_owner() -> Object:
	var owner := Smoke.FakeOwner.new()
	owner.ai_mode = "champion"
	owner.lingpet_owned_pet_ids = ["maribo"]
	owner.owned_lingpet_ids = ["maribo"]
	owner.owned_ringpet_ids = ["maribo"]
	owner.lingpet_collection = {"maribo": true}
	owner.ringpet_collection = {"maribo": true}
	owner.owned_lingpets = {"maribo": true}
	owner.owned_ringpets = {"maribo": true}
	owner.lingpet_slots = ["maribo", "", ""]
	owner.ringpet_slots = owner.lingpet_slots.duplicate()
	owner.lingpet_slot_pet_ids = owner.lingpet_slots.duplicate()
	owner.ringpet_slot_pet_ids = owner.lingpet_slots.duplicate()
	owner.lingpet_active_slot_index = 0
	owner.ringpet_active_slot_index = 0
	return owner


func _result_types(result: Dictionary) -> Array[String]:
	var types: Array[String] = []
	for value in result.get("enhancement_results", []) as Array:
		if value is Dictionary:
			types.append(str((value as Dictionary).get("applied_candidate", {}).get("type", "")))
	return types


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

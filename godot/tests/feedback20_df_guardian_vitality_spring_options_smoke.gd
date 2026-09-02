extends SceneTree

const CharacterInfoOverlayLingpetPresenter := preload(
	"res://scripts/hud/character_info_overlay_lingpet_presenter.gd"
)
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const LingpetGuardianEnhanceOfferEngine := preload(
	"res://scripts/lingpet/lingpet_guardian_enhance_offer_engine.gd"
)
const LingpetOverflowChoiceOverlayHost := preload(
	"res://scripts/hud/lingpet_overflow_choice_overlay_host.gd"
)
const LingpetOverflowGuardianSnapshotBuilder := preload(
	"res://scripts/lingpet/lingpet_overflow_guardian_snapshot_builder.gd"
)

var _failures: Array[String] = []


class FakeComparisonCollection:
	extends RefCounted

	func get_battle_slots() -> Array:
		return ["maribo"]


class FakeComparisonLoadout:
	extends RefCounted

	func get_loadout(_pet_id: String) -> Dictionary:
		return {}

	func get_stored_loadout(_pet_id: String) -> Dictionary:
		return {}


class FakeComparisonRunState:
	extends RefCounted

	func get_cumulative_rewards(_pet_id: String) -> Dictionary:
		return {}

	func get_duration_pool_max() -> float:
		return 142.0


class FakeComparisonHatchState:
	extends RefCounted

	func get_hatch_stat_roll(_pet_id: String) -> Dictionary:
		return {}


func _init() -> void:
	_verify_vitality_copy()
	_verify_spring_comparison_rows()
	if _failures.is_empty():
		print("feedback20_df_guardian_vitality_spring_options_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_vitality_copy() -> void:
	var labels := {
		"ko": "생명력",
		"en": "Vitality",
		"zh": "生命力",
		"ja": "生命力",
		"es": "Vitalidad",
		"pt-BR": "Vitalidade",
		"ru": "Живучесть",
	}
	var vocabulary_tokens := labels.duplicate(true)
	vocabulary_tokens["ru"] = "живуч"
	var tooltip_key := "수호령의 남은 생명력입니다. 소환 중에는 줄고 수납 중에는 천천히 회복됩니다. 0이 되면 자동으로 수납됩니다."
	var passive_key := "수호령 소환 중 생명력 소모 속도가 느려집니다."
	for language_value in labels.keys():
		var language := str(language_value)
		var expected_label := str(labels.get(language, ""))
		var vocabulary_token := str(vocabulary_tokens.get(language, expected_label)).to_lower()
		LanguageSettings.set_test_locale_override(language)
		_expect(LanguageSettings.translate_text("생명력") == expected_label, "%s must localize the guardian vitality label" % language)
		_expect(LanguageSettings.translate_text(tooltip_key).to_lower().contains(vocabulary_token), "%s must localize the guardian vitality tooltip" % language)
		_expect(LanguageSettings.translate_text(passive_key).to_lower().contains(vocabulary_token), "%s must localize guardian vitality passive copy" % language)
		var enhance_copy := LingpetGuardianEnhanceOfferEngine.get_result_copy_for_language_for_tests(language)
		_expect(str(enhance_copy.get("duration", "")).to_lower().contains(vocabulary_token), "%s Guardian Enhancement must use vitality copy" % language)
	LanguageSettings.set_test_locale_override("")
	var strip_state := CharacterInfoOverlayLingpetPresenter.get_duration_strip_state({
		"state": "companion",
		"pet_id": "maribo",
		"duration_pool_pct": 73,
	})
	_expect(str(strip_state.get("label", "")) == "생명력", "TAB guardian strip must publish the vitality label")


func _verify_spring_comparison_rows() -> void:
	var snapshot_builder: Object = LingpetOverflowGuardianSnapshotBuilder.new()
	var snapshot: Dictionary = snapshot_builder.enrich_choice_snapshot(
		{},
		"nekuring",
		FakeComparisonCollection.new(),
		FakeComparisonLoadout.new(),
		FakeComparisonRunState.new(),
		FakeComparisonHatchState.new()
	)
	var current_guardian: Dictionary = snapshot.get("current_guardian", {}) as Dictionary
	var replacement_guardian: Dictionary = snapshot.get("replacement_guardian", {}) as Dictionary
	_expect(is_equal_approx(float((current_guardian.get("stats", {}) as Dictionary).get("duration_pool_max", 0.0)), 142.0), "current Spring comparison must source the real run vitality maximum")
	_expect(is_equal_approx(float((replacement_guardian.get("stats", {}) as Dictionary).get("duration_pool_max", 0.0)), 142.0), "replacement Spring comparison must source the same run vitality maximum")
	var current_info := LingpetOverflowChoiceOverlayHost.build_current_guardian_info_for_tests(snapshot, "ko")
	var replacement_info := LingpetOverflowChoiceOverlayHost.build_guardian_info_for_tests(snapshot, "ko")
	_expect(_find_stat_value(current_info, "생명력") == "142초", "current Spring card must display the real vitality maximum")
	_expect(_find_stat_value(replacement_info, "생명력") == "142초", "replacement Spring card must display the real vitality maximum")
	var overlay_host: Object = LingpetOverflowChoiceOverlayHost.new()
	var compare_layout: Dictionary = overlay_host.get_compare_layout_for_tests(Vector2(1920.0, 1080.0))
	var current_card: Rect2 = compare_layout.get("current_card", Rect2()) as Rect2
	var replacement_card: Rect2 = compare_layout.get("replacement_card", Rect2()) as Rect2
	var current_rows := LingpetOverflowChoiceOverlayHost.build_guardian_stat_row_layout_for_tests(current_guardian, current_card, "ko")
	var replacement_rows := LingpetOverflowChoiceOverlayHost.build_guardian_stat_row_layout_for_tests(replacement_guardian, replacement_card, "ko")
	_expect(current_rows.size() == 5, "current Spring card must append five production stat row rects")
	_expect(replacement_rows.size() == 5, "replacement Spring card must append five production stat row rects")
	for row_layout_value in current_rows:
		var row_layout: Dictionary = row_layout_value as Dictionary
		_expect(current_card.encloses(row_layout.get("rect", Rect2()) as Rect2), "current Spring stat row rect must stay inside the card")
	var short_card := Rect2(current_card.position, Vector2(current_card.size.x, 300.0))
	var short_rows := LingpetOverflowChoiceOverlayHost.build_guardian_stat_row_layout_for_tests(current_guardian, short_card, "ko")
	_expect(short_rows.size() < current_rows.size(), "an insufficient Spring card budget must stop row appends")


func _find_stat_value(info: Dictionary, label: String) -> String:
	for row_value in info.get("stat_rows", []) as Array:
		if row_value is Dictionary:
			var row: Dictionary = row_value as Dictionary
			if str(row.get("label", "")) == label:
				return str(row.get("value", ""))
	return ""


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

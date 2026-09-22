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
const LingpetHatchStatRollState := preload(
	"res://scripts/lingpet/lingpet_hatch_stat_roll_state.gd"
)
const LingpetGuardianRunState := preload(
	"res://scripts/lingpet/lingpet_guardian_run_state.gd"
)
const LingpetGuardianStarPresentation := preload(
	"res://scripts/lingpet/lingpet_guardian_star_presentation.gd"
)
const TowerAscentGuardianSpringNode := preload(
	"res://scripts/tower_ascent/tower_ascent_guardian_spring_node.gd"
)
const TowerAscentTuning := preload(
	"res://scripts/tower_ascent/tower_ascent_tuning.gd"
)
const TowerGuardianSpringOfferBuilder := preload(
	"res://scripts/tower_ascent/tower_guardian_spring_offer_builder.gd"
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

	func get_guardian_offer_profile(_pet_id: String) -> Dictionary:
		return {}


class FakeOfferLoadout:
	extends RefCounted

	var loadout: Dictionary = {}

	func _init(value: Dictionary) -> void:
		loadout = value.duplicate(true)

	func get_loadout(_pet_id: String) -> Dictionary:
		return loadout.duplicate(true)

	func get_stored_loadout(_pet_id: String) -> Dictionary:
		return loadout.duplicate(true)


class FakeTabOwner:
	extends RefCounted

	var values: Dictionary = {}


func _init() -> void:
	_verify_vitality_copy()
	_verify_spring_comparison_rows()
	_verify_score_boundaries_and_price_examples()
	_verify_monotonic_quality()
	_verify_distribution_seal()
	_verify_rng_lane_separation()
	_verify_three_surface_star_parity()
	if _failures.is_empty():
		print("feedback20_df_guardian_vitality_spring_options_smoke: ok STARS=1..5 DISTRIBUTION=F1,F5,F10x5000+VITALITY_TIER PRICE=360,830,1640,3120,3320,3350,6150,12780 RNG=LANES+GLOBAL UI=TAB+SPRING+COMPARE LOCALES=7")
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


func _verify_score_boundaries_and_price_examples() -> void:
	var expected_stars := [1, 2, 3, 4, 5, 5]
	var boundary_scores := [0.0, 0.20, 0.40, 0.60, 0.80, 1.0]
	for index in range(boundary_scores.size()):
		_expect(
			TowerAscentTuning.guardian_star_rating_for_score(float(boundary_scores[index])) == int(expected_stars[index]),
			"star boundary %.2f must map to %d" % [float(boundary_scores[index]), int(expected_stars[index])]
		)
	# 사용자 2026-09-22: 생명력 보통 대역 35~60초(품질은 강화 천장 80초 기준), 프리미엄
	# 130초 이상은 별도 등급(점수 +0.45, 할증 2800G + 범위 500G)이라 1층 최소 사양도
	# 3000G 를 넘고 4성 이상이다.
	var examples := [
		[1, 1, 0, 1, 0, 160.0, 48.0, 0.20, 40.0, 0.0475, 1, 360],
		[3, 2, 0, 1, 0, 250.0, 65.0, 0.35, 50.0, 0.2382, 2, 830],
		[5, 2, 1, 2, 0, 330.0, 80.0, 0.45, 60.0, 0.4675, 3, 1640],
		[8, 3, 2, 2, 1, 420.0, 105.0, 0.65, 55.0, 0.7091, 4, 3120],
		[1, 1, 0, 1, 0, 120.0, 40.0, 0.15, 130.0, 0.6100, 4, 3320],
		[1, 1, 0, 1, 0, 160.0, 48.0, 0.20, 130.0, 0.6398, 4, 3350],
		[5, 2, 1, 2, 0, 330.0, 80.0, 0.45, 155.0, 0.9886, 5, 6150],
		[10, 3, 3, 3, 3, 500.0, 120.0, 0.80, 200.0, 1.0000, 5, 12780],
	]
	for example_value in examples:
		var example: Array = example_value as Array
		var loadout := _example_loadout(
			int(example[1]), int(example[2]), int(example[3]), int(example[4])
		)
		var stats := _example_stats(
			float(example[5]), float(example[6]), float(example[7]), float(example[8])
		)
		var score := TowerAscentTuning.guardian_spring_quality_score(loadout, stats)
		_expect(
			absf(score - float(example[9])) <= 0.00006,
			"approved floor %d example score must equal %.4f (got %.4f)" % [int(example[0]), float(example[9]), score]
		)
		_expect(
			TowerAscentTuning.guardian_star_rating_for_score(score) == int(example[10]),
			"approved floor %d example star must equal %d" % [int(example[0]), int(example[10])]
		)
		_expect(
			TowerAscentTuning.guardian_spring_browse_price_gold(int(example[0]), loadout, stats) == int(example[11]),
			"approved floor %d example price must equal %dG" % [int(example[0]), int(example[11])]
		)
	_verify_premium_vitality_grade()


# 프리미엄 생명력 개체 계약: 다른 레인이 전부 최소여도 1층 3000G 이상·4성 이상,
# 129초는 프리미엄이 아니며(보통 대역 정규화 1.0 상한), 130초 경계에서 가격이 계단으로 뛴다.
func _verify_premium_vitality_grade() -> void:
	var minimal_loadout := _example_loadout(1, 0, 1, 0)
	var premium_floor_stats := _example_stats(120.0, 40.0, 0.15, LingpetGuardianStarPresentation.VITALITY_PREMIUM_MIN)
	var below_stats := _example_stats(120.0, 40.0, 0.15, LingpetGuardianStarPresentation.VITALITY_PREMIUM_MIN - 1.0)
	var premium_price := TowerAscentTuning.guardian_spring_browse_price_gold(1, minimal_loadout, premium_floor_stats)
	var below_price := TowerAscentTuning.guardian_spring_browse_price_gold(1, minimal_loadout, below_stats)
	_expect(premium_price >= 3000, "a floor-1 premium guardian with every other lane at minimum must cost at least 3000G (got %d)" % premium_price)
	_expect(below_price < 1000, "a 129-second guardian must stay in the normal price band (got %d)" % below_price)
	_expect(premium_price - below_price >= 2500, "the premium step at 130 seconds must be a visible price cliff")
	var premium_quality := LingpetGuardianStarPresentation.normalized_quality(minimal_loadout, premium_floor_stats)
	var below_quality := LingpetGuardianStarPresentation.normalized_quality(minimal_loadout, below_stats)
	_expect(bool(premium_quality.get("premium_vitality", false)) and not bool(below_quality.get("premium_vitality", true)), "premium_vitality must flip exactly at the 130-second boundary")
	_expect(is_equal_approx(float(below_quality.get("vitality", -1.0)), 1.0), "normal-band vitality quality must saturate at the 80-second enhancement ceiling")
	_expect(is_equal_approx(float(_example_quality(60.0).get("vitality", -1.0)), 25.0 / 45.0), "a 60-second guardian must read 25/45 of the normal vitality band")
	_expect(is_equal_approx(float(_example_quality(35.0).get("vitality", -1.0)), 0.0), "a 35-second hatch floor must read zero vitality quality")
	var premium_star := TowerAscentTuning.guardian_star_rating_for_score(
		TowerAscentTuning.guardian_spring_quality_score(minimal_loadout, premium_floor_stats)
	)
	var below_star := TowerAscentTuning.guardian_star_rating_for_score(
		TowerAscentTuning.guardian_spring_quality_score(minimal_loadout, below_stats)
	)
	_expect(premium_star >= 4, "a premium guardian must grade at least four stars even with minimal skills (got %d)" % premium_star)
	_expect(below_star <= 2, "a minimal-skill normal-band guardian must stay in the low star band (got %d)" % below_star)


func _example_quality(vitality: float) -> Dictionary:
	return LingpetGuardianStarPresentation.normalized_quality(
		_example_loadout(1, 0, 1, 0),
		_example_stats(120.0, 40.0, 0.15, vitality)
	)


func _verify_monotonic_quality() -> void:
	var fixtures := [
		[_example_loadout(1, 0, 1, 0), _example_stats(120.0, 40.0, 0.15, 35.0)],
		[_example_loadout(2, 0, 1, 0), _example_stats(200.0, 50.0, 0.20, 45.0)],
		[_example_loadout(2, 1, 2, 0), _example_stats(300.0, 70.0, 0.40, 60.0)],
		[_example_loadout(3, 2, 2, 1), _example_stats(400.0, 100.0, 0.65, 130.0)],
		[_example_loadout(3, 3, 3, 3), _example_stats(500.0, 120.0, 0.80, 200.0)],
	]
	var previous_price := -1
	var previous_star := -1
	for fixture_value in fixtures:
		var fixture: Array = fixture_value as Array
		var loadout: Dictionary = fixture[0] as Dictionary
		var stats: Dictionary = fixture[1] as Dictionary
		var price := TowerAscentTuning.guardian_spring_browse_price_gold(5, loadout, stats)
		var star := TowerAscentTuning.guardian_star_rating_for_score(
			TowerAscentTuning.guardian_spring_quality_score(loadout, stats)
		)
		_expect(price >= previous_price, "quality increase must not lower Guardian Spring price")
		_expect(star >= previous_star, "quality increase must not lower guardian star rating")
		previous_price = price
		previous_star = star


func _verify_distribution_seal() -> void:
	var builder: Object = TowerGuardianSpringOfferBuilder.new()
	for floor_number in [1, 5, 10]:
		var q_floor := clampf(float(floor_number - 1) / 9.0, 0.0, 1.0)
		var expected_primary := [0.60 - 0.40 * q_floor, 0.30, 0.10 + 0.40 * q_floor]
		var expected_secondary := [0.70 - 0.30 * q_floor, 0.25, 0.05 + 0.30 * q_floor]
		for lane_key in ["active_level", "passive_level"]:
			_verify_level_distribution(builder, floor_number, lane_key, false, expected_primary)
		for lane_key in ["second_active_level", "second_passive_level"]:
			_verify_level_distribution(builder, floor_number, lane_key, true, expected_secondary)
		_verify_unlock_distribution(
			builder, floor_number, "second_active_unlock", true, 0.08 + 0.32 * q_floor
		)
		_verify_unlock_distribution(
			builder, floor_number, "second_passive_unlock", false, 0.12 + 0.38 * q_floor
		)
		var continuous_total := 0.0
		for sample_seed in range(5000):
			continuous_total += float(
				builder.roll_continuous_unit_for_tests(floor_number, sample_seed, "move_speed")
			)
		var observed_continuous_mean := continuous_total / 5000.0
		var expected_continuous_mean := lerpf(1.0 / 3.0, 2.0 / 3.0, q_floor)
		_expect(
			absf(observed_continuous_mean - expected_continuous_mean) <= 0.02,
			"floor %d continuous lane mean must stay within 2 percentage points (got %.3f expected %.3f)" % [floor_number, observed_continuous_mean, expected_continuous_mean]
		)
		_verify_vitality_tier_distribution(builder, floor_number, q_floor)
	# Explicit low-floor seal: lucky primary Lv.3 and second-active outcomes stay live.
	var saw_floor_one_level_three := false
	var saw_floor_two_level_three := false
	var saw_floor_one_second_active := false
	for sample_seed in range(5000):
		saw_floor_one_level_three = saw_floor_one_level_three or int(builder.roll_primary_level_for_tests(1, sample_seed, "active_level")) == 3
		saw_floor_two_level_three = saw_floor_two_level_three or int(builder.roll_primary_level_for_tests(2, sample_seed, "active_level")) == 3
		saw_floor_one_second_active = saw_floor_one_second_active or bool(builder.roll_second_slot_unlock_for_tests(1, sample_seed, "second_active_unlock", true))
	_expect(saw_floor_one_level_three and saw_floor_two_level_three, "floors 1-2 must retain lucky primary Lv.3 outcomes")
	_expect(saw_floor_one_second_active, "floor 1 must retain the approved 8 percent second-active outcome")


# 생명력 2단 분포: 프리미엄(130초 이상)은 층별 3%->6% 로 아주 가끔, 나머지는 전부
# 보통 대역 35~60초에 머물며 층 편향 평균(1층 43초, 10층 52초 부근)을 따른다.
func _verify_vitality_tier_distribution(builder: Object, floor_number: int, q_floor: float) -> void:
	var premium_count := 0
	var normal_total := 0.0
	var normal_count := 0
	var out_of_band := 0
	for sample_seed in range(5000):
		var vitality := float(builder.roll_vitality_for_tests(floor_number, sample_seed))
		if vitality >= TowerGuardianSpringOfferBuilder.VITALITY_PREMIUM_MIN:
			premium_count += 1
			if vitality > TowerGuardianSpringOfferBuilder.VITALITY_MAX:
				out_of_band += 1
		else:
			normal_count += 1
			normal_total += vitality
			if vitality < TowerGuardianSpringOfferBuilder.VITALITY_MIN or vitality > TowerGuardianSpringOfferBuilder.VITALITY_NORMAL_MAX:
				out_of_band += 1
	var observed_premium := float(premium_count) / 5000.0
	var expected_premium := TowerGuardianSpringOfferBuilder.vitality_premium_chance(floor_number)
	_expect(
		absf(observed_premium - expected_premium) <= 0.01,
		"floor %d premium vitality rate must stay within 1 percentage point (got %.4f expected %.4f)" % [floor_number, observed_premium, expected_premium]
	)
	_expect(premium_count > 0, "floor %d must still surface premium vitality guardians occasionally" % floor_number)
	_expect(out_of_band == 0, "floor %d vitality rolls must stay inside the normal or premium band (%d escaped)" % [floor_number, out_of_band])
	var observed_normal_mean := normal_total / float(maxi(1, normal_count))
	var expected_normal_mean := lerpf(
		TowerGuardianSpringOfferBuilder.VITALITY_MIN,
		TowerGuardianSpringOfferBuilder.VITALITY_NORMAL_MAX,
		lerpf(1.0 / 3.0, 2.0 / 3.0, q_floor)
	)
	_expect(
		absf(observed_normal_mean - expected_normal_mean) <= 2.0,
		"floor %d normal-band vitality mean must sit near %.1f seconds (got %.1f)" % [floor_number, expected_normal_mean, observed_normal_mean]
	)
	_expect(
		observed_normal_mean >= 35.0 and observed_normal_mean <= 60.0,
		"floor %d normal-band vitality mean must stay inside the hatch band" % floor_number
	)


func _verify_level_distribution(
	builder: Object,
	floor_number: int,
	lane_key: String,
	secondary: bool,
	expected: Array
) -> void:
	var counts := [0, 0, 0]
	for sample_seed in range(5000):
		var level := int(
			builder.roll_secondary_level_for_tests(floor_number, sample_seed, lane_key)
			if secondary
			else builder.roll_primary_level_for_tests(floor_number, sample_seed, lane_key)
		)
		counts[level - 1] += 1
	for level_index in range(3):
		var observed := float(counts[level_index]) / 5000.0
		_expect(
			absf(observed - float(expected[level_index])) <= 0.02,
			"floor %d %s Lv.%d distribution must stay within 2 percentage points (got %.3f expected %.3f)" % [floor_number, lane_key, level_index + 1, observed, float(expected[level_index])]
		)


func _verify_unlock_distribution(
	builder: Object,
	floor_number: int,
	lane_key: String,
	active: bool,
	expected: float
) -> void:
	var count := 0
	for sample_seed in range(5000):
		if bool(builder.roll_second_slot_unlock_for_tests(floor_number, sample_seed, lane_key, active)):
			count += 1
	var observed := float(count) / 5000.0
	_expect(
		absf(observed - expected) <= 0.02,
		"floor %d %s distribution must stay within 2 percentage points (got %.3f expected %.3f)" % [floor_number, lane_key, observed, expected]
	)


func _verify_rng_lane_separation() -> void:
	var builder: Object = TowerGuardianSpringOfferBuilder.new()
	var baseline: Dictionary = builder.build_offer_for_tests("maribo", 5, 20260902)
	var with_future_lane: Dictionary = builder.build_offer_for_tests(
		"maribo", 5, 20260902, "feedback20-df", 0, ["future_cosmetic_lane"]
	)
	_expect(baseline == with_future_lane, "adding a future RNG lane must not change any existing offer lane")
	seed(19450815)
	var expected_global := randi()
	seed(19450815)
	builder.build_offer_for_tests("maribo", 5, 20260902)
	var actual_global := randi()
	_expect(actual_global == expected_global, "authoritative offer lanes must not advance gameplay or presentation global RNG")
	_expect(
		baseline.has("guardian_quality_score")
		and baseline.has("guardian_star_rating")
		and float((baseline.get("guardian_stat_roll", {}) as Dictionary).get("guardian_quality_score", -1.0)) == float(baseline.get("guardian_quality_score", -2.0))
		and int((baseline.get("guardian_stat_roll", {}) as Dictionary).get("guardian_star_rating", -1)) == int(baseline.get("guardian_star_rating", -2)),
		"offer generation must record one authoritative score and star value"
	)


func _verify_three_surface_star_parity() -> void:
	var builder: Object = TowerGuardianSpringOfferBuilder.new()
	var offer: Dictionary = builder.build_offer_for_tests("maribo", 8, 987654)
	var stored_rating := int(offer.get("guardian_star_rating", 0))
	var expected_title := TowerAscentGuardianSpringNode.browse_offer_display_name_for_tests(offer)
	var hatch_state: Object = LingpetHatchStatRollState.new()
	hatch_state.set_guardian_offer_profile(
		str(offer.get("pet_id", "")),
		offer.get("guardian_stat_roll", {}) as Dictionary
	)
	var restored_hatch_state: Object = LingpetHatchStatRollState.new()
	restored_hatch_state.import_run_state(hatch_state.export_run_state())
	var restored_profile: Dictionary = restored_hatch_state.get_guardian_offer_profile(
		str(offer.get("pet_id", ""))
	)
	_expect(
		float(restored_profile.get("guardian_quality_score", -1.0)) == float(offer.get("guardian_quality_score", -2.0))
		and int(restored_profile.get("guardian_star_rating", 0)) == stored_rating,
		"authoritative score and star must survive the run-state round trip without recalculation"
	)
	var guardian_run_state: Object = LingpetGuardianRunState.new()
	guardian_run_state.apply_tower_spring_offer_vitality(
		float((offer.get("guardian_stat_roll", {}) as Dictionary).get("duration_pool_max", 100.0))
	)
	var restored_guardian_run_state: Object = LingpetGuardianRunState.new()
	restored_guardian_run_state.import_run_state(guardian_run_state.export_run_state())
	_expect(
		is_equal_approx(
			float(restored_guardian_run_state.get_duration_pool_max()),
			float((offer.get("guardian_stat_roll", {}) as Dictionary).get("duration_pool_max", 0.0))
		),
		"purchased Guardian Spring vitality must survive the run-state round trip"
	)
	var snapshot_builder: Object = LingpetOverflowGuardianSnapshotBuilder.new()
	var replacement: Dictionary = snapshot_builder.build_replacement(
		str(offer.get("pet_id", "")),
		FakeOfferLoadout.new(offer.get("loadout", {}) as Dictionary),
		null,
		hatch_state
	)
	var compare_snapshot: Dictionary = {"replacement_guardian": replacement}
	var compare_title := str(
		LingpetOverflowChoiceOverlayHost.build_guardian_info_for_tests(compare_snapshot, "ko").get("title", "")
	)
	var owner := FakeTabOwner.new()
	owner.values = {
		"lingpet_id": str(offer.get("pet_id", "")),
		"lingpet_state": "companion",
		"lingpet_guardian_quality_score": float(offer.get("guardian_quality_score", 0.0)),
		"lingpet_guardian_star_rating": stored_rating,
		"lingpet_active_skill_id": str((offer.get("loadout", {}) as Dictionary).get("active_skill_id", "")),
		"lingpet_active_skill_level": int((offer.get("loadout", {}) as Dictionary).get("active_skill_level", 1)),
		"lingpet_passive_skill_id": str((offer.get("loadout", {}) as Dictionary).get("passive_skill_id", "")),
		"lingpet_passive_skill_level": int((offer.get("loadout", {}) as Dictionary).get("passive_skill_level", 1)),
	}
	var tab_snapshot := CharacterInfoOverlayLingpetPresenter.build_panel_snapshot(
		owner,
		Callable(self, "_safe_owner_get"),
		3
	)
	_expect(stored_rating >= 1 and stored_rating <= 5, "generated card must always store a 1..5 star rating")
	_expect(
		expected_title == compare_title and compare_title == str(tab_snapshot.get("title", "")),
		"TAB, Guardian Spring card, and replacement comparison must display the same stored rating"
	)
	_expect(
		int(replacement.get("guardian_star_rating", 0)) == stored_rating
		and int(tab_snapshot.get("guardian_star_rating", 0)) == stored_rating
		and int(replacement.get("guardian_price_gold", -1)) == int(offer.get("price_gold", -2)),
		"all three surfaces must carry the authoritative stored star field"
	)


func _safe_owner_get(owner: Object, key: String, fallback: Variant) -> Variant:
	if owner is FakeTabOwner:
		return (owner as FakeTabOwner).values.get(key, fallback)
	return fallback


static func _example_loadout(
	active_a: int,
	active_b: int,
	passive_p: int,
	passive_q: int
) -> Dictionary:
	return {
		"active_skill_id": "active_a",
		"active_skill_level": active_a,
		"second_active_skill_id": "active_b" if active_b > 0 else "",
		"second_active_skill_level": active_b,
		"passive_skill_id": "passive_p",
		"passive_skill_level": passive_p,
		"second_passive_skill_id": "passive_q" if passive_q > 0 else "",
		"second_passive_skill_level": passive_q,
	}


static func _example_stats(
	move_speed: float,
	hit_gauge_gain: float,
	defense_or_appearance: float,
	vitality: float
) -> Dictionary:
	return {
		"patrol_speed_default": move_speed,
		"hit_gauge_gain": hit_gauge_gain,
		"defense_or_appearance": defense_or_appearance,
		"duration_pool_max": vitality,
	}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

extends SceneTree

const BattleLoadingTips := preload("res://scripts/core/battle_loading_tips.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")
const PerkFusionLocalization := preload("res://scripts/characters/perk_fusion_localization.gd")
const PhysiqueTrainingCatalog := preload("res://scripts/characters/physique_training_catalog.gd")
const PhysiqueTrainingState := preload("res://scripts/characters/physique_training_state.gd")
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const SmasherDashActiveMotionResolver := preload(
	"res://scripts/characters/smasher_dash_active_motion_resolver.gd"
)
const SmasherDashState := preload("res://scripts/characters/smasher_dash_state.gd")
const MythicItemStatBonusRuntime := preload(
	"res://scripts/items/mythic_item_stat_bonus_runtime.gd"
)
const CharacterInfoOverlayStatsPresenter := preload(
	"res://scripts/hud/character_info_overlay_stats_presenter.gd"
)

const BASE_DASH_DURATION := 15.0
const EXPECTED_DASH_DISTANCES := [219.45, 222.285, 224.175]
const DASH_JUDGMENT_MULTIPLIERS := [1.0, 1.3, 1.5]

const TRAINING_SPECS: Array[Dictionary] = [
	{
		"id": "physique_dash_distance",
		"stat_key": "dash_distance_bonus_pct",
		"label": "활주 거리",
	},
	{
		"id": "physique_move_speed",
		"stat_key": "move_speed_bonus_pct",
		"label": "이동 속도",
	},
]

const GRADE_TOOLTIPS := {
	"ko": [
		"하늘의 이치를 깨달아 상승무공 2개를 체득합니다",
		"삼라만상의 이치를 통달하여 상승무공 3개를 체득합니다",
	],
	"en": [
		"By understanding the principles of heaven, you acquire 2 Superior Martial Arts",
		"By mastering the principles of all creation, you acquire 3 Superior Martial Arts",
	],
	"zh": ["领悟天理后，习得2门上乘武功", "通晓森罗万象之理后，习得3门上乘武功"],
	"ja": [
		"天の理を悟ることで、上乗武功を2つ会得します",
		"森羅万象の理に通じ、上乗武功を3つ会得します",
	],
	"es": [
		"Al comprender los principios del cielo, adquieres 2 artes marciales superiores",
		"Al dominar los principios de toda la creación, adquieres 3 artes marciales superiores",
	],
	"pt-BR": [
		"Ao compreender os princípios do céu, você adquire 2 artes marciais superiores",
		"Ao dominar os princípios de toda a criação, você adquire 3 artes marciais superiores",
	],
	"ru": [
		"Постигнув законы небес, вы осваиваете 2 высших боевых искусства",
		"В совершенстве постигнув законы всего сущего, вы осваиваете 3 высших боевых искусства",
	],
}

const GUARDIAN_CARRYOVER_MARKERS := {
	"ko": ["이월", "전량 회복"],
	"en": ["carries over", "refills on stage advance"],
	"zh": ["保留剩余生命力", "推进关卡时回满"],
	"ja": ["残りの生命力を引き継ぐ", "ステージ進行で全回復"],
	"es": ["se conserva al cambiar de fase", "se rellena al avanzar de fase"],
	"pt-BR": ["é mantida ao mudar de fase", "enche ao avançar de fase"],
	"ru": ["переносится между этапами", "полностью заполняется при переходе этапа"],
}

var _failures: Array[String] = []


func _init() -> void:
	var original_language := LanguageSettings.get_language()
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	PerkConversionFlags.debug_set_enabled(true)
	_verify_training_amounts_and_display_adapter()
	_verify_dash_distance_lane()
	_verify_spring_prayer_distance_lane()
	_verify_dashgear_duration_lane()
	_verify_grade_tooltip_route()
	_verify_guardian_vitality_copy()
	LanguageSettings.set_test_locale_override(original_language)
	LanguageSettings.set_test_locale_override("")
	if _failures.is_empty():
		print("feedback22_eb_numbers_copy_seal: training=4.5/4.5 dash=219.45/222.285/224.175 duration=15 prayer=distance dashgear=duration fusion_locales=7 guardian_locales=7")
		print("feedback22_eb_numbers_copy_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _verify_training_amounts_and_display_adapter() -> void:
	var catalog := PhysiqueTrainingCatalog.new()
	for spec: Dictionary in TRAINING_SPECS:
		var training_id := str(spec.get("id", ""))
		var stat_key := str(spec.get("stat_key", ""))
		var label := str(spec.get("label", ""))
		var data: Dictionary = catalog.get_training_data(training_id)
		var card: Dictionary = catalog.build_card(training_id, 0)
		var state := PhysiqueTrainingState.new()
		var commit_result: Dictionary = state.commit(training_id, catalog)
		var effective_bonus := state.get_bonus(stat_key, catalog, 1.0)
		_expect(is_equal_approx(float(data.get("amount", -1.0)), 4.5), "%s catalog amount must be 3.0%%" % training_id)
		_expect(bool(commit_result.get("accepted", false)), "%s must apply once through PhysiqueTrainingState" % training_id)
		_expect(is_equal_approx(effective_bonus, 4.5), "%s one-application effective bonus must be 3.0%%" % training_id)
		_expect(
			is_equal_approx(float(card.get("training_value_after", -1.0)), 4.5)
			and str(card.get("description", "")) == "%s 4.5%% 증가" % label,
			"%s card projection must expose the same 3.0%% value" % training_id
		)
		var display_probe := TrainingBonusProbe.new()
		display_probe.bonuses[stat_key] = effective_bonus
		_expect(
			is_equal_approx(
				CharacterInfoOverlayStatsPresenter._physique_training_ratio(
					display_probe,
					stat_key,
					false
				),
				1.045
			),
			"%s character-info adapter must consume the runtime stat key without hardcoded copy"
			% training_id
		)


func _verify_dash_distance_lane() -> void:
	var catalog := PhysiqueTrainingCatalog.new()
	for tier_index: int in range(DASH_JUDGMENT_MULTIPLIERS.size()):
		var runtime := RuntimePerkState.new()
		var card: Dictionary = catalog.build_card("physique_dash_distance", 0)
		card["training_effect_multiplier"] = float(DASH_JUDGMENT_MULTIPLIERS[tier_index])
		_expect(
			runtime._apply_physique_training_choice(card, null, null),
			"dash training judgment tier %d must apply" % tier_index
		)
		var duration := runtime.get_dash_duration_frames(BASE_DASH_DURATION)
		var distance_multiplier := runtime.get_dash_distance_multiplier()
		var distance := SmasherDashActiveMotionResolver.compute_total_dash_distance(
			duration,
			distance_multiplier
		)
		_expect(
			is_equal_approx(duration, BASE_DASH_DURATION),
			"dash training tier %d must not extend the duration frame lane" % tier_index
		)
		_expect(
			is_equal_approx(distance, float(EXPECTED_DASH_DISTANCES[tier_index])),
			"dash training tier %d must produce literal distance %.2fpx"
			% [tier_index, float(EXPECTED_DASH_DISTANCES[tier_index])]
		)
		_expect(
			is_equal_approx(
				CharacterInfoOverlayStatsPresenter.effective_dash_distance(runtime, null),
				float(EXPECTED_DASH_DISTANCES[tier_index])
			),
			"TAB dash-distance projection tier %d must use the production distance lane"
			% tier_index
		)

	var runtime := RuntimePerkState.new()
	_expect(
		runtime._apply_physique_training_choice(
			catalog.build_card("physique_dash_distance", 0),
			null,
			null
		),
		"production dash snapshot fixture must apply"
	)
	var dash_state := SmasherDashState.new()
	_expect(
		dash_state.start(1.0, false, runtime, null, false),
		"shared production dash state must start"
	)
	var snapshot: Dictionary = dash_state.get_snapshot()
	_expect(
		is_equal_approx(float(snapshot.get("timer", 0.0)), BASE_DASH_DURATION)
		and is_equal_approx(float(snapshot.get("dash_distance_multiplier", 0.0)), 1.045),
		"production dash snapshot must keep 15 frames and carry the 1.03 distance multiplier"
	)
	var duration_steps: Array = []
	SmasherDashState.compute_dash_duration_frames(runtime, null, duration_steps)
	var breakdown := CharacterInfoOverlayStatsPresenter.dash_distance_breakdown(
		duration_steps,
		runtime,
		null,
		1.0
	)
	_expect(
		is_equal_approx(_breakdown_ratio(breakdown, "비천보 수련"), 1.045),
		"TAB dash-distance breakdown must attribute the training distance lane"
	)


func _verify_spring_prayer_distance_lane() -> void:
	var runtime := RuntimePerkState.new()
	runtime.set_tower_spring_prayer_count(1)
	var duration := runtime.get_dash_duration_frames(BASE_DASH_DURATION)
	var distance_multiplier := runtime.get_dash_distance_multiplier()
	_expect(
		is_equal_approx(duration, BASE_DASH_DURATION),
		"one spring prayer must not extend dash duration"
	)
	_expect(
		is_equal_approx(distance_multiplier, 1.03)
		and is_equal_approx(
			SmasherDashActiveMotionResolver.compute_total_dash_distance(
				duration,
				distance_multiplier
			),
			216.30
		),
		"one spring prayer must use the same 3-percent distance lane"
	)
	var duration_steps: Array = []
	SmasherDashState.compute_dash_duration_frames(runtime, null, duration_steps)
	var breakdown := CharacterInfoOverlayStatsPresenter.dash_distance_breakdown(
		duration_steps,
		runtime,
		null,
		1.0
	)
	_expect(
		is_equal_approx(_breakdown_ratio(breakdown, "샘터 기도"), 1.03),
		"TAB dash-distance breakdown must attribute the spring-prayer distance lane"
	)

	var combined := RuntimePerkState.new()
	_expect(
		combined._apply_physique_training_choice(
			PhysiqueTrainingCatalog.new().build_card("physique_dash_distance", 0),
			null,
			null
		),
		"combined distance-lane fixture must apply training"
	)
	combined.set_tower_spring_prayer_count(1)
	var dice_commit: Dictionary = combined.commit_mystic_dice_roll({
		"player_speed": 0,
		"paddle_size": 0,
		"skill_gauge": 0,
		"dash_distance": 3,
		"dash_recovery": 0,
		"dash_cooldown": 0,
		"item_cooldown": 0,
	})
	_expect(bool(dice_commit.get("accepted", false)), "combined distance-lane fixture must commit Dice")
	var combined_multiplier := combined.get_dash_distance_multiplier()
	_expect(
		is_equal_approx(combined.get_dash_duration_frames(BASE_DASH_DURATION), BASE_DASH_DURATION)
		and is_equal_approx(combined_multiplier, 1.10725)
		and is_equal_approx(
			SmasherDashActiveMotionResolver.compute_total_dash_distance(
				BASE_DASH_DURATION,
				combined_multiplier
			),
			232.5225
		),
		"training and prayer percentage points must add before the Dice multiplier"
	)
	var combined_steps: Array = []
	SmasherDashState.compute_dash_duration_frames(combined, null, combined_steps)
	var combined_breakdown := CharacterInfoOverlayStatsPresenter.dash_distance_breakdown(
		combined_steps,
		combined,
		null,
		1.03
	)
	_expect(
		is_equal_approx(_breakdown_ratio(combined_breakdown, "비천보 수련"), 1.045)
		and is_equal_approx(_breakdown_ratio(combined_breakdown, "샘터 기도"), 1.075 / 1.045)
		and is_equal_approx(_breakdown_ratio(combined_breakdown, "팔자윷"), 1.03),
		"TAB must preserve exact additive training/prayer attribution before Dice"
	)


func _verify_dashgear_duration_lane() -> void:
	var runtime := DashgearRuntimeProbe.new()
	var bonus_runtime := MythicItemStatBonusRuntime.new()
	_expect(
		is_equal_approx(bonus_runtime.get_dash_duration_frames(runtime, 15.0), 22.5),
		"Dash Gear's separate 50-percent bonus must remain on the duration-frame lane"
	)


func _verify_grade_tooltip_route() -> void:
	for locale: String in LanguageSettings.SUPPORTED_LANGUAGES:
		LanguageSettings.set_test_locale_override(locale)
		var expected: Array = GRADE_TOOLTIPS.get(locale, []) as Array
		_expect(expected.size() == 2, "%s must have two Feedback22 tooltip expectations" % locale)
		if expected.size() != 2:
			continue
		_expect(
			PerkFusionLocalization.result_grade_tooltip("byproduct", 2) == str(expected[0]),
			"%s great-insight copy must traverse the production grade-tooltip route" % locale
		)
		_expect(
			PerkFusionLocalization.result_grade_tooltip("byproduct", 3) == str(expected[1]),
			"%s enlightenment copy must traverse the production grade-tooltip route" % locale
		)


func _verify_guardian_vitality_copy() -> void:
	for locale: String in LanguageSettings.SUPPORTED_LANGUAGES:
		var markers: Array = GUARDIAN_CARRYOVER_MARKERS.get(locale, []) as Array
		var tip := BattleLoadingTips.tip_text_for_language(
			BattleLoadingTips.GUARDIAN_DURATION_TIP_INDEX,
			locale
		)
		_expect(markers.size() == 2, "%s must have carryover and retired-refill markers" % locale)
		if markers.size() != 2:
			continue
		_expect(tip.contains(str(markers[0])), "%s guardian vitality tip must explain stage carryover" % locale)
		_expect(not tip.contains(str(markers[1])), "%s guardian vitality tip must remove the old full-refill claim" % locale)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _breakdown_ratio(entries: Array, label: String) -> float:
	for entry_value in entries:
		if entry_value is Dictionary and str((entry_value as Dictionary).get("label", "")) == label:
			return float((entry_value as Dictionary).get("ratio", 1.0))
	return 1.0


class TrainingBonusProbe:
	extends RefCounted

	var bonuses: Dictionary = {}

	func get_physique_training_bonus(stat_key: String) -> float:
		return float(bonuses.get(stat_key, 0.0))


class DashgearRuntimeProbe:
	extends RefCounted

	var equipped_items := {"dashgear": true}
	var roll_query := DashgearRollProbe.new()

	func is_equipped(item_id: String) -> bool:
		return equipped_items.has(item_id)


class DashgearRollProbe:
	extends RefCounted

	func get_equipped_roll_value(
		_runtime: Object,
		_item_id: String,
		roll_key: String
	) -> float:
		return 50.0 if roll_key == "dash_distance_pct" else 0.0

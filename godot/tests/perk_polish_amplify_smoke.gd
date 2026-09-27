extends SceneTree

const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")
const PerkConversionValues := preload("res://scripts/characters/perk_conversion_values.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkProgression := preload("res://scripts/characters/runtime_perk_progression.gd")
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const RuntimePerkOverflowDescriptions := preload("res://scripts/characters/runtime_perk_overflow_descriptions.gd")
const SmasherDashState := preload("res://scripts/characters/smasher_dash_state.gd")
const CharacterInfoOverlayPerkPresenter := preload("res://scripts/hud/character_info_overlay_perk_presenter.gd")
const RuntimePerkOverlayRenderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const EXPECTED_POLISH_RENDERABLE_IDS := [
	"dash_lightweight",
	"dash_module_control",
	"dash_jump",
	"dash_acceleration",
	"dash_spirit",
	"item_luck",
	"item_cooldown_mastery",
	"item_gauge_mastery",
	"item_caffeine",
	"common_swiftness",
	"common_bulk_up",
	"training_mastery",
	"common_training",
	"perk_boost_charge",
	"combo_amplifier_chip", # d86e4c226b: approved Polish amplification of 축뢰심법.
]

var _failures: Array[String] = []


func _init() -> void:
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	PerkConversionFlags.debug_set_enabled(false)
	_verify_catalog_wording()
	_verify_amplifiable_set_contract()
	_verify_flag_on_common_dash_amplify()
	_verify_exclusions()
	_verify_effective_level_and_polish_stack()
	_verify_polish_delta_display_surfaces()
	_verify_zero_level_noop()
	_verify_all_converted_numeric_values_amplify()
	_verify_flag_off_legacy_roll_and_bonus_paths()
	PerkConversionFlags.debug_set_enabled(false)
	LanguageSettings.set_test_locale_override("")
	if not _failures.is_empty():
		quit(1)
		return
	print("perk_polish_amplify_smoke: ok")
	quit(0)


func _verify_catalog_wording() -> void:
	var catalog := RuntimePerkCatalog.new()
	var data: Dictionary = catalog.get_perk_data("item_polish")
	_expect(not data.is_empty(), "item_polish should stay registered")
	var descriptions: Dictionary = data.get("descriptions", {})
	var max_level: int = int(data.get("max_level", 0))
	_expect(max_level == RuntimePerkProgression.AUTHORED_MAX_LEVEL, "Polish catalog cap should match the progression authority")
	_expect(descriptions.size() == max_level, "Polish catalog should describe every authored level")
	for level in range(1, max_level + 1):
		var expected_percent := int(floor(RuntimePerkProgression.get_value("item_polish", "general_amplify", level) * 100.0 + 0.5001))
		_expect(str(descriptions.get(level, "")).find("%d%%" % expected_percent) >= 0, "Polish Lv.%d text should match the authored amplifier" % level)
	_expect(str(data.get("detail", "")) == "보유한 일반 무공의 수치 효과가 모두 강해집니다. 횟수나 슬롯처럼 개수로 정해진 값은 그대로입니다.", "Polish must show the approved body")
	_expect(not str(data.get("detail", "")).begins_with("개광결로"), "Polish must remove the old self-naming body")
	_expect(str(data.get("fine_print", "")) == "대상은 성급이 있는 일반 무공입니다. 해금·활성 여부 같은 구조값은 바뀌지 않습니다.", "Polish structural exception must move to the tooltip")


func _verify_amplifiable_set_contract() -> void:
	var amplifiable_ids: Dictionary = RuntimePerkState.PERK_POLISH_AMPLIFIABLE_BONUS_IDS
	_expect(amplifiable_ids.size() == EXPECTED_POLISH_RENDERABLE_IDS.size(), "amplifiable set must not outgrow the ids whose Polish delta fits the offer-card contract")
	for id_value in EXPECTED_POLISH_RENDERABLE_IDS:
		_expect(bool(amplifiable_ids.get(str(id_value), false)), "P1 amplifiable set should include %s" % str(id_value))
	var excluded_ids := [
		"common_expansion",
		"dash_amplification",
		"perk_laurel_shield",
		"item_polish",
		"item_recycle",
	]
	for id_value in excluded_ids:
		_expect(not bool(amplifiable_ids.get(str(id_value), false)), "P1 amplifiable set should exclude %s" % str(id_value))


func _verify_flag_on_common_dash_amplify() -> void:
	PerkConversionFlags.debug_set_enabled(true)
	var state := RuntimePerkState.new()
	var polish_level := _catalog_max_level("item_polish")
	var polish_multiplier := 1.0 + RuntimePerkProgression.get_value("item_polish", "general_amplify", polish_level)
	state.runtime_skill_levels["item_polish"] = polish_level
	state.runtime_skill_levels["common_swiftness"] = 2
	state.runtime_skill_levels["dash_lightweight"] = 1
	_expect_close(state._get_perk_amplify_multiplier("common_swiftness"), polish_multiplier, "max Polish should expose the authored common multiplier")
	_expect_close(state.get_runtime_skill_bonus("common_swiftness"), 0.12 * polish_multiplier, "max Polish should amplify common_swiftness")
	_expect_close(state.get_runtime_skill_bonus("dash_lightweight"), 0.12 * polish_multiplier, "max Polish should amplify dash_lightweight")


func _verify_exclusions() -> void:
	PerkConversionFlags.debug_set_enabled(true)
	var state := RuntimePerkState.new()
	var polish_level := _catalog_max_level("item_polish")
	var laurel_level := _catalog_max_level("perk_laurel_shield")
	state.runtime_skill_levels["item_polish"] = polish_level
	state.runtime_skill_levels["common_expansion"] = 2
	state.runtime_skill_levels["dash_amplification"] = 3
	state.runtime_skill_levels["perk_laurel_shield"] = laurel_level
	state.runtime_skill_levels["item_recycle"] = 2
	_expect_close(state.get_runtime_skill_bonus("item_polish"), RuntimePerkProgression.get_value("item_polish", "mythic_roll_bonus", polish_level), "Polish must not amplify itself")
	_expect_close(state.get_runtime_skill_bonus("common_expansion"), 0.0, "flag-ON Expansion should not expose the legacy accessory-slot bonus")
	_expect_close(state.get_runtime_skill_bonus("dash_amplification"), 3.0, "dash-token count should not be amplified")
	_expect_close(state.get_runtime_skill_bonus("perk_laurel_shield"), RuntimePerkProgression.get_value("perk_laurel_shield", "leaf_count", laurel_level), "laurel leaf count should not be amplified")
	_expect_close(state.get_runtime_skill_bonus("item_recycle"), RuntimePerkProgression.get_value("item_recycle", "retain_chance", 2), "economy/preservation chance should not be amplified in P1")


func _verify_effective_level_and_polish_stack() -> void:
	PerkConversionFlags.debug_set_enabled(true)
	var state := RuntimePerkState.new()
	var polish_level := _catalog_max_level("item_polish")
	state.runtime_skill_levels["item_polish"] = polish_level
	state.runtime_skill_levels["common_swiftness"] = 2
	_expect(state.set_item_perk_level_bonus(2), "test setup should set effective-level bonus")
	_expect(int(state.get_runtime_skill_level("common_swiftness")) == 4, "effective-level bonus should still raise the target perk level")
	var effective_polish_level := polish_level + 2
	var polish_multiplier := 1.0 + RuntimePerkProgression.get_value("item_polish", "general_amplify", effective_polish_level)
	_expect_close(state._get_perk_amplify_multiplier("common_swiftness"), polish_multiplier, "Polish amplifier should keep scaling above the authored cap")
	_expect_close(state.get_runtime_skill_bonus("common_swiftness"), 0.24 * polish_multiplier, "effective-level Polish should multiply the effective-level target output")


func _verify_polish_delta_display_surfaces() -> void:
	PerkConversionFlags.debug_set_enabled(true)
	var catalog := RuntimePerkCatalog.new()
	var state := RuntimePerkState.new()
	var polish_level := _catalog_max_level("item_polish")
	var polish_ratio := RuntimePerkProgression.get_value("item_polish", "general_amplify", polish_level)
	var polish_multiplier := 1.0 + polish_ratio
	state.runtime_skill_levels = {
		"item_polish": polish_level,
		"common_swiftness": 2,
		"dash_acceleration": 1,
		"item_gauge_mastery": 1,
	}
	_expect_close(state.get_perk_amplify_multiplier("common_swiftness"), polish_multiplier, "public Polish multiplier should match the gameplay multiplier")
	_expect(state.has_method("get_runtime_skill_bonus_before_fusion"), "runtime should expose the canonical pre-fusion bonus facade")
	_expect_close(state.get_runtime_skill_bonus_before_fusion("common_swiftness"), 0.12 * polish_multiplier, "pre-fusion facade should retain the live Polish multiplier")

	var swiftness: Dictionary = catalog.get_perk_data("common_swiftness")
	var swiftness_text: String = RuntimePerkOverflowDescriptions.resolve_stats_text_with_polish(
		"common_swiftness",
		swiftness.get("descriptions", {}),
		2,
		state
	)
	var swiftness_expected := "이동속도 12%% (+%s%%) 증가" % _format_number(12.0 * polish_ratio)
	_expect(swiftness_text == swiftness_expected, "Polish delta should annotate the exact swiftness gain: %s" % swiftness_text)
	var swiftness_status_text: String = RuntimePerkOverflowDescriptions.append_polish_status(
		swiftness_text,
		"common_swiftness",
		state
	)
	_expect(
		swiftness_status_text == "%s, 개광결 +%s%% 적용" % [swiftness_expected, _format_number(polish_ratio * 100.0)],
		"owned Mugong tooltip should name the live Polish multiplier: %s" % swiftness_status_text
	)

	var acceleration: Dictionary = catalog.get_perk_data("dash_acceleration")
	var acceleration_text: String = RuntimePerkOverflowDescriptions.resolve_stats_text_with_polish(
		"dash_acceleration",
		acceleration.get("descriptions", {}),
		1,
		state
	)
	var acceleration_height := RuntimePerkProgression.get_value("dash_acceleration", "vertical_scale_bonus", 1) * 100.0
	var acceleration_width := RuntimePerkProgression.get_value("dash_acceleration", "horizontal_scale_bonus", 1) * 100.0
	var acceleration_expected := "활주시 몸집 세로 %s%% (+%s%%)·가로 %s%% (+%s%%) 증가" % [
		_format_number(acceleration_height),
		_format_number(acceleration_height * polish_ratio),
		_format_number(acceleration_width),
		_format_number(acceleration_width * polish_ratio),
	]
	_expect(
		acceleration_text == acceleration_expected,
		"Polish delta should annotate both dash-acceleration lanes: %s" % acceleration_text
	)

	var gauge: Dictionary = catalog.get_perk_data("item_gauge_mastery")
	var gauge_text: String = RuntimePerkOverflowDescriptions.resolve_stats_text_with_polish(
		"item_gauge_mastery",
		gauge.get("descriptions", {}),
		1,
		state
	)
	var gauge_value := RuntimePerkProgression.get_value("item_gauge_mastery", "gauge_gain", 1)
	var gauge_expected := "액티브 사용시 기력 +%s (+%s)" % [_format_number(gauge_value), _format_number(gauge_value * polish_ratio)]
	_expect(gauge_text == gauge_expected, "unitless Polish delta should not invent a percent unit: %s" % gauge_text)

	var cap_state := RuntimePerkState.new()
	var boost_charge_level := _catalog_max_level("perk_boost_charge")
	var overflow_bonus := 7
	var effective_boost_charge_level := boost_charge_level + overflow_bonus
	cap_state.runtime_skill_levels = {"item_polish": polish_level, "perk_boost_charge": boost_charge_level}
	_expect(cap_state.set_item_perk_level_bonus(overflow_bonus), "test setup should raise Energy-Gathering Art above its authored cap")
	var boost_charge: Dictionary = catalog.get_perk_data("perk_boost_charge")
	var boost_charge_text: String = RuntimePerkOverflowDescriptions.resolve_stats_text_with_polish(
		"perk_boost_charge",
		boost_charge.get("descriptions", {}),
		effective_boost_charge_level,
		cap_state
	)
	var boost_charge_base := RuntimePerkProgression.get_value("perk_boost_charge", "trigger_chance_pct", effective_boost_charge_level)
	var effective_polish_ratio := RuntimePerkProgression.get_value("item_polish", "general_amplify", polish_level + overflow_bonus)
	var raw_boost_charge_delta := boost_charge_base * effective_polish_ratio
	var expected_boost_charge_delta := minf(100.0, boost_charge_base + raw_boost_charge_delta) - boost_charge_base
	var gameplay_dash_state := SmasherDashState.new()
	var gameplay_boost_charge_chance := float(gameplay_dash_state.call("_get_boost_charge_chance_pct", cap_state, null))
	_expect_close(gameplay_boost_charge_chance, 100.0, "Energy-Gathering Art should keep the production gameplay clamp at 100%")
	_expect(boost_charge_text.find("(+%s%%)" % _format_number(expected_boost_charge_delta)) >= 0, "overflow Polish delta should expose only the realizable gain before the gameplay 100%% cap: %s" % boost_charge_text)
	_expect(boost_charge_text.find("(+%s%%)" % _format_number(raw_boost_charge_delta)) < 0, "overflow Polish delta must not advertise gain discarded by the gameplay 100%% cap: %s" % boost_charge_text)

	var excluded: Dictionary = catalog.get_perk_data("dash_amplification")
	var excluded_text: String = RuntimePerkOverflowDescriptions.resolve_stats_text_with_polish(
		"dash_amplification",
		excluded.get("descriptions", {}),
		1,
		state
	)
	_expect(excluded_text == "최대 활주 횟수 +1", "count perks excluded from Polish must not gain a delta suffix: %s" % excluded_text)
	var excluded_status_text: String = RuntimePerkOverflowDescriptions.append_polish_status(
		excluded_text,
		"dash_amplification",
		state
	)
	_expect(
		excluded_status_text == "최대 활주 횟수 +1, 개광결 미적용 · 대상 제외",
		"excluded count Mugong should explain why no Polish delta appears: %s" % excluded_status_text
	)

	var polish: Dictionary = catalog.get_perk_data("item_polish")
	var polish_text: String = RuntimePerkOverflowDescriptions.resolve_stats_text_with_polish(
		"item_polish",
		polish.get("descriptions", {}),
		polish_level,
		state
	)
	var polish_status_text: String = RuntimePerkOverflowDescriptions.append_polish_status(
		polish_text,
		"item_polish",
		state
	)
	_expect(
		polish_status_text == "%s, 현재 적용 대상 3개" % str((polish.get("descriptions", {}) as Dictionary).get(polish_level, "")),
		"Polish tooltip should summarize the number of currently affected Mugong: %s" % polish_status_text
	)
	var excluded_only_state := RuntimePerkState.new()
	excluded_only_state.runtime_skill_levels = {
		"item_polish": 1,
		"dash_amplification": 2,
		"downtown_treasure_map": 1,
	}
	var no_target_status: String = RuntimePerkOverflowDescriptions.append_polish_status(
		str((polish.get("descriptions", {}) as Dictionary).get(1, "")),
		"item_polish",
		excluded_only_state
	)
	_expect(
		no_target_status == "%s, 현재 적용 대상 없음" % str((polish.get("descriptions", {}) as Dictionary).get(1, "")),
		"Polish tooltip should make an excluded-only loadout explicit: %s" % no_target_status
	)

	var acquired: Array = CharacterInfoOverlayPerkPresenter.build_acquired_perks(
		state.runtime_skill_levels,
		catalog,
		state,
		null,
		{},
		[],
		Color.WHITE,
		Color.WHITE
	)
	var acquired_swiftness: Dictionary = {}
	var acquired_polish: Dictionary = {}
	for perk_value: Variant in acquired:
		if not (perk_value is Dictionary):
			continue
		var acquired_id: String = str((perk_value as Dictionary).get("id", ""))
		if acquired_id == "common_swiftness":
			acquired_swiftness = perk_value as Dictionary
		elif acquired_id == "item_polish":
			acquired_polish = perk_value as Dictionary
	_expect(str(acquired_swiftness.get("description", "")) == swiftness_status_text, "TAB perk tooltip should expose both the Polish delta and application status")
	_expect(str(acquired_polish.get("description", "")) == polish_status_text, "TAB Polish tooltip should expose its current target count")
	var visible_status_entries: Array = CharacterInfoOverlayPerkPresenter.build_perk_stat_entries(
		str(acquired_swiftness.get("description", "")),
		str(acquired_swiftness.get("detail", ""))
	)
	_expect(visible_status_entries.size() == 2, "TAB tooltip should render the Polish status as its own right-panel row")
	if visible_status_entries.size() == 2:
		_expect(str((visible_status_entries[1] as Dictionary).get("text", "")) == "개광결 +%s%% 적용" % _format_number(polish_ratio * 100.0), "TAB tooltip Polish row text should stay explicit")

	var renderer := RuntimePerkOverlayRenderer.new()
	swiftness["id"] = "common_swiftness"
	swiftness["level"] = 2
	_expect(renderer._perk_stats_for_level(swiftness, state) == swiftness_status_text, "owned-perk status tooltip should expose both the Polish delta and application status")
	for perk_id_value: Variant in EXPECTED_POLISH_RENDERABLE_IDS:
		var perk_id := str(perk_id_value)
		var perk_data: Dictionary = catalog.get_perk_data(perk_id)
		var max_level: int = int(perk_data.get("max_level", 5))
		var max_text: String = RuntimePerkOverflowDescriptions.resolve_stats_text_with_polish(
			perk_id,
			perk_data.get("descriptions", {}),
			max_level,
			state
		)
		_expect(max_text.find("(+") >= 0, "every Polish-eligible perk should expose its added value: %s -> %s" % [perk_id, max_text])
		var full_lines: Array = renderer._wrap_text_px(max_text, 16, 230.0, 99)
		_expect(full_lines.size() <= 3, "max-invested Polish text must fit the offer card's 3-line budget: %s -> %s" % [perk_id, str(full_lines)])

	# Fractional first-rank values and effective overflow are wider than the
	# authored maximum. Keep all four combo values visible within the same card.
	for combo_level in [1, 3, 5, 12]:
		var combo_text := RuntimePerkOverflowDescriptions.resolve_stats_text_with_polish(
			"combo_amplifier_chip", catalog.get_perk_data("combo_amplifier_chip").descriptions, combo_level, state)
		_expect(renderer._wrap_text_px(combo_text, 16, 230.0, 99).size() <= 3, "combo rank %d must fit three visible rows" % combo_level)
		for lane: String in ["drive_speed_bonus", "smash_speed_bonus", "drive_curve_bonus", "initial_boost_decay_reduction"]:
			var value := RuntimePerkProgression.get_value("combo_amplifier_chip", lane, combo_level) * 100.0
			_expect(combo_text.contains(_format_number(value) + "%"), "combo row must retain %s at rank %d" % [lane, combo_level])

	var choice: Dictionary = swiftness.duplicate(true)
	choice["current_level"] = 1
	choice["next_level"] = 2
	choice["description"] = "이동속도 12% 증가"
	renderer._ensure_card_desc_cache([choice], 250.0, state)
	var first_offer_text: String = _cached_offer_accent_text(renderer)
	_expect(first_offer_text.find("(+%s%%)" % _format_number(12.0 * polish_ratio)) >= 0, "perk offer card should show the current Polish delta: %s" % first_offer_text)
	_expect(first_offer_text.find("개광결 +") < 0, "narrow offer cards should not duplicate the owned-tooltip Polish status row: %s" % first_offer_text)
	var overflow_polish_level := polish_level + 1
	var overflow_polish_ratio := RuntimePerkProgression.get_value("item_polish", "general_amplify", overflow_polish_level)
	state.runtime_skill_levels["item_polish"] = overflow_polish_level
	renderer._ensure_card_desc_cache([choice], 250.0, state)
	var refreshed_offer_text: String = _cached_offer_accent_text(renderer)
	_expect(refreshed_offer_text.find("(+%s%%)" % _format_number(12.0 * overflow_polish_ratio)) >= 0, "perk offer cache should refresh when the Polish multiplier changes: %s" % refreshed_offer_text)


func _cached_offer_accent_text(renderer: Object) -> String:
	var cache_value: Variant = renderer.get("_card_desc_cache")
	if not (cache_value is Array) or (cache_value as Array).is_empty():
		return ""
	var first_value: Variant = (cache_value as Array)[0]
	if not (first_value is Dictionary):
		return ""
	# MC-D: the offered numeric line is the emphasized rank row of the hover
	# variant (the rest face shows only the friendly detail).
	var hover: Dictionary = (first_value as Dictionary).get("hover", {}) if (first_value as Dictionary).get("hover", {}) is Dictionary else {}
	var lines: Array = hover.get("lines", []) if hover.get("lines", []) is Array else []
	var text := ""
	for index_value: Variant in hover.get("offered_line_indices", []):
		var index := int(index_value)
		if index < 0 or index >= lines.size():
			continue
		if text != "":
			text += " "
		text += str(lines[index])
	return text


func _verify_zero_level_noop() -> void:
	PerkConversionFlags.debug_set_enabled(true)
	var state := RuntimePerkState.new()
	state.runtime_skill_levels["item_polish"] = 0
	state.runtime_skill_levels["common_swiftness"] = 2
	_expect_close(state._get_perk_amplify_multiplier("common_swiftness"), 1.0, "Lv.0 Polish should not amplify")
	_expect_close(state.get_runtime_skill_bonus("common_swiftness"), 0.12, "Lv.0 Polish should leave common_swiftness unchanged")


func _verify_all_converted_numeric_values_amplify() -> void:
	PerkConversionFlags.debug_set_enabled(true)
	var state := RuntimePerkState.new()
	state.runtime_skill_levels = {
		"item_polish": 2,
		"dowsing_goggles": 1,
		"gold_digger": 1,
		"soul_burst": 1,
		"sensor": 1,
		"shrapnel_armor": 1,
	}
	_expect_close(state.get_perk_amplify_multiplier("dowsing_goggles"), 1.145, "converted Mugong should receive the canonical Lv.2 Polish multiplier")
	_expect_close(PerkConversionValues.get_value("dowsing_goggles", "bonus_perk_chance", 1, state), 45.8, "Polish should raise Tianan Art choice chance")
	_expect_close(PerkConversionValues.get_value("dowsing_goggles", "fusion_rare_slot_bonus_pct", 1, state), 5.725, "Polish should raise Tianan Art rare-slot chance")
	_expect_close(PerkConversionValues.get_value("dowsing_goggles", "fusion_byproduct_count_shift_pct", 1, state), 6.87, "Polish should raise Tianan Art multi-result share")
	_expect_close(PerkConversionValues.get_value("gold_digger", "gold_bonus_pct", 1, state), 14.0 * 1.145, "Polish should raise Chwigeum Art gold and vigor gain")
	_expect_close(PerkConversionValues.get_value("soul_burst", "soul_burst_gauge_cost", 1, state), 166.0 / 1.145, "Polish should improve lower-is-better cost lanes")
	_expect_close(PerkConversionValues.get_value("sensor", "auto_dash_cooldown_sec", 1, state), 29.0 / 1.145, "Polish should improve lower-is-better cooldown lanes")
	_expect_close(PerkConversionValues.get_value("sensor", "auto_dash_token_count", 1, state), 1.0, "Polish should preserve integer count structure")
	_expect_close(PerkConversionValues.get_value("shrapnel_armor", "shard_count", 1, state), 2.0, "Polish should preserve shard-count structure")
	var scalable_lane_count := 0
	for perk_id_value: Variant in PerkConversionValues.CONVERTED_PERK_VALUES.keys():
		var perk_id := str(perk_id_value)
		var option_table: Dictionary = PerkConversionValues.CONVERTED_PERK_VALUES[perk_id_value]
		for option_key_value: Variant in option_table.keys():
			var option_key := str(option_key_value)
			var base_value := PerkConversionValues.get_value(perk_id, option_key, 1)
			var polished_value := PerkConversionValues.get_value(perk_id, option_key, 1, state)
			if not PerkConversionValues.is_polish_amplifiable_option(perk_id, option_key):
				_expect_close(polished_value, base_value, "structural converted lane must stay unchanged: %s.%s" % [perk_id, option_key])
				continue
			scalable_lane_count += 1
			if PerkConversionValues.is_lower_value_better(perk_id, option_key):
				_expect(polished_value < base_value, "Polish must improve every lower-is-better lane: %s.%s" % [perk_id, option_key])
			else:
				_expect(polished_value > base_value, "Polish must improve every higher-is-better lane: %s.%s" % [perk_id, option_key])
	_expect(scalable_lane_count >= 39, "converted Polish coverage should include every current scalable lane")

	var catalog := RuntimePerkCatalog.new()
	var dowsing: Dictionary = catalog.get_perk_data("dowsing_goggles")
	var dowsing_text := RuntimePerkOverflowDescriptions.resolve_stats_text_with_polish(
		"dowsing_goggles",
		dowsing.get("descriptions", {}),
		1,
		state
	)
	_expect(
		dowsing_text == "무공 선택지 보너스 발동 확률 40 (+5.8)%, 합일 희귀 슬롯 확률 +5 (+0.72)%p, 상승무공 1개 비중 6 (+0.87)%p를 2개와 3개로 이동",
		"converted Mugong tooltip should expose every Polish delta: %s" % dowsing_text
	)
	_expect(
		RuntimePerkOverflowDescriptions.get_polish_status_text("gold_digger", state) == "개광결 +14.5% 적용",
		"converted owned-Mugong tooltip should mark Polish as applied"
	)


func _verify_flag_off_legacy_roll_and_bonus_paths() -> void:
	PerkConversionFlags.debug_set_enabled(false)
	var state := RuntimePerkState.new()
	var polish_level := _catalog_max_level("item_polish")
	state.runtime_skill_levels["item_polish"] = polish_level
	state.runtime_skill_levels["common_swiftness"] = 2
	_expect_close(state._get_perk_amplify_multiplier("common_swiftness"), 1.0, "flag-OFF should disable the new amplifier")
	_expect_close(state.get_runtime_skill_bonus("common_swiftness"), 0.12, "flag-OFF common_swiftness should stay legacy")
	_expect(state.set_item_perk_level_bonus(1), "test setup should set legacy effective Polish bonus")
	var effective_polish_level := polish_level + 1
	_expect(int(state.get_runtime_skill_level("item_polish")) == effective_polish_level, "legacy Polish effective level should still overcap")
	_expect_close(state.get_effective_polish_multiplier(), 1.0 + RuntimePerkProgression.get_value("item_polish", "mythic_roll_bonus", effective_polish_level), "flag-OFF effective item-roll Polish multiplier should follow progression")
	_expect_close(state.get_base_polish_multiplier(), 1.0 + RuntimePerkProgression.get_value("item_polish", "mythic_roll_bonus", polish_level), "flag-OFF base item-roll Polish multiplier should ignore effective bonuses")


func _catalog_max_level(perk_id: String) -> int:
	return int(RuntimePerkCatalog.new().get_perk_data(perk_id).get("max_level", 0))


func _format_number(value: float) -> String:
	var rounded := roundf(value * 100.0) / 100.0
	if is_equal_approx(rounded, roundf(rounded)):
		return str(int(roundf(rounded)))
	var rendered := "%.2f" % rounded
	while rendered.ends_with("0"):
		rendered = rendered.left(-1)
	return rendered


func _expect_close(actual: float, expected: float, message: String) -> void:
	_expect(abs(actual - expected) <= 0.0001, "%s: got %.6f expected %.6f" % [message, actual, expected])


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failures.append(message)
	push_error(message)

extends SceneTree

# Seals the loading-screen gameplay-tip system:
#   - every supported language stays index-aligned and the SAME length as the
#     Korean base (localization-sync contract; a dropped translation fails here)
#   - no tip entry is left blank
#   - the "TIP" label prefix exists for every language and formatting is correct
#   - the basic/advanced tier partition exactly covers every tip (no orphan,
#     no overlap) and league ids map to the right tier
#   - character control tips stay key-aligned across all 7 languages, runtime
#     aliases (soldier/baltor) normalize, and the character adds exactly one
#     rotation slot
#   - slot_for_elapsed rotates and wraps correctly (incl. negative-safe)

const BattleLoadingTips := preload("res://scripts/core/battle_loading_tips.gd")
const BattleLoadingRuleModeResolver := preload("res://scripts/core/battle_loading_rule_mode_resolver.gd")
const EmberLocalization := preload("res://scripts/tower_ascent/ember_localization.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkProgression := preload("res://scripts/characters/runtime_perk_progression.gd")

var _failures: Array[String] = []


func _init() -> void:
	_verify_tip_count()
	_verify_language_parity_and_non_blank()
	_verify_localization_actually_differs()
	_verify_labels_present()
	_verify_format_tip()
	_verify_mugong_max_level_copy()
	_verify_tier_partition()
	_verify_tier_league_mapping()
	_verify_guardian_tip_semantics()
	_verify_current_rule_copy()
	_verify_rule_mode_resolver()
	_verify_grip_specific_controls()
	_verify_character_tips()
	_verify_character_rotation()
	_verify_slot_rotation()

	if _failures.is_empty():
		print("battle_loading_tips_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_tip_count() -> void:
	_expect(BattleLoadingTips.get_tip_count() > 0, "there should be at least one loading tip")


func _verify_language_parity_and_non_blank() -> void:
	var base_count: int = BattleLoadingTips.get_tip_count()
	for language in LanguageSettings.SUPPORTED_LANGUAGES:
		var tips: Array = BattleLoadingTips.tips_for_language(str(language))
		_expect(
			tips.size() == base_count,
			"language '%s' should have %d tips (localization parity), got %d" % [language, base_count, tips.size()]
		)
		for i in range(tips.size()):
			_expect(
				str(tips[i]).strip_edges() != "",
				"language '%s' tip #%d should not be blank" % [language, i]
			)


func _verify_localization_actually_differs() -> void:
	# Guard against an English (or other) array accidentally left as a copy of Korean.
	_expect(
		BattleLoadingTips.tip_text_for_language(0, "en") != BattleLoadingTips.tip_text_for_language(0, "ko"),
		"English tip #0 should be an actual translation, not the Korean string"
	)
	_expect(
		BattleLoadingTips.tip_text_for_language(0, "ja") != BattleLoadingTips.tip_text_for_language(0, "ko"),
		"Japanese tip #0 should be an actual translation, not the Korean string"
	)


func _verify_labels_present() -> void:
	for language in LanguageSettings.SUPPORTED_LANGUAGES:
		_expect(
			BattleLoadingTips.label_for_language(str(language)).strip_edges() != "",
			"language '%s' should have a non-blank TIP label" % language
		)


func _verify_format_tip() -> void:
	var en := BattleLoadingTips.format_tip_for_language(0, "en")
	_expect(en.begins_with("TIP: "), "English formatted tip should start with the 'TIP: ' label, got '%s'" % en)
	_expect(
		en.ends_with(BattleLoadingTips.tip_text_for_language(0, "en")),
		"English formatted tip should end with the tip text"
	)
	var ko := BattleLoadingTips.format_tip_for_language(0, "ko")
	_expect(ko.begins_with("도움말: "), "Korean formatted tip should start with the '도움말: ' label, got '%s'" % ko)


func _verify_mugong_max_level_copy() -> void:
	var catalog_data: Dictionary = RuntimePerkCatalog.new().get_all_perk_data()
	var max_level := RuntimePerkProgression.get_catalog_mugong_max_level(catalog_data)
	_expect(max_level == 3, "loading-tip Mugong catalog max should currently be 3")
	for language in LanguageSettings.SUPPORTED_LANGUAGES:
		var tip := BattleLoadingTips.tip_text_for_language(21, str(language), catalog_data)
		_expect(tip.contains(str(max_level)), "language '%s' max-rank tip should follow catalog level %d" % [language, max_level])
		_expect(not tip.contains(BattleLoadingTips.MUGONG_MAX_LEVEL_TOKEN), "language '%s' max-rank tip should not leak its token" % language)


func _verify_tier_partition() -> void:
	var count: int = BattleLoadingTips.get_tip_count()
	var basic: Array = BattleLoadingTips.BASIC_TIP_INDICES
	var advanced: Array = BattleLoadingTips.ADVANCED_TIP_INDICES
	var seen := {}
	for index_value in basic + advanced:
		var index := int(index_value)
		_expect(index >= 0 and index < count, "tier index %d should be inside 0..%d" % [index, count - 1])
		_expect(not seen.has(index), "tip index %d should belong to exactly one tier" % index)
		seen[index] = true
	_expect(
		seen.size() == count,
		"tier partition should cover every tip: covered %d of %d" % [seen.size(), count]
	)
	_expect(basic.size() > 0, "basic tier should have at least one tip")
	_expect(advanced.size() > 0, "advanced tier should have at least one tip")
	_expect(
		BattleLoadingTips.get_tier_tip_count(BattleLoadingTips.TIER_BASIC) == basic.size(),
		"basic tier tip count should match its index list"
	)


func _verify_tier_league_mapping() -> void:
	_expect(
		BattleLoadingTips.tier_for_league("junior") == BattleLoadingTips.TIER_BASIC,
		"수련(junior) league should show the basic tip tier"
	)
	_expect(
		BattleLoadingTips.tier_for_league("champion") == BattleLoadingTips.TIER_ADVANCED,
		"격전(champion) league should show the advanced tip tier"
	)
	_expect(
		BattleLoadingTips.tier_for_league("limit") == BattleLoadingTips.TIER_ADVANCED,
		"극한(limit) league should show the advanced tip tier"
	)
	_expect(
		BattleLoadingTips.tier_for_league("mythic") == BattleLoadingTips.TIER_ADVANCED,
		"초월(mythic) league should show the advanced tip tier"
	)
	# Tier tips must resolve to actual formatted text for both tiers.
	_expect(
		BattleLoadingTips.format_tier_tip(BattleLoadingTips.TIER_BASIC, 0).contains(": "),
		"basic tier slot 0 should format to a labeled tip"
	)
	_expect(
		BattleLoadingTips.format_tier_tip(BattleLoadingTips.TIER_ADVANCED, 0).contains(": "),
		"advanced tier slot 0 should format to a labeled tip"
	)


func _verify_guardian_tip_semantics() -> void:
	var basic_index: int = BattleLoadingTips.GUARDIAN_BASIC_TIP_INDEX
	var duration_index: int = BattleLoadingTips.GUARDIAN_DURATION_TIP_INDEX
	var advanced_index: int = BattleLoadingTips.GUARDIAN_ADVANCED_TIP_INDEX
	var carryover_markers := {
		LanguageSettings.LANGUAGE_KOREAN: ["이월", "전량 회복"],
		LanguageSettings.LANGUAGE_ENGLISH: ["carries over", "refills on stage advance"],
		LanguageSettings.LANGUAGE_CHINESE: ["保留剩余生命力", "推进关卡时回满"],
		LanguageSettings.LANGUAGE_JAPANESE: ["残りの生命力を引き継ぐ", "ステージ進行で全回復"],
		LanguageSettings.LANGUAGE_SPANISH: ["se conserva al cambiar de fase", "se rellena al avanzar de fase"],
		LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL: ["é mantida ao mudar de fase", "enche ao avançar de fase"],
		LanguageSettings.LANGUAGE_RUSSIAN: ["переносится между этапами", "полностью заполняется при переходе этапа"],
	}
	_expect(BattleLoadingTips.BASIC_TIP_INDICES.has(basic_index), "guardian summon controls should be in the basic tier")
	_expect(BattleLoadingTips.ADVANCED_TIP_INDICES.has(duration_index), "guardian duration flow should be in the advanced tier")
	_expect(BattleLoadingTips.ADVANCED_TIP_INDICES.has(advanced_index), "guardian duration rules should be in the advanced tier")
	for language in LanguageSettings.SUPPORTED_LANGUAGES:
		var basic_text := BattleLoadingTips.tip_text_for_language(basic_index, str(language))
		var duration_text := BattleLoadingTips.tip_text_for_language(duration_index, str(language))
		var advanced_text := BattleLoadingTips.tip_text_for_language(advanced_index, str(language))
		var markers: Array = carryover_markers.get(language, []) as Array
		_expect(basic_text.contains("Ctrl"), "language '%s' guardian control tip should name Ctrl" % language)
		_expect(basic_text.contains("R3"), "language '%s' guardian control tip should name R3" % language)
		_expect(basic_text.contains("6"), "language '%s' guardian control tip should name the 6-second stow gate" % language)
		_expect(advanced_text.contains("30"), "language '%s' guardian duration tip should name the 30-percent resummon gate" % language)
		_expect(advanced_text.contains("Ctrl"), "language '%s' guardian resummon tip should name Ctrl" % language)
		_expect(advanced_text.contains("R3"), "language '%s' guardian resummon tip should name R3" % language)
		_expect(
			markers.size() == 2
			and duration_text.contains(str(markers[0]))
			and not duration_text.contains(str(markers[1])),
			"language '%s' guardian vitality tip must describe carryover and remove the old full-refill claim"
			% language
		)
	var ko_basic := BattleLoadingTips.tip_text_for_language(basic_index, "ko")
	var ko_duration := BattleLoadingTips.tip_text_for_language(duration_index, "ko")
	var ko_advanced := BattleLoadingTips.tip_text_for_language(advanced_index, "ko")
	_expect(ko_basic.contains("자동으로 합류"), "Korean guardian tip should explain the automatic first summon")
	_expect(ko_advanced.contains("자동 수납"), "Korean guardian duration tip should explain zero-duration auto-stow")
	_expect(ko_duration.contains("소환 중") and ko_duration.contains("수납 중"), "Korean guardian duration tip should explain drain and recovery states")
	_expect(ko_duration.contains("스테이지") and ko_duration.contains("이월"), "Korean guardian duration tip should explain stage carryover")
	_expect(BattleLoadingTips.tip_text_for_language(21, "ko").contains("유효 경지"), "Korean Mugong tip should explain effective levels above the direct catalog cap")


# 2026-09-14 copy audit: every production battle is a Tower Ascent ember
# battle and passive/mythic items are converted to Mugong, so the tips must
# describe the ember win/loss rule, tower Muhon / 금화 sinks, Supreme Mugong,
# the 2-4 hatch-hit egg, and the current active-slot growth sources. The
# ember rule copy lives in the tips themselves; no runtime flag rewrites it.
func _verify_current_rule_copy() -> void:
	var legacy_score_markers := {
		LanguageSettings.LANGUAGE_KOREAN: ["7점", "기회의 보석"],
		LanguageSettings.LANGUAGE_ENGLISH: ["7 points", "Chance Gems"],
		LanguageSettings.LANGUAGE_CHINESE: ["7 分", "机会宝石"],
		LanguageSettings.LANGUAGE_JAPANESE: ["7点", "チャンスの宝石"],
		LanguageSettings.LANGUAGE_SPANISH: ["7 puntos", "Gemas de Oportunidad"],
		LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL: ["7 pontos", "Gemas da Chance"],
		LanguageSettings.LANGUAGE_RUSSIAN: ["7 очков", "камни шанса"],
	}
	for language in LanguageSettings.SUPPORTED_LANGUAGES:
		var locale := str(language)
		var ember_word: String = EmberLocalization.text(0, locale).to_lower()
		_expect(ember_word != "", "language '%s' should have an ember term" % locale)
		var chance_gem_marker := str((legacy_score_markers.get(language, ["", ""]) as Array)[1])
		for index_value in BattleLoadingTips.CLASSIC_RULE_TIP_INDICES:
			var index := int(index_value)
			var plain := BattleLoadingTips.tip_text_for_language(index, locale)
			var ember := BattleLoadingTips.tip_text_for_language(index, locale, {}, "", {"ember_mode": true})
			var classic := BattleLoadingTips.tip_text_for_language(index, locale, {}, "", {"ember_mode": false})
			_expect(plain.to_lower().contains(ember_word), "language '%s' tip #%d should describe the ember rule by default (tower route)" % [locale, index])
			_expect(plain == ember, "language '%s' tip #%d with ember_mode=true should be the default tower copy" % [locale, index])
			_expect(classic != "" and classic != plain, "language '%s' tip #%d with ember_mode=false should swap to the classic copy (online route)" % [locale, index])
			_expect(not classic.to_lower().contains(ember_word), "language '%s' classic tip #%d must not mention embers" % [locale, index])
			_expect(not classic.contains(chance_gem_marker), "language '%s' classic tip #%d must not revive the chance-gem continue" % [locale, index])
		_expect(BattleLoadingTips.tip_text_for_language(13, locale, {}, "", {"ember_mode": false}).contains("7"), "language '%s' classic win tip should name the 7-point goal" % locale)
		_expect(BattleLoadingTips.tip_text_for_language(17, locale, {}, "", {"ember_mode": false}).contains("9"), "language '%s' classic deuce tip should name the 9:9 sudden-death tie" % locale)
		var hatch := BattleLoadingTips.tip_text_for_language(11, locale)
		_expect(hatch.contains("2") and hatch.contains("4"), "language '%s' egg tip should name the 2-4 hatch-hit range" % locale)
		_expect(
			not hatch.contains("1~3") and not hatch.contains("1-3") and not hatch.contains("1–3") and not hatch.contains("1～3"),
			"language '%s' egg tip must not keep the old 1-3 hatch-hit range" % locale
		)
		var markers: Array = legacy_score_markers.get(language, []) as Array
		for index in range(BattleLoadingTips.get_tip_count()):
			var text := BattleLoadingTips.tip_text_for_language(index, locale)
			for marker in markers:
				_expect(not text.contains(str(marker)), "language '%s' tip #%d must not describe the legacy '%s' rule" % [locale, index, marker])
	var ko := {}
	for index_value in [7, 8, 11, 13, 14, 16, 17, 20, 21]:
		var index := int(index_value)
		ko[index] = BattleLoadingTips.tip_text_for_language(index, "ko")
	_expect(str(ko[7]).contains("수련장") and str(ko[7]).contains("무혼") and not str(ko[7]).contains("패시브 아이템"), "Korean tip #7 should describe Training Hall Muhon training, not passive items")
	_expect(str(ko[8]).contains("절세무공") and not str(ko[8]).contains("신화 아이템"), "Korean tip #8 should describe Supreme Mugong, not mythic items")
	_expect(str(ko[11]).contains("수호령 알") and str(ko[11]).contains("2~4회"), "Korean egg tip should use the HUD egg name and the 2~4 hit range")
	_expect(str(ko[13]).contains("득점") and str(ko[13]).contains("승리") and str(ko[13]).contains("무혼"), "Korean tip #13 should explain scoring, the ember win condition, and the Muhon payout")
	_expect(str(ko[14]).contains("보상판") and not str(ko[14]).contains("곧바로"), "Korean tip #14 should route Muhon to the reward board, not an instant pick")
	_expect(str(ko[16]).contains("금화") and str(ko[16]).contains("상점") and str(ko[16]).contains("샘터") and not str(ko[16]).contains("골드"), "Korean tip #16 should use 금화 and the tower gold sinks")
	_expect(str(ko[17]).contains("실점") and str(ko[17]).contains("등정"), "Korean tip #17 should explain conceding and the run-ending ember rule")
	_expect(str(ko[20]).contains("3칸") and str(ko[20]).contains("가방확장") and not str(ko[20]).contains("장착 아이템"), "Korean tip #20 should name the current slot growth sources")
	_expect(str(ko[21]).contains("보상판") and str(ko[21]).contains("무혼") and not str(ko[21]).contains("다시 고르면"), "Korean tip #21 should describe reward-board upgrades, not re-picking")
	_expect(BattleLoadingTips.tip_text_for_language(8, "en").contains("Peerless Martial Art"), "English tip #8 should use the canonical Peerless Martial Art name from the reward UI")
	_expect(BattleLoadingTips.tip_text_for_language(8, "ru").contains("Непревзойдённые"), "Russian tip #8 should use the canonical Непревзойдённое name from the reward UI")
	# The rotation surface must carry the classic swap too: the online loading
	# renders through format_rotation_tip with the resolved options.
	var classic_slot := BattleLoadingTips.get_tier_slot_for_tip_index(BattleLoadingTips.TIER_ADVANCED, 13)
	var current_language: String = LanguageSettings.get_language()
	var classic_rotation := BattleLoadingTips.format_rotation_tip(BattleLoadingTips.TIER_ADVANCED, "smasher", classic_slot, "", {"ember_mode": false})
	_expect(classic_rotation.ends_with(BattleLoadingTips.tip_text_for_language(13, current_language, {}, "", {"ember_mode": false})), "rotation slot for tip #13 should render the classic copy when ember_mode is false")
	_expect(
		BattleLoadingTips.format_rotation_tip(BattleLoadingTips.TIER_ADVANCED, "smasher", classic_slot, "", {"ember_mode": true})
			== BattleLoadingTips.format_tier_tip(BattleLoadingTips.TIER_ADVANCED, classic_slot),
		"rotation slot for tip #13 should keep the tower copy when ember_mode is true"
	)


# Loading-owner rule-mode resolution (battle_loading_rule_mode_resolver.gd):
# online routes are classic 7-point play even though the tower flags are on;
# a tower battle is ember from the first loading frame, before the score
# state has been configured (no score flag yet) — that early window used to
# leak the classic copy.
func _verify_rule_mode_resolver() -> void:
	_expect(not BattleLoadingRuleModeResolver.resolve_ember_mode(false, true, true), "online route must resolve to classic copy even when tower rules are expected")
	_expect(not BattleLoadingRuleModeResolver.resolve_ember_mode(true, true, true), "online route must resolve to classic copy even if a score flag were set")
	_expect(BattleLoadingRuleModeResolver.resolve_ember_mode(false, false, true), "tower route must resolve to ember before the score state is configured")
	_expect(BattleLoadingRuleModeResolver.resolve_ember_mode(true, false, false), "a configured ember score must resolve to ember")
	_expect(not BattleLoadingRuleModeResolver.resolve_ember_mode(false, false, false), "legacy offline battle without tower rules resolves to classic copy")
	_expect(BattleLoadingRuleModeResolver.is_tower_rules_expected(), "production default (vertical slice + ember rules) expects ember battles")
	var online_owner := FakeRuleModeOwner.new()
	online_owner.gameplay_modules = FakeRuleModeRegistry.new()
	online_owner.gameplay_modules.online_runtime = FakeOnlineRuntime.new()
	_expect(not BattleLoadingRuleModeResolver.resolve_from_owner(online_owner, null), "an active online runtime (cached peek) must resolve to classic copy")
	online_owner.gameplay_modules.online_runtime.active = false
	_expect(BattleLoadingRuleModeResolver.resolve_from_owner(online_owner, null), "an inactive online runtime falls through to the tower default")
	var offline_owner := FakeRuleModeOwner.new()
	offline_owner.gameplay_modules = FakeRuleModeRegistry.new()
	_expect(BattleLoadingRuleModeResolver.resolve_from_owner(offline_owner, null), "no online module cached -> tower default (ember) without instantiating anything")
	_expect(offline_owner.gameplay_modules.peek_count == 1 and offline_owner.gameplay_modules.instantiate_count == 0, "the resolver must only peek the cached registry, never instantiate the online runtime")


class FakeOnlineRuntime extends RefCounted:
	var active := true

	func is_active() -> bool:
		return active


class FakeRuleModeRegistry extends RefCounted:
	var online_runtime: Object = null
	var peek_count := 0
	var instantiate_count := 0

	func get_cached_instance(key: String) -> Object:
		peek_count += 1
		return online_runtime if key == "online_match_runtime" else null

	func get_instance(_key: String) -> Object:
		instantiate_count += 1
		return null


class FakeRuleModeOwner extends RefCounted:
	var gameplay_modules: Object = null


func _verify_grip_specific_controls() -> void:
	var wasd_move := BattleLoadingTips.tip_text_for_language(0, "ko", {}, "wasd_mouse")
	var arrows_move := BattleLoadingTips.tip_text_for_language(0, "ko", {}, "space_arrows")
	var gamepad_move := BattleLoadingTips.tip_text_for_language(0, "ko", {}, "gamepad")
	_expect(wasd_move.contains("A / D"), "WASD loading tip should use A / D")
	_expect(arrows_move.contains("← / →"), "space+arrows loading tip should use arrow keys")
	_expect(gamepad_move.contains("D-Pad"), "gamepad loading tip should name the left stick / D-Pad")
	_expect(BattleLoadingTips.tip_text_for_language(2, "ko", {}, "gamepad").contains("B"), "gamepad glide tip should name B")
	_expect(BattleLoadingTips.tip_text_for_language(4, "ko", {}, "space_arrows").contains("T"), "space+arrows Chosik tip should name the T tooltip key")
	_expect(BattleLoadingTips.tip_text_for_language(4, "ko", {}, "gamepad").contains("View"), "gamepad Chosik tip should name View")
	var gamepad_item := BattleLoadingTips.tip_text_for_language(6, "ko", {}, "gamepad")
	_expect(gamepad_item.contains("LB/RB") and gamepad_item.contains("Y"), "gamepad active-item tip should name LB/RB and Y")
	_expect(BattleLoadingTips.tip_text_for_language(9, "ko", {}, "gamepad").contains("일시정지 메뉴"), "gamepad character-info tip should route through the pause menu")
	var item_slot := BattleLoadingTips.get_tier_slot_for_tip_index(BattleLoadingTips.TIER_BASIC, 6)
	_expect(
		BattleLoadingTips.format_rotation_tip(BattleLoadingTips.TIER_BASIC, "smasher", item_slot, "gamepad").contains("LB/RB"),
		"rotation formatting should preserve the selected grip style"
	)


func _verify_character_tips() -> void:
	var keys: Array = BattleLoadingTips.CHARACTER_TIP_KEYS
	_expect(keys.size() == 5, "there should be a control tip key for each of the 5 playable characters")
	for language in LanguageSettings.SUPPORTED_LANGUAGES:
		var tips: Dictionary = BattleLoadingTips.character_tips_for_language(str(language))
		_expect(
			tips.size() == keys.size(),
			"language '%s' should have %d character tips (localization parity), got %d" % [language, keys.size(), tips.size()]
		)
		for key_value in keys:
			var key := str(key_value)
			_expect(
				str(tips.get(key, "")).strip_edges() != "",
				"language '%s' character tip '%s' should exist and not be blank" % [language, key]
			)
	_expect(
		BattleLoadingTips.character_tip_text_for_language("smasher", "en")
			!= BattleLoadingTips.character_tip_text_for_language("smasher", "ko"),
		"English smasher tip should be an actual translation, not the Korean string"
	)
	# Runtime alias normalization must track the canonical normalizer
	# (player_character_runtime.gd): soldier/commando, io, kohaku/baltor,
	# and unknown values fall back to smasher exactly like the rest of the game.
	_expect(
		BattleLoadingTips.character_tip_text_for_language("soldier", "ko")
			== BattleLoadingTips.character_tip_text_for_language("commando", "ko"),
		"'soldier' should normalize to the commando control tip"
	)
	_expect(BattleLoadingTips.character_tip_text_for_language("soldier", "ko").contains("호란"), "Horan's Korean control tip should use her current personal name")
	_expect(BattleLoadingTips.character_tip_text_for_language("soldier", "en").contains("Horan"), "Horan's English control tip should use her current personal name")
	_expect(BattleLoadingTips.character_tip_text_for_language("smasher", "ko").contains("한미량"), "Smasher's Korean control tip should use Han Miryang's personal name")
	_expect(BattleLoadingTips.character_tip_text_for_language("viper", "ko").contains("세린"), "Viper's Korean control tip should use Serin's personal name")
	_expect(BattleLoadingTips.character_tip_text_for_language("optimus", "ko").contains("이오"), "Optimus's Korean control tip should use Io's personal name")
	_expect(BattleLoadingTips.character_tip_text_for_language("blacksmith", "ko").contains("벼리"), "Blacksmith's Korean control tip should use Byeori's personal name")
	_expect(not BattleLoadingTips.character_tip_text_for_language("smasher", "ko").contains("좌클릭"), "character tips should not hard-code mouse-only attack labels")
	_expect(not BattleLoadingTips.character_tip_text_for_language("viper", "ko").contains("직후 S"), "character tips should not hard-code WASD-only follow-up labels")
	_expect(
		BattleLoadingTips.character_tip_text_for_language("baltor", "ko")
			== BattleLoadingTips.character_tip_text_for_language("blacksmith", "ko"),
		"'baltor' should normalize to the blacksmith control tip"
	)
	_expect(
		BattleLoadingTips.character_tip_text_for_language("kohaku", "ko")
			== BattleLoadingTips.character_tip_text_for_language("blacksmith", "ko"),
		"'kohaku' should normalize to the blacksmith control tip"
	)
	_expect(
		BattleLoadingTips.character_tip_text_for_language("io", "ko")
			== BattleLoadingTips.character_tip_text_for_language("optimus", "ko"),
		"'io' should normalize to the optimus control tip"
	)
	_expect(
		BattleLoadingTips.character_tip_text_for_language("maribo", "ko")
			== BattleLoadingTips.character_tip_text_for_language("smasher", "ko"),
		"unknown character types should fall back to the smasher tip like the canonical normalizer"
	)
	_expect(not BattleLoadingTips.has_character_tip(""), "empty character type should not add a control tip")


func _verify_character_rotation() -> void:
	var tier: String = BattleLoadingTips.TIER_BASIC
	var tier_count: int = BattleLoadingTips.get_tier_tip_count(tier)
	_expect(
		BattleLoadingTips.get_rotation_tip_count(tier, "viper") == tier_count + 1,
		"a known character should add exactly one rotation slot"
	)
	_expect(
		BattleLoadingTips.get_rotation_tip_count(tier, "") == tier_count,
		"no character should leave the rotation at the tier tip count"
	)
	# format_rotation_tip resolves through the SAVED global language, so
	# compare against the same language to stay hermetic on non-Korean setups.
	var current_language: String = LanguageSettings.get_language()
	var character_slot_text: String = BattleLoadingTips.format_rotation_tip(tier, "viper", tier_count)
	_expect(
		character_slot_text.ends_with(BattleLoadingTips.character_tip_text_for_language("viper", current_language)),
		"the extra rotation slot should render the selected character's control tip"
	)
	_expect(character_slot_text.contains(": "), "the character rotation slot should keep the TIP label prefix")
	_expect(
		BattleLoadingTips.format_rotation_tip(tier, "viper", 0) == BattleLoadingTips.format_tier_tip(tier, 0),
		"rotation slots before the character slot should render the tier tips unchanged"
	)
	_expect(
		BattleLoadingTips.format_rotation_tip(tier, "viper", tier_count + 1) == BattleLoadingTips.format_tier_tip(tier, 0),
		"rotation should wrap past the character slot back to the first tier tip"
	)


func _verify_slot_rotation() -> void:
	var count: int = BattleLoadingTips.get_tier_tip_count(BattleLoadingTips.TIER_ADVANCED)
	var period: float = BattleLoadingTips.TIP_ROTATE_SECONDS
	_expect(BattleLoadingTips.slot_for_elapsed(0, 0.0, count) == 0, "elapsed 0 should show the start slot")
	_expect(
		BattleLoadingTips.slot_for_elapsed(0, period * 0.5, count) == 0,
		"before one full rotation period the start slot should stay put"
	)
	_expect(
		BattleLoadingTips.slot_for_elapsed(0, period * 1.5, count) == 1 % count,
		"after one rotation period the next slot should show"
	)
	_expect(
		BattleLoadingTips.slot_for_elapsed(0, period * float(count) + 0.1, count) == 0,
		"a full cycle of periods should wrap back to the start slot"
	)
	_expect(
		BattleLoadingTips.slot_for_elapsed(count - 1, period * 1.5, count) == 0,
		"rotation past the last slot should wrap to the first"
	)
	_expect(
		BattleLoadingTips.slot_for_elapsed(-1, 0.0, count) == count - 1,
		"a negative start slot should wrap into range"
	)
	_expect(
		BattleLoadingTips.slot_for_elapsed(0, -5.0, count) == 0,
		"negative elapsed time should clamp to the start slot"
	)
	_expect(BattleLoadingTips.slot_for_elapsed(3, 10.0, 0) == 0, "zero slot count should clamp to slot 0")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

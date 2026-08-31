extends SceneTree

const CharacterInfoOverlayPerkPresenter := preload(
	"res://scripts/hud/character_info_overlay_perk_presenter.gd"
)
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const RuntimePerkCatalog := preload(
	"res://scripts/characters/runtime_perk_catalog.gd"
)
const RuntimePerkEffectiveLevels := preload(
	"res://scripts/characters/runtime_perk_effective_levels.gd"
)
const RuntimePerkOverflowDescriptions := preload(
	"res://scripts/characters/runtime_perk_overflow_descriptions.gd"
)
const RuntimePerkState := preload(
	"res://scripts/characters/runtime_perk_state.gd"
)

const DASH_SOURCE_LINES := [
	"활주 거리 7% 증가",
	"활주 거리 14% 증가",
	"활주 거리 21% 증가",
	"활주 거리 28% 증가",
	"활주 거리 35% 증가",
]
const ITEM_SOURCE_LINES := [
	"아이템 스폰 시간 10% 단축",
	"아이템 스폰 시간 20% 단축",
	"아이템 스폰 시간 30% 단축",
]
const EXPECTED_DASH_LINES := {
	"ko": DASH_SOURCE_LINES,
	"en": ["Glide distance increased by 7%", "Glide distance increased by 14%", "Glide distance increased by 21%", "Glide distance increased by 28%", "Glide distance increased by 35%"],
	"zh": ["滑步距离增加7%", "滑步距离增加14%", "滑步距离增加21%", "滑步距离增加28%", "滑步距离增加35%"],
	"ja": ["滑走距離が7%増加", "滑走距離が14%増加", "滑走距離が21%増加", "滑走距離が28%増加", "滑走距離が35%増加"],
	"es": ["Distancia de deslizamiento aumentada un 7%", "Distancia de deslizamiento aumentada un 14%", "Distancia de deslizamiento aumentada un 21%", "Distancia de deslizamiento aumentada un 28%", "Distancia de deslizamiento aumentada un 35%"],
	"pt-BR": ["Distância do deslize aumentada em 7%", "Distância do deslize aumentada em 14%", "Distância do deslize aumentada em 21%", "Distância do deslize aumentada em 28%", "Distância do deslize aumentada em 35%"],
	"ru": ["Дальность скольжения увеличена на 7%", "Дальность скольжения увеличена на 14%", "Дальность скольжения увеличена на 21%", "Дальность скольжения увеличена на 28%", "Дальность скольжения увеличена на 35%"],
}
const EXPECTED_ITEM_LINES := {
	"ko": ITEM_SOURCE_LINES,
	"en": ["Item spawn time shortened by 10%", "Item spawn time shortened by 20%", "Item spawn time shortened by 30%"],
	"zh": ["道具生成时间缩短10%", "道具生成时间缩短20%", "道具生成时间缩短30%"],
	"ja": ["アイテム出現時間を10%短縮", "アイテム出現時間を20%短縮", "アイテム出現時間を30%短縮"],
	"es": ["Tiempo de aparición de objetos reducido un 10%", "Tiempo de aparición de objetos reducido un 20%", "Tiempo de aparición de objetos reducido un 30%"],
	"pt-BR": ["Tempo de aparecimento de itens reduzido em 10%", "Tempo de aparecimento de itens reduzido em 20%", "Tempo de aparecimento de itens reduzido em 30%"],
	"ru": ["Время появления предметов сокращено на 10%", "Время появления предметов сокращено на 20%", "Время появления предметов сокращено на 30%"],
}
const SUMMARY_NEEDLES := {
	"en": ["glide distance", "spawn time"],
	"zh": ["滑步距离", "生成时间"],
	"ja": ["滑走距離", "出現時間"],
	"es": ["distancia de deslizamiento", "tiempo de aparición"],
	"pt-BR": ["distância do deslize", "tempo de aparecimento"],
	"ru": ["дальность скольжения", "время появления"],
}

var _failures: Array[String] = []


func _init() -> void:
	_verify_seven_language_copy()
	_verify_production_effect_queries()
	_verify_real_fusion_projection()
	LanguageSettings.set_test_locale_override("")
	if _failures.is_empty():
		print("feedback17_shop_misc_y_copy_effect_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_seven_language_copy() -> void:
	var catalog := RuntimePerkCatalog.new()
	for locale: String in LanguageSettings.SUPPORTED_LANGUAGES:
		LanguageSettings.set_test_locale_override(locale)
		var expected_dash: Array = EXPECTED_DASH_LINES.get(locale, [])
		var expected_item: Array = EXPECTED_ITEM_LINES.get(locale, [])
		for index in DASH_SOURCE_LINES.size():
			_expect(
				LanguageSettings.translate_text(DASH_SOURCE_LINES[index]) == str(expected_dash[index]),
				"%s dash distance line %d must be localized" % [locale, index + 1]
			)
		for index in ITEM_SOURCE_LINES.size():
			_expect(
				LanguageSettings.translate_text(ITEM_SOURCE_LINES[index]) == str(expected_item[index]),
				"%s item spawn line %d must be localized" % [locale, index + 1]
			)
		if locale == LanguageSettings.LANGUAGE_KOREAN:
			continue
		var needles: Array = SUMMARY_NEEDLES.get(locale, [])
		var dash_detail := str(catalog.get_perk_data("dash_jump").get("detail", "")).to_lower()
		var item_detail := str(catalog.get_perk_data("item_luck").get("detail", "")).to_lower()
		_expect(dash_detail.contains(str(needles[0]).to_lower()), "%s dash summary must say distance" % locale)
		_expect(item_detail.contains(str(needles[1]).to_lower()), "%s item summary must say spawn time" % locale)


func _verify_production_effect_queries() -> void:
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	var helper := RuntimePerkEffectiveLevels.new()
	_expect(is_equal_approx(helper.get_dash_duration_frames({"dash_jump": 1}, 0, false, 100.0), 107.0), "dash_jump must keep the real duration-frame consumer that yields distance")
	for level in range(1, 4):
		var expected_delay := 1000 - level * 100
		_expect(
			helper.get_item_spawn_delay_msec({"item_luck": level}, 0, false, 1000) == expected_delay,
			"item_luck Lv.%d must shorten the production spawn delay to %d" % [level, expected_delay]
		)
		_expect(
			RuntimePerkOverflowDescriptions.generate_stats_text("item_luck", level)
			== ITEM_SOURCE_LINES[level - 1],
			"item_luck Lv.%d tooltip must share the gameplay lane" % level
		)


func _verify_real_fusion_projection() -> void:
	var state := RuntimePerkState.new()
	state.runtime_skill_levels = {"item_luck": 3}
	state.item_perk_level_bonus = 1
	var snapshot: Dictionary = state.get_snapshot()
	_expect(
		int((snapshot.get("effective_runtime_skill_levels", {}) as Dictionary).get("item_luck", 0)) == 4,
		"real snapshot must project item_luck effective Lv.4"
	)
	_expect(state.get_item_spawn_delay_msec(1000) == 600, "effective Lv.4 must shorten spawn time by 40%")
	var acquired := CharacterInfoOverlayPerkPresenter.build_acquired_perks(
		state.runtime_skill_levels,
		RuntimePerkCatalog.new(),
		state,
		snapshot
	)
	var projected_text := ""
	for entry_value in acquired:
		var entry := entry_value as Dictionary
		if str(entry.get("_draw_id", entry.get("id", ""))) == "item_luck":
			projected_text = str(entry.get("description", ""))
			break
	_expect(projected_text == "아이템 스폰 시간 40% 단축", "fusion projection must show the live effective 40% text")


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failures.append(message)

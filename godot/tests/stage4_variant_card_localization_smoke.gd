extends SceneTree

# 코덱스 리뷰 P2(2026-09-18, 착지 f9255d5bc): 우레·비연 초식 카드 6종의 이름·설명이 비한국어 6개 언어에서 한글 그대로였다.
# production 상태(stage4_boss_variant_skill_state.get_hud_context) → 실제 HUD 툴팁 정보(_get_tooltip_info) →
# LanguageSettings.translate_text 경로로 6개 언어 × 12문구 + 트리거 문구("자동"·"자동 자세 · 타격 시 반격"·"다음 보스 타격")가
# 원문과 다르게 번역되는지, 한국어는 원문 그대로인지 봉인한다. 카드 비트맵 미착과는 별개다(폴백 게이지도 툴팁은 쓴다).
const Language := preload("res://scripts/core/language_settings.gd")
const State := preload("res://scripts/stages/stage4/stage4_boss_variant_skill_state.gd")
const Hud := preload("res://scripts/stages/stage4/stage4_ponk_boss_skill_hud_renderer.gd")

const LOCALES := ["en", "zh", "ja", "es", "pt-BR", "ru"]
const EXPECTED_CARD_IDS := ["ure_triple_thunder", "ure_shock_wave", "ure_drum_counter", "biyeon_crosswind", "biyeon_leaf_blades", "biyeon_gale_strike"]

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _cards() -> Array[Dictionary]:
	var cards: Array[Dictionary] = []
	for variant in ["ure", "biyeon"]:
		var state := State.new()
		state.set_variant(variant)
		for skill: Dictionary in state.get_hud_context()["stage4_ponk_boss_skill_hud_skills"]:
			cards.append(skill)
	return cards


func _run() -> void:
	var hud := Hud.new()
	var hangul := RegEx.new()
	hangul.compile("[가-힣]")
	var checks := 0
	for locale in LOCALES:
		Language.set_test_locale_override(locale)
		var seen_ids: Array[String] = []
		var rendered_names: Dictionary = {}
		for skill in _cards():
			var skill_id := str(skill.get("id", ""))
			seen_ids.append(skill_id)
			var info: Dictionary = hud._get_tooltip_info(skill)
			for field in ["name", "description"]:
				var source := str(info.get(field, ""))
				var rendered := Language.translate_text(source)
				checks += 1
				_expect(source != "" and rendered != source and hangul.search(rendered) == null, "%s %s %s should be translated without Korean leak (%s)" % [locale, skill_id, field, rendered])
			# 트리거·쿨타임 문구도 번역된다.
			for field in ["trigger", "cooldown"]:
				var phrase := str(info.get(field, ""))
				if phrase == "":
					continue
				var rendered := Language.translate_text(phrase)
				checks += 1
				_expect(hangul.search(rendered) == null, "%s %s %s phrase should be translated (%s -> %s)" % [locale, skill_id, field, phrase, rendered])
			rendered_names[skill_id] = Language.translate_text(str(info.get("name", "")))
		_expect(seen_ids == EXPECTED_CARD_IDS, "%s: the six variant cards are published in order (%s)" % [locale, seen_ids])
		_expect(rendered_names.values().size() == 6 and _all_distinct(rendered_names.values()), "%s: the six card names stay distinct after translation" % locale)
	# 한국어는 원문 그대로.
	Language.set_test_locale_override("ko")
	for skill in _cards():
		var info: Dictionary = hud._get_tooltip_info(skill)
		_expect(Language.translate_text(str(info.name)) == str(info.name) and Language.translate_text(str(info.description)) == str(info.description), "ko keeps the source copy for %s" % skill.id)
	# 전용 트리거 문구 2종은 실제 카드에서 나오고 영어로 풀린다.
	Language.set_test_locale_override("en")
	var triggers: Dictionary = {}
	for skill in _cards():
		triggers[str(skill.id)] = str(hud._get_tooltip_info(skill).get("trigger", ""))
	_expect(triggers.get("ure_drum_counter", "") == "자동 자세 · 타격 시 반격" and Language.translate_text("자동 자세 · 타격 시 반격") == "Automatic stance · retaliates on hit", "drum counter trigger resolves to its English copy (%s)" % Language.translate_text("자동 자세 · 타격 시 반격"))
	_expect(triggers.get("biyeon_gale_strike", "") == "다음 보스 타격" and Language.translate_text("다음 보스 타격") == "Next boss hit", "gale strike trigger resolves to its English copy (%s)" % Language.translate_text("다음 보스 타격"))
	Language.set_test_locale_override("")
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("stage4_variant_card_localization_smoke: ok checks=%d locales=%d" % [checks, LOCALES.size()])
	quit(0 if _failures.is_empty() else 1)


func _all_distinct(values: Array) -> bool:
	var seen := {}
	for value in values:
		if seen.has(value):
			return false
		seen[value] = true
	return true


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

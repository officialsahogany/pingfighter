extends SceneTree

# 코덱스 리뷰 P2(2026-09-18, 착지 2a5d475cc): 묵현·단홍 초식 카드 6종의 이름·설명이 비한국어 6개 언어에서 한글 그대로였다.
# production 상태(get_hud_context) → 실제 HUD 툴팁 정보(_get_tooltip_info) → LanguageSettings.translate_text 경로로
# 6개 언어 × 12문구 + 트리거/쿨타임 문구("자동"·"보스 타격"·"결계 종료")가 원문과 다르게 번역되는지, 한국어는 원문 그대로인지 봉인한다.
const Language := preload("res://scripts/core/language_settings.gd")
const Mukhyeon := preload("res://scripts/stages/stage5/stage5_mukhyeon_state.gd")
const Danhong := preload("res://scripts/stages/stage5/stage5_danhong_state.gd")
const Hud := preload("res://scripts/stages/stage5/stage5_hongryun_boss_skill_hud_renderer.gd")

const LOCALES := ["en", "zh", "ja", "es", "pt-BR", "ru"]
const EXPECTED_CARD_IDS := ["mukhyeon_mirror_gate", "mukhyeon_shard_rain", "mukhyeon_tempered_hit", "danhong_ash_mark", "danhong_talisman_barrier", "danhong_samjae_burn"]

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var hud := Hud.new()
	var hangul := RegEx.new()
	hangul.compile("[가-힣]")
	var checks := 0
	for locale in LOCALES:
		Language.set_test_locale_override(locale)
		var seen_ids: Array[String] = []
		var rendered_names: Dictionary = {}
		for state in [Mukhyeon.new(), Danhong.new()]:
			for skill: Dictionary in state.get_hud_context()["stage5_boss_skill_hud_skills"]:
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
	for state in [Mukhyeon.new(), Danhong.new()]:
		for skill: Dictionary in state.get_hud_context()["stage5_boss_skill_hud_skills"]:
			var info: Dictionary = hud._get_tooltip_info(skill)
			_expect(Language.translate_text(str(info.name)) == str(info.name) and Language.translate_text(str(info.description)) == str(info.description), "ko keeps the source copy for %s" % skill.id)
	# 결계 종료 문구는 단홍 삼재소각의 쿨타임 계약(dependent_cycle)에서만 나온다.
	Language.set_test_locale_override("en")
	var burn_info: Dictionary = {}
	for skill: Dictionary in Danhong.new().get_hud_context()["stage5_boss_skill_hud_skills"]:
		if str(skill.id) == "danhong_samjae_burn":
			burn_info = hud._get_tooltip_info(skill)
	_expect(str(burn_info.get("cooldown", "")) == "결계 종료" and Language.translate_text("결계 종료") == "Barrier expires", "samjae burn cooldown phrase resolves to its English copy")
	Language.set_test_locale_override("")
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("stage5_variant_card_localization_smoke: ok checks=%d locales=%d" % [checks, LOCALES.size()])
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

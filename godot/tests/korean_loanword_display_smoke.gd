extends SceneTree

# 외래어 정리(2026-09-24 사용자 결정): 한국어 표시 단계에서 대시·대쉬 → 활주, 보스 스킬 → 보스 초식.
# 번역 키(한국어 원문)는 그대로라 다른 언어 번역은 바뀌지 않는다. 수호령 용어(술법·가호)는
# 원문에서 바꿨고(2026-09-25) 이 규칙이 다시 건드리지 않는다(반대 레그로 봉인).

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const CommonSkillCatalog := preload("res://scripts/characters/common_skill_catalog.gd")

const POSOK_CARD_KEY := "발사 지점을 피하지 못하면 포박되어 3초 동안 이동 속도가 절반이 됩니다. 대시로 끊을 수 있습니다."
const KOREAN_EXPECTED := {
	POSOK_CARD_KEY: "발사 지점을 피하지 못하면 포박되어 3초 동안 이동 속도가 절반이 됩니다. 활주로 끊을 수 있습니다.",
	"대쉬토큰 회복 시간": "활주구슬 회복 시간",
	"대시 토큰": "활주구슬",
	"하프대쉬 게이지": "짧은 활주 게이지",
	"자동대쉬 쿨타임": "자동 활주 쿨타임",
	"보스 스킬로 막습니다": "보스 초식으로 막습니다",
	"매운연기통을 던져 보스 스킬 쿨타임을 잠시 멈춥니다.": "매운연기통을 던져 보스 초식 쿨타임을 잠시 멈춥니다.",
	# 기존 표시 규칙은 그대로 겹쳐 돈다.
	"양측 155px · 7점제/듀스 · 이동/대시/수동 선공\n스킬·아이템·수호령·퍽 비활성": "양측 155px · 7점제/듀스 · 이동/활주/수동 선공\n스킬·아이템·수호령·무공 비활성",
	"대표 스킬": "대표 초식",
	"리커버리 스킬": "경신보",
}
# 반대 레그: 수호령 용어·관계없는 문구는 한 글자도 바뀌면 안 된다.
const KOREAN_UNCHANGED := [
	"술법",
	"가호",
	"수호령 술법은 준비되면 자동으로 발동돼요.",
	"선택하면 이 힘이 수호령 슬롯에 고정됩니다.",
	"활주 재충전",
	"초식 쿨타임",
]

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	for source: String in KOREAN_EXPECTED.keys():
		var shown := LanguageSettings.translate_text(source)
		_expect(shown == str(KOREAN_EXPECTED[source]), "ko display of %s should be %s, got %s" % [source.substr(0, 24), str(KOREAN_EXPECTED[source]).substr(0, 24), shown.substr(0, 40)])
		_expect(shown.find("대시") < 0 and shown.find("대쉬") < 0 and shown.find("보스 스킬") < 0, "ko display must not leak the loanword: %s" % shown.substr(0, 40))
	for source: String in KOREAN_UNCHANGED:
		_expect(LanguageSettings.translate_text(source) == source, "ko display must keep %s unchanged" % source)
	# 원문 교정: 번역 키가 아닌 한국어 원문은 소스에서 바로 활주로 적는다.
	# 봉혼궤는 2026-09-27부터 활주 없이 보스가 지나가기만 해도 열리므로 문구에
	# 활주가 없을 수 있다. 외래어(대시·대쉬)가 새지 않는지만 본다.
	var bonghongwe: Dictionary = CommonSkillCatalog.get_skill_data(CommonSkillCatalog.YEONMYO_VISION_BONGHONGWE_ID)
	var bonghongwe_unlock: Dictionary = CommonSkillCatalog.get_unlock_perk_data(CommonSkillCatalog.YEONMYO_VISION_BONGHONGWE_UNLOCK_ID)
	var unlock_descriptions: Dictionary = bonghongwe_unlock.get("descriptions", {})
	var source_texts := {
		"description": str(bonghongwe.get("description", "")),
		"motion_hint": str(bonghongwe.get("motion_hint", "")),
		"perk_description": str(unlock_descriptions.get(1, "")),
	}
	for field: String in source_texts.keys():
		var text := str(source_texts[field])
		_expect(not text.is_empty(), "봉혼궤 %s should exist" % field)
		_expect(text.find("대시") < 0 and text.find("대쉬") < 0, "봉혼궤 %s must not leak the loanword: %s" % [field, text.substr(0, 30)])
	# 다른 언어는 한국어 키로 기존 번역을 그대로 찾는다.
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_ENGLISH)
	var english := LanguageSettings.translate_text(POSOK_CARD_KEY)
	_expect(not english.is_empty() and english.find("포박") < 0 and english.find("활주") < 0, "English still resolves the original Korean key: %s" % english)
	LanguageSettings.set_test_locale_override("")
	if not _failures.is_empty():
		for failure in _failures:
			push_error(failure)
		quit(1)
		return
	print("korean_loanword_display_smoke: ok")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

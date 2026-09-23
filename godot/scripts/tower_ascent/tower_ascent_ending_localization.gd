extends RefCounted

const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const KEY_TEASER_TITLE := "tower_ascent.ending.fake_teaser.title"
const KEY_TEASER_BODY := "tower_ascent.ending.fake_teaser.body"
const KEY_TEASER_PROMPT := "tower_ascent.ending.fake_teaser.prompt"
const KEY_CHOICE_TITLE := "tower_ascent.ending.choice.title"
const KEY_CHOICE_BODY := "tower_ascent.ending.choice.body"
const KEY_CHOICE_DESCEND := "tower_ascent.ending.choice.descend"
const KEY_CHOICE_CONTINUE := "tower_ascent.ending.choice.continue"
const KEY_CHOICE_PROMPT := "tower_ascent.ending.choice.prompt"
# 두 번 눌러 확정(tower_ascent_ending_state 의 확정 계약): 한 번 누른 선택지의 확인 문구.
const KEY_CHOICE_CONFIRM_DESCEND := "tower_ascent.ending.choice.confirm_descend"
const KEY_CHOICE_CONFIRM_CONTINUE := "tower_ascent.ending.choice.confirm_continue"

# 용어는 형제 표 tower_ascent_settlement_localization 과 맞춘다(등정·왕의 시련·확인 문구).
const TEXT_BY_LOCALE := {
	LanguageSettings.LANGUAGE_KOREAN: {
		KEY_TEASER_TITLE: "가짜 끝",
		KEY_TEASER_BODY: "왕의 시련은 아직 끝나지 않았다",
		KEY_TEASER_PROMPT: "확인하여 이번 등정을 마칩니다.",
		KEY_CHOICE_TITLE: "왕의 시련",
		KEY_CHOICE_BODY: "이번 등정을 마칠지, 더 높은 곳으로 나아갈지 선택하세요.",
		KEY_CHOICE_DESCEND: "하산한다",
		KEY_CHOICE_CONTINUE: "더 오른다",
		KEY_CHOICE_PROMPT: "더 오르기는 되돌릴 수 없습니다.",
		KEY_CHOICE_CONFIRM_DESCEND: "한 번 더 누르면 하산합니다. 이번 등정을 마칩니다.",
		KEY_CHOICE_CONFIRM_CONTINUE: "한 번 더 누르면 더 오릅니다. 되돌릴 수 없습니다.",
	},
	LanguageSettings.LANGUAGE_ENGLISH: {
		KEY_TEASER_TITLE: "A False End",
		KEY_TEASER_BODY: "The Royal Trials are not over yet",
		KEY_TEASER_PROMPT: "Confirm to end this ascent.",
		KEY_CHOICE_TITLE: "Royal Trials",
		KEY_CHOICE_BODY: "Choose whether to end this ascent or press on higher.",
		KEY_CHOICE_DESCEND: "Descend",
		KEY_CHOICE_CONTINUE: "Climb Higher",
		KEY_CHOICE_PROMPT: "Climbing higher cannot be undone.",
		KEY_CHOICE_CONFIRM_DESCEND: "Press again to descend. This ends the ascent.",
		KEY_CHOICE_CONFIRM_CONTINUE: "Press again to climb higher. This cannot be undone.",
	},
	LanguageSettings.LANGUAGE_CHINESE: {
		KEY_TEASER_TITLE: "虚假的终点",
		KEY_TEASER_BODY: "王之试炼尚未结束",
		KEY_TEASER_PROMPT: "确认以结束本次登塔。",
		KEY_CHOICE_TITLE: "王之试炼",
		KEY_CHOICE_BODY: "选择结束本次登塔，还是继续向更高处前进。",
		KEY_CHOICE_DESCEND: "下山",
		KEY_CHOICE_CONTINUE: "继续攀登",
		KEY_CHOICE_PROMPT: "继续攀登后无法反悔。",
		KEY_CHOICE_CONFIRM_DESCEND: "再按一次即下山，本次登塔将结束。",
		KEY_CHOICE_CONFIRM_CONTINUE: "再按一次即继续攀登，此选择无法反悔。",
	},
	LanguageSettings.LANGUAGE_JAPANESE: {
		KEY_TEASER_TITLE: "偽りの終わり",
		KEY_TEASER_BODY: "王の試練はまだ終わっていない",
		KEY_TEASER_PROMPT: "確認して今回の挑戦を終えます。",
		KEY_CHOICE_TITLE: "王の試練",
		KEY_CHOICE_BODY: "登塔を終えるか、さらに高みを目指すか選んでください。",
		KEY_CHOICE_DESCEND: "下山する",
		KEY_CHOICE_CONTINUE: "さらに登る",
		KEY_CHOICE_PROMPT: "さらに登ると後戻りできません。",
		KEY_CHOICE_CONFIRM_DESCEND: "もう一度押すと下山します。今回の登塔を終えます。",
		KEY_CHOICE_CONFIRM_CONTINUE: "もう一度押すとさらに登ります。後戻りできません。",
	},
	LanguageSettings.LANGUAGE_SPANISH: {
		KEY_TEASER_TITLE: "Un falso final",
		KEY_TEASER_BODY: "Las pruebas reales aún no han terminado",
		KEY_TEASER_PROMPT: "Confirma para terminar este ascenso.",
		KEY_CHOICE_TITLE: "Pruebas reales",
		KEY_CHOICE_BODY: "Elige si terminar este ascenso o seguir subiendo.",
		KEY_CHOICE_DESCEND: "Descender",
		KEY_CHOICE_CONTINUE: "Subir más",
		KEY_CHOICE_PROMPT: "Subir más no se puede deshacer.",
		KEY_CHOICE_CONFIRM_DESCEND: "Pulsa de nuevo para descender. Terminará este ascenso.",
		KEY_CHOICE_CONFIRM_CONTINUE: "Pulsa de nuevo para subir más. No se puede deshacer.",
	},
	LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL: {
		KEY_TEASER_TITLE: "Um falso fim",
		KEY_TEASER_BODY: "As provações reais ainda não terminaram",
		KEY_TEASER_PROMPT: "Confirme para encerrar esta ascensão.",
		KEY_CHOICE_TITLE: "Provações reais",
		KEY_CHOICE_BODY: "Escolha entre encerrar esta ascensão ou subir mais alto.",
		KEY_CHOICE_DESCEND: "Descer",
		KEY_CHOICE_CONTINUE: "Subir mais",
		KEY_CHOICE_PROMPT: "Subir mais não pode ser desfeito.",
		KEY_CHOICE_CONFIRM_DESCEND: "Pressione de novo para descer. A ascensão termina.",
		KEY_CHOICE_CONFIRM_CONTINUE: "Pressione de novo para subir mais. Não pode ser desfeito.",
	},
	LanguageSettings.LANGUAGE_RUSSIAN: {
		KEY_TEASER_TITLE: "Ложный конец",
		KEY_TEASER_BODY: "Королевские испытания не окончены",
		KEY_TEASER_PROMPT: "Подтвердите завершение восхождения.",
		KEY_CHOICE_TITLE: "Королевские испытания",
		KEY_CHOICE_BODY: "Завершить восхождение или подняться выше?",
		KEY_CHOICE_DESCEND: "Спуститься",
		KEY_CHOICE_CONTINUE: "Подняться выше",
		KEY_CHOICE_PROMPT: "Подъём выше нельзя отменить.",
		KEY_CHOICE_CONFIRM_DESCEND: "Нажмите ещё раз, чтобы спуститься. Восхождение завершится.",
		KEY_CHOICE_CONFIRM_CONTINUE: "Нажмите ещё раз, чтобы подняться выше. Это необратимо.",
	},
}


static func text(key: String, values: Dictionary = {}) -> String:
	var locale := LanguageSettings.get_language()
	var locale_text: Dictionary = TEXT_BY_LOCALE.get(locale, {})
	var fallback_text: Dictionary = TEXT_BY_LOCALE.get(LanguageSettings.LANGUAGE_KOREAN, {})
	return str(locale_text.get(key, fallback_text.get(key, key))).format(values)


static func get_registered_keys() -> Array[String]:
	var result: Array[String] = []
	var korean_text: Dictionary = TEXT_BY_LOCALE.get(LanguageSettings.LANGUAGE_KOREAN, {})
	for key_value in korean_text.keys():
		result.append(str(key_value))
	result.sort()
	return result


static func get_missing_translation_locales() -> Array[String]:
	var result: Array[String] = []
	for locale in LanguageSettings.SUPPORTED_LANGUAGES:
		if locale != LanguageSettings.LANGUAGE_KOREAN and not TEXT_BY_LOCALE.has(locale):
			result.append(locale)
	return result

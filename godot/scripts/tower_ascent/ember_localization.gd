extends RefCounted

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const FINISH_COPY := {"ko": "보스 불씨 0", "en": "Boss embers: 0", "zh": "首领余烬归零",
	"ja": "ボスの燠火0", "es": "Brasas del jefe: 0", "pt-BR": "Brasas do chefe: 0", "ru": "Огоньки босса: 0"}
const COPY := {
	"ko": ["불씨", "불로 정화한다", "승자의 여유", "불씨 최대치가 1 증가합니다", "불씨는 등반 내내 이어집니다. 실점하면 하나 꺼집니다.", "불씨가 최대치입니다", "이번 층에서 이미 구매했습니다"],
	"en": ["Ember", "Purify with fire", "Victor's Respite", "Maximum embers increase by 1", "Embers carry through the ascent. Lose a point and one goes out.", "Embers are full", "Already purchased on this floor"],
	"zh": ["余烬", "以火净化", "胜者余裕", "余烬上限增加1", "余烬在整个攀登过程中保留。每失一分，熄灭一枚。", "余烬已满", "本层已购买"],
	"ja": ["燠火", "炎で清める", "勝者の余裕", "燠火の最大数が1増加します", "燠火は登頂中ずっと引き継がれます。失点すると一つ消えます。", "燠火は最大です", "この階では購入済みです"],
	"es": ["Brasa", "Purificar con fuego", "Respiro del vencedor", "El máximo de brasas aumenta en 1", "Las brasas se conservan durante el ascenso. Al perder un punto, una se apaga.", "Brasas al máximo", "Ya comprado en esta planta"],
	"pt-BR": ["Brasa", "Purificar com fogo", "Respiro do vencedor", "O máximo de brasas aumenta em 1", "As brasas continuam durante a subida. Ao perder um ponto, uma se apaga.", "Brasas no máximo", "Já comprado neste andar"],
	"ru": ["Огонёк", "Очиститься огнём", "Передышка победителя", "Максимум огоньков увеличивается на 1", "Огоньки сохраняются на всём подъёме. При потере очка один гаснет.", "Огоньки на максимуме", "Уже куплено на этом этаже"],
}


static func text(index: int, language: String = "") -> String:
	var locale := LanguageSettings.get_language() if language.is_empty() else language
	var entries: Array = COPY.get(locale, COPY["ko"])
	return str(entries[clampi(index, 0, entries.size() - 1)])


static func finish_rule(language: String = "") -> String:
	var locale := LanguageSettings.get_language() if language.is_empty() else language
	return str(FINISH_COPY.get(locale, FINISH_COPY.ko))

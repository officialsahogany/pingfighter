extends RefCounted

const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const KEY_CLEAR_TITLE := "tower_ascent.settlement.clear.title"
const KEY_CLEAR_BODY := "tower_ascent.settlement.clear.body"
const KEY_DEFEAT_TITLE := "tower_ascent.settlement.defeat.title"
const KEY_DEFEAT_BODY := "tower_ascent.settlement.defeat.body"
const KEY_TRUE_ENDING_TITLE := "tower_ascent.settlement.true_ending.title"
const KEY_TRUE_ENDING_BODY := "tower_ascent.settlement.true_ending.body"
const KEY_LOST_BUILD_TITLE := "tower_ascent.settlement.lost_build.title"
const KEY_PERSISTENT_INCOME_TITLE := "tower_ascent.settlement.persistent_income.title"
const KEY_EMPTY_BUILD := "tower_ascent.settlement.lost_build.empty"
const KEY_LOST_BUILD_CURRENCY_ROW := "tower_ascent.settlement.lost_build.currency_row"
const KEY_NO_NEW_DISCOVERY := "tower_ascent.settlement.persistent_income.no_discovery"
const KEY_PROMPT := "tower_ascent.settlement.prompt"
const KEY_DISCARD_PENDING := "tower_ascent.settlement.discard_pending"
const KEY_DISCARD_FAILED := "tower_ascent.settlement.discard_failed"
const KEY_FLOOR := "tower_ascent.settlement.floor"
const KEY_MUGONG_COUNT := "tower_ascent.settlement.mugong_count"
const KEY_FORM_COUNT := "tower_ascent.settlement.form_count"
const KEY_ACTIVE_COUNT := "tower_ascent.settlement.active_count"
const KEY_MYTHIC_COUNT := "tower_ascent.settlement.mythic_count"
const KEY_GUARDIAN_COUNT := "tower_ascent.settlement.guardian_count"
const KEY_DISCOVERIES := "tower_ascent.settlement.discoveries"
const KEY_HIGHEST_FLOOR := "tower_ascent.settlement.highest_floor"
const KEY_CLEAR_COUNT := "tower_ascent.settlement.clear_count"
const KEY_UNDEFEATED_MEDAL := "tower_ascent.settlement.undefeated_medal"

const TEXT_BY_LOCALE := {
	LanguageSettings.LANGUAGE_KOREAN: {
		KEY_FLOOR: "{floor}층",
		KEY_MUGONG_COUNT: "무공 {count}종",
		KEY_FORM_COUNT: "초식 {count}종",
		KEY_ACTIVE_COUNT: "액티브 아이템 {count}종",
		KEY_MYTHIC_COUNT: "신화 진행 {count}종",
		KEY_GUARDIAN_COUNT: "수호령 {count}종",
		KEY_DISCOVERIES: "도감 신규 등록 {count}종 · {names}",
		KEY_HIGHEST_FLOOR: "최고 층 기록 {floor}층",
		KEY_CLEAR_COUNT: "클리어 기록 {count}회",
		KEY_UNDEFEATED_MEDAL: "무패 진엔딩 훈장",
		KEY_CLEAR_TITLE: "등정 완료",
		KEY_CLEAR_BODY: "왕의 시련에서 얻은 기록을 정리합니다.",
		KEY_DEFEAT_TITLE: "등정 종료",
		KEY_DEFEAT_BODY: "런의 힘은 놓고 가지만, 등정의 흔적은 남습니다.",
		KEY_TRUE_ENDING_TITLE: "왕의 시련 완수",
		KEY_TRUE_ENDING_BODY: "승천탑의 마지막 시련을 넘어 진엔딩 기록을 남겼습니다.",
		KEY_LOST_BUILD_TITLE: "이번 런에서 놓고 가는 것",
		KEY_PERSISTENT_INCOME_TITLE: "이번 런이 남긴 것",
		KEY_EMPTY_BUILD: "이번 도전에서 남겨진 힘과 재화가 없습니다.",
		KEY_LOST_BUILD_CURRENCY_ROW: "무혼 {muhon} · 금화 {gold}",
		KEY_NO_NEW_DISCOVERY: "새 도감 발견 없음",
		KEY_PROMPT: "확인하여 등정을 마칩니다.",
		KEY_DISCARD_PENDING: "등정을 마무리하고 있습니다.",
		KEY_DISCARD_FAILED: "등정을 마치지 못했습니다. 확인을 눌러 다시 시도해 주세요.",
	},
	LanguageSettings.LANGUAGE_ENGLISH: {
		KEY_FLOOR: "Floor {floor}",
		KEY_MUGONG_COUNT: "Martial arts: {count}",
		KEY_FORM_COUNT: "Forms: {count}",
		KEY_ACTIVE_COUNT: "Active items: {count}",
		KEY_MYTHIC_COUNT: "Mythic upgrades: {count}",
		KEY_GUARDIAN_COUNT: "Guardian spirits: {count}",
		KEY_DISCOVERIES: "New collection entries: {count} · {names}",
		KEY_HIGHEST_FLOOR: "Highest floor: {floor}",
		KEY_CLEAR_COUNT: "Clears: {count}",
		KEY_UNDEFEATED_MEDAL: "Undefeated True Ending Medal",
		KEY_CLEAR_TITLE: "Ascent Complete",
		KEY_CLEAR_BODY: "Review your progress in the royal trials.",
		KEY_DEFEAT_TITLE: "Ascent Ended",
		KEY_DEFEAT_BODY: "The power gained on this ascent fades, but your achievements remain.",
		KEY_TRUE_ENDING_TITLE: "Royal Trials Complete",
		KEY_TRUE_ENDING_BODY: "You overcame the tower's final trial and unlocked the true ending.",
		KEY_LOST_BUILD_TITLE: "Left Behind on This Ascent",
		KEY_PERSISTENT_INCOME_TITLE: "Lasting Gains",
		KEY_EMPTY_BUILD: "No abilities, items, companions or currency remain from this ascent.",
		KEY_NO_NEW_DISCOVERY: "No new collection entries",
		KEY_PROMPT: "Confirm to end this ascent.",
		KEY_DISCARD_PENDING: "Finishing this ascent…",
		KEY_DISCARD_FAILED: "Could not finish this ascent. Confirm to retry.",
		KEY_LOST_BUILD_CURRENCY_ROW: "Martial Souls: {muhon} · Gold: {gold}",
	},
	LanguageSettings.LANGUAGE_CHINESE: {
		KEY_FLOOR: "第{floor}层",
		KEY_MUGONG_COUNT: "武功：{count}种",
		KEY_FORM_COUNT: "招式：{count}种",
		KEY_ACTIVE_COUNT: "主动道具：{count}种",
		KEY_MYTHIC_COUNT: "神话进度：{count}项",
		KEY_GUARDIAN_COUNT: "守护灵：{count}只",
		KEY_DISCOVERIES: "图鉴新增{count}项 · {names}",
		KEY_HIGHEST_FLOOR: "最高层数：第{floor}层",
		KEY_CLEAR_COUNT: "通关次数：{count}次",
		KEY_UNDEFEATED_MEDAL: "不败真结局勋章",
		KEY_CLEAR_TITLE: "登塔完成",
		KEY_CLEAR_BODY: "查看你在王之试炼中取得的成果。",
		KEY_DEFEAT_TITLE: "登塔结束",
		KEY_DEFEAT_BODY: "本次登塔获得的力量将消散，但你的成就会被留下。",
		KEY_TRUE_ENDING_TITLE: "王之试炼完成",
		KEY_TRUE_ENDING_BODY: "你已通过升天塔的最终试炼，解锁了真结局。",
		KEY_LOST_BUILD_TITLE: "本次登塔后失去的收获",
		KEY_PERSISTENT_INCOME_TITLE: "本次登塔后保留的收获",
		KEY_EMPTY_BUILD: "本次登塔未留下能力、道具、伙伴或货币。",
		KEY_NO_NEW_DISCOVERY: "未发现新图鉴条目",
		KEY_PROMPT: "确认以结束本次登塔。",
		KEY_DISCARD_PENDING: "正在结束本次登塔。",
		KEY_DISCARD_FAILED: "未能结束本次登塔。请确认重试。",
		KEY_LOST_BUILD_CURRENCY_ROW: "武魂 {muhon} · 金币 {gold}",
	},
	LanguageSettings.LANGUAGE_JAPANESE: {
		KEY_FLOOR: "{floor}階",
		KEY_MUGONG_COUNT: "武功：{count}種",
		KEY_FORM_COUNT: "技：{count}種",
		KEY_ACTIVE_COUNT: "アクティブアイテム：{count}種",
		KEY_MYTHIC_COUNT: "神話強化：{count}種",
		KEY_GUARDIAN_COUNT: "守護霊：{count}体",
		KEY_DISCOVERIES: "図鑑への新規登録：{count}件 · {names}",
		KEY_HIGHEST_FLOOR: "最高到達階：{floor}階",
		KEY_CLEAR_COUNT: "クリア回数：{count}回",
		KEY_UNDEFEATED_MEDAL: "無敗の真エンディング勲章",
		KEY_CLEAR_TITLE: "登頂達成",
		KEY_CLEAR_BODY: "王の試練で得た成果を振り返ります。",
		KEY_DEFEAT_TITLE: "登塔終了",
		KEY_DEFEAT_BODY: "この挑戦で得た力は失われても、歩んだ証は残ります。",
		KEY_TRUE_ENDING_TITLE: "王の試練を踏破",
		KEY_TRUE_ENDING_BODY: "昇天塔の最後の試練を乗り越え、真のエンディングに到達しました。",
		KEY_LOST_BUILD_TITLE: "今回の挑戦で失うもの",
		KEY_PERSISTENT_INCOME_TITLE: "今回の挑戦で残るもの",
		KEY_EMPTY_BUILD: "今回の登塔で残された能力・アイテム・仲間・通貨はありません。",
		KEY_NO_NEW_DISCOVERY: "図鑑への新規登録なし",
		KEY_PROMPT: "確認して今回の挑戦を終えます。",
		KEY_DISCARD_PENDING: "今回の登塔を終了しています。",
		KEY_DISCARD_FAILED: "登塔を終了できませんでした。確認を押して再試行してください。",
		KEY_LOST_BUILD_CURRENCY_ROW: "武魂 {muhon} · 金貨 {gold}",
	},
	LanguageSettings.LANGUAGE_SPANISH: {
		KEY_FLOOR: "Piso {floor}",
		KEY_MUGONG_COUNT: "Artes marciales: {count}",
		KEY_FORM_COUNT: "Técnicas: {count}",
		KEY_ACTIVE_COUNT: "Objetos activos: {count}",
		KEY_MYTHIC_COUNT: "Mejoras míticas: {count}",
		KEY_GUARDIAN_COUNT: "Espíritus guardianes: {count}",
		KEY_DISCOVERIES: "Nuevas entradas: {count} · {names}",
		KEY_HIGHEST_FLOOR: "Piso más alto: {floor}",
		KEY_CLEAR_COUNT: "Ascensos completados: {count}",
		KEY_UNDEFEATED_MEDAL: "Medalla del final verdadero sin derrotas",
		KEY_CLEAR_TITLE: "Ascenso completado",
		KEY_CLEAR_BODY: "Revisa tus logros en las pruebas reales.",
		KEY_DEFEAT_TITLE: "Ascenso terminado",
		KEY_DEFEAT_BODY: "El poder ganado en este ascenso se desvanece, pero tus logros perduran.",
		KEY_TRUE_ENDING_TITLE: "Pruebas reales completadas",
		KEY_TRUE_ENDING_BODY: "Superaste la última prueba de la torre y desbloqueaste el final verdadero.",
		KEY_LOST_BUILD_TITLE: "Lo que dejas atrás",
		KEY_PERSISTENT_INCOME_TITLE: "Lo que conservas",
		KEY_EMPTY_BUILD: "No quedan habilidades, objetos, compañeros ni moneda de este ascenso.",
		KEY_NO_NEW_DISCOVERY: "Sin nuevas entradas en la colección",
		KEY_PROMPT: "Confirma para terminar este ascenso.",
		KEY_DISCARD_PENDING: "Terminando este ascenso…",
		KEY_DISCARD_FAILED: "No se pudo terminar este ascenso. Confirma para reintentar.",
		KEY_LOST_BUILD_CURRENCY_ROW: "Almas marciales: {muhon} · Oro: {gold}",
	},
	LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL: {
		KEY_FLOOR: "Andar {floor}",
		KEY_MUGONG_COUNT: "Artes marciais: {count}",
		KEY_FORM_COUNT: "Técnicas: {count}",
		KEY_ACTIVE_COUNT: "Itens ativos: {count}",
		KEY_MYTHIC_COUNT: "Melhorias míticas: {count}",
		KEY_GUARDIAN_COUNT: "Espíritos guardiões: {count}",
		KEY_DISCOVERIES: "Novos registros: {count} · {names}",
		KEY_HIGHEST_FLOOR: "Andar mais alto: {floor}",
		KEY_CLEAR_COUNT: "Conclusões: {count}",
		KEY_UNDEFEATED_MEDAL: "Medalha do final verdadeiro sem derrotas",
		KEY_CLEAR_TITLE: "Ascensão concluída",
		KEY_CLEAR_BODY: "Confira suas conquistas nas provações reais.",
		KEY_DEFEAT_TITLE: "Ascensão encerrada",
		KEY_DEFEAT_BODY: "O poder obtido nesta ascensão se desfaz, mas suas conquistas permanecem.",
		KEY_TRUE_ENDING_TITLE: "Provações reais concluídas",
		KEY_TRUE_ENDING_BODY: "Você superou a última provação da torre e desbloqueou o final verdadeiro.",
		KEY_LOST_BUILD_TITLE: "O que fica para trás",
		KEY_PERSISTENT_INCOME_TITLE: "O que você mantém",
		KEY_EMPTY_BUILD: "Não restam habilidades, itens, companheiros nem moedas desta ascensão.",
		KEY_NO_NEW_DISCOVERY: "Nenhuma nova entrada na coleção",
		KEY_PROMPT: "Confirme para encerrar esta ascensão.",
		KEY_DISCARD_PENDING: "Encerrando esta ascensão…",
		KEY_DISCARD_FAILED: "Não foi possível encerrar esta ascensão. Confirme para tentar novamente.",
		KEY_LOST_BUILD_CURRENCY_ROW: "Almas marciais: {muhon} · Ouro: {gold}",
	},
	LanguageSettings.LANGUAGE_RUSSIAN: {
		KEY_FLOOR: "Этаж {floor}",
		KEY_MUGONG_COUNT: "Боевые искусства: {count}",
		KEY_FORM_COUNT: "Приёмы: {count}",
		KEY_ACTIVE_COUNT: "Активные предметы: {count}",
		KEY_MYTHIC_COUNT: "Мифические улучшения: {count}",
		KEY_GUARDIAN_COUNT: "Духи-хранители: {count}",
		KEY_DISCOVERIES: "Новых записей: {count} · {names}",
		KEY_HIGHEST_FLOOR: "Наивысший этаж: {floor}",
		KEY_CLEAR_COUNT: "Прохождений: {count}",
		KEY_UNDEFEATED_MEDAL: "Медаль за истинную концовку без поражений",
		KEY_CLEAR_TITLE: "Восхождение завершено",
		KEY_CLEAR_BODY: "Просмотрите свои достижения в королевских испытаниях.",
		KEY_DEFEAT_TITLE: "Восхождение окончено",
		KEY_DEFEAT_BODY: "Сила, обретённая в этом восхождении, исчезнет, но ваши достижения останутся.",
		KEY_TRUE_ENDING_TITLE: "Королевские испытания пройдены",
		KEY_TRUE_ENDING_BODY: "Вы преодолели последнее испытание башни и открыли истинную концовку.",
		KEY_LOST_BUILD_TITLE: "Что останется в башне",
		KEY_PERSISTENT_INCOME_TITLE: "Что сохранится",
		KEY_EMPTY_BUILD: "После восхождения не осталось умений, предметов, спутников или валюты.",
		KEY_NO_NEW_DISCOVERY: "Новых записей в коллекции нет",
		KEY_PROMPT: "Подтвердите завершение восхождения.",
		KEY_DISCARD_PENDING: "Завершение восхождения…",
		KEY_DISCARD_FAILED: "Не удалось завершить восхождение. Подтвердите повторную попытку.",
		KEY_LOST_BUILD_CURRENCY_ROW: "Боевой дух: {muhon} · Золото: {gold}",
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
	var registered_keys := get_registered_keys()
	for locale in LanguageSettings.SUPPORTED_LANGUAGES:
		if locale == LanguageSettings.LANGUAGE_KOREAN:
			continue
		var locale_text: Dictionary = TEXT_BY_LOCALE.get(locale, {})
		for key in registered_keys:
			if not locale_text.has(key):
				result.append(locale)
				break
	return result

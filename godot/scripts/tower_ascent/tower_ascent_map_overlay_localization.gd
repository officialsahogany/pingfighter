extends RefCounted

const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const KEY_TITLE := "tower_ascent.map_overlay.title"
const KEY_CLOSE_HINT := "tower_ascent.map_overlay.close_hint"
const KEY_HUD_HINT := "tower_ascent.map_overlay.hud_hint"
const KEY_REALM_HUMAN := "tower_ascent.map_overlay.realm.human"
const KEY_REALM_IMMORTAL := "tower_ascent.map_overlay.realm.immortal"
const KEY_REALM_IMMORTAL_LOCKED := "tower_ascent.map_overlay.realm.immortal_locked"
const KEY_ENTER_IMMORTAL := "tower_ascent.map_overlay.realm.enter_immortal"
const KEY_NODE_COMBAT := "tower_ascent.map_overlay.node.combat"
const KEY_NODE_ENRAGED := "tower_ascent.map_overlay.node.enraged"
const KEY_NODE_SHOP := "tower_ascent.map_overlay.node.shop"
const KEY_NODE_TRAINING := "tower_ascent.map_overlay.node.training"
const KEY_NODE_FALLEN_MONK := "tower_ascent.map_overlay.node.fallen_monk"
const KEY_NODE_GUARDIAN_SPRING := "tower_ascent.map_overlay.node.guardian_spring"
const KEY_NODE_REST := "tower_ascent.map_overlay.node.rest"
const KEY_NODE_TAIJI_ELDER := "tower_ascent.map_overlay.node.taiji_elder"
const KEY_NODE_QUESTION := "tower_ascent.map_overlay.node.question"
const KEY_STATE_CURRENT := "tower_ascent.map_overlay.state.current"
const KEY_STATE_COMPLETED := "tower_ascent.map_overlay.state.completed"
const KEY_STATE_UNVISITED := "tower_ascent.map_overlay.state.unvisited"
const KEY_STATE_VANISHED := "tower_ascent.map_overlay.state.vanished"
const KEY_STATE_LOCKED := "tower_ascent.map_overlay.state.locked"
const KEY_ROUTE_AIM_HINT := "tower_ascent.map_overlay.route.aim_hint"
const KEY_ROUTE_RETRY_HINT := "tower_ascent.map_overlay.route.retry_hint"
const KEY_ROUTE_MOVING := "tower_ascent.map_overlay.route.moving"

const TEXT_BY_LOCALE := {
	LanguageSettings.LANGUAGE_KOREAN: {
		KEY_ROUTE_AIM_HINT: "서브로 다음 행로의 표적을 맞히세요",
		KEY_ROUTE_RETRY_HINT: "명중할 때까지 다시 서브할 수 있습니다",
		KEY_ROUTE_MOVING: "선택한 행로로 이동 중",
		KEY_TITLE: "지도",
		KEY_CLOSE_HINT: "M 또는 ESC로 닫기",
		KEY_HUD_HINT: "M 지도",
		KEY_REALM_HUMAN: "인간계",
		KEY_REALM_IMMORTAL: "신선계",
		KEY_REALM_IMMORTAL_LOCKED: "10~12층 신선계 잠김",
		KEY_ENTER_IMMORTAL: "신선계 진입",
		KEY_NODE_COMBAT: "전투",
		KEY_NODE_ENRAGED: "광폭화",
		KEY_NODE_SHOP: "상점",
		KEY_NODE_TRAINING: "수련장",
		KEY_NODE_FALLEN_MONK: "파계승",
		KEY_NODE_GUARDIAN_SPRING: "수호의 샘터",
		KEY_NODE_REST: "모닥불",
		KEY_NODE_TAIJI_ELDER: "태극노인",
		KEY_NODE_QUESTION: "의문의 장소",
		KEY_STATE_CURRENT: "현재",
		KEY_STATE_COMPLETED: "완료",
		KEY_STATE_UNVISITED: "미방문",
		KEY_STATE_VANISHED: "소멸",
		KEY_STATE_LOCKED: "잠금",
	},
	LanguageSettings.LANGUAGE_ENGLISH: {
		KEY_ROUTE_AIM_HINT: "Serve to hit the target for your next route",
		KEY_ROUTE_RETRY_HINT: "You can serve again until you hit a target",
		KEY_ROUTE_MOVING: "Heading to the selected route",
		KEY_TITLE: "Map",
		KEY_CLOSE_HINT: "M or Esc to close",
		KEY_HUD_HINT: "M Map",
		KEY_REALM_HUMAN: "Mortal Realm",
		KEY_REALM_IMMORTAL: "Immortal Realm",
		KEY_REALM_IMMORTAL_LOCKED: "Floors 10–12: Immortal Realm locked",
		KEY_ENTER_IMMORTAL: "Enter the Immortal Realm",
		KEY_NODE_COMBAT: "Battle",
		KEY_NODE_ENRAGED: "Enraged",
		KEY_NODE_SHOP: "Shop",
		KEY_NODE_TRAINING: "Training Hall",
		KEY_NODE_FALLEN_MONK: "Fallen Monk",
		KEY_NODE_GUARDIAN_SPRING: "Guardian Spring",
		KEY_STATE_CURRENT: "Current",
		KEY_STATE_COMPLETED: "Completed",
		KEY_STATE_UNVISITED: "Unvisited",
		KEY_STATE_VANISHED: "Vanished",
		KEY_STATE_LOCKED: "Locked",
		KEY_NODE_REST: "Campfire",
		KEY_NODE_TAIJI_ELDER: "Taiji Elder",
		KEY_NODE_QUESTION: "Mysterious Place",
	},
	LanguageSettings.LANGUAGE_CHINESE: {
		KEY_ROUTE_AIM_HINT: "发球击中下一条路线的目标",
		KEY_ROUTE_RETRY_HINT: "未命中时可再次发球",
		KEY_ROUTE_MOVING: "正在前往所选路线",
		KEY_TITLE: "地图",
		KEY_CLOSE_HINT: "按 M 或 Esc 关闭",
		KEY_HUD_HINT: "M 地图",
		KEY_REALM_HUMAN: "人界",
		KEY_REALM_IMMORTAL: "仙界",
		KEY_REALM_IMMORTAL_LOCKED: "第10～12层仙界尚未解锁",
		KEY_ENTER_IMMORTAL: "进入仙界",
		KEY_NODE_COMBAT: "战斗",
		KEY_NODE_ENRAGED: "狂暴",
		KEY_NODE_SHOP: "商店",
		KEY_NODE_TRAINING: "修炼场",
		KEY_NODE_FALLEN_MONK: "破戒僧",
		KEY_NODE_GUARDIAN_SPRING: "守护之泉",
		KEY_STATE_CURRENT: "当前位置",
		KEY_STATE_COMPLETED: "已完成",
		KEY_STATE_UNVISITED: "未到访",
		KEY_STATE_VANISHED: "已消失",
		KEY_STATE_LOCKED: "未解锁",
		KEY_NODE_REST: "篝火",
		KEY_NODE_TAIJI_ELDER: "太极老人",
		KEY_NODE_QUESTION: "神秘之地",
	},
	LanguageSettings.LANGUAGE_JAPANESE: {
		KEY_ROUTE_AIM_HINT: "サーブで次のルートの的を狙いましょう",
		KEY_ROUTE_RETRY_HINT: "命中するまで何度でもサーブできます",
		KEY_ROUTE_MOVING: "選んだルートへ移動中",
		KEY_TITLE: "地図",
		KEY_CLOSE_HINT: "M または Esc で閉じる",
		KEY_HUD_HINT: "M 地図",
		KEY_REALM_HUMAN: "人間界",
		KEY_REALM_IMMORTAL: "仙界",
		KEY_REALM_IMMORTAL_LOCKED: "10～12階の仙界は未解放",
		KEY_ENTER_IMMORTAL: "仙界へ進む",
		KEY_NODE_COMBAT: "戦闘",
		KEY_NODE_ENRAGED: "狂暴化",
		KEY_NODE_SHOP: "店",
		KEY_NODE_TRAINING: "修練場",
		KEY_NODE_FALLEN_MONK: "破戒僧",
		KEY_NODE_GUARDIAN_SPRING: "守護の泉",
		KEY_STATE_CURRENT: "現在地",
		KEY_STATE_COMPLETED: "完了",
		KEY_STATE_UNVISITED: "未訪問",
		KEY_STATE_VANISHED: "消滅",
		KEY_STATE_LOCKED: "未解放",
		KEY_NODE_REST: "焚き火",
		KEY_NODE_TAIJI_ELDER: "太極老人",
		KEY_NODE_QUESTION: "謎の場所",
	},
	LanguageSettings.LANGUAGE_SPANISH: {
		KEY_ROUTE_AIM_HINT: "Saca y acierta en el objetivo de la siguiente ruta",
		KEY_ROUTE_RETRY_HINT: "Puedes volver a sacar hasta acertar",
		KEY_ROUTE_MOVING: "Avanzando hacia la ruta elegida",
		KEY_TITLE: "Mapa",
		KEY_CLOSE_HINT: "M o Esc para cerrar",
		KEY_HUD_HINT: "M Mapa",
		KEY_REALM_HUMAN: "Reino mortal",
		KEY_REALM_IMMORTAL: "Reino inmortal",
		KEY_REALM_IMMORTAL_LOCKED: "Pisos 10–12: reino inmortal bloqueado",
		KEY_ENTER_IMMORTAL: "Entrar al reino inmortal",
		KEY_NODE_COMBAT: "Combate",
		KEY_NODE_ENRAGED: "Furia",
		KEY_NODE_SHOP: "Tienda",
		KEY_NODE_TRAINING: "Sala de entrenamiento",
		KEY_NODE_FALLEN_MONK: "Monje caído",
		KEY_NODE_GUARDIAN_SPRING: "Manantial guardián",
		KEY_STATE_CURRENT: "Ubicación actual",
		KEY_STATE_COMPLETED: "Completado",
		KEY_STATE_UNVISITED: "Sin visitar",
		KEY_STATE_VANISHED: "Desaparecido",
		KEY_STATE_LOCKED: "Bloqueado",
		KEY_NODE_REST: "Hoguera",
		KEY_NODE_TAIJI_ELDER: "Anciano del Taiji",
		KEY_NODE_QUESTION: "Lugar misterioso",
	},
	LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL: {
		KEY_ROUTE_AIM_HINT: "Faça um saque e acerte o alvo da próxima rota",
		KEY_ROUTE_RETRY_HINT: "Você pode sacar novamente até acertar",
		KEY_ROUTE_MOVING: "Seguindo para a rota escolhida",
		KEY_TITLE: "Mapa",
		KEY_CLOSE_HINT: "M ou Esc para fechar",
		KEY_HUD_HINT: "M Mapa",
		KEY_REALM_HUMAN: "Reino mortal",
		KEY_REALM_IMMORTAL: "Reino imortal",
		KEY_REALM_IMMORTAL_LOCKED: "Andares 10–12: reino imortal bloqueado",
		KEY_ENTER_IMMORTAL: "Entrar no reino imortal",
		KEY_NODE_COMBAT: "Combate",
		KEY_NODE_ENRAGED: "Fúria",
		KEY_NODE_SHOP: "Loja",
		KEY_NODE_TRAINING: "Sala de treinamento",
		KEY_NODE_FALLEN_MONK: "Monge caído",
		KEY_NODE_GUARDIAN_SPRING: "Fonte guardiã",
		KEY_STATE_CURRENT: "Local atual",
		KEY_STATE_COMPLETED: "Concluído",
		KEY_STATE_UNVISITED: "Não visitado",
		KEY_STATE_VANISHED: "Desaparecido",
		KEY_STATE_LOCKED: "Bloqueado",
		KEY_NODE_REST: "Fogueira",
		KEY_NODE_TAIJI_ELDER: "Ancião do Taiji",
		KEY_NODE_QUESTION: "Lugar misterioso",
	},
	LanguageSettings.LANGUAGE_RUSSIAN: {
		KEY_ROUTE_AIM_HINT: "Попадите подачей в цель следующего маршрута",
		KEY_ROUTE_RETRY_HINT: "Подавайте, пока не попадёте в цель",
		KEY_ROUTE_MOVING: "Переход по выбранному маршруту",
		KEY_TITLE: "Карта",
		KEY_CLOSE_HINT: "M или Esc — закрыть",
		KEY_HUD_HINT: "M Карта",
		KEY_REALM_HUMAN: "Мир смертных",
		KEY_REALM_IMMORTAL: "Мир бессмертных",
		KEY_REALM_IMMORTAL_LOCKED: "Этажи 10–12: мир бессмертных закрыт",
		KEY_ENTER_IMMORTAL: "Войти в мир бессмертных",
		KEY_NODE_COMBAT: "Бой",
		KEY_NODE_ENRAGED: "Ярость",
		KEY_NODE_SHOP: "Лавка",
		KEY_NODE_TRAINING: "Тренировочный зал",
		KEY_NODE_FALLEN_MONK: "Падший монах",
		KEY_NODE_GUARDIAN_SPRING: "Источник хранителей",
		KEY_STATE_CURRENT: "Вы здесь",
		KEY_STATE_COMPLETED: "Завершено",
		KEY_STATE_UNVISITED: "Не посещено",
		KEY_STATE_VANISHED: "Исчезло",
		KEY_STATE_LOCKED: "Закрыто",
		KEY_NODE_REST: "Костёр",
		KEY_NODE_TAIJI_ELDER: "Старец Тайцзи",
		KEY_NODE_QUESTION: "Таинственное место",
	},
}

const NODE_KIND_KEYS := {
	"boss": KEY_NODE_COMBAT,
	"combat": KEY_NODE_COMBAT,
	"enraged": KEY_NODE_ENRAGED,
	"shop": KEY_NODE_SHOP,
	"training": KEY_NODE_TRAINING,
	"fallen_monk": KEY_NODE_FALLEN_MONK,
	"guardian_spring": KEY_NODE_GUARDIAN_SPRING,
	"rest": KEY_NODE_REST,
	"taiji_elder": KEY_NODE_TAIJI_ELDER,
	"question": KEY_NODE_QUESTION,
}


static func text(key: String) -> String:
	var locale := LanguageSettings.get_language()
	var locale_text: Dictionary = TEXT_BY_LOCALE.get(locale, {})
	var fallback_text: Dictionary = TEXT_BY_LOCALE.get(LanguageSettings.LANGUAGE_KOREAN, {})
	return str(locale_text.get(key, fallback_text.get(key, key)))


static func node_kind_label(node_kind: String, enraged: bool = false) -> String:
	if enraged or node_kind.strip_edges().to_lower() == "enraged":
		return text(KEY_NODE_ENRAGED)
	return text(str(NODE_KIND_KEYS.get(node_kind.strip_edges().to_lower(), KEY_NODE_COMBAT)))


static func realm_label(realm_kind: String) -> String:
	if realm_kind.strip_edges().to_lower() == "immortal_realm":
		return text(KEY_REALM_IMMORTAL)
	return text(KEY_REALM_HUMAN)


static func node_state_label(
	current: bool,
	completed: bool,
	vanished: bool,
	locked: bool
) -> String:
	if current:
		return text(KEY_STATE_CURRENT)
	if vanished:
		return text(KEY_STATE_VANISHED)
	if locked:
		return text(KEY_STATE_LOCKED)
	if completed:
		return text(KEY_STATE_COMPLETED)
	return ""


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

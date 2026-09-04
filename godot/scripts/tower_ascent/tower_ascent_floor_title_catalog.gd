extends RefCounted

const LanguageSettings := preload("res://scripts/core/language_settings.gd")

# 피드백2 9항: 층 진입(구름 걷힘) 시 디아블로식 구역 타이틀에 쓰는 층 이름
# 정본. 2~4층은 기존 스테이지 랜딩 부제 재사용, 12층은 사용자 문구이며
# 전체 12층 판은 2026-08-24 사용자 확정본이다. 카피 개정은 이 파일 한
# 곳에서만 한다. 한국어 정본과 7개 지원 로케일의 표시 문구를 함께 소유한다.
const FLOOR_TITLES := {
	1: "홍진 어귀",
	2: "봉인된 용소",
	3: "환몽인형각",
	4: "소림사",
	5: "홍련각",
	6: "만상기관",
	7: "명부 그늘길",
	8: "흑뢰 미궁",
	9: "무너진 신전",
	10: "선계 초문",
	11: "사천왕 운교",
	12: "천당의 신로",
}

# Arrays follow the canonical 1..12 floor order; no out-of-range fallback title.
const LOCALIZED_TITLES := {
	"en": ["Mortal Threshold", "Sealed Dragon Pool", "Hall of Dream Puppets", "Shaolin Temple", "Crimson Lotus Hall", "Myriad Mechanisms", "Underworld Shadow Path", "Black Thunder Labyrinth", "Fallen Temple", "Threshold of the Immortal Realm", "Cloud Bridge of the Four Heavenly Kings", "Divine Road to Heaven"],
	"zh": ["红尘入口", "封印龙潭", "幻梦人偶阁", "少林寺", "红莲阁", "万象机关", "冥府幽径", "黑雷迷宫", "崩塌的神殿", "仙界初门", "四天王云桥", "天堂神路"],
	"ja": ["紅塵の入口", "封印された竜淵", "幻夢人形閣", "少林寺", "紅蓮閣", "万象機関", "冥府の影道", "黒雷の迷宮", "崩れた神殿", "仙界の初門", "四天王の雲橋", "天国への神路"],
	"es": ["Umbral del mundo mortal", "Pozo del dragón sellado", "Salón de las marionetas oníricas", "Templo Shaolin", "Salón del loto carmesí", "Mecanismos de las mil formas", "Senda sombría del inframundo", "Laberinto del trueno negro", "Templo derrumbado", "Umbral del reino inmortal", "Puente de nubes de los Cuatro Reyes Celestiales", "Camino divino al cielo"],
	"pt-BR": ["Limiar do mundo mortal", "Poço do dragão selado", "Salão das marionetes oníricas", "Templo Shaolin", "Salão do lótus carmesim", "Mecanismos das mil formas", "Trilha sombria do submundo", "Labirinto do trovão negro", "Templo desmoronado", "Limiar do reino imortal", "Ponte de nuvens dos Quatro Reis Celestiais", "Caminho divino para o céu"],
	"ru": ["Порог мира смертных", "Запечатанный омут дракона", "Чертог кукол сновидений", "Храм Шаолинь", "Чертог алого лотоса", "Механизмы десяти тысяч форм", "Тенистая тропа преисподней", "Лабиринт чёрного грома", "Рухнувший храм", "Порог царства бессмертных", "Облачный мост Четырёх Небесных Царей", "Божественный путь к небесам"],
}
const FLOOR_LABELS := {
	"ko": "%d층", "en": "Floor %d", "zh": "第%d层", "ja": "第%d層",
	"es": "Piso %d", "pt-BR": "Andar %d", "ru": "Этаж %d",
}

const TITLE_FADE_IN_END := 0.16
const TITLE_HOLD_END := 0.78


static func floor_title(floor_number: int) -> String:
	if not FLOOR_TITLES.has(floor_number):
		return ""
	var titles: Array = LOCALIZED_TITLES.get(LanguageSettings.get_language(), [])
	return str(titles[floor_number - 1]) if titles.size() == FLOOR_TITLES.size() else str(FLOOR_TITLES[floor_number])


static func floor_label(floor_number: int) -> String:
	return str(FLOOR_LABELS.get(LanguageSettings.get_language(), FLOOR_LABELS["ko"])) % maxi(1, floor_number)


static func title_alpha(progress: float) -> float:
	# The reveal owns a single 0..1 progress; the title fades in fast, holds
	# through the cloud fade, then leaves before the reveal completes so the
	# freshly revealed nodes get the final beat to themselves.
	var t := clampf(progress, 0.0, 1.0)
	if t < TITLE_FADE_IN_END:
		return t / TITLE_FADE_IN_END
	if t <= TITLE_HOLD_END:
		return 1.0
	return clampf(1.0 - (t - TITLE_HOLD_END) / (1.0 - TITLE_HOLD_END), 0.0, 1.0)

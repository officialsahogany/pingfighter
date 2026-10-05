extends RefCounted

# 초식 소켓 강화 문구(7개 언어). 한국어 문구에 엠대시를 쓰지 않는다.
# 종파 이름은 사용자 결정(2026-09-27): 섬영계(閃影系) / 염암계(炎巖系).

const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const TEXT := {
	"entry_title": {
		"ko": "초식 강화하기", "en": "Upgrade Forms", "zh": "强化招式", "ja": "技を強化",
		"es": "Mejorar técnicas", "pt-BR": "Aprimorar técnicas", "ru": "Улучшить приёмы",
	},
	"entry_cta": {
		"ko": "클릭하여 강화하기", "en": "Click to upgrade", "zh": "点击强化", "ja": "クリックして強化",
		"es": "Haz clic para mejorar", "pt-BR": "Clique para aprimorar", "ru": "Нажмите, чтобы улучшить",
	},
	"branch_seomyeong": {
		"ko": "섬영계", "en": "Flashshadow School", "zh": "闪影系", "ja": "閃影系",
		"es": "Escuela Sombra Fugaz", "pt-BR": "Escola Sombra Fugaz", "ru": "Школа Мелькающей Тени",
	},
	"branch_yeomam": {
		"ko": "염암계", "en": "Blazing Rock School", "zh": "炎岩系", "ja": "炎巌系",
		"es": "Escuela Roca Ardiente", "pt-BR": "Escola Rocha Ardente", "ru": "Школа Пылающей Скалы",
	},
	"branch_seomyeong_identity": {
		"ko": "빠르고 정확한 발", "en": "Fast, precise kicks", "zh": "迅捷精准的腿法", "ja": "速く正確な蹴り",
		"es": "Patadas rápidas y precisas", "pt-BR": "Chutes rápidos e precisos", "ru": "Быстрые и точные удары",
	},
	"branch_yeomam_identity": {
		"ko": "보스를 굳히고 불로 밀어내는 발", "en": "Kicks that freeze the boss and blast it back", "zh": "令首领僵直并以烈火击退的腿法", "ja": "ボスを硬直させ炎で押し返す蹴り",
		"es": "Patadas que paralizan al jefe y lo repelen con fuego", "pt-BR": "Chutes que paralisam o chefe e o repelem com fogo", "ru": "Удары, что сковывают босса и отбрасывают огнём",
	},
	"tier_label": {
		"ko": "{skill} {tier}단", "en": "{skill} Tier {tier}", "zh": "{skill} {tier}段", "ja": "{skill} {tier}段",
		"es": "{skill} nivel {tier}", "pt-BR": "{skill} nível {tier}", "ru": "{skill}, ступень {tier}",
	},
	"tier_branch_label": {
		"ko": "{skill} · {branch} {tier}단", "en": "{skill} · {branch} Tier {tier}", "zh": "{skill}·{branch} {tier}段", "ja": "{skill}・{branch} {tier}段",
		"es": "{skill} · {branch} nivel {tier}", "pt-BR": "{skill} · {branch} nível {tier}", "ru": "{skill} · {branch}, ступень {tier}",
	},
	"tier_short": {
		"ko": "{tier}단", "en": "T{tier}", "zh": "{tier}段", "ja": "{tier}段",
		"es": "N{tier}", "pt-BR": "N{tier}", "ru": "С{tier}",
	},
	# 전투 초식구슬 툴팁: "선풍각 · 염암계 3단"이 제목 한 줄에 들지 않는 언어는 초식 이름 아래에 이 줄을 적는다.
	"branch_tier_label": {
		"ko": "{branch} {tier}단", "en": "{branch}, Tier {tier}", "zh": "{branch} {tier}段", "ja": "{branch} {tier}段",
		"es": "{branch}, nivel {tier}", "pt-BR": "{branch}, nível {tier}", "ru": "{branch}, ступень {tier}",
	},
	"effect_seomyeong": {
		"ko": "킥 발사 정밀도 +{precision}%, 공속 +{speed}%, 준비 동작 -{prep}%",
		"en": "Kick precision +{precision}%, ball speed +{speed}%, wind-up -{prep}%",
		"zh": "踢击精准度 +{precision}%，球速 +{speed}%，准备动作 -{prep}%",
		"ja": "キック精度 +{precision}%、球速 +{speed}%、準備動作 -{prep}%",
		"es": "Precisión de patada +{precision}%, velocidad de la bola +{speed}%, preparación -{prep}%",
		"pt-BR": "Precisão do chute +{precision}%, velocidade da bola +{speed}%, preparo -{prep}%",
		"ru": "Точность удара +{precision}%, скорость мяча +{speed}%, замах -{prep}%",
	},
	"effect_yeomam": {
		"ko": "경직 확률 +{stagger}%p, 용광로 넉백볼 {knockback}%",
		"en": "Stagger chance +{stagger} pp, Furnace Knockback Ball {knockback}%",
		"zh": "僵直概率 +{stagger}%，熔炉击退球 {knockback}%",
		"ja": "硬直確率 +{stagger}%、溶鉱炉ノックバック球 {knockback}%",
		"es": "Probabilidad de parálisis +{stagger} pp, Bola de retroceso de horno {knockback}%",
		"pt-BR": "Chance de paralisia +{stagger} p.p., Bola de repulsão de fornalha {knockback}%",
		"ru": "Шанс оцепенения +{stagger} п.п., огненный мяч отбрасывания {knockback}%",
	},
	"effect_none": {
		"ko": "아직 강화하지 않았습니다", "en": "Not upgraded yet", "zh": "尚未强化", "ja": "まだ強化していません",
		"es": "Aún sin mejorar", "pt-BR": "Ainda não aprimorado", "ru": "Ещё не улучшено",
	},
	# 강화 화면 카드 본문은 한 줄에 한 항목이다({value} 는 "10" 또는 종파 요약의 "10/23/40").
	"effect_precision": {
		"ko": "킥 발사 정밀도 +{value}%", "en": "Kick precision +{value}%", "zh": "踢击精准度 +{value}%", "ja": "キック精度 +{value}%",
		"es": "Precisión de patada +{value}%", "pt-BR": "Precisão do chute +{value}%", "ru": "Точность удара +{value}%",
	},
	"effect_speed": {
		"ko": "공속 +{value}%", "en": "Ball speed +{value}%", "zh": "球速 +{value}%", "ja": "球速 +{value}%",
		"es": "Velocidad de la bola +{value}%", "pt-BR": "Velocidade da bola +{value}%", "ru": "Скорость мяча +{value}%",
	},
	"effect_prep": {
		"ko": "준비 동작 -{value}%", "en": "Wind-up -{value}%", "zh": "准备动作 -{value}%", "ja": "準備動作 -{value}%",
		"es": "Preparación -{value}%", "pt-BR": "Preparo -{value}%", "ru": "Замах -{value}%",
	},
	"effect_stagger": {
		"ko": "경직 확률 +{value}%p", "en": "Stagger chance +{value} pp", "zh": "僵直概率 +{value}%", "ja": "硬直確率 +{value}%",
		"es": "Probabilidad de parálisis +{value} pp", "pt-BR": "Chance de paralisia +{value} p.p.", "ru": "Шанс оцепенения +{value} п.п.",
	},
	"effect_knockback": {
		"ko": "용광로 넉백볼 {value}%", "en": "Furnace Knockback Ball {value}%", "zh": "熔炉击退球 {value}%", "ja": "溶鉱炉ノックバック球 {value}%",
		"es": "Bola de retroceso de horno {value}%", "pt-BR": "Bola de repulsão de fornalha {value}%", "ru": "Огненный мяч отбрасывания {value}%",
	},
	# 늘어난 값 표시(경직은 %p). 일반 % 는 언어와 무관하게 "(▲{value}%)" 를 쓴다.
	"delta_pp": {
		"ko": "(▲{value}%p)", "en": "(▲{value} pp)", "zh": "(▲{value}%)", "ja": "(▲{value}%)",
		"es": "(▲{value} pp)", "pt-BR": "(▲{value} p.p.)", "ru": "(▲{value} п.п.)",
	},
	"show_all_tiers": {
		"ko": "모든 단 보기", "en": "Show all tiers", "zh": "查看所有段", "ja": "全段を表示",
		"es": "Ver todos los niveles", "pt-BR": "Ver todos os níveis", "ru": "Показать все ступени",
	},
	"tier_values_hint": {
		"ko": "수치는 2/3/4단 순서", "en": "Values for T2/T3/T4", "zh": "数值依次为2/3/4段", "ja": "数値は2/3/4段の順",
		"es": "Valores de N2/N3/N4", "pt-BR": "Valores de N2/N3/N4", "ru": "Значения для С2/С3/С4",
	},
	"completion_hint": {
		"ko": "5단: 완성 보상을 하나 고릅니다", "en": "Tier 5: choose a mastery reward", "zh": "5段：选择一个完成奖励", "ja": "5段：完成報酬を1つ選ぶ",
		"es": "Nivel 5: elige una recompensa de maestría", "pt-BR": "Nível 5: escolha uma recompensa de maestria", "ru": "Ступень 5: выберите награду за мастерство",
	},
	"branch_select_title": {
		"ko": "종파 선택", "en": "Choose a School", "zh": "选择宗派", "ja": "宗派を選ぶ",
		"es": "Elige una escuela", "pt-BR": "Escolha uma escola", "ru": "Выберите школу",
	},
	"branch_select_lock_notice": {
		"ko": "한 번 고르면 이번 판 동안 바꿀 수 없습니다", "en": "Once chosen, it can't be changed this run", "zh": "一旦选择，本局内无法更改", "ja": "一度選ぶと、この周回中は変更できません",
		"es": "Una vez elegida, no se puede cambiar en esta partida", "pt-BR": "Depois de escolhida, não pode ser trocada nesta partida", "ru": "После выбора её нельзя сменить до конца забега",
	},
	"branch_select_prompt": {
		"ko": "종파를 고르세요", "en": "Pick a school", "zh": "请选择宗派", "ja": "宗派を選んでください",
		"es": "Elige una escuela", "pt-BR": "Escolha uma escola", "ru": "Выберите школу",
	},
	"branch_select_confirm": {
		"ko": "선택", "en": "Choose", "zh": "选择", "ja": "選択",
		"es": "Elegir", "pt-BR": "Escolher", "ru": "Выбрать",
	},
	"upgrade_title": {
		"ko": "초식 강화", "en": "Form Upgrade", "zh": "招式强化", "ja": "技の強化",
		"es": "Mejora de técnica", "pt-BR": "Aprimoramento de técnica", "ru": "Улучшение приёма",
	},
	"max_tier": {
		"ko": "5단 완성", "en": "Tier 5 mastered", "zh": "5段完成", "ja": "5段完成",
		"es": "Nivel 5 dominado", "pt-BR": "Nível 5 dominado", "ru": "Ступень 5 освоена",
	},
	"completion_title": {
		"ko": "5단 완성: 하나를 고르세요", "en": "Tier 5 mastered: choose one", "zh": "5段完成：请选择一项", "ja": "5段完成：1つ選んでください",
		"es": "Nivel 5 dominado: elige uno", "pt-BR": "Nível 5 dominado: escolha um", "ru": "Ступень 5 освоена: выберите одно",
	},
	"completion_byproduct_tag": {
		"ko": "상승무공", "en": "Ascended Art", "zh": "上乘武功", "ja": "上乗武功",
		"es": "Arte ascendido", "pt-BR": "Arte ascendida", "ru": "Высшее искусство",
	},
	"completion_option_tag": {
		"ko": "초식 강화 옵션", "en": "Form Option", "zh": "招式强化选项", "ja": "技の強化オプション",
		"es": "Opción de técnica", "pt-BR": "Opção de técnica", "ru": "Свойство приёма",
	},
	"completion_owned": {
		"ko": "완성 보상: {reward}", "en": "Mastery reward: {reward}", "zh": "完成奖励：{reward}", "ja": "完成報酬：{reward}",
		"es": "Recompensa de maestría: {reward}", "pt-BR": "Recompensa de maestria: {reward}", "ru": "Награда за мастерство: {reward}",
	},
	"completion_notice": {
		"ko": "고른 보상은 바꿀 수 없습니다", "en": "This choice can't be changed", "zh": "选择后无法更改", "ja": "選んだ報酬は変更できません",
		"es": "Esta elección no se puede cambiar", "pt-BR": "Esta escolha não pode ser alterada", "ru": "Этот выбор нельзя изменить",
	},
	"completion_pending": {
		"ko": "5단 완성 보상을 고르세요", "en": "Choose your Tier 5 reward", "zh": "请选择5段完成奖励", "ja": "5段の完成報酬を選んでください",
		"es": "Elige tu recompensa de nivel 5", "pt-BR": "Escolha sua recompensa de nível 5", "ru": "Выберите награду ступени 5",
	},
	"chosik_option_cooldown": {
		"ko": "{skill} 쿨타임 30% 감소", "en": "{skill} cooldown -30%", "zh": "{skill} 冷却 -30%", "ja": "{skill} クールタイム -30%",
		"es": "Enfriamiento de {skill} -30%", "pt-BR": "Recarga de {skill} -30%", "ru": "Перезарядка «{skill}» -30%",
	},
	"chosik_option_gauge_cost": {
		"ko": "{skill} 기력 소모 50 감소", "en": "{skill} energy cost -50", "zh": "{skill} 气力消耗 -50", "ja": "{skill} 気力消費 -50",
		"es": "Coste de energía de {skill} -50", "pt-BR": "Custo de energia de {skill} -50", "ru": "Расход энергии «{skill}» -50",
	},
	"chosik_option_branch_effect": {
		"ko": "{branch} 효과 50% 강화", "en": "{branch} effect +50%", "zh": "{branch}效果 +50%", "ja": "{branch}効果 +50%",
		"es": "Efecto de {branch} +50%", "pt-BR": "Efeito de {branch} +50%", "ru": "Эффект «{branch}» +50%",
	},
	# 강화 화면 "구슬 채우기"(2~5단). 빈 구슬이 하나씩 차오르며 한 단씩 오른다.
	"forge_current": {
		"ko": "지금 효과", "en": "Current effects", "zh": "当前效果", "ja": "現在の効果",
		"es": "Efectos actuales", "pt-BR": "Efeitos atuais", "ru": "Текущие эффекты",
	},
	"forge_next": {
		"ko": "다음 구슬 · {tier}단", "en": "Next orb · Tier {tier}", "zh": "下一颗珠·{tier}段", "ja": "次の珠・{tier}段",
		"es": "Siguiente orbe · nivel {tier}", "pt-BR": "Próximo orbe · nível {tier}", "ru": "Следующая бусина · ступень {tier}",
	},
	"forge_bead": {
		"ko": "구슬 {index} · {tier}단", "en": "Orb {index} · Tier {tier}", "zh": "第{index}颗珠·{tier}段", "ja": "{index}つ目の珠・{tier}段",
		"es": "Orbe {index} · nivel {tier}", "pt-BR": "Orbe {index} · nível {tier}", "ru": "Бусина {index} · ступень {tier}",
	},
	"forge_confirm": {
		"ko": "구슬 채우기", "en": "Fill Orb", "zh": "注满珠子", "ja": "珠を満たす",
		"es": "Llenar orbe", "pt-BR": "Encher orbe", "ru": "Наполнить бусину",
	},
	"forge_hint": {
		"ko": "빈 구슬에 마우스를 올리면 그 단의 효과를 봅니다", "en": "Hover an empty orb to see its tier", "zh": "将鼠标移到空珠上可查看该段效果", "ja": "空の珠にカーソルを合わせるとその段の効果を表示",
		"es": "Pasa el cursor sobre un orbe vacío para ver su nivel", "pt-BR": "Passe o cursor sobre um orbe vazio para ver o nível", "ru": "Наведите на пустую бусину, чтобы увидеть ступень",
	},
	"stagger_popup": {
		"ko": "경직", "en": "Stagger", "zh": "僵直", "ja": "硬直",
		"es": "Parálisis", "pt-BR": "Paralisia", "ru": "Оцепенение",
	},
}


static func text(key: String, replacements: Dictionary = {}) -> String:
	var entries: Dictionary = TEXT.get(key, {})
	var locale := LanguageSettings.get_language()
	var value := str(entries.get(locale, entries.get("ko", key)))
	for replacement_key in replacements:
		value = value.replace("{%s}" % str(replacement_key), str(replacements[replacement_key]))
	return value


static func branch_name(branch: String) -> String:
	return text("branch_%s" % branch)


static func branch_identity(branch: String) -> String:
	return text("branch_%s_identity" % branch)


static func has_all_locales() -> bool:
	for key: Variant in TEXT.keys():
		var entries: Dictionary = TEXT[key]
		for locale: String in LanguageSettings.SUPPORTED_LANGUAGES:
			if str(entries.get(locale, "")).strip_edges().is_empty():
				return false
	return true

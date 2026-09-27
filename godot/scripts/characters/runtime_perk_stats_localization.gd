extends RefCounted

## Controlled stat-label localization. Numbers and signs are computed by the
## production projection first, then preserved verbatim in all six translations.
## Longest labels go first so short units cannot split a label. The numeric
## census smoke seals every registered stat line at authored and overflow levels.
const LOCALE_INDEX := {"en": 0, "zh": 1, "ja": 2, "es": 3, "pt-BR": 4, "ru": 5}
const TERMS := {
	"콤보 공속 가산 상한: 벽력타": [
		"Combo speed bonus cap: Thunderclap Strike",
		"连击球速加成上限：霹雳打",
		"コンボ球速加算上限：霹靂打",
		"Límite de velocidad por combo: Golpe Relámpago",
		"Limite de velocidade por combo: Golpe Relâmpago",
		"Предел прибавки скорости комбо: драйв"
	],
	"천뢰격": [
		"Heavenly Thunder Strike",
		"天雷击",
		"天雷撃",
		"Golpe del Trueno Celestial",
		"Golpe do Trovão Celestial",
		"Небесный громовой удар"
	],
	"커브 콤보항": [
		"combo curve term",
		"弧线连击项",
		"カーブのコンボ項",
		"curva por combo",
		"curva por combo",
		"кривая комбо"
	],
	"초기부스트 감쇄": [
		"initial boost decay",
		"初始加速衰减",
		"初期ブースト減衰",
		"decaimiento del impulso inicial",
		"decaimento do impulso inicial",
		"спад начального ускорения"
	],
	"킥 조준 보정": [
		"Kick aim correction",
		"踢击瞄准修正",
		"キック照準補正",
		"Corrección de puntería de patada",
		"Correção de mira do chute",
		"Коррекция прицеливания пинка"
	],
	"공속 배율": [
		"ball speed multiplier",
		"球速倍率",
		"球速倍率",
		"multiplicador de velocidad",
		"multiplicador de velocidade",
		"множитель скорости мяча"
	],
	"용광로 넉백볼": [
		"furnace knockback ball chance",
		"熔炉击退球概率",
		"炉のノックバック球確率",
		"probabilidad de pelota de retroceso",
		"chance de bola de recuo",
		"шанс огненного отбрасывающего мяча"
	],
	"참격 사거리/가로폭": [
		"Slash range/width",
		"斩击射程/宽度",
		"斬撃射程/横幅",
		"Alcance/anchura del corte",
		"Alcance/largura do corte",
		"Дальность/ширина разреза"
	],
	"참격 속도": [
		"slash speed",
		"斩击速度",
		"斬撃速度",
		"velocidad del corte",
		"velocidade do corte",
		"скорость разреза"
	],
	"기력 소모": [
		"vigor cost",
		"气力消耗",
		"気力消費",
		"coste de vigor",
		"custo de vigor",
		"расход энергии"
	],
	"추가 유도검기": [
		"extra homing blade",
		"追加追踪剑气",
		"追加誘導剣気",
		"hoja guiada adicional",
		"lâmina guiada extra",
		"дополнительный самонаводящийся клинок"
	],
	"유도검기": [
		"homing blade",
		"追踪剑气",
		"誘導剣気",
		"hoja guiada",
		"lâmina guiada",
		"самонаводящийся клинок"
	],
	"천뢰진각/혼천흑창 준비": [
		"Heavenly Thunder Quaking Kick/Chaos-Heaven Black Spear preparation",
		"天雷震脚/混天黑枪准备",
		"天雷震脚/混天黒槍準備",
		"Preparación de Patada sísmica del trueno celestial/Lanza negra del cielo caótico",
		"Preparação de Chute sísmico do trovão celestial/Lança negra do céu caótico",
		"Подготовка Громовая сотрясающая стопа/Черное копье хаоса"
	],
	"천뢰진각 수면": [
		"Heavenly Thunder Quaking Kick sleep",
		"天雷震脚睡眠",
		"天雷震脚睡眠",
		"sueño de Patada sísmica del trueno celestial",
		"sono de Chute sísmico do trovão celestial",
		"сон Громовая сотрясающая стопа"
	],
	"독영절맥 혼란": [
		"Poison-Shadow Meridian Sever confusion",
		"毒影截脉混乱",
		"毒影截脈混乱",
		"confusión de Corte del meridiano de sombra venenosa",
		"confusão de Corte do meridiano da sombra venenosa",
		"замешательство Рассечение меридианов ядовитой тенью"
	],
	"쌍영분신 지속": [
		"Twin-Shadow Doppelganger duration",
		"双影分身持续",
		"双影分身持続",
		"duración de Doble de sombras gemelas",
		"duração de Duplo das sombras gêmeas",
		"длительность Двойник парных теней"
	],
	"쌍영분신 HP": [
		"clone HP",
		"分身HP",
		"分身HP",
		"PV del clon",
		"PV do clone",
		"ОЗ двойника"
	],
	"초식 쿨": [
		" skill cooldown",
		"项招式冷却",
		"招式クールタイム",
		" habilidades: recarga",
		" habilidades: recarga",
		" приёма: откат"
	],
	"슈퍼아머": [
		"super armor",
		"霸体",
		"スーパーアーマー",
		"superarmadura",
		"superarmadura",
		"суперброня"
	],
	"분신 복제": [
		"clones copy skills",
		"分身复制招式",
		"分身が招式を複製",
		"clones copian habilidades",
		"clones copiam habilidades",
		"двойники копируют приёмы"
	],
	"단총통 정확도": [
		"Short cannon spread",
		"短铳筒散布",
		"短銃筒のばらつき",
		"Dispersión del cañón corto",
		"Dispersão do canhão curto",
		"Разброс короткой пищали"
	],
	"탄속": [
		"shot speed",
		"弹速",
		"弾速",
		"velocidad de proyectil",
		"velocidade do projétil",
		"скорость снаряда"
	],
	"장전": [
		"ammo capacity",
		"弹匣容量",
		"装填数",
		"capacidad de munición",
		"capacidade de munição",
		"вместимость магазина"
	],
	"능공허도 최대 게이지": [
		"Air-step maximum gauge",
		"凌空虚渡气力上限",
		"凌空虚渡の最大ゲージ",
		"Medidor máximo en vuelo",
		"Medidor máximo de voo",
		"Максимальная шкала полёта"
	],
	"체공 중 게이지 획득": [
		"airborne gauge gain",
		"浮空时气力获得",
		"滞空中のゲージ獲得",
		"ganancia de energía en el aire",
		"ganho de energia no ar",
		"получение энергии в воздухе"
	],
	"경신보/청심결/건곤환문 지속시간": [
		"Lightness Step/Clear-Heart Art/Heaven-Earth Exchange Gate duration",
		"轻身步/清心诀/乾坤换门持续",
		"軽身歩/清心訣/乾坤換門の持続",
		"Duración de Paso Ligero/Fórmula del Corazón Sereno/Puerta de Intercambio Cielo-Tierra",
		"Duração de Passo Leve/Fórmula do Coração Sereno/Portal de Troca Céu-Terra",
		"Длительность Лёгкий шаг/Формула ясного сердца/Врата обмена Неба и Земли"
	],
	"승리 보상 픽 절세무공 등장 확률": [
		"Peerless manual offer chance on victory",
		"胜利奖励绝世武功出现概率",
		"勝利報酬の絶世武功出現確率",
		"Probabilidad de manual supremo al vencer",
		"Chance de manual supremo na vitória",
		"Шанс высшего свитка за победу"
	],
	"무공 합일 무혼 비용 없음": [
		"no Martial Soul fusion cost",
		"武功合一不消耗武魂",
		"武功合一の武魂費用なし",
		"fusión sin coste de almas marciales",
		"fusão sem custo de almas marciais",
		"слияние без расхода боевых душ"
	],
	"무공 합일 무혼 비용": [
		"Martial Soul fusion cost",
		"武功合一武魂费用",
		"武功合一の武魂費用",
		"coste de almas marciales de fusión",
		"custo de almas marciais da fusão",
		"цена слияния в боевых душах"
	],
	"무공 선택지 보너스 발동 확률": [
		"Extra manual choice chance",
		"额外武功选项概率",
		"追加武功選択肢の確率",
		"Probabilidad de opción extra",
		"Chance de opção extra",
		"Шанс дополнительного варианта"
	],
	"합일 희귀 슬롯 확률": [
		"fusion rare slot chance",
		"合一稀有槽概率",
		"合一レア枠確率",
		"probabilidad de ranura rara",
		"chance de espaço raro",
		"шанс редкой ячейки слияния"
	],
	"상승무공": [
		"advanced manuals",
		"上乘武功",
		"上乗武功",
		"manuales avanzados",
		"manuais avançados",
		"продвинутые свитки"
	],
	"개 비중": [
		"-manual weight",
		"个的权重",
		"個の重み",
		" manual: peso",
		" manual: peso",
		" свиток: вес"
	],
	"%p를": [
		"pp from this to",
		"个百分点转至",
		"ポイントを次へ移動：",
		"pp hacia",
		"pp para",
		"п.п. в пользу"
	],
	"개와": [
		" and",
		"个和",
		"個と",
		" y",
		" e",
		" и"
	],
	"개로 이동": [
		" manuals",
		"个",
		"個",
		" manuales",
		" manuais",
		" свитков"
	],
	"무혼 보너스 출현 확률": [
		"Extra Martial Soul spawn chance",
		"额外武魂出现概率",
		"追加武魂出現確率",
		"Probabilidad de alma marcial extra",
		"Chance de alma marcial extra",
		"Шанс дополнительной боевой души"
	],
	"노드 선택 경로 무혼 개수": [
		"route Martial Soul count",
		"路线武魂数量",
		"経路の武魂個数",
		"almas marciales en ruta",
		"almas marciais na rota",
		"число боевых душ на пути"
	],
	"노드 선택 경로 금화 개수": [
		"route coin count",
		"路线金币数量",
		"経路の金貨個数",
		"monedas en ruta",
		"moedas na rota",
		"число монет на пути"
	],
	"실점 후 발동": [
		"Trigger after losing a point",
		"失分后触发",
		"失点後の発動",
		"Activación al perder punto",
		"Ativação ao perder ponto",
		"Срабатывание при потере очка"
	],
	"회선표 넉백": [
		"Boomerang knockback",
		"回旋镖击退",
		"ブーメランのノックバック",
		"Retroceso del búmeran",
		"Recuo do bumerangue",
		"Отбрасывание бумеранга"
	],
	"자동 활주": [
		"Automatic glides",
		"自动滑步",
		"自動滑走",
		"Deslizamientos automáticos",
		"Deslizes automáticos",
		"Автоматические рывки"
	],
	"필드 아이템·무혼 흡인 범위": [
		"Item/Martial Soul attraction radius",
		"道具/武魂吸引范围",
		"アイテム/武魂の吸引範囲",
		"Radio de atracción de objetos/almas",
		"Raio de atração de itens/almas",
		"Радиус притяжения предметов/душ"
	],
	"벽 반사 기력": [
		"Vigor from wall rebounds",
		"墙壁反弹气力",
		"壁反射の気力",
		"Vigor por rebote en pared",
		"Vigor por rebote na parede",
		"Энергия за отскок от стены"
	],
	"스테이지 전환 기력 보존": [
		"Vigor retained between stages",
		"换关气力保留",
		"ステージ移行時の気力保持",
		"Vigor conservado entre fases",
		"Vigor mantido entre fases",
		"Энергия при переходе этапа"
	],
	"토벽·널뛰기 폭": [
		"Wall/jump-board width",
		"土墙/跳板宽度",
		"土壁/跳び板の幅",
		"Anchura de muro/trampolín",
		"Largura de parede/trampolim",
		"Ширина стены/трамплина"
	],
	"토벽패 등장": [
		"wall item spawn",
		"土墙牌出现",
		"土壁札の出現",
		"aparición de muro",
		"aparição de parede",
		"появление стены"
	],
	"골드 획득량": [
		"Gold gained",
		"金币获得量",
		"ゴールド獲得量",
		"Oro obtenido",
		"Ouro obtido",
		"Полученное золото"
	],
	"아이템 더블스폰 확률": [
		"Double item spawn chance",
		"道具双重生成概率",
		"アイテム二重出現確率",
		"Probabilidad de objeto doble",
		"Chance de item duplo",
		"Шанс двойного предмета"
	],
	"신령환 가드 기력 비용": [
		"Spirit-pill guard vigor cost",
		"神灵丸格挡气力费用",
		"神霊丸ガードの気力費用",
		"Coste de vigor de guardia espiritual",
		"Custo de vigor da defesa espiritual",
		"Цена духовной защиты в энергии"
	],
	"패들 반사 공속 추가": [
		"paddle rebound speed bonus",
		"球拍反弹球速加成",
		"パドル反射の球速加算",
		"velocidad extra al devolver",
		"velocidade extra ao rebater",
		"прибавка скорости от ракетки"
	],
	"투척 속도": [
		"Throw speed",
		"投掷速度",
		"投擲速度",
		"Velocidad de lanzamiento",
		"Velocidade de arremesso",
		"Скорость броска"
	],
	"폭발 범위": [
		"blast radius",
		"爆炸范围",
		"爆発範囲",
		"radio de explosión",
		"raio de explosão",
		"радиус взрыва"
	],
	"연막": [
		"smoke duration",
		"烟幕持续",
		"煙幕持続",
		"duración del humo",
		"duração da fumaça",
		"длительность дыма"
	],
	"공 히트 시 발동": [
		"Trigger on ball hit",
		"击球时触发",
		"ボールヒット時の発動",
		"Activación al golpear pelota",
		"Ativação ao acertar bola",
		"Срабатывание при ударе по мячу"
	],
	"진행 중 초식의 전체 쿨타임": [
		"running skill total cooldown",
		"冷却中招式的总冷却",
		"冷却中の招式の全クールタイム",
		"recarga total de habilidades en curso",
		"recarga total de habilidades em curso",
		"полный откат активного приёма"
	],
	"짧은 활주 타격 기력": [
		"Short-glide hit vigor",
		"短滑步击球气力",
		"短い滑走打球の気力",
		"Vigor de golpe en deslizamiento corto",
		"Vigor de golpe em deslize curto",
		"Энергия удара в коротком рывке"
	],
	"활주 횟수가 없을 때 완전 활주 기력": [
		"Full glide vigor cost without tokens",
		"无滑步次数时完整滑步气力",
		"滑走回数なしでの完全滑走気力",
		"Coste de deslizamiento sin cargas",
		"Custo de deslize sem cargas",
		"Цена полного рывка без зарядов"
	],
	"자세보정": [
		"Posture correction",
		"姿态修正",
		"姿勢補正",
		"Corrección de postura",
		"Correção de postura",
		"Коррекция стойки"
	],
	"독안개 발동": [
		"Poison mist trigger",
		"毒雾触发",
		"毒霧発動",
		"Activación de niebla venenosa",
		"Ativação de névoa venenosa",
		"Срабатывание ядовитого тумана"
	],
	"공 타격 시": [
		"On ball hit",
		"击球时",
		"打球時",
		"Al golpear pelota",
		"Ao acertar bola",
		"При ударе по мячу"
	],
	"모든 무공 유효 경지": [
		"all manual effective levels",
		"所有武功有效境界",
		"全武功の有効境地",
		"niveles efectivos de todos los manuales",
		"níveis efetivos de todos os manuais",
		"эффективные уровни всех свитков"
	],
	"모든 일반 성장형 무공의 수치 능력치": [
		"All growing common manual numeric stats",
		"所有成长型普通武功数值",
		"全成長型一般武功の数値能力",
		"Estadísticas de manuales comunes mejorables",
		"Atributos de manuais comuns evolutivos",
		"Числовые свойства растущих обычных свитков"
	],
	"모든 수련의 능력치 효과": [
		"All training stat effects",
		"所有修炼属性效果",
		"全修練の能力効果",
		"Efectos de todo entrenamiento",
		"Efeitos de todo treinamento",
		"Эффекты всех тренировок"
	],
	"모든 초식 쿨타임": [
		"All skill cooldowns",
		"所有招式冷却",
		"全招式クールタイム",
		"Recarga de todas las habilidades",
		"Recarga de todas as habilidades",
		"Откаты всех приёмов"
	],
	"액티브 아이템 쿨타임": [
		"Active item cooldown",
		"主动道具冷却",
		"アクティブアイテムのクールタイム",
		"Recarga de objetos activos",
		"Recarga de itens ativos",
		"Откат активных предметов"
	],
	"액티브 사용시 기력": [
		"Vigor on active item use",
		"使用主动道具时气力",
		"アクティブ使用時の気力",
		"Vigor al usar objeto activo",
		"Vigor ao usar item ativo",
		"Энергия при использовании предмета"
	],
	"타이머형 아이템 지속": [
		"Timed item duration",
		"计时道具持续",
		"時間制アイテムの持続",
		"Duración de objetos temporales",
		"Duração de itens temporários",
		"Длительность временных предметов"
	],
	"아이템 유지 확률": [
		"Item retention chance",
		"道具保留概率",
		"アイテム保持確率",
		"Probabilidad de conservar objeto",
		"Chance de manter item",
		"Шанс сохранения предмета"
	],
	"발동 시 다음 활주 무료 + 재충전": [
		"on trigger: next glide free, recharge",
		"触发后下次滑步免费，充能",
		"発動時に次の滑走無料、再充填",
		"al activar: próximo deslizar gratis, recarga",
		"ao ativar: próximo deslize grátis, recarga",
		"при срабатывании: бесплатный рывок, перезарядка"
	],
	"벽사 잎": [
		"Protective leaves",
		"辟邪叶",
		"辟邪の葉",
		"Hojas protectoras",
		"Folhas protetoras",
		"Защитные листья"
	],
	"개 보호": [
		" protects",
		"片保护",
		"枚で防御",
		" de protección",
		" de proteção",
		" защиты"
	],
	"아이템 스폰 간격": [
		"Item spawn interval",
		"道具生成间隔",
		"アイテム出現間隔",
		"Intervalo de objetos",
		"Intervalo de itens",
		"Интервал предметов"
	],
	"아이템 스폰 시간": [
		"Item spawn delay",
		"道具生成等待",
		"アイテム出現待機",
		"Espera de aparición",
		"Espera de aparição",
		"Ожидание предмета"
	],
	"최대 활주 횟수": [
		"Maximum glide charges",
		"最大滑步次数",
		"最大滑走回数",
		"Cargas máximas de deslizamiento",
		"Cargas máximas de deslize",
		"Максимум зарядов рывка"
	],
	"활주시 몸집 세로": [
		"During glide: body height",
		"滑步时体型高度",
		"滑走中の体の高さ",
		"Al deslizar: altura",
		"Ao deslizar: altura",
		"При рывке: высота тела"
	],
	"활주 재충전": [
		"Glide recharge",
		"滑步充能",
		"滑走再充填",
		"Recarga de deslizamiento",
		"Recarga de deslize",
		"Перезарядка рывка"
	],
	"활주 후딜": [
		"Glide recovery",
		"滑步后摇",
		"滑走後の硬直",
		"Recuperación del deslizamiento",
		"Recuperação do deslize",
		"Задержка после рывка"
	],
	"활주 거리": [
		"Glide distance",
		"滑步距离",
		"滑走距離",
		"Distancia de deslizamiento",
		"Distância de deslize",
		"Дальность рывка"
	],
	"활주시": [
		"On glide",
		"滑步时",
		"滑走時",
		"Al deslizar",
		"Ao deslizar",
		"При рывке"
	],
	"확률로 운기장막": [
		"chance of energy veil",
		"概率生成气幕",
		"確率で気の幕",
		"de probabilidad de velo",
		"de chance de véu",
		"шанс энергетической завесы"
	],
	"최대 기력": [
		"Maximum vigor",
		"最大气力",
		"最大気力",
		"Vigor máximo",
		"Vigor máximo",
		"Максимум энергии"
	],
	"타격 기력": [
		"Hit vigor",
		"击球气力",
		"打球気力",
		"Vigor por golpe",
		"Vigor por golpe",
		"Энергия за удар"
	],
	"실점 무효 확률": [
		"Point-loss negation chance",
		"失分无效概率",
		"失点無効確率",
		"Probabilidad de anular punto perdido",
		"Chance de anular ponto perdido",
		"Шанс отмены потери очка"
	],
	"몸집 크기": [
		"Body size",
		"体型",
		"体の大きさ",
		"Tamaño corporal",
		"Tamanho corporal",
		"Размер тела"
	],
	"이동속도": [
		"Move speed",
		"移动速度",
		"移動速度",
		"Velocidad de movimiento",
		"Velocidade de movimento",
		"Скорость движения"
	],
	"아이템 쿨타임": [
		"item cooldown",
		"道具冷却",
		"アイテムクールタイム",
		"recarga de objetos",
		"recarga de itens",
		"откат предметов"
	],
	"발사속도": [
		"launch speed",
		"发射速度",
		"発射速度",
		"velocidad de lanzamiento",
		"velocidade de lançamento",
		"скорость запуска"
	],
	"쿨타임": [
		"cooldown",
		"冷却",
		"クールタイム",
		"recarga",
		"recarga",
		"откат"
	],
	"프레임": [
		" frames",
		"帧",
		"フレーム",
		" fotogramas",
		" quadros",
		" кадр."
	],
	"준비": [
		"preparation",
		"准备",
		"準備",
		"preparación",
		"preparação",
		"подготовка"
	],
	"넉백": [
		"knockback",
		"击退",
		"ノックバック",
		"retroceso",
		"recuo",
		"отбрасывание"
	],
	"스턴": [
		"stun",
		"眩晕",
		"スタン",
		"aturdimiento",
		"atordoamento",
		"оглушение"
	],
	"스폰": [
		"spawn",
		"生成",
		"出現",
		"aparición",
		"aparição",
		"появление"
	],
	"유도": [
		"homing",
		"追踪",
		"誘導",
		"guiado",
		"guiado",
		"наведение"
	],
	"기력": [
		"vigor",
		"气力",
		"気力",
		"vigor",
		"vigor",
		"энергия"
	],
	"발동": [
		"trigger chance",
		"触发概率",
		"発動確率",
		"probabilidad de activación",
		"chance de ativação",
		"шанс срабатывания"
	],
	"파편": [
		"shards",
		"碎片",
		"破片",
		"fragmentos",
		"fragmentos",
		"осколки"
	],
	"보호": [
		"protection",
		"保护",
		"保護",
		"protección",
		"proteção",
		"защита"
	],
	"지속": [
		"duration",
		"持续",
		"持続",
		"duración",
		"duração",
		"длительность"
	],
	"가로": [
		"width",
		"宽度",
		"横幅",
		"anchura",
		"largura",
		"ширина"
	],
	"확률": [
		"chance",
		"概率",
		"確率",
		"probabilidad",
		"chance",
		"шанс"
	],
	"증폭": [
		"amplification",
		"增幅",
		"増幅",
		"amplificación",
		"amplificação",
		"усиление"
	],
	"단축": [
		"shorter",
		"缩短",
		"短縮",
		"menos",
		"menos",
		"сокращение"
	],
	"증가": [
		"increase",
		"增加",
		"増加",
		"más",
		"mais",
		"увеличение"
	],
	"감소": [
		"reduction",
		"减少",
		"減少",
		"menos",
		"menos",
		"снижение"
	],
	"소모": [
		"spent",
		"消耗",
		"消費",
		"gastado",
		"gasto",
		"расход"
	],
	"하한": [
		"floor",
		"下限",
		"下限",
		"mínimo",
		"mínimo",
		"минимум"
	],
	"캡": [
		"cap",
		"上限",
		"上限",
		"límite",
		"limite",
		"предел"
	],
	"초": [
		"s",
		"秒",
		"秒",
		" s",
		" s",
		" с"
	],
	"회": [
		" uses",
		"次",
		"回",
		" usos",
		" usos",
		" раз"
	],
	"발": [
		" rounds",
		"发",
		"発",
		" cargas",
		" cargas",
		" зарядов"
	],
	"개": [
		"",
		"个",
		"個",
		"",
		"",
		""
	]
}
static var _ordered_keys: Array = _build_ordered_keys()


static func _build_ordered_keys() -> Array:
	var keys := TERMS.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	return keys


static func translate_stats(text: String, language: String) -> String:
	if not LOCALE_INDEX.has(language):
		return text
	var translated := text
	var index: int = LOCALE_INDEX[language]
	for key: String in _ordered_keys:
		translated = translated.replace(key, str(TERMS[key][index]))
	return translated

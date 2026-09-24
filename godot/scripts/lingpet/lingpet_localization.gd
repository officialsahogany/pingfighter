extends RefCounted

# Kept independent of LanguageSettings and LingpetCatalog to avoid a preload
# cycle. LanguageSettings consults this owner before its general-purpose table.
const LOCALE_INDEX := {"en": 0, "zh": 1, "ja": 2, "es": 3, "pt-BR": 4, "ru": 5}
const TEXT_BY_SOURCE := {
	"2번째 액티브 스킬 해금": ["Unlock a second active skill", "解锁第二个主动技能", "2つ目のアクティブスキルを解放", "Desbloquea una segunda habilidad activa", "Desbloqueia uma segunda habilidade ativa", "Открывает второе активное умение"],
	"2번째 패시브 스킬 해금": ["Unlock a second passive skill", "解锁第二个被动技能", "2つ目のパッシブスキルを解放", "Desbloquea una segunda habilidad pasiva", "Desbloqueia uma segunda habilidade passiva", "Открывает второе пассивное умение"],
	"수호령": ["Guardian Spirit", "守护灵", "守護霊", "Espíritu guardián", "Espírito guardião", "Дух-хранитель"],
	"액티브 스킬": ["Active Skill", "主动技能", "アクティブスキル", "Habilidad activa", "Habilidade ativa", "Активное умение"],
	"패시브 스킬": ["Passive Skill", "被动技能", "パッシブスキル", "Habilidad pasiva", "Habilidade passiva", "Пассивное умение"],
	"패시브": ["Passive", "被动", "パッシブ", "Pasiva", "Passiva", "Пассивное"],
	"액티브 · %s쿨타임 %s": ["Active · %sCooldown %s", "主动 · %s冷却 %s", "アクティブ · %sクールタイム %s", "Activa · %sRecarga %s", "Ativa · %sRecarga %s", "Активное · %sПерезарядка %s"],
	"받아치기": ["Return", "回击", "打ち返し", "Devolución", "Rebatida", "Отбитие"],
	"이동": ["Movement", "移动", "移動", "Movimiento", "Movimento", "Движение"],
	"추적": ["Tracking", "追踪", "追跡", "Rastreo", "Rastreamento", "Поиск"],
	"전이": ["Warp", "传送", "転移", "Teletransporte", "Teletransporte", "Перенос"],
	"액티브 선택": ["Choose Active", "选择主动技能", "アクティブを選択", "Elegir activa", "Escolher ativa", "Выбор активного умения"],
	"패시브 선택": ["Choose Passive", "选择被动技能", "パッシブを選択", "Elegir pasiva", "Escolher passiva", "Выбор пассивного умения"],
	"2nd 액티브 선택": ["Choose Second Active", "选择第二主动技能", "第2アクティブを選択", "Elegir segunda activa", "Escolher segunda ativa", "Выбор второго активного умения"],
	"2nd 패시브 선택": ["Choose Second Passive", "选择第二被动技能", "第2パッシブを選択", "Elegir segunda pasiva", "Escolher segunda passiva", "Выбор второго пассивного умения"],
	"스킬 선택": ["Choose Skill", "选择技能", "スキルを選択", "Elegir habilidad", "Escolher habilidade", "Выбор умения"],
	"액티브 후보": ["Active Candidate", "主动技能候选", "アクティブ候補", "Activa disponible", "Opção de ativa", "Вариант активного умения"],
	"패시브 후보": ["Passive Candidate", "被动技能候选", "パッシブ候補", "Pasiva disponible", "Opção de passiva", "Вариант пассивного умения"],
	"2nd 액티브 후보": ["Second Active Candidate", "第二主动技能候选", "第2アクティブ候補", "Segunda activa disponible", "Opção de segunda ativa", "Вариант второго активного умения"],
	"2nd 패시브 후보": ["Second Passive Candidate", "第二被动技能候选", "第2パッシブ候補", "Segunda pasiva disponible", "Opção de segunda passiva", "Вариант второго пассивного умения"],
	"후보": ["Candidate", "候选", "候補", "Opción", "Opção", "Вариант"],
	"수호령이 전투 중 자동으로 사용하는 액티브 스킬입니다.": ["An active skill the guardian spirit uses automatically in battle.", "守护灵在战斗中自动使用的主动技能。", "守護霊が戦闘中に自動で使うアクティブスキルです。", "Habilidad activa que el espíritu guardián usa automáticamente en combate.", "Habilidade ativa que o espírito guardião usa automaticamente em combate.", "Активное умение, которое дух-хранитель автоматически применяет в бою."],
	"두 번째 액티브 슬롯에 장착된 수호령 스킬입니다.": ["The guardian spirit skill equipped in the second active slot.", "装备在第二主动栏位的守护灵技能。", "第2アクティブ枠に装備した守護霊のスキルです。", "Habilidad del espíritu guardián equipada en la segunda ranura activa.", "Habilidade do espírito guardião equipada no segundo espaço de ativa.", "Умение духа-хранителя во второй активной ячейке."],
	"수호령에게 배정된 패시브 스킬입니다.": ["The passive skill assigned to this guardian spirit.", "分配给该守护灵的被动技能。", "この守護霊に割り当てられたパッシブスキルです。", "Habilidad pasiva asignada a este espíritu guardián.", "Habilidade passiva atribuída a este espírito guardião.", "Пассивное умение, назначенное этому духу-хранителю."],
	"두 번째 패시브 슬롯에 장착된 수호령 스킬입니다.": ["The guardian spirit skill equipped in the second passive slot.", "装备在第二被动栏位的守护灵技能。", "第2パッシブ枠に装備した守護霊のスキルです。", "Habilidad del espíritu guardián equipada en la segunda ranura pasiva.", "Habilidade do espírito guardião equipada no segundo espaço de passiva.", "Умение духа-хранителя во второй пассивной ячейке."],
	"플레이어가 공을 받아칠 때 기력 획득량이 증가합니다.": ["Increases energy gained when the player returns the ball.", "玩家回击球时，获得的气力增加。", "プレイヤーが球を打ち返したときの気力獲得量が増えます。", "Aumenta la energía obtenida cuando el jugador devuelve la pelota.", "Aumenta a energia obtida quando o jogador rebate a bola.", "Увеличивает получение энергии, когда игрок отбивает мяч."],
	"선택하면 이 스킬이 수호령 슬롯에 고정됩니다.": ["Selecting this skill locks it into the guardian spirit's slot.", "选择后，该技能将固定在守护灵栏位中。", "選ぶと、このスキルが守護霊の枠に固定されます。", "Al elegir esta habilidad, queda fijada en la ranura del espíritu guardián.", "Ao escolher esta habilidade, ela fica fixa no espaço do espírito guardião.", "Выбранное умение закрепляется в ячейке духа-хранителя."],
	"백린": ["Baekrin", "白麟", "白麟", "Baekrin", "Baekrin", "Пэкрин"],
	"살각시": ["Salgaksi", "萨尔嘉希", "サルガクシ", "Salgaksi", "Salgaksi", "Сальгакси"],
	"벼락여우": ["Thunder Fox", "雷狐", "雷狐", "Zorro del trueno", "Raposa do trovão", "Грозовой лис"],
	"달벳": ["Dalbet", "月蝠", "ダルベット", "Dalbet", "Dalbet", "Дальбет"],
	"마리보": ["Maribo", "玛里波", "マリボ", "Maribo", "Maribo", "Марибо"],
	"밀쿠": ["Milku", "米尔库", "ミルク", "Milku", "Milku", "Милку"],
	"빠나몽": ["Ppanamong", "芭娜蒙", "パナモン", "Ppanamong", "Ppanamong", "Ппанамон"],
	"네쿠링": ["Nekuring", "奈库铃", "ネクリン", "Nekuring", "Nekuring", "Некурин"],
	"방망깨비": ["Bangmangkkaebi", "棒槌鬼", "バンマンケビ", "Bangmangkkaebi", "Bangmangkkaebi", "Панманккэби"],
	"세라비": ["Serabi", "瑟拉碧", "セラビ", "Serabi", "Serabi", "Сераби"],
	"오로샤": ["Orosha", "奥罗莎", "オロシャ", "Orosha", "Orosha", "Ороша"],
	"모락모랑": ["Morakmorang", "莫拉莫朗", "モラクモラン", "Morakmorang", "Morakmorang", "Моракморан"],
	"라호세트": ["Rahoset", "拉霍塞特", "ラホセット", "Rahoset", "Rahoset", "Рахосет"],
	"파루키라스": ["Parukiras", "帕鲁奇拉斯", "パルキラス", "Parukiras", "Parukiras", "Парукирас"],
	"볼탄": ["Voltan", "沃尔坦", "ボルタン", "Voltan", "Voltan", "Волтан"],
	"백린이 5초 동안 목린으로 변신해 신령환처럼 공을 자동으로 막습니다. 가드에 성공할 때마다 공의 공격 속도가 15% 증가합니다.": [
		"Baekrin transforms into Mokrin for 5 seconds and automatically blocks the ball like a spirit ring. Each successful block increases the ball's attack speed by 15%.",
		"白麟变身为木麟，持续5秒，像神灵环一样自动挡球。每次成功防御都会使球的攻击速度提高15%。",
		"白麟が5秒間、木麟に変身し、神霊環のように自動で球を防ぎます。ガードに成功するたび、球の攻撃速度が15%上がります。",
		"Baekrin se transforma en Mokrin durante 5 segundos y bloquea la pelota automáticamente, como un anillo espiritual. Cada bloqueo exitoso aumenta la velocidad de ataque de la pelota un 15%.",
		"Baekrin se transforma em Mokrin por 5 segundos e bloqueia a bola automaticamente, como um anel espiritual. Cada bloqueio bem-sucedido aumenta a velocidade de ataque da bola em 15%.",
		"Пэкрин на 5 секунд превращается в Мокрина и автоматически блокирует мяч, словно духовное кольцо. Каждый успешный блок повышает скорость атаки мяча на 15%."
	],
	"살각시가 플레이어 쪽 좌우에 줄에 묶인 목각 저주 인형을 내려보냅니다. 인형은 등대처럼 흔들리는 빛을 위로 쏘며, 빛은 성급에 따라 35~95% 확률로 보스를 유도하고 고성급일수록 더 집중적으로 비춥니다. 빛에 닿고 있는 동안만 보스가 혼란에 빠집니다. 하강하는 공이 인형에 맞으면 공은 위로 튕기고 해당 인형은 파괴됩니다.": [
		"Salgaksi lowers cursed wooden dolls on strings to either side of the player's field. The dolls project sweeping beams upward like lighthouses. Depending on star rank, each beam has a 35–95% chance to lure the boss and becomes more focused at higher ranks. The boss is confused only while touching the light. A descending ball that hits a doll bounces upward and destroys that doll.",
		"萨尔嘉希在玩家场地左右两侧放下用线悬吊的木制诅咒人偶。人偶像灯塔一样向上照射摆动的光束，依星级有35~95%的概率诱导首领；星级越高，光束越集中。首领仅在接触光束期间陷入混乱。下落的球撞到人偶时会向上反弹，并摧毁该人偶。",
		"サルガクシがプレイヤー側の左右に、糸で吊るした呪いの木偶を下ろします。木偶は灯台のように揺れる光を上へ放ちます。星ランクに応じて35～95%の確率でボスを誘導し、高ランクほど光が集中します。ボスが混乱するのは光に触れている間だけです。落下中の球が木偶に当たると上へ跳ね返り、その木偶は壊れます。",
		"Salgaksi descuelga muñecos de madera malditos a ambos lados del campo del jugador. Proyectan haces de luz oscilantes hacia arriba, como faros. Según el rango de estrellas, la luz tiene un 35–95% de probabilidad de atraer al jefe y se concentra más a rangos altos. El jefe solo queda confundido mientras toca la luz. Si una pelota descendente golpea un muñeco, rebota hacia arriba y lo destruye.",
		"Salgaksi desce bonecos de madeira amaldiçoados, presos por fios, dos dois lados do campo do jogador. Eles projetam fachos de luz oscilantes para cima, como faróis. Conforme o nível de estrelas, a luz tem 35–95% de chance de atrair o chefe e fica mais concentrada em níveis altos. O chefe só fica confuso enquanto toca a luz. Uma bola descendente que atinge um boneco rebate para cima e o destrói.",
		"Сальгакси опускает на нитях проклятых деревянных кукол по краям поля игрока. Куклы светят вверх качающимися лучами, словно маяки. В зависимости от звёздного ранга свет с вероятностью 35–95% приманивает босса; на высоких рангах лучи более сосредоточены. Замешательство действует лишь при контакте со светом. Падающий мяч отскакивает от куклы вверх и уничтожает её."
	],
	"분홍 인형실을 빠르게 던져 락온된 보스를 살각시 앞까지 끌어당겨 뽀뽀한 뒤 제자리로 돌려놓습니다. 조종 중 줄이 공에 닿으면 줄이 끊기고 보스가 즉시 원래 위치로 되돌아갑니다. 줄이 도착하기 전에 보스가 락온 지점을 벗어나면 MISS. 2성부터 MISS 시 50% 확률로 0.5초 뒤 1회 재발사하고, 3성에서는 이 재시도를 최대 2회까지 이어갑니다.": [
		"Salgaksi quickly casts pink puppet threads, pulls the targeted boss close for a kiss, then returns it to its original position. If the ball touches a thread during control, the thread snaps and the boss returns immediately. The cast misses if the boss leaves the targeted spot before the threads arrive. At 2 stars, a miss has a 50% chance to trigger one retry after 0.5 seconds. At 3 stars, up to 2 retries can follow.",
		"快速甩出粉色傀儡线，将锁定的首领拉到萨尔嘉希面前亲吻，再送回原位。操控期间，球碰到线会将其切断，首领立即回到原位。若线到达前首领已离开锁定位置，则未命中。2星起，未命中时有50%的概率在0.5秒后重试1次；3星时最多可连续重试2次。",
		"ピンクの操り糸を素早く投げ、狙ったボスをサルガクシの前へ引き寄せてキスし、元の位置へ戻します。操作中に球が糸に触れると糸が切れ、ボスは即座に元の位置へ戻ります。糸が届く前にボスが狙った地点を離れると失敗します。2つ星からは失敗時に50%の確率で0.5秒後に1回再発射し、3つ星では最大2回まで再試行します。",
		"Salgaksi lanza hilos rosas, atrae al jefe fijado para darle un beso y lo devuelve a su posición original. Si la pelota toca un hilo durante el control, lo rompe y el jefe vuelve de inmediato. Falla si el jefe abandona el punto fijado antes de que lleguen los hilos. A partir de 2 estrellas, un fallo tiene un 50% de probabilidad de provocar 1 reintento tras 0,5 segundos. Con 3 estrellas, puede encadenar hasta 2 reintentos.",
		"Salgaksi lança fios rosas, puxa o chefe marcado para um beijo e o devolve à posição original. Se a bola tocar um fio durante o controle, ele se rompe e o chefe retorna imediatamente. O ataque erra se o chefe sair do ponto marcado antes da chegada dos fios. A partir de 2 estrelas, um erro tem 50% de chance de provocar 1 nova tentativa após 0,5 segundo. Com 3 estrelas, pode encadear até 2 novas tentativas.",
		"Сальгакси быстро бросает розовые нити, притягивает выбранного босса для поцелуя и возвращает на место. Если мяч задевает нить во время управления, она рвётся, а босс немедленно возвращается. Если босс уходит с выбранной точки до прибытия нитей, атака промахивается. С 2 звёзд промах с вероятностью 50% вызывает 1 повтор через 0,5 секунды. На 3 звёздах возможны до 2 повторов подряд."
	],
	"하강하는 공이 플레이어가 막기 어려운 궤도에 들어오면 벼락여우가 낙뢰를 내려 공을 보스 쪽으로 되받아칩니다. 속도는 보존되며, 2성부터 후속 낙뢰가 발동할 수 있습니다.": [
		"When a descending ball follows a path that is hard for the player to defend, Thunder Fox calls down lightning to return it toward the boss. The ball keeps its speed. From 2 stars, follow-up lightning can trigger.",
		"当下落的球进入玩家难以防守的轨迹时，雷狐召来落雷，将球击回首领方向。球速保持不变，2星起可能触发后续落雷。",
		"落下中の球がプレイヤーに防ぎにくい軌道に入ると、雷狐が雷を落としてボス側へ打ち返します。球の速度は維持され、2つ星からは追加の落雷が発動することがあります。",
		"Cuando una pelota descendente sigue una trayectoria difícil de defender, Zorro del trueno invoca un rayo que la devuelve hacia el jefe sin cambiar su velocidad. A partir de 2 estrellas, pueden activarse rayos adicionales.",
		"Quando uma bola descendente segue uma trajetória difícil de defender, Raposa do trovão invoca um raio que a rebate na direção do chefe sem alterar sua velocidade. A partir de 2 estrelas, podem ocorrer raios adicionais.",
		"Если падающий мяч летит по неудобной для защиты траектории, Грозовой лис вызывает молнию и отбивает его к боссу. Скорость мяча сохраняется. С 2 звёзд могут срабатывать дополнительные молнии."
	],
	"벼락여우가 일직선 번개 구체를 발사합니다. 뇌구는 처음 빠르게 날아간 뒤 점점 느려지고, 상대 진영에서 폭발해 전기 스파크에 닿은 보스를 감전시킵니다. 2성부터는 감전이 풀린 뒤 폭발 자리 주변에 미니 스파크가 0.3초 간격으로 튀어(2성 3회·3성 5회), 근처에 남은 보스가 닿으면 0.5초 추가 감전됩니다.": [
		"Thunder Fox fires a lightning orb in a straight line. It starts fast, gradually slows, then explodes on the opponent's side, shocking the boss on contact with its sparks. From 2 stars, after the shock ends, small sparks burst around the blast site every 0.3 seconds: 3 times at 2 stars and 5 at 3 stars. A nearby boss hit by a spark is shocked for another 0.5 seconds.",
		"雷狐发射沿直线飞行的雷球。雷球起初飞得很快，随后逐渐减速，在对方场地爆炸，使接触电火花的首领陷入感电。2星起，感电结束后，爆炸点周围每隔0.3秒迸出小火花（2星3次、3星5次）。仍在附近的首领接触火花后，会额外感电0.5秒。",
		"雷狐が直進する雷球を放ちます。雷球は最初は速く、徐々に減速して相手陣地で爆発し、火花に触れたボスを感電させます。2つ星からは感電が解けた後、爆発地点の周囲に0.3秒間隔で小さな火花が散ります（2つ星で3回、3つ星で5回）。近くに残ったボスが触れると、さらに0.5秒感電します。",
		"Zorro del trueno dispara un orbe eléctrico en línea recta. Sale rápido, pierde velocidad y explota en el campo rival, electrocutando al jefe si toca las chispas. Desde 2 estrellas, al terminar la electrocución brotan pequeñas chispas cada 0,3 segundos alrededor de la explosión: 3 veces con 2 estrellas y 5 con 3. Si el jefe sigue cerca y toca una chispa, sufre otros 0,5 segundos de electrocución.",
		"Raposa do trovão dispara um orbe elétrico em linha reta. Ele começa rápido, desacelera e explode no campo adversário, eletrocutando o chefe que tocar nas faíscas. A partir de 2 estrelas, após o choque terminar, pequenas faíscas surgem ao redor da explosão a cada 0,3 segundo: 3 vezes com 2 estrelas e 5 com 3. Se o chefe permanecer perto e tocar uma faísca, sofre mais 0,5 segundo de choque.",
		"Грозовой лис выпускает по прямой шар молнии. Он летит быстро, постепенно замедляется и взрывается на стороне противника, поражая босса током при касании искр. С 2 звёзд после окончания электрошока вокруг места взрыва вспыхивают искры с интервалом 0,3 секунды: 3 раза на 2 звёздах и 5 раз на 3. Если босс остаётся рядом и касается искры, электрошок действует ещё 0,5 секунды."
	],
	"달벳이 상대를 향해 돌진해 밀쳐냅니다. 2성부터 돌진을 2회, 3성부터 3회 연속으로 날립니다. 2성부터는 20% 확률로 2초간 기를 모아 단일 월각강타(넉백 +30%·1초 기절)를 날리고, 3성에서는 25% 확률·넉백 +50%·1.5초 기절로 강화됩니다. 상대가 이동 중이면 빗나갈 수 있습니다.": [
		"Dalbet charges at the opponent and knocks it back. It charges twice in succession from 2 stars and 3 times from 3 stars. At 2 stars, it has a 20% chance to charge energy for 2 seconds and deliver a single Moonhorn Smash: +30% knockback and a 1-second stun. At 3 stars, this improves to a 25% chance, +50% knockback, and a 1.5-second stun. A moving opponent can evade the attack.",
		"月蝠向对手冲锋并将其击退。2星起连续冲锋2次，3星起为3次。2星起有20%的概率蓄力2秒，施展单次月角重击（击退+30%、眩晕1秒）；3星时提升为25%概率、击退+50%、眩晕1.5秒。对手移动时可能躲开攻击。",
		"ダルベットが相手へ突進して吹き飛ばします。2つ星からは2回、3つ星からは3回連続で突進します。2つ星では20%の確率で2秒間力をため、月角強打を1回放ちます（ノックバック+30%・1秒気絶）。3つ星では発動率25%・ノックバック+50%・1.5秒気絶に強化されます。移動中の相手には外れることがあります。",
		"Dalbet carga contra el rival y lo empuja. Desde 2 estrellas encadena 2 cargas; desde 3, encadena 3. Con 2 estrellas tiene un 20% de probabilidad de concentrar energía durante 2 segundos y asestar un único Golpe del cuerno lunar: +30% de empuje y 1 segundo de aturdimiento. Con 3 estrellas mejora al 25% de probabilidad, +50% de empuje y 1,5 segundos de aturdimiento. Puede fallar si el rival se mueve.",
		"Dalbet avança contra o adversário e o empurra. A partir de 2 estrelas, faz 2 investidas seguidas; com 3, faz 3. Com 2 estrelas, tem 20% de chance de concentrar energia por 2 segundos e desferir um único Golpe do chifre lunar: +30% de repulsão e 1 segundo de atordoamento. Com 3 estrelas, melhora para 25% de chance, +50% de repulsão e 1,5 segundo de atordoamento. Pode errar se o adversário se mover.",
		"Дальбет бросается на противника и отталкивает его. С 2 звёзд выполняет 2 рывка подряд, с 3 — 3 рывка. На 2 звёздах с вероятностью 20% копит энергию 2 секунды и наносит один Удар лунного рога: отталкивание +30% и оглушение на 1 секунду. На 3 звёздах шанс повышается до 25%, отталкивание — до +50%, оглушение — до 1,5 секунды. Движущийся противник может уклониться."
	],
	"성급에 따라 속도와 수가 늘어나는 물방울을 발사합니다. 상대가 닿으면 2.0~4.0초 동안 물방울에 갇혀 움직일 수 없고, 2성부터 낮은 확률로 공에 터지지 않는 거대 무지개 물방울이 먼저 나갑니다.": [
		"Fires bubbles that become faster and more numerous with star rank. An opponent that touches one is trapped and unable to move for 2.0–4.0 seconds. From 2 stars, there is a small chance to fire a giant rainbow bubble first; the ball cannot pop it.",
		"发射随星级提升而加速、增多的泡泡。对手接触后会被困在泡泡中2.0~4.0秒，无法移动。2星起有小概率先发射一个不会被球击破的巨型彩虹泡泡。",
		"星ランクに応じて速度と数が増える泡を放ちます。触れた相手は2.0～4.0秒間、泡に閉じ込められて動けなくなります。2つ星からは低確率で、球に当たっても割れない巨大な虹色の泡を先に放ちます。",
		"Dispara burbujas cuya velocidad y cantidad aumentan con el rango de estrellas. Al tocar una, el rival queda atrapado e inmóvil durante 2,0–4,0 segundos. Desde 2 estrellas, hay una pequeña probabilidad de lanzar primero una burbuja arcoíris gigante que la pelota no puede romper.",
		"Dispara bolhas cuja velocidade e quantidade aumentam com o nível de estrelas. O adversário que tocar uma fica preso e imóvel por 2,0–4,0 segundos. A partir de 2 estrelas, há uma pequena chance de lançar primeiro uma bolha arco-íris gigante que a bola não consegue estourar.",
		"Выпускает пузыри, скорость и число которых растут со звёздным рангом. При касании противник попадает внутрь пузыря и не может двигаться 2,0–4,0 секунды. С 2 звёзд есть небольшой шанс сначала выпустить огромный радужный пузырь, который не лопается от мяча."
	],
	"물의 기운이 담긴 창을 던집니다. 상대 진영 벽에 닿으면 5초 동안 가로로 넓은 물장판을 만듭니다.": [
		"Throws a spear imbued with water energy. On hitting a wall on the opponent's side, it creates a wide horizontal pool that lasts 5 seconds.",
		"投掷蕴含水之力的长枪。击中对方场地的墙壁后，会形成横向宽阔的水域，持续5秒。",
		"水の力を込めた槍を投げます。相手陣地の壁に当たると、横に広い水たまりを5秒間作ります。",
		"Lanza una lanza imbuida de energía acuática. Al golpear una pared del campo rival, crea un charco ancho que dura 5 segundos.",
		"Arremessa uma lança imbuída de energia aquática. Ao atingir uma parede do campo adversário, cria uma poça larga na horizontal que dura 5 segundos.",
		"Бросает копьё, наполненное силой воды. Попав в стену на стороне противника, оно создаёт широкую горизонтальную водную зону на 5 секунд."
	],
	"밀쿠가 3초 동안 우유병을 제조합니다. 우유병은 성급에 따라 플레이어 몸집과 이미지 크기를 12~20% 키우며, 2성부터는 생산마다 30% 확률로 우유병 대신 유락이 나옵니다. 유락은 크기 증가에 더해 기력 구슬도 함께 회복합니다.": [
		"Milku takes 3 seconds to make a milk bottle. Depending on star rank, it increases the player's body and visual size by 12–20%. From 2 stars, each production has a 30% chance to yield milk curd instead. Milk curd increases size and also restores energy orbs.",
		"米尔库花费3秒制作一瓶牛奶。牛奶依星级使玩家体型和外观尺寸增大12~20%。2星起，每次制作有30%的概率产出乳酪来代替牛奶。乳酪除了增大体型，还会恢复气力球。",
		"ミルクが3秒かけて牛乳瓶を作ります。牛乳は星ランクに応じてプレイヤーの体格と見た目の大きさを12～20%拡大します。2つ星からは生産ごとに30%の確率で牛乳の代わりに乳酪ができます。乳酪は体を大きくするだけでなく、気力玉も回復します。",
		"Milku tarda 3 segundos en producir una botella de leche. Según el rango de estrellas, aumenta el tamaño corporal y visual del jugador un 12–20%. Desde 2 estrellas, cada producción tiene un 30% de probabilidad de dar cuajada en su lugar. La cuajada también restaura orbes de energía, además de aumentar el tamaño.",
		"Milku leva 3 segundos para produzir uma garrafa de leite. Conforme o nível de estrelas, ela aumenta o tamanho corporal e visual do jogador em 12–20%. A partir de 2 estrelas, cada produção tem 30% de chance de gerar coalhada no lugar do leite. Além de aumentar o tamanho, a coalhada restaura orbes de energia.",
		"Милку за 3 секунды делает бутылку молока. В зависимости от звёздного ранга молоко увеличивает тело и изображение игрока на 12–20%. С 2 звёзд каждая порция с вероятностью 30% заменяется творогом. Творог не только увеличивает размер, но и восстанавливает сферы энергии."
	],
	"밀쿠가 보스를 향해 빠른 우유 투사체를 연속 발사합니다. 맞은 보스는 성급에 따라 0.3~0.7초 기절하고, 호란의 단총통 기준 넉백 8~16을 받습니다. 2성부터는 발사마다 30% 확률로 일반 사격 대신 메가 우유 난사가 나갑니다.": [
		"Milku fires rapid milk projectiles at the boss. Depending on star rank, hits stun the boss for 0.3–0.7 seconds and apply 8–16 knockback on the same scale as Horan's Hand Cannon. From 2 stars, each firing has a 30% chance to become a Mega Milk Barrage instead of normal shots.",
		"米尔库向首领连续发射快速的牛奶弹。命中后依星级使首领眩晕0.3~0.7秒，并造成以虎兰短铳为基准的8~16点击退。2星起，每次射击有30%的概率以超级牛奶扫射代替普通射击。",
		"ミルクがボスへ高速の牛乳弾を連射します。命中したボスは星ランクに応じて0.3～0.7秒気絶し、ホランの短銃筒と同じ基準で8～16のノックバックを受けます。2つ星からは射撃ごとに30%の確率で、通常射撃がメガミルク乱射に変わります。",
		"Milku dispara rápidos proyectiles de leche contra el jefe. Según el rango de estrellas, cada impacto lo aturde durante 0,3–0,7 segundos y aplica 8–16 de empuje, en la misma escala que el cañón de mano de Horan. Desde 2 estrellas, cada disparo tiene un 30% de probabilidad de convertirse en una Megarráfaga de leche.",
		"Milku dispara rápidos projéteis de leite contra o chefe. Conforme o nível de estrelas, os impactos atordoam por 0,3–0,7 segundo e causam 8–16 de repulsão, na mesma escala do canhão de mão de Horan. A partir de 2 estrelas, cada disparo tem 30% de chance de virar uma Rajada gigante de leite no lugar dos tiros normais.",
		"Милку быстро обстреливает босса молочными снарядами. В зависимости от звёздного ранга попадание оглушает на 0,3–0,7 секунды и даёт 8–16 отталкивания по шкале ручной пушки Хоран. С 2 звёзд каждый выстрел с вероятностью 30% заменяется Мегаобстрелом молоком."
	],
	"빠나몽이 배 주머니에서 바나나를 꺼내 보스 진영 바닥에 던집니다. 성급이 오르면 바나나가 두 개로 늘고 더 멀리 미끄러집니다.": [
		"Ppanamong takes a banana from its belly pouch and tosses it onto the boss's field. Higher star ranks increase the number to two bananas and make them slide farther.",
		"芭娜蒙从腹部口袋里掏出香蕉，扔到首领场地的地面上。星级提升后，香蕉增至两根，并会滑得更远。",
		"パナモンが腹のポケットからバナナを取り出し、ボス陣地の床へ投げます。星ランクが上がるとバナナが2本に増え、より遠くまで滑ります。",
		"Ppanamong saca un plátano de su bolsa abdominal y lo lanza al suelo del campo del jefe. Al subir el rango de estrellas, lanza dos plátanos y estos se deslizan más lejos.",
		"Ppanamong tira uma banana da bolsa na barriga e a joga no chão do campo do chefe. Com mais estrelas, passa a lançar duas bananas, que deslizam mais longe.",
		"Ппанамон достаёт банан из сумки на животе и бросает на пол в поле босса. С ростом звёздного ранга бананов становится два, и они скользят дальше."
	],
	"빠나몽이 산왕호령으로 접근하는 공을 위쪽으로 튕겨냅니다. 성급이 오르면 포효 반경과 순간 반사 배율이 커집니다.": [
		"Ppanamong uses Mountain King's Roar to deflect an approaching ball upward. Higher star ranks increase the roar's radius and the instant reflection multiplier.",
		"芭娜蒙以山王号令将接近的球弹向上方。星级越高，咆哮范围和瞬间反弹倍率越大。",
		"パナモンが山王号令で接近する球を上へ弾き返します。星ランクが上がると、咆哮の範囲と瞬間反射倍率が大きくなります。",
		"Ppanamong usa Rugido del rey de la montaña para desviar hacia arriba la pelota que se acerca. Un mayor rango de estrellas aumenta el radio del rugido y el multiplicador de reflexión instantánea.",
		"Ppanamong usa Rugido do rei da montanha para rebater para cima a bola que se aproxima. Mais estrelas aumentam o raio do rugido e o multiplicador de reflexão instantânea.",
		"Ппанамон использует Рёв горного царя, чтобы отбить приближающийся мяч вверх. С ростом звёздного ранга увеличиваются радиус рёва и множитель мгновенного отражения."
	],
	"네쿠링이 플레이어 진영에 백골호신진을 펼칩니다. 성급이 오를수록 호신진 폭이 넓어지며, 2성부터 20%/40% 확률로 호신진을 1개 더 설치합니다.": [
		"Nekuring creates a Bone Guardian Formation on the player's side. Its width grows with star rank. At 2 stars, there is a 20% chance to place 1 extra formation; at 3 stars, the chance is 40%.",
		"奈库铃在玩家场地布下白骨护身阵。星级越高，护身阵越宽。2星时有20%的概率额外布下1个护身阵，3星时概率提升至40%。",
		"ネクリンがプレイヤー陣地に白骨護身陣を展開します。星ランクが高いほど陣の幅が広がります。2つ星では20%、3つ星では40%の確率で陣を1つ追加します。",
		"Nekuring crea una Formación guardiana ósea en el campo del jugador. Su anchura aumenta con el rango de estrellas. Con 2 estrellas tiene un 20% de probabilidad de crear 1 formación adicional; con 3 estrellas, un 40%.",
		"Nekuring cria uma Formação guardiã óssea no campo do jogador. Sua largura aumenta com o nível de estrelas. Com 2 estrelas, há 20% de chance de criar 1 formação extra; com 3 estrelas, a chance é de 40%.",
		"Некурин создаёт Костяной защитный строй на стороне игрока. Его ширина растёт со звёздным рангом. На 2 звёздах с вероятностью 20% появляется 1 дополнительный строй; на 3 звёздах шанс равен 40%."
	],
	"네쿠링이 플레이어 진영에 백골궁수진을 펼칩니다. 성급이 오를수록 화살 발사 간격이 짧아지며, 2성부터 황금 궁수가 나타나 3발을 동시에 쏠 수 있습니다. 3성은 30% 확률로 궁수 2마리를 소환합니다.": [
		"Nekuring summons a Bone Archer Formation on the player's side. Higher star ranks shorten the interval between shots. From 2 stars, a golden archer can appear and fire 3 arrows at once. At 3 stars, there is a 30% chance to summon 2 archers.",
		"奈库铃在玩家场地布下白骨弓阵。星级越高，射箭间隔越短。2星起可能出现黄金弓手，同时射出3支箭。3星时有30%的概率召唤2名弓手。",
		"ネクリンがプレイヤー陣地に白骨弓兵陣を展開します。星ランクが高いほど矢の発射間隔が短くなります。2つ星からは黄金の弓兵が現れ、3本の矢を同時に放つことがあります。3つ星では30%の確率で弓兵を2体召喚します。",
		"Nekuring invoca una Formación de arqueros óseos en el campo del jugador. Un mayor rango de estrellas acorta el intervalo entre disparos. Desde 2 estrellas puede aparecer un arquero dorado que dispara 3 flechas a la vez. Con 3 estrellas hay un 30% de probabilidad de invocar 2 arqueros.",
		"Nekuring invoca uma Formação de arqueiros ósseos no campo do jogador. Mais estrelas reduzem o intervalo entre disparos. A partir de 2 estrelas, pode surgir um arqueiro dourado que dispara 3 flechas de uma vez. Com 3 estrelas, há 30% de chance de invocar 2 arqueiros.",
		"Некурин призывает Строй костяных лучников на стороне игрока. Чем выше звёздный ранг, тем короче пауза между выстрелами. С 2 звёзд может появиться золотой лучник, стреляющий 3 стрелами сразу. На 3 звёздах с вероятностью 30% призываются 2 лучника."
	],
	"방망깨비가 시전 순간의 상대 위치로 돌진해 그 자리에 뿔을 박는 단일 박치기입니다. 보스가 착지 전 그 자리를 벗어나면 빈 벽을 들이받고, 충격 폭발 반경 안에 남아 있으면 기절시킵니다. 성급이 오를수록 착지 충격 폭발과 스턴 적용 반경이 함께 넓어지고(약 80→160px), 적중한 상대의 기절 시간이 2.0초→3.5초로 늘어납니다. 단, 박치기 직후 방망깨비 자신도 잠시 행동불능에 빠지는데, 이 자기 기절은 성급이 오를수록 5.0초→2.0초로 짧아집니다.": [
		"Bangmangkkaebi makes a single horn-first charge at the opponent's position when the skill is cast. If the boss moves away before impact, the charge hits an empty wall; a boss still within the blast radius is stunned. Higher star ranks expand both the impact blast and stun radius from about 80 to 160 px, and increase the target's stun from 2.0 to 3.5 seconds. Bangmangkkaebi is also briefly stunned after the headbutt, but this self-stun decreases from 5.0 to 2.0 seconds as star rank rises.",
		"棒槌鬼向施放瞬间对手所在的位置发动一次角撞。若首领在落地前离开该处，就会撞上空墙；仍在冲击爆炸范围内的首领则会被眩晕。随星级提升，落地爆炸和眩晕范围同步扩大（约80→160像素），命中后的眩晕时间从2.0秒增至3.5秒。角撞后棒槌鬼自身也会短暂眩晕，但该时间会随星级提升从5.0秒缩短至2.0秒。",
		"バンマンケビが発動時の相手の位置へ突進し、角を突き立てる一撃です。着地前にボスがその場を離れると壁に空振りし、衝撃の爆発範囲に残っていれば気絶させます。星ランクが上がると爆発と気絶の範囲がともに広がり（約80→160px）、相手の気絶時間は2.0秒から3.5秒に延びます。ただし頭突き直後は自身も気絶します。自身の気絶時間は星ランクに応じて5.0秒から2.0秒へ短くなります。",
		"Bangmangkkaebi embiste una sola vez con el cuerno hacia la posición del rival al activar la habilidad. Si el jefe se aparta antes del impacto, choca contra una pared vacía; si sigue dentro del radio de la explosión, queda aturdido. Al subir el rango de estrellas, los radios de explosión y aturdimiento crecen de unos 80 a 160 px, y el aturdimiento del rival pasa de 2,0 a 3,5 segundos. Tras el cabezazo, Bangmangkkaebi también queda aturdido, pero este efecto se reduce de 5,0 a 2,0 segundos con el rango.",
		"Bangmangkkaebi faz uma única investida com o chifre na posição do adversário no momento da ativação. Se o chefe sair antes do impacto, ele bate numa parede vazia; se permanecer no raio da explosão, fica atordoado. Com mais estrelas, os raios da explosão e do atordoamento aumentam de cerca de 80 para 160 px, e o atordoamento do alvo passa de 2,0 para 3,5 segundos. Após a cabeçada, Bangmangkkaebi também fica atordoado, mas esse efeito diminui de 5,0 para 2,0 segundos conforme ganha estrelas.",
		"Панманккэби делает один рывок рогом в точку, где противник находился при активации. Если босс уходит до приземления, удар приходится в пустую стену; босс в радиусе взрыва получает оглушение. С ростом звёздного ранга радиусы взрыва и оглушения увеличиваются примерно с 80 до 160 пикселей, а оглушение цели — с 2,0 до 3,5 секунды. После удара Панманккэби сам ненадолго оглушается, но с ростом ранга это оглушение сокращается с 5,0 до 2,0 секунды."
	],
	"세라비가 신비로운 보라색 빛가루 마법을 보스에게 쏘아 올립니다. 명중하면 보스 몸집이 작아지고 이동 속도가 느려져 공을 막기 어려워집니다. 성급이 높을수록 투사체가 더 빠르고 유도가 강해지며, 보스를 더 작게·더 오래(약 2.4~4초)·더 느리게 만듭니다.": [
		"Serabi fires a spell of mysterious purple light dust at the boss. On hit, it shrinks and slows the boss, making the ball harder to defend. Higher star ranks make the projectile faster with stronger homing, and shrink and slow the boss more for longer, about 2.4–4 seconds.",
		"瑟拉碧向首领发射神秘的紫色光粉魔法。命中后，首领体型缩小、移动减慢，更难挡住球。星级越高，弹体越快、追踪越强，缩小和减速效果也越强，持续时间更长（约2.4~4秒）。",
		"セラビが神秘的な紫の光の粉をボスへ放ちます。命中するとボスが小さくなり、移動速度も下がるため、球を防ぎにくくなります。星ランクが高いほど弾速と誘導が強まり、縮小と減速の効果も強く、長く続きます（約2.4～4秒）。",
		"Serabi lanza polvo mágico de luz violeta contra el jefe. Al acertar, lo encoge y ralentiza, dificultándole defender la pelota. Un mayor rango de estrellas acelera el proyectil y mejora su seguimiento, además de encoger y ralentizar más al jefe durante más tiempo: unos 2,4–4 segundos.",
		"Serabi dispara um feitiço de pó de luz violeta contra o chefe. Ao acertar, reduz o tamanho e a velocidade do chefe, dificultando a defesa da bola. Mais estrelas aumentam a velocidade e a perseguição do projétil, além de encolher e desacelerar mais o chefe por mais tempo: cerca de 2,4–4 segundos.",
		"Сераби выпускает в босса таинственную фиолетовую светящуюся пыль. При попадании босс уменьшается и замедляется, поэтому ему труднее отбивать мяч. С ростом звёздного ранга снаряд летит быстрее и лучше наводится, а уменьшение и замедление усиливаются и действуют дольше — около 2,4–4 секунд."
	],
	"세라비가 시공의 힘으로 중력을 왜곡해 공을 보스 진영 쪽으로 끌어올립니다. 성급이 높을수록 중력이 강해지고 지속 시간도 길어집니다.": [
		"Serabi bends gravity with the power of space and time, pulling the ball upward toward the boss's field. Higher star ranks strengthen the pull and extend its duration.",
		"瑟拉碧以时空之力扭曲重力，将球向上拉向首领场地。星级越高，引力越强，持续时间越长。",
		"セラビが時空の力で重力をゆがめ、球をボス陣地の方へ引き上げます。星ランクが高いほど重力が強まり、持続時間も延びます。",
		"Serabi distorsiona la gravedad con el poder del espacio y el tiempo y atrae la pelota hacia arriba, al campo del jefe. Un mayor rango de estrellas refuerza la atracción y prolonga su duración.",
		"Serabi distorce a gravidade com o poder do espaço e do tempo, puxando a bola para cima, em direção ao campo do chefe. Mais estrelas aumentam a força da atração e sua duração.",
		"Сераби искажает гравитацию силой пространства и времени, притягивая мяч вверх, к полю босса. Чем выше звёздный ранг, тем сильнее и дольше действует притяжение."
	],
	"오로샤가 가까운 벽을 굴러 올라가 보스를 별자리 고리로 휘감아 1.5~3.5초 동안 이동 속도를 60% 늦춥니다. 둔화가 끝나면 반대편 벽으로 굴러 내려옵니다.": [
		"Orosha rolls up the nearest wall and coils around the boss in a starry ring, reducing its movement speed by 60% for 1.5–3.5 seconds. When the slow ends, Orosha rolls down the opposite wall.",
		"奥罗莎沿最近的墙壁滚上去，以星环缠绕首领，使其移动速度降低60%，持续1.5~3.5秒。减速结束后，从对面的墙壁滚下来。",
		"オロシャが近くの壁を転がって上り、星座の輪でボスを包んで移動速度を60%下げます。効果は1.5～3.5秒続き、終了後は反対側の壁を転がって下ります。",
		"Orosha sube rodando por la pared más cercana y rodea al jefe con un anillo estelar, reduciendo su velocidad de movimiento un 60% durante 1,5–3,5 segundos. Cuando termina la ralentización, baja rodando por la pared opuesta.",
		"Orosha sobe rolando pela parede mais próxima e envolve o chefe num anel estelar, reduzindo sua velocidade de movimento em 60% por 1,5–3,5 segundos. Ao terminar a lentidão, desce rolando pela parede oposta.",
		"Ороша закатывается по ближайшей стене и обвивает босса звёздным кольцом, снижая скорость его передвижения на 60% на 1,5–3,5 секунды. Когда замедление заканчивается, Ороша скатывается по противоположной стене."
	],
	"모락모랑이 맵 중앙에 유령 분신 2개를 소환하여 공을 삼킨 뒤 상대 방향으로 다시 쏘아냅니다.": [
		"Morakmorang summons 2 ghost doubles at the center of the field. They swallow the ball and fire it back toward the opponent.",
		"莫拉莫朗在场地中央召唤2个幽灵分身，吞下球后再向对手方向射出。",
		"モラクモランがフィールド中央に幽霊の分身を2体召喚します。分身は球を飲み込み、相手の方へ撃ち返します。",
		"Morakmorang invoca 2 dobles fantasmales en el centro del campo. Tragan la pelota y la disparan hacia el rival.",
		"Morakmorang invoca 2 duplos fantasmagóricos no centro do campo. Eles engolem a bola e a disparam de volta na direção do adversário.",
		"Моракморан призывает 2 призрачных двойников в центре поля. Они проглатывают мяч и выстреливают им в сторону противника."
	],
	"모락모랑의 혼령분신술로 분신을 소환합니다. 2성부터 2마리, 3성부터 3마리가 나타나고 성급이 오를수록 지속시간도 늘어납니다. 분신은 플레이어 진영을 자유롭게 떠다니며 공을 몸으로 튕겨냅니다.": [
		"Morakmorang summons doubles with Spirit Doppelganger Art: 2 doubles from 2 stars and 3 from 3 stars. Higher star ranks also extend their duration. The doubles float freely across the player's side and bounce the ball away with their bodies.",
		"莫拉莫朗施展魂灵分身术召唤分身。2星起召唤2个，3星起召唤3个；星级越高，持续时间也越长。分身在玩家场地自由漂浮，用身体弹开球。",
		"モラクモランが魂霊分身術で分身を召喚します。2つ星からは2体、3つ星からは3体現れ、星ランクが上がると持続時間も延びます。分身はプレイヤー陣地を自由に漂い、体で球を弾き返します。",
		"Morakmorang invoca dobles con Arte del doble espiritual: 2 desde 2 estrellas y 3 desde 3 estrellas. Un mayor rango también prolonga su duración. Los dobles flotan libremente por el campo del jugador y desvían la pelota con el cuerpo.",
		"Morakmorang invoca duplos com Arte do duplo espiritual: 2 a partir de 2 estrelas e 3 a partir de 3 estrelas. Mais estrelas também aumentam sua duração. Os duplos flutuam livremente pelo campo do jogador e rebatem a bola com o corpo.",
		"Моракморан призывает двойников с помощью Искусства духовного двойника: 2 двойника с 2 звёзд и 3 с 3 звёзд. С ростом ранга они остаются дольше. Двойники свободно парят на стороне игрока и отбивают мяч телом."
	],
	"라호세트가 보스 주위에 황사진옥을 세웁니다. 생성 시간은 1성 1.5초에서 3성 0.7초로 짧아지고, 생성 중 보스가 진옥 밖으로 빠져나가면 MISS가 되어 진옥이 모래바람에 쓸려 사라집니다. 붙잡히면 감금 시간이 1성 2.3초에서 3성 4초까지 늘어나며 보스의 좌우 이동 범위가 진옥 안으로 제한됩니다. 2성은 30%로 1회, 3성은 50%로 최대 2회 다시 소환합니다.": [
		"Rahoset raises a Yellow-Sand Prison around the boss. Formation time falls from 1.5 seconds at 1 star to 0.7 seconds at 3 stars. If the boss escapes during formation, the skill misses and the prison blows away in a sandstorm. A trapped boss can move sideways only within the prison. Confinement lasts 2.3 seconds at 1 star and 4 seconds at 3 stars. At 2 stars, there is a 30% chance to summon it again once; at 3 stars, a 50% chance for up to 2 repeat summons.",
		"拉霍塞特在首领周围升起黄沙禁狱。成形时间从1星的1.5秒缩短至3星的0.7秒。若首领在成形期间逃出禁狱，则未命中，禁狱会被沙暴吹散。被困后，首领只能在禁狱内左右移动；囚禁时间从1星的2.3秒延长至3星的4秒。2星时有30%的概率再次召唤1次，3星时有50%的概率再次召唤，最多2次。",
		"ラホセットがボスの周囲に黄砂禁獄を築きます。形成時間は1つ星の1.5秒から3つ星の0.7秒へ短縮します。形成中にボスが外へ逃げると失敗し、牢は砂嵐に流されて消えます。捕らえたボスは牢内でしか左右に動けません。拘束時間は1つ星の2.3秒から3つ星の4秒へ延びます。2つ星では30%の確率で1回、3つ星では50%の確率で最大2回、追加で召喚します。",
		"Rahoset levanta una Prisión de arena amarilla alrededor del jefe. Su formación se acorta de 1,5 segundos con 1 estrella a 0,7 con 3. Si el jefe escapa mientras se forma, falla y una tormenta de arena disipa la prisión. Si queda atrapado, solo puede moverse lateralmente dentro de ella. El encierro dura de 2,3 segundos con 1 estrella a 4 con 3. Con 2 estrellas hay un 30% de probabilidad de invocarla 1 vez más; con 3, un 50% de repetirla hasta 2 veces.",
		"Rahoset ergue uma Prisão de areia amarela ao redor do chefe. A formação diminui de 1,5 segundo com 1 estrela para 0,7 com 3. Se o chefe escapar durante a formação, a habilidade erra e a prisão se desfaz numa tempestade de areia. Se for preso, só pode se mover lateralmente dentro dela. A prisão dura de 2,3 segundos com 1 estrela a 4 com 3. Com 2 estrelas, há 30% de chance de invocá-la mais 1 vez; com 3, há 50% de chance de até 2 novas invocações.",
		"Рахосет возводит вокруг босса Темницу жёлтых песков. Время создания сокращается с 1,5 секунды на 1 звезде до 0,7 на 3. Если босс успевает сбежать, умение промахивается, а темницу сметает песчаная буря. Пойманный босс может двигаться влево и вправо только внутри темницы. Заточение длится от 2,3 секунды на 1 звезде до 4 секунд на 3. На 2 звёздах с вероятностью 30% темница призывается ещё 1 раз; на 3 звёздах с вероятностью 50% возможны до 2 повторных призывов."
	],
	"파루키라스가 용의 화염을 뿜어 공을 타격하고 가속시킵니다. 사라진 불꽃은 짧은 화염 지대를 남겨 보스를 둔화시키고 바깥으로 밀어냅니다.": [
		"Parukiras breathes dragonfire that strikes and accelerates the ball. Fading flames leave a brief burning area that slows the boss and pushes it outward.",
		"帕鲁奇拉斯喷出龙焰，击中球并使其加速。消散的火焰会短暂留下燃烧区域，使首领减速并将其向外推开。",
		"パルキラスが龍の炎を吐き、球を打って加速させます。消えた炎は短時間の火炎地帯を残し、ボスを減速させて外側へ押し出します。",
		"Parukiras exhala fuego de dragón que golpea y acelera la pelota. Al apagarse, las llamas dejan brevemente una zona ardiente que ralentiza al jefe y lo empuja hacia fuera.",
		"Parukiras exala fogo de dragão que atinge e acelera a bola. Ao desaparecer, as chamas deixam por pouco tempo uma área em chamas que desacelera o chefe e o empurra para fora.",
		"Парукирас выдыхает драконье пламя, которое бьёт по мячу и ускоряет его. Затухающие языки пламени ненадолго оставляют горящую зону, замедляющую босса и выталкивающую его наружу."
	],
	"파루키라스가 거대한 날갯짓으로 2.5초 동안 좌우 횡풍과 완만한 상승풍을 일으킵니다. 공은 회오리에 감긴 듯 빙글빙글 휩쓸리며 보스 쪽으로 떠밀려 가고, 날아가는 용 그림자가 닿으면 보스 방향으로 되받아칩니다.": [
		"Parukiras beats its mighty wings, creating side-to-side crosswinds and a gentle updraft for 2.5 seconds. The ball swirls as if caught in a vortex and drifts toward the boss. Contact with the flying dragon's shadow returns the ball toward the boss.",
		"帕鲁奇拉斯振动巨翼，制造左右横风和柔和的上升气流，持续2.5秒。球如卷入旋风般旋转，并被推向首领；碰到飞龙的影子时，会被击回首领方向。",
		"パルキラスが大きく羽ばたき、2.5秒間、左右の横風と緩やかな上昇気流を起こします。球は渦に巻かれたように回りながらボス側へ流され、飛ぶ龍の影に触れるとボスへ打ち返されます。",
		"Parukiras bate sus enormes alas y crea vientos laterales y una suave corriente ascendente durante 2,5 segundos. La pelota gira como atrapada en un remolino y se desplaza hacia el jefe. Si toca la sombra del dragón en vuelo, sale devuelta hacia el jefe.",
		"Parukiras bate suas enormes asas e cria ventos laterais e uma suave corrente ascendente por 2,5 segundos. A bola gira como se estivesse num redemoinho e é levada em direção ao chefe. Ao tocar a sombra do dragão em voo, é rebatida na direção do chefe.",
		"Парукирас взмахивает огромными крыльями, создавая боковые порывы и мягкий восходящий поток на 2,5 секунды. Мяч кружится словно в вихре и уносится к боссу. Коснувшись тени летящего дракона, мяч отбивается в сторону босса."
	],
	"볼탄이 시한폭탄을 공에 부착합니다. 폭탄은 공과 양쪽 진영 사이를 오가다가 폭발하며, 플레이어 쪽에서는 약한 스턴과 넉백, 상대 쪽에서는 강한 스턴과 넉백을 일으킵니다. 성급이 오를수록 상대 폭발의 스턴과 넉백이 강해지고, 자폭 시 받는 피해는 줄며, 쿨타임도 짧아집니다. 2성부터는 자폭 직전 일정 확률로 폭탄이 상대에게 날아가 대신 폭발하며, 성급이 오를수록 이 확률이 높아집니다.": [
		"Voltan attaches a time bomb to the ball. The bomb travels between the ball and both sides before exploding: a weak stun and knockback on the player's side, or strong stun and knockback on the opponent's side. Higher star ranks strengthen the enemy-side blast, reduce the harm from a self-explosion, and shorten the cooldown. From 2 stars, just before a self-explosion, the bomb has a chance to fly to the opponent and explode there instead. This chance increases with star rank.",
		"沃尔坦将定时炸弹装在球上。炸弹在球与双方场地之间转移，最终爆炸：在玩家一侧造成较弱的眩晕和击退，在对方一侧则更强。星级越高，对方爆炸的眩晕和击退越强，自爆影响越小，冷却也越短。2星起，自爆前有一定概率将炸弹抛向对手，改在对方处爆炸；星级越高，该概率越大。",
		"ボルタンが球に時限爆弾を取り付けます。爆弾は球と両陣営の間を移りながら、最後に爆発します。プレイヤー側では弱い気絶とノックバック、相手側では強い効果が発生します。星ランクが上がるほど相手側の効果が強まり、自爆の影響とクールタイムは減ります。2つ星からは自爆直前に一定確率で爆弾が相手へ飛び、そちらで爆発します。この確率は星ランクとともに上がります。",
		"Voltan fija una bomba de tiempo a la pelota. La bomba pasa entre la pelota y ambos campos hasta explotar: causa un aturdimiento y empuje leves en el lado del jugador, o fuertes en el lado rival. Un mayor rango de estrellas potencia la explosión enemiga, reduce el perjuicio de la explosión propia y acorta la recarga. Desde 2 estrellas, justo antes de explotar en el lado propio, puede volar hacia el rival y estallar allí. Esta probabilidad aumenta con el rango.",
		"Voltan prende uma bomba-relógio à bola. A bomba passa entre a bola e os dois campos até explodir: causa atordoamento e repulsão leves no lado do jogador, ou fortes no lado adversário. Mais estrelas fortalecem a explosão inimiga, reduzem o impacto da explosão no próprio lado e encurtam a recarga. A partir de 2 estrelas, pouco antes de explodir no próprio lado, a bomba pode voar até o adversário e explodir lá. Essa chance aumenta com o nível de estrelas.",
		"Волтан крепит к мячу бомбу с таймером. Она перемещается между мячом и обеими сторонами, а затем взрывается: на стороне игрока оглушение и отталкивание слабые, на стороне противника — сильные. С ростом звёздного ранга вражеский взрыв усиливается, вред от взрыва на своей стороне уменьшается, а перезарядка сокращается. С 2 звёзд перед взрывом на своей стороне бомба может перелететь к противнику и взорваться там. Этот шанс растёт с рангом."
	],
	"볼탄이 개틀링 탱크로 변신해 1초 동안 전개한 뒤 3초 동안 상대를 향해 난사합니다. 맞은 대상은 호란의 연발 화기와 같은 짧은 스턴과 넉백을 받습니다.": [
		"Voltan transforms into a Gatling tank, deploys for 1 second, then fires at the opponent for 3 seconds. Hits apply the same brief stun and knockback as Horan's automatic firearm.",
		"沃尔坦变成加特林坦克，展开1秒后向对手扫射3秒。命中的目标受到与虎兰连发火器相同的短暂眩晕和击退。",
		"ボルタンがガトリング戦車に変身し、1秒かけて展開した後、3秒間相手へ乱射します。命中した相手は、ホランの連射火器と同じ短い気絶とノックバックを受けます。",
		"Voltan se transforma en un tanque Gatling, se despliega durante 1 segundo y dispara al rival durante 3 segundos. Los impactos causan el mismo aturdimiento breve y empuje que el arma automática de Horan.",
		"Voltan se transforma num tanque Gatling, leva 1 segundo para se preparar e dispara contra o adversário por 3 segundos. Os impactos causam o mesmo atordoamento breve e a mesma repulsão da arma automática de Horan.",
		"Волтан превращается в танк с пулемётом Гатлинга, разворачивается за 1 секунду и обстреливает противника 3 секунды. Попадания дают такое же короткое оглушение и отталкивание, как автоматическое оружие Хоран."
	],
	"공을 직접 받아치면 기력 +40 / 목린변신과 백린의안장을 액티브 스킬로 얻습니다. 패시브 효과는 획득 시 공용 풀에서 결정됩니다.": [
		"Direct ball returns grant +40 energy. Gains Mokrin Transformation and Baekrin's Saddle as active skills. Its passive is assigned from the shared pool when acquired.",
		"直接回击球时气力+40。获得木麟变身和白麟之鞍作为主动技能。被动效果在获得时从通用技能池中决定。",
		"直接球を打ち返すと気力+40。木麟変身と白麟の鞍をアクティブスキルとして獲得します。パッシブ効果は入手時に共通プールから決まります。",
		"Cada devolución directa concede +40 de energía. Obtiene Transformación de Mokrin y Silla de Baekrin como habilidades activas. La pasiva se asigna del repertorio común al conseguirlo.",
		"Rebater a bola diretamente concede +40 de energia. Recebe Transformação de Mokrin e Sela de Baekrin como habilidades ativas. A passiva é definida a partir do conjunto comum ao obtê-lo.",
		"Прямое отражение мяча даёт +40 энергии. Получает активные умения «Превращение Мокрина» и «Седло Пэкрина». Пассивное умение выбирается из общего набора при получении духа."
	],
	"공을 직접 받아치면 기력 +40 / 획득 시 홍사조종술 또는 목우저주진 중 하나를 액티브 스킬로 얻습니다. 패시브 효과는 획득 시 공용 풀에서 결정됩니다.": [
		"Direct ball returns grant +40 energy. On acquisition, gains either Crimson-Thread Puppetry or Wooden-Effigy Curse Ward as its active skill. Its passive is assigned from the shared pool at the same time.",
		"直接回击球时气力+40。获得时从红丝操偶术和木偶诅咒阵中取得一个主动技能。被动效果同时从通用技能池中决定。",
		"直接球を打ち返すと気力+40。入手時に紅糸操偶術か木偶呪詛陣のどちらかをアクティブスキルとして獲得します。パッシブ効果も入手時に共通プールから決まります。",
		"Cada devolución directa concede +40 de energía. Al conseguirlo, recibe Marioneta de hilo carmesí o Sello maldito del muñeco de madera como activa. La pasiva se asigna entonces del repertorio común.",
		"Rebater a bola diretamente concede +40 de energia. Ao obtê-lo, recebe Marionete de fio carmesim ou Selo amaldiçoado do boneco de madeira como ativa. A passiva é definida nessa ocasião a partir do conjunto comum.",
		"Прямое отражение мяча даёт +40 энергии. При получении духа открывается одно из активных умений: «Кукловодство алой нитью» или «Проклятая формация деревянных кукол». Тогда же пассивное умение выбирается из общего набора."
	],
	"공을 직접 받아치면 기력 +40 / 뇌령주는 25초마다 일직선으로 발사되어 상대 진영에서 폭발하고 닿은 보스를 0.8~1.6초(성급별) 감전시킵니다. 패시브 효과는 획득 시 공용 풀에서 결정됩니다.": [
		"Direct ball returns grant +40 energy. Every 25 seconds, Thunder-Spirit Orb fires in a straight line and explodes on the opponent's side, shocking the boss on contact for 0.8–1.6 seconds depending on star rank. Its passive is assigned from the shared pool when acquired.",
		"直接回击球时气力+40。雷灵珠每25秒沿直线发射，在对方场地爆炸，使接触的首领感电0.8~1.6秒（依星级而定）。被动效果在获得时从通用技能池中决定。",
		"直接球を打ち返すと気力+40。雷霊珠を25秒ごとに直線状に放ち、相手陣地で爆発させます。触れたボスは星ランクに応じて0.8～1.6秒感電します。パッシブ効果は入手時に共通プールから決まります。",
		"Cada devolución directa concede +40 de energía. Cada 25 segundos, Orbe del espíritu del trueno sale en línea recta y explota en el campo rival. Electrocuta al jefe al tocarlo durante 0,8–1,6 segundos, según el rango de estrellas. La pasiva se asigna del repertorio común al conseguirlo.",
		"Rebater a bola diretamente concede +40 de energia. A cada 25 segundos, Orbe do espírito do trovão segue em linha reta e explode no campo adversário. Ao tocar o chefe, causa choque por 0,8–1,6 segundo, conforme as estrelas. A passiva é definida a partir do conjunto comum ao obtê-lo.",
		"Прямое отражение мяча даёт +40 энергии. Каждые 25 секунд Сфера духа грома летит по прямой и взрывается на стороне противника. При касании босс получает электрошок на 0,8–1,6 секунды в зависимости от звёздного ранга. Пассивное умение выбирается из общего набора при получении духа."
	],
	"전장 전체를 자유비행합니다. 가끔 화면 밖으로 사라졌다가 다시 들어오며, 공과 겹치면 날개로 받아칩니다. 월각돌진: 30초마다 상대에게 돌진해 넉백시키며, 성급이 오를수록 넉백 거리(+10~40%)와 연속 돌진 횟수(2성 2회·3성 3회)가 늘어납니다. 2성부터 일정 확률로 기를 모은 월각강타(강한 넉백+기절)가 발동합니다.": [
		"Flies freely across the battlefield, sometimes leaving the screen and returning. Returns the ball with its wings on contact. Moonhorn Charge: charges and knocks back the opponent every 30 seconds. Higher star ranks increase knockback distance (+10–40%) and consecutive charges (2 at 2 stars, 3 at 3 stars). From 2 stars, it can charge up a Moonhorn Smash with strong knockback and a stun.",
		"在整个战场自由飞行，偶尔飞出屏幕再返回，与球接触时用翅膀回击。月角突进：每30秒冲向对手并将其击退。星级提升会增加击退距离（+10~40%）和连续冲锋次数（2星2次、3星3次）。2星起有一定概率蓄力施展月角重击，造成强力击退和眩晕。",
		"戦場全体を自由に飛び、時々画面外へ出ては戻ります。球に触れると翼で打ち返します。月角突進：30秒ごとに相手へ突進し、吹き飛ばします。星ランクに応じてノックバック距離（+10～40%）と連続突進数（2つ星で2回・3つ星で3回）が増えます。2つ星からは一定確率で力をため、強いノックバックと気絶を与える月角強打を放ちます。",
		"Vuela libremente por todo el campo; a veces sale de la pantalla y regresa. Devuelve la pelota con las alas al tocarla. Carga del cuerno lunar: embiste y empuja al rival cada 30 segundos. Las estrellas aumentan la distancia de empuje (+10–40%) y las cargas seguidas (2 con 2 estrellas; 3 con 3). Desde 2 estrellas puede preparar un Golpe del cuerno lunar con gran empuje y aturdimiento.",
		"Voa livremente por todo o campo; às vezes sai da tela e volta. Rebate a bola com as asas ao tocá-la. Investida do chifre lunar: avança e empurra o adversário a cada 30 segundos. Mais estrelas aumentam a distância de repulsão (+10–40%) e as investidas seguidas (2 com 2 estrelas; 3 com 3). A partir de 2 estrelas, pode preparar um Golpe do chifre lunar com forte repulsão e atordoamento.",
		"Свободно летает по всему полю, иногда покидая экран и возвращаясь. При касании отбивает мяч крыльями. Рывок лунного рога: каждые 30 секунд бросается на противника и отталкивает его. С ростом ранга растут дальность отталкивания (+10–40%) и число рывков подряд (2 на 2 звёздах, 3 на 3). С 2 звёзд может накопить силу для Удара лунного рога с мощным отталкиванием и оглушением."
	],
	"수호령이 공을 직접 튕기면 기력 +40 / 창해수창 또는 수옥결계 중 획득 시 선택된 액티브를 자동 사용합니다. 패시브 효과는 획득 시 공용 풀에서 결정됩니다.": [
		"Direct ball returns by the guardian spirit grant +40 energy. Automatically uses the active selected on acquisition: Ocean-Tide Spear or Water-Prison Ward. Its passive is assigned from the shared pool when acquired.",
		"守护灵直接弹回球时气力+40。自动使用获得时选定的主动技能：沧海水枪或水狱结界。被动效果在获得时从通用技能池中决定。",
		"守護霊が直接球を弾くと気力+40。入手時に選ばれた蒼海水槍か水獄結界を自動で使います。パッシブ効果は入手時に共通プールから決まります。",
		"Cuando el espíritu guardián devuelve la pelota directamente, obtiene +40 de energía. Usa automáticamente la activa elegida al conseguirlo: Lanza de marea oceánica o Sello de prisión acuática. La pasiva se asigna entonces del repertorio común.",
		"Quando o espírito guardião rebate a bola diretamente, recebe +40 de energia. Usa automaticamente a ativa escolhida ao obtê-lo: Lança da maré oceânica ou Selo da prisão aquática. A passiva é definida nessa ocasião a partir do conjunto comum.",
		"Когда дух-хранитель напрямую отбивает мяч, он получает +40 энергии. Автоматически использует активное умение, выбранное при получении: «Копьё океанского прилива» или «Печать водяной темницы». Пассивное умение тогда же выбирается из общего набора."
	],
	"공을 직접 받아치면 기력 +40 / 백유영약은 50/44.28/37초마다 우유병(크기 증가)을 제조하고 2성부터는 30% 확률로 유락(크기 증가+기력 회복)이 대신 나옵니다. 백유연포는 30/25.6/20초마다 보스를 향해 우유 투사체를 발사하며, 2성부터는 30% 확률로 메가 우유 난사가 나갑니다.": [
		"Direct ball returns grant +40 energy. White-Milk Elixir makes a size-increasing milk bottle every 50/44.28/37 seconds. From 2 stars, it has a 30% chance to make milk curd instead, increasing size and restoring energy. White-Milk Volley fires milk projectiles at the boss every 30/25.6/20 seconds. From 2 stars, it has a 30% chance to unleash a Mega Milk Barrage.",
		"直接回击球时气力+40。白乳灵药每50/44.28/37秒制作一瓶增大体型的牛奶；2星起有30%的概率改为乳酪，增大体型并恢复气力。白乳连炮每30/25.6/20秒向首领发射牛奶弹；2星起有30%的概率发动超级牛奶扫射。",
		"直接球を打ち返すと気力+40。白乳霊薬は50/44.28/37秒ごとに体を大きくする牛乳を作ります。2つ星からは30%の確率で乳酪に変わり、体の拡大に加えて気力も回復します。白乳連砲は30/25.6/20秒ごとにボスへ牛乳弾を放ち、2つ星からは30%の確率でメガミルク乱射が発動します。",
		"Cada devolución directa concede +40 de energía. Elixir de leche blanca produce una botella que aumenta el tamaño cada 50/44,28/37 segundos. Desde 2 estrellas, un 30% de las veces produce cuajada que también restaura energía. Salva de leche blanca dispara al jefe cada 30/25,6/20 segundos. Desde 2 estrellas tiene un 30% de probabilidad de lanzar una Megarráfaga de leche.",
		"Rebater a bola diretamente concede +40 de energia. Elixir de leite branco produz uma garrafa que aumenta o tamanho a cada 50/44,28/37 segundos. A partir de 2 estrelas, há 30% de chance de produzir coalhada, que também restaura energia. Rajada de leite branco dispara contra o chefe a cada 30/25,6/20 segundos. A partir de 2 estrelas, tem 30% de chance de lançar uma Rajada gigante de leite.",
		"Прямое отражение мяча даёт +40 энергии. Эликсир белого молока создаёт увеличивающее тело молоко каждые 50/44,28/37 секунд. С 2 звёзд с вероятностью 30% вместо него появляется творог, который также восстанавливает энергию. Залп белого молока обстреливает босса каждые 30/25,6/20 секунд. С 2 звёзд с вероятностью 30% срабатывает Мегаобстрел молоком."
	],
	"공을 직접 받아치면 기력 +40 / 획득 시 파초미끄럼 또는 산왕호령 중 하나를 액티브 스킬로 얻습니다. 패시브 효과는 획득 시 공용 풀에서 결정됩니다.": [
		"Direct ball returns grant +40 energy. On acquisition, gains either Plantain Slip or Mountain King's Roar as its active skill. Its passive is assigned from the shared pool at the same time.",
		"直接回击球时气力+40。获得时从芭蕉滑步和山王号令中取得一个主动技能。被动效果同时从通用技能池中决定。",
		"直接球を打ち返すと気力+40。入手時に芭蕉滑りか山王号令のどちらかをアクティブスキルとして獲得します。パッシブ効果も入手時に共通プールから決まります。",
		"Cada devolución directa concede +40 de energía. Al conseguirlo, recibe Resbalón de plátano o Rugido del rey de la montaña como activa. La pasiva se asigna entonces del repertorio común.",
		"Rebater a bola diretamente concede +40 de energia. Ao obtê-lo, recebe Escorregão de banana-da-terra ou Rugido do rei da montanha como ativa. A passiva é definida nessa ocasião a partir do conjunto comum.",
		"Прямое отражение мяча даёт +40 энергии. При получении духа открывается одно из активных умений: «Скольжение на банановой кожуре» или «Рёв горного царя». Тогда же пассивное умение выбирается из общего набора."
	],
	"공을 직접 받아치면 기력 +40 / 획득 시 백골궁수진 또는 백골호신진 중 하나를 액티브 스킬로 얻습니다. 패시브 효과는 획득 시 공용 풀에서 결정됩니다.": [
		"Direct ball returns grant +40 energy. On acquisition, gains either Bone Archer Formation or Bone Guardian Formation as its active skill. Its passive is assigned from the shared pool at the same time.",
		"直接回击球时气力+40。获得时从白骨弓阵和白骨护身阵中取得一个主动技能。被动效果同时从通用技能池中决定。",
		"直接球を打ち返すと気力+40。入手時に白骨弓兵陣か白骨護身陣のどちらかをアクティブスキルとして獲得します。パッシブ効果も入手時に共通プールから決まります。",
		"Cada devolución directa concede +40 de energía. Al conseguirlo, recibe Formación de arqueros óseos o Formación guardiana ósea como activa. La pasiva se asigna entonces del repertorio común.",
		"Rebater a bola diretamente concede +40 de energia. Ao obtê-lo, recebe Formação de arqueiros ósseos ou Formação guardiã óssea como ativa. A passiva é definida nessa ocasião a partir do conjunto comum.",
		"Прямое отражение мяча даёт +40 энергии. При получении духа открывается одно из активных умений: «Строй костяных лучников» или «Костяной защитный строй». Тогда же пассивное умение выбирается из общего набора."
	],
	"공을 직접 받아치면 기력 +40 / 귀각충: 30초마다 시전 순간의 상대 위치로 돌진해 뿔을 박는 단일 박치기입니다. 보스가 그 자리에 남아 있으면 기절하고, 벗어나면 빈 벽 충돌만 발생합니다. 성급이 오를수록 도달·명중 범위와 상대 기절(2.0~3.5초)이 커지고 자기 기절(5.0~2.0초)은 짧아집니다. 패시브 효과는 획득 시 공용 풀에서 결정됩니다.": [
		"Direct ball returns grant +40 energy. Demon-Horn Charge: every 30 seconds, makes one horn-first charge at the opponent's position at cast time. A boss that stays there is stunned; if it moves away, the charge hits an empty wall. Higher star ranks increase reach, hit area, and enemy stun (2.0–3.5 seconds), while reducing self-stun (5.0–2.0 seconds). Its passive is assigned from the shared pool when acquired.",
		"直接回击球时气力+40。鬼角冲：每30秒向施放瞬间对手所在的位置发动一次角撞。首领留在原地则被眩晕，离开则只会撞上空墙。星级越高，到达及命中范围越大，敌方眩晕延长（2.0~3.5秒），自身眩晕缩短（5.0~2.0秒）。被动效果在获得时从通用技能池中决定。",
		"直接球を打ち返すと気力+40。鬼角衝：30秒ごとに発動時の相手の位置へ突進し、角を突き立てます。ボスが残っていれば気絶させ、離れていれば壁への空振りになります。星ランクに応じて到達・命中範囲と相手の気絶時間（2.0～3.5秒）が増え、自身の気絶時間（5.0～2.0秒）は短くなります。パッシブ効果は入手時に共通プールから決まります。",
		"Cada devolución directa concede +40 de energía. Carga del cuerno demoníaco: cada 30 segundos embiste una vez la posición del rival al activarse. Si el jefe sigue allí, queda aturdido; si se aparta, golpea una pared vacía. Las estrellas aumentan el alcance, el área de impacto y el aturdimiento enemigo (2,0–3,5 segundos), y reducen el propio (5,0–2,0 segundos). La pasiva se asigna del repertorio común al conseguirlo.",
		"Rebater a bola diretamente concede +40 de energia. Investida do chifre demoníaco: a cada 30 segundos, avança uma vez contra a posição do adversário na ativação. Se o chefe ficar, será atordoado; se sair, a investida atinge uma parede vazia. Mais estrelas aumentam o alcance, a área de impacto e o atordoamento inimigo (2,0–3,5 segundos), reduzindo o próprio (5,0–2,0 segundos). A passiva é definida a partir do conjunto comum ao obtê-lo.",
		"Прямое отражение мяча даёт +40 энергии. Рывок демонического рога: каждые 30 секунд выполняет один рывок в позицию противника на момент активации. Оставшийся там босс оглушается; если он уходит, удар приходится в пустую стену. Ранг увеличивает досягаемость, область попадания и оглушение врага (2,0–3,5 секунды), сокращая собственное оглушение (5,0–2,0 секунды). Пассивное умение выбирается из общего набора при получении духа."
	],
	"공을 직접 받아치면 기력 +40 / 지맥역류 또는 축신주 중 획득 시 선택된 액티브를 자동 사용합니다(성급↑ = 효과↑·지속↑). 패시브 효과는 획득 시 공용 풀에서 결정됩니다.": [
		"Direct ball returns grant +40 energy. Automatically uses the active selected on acquisition: Geomantic Reversal or Shrinking Curse. Higher star ranks increase its effect and duration. Its passive is assigned from the shared pool when acquired.",
		"直接回击球时气力+40。自动使用获得时选定的主动技能：地脉逆流或缩身咒。星级越高，效果越强、持续越久。被动效果在获得时从通用技能池中决定。",
		"直接球を打ち返すと気力+40。入手時に選ばれた地脈逆流か縮身呪を自動で使います。星ランクが高いほど効果が強まり、長く続きます。パッシブ効果は入手時に共通プールから決まります。",
		"Cada devolución directa concede +40 de energía. Usa automáticamente la activa elegida al conseguirlo: Inversión geomántica o Maldición reductora. Las estrellas aumentan su efecto y duración. La pasiva se asigna del repertorio común al conseguirlo.",
		"Rebater a bola diretamente concede +40 de energia. Usa automaticamente a ativa escolhida ao obtê-lo: Reversão geomântica ou Maldição redutora. Mais estrelas aumentam o efeito e a duração. A passiva é definida a partir do conjunto comum ao obtê-lo.",
		"Прямое отражение мяча даёт +40 энергии. Автоматически использует выбранное при получении активное умение: «Обратный ток земных жил» или «Проклятие уменьшения». Ранг усиливает эффект и продлевает его действие. Пассивное умение выбирается из общего набора при получении духа."
	],
	"오로샤는 가까운 벽을 타고 올라가 보스를 별자리 고리뱀으로 휘감는 별똬리를 자동 발동합니다. 보스 위치는 고정하지 않고 이동 속도만 잠시 늦춥니다.": [
		"Orosha automatically uses Star Coil, climbing the nearest wall and wrapping around the boss as a starry serpent ring. It briefly slows the boss's movement without holding it in place.",
		"奥罗莎自动施展星环缠绕，爬上最近的墙壁，以星座环蛇缠住首领。不会固定首领的位置，只会暂时降低其移动速度。",
		"オロシャが近くの壁を上り、星座の環蛇でボスを包むスターコイルを自動発動します。ボスをその場に固定せず、移動速度だけを短時間下げます。",
		"Orosha usa Espiral estelar automáticamente: sube por la pared más cercana y rodea al jefe como una serpiente estelar. Solo reduce su velocidad de movimiento brevemente; no lo inmoviliza.",
		"Orosha usa Espiral Estelar automaticamente: sobe pela parede mais próxima e envolve o chefe como uma serpente estelar. Apenas reduz sua velocidade de movimento por pouco tempo, sem prendê-lo no lugar.",
		"Ороша автоматически применяет Звёздную спираль: взбирается по ближайшей стене и обвивает босса кольцом звёздной змеи. На короткое время снижает скорость босса, но не удерживает его на месте."
	],
	"공을 직접 받아치면 기력 +40 / 획득 시 혼령분신술 또는 쌍혼소환 중 하나를 액티브 스킬로 얻습니다. 패시브 효과는 획득 시 공용 풀에서 결정됩니다.": [
		"Direct ball returns grant +40 energy. On acquisition, gains either Spirit Doppelganger Art or Twin-Spirit Summon as its active skill. Its passive is assigned from the shared pool at the same time.",
		"直接回击球时气力+40。获得时从魂灵分身术和双魂召唤中取得一个主动技能。被动效果同时从通用技能池中决定。",
		"直接球を打ち返すと気力+40。入手時に魂霊分身術か双魂召喚のどちらかをアクティブスキルとして獲得します。パッシブ効果も入手時に共通プールから決まります。",
		"Cada devolución directa concede +40 de energía. Al conseguirlo, recibe Arte del doble espiritual o Invocación de espíritus gemelos como activa. La pasiva se asigna entonces del repertorio común.",
		"Rebater a bola diretamente concede +40 de energia. Ao obtê-lo, recebe Arte do duplo espiritual ou Invocação dos espíritos gêmeos como ativa. A passiva é definida nessa ocasião a partir do conjunto comum.",
		"Прямое отражение мяча даёт +40 энергии. При получении духа открывается одно из активных умений: «Искусство духовного двойника» или «Призыв парных духов». Тогда же пассивное умение выбирается из общего набора."
	],
	"공을 직접 받아치면 기력 +40 / 황사진옥: 30초마다 보스 주위에 진옥을 세웁니다. 생성(1성 1.5초~3성 0.7초) 중 보스가 빠져나가면 MISS, 붙잡히면 감금(1성 2.3초~3성 4초) 동안 좌우 이동이 진옥 안으로 제한됩니다. 2성은 30%로 1회, 3성은 50%로 최대 2회 다시 소환합니다. 패시브 효과는 획득 시 공용 풀에서 결정됩니다.": [
		"Direct ball returns grant +40 energy. Yellow-Sand Prison: every 30 seconds, raises a prison around the boss. If the boss escapes during formation (1.5 seconds at 1 star, 0.7 at 3), it misses. A trapped boss can move sideways only inside the prison for 2.3 seconds at 1 star to 4 seconds at 3. At 2 stars, there is a 30% chance for 1 repeat summon; at 3 stars, a 50% chance for up to 2. Its passive is assigned from the shared pool when acquired.",
		"直接回击球时气力+40。黄沙禁狱：每30秒在首领周围升起禁狱。若首领在成形期间（1星1.5秒、3星0.7秒）逃出，则未命中。被困后，只能在禁狱内左右移动，持续1星2.3秒至3星4秒。2星时有30%的概率再次召唤1次，3星时有50%的概率再次召唤，最多2次。被动效果在获得时从通用技能池中决定。",
		"直接球を打ち返すと気力+40。黄砂禁獄：30秒ごとにボスの周囲に牢を築きます。形成中（1つ星で1.5秒、3つ星で0.7秒）に逃げられると失敗します。捕らえると、1つ星で2.3秒、3つ星で4秒の間、牢内でしか左右に動けなくします。2つ星では30%の確率で1回、3つ星では50%の確率で最大2回追加召喚します。パッシブ効果は入手時に共通プールから決まります。",
		"Cada devolución directa concede +40 de energía. Prisión de arena amarilla: cada 30 segundos rodea al jefe. Falla si escapa durante la formación (1,5 segundos con 1 estrella; 0,7 con 3). Si queda atrapado, solo puede moverse lateralmente dentro durante 2,3 segundos con 1 estrella y 4 con 3. Con 2 estrellas hay un 30% de probabilidad de repetirla 1 vez; con 3, un 50% de hasta 2 repeticiones. La pasiva se asigna del repertorio común al conseguirlo.",
		"Rebater a bola diretamente concede +40 de energia. Prisão de areia amarela: cerca o chefe a cada 30 segundos. Erra se ele fugir durante a formação (1,5 segundo com 1 estrela; 0,7 com 3). Se for preso, só se move lateralmente dentro dela por 2,3 segundos com 1 estrela ou 4 com 3. Com 2 estrelas, há 30% de chance de repetir 1 vez; com 3, há 50% de chance de até 2 repetições. A passiva é definida a partir do conjunto comum ao obtê-lo.",
		"Прямое отражение мяча даёт +40 энергии. Темница жёлтых песков: каждые 30 секунд окружает босса. Если он сбегает при создании (1,5 секунды на 1 звезде, 0,7 на 3), умение промахивается. Пойманный босс движется влево и вправо только внутри: 2,3 секунды на 1 звезде, 4 на 3. На 2 звёздах с вероятностью 30% возможен 1 повторный призыв; на 3 — с вероятностью 50% до 2 повторов. Пассивное умение выбирается из общего набора при получении духа."
	],
	"공을 직접 받아치면 기력 +40 / 획득 시 용염토식 또는 비룡풍진 중 하나를 액티브 스킬로 얻습니다. 패시브 효과는 획득 시 공용 풀에서 결정됩니다.": [
		"Direct ball returns grant +40 energy. On acquisition, gains either Dragonflame Breath or Soaring Dragon Gale as its active skill. Its passive is assigned from the shared pool at the same time.",
		"直接回击球时气力+40。获得时从龙炎吐息和飞龙风阵中取得一个主动技能。被动效果同时从通用技能池中决定。",
		"直接球を打ち返すと気力+40。入手時に龍炎吐息か飛龍風陣のどちらかをアクティブスキルとして獲得します。パッシブ効果も入手時に共通プールから決まります。",
		"Cada devolución directa concede +40 de energía. Al conseguirlo, recibe Aliento de fuego dracónico o Formación de viento del dragón como activa. La pasiva se asigna entonces del repertorio común.",
		"Rebater a bola diretamente concede +40 de energia. Ao obtê-lo, recebe Sopro de fogo dracônico ou Formação do vento do dragão como ativa. A passiva é definida nessa ocasião a partir do conjunto comum.",
		"Прямое отражение мяча даёт +40 энергии. При получении духа открывается одно из активных умений: «Дыхание драконьего пламени» или «Ветряной строй летящего дракона». Тогда же пассивное умение выбирается из общего набора."
	],
	"공을 직접 받아치면 기력 +40 / 벽력화탄은 60~42초마다 공에 시한폭탄을 붙여 상대 쪽 폭발 시 강한 스턴+넉백, 플레이어 쪽 폭발 시 약한 스턴+넉백을 일으킵니다. 성급에 따라 상대 폭발은 강해지고 자폭 피해는 줄며, 2성부터는 자폭 직전 일정 확률로 폭탄이 상대에게 날아가 대신 폭발하고 성급이 오를수록 그 확률이 높아집니다.": [
		"Direct ball returns grant +40 energy. Thunderclap Bomb attaches a time bomb to the ball every 60–42 seconds. Enemy-side explosions cause strong stun and knockback; player-side explosions cause weaker effects. Higher star ranks strengthen enemy-side blasts and reduce self-explosion harm. From 2 stars, just before a self-explosion, the bomb can fly to the opponent and explode there instead. This chance increases with star rank.",
		"直接回击球时气力+40。霹雳火弹每60~42秒在球上装上定时炸弹：在对方一侧爆炸会造成强力眩晕和击退，在玩家一侧则较弱。星级提升会增强对方爆炸并减轻自爆影响。2星起，自爆前有一定概率将炸弹抛向对手，改在对方处爆炸；星级越高，该概率越大。",
		"直接球を打ち返すと気力+40。霹靂火弾は60～42秒ごとに球へ時限爆弾を取り付けます。相手側で爆発すると強い気絶とノックバック、プレイヤー側では弱い効果が発生します。星ランクに応じて相手側の爆発が強まり、自爆の影響は減ります。2つ星からは自爆直前に一定確率で爆弾が相手へ飛び、そちらで爆発します。この確率は星ランクとともに上がります。",
		"Cada devolución directa concede +40 de energía. Bomba de trueno fija una bomba a la pelota cada 60–42 segundos. Al explotar en el lado rival, causa gran aturdimiento y empuje; en el propio, efectos leves. Las estrellas potencian la explosión enemiga y reducen el perjuicio de la propia. Desde 2 estrellas, antes de explotar en el lado propio, la bomba puede volar hacia el rival y estallar allí. La probabilidad aumenta con el rango.",
		"Rebater a bola diretamente concede +40 de energia. Bomba do trovão prende uma bomba à bola a cada 60–42 segundos. No lado adversário, a explosão causa forte atordoamento e repulsão; no próprio lado, os efeitos são leves. Mais estrelas fortalecem a explosão inimiga e reduzem o impacto da própria. A partir de 2 estrelas, antes de explodir no próprio lado, a bomba pode voar até o adversário e explodir lá. Essa chance aumenta com as estrelas.",
		"Прямое отражение мяча даёт +40 энергии. Громовая бомба крепит к мячу заряд каждые 60–42 секунды. На стороне противника взрыв сильно оглушает и отталкивает, на стороне игрока — слабо. Ранг усиливает вражеский взрыв и ослабляет вред от своего. С 2 звёзд перед взрывом на своей стороне бомба может перелететь к противнику и взорваться там. Этот шанс растёт со звёздным рангом."
	],
	"잔광영액": ["Afterglow Essence", "余光灵液", "残光の霊液", "Esencia del resplandor", "Essência do resplendor", "Эссенция послесвечения"],
	"장생호흡": ["Breath of Longevity", "长生吐纳", "長寿の呼吸", "Aliento de longevidad", "Sopro da longevidade", "Дыхание долголетия"],
	"기맥공명": ["Energy Resonance", "气脉共鸣", "気脈共鳴", "Resonancia de energía", "Ressonância de energia", "Резонанс энергии"],
	"축지호위": ["Blink Guard", "缩地护卫", "縮地の護り", "Guardia instantánea", "Guarda instantânea", "Мгновенная защита"],
	"무혼추적": ["Muhon Tracking", "武魂追踪", "武魂追跡", "Rastreo de muhon", "Rastreamento de muhon", "Поиск мухона"],
	"순풍보법": ["Tailwind Steps", "顺风步法", "追い風の歩法", "Pasos del viento favorable", "Passos do vento favorável", "Шаги попутного ветра"],
	"수호령이 공을 받아칠 때 빛나는 공명 유체를 흘립니다. 플레이어가 가까이 가면 유체를 흡수해 기력을 빠르게 얻고, 시간이 지나면 바닥으로 스며들어 사라집니다.": [
		"When the guardian spirit returns the ball, it leaves behind glowing resonance fluid. Move close to absorb it and rapidly gain energy. Uncollected fluid seeps into the ground and disappears after a while.",
		"守护灵回击球时会留下发光的共鸣灵液。玩家靠近即可吸收灵液，快速获得气力。未被吸收的灵液过一段时间后会渗入地面消失。",
		"守護霊が球を打ち返すと、光る共鳴の霊液を残します。近づくと霊液を吸収し、素早く気力を得られます。吸収されなかった霊液は、しばらくすると地面に染み込んで消えます。",
		"Cuando el espíritu guardián devuelve la pelota, deja un fluido resonante y luminoso. Acércate para absorberlo y recuperar energía rápidamente. Si no lo recoges, al cabo de un tiempo se filtra en el suelo y desaparece.",
		"Quando o espírito guardião rebate a bola, deixa um fluido ressonante e luminoso. Aproxime-se para absorvê-lo e ganhar energia rapidamente. O fluido não coletado se infiltra no chão e desaparece após algum tempo.",
		"Отбивая мяч, дух-хранитель оставляет светящуюся резонансную жидкость. Подойдите ближе, чтобы поглотить её и быстро получить энергию. Если её не собрать, через некоторое время она впитается в землю и исчезнет."
	],
	"수호령 소환 중 생명력 소모 속도가 느려집니다.": [
		"The guardian spirit's vitality drains more slowly while it is summoned.",
		"守护灵召唤期间，生命力消耗速度降低。",
		"召喚中の守護霊の生命力が減る速度を遅くします。",
		"La vitalidad del espíritu guardián se consume más despacio mientras está invocado.",
		"A vitalidade do espírito guardião diminui mais devagar enquanto ele está invocado.",
		"Живучесть призванного духа-хранителя расходуется медленнее."
	],
	"플레이어가 공을 받아칠 때 수호령 기력 획득량이 증가합니다.": [
		"Increases the guardian spirit energy gained when the player returns the ball.",
		"玩家回击球时，守护灵获得的气力增加。",
		"プレイヤーが球を打ち返したときに、守護霊が得る気力が増えます。",
		"Aumenta la energía que obtiene el espíritu guardián cuando el jugador devuelve la pelota.",
		"Aumenta a energia que o espírito guardião recebe quando o jogador rebate a bola.",
		"Дух-хранитель получает больше энергии, когда игрок отбивает мяч."
	],
	"플레이어가 받기 어려운 공이 내려오고 수호령도 멀리 떨어져 있을 때, 일정 확률로 수호령이 잠깐 사라졌다가 공 앞에 재등장해 막아냅니다.": [
		"When a descending ball is hard for the player to reach and the guardian spirit is also far away, the spirit has a chance to vanish briefly and reappear in front of the ball to block it.",
		"当下落的球让玩家难以接住，且守护灵也离得较远时，守护灵有一定概率短暂消失，再出现在球前将其挡下。",
		"プレイヤーが受けにくい球が落ちてきて、守護霊も遠くにいると、一定確率で守護霊が一瞬姿を消し、球の前に現れて防ぎます。",
		"Si una pelota descendente es difícil de alcanzar para el jugador y el espíritu guardián también está lejos, este tiene una probabilidad de desaparecer un instante y reaparecer ante la pelota para bloquearla.",
		"Se uma bola estiver descendo fora do alcance do jogador e o espírito guardião também estiver longe, ele terá uma chance de desaparecer por um instante e reaparecer diante da bola para bloqueá-la.",
		"Если падающий мяч трудно достать и дух-хранитель тоже далеко, дух с некоторой вероятностью ненадолго исчезает и появляется перед мячом, чтобы его отбить."
	],
	"무혼이 나타날 때 일정 확률로 수호령이 그 기운을 추적해 달려가고, 거둔 뒤 잠깐 머뭇거리다가 플레이어에게 가져다주면 보상을 획득합니다.": [
		"When Muhon appears, the guardian spirit has a chance to track it down and collect it. After a brief pause, it brings the Muhon to the player, granting the reward on delivery.",
		"武魂出现时，守护灵有一定概率追踪其气息并前往收集。收集后会稍作停留，再将武魂带给玩家；送达时才会获得奖励。",
		"武魂が現れると、一定確率で守護霊がその気配を追って回収に向かいます。回収後は少し立ち止まり、プレイヤーのもとへ届けると報酬を獲得できます。",
		"Cuando aparece muhon, el espíritu guardián tiene una probabilidad de rastrearlo y recogerlo. Tras una breve pausa, se lo lleva al jugador, que recibe la recompensa cuando se lo entrega.",
		"Quando muhon aparece, o espírito guardião tem uma chance de rastreá-lo e coletá-lo. Após uma breve pausa, ele leva o muhon ao jogador, que recebe a recompensa no momento da entrega.",
		"При появлении мухона дух-хранитель с некоторой вероятностью отправляется по его следу и собирает его. После короткой паузы дух приносит мухон игроку. Награда начисляется при доставке."
	],
	"수호령이 순풍의 기운을 발산해 플레이어의 이동 속도가 증가합니다.": [
		"The guardian spirit creates a favorable wind that increases the player's movement speed.",
		"守护灵释放顺风之力，提高玩家的移动速度。",
		"守護霊が追い風の力を放ち、プレイヤーの移動速度を上げます。",
		"El espíritu guardián emana un viento favorable que aumenta la velocidad de movimiento del jugador.",
		"O espírito guardião emana um vento favorável que aumenta a velocidade de movimento do jogador.",
		"Дух-хранитель создаёт попутный ветер, повышающий скорость передвижения игрока."
	],
}


static func translate_text(source: String, locale: String) -> String:
	var index := int(LOCALE_INDEX.get(locale, -1))
	var translations: Array = TEXT_BY_SOURCE.get(source, [])
	return str(translations[index]) if index >= 0 and index < translations.size() else ""

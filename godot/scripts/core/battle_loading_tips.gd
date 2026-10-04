extends RefCounted

# Loading-screen gameplay tips.
#
# These replace the old mechanical boot-status line on the loading screen
# ("핵심 전투 리소스 불러오는 중", "스테이지 런타임 준비 중", "나노 조각을
# 동기화하는 중" 등) with rotating, genuinely useful play tips.
#
# Every tip is grounded in real runtime behavior:
#   - move / dash / active-item / character-info controls come from the live
#     tutorial hints (junior_mika_tutorial_hint.gd, active_item_use_tutorial_hint.gd,
#     character_info_tutorial_hint.gd, TEXT["tutorial.*"] in language_settings_data.gd)
#   - paddle-position bounce angle + edge speed boost: paddle_bounce_controller.gd
#     (hit_pos * MAX_BOUNCE_ANGLE 60), paddle_bounce_speed_multiplier_resolver.gd
#   - rally acceleration + rally gold: rally speed-cap progression,
#     runtime_perk_gold_awards.gd (rally speed bonus, ENRAGED_BOSS_MULTIPLIER);
#     the tower spends gold ("금화") at the shop and the Guardian Spring
#   - win / loss: every Tower Ascent battle is an ember battle
#     (match_score_state.gd configure_ember_goal via
#     tower_ascent_flow_economy_progress.gd). Scoring puts out one boss ember,
#     conceding puts out one run ember (tower_ascent_tuning.gd
#     ember_range_for_node / floor_ember_amount). Tips 13 / 17 carry that
#     copy by default. The online route (main menu → online lobby) still plays
#     classic WIN_GOAL 7 / deuce (online_match_simulation.gd syncs
#     deuce_goal / win_goal), so CLASSIC_RULE_TIPS swaps those two slots when
#     the loading owner resolves `ember_mode` false
#     (battle_loading_rule_mode_resolver.gd). The chance-gem continue is
#     legacy-only (no ember, no online) and is not described anywhere.
#   - starpoint -> tower Muhon currency (runtime_perk_starpoint_collection_flow.gd
#     _collect_tower_muhon), spent on the post-battle reward board
#     (pick / upgrade Mugong) and at the Training Hall (physique_training_catalog.gd)
#   - weather (advanced tier only — junior league gets no weather):
#     stages/common/weather_event_state.gd
#   - items: passive / mythic item drops are off under PerkConversionFlags
#     (enabled at boot); mythic rewards are Peerless Martial Arts ("절세무공",
#     stage_clear_reward_resolver.gd + tower_ascent_chest_contract.gd). Active
#     slots grow through bag expansion / storage training / fusion byproduct
#     (runtime_perk_effective_stat_query_surface.gd get_active_item_slot_capacity)
#   - lingpet egg (2-4 random hatch hits: lingpet_egg_field_state.gd
#     HATCH_REQUIRED_HITS_POOL) / duration / guardian toggle / body-guard:
#     the lingpet module cluster
#
# Localization contract (see feedback_godot_localization_copy_sync): every
# language array MUST stay index-aligned and the SAME length as TIPS_KO. The
# sealing smoke (battle_loading_tips_smoke.gd) fails if any language drifts or
# leaves an entry blank, so a missing translation cannot ship silently.

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const LanguageSettingsData := preload("res://scripts/core/language_settings_data.gd")
const PlayerCharacterRuntime := preload("res://scripts/characters/player_character_runtime.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkProgression := preload("res://scripts/characters/runtime_perk_progression.gd")

static var _character_runtime: Object = null
static var _catalog_mugong_max_level_cache := 0

const MUGONG_MAX_LEVEL_TOKEN := "{mugong_max_level}"

# Seconds each tip stays on screen before rotating to the next one.
# 3.6s was too short to read the longer Korean tips (~70 chars, two
# sentences); 8.0s gives the median tip a comfortable read (user feedback
# 2026-09-14). Short loads simply show fewer tips.
const TIP_ROTATE_SECONDS := 8.0

# Difficulty tiers. The junior league ("수련" — first-time players) shows only
# the must-know basics; every other league (champion "격전", limit "극한",
# mythic "초월") rotates the deeper-system tips.
const TIER_BASIC := "basic"
const TIER_ADVANCED := "advanced"

# Index partition over the TIPS_* arrays below. The sealing smoke asserts the
# two lists exactly cover 0..count-1 with no overlap, so adding a tip without
# assigning its tier fails loudly.
const GUARDIAN_BASIC_TIP_INDEX := 12
const GUARDIAN_DURATION_TIP_INDEX := 24
const GUARDIAN_ADVANCED_TIP_INDEX := 25
const BASIC_TIP_INDICES: Array[int] = [0, 1, 2, 4, 6, 9, 10, 11, GUARDIAN_BASIC_TIP_INDEX, 14, 15, 20]
const ADVANCED_TIP_INDICES: Array[int] = [3, 5, 7, 8, 13, 16, 17, 18, 19, 21, 22, 23, GUARDIAN_DURATION_TIP_INDEX, GUARDIAN_ADVANCED_TIP_INDEX]

# Reuse the live tutorial copy instead of maintaining a second input-label
# table. Only control-bearing tips need overrides; gameplay facts continue to
# come from the language-aligned arrays below.
const CONTROL_TIP_KEY_BY_GRIP := {
	"wasd_mouse": {
		0: "tutorial.mika.move.wasd_mouse",
		2: "tutorial.mika.dash.wasd_mouse",
		4: "tutorial.skill_tooltip.notice.wasd_mouse",
	},
	"space_arrows": {
		0: "tutorial.mika.move.space_arrows",
		2: "tutorial.mika.dash.space_arrows",
		4: "tutorial.skill_tooltip.notice.space_arrows",
	},
	"gamepad": {
		0: "tutorial.mika.move.gamepad",
		2: "tutorial.mika.dash.gamepad",
		4: "tutorial.skill_tooltip.notice.gamepad",
		6: "tutorial.active_item_use.gamepad",
		9: "tutorial.character_info.gamepad",
	},
}

# Character-specific control tips — one per playable character, appended as an
# extra rotation slot for the selected character in BOTH tiers (core controls
# matter at every difficulty). Copy mirrors each character's own in-game skill
# tooltips / tutorial hints (smasher_skill_config.gd, viper_skill_config.gd,
# commando_firearm_tutorial_hint.gd, optimus_energy_state.gd,
# blacksmith_thor_shield_state.gd); skill names use the canonical per-language
# terms already shipped in language_settings_data.gd (弧线击球 / 無影脚 /
# Patada sin sombra / 闪电盾 / 稲妻の盾 ...). Keys are normalized runtime
# character types; the sealing smoke keeps all 7 languages key-aligned.
const CHARACTER_TIP_KEYS: Array[String] = ["smasher", "viper", "commando", "optimus", "blacksmith"]

const TIPS_KO: Array[String] = [
	"← / → 또는 A / D 키로 몸집을 움직여 공을 받아치세요.",
	"몸집 가운데로 받으면 공이 곧게, 가장자리로 받으면 크게 꺾이고 속도도 붙습니다.",
	"이동 중 ↓ 또는 S 키로 활주하면 순간적으로 빠르게 움직일 수 있습니다.",
	"활주 횟수는 시간이 지나면 다시 충전됩니다. 위급한 순간을 위해 아껴 두세요.",
	"화면 왼쪽 초식 구슬은 초식마다 발동법이 다릅니다. 툴팁에서 사용법을 확인하세요.",
	"초식을 펼치면 쿨타임이 돌아갑니다. 기력 구슬이 다 차면 다시 사용할 수 있어요.",
	"획득한 액티브 아이템은 숫자 키를 눌러 사용합니다.",
	"수련장에서는 무혼으로 몸을 단련합니다. 무공 슬롯을 쓰지 않고 활주, 기력, 초식 쿨타임 같은 능력을 올릴 수 있어요.",
	"절세무공은 최상급 무공입니다. 층이 높을수록, 수문장처럼 위험한 상대일수록 승리 보상으로 나올 확률이 오릅니다.",
	"TAB 키를 누르면 내 캐릭터의 초식·무공·장착 아이템을 자세히 볼 수 있습니다.",
	"랠리가 오래 이어질수록 공은 점점 빨라집니다. 긴 접전에서는 미리 자리를 잡으세요.",
	"수호령 알은 공을 맞혀 부화시킵니다. 알마다 필요한 타격 횟수(2~4회)가 다릅니다.",
	"수호령은 부화하면 자동으로 합류합니다. 소환 6초 뒤부터 Ctrl 키(패드 R3)로 수납·재소환하고, 클릭하면 반응합니다.",
	"득점하면 보스의 불씨가 하나 꺼집니다. 보스 불씨를 모두 꺼뜨리면 승리하고, 그 수만큼 무혼을 얻습니다.",
	"스테이지의 특별한 오브젝트를 공으로 맞히면 무혼이 나타납니다. 무혼은 보상판에서 무공을 고르거나 강화할 때 씁니다.",
	"가끔 라운드 시작과 함께 날씨가 변합니다. 빙판에선 몸이 미끄러지고, 화염에선 공이 점점 더 빨라집니다.",
	"랠리가 길고 공이 빠를수록 금화를 더 많이 법니다. 모은 금화는 상점 구매와 수호의 샘터에 씁니다.",
	"실점하면 내 불씨가 하나 꺼집니다. 불씨는 등반 내내 이어지고 층을 오를 때 일부 충전되지만, 모두 꺼지면 등정이 끝납니다.",
	"손이 닿지 않는 공은 수호령이 몸으로 대신 받아 주기도 합니다. 수호령 술법은 준비되면 자동으로 발동돼요.",
	"액티브 아이템은 전투 중 필드에 주기적으로 떨어집니다. 여유가 될 때 주워 두세요.",
	"액티브 아이템 슬롯은 기본 3칸입니다. 보상판의 가방확장이나 수련장의 수납술 수련으로 칸을 늘릴 수 있어요.",
	"보유 무공은 보상판에서 무혼으로 강화합니다. 직접 강화는 {mugong_max_level}성까지, 현문차력 같은 무공과 버프로 유효 경지가 더 오릅니다.",
	"격노 상태의 보스와 랠리하면 금화가 1.5배로 들어옵니다.",
	"공이 빠를수록 보스가 받아칠 때 옆으로 크게 밀려납니다. 빠른 랠리로 보스 자리를 흔들 수 있어요.",
	"수호령 생명력은 소환 중 줄고 수납 중 천천히 회복하며, 남은 생명력은 스테이지가 바뀌어도 그대로 이월됩니다.",
	"생명력이 0이면 수호령이 자동 수납됩니다. 생명력 게이지가 30% 이상 회복되면 Ctrl 키(패드 R3)로 다시 소환할 수 있습니다.",
]

const TIPS_EN: Array[String] = [
	"Move with ← / → or A / D to return the ball.",
	"Hit with your body's center for a straight return; its edge bends the shot sharply and adds speed.",
	"Press ↓ or S while moving to dash and reach the ball in an instant.",
	"Dash tokens recharge over time. Save them for critical moments.",
	"Each skill orb on the left activates differently. Open its tooltip to see how it works.",
	"Skills go on cooldown after use. When the orb's gauge fills up, it's ready again.",
	"Use active items you've picked up by pressing the number keys.",
	"At the Training Hall, spend Martial Souls to train your body. It raises stats such as glide, vigor, and skill cooldowns without using a Mugong slot.",
	"Peerless Martial Arts are the top-tier Mugong. Higher floors and riskier foes, such as gatekeepers, raise the odds of one appearing as a victory reward.",
	"Press TAB to view your character's skills, perks, and equipped items in detail.",
	"The longer a rally lasts, the faster the ball gets. Position yourself early in long exchanges.",
	"Hit a guardian spirit egg with the ball to hatch it. Each egg needs a different number of hits (2-4).",
	"Guardian spirits join automatically when hatched. After 6 seconds, use Ctrl (R3 on gamepad) to stow or resummon one; click it for a reaction.",
	"Each point you score puts out one of the boss's embers. Extinguish them all to win, and you earn that many Martial Souls.",
	"Hitting special stage objects with the ball reveals Martial Souls. Spend them on the reward board after battle to pick or upgrade Mugong.",
	"Weather sometimes changes as a round starts. Ice makes your body slide; fire makes the ball keep accelerating.",
	"Longer, faster rallies earn more gold. Spend it at the shop and the Guardian Spring.",
	"Each point you concede puts out one of your embers. They carry through the ascent and partly recharge per floor, but the ascent ends once all go out.",
	"Your guardian spirit may body-block balls you can't reach. Guardian spirit skills fire automatically when ready.",
	"Active items drop onto the field regularly during battle. Grab them when it's safe.",
	"You have 3 active item slots by default. Bag Expansion on the reward board or storage training at the Training Hall adds more.",
	"Upgrade owned Mugong with Martial Souls on the reward board. Direct upgrades stop at Lv.{mugong_max_level}; Borrowed Sage Power and other buffs raise the effective level.",
	"Rallying against an enraged boss earns 1.5x gold.",
	"The faster the ball, the further the boss recoils when returning it. Keep rallies fast to shake the boss out of position.",
	"Guardian spirit vitality drains while summoned, recovers while stowed, and its remaining vitality carries over between stages.",
	"At 0 vitality, a guardian spirit stows automatically. Once the vitality gauge recovers to 30% or more, use Ctrl (R3 on gamepad) to resummon it.",
]

const TIPS_ZH: Array[String] = [
	"用 ← / → 或 A / D 移动身体来接球。",
	"用身体中央接球会直线反弹，用边缘接球角度更大，还会加速。",
	"移动时按 ↓ 或 S 冲刺，可瞬间快速移动接球。",
	"冲刺充能会随时间恢复，请为关键时刻留着。",
	"左侧的技能珠各有不同的发动方式，打开提示框即可查看用法。",
	"使用技能后会进入冷却，技能珠的能量条充满后即可再次使用。",
	"按数字键即可使用已获得的主动道具。",
	"在修炼场可以用武魂锤炼体魄。不占用武功栏位，就能提升冲刺、能量、技能冷却等能力。",
	"绝世武功是最高级的武功。楼层越高、对手越危险（例如守门人），作为胜利奖励出现的概率就越高。",
	"按 TAB 键可详细查看角色的技能、天赋与已装备道具。",
	"对拉越久，球速越快。长时间的对攻中要提前占好位置。",
	"用球击打守护灵蛋即可孵化。每颗蛋所需的击打次数不同（2~4次）。",
	"守护灵孵化后会自动加入。召唤满 6 秒后，按 Ctrl（手柄 R3）可收纳或重新召唤，点击它还能触发反应。",
	"每得一分，首领的余烬就熄灭一枚。全部熄灭即获胜，并按余烬数量获得武魂。",
	"用球击中关卡中的特殊物件会出现武魂。武魂用于战斗后在奖励板上挑选或强化武功。",
	"回合开始时天气偶尔会变化。冰面会让身体打滑，火焰会让球不断加速。",
	"对拉越久、球速越快，赚的金币越多。金币可用于商店购买和守护之泉。",
	"每失一分，你的余烬就熄灭一枚。余烬在整个攀登中保留，登上新楼层时会部分充能，但全部熄灭后攀登就会结束。",
	"你接不到的球，守护灵有时会用身体替你挡下。守护灵技能就绪后会自动施放。",
	"战斗中主动道具会定期掉落在场上。有空时记得捡起来。",
	"主动道具栏默认有 3 格。可通过奖励板的背包扩展或修炼场的收纳术修炼增加格数。",
	"已拥有的武功可在奖励板上消耗武魂强化。直接强化通常到 Lv.{mugong_max_level}，但玄门借力等武功和增益可继续提高有效等级。",
	"与狂暴状态的首领对拉，金币收益为 1.5 倍。",
	"球越快，首领接球时被推得越远。保持高速对拉可以扰乱首领站位。",
	"守护灵的生命力在召唤时减少、收纳时缓慢恢复，切换关卡时会保留剩余生命力。",
	"生命力归零时守护灵会自动收纳。生命力槽恢复到 30% 以上后，按 Ctrl（手柄 R3）即可重新召唤。",
]

const TIPS_JA: Array[String] = [
	"← / → または A / D で体を動かしてボールを打ち返そう。",
	"体の中央で受けると真っ直ぐ、端で受けると大きく曲がりスピードも乗る。",
	"移動中に ↓ または S でダッシュすると、一瞬で素早く動ける。",
	"ダッシュトークンは時間で回復する。ここぞという場面のために温存しよう。",
	"画面左のスキル珠は発動方法がそれぞれ違う。ツールチップで使い方を確認しよう。",
	"スキルは使うとクールタイムに入る。珠のゲージが満タンになれば再び使える。",
	"手に入れたアクティブアイテムは数字キーで使用する。",
	"修練場では武魂で体を鍛えられる。武功スロットを使わずに、ダッシュ、気力、スキルのクールタイムなどの能力を上げられる。",
	"絶世武功は最上級の武功。階層が高いほど、門番のような危険な相手ほど、勝利報酬として出る確率が上がる。",
	"TAB キーで自キャラのスキル・パーク・装備アイテムを詳しく確認できる。",
	"ラリーが長引くほどボールは速くなる。長い攻防では早めに位置取りしよう。",
	"守護霊の卵はボールを当てて孵化させる。卵ごとに必要なヒット数（2～4回）が違う。",
	"守護霊は孵化すると自動で合流する。召喚から 6 秒後、Ctrl（パッドは R3）で収納・再召喚でき、クリックすると反応する。",
	"得点するとボスの燠火が1つ消える。すべて消せば勝利し、その数だけ武魂を得られる。",
	"ステージの特別なオブジェクトにボールを当てると武魂が現れる。武魂は報酬盤で武功の選択や強化に使う。",
	"ラウンド開始時にたまに天候が変わる。氷では体が滑り、炎ではボールが加速し続ける。",
	"ラリーが長く速いほど金貨を多く稼げる。集めた金貨は店での購入と守護の泉に使う。",
	"失点すると自分の燠火が1つ消える。燠火は登頂中引き継がれ、階を上がると一部回復するが、すべて消えると登頂は終わる。",
	"届かないボールは守護霊が体で受け止めてくれることも。守護霊のスキルは準備が整うと自動で発動する。",
	"アクティブアイテムは戦闘中、定期的にフィールドへ落ちてくる。余裕のあるときに拾っておこう。",
	"アクティブアイテムのスロットは基本3枠。報酬盤のバッグ拡張や修練場の収納術修練で枠を増やせる。",
	"所持武功は報酬盤で武魂で強化する。直接強化は通常 Lv.{mugong_max_level} までだが、玄門借力などの武功やバフで有効レベルは上がる。",
	"激怒状態のボスとのラリーは金貨が1.5倍になる。",
	"ボールが速いほど、ボスは打ち返す際に大きくのけぞる。速いラリーでボスの位置を揺さぶろう。",
	"守護霊の生命力は召喚中に減り、収納中に徐々に回復し、ステージが変わっても残りの生命力を引き継ぐ。",
	"生命力が 0 になると守護霊は自動収納される。生命力ゲージが 30% 以上まで回復したら Ctrl（パッドは R3）で再召喚できる。",
]

const TIPS_ES: Array[String] = [
	"Muévete con ← / → o A / D para devolver la pelota.",
	"Golpea con el centro del cuerpo para un rebote recto; con el borde el tiro se desvía mucho y gana velocidad.",
	"Pulsa ↓ o S mientras te mueves para hacer un dash y alcanzar la pelota al instante.",
	"Las cargas de dash se recargan con el tiempo. Guárdalas para momentos críticos.",
	"Cada orbe de habilidad de la izquierda se activa de forma distinta. Abre su descripción para ver cómo funciona.",
	"Las habilidades entran en enfriamiento tras usarse. Cuando el medidor del orbe se llena, vuelve a estar lista.",
	"Usa los objetos activos que recojas pulsando las teclas numéricas.",
	"En la sala de entrenamiento gastas Almas Marciales para entrenar el cuerpo. Sube el dash, el vigor o el enfriamiento de habilidades sin ocupar una ranura de arte marcial.",
	"Las artes marciales supremas son las de máximo nivel. Plantas más altas y rivales más peligrosos, como los guardianes, elevan la probabilidad de recibir una.",
	"Pulsa TAB para ver en detalle las habilidades, mejoras y objetos equipados de tu personaje.",
	"Cuanto más dura un peloteo, más rápida se vuelve la pelota. Colócate con antelación en los intercambios largos.",
	"Golpea el huevo de espíritu guardián con la pelota para incubarlo. Cada huevo necesita un número distinto de golpes (2-4).",
	"Los espíritus guardianes se unen automáticamente al incubarse. Tras 6 segundos, usa Ctrl (R3 en mando) para guardarlos o volver a invocarlos; haz clic para ver su reacción.",
	"Cada punto que anotas apaga una brasa del jefe. Apágalas todas para ganar y recibirás tantas Almas Marciales como brasas tenía.",
	"Golpear objetos especiales del escenario con la pelota revela Almas Marciales. Gástalas en el tablero de recompensas para elegir o mejorar artes marciales.",
	"A veces el clima cambia al empezar la ronda. El hielo hace resbalar tu cuerpo; el fuego acelera la pelota sin parar.",
	"Los peloteos largos y rápidos dan más oro. Gástalo en la tienda y en el Manantial guardián.",
	"Cada punto que pierdes apaga una de tus brasas. Se conservan durante el ascenso y se recargan en parte al subir de planta, pero si se apagan todas, el ascenso termina.",
	"Tu espíritu guardián puede bloquear con su cuerpo las pelotas que no alcanzas. Sus habilidades se activan solas al estar listas.",
	"Los objetos activos caen al campo con regularidad durante la batalla. Recógelos cuando sea seguro.",
	"Tienes 3 ranuras de objetos activos por defecto. La Expansión de bolsa del tablero de recompensas o el entrenamiento de almacenaje añaden más.",
	"Mejora tus artes con Almas Marciales en el tablero de recompensas. La mejora directa llega a Lv.{mugong_max_level}; Poder Prestado del Sabio y otros efectos suben el nivel efectivo.",
	"Pelotear contra un jefe enfurecido otorga 1,5 veces más oro.",
	"Cuanto más rápida la pelota, más retrocede el jefe al devolverla. Mantén el peloteo veloz para descolocarlo.",
	"La vitalidad del espíritu guardián baja mientras está invocado, se recupera guardado y la vitalidad restante se conserva al cambiar de fase.",
	"Con vitalidad 0, el espíritu guardián se guarda solo. Cuando el medidor de vitalidad recupere al menos un 30%, usa Ctrl (R3 en mando) para volver a invocarlo.",
]

const TIPS_PT_BR: Array[String] = [
	"Movimente-se com ← / → ou A / D para rebater a bola.",
	"Rebata com o centro do corpo para uma volta reta; a borda desvia bastante o tiro e ganha velocidade.",
	"Pressione ↓ ou S enquanto se move para dar um dash e alcançar a bola num instante.",
	"As cargas de dash se recarregam com o tempo. Guarde-as para momentos críticos.",
	"Cada orbe de habilidade à esquerda ativa de um jeito. Abra a dica para ver como funciona.",
	"As habilidades entram em recarga após o uso. Quando o medidor do orbe enche, ela fica pronta de novo.",
	"Use os itens ativos que você pegou pressionando as teclas numéricas.",
	"Na sala de treinamento, gaste Almas Marciais para treinar o corpo. Aumenta dash, vigor ou recarga de habilidades sem ocupar um espaço de arte marcial.",
	"As artes marciais supremas são as de nível mais alto. Andares mais altos e rivais mais perigosos, como os guardiões, aumentam a chance de uma aparecer como recompensa.",
	"Pressione TAB para ver em detalhes as habilidades, perks e itens equipados do seu personagem.",
	"Quanto mais longo o rali, mais rápida a bola fica. Posicione-se cedo nas trocas longas.",
	"Acerte o ovo de espírito guardião com a bola para chocá-lo. Cada ovo precisa de um número diferente de acertos (2-4).",
	"Espíritos guardiões entram automaticamente ao chocar. Após 6 segundos, use Ctrl (R3 no controle) para guardar ou invocar de novo; clique para ver a reação.",
	"Cada ponto que você marca apaga uma brasa do chefe. Apague todas para vencer e receba tantas Almas Marciais quanto eram as brasas.",
	"Acertar objetos especiais da fase com a bola revela Almas Marciais. Gaste-as no painel de recompensas após a batalha para escolher ou aprimorar artes marciais.",
	"Às vezes o clima muda no início da rodada. No gelo o corpo desliza; no fogo a bola acelera sem parar.",
	"Ralis longos e rápidos rendem mais ouro. Gaste-o na loja e na Fonte guardiã.",
	"Cada ponto que você perde apaga uma de suas brasas. As brasas continuam durante a subida e recarregam em parte ao subir de andar, mas se todas se apagarem, a subida termina.",
	"Seu espírito guardião pode bloquear com o corpo bolas que você não alcança. As habilidades dele disparam sozinhas quando prontas.",
	"Itens ativos caem no campo regularmente durante a batalha. Pegue-os quando der.",
	"Você tem 3 espaços de itens ativos por padrão. A Expansão da bolsa no painel de recompensas ou o treino de armazenamento na sala de treinamento adicionam mais.",
	"Aprimore suas artes marciais com Almas Marciais no painel de recompensas. A melhoria direta vai até o Lv.{mugong_max_level}; Poder Emprestado do Sábio e outros efeitos elevam o nível efetivo.",
	"Trocar bolas com um chefe enfurecido rende 1,5x de ouro.",
	"Quanto mais rápida a bola, mais o chefe recua ao devolvê-la. Mantenha o rali veloz para tirá-lo da posição.",
	"A vitalidade do espírito guardião cai quando invocado, recupera enquanto guardado e a vitalidade restante é mantida ao mudar de fase.",
	"Com vitalidade 0, o espírito guardião se guarda sozinho. Quando a barra de vitalidade recuperar pelo menos 30%, use Ctrl (R3 no controle) para invocá-lo de novo.",
]

const TIPS_RU: Array[String] = [
	"Двигайтесь клавишами ← / → или A / D, чтобы отбить мяч.",
	"Удар центром тела даёт прямой отскок; край сильно изменяет угол и добавляет скорости.",
	"Нажмите ↓ или S в движении, чтобы сделать рывок и мгновенно догнать мяч.",
	"Заряды рывка восстанавливаются со временем. Берегите их для решающих моментов.",
	"Каждая сфера навыка слева активируется по-своему. Откройте подсказку, чтобы узнать как.",
	"После использования навык уходит на перезарядку. Когда шкала сферы заполнится, он снова готов.",
	"Активные предметы, которые вы подобрали, используются цифровыми клавишами.",
	"В тренировочном зале боевые души тратятся на закалку тела. Рывок, энергия или перезарядка навыков растут, не занимая ячейку боевого искусства.",
	"Непревзойдённые боевые искусства — самые сильные. Чем выше этаж и опаснее противник, например страж этажа, тем выше шанс получить одно из них в награду за победу.",
	"Нажмите TAB, чтобы подробно просмотреть навыки, перки и экипировку вашего персонажа.",
	"Чем дольше длится розыгрыш, тем быстрее мяч. В долгих обменах занимайте позицию заранее.",
	"Попадите мячом по яйцу духа-хранителя, чтобы оно вылупилось. Каждому яйцу нужно своё число попаданий (2–4).",
	"Дух-хранитель автоматически присоединяется после вылупления. Через 6 секунд Ctrl (R3 на геймпаде) убирает или повторно призывает его, а щелчок вызывает реакцию.",
	"Каждое ваше очко гасит один огонёк босса. Погасите все — и победа ваша, а боевых душ вы получите столько же, сколько было огоньков.",
	"Попадая мячом по особым объектам сцены, вы пробуждаете боевые души. Тратьте их на доске наград после боя, чтобы выбрать или усилить боевое искусство.",
	"Иногда с началом раунда меняется погода. На льду тело скользит, а в огне мяч всё ускоряется.",
	"Чем длиннее и быстрее розыгрыш, тем больше золота. Тратьте его в лавке и у Источника хранителей.",
	"Каждое потерянное очко гасит один ваш огонёк. Огоньки сохраняются на всём подъёме и частично восстанавливаются на новом этаже, но если погаснут все, подъём окончен.",
	"Дух-хранитель может телом отбить мяч, до которого вы не дотянулись. Его навыки срабатывают автоматически, когда готовы.",
	"Активные предметы регулярно падают на поле во время боя. Подбирайте их, когда безопасно.",
	"По умолчанию у вас 3 ячейки активных предметов. Расширение сумки на доске наград или тренировка хранения в тренировочном зале добавляют ещё.",
	"Изученные искусства усиливаются боевыми душами на доске наград. Прямое усиление ограничено Lv.{mugong_max_level}; Заимствованная Сила Мудреца и эффекты поднимают уровень выше.",
	"Розыгрыши против разъярённого босса приносят в 1,5 раза больше золота.",
	"Чем быстрее мяч, тем сильнее босса отбрасывает при отбивании. Держите высокий темп, чтобы сбивать его позицию.",
	"Живучесть духа-хранителя убывает при призыве, восстанавливается в запасе, а оставшийся запас переносится между этапами.",
	"При 0 живучести дух-хранитель убирается сам. Когда шкала живучести восстановится хотя бы до 30%, нажмите Ctrl (R3 на геймпаде), чтобы призвать его снова.",
]

const CHARACTER_TIPS_KO := {
	"smasher": "한미량의 벽력타는 좌우 방향과 공격 입력을 동시에 눌러 뇌광을 두른 공을 휘어칩니다.",
	"viper": "세린은 활주 직후 선풍각을 쓰고, 이어지는 무영발로 벽을 차고 공에 돌진합니다.",
	"commando": "호란은 공격 입력으로 단총통을 쏘고, 화기 교체 입력으로 무기를 바꿉니다.",
	"optimus": "이오는 에너지가 계속 줄어 몸집이 작아집니다. 아래 방향을 길게 눌러 충전하세요.",
	"blacksmith": "벼리는 위 방향으로 벼락방패를 펼쳐 공을 막고, 방패를 편 채 방향+공격 입력으로 휘둘러 반격합니다.",
}

const CHARACTER_TIPS_EN := {
	"smasher": "Han Miryang's Thunderclap Strike curves a lightning-wrapped ball when you press a horizontal direction and attack together.",
	"viper": "Serin can use Whirlwind Kick right after a dash, then chain Shadowless Kick to kick off the wall at the ball.",
	"commando": "Horan fires the short hand cannon with the attack input and changes weapons with the firearm-swap input.",
	"optimus": "Io's energy keeps draining and its body shrinks. Hold the down direction to recharge.",
	"blacksmith": "Byeori opens the Lightning Shield with the up direction, then swings it with direction plus attack to counter.",
}

const CHARACTER_TIPS_ZH := {
	"smasher": "韩美良的霹雳击会在同时输入左右方向和攻击时，让缠绕雷光的球划出弧线。",
	"viper": "瑟琳可在冲刺后立刻施展旋风脚，再接无影脚蹬墙扑向球。",
	"commando": "虎兰用攻击输入击发短铳筒，并用火器切换输入更换武器。",
	"optimus": "伊奥的能量会不断消耗，体型也会变小。长按下方向充能。",
	"blacksmith": "璧丽用上方向展开闪电盾格挡，持盾时用方向加攻击挥盾反击。",
}

const CHARACTER_TIPS_JA := {
	"smasher": "ハン・ミリャンの霹靂打は左右方向と攻撃を同時入力し、雷光をまとったボールを曲げる。",
	"viper": "セリンはダッシュ直後に旋風脚を使い、続く無影脚で壁を蹴ってボールへ突進できる。",
	"commando": "ホランは攻撃入力で短銃筒を撃ち、火器切替入力で武器を替える。",
	"optimus": "イオのエネルギーは常に減り、体が小さくなる。下方向を長押しして充電しよう。",
	"blacksmith": "ピョリは上方向で稲妻の盾を展開し、盾を構えたまま方向＋攻撃で振って反撃する。",
}

const CHARACTER_TIPS_ES := {
	"smasher": "El Golpe Relámpago de Han Miryang curva una pelota envuelta en rayos al pulsar una dirección horizontal y atacar a la vez.",
	"viper": "Serin usa Patada torbellino justo tras el dash y encadena Patada sin sombra para lanzarse hacia la pelota.",
	"commando": "Horan dispara el cañón corto con la entrada de ataque y cambia de arma con la entrada de cambio de fuego.",
	"optimus": "La energía de Io se agota sin parar y su cuerpo se encoge. Mantén pulsada la dirección abajo para recargar.",
	"blacksmith": "Byeori despliega el Escudo Relámpago con la dirección arriba y lo blande con dirección más ataque para contraatacar.",
}

const CHARACTER_TIPS_PT_BR := {
	"smasher": "O Golpe Relâmpago de Han Miryang curva uma bola envolta em raios ao apertar uma direção horizontal e atacar juntos.",
	"viper": "Serin usa Chute Redemoinho logo após o dash e emenda Chute sem Sombra para saltar até a bola.",
	"commando": "Horan atira com o canhão curto pelo comando de ataque e troca de arma pelo comando de troca de fogo.",
	"optimus": "A energia de Io drena sem parar e o corpo encolhe. Segure a direção para baixo para recarregar.",
	"blacksmith": "Byeori abre o Escudo Relâmpago com a direção para cima e o balança com direção mais ataque para contra-atacar.",
}

const CHARACTER_TIPS_RU := {
	"smasher": "Громовой удар Хан Мирян закручивает мяч в молниях при одновременном вводе направления по горизонтали и атаки.",
	"viper": "Серин сразу после рывка применяет Вихревой удар, а затем Удар без тени и летит к мячу.",
	"commando": "Хоран стреляет из короткой пищали командой атаки и меняет оружие командой смены огнестрела.",
	"optimus": "Энергия Ио постоянно тает, и тело уменьшается. Удерживайте направление вниз для подзарядки.",
	"blacksmith": "Бёри раскрывает Щит молний направлением вверх и, держа щит, машет им направлением плюс атакой для контратаки.",
}

# Classic 7-point / deuce rule copy for the two score-rule slots. The arrays
# above carry the Tower Ascent ember copy (production default); this table is
# swapped in when the loading owner resolves `ember_mode` false (online route,
# or a legacy non-tower battle). 13 = win rule, 17 = deuce ladder / sudden
# death (match_score_state.gd resolve_deuce_goal: 6:6 -> 8, 7:7 -> 9,
# 8:8 -> 10, 9:9 -> next point wins).
const CLASSIC_RULE_TIP_INDICES: Array[int] = [13, 17]
const CLASSIC_RULE_TIPS := {
	"ko": {
		13: "경기는 7점을 먼저 내면 승리합니다. 6:6이 되면 듀스가 발동해 동점마다 목표 점수가 올라가고, 최대 10점에서 멈춥니다.",
		17: "듀스에서는 동점이 될 때마다 목표 점수가 2점 앞으로 밀립니다. 9:9가 되면 다음 한 점을 따는 쪽이 이깁니다.",
	},
	"en": {
		13: "First to 7 points wins the match. At 6:6 it's deuce: every tie raises the goal score, up to a cap of 10.",
		17: "In deuce, every tie pushes the goal two points ahead. At 9:9 the next point wins the match.",
	},
	"zh": {
		13: "先得 7 分者获胜。打成 6:6 时进入平分，每次战平目标分数都会提高，最高到 10 分。",
		17: "平分时，每次战平都会把目标分数推高 2 分。打成 9:9 后，下一分决定胜负。",
	},
	"ja": {
		13: "先に7点取った方が勝ち。6対6になるとデュースが発動し、同点になるたび目標点が上がって最大10点で止まる。",
		17: "デュース中は同点になるたびに目標点が2点先へ動く。9対9になれば次の1点で決着する。",
	},
	"es": {
		13: "Gana quien llegue primero a 7 puntos. Con 6:6 se activa el deuce: cada empate sube la puntuación objetivo hasta un máximo de 10.",
		17: "En el deuce, cada empate adelanta la puntuación objetivo dos puntos. Con 9:9, el siguiente punto decide el partido.",
	},
	"pt-BR": {
		13: "Vence quem fizer 7 pontos primeiro. Em 6:6 rola o deuce: cada empate sobe a pontuação-alvo, até o limite de 10.",
		17: "No deuce, cada empate empurra a pontuação-alvo dois pontos à frente. Em 9:9, o próximo ponto decide a partida.",
	},
	"ru": {
		13: "Побеждает тот, кто первым наберёт 7 очков. При счёте 6:6 наступает деюс: каждая ничья поднимает целевой счёт, максимум до 10.",
		17: "В деюсе каждая ничья сдвигает целевой счёт на два очка вперёд. При 9:9 следующее очко решает матч.",
	},
}

# Localized "TIP" tag prefixed to the tip text on screen.
const LABEL_BY_LANGUAGE := {
	"ko": "도움말",
	"en": "TIP",
	"zh": "提示",
	"ja": "ヒント",
	"es": "Consejo",
	"pt-BR": "Dica",
	"ru": "Совет",
}


static func get_tip_count() -> int:
	return TIPS_KO.size()


# league_mode is the normalized BattleSceneConfig league id (junior / champion / mythic).
static func tier_for_league(league_mode: String) -> String:
	return TIER_BASIC if league_mode == "junior" else TIER_ADVANCED


static func indices_for_tier(tier: String) -> Array:
	return BASIC_TIP_INDICES if tier == TIER_BASIC else ADVANCED_TIP_INDICES


static func get_tier_tip_count(tier: String) -> int:
	return indices_for_tier(tier).size()


static func get_tier_slot_for_tip_index(tier: String, tip_index: int) -> int:
	return indices_for_tier(tier).find(tip_index)


static func get_guardian_priority_tip_index(tier: String) -> int:
	return GUARDIAN_BASIC_TIP_INDEX if tier == TIER_BASIC else GUARDIAN_ADVANCED_TIP_INDEX


static func normalize_grip_style(grip_style: String) -> String:
	var normalized := grip_style.strip_edges().to_lower().replace("-", "_").replace(" ", "_")
	if normalized in ["wasd_mouse", "wasd", "keyboard_mouse"]:
		return "wasd_mouse"
	if normalized in ["space_arrows", "space_arrow", "arrows", "arrow_keys", "arrows_space"]:
		return "space_arrows"
	if normalized in ["gamepad", "xbox", "controller", "pad"]:
		return "gamepad"
	return ""


static func normalize_character_type(character_type: String) -> String:
	if character_type.strip_edges() == "":
		return ""
	# Delegate to the canonical runtime normalizer (io / kohaku / baltor
	# aliases, unknown -> smasher) so the two alias tables can never drift.
	# Its canonical commando id is "soldier"; remap to this module's key.
	if _character_runtime == null:
		_character_runtime = PlayerCharacterRuntime.new()
	var normalized: String = str(_character_runtime.normalize(character_type))
	if normalized == "soldier":
		return "commando"
	return normalized


static func character_tips_for_language(language: String) -> Dictionary:
	match language:
		"en":
			return CHARACTER_TIPS_EN
		"zh":
			return CHARACTER_TIPS_ZH
		"ja":
			return CHARACTER_TIPS_JA
		"es":
			return CHARACTER_TIPS_ES
		"pt-BR":
			return CHARACTER_TIPS_PT_BR
		"ru":
			return CHARACTER_TIPS_RU
	return CHARACTER_TIPS_KO


static func character_tip_text_for_language(character_type: String, language: String) -> String:
	var key := normalize_character_type(character_type)
	var localized: Dictionary = character_tips_for_language(language)
	var candidate := str(localized.get(key, "")).strip_edges()
	if candidate != "":
		return str(localized[key])
	# Fall back to Korean if a language entry is missing / blank.
	return str(CHARACTER_TIPS_KO.get(key, ""))


static func has_character_tip(character_type: String) -> bool:
	return CHARACTER_TIPS_KO.has(normalize_character_type(character_type))


static func tips_for_language(language: String) -> Array:
	match language:
		"en":
			return TIPS_EN
		"zh":
			return TIPS_ZH
		"ja":
			return TIPS_JA
		"es":
			return TIPS_ES
		"pt-BR":
			return TIPS_PT_BR
		"ru":
			return TIPS_RU
	return TIPS_KO


static func tip_text_for_language(
	index: int,
	language: String,
	catalog_data_override: Dictionary = {},
	grip_style: String = "",
	tip_options: Dictionary = {}
) -> String:
	# Slots 13 / 17 default to the ember rule copy in the arrays; an explicit
	# `ember_mode: false` (online route / legacy battle) swaps in the classic
	# 7-point copy. The loading owner resolves that flag up front
	# (battle_loading_rule_mode_resolver.gd); `ember_intro` is consumed by
	# loading_cameo_catalog.gd for the static first-battle line.
	var count := TIPS_KO.size()
	if count <= 0:
		return ""
	var wrapped := ((index % count) + count) % count
	var classic_override := classic_rule_tip_text_for_language(wrapped, language, tip_options)
	if classic_override != "":
		return classic_override
	var control_override := _control_tip_text_for_language(wrapped, language, grip_style)
	if control_override != "":
		return control_override
	var localized: Array = tips_for_language(language)
	if wrapped < localized.size():
		var candidate := str(localized[wrapped]).strip_edges()
		if candidate != "":
			return _format_catalog_mugong_max_level(str(localized[wrapped]), catalog_data_override)
	# Fall back to Korean if a language entry is missing / blank.
	return _format_catalog_mugong_max_level(str(TIPS_KO[wrapped]), catalog_data_override)


static func uses_classic_rule_copy(tip_options: Dictionary) -> bool:
	return tip_options.has("ember_mode") and not bool(tip_options.get("ember_mode", true))


static func classic_rule_tip_text_for_language(index: int, language: String, tip_options: Dictionary) -> String:
	if not uses_classic_rule_copy(tip_options) or not CLASSIC_RULE_TIP_INDICES.has(index):
		return ""
	var localized_value: Variant = CLASSIC_RULE_TIPS.get(language, {})
	if localized_value is Dictionary:
		var candidate := str((localized_value as Dictionary).get(index, "")).strip_edges()
		if candidate != "":
			return candidate
	# Fall back to Korean if a language entry is missing / blank.
	return str((CLASSIC_RULE_TIPS["ko"] as Dictionary).get(index, ""))


static func get_catalog_mugong_max_level(catalog_data_override: Dictionary = {}) -> int:
	if not catalog_data_override.is_empty():
		return RuntimePerkProgression.get_catalog_mugong_max_level(catalog_data_override)
	# Loading copy is requested from the draw loop. Build the O(37) catalog index
	# once, then serve an O(1) scalar. The source catalog is immutable at runtime;
	# the explicit invalidator exists for reload/test owners (GRT-020).
	if _catalog_mugong_max_level_cache <= 0:
		_catalog_mugong_max_level_cache = RuntimePerkProgression.get_catalog_mugong_max_level(
			RuntimePerkCatalog.new().get_all_perk_data()
		)
	return _catalog_mugong_max_level_cache


static func invalidate_catalog_mugong_max_level_cache() -> void:
	_catalog_mugong_max_level_cache = 0


static func _format_catalog_mugong_max_level(text: String, catalog_data_override: Dictionary = {}) -> String:
	if not text.contains(MUGONG_MAX_LEVEL_TOKEN):
		return text
	var max_level := get_catalog_mugong_max_level(catalog_data_override)
	return text.replace(MUGONG_MAX_LEVEL_TOKEN, str(max_level) if max_level > 0 else "?")


static func _control_tip_text_for_language(index: int, language: String, grip_style: String) -> String:
	var normalized_grip := normalize_grip_style(grip_style)
	var key_by_index_value: Variant = CONTROL_TIP_KEY_BY_GRIP.get(normalized_grip, {})
	if not (key_by_index_value is Dictionary):
		return ""
	var key_by_index: Dictionary = key_by_index_value
	var localization_key := str(key_by_index.get(index, ""))
	if localization_key == "":
		return ""
	var language_table_value: Variant = LanguageSettingsData.TEXT.get(language, {})
	if language_table_value is Dictionary:
		var localized := str((language_table_value as Dictionary).get(localization_key, "")).strip_edges()
		if localized != "":
			return localized
	var fallback_table_value: Variant = LanguageSettingsData.TEXT.get(LanguageSettings.DEFAULT_LANGUAGE, {})
	if fallback_table_value is Dictionary:
		return str((fallback_table_value as Dictionary).get(localization_key, "")).strip_edges()
	return ""


static func get_tip_text(index: int, grip_style: String = "") -> String:
	return tip_text_for_language(index, LanguageSettings.get_language(), {}, grip_style)


static func label_for_language(language: String) -> String:
	return str(LABEL_BY_LANGUAGE.get(language, LABEL_BY_LANGUAGE.get("ko", "도움말")))


static func get_tip_label() -> String:
	return label_for_language(LanguageSettings.get_language())


static func format_tip_for_language(index: int, language: String, grip_style: String = "") -> String:
	var text := tip_text_for_language(index, language, {}, grip_style)
	if text == "":
		return ""
	return "%s: %s" % [label_for_language(language), text]


static func format_tip(index: int, grip_style: String = "") -> String:
	return format_tip_for_language(index, LanguageSettings.get_language(), grip_style)


# Formatted tip for a rotation slot inside a tier's index list (slot wraps).
static func format_tier_tip(tier: String, slot: int, grip_style: String = "") -> String:
	var indices: Array = indices_for_tier(tier)
	var count := indices.size()
	if count <= 0:
		return ""
	var wrapped := ((slot % count) + count) % count
	return format_tip(int(indices[wrapped]), grip_style)


# Which rotation slot to show, given the slot the load started on, how long the
# loading screen has been visible, and the slot count of the active tier list.
# Pure + wrap-safe so the smoke can seal it.
static func slot_for_elapsed(start_slot: int, elapsed_seconds: float, slot_count: int) -> int:
	if slot_count <= 0:
		return 0
	var advanced := int(floor(maxf(0.0, elapsed_seconds) / TIP_ROTATE_SECONDS))
	return (((start_slot + advanced) % slot_count) + slot_count) % slot_count


# Rotation list = tier tips + one extra slot for the selected character's
# control tip (when the character has one).
static func get_rotation_tip_count(tier: String, character_type: String = "") -> int:
	return get_tier_tip_count(tier) + (1 if has_character_tip(character_type) else 0)


static func format_rotation_tip(tier: String, character_type: String, slot: int, grip_style: String = "", tip_options: Dictionary = {}) -> String:
	var tier_count := get_tier_tip_count(tier)
	var total := get_rotation_tip_count(tier, character_type)
	if total <= 0:
		return ""
	var wrapped := ((slot % total) + total) % total
	var language := LanguageSettings.get_language()
	if wrapped >= tier_count:
		return "%s: %s" % [label_for_language(language), character_tip_text_for_language(character_type, language)]
	if uses_classic_rule_copy(tip_options):
		return "%s: %s" % [label_for_language(language), tip_text_for_language(
			int(indices_for_tier(tier)[wrapped]), language, {}, grip_style, tip_options
		)]
	return format_tier_tip(tier, wrapped, grip_style)


# Convenience: formatted rotation tip for a tier + character at a point in time.
static func rotation_tip_for_elapsed(
	tier: String,
	character_type: String,
	start_slot: int,
	elapsed_seconds: float,
	grip_style: String = "",
	tip_options: Dictionary = {}
) -> String:
	return format_rotation_tip(
		tier,
		character_type,
		slot_for_elapsed(start_slot, elapsed_seconds, get_rotation_tip_count(tier, character_type)),
		grip_style,
		tip_options
	)

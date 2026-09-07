extends RefCounted

const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const KEY_HEADER_TITLE := "tower_ascent.node_modal.header.title"
const KEY_BALANCE_MUHON := "tower_ascent.node_modal.balance.muhon"
const KEY_BALANCE_GOLD := "tower_ascent.node_modal.balance.gold"
const KEY_BALANCE_RECEIPT_MUHON := "tower_ascent.node_modal.balance_receipt.muhon"
const KEY_BALANCE_RECEIPT_GOLD := "tower_ascent.node_modal.balance_receipt.gold"
const KEY_HOVER_CURRENT_RESULT := "tower_ascent.node_modal.hover.current_result"
const KEY_HOVER_TARGET_COST := "tower_ascent.node_modal.hover.target_cost"
const KEY_HOVER_REJECTION := "tower_ascent.node_modal.hover.rejection"
const KEY_STATE_LISTED := "tower_ascent.node_modal.state.listed"
const KEY_STATE_OWNED := "tower_ascent.node_modal.state.owned"
const KEY_STATE_EMPTY := "tower_ascent.node_modal.state.empty"
const KEY_END_WORK := "tower_ascent.node_modal.action.end_work"
const KEY_SHOP_EXIT := "tower_ascent.node_modal.action.shop_exit"
const KEY_SPRING_EXIT := "tower_ascent.node_modal.action.guardian_spring_exit"
const KEY_SPRING_BACK := "tower_ascent.node_modal.action.guardian_spring_back"
const KEY_STATUS_READY := "tower_ascent.node_modal.status.ready"
const KEY_STATUS_DISABLED := "tower_ascent.node_modal.status.disabled"
const KEY_COST_GOLD := "tower_ascent.node_modal.cost.gold"
const KEY_INSUFFICIENT_GOLD := "tower_ascent.node_modal.insufficient.gold"
const KEY_SHOP_PREMIUM_ITEM := "tower_ascent.node_modal.shop.item.premium"
const KEY_SHOP_CAPSULE := "tower_ascent.node_modal.shop.item.capsule"
const KEY_SHOP_CHANCE_GEM := "tower_ascent.node_modal.shop.item.chance_gem"
const KEY_SHOP_CAPSULE_DESCRIPTION := "tower_ascent.node_modal.shop.capsule.description"
const KEY_SHOP_CHANCE_GEM_DESCRIPTION := "tower_ascent.node_modal.shop.chance_gem.description"
const KEY_SHOP_ACTIVE_RANK := "tower_ascent.node_modal.shop.rank.active"
const KEY_SHOP_CAPSULE_RANK := "tower_ascent.node_modal.shop.rank.capsule"
const KEY_SHOP_RUN_SUPPLY_RANK := "tower_ascent.node_modal.shop.rank.run_supply"
const KEY_SHOP_SOLD_OUT := "tower_ascent.node_modal.shop.sold_out"
const KEY_SHOP_SLOT_FULL := "tower_ascent.node_modal.shop.slot_full"
const KEY_SHOP_GEM_FULL := "tower_ascent.node_modal.shop.gem_full"
const KEY_SHOP_PURCHASED := "tower_ascent.node_modal.shop.purchased"
const KEY_SHOP_INVENTORY_UNAVAILABLE := "tower_ascent.node_modal.shop.inventory_unavailable"
const KEY_SHOP_OWNED_SALE_HINT := "tower_ascent.node_modal.shop.owned_sale_hint"
const KEY_COST_MUHON := "tower_ascent.node_modal.cost.muhon"
const KEY_INSUFFICIENT_MUHON := "tower_ascent.node_modal.insufficient.muhon"
const KEY_TRAINING_STAT_OPTION := "tower_ascent.node_modal.training.stat_option"
const KEY_TRAINING_STATS_TITLE := "tower_ascent.node_modal.training.stats_title"
const KEY_TRAINING_MAXIMUM := "tower_ascent.node_modal.training.maximum"
const KEY_TRAINING_COMPLETED := "tower_ascent.node_modal.training.completed"
const KEY_TRAINING_TIMING_BADGE := "tower_ascent.node_modal.training.timing_badge"
const KEY_TRAINING_JUDGMENT_MAX_BADGE := "tower_ascent.node_modal.training.judgment_max_badge"
const KEY_TRAINING_STORAGE_BADGE := "tower_ascent.node_modal.training.storage_badge"
const KEY_TRAINING_STORAGE_NODE_LIMIT := (
	"tower_ascent.node_modal.training.storage_node_limit"
)
const KEY_TRAINING_BASE_RECEIPT := "tower_ascent.node_modal.training.base_receipt"
const KEY_TRAINING_TIMING_PROMPT := "tower_ascent.node_modal.training.timing_prompt"
const KEY_TRAINING_TIMING_CANCELLED := "tower_ascent.node_modal.training.timing_cancelled"
const KEY_TRAINING_TIMING_CRITICAL := "tower_ascent.node_modal.training.timing_critical"
const KEY_TRAINING_TIMING_GREAT := "tower_ascent.node_modal.training.timing_great"
const KEY_TRAINING_TIMING_BASE := "tower_ascent.node_modal.training.timing_base"
const KEY_TRAINING_TIMING_RESULT := "tower_ascent.node_modal.training.timing_result"
const KEY_SAMJAEGAEMUN_WAIVER_RECEIPT := (
	"tower_ascent.node_modal.samjaegaemun.waiver_receipt"
)
const KEY_TRAINING_LUCKY_RECEIPT := KEY_TRAINING_TIMING_CRITICAL
const KEY_TRAINING_OFFER_UNAVAILABLE := "tower_ascent.node_modal.training.offer_unavailable"
const KEY_MONK_ACQUIRE_OPTION := "tower_ascent.node_modal.fallen_monk.acquire_option"
const KEY_MONK_SWAP_OPTION := "tower_ascent.node_modal.fallen_monk.swap_option"
const KEY_MONK_REMOVE_OPTION := "tower_ascent.node_modal.fallen_monk.remove_option"
const KEY_MONK_ACQUIRE_USED := "tower_ascent.node_modal.fallen_monk.acquire_used"
const KEY_MONK_SWAP_USED := "tower_ascent.node_modal.fallen_monk.swap_used"
const KEY_MONK_REMOVE_USED := "tower_ascent.node_modal.fallen_monk.remove_used"
const KEY_MONK_ACQUIRE_COMPLETED := "tower_ascent.node_modal.fallen_monk.acquire_completed"
const KEY_MONK_SWAP_COMPLETED := "tower_ascent.node_modal.fallen_monk.swap_completed"
const KEY_MONK_REMOVE_COMPLETED := "tower_ascent.node_modal.fallen_monk.remove_completed"
const KEY_MONK_OFFER_UNAVAILABLE := "tower_ascent.node_modal.fallen_monk.offer_unavailable"
const KEY_MONK_MUGONG_SLOT_FULL := "tower_ascent.node_modal.fallen_monk.mugong_slot_full"
const KEY_COST_FREE := "tower_ascent.node_modal.cost.free"
const KEY_SPRING_PALM_OPTION := "tower_ascent.node_modal.guardian_spring.palm_option"
const KEY_SPRING_PALM_CONFIRM := "tower_ascent.node_modal.guardian_spring.palm_confirm"
const KEY_SPRING_STATUE_DIALOGUE := "tower_ascent.node_modal.guardian_spring.statue_dialogue"
const KEY_SPRING_STATUE_PROMPT := "tower_ascent.node_modal.guardian_spring.statue_prompt"
const KEY_SPRING_PRAYER_OPTION := "tower_ascent.node_modal.guardian_spring.prayer_option"
const KEY_SPRING_BROWSE_OPTION := "tower_ascent.node_modal.guardian_spring.browse_option"
const KEY_SPRING_PALM_COMPLETED := "tower_ascent.node_modal.guardian_spring.palm_completed"
const KEY_SPRING_PRAYER_COMPLETED := "tower_ascent.node_modal.guardian_spring.prayer_completed"
const KEY_SPRING_PRAYER_RESULT := "tower_ascent.node_modal.guardian_spring.prayer_result"
const KEY_SPRING_PRAYER_COUNT := "tower_ascent.node_modal.guardian_spring.prayer_count"
const KEY_SPRING_CARD_BADGE_PRAYER := "tower_ascent.node_modal.guardian_spring.card_badge.prayer"
const KEY_SPRING_CARD_PRAYER_DESCRIPTION := "tower_ascent.node_modal.guardian_spring.card_description.prayer"
const KEY_SPRING_FIRST_VISIT_PALM_DESCRIPTION := "tower_ascent.node_modal.guardian_spring.first_visit_description.palm"
const KEY_SPRING_FIRST_VISIT_PRAYER_DESCRIPTION := "tower_ascent.node_modal.guardian_spring.first_visit_description.prayer"
const KEY_SPRING_CARD_BADGE_BROWSE := "tower_ascent.node_modal.guardian_spring.card_badge.browse"
const KEY_SPRING_CARD_BROWSE_DESCRIPTION := "tower_ascent.node_modal.guardian_spring.card_description.browse"
const KEY_SPRING_CARD_BADGE_FIRST_PICK := "tower_ascent.node_modal.guardian_spring.card_badge.first_pick"
const KEY_SPRING_FIRST_PICK_INTRO := "tower_ascent.node_modal.guardian_spring.first_pick_intro"
const KEY_SPRING_CARD_BADGE_ELITE := "tower_ascent.node_modal.guardian_spring.card_badge.elite"
const KEY_SPRING_FIRST_PICK_COMPLETED := "tower_ascent.node_modal.guardian_spring.first_pick_completed"
const KEY_SPRING_BROWSE_COMPLETED := "tower_ascent.node_modal.guardian_spring.browse_completed"
const KEY_SPRING_FIRST_PICK_REQUIRED := "tower_ascent.node_modal.guardian_spring.first_pick_required"
const KEY_SPRING_ENHANCE_OPTION := "tower_ascent.node_modal.guardian_spring.enhance_option"
const KEY_SPRING_RUNTIME_UNAVAILABLE := "tower_ascent.node_modal.guardian_spring.runtime_unavailable"
const KEY_SPRING_ENHANCE_UNAVAILABLE := "tower_ascent.node_modal.guardian_spring.enhance_unavailable"
const KEY_SPRING_ENHANCE_COMPLETED := "tower_ascent.node_modal.guardian_spring.enhance_completed"
const KEY_SPRING_ACTION_UNAVAILABLE := "tower_ascent.node_modal.guardian_spring.action_unavailable"
const KEY_SPRING_CARD_BADGE_SOUL := "tower_ascent.node_modal.guardian_spring.card_badge.soul"
const KEY_SPRING_CARD_BADGE_ENHANCE := "tower_ascent.node_modal.guardian_spring.card_badge.enhance"
const KEY_SPRING_CARD_SOUL_DESCRIPTION := "tower_ascent.node_modal.guardian_spring.card_description.soul"
const KEY_SPRING_CARD_ENHANCE_DESCRIPTION := "tower_ascent.node_modal.guardian_spring.card_description.enhance"
const KEY_SPRING_CHOSIK_SWAP_REQUIRED := "tower_ascent.node_modal.guardian_spring.chosik_swap_required"
const KEY_SPRING_CHOSIK_SWAP_OPENED := "tower_ascent.node_modal.guardian_spring.chosik_swap_opened"
const KEY_SPRING_CHOSIK_SWAP_TITLE := "tower_ascent.node_modal.guardian_spring.chosik_swap_title"
const KEY_SPRING_CHOSIK_SWAP_NEW_LABEL := "tower_ascent.node_modal.guardian_spring.chosik_swap_new_label"
const KEY_SPRING_CHOSIK_SWAP_HINT := "tower_ascent.node_modal.guardian_spring.chosik_swap_hint"
const KEY_SPRING_VISIT_ACTION_COMPLETED := "tower_ascent.node_modal.guardian_spring.visit_action_completed"
const KEY_SPRING_STATE_ACTIVE := "tower_ascent.node_modal.guardian_spring.state.active"
const KEY_SPRING_STATE_ENHANCED := "tower_ascent.node_modal.guardian_spring.state.enhanced"
const KEY_REST_RESTORE_OPTION := "tower_ascent.node_modal.rest.restore_option"
const KEY_REST_ALREADY_USED := "tower_ascent.node_modal.rest.already_used"
const KEY_REST_CHANCE_GEMS_FULL := "tower_ascent.node_modal.rest.chance_gems_full"
const KEY_REST_COMPLETED := "tower_ascent.node_modal.rest.completed"
const KEY_REST_CARD_BADGE := "tower_ascent.node_modal.rest.card_badge"
const KEY_REST_CARD_COMPLETE_BADGE := "tower_ascent.node_modal.rest.card_complete_badge"
const KEY_REST_CARD_DESCRIPTION := "tower_ascent.node_modal.rest.card_description"
const KEY_CAMPFIRE_INTRO_APPROACH := "tower_ascent.node_modal.campfire.intro.approach"
const KEY_CAMPFIRE_INTRO_UNUSUAL := "tower_ascent.node_modal.campfire.intro.unusual"
const KEY_CAMPFIRE_REST_OPTION := "tower_ascent.node_modal.campfire.option.rest"
const KEY_CAMPFIRE_REST_MONOLOGUE := "tower_ascent.node_modal.campfire.result.rest.monologue"
const KEY_CAMPFIRE_REST_MESSAGE := "tower_ascent.node_modal.campfire.result.rest.message"
const KEY_CAMPFIRE_BANANA_OPTION := "tower_ascent.node_modal.campfire.option.banana"
const KEY_CAMPFIRE_BANANA_COOK := "tower_ascent.node_modal.campfire.result.banana.cook"
const KEY_CAMPFIRE_BANANA_MASTER_NAME := "tower_ascent.node_modal.campfire.banana_master.name"
const KEY_CAMPFIRE_BANANA_MASTER_DESCRIPTION := "tower_ascent.node_modal.campfire.banana_master.description"
const KEY_CAMPFIRE_TAKE_OPTION := "tower_ascent.node_modal.campfire.option.take"
const KEY_CAMPFIRE_BANANA_REQUIRED := "tower_ascent.node_modal.campfire.banana_required"
const KEY_CAMPFIRE_BANANA_MASTER_OWNED := "tower_ascent.node_modal.campfire.banana_master_owned"
const KEY_CAMPFIRE_MARTIAL_SLOT_FULL := "tower_ascent.node_modal.campfire.martial_slot_full"
const KEY_CAMPFIRE_ACTIVE_SLOT_FULL := "tower_ascent.node_modal.campfire.active_slot_full"
const KEY_CAMPFIRE_RUNTIME_UNAVAILABLE := "tower_ascent.node_modal.campfire.runtime_unavailable"
const KEY_CAMPFIRE_CHOICE_REQUIRED := "tower_ascent.node_modal.campfire.choice_required"
const KEY_CAMPFIRE_COMPLETED := "tower_ascent.node_modal.campfire.completed"
const KEY_TAIJI_ELDER_TITLE := "tower_ascent.node_modal.taiji_elder.title"
const KEY_TAIJI_ELDER_DESCRIPTION := "tower_ascent.node_modal.taiji_elder.description"
const KEY_TAIJI_ELDER_DIALOGUE_AGE := "tower_ascent.node_modal.taiji_elder.dialogue.age"
const KEY_TAIJI_ELDER_DIALOGUE_HEIR := "tower_ascent.node_modal.taiji_elder.dialogue.heir"
const KEY_TAIJI_ELDER_DIALOGUE_EYES := "tower_ascent.node_modal.taiji_elder.dialogue.eyes"
const KEY_TAIJI_ELDER_DIALOGUE_TRUST := "tower_ascent.node_modal.taiji_elder.dialogue.trust"
const KEY_TAIJI_ELDER_DIALOGUE_COST := "tower_ascent.node_modal.taiji_elder.dialogue.cost"
const KEY_TAIJI_ELDER_DIALOGUE_REQUEST := "tower_ascent.node_modal.taiji_elder.dialogue.request"
const KEY_TAIJI_ELDER_QUESTION := "tower_ascent.node_modal.taiji_elder.question"
const KEY_TAIJI_ELDER_ACCEPT := "tower_ascent.node_modal.taiji_elder.accept"
const KEY_TAIJI_ELDER_DECLINE := "tower_ascent.node_modal.taiji_elder.decline"
const KEY_TAIJI_ELDER_RESULT_ACCEPT := "tower_ascent.node_modal.taiji_elder.result.accept"
const KEY_TAIJI_ELDER_RESULT_DECLINE := "tower_ascent.node_modal.taiji_elder.result.decline"
const KEY_TAIJI_ELDER_UNAVAILABLE_SOURCE := "tower_ascent.node_modal.taiji_elder.unavailable.source"
const KEY_TAIJI_ELDER_UNAVAILABLE_TARGET := "tower_ascent.node_modal.taiji_elder.unavailable.target"
const KEY_TAIJI_ELDER_SOURCE_CARD_LABEL := "tower_ascent.node_modal.taiji_elder.card_label.source"
const KEY_TAIJI_ELDER_TARGET_CARD_LABEL := "tower_ascent.node_modal.taiji_elder.card_label.target"
const KEY_QUESTION_TITLE := "tower_ascent.node_modal.question.title"
const KEY_QUESTION_DESCRIPTION := "tower_ascent.node_modal.question.description"
const KEY_SCRIPTED_EVENT_TITLE := "tower_ascent.node_modal.scripted_event.title"
const KEY_SCRIPTED_EVENT_DESCRIPTION := "tower_ascent.node_modal.scripted_event.description"

const NODE_TITLE_KEYS := {
	"shop": "tower_ascent.node_modal.shop.title",
	"training": "tower_ascent.node_modal.training.title",
	"fallen_monk": "tower_ascent.node_modal.fallen_monk.title",
	"guardian_spring": "tower_ascent.node_modal.guardian_spring.title",
	"rest": "tower_ascent.node_modal.rest.title",
	"taiji_elder": KEY_TAIJI_ELDER_TITLE,
	"question": KEY_QUESTION_TITLE,
	"scripted_event": KEY_SCRIPTED_EVENT_TITLE,
	"common_shell": "tower_ascent.node_modal.common_shell.title",
}
const NODE_DESCRIPTION_KEYS := {
	"shop": "tower_ascent.node_modal.shop.description",
	"training": "tower_ascent.node_modal.training.description",
	"fallen_monk": "tower_ascent.node_modal.fallen_monk.description",
	"guardian_spring": "tower_ascent.node_modal.guardian_spring.description",
	"rest": "tower_ascent.node_modal.rest.description",
	"taiji_elder": KEY_TAIJI_ELDER_DESCRIPTION,
	"question": KEY_QUESTION_DESCRIPTION,
	"scripted_event": KEY_SCRIPTED_EVENT_DESCRIPTION,
	"common_shell": "tower_ascent.node_modal.common_shell.description",
}

const TEXT_BY_LOCALE := {
	LanguageSettings.LANGUAGE_KOREAN: {
		KEY_SCRIPTED_EVENT_TITLE: "이야기",
		KEY_SCRIPTED_EVENT_DESCRIPTION: "누군가 말을 건넵니다.",
		KEY_QUESTION_TITLE: "의문의 장소",
		KEY_QUESTION_DESCRIPTION: "무엇이 기다리는지 알 수 없습니다.",
		KEY_TAIJI_ELDER_TITLE: "태극노인",
		KEY_TAIJI_ELDER_DESCRIPTION: "태극노인이 무공의 교환을 제안합니다.",
		KEY_TAIJI_ELDER_DIALOGUE_AGE: "내 나이가 여든이 넘었는데",
		KEY_TAIJI_ELDER_DIALOGUE_HEIR: "집안 대대로 내려오는 무공을 전수할 제자도 자식도 없으니..",
		KEY_TAIJI_ELDER_DIALOGUE_EYES: "가만 보니 자네는 총명한 눈을 가졌군",
		KEY_TAIJI_ELDER_DIALOGUE_TRUST: "그대라면 .. 어쩌면 믿고 전수해줄 수 있을지도",
		KEY_TAIJI_ELDER_DIALOGUE_COST: "음 그런데 생각해보니 그냥 전수하기엔 좀 아깝고..",
		KEY_TAIJI_ELDER_DIALOGUE_REQUEST: "자네가 익힌 '~'를 나에게 전이해줄 수 있나 ? 죽기전에 익혀보고싶은 무공이군 ..",
		KEY_TAIJI_ELDER_QUESTION: "교환하시겠습니까?",
		KEY_TAIJI_ELDER_ACCEPT: "네",
		KEY_TAIJI_ELDER_DECLINE: "아니오",
		KEY_TAIJI_ELDER_RESULT_ACCEPT: "끌끌.. 그대의 여정에 도움이 되었기를..",
		KEY_TAIJI_ELDER_RESULT_DECLINE: "이런.. 그대가 이 절세무공의 강함을 느껴보길 원했건만 ..",
		KEY_TAIJI_ELDER_UNAVAILABLE_SOURCE: "교환할 수 있는 보유 무공이 없습니다.",
		KEY_TAIJI_ELDER_UNAVAILABLE_TARGET: "교환할 수 있는 절세무공이 없습니다.",
		KEY_TAIJI_ELDER_SOURCE_CARD_LABEL: "나의 무공",
		KEY_TAIJI_ELDER_TARGET_CARD_LABEL: "태극노인의 무공",
		KEY_SPRING_PALM_CONFIRM: "영혼소환술 초식을 배우시겠습니까?",
		KEY_HEADER_TITLE: "승천탑 행로",
		KEY_BALANCE_MUHON: "무혼 {amount}",
		KEY_BALANCE_GOLD: "금화 {amount}",
		KEY_BALANCE_RECEIPT_MUHON: "무혼 {before} → {after}, {delta}",
		KEY_BALANCE_RECEIPT_GOLD: "금화 {before} → {after}, {delta}",
		KEY_HOVER_CURRENT_RESULT: "현재 {current} → 결과 {result}",
		KEY_HOVER_TARGET_COST: "대상 {target} · 비용 {cost}",
		KEY_HOVER_REJECTION: "거부 {reason}",
		KEY_STATE_LISTED: "진열 중",
		KEY_STATE_OWNED: "획득",
		KEY_STATE_EMPTY: "빈 자리",
		KEY_END_WORK: "업무 종료",
		KEY_SHOP_EXIT: "상점 나가기",
		KEY_SPRING_EXIT: "샘터를 떠난다",
		KEY_SPRING_BACK: "돌아가기",
		KEY_STATUS_READY: "할 일을 고르거나 업무를 마치세요.",
		KEY_STATUS_DISABLED: "지금은 선택할 수 없습니다.",
		KEY_COST_GOLD: "{amount} 금화",
		KEY_INSUFFICIENT_GOLD: "금화 {required} 필요, {shortfall} 부족",
		KEY_SHOP_PREMIUM_ITEM: "귀물 진열: {name}",
		KEY_SHOP_CAPSULE: "복주머니",
		KEY_SHOP_CHANCE_GEM: "기회의 보석",
		KEY_SHOP_CAPSULE_DESCRIPTION: "복주머니를 열어 무작위 액티브 아이템 하나를 획득합니다.",
		KEY_SHOP_CHANCE_GEM_DESCRIPTION: "패배 후 도전을 이어갈 때 쓰는 보석을 1개 얻습니다.",
		KEY_SHOP_ACTIVE_RANK: "{rarity} 액티브",
		KEY_SHOP_CAPSULE_RANK: "행운 물자",
		KEY_SHOP_RUN_SUPPLY_RANK: "탑 물자",
		KEY_SHOP_SOLD_OUT: "매진",
		KEY_SHOP_SLOT_FULL: "액티브 슬롯이 가득 찼습니다.",
		KEY_SHOP_GEM_FULL: "기회의 보석이 이미 가득 찼습니다.",
		KEY_SHOP_PURCHASED: "{name} 구매 완료",
		KEY_SHOP_INVENTORY_UNAVAILABLE: "상점 재고를 준비할 수 없습니다.",
		KEY_SHOP_OWNED_SALE_HINT: "드래그 또는 우클릭으로 즉시 판매",
		KEY_COST_MUHON: "{amount} 무혼",
		KEY_INSUFFICIENT_MUHON: "무혼 {required} 필요, {shortfall} 부족",
		KEY_MONK_MUGONG_SLOT_FULL: "무공 슬롯이 가득 찼습니다.",
		KEY_TRAINING_STAT_OPTION: "체질 수련: {name}",
		KEY_TRAINING_STATS_TITLE: "플레이어 능력치",
		KEY_TRAINING_MAXIMUM: "효과 한계",
		KEY_TRAINING_COMPLETED: "{name} 습득 완료",
		KEY_TRAINING_TIMING_BADGE: "행운 판정 폭 {width}% · 최대 효과 +{effect}%",
		KEY_TRAINING_JUDGMENT_MAX_BADGE: "판정 성공 시 최대 {effect}",
		KEY_TRAINING_STORAGE_BADGE: "회심 +2칸, 그 외 +1칸",
		KEY_TRAINING_STORAGE_NODE_LIMIT: "수납술이 등장한 수련장에서는 한 번만 수련할 수 있습니다.",
		KEY_TRAINING_BASE_RECEIPT: "{applied} 적용",
		KEY_TRAINING_TIMING_PROMPT: "움직이는 중심추를 클릭하여 멈추세요.",
		KEY_TRAINING_TIMING_CANCELLED: "수련을 취소했습니다. 무혼은 소모되지 않았습니다.",
		KEY_TRAINING_TIMING_CRITICAL: "회심의 수련!",
		KEY_TRAINING_TIMING_GREAT: "훌륭한 수련!",
		KEY_TRAINING_TIMING_BASE: "수련 성공",
		KEY_TRAINING_TIMING_RESULT: "{judgment} {name} +{applied}",
		KEY_SAMJAEGAEMUN_WAIVER_RECEIPT: "삼재개문 발동! 무혼 비용 면제",
		KEY_TRAINING_OFFER_UNAVAILABLE: "수련 선택지를 준비할 수 없습니다.",
		KEY_MONK_ACQUIRE_OPTION: "초식 습득: {name}",
		KEY_MONK_SWAP_OPTION: "초식 교환: {old_name} 대신 {new_name}",
		KEY_MONK_REMOVE_OPTION: "초식 제거: {name}",
		KEY_MONK_ACQUIRE_USED: "이번 방문의 초식 습득을 마쳤습니다.",
		KEY_MONK_SWAP_USED: "이번 방문의 초식 교환을 마쳤습니다.",
		KEY_MONK_REMOVE_USED: "이번 방문의 초식 제거를 마쳤습니다.",
		KEY_MONK_ACQUIRE_COMPLETED: "{name} 습득 완료",
		KEY_MONK_SWAP_COMPLETED: "{name} 교환 완료",
		KEY_MONK_REMOVE_COMPLETED: "{name} 제거 완료",
		KEY_MONK_OFFER_UNAVAILABLE: "파계승의 초식 선택지를 준비할 수 없습니다.",
		KEY_COST_FREE: "무료",
		KEY_SPRING_PALM_OPTION: "손바닥을 대본다",
		KEY_SPRING_STATUE_DIALOGUE: "바위에서 영험한 기운이 흘러나옵니다",
		KEY_SPRING_STATUE_PROMPT: "돌에 손을 대어 기운을 살펴보세요",
		KEY_SPRING_PRAYER_OPTION: "기도한다",
		KEY_SPRING_BROWSE_OPTION: "수호령들을 살핀다",
		KEY_SPRING_PALM_COMPLETED: "이미 샘터의 기운을 받아들였습니다.",
		KEY_SPRING_PRAYER_COMPLETED: "모든 능력치가 {bonus}%p 상승했다!",
		KEY_SPRING_PRAYER_RESULT: "전능력치 상승",
		KEY_SPRING_PRAYER_COUNT: "기도 {count}회",
		KEY_SPRING_CARD_BADGE_PRAYER: "샘터 기도",
		KEY_SPRING_CARD_PRAYER_DESCRIPTION: "이번 런 동안 플레이어 전능력치가 {bonus}%p 상승합니다.",
		KEY_SPRING_FIRST_VISIT_PALM_DESCRIPTION: "바위가 무엇을 내어줄지는 알 수 없습니다.",
		KEY_SPRING_FIRST_VISIT_PRAYER_DESCRIPTION: "정성을 들이면 기운이 오릅니다.",
		KEY_SPRING_CARD_BADGE_BROWSE: "정예 수호령",
		KEY_SPRING_CARD_BROWSE_DESCRIPTION: "현재 층에 맞게 강화된 정예 수호령 셋을 불러봅니다.",
		KEY_SPRING_CARD_BADGE_FIRST_PICK: "첫 인연",
		KEY_SPRING_FIRST_PICK_INTRO: "수호령의 기운이 조용히 당신을 부릅니다.",
		KEY_SPRING_CARD_BADGE_ELITE: "정예 강화 {count}회",
		KEY_SPRING_FIRST_PICK_COMPLETED: "{name}과 첫 인연을 맺었습니다.",
		KEY_SPRING_BROWSE_COMPLETED: "정예 수호령 셋이 샘터에 모습을 드러냈습니다.",
		KEY_SPRING_FIRST_PICK_REQUIRED: "첫 인연을 맺을 수호령 하나를 선택해야 합니다.",
		KEY_SPRING_ENHANCE_OPTION: "수호령 강화: {name}",
		KEY_SPRING_RUNTIME_UNAVAILABLE: "수호령 기능을 준비할 수 없습니다.",
		KEY_SPRING_ENHANCE_UNAVAILABLE: "현재 수호령에 적용할 강화가 없습니다.",
		KEY_SPRING_ENHANCE_COMPLETED: "수호령 강화 완료",
		KEY_SPRING_ACTION_UNAVAILABLE: "샘터에서 처리할 수호령 업무가 없습니다.",
		KEY_SPRING_CARD_BADGE_SOUL: "영혼소환술",
		KEY_SPRING_CARD_BADGE_ENHANCE: "활성 · 강화",
		KEY_SPRING_CARD_SOUL_DESCRIPTION: "영혼소환술을 익혀 첫 수호령을 맞이합니다.",
		KEY_SPRING_CARD_ENHANCE_DESCRIPTION: "활성 수호령에 다음 강화 결과를 적용합니다.",
		KEY_SPRING_CHOSIK_SWAP_REQUIRED: "초식 교체 필요",
		KEY_SPRING_CHOSIK_SWAP_OPENED: "버릴 초식을 선택하세요.",
		KEY_SPRING_CHOSIK_SWAP_TITLE: "초식 교체",
		KEY_SPRING_CHOSIK_SWAP_NEW_LABEL: "새 초식: {name}",
		KEY_SPRING_CHOSIK_SWAP_HINT: "Enter 선택, Esc 취소",
		KEY_SPRING_VISIT_ACTION_COMPLETED: "이번 방문의 샘터 업무를 이미 마쳤습니다.",
		KEY_SPRING_STATE_ACTIVE: "활성",
		KEY_SPRING_STATE_ENHANCED: "강화",
		KEY_REST_RESTORE_OPTION: "기회의 보석 {amount}개 회복",
		KEY_REST_ALREADY_USED: "이 휴식 노드의 회복을 이미 마쳤습니다.",
		KEY_REST_CHANCE_GEMS_FULL: "기회의 보석이 최대 {maximum}개입니다.",
		KEY_REST_COMPLETED: "기회의 보석 {amount}개 회복 완료",
		KEY_REST_CARD_BADGE: "회복",
		KEY_REST_CARD_COMPLETE_BADGE: "완료",
		KEY_REST_CARD_DESCRIPTION: "기회의 보석 {current} → {result}",
		KEY_CAMPFIRE_INTRO_APPROACH: "걸음을 가까이 다가가자 모닥불에 불이 타오르기 시작한다",
		KEY_CAMPFIRE_INTRO_UNUSUAL: "평범한 모닥불은 아닌 듯 하다",
		KEY_CAMPFIRE_REST_OPTION: "[휴식을 한다]",
		KEY_CAMPFIRE_REST_MONOLOGUE: "좋은 기운으로 전투에 임할 것 같다",
		KEY_CAMPFIRE_REST_MESSAGE: "다음 전투 진입시 기력이 가득 찬 상태에서 전투를 시작합니다",
		KEY_CAMPFIRE_BANANA_OPTION: "[바나나 요리를 한다]",
		KEY_CAMPFIRE_BANANA_COOK: "가방에서 바나나를 꺼내 꼬챙이에 꿰어 불에 달구었다",
		KEY_CAMPFIRE_BANANA_MASTER_NAME: "바나나의달인",
		KEY_CAMPFIRE_BANANA_MASTER_DESCRIPTION: "바나나를 던질때 바나나가 2개 발사됩니다",
		KEY_CAMPFIRE_TAKE_OPTION: "[모닥불을 챙긴다]",
		KEY_CAMPFIRE_BANANA_REQUIRED: "바나나를 1개 이상 소지해야 합니다.",
		KEY_CAMPFIRE_BANANA_MASTER_OWNED: "이미 바나나의달인을 익혔습니다.",
		KEY_CAMPFIRE_MARTIAL_SLOT_FULL: "절세무공을 익힐 자리가 없습니다.",
		KEY_CAMPFIRE_ACTIVE_SLOT_FULL: "액티브 아이템 슬롯이 가득 찼습니다.",
		KEY_CAMPFIRE_RUNTIME_UNAVAILABLE: "모닥불의 기운을 처리할 수 없습니다.",
		KEY_CAMPFIRE_CHOICE_REQUIRED: "모닥불에서 한 가지를 선택해야 합니다.",
		KEY_CAMPFIRE_COMPLETED: "이번 모닥불에서 이미 한 가지를 선택했습니다.",
		"tower_ascent.node_modal.shop.title": "상점",
		"tower_ascent.node_modal.shop.description": "탑 안에서 쓸 물자를 골라 준비합니다.",
		"tower_ascent.node_modal.training.title": "수련장",
		"tower_ascent.node_modal.training.description": "무혼을 다듬어 몸을 수련합니다.",
		"tower_ascent.node_modal.fallen_monk.title": "파계승",
		"tower_ascent.node_modal.fallen_monk.description": "초식을 익히고 덜어내며 자리를 바꿉니다.",
		"tower_ascent.node_modal.guardian_spring.title": "수호의 샘터",
		"tower_ascent.node_modal.guardian_spring.description": "전투가 멎은 사이, 수호령과 인연을 정비합니다.",
		"tower_ascent.node_modal.rest.title": "모닥불",
		"tower_ascent.node_modal.rest.description": "평범한 모닥불은 아닌 듯 하다",
		"tower_ascent.node_modal.common_shell.title": "행로 정비",
		"tower_ascent.node_modal.common_shell.description": "전투가 멎은 사이, 다음 행로를 정비합니다.",
	},
	LanguageSettings.LANGUAGE_ENGLISH: {
		KEY_SCRIPTED_EVENT_TITLE: "Encounter",
		KEY_SCRIPTED_EVENT_DESCRIPTION: "Someone addresses you.",
		KEY_QUESTION_TITLE: "Mysterious Place",
		KEY_QUESTION_DESCRIPTION: "You cannot tell what awaits here.",
		KEY_TAIJI_ELDER_TITLE: "Taiji Elder",
		KEY_TAIJI_ELDER_DESCRIPTION: "The Taiji Elder offers to exchange martial arts.",
		KEY_TAIJI_ELDER_DIALOGUE_AGE: "I have lived past eighty.",
		KEY_TAIJI_ELDER_DIALOGUE_HEIR: "Our family art has no disciple or child to inherit it..",
		KEY_TAIJI_ELDER_DIALOGUE_EYES: "Looking at you, I see intelligence in your eyes.",
		KEY_TAIJI_ELDER_DIALOGUE_TRUST: "If it is you .. perhaps I could trust you with it.",
		KEY_TAIJI_ELDER_DIALOGUE_COST: "Hmm, now that I think about it, giving it away feels a little wasteful..",
		KEY_TAIJI_ELDER_DIALOGUE_REQUEST: "Can you transfer the '~' you learned to me ? It is an art I wish to learn before I die ..",
		KEY_TAIJI_ELDER_QUESTION: "Will you exchange them?",
		KEY_TAIJI_ELDER_ACCEPT: "Yes",
		KEY_TAIJI_ELDER_DECLINE: "No",
		KEY_TAIJI_ELDER_RESULT_ACCEPT: "Heh heh.. May it aid you on your journey..",
		KEY_TAIJI_ELDER_RESULT_DECLINE: "What a shame.. I hoped you would feel the strength of this mythic art ..",
		KEY_TAIJI_ELDER_UNAVAILABLE_SOURCE: "You have no martial art available to exchange.",
		KEY_TAIJI_ELDER_UNAVAILABLE_TARGET: "No mythic martial art is available to exchange.",
		KEY_TAIJI_ELDER_SOURCE_CARD_LABEL: "My Martial Art",
		KEY_TAIJI_ELDER_TARGET_CARD_LABEL: "Taiji Elder's Martial Art",
		KEY_SHOP_CAPSULE: "Lucky Pouch",
		KEY_SHOP_CAPSULE_DESCRIPTION: "Open the Lucky Pouch to receive one random active item.",
		KEY_SHOP_CAPSULE_RANK: "Lucky Supply",
		KEY_SHOP_OWNED_SALE_HINT: "Drag or right-click to sell instantly",
		KEY_SPRING_PALM_CONFIRM: "Learn the Soul Summoning Art technique?",
		KEY_SPRING_EXIT: "Leave the spring",
		KEY_SPRING_BACK: "Back",
		KEY_SPRING_PALM_OPTION: "Place your palm",
		KEY_SPRING_STATUE_DIALOGUE: "A sacred energy flows from the stone.",
		KEY_SPRING_STATUE_PROMPT: "Touch the stone and feel its presence.",
		KEY_SPRING_PRAYER_OPTION: "Offer a prayer",
		KEY_SPRING_BROWSE_OPTION: "View the guardians",
		KEY_SPRING_PALM_COMPLETED: "You have already received the spring's energy.",
		KEY_SPRING_PRAYER_COMPLETED: "All stats increased by {bonus} percentage points!",
		KEY_SPRING_PRAYER_RESULT: "All stats increased",
		KEY_SPRING_PRAYER_COUNT: "Prayers {count}",
		KEY_SPRING_CARD_BADGE_PRAYER: "Spring Prayer",
		KEY_SPRING_CARD_PRAYER_DESCRIPTION: "Raises all player stats by {bonus} percentage points for this run.",
		KEY_SPRING_FIRST_VISIT_PALM_DESCRIPTION: "What the stone will offer remains unknown.",
		KEY_SPRING_FIRST_VISIT_PRAYER_DESCRIPTION: "Devotion causes the energy to rise.",
		KEY_SPRING_CARD_BADGE_BROWSE: "Elite Guardians",
		KEY_SPRING_CARD_BROWSE_DESCRIPTION: "Call three elite guardians enhanced for the current floor.",
		KEY_SPRING_CARD_BADGE_FIRST_PICK: "First Bond",
		KEY_SPRING_FIRST_PICK_INTRO: "A guardian's presence quietly calls to you.",
		KEY_SPRING_CARD_BADGE_ELITE: "Elite · {count} enhancements",
		KEY_SPRING_FIRST_PICK_COMPLETED: "You formed your first bond with {name}.",
		KEY_SPRING_BROWSE_COMPLETED: "Three elite guardians appeared at the spring.",
		KEY_SPRING_FIRST_PICK_REQUIRED: "Choose one guardian for your first bond.",
		KEY_SPRING_CARD_BADGE_SOUL: "Soul Summoning",
		KEY_SPRING_CARD_BADGE_ENHANCE: "Active · Enhance",
		KEY_SPRING_CARD_SOUL_DESCRIPTION: "Learn Soul Summoning and welcome your first guardian.",
		KEY_SPRING_CARD_ENHANCE_DESCRIPTION: "Apply the next enhancement to the active guardian.",
		KEY_SPRING_CHOSIK_SWAP_REQUIRED: "Chosik replacement required",
		KEY_SPRING_CHOSIK_SWAP_OPENED: "Choose a Chosik to discard.",
		KEY_SPRING_CHOSIK_SWAP_TITLE: "Replace Chosik",
		KEY_SPRING_CHOSIK_SWAP_NEW_LABEL: "New Chosik: {name}",
		KEY_SPRING_CHOSIK_SWAP_HINT: "Enter: Select, Esc: Cancel",
		KEY_SPRING_VISIT_ACTION_COMPLETED: "You have finished the spring ritual for this visit.",
		KEY_SPRING_STATE_ACTIVE: "Active",
		KEY_SPRING_STATE_ENHANCED: "Enhanced",
		KEY_REST_CARD_BADGE: "Restore",
		KEY_REST_CARD_COMPLETE_BADGE: "Complete",
		KEY_REST_CARD_DESCRIPTION: "Chance Gems {current} → {result}",
		KEY_CAMPFIRE_INTRO_APPROACH: "As you step closer, the campfire begins to blaze",
		KEY_CAMPFIRE_INTRO_UNUSUAL: "This does not seem to be an ordinary campfire",
		KEY_CAMPFIRE_REST_OPTION: "[Rest]",
		KEY_CAMPFIRE_REST_MONOLOGUE: "I feel ready to enter battle with renewed vigor",
		KEY_CAMPFIRE_REST_MESSAGE: "At the start of the next battle, your Vigor gauge will be full",
		KEY_CAMPFIRE_BANANA_OPTION: "[Cook a banana]",
		KEY_CAMPFIRE_BANANA_COOK: "You take a banana from your bag, skewer it, and warm it over the fire",
		KEY_CAMPFIRE_BANANA_MASTER_NAME: "Banana Master",
		KEY_CAMPFIRE_BANANA_MASTER_DESCRIPTION: "Throwing a banana launches 2 bananas",
		KEY_CAMPFIRE_TAKE_OPTION: "[Take the campfire]",
		KEY_CAMPFIRE_BANANA_REQUIRED: "You need at least 1 banana.",
		KEY_CAMPFIRE_BANANA_MASTER_OWNED: "You have already learned Banana Master.",
		KEY_CAMPFIRE_MARTIAL_SLOT_FULL: "There is no room for another mythic martial art.",
		KEY_CAMPFIRE_ACTIVE_SLOT_FULL: "Your active item slots are full.",
		KEY_CAMPFIRE_RUNTIME_UNAVAILABLE: "The campfire's power cannot be resolved.",
		KEY_CAMPFIRE_CHOICE_REQUIRED: "Choose one thing at the campfire.",
		KEY_CAMPFIRE_COMPLETED: "You have already made a choice at this campfire.",
		KEY_BALANCE_RECEIPT_MUHON: "Mugong Soul {before} → {after}, {delta}",
		KEY_BALANCE_RECEIPT_GOLD: "Gold {before} → {after}, {delta}",
		KEY_HOVER_CURRENT_RESULT: "Now {current} → Result {result}",
		KEY_HOVER_TARGET_COST: "Target {target} · Cost {cost}",
		KEY_HOVER_REJECTION: "Blocked: {reason}",
		KEY_STATE_LISTED: "Listed",
		KEY_STATE_OWNED: "Acquired",
		KEY_STATE_EMPTY: "Empty slot",
		KEY_BALANCE_GOLD: "Gold {amount}",
		KEY_COST_GOLD: "{amount} Gold",
		KEY_INSUFFICIENT_GOLD: "Requires {required} Gold, {shortfall} short",
		KEY_SHOP_PURCHASED: "Purchased {name}",
		KEY_TRAINING_STATS_TITLE: "Player Stats",
		KEY_TRAINING_MAXIMUM: "Effect limit",
		KEY_TRAINING_TIMING_BADGE: "Luck window {width}% · Max effect +{effect}%",
		KEY_TRAINING_JUDGMENT_MAX_BADGE: "Up to {effect} on judgment success",
		KEY_TRAINING_STORAGE_BADGE: "Perfect +2 slots, otherwise +1",
		KEY_TRAINING_STORAGE_NODE_LIMIT: "You can train only once at a training hall where Storage Art appears.",
		KEY_TRAINING_BASE_RECEIPT: "Applied {applied}",
		KEY_TRAINING_TIMING_PROMPT: "Click to stop the moving marker.",
		KEY_TRAINING_TIMING_CANCELLED: "Training cancelled. No Mugong Soul spent.",
		KEY_TRAINING_TIMING_CRITICAL: "Perfect training!",
		KEY_TRAINING_TIMING_GREAT: "Excellent training!",
		KEY_TRAINING_TIMING_BASE: "Training success",
		KEY_TRAINING_TIMING_RESULT: "{judgment} {name} +{applied}",
		KEY_SAMJAEGAEMUN_WAIVER_RECEIPT: "Three Gates of Providence activated! Muhon cost waived",
		"tower_ascent.node_modal.training.description": "Refine your body through focused training.",
		"tower_ascent.node_modal.rest.title": "Campfire",
		"tower_ascent.node_modal.rest.description": "This does not seem to be an ordinary campfire",
	},
	LanguageSettings.LANGUAGE_CHINESE: {
		KEY_SCRIPTED_EVENT_TITLE: "邂逅",
		KEY_SCRIPTED_EVENT_DESCRIPTION: "有人向你搭话。",
		KEY_QUESTION_TITLE: "神秘之地",
		KEY_QUESTION_DESCRIPTION: "无法得知这里等待着什么。",
		KEY_TAIJI_ELDER_TITLE: "太极老人",
		KEY_TAIJI_ELDER_DESCRIPTION: "太极老人提出交换武功。",
		KEY_TAIJI_ELDER_DIALOGUE_AGE: "我已年过八十。",
		KEY_TAIJI_ELDER_DIALOGUE_HEIR: "家传武功既无弟子，也无子嗣可以传承..",
		KEY_TAIJI_ELDER_DIALOGUE_EYES: "仔细一看，你有一双聪慧的眼睛。",
		KEY_TAIJI_ELDER_DIALOGUE_TRUST: "若是你 .. 或许值得我信任并传授。",
		KEY_TAIJI_ELDER_DIALOGUE_COST: "嗯，不过仔细想想，白白传授又有些可惜..",
		KEY_TAIJI_ELDER_DIALOGUE_REQUEST: "能把你学会的'~'传给我吗 ? 这是我死前想学会的武功 ..",
		KEY_TAIJI_ELDER_QUESTION: "要交换吗？",
		KEY_TAIJI_ELDER_ACCEPT: "是",
		KEY_TAIJI_ELDER_DECLINE: "否",
		KEY_TAIJI_ELDER_RESULT_ACCEPT: "呵呵.. 愿它能助你走完旅途..",
		KEY_TAIJI_ELDER_RESULT_DECLINE: "可惜.. 我本想让你感受这门绝世武功的强大 ..",
		KEY_TAIJI_ELDER_UNAVAILABLE_SOURCE: "没有可供交换的已学武功。",
		KEY_TAIJI_ELDER_UNAVAILABLE_TARGET: "没有可供交换的绝世武功。",
		KEY_TAIJI_ELDER_SOURCE_CARD_LABEL: "我的武功",
		KEY_TAIJI_ELDER_TARGET_CARD_LABEL: "太极老人的武功",
		KEY_SHOP_CAPSULE: "福袋",
		KEY_SHOP_CAPSULE_DESCRIPTION: "打开福袋，获得一个随机主动道具。",
		KEY_SHOP_CAPSULE_RANK: "幸运物资",
		KEY_SHOP_OWNED_SALE_HINT: "拖动或右键点击即可立即出售",
		KEY_SPRING_PALM_CONFIRM: "要学习灵魂召唤术招式吗？",
		KEY_SPRING_EXIT: "离开泉边",
		KEY_SPRING_BACK: "返回",
		KEY_SPRING_PALM_OPTION: "将手掌贴上去",
		KEY_SPRING_STATUE_DIALOGUE: "神圣的气息正从岩石中流淌而出。",
		KEY_SPRING_STATUE_PROMPT: "触碰岩石，感受其中的气息。",
		KEY_SPRING_PRAYER_OPTION: "祈祷",
		KEY_SPRING_BROWSE_OPTION: "查看守护灵",
		KEY_SPRING_PALM_COMPLETED: "你已经接受了泉水的力量。",
		KEY_SPRING_PRAYER_COMPLETED: "所有属性提升了{bonus}个百分点！",
		KEY_SPRING_PRAYER_RESULT: "全属性提升",
		KEY_SPRING_PRAYER_COUNT: "祈祷 {count} 次",
		KEY_SPRING_CARD_BADGE_PRAYER: "泉边祈祷",
		KEY_SPRING_CARD_PRAYER_DESCRIPTION: "本次挑战中玩家全属性提升 {bonus} 个百分点。",
		KEY_SPRING_FIRST_VISIT_PALM_DESCRIPTION: "无法得知岩石会赐予什么。",
		KEY_SPRING_FIRST_VISIT_PRAYER_DESCRIPTION: "虔诚祈祷会提升气息。",
		KEY_SPRING_CARD_BADGE_BROWSE: "精英守护灵",
		KEY_SPRING_CARD_BROWSE_DESCRIPTION: "召来三位按当前楼层强化的精英守护灵。",
		KEY_SPRING_CARD_BADGE_FIRST_PICK: "初次结缘",
		KEY_SPRING_FIRST_PICK_INTRO: "守护灵的气息正在静静呼唤你。",
		KEY_SPRING_CARD_BADGE_ELITE: "精英强化 {count} 次",
		KEY_SPRING_FIRST_PICK_COMPLETED: "你与{name}结下了最初的缘分。",
		KEY_SPRING_BROWSE_COMPLETED: "三位精英守护灵现身泉边。",
		KEY_SPRING_FIRST_PICK_REQUIRED: "请选择一位守护灵结下最初的缘分。",
		KEY_SPRING_CARD_BADGE_SOUL: "灵魂召唤术",
		KEY_SPRING_CARD_BADGE_ENHANCE: "出战 · 强化",
		KEY_SPRING_CARD_SOUL_DESCRIPTION: "习得灵魂召唤术，迎接首位守护灵。",
		KEY_SPRING_CARD_ENHANCE_DESCRIPTION: "为当前守护灵应用下一次强化。",
		KEY_SPRING_CHOSIK_SWAP_REQUIRED: "需要替换招式",
		KEY_SPRING_CHOSIK_SWAP_OPENED: "请选择要舍弃的招式。",
		KEY_SPRING_CHOSIK_SWAP_TITLE: "替换招式",
		KEY_SPRING_CHOSIK_SWAP_NEW_LABEL: "新招式：{name}",
		KEY_SPRING_CHOSIK_SWAP_HINT: "Enter 选择，Esc 取消",
		KEY_SPRING_VISIT_ACTION_COMPLETED: "本次到访的泉水仪式已经完成。",
		KEY_SPRING_STATE_ACTIVE: "出战",
		KEY_SPRING_STATE_ENHANCED: "强化",
		KEY_REST_CARD_BADGE: "恢复",
		KEY_REST_CARD_COMPLETE_BADGE: "完成",
		KEY_REST_CARD_DESCRIPTION: "机会宝石 {current} → {result}",
		KEY_CAMPFIRE_INTRO_APPROACH: "走近几步后，篝火开始熊熊燃烧",
		KEY_CAMPFIRE_INTRO_UNUSUAL: "这似乎不是普通的篝火",
		KEY_CAMPFIRE_REST_OPTION: "[休息]",
		KEY_CAMPFIRE_REST_MONOLOGUE: "感觉能以充沛的精神投入战斗",
		KEY_CAMPFIRE_REST_MESSAGE: "进入下一场战斗时，气力将处于全满状态",
		KEY_CAMPFIRE_BANANA_OPTION: "[烤香蕉]",
		KEY_CAMPFIRE_BANANA_COOK: "从背包里取出香蕉，串起来放在火上加热",
		KEY_CAMPFIRE_BANANA_MASTER_NAME: "香蕉大师",
		KEY_CAMPFIRE_BANANA_MASTER_DESCRIPTION: "投掷香蕉时会发射2根香蕉",
		KEY_CAMPFIRE_TAKE_OPTION: "[带走篝火]",
		KEY_CAMPFIRE_BANANA_REQUIRED: "需要至少持有1根香蕉。",
		KEY_CAMPFIRE_BANANA_MASTER_OWNED: "你已经学会香蕉大师。",
		KEY_CAMPFIRE_MARTIAL_SLOT_FULL: "没有空位学习新的绝世武功。",
		KEY_CAMPFIRE_ACTIVE_SLOT_FULL: "主动道具栏已满。",
		KEY_CAMPFIRE_RUNTIME_UNAVAILABLE: "无法处理篝火的力量。",
		KEY_CAMPFIRE_CHOICE_REQUIRED: "必须在篝火处选择一项。",
		KEY_CAMPFIRE_COMPLETED: "你已经在这处篝火做出了选择。",
		KEY_BALANCE_RECEIPT_MUHON: "武魂 {before} → {after}, {delta}",
		KEY_BALANCE_RECEIPT_GOLD: "金币 {before} → {after}, {delta}",
		KEY_HOVER_CURRENT_RESULT: "当前 {current} → 结果 {result}",
		KEY_HOVER_TARGET_COST: "目标 {target} · 花费 {cost}",
		KEY_HOVER_REJECTION: "无法执行：{reason}",
		KEY_STATE_LISTED: "陈列中",
		KEY_STATE_OWNED: "已获得",
		KEY_STATE_EMPTY: "空位",
		KEY_BALANCE_GOLD: "金币 {amount}",
		KEY_COST_GOLD: "{amount} 金币",
		KEY_INSUFFICIENT_GOLD: "需要 {required} 金币，还差 {shortfall}",
		KEY_SHOP_PURCHASED: "已购买{name}",
		KEY_TRAINING_STATS_TITLE: "玩家属性",
		KEY_TRAINING_MAXIMUM: "效果上限",
		KEY_TRAINING_TIMING_BADGE: "幸运判定宽度 {width}% · 最大效果 +{effect}%",
		KEY_TRAINING_JUDGMENT_MAX_BADGE: "判定成功时最多 {effect}",
		KEY_TRAINING_STORAGE_BADGE: "会心 +2 格，其他 +1 格",
		KEY_TRAINING_STORAGE_NODE_LIMIT: "在出现收纳术的修炼场中只能修炼一次。",
		KEY_TRAINING_BASE_RECEIPT: "已应用 {applied}",
		KEY_TRAINING_TIMING_PROMPT: "点击停止移动的指针。",
		KEY_TRAINING_TIMING_CANCELLED: "训练已取消，未消耗武魂。",
		KEY_TRAINING_TIMING_CRITICAL: "会心修炼！",
		KEY_TRAINING_TIMING_GREAT: "出色修炼！",
		KEY_TRAINING_TIMING_BASE: "修炼成功",
		KEY_TRAINING_TIMING_RESULT: "{judgment} {name} +{applied}",
		KEY_SAMJAEGAEMUN_WAIVER_RECEIPT: "三才开门发动！免除武魂费用",
		"tower_ascent.node_modal.training.description": "锤炼体魄，精进根基。",
		"tower_ascent.node_modal.rest.title": "篝火",
		"tower_ascent.node_modal.rest.description": "这似乎不是普通的篝火",
	},
	LanguageSettings.LANGUAGE_JAPANESE: {
		KEY_SCRIPTED_EVENT_TITLE: "邂逅",
		KEY_SCRIPTED_EVENT_DESCRIPTION: "誰かが話しかけてきます。",
		KEY_QUESTION_TITLE: "謎の場所",
		KEY_QUESTION_DESCRIPTION: "何が待っているのか分かりません。",
		KEY_TAIJI_ELDER_TITLE: "太極老人",
		KEY_TAIJI_ELDER_DESCRIPTION: "太極老人が武功の交換を持ちかけます。",
		KEY_TAIJI_ELDER_DIALOGUE_AGE: "わしも八十を越えた。",
		KEY_TAIJI_ELDER_DIALOGUE_HEIR: "代々伝わる武功を託す弟子も子もおらぬ..",
		KEY_TAIJI_ELDER_DIALOGUE_EYES: "よく見れば、そなたは聡明な目をしておる。",
		KEY_TAIJI_ELDER_DIALOGUE_TRUST: "そなたなら .. 信じて伝えてもよいかもしれぬ。",
		KEY_TAIJI_ELDER_DIALOGUE_COST: "うむ、だが何もなしに伝えるのは少し惜しい..",
		KEY_TAIJI_ELDER_DIALOGUE_REQUEST: "そなたが身につけた'~'をわしに移してくれぬか ? 死ぬ前に学んでみたい武功なのだ ..",
		KEY_TAIJI_ELDER_QUESTION: "交換しますか？",
		KEY_TAIJI_ELDER_ACCEPT: "はい",
		KEY_TAIJI_ELDER_DECLINE: "いいえ",
		KEY_TAIJI_ELDER_RESULT_ACCEPT: "ほっほっ.. そなたの旅の助けになればよい..",
		KEY_TAIJI_ELDER_RESULT_DECLINE: "残念じゃ.. この絶世武功の強さを感じてほしかったのだが ..",
		KEY_TAIJI_ELDER_UNAVAILABLE_SOURCE: "交換できる習得済みの武功がありません。",
		KEY_TAIJI_ELDER_UNAVAILABLE_TARGET: "交換できる絶世武功がありません。",
		KEY_TAIJI_ELDER_SOURCE_CARD_LABEL: "自分の武功",
		KEY_TAIJI_ELDER_TARGET_CARD_LABEL: "太極老人の武功",
		KEY_SHOP_CAPSULE: "福袋",
		KEY_SHOP_CAPSULE_DESCRIPTION: "福袋を開け、ランダムなアクティブアイテムを1つ獲得します。",
		KEY_SHOP_CAPSULE_RANK: "幸運の物資",
		KEY_SHOP_OWNED_SALE_HINT: "ドラッグまたは右クリックで即時売却",
		KEY_SPRING_PALM_CONFIRM: "魂召喚術の初式を習得しますか？",
		KEY_SPRING_EXIT: "泉を離れる",
		KEY_SPRING_BACK: "戻る",
		KEY_SPRING_PALM_OPTION: "手のひらを当てる",
		KEY_SPRING_STATUE_DIALOGUE: "岩から霊妙な気が流れ出しています。",
		KEY_SPRING_STATUE_PROMPT: "岩に触れて、その気配を感じてください。",
		KEY_SPRING_PRAYER_OPTION: "祈る",
		KEY_SPRING_BROWSE_OPTION: "守護霊たちを見る",
		KEY_SPRING_PALM_COMPLETED: "すでに泉の力を受け入れました。",
		KEY_SPRING_PRAYER_COMPLETED: "すべての能力値が{bonus}ポイント上昇した！",
		KEY_SPRING_PRAYER_RESULT: "全能力値上昇",
		KEY_SPRING_PRAYER_COUNT: "祈り {count}回",
		KEY_SPRING_CARD_BADGE_PRAYER: "泉の祈り",
		KEY_SPRING_CARD_PRAYER_DESCRIPTION: "この挑戦中、プレイヤーの全能力値が{bonus}ポイント上昇します。",
		KEY_SPRING_FIRST_VISIT_PALM_DESCRIPTION: "岩が何を授けるかは分かりません。",
		KEY_SPRING_FIRST_VISIT_PRAYER_DESCRIPTION: "祈りを捧げると気が高まります。",
		KEY_SPRING_CARD_BADGE_BROWSE: "精鋭守護霊",
		KEY_SPRING_CARD_BROWSE_DESCRIPTION: "現在の階層に合わせて強化された精鋭守護霊を3体呼びます。",
		KEY_SPRING_CARD_BADGE_FIRST_PICK: "最初の縁",
		KEY_SPRING_FIRST_PICK_INTRO: "守護霊の気配が静かにあなたを呼んでいます。",
		KEY_SPRING_CARD_BADGE_ELITE: "精鋭強化 {count}回",
		KEY_SPRING_FIRST_PICK_COMPLETED: "{name}と最初の縁を結びました。",
		KEY_SPRING_BROWSE_COMPLETED: "3体の精鋭守護霊が泉に現れました。",
		KEY_SPRING_FIRST_PICK_REQUIRED: "最初の縁を結ぶ守護霊を1体選んでください。",
		KEY_SPRING_CARD_BADGE_SOUL: "魂召喚術",
		KEY_SPRING_CARD_BADGE_ENHANCE: "同行 · 強化",
		KEY_SPRING_CARD_SOUL_DESCRIPTION: "魂召喚術を学び、最初の守護霊を迎えます。",
		KEY_SPRING_CARD_ENHANCE_DESCRIPTION: "同行中の守護霊に次の強化を適用します。",
		KEY_SPRING_CHOSIK_SWAP_REQUIRED: "招式の入れ替えが必要",
		KEY_SPRING_CHOSIK_SWAP_OPENED: "捨てる招式を選んでください。",
		KEY_SPRING_CHOSIK_SWAP_TITLE: "招式の入れ替え",
		KEY_SPRING_CHOSIK_SWAP_NEW_LABEL: "新しい招式：{name}",
		KEY_SPRING_CHOSIK_SWAP_HINT: "Enter 選択、Esc キャンセル",
		KEY_SPRING_VISIT_ACTION_COMPLETED: "今回の泉の儀式はすでに完了しました。",
		KEY_SPRING_STATE_ACTIVE: "同行",
		KEY_SPRING_STATE_ENHANCED: "強化",
		KEY_REST_CARD_BADGE: "回復",
		KEY_REST_CARD_COMPLETE_BADGE: "完了",
		KEY_REST_CARD_DESCRIPTION: "機会の宝石 {current} → {result}",
		KEY_CAMPFIRE_INTRO_APPROACH: "近づくと、焚き火の炎が勢いよく燃え上がり始めた",
		KEY_CAMPFIRE_INTRO_UNUSUAL: "普通の焚き火ではないようだ",
		KEY_CAMPFIRE_REST_OPTION: "[休息する]",
		KEY_CAMPFIRE_REST_MONOLOGUE: "良い気をまとって戦いに臨めそうだ",
		KEY_CAMPFIRE_REST_MESSAGE: "次の戦闘開始時、気力が満タンの状態で始まります",
		KEY_CAMPFIRE_BANANA_OPTION: "[バナナを焼く]",
		KEY_CAMPFIRE_BANANA_COOK: "鞄からバナナを取り出し、串に刺して火であぶった",
		KEY_CAMPFIRE_BANANA_MASTER_NAME: "バナナの達人",
		KEY_CAMPFIRE_BANANA_MASTER_DESCRIPTION: "バナナを投げると2本のバナナが発射されます",
		KEY_CAMPFIRE_TAKE_OPTION: "[焚き火を持っていく]",
		KEY_CAMPFIRE_BANANA_REQUIRED: "バナナを1本以上所持している必要があります。",
		KEY_CAMPFIRE_BANANA_MASTER_OWNED: "すでにバナナの達人を習得しています。",
		KEY_CAMPFIRE_MARTIAL_SLOT_FULL: "新しい絶世武功を習得する空きがありません。",
		KEY_CAMPFIRE_ACTIVE_SLOT_FULL: "アクティブアイテム枠がいっぱいです。",
		KEY_CAMPFIRE_RUNTIME_UNAVAILABLE: "焚き火の力を処理できません。",
		KEY_CAMPFIRE_CHOICE_REQUIRED: "焚き火で一つ選ぶ必要があります。",
		KEY_CAMPFIRE_COMPLETED: "この焚き火ではすでに一つ選びました。",
		KEY_BALANCE_RECEIPT_MUHON: "武魂 {before} → {after}, {delta}",
		KEY_BALANCE_RECEIPT_GOLD: "金貨 {before} → {after}, {delta}",
		KEY_HOVER_CURRENT_RESULT: "現在 {current} → 結果 {result}",
		KEY_HOVER_TARGET_COST: "対象 {target} · 費用 {cost}",
		KEY_HOVER_REJECTION: "実行不可：{reason}",
		KEY_STATE_LISTED: "陳列中",
		KEY_STATE_OWNED: "獲得",
		KEY_STATE_EMPTY: "空き枠",
		KEY_BALANCE_GOLD: "金貨 {amount}",
		KEY_COST_GOLD: "{amount} 金貨",
		KEY_INSUFFICIENT_GOLD: "金貨が{required}必要、あと{shortfall}",
		KEY_SHOP_PURCHASED: "{name}を購入しました",
		KEY_TRAINING_STATS_TITLE: "プレイヤー能力値",
		KEY_TRAINING_MAXIMUM: "効果上限",
		KEY_TRAINING_TIMING_BADGE: "幸運判定幅 {width}% · 最大効果 +{effect}%",
		KEY_TRAINING_JUDGMENT_MAX_BADGE: "判定成功時は最大 {effect}",
		KEY_TRAINING_STORAGE_BADGE: "会心 +2枠、その他 +1枠",
		KEY_TRAINING_STORAGE_NODE_LIMIT: "収納術が登場する修練場では、一度だけ修練できます。",
		KEY_TRAINING_BASE_RECEIPT: "{applied} 適用",
		KEY_TRAINING_TIMING_PROMPT: "クリックして動く指針を止めてください。",
		KEY_TRAINING_TIMING_CANCELLED: "修練を中止しました。武魂は消費されません。",
		KEY_TRAINING_TIMING_CRITICAL: "会心の修練！",
		KEY_TRAINING_TIMING_GREAT: "見事な修練！",
		KEY_TRAINING_TIMING_BASE: "修練成功",
		KEY_TRAINING_TIMING_RESULT: "{judgment} {name} +{applied}",
		KEY_SAMJAEGAEMUN_WAIVER_RECEIPT: "三才開門発動！武魂費用を免除",
		"tower_ascent.node_modal.training.description": "身体を鍛え、基礎を磨きます。",
		"tower_ascent.node_modal.rest.title": "焚き火",
		"tower_ascent.node_modal.rest.description": "普通の焚き火ではないようだ",
	},
	LanguageSettings.LANGUAGE_SPANISH: {
		KEY_SPRING_CHOSIK_SWAP_TITLE: "Cambiar técnica",
		KEY_SPRING_CHOSIK_SWAP_NEW_LABEL: "Nueva técnica: {name}",
		KEY_SPRING_CHOSIK_SWAP_HINT: "Enter: elegir, Esc: cancelar",
		KEY_SCRIPTED_EVENT_TITLE: "Encuentro",
		KEY_SCRIPTED_EVENT_DESCRIPTION: "Alguien se dirige a ti.",
		KEY_QUESTION_TITLE: "Lugar misterioso",
		KEY_QUESTION_DESCRIPTION: "No se sabe qué aguarda aquí.",
		KEY_TAIJI_ELDER_TITLE: "Anciano del Taiji",
		KEY_TAIJI_ELDER_DESCRIPTION: "El Anciano del Taiji propone intercambiar artes marciales.",
		KEY_TAIJI_ELDER_DIALOGUE_AGE: "Ya he pasado de los ochenta años.",
		KEY_TAIJI_ELDER_DIALOGUE_HEIR: "No tengo discípulo ni descendiente que herede el arte de mi familia..",
		KEY_TAIJI_ELDER_DIALOGUE_EYES: "Al mirarte bien, veo inteligencia en tus ojos.",
		KEY_TAIJI_ELDER_DIALOGUE_TRUST: "Si eres tú .. quizá pueda confiarte mi arte.",
		KEY_TAIJI_ELDER_DIALOGUE_COST: "Pero pensándolo bien, regalarlo sin más sería una pena..",
		KEY_TAIJI_ELDER_DIALOGUE_REQUEST: "¿Puedes transferirme el '~' que aprendiste ? Es un arte que deseo aprender antes de morir ..",
		KEY_TAIJI_ELDER_QUESTION: "¿Quieres hacer el intercambio?",
		KEY_TAIJI_ELDER_ACCEPT: "Sí",
		KEY_TAIJI_ELDER_DECLINE: "No",
		KEY_TAIJI_ELDER_RESULT_ACCEPT: "Je, je.. Que te ayude en tu viaje..",
		KEY_TAIJI_ELDER_RESULT_DECLINE: "Qué pena.. Quería que sintieras la fuerza de este arte mítico ..",
		KEY_TAIJI_ELDER_UNAVAILABLE_SOURCE: "No tienes un arte marcial disponible para intercambiar.",
		KEY_TAIJI_ELDER_UNAVAILABLE_TARGET: "No hay un arte marcial mítico disponible para intercambiar.",
		KEY_TAIJI_ELDER_SOURCE_CARD_LABEL: "Mi arte marcial",
		KEY_TAIJI_ELDER_TARGET_CARD_LABEL: "Arte marcial del Anciano del Taiji",
		KEY_SHOP_CAPSULE: "Bolsa de la suerte",
		KEY_SHOP_CAPSULE_DESCRIPTION: "Abre la Bolsa de la suerte para recibir un objeto activo aleatorio.",
		KEY_SHOP_CAPSULE_RANK: "Suministro de la suerte",
		KEY_SHOP_OWNED_SALE_HINT: "Arrastra o haz clic derecho para vender al instante",
		KEY_SPRING_EXIT: "Abandonar el manantial",
		KEY_SPRING_BACK: "Volver",
		KEY_SPRING_FIRST_VISIT_PALM_DESCRIPTION: "No se sabe qué concederá la roca.",
		KEY_SPRING_FIRST_VISIT_PRAYER_DESCRIPTION: "La devoción eleva la energía.",
		KEY_SPRING_CARD_BADGE_SOUL: "Invocación",
		KEY_SPRING_CARD_BADGE_ENHANCE: "Activo · Mejora",
		KEY_SPRING_CARD_SOUL_DESCRIPTION: "Aprende Invocación y recibe a tu primer guardián.",
		KEY_SPRING_CARD_ENHANCE_DESCRIPTION: "Aplica la siguiente mejora al guardián activo.",
		KEY_SPRING_STATE_ACTIVE: "Activo",
		KEY_SPRING_STATE_ENHANCED: "Mejorado",
		KEY_REST_CARD_BADGE: "Recuperar",
		KEY_REST_CARD_COMPLETE_BADGE: "Completo",
		KEY_REST_CARD_DESCRIPTION: "Gemas de oportunidad {current} → {result}",
		KEY_CAMPFIRE_INTRO_APPROACH: "Al acercarte, la hoguera comienza a arder con fuerza",
		KEY_CAMPFIRE_INTRO_UNUSUAL: "No parece una hoguera corriente",
		KEY_CAMPFIRE_REST_OPTION: "[Descansar]",
		KEY_CAMPFIRE_REST_MONOLOGUE: "Siento que entraré en combate con energías renovadas",
		KEY_CAMPFIRE_REST_MESSAGE: "Al iniciar el próximo combate, el vigor estará al máximo",
		KEY_CAMPFIRE_BANANA_OPTION: "[Cocinar un plátano]",
		KEY_CAMPFIRE_BANANA_COOK: "Sacas un plátano de la bolsa, lo ensartas y lo calientas al fuego",
		KEY_CAMPFIRE_BANANA_MASTER_NAME: "Maestro del plátano",
		KEY_CAMPFIRE_BANANA_MASTER_DESCRIPTION: "Al lanzar un plátano, se disparan 2 plátanos",
		KEY_CAMPFIRE_TAKE_OPTION: "[Llevarse la hoguera]",
		KEY_CAMPFIRE_BANANA_REQUIRED: "Necesitas al menos 1 plátano.",
		KEY_CAMPFIRE_BANANA_MASTER_OWNED: "Ya has aprendido Maestro del plátano.",
		KEY_CAMPFIRE_MARTIAL_SLOT_FULL: "No hay espacio para otro arte marcial mítico.",
		KEY_CAMPFIRE_ACTIVE_SLOT_FULL: "Los espacios de objetos activos están llenos.",
		KEY_CAMPFIRE_RUNTIME_UNAVAILABLE: "No se puede resolver el poder de la hoguera.",
		KEY_CAMPFIRE_CHOICE_REQUIRED: "Debes elegir una opción en la hoguera.",
		KEY_CAMPFIRE_COMPLETED: "Ya elegiste una opción en esta hoguera.",
		KEY_BALANCE_RECEIPT_MUHON: "Alma marcial {before} → {after}, {delta}",
		KEY_BALANCE_RECEIPT_GOLD: "Oro {before} → {after}, {delta}",
		KEY_HOVER_CURRENT_RESULT: "Ahora {current} → Resultado {result}",
		KEY_HOVER_TARGET_COST: "Objetivo {target} · Coste {cost}",
		KEY_HOVER_REJECTION: "Bloqueado: {reason}",
		KEY_STATE_LISTED: "Expuesto",
		KEY_STATE_OWNED: "Obtenido",
		KEY_STATE_EMPTY: "Hueco vacío",
		KEY_BALANCE_GOLD: "Oro {amount}",
		KEY_COST_GOLD: "{amount} de oro",
		KEY_INSUFFICIENT_GOLD: "Se necesitan {required} de oro, faltan {shortfall}",
		KEY_SHOP_PURCHASED: "Compra completada: {name}",
		KEY_TRAINING_STATS_TITLE: "Estadísticas del jugador",
		KEY_TRAINING_MAXIMUM: "Límite de efecto",
		KEY_TRAINING_TIMING_BADGE: "Zona de suerte {width}% · Efecto máx. +{effect}%",
		KEY_TRAINING_JUDGMENT_MAX_BADGE: "Hasta {effect} al acertar el juicio",
		KEY_TRAINING_STORAGE_BADGE: "Perfecto +2 espacios, otros +1",
		KEY_TRAINING_STORAGE_NODE_LIMIT: "Solo puedes entrenar una vez en una sala donde aparezca el Entrenamiento de Almacenamiento.",
		KEY_TRAINING_BASE_RECEIPT: "Se aplicó {applied}",
		KEY_TRAINING_TIMING_PROMPT: "Haz clic para detener el marcador móvil.",
		KEY_TRAINING_TIMING_CANCELLED: "Entrenamiento cancelado. No se gastó alma marcial.",
		KEY_TRAINING_TIMING_CRITICAL: "¡Entrenamiento perfecto!",
		KEY_TRAINING_TIMING_GREAT: "¡Entrenamiento excelente!",
		KEY_TRAINING_TIMING_BASE: "Entrenamiento logrado",
		KEY_TRAINING_TIMING_RESULT: "{judgment} {name} +{applied}",
		KEY_SAMJAEGAEMUN_WAIVER_RECEIPT: "¡Tres Puertas del Destino activado! Coste de Muhon exento",
		"tower_ascent.node_modal.training.description": "Fortalece el cuerpo mediante el entrenamiento.",
		"tower_ascent.node_modal.rest.title": "Hoguera",
		"tower_ascent.node_modal.rest.description": "No parece una hoguera corriente",
	},
	LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL: {
		KEY_SPRING_CHOSIK_SWAP_TITLE: "Trocar técnica",
		KEY_SPRING_CHOSIK_SWAP_NEW_LABEL: "Nova técnica: {name}",
		KEY_SPRING_CHOSIK_SWAP_HINT: "Enter: escolher, Esc: cancelar",
		KEY_SCRIPTED_EVENT_TITLE: "Encontro",
		KEY_SCRIPTED_EVENT_DESCRIPTION: "Alguém fala com você.",
		KEY_QUESTION_TITLE: "Lugar misterioso",
		KEY_QUESTION_DESCRIPTION: "Não se sabe o que aguarda aqui.",
		KEY_TAIJI_ELDER_TITLE: "Ancião do Taiji",
		KEY_TAIJI_ELDER_DESCRIPTION: "O Ancião do Taiji propõe uma troca de artes marciais.",
		KEY_TAIJI_ELDER_DIALOGUE_AGE: "Já passei dos oitenta anos.",
		KEY_TAIJI_ELDER_DIALOGUE_HEIR: "Não tenho discípulo nem filho para herdar a arte da minha família..",
		KEY_TAIJI_ELDER_DIALOGUE_EYES: "Olhando bem, vejo inteligência em seus olhos.",
		KEY_TAIJI_ELDER_DIALOGUE_TRUST: "Se for você .. talvez eu possa confiar esta arte.",
		KEY_TAIJI_ELDER_DIALOGUE_COST: "Mas, pensando bem, seria uma pena entregá-la sem nada em troca..",
		KEY_TAIJI_ELDER_DIALOGUE_REQUEST: "Pode transferir para mim o '~' que aprendeu ? É uma arte que desejo aprender antes de morrer ..",
		KEY_TAIJI_ELDER_QUESTION: "Deseja fazer a troca?",
		KEY_TAIJI_ELDER_ACCEPT: "Sim",
		KEY_TAIJI_ELDER_DECLINE: "Não",
		KEY_TAIJI_ELDER_RESULT_ACCEPT: "He he.. Que isto ajude em sua jornada..",
		KEY_TAIJI_ELDER_RESULT_DECLINE: "Que pena.. Eu queria que sentisse a força desta arte mítica ..",
		KEY_TAIJI_ELDER_UNAVAILABLE_SOURCE: "Você não tem uma arte marcial disponível para trocar.",
		KEY_TAIJI_ELDER_UNAVAILABLE_TARGET: "Não há uma arte marcial mítica disponível para trocar.",
		KEY_TAIJI_ELDER_SOURCE_CARD_LABEL: "Minha arte marcial",
		KEY_TAIJI_ELDER_TARGET_CARD_LABEL: "Arte marcial do Ancião do Taiji",
		KEY_SHOP_CAPSULE: "Bolsa da Sorte",
		KEY_SHOP_CAPSULE_DESCRIPTION: "Abra a Bolsa da Sorte para receber um item ativo aleatório.",
		KEY_SHOP_CAPSULE_RANK: "Suprimento da Sorte",
		KEY_SHOP_OWNED_SALE_HINT: "Arraste ou clique com o botão direito para vender na hora",
		KEY_SPRING_EXIT: "Deixar a fonte",
		KEY_SPRING_BACK: "Voltar",
		KEY_SPRING_FIRST_VISIT_PALM_DESCRIPTION: "Não se sabe o que a rocha concederá.",
		KEY_SPRING_FIRST_VISIT_PRAYER_DESCRIPTION: "A devoção eleva a energia.",
		KEY_SPRING_CARD_BADGE_SOUL: "Invocação",
		KEY_SPRING_CARD_BADGE_ENHANCE: "Ativo · Reforço",
		KEY_SPRING_CARD_SOUL_DESCRIPTION: "Aprenda Invocação e receba seu primeiro guardião.",
		KEY_SPRING_CARD_ENHANCE_DESCRIPTION: "Aplique o próximo reforço ao guardião ativo.",
		KEY_SPRING_STATE_ACTIVE: "Ativo",
		KEY_SPRING_STATE_ENHANCED: "Reforçado",
		KEY_REST_CARD_BADGE: "Recuperar",
		KEY_REST_CARD_COMPLETE_BADGE: "Concluído",
		KEY_REST_CARD_DESCRIPTION: "Gemas de chance {current} → {result}",
		KEY_CAMPFIRE_INTRO_APPROACH: "Ao se aproximar, a fogueira começa a arder intensamente",
		KEY_CAMPFIRE_INTRO_UNUSUAL: "Esta não parece ser uma fogueira comum",
		KEY_CAMPFIRE_REST_OPTION: "[Descansar]",
		KEY_CAMPFIRE_REST_MONOLOGUE: "Sinto que entrarei na batalha com vigor renovado",
		KEY_CAMPFIRE_REST_MESSAGE: "Ao entrar na próxima batalha, o vigor estará cheio",
		KEY_CAMPFIRE_BANANA_OPTION: "[Cozinhar uma banana]",
		KEY_CAMPFIRE_BANANA_COOK: "Você tira uma banana da bolsa, espeta e aquece no fogo",
		KEY_CAMPFIRE_BANANA_MASTER_NAME: "Mestre da Banana",
		KEY_CAMPFIRE_BANANA_MASTER_DESCRIPTION: "Ao lançar uma banana, 2 bananas são disparadas",
		KEY_CAMPFIRE_TAKE_OPTION: "[Levar a fogueira]",
		KEY_CAMPFIRE_BANANA_REQUIRED: "Você precisa ter pelo menos 1 banana.",
		KEY_CAMPFIRE_BANANA_MASTER_OWNED: "Você já aprendeu Mestre da Banana.",
		KEY_CAMPFIRE_MARTIAL_SLOT_FULL: "Não há espaço para outra arte marcial mítica.",
		KEY_CAMPFIRE_ACTIVE_SLOT_FULL: "Os espaços de itens ativos estão cheios.",
		KEY_CAMPFIRE_RUNTIME_UNAVAILABLE: "Não foi possível resolver o poder da fogueira.",
		KEY_CAMPFIRE_CHOICE_REQUIRED: "Escolha uma opção na fogueira.",
		KEY_CAMPFIRE_COMPLETED: "Você já fez uma escolha nesta fogueira.",
		KEY_BALANCE_RECEIPT_MUHON: "Alma marcial {before} → {after}, {delta}",
		KEY_BALANCE_RECEIPT_GOLD: "Ouro {before} → {after}, {delta}",
		KEY_HOVER_CURRENT_RESULT: "Agora {current} → Resultado {result}",
		KEY_HOVER_TARGET_COST: "Alvo {target} · Custo {cost}",
		KEY_HOVER_REJECTION: "Bloqueado: {reason}",
		KEY_STATE_LISTED: "Em exposição",
		KEY_STATE_OWNED: "Obtido",
		KEY_STATE_EMPTY: "Espaço vazio",
		KEY_BALANCE_GOLD: "Ouro {amount}",
		KEY_COST_GOLD: "{amount} de ouro",
		KEY_INSUFFICIENT_GOLD: "Requer {required} de ouro, faltam {shortfall}",
		KEY_SHOP_PURCHASED: "Compra concluída: {name}",
		KEY_TRAINING_STATS_TITLE: "Atributos do jogador",
		KEY_TRAINING_MAXIMUM: "Limite do efeito",
		KEY_TRAINING_TIMING_BADGE: "Faixa de sorte {width}% · Efeito máx. +{effect}%",
		KEY_TRAINING_JUDGMENT_MAX_BADGE: "Até {effect} ao acertar o julgamento",
		KEY_TRAINING_STORAGE_BADGE: "Perfeito +2 espaços, outros +1",
		KEY_TRAINING_STORAGE_NODE_LIMIT: "Em uma sala onde apareça o Treino de Armazenamento, você só pode treinar uma vez.",
		KEY_TRAINING_BASE_RECEIPT: "{applied} aplicado",
		KEY_TRAINING_TIMING_PROMPT: "Clique para parar o marcador em movimento.",
		KEY_TRAINING_TIMING_CANCELLED: "Treino cancelado. Nenhuma alma marcial foi gasta.",
		KEY_TRAINING_TIMING_CRITICAL: "Treino perfeito!",
		KEY_TRAINING_TIMING_GREAT: "Treino excelente!",
		KEY_TRAINING_TIMING_BASE: "Treino concluído",
		KEY_TRAINING_TIMING_RESULT: "{judgment} {name} +{applied}",
		KEY_SAMJAEGAEMUN_WAIVER_RECEIPT: "Três Portões do Destino ativado! Custo de Muhon isento",
		"tower_ascent.node_modal.training.description": "Fortaleça o corpo por meio do treinamento.",
		"tower_ascent.node_modal.rest.title": "Fogueira",
		"tower_ascent.node_modal.rest.description": "Esta não parece ser uma fogueira comum",
	},
	LanguageSettings.LANGUAGE_RUSSIAN: {
		KEY_SPRING_CHOSIK_SWAP_TITLE: "Замена приёма",
		KEY_SPRING_CHOSIK_SWAP_NEW_LABEL: "Новый приём: {name}",
		KEY_SPRING_CHOSIK_SWAP_HINT: "Enter: выбрать, Esc: отмена",
		KEY_SCRIPTED_EVENT_TITLE: "Встреча",
		KEY_SCRIPTED_EVENT_DESCRIPTION: "Кто-то обращается к вам.",
		KEY_QUESTION_TITLE: "Таинственное место",
		KEY_QUESTION_DESCRIPTION: "Невозможно узнать, что здесь ожидает.",
		KEY_TAIJI_ELDER_TITLE: "Старец Тайцзи",
		KEY_TAIJI_ELDER_DESCRIPTION: "Старец Тайцзи предлагает обмен боевыми искусствами.",
		KEY_TAIJI_ELDER_DIALOGUE_AGE: "Мне уже больше восьмидесяти лет.",
		KEY_TAIJI_ELDER_DIALOGUE_HEIR: "У меня нет ни ученика, ни ребёнка, кому можно передать семейное искусство..",
		KEY_TAIJI_ELDER_DIALOGUE_EYES: "Приглядевшись, я вижу в твоих глазах мудрость.",
		KEY_TAIJI_ELDER_DIALOGUE_TRUST: "Тебе .. пожалуй, я мог бы доверить это искусство.",
		KEY_TAIJI_ELDER_DIALOGUE_COST: "Но если подумать, жаль отдавать его просто так..",
		KEY_TAIJI_ELDER_DIALOGUE_REQUEST: "Сможешь передать мне изученное тобой искусство '~' ? Я хочу освоить его до своей смерти ..",
		KEY_TAIJI_ELDER_QUESTION: "Обменяться?",
		KEY_TAIJI_ELDER_ACCEPT: "Да",
		KEY_TAIJI_ELDER_DECLINE: "Нет",
		KEY_TAIJI_ELDER_RESULT_ACCEPT: "Хе-хе.. Пусть оно поможет тебе в пути..",
		KEY_TAIJI_ELDER_RESULT_DECLINE: "Жаль.. Я хотел, чтобы ты ощутил силу этого мифического искусства ..",
		KEY_TAIJI_ELDER_UNAVAILABLE_SOURCE: "Нет изученного боевого искусства для обмена.",
		KEY_TAIJI_ELDER_UNAVAILABLE_TARGET: "Нет мифического боевого искусства для обмена.",
		KEY_TAIJI_ELDER_SOURCE_CARD_LABEL: "Моё боевое искусство",
		KEY_TAIJI_ELDER_TARGET_CARD_LABEL: "Боевое искусство Старца Тайцзи",
		KEY_SHOP_CAPSULE: "Мешочек удачи",
		KEY_SHOP_CAPSULE_DESCRIPTION: "Откройте Мешочек удачи, чтобы получить один случайный активный предмет.",
		KEY_SHOP_CAPSULE_RANK: "Счастливый припас",
		KEY_SHOP_OWNED_SALE_HINT: "Перетащите или щёлкните правой кнопкой, чтобы сразу продать",
		KEY_SPRING_EXIT: "Покинуть источник",
		KEY_SPRING_BACK: "Назад",
		KEY_SPRING_FIRST_VISIT_PALM_DESCRIPTION: "Неизвестно, что дарует камень.",
		KEY_SPRING_FIRST_VISIT_PRAYER_DESCRIPTION: "Искренняя молитва усиливает энергию.",
		KEY_SPRING_CARD_BADGE_SOUL: "Призыв духа",
		KEY_SPRING_CARD_BADGE_ENHANCE: "Активный · Усиление",
		KEY_SPRING_CARD_SOUL_DESCRIPTION: "Изучите призыв и встретьте первого хранителя.",
		KEY_SPRING_CARD_ENHANCE_DESCRIPTION: "Примените следующее усиление к активному хранителю.",
		KEY_SPRING_STATE_ACTIVE: "Активный",
		KEY_SPRING_STATE_ENHANCED: "Усилен",
		KEY_REST_CARD_BADGE: "Восстановить",
		KEY_REST_CARD_COMPLETE_BADGE: "Готово",
		KEY_REST_CARD_DESCRIPTION: "Камни шанса {current} → {result}",
		KEY_CAMPFIRE_INTRO_APPROACH: "Когда вы подходите ближе, костёр начинает ярко разгораться",
		KEY_CAMPFIRE_INTRO_UNUSUAL: "Похоже, это не обычный костёр",
		KEY_CAMPFIRE_REST_OPTION: "[Отдохнуть]",
		KEY_CAMPFIRE_REST_MONOLOGUE: "Кажется, я вступлю в бой с новыми силами",
		KEY_CAMPFIRE_REST_MESSAGE: "В начале следующего боя запас энергии будет полным",
		KEY_CAMPFIRE_BANANA_OPTION: "[Приготовить банан]",
		KEY_CAMPFIRE_BANANA_COOK: "Вы достаёте банан из сумки, нанизываете и греете над огнём",
		KEY_CAMPFIRE_BANANA_MASTER_NAME: "Мастер бананов",
		KEY_CAMPFIRE_BANANA_MASTER_DESCRIPTION: "При броске банана запускаются 2 банана",
		KEY_CAMPFIRE_TAKE_OPTION: "[Забрать костёр]",
		KEY_CAMPFIRE_BANANA_REQUIRED: "Нужен как минимум 1 банан.",
		KEY_CAMPFIRE_BANANA_MASTER_OWNED: "Вы уже изучили Мастера бананов.",
		KEY_CAMPFIRE_MARTIAL_SLOT_FULL: "Нет места для нового мифического боевого искусства.",
		KEY_CAMPFIRE_ACTIVE_SLOT_FULL: "Ячейки активных предметов заполнены.",
		KEY_CAMPFIRE_RUNTIME_UNAVAILABLE: "Не удалось применить силу костра.",
		KEY_CAMPFIRE_CHOICE_REQUIRED: "Выберите один вариант у костра.",
		KEY_CAMPFIRE_COMPLETED: "У этого костра выбор уже сделан.",
		KEY_BALANCE_RECEIPT_MUHON: "Душа боя {before} → {after}, {delta}",
		KEY_BALANCE_RECEIPT_GOLD: "Золото {before} → {after}, {delta}",
		KEY_HOVER_CURRENT_RESULT: "Сейчас {current} → Итог {result}",
		KEY_HOVER_TARGET_COST: "Цель {target} · Цена {cost}",
		KEY_HOVER_REJECTION: "Недоступно: {reason}",
		KEY_STATE_LISTED: "На витрине",
		KEY_STATE_OWNED: "Получено",
		KEY_STATE_EMPTY: "Пустое место",
		KEY_BALANCE_GOLD: "Золото: {amount}",
		KEY_COST_GOLD: "{amount} золота",
		KEY_INSUFFICIENT_GOLD: "Нужно {required} золота, не хватает {shortfall}",
		KEY_SHOP_PURCHASED: "Куплено: {name}",
		KEY_TRAINING_STATS_TITLE: "Характеристики игрока",
		KEY_TRAINING_MAXIMUM: "Предел эффекта",
		KEY_TRAINING_TIMING_BADGE: "Ширина удачи {width}% · Макс. эффект +{effect}%",
		KEY_TRAINING_JUDGMENT_MAX_BADGE: "До {effect} при успешной оценке",
		KEY_TRAINING_STORAGE_BADGE: "Идеально +2 ячейки, иначе +1",
		KEY_TRAINING_STORAGE_NODE_LIMIT: "В зале, где доступно Искусство Хранения, можно тренироваться только один раз.",
		KEY_TRAINING_BASE_RECEIPT: "Применено: {applied}",
		KEY_TRAINING_TIMING_PROMPT: "Нажмите, чтобы остановить бегущий маркер.",
		KEY_TRAINING_TIMING_CANCELLED: "Тренировка отменена. Душа боя не потрачена.",
		KEY_TRAINING_TIMING_CRITICAL: "Идеальная тренировка!",
		KEY_TRAINING_TIMING_GREAT: "Отличная тренировка!",
		KEY_TRAINING_TIMING_BASE: "Тренировка успешна",
		KEY_TRAINING_TIMING_RESULT: "{judgment} {name} +{applied}",
		KEY_SAMJAEGAEMUN_WAIVER_RECEIPT: "Трое Врат Судьбы активированы! Расход мухона отменён",
		"tower_ascent.node_modal.training.description": "Закаляйте тело упорными тренировками.",
		"tower_ascent.node_modal.rest.title": "Костёр",
		"tower_ascent.node_modal.rest.description": "Похоже, это не обычный костёр",
	},
}


static func text(key: String, values: Dictionary = {}) -> String:
	if key == KEY_CAMPFIRE_REST_OPTION and preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd").is_ember_rules_enabled():
		return "[%s]" % preload("res://scripts/tower_ascent/ember_localization.gd").text(1)
	var locale := LanguageSettings.get_language()
	var locale_text: Dictionary = TEXT_BY_LOCALE.get(locale, {})
	var fallback_text: Dictionary = TEXT_BY_LOCALE.get(LanguageSettings.LANGUAGE_KOREAN, {})
	var value := str(locale_text.get(key, fallback_text.get(key, key)))
	return value.format(values)


static func node_title(node_kind: String) -> String:
	return text(str(NODE_TITLE_KEYS.get(node_kind, NODE_TITLE_KEYS.common_shell)))


static func node_description(node_kind: String) -> String:
	return text(str(NODE_DESCRIPTION_KEYS.get(node_kind, NODE_DESCRIPTION_KEYS.common_shell)))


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

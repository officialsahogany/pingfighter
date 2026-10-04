extends RefCounted

# 보스 적중 예고 카드 판정 표 (득점의 손맛 실험 B6, 2026-09-29).
#
# "이번 보스 접촉에 실제로 발동할 준비된 타격 카드"를 카드 소유자의 발동 조건 그대로 읽는다. HUD 의 ready 만 보면
# 예고가 거짓말을 한다(1층은 채찍 활성·포승 단계를 무시하고, 산적은 잡기·막기를 무시하고, 비연·묵현은 접촉 순간에
# 얼음·스턴을 따로 본다). 그래서 카드마다 소유자의 순수 조회(is_ready·can_*·공개 필드)를 부른다.
#
# 규칙:
# - 순수 조회만 한다. consume_*·register_*·try_*·set_variant·_select_explicit_variant 는 부르지 않는다(상태를 바꾼다).
# - 확률 카드(7층 아카무 그림자분신·구름장막)는 뺀다. 준비돼도 접촉 순간 굴림으로 발동이 갈린다.
# - 파법호신결(BossSkillParryGate)이 켜져 있으면 막힐 카드는 무장하지 않는다. 막혀도 소유자는 쿨을 쓰지만 효과가 없다.
# - 보스 스턴은 여기서 따로 막지 않는다. 대부분의 타격 카드는 스턴 중에도 발동한다(스턴을 보는 카드는 비연·묵현뿐이고,
#   그 둘은 소유자의 boss_disabled 로 이미 걸러진다). 헬렐레 중인 보스가 공을 받아치면 카드가 나가므로 예고도 뜬다.
# - 우레 뇌고반격은 HUD 가 즉시 카드로 선언한다(실제로는 접촉 반응). 분류가 정해질 때까지 뺀다.
#
# 카드 조사(19장, 2026-09-29): D:/tmp/trip_2026_0929/scoring_feel_b/B6_counterplay.md.
# 소유자 필드·메서드 이름이 바뀌면 boss_hit_telegraph_smoke 의 "예고 = 실제 발동" 대조가 RED 가 된다.

const ParryGate := preload("res://scripts/stages/common/boss_skill_parry_gate.gd")
const EventCombatIdentity := preload("res://scripts/tower_ascent/tower_event_combat_identity.gd")

const CARD_WHIP := "whip"
const CARD_FAN_WIND := "fan_wind"
const CARD_ARREST_ROPE := "arrest_rope"
const CARD_SANJEOK_CLUB := "sanjeok_club_strike"
const CARD_WEB_TRAP := "web_trap"
const CARD_SPINNING_CLAW := "spinning_claw"
const CARD_SIZE_SHIFT := "size_shift"
const CARD_RABBIT := "rabbit_projectile"
const CARD_PSYCHO_BALL := "psycho_ball"
const CARD_COTTON_THROW := "cotton_throw"
const CARD_COTTON_BOMB := "cotton_bomb"
const CARD_DEADLY_HUG := "deadly_hug"
const CARD_HEART_BEAM := "heart_beam"
const CARD_MEDITATION := "meditation"
const CARD_GALE_STRIKE := "biyeon_gale_strike"
const CARD_INFERNO := "hongryun_inferno"
const CARD_TEMPERED_HIT := "mukhyeon_tempered_hit"

# 파법호신결이 막는 카드(소유자가 try_parry 를 부르는 카드). 거미줄·옥토비탄·면화폭뢰·명상은 막히지 않는다.
const PARRY_ELIGIBLE: Array[String] = [
	CARD_WHIP,
	CARD_FAN_WIND,
	CARD_ARREST_ROPE,
	CARD_SANJEOK_CLUB,
	CARD_SPINNING_CLAW,
	CARD_SIZE_SHIFT,
	CARD_PSYCHO_BALL,
	CARD_COTTON_THROW,
	CARD_DEADLY_HUG,
	CARD_HEART_BEAM,
	CARD_GALE_STRIKE,
	CARD_INFERNO,
	CARD_TEMPERED_HIT,
]


# 반환: 이번 보스 접촉에 발동할 카드 id, 없으면 "". context 는 효과 틱 문맥(현재 층·보스 변형·공 상태),
# deps 는 효과 deps(runtime_perk_state 로 파법호신결을 본다).
static func resolve_armed_card(context: Dictionary, registry: Object, deps: Dictionary = {}) -> String:
	if registry == null or not registry.has_method("get_cached_instance"):
		return ""
	var card := ""
	match int(context.get("current_stage", 1)):
		1:
			card = _stage1(context, deps, registry)
		2:
			card = _stage2(context, registry)
		3:
			card = _stage3(context, registry)
		4:
			card = _stage4(context, registry)
		5:
			card = _stage5(context, registry)
	if card.is_empty():
		return ""
	if card in PARRY_ELIGIBLE and ParryGate.is_active(context, deps):
		return ""
	return card


static func normalize_stage1_variant(value: Variant) -> String:
	var variant: String = str(value).strip_edges().to_lower()
	if variant in ["gaksi", "gaksital", "talkwangdae", "talchum"]:
		return "gaksi"
	if variant in ["podo", "pododaejang", "podo_daejang"]:
		return "podo"
	if variant == "sanjeok":
		return "sanjeok"
	return "dalji"


static func _stage1(context: Dictionary, deps: Dictionary, registry: Object) -> String:
	var variant := normalize_stage1_variant(context.get("stage1_boss_variant", deps.get("stage1_boss_variant", "dalji")))
	# 탑 산적은 1층 포도대장 자리를 빌린다. 소유자는 공이 30프레임 안에 들어오면 발동 조건(쿨·잡기·막기·회복)을 모두
	# 통과했을 때만 preparing(방망이 치켜들기)을 켠다. 그 판정을 그대로 쓴다.
	if EventCombatIdentity.skill_variant(registry, 1, variant) == "sanjeok":
		var sanjeok: Object = _peek(registry, "tower_sanjeok_combat_state")
		return CARD_SANJEOK_CLUB if sanjeok != null and bool(sanjeok.get("preparing")) else ""
	# 1층 소유자의 can_activate 는 문맥의 stage1_boss_variant 로 변형을 본다. 효과 문맥에 키가 없을 수 있어 채워 넘긴다.
	var owner_context := {"current_stage": 1, "stage1_boss_variant": variant}
	match variant:
		"gaksi":
			var gaksi_cooldown: Object = _peek(registry, "stage1_gaksital_boss_skill_cooldown_state")
			var fan_wind: Object = _peek(registry, "stage1_gaksital_fan_wind_skill_state")
			if gaksi_cooldown != null and fan_wind != null and _ask(gaksi_cooldown, "is_ready", [CARD_FAN_WIND]) and _ask(fan_wind, "can_activate", [owner_context]):
				return CARD_FAN_WIND
		"podo":
			var podo_cooldown: Object = _peek(registry, "stage1_pododaejang_boss_skill_cooldown_state")
			var rope: Object = _peek(registry, "stage1_pododaejang_arrest_rope_skill_state")
			if podo_cooldown != null and rope != null and _ask(podo_cooldown, "is_ready", [CARD_ARREST_ROPE]) and _ask(rope, "can_activate", [owner_context]):
				return CARD_ARREST_ROPE
		_:
			var dalji_cooldown: Object = _peek(registry, "stage1_dalji_boss_skill_cooldown_state")
			var whip: Object = _peek(registry, "stage1_dalji_whip_skill_state")
			# 채찍 소유자의 _can_activate(): 활성·해제 중·해제 뒤 경직이 아닐 때. 활성 중 접촉은 채찍을 끝낸다.
			if (
				dalji_cooldown != null
				and whip != null
				and _ask(dalji_cooldown, "is_ready", [CARD_WHIP])
				and not bool(whip.get("active"))
				and not bool(whip.get("deactivation_active"))
				and float(whip.get("post_stun_timer_frames")) <= 0.0
			):
				return CARD_WHIP
	return ""


static func _stage2(context: Dictionary, registry: Object) -> String:
	var router: Object = _peek(registry, "stage2_boss_skill_state")
	if router == null or router.get("active_variant") == null:
		return ""
	var molewang: Object = router.get("molewang_state")
	match str(router.get("active_variant")):
		"arachne":
			# 라우터는 지굴왕이 아직 보스 패들을 쥐고 있으면 다른 변형의 접촉을 받지 않는다.
			if molewang != null and _ask(molewang, "has_scripted_boss_ownership", [], true):
				return ""
			var arachne: Object = router.get("arachne_state")
			return CARD_WEB_TRAP if _ask(arachne, "can_activate_web_trap") else ""
		"molewang":
			return CARD_SPINNING_CLAW if _ask(molewang, "can_activate_spinning_claw") else ""
	# 청령귀(기본)·탑 원숭이는 즉시 카드만 있다.
	return ""


static func _stage3(context: Dictionary, registry: Object) -> String:
	var router: Object = _peek(registry, "stage3_boss_skill_state")
	if router == null or router.get("active_variant") == null:
		return ""
	match str(router.get("active_variant")):
		"alice":
			# 한 접촉에 한 장, 여의변화가 먼저(stage3_alice_boss_state._get_next_hit_skill_id).
			var alice: Object = router.get("alice_state")
			if alice == null:
				return ""
			if _ask(alice, "can_trigger_size_shift"):
				return CARD_SIZE_SHIFT
			if _ask(alice, "can_trigger_rabbit_projectile"):
				return CARD_RABBIT
			return ""
		"teddy_bear":
			# 한 접촉에 한 장, 면운산화 → 면화폭뢰 → 사혼포옹 → 심광충파 순(stage3_teddy_bear_boss_state._get_next_hit_skill_id).
			var teddy: Object = router.get("teddy_bear_state")
			if teddy == null:
				return ""
			if _ask(teddy, "can_trigger_cotton_throw"):
				return CARD_COTTON_THROW
			if _ask(teddy, "can_trigger_cotton_bomb"):
				return CARD_COTTON_BOMB
			if _ask(teddy, "can_trigger_deadly_hug"):
				return CARD_DEADLY_HUG
			if _ask(teddy, "can_trigger_heart_beam"):
				return CARD_HEART_BEAM
			return ""
	# 연묘(기본): 환구전이. 접촉 판정과 같은 식(stage3_psychoball_state.can_trigger)을 같은 문맥으로 부른다.
	var psycho: Object = router.get("_psychoball_state")
	var psycho_context := {
		"current_stage": 3,
		"ball_active": bool(context.get("ball_active", true)),
		"waiting_for_serve": bool(context.get("waiting_for_serve", false)),
	}
	return CARD_PSYCHO_BALL if _ask(psycho, "can_trigger", [psycho_context, bool(router.get("kuromi_awakening"))]) else ""


static func _stage4(context: Dictionary, registry: Object) -> String:
	var router: Object = _peek(registry, "stage4_ponk_skill_state")
	if router == null or router.get("variant") == null:
		return ""
	match str(router.get("variant")):
		"biyeon":
			var biyeon: Object = router.get("biyeon")
			if (
				biyeon != null
				and bool(biyeon.get("collision_enabled"))
				and not bool(biyeon.get("_cooldowns_paused"))
				and float(biyeon.get("slash_cooldown")) <= 0.0
				and not _ask(biyeon, "is_frozen", [context], true)
				and not _ask(biyeon, "boss_disabled", [context], true)
			):
				return CARD_GALE_STRIKE
			return ""
		"ure":
			return ""
	# 퐁크(기본): 위빠사나 명상. 조율기의 접촉 판정(자기장·명상 중이 아니고 쿨 0, 인왕 문맥 제외).
	if _is_inwang_context(context):
		return ""
	if bool(router.get("magnetic_active")) or bool(router.get("meditation_active")):
		return ""
	return CARD_MEDITATION if float(router.get("meditation_cooldown_seconds")) <= 0.0 else ""


static func _stage5(context: Dictionary, registry: Object) -> String:
	var router: Object = _peek(registry, "stage5_hongryun_state")
	if router == null or router.get("variant") == null:
		return ""
	match str(router.get("variant")):
		"mukhyeon":
			var mukhyeon: Object = router.get("mukhyeon")
			if (
				mukhyeon != null
				and bool(mukhyeon.get("collision_enabled"))
				and not bool(mukhyeon.get("cooldowns_paused"))
				and float(mukhyeon.get("charge_cooldown")) <= 0.0
				and not _ask(mukhyeon, "is_frozen", [context], true)
				and not _ask(mukhyeon, "boss_disabled", [context], true)
			):
				return CARD_TEMPERED_HIT
			return ""
		"danhong":
			return ""
	return CARD_INFERNO if _ask(router, "is_inferno_ready") and not _ask(router, "is_inferno_active", [], true) else ""


# stage4_ponk_runtime_coordinator._is_inwang_context 와 같은 판정(인왕 문맥에서는 명상을 쓰지 않는다).
static func _is_inwang_context(context: Dictionary) -> bool:
	if bool(context.get("stage4_is_inwang", false)):
		return true
	for key in ["current_boss_name", "boss_name", "stage4_boss_name", "stage4_current_boss"]:
		var value := str(context.get(key, "")).strip_edges().to_lower()
		if value == "인왕" or value == "inwang":
			return true
	return false


# 소유자 조회 한 번. 메서드가 없으면(가짜 소유자·다른 판) fallback 을 돌려준다. 막는 조건(얼음·스턴·패들 점유·
# 발동 중)은 fallback true 로 물어, 확인할 수 없으면 예고하지 않는 쪽으로 기운다.
static func _ask(owner: Object, method: String, args: Array = [], fallback: bool = false) -> bool:
	if owner == null or not owner.has_method(method):
		return fallback
	return bool(owner.callv(method, args))


# 캐시된 인스턴스만 본다(예고가 소유자를 새로 만들지 않는다).
static func _peek(registry: Object, key: String) -> Object:
	return registry.get_cached_instance(key) as Object

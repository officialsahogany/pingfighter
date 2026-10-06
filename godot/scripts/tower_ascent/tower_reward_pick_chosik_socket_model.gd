extends RefCounted

# 보상 화면 초식 소켓 강화(초식 모드)의 모달 카드 모델. 소켓 상태는 읽기만 하고, 그리기는
# 무공 강화 모달 렌더러가 같은 카드 규격으로 한다(UI-005).
# 초식구슬 툴팁(전투·보상 화면)의 소켓 표시도 여기서 만든다(build_tooltip_summary): 카드와 같은 문구·수치.
# 기획 정본: docs/chosik_socket_upgrade_design.md §3.3(흐름)·§3.8(5단 완성 보상)·§5.3(툴팁)·§7(선풍각).

const ChosikSocketCatalog := preload("res://scripts/characters/chosik_socket_catalog.gd")
const ChosikSocketLocalization := preload("res://scripts/characters/chosik_socket_localization.gd")
const PerkFusionByproductCatalog := preload("res://scripts/characters/perk_fusion_byproduct_catalog.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const PHASE_BRANCH_PICK := "branch_pick"
const PHASE_COMPARE := "compare"
const PHASE_COMPLETION := "completion"
const PHASE_MAXED := "maxed"
# 툴팁 소켓 줄의 종류(색이 다르다): 종파 효과 / 고른 완성 보상 / 아직 고르지 않은 완성 보상.
const TOOLTIP_ROW_EFFECT := "effect"
const TOOLTIP_ROW_COMPLETION := "completion"
const TOOLTIP_ROW_PENDING := "pending"
# 완성 보상 상승무공 후보에서 뺀다. 합일 안정화는 다음 합일 1회에 소모되고, 한계 돌파는 합일 재료
# 무공에 묶여 있어 초식 기록에 붙이면 효과가 성립하지 않는다.
const COMPLETION_EXCLUDED_BYPRODUCT_IDS: Array[String] = ["core_stabilize", "limit_break"]


static func resolve_phase(state: Object, skill_id: String) -> String:
	if state == null or not ChosikSocketCatalog.is_supported_skill(skill_id):
		return ""
	if int(state.call("get_tier", skill_id)) <= ChosikSocketCatalog.MIN_TIER:
		return PHASE_BRANCH_PICK
	if bool(state.call("needs_completion_choice", skill_id)):
		return PHASE_COMPLETION
	if bool(state.call("is_max_tier", skill_id)):
		return PHASE_MAXED
	return PHASE_COMPARE


# 종파별 표시 항목: [값 키, 문구 키, 늘어난 값 문구 키(비면 언어 공통 "(▲n%)")].
const SEOMYEONG_ROW_ITEMS := [
	["precision", "effect_precision", ""],
	["speed", "effect_speed", ""],
	["prep", "effect_prep", ""],
]
const YEOMAM_ROW_ITEMS := [
	["stagger", "effect_stagger", "delta_pp"],
	["knockback", "effect_knockback", ""],
]


# 한 단의 효과 줄(카드 본문 한 줄 = 한 항목, {text, delta}). previous_tier 를 주면(같은 종파) 늘어난 값을
# "(▲n%)" 로 붙인다(경직은 %p). 5단은 4단 값에 완성 안내를 붙이고, 완성 보상을 이미 골랐으면 뺀다.
static func build_tier_stat_rows(
	branch: String,
	tier: int,
	effect_mult: float = 1.0,
	previous_tier: int = -1,
	include_completion_hint: bool = true
) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if tier <= ChosikSocketCatalog.MIN_TIER or branch.is_empty():
		rows.append({"text": ChosikSocketLocalization.text("effect_none"), "delta": ""})
		return rows
	var values := _display_values(branch, tier, effect_mult)
	var previous := _display_values(branch, previous_tier, effect_mult)
	for item: Array in _row_items(branch):
		var key := str(item[0])
		var value := int(values.get(key, 0))
		var delta := ""
		if previous_tier >= ChosikSocketCatalog.MIN_TIER:
			var gained := value - int(previous.get(key, 0))
			if gained > 0:
				var delta_key := str(item[2])
				delta = (
					ChosikSocketLocalization.text(delta_key, {"value": gained})
					if not delta_key.is_empty()
					else "(▲%d%%)" % gained
				)
		rows.append({"text": ChosikSocketLocalization.text(str(item[1]), {"value": value}), "delta": delta})
	if tier >= ChosikSocketCatalog.MAX_TIER and include_completion_hint:
		rows.append({"text": ChosikSocketLocalization.text("completion_hint"), "delta": ""})
	return rows


# 문구만 필요한 곳(설명 문자열·시험)용.
static func build_tier_rows(branch: String, tier: int, effect_mult: float = 1.0) -> Array[String]:
	var texts: Array[String] = []
	for row: Dictionary in build_tier_stat_rows(branch, tier, effect_mult):
		texts.append(str(row.get("text", "")))
	return texts


static func _display_values(branch: String, tier: int, effect_mult: float) -> Dictionary:
	if tier <= ChosikSocketCatalog.MIN_TIER:
		return {}
	if branch == ChosikSocketCatalog.BRANCH_SEOMYEONG:
		return ChosikSocketCatalog.get_seomyeong_display_values(tier, effect_mult)
	if branch == ChosikSocketCatalog.BRANCH_YEOMAM:
		return ChosikSocketCatalog.get_yeomam_display_values(tier, effect_mult)
	return {}


static func _row_items(branch: String) -> Array:
	if branch == ChosikSocketCatalog.BRANCH_SEOMYEONG:
		return SEOMYEONG_ROW_ITEMS
	if branch == ChosikSocketCatalog.BRANCH_YEOMAM:
		return YEOMAM_ROW_ITEMS
	return []


# 종파 선택 카드 본문: 2·3·4단 값을 "10/23/40" 처럼 한 줄에 모은다.
static func build_branch_summary_rows(branch: String) -> Array[String]:
	var rows: Array[String] = []
	var tiers: Array[int] = [2, 3, 4]
	if branch == ChosikSocketCatalog.BRANCH_SEOMYEONG:
		var precision: Array[String] = []
		var speed: Array[String] = []
		var prep: Array[String] = []
		for tier in tiers:
			var values: Dictionary = ChosikSocketCatalog.get_seomyeong_display_values(tier)
			precision.append(str(int(values.get("precision", 0))))
			speed.append(str(int(values.get("speed", 0))))
			prep.append(str(int(values.get("prep", 0))))
		rows.append(ChosikSocketLocalization.text("effect_precision", {"value": "/".join(precision)}))
		rows.append(ChosikSocketLocalization.text("effect_speed", {"value": "/".join(speed)}))
		rows.append(ChosikSocketLocalization.text("effect_prep", {"value": "/".join(prep)}))
	elif branch == ChosikSocketCatalog.BRANCH_YEOMAM:
		var stagger: Array[String] = []
		var knockback: Array[String] = []
		for tier in tiers:
			var values: Dictionary = ChosikSocketCatalog.get_yeomam_display_values(tier)
			stagger.append(str(int(values.get("stagger", 0))))
			knockback.append(str(int(values.get("knockback", 0))))
		rows.append(ChosikSocketLocalization.text("effect_stagger", {"value": "/".join(stagger)}))
		rows.append(ChosikSocketLocalization.text("effect_knockback", {"value": "/".join(knockback)}))
	rows.append(ChosikSocketLocalization.text("tier_values_hint"))
	rows.append(ChosikSocketLocalization.text("completion_hint"))
	return rows


# 카드의 choice 부분. 아이콘은 종파 색으로 물들이고(곱셈 색), 소켓은 lit 칸까지 켠다.
static func build_skill_choice(
	skill_id: String,
	skill_name: String,
	tier: int,
	branch: String,
	icon_path: String,
	lit_override: int = -1
) -> Dictionary:
	var lit := ChosikSocketCatalog.get_filled_socket_count(tier) if lit_override < 0 else lit_override
	return {
		"id": skill_id,
		"icon_id": skill_id,
		"name": skill_name,
		"character_restriction": ChosikSocketCatalog.get_character_for_skill(skill_id),
		"max_level": ChosikSocketCatalog.MAX_TIER,
		"current_level": maxi(0, tier - 1),
		"next_level": tier,
		"level": tier,
		"chosik_socket_tier": tier,
		"chosik_socket_branch": branch,
		"icon_tint": ChosikSocketCatalog.get_icon_tint(branch, tier),
		"chosik_sockets": {
			"uvs": ChosikSocketCatalog.get_socket_uvs(skill_id, icon_path),
			"lit": lit,
			"glow": ChosikSocketCatalog.get_socket_glow_color(branch),
		},
	}


# 단계 카드(비교·모든 단계·5단 완성 뒤 보기). role 은 무공 강화 모달과 같다("current"·"next"·"level").
static func build_skill_card(
	skill_id: String,
	skill_name: String,
	tier: int,
	branch: String,
	completion: Dictionary,
	icon_path: String,
	role: String,
	previous_tier: int = -1
) -> Dictionary:
	var effect_mult := ChosikSocketCatalog.get_branch_effect_mult(completion)
	var stat_rows := build_tier_stat_rows(branch, tier, effect_mult, previous_tier, completion.is_empty())
	var reward_name := get_completion_reward_name(completion, skill_name, branch)
	if not reward_name.is_empty():
		stat_rows.append({"text": ChosikSocketLocalization.text("completion_owned", {"reward": reward_name}), "delta": ""})
	var texts: Array[String] = []
	for row: Dictionary in stat_rows:
		texts.append(str(row.get("text", "")))
	var description := "\n".join(texts)
	var choice := build_skill_choice(skill_id, skill_name, tier, branch, icon_path)
	choice["description"] = description
	return {
		"choice": choice,
		"role": role,
		"base_level": tier,
		"display_level": tier,
		"description": description,
		# 늘어난 값은 stat_rows 가 직접 싣는다(%p 단위 보존). 렌더러는 stat_rows 를 먼저 읽는다.
		"stat_rows": stat_rows,
		"previous_description": "",
		"cool_tone": role == "next",
		"is_current_level": role == "current",
		"chosik_socket_tier": tier,
		"chosik_socket_branch": branch,
	}


# 종파 선택 카드: 이름판은 종파 이름, 단 줄은 한 줄 성격, 그림은 5단까지 물든 미리보기.
# 화면은 무공 카드 틀이 아니라 chosik_socket_branch_pick_renderer 가 branch_pick 으로 그린다(위 큰 그림, 아래 설명).
# 그림에는 소켓 구슬을 박지 않는다(사용자 2026-10-06 "그림안에 박힌 구슬 4개는 없애줘").
static func build_branch_card(
	skill_id: String,
	branch: String,
	icon_path: String
) -> Dictionary:
	var choice := build_skill_choice(
		skill_id,
		ChosikSocketLocalization.branch_name(branch),
		ChosikSocketCatalog.MAX_TIER,
		branch,
		icon_path
	)
	choice.erase("chosik_sockets")
	choice["level_text"] = ChosikSocketLocalization.branch_identity(branch)
	var summary_rows := build_branch_summary_rows(branch)
	var description := "\n".join(summary_rows)
	choice["description"] = description
	return {
		"branch_pick": {
			"branch": branch,
			"icon_id": skill_id,
			"name": ChosikSocketLocalization.branch_name(branch),
			"identity": ChosikSocketLocalization.branch_identity(branch),
			"rows": summary_rows,
			"accent": ChosikSocketCatalog.get_socket_glow_color(branch),
			"plate_color": ChosikSocketCatalog.get_branch_plate_color(branch),
			"tint": ChosikSocketCatalog.get_icon_tint(branch, ChosikSocketCatalog.MAX_TIER),
			"art_region": ChosikSocketCatalog.get_branch_art_region(skill_id, icon_path),
		},
		"choice": choice,
		"role": "branch",
		"base_level": ChosikSocketCatalog.MIN_TIER + 1,
		"display_level": ChosikSocketCatalog.MIN_TIER + 1,
		"description": description,
		"previous_description": "",
		"cool_tone": false,
		"is_current_level": false,
		"chosik_branch": branch,
	}


# 5단 완성 보상 카드. 상승무공은 합일 부산물과 같은 이름·설명·그림을 쓴다.
static func build_completion_card(
	reward: Dictionary,
	skill_id: String,
	skill_name: String,
	branch: String,
	icon_path: String
) -> Dictionary:
	var kind := str(reward.get("kind", ""))
	var reward_id := str(reward.get("id", ""))
	var choice: Dictionary = {}
	var description := ""
	if kind == ChosikSocketCatalog.COMPLETION_KIND_BYPRODUCT:
		var data := _byproduct_data(reward_id)
		description = LanguageSettings.translate_text(str(data.get("detail", "")))
		choice = {
			"id": reward_id,
			"icon_id": reward_id,
			"name": LanguageSettings.translate_text(str(data.get("name", reward_id))),
			"level_text": ChosikSocketLocalization.text("completion_byproduct_tag"),
			"max_level": 1,
			"next_level": 1,
			"description": description,
		}
	else:
		description = get_completion_reward_name(reward, skill_name, branch)
		choice = build_skill_choice(skill_id, skill_name, ChosikSocketCatalog.MAX_TIER, branch, icon_path)
		choice["level_text"] = ChosikSocketLocalization.text("completion_option_tag")
		choice["description"] = description
	return {
		"choice": choice,
		"role": "completion",
		"base_level": ChosikSocketCatalog.MAX_TIER,
		"display_level": ChosikSocketCatalog.MAX_TIER,
		"description": description,
		"previous_description": "",
		"cool_tone": false,
		"is_current_level": false,
		"completion_reward": {"kind": kind, "id": reward_id},
	}


static func get_completion_reward_name(completion: Dictionary, skill_name: String, branch: String) -> String:
	var kind := str(completion.get("kind", ""))
	var reward_id := str(completion.get("id", ""))
	if reward_id.is_empty():
		return ""
	if kind == ChosikSocketCatalog.COMPLETION_KIND_BYPRODUCT:
		return LanguageSettings.translate_text(str(_byproduct_data(reward_id).get("name", reward_id)))
	if kind == ChosikSocketCatalog.COMPLETION_KIND_OPTION and ChosikSocketCatalog.is_option_id(reward_id):
		return ChosikSocketLocalization.text(reward_id, {
			"skill": skill_name,
			"branch": ChosikSocketLocalization.branch_name(branch),
		})
	return ""


# 초식구슬 툴팁의 소켓 표시(§5.3). 종파를 고른 2단부터만 내용이 있다(1단은 {}).
# rows = 지금 단의 종파 효과(완성 옵션 "종파 효과 강화"를 곱한 값) + 완성 보상 한 줄(고른 것 또는 고르라는 안내).
# 그리기마다 부르므로 상태를 읽기만 하고 캐시·인스턴스를 만들지 않는다.
static func build_tooltip_summary(state: Object, skill_id: String, skill_name: String) -> Dictionary:
	if state == null or not ChosikSocketCatalog.is_supported_skill(skill_id):
		return {}
	var tier := int(state.call("get_tier", skill_id))
	var branch := str(state.call("get_branch", skill_id))
	if tier <= ChosikSocketCatalog.MIN_TIER or branch.is_empty():
		return {}
	var completion_value: Variant = state.call("get_completion", skill_id)
	var completion: Dictionary = completion_value if completion_value is Dictionary else {}
	var rows: Array[Dictionary] = []
	for row: Dictionary in build_tier_stat_rows(
		branch,
		tier,
		ChosikSocketCatalog.get_branch_effect_mult(completion),
		-1,
		false
	):
		rows.append({"text": str(row.get("text", "")), "kind": TOOLTIP_ROW_EFFECT})
	var reward_name := get_completion_reward_name(completion, skill_name, branch)
	if not reward_name.is_empty():
		rows.append({
			"text": ChosikSocketLocalization.text("completion_owned", {"reward": reward_name}),
			"kind": TOOLTIP_ROW_COMPLETION,
		})
	elif bool(state.call("needs_completion_choice", skill_id)):
		rows.append({"text": ChosikSocketLocalization.text("completion_pending"), "kind": TOOLTIP_ROW_PENDING})
	var branch_name := ChosikSocketLocalization.branch_name(branch)
	return {
		"skill_id": skill_id,
		"tier": tier,
		"branch": branch,
		"title": ChosikSocketLocalization.text("tier_branch_label", {
			"skill": skill_name,
			"branch": branch_name,
			"tier": tier,
		}),
		"branch_tier": ChosikSocketLocalization.text("branch_tier_label", {"branch": branch_name, "tier": tier}),
		"accent": ChosikSocketCatalog.get_socket_glow_color(branch),
		"rows": rows,
	}


# 5단 완성 보상 세 장: 상승무공 2장(보유 제외) + 초식 강화 옵션 1장. 상승무공 후보가 모자라면 옵션으로
# 채운다(§3.8). seed_key 가 같으면 같은 세 장이 나온다(다시 불러와도 바뀌지 않음).
static func roll_completion_offer(
	owned_byproduct_ids: Array,
	perk_conversion_enabled: bool,
	seed_key: String
) -> Array[Dictionary]:
	var catalog := PerkFusionByproductCatalog.new()
	var pool: Array[String] = []
	for byproduct_id: String in catalog.get_contextual_pool(owned_byproduct_ids, [], perk_conversion_enabled):
		if byproduct_id in COMPLETION_EXCLUDED_BYPRODUCT_IDS or not catalog.is_runtime_enabled(byproduct_id):
			continue
		pool.append(byproduct_id)
	_shuffle_strings(pool, _rng_for(seed_key, "byproducts"))
	var options: Array[String] = []
	for option_id: Variant in ChosikSocketCatalog.OPTION_IDS:
		options.append(str(option_id))
	_shuffle_strings(options, _rng_for(seed_key, "options"))
	var cards: Array[Dictionary] = []
	for index in range(mini(ChosikSocketCatalog.COMPLETION_BYPRODUCT_CARD_COUNT, pool.size())):
		cards.append({"kind": ChosikSocketCatalog.COMPLETION_KIND_BYPRODUCT, "id": pool[index]})
	var option_index := 0
	while cards.size() < ChosikSocketCatalog.COMPLETION_CARD_COUNT and option_index < options.size():
		cards.append({"kind": ChosikSocketCatalog.COMPLETION_KIND_OPTION, "id": options[option_index]})
		option_index += 1
	return cards


# 그리기마다 모델을 다시 만들므로 카탈로그 인스턴스를 만들지 않고 상수 표를 바로 읽는다.
static func _byproduct_data(byproduct_id: String) -> Dictionary:
	var value: Variant = PerkFusionByproductCatalog.DATA.get(byproduct_id.strip_edges(), {})
	return value if value is Dictionary else {}


static func _rng_for(seed_key: String, domain: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash("%s:chosik_completion:%s" % [seed_key, domain]))
	return rng


static func _shuffle_strings(values: Array[String], rng: RandomNumberGenerator) -> void:
	for index in range(values.size() - 1, 0, -1):
		var swap_index := rng.randi_range(0, index)
		var held := values[index]
		values[index] = values[swap_index]
		values[swap_index] = held

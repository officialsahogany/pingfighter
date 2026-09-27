extends RefCounted

# 소켓 상태 → 초식별 실제 수치. 핫패스에서 부르므로 할당을 줄이고, 발동·적중 같은
# 사건 시점에만 호출한다(매 프레임 호출 금지).

const ChosikSocketCatalog := preload("res://scripts/characters/chosik_socket_catalog.gd")


static func get_state(runtime_perk_state: Object) -> Object:
	if runtime_perk_state == null or not runtime_perk_state.has_method("get_chosik_socket_state"):
		return null
	return runtime_perk_state.get_chosik_socket_state()


static func get_state_from_deps(deps: Dictionary) -> Object:
	return get_state(deps.get("runtime_perk_state", null))


# 이 초식이 소켓 강화로 움직이는지. 기능이 켜져 있고 상태가 있으면 1단(소켓 0)이어도 true 다.
# true 인 초식은 옛 심법(예: 천각심법) 대신 소켓 값만 읽는다.
static func is_socket_driven(state: Object, skill_id: String) -> bool:
	return state != null and ChosikSocketCatalog.is_supported_skill(skill_id)


static func build_profile(state: Object, skill_id: String) -> Dictionary:
	if not is_socket_driven(state, skill_id):
		return {"active": false}
	var tier: int = int(state.get_tier(skill_id))
	var branch: String = str(state.get_branch(skill_id))
	var completion: Dictionary = state.get_completion(skill_id)
	var effect_mult: float = ChosikSocketCatalog.get_branch_effect_mult(completion)
	var profile := {
		"active": true,
		"skill_id": skill_id,
		"tier": tier,
		"branch": branch,
		"aim_gain": 0.0,
		"hit_speed_bonus": 0.0,
		"prep_mult": 1.0,
		"knockback_chance_pct": 0,
		"knockback_fixed_pct": 0,
		"read_bonus": 0.0,
		"cooldown_mult": 1.0,
		"gauge_cost_reduction": 0.0,
	}
	if branch == ChosikSocketCatalog.BRANCH_SEOMYEONG:
		profile["aim_gain"] = ChosikSocketCatalog.get_seomyeong_aim_gain(tier, effect_mult)
		profile["hit_speed_bonus"] = ChosikSocketCatalog.get_seomyeong_hit_speed_bonus(tier, effect_mult)
		profile["prep_mult"] = maxf(0.1, 1.0 - ChosikSocketCatalog.get_seomyeong_prep_reduction(tier, effect_mult))
	elif branch == ChosikSocketCatalog.BRANCH_YEOMAM:
		var chance := ChosikSocketCatalog.get_yeomam_knockback_chance_pct(tier, effect_mult)
		profile["knockback_chance_pct"] = chance
		profile["knockback_fixed_pct"] = ChosikSocketCatalog.YEOMAM_GUARD_FIRE_KNOCKBACK_PCT if chance > 0 else 0
		profile["read_bonus"] = ChosikSocketCatalog.get_yeomam_read_bonus(tier, effect_mult)
	if str(completion.get("kind", "")) == ChosikSocketCatalog.COMPLETION_KIND_OPTION:
		match str(completion.get("id", "")):
			ChosikSocketCatalog.OPTION_COOLDOWN:
				profile["cooldown_mult"] = ChosikSocketCatalog.OPTION_COOLDOWN_MULT
			ChosikSocketCatalog.OPTION_GAUGE_COST:
				profile["gauge_cost_reduction"] = ChosikSocketCatalog.OPTION_GAUGE_COST_REDUCTION
	return profile


# HUD·카드 아이콘에 곱할 초식별 색(2단 이상만). 호출자가 revision 으로 캐시한다.
static func build_icon_tints(state: Object, character: String) -> Dictionary:
	var tints: Dictionary = {}
	if state == null:
		return tints
	for skill_id: String in ChosikSocketCatalog.get_supported_skill_ids():
		if ChosikSocketCatalog.get_character_for_skill(skill_id) != character:
			continue
		var tier: int = int(state.get_tier(skill_id))
		var branch: String = str(state.get_branch(skill_id))
		if tier >= 2 and not branch.is_empty():
			tints[skill_id] = ChosikSocketCatalog.get_icon_tint(branch, tier)
	return tints


# 스킬 설정에 넣을 초식별 보정(쿨타임 배율·기력 감소). 값이 바뀔 때만 설정을 건드리도록
# 호출자가 비교한다.
static func build_skill_config_modifiers(state: Object, character: String) -> Dictionary:
	var cooldown_mults: Dictionary = {}
	var cost_reductions: Dictionary = {}
	if state != null:
		for skill_id: String in ChosikSocketCatalog.get_supported_skill_ids():
			if ChosikSocketCatalog.get_character_for_skill(skill_id) != character:
				continue
			var profile := build_profile(state, skill_id)
			if not bool(profile.get("active", false)):
				continue
			var cooldown_mult := float(profile.get("cooldown_mult", 1.0))
			if not is_equal_approx(cooldown_mult, 1.0):
				cooldown_mults[skill_id] = cooldown_mult
			var reduction := float(profile.get("gauge_cost_reduction", 0.0))
			if reduction > 0.0:
				cost_reductions[skill_id] = reduction
	return {"cooldown_mults": cooldown_mults, "cost_reductions": cost_reductions}

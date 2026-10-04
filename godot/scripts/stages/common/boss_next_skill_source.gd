extends RefCounted

# 보스 다음 스킬 게이지의 카드 원천 (득점의 손맛 실험 B7, 2026-10-03).
#
# 왜: 보스 스킬 카드 레일은 왼쪽 기둥에 있어 공과 보스를 보는 눈에서 멀다(사용자 2026-10-03 "스킬카드가 있긴한데
# 이게 가시성이좀 떨어지더라고"). 레일과 같은 상태 소유자에게서 같은 카드 목록을 읽어, 레일 정렬
# (BossSkillCardHudSpec.compare_skill_entries_by_next_activation) 그대로 "다음에 나올 카드" 하나를 고른다.
#
# 규칙:
# - 층별 카드 레일 해석 표는 층 필러 드로어(stage1_pillar_hud_scene_drawer.build_hud_obstacle_cards, 2·5·6·7층 드로어의
#   _resolve_boss_skill_rail·_build_boss_skill_hud_context)와 같다: 같은 상태 키, 같은 get_hud_context 인자.
#   그 표가 바뀌면 boss_next_skill_gauge_smoke 의 "게이지 카드 = 레일 첫 카드" 대조가 RED 가 된다.
# - 캐시된 인스턴스만 본다(get_cached_instance). 게이지가 소유자를 새로 만들지 않는다(GRT-003).
# - 수호령 카드는 레일에만 있다. 수호령 카드 덧붙이기(LingpetRailCard 의 append_entry)는 부르지 않는다(스냅샷 비용, GRT-028).
# - 시전 중인 카드는 "다음"이 아니다. 시전 중이 아닌 카드가 하나도 없을 때만 시전 중 카드를 돌려준다.
# - 카드 id 는 보스 스킬 엠블럼 카탈로그의 문양 id 와 같다(게이지 그림). 씰이 보스마다 레일 카드 전부에 엠블럼이 있고
#   그 층 로딩이 준비하는 목록에 들었는지 대조한다.

const BossSkillCardHudSpec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const EventCombatIdentity := preload("res://scripts/tower_ascent/tower_event_combat_identity.gd")

const CALL_NO_ARGS := 0
const CALL_BACKGROUND_AND_CONTEXT := 1
const CALL_NULL_AND_CONTEXT := 2

# 층 필러 드로어의 별칭 표와 같다(stage1_pillar_hud_scene_drawer GAKSI_ALIASES·PODO_ALIASES).
const GAKSI_ALIASES: Array[String] = ["gaksi", "gaksital", "talkwangdae", "talchum"]
const PODO_ALIASES: Array[String] = ["podo", "pododaejang", "podo_daejang"]


# 반환: {"stage", "state_key", "skills_key", "call_shape"}. 그 층에 보스 카드 레일이 없으면 {}.
static func resolve_rail_keys(context: Dictionary, deps: Dictionary, registry: Object) -> Dictionary:
	var stage := int(context.get("current_stage", deps.get("current_stage", 1)))
	match stage:
		1:
			var variant := normalize_stage1_variant(context.get("stage1_boss_variant", deps.get("stage1_boss_variant", "dalji")))
			if EventCombatIdentity.skill_variant(registry, 1, variant) == "sanjeok":
				return _keys(stage, "tower_sanjeok_combat_state", "sanjeok_boss_skill_hud_skills", CALL_NO_ARGS)
			match variant:
				"gaksi":
					return _keys(stage, "stage1_gaksital_boss_skill_cooldown_state", "stage1_gaksital_boss_skill_hud_skills", CALL_NO_ARGS)
				"podo":
					return _keys(stage, "stage1_pododaejang_boss_skill_cooldown_state", "stage1_pododaejang_boss_skill_hud_skills", CALL_NO_ARGS)
			return _keys(stage, "stage1_dalji_boss_skill_cooldown_state", "stage1_dalji_boss_skill_hud_skills", CALL_NO_ARGS)
		2:
			if EventCombatIdentity.skill_variant(registry, 2, "cheongringwi") == "monkey":
				return _keys(stage, "tower_monkey_combat_state", "monkey_boss_skill_hud_skills", CALL_NO_ARGS)
			return _keys(stage, "stage2_boss_skill_state", "stage2_boss_skill_hud_skills", CALL_BACKGROUND_AND_CONTEXT)
		3:
			return _keys(stage, "stage3_boss_skill_state", "stage3_boss_skill_hud_skills", CALL_NULL_AND_CONTEXT)
		4:
			return _keys(stage, "stage4_ponk_skill_state", "stage4_ponk_boss_skill_hud_skills", CALL_NO_ARGS)
		5:
			return _keys(stage, "stage5_hongryun_state", "stage5_boss_skill_hud_skills", CALL_NULL_AND_CONTEXT)
		6:
			return _keys(stage, "stage6_tetriser_state", "stage6_boss_skill_hud_skills", CALL_NULL_AND_CONTEXT)
		7:
			return _keys(stage, "stage7_akamu_state", "stage7_boss_skill_hud_skills", CALL_NULL_AND_CONTEXT)
	return {}


# 레일과 같은 카드 목록. 반환: {"skills": Array, "state_key": String}, 없으면 {}.
static func read_rail(context: Dictionary, deps: Dictionary, registry: Object) -> Dictionary:
	if registry == null or not registry.has_method("get_cached_instance"):
		return {}
	var keys := resolve_rail_keys(context, deps, registry)
	if keys.is_empty():
		return {}
	var state: Object = registry.get_cached_instance(str(keys["state_key"])) as Object
	if state == null or not state.has_method("get_hud_context"):
		return {}
	var hud: Variant = null
	match int(keys["call_shape"]):
		CALL_BACKGROUND_AND_CONTEXT:
			hud = state.get_hud_context(registry.get_cached_instance("stage2_pillar_background") as Object, context)
		CALL_NULL_AND_CONTEXT:
			hud = state.get_hud_context(null, context)
		_:
			hud = state.get_hud_context()
	if not (hud is Dictionary):
		return {}
	var skills_key := str(keys["skills_key"])
	if not bool((hud as Dictionary).get(skills_key.trim_suffix("_skills") + "_active", false)):
		return {}
	var skills: Variant = (hud as Dictionary).get(skills_key, [])
	if not (skills is Array):
		return {}
	return {"skills": skills, "state_key": keys["state_key"]}


# 레일 정렬로 다음 카드 하나. 수호령·다 쓴 카드·잠긴 카드는 빼고, 시전 중인 카드는 다른 후보가 없을 때만.
static func pick_next(skills: Array) -> Dictionary:
	var best: Dictionary = {}
	var casting: Dictionary = {}
	for value in skills:
		if not (value is Dictionary):
			continue
		var entry: Dictionary = value
		if bool(entry.get("is_lingpet", false)) or is_spent(entry):
			continue
		if is_casting(entry):
			if casting.is_empty() or BossSkillCardHudSpec.compare_skill_entries_by_next_activation(entry, casting):
				casting = entry
			continue
		if best.is_empty() or BossSkillCardHudSpec.compare_skill_entries_by_next_activation(entry, best):
			best = entry
	return best if not best.is_empty() else casting


static func find_entry(skills: Array, skill_id: String) -> Dictionary:
	for value in skills:
		if value is Dictionary and str((value as Dictionary).get("id", "")) == skill_id:
			return value
	return {}


static func is_spent(entry: Dictionary) -> bool:
	var status := str(entry.get("status", "charging"))
	return bool(entry.get("used", false)) or status == "used" or status == "locked"


static func is_casting(entry: Dictionary) -> bool:
	var status := str(entry.get("status", "charging"))
	return bool(entry.get("active", false)) or status == "casting" or status == "inferno_charge"


static func is_ready(entry: Dictionary) -> bool:
	return bool(entry.get("ready", false)) or str(entry.get("status", "")) == "ready"


# 레일 카드가 채우는 양과 같다(시전·준비 = 가득, 그 밖에는 progress).
static func fill_of(entry: Dictionary) -> float:
	if entry.is_empty() or is_spent(entry):
		return 0.0
	if is_casting(entry) or is_ready(entry):
		return 1.0
	return clampf(float(entry.get("progress", 0.0)), 0.0, 1.0)


# 레일 카드의 타격 표식과 같은 판정·밝기(on_boss_hit 카드만, 준비 1.0·충전 0.72·소진 0.38).
static func is_hit_trigger(entry: Dictionary) -> bool:
	return BossSkillCardHudSpec.should_draw_trigger_marker(entry)


static func trigger_marker_intensity(entry: Dictionary) -> float:
	return BossSkillCardHudSpec.get_trigger_marker_intensity(entry)


static func color_of(entry: Dictionary, fallback: Color) -> Color:
	var value: Variant = entry.get("color", fallback)
	return value if value is Color else fallback


static func normalize_stage1_variant(value: Variant) -> String:
	var variant := str(value).strip_edges().to_lower()
	if variant in GAKSI_ALIASES:
		return "gaksi"
	if variant in PODO_ALIASES:
		return "podo"
	return "dalji"


static func _keys(stage: int, state_key: String, skills_key: String, call_shape: int) -> Dictionary:
	return {
		"stage": stage,
		"state_key": state_key,
		"skills_key": skills_key,
		"call_shape": call_shape,
	}

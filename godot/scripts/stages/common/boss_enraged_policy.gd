extends RefCounted

# 탑 분노 전투(enraged_boss_active) 공통 강화 정책. 기획서 결정 1(2026-10-03, 추천안 채택):
# 원본 분노 변형이 배선된 6보스(달지·각시탈·청린귀·연묘·포웅귀·퐁크)는 자기 변형만 쓰고,
# 나머지 보스는 이동 1.1배, 일반 실수율 0.7배, 스킬 쿨타임 0.8배, 대시 쿨타임 0.8배를 받는다.
# 보스 패들 폭은 바꾸지 않는다(원본 광폭화의 1.3배는 채택하지 않았다).

const StageBossVariantCatalog := preload("res://scripts/stages/common/stage_boss_variant_catalog.gd")

const MOVEMENT_MULTIPLIER := 1.1
const MISTAKE_MULTIPLIER := 0.7
const SKILL_COOLDOWN_MULTIPLIER := 0.8
const DASH_COOLDOWN_MULTIPLIER := 0.8
const FIRST_STAGE := 1
const LAST_STAGE := 8
# "스테이지:정규 변형 id". 분노 분기가 실제로 배선된 보스만 넣는다.
const NATIVE_ENRAGED_VARIANTS := ["1:dalji", "1:gaksi", "2:cheongringwi", "3:yeonmyo", "3:teddy_bear", "4:ponk"]


static func has_native_enraged_variant(stage_id: int, variant: Variant) -> bool:
	var canonical: String = StageBossVariantCatalog.normalize_variant(stage_id, variant)
	return NATIVE_ENRAGED_VARIANTS.has("%d:%s" % [stage_id, canonical])


static func is_generic_boost_active(enraged: bool, stage_id: int, variant: Variant) -> bool:
	if not enraged or stage_id < FIRST_STAGE or stage_id > LAST_STAGE:
		return false
	return not has_native_enraged_variant(stage_id, variant)


# 1층만 stage1_boss_variant 를 쓰고, 나머지 층은 stage_boss_variant 를 쓴다.
static func is_generic_boost_active_for_variants(enraged: bool, stage_id: int, stage1_variant: Variant, stage_variant: Variant) -> bool:
	return is_generic_boost_active(enraged, stage_id, stage1_variant if stage_id == 1 else stage_variant)


# 스킬 쿨타임 0.8배는 쿨타임이 줄어드는 속도를 1/0.8 = 1.25배로 키워 맞춘다. 효과 컨텍스트가
# boss_skill_cooldown_tick_scale 로 싣고, 보스 스킬 소유자는 쿨타임 감소 자리에서만 곱한다.
# 카드의 남은/전체 계약과 시전·투사체 시간은 그대로다.
static func get_skill_cooldown_tick_scale(generic_boost_active: bool) -> float:
	return 1.0 / SKILL_COOLDOWN_MULTIPLIER if generic_boost_active else 1.0

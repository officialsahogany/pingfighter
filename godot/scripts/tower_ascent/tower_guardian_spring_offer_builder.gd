extends RefCounted

const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
const DurationStats := preload("res://scripts/lingpet/lingpet_duration_state.gd")
const LingpetGuardianRunState := preload(
	"res://scripts/lingpet/lingpet_guardian_run_state.gd"
)
const TowerAscentTuning := preload(
	"res://scripts/tower_ascent/tower_ascent_tuning.gd"
)

const FIRST_PICK_SEED_NAMESPACE := "tower_spring_first_pick_v1"
const BROWSE_SEED_NAMESPACE := "tower_spring_browse_v3"
const OFFER_COUNT := 3
const RAW_SKILL_LEVEL_MAX := 3
const MOVE_SPEED_MIN := 120.0
const MOVE_SPEED_MAX := 500.0
const MOVE_SPEED_STEP := 5.0
const HIT_GAUGE_GAIN_MIN := 40.0
const HIT_GAUGE_GAIN_MAX := 120.0
const HIT_GAUGE_GAIN_STEP := 2.0
const DEFENSE_OR_APPEARANCE_MIN := 0.15
const DEFENSE_OR_APPEARANCE_MAX := 0.80
const DEFENSE_OR_APPEARANCE_STEP := 0.01
# 생명력 레인(사용자 2026-09-22): 보통 개체는 부화 대역 35~60초에 머물고, 프리미엄
# 개체(130~200초)만 별도 등급 레인으로 아주 가끔 등장한다. MIN/MAX 는 전체 봉투다.
const VITALITY_MIN := DurationStats.SPRING_OFFER_VITALITY_MIN
const VITALITY_NORMAL_MAX := DurationStats.SPRING_OFFER_VITALITY_NORMAL_MAX
const VITALITY_PREMIUM_MIN := DurationStats.SPRING_OFFER_VITALITY_PREMIUM_MIN
const VITALITY_MAX := DurationStats.SPRING_OFFER_VITALITY_MAX
const VITALITY_STEP := 5.0
# 프리미엄 생명력 개체 등장 확률. 층 편향 q_floor 로 1층 3% -> 10층 6%.
const VITALITY_PREMIUM_CHANCE_MIN := 0.03
const VITALITY_PREMIUM_CHANCE_MAX := 0.06
const VITALITY_TIER_LANE_KEY := "vitality_tier"


func build_first_pick_candidates(
	map_seed: int,
	node_id: String,
	excluded_pet_ids: Array = []
) -> Array[Dictionary]:
	var seed_text := "%s:%d:%s" % [FIRST_PICK_SEED_NAMESPACE, map_seed, node_id]
	var result: Array[Dictionary] = []
	for pet_id in _pick_unique_pet_ids(seed_text, excluded_pet_ids):
		result.append({
			"pet_id": pet_id,
			"display_name": LingpetCatalog.get_display_name(pet_id),
			"art_path": LingpetCatalog.get_visual_path(pet_id, "cutin_art"),
		})
	return result


func build_browse_offers(
	map_seed: int,
	node_id: String,
	_sequence: int,
	current_floor: int,
	excluded_pet_ids: Array = []
) -> Array[Dictionary]:
	var seed_text := "%s:%d:%s" % [
		BROWSE_SEED_NAMESPACE,
		map_seed,
		node_id,
	]
	var offers: Array[Dictionary] = []
	var pet_ids := _pick_unique_pet_ids(seed_text, excluded_pet_ids)
	for offer_index in range(pet_ids.size()):
		var pet_id := str(pet_ids[offer_index])
		offers.append(_build_generated_offer(
			pet_id,
			offer_index,
			map_seed,
			node_id,
			current_floor
		))
	return offers


func _build_generated_offer(
	pet_id: String,
	offer_index: int,
	map_seed: int,
	node_id: String,
	current_floor: int,
	extra_lane_keys: Array = []
) -> Dictionary:
	var base_loadout := LingpetCatalog.build_default_loadout(pet_id)
	var floor_number := maxi(1, current_floor)
	var active_id := str(base_loadout.get("active_skill_id", "")).strip_edges()
	var passive_id := str(base_loadout.get("passive_skill_id", "")).strip_edges()
	var active_level := _roll_primary_level(
		map_seed, node_id, pet_id, offer_index, floor_number, "active_level"
	)
	var passive_level := _roll_primary_level(
		map_seed, node_id, pet_id, offer_index, floor_number, "passive_level"
	)
	var second_active_id := ""
	if _roll_second_slot_unlock(
		map_seed, node_id, pet_id, offer_index, floor_number, "second_active_unlock", true
	):
		second_active_id = _pick_secondary_skill_id(
			pet_id, active_id, true, map_seed, node_id, offer_index
		)
	var second_passive_id := ""
	if _roll_second_slot_unlock(
		map_seed, node_id, pet_id, offer_index, floor_number, "second_passive_unlock", false
	):
		second_passive_id = _pick_secondary_skill_id(
			pet_id, passive_id, false, map_seed, node_id, offer_index
		)
	var second_active_level := 0
	if not second_active_id.is_empty():
		second_active_level = _roll_secondary_level(
			map_seed, node_id, pet_id, offer_index, floor_number, "second_active_level"
		)
	var second_passive_level := 0
	if not second_passive_id.is_empty():
		second_passive_level = _roll_secondary_level(
			map_seed, node_id, pet_id, offer_index, floor_number, "second_passive_level"
		)
	var generated_loadout := _build_generated_loadout(
		base_loadout,
		active_id,
		passive_id,
		active_level,
		passive_level,
		second_active_id,
		second_passive_id,
		second_active_level,
		second_passive_level
	)
	# Test-only future lanes deliberately execute before the existing stat lanes.
	# Every roll owns a fresh RNG, so adding any of them cannot advance another lane.
	for raw_lane_key in extra_lane_keys:
		_roll_lane_unit(map_seed, node_id, pet_id, offer_index, str(raw_lane_key))
	var motion_style := LingpetCatalog.get_motion_style(pet_id)
	var move_speed := _roll_continuous_value(
		map_seed, node_id, pet_id, offer_index, floor_number,
		"move_speed", MOVE_SPEED_MIN, MOVE_SPEED_MAX, MOVE_SPEED_STEP
	)
	var hit_gauge_gain := _roll_continuous_value(
		map_seed, node_id, pet_id, offer_index, floor_number,
		"hit_gauge_gain", HIT_GAUGE_GAIN_MIN, HIT_GAUGE_GAIN_MAX, HIT_GAUGE_GAIN_STEP
	)
	var defense_or_appearance := _roll_continuous_value(
		map_seed, node_id, pet_id, offer_index, floor_number,
		"defense_or_appearance", DEFENSE_OR_APPEARANCE_MIN,
		DEFENSE_OR_APPEARANCE_MAX, DEFENSE_OR_APPEARANCE_STEP
	)
	var vitality_premium := _roll_vitality_premium(
		map_seed, node_id, pet_id, offer_index, floor_number
	)
	var vitality := _roll_continuous_value(
		map_seed, node_id, pet_id, offer_index, floor_number,
		"vitality",
		VITALITY_PREMIUM_MIN if vitality_premium else VITALITY_MIN,
		VITALITY_MAX if vitality_premium else VITALITY_NORMAL_MAX,
		VITALITY_STEP
	)
	var stat_roll := _build_stat_roll(
		pet_id,
		motion_style,
		move_speed,
		hit_gauge_gain,
		defense_or_appearance,
		vitality
	)
	# Score and stars are authored exactly once here. Consumers persist and display
	# these fields; they never reconstruct quality from visible stats.
	var quality_score := TowerAscentTuning.guardian_spring_quality_score(
		generated_loadout,
		stat_roll
	)
	var star_rating := TowerAscentTuning.guardian_star_rating_for_score(quality_score)
	var price_gold := TowerAscentTuning.guardian_spring_browse_price_gold(
		floor_number,
		generated_loadout,
		stat_roll
	)
	stat_roll["guardian_quality_score"] = quality_score
	stat_roll["guardian_star_rating"] = star_rating
	stat_roll["guardian_price_gold"] = price_gold
	var offer_seed := absi(hash("%s:%d:%s:%s:%d" % [
		BROWSE_SEED_NAMESPACE, map_seed, node_id, pet_id, offer_index,
	]))
	var reward_counts := LingpetGuardianRunState.get_empty_reward_counts()
	return {
		"pet_id": pet_id,
		"display_name": LingpetCatalog.get_display_name(pet_id),
		"art_path": LingpetCatalog.get_visual_path(pet_id, "cutin_art"),
		"motion_style": motion_style,
		"offer_seed": offer_seed,
		"current_floor": floor_number,
		"roll_count": 0,
		"applied_roll_count": 0,
		"price_gold": price_gold,
		"guardian_quality_score": quality_score,
		"guardian_star_rating": star_rating,
		"guardian_stat_roll": stat_roll,
		"applied_rolls": [],
		"reward_counts": reward_counts,
		"resolved_unlocks": {},
		"base_loadout": generated_loadout.duplicate(true),
		"loadout": generated_loadout,
		"reward_summary": [],
	}


func _build_generated_loadout(
	base_loadout: Dictionary,
	active_id: String,
	passive_id: String,
	active_level: int,
	passive_level: int,
	second_active_id: String,
	second_passive_id: String,
	second_active_level: int,
	second_passive_level: int
) -> Dictionary:
	var result := base_loadout.duplicate(true)
	result["active_skill_id"] = active_id
	result["passive_skill_id"] = passive_id
	result["active_skill_level"] = clampi(active_level, 1, RAW_SKILL_LEVEL_MAX)
	result["passive_skill_level"] = clampi(passive_level, 1, RAW_SKILL_LEVEL_MAX)
	result["second_active_skill_id"] = second_active_id
	result["second_passive_skill_id"] = second_passive_id
	result["second_active_skill_level"] = (
		clampi(second_active_level, 1, RAW_SKILL_LEVEL_MAX)
		if not second_active_id.is_empty() else 0
	)
	result["second_passive_skill_level"] = (
		clampi(second_passive_level, 1, RAW_SKILL_LEVEL_MAX)
		if not second_passive_id.is_empty() else 0
	)
	result["active_slot_count"] = 2 if not second_active_id.is_empty() else 1
	result["passive_slot_count"] = 2 if not second_passive_id.is_empty() else 1
	var active_levels := {active_id: active_level} if active_id != "" else {}
	var passive_levels := {passive_id: passive_level} if passive_id != "" else {}
	if second_active_id != "":
		active_levels[second_active_id] = int(result.get("second_active_skill_level", 1))
	if second_passive_id != "":
		passive_levels[second_passive_id] = int(result.get("second_passive_skill_level", 1))
	result["active_skill_levels"] = active_levels
	result["passive_skill_levels"] = passive_levels
	var active_ids: Array[String] = []
	var passive_ids: Array[String] = []
	if active_id != "":
		active_ids.append(active_id)
	if second_active_id != "":
		active_ids.append(second_active_id)
	if passive_id != "":
		passive_ids.append(passive_id)
	if second_passive_id != "":
		passive_ids.append(second_passive_id)
	result["active_skill_ids"] = active_ids
	result["passive_skill_ids"] = passive_ids
	return result


func _build_stat_roll(
	pet_id: String,
	motion_style: String,
	move_speed: float,
	hit_gauge_gain: float,
	defense_or_appearance: float,
	vitality: float
) -> Dictionary:
	var catalog_default := LingpetCatalog.get_stat(pet_id, "patrol_speed_default", move_speed)
	var minimum_ratio := _safe_ratio(
		LingpetCatalog.get_stat(pet_id, "patrol_speed_min", catalog_default),
		catalog_default
	)
	var maximum_ratio := _safe_ratio(
		LingpetCatalog.get_stat(pet_id, "patrol_speed_max", catalog_default),
		catalog_default
	)
	var result := {
		"patrol_speed_default": move_speed,
		"patrol_speed_min": move_speed * minimum_ratio,
		"patrol_speed_max": move_speed * maximum_ratio,
		"hit_gauge_gain": hit_gauge_gain,
		"defense_or_appearance": defense_or_appearance,
		"duration_pool_max": vitality,
	}
	if motion_style == LingpetGuardianRunState.MOTION_STYLE_PATROL:
		result["defense_rate"] = defense_or_appearance
		result["appearance_rate"] = LingpetCatalog.get_stat(pet_id, "appearance_rate", 0.0)
	else:
		result["defense_rate"] = LingpetCatalog.get_stat(pet_id, "defense_rate", 0.0)
		result["appearance_rate"] = defense_or_appearance
	return result


func _pick_secondary_skill_id(
	pet_id: String,
	primary_id: String,
	active: bool,
	map_seed: int,
	node_id: String,
	offer_index: int
) -> String:
	var ids: Array[String] = []
	var pool: Array[Dictionary] = (
		LingpetCatalog.get_acquirable_active_skill_pool(pet_id)
		if active else LingpetCatalog.get_passive_skill_pool(pet_id)
	)
	for skill in pool:
		var skill_id := str(skill.get("id", "")).strip_edges()
		if not skill_id.is_empty() and skill_id != primary_id and not ids.has(skill_id):
			ids.append(skill_id)
	ids.sort()
	if ids.is_empty():
		return ""
	var lane_key := "second_active_id" if active else "second_passive_id"
	var rng := _lane_rng(map_seed, node_id, pet_id, offer_index, lane_key)
	return ids[rng.randi_range(0, ids.size() - 1)]


func _roll_primary_level(
	map_seed: int,
	node_id: String,
	pet_id: String,
	offer_index: int,
	current_floor: int,
	lane_key: String
) -> int:
	var q_floor := _floor_quality(current_floor)
	var roll := _roll_lane_unit(map_seed, node_id, pet_id, offer_index, lane_key)
	var level_one_probability := 0.60 - 0.40 * q_floor
	if roll < level_one_probability:
		return 1
	if roll < level_one_probability + 0.30:
		return 2
	return 3


func _roll_secondary_level(
	map_seed: int,
	node_id: String,
	pet_id: String,
	offer_index: int,
	current_floor: int,
	lane_key: String
) -> int:
	var q_floor := _floor_quality(current_floor)
	var roll := _roll_lane_unit(map_seed, node_id, pet_id, offer_index, lane_key)
	var level_one_probability := 0.70 - 0.30 * q_floor
	if roll < level_one_probability:
		return 1
	if roll < level_one_probability + 0.25:
		return 2
	return 3


func _roll_second_slot_unlock(
	map_seed: int,
	node_id: String,
	pet_id: String,
	offer_index: int,
	current_floor: int,
	lane_key: String,
	active: bool
) -> bool:
	var q_floor := _floor_quality(current_floor)
	var probability := 0.08 + 0.32 * q_floor if active else 0.12 + 0.38 * q_floor
	return _roll_lane_unit(map_seed, node_id, pet_id, offer_index, lane_key) < probability


# Premium tier owns its own RNG lane so the existing continuous lanes keep their
# draws; only the band the vitality lane maps into changes.
func _roll_vitality_premium(
	map_seed: int,
	node_id: String,
	pet_id: String,
	offer_index: int,
	current_floor: int
) -> bool:
	var probability := lerpf(
		VITALITY_PREMIUM_CHANCE_MIN,
		VITALITY_PREMIUM_CHANCE_MAX,
		_floor_quality(current_floor)
	)
	return _roll_lane_unit(map_seed, node_id, pet_id, offer_index, VITALITY_TIER_LANE_KEY) < probability


static func vitality_premium_chance(current_floor: int) -> float:
	return lerpf(
		VITALITY_PREMIUM_CHANCE_MIN,
		VITALITY_PREMIUM_CHANCE_MAX,
		_floor_quality(current_floor)
	)


func _roll_continuous_value(
	map_seed: int,
	node_id: String,
	pet_id: String,
	offer_index: int,
	current_floor: int,
	lane_key: String,
	minimum: float,
	maximum: float,
	step: float
) -> float:
	var rng := _lane_rng(map_seed, node_id, pet_id, offer_index, lane_key)
	var first := rng.randf()
	var second := rng.randf()
	var unit := lerpf(minf(first, second), maxf(first, second), _floor_quality(current_floor))
	var raw_value := lerpf(minimum, maximum, unit)
	var quantized := minimum + roundf((raw_value - minimum) / step) * step
	return clampf(quantized, minimum, maximum)


func _roll_lane_unit(
	map_seed: int,
	node_id: String,
	pet_id: String,
	offer_index: int,
	lane_key: String
) -> float:
	return _lane_rng(map_seed, node_id, pet_id, offer_index, lane_key).randf()


func _lane_rng(
	map_seed: int,
	node_id: String,
	pet_id: String,
	offer_index: int,
	lane_key: String
) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash("%s:%d:%s:%s:%d:%s" % [
		BROWSE_SEED_NAMESPACE,
		map_seed,
		node_id,
		pet_id,
		offer_index,
		lane_key,
	]))
	return rng


static func _floor_quality(current_floor: int) -> float:
	return clampf(float(maxi(1, current_floor) - 1) / 9.0, 0.0, 1.0)


static func _safe_ratio(value: float, divisor: float) -> float:
	if is_zero_approx(divisor):
		return 1.0
	return value / divisor


func build_offer_for_tests(
	pet_id: String,
	current_floor: int,
	map_seed: int = 1,
	node_id: String = "feedback20-df",
	offer_index: int = 0,
	extra_lane_keys: Array = []
) -> Dictionary:
	return _build_generated_offer(
		pet_id.strip_edges().to_lower(),
		offer_index,
		map_seed,
		node_id,
		current_floor,
		extra_lane_keys
	)


func roll_primary_level_for_tests(current_floor: int, sample_seed: int, lane_key: String) -> int:
	return _roll_primary_level(sample_seed, "distribution", "sample", 0, current_floor, lane_key)


func roll_secondary_level_for_tests(current_floor: int, sample_seed: int, lane_key: String) -> int:
	return _roll_secondary_level(sample_seed, "distribution", "sample", 0, current_floor, lane_key)


func roll_second_slot_unlock_for_tests(
	current_floor: int,
	sample_seed: int,
	lane_key: String,
	active: bool
) -> bool:
	return _roll_second_slot_unlock(
		sample_seed, "distribution", "sample", 0, current_floor, lane_key, active
	)


func roll_vitality_premium_for_tests(current_floor: int, sample_seed: int) -> bool:
	return _roll_vitality_premium(sample_seed, "distribution", "sample", 0, current_floor)


func roll_vitality_for_tests(current_floor: int, sample_seed: int) -> float:
	var premium := _roll_vitality_premium(sample_seed, "distribution", "sample", 0, current_floor)
	return _roll_continuous_value(
		sample_seed,
		"distribution",
		"sample",
		0,
		current_floor,
		"vitality",
		VITALITY_PREMIUM_MIN if premium else VITALITY_MIN,
		VITALITY_MAX if premium else VITALITY_NORMAL_MAX,
		VITALITY_STEP
	)


func roll_continuous_unit_for_tests(
	current_floor: int,
	sample_seed: int,
	lane_key: String
) -> float:
	return _roll_continuous_value(
		sample_seed,
		"distribution",
		"sample",
		0,
		current_floor,
		lane_key,
		0.0,
		1.0,
		0.000001
	)


func _pick_unique_pet_ids(seed_text: String, excluded_pet_ids: Array) -> Array[String]:
	var excluded: Dictionary = {}
	for raw_pet_id in excluded_pet_ids:
		excluded[str(raw_pet_id).strip_edges().to_lower()] = true
	var candidates: Array[String] = []
	for pet_id in LingpetCatalog.get_pet_ids():
		var normalized := str(pet_id).strip_edges().to_lower()
		if normalized != "" and not excluded.has(normalized):
			candidates.append(normalized)
	candidates.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash(seed_text))
	for i in range(candidates.size() - 1, 0, -1):
		var swap_index := rng.randi_range(0, i)
		var held := candidates[i]
		candidates[i] = candidates[swap_index]
		candidates[swap_index] = held
	var result: Array[String] = []
	for i in range(mini(OFFER_COUNT, candidates.size())):
		result.append(candidates[i])
	return result

extends RefCounted

const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
const LingpetDurationState := preload("res://scripts/lingpet/lingpet_duration_state.gd")
const LingpetEnhancementBuffStore := preload(
	"res://scripts/lingpet/lingpet_enhancement_buff_store.gd"
)

const REWARD_TYPE_ACTIVE_UNLOCK := LingpetEnhancementBuffStore.REWARD_TYPE_ACTIVE_UNLOCK
const REWARD_TYPE_PASSIVE_UNLOCK := LingpetEnhancementBuffStore.REWARD_TYPE_PASSIVE_UNLOCK
const REWARD_TYPE_SECOND_ACTIVE_UNLOCK := LingpetEnhancementBuffStore.REWARD_TYPE_SECOND_ACTIVE_UNLOCK
const REWARD_TYPE_SECOND_PASSIVE_UNLOCK := LingpetEnhancementBuffStore.REWARD_TYPE_SECOND_PASSIVE_UNLOCK
const REWARD_TYPE_ACTIVE_SKILL := LingpetEnhancementBuffStore.REWARD_TYPE_ACTIVE_SKILL
const REWARD_TYPE_PASSIVE_SKILL := LingpetEnhancementBuffStore.REWARD_TYPE_PASSIVE_SKILL
const REWARD_TYPE_MOBILITY := LingpetEnhancementBuffStore.REWARD_TYPE_MOBILITY
const REWARD_TYPE_DEFENSE := LingpetEnhancementBuffStore.REWARD_TYPE_DEFENSE
const REWARD_TYPE_GAUGE := LingpetEnhancementBuffStore.REWARD_TYPE_GAUGE
const REWARD_TYPE_NO_REWARD := LingpetEnhancementBuffStore.REWARD_TYPE_NO_REWARD

const MOTION_STYLE_PATROL := LingpetEnhancementBuffStore.MOTION_STYLE_PATROL
const MOTION_STYLE_FLIGHT := LingpetEnhancementBuffStore.MOTION_STYLE_FLIGHT
const SKILL_LEVEL_MAX := LingpetEnhancementBuffStore.SKILL_LEVEL_MAX
const MAX_MOBILITY_STACKS := LingpetEnhancementBuffStore.MAX_MOBILITY_STACKS
const MAX_DEFENSE_STACKS := LingpetEnhancementBuffStore.MAX_DEFENSE_STACKS
const MAX_GAUGE_STACKS := LingpetEnhancementBuffStore.MAX_GAUGE_STACKS
const REWARD_DECK_SEED_MOD := 2147483647
const LOADOUT_SEEDED_UNLOCKS_KEY := "loadout_seeded_unlocks"
const ENHANCEMENT_EARNED_UNLOCKS_KEY := "enhancement_earned_unlocks"

# Localization coverage scans this label map for the enhancement store.
const LABEL_BY_REWARD_TYPE := {
	REWARD_TYPE_ACTIVE_UNLOCK: "액티브 스킬 해금",
	REWARD_TYPE_PASSIVE_UNLOCK: "패시브 스킬 해금",
	REWARD_TYPE_SECOND_ACTIVE_UNLOCK: "2번째 액티브 스킬 해금",
	REWARD_TYPE_SECOND_PASSIVE_UNLOCK: "2번째 패시브 스킬 해금",
	REWARD_TYPE_ACTIVE_SKILL: "액티브 스킬 +1",
	REWARD_TYPE_PASSIVE_SKILL: "패시브 스킬 +1",
	REWARD_TYPE_MOBILITY: "기동 강화",
	REWARD_TYPE_DEFENSE: "방어 강화",
	REWARD_TYPE_GAUGE: "기력 강화",
	REWARD_TYPE_NO_REWARD: "보상 없음",
}

const RETIRED_RUN_STATE_KEYS := [
	"best_level",
	"bond_points",
	"bond_title",
	"ring_core_cap",
	"affinity_points",
	"affinity_level",
	"hatch_bonus_granted",
	"reward_seed",
	"unlock_choice_seed_base",
	"reward_deck",
	"reward_history",
	"hatch_mobility_headstart",
	"hatch_defense_headstart",
	"hatch_stat_roll_set",
]

var _pets: Dictionary = {}
var _profile_revision := 0


func get_profile_revision() -> int:
	return _profile_revision
var _dirty := false
var _duration_state: Object = LingpetDurationState.new()
var _debug_saved_duration_state: Object = null
var _debug_vitality_override := -1.0


func set_debug_vitality_override(value: float) -> void:
	if value < 0.0:
		if _debug_saved_duration_state != null:
			_duration_state = _debug_saved_duration_state
		_debug_saved_duration_state = null
		_debug_vitality_override = -1.0
		return
	if _debug_saved_duration_state == null:
		_debug_saved_duration_state = _duration_state
		_duration_state = LingpetDurationState.new()
	_debug_vitality_override = clampf(value, LingpetDurationState.SPRING_OFFER_VITALITY_MIN, LingpetDurationState.SPRING_OFFER_VITALITY_MAX)
	_duration_state.apply_spring_offer_vitality(_debug_vitality_override)


func get_debug_vitality_override() -> float:
	return _debug_vitality_override


func _init() -> void:
	_duration_state.bind_pet_store(_pets, Callable(self, "_get_or_create_pet_data"))


func reset_all() -> void:
	set_debug_vitality_override(-1.0)
	_profile_revision += 1
	_pets.clear()
	_duration_state.reset_run()
	_dirty = false


func reset_for_new_run() -> void:
	reset_all()


func export_run_state() -> Dictionary:
	var pets_copy := {}
	for raw_pet_id in _pets.keys():
		var pet_data: Variant = _pets.get(raw_pet_id, {})
		if pet_data is Dictionary:
			pets_copy[str(raw_pet_id)] = _sanitize_pet_run_state(pet_data as Dictionary)
	var result := {"pets": pets_copy}
	var stored_duration: Object = _debug_saved_duration_state if _debug_saved_duration_state != null else _duration_state
	result.merge(stored_duration.export_run_state(), true)
	return result


func import_run_state(data: Dictionary) -> void:
	set_debug_vitality_override(-1.0)
	if data.is_empty():
		return
	_profile_revision += 1
	_pets.clear()
	var raw_pets: Variant = data.get("pets", {})
	if raw_pets is Dictionary:
		for raw_pet_id in (raw_pets as Dictionary).keys():
			var raw_pet: Variant = (raw_pets as Dictionary).get(raw_pet_id, {})
			if raw_pet is Dictionary:
				_profile_revision += 1
				_pets[_normalize_pet_id(str(raw_pet_id))] = _sanitize_pet_run_state(raw_pet as Dictionary)
	_duration_state.import_run_state(data)
	_dirty = true


func reset_round_caps() -> void:
	# Round-scoped enhancement caps no longer exist; the reset fanout keeps this
	# no-op seam while the duration and buff owners remain independently resettable.
	pass


func is_dirty() -> bool:
	return _dirty


func clear_dirty() -> void:
	_dirty = false


func ensure_duration_pool_roll(
	rng: RandomNumberGenerator = null,
	forced_roll: int = 0
) -> Dictionary:
	var result: Dictionary = _duration_state.ensure_initial_roll(rng, forced_roll)
	if bool(result.get("accepted", false)):
		_dirty = true
	return result


func get_duration_pool_current() -> float:
	return _duration_state.get_pool_current()


func get_duration_pool_max() -> float:
	return _duration_state.get_pool_max()


func apply_tower_spring_offer_vitality(value: float) -> Dictionary:
	var result: Dictionary = _duration_state.apply_spring_offer_vitality(value)
	_dirty = _dirty or bool(result.get("accepted", false))
	return result


func get_duration_pool_pct() -> int:
	return _duration_state.get_pool_pct()


func get_duration_pool_ratio() -> float:
	return _duration_state.get_pool_ratio()


func advance_duration_pool(
	delta_seconds: float,
	summoned: bool,
	active_drain_multiplier: float = 1.0,
	rest_recovery_multiplier: float = 1.0
) -> Dictionary:
	var result: Dictionary = _duration_state.advance_pool(
		delta_seconds,
		summoned,
		is_duration_drain_exempt_latched(),
		active_drain_multiplier,
		rest_recovery_multiplier
	)
	if bool(result.get("changed", false)):
		_dirty = true
	return result


func get_duration_increase_count() -> int:
	return _duration_state.get_duration_increase_count()


# Count contract for the shared candidate builder: the duration owner reports the
# lane as exhausted when its absolute ceiling closes it before the count cap.
func get_duration_increase_count_for_candidates() -> int:
	return _duration_state.get_duration_increase_count_for_candidates()


func set_duration_pool_for_tests(current: float, maximum: float = 0.0) -> void:
	_duration_state.set_pool_for_tests(current, maximum)
	_dirty = true


func restore_duration_pool_to_full_preserving_overfill() -> Dictionary:
	var result: Dictionary = _duration_state.restore_to_full_preserving_overfill()
	_dirty = _dirty or bool(result.get("changed", false))
	return result


func can_resummon_guardian() -> bool:
	return _duration_state.can_resummon()


func is_duration_resummon_locked() -> bool:
	return _duration_state.is_resummon_locked()


func get_duration_resummon_lock_remaining() -> float:
	return _duration_state.get_resummon_lock_remaining()


func get_duration_resummon_cooldown_ratio() -> float:
	return _duration_state.get_resummon_cooldown_ratio()


func latch_duration_drain_exempt(owner: Object, collection_state: Object) -> bool:
	if _debug_saved_duration_state != null:
		_debug_saved_duration_state.latch_drain_exempt(owner, collection_state)
	return _duration_state.latch_drain_exempt(owner, collection_state)


func clear_duration_drain_exempt_latch() -> void:
	if _debug_saved_duration_state != null:
		_debug_saved_duration_state.clear_drain_exempt_latch()
	_duration_state.clear_drain_exempt_latch()


func is_duration_drain_exempt_latched() -> bool:
	if _debug_saved_duration_state != null:
		return _debug_saved_duration_state.is_drain_exempt_latched()
	return _duration_state.is_drain_exempt_latched()


func build_guardian_enhancement_candidates(
	pet_id: String,
	has_second_active_skill: bool = true,
	has_second_passive_skill: bool = true
) -> Array[Dictionary]:
	var normalized_pet_id := _normalize_pet_id(pet_id)
	if normalized_pet_id.is_empty():
		return []
	return LingpetEnhancementBuffStore.build_guardian_enhancement_candidates(
		_get_or_create_pet_data(normalized_pet_id),
		get_duration_increase_count_for_candidates(),
		has_second_active_skill,
		has_second_passive_skill
	)


func can_apply_guardian_enhancement(
	pet_id: String,
	candidate: Dictionary,
	has_second_active_skill: bool = true,
	has_second_passive_skill: bool = true
) -> bool:
	var normalized_pet_id := _normalize_pet_id(pet_id)
	if normalized_pet_id.is_empty():
		return false
	return LingpetEnhancementBuffStore.can_apply_guardian_enhancement(
		_get_or_create_pet_data(normalized_pet_id),
		candidate,
		get_duration_increase_count_for_candidates(),
		has_second_active_skill,
		has_second_passive_skill
	)


func apply_guardian_enhancement(
	pet_id: String,
	candidate: Dictionary,
	has_second_active_skill: bool = true,
	has_second_passive_skill: bool = true
) -> Dictionary:
	var normalized_pet_id := _normalize_pet_id(pet_id)
	if normalized_pet_id.is_empty():
		return {"accepted": false, "blocked_reason": "missing_pet_id"}
	if not can_apply_guardian_enhancement(
		normalized_pet_id,
		candidate,
		has_second_active_skill,
		has_second_passive_skill
	):
		return {"accepted": false, "blocked_reason": "candidate_no_longer_applicable"}
	if str(candidate.get("type", "")) == LingpetEnhancementBuffStore.REWARD_TYPE_DURATION:
		var duration_result: Dictionary = _duration_state.apply_duration_increase()
		_dirty = _dirty or bool(duration_result.get("accepted", false))
		return duration_result
	var pet_data := _get_or_create_pet_data(normalized_pet_id)
	var previous_counts := LingpetEnhancementBuffStore.reward_counts_snapshot(pet_data)
	var result: Dictionary = LingpetEnhancementBuffStore.apply_guardian_enhancement_to_pet(
		pet_data,
		candidate,
		has_second_active_skill,
		has_second_passive_skill
	)
	if bool(result.get("accepted", false)):
		result["previous_reward_counts"] = previous_counts
		_mark_enhancement_earned_unlock(pet_data, str(candidate.get("type", "")))
		_profile_revision += 1
		_pets[normalized_pet_id] = pet_data
		_dirty = true
		result["pet_id"] = normalized_pet_id
	return result


func apply_guardian_enhance_duration_fallback() -> Dictionary:
	var result: Dictionary = _duration_state.apply_revalidation_fallback()
	_dirty = _dirty or bool(result.get("accepted", false))
	return result


func configure_reward_context(
	pet_id: String,
	motion_style: String = MOTION_STYLE_PATROL,
	active_skill_base_level: int = 1,
	passive_skill_base_level: int = 1,
	_reward_seed: int = 0,
	_force_rebuild: bool = false,
	active_present_id: String = "",
	passive_present_id: String = ""
) -> void:
	var normalized_pet_id := _normalize_pet_id(pet_id)
	if normalized_pet_id.is_empty():
		return
	var pet_data := _get_or_create_pet_data(normalized_pet_id)
	pet_data["reward_motion_style"] = _normalize_motion_style(motion_style)
	pet_data["active_skill_base_level"] = clampi(active_skill_base_level, 1, SKILL_LEVEL_MAX)
	pet_data["passive_skill_base_level"] = clampi(passive_skill_base_level, 1, SKILL_LEVEL_MAX)
	_seed_present_skill(pet_data, REWARD_TYPE_ACTIVE_UNLOCK, active_present_id)
	_seed_present_skill(pet_data, REWARD_TYPE_PASSIVE_UNLOCK, passive_present_id)
	_profile_revision += 1
	_pets[normalized_pet_id] = pet_data


func get_pet_data(pet_id: String) -> Dictionary:
	return _get_existing_pet_data(_normalize_pet_id(pet_id)).duplicate(true)


# Enhancement-free defense rate of the offer target (catalog/offer base + passive
# + hatch headstart). The buff-store defense gate stacks its bonus on this floor
# against the 80 percent total cap, so it must be refreshed before each offer.
func set_reward_context_defense_rate_floor(pet_id: String, defense_rate_floor: float) -> void:
	var normalized_pet_id := _normalize_pet_id(pet_id)
	if normalized_pet_id.is_empty():
		return
	var pet_data := _get_or_create_pet_data(normalized_pet_id)
	var next_floor := clampf(defense_rate_floor, 0.0, LingpetEnhancementBuffStore.ENHANCEMENT_PATROL_DEFENSE_CAP)
	if (
		pet_data.has(LingpetEnhancementBuffStore.DEFENSE_RATE_FLOOR_KEY)
		and is_equal_approx(float(pet_data.get(LingpetEnhancementBuffStore.DEFENSE_RATE_FLOOR_KEY, -1.0)), next_floor)
	):
		return
	pet_data[LingpetEnhancementBuffStore.DEFENSE_RATE_FLOOR_KEY] = next_floor
	_profile_revision += 1
	_pets[normalized_pet_id] = pet_data


# Replacement starts the incoming guardian with fresh per-pet enhancement state.
# The shared duration owner intentionally lives outside _pets and is untouched.
func forget_pet_data(pet_id: String) -> bool:
	var normalized_pet_id := _normalize_pet_id(pet_id)
	if normalized_pet_id == "" or not _pets.has(normalized_pet_id):
		return false
	_profile_revision += 1
	_pets.erase(normalized_pet_id)
	_dirty = true
	return true


func get_cumulative_rewards(pet_id: String) -> Dictionary:
	var pet_data := _get_existing_pet_data(_normalize_pet_id(pet_id))
	if pet_data.is_empty():
		return get_empty_reward_counts()
	return LingpetEnhancementBuffStore.reward_counts_snapshot(pet_data)


func get_reward_signature(pet_id: String) -> String:
	return str(get_cumulative_rewards(pet_id).get("signature", LingpetEnhancementBuffStore.empty_reward_signature()))


static func get_empty_reward_counts() -> Dictionary:
	return LingpetEnhancementBuffStore.get_empty_reward_counts()


static func get_requirement_for_level(_current_level: int) -> float:
	return 0.0


static func get_reward_for_level(_level: int) -> Dictionary:
	return {"type": REWARD_TYPE_NO_REWARD, "label": "보상 없음", "no_reward": true}


func get_guardian_enhancement_skill_availability(pet_id: String) -> Dictionary:
	return {
		# S2 노출 차단: 가용성도 획득가능 풀 기준 — 안장만 있는 2번째 항목으로
		# 2차 액티브 해금 보상이 열리면 안 된다.
		"has_second_active": LingpetCatalog.get_acquirable_active_skill_pool(pet_id).size() >= 2,
		"has_second_passive": LingpetCatalog.get_passive_skill_pool(pet_id).size() >= 2,
	}


func set_unlock_choice_candidates(pet_id: String, reward_type: String, candidates: Array) -> void:
	var normalized_pet_id := _normalize_pet_id(pet_id)
	var choice_key := _unlock_choice_key(reward_type)
	if normalized_pet_id.is_empty() or choice_key.is_empty():
		return
	var normalized_candidates := _normalize_choice_candidates(candidates)
	if normalized_candidates.size() < 2:
		return
	var pet_data := _get_or_create_pet_data(normalized_pet_id)
	var pool: Dictionary = pet_data.get("unlock_candidate_pool", {}) as Dictionary
	pool[choice_key] = normalized_candidates
	pet_data["unlock_candidate_pool"] = pool
	var pending: Dictionary = pet_data.get("pending_unlock_choices", {}) as Dictionary
	if not (pet_data.get("resolved_unlock_choices", {}) as Dictionary).has(choice_key):
		pending[choice_key] = {
			"type": reward_type,
			"choice_key": choice_key,
			"candidates": normalized_candidates.duplicate(),
		}
		pet_data["pending_unlock_choices"] = pending
	_profile_revision += 1
	_pets[normalized_pet_id] = pet_data


func get_pending_unlock_choices(pet_id: String) -> Dictionary:
	var pet_data := _get_existing_pet_data(_normalize_pet_id(pet_id))
	return (pet_data.get("pending_unlock_choices", {}) as Dictionary).duplicate(true)


func get_resolved_unlock_choices(pet_id: String) -> Dictionary:
	var pet_data := _get_existing_pet_data(_normalize_pet_id(pet_id))
	return (pet_data.get("resolved_unlock_choices", {}) as Dictionary).duplicate(true)


func resolve_single_unlock(pet_id: String, reward_type: String, only_id: String) -> Dictionary:
	var selected := only_id.strip_edges()
	if selected.is_empty():
		return {"accepted": false, "blocked_reason": "missing_selection"}
	return apply_resolved_unlock_choice(pet_id, reward_type, selected, [selected])


func resolve_random_unlock(pet_id: String, reward_type: String) -> Dictionary:
	var normalized_pet_id := _normalize_pet_id(pet_id)
	var choice_key := _unlock_choice_key(reward_type)
	if normalized_pet_id.is_empty() or choice_key.is_empty():
		return {"accepted": false, "blocked_reason": "not_unlock_type"}
	var pet_data := _get_existing_pet_data(normalized_pet_id)
	var pending: Dictionary = pet_data.get("pending_unlock_choices", {}) as Dictionary
	var choice: Dictionary = pending.get(choice_key, {}) as Dictionary
	var candidates := _normalize_choice_candidates(choice.get("candidates", []) as Array)
	if candidates.is_empty():
		return {"accepted": false, "blocked_reason": "missing_candidates"}
	return apply_resolved_unlock_choice(
		normalized_pet_id,
		reward_type,
		candidates[randi() % candidates.size()],
		candidates
	)


func apply_resolved_unlock_choice(
	pet_id: String,
	reward_type: String,
	selected_id: String,
	candidates: Array
) -> Dictionary:
	var normalized_pet_id := _normalize_pet_id(pet_id)
	var choice_key := _unlock_choice_key(reward_type)
	var selected := selected_id.strip_edges()
	var normalized_candidates := _normalize_choice_candidates(candidates)
	if normalized_pet_id.is_empty() or choice_key.is_empty() or selected.is_empty():
		return {"accepted": false, "blocked_reason": "invalid_selection"}
	if not normalized_candidates.has(selected):
		return {"accepted": false, "blocked_reason": "invalid_selection"}
	var pet_data := _get_or_create_pet_data(normalized_pet_id)
	var resolved: Dictionary = pet_data.get("resolved_unlock_choices", {}) as Dictionary
	if resolved.has(choice_key):
		return {"accepted": false, "blocked_reason": "already_resolved"}
	var rejected: Array[String] = []
	for candidate in normalized_candidates:
		if candidate != selected:
			rejected.append(candidate)
	var resolved_choice := {
		"type": reward_type,
		"choice_key": choice_key,
		"selected": selected,
		"rejected": rejected,
		"candidates": normalized_candidates.duplicate(),
		"auto": true,
		"random": normalized_candidates.size() > 1,
	}
	resolved[choice_key] = resolved_choice
	pet_data["resolved_unlock_choices"] = resolved
	var counts := LingpetEnhancementBuffStore.reward_counts_snapshot(pet_data)
	LingpetEnhancementBuffStore.apply_reward_type_to_counts(counts, reward_type)
	counts["signature"] = LingpetEnhancementBuffStore.build_reward_signature(counts)
	pet_data[LingpetEnhancementBuffStore.REWARD_COUNTS_KEY] = counts
	var pending: Dictionary = pet_data.get("pending_unlock_choices", {}) as Dictionary
	pending.erase(choice_key)
	pet_data["pending_unlock_choices"] = pending
	_profile_revision += 1
	_pets[normalized_pet_id] = pet_data
	_dirty = true
	return {"accepted": true, "choice": resolved_choice.duplicate(true)}


func _seed_present_skill(pet_data: Dictionary, reward_type: String, present_id: String) -> void:
	var selected := present_id.strip_edges()
	var choice_key := _unlock_choice_key(reward_type)
	if choice_key.is_empty():
		return
	var counts := LingpetEnhancementBuffStore.reward_counts_snapshot(pet_data)
	var seeded: Dictionary = pet_data.get(LOADOUT_SEEDED_UNLOCKS_KEY, {}) as Dictionary
	var earned: Dictionary = pet_data.get(ENHANCEMENT_EARNED_UNLOCKS_KEY, {}) as Dictionary
	if selected.is_empty():
		if bool(seeded.get(choice_key, false)) and not bool(earned.get(choice_key, false)):
			_set_unlock_count(counts, reward_type, false)
			var resolved_for_empty: Dictionary = pet_data.get("resolved_unlock_choices", {}) as Dictionary
			var seeded_choice: Dictionary = resolved_for_empty.get(choice_key, {}) as Dictionary
			if str(seeded_choice.get("source", "")) == "loadout":
				resolved_for_empty.erase(choice_key)
				pet_data["resolved_unlock_choices"] = resolved_for_empty
		seeded[choice_key] = false
		counts["signature"] = LingpetEnhancementBuffStore.build_reward_signature(counts)
		pet_data[LingpetEnhancementBuffStore.REWARD_COUNTS_KEY] = counts
		pet_data[LOADOUT_SEEDED_UNLOCKS_KEY] = seeded
		return
	LingpetEnhancementBuffStore.apply_reward_type_to_counts(counts, reward_type)
	counts["signature"] = LingpetEnhancementBuffStore.build_reward_signature(counts)
	pet_data[LingpetEnhancementBuffStore.REWARD_COUNTS_KEY] = counts
	seeded[choice_key] = true
	pet_data[LOADOUT_SEEDED_UNLOCKS_KEY] = seeded
	var resolved: Dictionary = pet_data.get("resolved_unlock_choices", {}) as Dictionary
	var previous_choice: Dictionary = resolved.get(choice_key, {}) as Dictionary
	if not resolved.has(choice_key) or str(previous_choice.get("source", "")) == "loadout":
		resolved[choice_key] = {
			"type": reward_type,
			"choice_key": choice_key,
			"selected": selected,
			"rejected": [],
			"candidates": [selected],
			"auto": true,
			"random": false,
			"source": "loadout",
		}
		pet_data["resolved_unlock_choices"] = resolved


func _mark_enhancement_earned_unlock(pet_data: Dictionary, reward_type: String) -> void:
	var choice_key := _unlock_choice_key(reward_type)
	if choice_key.is_empty():
		return
	var earned: Dictionary = pet_data.get(ENHANCEMENT_EARNED_UNLOCKS_KEY, {}) as Dictionary
	earned[choice_key] = true
	pet_data[ENHANCEMENT_EARNED_UNLOCKS_KEY] = earned


static func _set_unlock_count(counts: Dictionary, reward_type: String, value: bool) -> void:
	match reward_type:
		REWARD_TYPE_ACTIVE_UNLOCK:
			counts["active_unlocked"] = value
		REWARD_TYPE_PASSIVE_UNLOCK:
			counts["passive_unlocked"] = value
		REWARD_TYPE_SECOND_ACTIVE_UNLOCK:
			counts["second_active_unlocked"] = value
		REWARD_TYPE_SECOND_PASSIVE_UNLOCK:
			counts["second_passive_unlocked"] = value


func _get_or_create_pet_data(pet_id: String) -> Dictionary:
	if _pets.has(pet_id) and _pets.get(pet_id) is Dictionary:
		return _pets.get(pet_id) as Dictionary
	var pet_data := {
		"pet_id": pet_id,
		"reward_motion_style": MOTION_STYLE_PATROL,
		"active_skill_base_level": 1,
		"passive_skill_base_level": 1,
		"reward_counts": get_empty_reward_counts(),
		"unlock_candidate_pool": {},
		"pending_unlock_choices": {},
		"resolved_unlock_choices": {},
		LOADOUT_SEEDED_UNLOCKS_KEY: {},
		ENHANCEMENT_EARNED_UNLOCKS_KEY: {},
	}
	_duration_state.initialize_pet_state(pet_data)
	LingpetEnhancementBuffStore.initialize_pet_state(pet_data)
	_profile_revision += 1
	_pets[pet_id] = pet_data
	return pet_data


func _get_existing_pet_data(pet_id: String) -> Dictionary:
	if _pets.has(pet_id) and _pets.get(pet_id) is Dictionary:
		return _pets.get(pet_id) as Dictionary
	return {}


func _sanitize_pet_run_state(pet_data: Dictionary) -> Dictionary:
	var pet_copy := pet_data.duplicate(true)
	for retired_key in RETIRED_RUN_STATE_KEYS:
		pet_copy.erase(retired_key)
	pet_copy = _duration_state.sanitize_pet_run_state(pet_copy)
	pet_copy = LingpetEnhancementBuffStore.sanitize_pet_run_state(pet_copy)
	return pet_copy


static func _normalize_motion_style(value: String) -> String:
	return MOTION_STYLE_PATROL if value.strip_edges().to_lower() == MOTION_STYLE_PATROL else MOTION_STYLE_FLIGHT


static func _normalize_choice_candidates(candidates: Array) -> Array[String]:
	var result: Array[String] = []
	for raw_candidate in candidates:
		var candidate := str(raw_candidate).strip_edges()
		if not candidate.is_empty() and not result.has(candidate):
			result.append(candidate)
	return result


static func _unlock_choice_key(reward_type: String) -> String:
	match reward_type:
		REWARD_TYPE_ACTIVE_UNLOCK:
			return "active"
		REWARD_TYPE_PASSIVE_UNLOCK:
			return "passive"
		REWARD_TYPE_SECOND_ACTIVE_UNLOCK:
			return "second_active"
		REWARD_TYPE_SECOND_PASSIVE_UNLOCK:
			return "second_passive"
	return ""


static func _normalize_pet_id(value: String) -> String:
	return value.strip_edges().to_lower()

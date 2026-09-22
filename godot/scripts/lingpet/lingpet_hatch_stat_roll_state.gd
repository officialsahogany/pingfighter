extends RefCounted

const LingpetGuardianStarPresentation := preload(
	"res://scripts/lingpet/lingpet_guardian_star_presentation.gd"
)
const LingpetDurationState := preload("res://scripts/lingpet/lingpet_duration_state.gd")

const SAVE_KEY := "hatch_stat_rolls"
const LEGACY_MOBILITY_KEY := "hatch_mobility_headstart"
const LEGACY_DEFENSE_KEY := "hatch_defense_headstart"
const LEGACY_SET_KEY := "hatch_stat_roll_set"
const GUARDIAN_OFFER_PROFILE_KEY := "guardian_offer_profile"
const GUARDIAN_STAR_MIN := 1
const GUARDIAN_STAR_MAX := 5

var _rolls: Dictionary = {}
var _profile_revision := 0


func get_profile_revision() -> int:
	return _profile_revision


func reset_for_new_run() -> void:
	_profile_revision += 1
	_rolls.clear()


func export_run_state() -> Dictionary:
	var rolls_copy := {}
	for raw_pet_id in _rolls.keys():
		var pet_id := _normalize_raw_pet_id(str(raw_pet_id))
		var roll: Variant = _rolls.get(raw_pet_id, {})
		if pet_id.is_empty() or not (roll is Dictionary):
			continue
		rolls_copy[pet_id] = _sanitize_roll(roll as Dictionary)
	return {SAVE_KEY: rolls_copy}


func import_run_state(data: Dictionary) -> void:
	_profile_revision += 1
	_rolls.clear()
	var raw_rolls: Variant = data.get(SAVE_KEY, {})
	if raw_rolls is Dictionary:
		for raw_pet_id in (raw_rolls as Dictionary).keys():
			var pet_id := _normalize_raw_pet_id(str(raw_pet_id))
			var raw_roll: Variant = (raw_rolls as Dictionary).get(raw_pet_id, {})
			if not pet_id.is_empty() and raw_roll is Dictionary:
				_profile_revision += 1
				_rolls[pet_id] = _sanitize_roll(raw_roll as Dictionary)

	# Compatibility reader for saves written while hatch individuality lived in
	# the retired progression owner's per-pet dictionary. New exports never write them.
	var legacy_pets: Variant = data.get("pets", {})
	if legacy_pets is Dictionary:
		for raw_pet_id in (legacy_pets as Dictionary).keys():
			var pet_id := _normalize_raw_pet_id(str(raw_pet_id))
			var raw_pet: Variant = (legacy_pets as Dictionary).get(raw_pet_id, {})
			if pet_id.is_empty() or _rolls.has(pet_id) or not (raw_pet is Dictionary):
				continue
			var legacy_pet := raw_pet as Dictionary
			if not bool(legacy_pet.get(LEGACY_SET_KEY, false)):
				continue
			_profile_revision += 1
			_rolls[pet_id] = _sanitize_roll({
				"mobility": legacy_pet.get(LEGACY_MOBILITY_KEY, 0.0),
				"defense": legacy_pet.get(LEGACY_DEFENSE_KEY, 0.0),
			})


func set_hatch_stat_roll(
	pet_id: String,
	mobility_headstart: float,
	defense_headstart: float
) -> Dictionary:
	var normalized_pet_id := _normalize_raw_pet_id(pet_id)
	if normalized_pet_id.is_empty():
		return get_empty_hatch_stat_roll()
	var next_roll := {
		"mobility": mobility_headstart,
		"defense": defense_headstart,
	}
	var current_roll_value: Variant = _rolls.get(normalized_pet_id, {})
	if current_roll_value is Dictionary:
		var current_profile_value: Variant = (current_roll_value as Dictionary).get(
			GUARDIAN_OFFER_PROFILE_KEY,
			{}
		)
		if current_profile_value is Dictionary and not (current_profile_value as Dictionary).is_empty():
			next_roll[GUARDIAN_OFFER_PROFILE_KEY] = (current_profile_value as Dictionary).duplicate(true)
	_profile_revision += 1
	_rolls[normalized_pet_id] = _sanitize_roll(next_roll)
	return get_hatch_stat_roll(normalized_pet_id)


func set_guardian_offer_profile(pet_id: String, raw_profile: Dictionary) -> Dictionary:
	var normalized_pet_id := _normalize_raw_pet_id(pet_id)
	if normalized_pet_id.is_empty():
		return {}
	var profile := _sanitize_guardian_offer_profile(raw_profile)
	if profile.is_empty():
		return {}
	var current_roll := get_hatch_stat_roll(normalized_pet_id)
	_profile_revision += 1
	_rolls[normalized_pet_id] = _sanitize_roll({
		"mobility": current_roll.get("mobility", 0.0),
		"defense": current_roll.get("defense", 0.0),
		GUARDIAN_OFFER_PROFILE_KEY: profile,
	})
	return get_guardian_offer_profile(normalized_pet_id)


func ensure_guardian_rating(
	pet_id: String,
	current_profile: Object,
	duration_pool_max: float
) -> Dictionary:
	return recalculate_guardian_rating(pet_id, current_profile, duration_pool_max)


func recalculate_guardian_rating(
	pet_id: String,
	current_profile: Object,
	duration_pool_max: float
) -> Dictionary:
	var normalized_pet_id := _normalize_pet_id(pet_id, current_profile)
	if normalized_pet_id.is_empty() or current_profile == null:
		return {"accepted": false, "blocked_reason": "missing_profile"}
	var stored_profile := get_guardian_offer_profile(normalized_pet_id)
	if current_profile.has_method("set_guardian_offer_profile"):
		current_profile.set_guardian_offer_profile(stored_profile)
	var computed := LingpetGuardianStarPresentation.compute_from_profile(
		current_profile,
		duration_pool_max
	)
	var computed_score := float(computed.get("guardian_quality_score", 0.0))
	var computed_star := int(computed.get("guardian_star_rating", GUARDIAN_STAR_MIN))
	var had_recorded_rating := (
		stored_profile.has("guardian_quality_score")
		and int(stored_profile.get("guardian_star_rating", 0)) > 0
	)
	if (
		had_recorded_rating
		and is_equal_approx(
			float(stored_profile.get("guardian_quality_score", -1.0)),
			computed_score
		)
		and int(stored_profile.get("guardian_star_rating", 0)) == computed_star
	):
		if current_profile.has_method("set_guardian_offer_profile"):
			current_profile.set_guardian_offer_profile(stored_profile)
		return {
			"accepted": false,
			"blocked_reason": "rating_current",
			"pet_id": normalized_pet_id,
			"guardian_quality_score": computed_score,
			"guardian_star_rating": computed_star,
			"guardian_offer_profile": stored_profile,
		}
	# Merge only the live rating cache. In particular, guardian_price_gold is an
	# offer-creation value and must never be recomputed by a growth/display refresh.
	stored_profile["guardian_quality_score"] = computed_score
	stored_profile["guardian_star_rating"] = computed_star
	var recorded_profile := set_guardian_offer_profile(normalized_pet_id, stored_profile)
	if recorded_profile.is_empty():
		return {"accepted": false, "blocked_reason": "record_failed"}
	if current_profile.has_method("set_guardian_offer_profile"):
		current_profile.set_guardian_offer_profile(recorded_profile)
	return {
		"accepted": true,
		"migration_recorded": not had_recorded_rating,
		"recalculation_recorded": had_recorded_rating,
		"pet_id": normalized_pet_id,
		"guardian_quality_score": float(recorded_profile.get("guardian_quality_score", 0.0)),
		"guardian_star_rating": int(recorded_profile.get("guardian_star_rating", 0)),
		"guardian_offer_profile": recorded_profile,
	}


func get_guardian_offer_profile(pet_id: String) -> Dictionary:
	var roll := get_hatch_stat_roll(pet_id)
	var profile_value: Variant = roll.get(GUARDIAN_OFFER_PROFILE_KEY, {})
	return (profile_value as Dictionary).duplicate(true) if profile_value is Dictionary else {}


func forget_hatch_stat_roll(pet_id: String) -> bool:
	var normalized_pet_id := _normalize_raw_pet_id(pet_id)
	if normalized_pet_id.is_empty() or not _rolls.has(normalized_pet_id):
		return false
	_profile_revision += 1
	_rolls.erase(normalized_pet_id)
	return true


func has_hatch_stat_roll(pet_id: String) -> bool:
	return _rolls.has(_normalize_raw_pet_id(pet_id))


func get_hatch_stat_roll(pet_id: String) -> Dictionary:
	var normalized_pet_id := _normalize_raw_pet_id(pet_id)
	if normalized_pet_id.is_empty() or not _rolls.has(normalized_pet_id):
		return get_empty_hatch_stat_roll()
	var result := _sanitize_roll(_rolls.get(normalized_pet_id, {}) as Dictionary)
	result["has_roll"] = true
	return result


static func get_empty_hatch_stat_roll() -> Dictionary:
	return {"mobility": 0.0, "defense": 0.0, "has_roll": false}


func roll_item_egg_hatch_traits(
	pet_id: String,
	loadout_state: Object,
	item_egg_profile: Object,
	preserve_existing_loadout: bool = false,
	duration_pool_max: float = 0.0
) -> bool:
	# Item-egg hatches (a coexisting egg absorbed while a companion stays active, or an overflow
	# slot-replace) must roll the SAME hatch loadout + stat headstart that regular hatches roll.
	# The loadout write intentionally stays unsynced: this helper invalidates the owner-loadout
	# sync key so the next owner sync republishes the loadouts dictionary without stealing the
	# active companion's published skill level.
	if pet_id == "" or loadout_state == null or item_egg_profile == null:
		return false
	var stored_loadout: Dictionary = loadout_state.get_stored_loadout(pet_id)
	if not preserve_existing_loadout or stored_loadout.is_empty():
		loadout_state.roll_and_store_pet_loadout_unsynced(pet_id, null)
	if loadout_state.has_method("invalidate_owner_loadout_sync_for_runtime"):
		loadout_state.invalidate_owner_loadout_sync_for_runtime()
	item_egg_profile.set_pet_id(pet_id)
	ensure_roll(pet_id, item_egg_profile, "patrol")
	var loadout: Dictionary = loadout_state.get_stored_loadout(pet_id)
	if loadout.is_empty():
		loadout = loadout_state.get_loadout(pet_id)
	item_egg_profile.set_loadout_from_data(loadout)
	var hatch_roll := get_hatch_stat_roll(pet_id)
	item_egg_profile.set_hatch_stat_roll(
		float(hatch_roll.get("mobility", 0.0)),
		float(hatch_roll.get("defense", 0.0))
	)
	item_egg_profile.set_guardian_offer_profile(get_guardian_offer_profile(pet_id))
	ensure_guardian_rating(pet_id, item_egg_profile, duration_pool_max)
	return true


func ensure_roll(
	pet_id: String,
	current_profile: Object,
	patrol_motion_style: String
) -> Dictionary:
	if current_profile == null:
		return {
			"accepted": false,
			"blocked_reason": "missing_state",
		}
	var normalized_pet_id := _normalize_pet_id(pet_id, current_profile)
	if normalized_pet_id == "":
		return {
			"accepted": false,
			"blocked_reason": "missing_pet_id",
		}
	if has_hatch_stat_roll(normalized_pet_id):
		return {
			"accepted": false,
			"blocked_reason": "already_set",
			"pet_id": normalized_pet_id,
		}
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var mobility_headstart: float = rng.randf()
	var defense_headstart: float = rng.randf()
	var motion_style := ""
	if current_profile.has_method("get_guardian_motion_style"):
		motion_style = str(current_profile.get_guardian_motion_style())
	if motion_style != patrol_motion_style:
		defense_headstart = 0.0
	var result := set_hatch_stat_roll(normalized_pet_id, mobility_headstart, defense_headstart)
	result["accepted"] = true
	result["pet_id"] = normalized_pet_id
	return result


func _normalize_pet_id(pet_id: String, current_profile: Object) -> String:
	if current_profile != null and current_profile.has_method("normalize_pet_id"):
		return str(current_profile.normalize_pet_id(pet_id))
	return _normalize_raw_pet_id(pet_id)


static func _sanitize_roll(raw_roll: Dictionary) -> Dictionary:
	var result := {
		"mobility": clampf(float(raw_roll.get("mobility", 0.0)), 0.0, 1.0),
		"defense": clampf(float(raw_roll.get("defense", 0.0)), 0.0, 1.0),
	}
	var offer_profile_value: Variant = raw_roll.get(GUARDIAN_OFFER_PROFILE_KEY, {})
	if offer_profile_value is Dictionary:
		var offer_profile := _sanitize_guardian_offer_profile(offer_profile_value as Dictionary)
		if not offer_profile.is_empty():
			result[GUARDIAN_OFFER_PROFILE_KEY] = offer_profile
	return result


static func _sanitize_guardian_offer_profile(raw_profile: Dictionary) -> Dictionary:
	if raw_profile.is_empty():
		return {}
	var result := {}
	if raw_profile.has("patrol_speed_default"):
		result["patrol_speed_default"] = clampf(float(raw_profile.get("patrol_speed_default", 120.0)), 120.0, 500.0)
	if raw_profile.has("patrol_speed_min"):
		result["patrol_speed_min"] = maxf(0.0, float(raw_profile.get("patrol_speed_min", 120.0)))
	if raw_profile.has("patrol_speed_max"):
		result["patrol_speed_max"] = maxf(0.0, float(raw_profile.get("patrol_speed_max", 120.0)))
	if raw_profile.has("hit_gauge_gain"):
		result["hit_gauge_gain"] = clampf(float(raw_profile.get("hit_gauge_gain", 40.0)), 40.0, 120.0)
	if raw_profile.has("defense_or_appearance"):
		result["defense_or_appearance"] = clampf(float(raw_profile.get("defense_or_appearance", 0.15)), 0.15, 0.80)
	if raw_profile.has("defense_rate"):
		result["defense_rate"] = clampf(float(raw_profile.get("defense_rate", 0.0)), 0.0, 0.80)
	if raw_profile.has("appearance_rate"):
		result["appearance_rate"] = clampf(float(raw_profile.get("appearance_rate", 0.0)), 0.0, 0.80)
	if raw_profile.has("duration_pool_max"):
		result["duration_pool_max"] = clampf(
			float(raw_profile.get("duration_pool_max", LingpetDurationState.SPRING_OFFER_VITALITY_MIN)),
			LingpetDurationState.SPRING_OFFER_VITALITY_MIN,
			LingpetDurationState.SPRING_OFFER_VITALITY_MAX
		)
	if raw_profile.has("guardian_quality_score"):
		result["guardian_quality_score"] = clampf(float(raw_profile.get("guardian_quality_score", 0.0)), 0.0, 1.0)
	if raw_profile.has("guardian_star_rating"):
		var raw_rating := int(raw_profile.get("guardian_star_rating", 0))
		result["guardian_star_rating"] = (
			clampi(raw_rating, GUARDIAN_STAR_MIN, GUARDIAN_STAR_MAX) if raw_rating > 0 else 0
		)
	if raw_profile.has("guardian_price_gold"):
		result["guardian_price_gold"] = maxi(0, int(raw_profile.get("guardian_price_gold", 0)))
	if (
		result.has("patrol_speed_min")
		and result.has("patrol_speed_max")
		and float(result.get("patrol_speed_min", 0.0)) > float(result.get("patrol_speed_max", 0.0))
	):
		var held := float(result.get("patrol_speed_min", 0.0))
		result["patrol_speed_min"] = float(result.get("patrol_speed_max", 0.0))
		result["patrol_speed_max"] = held
	return result


static func _normalize_raw_pet_id(pet_id: String) -> String:
	return pet_id.strip_edges().to_lower()

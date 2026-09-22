extends RefCounted

const LingpetDurationState := preload("res://scripts/lingpet/lingpet_duration_state.gd")

const STAR_GLYPH := "★"
const STAR_MIN := 1
const STAR_MAX := 5
const MAX_SKILL_SLOT_COUNT := 2
# Vitality quality (사용자 2026-09-22): the normal band runs from the hatch floor
# to the enhancement ceiling (35~80초). Premium vitality (130초 이상) is a separate
# grade: full vitality quality plus a fixed score bonus that lifts the card into
# the 4~5성 band (0.16 + 0.45 = 0.61 >= the 4성 floor even with every other lane at
# zero), and a premium price surcharge in the tuning owner.
const VITALITY_QUALITY_MIN := LingpetDurationState.SPRING_OFFER_VITALITY_MIN
const VITALITY_QUALITY_MAX := LingpetDurationState.DURATION_ENHANCED_MAX
const VITALITY_PREMIUM_MIN := LingpetDurationState.SPRING_OFFER_VITALITY_PREMIUM_MIN
const VITALITY_PREMIUM_MAX := LingpetDurationState.SPRING_OFFER_VITALITY_MAX
const PREMIUM_VITALITY_SCORE_BONUS := 0.45


static func is_premium_vitality(duration_pool_max: float) -> bool:
	return duration_pool_max >= VITALITY_PREMIUM_MIN - 0.0005


static func normalized_quality(loadout: Dictionary, stats: Dictionary) -> Dictionary:
	var active_level := clampi(int(loadout.get("active_skill_level", 1)), 1, 3)
	var passive_level := clampi(int(loadout.get("passive_skill_level", 1)), 1, 3)
	var second_active_id := str(loadout.get("second_active_skill_id", "")).strip_edges()
	var second_passive_id := str(loadout.get("second_passive_skill_id", "")).strip_edges()
	var second_active_level := clampi(int(loadout.get("second_active_skill_level", 1)), 1, 3)
	var second_passive_level := clampi(int(loadout.get("second_passive_skill_level", 1)), 1, 3)
	var active := 0.55 * float(active_level - 1) / 2.0
	if not second_active_id.is_empty():
		active += 0.25 + 0.20 * float(second_active_level - 1) / 2.0
	var passive := 0.55 * float(passive_level - 1) / 2.0
	if not second_passive_id.is_empty():
		passive += 0.25 + 0.20 * float(second_passive_level - 1) / 2.0
	var vitality_value := float(stats.get("duration_pool_max", VITALITY_QUALITY_MIN))
	var premium := is_premium_vitality(vitality_value)
	return {
		"active": clampf(active, 0.0, 1.0),
		"passive": clampf(passive, 0.0, 1.0),
		"vitality": 1.0 if premium else clampf(
			(vitality_value - VITALITY_QUALITY_MIN) / (VITALITY_QUALITY_MAX - VITALITY_QUALITY_MIN),
			0.0,
			1.0
		),
		"vitality_premium": clampf(
			(vitality_value - VITALITY_PREMIUM_MIN) / (VITALITY_PREMIUM_MAX - VITALITY_PREMIUM_MIN),
			0.0,
			1.0
		) if premium else 0.0,
		"premium_vitality": premium,
		"defense": clampf((float(stats.get("defense_or_appearance", 0.15)) - 0.15) / 0.65, 0.0, 1.0),
		"move": clampf((float(stats.get("patrol_speed_default", 120.0)) - 120.0) / 380.0, 0.0, 1.0),
		"vigor": clampf((float(stats.get("hit_gauge_gain", 40.0)) - 40.0) / 80.0, 0.0, 1.0),
	}


static func compute_from_loadout_and_stats(loadout: Dictionary, stats: Dictionary) -> Dictionary:
	var quality := normalized_quality(loadout, stats)
	var score := clampf(
		0.30 * float(quality.get("active", 0.0))
		+ 0.22 * float(quality.get("passive", 0.0))
		+ 0.16 * float(quality.get("vitality", 0.0))
		+ 0.12 * float(quality.get("defense", 0.0))
		+ 0.10 * float(quality.get("move", 0.0))
		+ 0.10 * float(quality.get("vigor", 0.0))
		+ (PREMIUM_VITALITY_SCORE_BONUS if bool(quality.get("premium_vitality", false)) else 0.0),
		0.0,
		1.0
	)
	return {
		"guardian_quality_score": score,
		"guardian_star_rating": star_rating_for_score(score),
		"normalized_quality": quality,
	}


# This is deliberately a pure calculation. Creation records its result once;
# current-profile owners call it again after growth and before display so the
# persisted score/rating remains a cache of the Guardian's live abilities.
static func compute_from_profile(profile: Object, duration_pool_max: float) -> Dictionary:
	if profile == null:
		return compute_from_loadout_and_stats({}, {"duration_pool_max": duration_pool_max})
	var loadout := {
		"active_skill_id": _profile_skill_id(profile, true, 0),
		"passive_skill_id": _profile_skill_id(profile, false, 0),
		"active_skill_level": _profile_skill_level(profile, true, 0),
		"passive_skill_level": _profile_skill_level(profile, false, 0),
		"second_active_skill_id": _profile_skill_id(profile, true, 1),
		"second_passive_skill_id": _profile_skill_id(profile, false, 1),
		"second_active_skill_level": _profile_skill_level(profile, true, 1),
		"second_passive_skill_level": _profile_skill_level(profile, false, 1),
	}
	var motion_style := str(profile.call("get_guardian_motion_style")) if profile.has_method("get_guardian_motion_style") else "patrol"
	var defense_stat := "defense_rate" if motion_style == "patrol" else "appearance_rate"
	return compute_from_loadout_and_stats(loadout, {
		"duration_pool_max": duration_pool_max,
		"defense_or_appearance": _profile_stat(profile, defense_stat, 0.15),
		"patrol_speed_default": _profile_stat(profile, "patrol_speed_default", 120.0),
		"hit_gauge_gain": _profile_stat(profile, "hit_gauge_gain", 40.0),
	})


static func star_rating_for_score(score: float) -> int:
	var normalized_score := clampf(score, 0.0, 1.0)
	if normalized_score < 0.20:
		return 1
	if normalized_score < 0.40:
		return 2
	if normalized_score < 0.60:
		return 3
	if normalized_score < 0.80:
		return 4
	return 5


static func star_text(star_rating: int) -> String:
	return STAR_GLYPH.repeat(clampi(star_rating, STAR_MIN, STAR_MAX))


static func format_name(display_name: String, star_rating: int) -> String:
	var normalized_name := display_name.strip_edges()
	var stars := star_text(star_rating)
	return stars if normalized_name.is_empty() else "%s %s" % [normalized_name, stars]


static func _profile_skill_id(profile: Object, active: bool, slot: int) -> String:
	if slot < 0 or slot >= MAX_SKILL_SLOT_COUNT:
		return ""
	var method_name := "get_skill_id" if active else "get_passive_skill_id_for_slot"
	if not profile.has_method(method_name):
		return ""
	return str(profile.call(method_name, slot)).strip_edges()


static func _profile_skill_level(profile: Object, active: bool, slot: int) -> int:
	if _profile_skill_id(profile, active, slot).is_empty():
		return 0
	var skill_method := "get_active_skill" if active else "get_passive_skill"
	if profile.has_method(skill_method):
		var skill_value: Variant = profile.call(skill_method, slot)
		if skill_value is Dictionary and not (skill_value as Dictionary).is_empty():
			return clampi(int((skill_value as Dictionary).get("level", 1)), 1, 3)
	var method_name := "get_active_skill_level_for_slot" if active else "get_passive_skill_level_for_slot"
	if not profile.has_method(method_name):
		return 0
	return clampi(int(profile.call(method_name, slot)), 1, 3)


static func _profile_stat(profile: Object, stat_name: String, fallback: float) -> float:
	if not profile.has_method("get_stat"):
		return fallback
	return float(profile.call("get_stat", stat_name, fallback))

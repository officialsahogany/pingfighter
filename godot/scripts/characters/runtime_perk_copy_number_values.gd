extends RefCounted

## Presentation-only projections of production numbers. Do not tune gameplay here.
const Progression := preload("res://scripts/characters/runtime_perk_progression.gd")
const Drive := preload("res://scripts/characters/smasher_drive_initial_bounce_resolver.gd")
const Smash := preload("res://scripts/characters/smasher_power_smash_hit_velocity_resolver.gd")


static func combo_values(level: int, runtime_state: Object = null) -> Dictionary:
	var bonus := {
		"drive_speed": Progression.get_value("combo_amplifier_chip", "drive_speed_bonus", level),
		"smash_speed": Progression.get_value("combo_amplifier_chip", "smash_speed_bonus", level),
		"drive_curve": Progression.get_value("combo_amplifier_chip", "drive_curve_bonus", level),
		"initial_boost_decay_reduction": Progression.get_value("combo_amplifier_chip", "initial_boost_decay_reduction", level),
	}
	# Callers supply the effective or offered level. Reusing the owned combo
	# query here would incorrectly substitute the owned level in offer previews.
	# Match the production query's final polish step for every lane.
	if runtime_state != null and runtime_state.has_method("get_perk_amplify_multiplier"):
		var multiplier := float(runtime_state.call("get_perk_amplify_multiplier", "combo_amplifier_chip"))
		for key: String in bonus:
			bonus[key] = float(bonus[key]) * multiplier
	return {
		"drive_cap_pct": Drive.SMASHER_DRIVE_COMBO_SPEED_CAP * (1.0 + float(bonus.get("drive_speed", 0.0))) * 100.0,
		"smash_cap_pct": Smash.POWER_SMASH_COMBO_SPEED_CAP * (1.0 + float(bonus.get("smash_speed", 0.0))) * 100.0,
		"curve_pct": float(bonus.get("drive_curve", 0.0)) * 100.0,
		"decay_pct": clampf(float(bonus.get("initial_boost_decay_reduction", 0.0)), 0.0, 1.0) * 100.0,
	}

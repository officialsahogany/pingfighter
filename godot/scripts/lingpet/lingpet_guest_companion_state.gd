extends RefCounted

const Catalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
const AudioCleanup := preload("res://scripts/audio/gameplay_loop_audio_cleanup.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const SPEC := {
	"pet_id": "monkeyring",
	"active": {"monkeyring_banana_slice": 3, "monkeyring_wild_roar": 3},
	"passive": {"lingpet_tailwind_steps": 3, "lingpet_starlight_tracking": 3},
	"stat_scale": {"patrol_speed": 1.15, "defense_rate": 0.24, "hit_gauge_gain": 40.0},
}
const PROFILE_FIELDS := [
	"pet_id", "active_skill_id", "passive_skill_id", "active_skill_ids", "passive_skill_ids",
	"active_skill_levels", "passive_skill_levels", "active_slot_count", "passive_slot_count",
	"active_skill_level", "passive_skill_level", "enhancement_rewards", "enhancement_reward_signature",
	"_hatch_mobility_headstart", "_hatch_defense_headstart", "_guardian_offer_profile",
	"debug_second_active_unlocked", "debug_hit_gauge_gain_override",
	"guest_companion",
]
var active := false
var saved: Dictionary = {}
var passive_rail_entries: Array[Dictionary] = []


func begin(runtime: Object, owner: Object, registry: Object, spec: Dictionary) -> bool:
	if active:
		return true
	# This first guest is a fixed contract, never an acquisition/loadout route.
	if spec != SPEC or runtime.is_acquire_cutin_active() or runtime.is_hatch_break_active():
		return false
	var profile: Object = runtime.get("_current_profile")
	var fields := {}
	for key: String in PROFILE_FIELDS:
		var value: Variant = profile.get(key)
		fields[key] = value.duplicate(true) if value is Dictionary or value is Array else value
	var duration: Object = runtime.get("_guardian_run_state").get("_duration_state")
	var debug: Object = runtime.get("_debug_stat_overrides")
	saved = {
		"save": runtime.get_save_snapshot().duplicate(true), "profile": fields,
		"skills": runtime.get("_companion_skill_persistence").build_store_snapshot(),
		"drain_exempt": duration.is_drain_exempt_latched(),
		"elapsed": runtime.get("_guardian_active_elapsed"),
		"warning": runtime.get("_duration_warning_stage"),
		"facing_left": runtime.get("_companion_facing_left"),
		"debug": [debug.defense_rate_override, debug.appearance_rate_override, debug.move_speed_override],
	}
	# The store updates on pet switches. Capture live cooldown consumption in
	# this private suspension image without advancing or rewriting the store.
	var personal_id := str(runtime.get("_pet_id"))
	if not personal_id.is_empty():
		saved.skills.state_by_pet_id[personal_id] = runtime.get("_companion_skill_persistence").build_persistent_snapshot(
			runtime.get("_companion_skill_states"), profile.active_skill_ids)
	debug.defense_rate_override = -1.0
	debug.appearance_rate_override = -1.0
	debug.move_speed_override = -1.0
	runtime.call("_reset_companion_runtime_state", true, owner, registry)
	runtime.get("_companion_skill_persistence").reset_store()
	runtime.get("_guardian_transition_state").reset()
	active = true
	runtime.set("_pet_id", str(spec.pet_id))
	profile.set_pet_id(str(spec.pet_id))
	profile.guest_companion = true
	profile.clear_debug_overrides()
	profile.set_enhancement_rewards({})
	profile.set_hatch_stat_roll(0.0, 0.0)
	var active_ids: Array[String] = ["monkeyring_banana_slice", "monkeyring_wild_roar"]
	var passive_ids: Array[String] = ["lingpet_tailwind_steps", "lingpet_starlight_tracking"]
	profile.set_loadout("monkeyring_banana_slice", "lingpet_tailwind_steps", 3, 3,
		active_ids, spec.active, 2, passive_ids, spec.passive, 2)
	var stats := {"defense_rate": float(spec.stat_scale.defense_rate), "hit_gauge_gain": float(spec.stat_scale.hit_gauge_gain)}
	for key in ["patrol_speed_default", "patrol_speed_min", "patrol_speed_max"]:
		stats[key] = Catalog.get_stat(str(spec.pet_id), key, 100.0) * float(spec.stat_scale.patrol_speed)
	profile.set_guardian_offer_profile(stats)
	passive_rail_entries.clear()
	for slot in [0, 1]:
		var skill: Dictionary = profile.get_passive_skill(slot)
		passive_rail_entries.append({
			"id": skill.id, "label": skill.name, "description": skill.description,
			"skill_level": 3, "skill_level_label": LanguageSettings.format_guardian_skill_level(3),
			"trigger_type": "passive", "trigger_label": str(skill.get("category", "")),
			"progress": 1.0, "ready": true, "status": "ready", "used": false,
			"cooldown_remaining": 0.0, "cooldown_total": 0.0, "sort_remaining": 0.0,
			"flash": 0.0, "is_lingpet": true, "is_guest_passive": true,
			"card_texture_path": str(skill.get("icon_texture_path", "")),
		})
	duration.set_guest_drain_exempt(true)
	runtime.set("_state", runtime.STATE_COMPANION)
	runtime.set("_guardian_stowed", false)
	runtime.set("_guardian_active_elapsed", 0.0)
	runtime.set("_duration_warning_stage", 0)
	runtime.call("_initialize_companion_patrol", owner, false)
	runtime.call("_invalidate_runtime_snapshot_cache")
	runtime.call("_sync_owner", owner, registry)
	return true


func finish(runtime: Object, owner: Object, registry: Object) -> bool:
	if not active:
		return false
	var original := saved.duplicate(true)
	# Cancel launched fields and loops while the guest identity still owns them.
	runtime.call("_end_guardian_runtime_for_stow", owner, registry)
	runtime.call("_reset_companion_runtime_state", true, owner, registry)
	if registry != null:
		AudioCleanup.stop_guardian(registry.get_cached_instance("game_audio"))
	active = false
	saved.clear()
	passive_rail_entries.clear()
	# This is a suspension, not a save migration. The personal collection and
	# loadout owners stayed in place; do not run the acquisition/repair planner.
	runtime.set("_pet_id", str(original.save.pet_id))
	runtime.set("_state", str(original.save.state))
	runtime.set("_guardian_stowed", bool(original.save.guardian_stowed))
	runtime.set("_companion_pos", original.save.companion_pos)
	runtime.set("_companion_facing_left", bool(original.facing_left))
	runtime.get("_companion_motion_state").set("pos", original.save.companion_pos)
	var motion: Object = runtime.get("_companion_motion_state")
	for key in ["motion_style", "free_flight_target", "patrol_dir", "patrol_pause", "patrol_change_timer", "patrol_seed", "patrol_speed", "patrol_lane_y", "patrol_min_x", "patrol_max_x", "motion_speed_ratio", "motion_velocity", "ghost_alpha", "sortie_phase", "sortie_phase_timer"]:
		if original.save.has("companion_" + key): motion.set(key, original.save["companion_" + key])
	motion.motion_visible = bool(original.save.get("companion_visible", true))
	runtime.get("_egg_state").set("hatch_hits", int(original.save.hatch_hits))
	runtime.get("_guardian_run_state").import_run_state(original.save.guardian_run_state)
	runtime.get("_hatch_stat_roll_state").import_run_state(original.save.guardian_run_state)
	runtime.get("_spirit_water_drop_state").import_run_state(original.save.guardian_run_state)
	var profile: Object = runtime.get("_current_profile")
	for key: String in PROFILE_FIELDS:
		profile.set(key, original.profile[key])
	profile.call("_invalidate_metadata_cache")
	var duration: Object = runtime.get("_guardian_run_state").get("_duration_state")
	duration.set_guest_drain_exempt(false)
	duration.set("_drain_exempt_latched", bool(original.drain_exempt))
	runtime.get("_companion_skill_persistence").restore_store_snapshot(original.skills)
	runtime.get("_companion_skill_persistence").restore_current(str(runtime.get("_pet_id")),
		runtime.get("_companion_skill_states"), profile.active_skill_ids)
	runtime.set("_guardian_active_elapsed", float(original.elapsed))
	runtime.set("_duration_warning_stage", int(original.warning))
	var debug: Object = runtime.get("_debug_stat_overrides")
	debug.defense_rate_override = original.debug[0]
	debug.appearance_rate_override = original.debug[1]
	debug.move_speed_override = original.debug[2]
	runtime.call("_invalidate_runtime_snapshot_cache")
	runtime.call("_sync_owner", owner, registry)
	return true

extends RefCounted

const LingpetGuardianRunState := preload("res://scripts/lingpet/lingpet_guardian_run_state.gd")
const LingpetLoadoutCacheKeyBuilder := preload("res://scripts/lingpet/lingpet_loadout_cache_key_builder.gd")

var _loadout_cache_key_builder: Object = LingpetLoadoutCacheKeyBuilder.new()


func apply(
	pet_id: String,
	owner: Object,
	ensure: bool,
	randomize_missing: bool,
	current_profile: Object,
	loadout_state: Object,
	guardian_run_state: Object,
	unlock_loadout_reconciler: Object,
	hatch_stat_roll_state: Object,
	guardian_run_context_coordinator: Object,
	skill_runtime_host: Object,
	active_skill_slot_resolver: Object,
	snapshot_builder: Object
) -> void:
	if pet_id == "":
		loadout_state.set_skip_unlock_reconcile(false)
		if loadout_state.has_applied_runtime_cache():
			current_profile.set_enhancement_rewards(LingpetGuardianRunState.get_empty_reward_counts())
			current_profile.set_hatch_stat_roll(0.0, 0.0)
			if current_profile.has_method("set_guardian_offer_profile"):
				current_profile.set_guardian_offer_profile({})
			current_profile.set_loadout("", "")
			loadout_state.invalidate_runtime_and_snapshot_cache(snapshot_builder)
		return
	var reconciled_unlocks := false
	if not loadout_state.should_skip_unlock_reconcile() and unlock_loadout_reconciler.has_work(guardian_run_state, pet_id):
		reconciled_unlocks = unlock_loadout_reconciler.reconcile_for_runtime(
			owner,
			pet_id,
			current_profile,
			guardian_run_state,
			loadout_state,
			skill_runtime_host,
				snapshot_builder
			)
	var needs_rating_migration := _needs_guardian_rating_migration(
		pet_id,
		hatch_stat_roll_state
	)
	if not randomize_missing and not reconciled_unlocks and loadout_state.has_applied_runtime_cache():
		if not needs_rating_migration:
			return
	var loadout: Dictionary = {}
	if ensure:
		loadout = loadout_state.ensure_pet_loadout(owner, pet_id, null, randomize_missing)
	else:
		loadout = loadout_state.get_loadout(pet_id)
	if randomize_missing:
		hatch_stat_roll_state.ensure_roll(
			pet_id,
			current_profile,
			LingpetGuardianRunState.MOTION_STYLE_PATROL
		)
	guardian_run_context_coordinator.configure(
		pet_id,
		pet_id,
		current_profile,
		loadout_state,
		guardian_run_state,
		loadout
	)
	var hatch_roll: Dictionary = hatch_stat_roll_state.get_hatch_stat_roll(pet_id)
	var loadout_key := "%s:%d" % [_loadout_cache_key_builder.build_key(
		pet_id,
		loadout,
		guardian_run_state.get_reward_signature(pet_id)
	), hash(hatch_roll)]
	if (
		not randomize_missing
		and not needs_rating_migration
		and loadout_key == loadout_state.get_applied_runtime_cache_key()
	):
		return
	current_profile.set_loadout_from_data(loadout)
	guardian_run_context_coordinator.sync_current_profile(
		pet_id,
		pet_id,
		current_profile,
		loadout_state,
		guardian_run_state,
		loadout,
		hatch_stat_roll_state
	)
	# Missing-rating migration mutates the hatch owner during the sync. Seal the
	# post-migration state, not the stale key captured before that one-time write.
	hatch_roll = hatch_stat_roll_state.get_hatch_stat_roll(pet_id)
	loadout_key = "%s:%d" % [_loadout_cache_key_builder.build_key(
		pet_id,
		loadout,
		guardian_run_state.get_reward_signature(pet_id)
	), hash(hatch_roll)]
	loadout_state.mark_runtime_cache_applied(loadout_key)
	skill_runtime_host.prewarm_many(
		active_skill_slot_resolver.get_active_skill_ids_for_runtime(current_profile, skill_runtime_host)
	)


static func _needs_guardian_rating_migration(pet_id: String, state: Object) -> bool:
	if state == null or not state.has_method("get_guardian_offer_profile"):
		return false
	var stored_value: Variant = state.call("get_guardian_offer_profile", pet_id)
	if not (stored_value is Dictionary):
		return true
	return int((stored_value as Dictionary).get("guardian_star_rating", 0)) <= 0

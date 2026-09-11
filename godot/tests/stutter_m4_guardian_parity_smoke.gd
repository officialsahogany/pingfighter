extends "res://tools/stutter_m4_guardian_profile.gd"

const CostPolicy := preload("res://scripts/lingpet/lingpet_cost_policy.gd")
const LoadoutState := preload("res://scripts/lingpet/lingpet_loadout_state.gd")
const RailCard := preload("res://scripts/stages/common/lingpet_rail_card.gd")

class M4SoulClone:
	extends "res://scripts/lingpet/lingpet_soul_clone_skill.gd"
	# The shipped launch seed includes wall-clock milliseconds. Freeze only
	# that external input in this differential fixture; runtime code is intact.
	func _build_seed(_origin: Vector2, _owner: Object) -> int:
		return 17041


func _init() -> void:
	call_deferred("_run_m4_parity")


func _run_m4_parity() -> void:
	_verify_normalized_store()
	_verify_patrol_dir_recovers_after_defense_park()
	_verify_maribo_defense_hold_stops_walk_animation()
	_verify_walk_animation_freezes_when_update_skipped()
	_verify_starlight_pickup_hold_reads_idle()
	_verify_ring_dash_ground_pet_keeps_y_on_teleport()
	var evidence: Array = []
	for pet in ["orosha", "maribo", "rabi", "onimaru"]:
		var before := _capture_m4(pet, false)
		var after := _capture_m4(pet, true)
		var mismatches := 0
		for tick in range(before.trace.size()):
			if before.trace[tick] != after.trace[tick]:
				mismatches += 1
				if mismatches == 1:
					print("M4_FIRST_DIVERGENCE pet=%s tick=%d before=%s after=%s" % [pet, tick, str(before.trace[tick]), str(after.trace[tick])])
		_expect(mismatches == 0, "%s exact movement/skill/hit/animation/owner trace" % pet)
		_expect(before.rng_next == after.rng_next, "%s authoritative global RNG parity" % pet)
		_expect(int(after.moved_ticks) > 0, "%s trajectory seal must actually move" % pet)
		_expect(int(after.skill_triggers) > 0, "%s skill seal must actually launch" % pet)
		_expect(int(after.contacts) > 0, "%s hit seal must actually contact the ball" % pet)
		_expect(int(after.rail_full_snapshots) == 0, "%s GRT-028 production rail full-snapshot builds must be zero" % pet)
		evidence.append({"pet": pet, "mismatches": mismatches, "before": before, "after": after})
	CostPolicy.optimized = true
	var output := OS.get_environment("STUTTER_M4_SEAL_OUTPUT")
	if not output.is_empty():
		_expect(not FileAccess.file_exists(output), "preserve every previous seal trace")
		if not FileAccess.file_exists(output):
			var file := FileAccess.open(output, FileAccess.WRITE)
			file.store_string(JSON.stringify(evidence))
			file.close()
	print("stutter_m4_guardian_parity_smoke: failures=%d" % _failures.size())
	if _failures.is_empty():
		print("stutter_m4_guardian_parity_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _verify_normalized_store() -> void:
	var state := LoadoutState.new()
	for pet_id in LingpetCatalog.get_pet_ids(true):
		var loadout := LingpetCatalog.build_default_loadout(pet_id)
		state.set_loadouts({pet_id: loadout})
		CostPolicy.optimized = true
		_expect(state.get_runtime_loadout(pet_id) == state.get_loadout(pet_id), "stored normalization is idempotent: " + pet_id)
		_expect(is_same(state.get_runtime_loadout(pet_id), state.get_runtime_loadout(pet_id)), "warm loadout is a borrowed reference: " + pet_id)
		var detached := state.get_loadouts()
		detached.clear()
		_expect(not state.get_runtime_loadout(pet_id).is_empty(), "public detached copy cannot mutate borrowed runtime view")
		state.reset()
		_expect(state.get_runtime_loadout(pet_id) == state.get_loadout(pet_id), "reset fallback parity: " + pet_id)


func _capture_m4(pet: String, optimized: bool) -> Dictionary:
	CostPolicy.optimized = optimized
	seed(17041)
	var owner := FakeOwner.new()
	owner.ai_mode = "champion league"
	owner.current_stage = 7
	var registry := FakeRegistry.new({})
	var runtime: Object = LingpetEggRuntime.new()
	if pet == "rabi":
		runtime.get("_skill_runtime_host").set("_soul_clone_skill", M4SoulClone.new())
	_seed_m4_rngs(runtime, "guardian", {})
	var active_id: String = str(LingpetCatalog.get_active_skill_pool(pet)[0].get("id", ""))
	var passive_id: String = str(LingpetCatalog.get_passive_skill_pool(pet)[0].get("id", ""))
	_expect(runtime.debug_grant_and_activate_pet(pet, owner, false, active_id, passive_id, registry, 3, 3), "parity production grant: " + pet)
	registry.instances["lingpet_egg_runtime"] = runtime
	runtime.get("_guardian_run_state").apply_tower_spring_offer_vitality(200.0)
	var trace: Array = []
	var moved_ticks := 0
	var skill_triggers := 0
	var contacts := 0
	var previous_pos: Vector2 = owner.lingpet_companion_pos
	for tick in range(360):
		owner.player_pos.x = 200.0 + float(tick % 240)
		owner.ball_active = tick >= 20
		owner.ball_pos = owner.lingpet_companion_pos + Vector2(0.0, -18.0 if tick % 40 < 20 else -160.0)
		owner.ball_pos_prev = owner.ball_pos - Vector2(0.0, 9.0)
		owner.ball_vel = Vector2(15.0, 648.0)
		if tick == 90:
			var hatch_revision: int = runtime.get("_hatch_stat_roll_state").get_profile_revision()
			runtime.get("_hatch_stat_roll_state").set_hatch_stat_roll(pet, 0.4, 0.3)
			if optimized and OS.get_environment("STUTTER_M4_REVISION_REVERSE") == "1":
				runtime.get("_hatch_stat_roll_state").set("_profile_revision", hatch_revision)
		if tick == 120:
			var result: Dictionary = runtime.get("_guardian_run_state").apply_guardian_enhancement(pet, {"type": "mobility"})
			_expect(bool(result.get("accepted", false)), "real enhancement must invalidate profile sync")
		if tick == 150:
			runtime.get("_guardian_run_state").apply_tower_spring_offer_vitality(180.0)
		if tick == 210:
			runtime.get("_current_profile").set_debug_hit_gauge_gain_override(75.0)
		if tick == 250:
			var saved: Dictionary = runtime.get_save_snapshot()
			runtime.restore_save_snapshot(saved, owner, registry)
			if pet == "rabi":
				runtime.get("_skill_runtime_host").set("_soul_clone_skill", M4SoulClone.new())
		if tick == 290:
			if pet == "rabi":
				runtime.get("_skill_runtime_host").set("_soul_clone_skill", M4SoulClone.new())
			_expect(runtime.debug_grant_and_activate_pet(pet, owner, false, active_id, passive_id, registry, 1, 1), "replacement/loadout level refresh")
		if tick == 70 and optimized and OS.get_environment("STUTTER_M4_PARITY_REVERSE") == "1":
			runtime.configure_companion_motion_for_tests(owner.lingpet_companion_pos + Vector2(3.0, 0.0), 2, 0.0, false)
		# The skipped tick is intentional: animation must freeze with update.
		if tick % 80 != 79:
			runtime.update(1.0 / 72.0, owner, registry)
		var snapshot: Dictionary = runtime.get_snapshot().duplicate(true)
		skill_triggers = maxi(skill_triggers, int(snapshot.get("companion_skill_trigger_count", 0)))
		contacts = maxi(contacts, int(snapshot.get("companion_contact_count", 0)))
		var animator: Object = runtime.get("_companion_sprite_animator")
		var ratio: float = runtime.get_companion_draw_motion_speed_ratio_for_tests()
		trace.append({"snapshot": snapshot, "ball_pos": owner.ball_pos, "ball_vel": owner.ball_vel,
			"gauge": owner.special_gauge, "owner_pos": owner.lingpet_companion_pos,
			"walk_phase": animator.walk_phase, "walk_frame": animator.get_walk_frame(0.0, 123456, ratio),
			"strike_frame": animator.get_strike_frame(), "strike_active": animator.strike_active,
			"motion_ratio": ratio, "boss_context": runtime.get_boss_ai_context()})
		if owner.lingpet_companion_pos != previous_pos:
			moved_ticks += 1
		previous_pos = owner.lingpet_companion_pos
	runtime.reset_runtime_snapshot_cache_counters_for_tests()
	for rail in range(6):
		RailCard.build_entries(registry)
	var full_snapshots: int = runtime.get_runtime_snapshot_build_count_for_tests()
	var rng_next := randi()
	registry.instances.erase("lingpet_egg_runtime")
	runtime.reset_round({"owner": owner, "registry": registry})
	return {"trace": trace, "rng_next": rng_next, "moved_ticks": moved_ticks, "rail_full_snapshots": full_snapshots, "skill_triggers": skill_triggers, "contacts": contacts}

extends SceneTree

const LingpetCurrentProfile := preload("res://scripts/lingpet/lingpet_current_profile.gd")
const LingpetCurrentLoadoutApplier := preload(
	"res://scripts/lingpet/lingpet_current_loadout_applier.gd"
)
const LingpetGuardianRunContextCoordinator := preload(
	"res://scripts/lingpet/lingpet_guardian_run_context_coordinator.gd"
)
const LingpetGuardianRunState := preload("res://scripts/lingpet/lingpet_guardian_run_state.gd")
const LingpetGuardianStarPresentation := preload(
	"res://scripts/lingpet/lingpet_guardian_star_presentation.gd"
)
const LingpetHatchStatRollState := preload(
	"res://scripts/lingpet/lingpet_hatch_stat_roll_state.gd"
)
const LingpetLoadoutState := preload("res://scripts/lingpet/lingpet_loadout_state.gd")
const LingpetOverflowGuardianSnapshotBuilder := preload(
	"res://scripts/lingpet/lingpet_overflow_guardian_snapshot_builder.gd"
)
const TowerAscentTuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")

const PET_ID := "orosha"
const LEGACY_DURATION := 41.0
const EXPECTED_STAR := 3

var _failures: Array[String] = []


class SinglePetCollection:
	extends RefCounted

	func get_battle_slots() -> Array[String]:
		return [PET_ID]


class NoUnlockReconciler:
	extends RefCounted

	func has_work(_run_state: Object, _pet_id: String) -> bool:
		return false


class SkillRuntimeHost:
	extends RefCounted

	var prewarm_calls := 0

	func prewarm_many(_skill_ids: Array) -> void:
		prewarm_calls += 1


class ActiveSlotResolver:
	extends RefCounted

	func get_active_skill_ids_for_runtime(_profile: Object, _host: Object) -> Array[String]:
		return []


func _init() -> void:
	_verify_missing_and_zero_rating_migrate_then_track_profile()
	_verify_current_profile_sync_path_records_rating()
	_verify_cached_current_loadout_path_migrates_before_early_return()
	_verify_item_egg_path_records_rating()
	_verify_snapshot_fallback_records_before_display()
	_verify_spring_and_fallback_share_the_engine()
	_verify_creation_route_audit()

	if _failures.is_empty():
		print(
			"feedback20_df4_guardian_star_fallback_smoke: ok "
			+ "MISSING+ZERO=FORMULA+PERSISTED STAR=3 LIVE_CACHE=SEALED "
			+ "ROUTES=SPRING+HATCH+ITEM_EGG+DEBUG+SNAPSHOT "
			+ "AUDIT=CAMPFIRE_NO_PROFILE"
		)
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_missing_and_zero_rating_migrate_then_track_profile() -> void:
	for zero_is_explicit in [false, true]:
		var profile := _build_legacy_profile()
		var state := LingpetHatchStatRollState.new()
		state.set_hatch_stat_roll(PET_ID, 0.0, 0.0)
		var raw_profile := _legacy_stats()
		if zero_is_explicit:
			raw_profile["guardian_star_rating"] = 0
		state.set_guardian_offer_profile(PET_ID, raw_profile)
		profile.set_guardian_offer_profile(raw_profile)

		var computed := LingpetGuardianStarPresentation.compute_from_profile(
			profile,
			LEGACY_DURATION
		)
		var quality: Dictionary = computed.get("normalized_quality", {}) as Dictionary
		var expected_score := (
			0.30 * float(quality.get("active", 0.0))
			+ 0.22 * float(quality.get("passive", 0.0))
			+ 0.16 * float(quality.get("vitality", 0.0))
			+ 0.12 * float(quality.get("defense", 0.0))
			+ 0.10 * float(quality.get("move", 0.0))
			+ 0.10 * float(quality.get("vigor", 0.0))
		)
		_expect_float(
			float(computed.get("guardian_quality_score", -1.0)),
			expected_score,
			"fallback must use the approved weighted formula"
		)
		# 사용자 2026-09-22: 보통 대역 품질은 부화 바닥 35초 ~ 강화 천장 80초 정규화라
		# 41초 부화 풀도 0 이 아니라 6/45 의 생명력 품질을 받는다.
		_expect_float(
			float(quality.get("vitality", -1.0)),
			(LEGACY_DURATION - LingpetGuardianStarPresentation.VITALITY_QUALITY_MIN)
			/ (LingpetGuardianStarPresentation.VITALITY_QUALITY_MAX - LingpetGuardianStarPresentation.VITALITY_QUALITY_MIN),
			"legacy 41-second vitality must read its share of the hatch-to-ceiling band"
		)
		_expect(not bool(quality.get("premium_vitality", true)), "a 41-second hatch pool must never grade as premium vitality")
		_expect(int(computed.get("guardian_star_rating", 0)) >= EXPECTED_STAR, "3/3 legacy fixture must compute at least three stars")

		var migrated: Dictionary = state.ensure_guardian_rating(
			PET_ID,
			profile,
			LEGACY_DURATION
		)
		_expect(bool(migrated.get("accepted", false)), "a missing or zero star must perform one migration write")
		var persisted := state.get_guardian_offer_profile(PET_ID)
		var persisted_star := int(persisted.get("guardian_star_rating", 0))
		var persisted_score := float(persisted.get("guardian_quality_score", -1.0))
		_expect_eq(persisted_star, int(computed.get("guardian_star_rating", 0)), "persisted star must equal formula star")
		_expect_float(persisted_score, expected_score, "persisted score must equal formula score")
		_expect_eq(profile.get_guardian_star_rating(), persisted_star, "profile display reader must see the persisted star")
		_expect_eq(
			LingpetGuardianStarPresentation.star_text(persisted_star).length(),
			persisted_star,
			"display glyph count must match the computed rating"
		)

		profile.set_loadout("orosha_star_coil", "lingpet_tailwind_steps", 1, 1)
		profile.set_guardian_offer_profile({})
		var second: Dictionary = state.ensure_guardian_rating(PET_ID, profile, 200.0)
		_expect(bool(second.get("accepted", false)), "a recorded rating must be refreshed after the current profile changes")
		_expect(bool(second.get("recalculation_recorded", false)), "a live-cache refresh must be identified as a recalculation")
		var after_second := state.get_guardian_offer_profile(PET_ID)
		var recomputed := LingpetGuardianStarPresentation.compute_from_profile(profile, 200.0)
		_expect_eq(int(after_second.get("guardian_star_rating", 0)), int(recomputed.get("guardian_star_rating", 0)), "live cache must track the changed profile star")
		_expect_float(float(after_second.get("guardian_quality_score", -1.0)), float(recomputed.get("guardian_quality_score", -2.0)), "live cache must track the changed profile score")

		var restored := LingpetHatchStatRollState.new()
		restored.import_run_state(state.export_run_state())
		var round_trip := restored.get_guardian_offer_profile(PET_ID)
		_expect_eq(int(round_trip.get("guardian_star_rating", 0)), int(after_second.get("guardian_star_rating", 0)), "save round trip must preserve refreshed star")
		_expect_float(float(round_trip.get("guardian_quality_score", -1.0)), float(after_second.get("guardian_quality_score", -2.0)), "save round trip must preserve refreshed score")


func _verify_current_profile_sync_path_records_rating() -> void:
	var profile := _build_legacy_profile()
	var loadout_state := _build_loadout_state()
	var run_state := LingpetGuardianRunState.new()
	run_state.set_duration_pool_for_tests(LEGACY_DURATION, LEGACY_DURATION)
	var hatch_state := LingpetHatchStatRollState.new()
	hatch_state.set_hatch_stat_roll(PET_ID, 0.0, 0.0)
	hatch_state.set_guardian_offer_profile(PET_ID, _legacy_stats())
	LingpetGuardianRunContextCoordinator.new().sync_current_profile(
		PET_ID,
		PET_ID,
		profile,
		loadout_state,
		run_state,
		loadout_state.get_loadout(PET_ID),
		hatch_state
	)
	var stored := hatch_state.get_guardian_offer_profile(PET_ID)
	_expect(int(stored.get("guardian_star_rating", 0)) >= EXPECTED_STAR, "regular hatch, restore, and debug common sync must record a formula star")
	_expect_eq(profile.get_guardian_star_rating(), int(stored.get("guardian_star_rating", 0)), "common sync must publish the recorded star to the current profile")


func _verify_cached_current_loadout_path_migrates_before_early_return() -> void:
	var profile := _build_legacy_profile()
	var loadout_state := _build_loadout_state()
	loadout_state.mark_runtime_cache_applied("legacy-session-cache")
	var run_state := LingpetGuardianRunState.new()
	run_state.set_duration_pool_for_tests(LEGACY_DURATION, LEGACY_DURATION)
	var hatch_state := LingpetHatchStatRollState.new()
	hatch_state.set_hatch_stat_roll(PET_ID, 0.0, 0.0)
	hatch_state.set_guardian_offer_profile(PET_ID, _legacy_stats())
	LingpetCurrentLoadoutApplier.new().apply(
		PET_ID,
		null,
		false,
		false,
		profile,
		loadout_state,
		run_state,
		NoUnlockReconciler.new(),
		hatch_state,
		LingpetGuardianRunContextCoordinator.new(),
		SkillRuntimeHost.new(),
		ActiveSlotResolver.new(),
		null
	)
	_expect(int(hatch_state.get_guardian_offer_profile(PET_ID).get("guardian_star_rating", 0)) >= EXPECTED_STAR, "legacy runtime cache must not skip the one-time rating migration")
	_expect(loadout_state.get_applied_runtime_cache_key() == "legacy-session-cache", "rating-only lazy migration must not rebuild an otherwise current loadout cache")


func _verify_item_egg_path_records_rating() -> void:
	var profile := LingpetCurrentProfile.new()
	var loadout_state := _build_loadout_state()
	var hatch_state := LingpetHatchStatRollState.new()
	hatch_state.set_hatch_stat_roll(PET_ID, 0.0, 0.0)
	hatch_state.set_guardian_offer_profile(PET_ID, _legacy_stats())
	var accepted := hatch_state.roll_item_egg_hatch_traits(
		PET_ID,
		loadout_state,
		profile,
		true,
		LEGACY_DURATION
	)
	_expect(accepted, "item egg route must accept the existing generated loadout")
	var stored := hatch_state.get_guardian_offer_profile(PET_ID)
	var computed := LingpetGuardianStarPresentation.compute_from_profile(profile, LEGACY_DURATION)
	_expect_eq(int(stored.get("guardian_star_rating", 0)), int(computed.get("guardian_star_rating", 0)), "item egg must call the common rating engine")
	_expect(int(stored.get("guardian_star_rating", 0)) >= EXPECTED_STAR, "item egg must not retain the old constant-one fallback")


func _verify_snapshot_fallback_records_before_display() -> void:
	var loadout_state := _build_loadout_state()
	var run_state := LingpetGuardianRunState.new()
	run_state.set_duration_pool_for_tests(LEGACY_DURATION, LEGACY_DURATION)
	var hatch_state := LingpetHatchStatRollState.new()
	hatch_state.set_hatch_stat_roll(PET_ID, 0.0, 0.0)
	hatch_state.set_guardian_offer_profile(PET_ID, _legacy_stats())
	var snapshot: Dictionary = LingpetOverflowGuardianSnapshotBuilder.new().build_current(
		SinglePetCollection.new(),
		loadout_state,
		run_state,
		hatch_state
	)
	var stored := hatch_state.get_guardian_offer_profile(PET_ID)
	_expect_eq(int(snapshot.get("guardian_star_rating", 0)), int(stored.get("guardian_star_rating", 0)), "comparison snapshot must display the migrated stored star")
	_expect(int(snapshot.get("guardian_star_rating", 0)) >= EXPECTED_STAR, "snapshot fallback must compute instead of copying constant one")


func _verify_spring_and_fallback_share_the_engine() -> void:
	var loadout := _legacy_loadout()
	var stats := _legacy_stats()
	stats["duration_pool_max"] = LEGACY_DURATION
	var common := LingpetGuardianStarPresentation.compute_from_loadout_and_stats(loadout, stats)
	_expect_float(
		TowerAscentTuning.guardian_spring_quality_score(loadout, stats),
		float(common.get("guardian_quality_score", -1.0)),
		"Spring offers and fallback migration must share one score engine"
	)
	for boundary in [0.0, 0.199999, 0.20, 0.399999, 0.40, 0.599999, 0.60, 0.799999, 0.80, 1.0]:
		_expect_eq(
			TowerAscentTuning.guardian_star_rating_for_score(boundary),
			LingpetGuardianStarPresentation.star_rating_for_score(boundary),
			"existing star boundary contract must stay delegated to the common engine"
		)


func _verify_creation_route_audit() -> void:
	var hatch_source := FileAccess.get_file_as_string("res://scripts/lingpet/lingpet_hatch_stat_roll_state.gd")
	var coordinator_source := FileAccess.get_file_as_string("res://scripts/lingpet/lingpet_guardian_run_context_coordinator.gd")
	var runtime_source := FileAccess.get_file_as_string("res://scripts/lingpet/lingpet_egg_runtime.gd")
	var tuning_source := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_tuning.gd")
	var debug_source := FileAccess.get_file_as_string("res://scripts/core/lingpet_debug_picker.gd")
	var item_source := FileAccess.get_file_as_string("res://scripts/items/active_item_effect_action_facade.gd")
	var campfire_source := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_rest_node.gd")
	_expect(hatch_source.contains("LingpetGuardianStarPresentation.compute_from_profile"), "hatch and item-egg owner must call compute_from_profile")
	_expect(coordinator_source.contains("recalculate_guardian_rating"), "regular hatch, restore, and debug common sync must invoke rating refresh")
	_expect(runtime_source.contains("_resolve_guardian_offer_rating_profile"), "Spring install must compute missing authored ratings")
	_expect(runtime_source.contains("_guardian_run_context_coordinator.sync_current_profile"), "overflow preview must pass through the common profile engine")
	_expect(tuning_source.contains("LingpetGuardianStarPresentation.compute_from_loadout_and_stats"), "Spring offer generation must delegate to the common engine")
	_expect(debug_source.contains("debug_grant_and_activate_pet"), "F7 debug grant must converge on the egg runtime")
	_expect(runtime_source.contains("func debug_grant_and_activate_pet") and runtime_source.contains("_apply_current_loadout(owner, true, false, registry)"), "debug grant must converge on the common current-loadout sync")
	_expect(item_source.contains("deploy_egg_from_item"), "shop and event item grants must converge on the item-egg runtime")
	_expect(campfire_source.contains("grant_item_to_slot") and campfire_source.contains('"campfire"') and not campfire_source.contains("set_guardian_offer_profile"), "campfire creates an active item, not a separate guardian profile")


func _build_legacy_profile() -> Object:
	var profile := LingpetCurrentProfile.new()
	profile.set_pet_id(PET_ID)
	profile.set_loadout_from_data(_legacy_loadout())
	profile.set_guardian_offer_profile(_legacy_stats())
	return profile


func _build_loadout_state() -> Object:
	var state := LingpetLoadoutState.new()
	state.set_pet_loadout(
		null,
		PET_ID,
		"orosha_star_coil",
		"lingpet_tailwind_steps",
		3,
		3
	)
	return state


static func _legacy_loadout() -> Dictionary:
	return {
		"active_skill_id": "orosha_star_coil",
		"active_skill_level": 3,
		"active_skill_ids": ["orosha_star_coil"],
		"active_skill_levels": {"orosha_star_coil": 3},
		"active_slot_count": 1,
		"passive_skill_id": "lingpet_tailwind_steps",
		"passive_skill_level": 3,
		"passive_skill_ids": ["lingpet_tailwind_steps"],
		"passive_skill_levels": {"lingpet_tailwind_steps": 3},
		"passive_slot_count": 1,
	}


static func _legacy_stats() -> Dictionary:
	return {
		"patrol_speed_default": 500.0,
		"patrol_speed_min": 440.0,
		"patrol_speed_max": 500.0,
		"hit_gauge_gain": 120.0,
		"defense_or_appearance": 0.16,
		"defense_rate": 0.16,
		"appearance_rate": 0.0,
		"duration_pool_max": LEGACY_DURATION,
	}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _expect_eq(actual: int, expected: int, message: String) -> void:
	if actual != expected:
		_failures.append("%s (expected %d, got %d)" % [message, expected, actual])


func _expect_float(actual: float, expected: float, message: String) -> void:
	if not is_equal_approx(actual, expected):
		_failures.append("%s (expected %.6f, got %.6f)" % [message, expected, actual])


func _expect_str(actual: String, expected: String, message: String) -> void:
	if actual != expected:
		_failures.append("%s (expected %s, got %s)" % [message, expected, actual])

extends SceneTree

const TowerSliceFixture := preload("res://tests/support/tower_ascent_vertical_slice_fixture.gd")

const Smoke := preload("res://tests/lingpet_egg_runtime_smoke.gd")
const LingpetEggRuntime := preload("res://scripts/lingpet/lingpet_egg_runtime.gd")
const LingpetEnhancementBuffStore := preload(
	"res://scripts/lingpet/lingpet_enhancement_buff_store.gd"
)
const LingpetCurrentProfile := preload("res://scripts/lingpet/lingpet_current_profile.gd")
const LingpetDurationState := preload("res://scripts/lingpet/lingpet_duration_state.gd")
const LingpetGuardianEnhanceOfferEngine := preload(
	"res://scripts/lingpet/lingpet_guardian_enhance_offer_engine.gd"
)
const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkChoiceDispatch := preload(
	"res://scripts/characters/runtime_perk_choice_dispatch.gd"
)
const RuntimePerkChoiceActionRunner := preload(
	"res://scripts/characters/runtime_perk_choice_action_runner.gd"
)

var _failures: Array[String] = []


func _init() -> void:
	TowerSliceFixture.begin_legacy_campaign()
	_verify_live_dispatch_and_unique_owner()
	_verify_duration_owner_pet_replace_refill_and_cap()
	_verify_per_pet_buff_isolation_and_uncapped_fallback()
	_verify_defense_lane_reaches_eighty_percent()
	_verify_unlock_payload_identifies_the_final_skill()
	TowerSliceFixture.end_feature_flag_scope()
	if _failures.is_empty():
		print("guardian_enhance_buff_apply_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_live_dispatch_and_unique_owner() -> void:
	var fixture := _make_runtime_fixture()
	var runtime: Object = fixture.runtime
	var owner: Object = fixture.owner
	var registry: Object = fixture.registry
	var rng := RandomNumberGenerator.new()
	rng.seed = 17031
	runtime.set_guardian_enhance_roll_rng_for_tests(rng)
	var choices: Array = RuntimePerkCatalog.new().get_choices(
		"smasher", {}, false, 3, owner, registry
	)
	var guardian_choice := _find_choice(choices, "lingpet_guardian_enhance")
	_expect(not guardian_choice.is_empty(), "owned guardian must surface the reserved enhance card in the live perk catalog")
	_expect(str(guardian_choice.get("offer_lane", "")) == "guardian_enhance_reserved", "first eligible card must occupy the protected reservation lane")
	var dispatch := RuntimePerkChoiceDispatch.new().build_dispatch(
		guardian_choice,
		false,
		false
	)
	_expect(str(dispatch.get("action", "")) == "lingpet_guardian_enhance", "perk dispatch must route the guardian enhance action")
	var action := RuntimePerkChoiceActionRunner.new().run_dispatch(
		dispatch,
		guardian_choice,
		owner,
		registry,
		{}
	)
	_expect(bool(action.get("accepted", false)), "action runner must apply one automatic guardian enhancement")
	var begin_result: Dictionary = action.get("begin_result", {}) as Dictionary
	_expect(not bool(begin_result.get("modal_started", true)), "live dispatch must not open a secondary choice modal")
	_expect(bool(runtime.get_guardian_enhance_last_result_for_tests().get("accepted", false)), "live dispatch must finish application before presentation starts")
	runtime.cancel_guardian_enhance_cutin(registry)
	var runtime_source := FileAccess.get_file_as_string(
		"res://scripts/lingpet/lingpet_egg_runtime.gd"
	)
	var affinity_source := FileAccess.get_file_as_string(
		"res://scripts/lingpet/lingpet_guardian_run_state.gd"
	)
	_expect(runtime_source.find("var _guardian_enhancement_buff_store") < 0, "runtime must not create a parallel enhancement store")
	_expect(
		affinity_source.find("func get_guardian_enhancement_skill_availability") >= 0
		and runtime_source.find("LingpetCatalog") < 0,
		"affinity owner must resolve enhancement skill availability without reopening catalog ownership in egg runtime"
	)
	_cleanup_runtime(runtime)


func _verify_duration_owner_pet_replace_refill_and_cap() -> void:
	var fixture := _make_runtime_fixture()
	var runtime: Object = fixture.runtime
	var owner: Object = fixture.owner
	runtime.set_duration_pool_for_tests(50.0, 50.0)
	var duration_candidate := {"type": LingpetEnhancementBuffStore.REWARD_TYPE_DURATION}
	# 사용자 2026-09-22: 강화 1회 +10초, 강화로 닿는 천장 80초 (최고 롤 50 + 10 x 3).
	for expected_count in [1, 2, 3]:
		var applied: Dictionary = runtime.apply_guardian_enhancement_candidate(duration_candidate, owner, fixture.registry, "maribo")
		_expect(bool(applied.get("accepted", false)), "duration increase %d must apply" % expected_count)
		_expect(str(applied.get("storage_owner", "")) == "lingpet_duration_state", "duration increase must bypass the per-pet store")
		_expect_float(float(applied.get("amount", 0.0)), LingpetDurationState.DURATION_INCREASE_SECONDS, "a full duration step must report the owner constant as its amount")
		_expect_float(float((applied.get("result_detail", {}) as Dictionary).get("stat_amount", 0.0)), LingpetDurationState.DURATION_INCREASE_SECONDS, "duration result detail must carry the applied amount")
		runtime.complete_guardian_enhance_roll(applied, "maribo")
	_expect_float(runtime.get_duration_pool_max(), LingpetDurationState.DURATION_ENHANCED_MAX, "three duration increases must raise the shared max to the enhanced ceiling")
	_expect_float(runtime.get_duration_pool_max(), 80.0, "the enhanced ceiling must be eighty seconds")
	_expect_float(runtime.get_duration_pool_current(), 80.0, "duration increase must raise current and max together")
	var per_pet_result: Dictionary = runtime.apply_guardian_enhancement_candidate(
		{
			"type": LingpetEnhancementBuffStore.REWARD_TYPE_ACTIVE_SKILL,
			"skill_slot": 1,
		},
		owner,
		fixture.registry,
		"maribo"
	)
	_expect(bool(per_pet_result.get("accepted", false)), "fixture must seed a per-pet reward before replacement")
	_expect(
		int(runtime.get_guardian_enhancement_rewards_for_tests("maribo").get("active_skill_bonus", 0)) == 1,
		"outgoing guardian must carry the seeded per-pet reward"
	)
	# +15-second fallback may legitimately overfill pool_current above pool_max. Build
	# that state through the production owner instead of the capped test setter.
	var overfill_result: Dictionary = runtime.apply_guardian_enhance_duration_fallback(owner, fixture.registry)
	_expect(bool(overfill_result.get("accepted", false)), "production fallback must create the overfill fixture")
	_expect_float(runtime.get_duration_pool_current(), 95.0, "production fallback must overfill current without changing max")
	var overflow_state: Object = runtime.get("_overflow_choice_state") as Object
	overflow_state.begin_main_egg("maribo")
	overflow_state.begin_main_overflow("volty", false)
	overflow_state.activate_after_cutin()
	_expect(runtime.commit_overflow_replace(0, owner, fixture.registry), "fixture must replace the one live guardian")
	_expect_float(runtime.get_duration_pool_current(), 95.0, "pet replacement must preserve overfilled run-shared current")
	_expect_float(runtime.get_duration_pool_max(), 80.0, "pet replacement must preserve the run-shared enhanced maximum")
	var incoming_rewards: Dictionary = runtime.get_guardian_enhancement_rewards_for_tests("volty")
	var outgoing_rewards: Dictionary = runtime.get_guardian_enhancement_rewards_for_tests("maribo")
	_expect(
		_has_no_paid_enhancement_counts(incoming_rewards),
		"incoming guardian must start without inherited per-pet enhancement stacks: %s" % str(incoming_rewards)
	)
	var run_state: Object = runtime.get("_guardian_run_state") as Object
	var incoming_pet_data: Dictionary = run_state.get_pet_data("volty")
	_expect(
		(incoming_pet_data.get("enhancement_earned_unlocks", {}) as Dictionary).is_empty(),
		"incoming guardian may seed its rolled loadout but must not inherit paid unlock markers"
	)
	_expect(
		outgoing_rewards == LingpetEnhancementBuffStore.get_empty_reward_counts(),
		"replacement must retire the outgoing guardian's live per-pet rewards: %s" % str(outgoing_rewards)
	)
	# Saturating the run-owned duration cap removes duration from the absorption
	# roll. This isolates the roster operation and proves Absorb itself does not
	# reset, clamp, or refill the shared pool.
	var absorb_pool_current: float = float(runtime.get_duration_pool_current())
	var absorb_pool_max: float = float(runtime.get_duration_pool_max())
	overflow_state.begin_main_egg("volty")
	overflow_state.begin_main_overflow("lunabi", false)
	overflow_state.activate_after_cutin()
	_expect(runtime.commit_overflow_absorb(owner, fixture.registry), "fixture must absorb a second incoming guardian")
	var absorb_result: Dictionary = runtime.get_guardian_enhance_last_result_for_tests()
	var absorb_candidate: Dictionary = absorb_result.get("applied_candidate", {}) as Dictionary
	_expect(bool(absorb_result.get("accepted", false)), "absorption must still grant its shared Guardian Enhancement")
	_expect(str(absorb_result.get("trigger_source", "")) == "absorb", "absorption result must retain its shared source tag")
	_expect(not bool(absorb_result.get("fallback_used", true)), "saturated-duration fixture must keep a valid non-duration absorption reward")
	_expect(str(absorb_candidate.get("type", "")) != LingpetEnhancementBuffStore.REWARD_TYPE_DURATION, "duration-cap fixture must exclude duration from the absorption roll")
	_expect_float(runtime.get_duration_pool_current(), absorb_pool_current, "absorption roster resolution must preserve overfilled current")
	_expect_float(runtime.get_duration_pool_max(), absorb_pool_max, "absorption roster resolution must preserve shared maximum")
	runtime.set_duration_pool_for_tests(13.0, 80.0)
	runtime.prepare_guardian_duration_for_stage_transition()
	_expect_float(runtime.get_duration_pool_current(), 13.0, "stage transition must carry the enhanced pool remainder")
	var affinity: Object = runtime.get("_guardian_run_state") as Object
	_expect(int(affinity.get_duration_increase_count()) == 3, "duration owner must retain the run cap counter")
	var candidates: Array = affinity.build_guardian_enhancement_candidates("volty", true, true)
	_expect(not _has_candidate_type(candidates, LingpetEnhancementBuffStore.REWARD_TYPE_DURATION), "fourth duration increase must be removed by the pre-roll filter")
	_verify_duration_ceiling_closes_lane(runtime, owner, fixture.registry, affinity)
	_cleanup_runtime(runtime)


# 천장 레그: 샘터 구매로 풀이 75초면 +10 대신 +5 만 붙어 80 에서 멈추고, 80 이상
# 풀은 카운터가 0 이어도 생명력 후보가 풀에서 빠진다.
func _verify_duration_ceiling_closes_lane(runtime: Object, owner: Object, registry: Object, affinity: Object) -> void:
	var duration_candidate := {"type": LingpetEnhancementBuffStore.REWARD_TYPE_DURATION}
	affinity.apply_tower_spring_offer_vitality(75.0)
	_expect(int(affinity.get_duration_increase_count()) == 0, "a Spring purchase must reset the duration increase counter")
	var partial: Dictionary = runtime.apply_guardian_enhancement_candidate(duration_candidate, owner, registry, "volty")
	_expect(bool(partial.get("accepted", false)), "a 75-second pool must still accept one duration increase")
	_expect_float(float(partial.get("amount", 0.0)), 5.0, "the last step before the ceiling must add only the remaining five seconds")
	_expect_float(float((partial.get("result_detail", {}) as Dictionary).get("stat_amount", 0.0)), 5.0, "partial duration detail must show the five seconds that landed")
	var partial_feedback := LingpetGuardianEnhanceOfferEngine.format_result_feedback(
		duration_candidate,
		partial.get("result_detail", {}) as Dictionary
	)
	_expect(partial_feedback.find("+5") >= 0 and partial_feedback.find("+10") < 0, "partial duration feedback must render +5, not the nominal +10 (got %s)" % partial_feedback)
	runtime.complete_guardian_enhance_roll(partial, "volty")
	_expect_float(runtime.get_duration_pool_max(), 80.0, "the partial step must land exactly on the eighty-second ceiling")
	_expect(int(affinity.get_duration_increase_count()) == 1, "one partial step must consume one increase")
	var at_ceiling: Array = affinity.build_guardian_enhancement_candidates("volty", true, true)
	_expect(not _has_candidate_type(at_ceiling, LingpetEnhancementBuffStore.REWARD_TYPE_DURATION), "a pool on the ceiling must drop the duration candidate even with increases left on the counter")
	var blocked: Dictionary = runtime.apply_guardian_enhancement_candidate(duration_candidate, owner, registry, "volty")
	_expect(not bool(blocked.get("accepted", true)), "a pool on the ceiling must reject a forced duration increase")
	affinity.apply_tower_spring_offer_vitality(130.0)
	var premium: Array = affinity.build_guardian_enhancement_candidates("volty", true, true)
	_expect(not _has_candidate_type(premium, LingpetEnhancementBuffStore.REWARD_TYPE_DURATION), "a premium Spring pool above the ceiling must never offer duration increases")
	_expect_float(runtime.get_duration_pool_max(), 130.0, "a premium Spring pool must keep its purchased maximum above the enhancement ceiling")
	affinity.apply_tower_spring_offer_vitality(45.0)
	var reopened: Array = affinity.build_guardian_enhancement_candidates("volty", true, true)
	_expect(_has_candidate_type(reopened, LingpetEnhancementBuffStore.REWARD_TYPE_DURATION), "a normal-band Spring pool must reopen the duration lane")


func _has_no_paid_enhancement_counts(counts: Dictionary) -> bool:
	for key in [
		"active_skill_bonus",
		"passive_skill_bonus",
		"second_active_skill_bonus",
		"second_passive_skill_bonus",
		"mobility_stacks",
		"defense_stacks",
		"gauge_stacks",
		"support_stacks",
	]:
		if int(counts.get(key, 0)) != 0:
			return false
	return not bool(counts.get("title_unlocked", false))


func _verify_per_pet_buff_isolation_and_uncapped_fallback() -> void:
	var fixture := _make_runtime_fixture()
	var runtime: Object = fixture.runtime
	var owner: Object = fixture.owner
	var active_candidate := {
		"type": LingpetEnhancementBuffStore.REWARD_TYPE_ACTIVE_SKILL,
		"skill_slot": 1,
	}
	var applied: Dictionary = runtime.apply_guardian_enhancement_candidate(
		active_candidate,
		owner,
		fixture.registry,
		"maribo"
	)
	_expect(bool(applied.get("accepted", false)), "active-skill +1 must traverse the live buff store")
	_expect(str(applied.get("storage_owner", "")) == "lingpet_enhancement_buff_store", "non-duration buff must report the unique per-pet owner")
	var maribo_counts: Dictionary = runtime.get_guardian_enhancement_rewards_for_tests("maribo")
	_expect(int(maribo_counts.get("active_skill_bonus", 0)) == 1, "owner snapshot must match the applied target-pet buff")
	_expect((applied.get("reward_counts", {}) as Dictionary) == maribo_counts, "apply result and buff-store owner snapshot must be identical")
	var level_detail: Dictionary = applied.get("result_detail", {}) as Dictionary
	_expect(str(level_detail.get("kind", "")) == "skill_level", "live skill +1 result must expose a level-up detail payload")
	_expect(str(level_detail.get("skill_id", "")) != "", "live skill +1 result must identify its final target skill")
	_expect(str(level_detail.get("skill_display_name", "")) != "", "live skill +1 result must expose the target display name")
	_expect(int(level_detail.get("new_level", 0)) == int(level_detail.get("previous_level", 0)) + 1, "live skill +1 result must expose the exact previous-to-new level transition")
	var icon_path := str(level_detail.get("icon_texture_path", ""))
	_expect(icon_path != "" and FileAccess.file_exists(icon_path), "live skill +1 result icon must resolve to an existing catalog asset")
	var lunabi_counts: Dictionary = runtime.get_guardian_enhancement_rewards_for_tests("lunabi")
	_expect(int(lunabi_counts.get("active_skill_bonus", 0)) == 0, "per-pet enhancement must not leak to another guardian")
	runtime.complete_guardian_enhance_roll(applied, "maribo")
	runtime.set_duration_pool_for_tests(60.0, 60.0)
	var fallback: Dictionary = runtime.apply_guardian_enhance_duration_fallback(owner, fixture.registry)
	_expect(bool(fallback.get("accepted", false)), "all-invalid fallback must always apply at a full pool")
	_expect_float(runtime.get_duration_pool_current(), 75.0, "fallback must add fifteen seconds without a current-value cap")
	_expect_float(runtime.get_duration_pool_max(), 60.0, "fallback must leave pool_max unchanged")
	_expect(not bool(fallback.get("pool_max_changed", true)), "fallback result must explicitly report max preservation")
	var run_state: Dictionary = (runtime.get("_guardian_run_state") as Object).export_run_state()
	_expect_float(float(run_state.get("duration_pool", 0.0)), 75.0, "uncapped fallback current must survive owner export")
	var fallback_detail: Dictionary = fallback.get("result_detail", {}) as Dictionary
	_expect_float(float(fallback_detail.get("stat_amount", 0.0)), LingpetDurationState.REVALIDATION_FALLBACK_SECONDS, "fallback detail must read the +15 amount from the duration owner constant")

	var defense_detail: Dictionary = _build_result_detail_for_candidate(runtime, owner, fixture.registry, {
		"type": LingpetEnhancementBuffStore.REWARD_TYPE_DEFENSE,
	})
	_expect_float(float(defense_detail.get("stat_amount", 0.0)), LingpetCurrentProfile.ENHANCEMENT_PATROL_DEFENSE_BONUS * 100.0, "defense result amount must track the live profile constant")
	_cleanup_runtime(runtime)


func _build_result_detail_for_candidate(
	runtime: Object,
	owner: Object,
	registry: Object,
	candidate: Dictionary
) -> Dictionary:
	var result: Dictionary = runtime.apply_guardian_enhancement_candidate(
		candidate,
		owner,
		registry,
		"maribo"
	)
	_expect(bool(result.get("accepted", false)), "result-detail fixture candidate must apply")
	return result.get("result_detail", {}) as Dictionary


# 사용자 2026-09-22: 방어율은 강화로 80% 까지. 생산 경로(라이브 후보 빌더 -> 컨텍스트
# 바닥값 기록 -> 스택 적용 -> 프로필 실효치)를 관통해 지상형 물보라(기본 0.30)가
# 정확히 80% 에서 멈추고, 마지막 스택 결과 문구가 실제 붙은 양만 말하는지 봉인한다.
func _verify_defense_lane_reaches_eighty_percent() -> void:
	var fixture := _make_runtime_fixture()
	var runtime: Object = fixture.runtime
	var owner: Object = fixture.owner
	var registry: Object = fixture.registry
	var run_state: Object = runtime.get("_guardian_run_state") as Object
	var profile: Object = runtime.get("_current_profile") as Object
	var defense_candidate := {"type": LingpetEnhancementBuffStore.REWARD_TYPE_DEFENSE}
	var live_candidates: Array = runtime.build_guardian_enhance_live_candidates(owner)
	_expect(_has_candidate_type(live_candidates, LingpetEnhancementBuffStore.REWARD_TYPE_DEFENSE), "a fresh patrol guardian must be offered the defense lane")
	var recorded_floor := float(run_state.get_pet_data("maribo").get(LingpetEnhancementBuffStore.DEFENSE_RATE_FLOOR_KEY, -1.0))
	var profile_floor := float(profile.get_defense_rate_enhancement_floor())
	_expect(recorded_floor >= 0.0 and is_equal_approx(recorded_floor, profile_floor), "building live candidates must record the current profile's enhancement-free defense floor (recorded %.4f profile %.4f)" % [recorded_floor, profile_floor])
	_expect(is_equal_approx(profile_floor, LingpetCatalog.get_stat("maribo", "defense_rate", 0.0) + profile.get("_hatch_defense_headstart") * LingpetCurrentProfile.ENHANCEMENT_PATROL_DEFENSE_HATCH_CAP), "the defense floor must be catalog base plus the hatch headstart share of its own +8 percent ceiling")
	var applied := 0
	var last_detail_amount := -1.0
	while applied < 32:
		var candidates: Array = runtime.build_guardian_enhance_live_candidates(owner)
		if not _has_candidate_type(candidates, LingpetEnhancementBuffStore.REWARD_TYPE_DEFENSE):
			break
		var before_rate := float(profile.get_stat("defense_rate", 0.0))
		var applied_result: Dictionary = runtime.apply_guardian_enhancement_candidate(defense_candidate, owner, registry, "maribo")
		_expect(bool(applied_result.get("accepted", false)), "an offered defense stack must apply (stack %d)" % (applied + 1))
		runtime.complete_guardian_enhance_roll(applied_result, "maribo")
		applied += 1
		var after_rate := float(profile.get_stat("defense_rate", 0.0))
		last_detail_amount = float((applied_result.get("result_detail", {}) as Dictionary).get("stat_amount", -1.0))
		_expect(after_rate > before_rate + 0.0005, "every offered defense stack must raise the live defense rate (stack %d: %.4f -> %.4f)" % [applied, before_rate, after_rate])
		_expect(is_equal_approx(last_detail_amount, (after_rate - before_rate) * 100.0), "defense result detail must report the gain that actually landed (stack %d: detail %.2f real %.2f)" % [applied, last_detail_amount, (after_rate - before_rate) * 100.0])
	_expect_float(float(profile.get_stat("defense_rate", 0.0)), LingpetCurrentProfile.ENHANCEMENT_PATROL_DEFENSE_CAP, "the defense lane must end exactly on the 80 percent cap")
	var expected_stacks := ceili((LingpetCurrentProfile.ENHANCEMENT_PATROL_DEFENSE_CAP - profile_floor) / LingpetCurrentProfile.ENHANCEMENT_PATROL_DEFENSE_BONUS - 0.0005)
	_expect(applied == expected_stacks, "the number of offered defense stacks must follow the floor (expected %d, got %d)" % [expected_stacks, applied])
	_expect(applied >= 6, "Maribo must need at least six stacks to reach 80 percent")
	_expect(last_detail_amount < LingpetCurrentProfile.ENHANCEMENT_PATROL_DEFENSE_BONUS * 100.0 + 0.0005, "the final stack must not claim more than the per-stack bonus")
	var blocked: Dictionary = runtime.apply_guardian_enhancement_candidate(defense_candidate, owner, registry, "maribo")
	_expect(not bool(blocked.get("accepted", true)), "a forced defense stack past the cap must be rejected at confirm time")
	_expect(int(runtime.get_guardian_enhancement_rewards_for_tests("maribo").get("defense_stacks", 0)) == applied, "the reward store must hold exactly the applied stacks")
	_cleanup_runtime(runtime)


func _verify_unlock_payload_identifies_the_final_skill() -> void:
	var fixture := _make_runtime_fixture()
	var runtime: Object = fixture.runtime
	var owner: Object = fixture.owner
	var empty_loadout := LingpetCatalog.build_empty_loadout("maribo")
	var empty_by_pet := {"maribo": empty_loadout}
	for key in ["lingpet_loadouts", "ringpet_loadouts", "owned_lingpet_loadouts", "owned_ringpet_loadouts"]:
		owner.set(key, empty_by_pet.duplicate(true))
	var loadout_state: Object = runtime.get("_loadout_state") as Object
	loadout_state.set_loadouts(empty_by_pet)
	loadout_state.invalidate_runtime_cache()
	loadout_state.set_skip_unlock_reconcile(false)
	var run_state: Object = runtime.get("_guardian_run_state") as Object
	run_state.configure_reward_context("maribo", "patrol", 1, 1, 0, false, "", "")
	var result: Dictionary = runtime.apply_guardian_enhancement_candidate(
		{"type": LingpetEnhancementBuffStore.REWARD_TYPE_ACTIVE_UNLOCK},
		owner,
		fixture.registry,
		"maribo"
	)
	_expect(bool(result.get("accepted", false)), "empty active channel must accept its unlock enhancement")
	var detail: Dictionary = result.get("result_detail", {}) as Dictionary
	_expect(str(detail.get("kind", "")) == "skill_unlock", "unlock result must carry the unlock presentation kind")
	_expect(str(detail.get("skill_id", "")) != "", "unlock result must identify the skill selected by final reconciliation")
	_expect(str(detail.get("skill_display_name", "")) != "", "unlock result must carry the selected skill display name")
	_expect(int(detail.get("previous_level", -1)) == 0 and int(detail.get("new_level", 0)) >= 1, "unlock result must expose the 0-to-unlocked level transition")
	var icon_path := str(detail.get("icon_texture_path", ""))
	_expect(icon_path != "" and FileAccess.file_exists(icon_path), "unlock result must carry an existing selected-skill icon")
	_cleanup_runtime(runtime)


func _make_runtime_fixture() -> Dictionary:
	var owner := Smoke.FakeOwner.new()
	_seed_roster(owner, ["maribo"])
	var runtime: Object = LingpetEggRuntime.new()
	var registry := Smoke.FakeRegistry.new({"lingpet_egg_runtime": runtime})
	_expect(runtime.debug_grant_and_activate_pet("maribo", owner, false, "maribo_spear_throw", "maribo_hydro_resonance", registry), "fixture must activate maribo")
	return {"owner": owner, "runtime": runtime, "registry": registry}


func _seed_roster(owner: Object, pet_ids: Array) -> void:
	var ids := pet_ids.duplicate()
	var collection := {}
	for pet_id in ids:
		collection[str(pet_id)] = true
	owner.lingpet_owned_pet_ids = ids.duplicate()
	owner.owned_lingpet_ids = ids.duplicate()
	owner.owned_ringpet_ids = ids.duplicate()
	owner.lingpet_collection = collection.duplicate(true)
	owner.ringpet_collection = collection.duplicate(true)
	owner.owned_lingpets = collection.duplicate(true)
	owner.owned_ringpets = collection.duplicate(true)
	owner.lingpet_slots = [ids[0]]
	owner.ringpet_slots = owner.lingpet_slots.duplicate()
	owner.lingpet_slot_pet_ids = owner.lingpet_slots.duplicate()
	owner.ringpet_slot_pet_ids = owner.lingpet_slots.duplicate()
	owner.lingpet_active_slot_index = 0
	owner.ringpet_active_slot_index = 0


func _find_choice(choices: Array, choice_id: String) -> Dictionary:
	for value in choices:
		if value is Dictionary and str((value as Dictionary).get("id", "")) == choice_id:
			return (value as Dictionary).duplicate(true)
	return {}


func _has_candidate_type(candidates: Array, reward_type: String) -> bool:
	for value in candidates:
		if value is Dictionary and str((value as Dictionary).get("type", "")) == reward_type:
			return true
	return false


func _cleanup_runtime(runtime: Object) -> void:
	if runtime != null:
		runtime.reset_for_tests()


func _expect_float(actual: float, expected: float, message: String) -> void:
	_expect(is_equal_approx(actual, expected), "%s (expected %.3f, got %.3f)" % [message, expected, actual])


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

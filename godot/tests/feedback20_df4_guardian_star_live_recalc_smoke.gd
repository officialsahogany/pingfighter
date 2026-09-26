extends SceneTree

const SourceContractFunctionBody := preload("res://tests/source_contract_function_body.gd")

const CharacterInfoOverlayLingpetPresenter := preload(
	"res://scripts/hud/character_info_overlay_lingpet_presenter.gd"
)
const LingpetCurrentProfile := preload("res://scripts/lingpet/lingpet_current_profile.gd")
const LingpetEggRuntime := preload("res://scripts/lingpet/lingpet_egg_runtime.gd")
const LingpetGuardianRunState := preload("res://scripts/lingpet/lingpet_guardian_run_state.gd")
const LingpetGuardianStarPresentation := preload(
	"res://scripts/lingpet/lingpet_guardian_star_presentation.gd"
)
const LingpetOverflowChoiceOverlayHost := preload(
	"res://scripts/hud/lingpet_overflow_choice_overlay_host.gd"
)
const LingpetOverflowGuardianSnapshotBuilder := preload(
	"res://scripts/lingpet/lingpet_overflow_guardian_snapshot_builder.gd"
)
const TowerAscentGuardianSpringNode := preload(
	"res://scripts/tower_ascent/tower_ascent_guardian_spring_node.gd"
)

const PET_ID := "maribo"
const PRICE_GOLD := 830
# 80초 = 강화 천장이자 보통 대역 생명력 품질 1.0. 130초 이상은 프리미엄 등급 가산으로
# 처음부터 5성이 되어 성장 단계별 별점 상승을 볼 수 없다(사용자 2026-09-22 개정).
const DURATION_MAX := 80.0

var _failures: Array[String] = []


class DictionaryOwner:
	extends RefCounted

	var values := {
		"ai_mode": "champion",
		"lingpet_owned_pet_ids": [PET_ID],
		"owned_lingpet_ids": [PET_ID],
		"owned_ringpet_ids": [PET_ID],
		"lingpet_collection": {PET_ID: true},
		"ringpet_collection": {PET_ID: true},
		"owned_lingpets": {PET_ID: true},
		"owned_ringpets": {PET_ID: true},
		"lingpet_slots": [PET_ID, "", ""],
		"ringpet_slots": [PET_ID, "", ""],
		"lingpet_slot_pet_ids": [PET_ID, "", ""],
		"ringpet_slot_pet_ids": [PET_ID, "", ""],
		"lingpet_active_slot_index": 0,
		"ringpet_active_slot_index": 0,
	}

	func _get(property: StringName) -> Variant:
		return values.get(str(property), null)

	func _set(property: StringName, value: Variant) -> bool:
		values[str(property)] = value
		return true


class SinglePetCollection:
	extends RefCounted

	func get_battle_slots() -> Array[String]:
		return [PET_ID]


func _init() -> void:
	_verify_live_growth_and_display_seals()
	_verify_mutation_and_lazy_display_route_audit()
	if _failures.is_empty():
		print(
			"feedback20_df4_guardian_star_live_recalc_smoke: ok "
			+ "LV1=2 FUSION=3 LV3=4 SURFACES=TAB+SPRING+COMPARE "
			+ "PRICE=830_FIXED LAZY=RECALCULATED"
		)
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_live_growth_and_display_seals() -> void:
	var runtime := _build_runtime_fixture()
	var owner := DictionaryOwner.new()
	runtime._sync_owner(owner)
	var initial_profile: Dictionary = runtime._hatch_stat_roll_state.get_guardian_offer_profile(PET_ID)
	var initial_star := int(initial_profile.get("guardian_star_rating", 0))
	_expect(initial_star >= 1 and initial_star <= 2, "Lv.1/Lv.1 fixture must start at one or two stars")
	_expect_eq(int(initial_profile.get("guardian_price_gold", -1)), PRICE_GOLD, "creation price must be recorded before growth")

	var fusion_result: Dictionary = runtime.apply_guardian_enhancement_candidate(
		{"type": LingpetGuardianRunState.REWARD_TYPE_SECOND_ACTIVE_UNLOCK},
		owner,
		null,
		PET_ID
	)
	_expect(bool(fusion_result.get("accepted", false)), "fusion/second-active unlock must apply through the production flow")
	var fused_profile: Dictionary = runtime._hatch_stat_roll_state.get_guardian_offer_profile(PET_ID)
	var fused_star := int(fused_profile.get("guardian_star_rating", 0))
	_expect(fused_star > initial_star, "gaining the second skill slot must raise the cached star rating")
	_expect_eq(int(fused_profile.get("guardian_price_gold", -1)), PRICE_GOLD, "fusion must not change the creation price")

	for reward_type in [
		LingpetGuardianRunState.REWARD_TYPE_ACTIVE_SKILL,
		LingpetGuardianRunState.REWARD_TYPE_ACTIVE_SKILL,
		LingpetGuardianRunState.REWARD_TYPE_PASSIVE_SKILL,
		LingpetGuardianRunState.REWARD_TYPE_PASSIVE_SKILL,
	]:
		var growth_result: Dictionary = runtime.apply_guardian_enhancement_candidate(
			{"type": reward_type, "skill_slot": 1}, owner, null, PET_ID
		)
		_expect(bool(growth_result.get("accepted", false)), "%s Lv.3 growth must apply through the production enhancement flow" % reward_type)

	var expected := LingpetGuardianStarPresentation.compute_from_profile(
		runtime._current_profile,
		runtime.get_duration_pool_max()
	)
	var grown_profile: Dictionary = runtime._hatch_stat_roll_state.get_guardian_offer_profile(PET_ID)
	var grown_star := int(grown_profile.get("guardian_star_rating", 0))
	_expect(grown_star >= 3, "Lv.3/Lv.3 current profile must reach at least three stars")
	_expect(grown_star > fused_star, "Lv.3/Lv.3 enhancement must raise the post-fusion star rating")
	_expect_eq(grown_star, int(expected.get("guardian_star_rating", 0)), "growth hook must persist the common-formula star")
	_expect_float(float(grown_profile.get("guardian_quality_score", -1.0)), float(expected.get("guardian_quality_score", -2.0)), "growth hook must persist the common-formula score")
	_expect_eq(int(grown_profile.get("guardian_price_gold", -1)), PRICE_GOLD, "skill growth must not change the creation price")

	# Deliberately reinstall a coherent but stale cache. The first display build
	# must repair it before any of the three surfaces reads the values.
	var stale_profile: Dictionary = grown_profile.duplicate(true)
	stale_profile["guardian_quality_score"] = float(initial_profile.get("guardian_quality_score", 0.0))
	stale_profile["guardian_star_rating"] = initial_star
	runtime._hatch_stat_roll_state.set_guardian_offer_profile(PET_ID, stale_profile)
	runtime._loadout_state.mark_runtime_cache_applied("stale-rating-display-fixture")
	runtime._sync_owner(owner)
	var lazy_profile: Dictionary = runtime._hatch_stat_roll_state.get_guardian_offer_profile(PET_ID)
	_expect_eq(int(lazy_profile.get("guardian_star_rating", 0)), grown_star, "TAB owner sync must lazily repair a stale rating")
	_expect_eq(int(lazy_profile.get("guardian_price_gold", -1)), PRICE_GOLD, "lazy TAB repair must preserve price")

	var tab_snapshot := CharacterInfoOverlayLingpetPresenter.build_panel_snapshot(
		owner,
		Callable(self, "_safe_owner_get"),
		3
	)
	var snapshot_builder := LingpetOverflowGuardianSnapshotBuilder.new()
	var current_compare: Dictionary = snapshot_builder.build_current(
		SinglePetCollection.new(),
		runtime._loadout_state,
		runtime._guardian_run_state,
		runtime._hatch_stat_roll_state
	)
	var replacement_card: Dictionary = snapshot_builder.build_replacement(
		PET_ID,
		runtime._loadout_state,
		runtime._guardian_run_state,
		runtime._hatch_stat_roll_state
	)
	var spring_offer: Dictionary = lazy_profile.duplicate(true)
	spring_offer["pet_id"] = PET_ID
	var spring_title := TowerAscentGuardianSpringNode.browse_offer_display_name_for_tests(spring_offer)
	var compare_title := str(
		LingpetOverflowChoiceOverlayHost.build_current_guardian_info_for_tests(
			{"current_guardian": current_compare}, "ko"
		).get("title", "")
	)
	var replacement_title := str(
		LingpetOverflowChoiceOverlayHost.build_guardian_info_for_tests(
			{"replacement_guardian": replacement_card}, "ko"
		).get("title", "")
	)
	var expected_stars := LingpetGuardianStarPresentation.star_text(grown_star)
	_expect_eq(int(tab_snapshot.get("guardian_star_rating", 0)), grown_star, "TAB must display the refreshed star")
	_expect_eq(int(current_compare.get("guardian_star_rating", 0)), grown_star, "Spring current comparison must display the refreshed star")
	_expect_eq(int(replacement_card.get("guardian_star_rating", 0)), grown_star, "replacement/new Guardian card must display the refreshed star")
	_expect(str(tab_snapshot.get("title", "")).contains(expected_stars), "TAB title must carry refreshed star glyphs")
	_expect(spring_title.contains(expected_stars), "Guardian Spring card title must carry refreshed star glyphs")
	_expect(compare_title.contains(expected_stars), "Spring comparison title must carry refreshed star glyphs")
	_expect(replacement_title.contains(expected_stars), "replacement/new Guardian title must carry refreshed star glyphs")
	_expect_eq(int(current_compare.get("guardian_price_gold", -1)), PRICE_GOLD, "Spring comparison must preserve creation price")
	_expect_eq(int(replacement_card.get("guardian_price_gold", -1)), PRICE_GOLD, "replacement/new Guardian card must preserve creation price")


func _verify_mutation_and_lazy_display_route_audit() -> void:
	var hatch_source := FileAccess.get_file_as_string("res://scripts/lingpet/lingpet_hatch_stat_roll_state.gd")
	var context_source := FileAccess.get_file_as_string("res://scripts/lingpet/lingpet_guardian_run_context_coordinator.gd")
	var flow_source := FileAccess.get_file_as_string("res://scripts/lingpet/lingpet_guardian_enhance_flow_coordinator.gd")
	var runtime_source := FileAccess.get_file_as_string("res://scripts/lingpet/lingpet_egg_runtime.gd")
	var snapshot_source := FileAccess.get_file_as_string("res://scripts/lingpet/lingpet_overflow_guardian_snapshot_builder.gd")
	var rating_body := _function_body(hatch_source, "func recalculate_guardian_rating")
	_expect(rating_body.contains("LingpetGuardianStarPresentation.compute_from_profile"), "rating owner must recalculate from the current profile")
	_expect(not rating_body.contains("guardian_price_gold\"] ="), "rating refresh must never assign the creation price")
	_expect(context_source.contains("recalculate_guardian_rating"), "current-profile sync must own the common cache refresh")
	_expect(flow_source.contains("handle_enhancement_gain") and flow_source.contains("_hatch_stat_roll_state"), "all enhancement/fusion/stat cards must pass the rating state to the post-growth hook")
	_expect(runtime_source.contains("func debug_grant_and_activate_pet") and runtime_source.contains("_apply_current_loadout(owner, true, false, registry)"), "debug grant changes must converge on current-profile refresh")
	_expect(runtime_source.contains("func _sync_owner") and runtime_source.contains("sync_current_profile"), "TAB owner publish must be a lazy refresh boundary")
	_expect(snapshot_source.count("_recalculate_guardian_rating(") >= 3, "current comparison and replacement/new cards must both refresh before display")
	_expect(FileAccess.file_exists("res://docs/qa/feedback20_df4_star_rating_live_recalc/README.md"), "the audited mutation route list must be recorded in the evidence README")


func _build_runtime_fixture() -> Object:
	var runtime := LingpetEggRuntime.new()
	runtime._state = LingpetEggRuntime.STATE_COMPANION
	runtime._pet_id = PET_ID
	runtime._current_profile.set_pet_id(PET_ID)
	runtime._loadout_state.set_pet_loadout(
		null,
		PET_ID,
		"maribo_hydro_sphere",
		"lingpet_ring_dash",
		1,
		1
	)
	runtime._current_profile.set_loadout_from_data(runtime._loadout_state.get_loadout(PET_ID))
	runtime._guardian_run_state.set_duration_pool_for_tests(DURATION_MAX, DURATION_MAX)
	runtime._hatch_stat_roll_state.set_hatch_stat_roll(PET_ID, 0.0, 0.0)
	runtime._hatch_stat_roll_state.set_guardian_offer_profile(PET_ID, _creation_profile())
	runtime._guardian_run_context_coordinator.sync_current_profile(
		PET_ID,
		PET_ID,
		runtime._current_profile,
		runtime._loadout_state,
		runtime._guardian_run_state,
		runtime._loadout_state.get_loadout(PET_ID),
		runtime._hatch_stat_roll_state
	)
	runtime._loadout_state.mark_runtime_cache_applied("initial-rating-fixture")
	return runtime


static func _creation_profile() -> Dictionary:
	return {
		"patrol_speed_default": 500.0,
		"patrol_speed_min": 440.0,
		"patrol_speed_max": 500.0,
		"hit_gauge_gain": 120.0,
		"defense_or_appearance": 0.15,
		"defense_rate": 0.15,
		"appearance_rate": 0.0,
		"duration_pool_max": DURATION_MAX,
		"guardian_price_gold": PRICE_GOLD,
	}


func _safe_owner_get(owner: Object, key: String, fallback: Variant) -> Variant:
	if owner is DictionaryOwner:
		return (owner as DictionaryOwner).values.get(key, fallback)
	return fallback


static func _function_body(source: String, signature: String) -> String:
	var start := source.find(signature)
	if start < 0:
		return ""
	return SourceContractFunctionBody.extract(source, signature)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _expect_eq(actual: int, expected: int, message: String) -> void:
	if actual != expected:
		_failures.append("%s (expected %d, got %d)" % [message, expected, actual])


func _expect_float(actual: float, expected: float, message: String) -> void:
	if not is_equal_approx(actual, expected):
		_failures.append("%s (expected %.6f, got %.6f)" % [message, expected, actual])

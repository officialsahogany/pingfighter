extends SceneTree

const PerkConversionFlags := preload(
	"res://scripts/characters/perk_conversion_flags.gd"
)
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerRewardPickOfferBuilder := preload(
	"res://scripts/tower_ascent/tower_reward_pick_offer_builder.gd"
)

const BOSS_SLOT_ID := "floor_01_dalji"
const MIN_MUGONG_COUNT := 25
const MAX_MUGONG_COUNT := 35
const SAMPLE_COUNT := 8192
const NO_FUSION_SAMPLE_COUNT := 512
const TARGET_RATE_MIN := 0.45
const TARGET_RATE_MAX := 0.55

var _failures: Array[String] = []


class FakeOwner:
	extends RefCounted

	var selected_character_type := "smasher"
	var current_stage := 1
	var stage1_boss_variant := "dalji"
	var stage_boss_variant := ""


class FakeUnlockStore:
	extends RefCounted

	func is_unlocked(_content_type: String, _content_id: String) -> bool:
		return true


class FakeSkillConfig:
	extends RefCounted

	func is_shared_slot_full() -> bool:
		return false

	func get_shared_slot_swap_candidates(_skill_id: String) -> Array:
		return []

	func get_skill_data(skill_id: String) -> Dictionary:
		if skill_id == "ghost_shot":
			return {"id": skill_id, "name": "Ghost Shot"}
		return {}


class FakeRuntimeState:
	extends RefCounted

	var runtime_skill_levels := {
		"fusion_source_a": 5,
		"fusion_source_b": 5,
	}
	var fusion_candidate_ids: Array[String] = [
		"fusion_source_a",
		"fusion_source_b",
	]

	func get_perk_fusion_candidate_ids(_catalog: Object) -> Array:
		return fusion_candidate_ids.duplicate()

	func get_downtown_treasure_map_reward_pick_multiplier() -> float:
		return 1.0


class FakeCatalog:
	extends RefCounted

	var mugong_count := MIN_MUGONG_COUNT

	func _init(new_mugong_count: int) -> void:
		mugong_count = clampi(
			new_mugong_count,
			MIN_MUGONG_COUNT,
			MAX_MUGONG_COUNT
		)

	func get_all_perk_data() -> Dictionary:
		var data := {
			"fusion_source_a": _mugong_data("Fusion Source A"),
			"fusion_source_b": _mugong_data("Fusion Source B"),
			"unlock_ghost_shot": {
				"name": "Ghost Shot Manual",
				"max_level": 1,
				"rarity": "rare",
				"character_restriction": "smasher",
				"unlocks_skill": "ghost_shot",
			},
		}
		for index in range(mugong_count):
			data["new_mugong_%02d" % index] = _mugong_data(
				"New Mugong %02d" % index
			)
		return data

	func get_perk_data(perk_id: String) -> Dictionary:
		if perk_id == TowerRewardPickOfferBuilder.REFRESH_CHOICE_ID:
			return {
				"id": perk_id,
				"name": "Refresh",
				"description": "Reroll this reward offer.",
				"detail": "Build the next deterministic generation.",
				"tree": "instant",
				"is_instant": true,
			}
		return {
			"id": perk_id,
			"name": "Supreme %s" % perk_id,
			"description": "Supreme reward",
			"max_level": 1,
		}

	func _mugong_data(display_name: String) -> Dictionary:
		return {
			"name": display_name,
			"max_level": 5,
			"descriptions": {1: "%s level one" % display_name},
		}


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Variant:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Variant:
		return instances.get(key, null)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	PerkConversionFlags.debug_set_enabled(true)
	_verify_weight_contract_and_builder_rng()
	_verify_fusion_distribution()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	PerkConversionFlags.debug_set_enabled(false)
	if _failures.is_empty():
		print("tower_reward_pick_fusion_weight_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _verify_weight_contract_and_builder_rng() -> void:
	_expect(
		TowerRewardPickOfferBuilder.FUSION_REMAINDER_WEIGHT == 10,
		"Fusion remainder weight must be ten"
	)
	_expect(
		TowerRewardPickOfferBuilder._reward_remainder_weight(
			{"reward_pick_kind": "fusion"}
		) == 10,
		"Fusion must carry ten remainder tickets"
	)
	_expect(
		TowerRewardPickOfferBuilder._reward_remainder_weight(
			{"reward_pick_kind": "bag_expansion"}
		) == 1,
		"bag_expansion must retain one remainder ticket"
	)
	_expect(
		TowerRewardPickOfferBuilder._reward_remainder_weight(
			{"reward_pick_kind": "mugong"}
		) == 1,
		"each unowned Mugong must retain one remainder ticket"
	)

	var runtime := FakeRuntimeState.new()
	var registry := _build_registry(runtime, FakeCatalog.new(30))
	var builder := TowerRewardPickOfferBuilder.new()
	var context := _build_context("fusion-weight-rng-seal")
	seed(918273)
	var expected_first := randf()
	var expected_second := randf()
	seed(918273)
	var actual_first := randf()
	var first := builder.build_offer(context, FakeOwner.new(), registry, {}, 3)
	var actual_second := randf()
	var repeated := builder.build_offer(context, FakeOwner.new(), registry, {}, 3)
	_expect(bool(first.get("accepted", false)), "production Fusion-weight offer must generate")
	_expect(
		is_equal_approx(actual_first, expected_first)
		and is_equal_approx(actual_second, expected_second),
		"weighted remainder ordering must not consume global RNG"
	)
	_expect(
		var_to_bytes(first.get("choices", []))
		== var_to_bytes(repeated.get("choices", [])),
		"same fixed context and generation must produce byte-identical weighted offers"
	)
	var single_candidate_runtime := FakeRuntimeState.new()
	single_candidate_runtime.fusion_candidate_ids = ["fusion_source_a"]
	var no_fusion_registry := _build_registry(single_candidate_runtime, FakeCatalog.new(30))
	var ineligible_fusion_hits := 0
	for sample_index in range(NO_FUSION_SAMPLE_COUNT):
		var no_fusion := builder.build_offer(
			_build_context("fusion-weight-single-candidate-%03d" % sample_index),
			FakeOwner.new(),
			no_fusion_registry,
			{},
			0
		)
		ineligible_fusion_hits += _count_kind(no_fusion.get("choices", []), "fusion")
	_expect(
		ineligible_fusion_hits == 0,
		"fewer than two materials must keep Fusion appearance at zero percent"
	)
	print(
		"tower_reward_pick_fusion_weight_ineligible: samples=%d hits=%d rate=%.4f"
		% [
			NO_FUSION_SAMPLE_COUNT,
			ineligible_fusion_hits,
			float(ineligible_fusion_hits) / float(max(1, NO_FUSION_SAMPLE_COUNT)),
		]
	)


func _verify_fusion_distribution() -> void:
	var fixtures: Array[Dictionary] = []
	for mugong_count in range(MIN_MUGONG_COUNT, MAX_MUGONG_COUNT + 1):
		var runtime := FakeRuntimeState.new()
		fixtures.append({
			"mugong_count": mugong_count,
			"registry": _build_registry(runtime, FakeCatalog.new(mugong_count)),
		})
	var owner := FakeOwner.new()
	var builder := TowerRewardPickOfferBuilder.new()
	var fusion_hits := 0
	var bag_hits := 0
	var offer_failures := 0
	var special_hits := {
		"vision": 0,
		"supreme": 0,
		"refresh": 0,
		"chosik": 0,
	}
	var remainder_slot_histogram := {0: 0, 1: 0, 2: 0, 3: 0}
	for sample_index in range(SAMPLE_COUNT):
		var fixture: Dictionary = fixtures[sample_index % fixtures.size()]
		var offer := builder.build_offer(
			_build_context("fusion-weight-sample-%05d" % sample_index),
			owner,
			fixture.get("registry") as Object,
			{},
			0
		)
		if not bool(offer.get("accepted", false)):
			offer_failures += 1
			continue
		var choices: Array = offer.get("choices", [])
		fusion_hits += _count_kind(choices, "fusion")
		bag_hits += _count_kind(choices, "bag_expansion")
		var special_count := 0
		for kind: String in special_hits.keys():
			var hits := _count_kind(choices, kind)
			special_hits[kind] = int(special_hits.get(kind, 0)) + hits
			special_count += hits
		var remainder_slots := clampi(3 - special_count, 0, 3)
		remainder_slot_histogram[remainder_slots] = (
			int(remainder_slot_histogram.get(remainder_slots, 0)) + 1
		)
	var fusion_rate := float(fusion_hits) / float(SAMPLE_COUNT)
	print(
		"tower_reward_pick_fusion_weight_distribution: weight=%d samples=%d hits=%d rate=%.4f pool=%d..%d bag_hits=%d special_hits=%s remainder_slots=%s"
		% [
			TowerRewardPickOfferBuilder.FUSION_REMAINDER_WEIGHT,
			SAMPLE_COUNT,
			fusion_hits,
			fusion_rate,
			MIN_MUGONG_COUNT,
			MAX_MUGONG_COUNT,
			bag_hits,
			str(special_hits),
			str(remainder_slot_histogram),
		]
	)
	_expect(offer_failures == 0, "every production distribution sample must generate")
	_expect(
		fusion_rate >= TARGET_RATE_MIN and fusion_rate <= TARGET_RATE_MAX,
		"Fusion appearance rate must stay in 45..55 percent, got %.4f" % fusion_rate
	)
	_expect(
		_rate(special_hits, "vision") >= 0.15
		and _rate(special_hits, "vision") <= 0.25,
		"distribution must include the live 20 percent Vision lane"
	)
	_expect(
		_rate(special_hits, "supreme") >= 0.03
		and _rate(special_hits, "supreme") <= 0.08,
		"distribution must include the live floor-one Supreme lane"
	)
	_expect(
		_rate(special_hits, "refresh") >= 0.10
		and _rate(special_hits, "refresh") <= 0.20,
		"distribution must include the live 15 percent refresh lane"
	)
	_expect(
		_rate(special_hits, "chosik") >= 0.18
		and _rate(special_hits, "chosik") <= 0.30,
		"distribution must include the live Chosik reservation lane"
	)


func _build_registry(runtime: Object, catalog: Object) -> FakeRegistry:
	var registry := FakeRegistry.new()
	registry.instances = {
		"runtime_perk_state": runtime,
		"runtime_perk_catalog": catalog,
		"tower_ascent_unlock_store": FakeUnlockStore.new(),
		"smasher_skill_config": FakeSkillConfig.new(),
	}
	return registry


func _build_context(resolution_id: String) -> Dictionary:
	return {
		"node_resolution_id": resolution_id,
		"boss_slot_id": BOSS_SLOT_ID,
		"floor": 1,
		"map_seed": 912,
		"skipped_boss_ids": [],
		"burned_vision_boss_ids": [],
	}


func _count_kind(choices: Array, kind: String) -> int:
	var count := 0
	for choice_value: Variant in choices:
		if (
			choice_value is Dictionary
			and str((choice_value as Dictionary).get("reward_pick_kind", "")) == kind
		):
			count += 1
	return count


func _rate(hit_counts: Dictionary, kind: String) -> float:
	return float(hit_counts.get(kind, 0)) / float(SAMPLE_COUNT)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

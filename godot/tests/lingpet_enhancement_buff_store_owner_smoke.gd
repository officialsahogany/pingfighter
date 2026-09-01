extends SceneTree

const LingpetEnhancementBuffStore := preload(
	"res://scripts/lingpet/lingpet_enhancement_buff_store.gd"
)
const LingpetCurrentProfile := preload(
	"res://scripts/lingpet/lingpet_current_profile.gd"
)

const LABELS := {
	LingpetEnhancementBuffStore.REWARD_TYPE_ACTIVE_SKILL: "액티브 스킬 +1",
	LingpetEnhancementBuffStore.REWARD_TYPE_PASSIVE_SKILL: "패시브 스킬 +1",
	LingpetEnhancementBuffStore.REWARD_TYPE_MOBILITY: "기동 강화",
	LingpetEnhancementBuffStore.REWARD_TYPE_DEFENSE: "방어 강화",
	LingpetEnhancementBuffStore.REWARD_TYPE_GAUGE: "기력 강화",
	LingpetEnhancementBuffStore.REWARD_TYPE_NO_REWARD: "보상 없음",
}

var _failures: Array[String] = []


func _init() -> void:
	_verify_stack_caps_saturate()
	_verify_defense_and_appearance_tuning()
	_verify_replacement_and_uncapped_skill_fallback()
	_verify_effective_skill_level_channel()
	_verify_serialization_owner()
	_verify_owner_wiring()

	if _failures.is_empty():
		print("lingpet_enhancement_buff_store_owner_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_stack_caps_saturate() -> void:
	var pet_data := _make_pet_data()
	for _index in range(9):
		LingpetEnhancementBuffStore.apply_reward_to_pet_counts(
			pet_data,
			{"type": LingpetEnhancementBuffStore.REWARD_TYPE_MOBILITY}
		)
	for _index in range(9):
		LingpetEnhancementBuffStore.apply_reward_to_pet_counts(
			pet_data,
			{"type": LingpetEnhancementBuffStore.REWARD_TYPE_DEFENSE}
		)
	for _index in range(7):
		LingpetEnhancementBuffStore.apply_reward_to_pet_counts(
			pet_data,
			{"type": LingpetEnhancementBuffStore.REWARD_TYPE_GAUGE}
		)
	var counts := LingpetEnhancementBuffStore.reward_counts_snapshot(pet_data)
	_expect_eq(
		int(counts.get("mobility_stacks", 0)),
		6,
		"mobility stacks should saturate at the preserved cap"
	)
	_expect_eq(
		int(counts.get("defense_stacks", 0)),
		6,
		"defense stacks should saturate at the tuned cap"
	)
	_expect_eq(
		int(counts.get("gauge_stacks", 0)),
		4,
		"gauge stacks should saturate at the preserved cap"
	)
	_expect_eq(
		int(counts.get("support_stacks", 0)),
		10,
		"derived support stacks should remain defense plus gauge"
	)


func _verify_defense_and_appearance_tuning() -> void:
	var patrol_profile := LingpetCurrentProfile.new()
	patrol_profile.set_pet_id("maribo")
	patrol_profile.set_loadout("", "", 0, 0)
	var base_defense := patrol_profile.get_stat("defense_rate", 0.0)
	var patrol_rewards := LingpetEnhancementBuffStore.get_empty_reward_counts()
	patrol_rewards["defense_stacks"] = 1
	patrol_rewards["signature"] = LingpetEnhancementBuffStore.build_reward_signature(
		patrol_rewards
	)
	patrol_profile.set_enhancement_rewards(patrol_rewards)
	_expect_float(
		patrol_profile.get_stat("defense_rate", 0.0),
		base_defense + LingpetCurrentProfile.ENHANCEMENT_PATROL_DEFENSE_BONUS,
		"one defense stack should add the profile-owned defense bonus"
	)
	patrol_rewards["defense_stacks"] = LingpetEnhancementBuffStore.MAX_DEFENSE_STACKS
	patrol_rewards["signature"] = LingpetEnhancementBuffStore.build_reward_signature(
		patrol_rewards
	)
	patrol_profile.set_enhancement_rewards(patrol_rewards)
	_expect_float(
		patrol_profile.get_stat("defense_rate", 0.0),
		base_defense + minf(
			float(LingpetEnhancementBuffStore.MAX_DEFENSE_STACKS)
			* LingpetCurrentProfile.ENHANCEMENT_PATROL_DEFENSE_BONUS,
			LingpetCurrentProfile.ENHANCEMENT_PATROL_DEFENSE_STACK_CAP
		),
		"maximum defense stacks should respect the profile-owned defense cap"
	)

	var flight_profile := LingpetCurrentProfile.new()
	flight_profile.set_pet_id("rabi")
	flight_profile.set_loadout("", "", 0, 0)
	var base_appearance := flight_profile.get_stat("appearance_rate", 0.0)
	var flight_rewards := LingpetEnhancementBuffStore.get_empty_reward_counts()
	flight_rewards["mobility_stacks"] = 1
	flight_rewards["signature"] = LingpetEnhancementBuffStore.build_reward_signature(
		flight_rewards
	)
	flight_profile.set_enhancement_rewards(flight_rewards)
	_expect_float(
		flight_profile.get_stat("appearance_rate", 0.0),
		base_appearance + LingpetCurrentProfile.ENHANCEMENT_FLIGHT_APPEARANCE_BONUS,
		"one flight mobility stack should add the profile-owned appearance bonus"
	)
	flight_rewards["mobility_stacks"] = 6
	flight_rewards["signature"] = LingpetEnhancementBuffStore.build_reward_signature(
		flight_rewards
	)
	flight_profile.set_enhancement_rewards(flight_rewards)
	_expect_float(
		flight_profile.get_stat("appearance_rate", 0.0),
		base_appearance + minf(
			float(LingpetEnhancementBuffStore.MAX_MOBILITY_STACKS)
			* LingpetCurrentProfile.ENHANCEMENT_FLIGHT_APPEARANCE_BONUS,
			LingpetCurrentProfile.ENHANCEMENT_FLIGHT_APPEARANCE_CAP
		),
		"maximum flight mobility stacks should respect the profile-owned appearance cap"
	)


func _verify_replacement_and_uncapped_skill_fallback() -> void:
	var recoverable := _make_pet_data()
	var recoverable_counts := _fully_maxed_counts()
	recoverable_counts["active_skill_bonus"] = 0
	recoverable_counts["signature"] = LingpetEnhancementBuffStore.build_reward_signature(
		recoverable_counts
	)
	recoverable[LingpetEnhancementBuffStore.REWARD_COUNTS_KEY] = recoverable_counts
	var replacement := LingpetEnhancementBuffStore.resolve_effective_reward_card(
		recoverable,
		{"type": LingpetEnhancementBuffStore.REWARD_TYPE_DEFENSE, "label": "방어 강화"},
		LABELS
	)
	_expect_str(
		str(replacement.get("type", "")),
		LingpetEnhancementBuffStore.REWARD_TYPE_ACTIVE_SKILL,
		"an inapplicable capped stat card should recover into open skill capacity"
	)
	_expect_str(
		str(replacement.get("replaced_type", "")),
		LingpetEnhancementBuffStore.REWARD_TYPE_DEFENSE,
		"replacement should retain the rejected card type"
	)

	var maxed := _make_pet_data()
	maxed[LingpetEnhancementBuffStore.REWARD_COUNTS_KEY] = _fully_maxed_counts()
	var overflow_reward := LingpetEnhancementBuffStore.resolve_effective_reward_card(
		maxed,
		{"type": LingpetEnhancementBuffStore.REWARD_TYPE_GAUGE, "label": "기력 강화"},
		LABELS
	)
	_expect_str(
		str(overflow_reward.get("type", "")),
		LingpetEnhancementBuffStore.REWARD_TYPE_ACTIVE_SKILL,
		"a stat-capped store should retain an uncapped effective-rank reward lane"
	)
	_expect(not bool(overflow_reward.get("no_reward", false)), "effective-rank overflow must not become NO_REWARD")
	var applied := LingpetEnhancementBuffStore.apply_guardian_enhancement_to_pet(maxed, overflow_reward)
	_expect(bool(applied.get("accepted", false)), "the selected overflow skill reward should remain applicable")
	var after_counts: Dictionary = applied.get("reward_counts", {}) as Dictionary
	_expect_eq(
		LingpetEnhancementBuffStore.get_effective_skill_level(1, after_counts, "active_skill_bonus"),
		6,
		"an authored Lv.1 skill with five enhancement bonuses should resolve to effective Lv.6"
	)


func _verify_effective_skill_level_channel() -> void:
	var rewards := LingpetEnhancementBuffStore.get_empty_reward_counts()
	rewards["active_skill_bonus"] = 2
	rewards["passive_skill_bonus"] = 1
	rewards["signature"] = LingpetEnhancementBuffStore.build_reward_signature(rewards)
	_expect_eq(
		LingpetEnhancementBuffStore.get_effective_skill_level(1, rewards, "active_skill_bonus"),
		3,
		"buff-store effective active level should add base and bonus"
	)
	var profile := LingpetCurrentProfile.new()
	profile.set_pet_id("maribo")
	profile.set_enhancement_rewards(rewards)
	var active_base := profile.get_active_skill_level_for_slot(0)
	var active_effective := int(profile.call("_get_effective_active_skill_level", 0))
	_expect_eq(active_base, 1, "profile fixture should keep the catalog base active level")
	_expect_eq(active_effective, 3, "profile should read the divergent base-plus-bonus level from the buff store")
	_expect(active_effective != active_base, "effective level seal must diverge from base-only behavior")


func _verify_serialization_owner() -> void:
	var pet_data := _make_pet_data()
	pet_data[LingpetEnhancementBuffStore.REWARD_COUNTS_KEY] = {
		"defense_stacks": 1,
		"gauge_stacks": 2,
	}
	var serialized := LingpetEnhancementBuffStore.sanitize_pet_run_state(pet_data)
	var counts: Dictionary = serialized.get(
		LingpetEnhancementBuffStore.REWARD_COUNTS_KEY,
		{}
	) as Dictionary
	_expect_eq(int(counts.get("support_stacks", 0)), 3, "serialized counts should rebuild derived support stacks")
	_expect(
		str(counts.get("signature", "")) == LingpetEnhancementBuffStore.build_reward_signature(counts),
		"serialized counts should carry the store-owned signature"
	)


func _verify_owner_wiring() -> void:
	var affinity_source := FileAccess.get_file_as_string(
		"res://scripts/lingpet/lingpet_guardian_run_state.gd"
	)
	var profile_source := FileAccess.get_file_as_string(
		"res://scripts/lingpet/lingpet_current_profile.gd"
	)
	_expect(
		affinity_source.find("LingpetEnhancementBuffStore.apply_guardian_enhancement_to_pet(") >= 0,
		"guardian facade should delegate enhancement application to the unique buff store"
	)
	_expect(affinity_source.find("func add_points(") < 0, "retired affinity point grants must not survive in the guardian facade")
	_expect(affinity_source.find("func _build_reward_deck(") < 0, "retired affinity reward decks must not survive in the guardian facade")
	_expect(
		affinity_source.find("func _can_apply_skill_bonus(") < 0,
		"affinity facade should not retain buff applicability internals"
	)
	_expect(
		profile_source.find("LingpetEnhancementBuffStore.get_effective_skill_level(") >= 0,
		"current profile should read effective levels from the buff store"
	)


func _make_pet_data() -> Dictionary:
	return {
		"pet_id": "maribo",
		"reward_motion_style": LingpetEnhancementBuffStore.MOTION_STYLE_PATROL,
		"active_skill_base_level": 1,
		"passive_skill_base_level": 1,
		LingpetEnhancementBuffStore.REWARD_COUNTS_KEY:
			LingpetEnhancementBuffStore.get_empty_reward_counts(),
	}


func _fully_maxed_counts() -> Dictionary:
	var counts := LingpetEnhancementBuffStore.get_empty_reward_counts()
	counts["active_unlocked"] = true
	counts["passive_unlocked"] = true
	counts["second_active_unlocked"] = true
	counts["second_passive_unlocked"] = true
	counts["active_skill_bonus"] = 4
	counts["passive_skill_bonus"] = 4
	counts["second_active_skill_bonus"] = 4
	counts["second_passive_skill_bonus"] = 4
	counts["mobility_stacks"] = 6
	counts["defense_stacks"] = 6
	counts["gauge_stacks"] = 4
	counts["support_stacks"] = 10
	counts["signature"] = LingpetEnhancementBuffStore.build_reward_signature(counts)
	return counts


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _expect_eq(actual: int, expected: int, message: String) -> void:
	if actual != expected:
		_failures.append("%s (expected %d, got %d)" % [message, expected, actual])


func _expect_str(actual: String, expected: String, message: String) -> void:
	if actual != expected:
		_failures.append("%s (expected %s, got %s)" % [message, expected, actual])


func _expect_float(actual: float, expected: float, message: String) -> void:
	if not is_equal_approx(actual, expected):
		_failures.append("%s (expected %.4f, got %.4f)" % [message, expected, actual])

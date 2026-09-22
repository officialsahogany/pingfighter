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
	_verify_defense_gate_stops_at_total_cap()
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
	for _index in range(LingpetEnhancementBuffStore.MAX_DEFENSE_STACKS + 3):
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
		LingpetEnhancementBuffStore.MAX_DEFENSE_STACKS,
		"defense stacks should saturate at the store-owned safety bound"
	)
	_expect_eq(
		int(counts.get("gauge_stacks", 0)),
		4,
		"gauge stacks should saturate at the preserved cap"
	)
	_expect_eq(
		int(counts.get("support_stacks", 0)),
		LingpetEnhancementBuffStore.MAX_DEFENSE_STACKS + 4,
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
	# 사용자 2026-09-22: 방어율은 강화로 80% 까지. 스택 레인은 부화 개체값 천장과
	# 나누지 않고 합계 캡(0.80)에만 걸린다. 안전 상한 스택 수는 캡을 넘겨야 한다.
	_expect(
		float(LingpetEnhancementBuffStore.MAX_DEFENSE_STACKS)
		* LingpetCurrentProfile.ENHANCEMENT_PATROL_DEFENSE_BONUS
		>= LingpetCurrentProfile.ENHANCEMENT_PATROL_DEFENSE_CAP - 0.0005,
		"MAX_DEFENSE_STACKS x per-stack bonus must reach the 80 percent total cap"
	)
	_expect_float(
		patrol_profile.get_stat("defense_rate", 0.0),
		minf(
			base_defense
			+ float(LingpetEnhancementBuffStore.MAX_DEFENSE_STACKS)
			* LingpetCurrentProfile.ENHANCEMENT_PATROL_DEFENSE_BONUS,
			LingpetCurrentProfile.ENHANCEMENT_PATROL_DEFENSE_CAP
		),
		"maximum defense stacks should reach and respect the 80 percent total cap"
	)
	_expect_float(
		patrol_profile.get_stat("defense_rate", 0.0),
		LingpetCurrentProfile.ENHANCEMENT_PATROL_DEFENSE_CAP,
		"maximum defense stacks on the Maribo base must land exactly on the 80 percent cap"
	)
	# Reverse leg: the old shared +0.08 stack ceiling would stop two stacks short.
	_expect(
		patrol_profile.get_stat("defense_rate", 0.0) > base_defense + 0.08 + 0.0005,
		"defense stacks must no longer be clamped by the retired +0.08 stack ceiling"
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


# 사용자 2026-09-22: 방어율 강화는 합계 80% 에서 멈춘다. 게이트는 바닥값(기본+패시브+
# 부화 개체값) 위에 스택을 얹어 판정하므로 죽은 뽑기(효과 0)가 없고, 마지막
# 스택은 캡까지만 붙는다.
func _verify_defense_gate_stops_at_total_cap() -> void:
	var bonus := LingpetEnhancementBuffStore.ENHANCEMENT_PATROL_DEFENSE_BONUS
	var cap := LingpetEnhancementBuffStore.ENHANCEMENT_PATROL_DEFENSE_CAP
	var card := {"type": LingpetEnhancementBuffStore.REWARD_TYPE_DEFENSE}
	var overshoot := _make_pet_data()
	overshoot[LingpetEnhancementBuffStore.DEFENSE_RATE_FLOOR_KEY] = 0.30
	var applied := 0
	while LingpetEnhancementBuffStore.can_apply_reward_card(overshoot, card) and applied < 32:
		if applied == 6:
			_expect_float(
				LingpetEnhancementBuffStore.get_next_defense_stack_gain(overshoot),
				cap - (0.30 + 6.0 * bonus),
				"the final defense stack must report only the gain that fits under the cap"
			)
		LingpetEnhancementBuffStore.apply_reward_to_pet_counts(overshoot, card)
		applied += 1
	_expect_eq(applied, 7, "a 30 percent floor must accept exactly seven defense stacks before the 80 percent cap")
	_expect_float(
		LingpetEnhancementBuffStore.get_defense_rate_after_stacks(overshoot, applied),
		cap,
		"seven stacks on a 30 percent floor must land on the 80 percent cap"
	)
	_expect(
		not LingpetEnhancementBuffStore.can_apply_reward_card(overshoot, card),
		"a capped defense lane must leave the candidate pool"
	)
	var exact := _make_pet_data()
	exact[LingpetEnhancementBuffStore.DEFENSE_RATE_FLOOR_KEY] = 0.16
	var exact_applied := 0
	while LingpetEnhancementBuffStore.can_apply_reward_card(exact, card) and exact_applied < 32:
		LingpetEnhancementBuffStore.apply_reward_to_pet_counts(exact, card)
		exact_applied += 1
	_expect_eq(exact_applied, 8, "a 16 percent floor must reach the cap in exactly eight stacks with no zero-gain draw")
	_expect_float(
		LingpetEnhancementBuffStore.get_next_defense_stack_gain(exact),
		0.0,
		"a lane sitting on the cap must report zero further gain"
	)
	var saturated := _make_pet_data()
	saturated[LingpetEnhancementBuffStore.DEFENSE_RATE_FLOOR_KEY] = cap
	_expect(
		not LingpetEnhancementBuffStore.can_apply_reward_card(saturated, card),
		"a floor already at the cap must never offer a defense stack"
	)
	var flight := _make_pet_data()
	flight["reward_motion_style"] = LingpetEnhancementBuffStore.MOTION_STYLE_FLIGHT
	flight[LingpetEnhancementBuffStore.DEFENSE_RATE_FLOOR_KEY] = 0.0
	_expect(
		not LingpetEnhancementBuffStore.can_apply_reward_card(flight, card),
		"flight guardians must stay excluded from the defense lane"
	)
	var no_floor := _make_pet_data()
	_expect(
		LingpetEnhancementBuffStore.can_apply_reward_card(no_floor, card),
		"a pet without a configured floor must still be offered its first defense stack"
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
	counts["mobility_stacks"] = LingpetEnhancementBuffStore.MAX_MOBILITY_STACKS
	counts["defense_stacks"] = LingpetEnhancementBuffStore.MAX_DEFENSE_STACKS
	counts["gauge_stacks"] = LingpetEnhancementBuffStore.MAX_GAUGE_STACKS
	counts["support_stacks"] = (
		LingpetEnhancementBuffStore.MAX_DEFENSE_STACKS
		+ LingpetEnhancementBuffStore.MAX_GAUGE_STACKS
	)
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

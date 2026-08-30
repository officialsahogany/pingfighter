extends SceneTree

const MythicItemRuntime := preload("res://scripts/items/mythic_item_runtime.gd")
const PerkConversionFlags := preload(
	"res://scripts/characters/perk_conversion_flags.gd"
)
const RuntimePerkCatalog := preload(
	"res://scripts/characters/runtime_perk_catalog.gd"
)
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const VictoryLootPhaseState := preload(
	"res://scripts/core/victory_loot_phase_state.gd"
)

const LARGE_VIEW := Vector2(2020.0, 1246.0)
const COMPACT_VIEW := Vector2(760.0, 750.0)
const DOWSING_ID := "dowsing_goggles"

var _failures: Array[String] = []


class FakeOwner:
	extends RefCounted

	var selected_character_type := "smasher"
	var current_stage := 1
	var stage1_boss_variant := "dalji"
	var stage_boss_variant := ""
	var starting_dash_tokens := 1
	var player_paddle_width := 155.0
	var player_paddle_height := 50.0
	var player_pos := Vector2(302.5, 700.0)
	var runtime_perk_levels: Dictionary = {}
	var _dynamic_values: Dictionary = {}

	func _set(property: StringName, value: Variant) -> bool:
		_dynamic_values[str(property)] = value
		return true

	func _get(property: StringName) -> Variant:
		return _dynamic_values.get(str(property), null)

	func queue_redraw() -> void:
		pass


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

	func get_skill_data(_skill_id: String) -> Dictionary:
		return {}


class FakeCardRenderer:
	extends RefCounted

	func prewarm_traditional_choice_assets() -> void:
		pass

	func prewarm_tower_reward_upgrade_success_fx() -> void:
		pass


class FakeFlowOwner:
	extends RefCounted

	var resolution_id := "tower-dowsing-production"
	var balances := {"muhon": 20, "gold": 0, "chance_gems": 0}
	var margin_reward: Dictionary = {}

	func _init(new_resolution_id: String) -> void:
		resolution_id = new_resolution_id

	func apply_victory_margin_reward(player_score: int, boss_score: int) -> Dictionary:
		var amount := maxi(0, player_score - boss_score)
		balances["muhon"] = int(balances.get("muhon", 0)) + amount
		margin_reward = {
			"node_resolution_id": "%s:victory-margin" % resolution_id,
			"player_score": player_score,
			"boss_score": boss_score,
			"amount": amount,
		}
		return {
			"accepted": true,
			"applied": true,
			"amount": amount,
			"balances": balances.duplicate(true),
		}

	func get_reward_pick_context() -> Dictionary:
		return {
			"node_resolution_id": resolution_id,
			"boss_slot_id": "floor_01_dalji",
			"floor": 1,
			"map_seed": 19027,
			"skipped_boss_ids": [],
			"burned_vision_boss_ids": [],
			"victory_margin_reward": margin_reward.duplicate(true),
		}

	func get_run_state_snapshot() -> Dictionary:
		return balances.duplicate(true)

	func finalize_reward_pick(_vision_boss_slot_id: String = "") -> Dictionary:
		return {"accepted": true, "applied": true}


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
	_verify_injected_runtime_roll_boundaries()
	_verify_production_levels_and_stamps()
	_verify_polish_threshold_through_production_builder()
	_verify_offer_rng_and_five_card_layout()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	PerkConversionFlags.debug_set_enabled(false)
	if _failures.is_empty():
		print(
			"tower_reward_pick_dowsing_goggles_smoke: levels=0/1/2/3 cards=4/5 polish_chance=45.8"
		)
		print("tower_reward_pick_dowsing_goggles_smoke: production_builder=true global_rng_isolated=true")
		print("tower_reward_pick_dowsing_goggles_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _verify_injected_runtime_roll_boundaries() -> void:
	var level_zero := _build_runtime({})
	var zero_runtime: Object = level_zero.get("mythic_runtime", null)
	_expect(
		int(zero_runtime.get_runtime_perk_choice_count_bonus(null, null, 0.0)) == 0,
		"Dowsing Lv.0 injected roll must not add a card"
	)
	var level_one := _build_runtime({DOWSING_ID: 1})
	var one_runtime: Object = level_one.get("mythic_runtime", null)
	_expect_close(
		one_runtime.get_dowsing_goggles_bonus_perk_chance_pct(),
		40.0,
		"Dowsing Lv.1 canonical chance"
	)
	_expect(
		int(one_runtime.get_runtime_perk_choice_count_bonus(null, null, 0.399999)) == 1,
		"Dowsing Lv.1 injected roll below 0.40 must hit"
	)
	_expect(
		int(one_runtime.get_runtime_perk_choice_count_bonus(null, null, 0.40)) == 0,
		"Dowsing Lv.1 injected roll exactly at 0.40 must miss"
	)
	var level_two := _build_runtime({DOWSING_ID: 2})
	var two_runtime: Object = level_two.get("mythic_runtime", null)
	_expect_close(
		two_runtime.get_dowsing_goggles_bonus_perk_chance_pct(),
		70.0,
		"Dowsing Lv.2 canonical chance"
	)
	_expect(
		int(two_runtime.get_runtime_perk_choice_count_bonus(null, null, 0.699999)) == 1,
		"Dowsing Lv.2 injected roll below 0.70 must hit"
	)
	_expect(
		int(two_runtime.get_runtime_perk_choice_count_bonus(null, null, 0.70)) == 0,
		"Dowsing Lv.2 injected roll exactly at 0.70 must miss"
	)
	var level_three := _build_runtime({DOWSING_ID: 3})
	var three_runtime: Object = level_three.get("mythic_runtime", null)
	_expect_close(
		three_runtime.get_dowsing_goggles_bonus_perk_chance_pct(),
		100.0,
		"Dowsing Lv.3 canonical chance"
	)
	_expect(
		int(three_runtime.get_runtime_perk_choice_count_bonus(null, null, 0.999999)) == 1,
		"Dowsing Lv.3 injected offer draw must guarantee the fifth card"
	)
	_expect(
		int(three_runtime.get_runtime_perk_choice_count_bonus(null, null, 1.0)) == 1,
		"Dowsing Lv.3 must remain guaranteed at the injected-roll upper boundary"
	)


func _verify_production_levels_and_stamps() -> void:
	var no_runtime := _start_production_offer("no-owned-runtime", {}, 0.0, false)
	_expect(bool(no_runtime.get("started", false)), "no-owned Tower reward pick must start")
	_expect(
		_choices(no_runtime).size() == 4,
		"missing Dowsing runtime must leave the Tower reward pick at four cards"
	)
	var level_zero := _start_production_offer("owned-level-zero", {}, 0.0)
	_expect(bool(level_zero.get("started", false)), "Dowsing Lv.0 Tower reward pick must start")
	_expect(
		_choices(level_zero).size() == 4,
		"Dowsing Lv.0 must leave the production Tower reward pick at four cards"
	)
	var level_one_hit := _start_production_offer(
		"level-one-hit",
		{DOWSING_ID: 1},
		0.399999
	)
	_expect(bool(level_one_hit.get("started", false)), "Dowsing Lv.1 hit offer must start")
	_verify_bonus_choice_contract(level_one_hit, "Dowsing Lv.1 hit")
	var level_one_miss := _start_production_offer(
		"level-one-boundary-miss",
		{DOWSING_ID: 1},
		0.40
	)
	_expect(bool(level_one_miss.get("started", false)), "Dowsing Lv.1 miss offer must start")
	_expect(
		_choices(level_one_miss).size() == 4,
		"Dowsing Lv.1 roll exactly at 40 percent must retain four cards"
	)
	var level_two_hit := _start_production_offer(
		"level-two-hit",
		{DOWSING_ID: 2},
		0.699999
	)
	_expect(bool(level_two_hit.get("started", false)), "Dowsing Lv.2 hit offer must start")
	_verify_bonus_choice_contract(level_two_hit, "Dowsing Lv.2 hit")
	var level_two_miss := _start_production_offer(
		"level-two-boundary-miss",
		{DOWSING_ID: 2},
		0.70
	)
	_expect(bool(level_two_miss.get("started", false)), "Dowsing Lv.2 miss offer must start")
	_expect(
		_choices(level_two_miss).size() == 4,
		"Dowsing Lv.2 roll exactly at 70 percent must retain four cards"
	)
	var level_three := _start_production_offer(
		"level-three-guaranteed",
		{DOWSING_ID: 3},
		1.0
	)
	_expect(bool(level_three.get("started", false)), "Dowsing Lv.3 offer must start")
	_verify_bonus_choice_contract(level_three, "Dowsing Lv.3 guaranteed")


func _verify_polish_threshold_through_production_builder() -> void:
	var unpolished := _start_production_offer(
		"level-one-unpolished-44",
		{DOWSING_ID: 1},
		0.44
	)
	_expect(
		_choices(unpolished).size() == 4,
		"unpolished Dowsing Lv.1 roll at 44 percent must miss the 40-percent lane"
	)
	var polished := _start_production_offer(
		"level-one-polished-44",
		{DOWSING_ID: 1, "item_polish": 2},
		0.44
	)
	var polished_runtime: Object = polished.get("mythic_runtime", null)
	_expect_close(
		polished_runtime.get_dowsing_goggles_bonus_perk_chance_pct(),
		45.8,
		"Dowsing Lv.1 must reuse the canonical Lv.2 Polish amplification"
	)
	_verify_bonus_choice_contract(polished, "Polished Dowsing Lv.1")


func _verify_offer_rng_and_five_card_layout() -> void:
	seed(918273)
	var expected_first := randf()
	var expected_second := randf()
	seed(918273)
	var actual_first := randf()
	var first := _start_production_offer(
		"local-dowsing-rng",
		{DOWSING_ID: 3},
		null
	)
	var actual_second := randf()
	_expect(
		is_equal_approx(actual_first, expected_first),
		"global RNG counterproof fixture must begin on the expected draw"
	)
	_expect(
		is_equal_approx(actual_second, expected_second),
		"Tower Dowsing roll must use offer-owned RNG and leave global randf untouched"
	)
	for _index in range(23):
		randf()
	var repeated := _start_production_offer(
		"local-dowsing-rng",
		{DOWSING_ID: 3},
		null
	)
	_expect(
		var_to_bytes(_choices(first)) == var_to_bytes(_choices(repeated)),
		"unrelated global draws must not perturb the deterministic Tower Dowsing offer"
	)
	var reward_state: Object = first.get("reward_state", null)
	if reward_state == null:
		_expect(false, "five-card layout fixture must expose the production reward state")
		return
	reward_state.update(1.0)
	_verify_layout_contract(reward_state, LARGE_VIEW, 324.0, 24.0, 1716.0)
	_verify_layout_contract(reward_state, COMPACT_VIEW, 129.0, 10.0, 685.0)


func _verify_bonus_choice_contract(env: Dictionary, label: String) -> void:
	var choices := _choices(env)
	_expect(choices.size() == 5, "%s must expose five production cards" % label)
	if choices.size() != 5:
		return
	var stamped_count := 0
	for index in range(choices.size()):
		var choice := choices[index]
		if bool(choice.get("is_dowsing_goggles_bonus", false)):
			stamped_count += 1
		_expect(
			int(choice.get("reward_pick_slot_index", -1)) == index,
			"%s slot %d must retain production slot metadata" % [label, index]
		)
	var bonus_choice := choices[4]
	_expect(stamped_count == 1, "%s must stamp exactly one Dowsing bonus card" % label)
	_expect(
		bool(bonus_choice.get("is_dowsing_goggles_bonus", false))
		and str(bonus_choice.get("bonus_source_item", "")) == DOWSING_ID
		and str(bonus_choice.get("offer_lane", "")) == "dowsing_bonus"
		and bool(bonus_choice.get("offer_protected", false)),
		"%s fifth card must carry the shared Dowsing lane/protection stamp contract" % label
	)
	var reward_state: Object = env.get("reward_state", null)
	var offer_value: Variant = reward_state.get("_offer") if reward_state != null else {}
	var offer: Dictionary = offer_value if offer_value is Dictionary else {}
	_expect(
		int(offer.get("requested_card_count", -1)) == 5
		and int(offer.get("actual_card_count", -1)) == 5,
		"%s offer metadata must report the dynamic five-card target" % label
	)


func _verify_layout_contract(
	reward_state: Object,
	view_size: Vector2,
	expected_card_width: float,
	expected_gap: float,
	expected_total_width: float
) -> void:
	var model: Dictionary = reward_state.build_view_model(view_size)
	var layout_value: Variant = model.get("layout", {})
	var layout: Dictionary = layout_value if layout_value is Dictionary else {}
	var card_size_value: Variant = layout.get("card_size", Vector2.ZERO)
	var card_size: Vector2 = card_size_value if card_size_value is Vector2 else Vector2.ZERO
	var card_gap := float(layout.get("card_gap", -1.0))
	_expect_close(card_size.x, expected_card_width, "five-card layout width at %s" % view_size)
	_expect_close(card_gap, expected_gap, "five-card layout gap at %s" % view_size)
	_expect_close(
		float(layout.get("total_width", -1.0)),
		expected_total_width,
		"five-card layout total width at %s" % view_size
	)
	var rects: Array = model.get("card_rects", [])
	_expect(rects.size() == 5, "five-card layout must publish five rects at %s" % view_size)
	for index in range(rects.size()):
		if not (rects[index] is Rect2):
			_expect(false, "five-card layout slot must be Rect2 at %s" % view_size)
			continue
		var rect := rects[index] as Rect2
		_expect(
			rect.has_area()
			and rect.position.x >= 0.0
			and rect.position.y >= 0.0
			and rect.end.x <= view_size.x
			and rect.end.y <= view_size.y,
			"five-card layout slot %d must remain inside %s" % [index, view_size]
		)
		_expect(
			reward_state.get_card_index_at(rect.get_center(), view_size) == index,
			"five-card layout slot %d must preserve hit-index routing at %s"
			% [index, view_size]
		)
		if index <= 0 or not (rects[index - 1] is Rect2):
			continue
		var previous_rect := rects[index - 1] as Rect2
		_expect(
			not previous_rect.intersects(rect)
			and is_equal_approx(rect.position.x - previous_rect.end.x, card_gap),
			"five-card layout slot %d must preserve the shared gap at %s" % [index, view_size]
		)


func _build_runtime(levels: Dictionary) -> Dictionary:
	var runtime_state := RuntimePerkState.new()
	runtime_state.runtime_skill_levels = levels.duplicate(true)
	var mythic_runtime := MythicItemRuntime.new()
	mythic_runtime.runtime_perk_state_ref = runtime_state
	return {
		"runtime_state": runtime_state,
		"mythic_runtime": mythic_runtime,
	}


func _start_production_offer(
	case_id: String,
	levels: Dictionary,
	dowsing_roll_override: Variant,
	include_mythic_runtime: bool = true
) -> Dictionary:
	var runtime_env := _build_runtime(levels)
	var runtime_state: Object = runtime_env.get("runtime_state", null)
	var mythic_runtime: Object = runtime_env.get("mythic_runtime", null)
	var owner := FakeOwner.new()
	var flow := FakeFlowOwner.new(case_id)
	var registry := FakeRegistry.new()
	registry.instances = {
		"tower_ascent_flow_owner": flow,
		"runtime_perk_state": runtime_state,
		"runtime_perk_catalog": RuntimePerkCatalog.new(),
		"runtime_perk_overlay_renderer": FakeCardRenderer.new(),
		"tower_ascent_unlock_store": FakeUnlockStore.new(),
		"smasher_skill_config": FakeSkillConfig.new(),
	}
	if include_mythic_runtime:
		registry.instances["mythic_item_runtime"] = mythic_runtime
	var roll_overrides := {
		"vision": 1.0,
		"supreme": 1.0,
		"refresh": 1.0,
		"chosik": 1.0,
	}
	if dowsing_roll_override != null:
		roll_overrides["dowsing"] = float(dowsing_roll_override)
	var loot_state := VictoryLootPhaseState.new()
	loot_state.set_reward_pick_roll_overrides_for_tests(roll_overrides)
	var started := loot_state.start(owner, registry, 7, 3, Callable())
	var reward_state_value: Variant = loot_state.get("_reward_pick_state")
	return {
		"started": started,
		"owner": owner,
		"registry": registry,
		"flow": flow,
		"runtime_state": runtime_state,
		"mythic_runtime": mythic_runtime,
		"loot_state": loot_state,
		"reward_state": reward_state_value if reward_state_value is Object else null,
	}


func _choices(env: Dictionary) -> Array[Dictionary]:
	var reward_state: Object = env.get("reward_state", null)
	if reward_state == null:
		return []
	var choices_value: Variant = reward_state.get("choices")
	var result: Array[Dictionary] = []
	if choices_value is Array:
		for choice_value: Variant in choices_value:
			if choice_value is Dictionary:
				result.append((choice_value as Dictionary).duplicate(true))
	return result


func _expect_close(actual_value: Variant, expected: float, message: String) -> void:
	var actual := float(actual_value)
	_expect(
		absf(actual - expected) <= 0.0001,
		"%s: got %.6f expected %.6f" % [message, actual, expected]
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

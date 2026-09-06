extends "res://tests/perk_slot_limit_smoke.gd"
# expect-zero-object-leaks

const MasteryRuntime := preload("res://scripts/items/elixir_of_mastery_runtime.gd")
const BootPrewarm := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")

class TrackingRuntime:
	extends RuntimePerkState
	var side_effect_calls := 0
	var paddle_trace: Array = []

	func _apply_level_side_effect(choice: Dictionary, owner: Object, registry: Object, logger: Object = null) -> void:
		side_effect_calls += 1
		super._apply_level_side_effect(choice, owner, registry, logger)
		if owner != null:
			paddle_trace.append([owner.player_pos.x, owner.player_pos.y, owner.player_paddle_width, owner.player_paddle_height])


class TrackingOwner:
	extends FakeOwner
	var pushed_fields: Dictionary = {}

	func _set(property: StringName, value: Variant) -> bool:
		pushed_fields[str(property)] = value
		return true

	func _get(property: StringName) -> Variant:
		return pushed_fields.get(str(property), null)


class TrackingSkillConfig:
	extends RefCounted
	var cooldown_multiplier := 1.0

	func set_runtime_cooldown_multiplier(value: float) -> void:
		cooldown_multiplier = value


class TrackingDash:
	extends RefCounted
	var tokens := 0

	func reset_full(value: int) -> void:
		tokens = value


func _run() -> void:
	var existed := OS.has_environment("STUTTER_F1_ITEM_PREWARM_REVERSE")
	var previous := OS.get_environment("STUTTER_F1_ITEM_PREWARM_REVERSE")
	LanguageSettings.set_test_locale_override("ko")
	_verify_boot_input_prewarm_preserves_state()
	var catalog := RuntimePerkCatalog.new()
	var count := 0
	for skill_id: String in catalog.get_all_perk_data():
		var data: Dictionary = catalog.get_perk_data(skill_id)
		if MasteryRuntime.get_mastery_target_level(skill_id, data) <= 1:
			continue
		var positive := _measure_apply({skill_id: 1}, false)
		var reverse := _measure_apply({skill_id: 1}, true)
		_expect(positive["accepted"] == reverse["accepted"], "mastery acceptance must match legacy: " + skill_id)
		_expect(positive["state"] == reverse["state"], "mastery levels, owner, cinematic and RNG must match legacy: " + skill_id)
		if positive["state"] != reverse["state"]:
			print("MASTERY_EXACT_DIAGNOSTIC id=%s positive_paddle=%s reverse_paddle=%s" % [skill_id, JSON.stringify(positive["paddle_trace"], "", false, true), JSON.stringify(reverse["paddle_trace"], "", false, true)])
		if bool(positive["accepted"]):
			count += 1
			_expect(int(positive["side_effect_calls"]) <= int(reverse["side_effect_calls"]), "rank apply must not add side effects: " + skill_id)
	var mixed := {"common_swiftness": 1, "star_detector": 1, "item_luck": 1}
	var geometry_cases := 0
	for old_rank in range(1, 5):
		for position: Vector2 in [Vector2(302.5, 700.0), Vector2(0.0, 700.0), Vector2(605.0, 700.0), Vector2(125.125, 600.25), Vector2(-10.0, 740.0)]:
			var levels := {"common_bulk_up": old_rank}
			var positive := _measure_apply(levels, false, position)
			var reverse := _measure_apply(levels, true, position)
			_expect(positive["state"] == reverse["state"], "Bulk Up must preserve exact intermediate geometry at rank %d position %s" % [old_rank, position])
			geometry_cases += 1
	_expect(_measure_apply(mixed, false)["state"] == _measure_apply(mixed, true)["state"], "owned filtering must preserve seeded candidate order")
	OS.set_environment("STUTTER_F1_ITEM_PREWARM_REVERSE", "0")
	_verify_elixir_respects_target_slot_delta()
	_expect(count >= 37, "production Mugong matrix must exercise the full eligible family")
	if existed:
		OS.set_environment("STUTTER_F1_ITEM_PREWARM_REVERSE", previous)
	else:
		OS.unset_environment("STUTTER_F1_ITEM_PREWARM_REVERSE")
	LanguageSettings.set_test_locale_override("")
	if _failures.is_empty():
		print("stutter_f_mastery_apply_smoke: ok eligible_cases=%d geometry_cases=%d exact_state_comparison=true" % [count, geometry_cases])
	else:
		for failure in _failures:
			push_error(failure)
	quit(0 if _failures.is_empty() else 1)


func _verify_boot_input_prewarm_preserves_state() -> void:
	OS.set_environment("STUTTER_F1_ITEM_PREWARM_REVERSE", "0")
	var runtime := TrackingRuntime.new()
	runtime.runtime_skill_levels = {"common_bulk_up": 1, "common_swiftness": 2}
	var owner := TrackingOwner.new()
	var registry := FakeRegistry.new({"runtime_perk_state": runtime})
	var before := _prewarm_state(runtime, owner)
	seed(90607)
	var expected_next := randf()
	seed(90607)
	var boot := BootPrewarm.new()
	var getter := func(key: String) -> Object: return registry.get_instance(key)
	_expect(boot._prewarm_mystic_dice_active_item_input_step(getter), "production boot input prewarm must finish")
	_expect(before == _prewarm_state(runtime, owner), "boot input prewarm must preserve authoritative perk and owner state exactly")
	_expect(randf() == expected_next, "boot input prewarm must preserve authoritative RNG exactly")
	_expect(runtime._mystic_dice_modal_input != null, "production prewarm must construct the input owner")
	print("MASTERY_PREWARM_AUDIT owner_and_perk_unchanged=%s input_constructed=%s" % [before == _prewarm_state(runtime, owner), runtime._mystic_dice_modal_input != null])
	owner.free()


func _prewarm_state(runtime: Object, owner: Object) -> Dictionary:
	return {"levels": runtime.runtime_skill_levels.duplicate(true), "pending": runtime.pending_skill_choices,
		"choices": runtime.current_choices.duplicate(true), "starpoints": runtime.starpoint_for_skills,
		"choice_active": runtime.choice_active, "particles": runtime.particles.duplicate(true),
		"owner_fields": owner.pushed_fields.duplicate(true), "owner_levels": owner.runtime_perk_effective_levels.duplicate(true),
		"paddle": [owner.player_pos, owner.player_paddle_width, owner.player_paddle_height],
		"accessory": owner.runtime_accessory_slot_bonus}


func _measure_apply(levels: Dictionary, reverse: bool, position := Vector2(302.5, 700.0)) -> Dictionary:
	OS.set_environment("STUTTER_F1_ITEM_PREWARM_REVERSE", "1" if reverse else "0")
	var runtime := TrackingRuntime.new()
	runtime.runtime_skill_levels = levels.duplicate(true)
	var registry := FakeRegistry.new({"runtime_perk_state": runtime, "runtime_perk_catalog": RuntimePerkCatalog.new()})
	var owner := TrackingOwner.new()
	owner.player_pos = position
	var skill_config := TrackingSkillConfig.new()
	var dash := TrackingDash.new()
	registry.instances["smasher_dash_state"] = dash
	for character: String in ["smasher", "viper", "commando", "blacksmith", "optimus"]:
		registry.instances[character + "_skill_config"] = skill_config
	var controller := ActiveItemEffectController.new()
	seed(90606)
	if not reverse:
		var boot := BootPrewarm.new()
		var getter := func(key: String) -> Object: return registry.get_instance(key)
		_expect(boot._prewarm_mystic_dice_active_item_input_step(getter), "candidate boot prewarm must complete before mastery")
	var accepted := controller.activate_elixir_of_mastery(owner, registry)
	var cinematic: Object = controller.get_elixir_of_mastery_runtime()
	var result := {
		"accepted": accepted,
		"side_effect_calls": runtime.side_effect_calls,
		"paddle_trace": runtime.paddle_trace,
		"state": {"levels": runtime.runtime_skill_levels.duplicate(true), "pending": runtime.pending_skill_choices,
			"owner_effective_levels": owner.runtime_perk_effective_levels.duplicate(true),
			"owner_fields": owner.pushed_fields.duplicate(true),
			"owner_paddle": [owner.player_pos, owner.player_paddle_width, owner.player_paddle_height],
			"accessory_slots": owner.runtime_accessory_slot_bonus, "cooldown": skill_config.cooldown_multiplier,
			"dash_tokens": dash.tokens,
			"starpoints": runtime.starpoint_for_skills, "selected": cinematic.selected_perk_id,
			"old_level": cinematic.old_level, "target_level": cinematic.target_level,
			"particles": cinematic.particles.duplicate(true), "runes": cinematic.rune_circles.duplicate(true), "rng_next": randf()},
	}
	owner.free()
	return result

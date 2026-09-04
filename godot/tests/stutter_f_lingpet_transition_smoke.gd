extends "res://tests/battle_boot_resource_prewarm_smoke.gd"


class VisualProfile:
	extends RefCounted
	var calls := 0
	var ready := false

	func prewarm_visual_key_threaded_step(_key: String, _max_msec: int, _max_polls: int) -> bool:
		calls += 1
		return ready


class CompanionRuntime:
	extends "res://scripts/lingpet/lingpet_egg_runtime.gd"
	var apply_calls := 0

	func prewarm_assets_step() -> bool:
		return true

	func _apply_current_loadout(_owner: Object, _ensure: bool, _randomize_missing: bool = false, _registry_arg: Object = null) -> void:
		apply_calls += 1
		_loadout_state.mark_runtime_cache_applied("fixture-warmed")


func _run() -> void:
	_seed_lingpet_skillcard_texture_cache()
	# Call the production stage step with a controlled two-poll companion owner.
	_verify_lingpet_transition_prewarm_reverse_leg()
	_verify_cached_stage_revalidates_companion()
	_verify_real_companion_prewarm_boundary()
	_cleanup()
	await process_frame
	if _failures.is_empty():
		print("stutter_f_lingpet_transition_smoke: ok (enabled waits; reverse skips)")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_cached_stage_revalidates_companion() -> void:
	_registry = FakeRegistry.new()
	var controller := BattleBootResourcePrewarmController.new()
	var owner := FakeOwner.new()
	controller.prewarm_stage_runtime_resources(owner, Callable(self, "_get_module"))
	_registry.lingpet_runtime.current_companion_step_calls = 0
	_expect(
		not controller.prewarm_stage_runtime_resources_step(owner, Callable(self, "_get_module"), false),
		"cached same-stage entry must wait for the newly selected companion"
	)
	_expect(
		controller.prewarm_stage_runtime_resources_step(owner, Callable(self, "_get_module"), false),
		"cached same-stage entry must resume after companion readiness"
	)
	_expect(_registry.lingpet_runtime.current_companion_step_calls == 2, "cached stage must poll the companion owner twice")


func _verify_real_companion_prewarm_boundary() -> void:
	var runtime := CompanionRuntime.new()
	var profile := VisualProfile.new()
	runtime.set("_state", runtime.STATE_COMPANION)
	runtime.set("_pet_id", "maribo")
	runtime.set("_current_profile", profile)
	var owner := FakeOwner.new()
	var controller := BattleBootResourcePrewarmController.new()
	var getter := func(key: String) -> Object:
		return runtime if key == "lingpet_egg_runtime" else null
	_expect(
		not bool(controller.call("_run_stage_runtime_prewarm_step", owner, getter, 4, 10, null)),
		"production loading must wait on the real companion visual prewarm owner"
	)
	_expect(runtime.apply_calls == 0, "pending visuals must yield before loadout work")
	profile.ready = true
	_expect(not runtime.prewarm_current_companion_runtime_step(null), "missing owner must not falsely complete a cold loadout")
	_expect(
		bool(controller.call("_run_stage_runtime_prewarm_step", owner, getter, 4, 10, null)),
		"production loading must finish visuals and apply the current loadout"
	)
	_expect(runtime.apply_calls == 1, "loadout prewarm must run exactly once before battle")
	var visual_calls := profile.calls
	for _index in range(5):
		_expect(runtime.prewarm_current_companion_runtime_step(owner), "warm companion must remain ready")
	_expect(profile.calls == visual_calls and runtime.apply_calls == 1, "warm entry must not repeat texture polls or loadout construction")
	var loadout: Object = runtime.get("_loadout_state")
	loadout.invalidate_runtime_cache()
	_expect(runtime.prewarm_current_companion_runtime_step(owner), "invalidated loadout must rebuild during loading")
	_expect(runtime.apply_calls == 2, "loadout invalidation must be observed by the loading owner")

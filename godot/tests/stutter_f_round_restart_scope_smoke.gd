extends SceneTree

const MatchDriver := preload("res://scripts/core/battle_scene_match_flow_driver.gd")
const MatchController := preload("res://scripts/core/match_flow_controller.gd")
const RoundController := preload("res://scripts/core/match_round_restart_controller.gd")
const ScoreState := preload("res://scripts/core/match_score_state.gd")
const UpdateContext := preload("res://scripts/core/battle_update_context.gd")
const PrewarmPlan := preload("res://scripts/core/battle_scene_update_prewarm_plan.gd")
const PrewarmKeys := preload("res://scripts/core/battle_scene_update_prewarm_key_sets.gd")
const GameplayRegistry := preload("res://scripts/resources/gameplay_module_registry.gd")

var _failures: Array[String] = []


class Owner:
	extends RefCounted
	var current_stage := 4
	var selected_character_type := "smasher"


class Lifecycle:
	extends RefCounted
	var events: Array[String] = []
	func reset_vision_input_state() -> void:
		events.append("vision")
	func reset_ball() -> void:
		events.append("ball")
	func reset_round_wait() -> void:
		events.append("wait")
	func start_round_restart_notice() -> void:
		events.append("notice")
	func stop_dash_delay() -> void:
		events.append("audio")


class StageRouter:
	extends RefCounted
	func get_instance(registry: Object, stage: int, role: String) -> Object:
		if role == "stage_background":
			return registry.get_instance("stage%d_pillar_background" % stage)
		return null


class Registry:
	extends RefCounted
	var instances: Dictionary = {}
	var cold: Array[String] = []
	var requested: Array[String] = []
	func get_cached_instance(key: String) -> Object:
		return instances.get(key, null)
	func get_instance(key: String) -> Object:
		requested.append(key)
		if not instances.has(key):
			cold.append(key)
			instances[key] = RefCounted.new()
		return instances[key]


class PerfRecorder:
	extends RefCounted
	var labels: Array[String] = []
	func begin_sample() -> int:
		return Time.get_ticks_usec()
	func finish_sample(label: String, _started: int) -> void:
		labels.append(label)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_lookup_probe()
	_check_real_cold_owner_rng()
	_check_real_prewarm_rng()
	for character in ["smasher", "viper", "commando", "optimus", "blacksmith"]:
		for reason in ["rematch", "manual"]:
			_check_restart(character, reason, true)
			_check_restart(character, reason, false)
	if _failures.is_empty():
		print("stutter_f_round_restart_scope_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _check_restart(character: String, reason: String, valid_callback: bool) -> void:
	var owner := Owner.new()
	owner.selected_character_type = character
	var registry := Registry.new()
	var lifecycle := Lifecycle.new()
	var plan: Object = PrewarmPlan.new()
	# Seed the production loading plan, not an exhaustive all-character catalog.
	var keys: Array = plan.get_match_flow_context_keys(owner)
	for key in ["match_flow_controller", "round_flow_state", "game_audio",
		"match_round_restart_controller", "battle_scene_actor_update_driver"]:
		_expect(keys.has(key), character + " loading plan omitted restart owner " + key)
	keys.append_array(PrewarmKeys.UPDATE_MODULE_KEYS)
	keys.append_array(PrewarmKeys.EFFECTS_CORE_PREWARM_KEYS)
	for key in keys:
		registry.instances[str(key)] = RefCounted.new()
	registry.instances["battle_update_context"] = UpdateContext.new()
	var score := ScoreState.new()
	score.force_score(3, 2)
	registry.instances["match_score_state"] = score
	registry.instances["match_flow_controller"] = MatchController.new()
	registry.instances["match_round_restart_controller"] = RoundController.new()
	registry.instances["round_flow_state"] = lifecycle
	registry.instances["game_audio"] = lifecycle
	registry.instances["battle_scene_actor_update_driver"] = lifecycle
	registry.instances["stage_runtime_router"] = StageRouter.new()
	registry.instances["battle_perf_logger"] = null
	var driver: Object = MatchDriver.new()
	var callback := Callable(lifecycle, "reset_ball") if valid_callback else Callable()
	var expected := ["vision", "ball" if valid_callback else "wait"]
	if reason == "rematch":
		expected.append("notice")
	expected.append("audio")
	seed(5072026)
	var expected_rng := randi()
	seed(5072026)
	driver.handle_round_restart(registry, reason, callback)
	var next_rng := randi()
	var context := "%s/%s/callback=%s" % [character, reason, valid_callback]
	print("[F5RestartScope] ", JSON.stringify({
		"case": context, "cold": registry.cold, "events": lifecycle.events,
		"rng_equal": next_rng == expected_rng,
	}))
	_expect(registry.cold.is_empty(), context + " created cold dependencies: " + str(registry.cold))
	_expect(lifecycle.events == expected, context + " changed restart presentation/cleanup order")
	_expect(next_rng == expected_rng, context + " consumed global gameplay RNG")
	_expect(score.player_score == 3 and score.boss_score == 2 and not score.deuce_mode,
		context + " mutated production score state")
	registry.instances.clear()


func _check_lookup_probe() -> void:
	var registry := Registry.new()
	var logger := PerfRecorder.new()
	var probe := MatchDriver.RestartLookupRegistry.new(registry, logger)
	_expect(probe.get_cached_instance("foreign_stage") == null and registry.cold.is_empty(),
		"lookup diagnostic must preserve a cold cache peek without creating a stage")
	var first: Object = probe.get_instance("selected_owner")
	_expect(is_same(first, probe.get_cached_instance("selected_owner")), "peek must retain owner identity")
	_expect(is_same(first, probe.get_instance("selected_owner")), "cached lookup must retain owner identity")
	_expect(registry.cold == ["selected_owner"], "diagnostic should create only the requested owner once")
	_expect(logger.labels == [
		"physics.round_restart.lookup.cold.selected_owner",
		"physics.round_restart.lookup.cached.selected_owner",
	], "diagnostic must distinguish first creation from a cached lookup")


func _check_real_cold_owner_rng() -> void:
	# These owners were observed cold in both real S4 reverse legs. Their
	# construction must be independent of the authoritative gameplay stream.
	seed(5_072_026)
	var expected: Array[int] = []
	for _index in range(8):
		expected.append(randi())
	for key in [
		"blacksmith_skill_config", "blacksmith_skill_state",
		"blacksmith_thor_shield_state", "commando_emergency_supply_state",
		"commando_firearm_runtime", "commando_skill_state",
		"commando_supply_drop_state", "optimus_energy_state",
		"optimus_skill_config", "stage1_pillar_background",
		"viper_skill_runtime", "viper_skill_state",
	]:
		var registry: Object = GameplayRegistry.new()
		_expect(registry.get_cached_instance(key) == null, "RNG owner fixture must start cold: " + key)
		seed(5_072_026)
		var instance: Object = registry.get_instance(key)
		var actual: Array[int] = []
		for _index in range(8):
			actual.append(randi())
		_expect(instance != null, "RNG owner fixture must create production owner: " + key)
		_expect(actual == expected, "cold production owner consumed global gameplay RNG: " + key)
		print("[F5RestartColdOwnerRng] ", JSON.stringify({
			"owner": key, "global_rng_equal": actual == expected,
			"expected": expected, "actual": actual,
		}))
		registry.clear_all()


func _check_real_prewarm_rng() -> void:
	var registry: Object = GameplayRegistry.new()
	var score: Object = registry.get_instance("match_score_state")
	score.force_score(3, 2)
	seed(5_072_026)
	var expected: Array[int] = []
	for _index in range(8):
		expected.append(randi())
	seed(5_072_026)
	for key in PrewarmKeys.ROUND_RESTART_PREWARM_KEYS:
		_expect(registry.get_cached_instance(key) == null, "real prewarm fixture must start cold: " + key)
		var instance: Object = registry.get_instance(key)
		_expect(instance != null and is_same(instance, registry.get_cached_instance(key)),
			"real prewarm must create the registry-owned collaborator: " + key)
	var actual: Array[int] = []
	for _index in range(8):
		actual.append(randi())
	_expect(actual == expected, "real restart-owner construction consumed global gameplay RNG")
	_expect(is_same(score, registry.get_cached_instance("match_score_state"))
		and score.player_score == 3 and score.boss_score == 2,
		"real restart-owner construction mutated/replaced existing score state")
	print("[F5RestartPrewarm] ", JSON.stringify({
		"owners": PrewarmKeys.ROUND_RESTART_PREWARM_KEYS,
		"global_rng_equal": actual == expected,
		"score": [score.player_score, score.boss_score],
	}))
	registry.clear_all()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

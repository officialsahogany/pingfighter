extends SceneTree

const BattleBootResourcePrewarmController := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
const BattleBootWarmupController := preload("res://scripts/core/battle_boot_warmup_controller.gd")
const BattleBootWarmupPlan := preload("res://scripts/core/battle_boot_warmup_plan.gd")
const BattleSceneUpdatePrewarmPlan := preload("res://scripts/core/battle_scene_update_prewarm_plan.gd")
const BattleUpdatePlayerControlDepsBuilder := preload("res://scripts/core/battle_update_player_control_deps_builder.gd")
const GameplayModuleRegistry := preload("res://scripts/resources/gameplay_module_registry.gd")
const RuntimePerkIconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")

const GENEROUS_BUDGET_USEC := 1_000_000
const STEP_11_WALL_LIMIT_USEC := 50_000
# The stage-clear result closure (444 scripts) compiles cold on one loader thread
# here, unlike production where steps 0-10 have already cached most of it: 4s in a
# clean tree, 10-17s in the main tree, past 30s beside a busy editor. The wait only
# proves the request completes, so keep the budget generous instead of flaky.
const THREADED_SCRIPT_TIMEOUT_MSEC := 180_000

var _failures: Array[String] = []


class FakeOwner:
	extends RefCounted

	var current_stage := 1
	var selected_character_type := "smasher"
	var stage1_boss_variant := "dalji"


class FakeWarmupRegistry:
	extends RefCounted

	var warmup_plan := BattleBootWarmupPlan.new()
	var resource_prewarm := BattleBootResourcePrewarmController.new()
	var expose_resource_prewarm := false
	var global_script_request_in_flight := true
	var ready_by_key: Dictionary = {}
	var requested_keys: Array[String] = []
	var ready_check_counts: Dictionary = {}
	var get_instance_keys: Array[String] = []

	func get_instance(key: String) -> Object:
		get_instance_keys.append(key)
		if key == "battle_boot_warmup_plan":
			return warmup_plan
		if key == "battle_boot_resource_prewarm_controller" and expose_resource_prewarm:
			return resource_prewarm
		return null

	func get_cached_instance(key: String) -> Object:
		if key == "battle_boot_warmup_plan":
			return warmup_plan
		if key == "battle_boot_resource_prewarm_controller" and expose_resource_prewarm:
			return resource_prewarm
		return null

	func request_threaded_script(key: String, _use_sub_threads: bool = true) -> bool:
		requested_keys.append(key)
		return is_threaded_script_ready(key)

	func is_threaded_script_ready(key: String) -> bool:
		ready_check_counts[key] = int(ready_check_counts.get(key, 0)) + 1
		return bool(ready_by_key.get(key, true))

	func has_threaded_script_request_in_flight() -> bool:
		return global_script_request_in_flight

	func count_get_instance(key: String) -> int:
		var count := 0
		for requested_key in get_instance_keys:
			if requested_key == key:
				count += 1
		return count


class RecordingDepsRegistry:
	extends RefCounted

	var requested_keys: Array[String] = []

	func get_instance(key: String) -> Object:
		requested_keys.append(key)
		return null

	func get_cached_instance(_key: String) -> Object:
		return null


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await _verify_real_registry_step_11_first_call_is_non_blocking()
	_verify_unrelated_global_script_request_does_not_throttle_batching()
	_verify_required_script_wait_polls_exactly_once()
	_verify_perf_labels_never_create_modules()
	_verify_stage_clear_result_script_is_requested_ahead_and_gated()
	_verify_player_control_prewarm_keys_match_builder_requests()
	_verify_runtime_perk_icon_prewarm_uses_time_budget_and_cold_label()
	if _failures.is_empty():
		print("stutter_b_boot_warmup_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_real_registry_step_11_first_call_is_non_blocking() -> void:
	# Production reaches step 11 seconds after scene startup. Let this dedicated
	# process finish its own script-parse frame before timing the same cold
	# registry request, so process bootstrap noise is not charged to the call.
	for _frame in range(3):
		await process_frame
	var registry := GameplayModuleRegistry.new()
	# run_boot_warmup_step resolves battle_perf_logger before any step work, and
	# production reaches step 11 with that module cached since step 0. Create it
	# ahead of the timer so the seal does not charge the logger's cold script load
	# (50-75ms in the main tree with the BattlePerf flag files present) to step 11.
	registry.get_instance("battle_perf_logger")
	var warmup := BattleBootWarmupController.new()
	warmup.boot_warmup_step = 11
	var started_usec := Time.get_ticks_usec()
	warmup.run_boot_warmup_step(
		FakeOwner.new(),
		Callable(registry, "get_instance"),
		Callable(),
		Callable()
	)
	var elapsed_usec := Time.get_ticks_usec() - started_usec
	_expect(
		elapsed_usec <= STEP_11_WALL_LIMIT_USEC,
		"real-registry step 11 first call must stay non-blocking (limit=%dus actual=%dus)"
		% [STEP_11_WALL_LIMIT_USEC, elapsed_usec]
	)

	var deadline_msec := Time.get_ticks_msec() + THREADED_SCRIPT_TIMEOUT_MSEC
	while (
		not registry.is_threaded_script_ready(BattleBootWarmupController.STAGE_CLEAR_RESULT_MODULE_KEY)
		and Time.get_ticks_msec() < deadline_msec
	):
		await process_frame
	_expect(
		registry.is_threaded_script_ready(BattleBootWarmupController.STAGE_CLEAR_RESULT_MODULE_KEY),
		"real-registry stage-clear result script request must finish before the smoke timeout"
	)
	registry.clear_all()


func _verify_unrelated_global_script_request_does_not_throttle_batching() -> void:
	var registry := FakeWarmupRegistry.new()
	var warmup := BattleBootWarmupController.new()
	warmup.boot_warmup_step = 11
	warmup.run_boot_warmup_steps_budgeted(
		FakeOwner.new(),
		Callable(registry, "get_instance"),
		Callable(),
		Callable(),
		GENEROUS_BUDGET_USEC
	)
	_expect(
		warmup.boot_warmup_step > 11,
		"an unrelated global threaded-script request must not reduce boot batching to one step per frame"
	)
	_expect(
		registry.requested_keys.has(BattleBootWarmupController.STAGE_CLEAR_RESULT_MODULE_KEY),
		"step 11 must request the stage-clear result script ahead of its step 18 consumer"
	)


func _verify_required_script_wait_polls_exactly_once() -> void:
	var registry := FakeWarmupRegistry.new()
	var first_key := str(registry.warmup_plan.get_module_group("battle_startup")[0])
	registry.ready_by_key[first_key] = false
	var warmup := BattleBootWarmupController.new()
	warmup.boot_warmup_step = 11
	warmup.run_boot_warmup_steps_budgeted(
		FakeOwner.new(),
		Callable(registry, "get_instance"),
		Callable(),
		Callable(),
		GENEROUS_BUDGET_USEC
	)
	_expect(warmup.boot_warmup_step == 11, "the module group must stay on a script that its current step requires")
	_expect(
		int(registry.ready_check_counts.get(first_key, 0)) == 2,
		"a required script must be checked once by request and once by the consumer, without same-frame spin polling"
	)


func _verify_perf_labels_never_create_modules() -> void:
	var registry := FakeWarmupRegistry.new()
	var warmup := BattleBootWarmupController.new()
	var getter := Callable(registry, "get_instance")
	for step in range(BattleBootWarmupController.BOOT_WARMUP_TOTAL_STEPS):
		warmup.boot_warmup_step = step
		warmup.get_current_sample_detail_label(FakeOwner.new(), getter)
	_expect(
		registry.get_instance_keys.is_empty(),
		"boot performance-label construction must use cached peeks and call registry.get_instance zero times"
	)


func _verify_stage_clear_result_script_is_requested_ahead_and_gated() -> void:
	var registry := FakeWarmupRegistry.new()
	registry.expose_resource_prewarm = true
	registry.ready_by_key[BattleBootWarmupController.STAGE_CLEAR_RESULT_MODULE_KEY] = false
	var warmup := BattleBootWarmupController.new()
	warmup.boot_warmup_step = 18
	warmup.run_boot_warmup_step(FakeOwner.new(), Callable(registry, "get_instance"), Callable(), Callable())
	_expect(warmup.boot_warmup_step == 18, "step 18 must wait until the stage-clear result script is ready")
	_expect(
		registry.count_get_instance(BattleBootWarmupController.STAGE_CLEAR_RESULT_MODULE_KEY) == 0,
		"step 18 must not instantiate the stage-clear result module while its script is loading"
	)
	registry.ready_by_key[BattleBootWarmupController.STAGE_CLEAR_RESULT_MODULE_KEY] = true
	warmup.run_boot_warmup_step(FakeOwner.new(), Callable(registry, "get_instance"), Callable(), Callable())
	_expect(
		registry.count_get_instance(BattleBootWarmupController.STAGE_CLEAR_RESULT_MODULE_KEY) == 1,
		"step 18 should resolve the stage-clear result module only after its threaded script is ready"
	)


func _verify_player_control_prewarm_keys_match_builder_requests() -> void:
	var plan := BattleSceneUpdatePrewarmPlan.new()
	var builder := BattleUpdatePlayerControlDepsBuilder.new()
	for character_type in ["smasher", "viper", "optimus", "soldier", "blacksmith"]:
		var registry := RecordingDepsRegistry.new()
		builder.build_deps(registry, character_type)
		var expected := _sorted_unique_strings(plan.get_player_control_context_keys(character_type))
		var actual := _sorted_unique_strings(registry.requested_keys)
		_expect(
			actual == expected,
			"player-control prewarm keys must exactly match builder get_instance keys for %s; expected=%s actual=%s" % [character_type, expected, actual]
		)


func _verify_runtime_perk_icon_prewarm_uses_time_budget_and_cold_label() -> void:
	var cold_renderer := RuntimePerkIconRenderer.new()
	_expect(
		cold_renderer.get_prewarm_assets_debug_label() == "build_jobs",
		"runtime perk icon prewarm must expose job-list construction as its own cold label"
	)
	_expect(
		not cold_renderer.prewarm_assets_step(0),
		"the first runtime perk icon prewarm call should build the job list without hiding the first cold job"
	)
	_expect(
		cold_renderer.get_prewarm_assets_debug_label().begins_with("first_job."),
		"runtime perk icon prewarm must expose the first cold job as a separate label"
	)

	var budgeted_renderer := RuntimePerkIconRenderer.new()
	var cheap_jobs: Array = []
	for _index in range(8):
		cheap_jobs.append({"type": "source", "id": ""})
	budgeted_renderer.set("_prewarm_asset_jobs", cheap_jobs)
	_expect(
		budgeted_renderer.prewarm_assets_step(RuntimePerkIconRenderer.PREWARM_ASSET_TIME_BUDGET_USEC),
		"time-budgeted runtime perk icon prewarm should process multiple cheap jobs instead of one fixed job per frame"
	)


func _sorted_unique_strings(values: Array) -> Array[String]:
	var unique: Array[String] = []
	for value in values:
		var key := str(value)
		if not unique.has(key):
			unique.append(key)
	unique.sort()
	return unique


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

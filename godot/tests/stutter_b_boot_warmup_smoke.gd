extends SceneTree

# expect-zero-object-leaks

const BattleBootResourcePrewarmController := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
const BattleBootWarmupController := preload("res://scripts/core/battle_boot_warmup_controller.gd")
const BattleBootWarmupPlan := preload("res://scripts/core/battle_boot_warmup_plan.gd")
const BattleEntryScriptPrewarm := preload("res://scripts/core/battle_entry_script_prewarm.gd")
const BattleSceneUpdatePrewarmPlan := preload("res://scripts/core/battle_scene_update_prewarm_plan.gd")
const BattleUpdatePlayerControlDepsBuilder := preload("res://scripts/core/battle_update_player_control_deps_builder.gd")
const GameplayModuleRegistry := preload("res://scripts/resources/gameplay_module_registry.gd")
const RuntimePerkIconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const StageBallSpawnIntro := preload("res://scripts/core/stage_ball_spawn_intro.gd")
const BattleUpdateContext := preload("res://scripts/core/battle_update_context.gd")
const MythicAcquisitionCinematicRuntime := preload("res://scripts/items/mythic_item_acquisition_cinematic_runtime.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const ScriptInstanceCache := preload("res://scripts/resources/script_instance_cache.gd")
const Stage1HanMiryangProloguePresentation := preload("res://scripts/stages/stage1/stage1_han_miryang_prologue_presentation.gd")

const GENEROUS_BUDGET_USEC := 1_000_000
const STEP_11_WALL_LIMIT_USEC := 50_000
# The stage-clear result closure (444 scripts) compiles cold on one loader thread
# here, unlike production where steps 0-10 have already cached most of it: 4s in a
# clean tree, 10-17s in the main tree, past 30s beside a busy editor. The wait only
# proves the request completes, so keep the budget generous instead of flaky.
const THREADED_SCRIPT_TIMEOUT_MSEC := 180_000
# Control-tower real-registry baseline from the 2026-09-02 alternating headless
# leg: 1,537 frames. The acceptance cap is ceil(baseline * 1.05).
const REAL_REGISTRY_BASELINE_BOOT_FRAMES := 1537
const REAL_REGISTRY_BOOT_FRAME_LIMIT := 1614
const THREADED_INSTANCE_FIXTURE_PATH := "res://tests/fixtures/stutter_b_threaded_instance_fixture.gd"
const HARVEST_TEXTURE_PATH := "res://assets/sprites/effects/mythic_acquisition/mythic_backplate.png"
const HARVEST_AUDIO_PATH := "res://assets/sounds/ui_move.wav"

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
	var use_sub_threads_by_key: Dictionary = {}
	var instances_by_key: Dictionary = {}

	func get_instance(key: String) -> Object:
		get_instance_keys.append(key)
		if instances_by_key.has(key):
			return instances_by_key[key]
		if key == "battle_boot_warmup_plan":
			return warmup_plan
		if key == "battle_boot_resource_prewarm_controller" and expose_resource_prewarm:
			return resource_prewarm
		return null

	func get_cached_instance(key: String) -> Object:
		if instances_by_key.has(key):
			return instances_by_key[key]
		if key == "battle_boot_warmup_plan":
			return warmup_plan
		if key == "battle_boot_resource_prewarm_controller" and expose_resource_prewarm:
			return resource_prewarm
		return null

	func request_threaded_script(key: String, use_sub_threads: bool = true) -> bool:
		requested_keys.append(key)
		use_sub_threads_by_key[key] = use_sub_threads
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


class FakeTowerFlowOwner:
	extends RefCounted

	func prewarm_muhon_collection(_owner: Object) -> Dictionary:
		return {"accepted": true}


class InputEntryRegistry extends FakeWarmupRegistry:
	var production := GameplayModuleRegistry.new()
	var authoritative_rng_unchanged := true

	func get_instance(key: String) -> Object:
		if key not in BattleBootWarmupPlan.INPUT_ENTRY_MODULE_KEYS:
			return super.get_instance(key)
		seed(71623)
		var expected_next := randi()
		seed(71623)
		var value: Object = production.get_instance(key)
		authoritative_rng_unchanged = authoritative_rng_unchanged and randi() == expected_next
		return value

	func request_threaded_script(key: String, use_sub_threads: bool = true) -> bool:
		if key in BattleBootWarmupPlan.INPUT_ENTRY_MODULE_KEYS:
			return bool(production.request_threaded_script(key, use_sub_threads))
		return super.request_threaded_script(key, use_sub_threads)

	func is_threaded_script_ready(key: String) -> bool:
		if key in BattleBootWarmupPlan.INPUT_ENTRY_MODULE_KEYS:
			return bool(production.is_threaded_script_ready(key))
		return super.is_threaded_script_ready(key)


class FakeTowerStartCard:
	extends RefCounted

	func prewarm_before_begin(_owner: Object, _registry: Object) -> bool:
		return true


class RecordingDepsRegistry:
	extends RefCounted

	var requested_keys: Array[String] = []

	func get_instance(key: String) -> Object:
		requested_keys.append(key)
		return null

	func get_cached_instance(_key: String) -> Object:
		return null


class FakeMythicRuntime:
	extends RefCounted

	var acquisition_cinematic: Object = null


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await _verify_real_registry_step_11_first_call_is_non_blocking()
	await _verify_real_input_entry_prewarm()
	await _verify_rev4_threaded_instance_stages()
	await _verify_rev4_loaded_resource_harvest_stages()
	await _verify_rev4_mythic_host_stages()
	_verify_result_compile_overlaps_steps_9_to_10()
	_verify_large_script_requests_start_together()
	_verify_battle_resources_script_waits_before_consumer()
	_verify_unrelated_global_script_request_does_not_throttle_batching()
	_verify_required_script_wait_polls_exactly_once()
	_verify_perf_labels_never_create_modules()
	_verify_stage_clear_result_script_is_requested_ahead_and_gated()
	_verify_player_control_prewarm_keys_match_builder_requests()
	_verify_runtime_perk_icon_prewarm_uses_time_budget_and_cold_label()
	_verify_rev3_budget_slice_contracts()
	_verify_rev3_budget_batch_call_counts()
	_verify_rev4_effects_finalize_stages()
	_verify_rev4_effects_registry_adapter_is_stable()
	_verify_rev4_han_prologue_stages()
	_verify_rev4_source_contracts()
	_verify_zero_budget_runs_one_step_without_forced_yields()
	_verify_real_registry_frame_limit_constant()
	if _failures.is_empty():
		print("stutter_b_boot_warmup_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_real_input_entry_prewarm() -> void:
	var early_paths: Array[String] = []
	for request in BattleEntryScriptPrewarm.collect_script_requests("smasher", 1):
		early_paths.append(str(request["path"]))
	var input_enabled := OS.get_environment(BattleBootWarmupPlan.INPUT_ENTRY_REVERSE_FIXTURE_ENV) != "1"
	for key in ["battle_scene_input_controller", "battle_scene_overlay_input_controller", "battle_scene_intro_input_controller"]:
		_expect(early_paths.has("res://scripts/core/%s.gd" % key) == input_enabled, "input reverse must also control the real early script request: %s" % key)
	var registry := InputEntryRegistry.new()
	var owner := FakeOwner.new()
	var warmup := BattleBootWarmupController.new()
	var done := false
	var deadline := Time.get_ticks_msec() + THREADED_SCRIPT_TIMEOUT_MSEC
	while Time.get_ticks_msec() < deadline:
		done = warmup._prewarm_module_group_step(owner, Callable(registry, "get_instance"), "battle_startup")
		if done:
			break
		await process_frame
	_expect(done, "production startup group must complete input module prewarm")
	for key in BattleBootWarmupPlan.INPUT_ENTRY_MODULE_KEYS:
		_expect(registry.production.get_cached_instance(key) != null, "first-input module must exist behind the boot gate: %s" % key)
	_expect(registry.authoritative_rng_unchanged, "input module construction must preserve authoritative RNG exactly")
	_expect(owner.current_stage == 1 and owner.selected_character_type == "smasher", "input prewarm must preserve the owner selection")
	registry.production.clear_all()


func _verify_rev4_threaded_instance_stages() -> void:
	var cache := ScriptInstanceCache.new()
	cache.request_threaded_script(THREADED_INSTANCE_FIXTURE_PATH, "rev4 instance fixture")
	var script_guard := 0
	while not cache.is_threaded_script_ready(THREADED_INSTANCE_FIXTURE_PATH, "rev4 instance fixture") and script_guard < 600:
		script_guard += 1
		await process_frame
	_expect(script_guard < 600, "rev4 instance fixture script must reach its request/poll barrier")
	_expect(
		not cache.request_threaded_instance(THREADED_INSTANCE_FIXTURE_PATH, "rev4 instance fixture"),
		"the first threaded instance call must be a request-only stage"
	)
	_expect(
		cache.has_threaded_instance_in_flight(THREADED_INSTANCE_FIXTURE_PATH),
		"threaded instance request must expose an in-flight poll barrier"
	)
	_expect(
		not cache.is_threaded_instance_ready(THREADED_INSTANCE_FIXTURE_PATH, "rev4 instance fixture"),
		"the 80ms fixture must not be synchronously harvested by its request call"
	)
	var instance_guard := 0
	while not cache.is_threaded_instance_ready(THREADED_INSTANCE_FIXTURE_PATH, "rev4 instance fixture") and instance_guard < 600:
		instance_guard += 1
		await process_frame
	var instance: Object = cache.get_cached_instance(THREADED_INSTANCE_FIXTURE_PATH)
	_expect(instance_guard > 0 and instance_guard < 600, "threaded instance creation must cross at least one frame before harvest")
	_expect(instance != null and bool(instance.get("initialized")), "threaded instance harvest must cache the fully initialized object")
	cache.clear_all()


func _verify_rev4_loaded_resource_harvest_stages() -> void:
	ProjectResourceLoader.clear_caches()
	var texture_phases: Array[String] = []
	var texture_done := false
	var texture_guard := 0
	while not texture_done and texture_guard < 600:
		var texture_result := ProjectResourceLoader.prewarm_texture_threaded_step(
			HARVEST_TEXTURE_PATH,
			"",
			"",
			15_000,
			1200,
			false,
			true,
			false,
			true
		)
		texture_done = bool(texture_result.get("done", false))
		var texture_phase := str(texture_result.get("phase", ""))
		if texture_phase != "" and not texture_phases.has(texture_phase):
			texture_phases.append(texture_phase)
		texture_guard += 1
		if not texture_done:
			await process_frame
	_expect(texture_done, "threaded imported texture harvest must finish")
	_expect(texture_phases.has("harvest_request") and texture_phases.has("harvest_done"), "texture harvest must split LOADED request and cache commit across calls")

	var audio_phases: Array[String] = []
	var audio_result := ProjectResourceLoader.request_audio_stream_threaded_batch(HARVEST_AUDIO_PATH)
	var audio_done := bool(audio_result.get("done", false))
	var audio_guard := 0
	while not audio_done and audio_guard < 600:
		audio_result = ProjectResourceLoader.poll_audio_stream_threaded_batch(HARVEST_AUDIO_PATH)
		audio_done = bool(audio_result.get("done", false))
		var audio_phase := str(audio_result.get("phase", ""))
		if audio_phase != "" and not audio_phases.has(audio_phase):
			audio_phases.append(audio_phase)
		audio_guard += 1
		if not audio_done:
			await process_frame
	_expect(audio_done, "threaded WAV harvest must finish")
	_expect(audio_phases.has("harvest_request") and audio_phases.has("harvest_done"), "WAV harvest must split LOADED request and cache commit across calls")
	_expect(ProjectResourceLoader.get_wav_intake_issue(HARVEST_AUDIO_PATH) == "", "clean fixture WAV must pass the GRT-036 intake audit")
	var harvest_diagnostics := ProjectResourceLoader.get_threaded_resource_harvest_diagnostics_for_tests()
	_expect(
		int(harvest_diagnostics.get("worker_allocations", 0)) == 1,
		"texture and WAV terminal harvests must reuse one Thread allocation"
	)
	_expect(
		int(harvest_diagnostics.get("harvest_starts", 0)) >= 2
			and int(harvest_diagnostics.get("harvest_finishes", 0)) == int(harvest_diagnostics.get("harvest_starts", 0)),
		"every reusable worker start must be joined before the harvest stage completes"
	)
	ProjectResourceLoader.clear_caches()
	harvest_diagnostics = ProjectResourceLoader.get_threaded_resource_harvest_diagnostics_for_tests()
	_expect(
		not bool(harvest_diagnostics.get("worker_retained", true))
			and not bool(harvest_diagnostics.get("worker_alive", true))
			and str(harvest_diagnostics.get("active_path", "leaked")) == "",
		"cache teardown must join and release the reusable harvest worker without an active path"
	)


func _verify_rev4_mythic_host_stages() -> void:
	var owner := Node.new()
	root.add_child(owner)
	var runtime := FakeMythicRuntime.new()
	var cinematic := MythicAcquisitionCinematicRuntime.new()
	var labels: Array[String] = []
	var done := false
	var guard := 0
	while not done and guard < 600:
		done = cinematic.prewarm_step(runtime, owner, null, 8000)
		var label := cinematic.get_prewarm_debug_label()
		if not labels.has(label):
			labels.append(label)
		guard += 1
		if not done:
			await process_frame
	_expect(done, "mythic staged host must complete before the guard")
	for expected_label in ["host.create", "host.build_request", "host.build_poll", "host.attach", "done"]:
		_expect(labels.has(expected_label), "mythic host prewarm must traverse %s" % expected_label)
	_expect(runtime.acquisition_cinematic != null, "mythic staged host must attach the production v2-derived node")
	owner.free()


func _verify_rev4_effects_finalize_stages() -> void:
	var builder := BattleUpdateContext.new()
	var registry := RecordingDepsRegistry.new()
	var labels: Array[String] = []
	var results: Array[bool] = []
	for _call_index in range(5):
		results.append(builder.build_effects_deps_step(registry, 1, "smasher", "dalji"))
		labels.append(builder.get_effects_deps_prewarm_debug_label())
	_expect(results == [false, false, false, false, true], "effects_deps.finalize must require prepare/core/character/stage/commit calls")
	_expect(labels == ["prepare", "core", "character", "stage", "done"], "effects finalize labels must expose every split stage")


func _verify_rev4_effects_registry_adapter_is_stable() -> void:
	var warmup := BattleBootWarmupController.new()
	var registry := FakeWarmupRegistry.new()
	var module_getter := Callable(registry, "get_instance")
	var first: Object = warmup.call("_get_update_runtime_registry_adapter", module_getter)
	var second: Object = warmup.call("_get_update_runtime_registry_adapter", module_getter)
	_expect(first == second, "effects_deps.finalize must retain one registry adapter across its five frame-budgeted calls")


func _verify_rev4_han_prologue_stages() -> void:
	var owner := Node.new()
	root.add_child(owner)
	var presentation := Stage1HanMiryangProloguePresentation.new()
	var results: Array[bool] = []
	for _call_index in range(4):
		results.append(presentation.prewarm_runtime_nodes_step(owner, 0))
	_expect(results == [false, false, false, true], "Han Miryang host create/inactive/layout must yield under an exhausted budget")
	presentation.tear_down()
	owner.free()


func _verify_rev4_source_contracts() -> void:
	var resource_source := FileAccess.get_file_as_string("res://scripts/resources/project_resource_loader.gd")
	var cache_source := FileAccess.get_file_as_string("res://scripts/resources/script_instance_cache.gd")
	var mythic_source := FileAccess.get_file_as_string("res://scripts/items/mythic_item_acquisition_cinematic_runtime.gd")
	var effects_source := FileAccess.get_file_as_string("res://scripts/core/battle_update_effects_deps_builder.gd")
	_expect(resource_source.find("ResourceLoader.THREAD_LOAD_LOADED:") < resource_source.find("_start_threaded_texture_harvest(path)"), "texture harvest request must remain behind the LOADED status branch")
	_expect(resource_source.find("get_wav_intake_issue") >= 0 and resource_source.find("decoder_wait") >= 0, "WAV prewarm must label GRT-036 intake and forbid premature synchronous fallback")
	_expect(cache_source.find("func request_threaded_instance") >= 0 and cache_source.find("func is_threaded_instance_ready") >= 0, "tower owner creation must expose request and poll stages")
	_expect(mythic_source.find("host.build_request") >= 0 and mythic_source.find("host.build_poll") >= 0 and mythic_source.find("host.attach") >= 0, "mythic runtime must split v2-derived host creation without editing v2")
	_expect(effects_source.find("_prewarm_debug_label = \"core\"") >= 0 and effects_source.find("_prewarm_debug_label = \"commit\"") >= 0, "effects_deps.finalize must retain its five-stage state machine")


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
	warmup.call("_request_stage_clear_result_script", Callable(registry, "get_instance"))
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


func _verify_result_compile_overlaps_steps_9_to_10() -> void:
	var registry := FakeWarmupRegistry.new()
	registry.ready_by_key[BattleBootWarmupController.STAGE_CLEAR_RESULT_MODULE_KEY] = false
	var warmup := BattleBootWarmupController.new()
	warmup.boot_warmup_step = 8
	warmup.run_boot_warmup_steps_budgeted(
		FakeOwner.new(),
		Callable(registry, "get_instance"),
		Callable(),
		Callable(),
		GENEROUS_BUDGET_USEC
	)
	_expect(
		warmup.boot_warmup_step == 11,
		"result compilation started after audio must overlap steps 9-10 and stop only at the step 11 barrier"
	)
	_expect(
		registry.requested_keys.count(BattleBootWarmupController.STAGE_CLEAR_RESULT_MODULE_KEY) == 1,
		"the result script should be requested exactly once after audio warmup"
	)
	_expect(
		not bool(registry.use_sub_threads_by_key.get(BattleBootWarmupController.STAGE_CLEAR_RESULT_MODULE_KEY, true)),
		"the known result preload closure must preserve the non-sub-threaded loader request"
	)
	_expect(
		registry.count_get_instance(BattleBootWarmupController.STAGE_CLEAR_RESULT_MODULE_KEY) == 0,
		"steps 8-11 must not instantiate the result module while compilation is in flight"
	)


func _verify_large_script_requests_start_together() -> void:
	var registry := FakeWarmupRegistry.new()
	var warmup := BattleBootWarmupController.new()
	warmup.boot_warmup_step = 0
	warmup.run_boot_warmup_step(
		FakeOwner.new(),
		Callable(registry, "get_instance"),
		Callable(),
		Callable()
	)
	var expected_keys: Array[String] = []
	for key_value in BattleBootWarmupController.EARLY_THREADED_MODULE_KEYS:
		expected_keys.append(str(key_value))
	_expect(
		registry.requested_keys == expected_keys,
		"step 0 must submit all large residual module scripts together instead of serializing macro-step requests"
	)
	for key in expected_keys:
		_expect(
			bool(registry.use_sub_threads_by_key.get(key, false)),
			"early residual module %s should compile with its dependency closure on worker sub-threads" % key
		)


func _verify_battle_resources_script_waits_before_consumer() -> void:
	var registry := FakeWarmupRegistry.new()
	registry.expose_resource_prewarm = true
	registry.ready_by_key[BattleBootWarmupController.BATTLE_RESOURCES_MODULE_KEY] = false
	var warmup := BattleBootWarmupController.new()
	warmup.boot_module_script_requests_started[
		BattleBootWarmupController.BATTLE_RESOURCES_MODULE_KEY
	] = true
	warmup.boot_warmup_step = 2
	warmup.run_boot_warmup_step(
		FakeOwner.new(),
		Callable(registry, "get_instance"),
		Callable(),
		Callable()
	)
	_expect(
		warmup.boot_warmup_step == 2,
		"step 2 must remain at the script-ready barrier while battle_resources compiles"
	)
	_expect(
		registry.count_get_instance(BattleBootWarmupController.BATTLE_RESOURCES_MODULE_KEY) == 0,
		"step 2 must not enter the battle_resources consumer while its script is compiling"
	)
	registry.ready_by_key[BattleBootWarmupController.BATTLE_RESOURCES_MODULE_KEY] = true
	warmup.run_boot_warmup_step(
		FakeOwner.new(),
		Callable(registry, "get_instance"),
		Callable(),
		Callable()
	)
	_expect(
		registry.count_get_instance(BattleBootWarmupController.BATTLE_RESOURCES_MODULE_KEY) >= 1,
		"step 2 must harvest and enter the battle_resources consumer in the same budget batch once readiness turns GREEN"
	)


func _verify_unrelated_global_script_request_does_not_throttle_batching() -> void:
	var registry := FakeWarmupRegistry.new()
	var warmup := BattleBootWarmupController.new()
	warmup.call("_request_stage_clear_result_script", Callable(registry, "get_instance"))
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
		"the post-audio overlap must request the stage-clear result script ahead of its step 18 consumer"
	)


func _verify_required_script_wait_polls_exactly_once() -> void:
	var registry := FakeWarmupRegistry.new()
	var first_key := str(registry.warmup_plan.get_module_group("battle_startup")[0])
	registry.ready_by_key[first_key] = false
	var warmup := BattleBootWarmupController.new()
	warmup.call("_request_stage_clear_result_script", Callable(registry, "get_instance"))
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
	warmup.call("_request_stage_clear_result_script", Callable(registry, "get_instance"))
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
		warmup.boot_warmup_step == 19
		and registry.count_get_instance(BattleBootWarmupController.STAGE_CLEAR_RESULT_MODULE_KEY) == 0,
		"step 18 should hand result assets to intro without instantiating their consumer on loading"
	)


func _verify_player_control_prewarm_keys_match_builder_requests() -> void:
	var plan := BattleSceneUpdatePrewarmPlan.new()
	var builder := BattleUpdatePlayerControlDepsBuilder.new()
	for character_type in ["smasher", "viper", "optimus", "soldier", "blacksmith"]:
		var registry := RecordingDepsRegistry.new()
		builder.build_deps(registry, character_type)
		var expected := _sorted_unique_strings(plan.get_player_control_context_keys(character_type))
		var actual := _sorted_unique_strings(registry.requested_keys)
		if character_type == "smasher":
			# cf6275740e keeps the assetless ride state out of asset prewarm.
			# f00dd0674c warms its skill runtime in the selected-character lane.
			var ride_key := "smasher_nimbus_ride_state"
			var skill_key := "smasher_nimbus_skill_runtime"
			var selected := BattleBootWarmupPlan.get_selected_character_runtime_module_keys(character_type)
			_expect(actual.has(ride_key) and not expected.has(ride_key) and not selected.has(ride_key),
				"assetless Nimbus state must stay runtime-only under the NR-3 contract")
			_expect(actual.has(skill_key) and not expected.has(skill_key) and selected.has(skill_key),
				"Nimbus skill runtime must retain its selected-character prewarm owner")
			actual.erase(ride_key)
			actual.erase(skill_key)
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


func _verify_rev3_budget_slice_contracts() -> void:
	var audio_source := FileAccess.get_file_as_string("res://scripts/audio/game_audio_setup_controller.gd")
	var resource_source := FileAccess.get_file_as_string("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
	var spawn_source := FileAccess.get_file_as_string("res://scripts/core/stage_ball_spawn_intro.gd")
	var mythic_source := FileAccess.get_file_as_string("res://scripts/items/mythic_item_acquisition_cinematic_runtime.gd")
	var perk_icon_source := FileAccess.get_file_as_string("res://scripts/hud/runtime_perk_icon_renderer.gd")
	var result_screen_source := FileAccess.get_file_as_string("res://scripts/core/stage_clear_result_screen.gd")
	var result_registry_source := FileAccess.get_file_as_string("res://scripts/core/stage_clear_result_handler_registry.gd")
	var warmup_source := FileAccess.get_file_as_string("res://scripts/core/battle_boot_warmup_controller.gd")
	var script_cache_source := FileAccess.get_file_as_string("res://scripts/resources/script_instance_cache.gd")
	_expect(
		audio_source.find("STREAM_COMPLETION_TIME_BUDGET_USEC := 8000") >= 0
			and audio_source.find("MAX_STREAM_COMPLETIONS_PER_STEP") < 0,
		"audio setup must harvest all ready streams inside a time budget instead of a one-completion frame cap"
	)
	_expect(
		resource_source.find("func prewarm_tower_ascent_runtime_step") >= 0
			and resource_source.find("SUBSTEP_TIME_BUDGET_USEC := 8000") >= 0,
		"tower ascent startup must continue cheap slices inside the shared 8ms budget"
	)
	_expect(
		spawn_source.find("func prewarm_runtime_nodes_step") >= 0
			and spawn_source.find("PREWARM_TIME_BUDGET_USEC := 8000") >= 0,
		"ball-spawn intro node slices must batch until their 8ms budget is spent"
	)
	_expect(
		mythic_source.find("func prewarm_item_textures_step(budget_usec") >= 0
			and mythic_source.find('has_method("prewarm_runtime_nodes_step")') >= 0,
		"mythic acquisition runtime must budget texture work and duck-type the post-refactor node-slice API"
	)
	_expect(
		perk_icon_source.find('"guardian_portrait":') >= 0
			and perk_icon_source.find("_get_imported_texture") >= 0,
		"guardian portrait warmup must use imported textures instead of decoding raw PNGs on a visible frame"
	)
	_expect(
		result_screen_source.find("func is_prewarm_script_in_flight") >= 0
			and result_registry_source.find("request_all_service_scripts_threaded") >= 0
			and result_registry_source.find("MAX_CONCURRENT_SERVICE_REQUESTS := 8") >= 0
			and result_registry_source.find("PREWARM_SERVICE_TIME_BUDGET_USEC := 8000") >= 0,
		"result services must queue together, use the measured-safe worker window, and harvest ready handlers inside an 8ms budget"
	)
	_expect(
		warmup_source.find("EARLY_THREADED_MODULE_KEYS") >= 0
			and warmup_source.find("not made_progress and _is_threaded_prewarm_in_flight") >= 0
			and warmup_source.find("BattleBootWarmupPlan.get_effective_module_group") >= 0,
		"boot batching must yield only for an actual not-ready poll, not every unrelated in-flight request"
	)
	_expect(
		script_cache_source.find("threaded_script_retry_requests") >= 0
			and script_cache_source.find("ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:") >= 0,
		"a rejected or invalid threaded script request must remain a poll-only retry barrier instead of falling through to synchronous load"
	)


func _verify_rev3_budget_batch_call_counts() -> void:
	var registry := FakeWarmupRegistry.new()
	registry.instances_by_key["tower_ascent_flow_owner"] = FakeTowerFlowOwner.new()
	registry.instances_by_key["tower_start_card_state"] = FakeTowerStartCard.new()
	var resource_prewarm := BattleBootResourcePrewarmController.new()
	_expect(
		resource_prewarm.prewarm_tower_ascent_runtime_step(
			FakeOwner.new(),
			Callable(registry, "get_instance"),
			GENEROUS_BUDGET_USEC
		),
		"tower runtime prewarm must finish cheap script, run-state, and offer slices in one generous budget batch"
	)

	var intro := StageBallSpawnIntro.new()
	var owner := Node.new()
	_expect(
		intro.prewarm_runtime_nodes_step(owner, null, GENEROUS_BUDGET_USEC),
		"ball-spawn node prewarm must finish cheap host, FX, pillar, and cleanup slices in one generous budget batch"
	)
	intro.tear_down(true)
	owner.free()


func _verify_zero_budget_runs_one_step_without_forced_yields() -> void:
	var registry := FakeWarmupRegistry.new()
	var warmup := BattleBootWarmupController.new()
	warmup.run_boot_warmup_steps_budgeted(
		FakeOwner.new(),
		Callable(registry, "get_instance"),
		Callable(),
		Callable(),
		0
	)
	_expect(warmup.boot_warmup_step == 1, "a zero budget call should still run step 0 and submit every early script without a forced yield")
	warmup.run_boot_warmup_steps_budgeted(
		FakeOwner.new(),
		Callable(registry, "get_instance"),
		Callable(),
		Callable(),
		0
	)
	_expect(warmup.boot_warmup_step == 2, "the ready resource-controller barrier should advance in the next zero-budget call")
	warmup.run_boot_warmup_steps_budgeted(
		FakeOwner.new(),
		Callable(registry, "get_instance"),
		Callable(),
		Callable(),
		0
	)
	_expect(warmup.boot_warmup_step == 3, "a ready battle_resources script must be harvested and consumed without an extra frame")


func _verify_real_registry_frame_limit_constant() -> void:
	_expect(
		REAL_REGISTRY_BOOT_FRAME_LIMIT == ceili(float(REAL_REGISTRY_BASELINE_BOOT_FRAMES) * 1.05),
		"the real-registry headless frame seal must remain pinned to ceil(1537 * 1.05)"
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

extends SceneTree

const BattleBootWarmupController := preload(
	"res://scripts/core/battle_boot_warmup_controller.gd"
)
const BattleBootResourcePrewarmController := preload(
	"res://scripts/core/battle_boot_resource_prewarm_controller.gd"
)
const BattleBootWarmupPlan := preload("res://scripts/core/battle_boot_warmup_plan.gd")
const ProjectResourceLoader := preload(
	"res://scripts/resources/project_resource_loader.gd"
)

const BATCH_PATH_A := "res://tests/fixtures/stutter_e_rev1_batch_texture_a.tres"
const BATCH_PATH_B := "res://tests/fixtures/stutter_e_rev1_batch_texture_b.tres"

var _failures: Array[String] = []


class LoadingWarmup:
	extends RefCounted
	var calls := 0
	var budget := 0
	func resolve_loading_frame_budget_usec(_interval: int) -> int:
		return 24000
	func run_boot_warmup_steps_budgeted(
		_owner: Object, _getter: Callable, _initialize: Callable, _redraw: Callable, usec: int
	) -> void:
		calls += 1
		budget = usec


class LoadingShell:
	extends "res://scripts/core/battle_scene_shell.gd"
	var warmup: Object = LoadingWarmup.new()
	func _get_battle_startup_controller() -> Object:
		return null
	func _get_cached_module(_key: String) -> Object:
		return null
	func _get_boot_warmup_controller() -> Object:
		return warmup


class FakeOwner:
	extends RefCounted

	var current_stage := 1


class RequestRegistry:
	extends RefCounted

	var requested: Array[String] = []

	func get_instance(_key: String) -> Object:
		return null

	func request_threaded_script(key: String, _use_sub_threads: bool = true) -> bool:
		requested.append(key)
		return true


class LookaheadTextureModule:
	extends RefCounted

	const LOOKAHEAD_TEXTURE_A := BATCH_PATH_A
	const LOOKAHEAD_TEXTURE_B := BATCH_PATH_B


class LookaheadRegistry:
	extends RefCounted

	var module: Object = LookaheadTextureModule.new()

	func get_instance(_key: String) -> Object:
		return module


class IntroPrewarmHost:
	extends RefCounted

	var calls := 0

	func prewarm_assets_step() -> bool:
		calls += 1
		return calls >= 2


class IntroRegistry:
	extends RefCounted

	var host: Object = IntroPrewarmHost.new()

	func get_instance(key: String) -> Object:
		if key == "lingpet_overflow_choice_overlay_host":
			return host
		return null


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var original_cap := int(Engine.get("max_fps"))
	var original_ticks := int(Engine.physics_ticks_per_second)
	var original_vsync := int(DisplayServer.window_get_vsync_mode())
	_verify_loading_preserves_display_settings()
	await _verify_ready_batch_harvest()
	await _verify_cross_step_requests()
	_verify_intro_parallel_prewarm()
	_verify_production_wiring()
	Engine.set("max_fps", original_cap)
	Engine.physics_ticks_per_second = original_ticks
	DisplayServer.window_set_vsync_mode(original_vsync)
	ProjectResourceLoader.clear_caches()
	await process_frame
	await process_frame
	if _failures.is_empty():
		print("stutter_e_rev1_loading_pacing_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_loading_preserves_display_settings() -> void:
	for cap in [0, 60, 72, 144]:
		Engine.max_fps = cap
		Engine.physics_ticks_per_second = 72
		var vsync_before := int(DisplayServer.window_get_vsync_mode())
		var shell := LoadingShell.new()
		root.add_child(shell) # Invokes the production shell _ready.
		_expect(Engine.max_fps == cap, "loading entry must preserve user cap %d" % cap)
		shell._run_boot_warmup_step()
		_expect(shell.warmup.calls == 1, "production shell must invoke budgeted warmup")
		_expect(shell.warmup.budget == 24000, "loading must use the adaptive owner's budget")
		_expect(Engine.max_fps == cap, "loading step must preserve user cap %d" % cap)
		_expect(Engine.physics_ticks_per_second == 72, "loading must preserve physics ticks")
		_expect(int(DisplayServer.window_get_vsync_mode()) == vsync_before, "loading must preserve VSync")
		# Teardown must not restore a stale snapshot over a later display setting.
		Engine.max_fps = 90
		shell.free() # Invokes the production shell _exit_tree.
		_expect(Engine.max_fps == 90, "teardown must preserve current display settings")


func _verify_ready_batch_harvest() -> void:
	ProjectResourceLoader.clear_caches()
	ProjectResourceLoader.request_texture_threaded_batch(BATCH_PATH_A)
	ProjectResourceLoader.request_texture_threaded_batch(BATCH_PATH_B)
	var ready := false
	for _frame in range(180):
		var status_a := ResourceLoader.load_threaded_get_status(BATCH_PATH_A)
		var status_b := ResourceLoader.load_threaded_get_status(BATCH_PATH_B)
		if (
			status_a == ResourceLoader.THREAD_LOAD_LOADED
			and status_b == ResourceLoader.THREAD_LOAD_LOADED
		):
			ready = true
			break
		await process_frame
	_expect(ready, "two batch texture fixtures must become ready before harvesting")
	var starts_before := int(
		ProjectResourceLoader.get_threaded_resource_harvest_diagnostics_for_tests().get(
			"harvest_starts", 0
		)
	)
	ProjectResourceLoader.try_resolve_finished_threaded_prewarm(2500)
	var started := ProjectResourceLoader.get_threaded_resource_harvest_diagnostics_for_tests()
	_expect(
		(started.get("active_paths", []) as Array).size() == 2
		and int(started.get("harvest_starts", 0)) == starts_before + 1,
		"all ready paths must enter one batch worker instead of one path per frame"
	)
	for _frame in range(180):
		ProjectResourceLoader.try_resolve_finished_threaded_prewarm(2500)
		if (
			ProjectResourceLoader.get_cached_texture(BATCH_PATH_A) != null
			and ProjectResourceLoader.get_cached_texture(BATCH_PATH_B) != null
		):
			break
		await process_frame
	_expect(
		ProjectResourceLoader.get_cached_texture(BATCH_PATH_A) != null
		and ProjectResourceLoader.get_cached_texture(BATCH_PATH_B) != null,
		"one batch completion must commit every admitted ready texture"
	)
	# GradientTexture fixtures defer renderer initialization to the main frame.
	# Keep them retained until that work drains before the next cache clear.
	await process_frame
	await process_frame


func _verify_cross_step_requests() -> void:
	var registry := RequestRegistry.new()
	var warmup := BattleBootWarmupController.new()
	warmup.set("boot_warmup_step", 11)
	warmup.call(
		"_request_cross_step_lookahead",
		FakeOwner.new(),
		Callable(registry, "get_instance")
	)
	# Derive the expectation from the plan so an owner editing group membership
	# (the main tree already carries such WIP) does not turn this seal RED.
	var expected_item_keys: Array = (
		BattleBootWarmupPlan.MODULE_GROUPS.get("item_runtime", []) as Array
	).slice(0, BattleBootWarmupController.MODULE_SCRIPT_REQUEST_AHEAD)
	var missing_item_keys: Array = []
	for expected_key_value in expected_item_keys:
		if not registry.requested.has(str(expected_key_value)):
			missing_item_keys.append(expected_key_value)
	_expect(
		not expected_item_keys.is_empty()
		and missing_item_keys.is_empty()
		and registry.requested.size() == expected_item_keys.size(),
		"a waiting boot group must submit exactly the next group's script requests (missing=%s requested=%s)" % [missing_item_keys, registry.requested]
	)

	ProjectResourceLoader.clear_caches()
	var lookahead_registry := LookaheadRegistry.new()
	var prewarm := BattleBootResourcePrewarmController.new()
	var request_count := prewarm.request_stage_runtime_resource_lookahead(
		FakeOwner.new(),
		Callable(lookahead_registry, "get_instance")
	)
	_expect(
		request_count == 2
		and ProjectResourceLoader.get_threaded_texture_batch_request_count() == 2,
		"step 16 must submit step 17 texture constants without executing future state"
	)
	# The request-only seal owns these jobs until their completion. Clearing the
	# request dictionary and quitting immediately races deferred texture init.
	for _frame in range(180):
		ProjectResourceLoader.try_resolve_finished_threaded_prewarm(2500)
		if (
			ProjectResourceLoader.get_cached_texture(BATCH_PATH_A) != null
			and ProjectResourceLoader.get_cached_texture(BATCH_PATH_B) != null
		):
			break
		await process_frame
	_expect(
		ProjectResourceLoader.get_cached_texture(BATCH_PATH_A) != null
		and ProjectResourceLoader.get_cached_texture(BATCH_PATH_B) != null,
		"lookahead fixture jobs must finish before teardown"
	)
	await process_frame
	await process_frame
	ProjectResourceLoader.clear_caches()


func _verify_intro_parallel_prewarm() -> void:
	var registry := IntroRegistry.new()
	var prewarm := BattleBootResourcePrewarmController.new()
	_expect(
		prewarm.prewarm_intro_parallel_resources_step(
			FakeOwner.new(),
			Callable(registry, "get_instance"),
			100_000
		),
		"intro frames must finish remaining non-first-frame resources"
	)
	_expect(
		int(registry.host.get("calls")) == 2,
		"intro parallel owner must continue cheap ready work inside its budget"
	)


func _verify_production_wiring() -> void:
	var shell_source := FileAccess.get_file_as_string("res://scripts/core/battle_scene_shell.gd")
	var intro_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_scene_intro_frame_controller.gd"
	)
	var flow_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_frame_flow_controller.gd"
	)
	var loader_source := FileAccess.get_file_as_string(
		"res://scripts/resources/project_resource_loader.gd"
	)
	var warmup_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_boot_warmup_controller.gd"
	)
	var prewarm_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_boot_resource_prewarm_controller.gd"
	)
	_expect(
		not shell_source.contains("loading_frame_pacing")
		and not intro_source.contains("finish_loading_frame_pacing")
		and not flow_source.contains("finish_loading_frame_pacing"),
		"loading pacing and restoration hooks must remain removed from every consumer"
	)
	_expect(
		intro_source.find('"run_intro_parallel_prewarm_step"') >= 0,
		"authored intro frames must invoke the parallel resource lane"
	)
	_expect(
		warmup_source.find("_defer_stage_clear_result_resources_to_intro") >= 0
		and prewarm_source.find("mark_stage_clear_result_resources_intro_deferred") >= 0,
		"boot must hand non-first-frame result resources to the intro lane"
	)
	_expect(
		loader_source.find("func harvest_batch(paths: Array[String])") >= 0
		and loader_source.find("var ready_paths: Array[String] = []") >= 0,
		"batch harvesting must scan readiness without a one-item completion cap"
	)
	_expect(
		BattleBootResourcePrewarmController.STAGE_RUNTIME_LOOKAHEAD_SEQUENCE_EXCEPTIONS.size()
		== 4,
		"stateful cross-step exceptions must remain explicit and reviewable"
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

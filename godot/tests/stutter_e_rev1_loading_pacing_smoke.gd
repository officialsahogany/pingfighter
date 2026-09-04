extends SceneTree

const BattleLoadingFramePacingController := preload(
	"res://scripts/core/battle_loading_frame_pacing_controller.gd"
)
const BattleBootWarmupController := preload(
	"res://scripts/core/battle_boot_warmup_controller.gd"
)
const BattleBootResourcePrewarmController := preload(
	"res://scripts/core/battle_boot_resource_prewarm_controller.gd"
)
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const BattleBootWarmupPlan := preload("res://scripts/core/battle_boot_warmup_plan.gd")
const ProjectResourceLoader := preload(
	"res://scripts/resources/project_resource_loader.gd"
)

const BATCH_PATH_A := "res://tests/fixtures/stutter_e_rev1_batch_texture_a.tres"
const BATCH_PATH_B := "res://tests/fixtures/stutter_e_rev1_batch_texture_b.tres"

var _failures: Array[String] = []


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
	_verify_loading_cap_and_two_restore_seals(original_vsync)
	await _verify_ready_batch_harvest()
	_verify_cross_step_requests()
	_verify_intro_parallel_prewarm()
	_verify_production_wiring()
	Engine.set("max_fps", original_cap)
	Engine.physics_ticks_per_second = original_ticks
	DisplayServer.window_set_vsync_mode(original_vsync)
	ProjectResourceLoader.clear_caches()
	if _failures.is_empty():
		print("stutter_e_rev1_loading_pacing_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_loading_cap_and_two_restore_seals(original_vsync: int) -> void:
	_expect(
		BattleLoadingFramePacingController.LOADING_RENDER_FPS_CAP == 240,
		"loading polling must run at the sealed 240fps cap"
	)
	_expect(
		BattleLoadingFramePacingController.LOADING_WORK_BUDGET_USEC == 2500,
		"loading work must use 60% of the 240fps interval (2.5ms)"
	)
	_expect(
		is_equal_approx(BattleLoadingFramePacingController.LOADING_WORK_BUDGET_RATIO, 0.60),
		"loading cap and work ratio must remain separate constants"
	)
	_expect(
		BattleLoadingFramePacingController.resolve_loading_engine_cap(0) == 0
		and BattleLoadingFramePacingController.resolve_loading_engine_cap(360) == 360,
		"unlimited and user caps above 240 must never be lowered"
	)

	Engine.set("max_fps", 72)
	Engine.physics_ticks_per_second = 72
	DisplayServer.window_set_vsync_mode(original_vsync)
	var logical_cap_before := BattleViewLayout.get_runtime_render_fps_cap()
	var logical_ticks_before := BattleViewLayout.get_runtime_physics_ticks_per_second()
	var normal := BattleLoadingFramePacingController.new()
	_expect(normal.begin_loading_pacing(), "shipping loading path must enable transient pacing")
	_expect(int(Engine.get("max_fps")) == 240, "72fps must be raised to 240 during loading")
	if DisplayServer.get_name() != "headless":
		_expect(
			int(DisplayServer.window_get_vsync_mode()) == DisplayServer.VSYNC_DISABLED,
			"loading polling must disable the render-thread VSync barrier"
		)
	_expect(int(Engine.physics_ticks_per_second) == 72, "loading pacing must not change physics ticks")
	Engine.set("max_fps", 72)
	normal.maintain_loading_pacing()
	_expect(
		int(Engine.get("max_fps")) == 240
		and int(Engine.physics_ticks_per_second) == 72,
		"late window configuration must not disarm loading pacing or change physics"
	)
	_expect(
		BattleViewLayout.get_runtime_render_fps_cap() == logical_cap_before
		and BattleViewLayout.get_runtime_physics_ticks_per_second() == logical_ticks_before,
		"transient pacing must not enter the display owner's cap/physics synchronization"
	)
	_expect(normal.restore_after_loading_screen(), "normal loading-screen restore must run")
	_expect(
		int(Engine.get("max_fps")) == 72
		and int(DisplayServer.window_get_vsync_mode()) == original_vsync,
		"normal restore must recover the exact cap and VSync snapshot"
	)

	Engine.set("max_fps", 60)
	DisplayServer.window_set_vsync_mode(original_vsync)
	var abnormal := BattleLoadingFramePacingController.new()
	_expect(abnormal.begin_loading_pacing(), "abnormal-path fixture must enter loading pacing")
	_expect(abnormal.restore_after_cancel_or_error(), "teardown restore must run")
	_expect(
		int(Engine.get("max_fps")) == 60
		and int(DisplayServer.window_get_vsync_mode()) == original_vsync,
		"cancel/error restore must recover the exact cap and VSync snapshot"
	)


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
	var pacing_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_loading_frame_pacing_controller.gd"
	)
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
		shell_source.find("begin_loading_pacing()") >= 0
		and shell_source.find("restore_after_cancel_or_error()") >= 0,
		"battle shell must own loading entry and abnormal teardown restoration"
	)
	_expect(
		pacing_source.find("window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)") >= 0,
		"loading pacing must remove the VSync barrier as well as raising max_fps"
	)
	_expect(
		shell_source.find("startup_controller.ready")
		< shell_source.find("_loading_frame_pacing.begin_loading_pacing()"),
		"loading pacing must snapshot after startup applies the user's display settings"
	)
	_expect(
		intro_source.find('"finish_loading_frame_pacing"') >= 0
		and flow_source.find('"finish_loading_frame_pacing"') >= 0,
		"loading-screen exit and battle_playable must both reach normal restoration"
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

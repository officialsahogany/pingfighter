extends SceneTree

const Warmup := preload("res://scripts/core/battle_boot_warmup_controller.gd")
const Plan := preload("res://scripts/core/battle_boot_warmup_plan.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Resources := preload("res://scripts/resources/battle_resources.gd")
const ViperPaths := preload("res://scripts/resources/battle_viper_sprite_paths.gd")
const PlayerPlan := preload("res://scripts/core/battle_scene_update_prewarm_plan.gd")
const ActiveRuntime := preload("res://scripts/items/active_item_runtime.gd")
const Diagnostic := preload("res://scripts/core/stutter_g_loading_diagnostics.gd")

var failures: Array[String] = []

class Owner:
	extends RefCounted
	var current_stage := 1
	var selected_character_type := "smasher"

class Item:
	extends RefCounted
	var tick := 0
	var last_tick := -1
	var steps := 0
	func prewarm_initialization_step(_reset: bool, _threaded: bool) -> bool:
		if last_tick != tick:
			steps += 1
			last_tick = tick
		return steps >= 3
	func get_initialization_prewarm_debug_label() -> String:
		return str(steps)
	func has_threaded_initialization_in_flight() -> bool:
		return steps < 3

class Registry:
	extends RefCounted
	var tick := 0
	var item := Item.new()
	var fetched: Array[String] = []
	func get_instance(key: String) -> Object:
		fetched.append(key)
		return item if key == "active_item_runtime" else null
	func get_cached_instance(key: String) -> Object:
		return item if key == "active_item_runtime" else null
	func request_threaded_script(_key: String, _subthreads: bool = true) -> bool:
		return true
	func is_threaded_script_ready(key: String) -> bool:
		return key != "battle_resources" or tick >= 4

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var enabled_frames := _run_scheduler_fixture(false)
	var reverse_frames := _run_scheduler_fixture(true)
	_expect(enabled_frames < reverse_frames, "independent work must reduce real budgeted-controller frames: %d vs %d" % [enabled_frames, reverse_frames])
	_verify_character_plans()
	await _verify_actual_item_initialization()
	await _verify_batch_ownership()
	await _verify_actual_transition("smasher")
	await _verify_actual_transition("viper")
	for failure in failures:
		push_error(failure)
	print("stutter_h_loading_frame_count_smoke: %s independent_frames=%d serial_frames=%d" % ["ok" if failures.is_empty() else "FAILED", enabled_frames, reverse_frames])
	quit(0 if failures.is_empty() else 1)

func _run_scheduler_fixture(serial: bool) -> int:
	var externally_disabled := OS.has_environment(Warmup.INDEPENDENT_WORK_REVERSE_FIXTURE_ENV)
	if serial:
		OS.set_environment(Warmup.INDEPENDENT_WORK_REVERSE_FIXTURE_ENV, "1")
	var warmup := Warmup.new()
	var registry := Registry.new()
	var owner := Owner.new()
	warmup.boot_warmup_step = 2
	var frames := 0
	while not warmup.is_finished() and frames < 20:
		frames += 1
		registry.tick = frames
		registry.item.tick = frames
		warmup.run_boot_warmup_steps_budgeted(owner, Callable(registry, "get_instance"), Callable(), Callable(), 1_000_000)
		if frames == 1:
			_expect(warmup.boot_warmup_step == 2, "resource frontier must remain on the waiting A step")
			_expect(not registry.fetched.has("battle_frame_flow_controller"), "dependent update group must wait for resource finalization")
			if not serial:
				_expect(registry.item.steps == 1, "B must run in the same frame while A waits")
			_expect(not warmup.completed_boot_steps.has(19), "battle initialization must wait for every required lane")
	_expect(warmup.is_finished(), "fixture must finish all required boot steps")
	_expect(not Loader.is_boot_texture_batch_enabled(), "budgeted call must release its batch scope on every exit")
	var last_group_index := -1
	for group in ["battle_startup", "item_runtime", "update_runtime", "ball_runtime", "draw_runtime"]:
		var first_key := str(Plan.MODULE_GROUPS[group][0])
		var position := registry.fetched.find(first_key)
		_expect(position > last_group_index, "module groups must preserve plan order: " + group)
		last_group_index = position
	if serial and not externally_disabled:
		OS.unset_environment(Warmup.INDEPENDENT_WORK_REVERSE_FIXTURE_ENV)
	return frames

func _verify_character_plans() -> void:
	var resources := Resources.new()
	var player_plan := PlayerPlan.new()
	for character in ["smasher", "viper"]:
		var jobs := resources.get_transition_texture_prewarm_jobs({"selected_character_type": character, "current_stage": 1, "include_result_sheets": false})
		var viper_sheets := 0
		for job in jobs:
			var path := str(job.get("path", ""))
			if path == ViperPaths.VIPER_PLAYER_IDLE_SHEET_PATH:
				viper_sheets += 1
		_expect((viper_sheets > 0) == (character == "viper"), "selected character owns Viper sheets: " + character)
		var keys := player_plan.get_player_control_context_keys(character)
		_expect(keys.has("viper_skill_runtime") == (character == "viper"), "selected character owns Viper skill runtime: " + character)

func _verify_batch_ownership() -> void:
	# Use distinct imported production sheets. A foreign cache write must never
	# drop our request; the real terminal worker must still execute get().
	var paths: Array[String] = [
		"res://assets/sprites/effects/mythic_acquisition/mythic_backplate.png",
		"res://assets/sprites/effects/mythic_acquisition/mythic_shard.png",
		"res://assets/sprites/effects/mythic_acquisition/mythic_arc_ribbon.png",
	]
	Loader.begin_boot_texture_batch()
	for path in paths:
		_expect(Loader.can_thread_load_texture(path), "imported batch fixture missing: " + path)
		Loader.request_texture_threaded_batch(path)
	_expect(Loader.get_threaded_texture_batch_request_count() == paths.size(), "all independent sheets must be in flight together")
	# Recreate the ownership overlap after a cancelled boot is reentered before
	# its detached request finishes. The active batch must retain the sole get.
	Loader._detached_threaded_texture_paths[paths[0]] = true
	Loader.poll_detached_threaded_texture_results()
	_expect(not Loader._detached_threaded_texture_paths.has(paths[0]), "reentry must transfer the detached request to the active batch owner")
	_expect(Loader.is_texture_batch_requested(paths[0]), "reentry must retain the active batch request")
	var image := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	var foreign_texture := ImageTexture.create_from_image(image)
	foreign_texture.resource_path = "user://stutter_h_foreign_cache_fixture.png"
	Loader.store_texture(paths[0], foreign_texture)
	_expect(Loader.is_texture_batch_requested(paths[0]), "foreign cache store must preserve terminal-get ownership")
	var frames := 0
	while Loader.get_threaded_texture_batch_request_count() > 0 and frames < 300:
		Loader.try_resolve_finished_threaded_prewarm()
		frames += 1
		await process_frame
	_expect(Loader.get_threaded_texture_batch_request_count() == 0, "all real batch requests must reach terminal harvest")
	_expect(Loader.get_cached_texture(paths[0]) != foreign_texture, "terminal get must replace the foreign cache shortcut")
	Loader.end_boot_texture_batch()
	print("[StutterH-Batch] sheets=%d frames=%d limit=%d" % [paths.size(), frames, Loader.BOOT_TEXTURE_BATCH_LIMIT])
	Loader.clear_caches()

func _verify_actual_item_initialization() -> void:
	# H's frame limit is defined at the production 72 FPS cadence. An uncapped
	# headless process can poll hundreds of frames while the same worker runs.
	var previous_cap := Engine.max_fps
	Engine.max_fps = 72
	var started := Time.get_ticks_usec()
	var runtime := ActiveRuntime.new()
	var warmup := Warmup.new()
	var frames := 0
	var done := false
	var labels: Dictionary = {}
	var wait_frames: Dictionary = {}
	while not done and frames < 600:
		frames += 1
		var deadline := Time.get_ticks_usec() + 24_000
		while Time.get_ticks_usec() < deadline:
			var before := runtime.get_initialization_prewarm_debug_label()
			labels[before] = true
			done = warmup._prewarm_module_initialization_step("item_runtime", runtime)
			if done or warmup.module_initialization_thread_in_flight:
				break
		if not done:
			var waiting_label := runtime.get_initialization_prewarm_debug_label()
			wait_frames[waiting_label] = int(wait_frames.get(waiting_label, 0)) + 1
			await process_frame
	# This direct helper fixture bypasses the production boot's early script
	# lane. H4's <=80 limit belongs to the exclusive full-boot probe, whose
	# group-frame counters include all calls in each rendered frame.
	_expect(done, "actual active-item initialization must complete; got %d frames" % frames)
	_expect(runtime.render_facade != null and runtime.use_facade != null, "real active-item helper graph must be complete")
	print("[StutterH-ActiveInitialization] frames=%d helpers=%d done=%s cap=%d previous_cap=%d elapsed_ms=%.2f" % [frames, labels.size(), str(done), Engine.max_fps, previous_cap, (Time.get_ticks_usec() - started) / 1000.0])
	Engine.max_fps = previous_cap
	print("[StutterH-ActiveWaits] ", JSON.stringify(wait_frames))

func _verify_actual_transition(character: String) -> void:
	# Traverse the production transition consumer with imported assets. Plan
	# inspection alone cannot prove that the new default batch lane is used.
	var resources := Resources.new()
	var context := {"selected_character_type": character, "current_stage": 1, "include_result_sheets": false}
	Diagnostic.arm()
	Loader.boot_texture_request_paths.clear()
	var frames := 0
	var peak_pending := 0
	var done := false
	while not done and frames < 1200:
		frames += 1
		Loader.try_resolve_finished_threaded_prewarm()
		Loader.begin_boot_texture_batch()
		var deadline := Time.get_ticks_usec() + 24_000
		while Time.get_ticks_usec() < deadline:
			var before := resources.get_transition_texture_prewarm_debug_label()
			done = resources.prewarm_transition_textures_step(context)
			peak_pending = maxi(peak_pending, Loader.get_threaded_texture_batch_request_count())
			if done or before == resources.get_transition_texture_prewarm_debug_label():
				break
		Loader.end_boot_texture_batch()
		if not done:
			await process_frame
	_expect(done, "real transition must complete for " + character)
	var request_limit := Loader.BOOT_TEXTURE_BATCH_LIMIT if OS.has_environment("STUTTER_H_REV2_DISABLE_SIZED_TEXTURES_FIXTURE") else Loader.BOOT_TEXTURE_SIZED_BATCH_LIMIT
	_expect(peak_pending >= 2 and peak_pending <= request_limit, "real boot consumer must use the configured bounded parallel request window")
	var viper_calls := 0
	for path in Loader.boot_texture_request_paths:
		if str(path) == ViperPaths.VIPER_PLAYER_IDLE_SHEET_PATH:
			viper_calls += 1
			_expect(Loader.get_cached_texture(str(path)) is Texture2D, "selected Viper sheet must reach a real terminal texture: " + str(path))
	_expect((viper_calls > 0) == (character == "viper"), "real transition must request Viper sheets only for Viper")
	print("[StutterH-Transition] character=%s done=%s frames=%d peak_pending=%d viper_sheet_calls=%d" % [character, str(done), frames, peak_pending, viper_calls])
	Diagnostic.enabled = false
	resources.reset_transition_texture_prewarm()
	Loader.clear_caches()
	await process_frame


func _expect(value: bool, message: String) -> void:
	if not value:
		failures.append(message)

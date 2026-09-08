extends SceneTree

const Queue := preload("res://scripts/resources/boot_script_request_queue.gd")
const Cache := preload("res://scripts/resources/script_instance_cache.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Warmup := preload("res://scripts/core/battle_boot_warmup_controller.gd")
const ActiveHelpers := preload("res://scripts/items/active_item_runtime_helper_plan.gd")
const MythicHelpers := preload("res://scripts/items/mythic_item_helper_registry.gd")
const Manifest := preload("res://scripts/audio/game_audio_setup_manifest.gd")

var failures: Array[String] = []

class Owner:
	extends Node
	var selected_character_type := "smasher"
	var current_stage := 1

class Work:
	extends RefCounted
	var count := 0
	func prewarm_initialization_step(_reset: bool, _threaded: bool) -> bool:
		OS.delay_usec(6000)
		count += 1
		return count >= 20
	func get_initialization_prewarm_debug_label() -> String:
		return str(count)
	func has_threaded_initialization_in_flight() -> bool:
		return false

class Registry:
	extends RefCounted
	var work := Work.new()
	func get_instance(key: String) -> Object:
		return work if key in ["active_item_runtime", "mythic_item_runtime"] else null
	func get_cached_instance(key: String) -> Object:
		return get_instance(key)
	func request_threaded_script(_key: String, _subthreads: bool = true) -> bool:
		return true
	func is_threaded_script_ready(key: String) -> bool:
		return key not in ["battle_resources", "stage_clear_result_screen"]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var previous_cap := Engine.max_fps
	Engine.max_fps = 72
	await _verify_script_ownership()
	await _verify_audio_ownership()
	_verify_budgeted_production_controller()
	_verify_helper_bundle()
	var metadata := Manifest.new()
	_expect(Manifest.get_stream_paths(metadata, 0).size() > 0, "audio group zero enumerates real streams")
	_expect(Manifest.get_stream_paths(metadata, 6).is_empty(), "BGM remains selected-stage prime owned")
	Engine.max_fps = previous_cap
	for failure in failures:
		push_error(failure)
	print("stutter_h_rev1_loading_requests_smoke: %s failures=%d" % ["ok" if failures.is_empty() else "FAILED", failures.size()])
	quit(0 if failures.is_empty() else 1)


func _verify_script_ownership() -> void:
	OS.set_environment("STUTTER_H_REV1_DISABLE_SCRIPT_CACHE_PEEK_FIXTURE", "1")
	Queue.begin()
	var paths: Array = ActiveHelpers.HELPER_SCRIPT_PATHS.values().slice(0, 12)
	for path in paths:
		Queue.enqueue(str(path), false)
	Queue.pump()
	_expect(Queue.in_flight.size() == 8 and Queue.pending.size() == 4, "script engine window must admit eight of twelve")
	var first := str(paths[0])
	Queue.scripts[first] = Warmup # Foreign cache fill must not close our request.
	var consumer := Cache.new()
	consumer.request_threaded_script(first, "ownership fixture")
	Queue.begin() # Cancel/reenter while the same requester owns all twelve paths.
	var ticks := 0
	while (not Queue.in_flight.is_empty() or not Queue.pending.is_empty()) and ticks < 1200:
		Queue.pump()
		ticks += 1
		await process_frame
	_expect(Queue.in_flight.is_empty() and Queue.pending.is_empty(), "all scripts must terminally complete")
	for path in paths:
		_expect(int(Queue.jobs[path]["terminal_gets"]) == 1, "exactly one owned terminal get: " + str(path))
	_expect(consumer.is_threaded_script_ready(first, "ownership fixture"), "consumer adopts completed owner")
	_expect(consumer.get_cached_script(first, "ownership fixture") != Warmup, "terminal script replaces foreign cache value")
	_expect(Queue.reserve_external(first), "completed path can be reserved by the next external owner")
	_expect(not Queue.is_ready(first), "completed cache must not bypass a new external owner reservation")
	_expect(int(Queue.jobs[first]["terminal_gets"]) == 1, "reservation cannot duplicate the previous owner's terminal get")
	Queue.release_external(first)
	_expect(Queue.is_ready(first), "released reservation exposes the completed cache again")
	consumer.clear_all()
	var completion_owner := Warmup.new()
	completion_owner.boot_warmup_step = 21
	completion_owner.run_boot_warmup_step(null, Callable(), Callable())
	_expect(not Queue.active and Queue.scripts.is_empty(), "terminal controller releases global script owner")
	_expect(completion_owner.completed_script_cache.get(first) is Script, "battle controller retains compiled scripts for intro-deferred consumers")
	OS.unset_environment("STUTTER_H_REV1_DISABLE_SCRIPT_CACHE_PEEK_FIXTURE")


func _verify_audio_ownership() -> void:
	var paths: Array[String] = ["res://assets/sounds/ui_move.wav", "res://assets/sounds/ui_confirm.wav"]
	Loader.begin_boot_audio_requests(paths)
	Loader.pump_boot_audio_requests()
	_expect(Loader.boot_audio_in_flight.size() == 2, "real audio requests must be submitted")
	var foreign := AudioStreamWAV.new()
	Loader.store_audio_stream(paths[0], foreign)
	Loader.release_audio_stream_threaded_batch(paths)
	_expect(Loader.is_audio_stream_threaded_batch_requested(paths[0]), "consumer release retains root requester")
	Loader.clear_caches()
	Loader.store_audio_stream(paths[0], foreign)
	var premature := Loader.poll_audio_stream_threaded_batch(paths[0])
	_expect(not bool(premature.get("done", false)), "foreign cache must not satisfy a live requester before terminal harvest")
	var ticks := 0
	while not Loader.boot_audio_in_flight.is_empty() and ticks < 600:
		Loader.pump_boot_audio_requests()
		ticks += 1
		await process_frame
	_expect(Loader.boot_audio_in_flight.is_empty(), "cancelled audio requests must finish")
	_expect(Loader.get_cached_audio_stream(paths[0]) != foreign, "audio terminal get replaces foreign cache")
	for path in paths:
		_expect(int(Loader.boot_audio_jobs[path]["terminal_gets"]) == 1, "audio terminal get count: " + path)
	Loader.begin_boot_audio_requests(paths)
	Loader.pump_boot_audio_requests()
	_expect(bool(Loader.request_audio_stream_threaded_batch(paths[0]).get("done", false)), "cached reentry must not wait for an engine request that was never needed")
	Loader.clear_caches()


func _verify_budgeted_production_controller() -> void:
	var owner := Owner.new()
	root.add_child(owner)
	var registry := Registry.new()
	var warmup := Warmup.new()
	warmup.boot_warmup_step = 2
	warmup.set_frame_classification_enabled(true)
	warmup.run_boot_warmup_steps_budgeted(owner, Callable(registry, "get_instance"), Callable(), Callable(), 24000)
	var sample := warmup.get_last_frame_classification()
	var useful_usec := 0
	for label in sample.get("step_work_usec", {}):
		if str(label).begins_with("ready_cache."):
			useful_usec += int(sample["step_work_usec"][label])
	_expect(useful_usec >= 14400, "waiting frame must use at least sixty percent of the real 24ms controller budget")
	_expect(warmup.boot_warmup_step == 2 and not warmup.completed_boot_steps.has(19), "resource and first redraw barriers remain closed")
	print("[HRev1-Utilization] useful_usec=%d budget_usec=24000 calls=%d" % [useful_usec, registry.work.count])
	owner.free()


func _verify_helper_bundle() -> void:
	var bundle: Script = load("res://scripts/items/boot_item_helper_script_bundle.gd")
	var expected: Dictionary = {}
	for path in ActiveHelpers.HELPER_SCRIPT_PATHS.values() + MythicHelpers.SCRIPT_PATHS.values():
		expected[path] = true
	var actual: Dictionary = {}
	for script in bundle.SCRIPTS:
		actual[script.resource_path] = true
	_expect(actual == expected, "async bundle must exactly match canonical helper registries")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

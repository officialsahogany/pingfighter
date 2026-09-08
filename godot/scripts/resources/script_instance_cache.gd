extends RefCounted

const LoadingDiagnostic := preload("res://scripts/core/stutter_g_loading_diagnostics.gd")
const BootScriptQueue := preload("res://scripts/resources/boot_script_request_queue.gd")
const BootTrace := preload("res://scripts/core/stutter_f_boot_phase_diagnostics.gd")

var script_cache: Dictionary = {}
var instance_cache: Dictionary = {}
var threaded_script_requests: Dictionary = {}
var threaded_script_retry_requests: Dictionary = {}
var threaded_script_request_subthread_flags: Dictionary = {}
var threaded_instance_workers: Dictionary = {}
var threaded_instance_labels: Dictionary = {}
var boot_requested_paths: Dictionary = {}


func get_cached_script(path: String, label: String):
	if BootScriptQueue.jobs.has(path) and BootScriptQueue.is_ready(path):
		if BootScriptQueue.scripts.has(path):
			script_cache[path] = BootScriptQueue.scripts[path]
	if script_cache.has(path):
		return script_cache[path]
	if threaded_script_requests.has(path) and _try_finish_threaded_script(path, label):
		return script_cache.get(path, null)
	if ResourceLoader.exists(path) or FileAccess.file_exists(path):
		var diagnostic_started := LoadingDiagnostic.begin()
		var load_started := BootTrace.begin()
		var script = load(path)
		BootTrace.finish("boot.script.synchronous_load." + path.get_file(), load_started)
		LoadingDiagnostic.finish(5, diagnostic_started, false, 0, path)
		script_cache[path] = script
		return script
	push_warning("Missing %s script at %s" % [label, path])
	return null


func request_threaded_script(path: String, label: String, use_sub_threads: bool = true) -> bool:
	if BootScriptQueue.active:
		boot_requested_paths[path] = true
		BootScriptQueue.enqueue(path, use_sub_threads)
		return _adopt_boot_script(path)
	if script_cache.has(path):
		return true
	if path == "" or (not ResourceLoader.exists(path) and not FileAccess.file_exists(path)):
		push_warning("Missing %s script at %s" % [label, path])
		return true
	if threaded_script_requests.has(path):
		return false
	var diagnostic_started := LoadingDiagnostic.begin()
	var request_started := BootTrace.begin()
	var request_error := ResourceLoader.load_threaded_request(path, "Script", use_sub_threads)
	BootTrace.finish("boot.script.direct_native_request." + path.get_file(), request_started)
	LoadingDiagnostic.finish(8 if LoadingDiagnostic.in_lookahead else 7, diagnostic_started)
	if request_error != OK and request_error != ERR_BUSY:
		request_error = ResourceLoader.load_threaded_request(path, "", use_sub_threads)
	if request_error != OK and request_error != ERR_BUSY:
		threaded_script_retry_requests[path] = {
			"label": label,
			"use_sub_threads": use_sub_threads,
		}
		return false
	threaded_script_retry_requests.erase(path)
	threaded_script_requests[path] = label
	threaded_script_request_subthread_flags[path] = use_sub_threads
	return false


func is_threaded_script_ready(path: String, label: String) -> bool:
	if BootScriptQueue.jobs.has(path):
		return _adopt_boot_script(path, true)
	if script_cache.has(path):
		return true
	if threaded_script_retry_requests.has(path):
		var retry: Dictionary = threaded_script_retry_requests[path]
		request_threaded_script(
			path,
			str(retry.get("label", label)),
			bool(retry.get("use_sub_threads", true))
		)
		return script_cache.has(path)
	if not threaded_script_requests.has(path):
		return true
	return _try_finish_threaded_script(path, label)


func has_threaded_script_request_in_flight() -> bool:
	BootScriptQueue.pump()
	if BootScriptQueue.active:
		for path_value in boot_requested_paths:
			if not BootScriptQueue.is_ready(str(path_value)):
				return true
	# A request issued ahead of its consumer may finish while an earlier warmup
	# step is still running. Harvest terminal requests here; otherwise a stale
	# dictionary entry keeps the frame gate true and throttles unrelated cheap
	# warmup work to exactly one item per rendered frame.
	for path_value in threaded_script_retry_requests.keys():
		var path := str(path_value)
		var retry: Dictionary = threaded_script_retry_requests[path]
		request_threaded_script(
			path,
			str(retry.get("label", "gameplay module")),
			bool(retry.get("use_sub_threads", true))
		)
	for path_value in threaded_script_requests.keys():
		var path := str(path_value)
		var label := str(threaded_script_requests.get(path, "gameplay module"))
		_try_finish_threaded_script(path, label)
	return (
		not threaded_script_retry_requests.is_empty()
		or not threaded_script_requests.is_empty()
	)


func _try_finish_threaded_script(path: String, label: String) -> bool:
	var progress_values: Array = []
	var poll_started := BootTrace.begin()
	var status := ResourceLoader.load_threaded_get_status(path, progress_values)
	BootTrace.finish("boot.script.direct_status_poll." + path.get_file(), poll_started)
	match status:
		ResourceLoader.THREAD_LOAD_LOADED:
			threaded_script_requests.erase(path)
			threaded_script_request_subthread_flags.erase(path)
			var diagnostic_started := LoadingDiagnostic.begin()
			var get_started := BootTrace.begin()
			var resource: Resource = ResourceLoader.load_threaded_get(path)
			BootTrace.finish("boot.script.direct_terminal_get." + path.get_file(), get_started)
			LoadingDiagnostic.finish(6, diagnostic_started)
			if resource is Script:
				script_cache[path] = resource
			else:
				push_warning("Threaded %s script load did not return a Script: %s" % [label, path])
			return true
		ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			threaded_script_requests.erase(path)
			threaded_script_retry_requests[path] = {
				"label": label,
				"use_sub_threads": bool(
					threaded_script_request_subthread_flags.get(path, true)
				),
			}
			threaded_script_request_subthread_flags.erase(path)
			return false
		ResourceLoader.THREAD_LOAD_FAILED:
			threaded_script_requests.erase(path)
			threaded_script_request_subthread_flags.erase(path)
			push_warning("Threaded %s script load failed: %s" % [label, path])
			return true
	return false


func _adopt_boot_script(path: String, urgent: bool = false) -> bool:
	if not BootScriptQueue.is_ready(path, urgent):
		return false
	if BootScriptQueue.scripts.has(path):
		script_cache[path] = BootScriptQueue.scripts[path]
	return true


func create_ref_counted(path: String, label: String):
	var script = get_cached_script(path, label)
	if script == null:
		return null
	var started := BootTrace.begin()
	var instance: Object = script.new()
	BootTrace.finish("boot.script.main_instance_new." + path.get_file(), started)
	return instance


# Some owner scripts do most of their cold dependency initialization inside
# Script.new(). Keep that work off the loading animation's main frame, then
# expose request -> poll -> harvest as distinct calls. The worker only creates
# a detached RefCounted graph; it never touches the SceneTree.
func request_threaded_instance(path: String, label: String) -> bool:
	if get_cached_instance(path) != null:
		return true
	if threaded_instance_workers.has(path):
		return true
	var script: Variant = script_cache.get(path, null)
	if script == null:
		return false
	var worker := Thread.new()
	var start_error := worker.start(Callable(self, "_create_instance_on_worker").bind(script))
	if start_error != OK:
		push_warning("Failed to start threaded %s instance creation at %s" % [label, path])
		return false
	threaded_instance_workers[path] = worker
	threaded_instance_labels[path] = label
	return false


func is_threaded_instance_ready(path: String, label: String) -> bool:
	if get_cached_instance(path) != null:
		return true
	if not threaded_instance_workers.has(path):
		return false
	var worker_value: Variant = threaded_instance_workers[path]
	if not (worker_value is Thread):
		threaded_instance_workers.erase(path)
		threaded_instance_labels.erase(path)
		return false
	var worker := worker_value as Thread
	if worker.is_alive():
		return false
	var instance: Variant = worker.wait_to_finish()
	threaded_instance_workers.erase(path)
	threaded_instance_labels.erase(path)
	if typeof(instance) == TYPE_OBJECT and instance != null and is_instance_valid(instance):
		instance_cache[path] = instance
		return true
	push_warning("Threaded %s instance creation returned no live Object: %s" % [label, path])
	return true


func has_threaded_instance_in_flight(path: String = "") -> bool:
	if path != "":
		return threaded_instance_workers.has(path)
	return not threaded_instance_workers.is_empty()


func _create_instance_on_worker(script: Variant) -> Variant:
	return script.new() if script != null else null


func get_instance(path: String, label: String):
	if instance_cache.has(path):
		var cached_instance: Variant = instance_cache[path]
		if cached_instance == null:
			return null
		if typeof(cached_instance) == TYPE_OBJECT and is_instance_valid(cached_instance):
			return cached_instance
		instance_cache.erase(path)
	if threaded_instance_workers.has(path):
		if not is_threaded_instance_ready(path, label):
			return null
		return get_cached_instance(path)
	var instance = create_ref_counted(path, label)
	instance_cache[path] = instance
	return instance


func get_cached_instance(path: String):
	if not instance_cache.has(path):
		return null
	var cached_instance: Variant = instance_cache[path]
	if cached_instance == null:
		return null
	if typeof(cached_instance) == TYPE_OBJECT and is_instance_valid(cached_instance):
		return cached_instance
	instance_cache.erase(path)
	return null


func clear_instances() -> void:
	_finish_threaded_instances()
	instance_cache.clear()


func clear_all() -> void:
	boot_requested_paths.clear()
	_finish_threaded_instances()
	script_cache.clear()
	instance_cache.clear()
	threaded_script_requests.clear()
	threaded_script_retry_requests.clear()
	threaded_script_request_subthread_flags.clear()


func _finish_threaded_instances() -> void:
	for path_value in threaded_instance_workers.keys():
		var path := str(path_value)
		var worker_value: Variant = threaded_instance_workers.get(path, null)
		if worker_value is Thread:
			(worker_value as Thread).wait_to_finish()
	threaded_instance_workers.clear()
	threaded_instance_labels.clear()

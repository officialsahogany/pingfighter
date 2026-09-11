extends RefCounted

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const TRACE_ENV := "PINGFIGHTER_RESULT_TEXTURE_PREWARM_TRACE"

var _jobs: Array = []
var _current: Dictionary = {}
var _path: String = ""
var _active: bool = false
var _pending_specs: Array = []
var _pending_delay_frames: int = 0
var _pending_active: bool = false
var _before_first_score_key: String = ""
var _before_first_score_complete_key: String = ""
var _trace_enabled := (
	OS.get_environment(TRACE_ENV) == "1"
	or OS.get_environment("PINGFIGHTER_BATTLE_PERF_LOG") == "1"
	or FileAccess.file_exists("res://battle_perf_log.flag")
)
var _trace: Dictionary = {}


func is_threaded_prewarm_in_flight() -> bool:
	return _active


func begin_result_texture_prewarm(
	specs: Array,
	is_texture_spec_loaded: Callable,
	try_store_cached_texture_spec: Callable,
	phase: String = "explicit"
) -> void:
	_start_trace(phase)
	_pending_specs.clear()
	_pending_delay_frames = 0
	_pending_active = false
	_begin_result_texture_prewarm_now(
		specs,
		is_texture_spec_loaded,
		try_store_cached_texture_spec
	)


func queue_result_texture_prewarm(specs: Array, delay_frames: int = 1) -> void:
	_start_trace("score")
	_drain_result_texture_prewarm_thread()
	_jobs.clear()
	_clear_threaded_job()
	_pending_specs = specs.duplicate(true)
	_pending_delay_frames = max(0, delay_frames)
	_pending_active = true


func update_result_texture_prewarm(
	is_texture_spec_loaded: Callable,
	try_store_cached_texture_spec: Callable,
	store_texture_spec: Callable
) -> bool:
	if _pending_active:
		if _pending_delay_frames > 0:
			_pending_delay_frames -= 1
			_trace_count("delay_updates")
			return false
		var specs := _pending_specs.duplicate(true)
		_pending_specs.clear()
		_pending_active = false
		_begin_result_texture_prewarm_now(
			specs,
			is_texture_spec_loaded,
			try_store_cached_texture_spec
		)
	if not _active:
		return _jobs.is_empty() and not _pending_active

	var progress_values: Array = []
	var status_started := Time.get_ticks_usec() if _trace_enabled else 0
	var status := ResourceLoader.load_threaded_get_status(_path, progress_values)
	if _trace_enabled:
		_trace["status_max_usec"] = maxi(int(_trace["status_max_usec"]), Time.get_ticks_usec() - status_started)
	match status:
		ResourceLoader.THREAD_LOAD_LOADED:
			var started := Time.get_ticks_usec() if _trace_enabled else 0
			var resource := ResourceLoader.load_threaded_get(_path)
			var harvest_usec := Time.get_ticks_usec() - started if _trace_enabled else 0
			if _trace_enabled:
				_trace["jobs"].append({"path": _path, "harvest_usec": harvest_usec,
					"texture": resource is Texture2D})
			started = Time.get_ticks_usec() if _trace_enabled else 0
			_finish_result_texture_threaded_job(
				resource,
				store_texture_spec
			)
			if _trace_enabled:
				_trace["jobs"].back()["store_usec"] = Time.get_ticks_usec() - started
			_request_next_result_texture_prewarm_job(
				is_texture_spec_loaded,
				try_store_cached_texture_spec
			)
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_trace_count("failed_requests")
			_request_next_result_texture_prewarm_job(
				is_texture_spec_loaded,
				try_store_cached_texture_spec
			)
		_:
			_trace_count("waiting_updates")
	_complete_trace_if_idle()
	return not _active and _jobs.is_empty()


func has_result_texture_prewarm_work() -> bool:
	return _active or not _jobs.is_empty() or _pending_active


func prewarm_before_first_score_step(
	prewarm_key: String,
	specs: Array,
	is_texture_spec_loaded: Callable,
	try_store_cached_texture_spec: Callable,
	store_texture_spec: Callable
) -> bool:
	if not prewarm_key.is_empty() and _before_first_score_complete_key == prewarm_key:
		return true
	if _before_first_score_key != prewarm_key:
		_before_first_score_key = prewarm_key
		begin_result_texture_prewarm(
			specs,
			is_texture_spec_loaded,
			try_store_cached_texture_spec,
			"loading:" + prewarm_key
		)
	if not update_result_texture_prewarm(
		is_texture_spec_loaded,
		try_store_cached_texture_spec,
		store_texture_spec
	):
		return false
	_before_first_score_complete_key = prewarm_key
	_before_first_score_key = ""
	return true


func _begin_result_texture_prewarm_now(
	specs: Array,
	is_texture_spec_loaded: Callable,
	try_store_cached_texture_spec: Callable
) -> void:
	_drain_result_texture_prewarm_thread()
	_jobs.clear()
	_clear_threaded_job()

	var queued_paths: Dictionary = {}
	for spec_value in specs:
		if not (spec_value is Dictionary):
			continue
		var spec: Dictionary = spec_value
		if bool(is_texture_spec_loaded.call(spec)):
			_trace_count("spec_cache_hits")
			continue
		if bool(try_store_cached_texture_spec.call(spec)):
			_trace_count("project_cache_hits")
			continue
		var spec_path := str(spec.get("path", ""))
		if spec_path == "" or queued_paths.has(spec_path) or not _is_thread_loadable_texture_path(spec_path):
			continue
		queued_paths[spec_path] = true
		_jobs.append(spec)
	_request_next_result_texture_prewarm_job(
		is_texture_spec_loaded,
		try_store_cached_texture_spec
	)
	_complete_trace_if_idle()


func _request_next_result_texture_prewarm_job(
	is_texture_spec_loaded: Callable,
	try_store_cached_texture_spec: Callable
) -> void:
	_clear_threaded_job()
	while not _jobs.is_empty():
		var spec_value: Variant = _jobs.pop_front()
		if not (spec_value is Dictionary):
			continue
		var spec: Dictionary = spec_value
		if bool(is_texture_spec_loaded.call(spec)):
			_trace_count("spec_cache_hits")
			continue
		if bool(try_store_cached_texture_spec.call(spec)):
			_trace_count("project_cache_hits")
			continue
		var spec_path := str(spec.get("path", ""))
		if spec_path == "" or not _is_thread_loadable_texture_path(spec_path):
			continue
		var engine_cached := _trace_enabled and ResourceLoader.has_cached(spec_path)
		if engine_cached:
			_trace_count("engine_cached_requests")
		var request_started := Time.get_ticks_usec() if _trace_enabled else 0
		var request_error := ResourceLoader.load_threaded_request(spec_path, "Texture2D", true)
		if _trace_enabled:
			_trace["requests"].append({"path": spec_path, "engine_cached": engine_cached,
				"request_usec": Time.get_ticks_usec() - request_started, "error": request_error})
		if request_error == OK or request_error == ERR_BUSY:
			_trace_count("threaded_requests")
			_current = spec
			_path = spec_path
			_active = true
			return


func _finish_result_texture_threaded_job(resource: Resource, store_texture_spec: Callable) -> void:
	var texture := resource as Texture2D
	if texture == null:
		return
	var started := Time.get_ticks_usec() if _trace_enabled else 0
	ProjectResourceLoader.store_texture(_path, texture)
	if _trace_enabled:
		_trace["jobs"].back()["project_store_usec"] = Time.get_ticks_usec() - started
	started = Time.get_ticks_usec() if _trace_enabled else 0
	store_texture_spec.call(_current, texture)
	if _trace_enabled:
		_trace["jobs"].back()["spec_store_usec"] = Time.get_ticks_usec() - started


func _drain_result_texture_prewarm_thread() -> void:
	if not _active or _path == "":
		_clear_threaded_job()
		return
	var progress_values: Array = []
	var status := ResourceLoader.load_threaded_get_status(_path, progress_values)
	if status != ResourceLoader.THREAD_LOAD_FAILED and status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_get(_path)
	_clear_threaded_job()


func _clear_threaded_job() -> void:
	_active = false
	_current = {}
	_path = ""


func _is_thread_loadable_texture_path(path: String) -> bool:
	return ProjectResourceLoader.can_thread_load_texture(path)


func get_diagnostics() -> Dictionary:
	return _trace.duplicate(true)


func _start_trace(phase: String) -> void:
	if not _trace_enabled:
		return
	_trace = {"phase": phase, "frame": Engine.get_process_frames(), "complete": false,
		"spec_cache_hits": 0, "project_cache_hits": 0, "engine_cached_requests": 0,
		"threaded_requests": 0, "delay_updates": 0, "waiting_updates": 0,
		"failed_requests": 0, "status_max_usec": 0, "requests": [], "jobs": []}


func _trace_count(key: String) -> void:
	if _trace_enabled and not _trace.is_empty():
		_trace[key] = int(_trace.get(key, 0)) + 1


func _complete_trace_if_idle() -> void:
	if not _trace_enabled or _trace.is_empty() or bool(_trace["complete"]) or has_result_texture_prewarm_work():
		return
	_trace["complete"] = true
	_trace["completed_frame"] = Engine.get_process_frames()
	# Emit outside the measured result_texture_prewarm callback. These are CPU
	# handoff/cache receipts, not a claim about OS cache or GPU residency.
	_print_trace.call_deferred(_trace.duplicate(true))


func _print_trace(snapshot: Dictionary) -> void:
	print("[ResultTexturePrewarm] " + JSON.stringify(snapshot))

extends RefCounted

const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const FRAME_BUDGET_USEC := 8000
const SLICE_BUDGET_USEC := 2000
const TEXTURE_DEADLINE_MSEC := 1800
# Required stage art outlives disk contention, but a wedged worker must never
# hold the loading bar forever (the 81/86/92% plateaus). Same 30s long tier
# the loader documents for opt-in callers.
const REQUIRED_TEXTURE_DEADLINE_MSEC := 30000
const REVERSE_ENV := "L1_DISABLE_PREWARM_SLICING"
const CLEANUP_REVERSE_ENV := "L1_DISABLE_LOADING_TASK_CLEANUP"

# Main-thread registry owns tasks, never their cursor/scene. A worker error can
# skip the deferred callback; teardown must still be able to join that task.
static var _active_tasks: Dictionary = {}
static var _shutting_down := false

var _started_by_path: Dictionary = {}
var _results: Dictionary = {}
var _metadata: Dictionary = {}
var detail := "idle"


class TextureMetadata:
	extends RefCounted
	var path := ""
	var task_id := -1
	var ready := false
	var loadable := false
	var work_owner: RefCounted
	var work: Callable
	# Keep no strong reference back to the cursor: its PREDELETE must run even
	# if a worker's script error prevents it from scheduling this callback.
	var collect: Callable
	var _cancel_mutex := Mutex.new()
	var _cancelled := false

	func cancel() -> void:
		_cancel_mutex.lock()
		_cancelled = true
		_cancel_mutex.unlock()

	func is_cancelled() -> bool:
		_cancel_mutex.lock()
		var value := _cancelled
		_cancel_mutex.unlock()
		return value

	func run() -> void:
		# Read-only metadata; no scene access or shared cache writes.
		if is_cancelled():
			return
		if work.is_valid():
			work.call()
		else:
			loadable = Loader.can_thread_load_texture(path)
		if not is_cancelled():
			collect.call_deferred()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_cancel_jobs(_metadata.values())


static func cleanup_enabled() -> bool:
	return OS.get_environment(CLEANUP_REVERSE_ENV) != "1"


func cancel_and_wait() -> void:
	_cancel_jobs(_metadata.values())


static func _cancel_jobs(jobs: Array) -> void:
	if not cleanup_enabled():
		return
	for job: TextureMetadata in jobs:
		job.cancel()
	for job: TextureMetadata in jobs:
		_join_task(job)


static func cancel_all_and_wait() -> void:
	_cancel_jobs(_active_tasks.values())


static func begin_shutdown() -> void:
	if cleanup_enabled():
		_shutting_down = true
		cancel_all_and_wait()


static func active_task_count() -> int:
	return _active_tasks.size()


static func _join_task(job: TextureMetadata) -> void:
	if job.ready:
		return
	# Only completed jobs reach this from a loading frame. Teardown explicitly
	# joins in-flight read-only work before releasing its script/store owner.
	WorkerThreadPool.wait_for_task_completion(job.task_id)
	_active_tasks.erase(job.task_id)
	job.ready = true
	job.collect = Callable()
	job.work = Callable()
	job.work_owner = null


static func slicing_enabled() -> bool:
	return OS.get_environment(REVERSE_ENV) != "1"


static func deadline_usec() -> int:
	return Time.get_ticks_usec() + SLICE_BUDGET_USEC if slicing_enabled() else 0


static func has_time(deadline: int) -> bool:
	return deadline == 0 or Time.get_ticks_usec() < deadline


func texture_step(path: String, wait_for_completion: bool = false) -> bool:
	detail = "texture." + path.get_file().get_basename()
	if _shutting_down:
		_results[path] = null
		return true
	if not path.get_extension().to_lower() in ["png", "jpg", "jpeg", "webp", "svg", "bmp", "tga", "ctex"]:
		_results[path] = null
		return true
	if _results.has(path):
		return true
	if not slicing_enabled():
		_results[path] = Loader.load_texture(path)
		return true
	if not _started_by_path.has(path):
		# Already-warm imports need neither a worker nor filesystem admission.
		# An outstanding same-path owner still closes through its terminal get.
		if Loader._threaded_texture_prewarm_path != path and not Loader._threaded_texture_batch_requests.has(path):
			var cached := Loader.get_cached_texture(path)
			if cached != null:
				_results[path] = cached
				detail += ".cached"
				return true
		_started_by_path[path] = Time.get_ticks_msec()
		var job := TextureMetadata.new()
		job.path = path
		job.collect = Callable(self, "_collect_metadata").bind(job)
		_metadata[path] = job
		job.task_id = WorkerThreadPool.add_task(job.run, false, "L1 texture metadata")
		_active_tasks[job.task_id] = job
		return false
	var metadata: TextureMetadata = _metadata[path]
	if not metadata.ready and WorkerThreadPool.is_task_completed(metadata.task_id):
		_collect_metadata(metadata)
	var deadline_msec := REQUIRED_TEXTURE_DEADLINE_MSEC if wait_for_completion else TEXTURE_DEADLINE_MSEC
	if not metadata.ready:
		detail += ".metadata_wait"
		return _expired(path, deadline_msec)
	if not metadata.loadable:
		_results[path] = null
		return true
	# GRT-005: this caller never drains an in-flight owner (including its own).
	# A finite failure uses the consumer's existing null/procedural fallback.
	var result := Loader.prewarm_texture_threaded_step(
		path, "", "", deadline_msec, 0, false, true, false, true, true
	)
	detail += "." + str(result.get("phase", "poll"))
	if bool(result.get("done", false)):
		_results[path] = result.get("texture", null)
		return true
	# Required stage art waits without blocking; a slow valid import must not
	# become the missing-art fallback merely because the disk is contended.
	# Missing metadata / terminal failures still use the existing null contract.
	return _expired(path, deadline_msec)


func _collect_metadata(job: TextureMetadata) -> void:
	if job.ready:
		return
	# The task can queue this immediately before WorkerThreadPool marks it done.
	# Normal collection polls the main queue and joins only after completion.
	# Teardown has a separate cancellation/join path if no callback runs again.
	if not WorkerThreadPool.is_task_completed(job.task_id):
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null:
			tree.process_frame.connect(job.collect, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
		else:
			job.collect.call_deferred()
		return
	_join_task(job)


func _expired(path: String, deadline_msec: int) -> bool:
	if Time.get_ticks_msec() - int(_started_by_path[path]) >= deadline_msec:
		_results[path] = null
		Loader.discard_threaded_texture_result(path)
		print("[LoadingPrewarmFallback] path=%s deadline_msec=%d" % [path, deadline_msec])
		return true
	return false


func texture(path: String) -> Texture2D:
	return _results.get(path, null) as Texture2D


func has_result(path: String) -> bool:
	return _results.has(path)


func read_step(key: String, read_owner: RefCounted, read: Callable) -> bool:
	# Critical small save reads retain their detached store until collection.
	# Unlike optional textures, they must finish before publishing a gold value.
	# The caller never touches that store while the worker is alive.
	detail = "read." + key.get_file()
	if _shutting_down:
		return true
	if not _metadata.has(key):
		var job := TextureMetadata.new()
		job.work_owner = read_owner
		job.work = read
		job.collect = Callable(self, "_collect_metadata").bind(job)
		_metadata[key] = job
		job.task_id = WorkerThreadPool.add_task(job.run, false, "L1 loading read")
		_active_tasks[job.task_id] = job
		return false
	var job: TextureMetadata = _metadata[key]
	if not job.ready and WorkerThreadPool.is_task_completed(job.task_id):
		_collect_metadata(job)
	return job.ready

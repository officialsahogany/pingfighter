extends RefCounted

const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const FRAME_BUDGET_USEC := 8000
const SLICE_BUDGET_USEC := 2000
const TEXTURE_DEADLINE_MSEC := 1800
const REVERSE_ENV := "L1_DISABLE_PREWARM_SLICING"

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
	# Method Callables hold an ObjectID, not a strong RefCounted owner.
	var collector_owner: RefCounted
	var collect: Callable

	func run() -> void:
		# Read-only metadata; no scene access or shared cache writes.
		if work.is_valid():
			work.call()
		else:
			loadable = Loader.can_thread_load_texture(path)
		collect.call_deferred()


static func slicing_enabled() -> bool:
	return OS.get_environment(REVERSE_ENV) != "1"


static func deadline_usec() -> int:
	return Time.get_ticks_usec() + SLICE_BUDGET_USEC if slicing_enabled() else 0


static func has_time(deadline: int) -> bool:
	return deadline == 0 or Time.get_ticks_usec() < deadline


func texture_step(path: String) -> bool:
	detail = "texture." + path.get_file().get_basename()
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
		job.collector_owner = self
		job.collect = Callable(self, "_collect_metadata").bind(job)
		_metadata[path] = job
		job.task_id = WorkerThreadPool.add_task(job.run, false, "L1 texture metadata")
		return false
	var metadata: TextureMetadata = _metadata[path]
	if not metadata.ready and WorkerThreadPool.is_task_completed(metadata.task_id):
		_collect_metadata(metadata)
	if not metadata.ready:
		detail += ".metadata_wait"
		return _expired(path)
	if not metadata.loadable:
		_results[path] = null
		return true
	# GRT-005: this caller never drains an in-flight owner (including its own).
	# A finite failure uses the consumer's existing null/procedural fallback.
	var result := Loader.prewarm_texture_threaded_step(
		path, "", "", TEXTURE_DEADLINE_MSEC, 0, false, true, false, true, true
	)
	detail += "." + str(result.get("phase", "poll"))
	if bool(result.get("done", false)):
		_results[path] = result.get("texture", null)
		return true
	return _expired(path)


func _collect_metadata(job: TextureMetadata) -> void:
	if job.ready:
		return
	# The task can queue this immediately before WorkerThreadPool marks it done.
	# Poll on the main queue and join only after completion; cancellation leaves
	# this retained callback responsible for collection, never a blocking drain.
	if not WorkerThreadPool.is_task_completed(job.task_id):
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null:
			tree.process_frame.connect(job.collect, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
		else:
			job.collect.call_deferred()
		return
	WorkerThreadPool.wait_for_task_completion(job.task_id)
	job.ready = true
	job.collect = Callable()
	job.collector_owner = null
	job.work = Callable()
	job.work_owner = null


func _expired(path: String) -> bool:
	if Time.get_ticks_msec() - int(_started_by_path[path]) >= TEXTURE_DEADLINE_MSEC:
		_results[path] = null
		Loader.discard_threaded_texture_result(path)
		print("[LoadingPrewarmFallback] path=%s deadline_msec=%d" % [path, TEXTURE_DEADLINE_MSEC])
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
	if not _metadata.has(key):
		var job := TextureMetadata.new()
		job.work_owner = read_owner
		job.work = read
		job.collector_owner = self
		job.collect = Callable(self, "_collect_metadata").bind(job)
		_metadata[key] = job
		job.task_id = WorkerThreadPool.add_task(job.run, false, "L1 loading read")
		return false
	var job: TextureMetadata = _metadata[key]
	if not job.ready and WorkerThreadPool.is_task_completed(job.task_id):
		_collect_metadata(job)
	return job.ready

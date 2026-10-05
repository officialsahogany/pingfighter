extends RefCounted

const FBootTrace := preload("res://scripts/core/stutter_f_boot_phase_diagnostics.gd")

const BOOT_AUDIO_MAX_IN_FLIGHT := 8
static var boot_audio_jobs: Dictionary = {}
static var boot_audio_pending: Array[String] = []
static var boot_audio_in_flight: Dictionary = {}
static var boot_audio_submitting := false
static var boot_audio_confirmed_frame := 0
static var boot_audio_peak := 0
static var _f_texture_step_diagnostic := OS.get_environment("STUTTER_F_TEXTURE_STEP_DIAGNOSTIC") == "1"
static var _f_owned_texture_validation_reverse := OS.get_environment("STUTTER_F_OWNED_TEXTURE_VALIDATION_REVERSE") == "1"
static var _f_texture_step_diagnostic_counts: Dictionary = {}


static func begin_boot_audio_requests(paths: Array[String]) -> void:
	if boot_audio_pending.is_empty() and boot_audio_in_flight.is_empty():
		boot_audio_jobs.clear()
		boot_audio_peak = 0
	boot_audio_confirmed_frame = Engine.get_process_frames()
	for path in paths:
		if path.is_empty() or boot_audio_jobs.has(path):
			continue
		boot_audio_jobs[path] = {"queued_frame": 0, "submitted_frame": -1, "completed_frame": -1,
			"entry_frame": boot_audio_confirmed_frame, "terminal_gets": 0}
		boot_audio_pending.append(path)


static func pump_boot_audio_requests() -> void:
	_pump_boot_audio_terminal_batch()
	for path_value in boot_audio_in_flight.keys():
		var path := str(path_value)
		if bool(poll_audio_stream_threaded_batch(path).get("done", false)):
			boot_audio_in_flight.erase(path)
			boot_audio_jobs[path]["completed_frame"] = Engine.get_process_frames() - int(boot_audio_jobs[path]["entry_frame"])
	while boot_audio_in_flight.size() < BOOT_AUDIO_MAX_IN_FLIGHT and not boot_audio_pending.is_empty():
		var path: String = boot_audio_pending.pop_front()
		boot_audio_jobs[path]["admitted_frame"] = Engine.get_process_frames() - int(boot_audio_jobs[path]["entry_frame"])
		boot_audio_submitting = true
		var result := request_audio_stream_threaded_batch(path)
		boot_audio_submitting = false
		if bool(result.get("done", false)):
			boot_audio_jobs[path]["completed_frame"] = Engine.get_process_frames() - int(boot_audio_jobs[path]["entry_frame"])
			boot_audio_jobs[path]["cache_hit"] = true
		else:
			boot_audio_jobs[path]["submitted_frame"] = boot_audio_jobs[path]["admitted_frame"]
			boot_audio_in_flight[path] = true
			boot_audio_peak = maxi(boot_audio_peak, boot_audio_in_flight.size())


static func get_boot_audio_snapshot() -> Dictionary:
	return {"jobs": boot_audio_jobs.duplicate(true), "peak": boot_audio_peak,
		"pending": boot_audio_pending.size(), "in_flight": boot_audio_in_flight.size()}


static func _pump_boot_audio_terminal_batch() -> void:
	if _threaded_resource_harvest_kind == HARVEST_KIND_BOOT_AUDIO_BATCH:
		var result := _poll_threaded_resource_harvest(_threaded_resource_harvest_path, HARVEST_KIND_BOOT_AUDIO_BATCH)
		if bool(result.get("done", false)):
			_store_boot_audio_batch_harvest(result.get("resource", {}))
		return
	if _threaded_resource_harvest_path != "" or OS.has_environment("STUTTER_H_REV1_DISABLE_AUDIO_HARVEST_BATCH_FIXTURE"):
		return
	var ready: Array[String] = []
	for path_value in boot_audio_in_flight:
		var path := str(path_value)
		if _threaded_audio_batch_requests.has(path) and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
			ready.append(path)
	if not ready.is_empty():
		_start_threaded_resource_harvest_batch(ready, HARVEST_KIND_BOOT_AUDIO_BATCH)


static func _store_boot_audio_batch_harvest(harvested: Variant) -> void:
	if not (harvested is Dictionary):
		return
	var intake_issues: Dictionary = harvested.get("intake_issues", {})
	harvested = harvested.get("resources", harvested)
	for path in harvested:
		_threaded_audio_batch_requests.erase(path)
		if boot_audio_jobs.has(path):
			boot_audio_jobs[path]["terminal_gets"] += 1
			boot_audio_jobs[path]["intake_issue"] = str(intake_issues.get(path, ""))
		if harvested[path] is AudioStream:
			store_audio_stream(path, harvested[path])

const LoadingDiagnostic := preload("res://scripts/core/stutter_g_loading_diagnostics.gd")

static var _texture_cache: Dictionary = {}
static var _audio_cache: Dictionary = {}
static var _font_cache: Dictionary = {}
static var _threaded_texture_prewarm_path: String = ""
static var _threaded_texture_prewarm_started_msec: int = 0
static var _threaded_texture_prewarm_poll_count: int = 0
static var _threaded_texture_prewarm_stale_warning_sent: bool = false
static var _threaded_texture_batch_requests: Dictionary = {}
static var _failed_threaded_texture_batch_paths: Dictionary = {}
static var _boot_texture_batch_depth := 0
static var boot_texture_request_paths: Dictionary = {}
const BOOT_TEXTURE_BATCH_LIMIT := 8
const BOOT_TEXTURE_SIZED_BATCH_LIMIT := 24
const BOOT_TEXTURE_STORAGE_BUDGET := 64 * 1024 * 1024
static var _boot_texture_storage_sizes: Dictionary = {}
static var _boot_texture_group_request_done: Dictionary = {}
static var _boot_texture_peak_requests := 0
static var _boot_texture_peak_storage := 0
const BOOT_TEXTURE_BATCH_REVERSE_FIXTURE_ENV := "STUTTER_H_DISABLE_TEXTURE_BATCH_FIXTURE"
static var _threaded_texture_wait_started_msec_by_path: Dictionary = {}
static var _threaded_texture_wait_poll_count_by_path: Dictionary = {}
static var _detached_threaded_texture_paths: Dictionary = {}
static var _force_threaded_texture_prewarm_in_progress_for_tests: bool = false
static var _threaded_audio_prewarm_path: String = ""
static var _threaded_audio_prewarm_started_msec: int = 0
static var _threaded_audio_prewarm_poll_count: int = 0
static var _threaded_audio_batch_requests: Dictionary = {}
static var _warned_paths: Dictionary = {}
static var _threaded_resource_harvest_worker: Thread = null
static var _threaded_resource_harvest_path := ""
static var _threaded_resource_harvest_paths: Array[String] = []
static var _threaded_resource_harvest_kind := ""
static var _threaded_resource_harvest_worker_allocations := 0
static var _threaded_resource_harvest_start_count := 0
static var _threaded_resource_harvest_finish_count := 0


class ThreadedResourceHarvester:
	extends RefCounted

	func harvest(path: String) -> Resource:
		var started := LoadingDiagnostic.begin()
		var resource := ResourceLoader.load_threaded_get(path)
		LoadingDiagnostic.finish(1, started, true, 0, path)
		return resource

	func harvest_batch(paths: Array[String], audio_intake: Callable = Callable()) -> Dictionary:
		var harvested: Dictionary = {}
		var intake_issues: Dictionary = {}
		for path in paths:
			var started := LoadingDiagnostic.begin()
			harvested[path] = ResourceLoader.load_threaded_get(path)
			LoadingDiagnostic.finish(1, started, true, 0, path)
			if audio_intake.is_valid():
				started = LoadingDiagnostic.begin()
				intake_issues[path] = str(audio_intake.call(path))
				LoadingDiagnostic.finish(LoadingDiagnostic.Phase.AUDIO_INTAKE, started, true, 0, path)
		if audio_intake.is_valid():
			return {"resources": harvested, "intake_issues": intake_issues}
		return harvested


static var _threaded_resource_harvester: Object = ThreadedResourceHarvester.new()

const HARVEST_KIND_TEXTURE := "texture"
const HARVEST_KIND_TEXTURE_BATCH := "texture_batch"
const HARVEST_KIND_AUDIO := "audio"
const HARVEST_KIND_AUDIO_BATCH := "audio_batch"
const HARVEST_KIND_BOOT_AUDIO_BATCH := "boot_audio_batch"

const THREADED_TEXTURE_PREWARM_STALE_WARNING_MSEC := 15000
# Hard upper bound: a threaded load that never reaches LOADED/FAILED (stuck
# status or evicted request) is abandoned at this bound and normally resolved
# synchronously. Live presentation callers can explicitly forbid that fallback;
# they keep their previous plate until completion or teardown instead of hitching.
# A different path blocked behind the shared slot uses its own
# wait clock and may resolve itself synchronously; it must not drain the slot
# owner's in-progress worker on the caller's timeout.
#
# This DEFAULT is intentionally short. Every shipped caller runs behind a
# loading / stage-transition / acquisition-cinematic screen where the caller
# blocks the visible progress bar on done == true. There, a stuck threaded
# load just freezes the bar (the 81% / 86% / 92% plateaus players reported),
# while a sub-2s sync fallback is invisible behind the same screen. So a short
# bound + fast sync recovery is correct for the loading path. A long
# "keep slow-but-progressing loads threaded" behavior (warn tier above, then
# bail near 30s) is OPT-IN only -- pass an explicit larger max_msec / max_polls
# from a genuine live-gameplay caller that would rather defer art than hitch
# the main thread. Do NOT raise this default to suit one such caller; it
# silently regresses every loading-screen prewarm back into multi-minute
# plateaus. See AGENTS.md "Bounded threaded texture prewarm".
const THREADED_TEXTURE_PREWARM_MAX_MSEC := 1800
const THREADED_TEXTURE_PREWARM_MAX_POLLS := 240
const THREADED_AUDIO_PREWARM_MAX_MSEC := 1800
const THREADED_AUDIO_PREWARM_MAX_POLLS := 240
const THREADED_TEXTURE_BATCH_HARVEST_BUDGET_USEC := 2500
const THREADED_TEXTURE_BATCH_HARVEST_REVERSE_FIXTURE_ENV := (
	"STUTTER_E_REV1_DISABLE_BATCH_HARVEST_FIXTURE"
)


# True while either shared threaded prewarm slot (texture or audio) has a load
# in flight. Frame-budgeted warmup batching must yield the frame instead of
# re-polling within the same frame: the bounded-fallback counters above assume
# ~1 poll per frame, so same-frame spin-polling would hit MAX_POLLS early and
# demote a healthy threaded load to a synchronous main-thread fallback.
static func has_threaded_prewarm_in_flight() -> bool:
	return (
		_threaded_texture_prewarm_path != ""
		or not _threaded_texture_batch_requests.is_empty()
		or _threaded_audio_prewarm_path != ""
		or not _threaded_audio_batch_requests.is_empty()
		or _threaded_resource_harvest_path != ""
	)


# Resolves the shared texture slot WITHOUT becoming a new owner: if the
# in-flight load already finished (or failed), harvest/clear it now. Callers
# that gate frame batching on has_threaded_prewarm_in_flight() should run this
# once per frame first, so a slot orphaned by a caller that will never poll
# again (e.g. the menu-idle entry prewarmer after a scene change) frees on the
# first frame instead of throttling the whole loading batch until a cross-path
# poll expires it.
static func try_resolve_finished_threaded_prewarm(
	harvest_budget_usec: int = THREADED_TEXTURE_BATCH_HARVEST_BUDGET_USEC
) -> void:
	poll_detached_threaded_texture_results()
	_poll_threaded_texture_batch_results(harvest_budget_usec)
	if _threaded_texture_prewarm_path == "":
		return
	if _force_threaded_texture_prewarm_in_progress_for_tests:
		return
	if (
		_threaded_resource_harvest_kind == HARVEST_KIND_TEXTURE
		and _threaded_resource_harvest_path == _threaded_texture_prewarm_path
	):
		_poll_threaded_texture_harvest(_threaded_texture_prewarm_path)
		return
	var progress_values: Array = []
	var status := ResourceLoader.load_threaded_get_status(_threaded_texture_prewarm_path, progress_values)
	match status:
		ResourceLoader.THREAD_LOAD_LOADED:
			# This is the confirmed loading-owner/orphan cleanup boundary. GRT-005
			# requires a terminal request to store and free the shared slot in this
			# call; only the explicit boot prewarm step below defers GPU harvest.
			var path := _threaded_texture_prewarm_path
			var diagnostic_started := LoadingDiagnostic.begin()
			var resource: Resource = ResourceLoader.load_threaded_get(path)
			LoadingDiagnostic.finish(0, diagnostic_started)
			_threaded_texture_batch_requests.erase(path)
			var texture := resource as Texture2D
			if texture != null:
				store_texture(path, texture)
			_clear_threaded_texture_prewarm()
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_clear_threaded_texture_prewarm()


static func load_texture(path: String, missing_warning: String = "", failed_warning: String = "") -> Texture2D:
	_trace_boot_texture_request(path)
	if _texture_cache.has(path):
		var cached_texture: Variant = _texture_cache[path]
		if cached_texture is Texture2D:
			return cached_texture
		_texture_cache.erase(path)

	var cached_resource: Texture2D = _get_resource_loader_texture(path)
	if cached_resource != null:
		_texture_cache[path] = cached_resource
		return cached_resource

	# Prefer regenerated source files over imported cache artifacts; stale
	# remaps can survive after asset replacement.
	var raw_exists: bool = FileAccess.file_exists(path)
	if raw_exists:
		var image := Image.load_from_file(ProjectSettings.globalize_path(path))
		if image != null and not image.is_empty():
			var diagnostic_started := LoadingDiagnostic.begin()
			var raw_texture: Texture2D = ImageTexture.create_from_image(image)
			LoadingDiagnostic.finish(3, diagnostic_started)
			if not ResourceLoader.has_cached(path):
				raw_texture.resource_path = path
			_texture_cache[path] = raw_texture
			return raw_texture

	var imported_exists: bool = _can_load_imported_resource(path)
	var resource_exists: bool = ResourceLoader.exists(path, "Texture2D")
	if imported_exists or resource_exists:
		var texture_resource: Resource = ResourceLoader.load(path)
		if texture_resource is Texture2D:
			_texture_cache[path] = texture_resource
			return texture_resource

	if not raw_exists and not imported_exists and not resource_exists:
		_push_path_warning(missing_warning, path)
	else:
		_push_path_warning(failed_warning, path)
	return null


static func load_imported_texture(path: String, missing_warning: String = "", failed_warning: String = "") -> Texture2D:
	_trace_boot_texture_request(path)
	if _texture_cache.has(path):
		var cached_texture: Variant = _texture_cache[path]
		if cached_texture is Texture2D:
			return cached_texture
		_texture_cache.erase(path)

	var imported_exists: bool = _can_load_imported_resource(path)
	if imported_exists:
		var texture_resource: Resource = ResourceLoader.load(path)
		if texture_resource is Texture2D:
			_texture_cache[path] = texture_resource
			return texture_resource

	return load_texture(path, missing_warning, failed_warning)


static func get_cached_texture(path: String) -> Texture2D:
	if not _texture_cache.has(path):
		return null
	var cached_texture: Variant = _texture_cache[path]
	if cached_texture is Texture2D:
		return cached_texture
	_texture_cache.erase(path)
	return null


static func store_texture(path: String, texture: Texture2D) -> void:
	if path == "" or texture == null:
		return
	var diagnostic_started := LoadingDiagnostic.begin()
	if texture.resource_path == "":
		texture.resource_path = path
	_texture_cache[path] = texture
	# A cache store by a foreign consumer is not a terminal get for our owner.
	if diagnostic_started > 0:
		# Metadata estimate only: never read pixels or claim GPU transfer bytes.
		var rgba8_base_bytes := texture.get_width() * texture.get_height() * 4
		LoadingDiagnostic.finish(2, diagnostic_started, false, rgba8_base_bytes, path)


# Confirmed battle-entry presentation can issue a bounded set of independent
# texture requests before the battle scene takes ownership. The ordinary
# prewarm APIs still harvest in plan order; this only overlaps worker I/O.
static func request_texture_threaded_batch(path: String) -> Dictionary:
	_trace_boot_texture_request(path)
	if path == "":
		return {"done": true}
	if _threaded_texture_batch_requests.has(path) or _threaded_texture_prewarm_path == path:
		return {"done": false}
	if _failed_threaded_texture_batch_paths.has(path):
		return {"done": true, "request_error": ERR_CANT_OPEN}
	if get_cached_texture(path) != null or _get_resource_loader_texture(path) != null:
		return {"done": true}
	var metadata_started := FBootTrace.begin()
	var loadable := _is_thread_loadable_texture_path(path)
	FBootTrace.finish("boot.texture_request.disk_metadata." + path.get_file(), metadata_started)
	if not loadable:
		return {"done": true}
	metadata_started = FBootTrace.begin()
	var admitted := _has_boot_texture_admission(path)
	FBootTrace.finish("boot.texture_request.storage_admission." + path.get_file(), metadata_started)
	if not admitted:
		return {"done": false, "phase": "batch_capacity_wait"}
	var request_started := FBootTrace.begin()
	var request_error := ResourceLoader.load_threaded_request(path, "Texture2D", true)
	FBootTrace.finish("boot.texture_request.native_request." + path.get_file(), request_started)
	if request_error != OK and request_error != ERR_BUSY:
		return {"done": true, "request_error": request_error}
	_threaded_texture_batch_requests[path] = true
	if LoadingDiagnostic.enabled:
		_boot_texture_peak_requests = maxi(_boot_texture_peak_requests, _threaded_texture_batch_requests.size())
		var storage := 0
		for requested_path in _threaded_texture_batch_requests:
			storage += _boot_texture_storage_size(str(requested_path))
		_boot_texture_peak_storage = maxi(_boot_texture_peak_storage, storage)
	return {"done": false}


static func get_boot_wait_diagnostics() -> Dictionary:
	var texture_loading: Array[String] = []
	var texture_ready: Array[String] = []
	for path in _threaded_texture_batch_requests:
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
			texture_ready.append(str(path))
		else:
			texture_loading.append(str(path))
	return {"texture_engine_pending": texture_loading, "texture_terminal_ready": texture_ready,
		"terminal_worker_kind": _threaded_resource_harvest_kind,
		"terminal_worker_path": _threaded_resource_harvest_path,
		"audio_engine_requests": boot_audio_in_flight.size(),
		"texture_peak_requests": _boot_texture_peak_requests,
		"texture_peak_storage_bytes": _boot_texture_peak_storage}


static func _has_boot_texture_admission(path: String) -> bool:
	if OS.has_environment("STUTTER_H_REV2_DISABLE_SIZED_TEXTURES_FIXTURE"):
		return _threaded_texture_batch_requests.size() < BOOT_TEXTURE_BATCH_LIMIT
	if _threaded_texture_batch_requests.size() >= BOOT_TEXTURE_SIZED_BATCH_LIMIT:
		return false
	var storage_bytes := _boot_texture_storage_size(path)
	for requested_path in _threaded_texture_batch_requests:
		storage_bytes += _boot_texture_storage_size(str(requested_path))
	# One oversized resource must still make progress. Storage bytes bound the
	# admission window; they are explicitly not a decoded RAM/VRAM estimate.
	return _threaded_texture_batch_requests.is_empty() or storage_bytes <= BOOT_TEXTURE_STORAGE_BUDGET


static func _boot_texture_storage_size(path: String) -> int:
	if _boot_texture_storage_sizes.has(path):
		return int(_boot_texture_storage_sizes[path])
	var import_config := ConfigFile.new()
	var storage_bytes := 8 * 1024 * 1024
	if import_config.load(path + ".import") == OK:
		var imported_path := str(import_config.get_value("remap", "path", ""))
		if imported_path.is_empty():
			var destinations: Variant = import_config.get_value("deps", "dest_files", [])
			if not destinations.is_empty():
				imported_path = str(destinations[0])
		var file := FileAccess.open(imported_path, FileAccess.READ) if not imported_path.is_empty() else null
		if file != null:
			storage_bytes = maxi(1, file.get_length())
	_boot_texture_storage_sizes[path] = storage_bytes
	return storage_bytes


static func request_texture_group_threaded(paths: Array) -> void:
	# Only metadata is sorted. Each consumer retains its original harvest order.
	var deadline := Time.get_ticks_usec() + 8000
	var ordered: Array[String] = []
	for path_value in paths:
		var path := str(path_value)
		if _texture_cache.has(path) or _threaded_texture_batch_requests.has(path) or _failed_threaded_texture_batch_paths.has(path) or _boot_texture_group_request_done.has(path):
			continue
		_boot_texture_storage_size(path)
		ordered.append(path)
		if Time.get_ticks_usec() >= deadline:
			break
	ordered.sort_custom(func(a: Variant, b: Variant) -> bool:
		return _boot_texture_storage_size(str(a)) > _boot_texture_storage_size(str(b)))
	for path in ordered:
		var result := request_texture_threaded_batch(str(path))
		if bool(result.get("done", false)):
			_boot_texture_group_request_done[path] = true
		if Time.get_ticks_usec() >= deadline:
			break


static func begin_boot_texture_batch() -> void:
	_boot_texture_batch_depth += 1


static func _trace_boot_texture_request(path: String) -> void:
	if _boot_texture_batch_depth > 0 and LoadingDiagnostic.enabled and path != "":
		boot_texture_request_paths[path] = true


static func end_boot_texture_batch() -> void:
	_boot_texture_batch_depth = maxi(0, _boot_texture_batch_depth - 1)


static func is_boot_texture_batch_enabled() -> bool:
	return _boot_texture_batch_depth > 0 and not OS.has_environment(BOOT_TEXTURE_BATCH_REVERSE_FIXTURE_ENV)


static func is_texture_batch_requested(path: String) -> bool:
	return _threaded_texture_batch_requests.has(path)


static func get_threaded_texture_batch_request_count() -> int:
	return _threaded_texture_batch_requests.size()


static func _poll_threaded_texture_batch_results(
	harvest_budget_usec: int = THREADED_TEXTURE_BATCH_HARVEST_BUDGET_USEC
) -> void:
	var deadline_usec := Time.get_ticks_usec() + maxi(0, harvest_budget_usec)
	if (
		_threaded_resource_harvest_kind == HARVEST_KIND_TEXTURE_BATCH
		and _threaded_resource_harvest_path != ""
	):
		var active_path := _threaded_resource_harvest_path
		var result := _poll_threaded_resource_harvest(active_path, HARVEST_KIND_TEXTURE_BATCH)
		if not bool(result.get("done", false)):
			return
		var harvested: Variant = result.get("resource", {})
		if harvested is Dictionary:
			_store_threaded_texture_batch_harvest(harvested)
		else:
			_threaded_texture_batch_requests.erase(active_path)
			if harvested is Texture2D:
				store_texture(active_path, harvested)
		# Give ready audio a turn after a texture batch; neither resource class
		# should monopolize the reusable terminal-get worker for hundreds of frames.
		_pump_boot_audio_terminal_batch()
	if _threaded_resource_harvest_path != "":
		return
	# Status checks are cheap: scan the entire request set with no item-count
	# ceiling. Only the terminal GPU/resource harvest is admitted by the frame
	# deadline, and every already-ready path admitted together is drained by one
	# retained worker instead of costing one rendered frame apiece.
	var ready_paths: Array[String] = []
	for path_value in _threaded_texture_batch_requests.keys():
		var path := str(path_value)
		# The ordered boot owner wins once it adopts a request. Let its ordinary
		# texture harvest close that path instead of racing a second get() through
		# the background batch harvester.
		if path == _threaded_texture_prewarm_path:
			continue
		# Never bypass the terminal harvest because somebody filled the cache.
		var progress_values: Array = []
		var status := ResourceLoader.load_threaded_get_status(path, progress_values)
		match status:
			ResourceLoader.THREAD_LOAD_LOADED:
				if OS.has_environment(THREADED_TEXTURE_BATCH_HARVEST_REVERSE_FIXTURE_ENV):
					_start_threaded_resource_harvest(path, HARVEST_KIND_TEXTURE_BATCH)
					return
				ready_paths.append(path)
			ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				_threaded_texture_batch_requests.erase(path)
				_failed_threaded_texture_batch_paths[path] = true
	if ready_paths.is_empty() or Time.get_ticks_usec() >= deadline_usec:
		return
	_start_threaded_resource_harvest_batch(ready_paths, HARVEST_KIND_TEXTURE_BATCH)


static func _store_threaded_texture_batch_harvest(harvested: Variant) -> void:
	if not (harvested is Dictionary):
		return
	for path_value in (harvested as Dictionary).keys():
		var path := str(path_value)
		var resource: Variant = (harvested as Dictionary).get(path_value, null)
		_threaded_texture_batch_requests.erase(path)
		if resource is Texture2D:
			store_texture(path, resource)
		else:
			_failed_threaded_texture_batch_paths[path] = true


static func evict_cached_texture(path: String) -> void:
	# Fullscreen story plates are intentionally streamed in families. Removing
	# the explicit project cache reference lets their Texture2D release after
	# the presentation host drops the same plate; unique story paths have no
	# other live consumer during battle.
	if path != "":
		_texture_cache.erase(path)


static func discard_threaded_texture_result(path: String) -> void:
	# A cinematic can end while its next family is still loading. Drop the
	# explicit cache and immediately detach this path from the project-owned
	# shared slot. ResourceLoader has no cancellation API, so the engine worker
	# may finish independently; keeping the local slot attached would let a
	# wedged worker block unrelated mid-battle texture requests indefinitely.
	if path == "":
		return
	_texture_cache.erase(path)
	if _threaded_texture_prewarm_path == path:
		_detached_threaded_texture_paths[path] = true
		_clear_threaded_texture_prewarm()


static func poll_detached_threaded_texture_results() -> void:
	# Detached workers do not own the bounded shared slot, but their terminal
	# result still has to be collected or Godot retains its internal RefCounted
	# request until process exit. This poll is nonblocking and runs once per
	# battle frame; a genuinely wedged worker remains isolated from new owners.
	for path_value in _detached_threaded_texture_paths.keys():
		var path := str(path_value)
		if _threaded_texture_batch_requests.has(path) or _threaded_texture_prewarm_path == path:
			# A later loading owner adopted the same engine request. Transfer
			# terminal-get ownership instead of racing its retained harvester.
			_detached_threaded_texture_paths.erase(path)
			continue
		var progress_values: Array = []
		var status := ResourceLoader.load_threaded_get_status(path, progress_values)
		match status:
			ResourceLoader.THREAD_LOAD_LOADED:
				ResourceLoader.load_threaded_get(path)
				_detached_threaded_texture_paths.erase(path)
			ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				_detached_threaded_texture_paths.erase(path)


static func adopt_detached_texture_request(path: String) -> void:
	# Direct ResourceLoader callers also need a terminal-get owner after their
	# scene cancels. A later shared-slot/batch adopter wins in the poll above.
	if not path.is_empty():
		_detached_threaded_texture_paths[path] = true


static func texture_resource_exists(path: String) -> bool:
	if path == "":
		return false
	return _can_load_imported_resource(path) or ResourceLoader.exists(path, "Texture2D")


static func can_thread_load_texture(path: String) -> bool:
	return texture_resource_exists(path)


static func prewarm_texture_threaded_step(
	path: String,
	missing_warning: String = "",
	failed_warning: String = "",
	max_msec: int = THREADED_TEXTURE_PREWARM_MAX_MSEC,
	max_polls: int = THREADED_TEXTURE_PREWARM_MAX_POLLS,
	emit_timeout_warning: bool = false,
	prefer_imported_fallback: bool = false,
	allow_sync_fallback: bool = true,
	collect_loaded_texture: bool = true,
	metadata_prevalidated: bool = false
) -> Dictionary:
	_trace_boot_texture_request(path)
	if path == "":
		return {"done": true, "texture": null}
	if _threaded_texture_prewarm_path != path and (
		(is_boot_texture_batch_enabled() and not metadata_prevalidated)
		or _threaded_texture_batch_requests.has(path)
	):
		_poll_threaded_texture_batch_results()
		if _threaded_texture_batch_requests.has(path):
			return {"done": false, "texture": null, "phase": "batch_wait"}
		if _failed_threaded_texture_batch_paths.has(path):
			_failed_threaded_texture_batch_paths.erase(path)
			if not allow_sync_fallback:
				return {"done": true, "texture": null, "fallback_blocked": true}
			return {"done": true, "texture": _load_threaded_texture_fallback(path, missing_warning, failed_warning, prefer_imported_fallback), "phase": "batch_failed_fallback"}
		var batch_cached := get_cached_texture(path)
		if batch_cached != null:
			return {"done": true, "texture": batch_cached, "phase": "batch_cached"}
		if _is_thread_loadable_texture_path(path):
			var request := request_texture_threaded_batch(path)
			if not bool(request.get("done", false)):
				return {"done": false, "texture": null, "phase": str(request.get("phase", "batch_request"))}
			if not request.has("request_error"):
				var cached := _get_resource_loader_texture(path)
				if cached != null:
					_texture_cache[path] = cached
					return {"done": true, "texture": cached, "phase": "batch_engine_cached"}
		# Preserve the ordinary failure/fallback lane below. A capacity wait or
		# in-flight owner never gets here and cannot be drained synchronously.
	if (
		_threaded_resource_harvest_kind == HARVEST_KIND_TEXTURE_BATCH
		and _threaded_resource_harvest_paths.has(path)
	):
		_poll_threaded_texture_batch_results()
		var batch_texture := get_cached_texture(path)
		if batch_texture != null:
			return {"done": true, "texture": batch_texture, "phase": "batch_harvest"}
		return {"done": false, "texture": null, "phase": "batch_harvest_wait"}
	if (
		_threaded_resource_harvest_kind == HARVEST_KIND_TEXTURE
		and _threaded_resource_harvest_path == path
	):
		return _poll_threaded_texture_harvest(path)
	var owns_threaded_slot := _threaded_texture_prewarm_path == path
	# Deterministic owner-seal fixtures simulate the slot without a real worker.
	# Preserve their same-call terminal close; production never sets this flag.
	if owns_threaded_slot and _force_threaded_texture_prewarm_in_progress_for_tests:
		var forced_resource: Resource = ResourceLoader.load_threaded_get(path)
		_clear_threaded_texture_prewarm()
		return {
			"done": true,
			"texture": forced_resource as Texture2D,
			"phase": "forced_test_harvest",
		}
	# Once this path owns the threaded slot, either project cache can be filled by
	# another consumer before our poll harvests the terminal request. Taking a
	# cache shortcut would return the texture while leaving the worker owner
	# attached, so the owner skips both caches and closes through load_threaded_get.
	if not owns_threaded_slot:
		var cached_texture: Texture2D = get_cached_texture(path)
		if cached_texture != null:
			return {"done": true, "texture": cached_texture}
	if not owns_threaded_slot and collect_loaded_texture:
		var cache_started := Time.get_ticks_usec() if _f_texture_step_diagnostic else 0
		var resource_loader_texture: Texture2D = _get_resource_loader_texture(path)
		_diagnose_texture_step_part(path, "engine_cache_peek", cache_started)
		if resource_loader_texture != null:
			_texture_cache[path] = resource_loader_texture
			return {"done": true, "texture": resource_loader_texture}
	# Successful request admission already established this owner's path. Opening
	# import sidecars and every platform texture again while polling the same
	# in-flight request is redundant (F3: second S3 sheet poll took 83ms here).
	# The engine's FAILED/INVALID terminal status below still owns load failures.
	var is_loadable := true
	if (not owns_threaded_slot and not metadata_prevalidated) or _f_owned_texture_validation_reverse:
		var availability_started := Time.get_ticks_usec() if _f_texture_step_diagnostic else 0
		is_loadable = _is_thread_loadable_texture_path(path)
		_diagnose_texture_step_part(path, "availability", availability_started)
	if not is_loadable:
		if not allow_sync_fallback:
			return {"done": true, "texture": null, "fallback_blocked": true}
		return {"done": true, "texture": _load_threaded_texture_fallback(path, missing_warning, failed_warning, prefer_imported_fallback)}

	if _threaded_texture_prewarm_path == "":
		var request_started := Time.get_ticks_usec() if _f_texture_step_diagnostic else 0
		var request_error := ResourceLoader.load_threaded_request(path, "Texture2D", true)
		_diagnose_texture_step_part(path, "request", request_started)
		if request_error != OK and request_error != ERR_BUSY:
			if not allow_sync_fallback:
				return {"done": true, "texture": null, "fallback_blocked": true}
			return {"done": true, "texture": _load_threaded_texture_fallback(path, missing_warning, failed_warning, prefer_imported_fallback)}
		_threaded_texture_prewarm_path = path
		_detached_threaded_texture_paths.erase(path)
		_threaded_texture_prewarm_started_msec = Time.get_ticks_msec()
		_threaded_texture_prewarm_poll_count = 0
		_threaded_texture_prewarm_stale_warning_sent = false
		_clear_threaded_texture_waiters()
		return {"done": false, "texture": null}
	if _threaded_texture_prewarm_path != path:
		# Live-menu request-only callers must never harvest a foreign terminal
		# result: load_threaded_get() can perform the final GPU upload on this
		# frame. The loading owner resolves the orphaned slot after the scene
		# transition, where that cost is hidden behind its progress screen.
		if not collect_loaded_texture:
			return {"done": false, "texture": null, "awaiting_loading_owner": true}
		# A different path owns the shared threaded slot. If that foreign load has
		# already finished, harvest it now (store + clear) and retry this path
		# against the freed slot. Without this, an orphaned owner that never polls
		# again (e.g. the menu-idle entry prewarmer after a scene change) keeps the
		# slot occupied until the expiry bound even though the worker is done.
		try_resolve_finished_threaded_prewarm()
		if _threaded_texture_prewarm_path == "":
			return prewarm_texture_threaded_step(path, missing_warning, failed_warning, max_msec, max_polls, emit_timeout_warning, prefer_imported_fallback, allow_sync_fallback, collect_loaded_texture, metadata_prevalidated)
		# Still loading: use this caller's own wait clock. The shared slot
		# owner's start time may be much older than this request, and timing out
		# here must not drain the owner's in-flight worker into this frame.
		_mark_threaded_texture_waiter_poll(path)
		if _is_threaded_texture_waiter_expired(path, max_msec, max_polls):
			if emit_timeout_warning:
				_push_threaded_texture_prewarm_stale_warning()
			_clear_threaded_texture_waiter(path)
			if not allow_sync_fallback:
				return {"done": true, "texture": null, "fallback_blocked": true, "phase": "foreign_slot_wait"}
			return {"done": true, "texture": _load_threaded_texture_fallback(path, missing_warning, failed_warning, prefer_imported_fallback)}
		if _is_threaded_texture_prewarm_stale():
			_push_threaded_texture_prewarm_stale_warning()
		return {"done": false, "texture": null}

	var progress_values: Array = []
	var status := ResourceLoader.load_threaded_get_status(path, progress_values)
	match status:
		ResourceLoader.THREAD_LOAD_LOADED:
			if not collect_loaded_texture:
				return {"done": false, "texture": null, "awaiting_loading_owner": true, "phase": "ready_barrier"}
			var harvest_started := _start_threaded_texture_harvest(path)
			return {
				"done": false,
				"texture": null,
				"phase": "harvest_request" if harvest_started else "harvest_wait",
				"thread_status": "loaded",
			}
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_clear_threaded_texture_prewarm()
			if not allow_sync_fallback:
				return {"done": true, "texture": null, "fallback_blocked": true}
			return {"done": true, "texture": _load_threaded_texture_fallback(path, missing_warning, failed_warning, prefer_imported_fallback)}
	# Request-only presentation callers deliberately leave the worker attached
	# for the confirmed loading owner. They do not age the loading-screen
	# fallback clock or emit a false stale warning while the player idles.
	if not collect_loaded_texture:
		return {"done": false, "texture": null, "awaiting_loading_owner": true}
	_threaded_texture_prewarm_poll_count += 1
	# Bounded fallback: a load stuck in a non-terminal status forever must not hang the
	# prewarm loop. Past the hard MAX bound, abandon the threaded attempt and resolve
	# synchronously. The warn tier below keeps slow-but-progressing loads threaded.
	if _is_threaded_texture_prewarm_expired(max_msec, max_polls):
		if emit_timeout_warning:
			_push_threaded_texture_prewarm_stale_warning()
		if not allow_sync_fallback:
			return {"done": false, "texture": null, "fallback_blocked": true}
		_drain_threaded_texture_prewarm()
		return {"done": true, "texture": _load_threaded_texture_fallback(path, missing_warning, failed_warning, prefer_imported_fallback)}
	if _is_threaded_texture_prewarm_stale():
		_push_threaded_texture_prewarm_stale_warning()
	return {"done": false, "texture": null}


static func _diagnose_texture_step_part(path: String, part: String, started: int) -> void:
	if started <= 0:
		return
	var key := path + ":" + part
	_f_texture_step_diagnostic_counts[key] = int(_f_texture_step_diagnostic_counts.get(key, 0)) + 1
	var elapsed := Time.get_ticks_usec() - started
	if elapsed >= 1000:
		print("[F-texture-part] frame=%d elapsed_usec=%d part=%s path=%s" % [
			Engine.get_process_frames(), elapsed, part, path])


static func _start_threaded_texture_harvest(path: String) -> bool:
	return _start_threaded_resource_harvest(path, HARVEST_KIND_TEXTURE)


static func _poll_threaded_texture_harvest(path: String) -> Dictionary:
	var result := _poll_threaded_resource_harvest(path, HARVEST_KIND_TEXTURE)
	if not bool(result.get("done", false)):
		return {"done": false, "texture": null, "phase": str(result.get("phase", "harvest_wait")), "thread_status": "loaded"}
	var resource: Variant = result.get("resource", null)
	_clear_threaded_texture_prewarm()
	_threaded_texture_batch_requests.erase(path)
	if resource is Texture2D:
		var texture := resource as Texture2D
		store_texture(path, texture)
		return {"done": true, "texture": texture, "phase": "harvest_done", "thread_status": "loaded"}
	return {"done": true, "texture": null, "phase": "harvest_failed", "thread_status": "loaded"}


# One reusable Thread serves terminal ResourceLoader harvests across texture,
# single-audio, and audio-batch jobs. Godot permits restarting a Thread only
# after wait_to_finish(); the active path/kind pair is therefore the barrier
# that serializes terminal collection without allocating one Thread per asset.
static func _start_threaded_resource_harvest(path: String, kind: String) -> bool:
	if path == "":
		return false
	if _threaded_resource_harvest_path != "":
		return (
			_threaded_resource_harvest_path == path
			and _threaded_resource_harvest_kind == kind
		)
	if _threaded_resource_harvest_worker == null:
		_threaded_resource_harvest_worker = Thread.new()
		_threaded_resource_harvest_worker_allocations += 1
	_threaded_resource_harvest_path = path
	_threaded_resource_harvest_paths.assign([path])
	_threaded_resource_harvest_kind = kind
	var error := _threaded_resource_harvest_worker.start(
		Callable(_threaded_resource_harvester, "harvest").bind(path)
	)
	if error != OK:
		_threaded_resource_harvest_path = ""
		_threaded_resource_harvest_paths.clear()
		_threaded_resource_harvest_kind = ""
		_threaded_resource_harvest_worker = null
		push_warning("Failed to start reusable threaded resource harvest for %s" % path)
		return false
	_threaded_resource_harvest_start_count += 1
	return true


static func _start_threaded_resource_harvest_batch(paths: Array[String], kind: String) -> bool:
	if paths.is_empty() or _threaded_resource_harvest_path != "":
		return false
	if _threaded_resource_harvest_worker == null:
		_threaded_resource_harvest_worker = Thread.new()
		_threaded_resource_harvest_worker_allocations += 1
	_threaded_resource_harvest_paths.assign(paths)
	_threaded_resource_harvest_path = _threaded_resource_harvest_paths[0]
	_threaded_resource_harvest_kind = kind
	var error := _threaded_resource_harvest_worker.start(
		Callable(_threaded_resource_harvester, "harvest_batch").bind(
			_threaded_resource_harvest_paths.duplicate(),
			get_audio_stream_intake_issue if kind == HARVEST_KIND_BOOT_AUDIO_BATCH else Callable()
		)
	)
	if error != OK:
		_threaded_resource_harvest_path = ""
		_threaded_resource_harvest_paths.clear()
		_threaded_resource_harvest_kind = ""
		_threaded_resource_harvest_worker = null
		push_warning("Failed to start reusable threaded batch resource harvest")
		return false
	_threaded_resource_harvest_start_count += 1
	return true


static func _poll_threaded_resource_harvest(path: String, kind: String) -> Dictionary:
	if (
		_threaded_resource_harvest_worker == null
		or _threaded_resource_harvest_path != path
		or _threaded_resource_harvest_kind != kind
	):
		return {"done": false, "resource": null, "phase": "harvest_wait"}
	if _threaded_resource_harvest_worker.is_alive():
		return {"done": false, "resource": null, "phase": "harvest_poll"}
	var diagnostic_started := LoadingDiagnostic.begin()
	var resource: Variant = _threaded_resource_harvest_worker.wait_to_finish()
	LoadingDiagnostic.finish(4, diagnostic_started)
	_threaded_resource_harvest_path = ""
	_threaded_resource_harvest_paths.clear()
	_threaded_resource_harvest_kind = ""
	_threaded_resource_harvest_finish_count += 1
	return {"done": true, "resource": resource, "phase": "harvest_done"}


static func _load_threaded_texture_fallback(
	path: String,
	missing_warning: String,
	failed_warning: String,
	prefer_imported_fallback: bool
) -> Texture2D:
	if prefer_imported_fallback:
		return load_imported_texture(path, missing_warning, failed_warning)
	return load_texture(path, missing_warning, failed_warning)


static func load_audio_stream(path: String, missing_warning: String = "", failed_warning: String = "") -> AudioStream:
	if _audio_cache.has(path):
		var cached_stream: Variant = _audio_cache[path]
		if cached_stream is AudioStream:
			return cached_stream
		_audio_cache.erase(path)

	# Keep audio source-first for the same stale imported-cache failure mode.
	var raw_exists: bool = FileAccess.file_exists(path)
	if raw_exists:
		var raw_path: String = ProjectSettings.globalize_path(path)
		match path.get_extension().to_lower():
			"wav":
				var wav_stream := AudioStreamWAV.load_from_file(raw_path)
				if wav_stream != null:
					_audio_cache[path] = wav_stream
					return wav_stream
			"mp3":
				var mp3_stream := AudioStreamMP3.load_from_file(raw_path)
				if mp3_stream != null:
					_audio_cache[path] = mp3_stream
					return mp3_stream
			"ogg":
				var ogg_stream := AudioStreamOggVorbis.load_from_file(raw_path)
				if ogg_stream != null:
					_audio_cache[path] = ogg_stream
					return ogg_stream

	var cached_resource: AudioStream = _get_resource_loader_audio_stream(path)
	if cached_resource != null:
		_audio_cache[path] = cached_resource
		return cached_resource

	var imported_exists: bool = _can_load_imported_resource(path)
	if imported_exists:
		var stream_resource: Resource = ResourceLoader.load(path)
		if stream_resource is AudioStream:
			_audio_cache[path] = stream_resource
			return stream_resource

	if not raw_exists and not imported_exists:
		_push_path_warning(missing_warning, path)
	else:
		_push_path_warning(failed_warning, path)
	return null


static func get_cached_audio_stream(path: String) -> AudioStream:
	if not _audio_cache.has(path):
		return null
	var cached_stream: Variant = _audio_cache[path]
	if cached_stream is AudioStream:
		return cached_stream
	_audio_cache.erase(path)
	return null


static func store_audio_stream(path: String, stream: AudioStream) -> void:
	if path == "" or stream == null:
		return
	_audio_cache[path] = stream


static func audio_resource_exists(path: String) -> bool:
	if path == "":
		return false
	return _can_load_imported_resource(path) or ResourceLoader.exists(path, "AudioStream")


static func get_wav_intake_issue(path: String) -> String:
	if path.get_extension().to_lower() != "wav" or not FileAccess.file_exists(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 12:
		return "invalid_wav_header"
	var actual_size := file.get_length()
	var riff_id := file.get_buffer(4).get_string_from_ascii()
	var declared_payload_size := int(file.get_32())
	var wave_id := file.get_buffer(4).get_string_from_ascii()
	if riff_id != "RIFF" or wave_id != "WAVE":
		return "invalid_wav_header"
	var issues: Array[String] = []
	if declared_payload_size + 8 != actual_size:
		issues.append("riff_size_%d_actual_%d" % [declared_payload_size + 8, actual_size])
	var data_end := -1
	while file.get_position() + 8 <= actual_size:
		var chunk_id := file.get_buffer(4).get_string_from_ascii()
		var chunk_size := int(file.get_32())
		var chunk_end := mini(file.get_position() + chunk_size, actual_size)
		if chunk_id == "data":
			data_end = chunk_end
		file.seek(mini(chunk_end + (chunk_size & 1), actual_size))
	if data_end >= 0:
		var trailing_bytes := actual_size - data_end
		if trailing_bytes >= 1024 * 1024:
			issues.append("trailing_metadata_%d" % trailing_bytes)
	return "+".join(issues)


static func get_audio_stream_intake_issue(path: String) -> String:
	var extension := path.get_extension().to_lower()
	if extension == "wav":
		return get_wav_intake_issue(path)
	if extension != "ogg" or not FileAccess.file_exists(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 4:
		return "invalid_ogg_header"
	return "" if file.get_buffer(4).get_string_from_ascii() == "OggS" else "invalid_ogg_header"


static func prewarm_audio_stream_threaded_step(path: String, missing_warning: String = "", failed_warning: String = "") -> Dictionary:
	# The harvest helper commits through store_audio_stream(path, stream) after
	# the LOADED-only worker phase completes.
	if path == "":
		return {"done": true, "stream": null}
	if (
		_threaded_resource_harvest_kind == HARVEST_KIND_AUDIO
		and _threaded_resource_harvest_path == path
	):
		return _poll_threaded_audio_harvest(path)
	var cached_stream: AudioStream = get_cached_audio_stream(path)
	if cached_stream != null:
		return {"done": true, "stream": cached_stream}
	var cached_resource: AudioStream = _get_resource_loader_audio_stream(path)
	if cached_resource != null:
		_audio_cache[path] = cached_resource
		return {"done": true, "stream": cached_resource}
	if not _is_thread_loadable_audio_path(path):
		return {"done": true, "stream": load_audio_stream(path, missing_warning, failed_warning)}

	if _threaded_audio_prewarm_path == "":
		var request_error := ResourceLoader.load_threaded_request(path, "AudioStream", true)
		if request_error != OK and request_error != ERR_BUSY:
			return {"done": true, "stream": load_audio_stream(path, missing_warning, failed_warning)}
		_threaded_audio_prewarm_path = path
		_threaded_audio_prewarm_started_msec = Time.get_ticks_msec()
		_threaded_audio_prewarm_poll_count = 0
		return {"done": false, "stream": null}
	if _threaded_audio_prewarm_path != path:
		_threaded_audio_prewarm_poll_count += 1
		if _is_threaded_audio_prewarm_expired():
			_drain_threaded_audio_prewarm()
			return {"done": true, "stream": load_audio_stream(path, missing_warning, failed_warning)}
		return {"done": false, "stream": null}

	var progress_values: Array = []
	var status := ResourceLoader.load_threaded_get_status(path, progress_values)
	match status:
		ResourceLoader.THREAD_LOAD_LOADED:
			var harvest_started := _start_threaded_audio_harvest(path)
			return {
				"done": false,
				"stream": null,
				"phase": "harvest_request" if harvest_started else "harvest_wait",
				"thread_status": "loaded",
			}
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_clear_threaded_audio_prewarm()
			return {"done": true, "stream": load_audio_stream(path, missing_warning, failed_warning)}
	_threaded_audio_prewarm_poll_count += 1
	if _is_threaded_audio_prewarm_expired():
		_drain_threaded_audio_prewarm()
		return {"done": true, "stream": load_audio_stream(path, missing_warning, failed_warning)}
	return {"done": false, "stream": null}


static func _start_threaded_audio_harvest(path: String) -> bool:
	return _start_threaded_resource_harvest(path, HARVEST_KIND_AUDIO)


static func _poll_threaded_audio_harvest(path: String) -> Dictionary:
	var result := _poll_threaded_resource_harvest(path, HARVEST_KIND_AUDIO)
	if not bool(result.get("done", false)):
		return {"done": false, "stream": null, "phase": str(result.get("phase", "harvest_wait")), "thread_status": "loaded"}
	var resource: Variant = result.get("resource", null)
	_clear_threaded_audio_prewarm()
	if resource is AudioStream:
		var stream := resource as AudioStream
		store_audio_stream(path, stream)
		return {"done": true, "stream": stream, "phase": "harvest_done", "thread_status": "loaded"}
	return {"done": true, "stream": null, "phase": "harvest_failed", "thread_status": "loaded"}


# GameAudio owns hundreds of independent streams. Sending them through the
# single shared slot above makes the loading screen wait for every decoder in
# strict serial order. This batch API permits a bounded caller-owned queue while
# keeping each request observable by has_threaded_prewarm_in_flight().
static func request_audio_stream_threaded_batch(
	path: String,
	missing_warning: String = "",
	failed_warning: String = ""
) -> Dictionary:
	if path == "":
		return {"done": true, "stream": null}
	# Never let a cache filled by another consumer abandon our terminal get.
	if _threaded_audio_batch_requests.has(path):
		return {"done": false, "stream": null}
	if boot_audio_jobs.has(path) and not boot_audio_submitting and int(boot_audio_jobs[path]["submitted_frame"]) < 0 and int(boot_audio_jobs[path]["completed_frame"]) < 0:
		return {"done": false, "stream": null}
	var cached_stream: AudioStream = get_cached_audio_stream(path)
	if cached_stream != null:
		_threaded_audio_batch_requests.erase(path)
		return {"done": true, "stream": cached_stream}
	var diagnostic_started := LoadingDiagnostic.begin()
	var cached_resource: AudioStream = _get_resource_loader_audio_stream(path)
	LoadingDiagnostic.finish(LoadingDiagnostic.Phase.AUDIO_CACHE_PEEK, diagnostic_started, false, 0, path)
	if cached_resource != null:
		_audio_cache[path] = cached_resource
		_threaded_audio_batch_requests.erase(path)
		return {"done": true, "stream": cached_resource}
	diagnostic_started = LoadingDiagnostic.begin()
	# Canonical boot-manifest paths go directly to the native requester. Reopening
	# each .import on the render thread can itself serialize with script I/O.
	# A rejected native request still uses the existing diagnostic fallback.
	var canonical_import_exists := boot_audio_submitting and FileAccess.file_exists(path + ".import")
	var thread_loadable := canonical_import_exists or _is_thread_loadable_audio_path(path)
	LoadingDiagnostic.finish(LoadingDiagnostic.Phase.AUDIO_EXISTS, diagnostic_started, false, 0, path)
	if not thread_loadable:
		return {
			"done": true,
			"stream": load_audio_stream(path, missing_warning, failed_warning),
		}
	if _threaded_audio_batch_requests.has(path):
		return {"done": false, "stream": null}

	diagnostic_started = LoadingDiagnostic.begin()
	var request_error := ResourceLoader.load_threaded_request(path, "AudioStream", true)
	LoadingDiagnostic.finish(LoadingDiagnostic.Phase.AUDIO_SUBMIT, diagnostic_started, false, 0, path)
	if request_error != OK and request_error != ERR_BUSY:
		return {
			"done": true,
			"stream": load_audio_stream(path, missing_warning, failed_warning),
		}
	diagnostic_started = LoadingDiagnostic.begin()
	var intake_issue := "" if boot_audio_submitting else get_audio_stream_intake_issue(path)
	LoadingDiagnostic.finish(LoadingDiagnostic.Phase.AUDIO_INTAKE, diagnostic_started, false, 0, path)
	_threaded_audio_batch_requests[path] = {
		"started_msec": Time.get_ticks_msec(),
		"poll_count": 0,
		"missing_warning": missing_warning,
		"failed_warning": failed_warning,
		"intake_issue": intake_issue,
	}
	return {"done": false, "stream": null}


static func poll_audio_stream_threaded_batch(path: String) -> Dictionary:
	if path == "":
		return {"done": true, "stream": null}
	var cached_stream: AudioStream = get_cached_audio_stream(path)
	if cached_stream != null and (not _threaded_audio_batch_requests.has(path) or OS.has_environment("STUTTER_H_REV1_DISABLE_AUDIO_OWNER_GUARD_FIXTURE")):
		_threaded_audio_batch_requests.erase(path)
		return {"done": true, "stream": cached_stream}
	if not _threaded_audio_batch_requests.has(path):
		return request_audio_stream_threaded_batch(path)
	if boot_audio_in_flight.has(path) and not OS.has_environment("STUTTER_H_REV1_DISABLE_AUDIO_HARVEST_BATCH_FIXTURE"):
		_pump_boot_audio_terminal_batch()
		if not _threaded_audio_batch_requests.has(path):
			return {"done": true, "stream": get_cached_audio_stream(path), "phase": "batch_harvest_done"}
		var boot_status := ResourceLoader.load_threaded_get_status(path)
		if boot_status == ResourceLoader.THREAD_LOAD_LOADED or _threaded_resource_harvest_kind == HARVEST_KIND_BOOT_AUDIO_BATCH:
			return {"done": false, "stream": null, "phase": "batch_harvest_wait", "thread_status": "loaded"}
	if (
		_threaded_resource_harvest_kind == HARVEST_KIND_AUDIO_BATCH
		and _threaded_resource_harvest_path == path
	):
		return _poll_audio_stream_threaded_batch_harvest(path)

	var progress_values: Array = []
	var status := ResourceLoader.load_threaded_get_status(path, progress_values)
	match status:
		ResourceLoader.THREAD_LOAD_LOADED:
			var harvest_started := _start_audio_stream_threaded_batch_harvest(path)
			return {
				"done": false,
				"stream": null,
				"phase": "harvest_request" if harvest_started else "harvest_wait",
				"thread_status": "loaded",
				"intake_issue": str(_get_threaded_audio_batch_metadata(path).get("intake_issue", "")),
			}
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			var failed_metadata: Dictionary = _get_threaded_audio_batch_metadata(path)
			if boot_audio_in_flight.has(path) and status == ResourceLoader.THREAD_LOAD_FAILED:
				# FAILED is terminal too. Close the request before the retained fallback.
				ResourceLoader.load_threaded_get(path)
				boot_audio_jobs[path]["terminal_gets"] += 1
			_threaded_audio_batch_requests.erase(path)
			return {
				"done": true,
				"stream": load_audio_stream(
					path,
					str(failed_metadata.get("missing_warning", "")),
					str(failed_metadata.get("failed_warning", ""))
				),
			}

	var metadata: Dictionary = _get_threaded_audio_batch_metadata(path)
	metadata["poll_count"] = int(metadata.get("poll_count", 0)) + 1
	_threaded_audio_batch_requests[path] = metadata
	if _is_threaded_audio_batch_request_expired(metadata):
		# Never turn an unfinished decoder into a synchronous raw-WAV parse on the
		# loading frame. Keep polling and report the intake condition separately.
		return {
			"done": false,
			"stream": null,
			"phase": "decoder_wait",
			"thread_status": "loading",
			"intake_issue": str(metadata.get("intake_issue", "")),
		}
	return {
		"done": false,
		"stream": null,
		"phase": "status_poll",
		"thread_status": "loading",
		"intake_issue": str(metadata.get("intake_issue", "")),
	}


static func _start_audio_stream_threaded_batch_harvest(path: String) -> bool:
	return _start_threaded_resource_harvest(path, HARVEST_KIND_AUDIO_BATCH)


static func _poll_audio_stream_threaded_batch_harvest(path: String) -> Dictionary:
	var intake_issue := str(_get_threaded_audio_batch_metadata(path).get("intake_issue", ""))
	var result := _poll_threaded_resource_harvest(path, HARVEST_KIND_AUDIO_BATCH)
	if not bool(result.get("done", false)):
		return {
			"done": false,
			"stream": null,
			"phase": str(result.get("phase", "harvest_wait")),
			"thread_status": "loaded",
			"intake_issue": intake_issue,
		}
	var resource: Variant = result.get("resource", null)
	_threaded_audio_batch_requests.erase(path)
	if boot_audio_jobs.has(path):
		boot_audio_jobs[path]["terminal_gets"] += 1
	if resource is AudioStream:
		var stream := resource as AudioStream
		store_audio_stream(path, stream)
		return {
			"done": true,
			"stream": stream,
			"phase": "harvest_done",
			"thread_status": "loaded",
			"intake_issue": intake_issue,
		}
	return {
		"done": true,
		"stream": null,
		"phase": "harvest_failed",
		"thread_status": "loaded",
		"intake_issue": intake_issue,
	}


static func release_audio_stream_threaded_batch(paths: Array[String] = []) -> void:
	if paths.is_empty():
		return
	for path in paths:
		if boot_audio_in_flight.has(path):
			continue
		# A started harvest cannot be cancelled. Keep its metadata until a later
		# poll or cache reset joins it; erasing only the request would orphan the
		# Thread and make the global in-flight gate lie.
		if not (
			_threaded_resource_harvest_kind == HARVEST_KIND_AUDIO_BATCH
			and _threaded_resource_harvest_path == path
		):
			_threaded_audio_batch_requests.erase(path)


static func get_threaded_audio_batch_request_count() -> int:
	return _threaded_audio_batch_requests.size()


static func is_audio_stream_threaded_batch_requested(path: String) -> bool:
	return _threaded_audio_batch_requests.has(path)


static func load_font(path: String, missing_warning: String = "", failed_warning: String = "") -> Font:
	if _font_cache.has(path):
		var cached_font: Variant = _font_cache[path]
		if cached_font is Font:
			return cached_font
		_font_cache.erase(path)

	var raw_exists: bool = FileAccess.file_exists(path)
	if raw_exists:
		var font_file := FontFile.new()
		if font_file.load_dynamic_font(ProjectSettings.globalize_path(path)) == OK:
			_font_cache[path] = font_file
			return font_file

	var imported_exists: bool = _can_load_imported_resource(path)
	if imported_exists:
		var font_resource: Resource = load(path)
		if font_resource is Font:
			_font_cache[path] = font_resource
			return font_resource

	if not raw_exists and not imported_exists:
		_push_path_warning(missing_warning, path)
	else:
		_push_path_warning(failed_warning, path)
	return null


static func _push_path_warning(template: String, path: String) -> void:
	if _claim_path_warning(template, path):
		# Callers may pass a plain label instead of a "%s" template; a bare label
		# would make `template % path` raise a format error on the missing-asset
		# path itself, hiding the real warning.
		if template.find("%s") == -1:
			push_warning("%s (%s)" % [template, path])
		else:
			push_warning(template % path)


static func _claim_path_warning(template: String, path: String) -> bool:
	if template == "":
		return false
	var key := "%s|%s" % [template, path]
	if _warned_paths.has(key):
		return false
	_warned_paths[key] = true
	return true


static func clear_warning_dedup_for_tests() -> void:
	_warned_paths.clear()


static func get_warning_dedup_count_for_tests() -> int:
	return _warned_paths.size()


static func claim_path_warning_for_tests(template: String, path: String) -> bool:
	return _claim_path_warning(template, path)


static func _can_load_imported_resource(path: String) -> bool:
	var import_path := "%s.import" % path
	if not FileAccess.file_exists(import_path):
		return false

	var import_config := ConfigFile.new()
	if import_config.load(import_path) != OK:
		return false

	var remap_path: Variant = import_config.get_value("remap", "path", "")
	if remap_path is String and remap_path != "":
		return _has_non_empty_file(remap_path)

	var dest_files: Variant = import_config.get_value("deps", "dest_files", [])
	if dest_files is Array:
		if dest_files.is_empty():
			return false
		for dest_file in dest_files:
			if not (dest_file is String) or not _has_non_empty_file(dest_file):
				return false
		return true

	return true


static func _has_non_empty_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	return file.get_length() > 0


static func _get_resource_loader_texture(path: String) -> Texture2D:
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return null
	var cached_resource: Resource = ResourceLoader.get_cached_ref(path)
	if cached_resource is Texture2D:
		return cached_resource
	return null


static func _get_resource_loader_audio_stream(path: String) -> AudioStream:
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return null
	var cached_resource: Resource = ResourceLoader.get_cached_ref(path)
	if cached_resource is AudioStream:
		return cached_resource
	return null


static func _is_thread_loadable_texture_path(path: String) -> bool:
	return can_thread_load_texture(path)


static func _is_thread_loadable_audio_path(path: String) -> bool:
	return audio_resource_exists(path)


static func _is_threaded_texture_prewarm_stale() -> bool:
	if _threaded_texture_prewarm_path == "":
		return false
	# Synchronous prewarm facades may poll thousands of times in milliseconds.
	# Poll count is not elapsed time; retain the real 15 s stale diagnostic.
	var elapsed_msec := Time.get_ticks_msec() - _threaded_texture_prewarm_started_msec
	return elapsed_msec >= THREADED_TEXTURE_PREWARM_STALE_WARNING_MSEC


static func _is_threaded_texture_prewarm_expired(max_msec: int, max_polls: int) -> bool:
	if _threaded_texture_prewarm_path == "":
		return false
	if max_polls > 0 and _threaded_texture_prewarm_poll_count >= max_polls:
		return true
	var elapsed_msec := Time.get_ticks_msec() - _threaded_texture_prewarm_started_msec
	return max_msec > 0 and elapsed_msec >= max_msec


static func _mark_threaded_texture_waiter_poll(path: String) -> void:
	if path == "":
		return
	if not _threaded_texture_wait_started_msec_by_path.has(path):
		_threaded_texture_wait_started_msec_by_path[path] = Time.get_ticks_msec()
		_threaded_texture_wait_poll_count_by_path[path] = 0
	_threaded_texture_wait_poll_count_by_path[path] = int(_threaded_texture_wait_poll_count_by_path.get(path, 0)) + 1


static func _is_threaded_texture_waiter_expired(path: String, max_msec: int, max_polls: int) -> bool:
	if path == "":
		return false
	var poll_count := int(_threaded_texture_wait_poll_count_by_path.get(path, 0))
	if max_polls > 0 and poll_count >= max_polls:
		return true
	var started_msec := int(_threaded_texture_wait_started_msec_by_path.get(path, Time.get_ticks_msec()))
	var elapsed_msec := Time.get_ticks_msec() - started_msec
	return max_msec > 0 and elapsed_msec >= max_msec


static func _push_threaded_texture_prewarm_stale_warning() -> void:
	if _threaded_texture_prewarm_stale_warning_sent:
		return
	_threaded_texture_prewarm_stale_warning_sent = true
	var warning_message := "Threaded texture prewarm is still loading %s; keeping it off the main thread." % _threaded_texture_prewarm_path
	push_warning(warning_message)


static func _clear_threaded_texture_prewarm() -> void:
	_threaded_texture_prewarm_path = ""
	_threaded_texture_prewarm_started_msec = 0
	_threaded_texture_prewarm_poll_count = 0
	_threaded_texture_prewarm_stale_warning_sent = false
	_force_threaded_texture_prewarm_in_progress_for_tests = false
	_clear_threaded_texture_waiters()


static func _clear_threaded_texture_waiter(path: String) -> void:
	_threaded_texture_wait_started_msec_by_path.erase(path)
	_threaded_texture_wait_poll_count_by_path.erase(path)


static func _clear_threaded_texture_waiters() -> void:
	_threaded_texture_wait_started_msec_by_path.clear()
	_threaded_texture_wait_poll_count_by_path.clear()


static func _drain_threaded_texture_prewarm() -> void:
	if (
		_threaded_resource_harvest_kind == HARVEST_KIND_TEXTURE
		and _threaded_resource_harvest_path == _threaded_texture_prewarm_path
	):
		_finish_active_threaded_resource_harvest()
		return
	if _threaded_texture_prewarm_path == "":
		return
	if _force_threaded_texture_prewarm_in_progress_for_tests:
		_clear_threaded_texture_prewarm()
		return
	var path := _threaded_texture_prewarm_path
	var progress_values: Array = []
	var status := ResourceLoader.load_threaded_get_status(path, progress_values)
	var resource: Resource = null
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		resource = ResourceLoader.load_threaded_get(path)
	elif status != ResourceLoader.THREAD_LOAD_FAILED and status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		# Cache reset must not turn a pending stage import into a blocking get.
		# Retain its terminal-get owner outside the shared slot (GRT-005).
		_detached_threaded_texture_paths[path] = true
	var texture := resource as Texture2D
	if texture != null:
		store_texture(path, texture)
	_clear_threaded_texture_prewarm()


static func _is_threaded_audio_prewarm_expired() -> bool:
	if _threaded_audio_prewarm_path == "":
		return false
	if _threaded_audio_prewarm_poll_count >= THREADED_AUDIO_PREWARM_MAX_POLLS:
		return true
	var elapsed_msec := Time.get_ticks_msec() - _threaded_audio_prewarm_started_msec
	return elapsed_msec >= THREADED_AUDIO_PREWARM_MAX_MSEC


static func _get_threaded_audio_batch_metadata(path: String) -> Dictionary:
	var metadata_value: Variant = _threaded_audio_batch_requests.get(path, boot_audio_jobs.get(path, {}))
	if metadata_value is Dictionary:
		return metadata_value
	return {}


static func _is_threaded_audio_batch_request_expired(metadata: Dictionary) -> bool:
	var poll_count := int(metadata.get("poll_count", 0))
	if poll_count >= THREADED_AUDIO_PREWARM_MAX_POLLS:
		return true
	var started_msec := int(metadata.get("started_msec", Time.get_ticks_msec()))
	return Time.get_ticks_msec() - started_msec >= THREADED_AUDIO_PREWARM_MAX_MSEC


static func _clear_threaded_audio_prewarm() -> void:
	_threaded_audio_prewarm_path = ""
	_threaded_audio_prewarm_started_msec = 0
	_threaded_audio_prewarm_poll_count = 0


static func _drain_threaded_audio_prewarm() -> void:
	if (
		_threaded_resource_harvest_kind == HARVEST_KIND_AUDIO
		and _threaded_resource_harvest_path == _threaded_audio_prewarm_path
	):
		_finish_active_threaded_resource_harvest()
		return
	if _threaded_audio_prewarm_path == "":
		return
	var path := _threaded_audio_prewarm_path
	var progress_values: Array = []
	var status := ResourceLoader.load_threaded_get_status(path, progress_values)
	var resource: Resource = null
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		resource = ResourceLoader.load_threaded_get(path)
	elif status != ResourceLoader.THREAD_LOAD_FAILED and status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		resource = ResourceLoader.load_threaded_get(path)
	var stream := resource as AudioStream
	if stream != null:
		store_audio_stream(path, stream)
	_clear_threaded_audio_prewarm()


static func finish_loading_harvest() -> void:
	# A raw SceneTree.quit may bypass cache teardown. A completed Thread still
	# requires wait_to_finish(), separately from the metadata WorkerThreadPool.
	_release_threaded_resource_harvest_worker()


static func clear_caches() -> void:
	_release_threaded_resource_harvest_worker()
	_drain_threaded_texture_prewarm()
	_drain_threaded_audio_prewarm()
	_texture_cache.clear()
	_audio_cache.clear()
	_font_cache.clear()
	_clear_threaded_texture_prewarm()
	_clear_threaded_audio_prewarm()
	_retain_cache_entries(_threaded_audio_batch_requests, boot_audio_in_flight.keys())
	_detach_texture_batch_requests()


static func clear_caches_except(retained_texture_paths: Array = [], retained_audio_paths: Array = []) -> void:
	# Same lifecycle reset as clear_caches(), but keeps a whitelisted warm set
	# (e.g. the character-select assets battle teardown must not throw away,
	# or every post-battle exit re-streams them cold).
	_release_threaded_resource_harvest_worker()
	_drain_threaded_texture_prewarm()
	_drain_threaded_audio_prewarm()
	_retain_cache_entries(_texture_cache, retained_texture_paths)
	_retain_cache_entries(_audio_cache, retained_audio_paths)
	_font_cache.clear()
	_clear_threaded_texture_prewarm()
	_clear_threaded_audio_prewarm()
	_retain_cache_entries(_threaded_audio_batch_requests, boot_audio_in_flight.keys())
	_detach_texture_batch_requests()


static func _detach_texture_batch_requests() -> void:
	# Teardown may cancel a boot while decoders are still running. Keep a global
	# terminal-get owner for every request; never abandon an in-progress path.
	for path in _threaded_texture_batch_requests:
		_detached_threaded_texture_paths[path] = true
	_threaded_texture_batch_requests.clear()
	_failed_threaded_texture_batch_paths.clear()
	poll_detached_threaded_texture_results()


static func _finish_active_threaded_resource_harvest() -> void:
	if _threaded_resource_harvest_worker == null:
		return
	# An error may clear path metadata before retiring the native Thread. The
	# Thread's started state is the join authority, even with an empty path.
	if not _threaded_resource_harvest_worker.is_started():
		return
	var path := _threaded_resource_harvest_path
	var paths: Array[String] = _threaded_resource_harvest_paths.duplicate()
	var kind := _threaded_resource_harvest_kind
	var harvested: Variant = _threaded_resource_harvest_worker.wait_to_finish()
	_threaded_resource_harvest_path = ""
	_threaded_resource_harvest_paths.clear()
	_threaded_resource_harvest_kind = ""
	_threaded_resource_harvest_finish_count += 1
	match kind:
		HARVEST_KIND_TEXTURE:
			if path != "" and harvested is Texture2D:
				store_texture(path, harvested)
			_clear_threaded_texture_prewarm()
		HARVEST_KIND_TEXTURE_BATCH:
			_store_threaded_texture_batch_harvest(harvested)
			# A failed worker may return no dictionary. Release every admitted path
			# so teardown cannot leave the global in-flight gate permanently true.
			for batch_path in paths:
				_threaded_texture_batch_requests.erase(batch_path)
		HARVEST_KIND_AUDIO:
			if path != "" and harvested is AudioStream:
				store_audio_stream(path, harvested)
			_clear_threaded_audio_prewarm()
		HARVEST_KIND_AUDIO_BATCH:
			if boot_audio_jobs.has(path):
				boot_audio_jobs[path]["terminal_gets"] += 1
			if path != "" and harvested is AudioStream:
				store_audio_stream(path, harvested)
			_threaded_audio_batch_requests.erase(path)
		HARVEST_KIND_BOOT_AUDIO_BATCH:
			_store_boot_audio_batch_harvest(harvested)


static func _release_threaded_resource_harvest_worker() -> void:
	_finish_active_threaded_resource_harvest()
	_threaded_resource_harvest_worker = null


static func get_threaded_resource_harvest_diagnostics_for_tests() -> Dictionary:
	return {
		"worker_allocations": _threaded_resource_harvest_worker_allocations,
		"harvest_starts": _threaded_resource_harvest_start_count,
		"harvest_finishes": _threaded_resource_harvest_finish_count,
		"active_path": _threaded_resource_harvest_path,
		"active_paths": _threaded_resource_harvest_paths.duplicate(),
		"active_kind": _threaded_resource_harvest_kind,
		"worker_retained": _threaded_resource_harvest_worker != null,
		"worker_alive": (
			_threaded_resource_harvest_worker != null
			and _threaded_resource_harvest_worker.is_alive()
		),
	}


static func _retain_cache_entries(cache: Dictionary, retained_paths: Array) -> void:
	if retained_paths.is_empty():
		cache.clear()
		return
	var retained: Dictionary = {}
	for path_value in retained_paths:
		var path := str(path_value)
		if cache.has(path):
			retained[path] = cache[path]
	cache.clear()
	cache.merge(retained)


static func force_threaded_texture_prewarm_in_progress_for_tests(path: String, age_msec: int = 0, poll_count: int = 0) -> void:
	_threaded_texture_prewarm_path = path
	_threaded_texture_prewarm_started_msec = Time.get_ticks_msec() - maxi(age_msec, 0)
	_threaded_texture_prewarm_poll_count = maxi(poll_count, 0)
	_threaded_texture_prewarm_stale_warning_sent = false
	_force_threaded_texture_prewarm_in_progress_for_tests = true
	_detached_threaded_texture_paths.erase(path)
	_clear_threaded_texture_waiters()


static func get_threaded_texture_prewarm_path_for_tests() -> String:
	return _threaded_texture_prewarm_path


static func get_threaded_texture_wait_poll_count_for_tests(path: String) -> int:
	return int(_threaded_texture_wait_poll_count_by_path.get(path, 0))


static func is_threaded_texture_detached_for_tests(path: String) -> bool:
	return _detached_threaded_texture_paths.has(path)

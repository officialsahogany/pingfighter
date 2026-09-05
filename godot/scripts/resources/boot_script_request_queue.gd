extends RefCounted

# Script-only ownership survives menu teardown. Runtime instances remain local
# to their gameplay registry. A requester always harvests its own terminal get.
const MAX_IN_FLIGHT := 8
static var active := false
static var confirmed_frame := 0
static var pending: Array[String] = []
static var jobs: Dictionary = {}
static var scripts: Dictionary = {}
static var in_flight: Dictionary = {}
static var peak := 0
static var last_snapshot: Dictionary = {}


static func begin() -> void:
	if jobs.is_empty():
		peak = 0
	active = true
	confirmed_frame = Engine.get_process_frames()
	last_snapshot.clear()


static func enqueue(path: String, use_sub_threads: bool = true) -> void:
	if jobs.has(path) or path.is_empty():
		return
	if OS.has_environment("STUTTER_H_REV1_SCRIPT_SUBTHREADS_OFF_FIXTURE"):
		use_sub_threads = false
	jobs[path] = {"queued_frame": Engine.get_process_frames() - confirmed_frame,
		"entry_frame": confirmed_frame,
		"submitted_frame": -1, "completed_frame": -1, "terminal_gets": 0,
		"use_sub_threads": use_sub_threads}
	pending.append(path)


static func pump() -> void:
	if not active:
		return
	for path_value in in_flight.keys():
		var path := str(path_value)
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		if status == ResourceLoader.THREAD_LOAD_LOADED or status == ResourceLoader.THREAD_LOAD_FAILED:
			var resource: Resource = ResourceLoader.load_threaded_get(path)
			jobs[path]["terminal_gets"] += 1
			if resource is Script:
				scripts[path] = resource
			else:
				push_warning("Boot script request failed: " + path)
		else:
			push_warning("Boot script request lost ownership: " + path)
		jobs[path]["completed_frame"] = Engine.get_process_frames() - int(jobs[path]["entry_frame"])
		in_flight.erase(path)
	while in_flight.size() < MAX_IN_FLIGHT and not pending.is_empty():
		var path: String = pending.pop_front()
		# Non-owners may peek a fully compiled cached Script. get_cached_ref does
		# no loading; never use this shortcut after we submitted an engine request.
		var cached: Resource = ResourceLoader.get_cached_ref(path)
		if not OS.has_environment("STUTTER_H_REV1_DISABLE_SCRIPT_CACHE_PEEK_FIXTURE") and cached is Script and cached.can_instantiate() and ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			scripts[path] = cached
			jobs[path]["cache_hit"] = true
			jobs[path]["completed_frame"] = Engine.get_process_frames() - int(jobs[path]["entry_frame"])
			continue
		var started := Time.get_ticks_usec()
		var error := ResourceLoader.load_threaded_request(path, "Script", bool(jobs[path]["use_sub_threads"]))
		jobs[path]["submit_usec"] = Time.get_ticks_usec() - started
		if error != OK:
			pending.push_front(path)
			break
		jobs[path]["submitted_frame"] = Engine.get_process_frames() - int(jobs[path]["entry_frame"])
		in_flight[path] = true
		peak = maxi(peak, in_flight.size())


static func is_ready(path: String, urgent: bool = false) -> bool:
	# Admission pressure only limits new work. An already compiled non-owner
	# must never wait behind eight unrelated engine requests to use its cache.
	if pending.has(path) and not OS.has_environment("STUTTER_H_REV1_DISABLE_SCRIPT_CACHE_PEEK_FIXTURE"):
		var cached: Resource = ResourceLoader.get_cached_ref(path)
		if cached is Script and cached.can_instantiate() and ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			pending.erase(path)
			scripts[path] = cached
			jobs[path]["cache_hit"] = true
			jobs[path]["completed_frame"] = Engine.get_process_frames() - int(jobs[path]["entry_frame"])
	if urgent and pending.has(path):
		pending.erase(path)
		pending.push_front(path)
	pump()
	# Even a foreign cache fill cannot turn a live owned request into ready.
	return jobs.has(path) and int(jobs[path]["completed_frame"]) >= 0


static func snapshot() -> Dictionary:
	if jobs.is_empty() and not last_snapshot.is_empty():
		return last_snapshot.duplicate(true)
	return {"jobs": jobs.duplicate(true), "peak": peak, "in_flight": in_flight.size(),
		"pending": pending.size(), "confirmed_frame": confirmed_frame}


static func release_completed() -> void:
	if pending.is_empty() and in_flight.is_empty():
		last_snapshot = snapshot()
		active = false
		scripts.clear()
		jobs.clear()

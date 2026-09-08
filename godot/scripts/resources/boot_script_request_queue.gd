extends RefCounted

const BootTrace := preload("res://scripts/core/stutter_f_boot_phase_diagnostics.gd")
const PUMP_BUDGET_USEC := 24000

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
static var external_pending: Dictionary = {}
static var total_peak := 0
static var sealed_scripts: Dictionary = {}
static var urgent_paths: Dictionary = {}


static func seal_external_graph(script: Script) -> void:
	# The menu serializes script roots. A terminal root therefore seals its
	# preload graph before the next root can begin compiling. The same rule
	# applies to a fully materialized menu owner before any requests start.
	var path := script.resource_path
	if sealed_scripts.has(path):
		return
	sealed_scripts[path] = script
	var constants := script.get_script_constant_map()
	for dependency in constants.values():
		_seal_constant(dependency)
	var base := script.get_base_script()
	if base != null:
		seal_external_graph(base)


static func _seal_constant(value: Variant) -> void:
	if value is Script:
		seal_external_graph(value)
	elif value is Array:
		for item in value:
			_seal_constant(item)
	elif value is Dictionary:
		for item in value.values():
			_seal_constant(item)


static func reserve_external(path: String) -> bool:
	if external_pending.has(path) or in_flight.has(path):
		return false
	if in_flight.size() + external_pending.size() >= MAX_IN_FLIGHT:
		return false
	external_pending[path] = true
	total_peak = maxi(total_peak, in_flight.size() + external_pending.size())
	return true


static func release_external(path: String) -> void:
	external_pending.erase(path)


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
	var deadline := Time.get_ticks_usec() + PUMP_BUDGET_USEC
	for path_value in in_flight.keys():
		if Time.get_ticks_usec() >= deadline:
			return
		var path := str(path_value)
		var poll_started := BootTrace.begin()
		var status := ResourceLoader.load_threaded_get_status(path)
		BootTrace.finish("boot.script.status_poll." + path.get_file(), poll_started)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		if status == ResourceLoader.THREAD_LOAD_LOADED or status == ResourceLoader.THREAD_LOAD_FAILED:
			var get_started := BootTrace.begin()
			var resource: Resource = ResourceLoader.load_threaded_get(path)
			BootTrace.finish("boot.script.terminal_get." + path.get_file(), get_started)
			jobs[path]["terminal_gets"] += 1
			if resource is Script:
				scripts[path] = resource
			else:
				push_warning("Boot script request failed: " + path)
		else:
			push_warning("Boot script request lost ownership: " + path)
		jobs[path]["completed_frame"] = Engine.get_process_frames() - int(jobs[path]["entry_frame"])
		in_flight.erase(path)
	var remaining := pending.size()
	while not pending.is_empty() and remaining > 0:
		if Time.get_ticks_usec() >= deadline:
			return
		remaining -= 1
		var path: String = pending.pop_front()
		if external_pending.has(path):
			pending.append(path)
			continue
		if sealed_scripts.has(path):
			_adopt_sealed(path)
			continue
		if not external_pending.is_empty():
			pending.append(path)
			continue
		# Non-owners may peek a fully compiled cached Script. get_cached_ref does
		# no loading; never use this shortcut after we submitted an engine request.
		var cached: Resource = ResourceLoader.get_cached_ref(path)
		if external_pending.is_empty() and not OS.has_environment("STUTTER_H_REV1_DISABLE_SCRIPT_CACHE_PEEK_FIXTURE") and cached is Script and cached.can_instantiate() and ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			scripts[path] = cached
			jobs[path]["cache_hit"] = true
			jobs[path]["completed_frame"] = Engine.get_process_frames() - int(jobs[path]["entry_frame"])
			continue
		if in_flight.size() + external_pending.size() >= MAX_IN_FLIGHT:
			pending.push_front(path)
			break
		var started := Time.get_ticks_usec()
		var error := ResourceLoader.load_threaded_request(path, "Script", bool(jobs[path]["use_sub_threads"]))
		jobs[path]["submit_usec"] = Time.get_ticks_usec() - started
		if BootTrace.enabled:
			BootTrace.finish("boot.script.native_request." + path.get_file(), started)
		if error != OK:
			pending.push_front(path)
			break
		jobs[path]["submitted_frame"] = Engine.get_process_frames() - int(jobs[path]["entry_frame"])
		in_flight[path] = true
		peak = maxi(peak, in_flight.size())
		total_peak = maxi(total_peak, in_flight.size() + external_pending.size())


static func is_ready(path: String, urgent: bool = false) -> bool:
	if urgent and jobs.has(path) and int(jobs[path]["completed_frame"]) < 0:
		urgent_paths[path] = true
	if external_pending.has(path):
		return false
	if jobs.has(path) and int(jobs[path]["completed_frame"]) >= 0:
		return true
	if pending.has(path) and sealed_scripts.has(path):
		pending.erase(path)
		_adopt_sealed(path)
		return true
	if not external_pending.is_empty():
		return jobs.has(path) and int(jobs[path]["completed_frame"]) >= 0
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


static func _adopt_sealed(path: String) -> void:
	scripts[path] = sealed_scripts[path]
	jobs[path]["cache_hit"] = true
	jobs[path]["sealed_graph"] = true
	jobs[path]["completed_frame"] = Engine.get_process_frames() - int(jobs[path]["entry_frame"])


static func snapshot() -> Dictionary:
	if jobs.is_empty() and not last_snapshot.is_empty():
		return last_snapshot.duplicate(true)
	return {"jobs": jobs.duplicate(true), "peak": peak, "in_flight": in_flight.size(),
		"pending": pending.size(), "confirmed_frame": confirmed_frame,
		"total_peak": total_peak, "external_pending": external_pending.size()}


static func release_completed() -> void:
	if pending.is_empty() and in_flight.is_empty():
		last_snapshot = snapshot()
		active = false
		scripts.clear()
		jobs.clear()

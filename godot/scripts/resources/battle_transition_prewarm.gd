extends Node

const Diagnostic := preload("res://scripts/core/stutter_g_loading_diagnostics.gd")
const Scripts := preload("res://scripts/resources/boot_script_request_queue.gd")
const EntryRequests := preload("res://scripts/core/battle_entry_script_prewarm.gd")
const NODE_NAME := "BattleTransitionPrewarm"
const SCRIPT_BUNDLE := "res://scripts/core/battle_transition_script_bundle.gd"
const LOGO_PATHS := ["res://assets/ui/intro/penguin_logo_wave.png", "res://assets/sounds/logo.wav"]
const SMASHER_SCRIPT := "res://scripts/characters/smasher_player_controller.gd"
const REVERSE_ENV := "STUTTER_H_REV2_DISABLE_TRANSITION_PREWARM_FIXTURE"

var pending: Array[String] = []
var retained: Dictionary = {}
var failed: Dictionary = {}
var terminal_gets: Dictionary = {}
var queued: Array[String] = []
var requested: Dictionary = {}
var engine_submissions: Dictionary = {}
var cache_adoptions: Dictionary = {}
var _script_worker: Thread
var _worker_lock := Mutex.new()
var _worker_queue: Array[String] = []
var _worker_completed: Array[Dictionary] = []
var _worker_stop := false
var _worker_active_path := ""


static func begin(tree: SceneTree, scene_path: String, character: String = "", stage: int = 1) -> Node:
	if tree == null or OS.has_environment(REVERSE_ENV):
		return null
	var host: Node = tree.root.get_node_or_null(NODE_NAME)
	if host == null:
		host = new()
		host.name = NODE_NAME
		tree.root.add_child(host)
	host.request(SCRIPT_BUNDLE)
	host.request(scene_path)
	for path in LOGO_PATHS:
		host.request(path)
	for request_spec in EntryRequests.collect_script_requests(character, stage):
		host.request(str(request_spec["path"]))
	return host


func request(path: String) -> void:
	if path.is_empty() or retained.has(path) or pending.has(path) or queued.has(path) or failed.has(path):
		return
	requested[path] = true
	queued.append(path)
	if path.ends_with(".gd"):
		_worker_lock.lock()
		_worker_queue.append(path)
		_worker_lock.unlock()
	_submit_queued()
	set_process(true)


func _submit_queued() -> void:
	_worker_lock.lock()
	var script_work_pending := not _worker_queue.is_empty()
	_worker_lock.unlock()
	if _script_worker == null and script_work_pending and Scripts.reserve_external(SCRIPT_BUNDLE):
		_script_worker = Thread.new()
		var error := _script_worker.start(Callable(self, "_run_script_worker").bind(Scripts.sealed_scripts.duplicate()))
		if error != OK:
			_script_worker = null
			Scripts.release_external(SCRIPT_BUNDLE)
			_worker_lock.lock()
			for path in _worker_queue:
				failed[path] = true
				queued.erase(path)
			_worker_queue.clear()
			_worker_lock.unlock()
			push_error("Battle script preparation worker failed to start")
	for path in queued.duplicate():
		if path.ends_with(".gd"):
			continue
		# One worker per root, no nested loader task fan-out. The root outlives
		# cancellation and harvests every request, including failed requests.
		if ResourceLoader.load_threaded_request(path, "", false) == OK:
			pending.append(path)
			engine_submissions[path] = true
		else:
			failed[path] = true
			Scripts.release_external(path)
		queued.erase(path)


func _process(_delta: float) -> void:
	# The first actual consumer outranks speculative requests. Preserve the
	# production queue's urgency across the separate menu/worker owner.
	var urgent := Scripts.urgent_paths.keys()
	Scripts.urgent_paths.clear()
	urgent.reverse()
	_worker_lock.lock()
	for path in urgent:
		if _worker_queue.has(str(path)):
			_worker_queue.erase(str(path))
			_worker_queue.push_front(str(path))
	_worker_lock.unlock()
	_harvest_script_completions()
	if _script_worker != null and not _script_worker.is_alive():
		_script_worker.wait_to_finish()
		_script_worker = null
		Scripts.release_external(SCRIPT_BUNDLE)
	for path in pending.duplicate():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var started := Diagnostic.begin()
		if status == ResourceLoader.THREAD_LOAD_LOADED or status == ResourceLoader.THREAD_LOAD_FAILED:
			var resource: Resource = ResourceLoader.load_threaded_get(path)
			terminal_gets[path] = int(terminal_gets.get(path, 0)) + 1
			if resource != null:
				retained[path] = resource
				if resource is Script:
					Scripts.seal_external_graph(resource)
			else:
				failed[path] = true
		else:
			failed[path] = true
		pending.erase(path)
		Diagnostic.finish(Diagnostic.Phase.BOOTSTRAP_HARVEST, started, false, 0, path)
	_submit_queued()
	if pending.is_empty() and queued.is_empty():
		set_process(false)


func _run_script_worker(known_scripts: Dictionary) -> void:
	while true:
		_worker_lock.lock()
		if _worker_stop or _worker_queue.is_empty():
			_worker_active_path = ""
			_worker_lock.unlock()
			return
		var path: String = _worker_queue.pop_front()
		_worker_active_path = path
		_worker_lock.unlock()
		var resource: Resource = known_scripts.get(path)
		var submitted := false
		var terminal_get := false
		var started := Diagnostic.begin()
		if resource == null:
			# One root owns the complete dependency tree until its terminal get.
			# Nested resource reads may overlap, but root construction never does.
			if ResourceLoader.load_threaded_request(path, "Script", false) == OK:
				submitted = true
				resource = ResourceLoader.load_threaded_get(path)
				terminal_get = true
		Diagnostic.finish(Diagnostic.Phase.BOOTSTRAP_HARVEST, started, true, 0, path)
		if resource is Script:
			_remember_script_graph(resource, known_scripts)
		_worker_lock.lock()
		_worker_completed.append({"path": path, "resource": resource,
			"submitted": submitted, "terminal_get": terminal_get})
		_worker_lock.unlock()


static func _remember_script_graph(script: Script, known_scripts: Dictionary) -> void:
	if known_scripts.has(script.resource_path):
		return
	known_scripts[script.resource_path] = script
	for value in script.get_script_constant_map().values():
		_remember_constant(value, known_scripts)
	var base := script.get_base_script()
	if base != null:
		_remember_script_graph(base, known_scripts)


static func _remember_constant(value: Variant, known_scripts: Dictionary) -> void:
	if value is Script:
		_remember_script_graph(value, known_scripts)
	elif value is Array:
		for item in value:
			_remember_constant(item, known_scripts)
	elif value is Dictionary:
		for item in value.values():
			_remember_constant(item, known_scripts)


func _harvest_script_completions() -> void:
	_worker_lock.lock()
	var completed := _worker_completed
	_worker_completed = []
	_worker_lock.unlock()
	for result in completed:
		var path := str(result["path"])
		if bool(result["submitted"]):
			engine_submissions[path] = true
		if bool(result["terminal_get"]):
			terminal_gets[path] = 1
		var resource: Resource = result["resource"]
		if resource is Script:
			retained[path] = resource
			Scripts.seal_external_graph(resource)
			if not bool(result["submitted"]):
				cache_adoptions[path] = true
		else:
			failed[path] = true
		queued.erase(path)


func get_wait_diagnostics() -> Dictionary:
	_worker_lock.lock()
	var result := {"active_script_root": _worker_active_path,
		"queued_roots": _worker_queue.size(), "completed_unharvested": _worker_completed.size()}
	_worker_lock.unlock()
	return result


func is_ready(scene_path: String) -> bool:
	# Gameplay bundles may keep compiling behind the battle loading screen.
	# Only the first-frame dependency set owns the scene-change barrier.
	if pending.has(SCRIPT_BUNDLE) or pending.has(scene_path) or queued.has(SCRIPT_BUNDLE) or queued.has(scene_path):
		return false
	for path in LOGO_PATHS:
		if pending.has(path) or queued.has(path):
			return false
	return true


func get_scene(scene_path: String) -> PackedScene:
	return retained.get(scene_path) as PackedScene


func _exit_tree() -> void:
	# Application shutdown only: keep requester ownership through cancellation.
	_worker_lock.lock()
	_worker_stop = true
	_worker_queue.clear()
	_worker_lock.unlock()
	if _script_worker != null:
		_script_worker.wait_to_finish()
		_script_worker = null
		Scripts.release_external(SCRIPT_BUNDLE)
	_harvest_script_completions()
	for path in pending:
		ResourceLoader.load_threaded_get(path)
		terminal_gets[path] = int(terminal_gets.get(path, 0)) + 1
		Scripts.release_external(path)
	pending.clear()
	queued.clear()
	retained.clear()

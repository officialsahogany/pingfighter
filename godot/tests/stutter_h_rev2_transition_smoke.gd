extends SceneTree

const Transition := preload("res://scripts/resources/battle_transition_prewarm.gd")
const Resources := preload("res://scripts/resources/project_resource_loader.gd")
const Scripts := preload("res://scripts/resources/boot_script_request_queue.gd")
var failures: Array[String] = []

class InputOwner:
	extends Node
	var finished := false
	var requested: Array[String] = []
	var fullscreen_calls := 0
	func _is_boot_warmup_finished() -> bool:
		return finished
	func _get_module(key: String) -> Object:
		requested.append(key)
		return self if key == "battle_view_layout" else null
	func toggle_fullscreen(_window: Window) -> void:
		fullscreen_calls += 1
	func queue_redraw() -> void:
		pass

class CacheWork:
	extends RefCounted
	var count := 0
	func prewarm_initialization_step(_reset: bool, _threaded: bool) -> bool:
		OS.delay_usec(6000)
		count += 1
		return count >= 10
	func get_initialization_prewarm_debug_label() -> String:
		return str(count)

class ConsumerOwner:
	extends RefCounted
	var registry := preload("res://scripts/resources/gameplay_module_registry.gd").new()
	var instance_requests: Array[String] = []
	var script_requests := 0
	func _get_module(key: String) -> Object:
		return registry.get_instance(key)
	func request_threaded_script(key: String) -> bool:
		script_requests += 1
		return registry.request_threaded_script(key)
	func is_threaded_script_ready(key: String) -> bool:
		return registry.is_threaded_script_ready(key)
	func request_threaded_instance(key: String) -> bool:
		instance_requests.append(key)
		return registry.request_threaded_instance(key)
	func is_threaded_instance_ready(key: String) -> bool:
		return registry.is_threaded_instance_ready(key)

class LogoOwner:
	extends Node
	var selected_character_type := "smasher"
	var current_stage := 1
	var work := CacheWork.new()
	func _get_module(key: String) -> Object:
		return work if key == "active_item_runtime" else null
	func _get_cached_module(key: String) -> Object:
		return _get_module(key)
	func request_threaded_script(_key: String, _subthreads: bool = true) -> bool:
		return true
	func is_threaded_script_ready(key: String) -> bool:
		return key == "active_item_runtime"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene_path := "res://scenes/main.tscn"
	var host: Node = Transition.begin(self, scene_path, "viper")
	_expect(host != null, "production menu transition must create the root requester")
	if host == null:
		_finish()
		return
	var requests: int = host.requested.size()
	_expect(not host.requested.has(Transition.SMASHER_SCRIPT), "Viper selection does not request the Smasher controller")
	var again: Node = Transition.begin(self, scene_path, "viper")
	_expect(again == host and host.requested.size() == requests,
		"reentry reuses requester without duplicating pending engine requests")
	Transition.begin(self, scene_path, "smasher")
	_expect(host.requested.has(Transition.SMASHER_SCRIPT), "Smasher selection requests its actual controller")
	requests = host.requested.size()
	Scripts.begin()
	for path in host.requested:
		if str(path).ends_with(".gd"):
			Scripts.enqueue(str(path), false)
	var deadline := Time.get_ticks_msec() + 45000
	while (not host.pending.is_empty() or not host.queued.is_empty()) and Time.get_ticks_msec() < deadline:
		Scripts.pump()
		_expect(Scripts.in_flight.size() + Scripts.external_pending.size() <= Scripts.MAX_IN_FLIGHT,
			"menu and boot share the eight-script engine window")
		for path in Scripts.external_pending:
			_expect(not Scripts.is_ready(str(path)), "external requester must terminally close before adoption")
		await process_frame
	Scripts.pump()
	for job in Scripts.jobs.values():
		_expect(int(job["submitted_frame"]) == -1 and int(job["completed_frame"]) >= 0,
			"boot adopts menu's compiled script without a duplicate engine request")
	if not host.pending.is_empty() or not host.queued.is_empty() or not host.failed.is_empty():
		print("H2_INCOMPLETE_QUEUE host=%s pending=%s queued=%s failed=%s" % [
			str(host.get_wait_diagnostics()), str(host.pending), str(host.queued), str(host.failed)])
	Scripts.release_completed()
	_expect(host.pending.is_empty() and host.queued.is_empty() and host.failed.is_empty(), "all real resource requests terminally succeed")
	_expect(host.is_ready(scene_path), "first-frame barrier opens after its resources complete")
	for path in host.terminal_gets:
		_expect(int(host.terminal_gets[path]) == 1, "one terminal get per owned request: " + str(path))
	_expect(host.terminal_gets.size() == host.engine_submissions.size(), "every submitted engine request is terminally closed")
	_expect(host.engine_submissions.size() + host.cache_adoptions.size() == requests, "each planned path has a terminal engine owner or previously sealed cache")
	var packed: PackedScene = host.get_scene(scene_path)
	_expect(packed != null, "production main PackedScene is retained")
	if packed != null:
		var scene := packed.instantiate()
		_expect(scene.get("gameplay_modules") != null and scene.get("scene_state") != null,
			"retained main scene instantiates its production registry and state")
		scene.free()
	var input_script := ResourceLoader.get_cached_ref("res://scripts/core/battle_scene_input_controller.gd") as Script
	var resource_controller_script := ResourceLoader.get_cached_ref("res://scripts/core/battle_boot_resource_prewarm_controller.gd") as Script
	var resource_controller: Object = resource_controller_script.new()
	var consumer_owner := ConsumerOwner.new()
	var node_key := "stage1_han_miryang_prologue_overlay_host"
	_expect(resource_controller.prewarm_registered_consumer_step(Callable(consumer_owner, "_get_module"), node_key),
		"registered Node script is ready without constructing a detached host")
	_expect(consumer_owner.instance_requests.is_empty() and consumer_owner.registry.get_cached_instance(node_key) == null,
		"registry preparation leaves Node construction and lifetime with its scene owner")
	var requests_before_repeat := consumer_owner.script_requests
	resource_controller.prewarm_registered_consumer_step(Callable(consumer_owner, "_get_module"), node_key)
	_expect(consumer_owner.script_requests == requests_before_repeat,
		"completed catalog consumers do not reopen the script queue on every boot frame")
	var ref_key := "stage1_fallback_pillar_renderer"
	deadline = Time.get_ticks_msec() + 5000
	while not resource_controller.prewarm_registered_consumer_step(Callable(consumer_owner, "_get_module"), ref_key) and Time.get_ticks_msec() < deadline:
		await process_frame
	_expect(consumer_owner.instance_requests.has(ref_key) and consumer_owner.registry.get_cached_instance(ref_key) is RefCounted,
		"registered RefCounted pillar renderer still prewarms through the actual instance owner")
	consumer_owner.registry.clear_all()
	var input: Object = input_script.new()
	var input_owner := InputOwner.new()
	root.add_child(input_owner)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	var pause := InputEventJoypadButton.new()
	pause.button_index = JOY_BUTTON_START
	pause.pressed = true
	for blocked_event in [escape, pause]:
		input.handle_unhandled_input(blocked_event, input_owner, null, Callable(input_owner, "_get_module"), {})
		_expect(input_owner.requested.is_empty() and not paused,
			"boot ESC/gamepad pause is consumed without modal construction, scene exit, or tree pause")
	var motion := InputEventMouseMotion.new()
	input.handle_unhandled_input(motion, input_owner, null, Callable(input_owner, "_get_module"), {})
	_expect(input_owner.requested.is_empty(), "boot mouse input never constructs inactive gameplay/modal graphs")
	var fullscreen := InputEventKey.new()
	fullscreen.keycode = KEY_F11
	fullscreen.pressed = true
	input.handle_unhandled_input(fullscreen, input_owner, null, Callable(input_owner, "_get_module"), {})
	_expect(input_owner.fullscreen_calls == 1, "system fullscreen shortcut remains available during boot")
	input_owner.requested.clear()
	input_owner.finished = true
	input.handle_unhandled_input(motion, input_owner, null, Callable(input_owner, "_get_module"), {})
	_expect(input_owner.requested.has("tower_start_card_state"), "completed boot preserves the pre-intro modal route as the opposite leg")
	input_owner.queue_free()
	# A completed engine-owned audio resource must be adopted by identity. The
	# helper must never call a loader again merely to peek an existing resource.
	var logo_path := "res://assets/sounds/logo.wav"
	_expect(Resources._get_resource_loader_audio_stream(logo_path) == host.retained.get(logo_path),
		"resource cache peek retains the actual terminal resource")
	# Exercise the actual worker-to-owner handoff with a negative intake result.
	# Valid cached audio isolates metadata propagation from decoder errors.
	var audio_paths: Array[String] = [logo_path]
	Resources.begin_boot_audio_requests(audio_paths)
	var audio_request := ResourceLoader.load_threaded_request(logo_path, "AudioStream", false)
	_expect(audio_request == OK, "audio worker fixture owns a native request")
	if audio_request == OK:
		var audio_worker := Thread.new()
		var harvester := Resources.ThreadedResourceHarvester.new()
		var intake := func(_path: String) -> String: return "fixture_invalid_header"
		var started := audio_worker.start(Callable(harvester, "harvest_batch").bind(audio_paths, intake))
		_expect(started == OK, "audio intake worker starts")
		if started == OK:
			while audio_worker.is_alive():
				await process_frame
			Resources._store_boot_audio_batch_harvest(audio_worker.wait_to_finish())
			_expect(Resources.boot_audio_jobs[logo_path]["terminal_gets"] == 1,
				"audio worker completes its request exactly once")
			_expect(Resources._get_threaded_audio_batch_metadata(logo_path).get("intake_issue") == "fixture_invalid_header",
				"negative intake evidence survives worker harvest and cache adoption")
		else:
			ResourceLoader.load_threaded_get(logo_path)
	Resources.boot_audio_pending.clear()
	var warmup_script := ResourceLoader.get_cached_ref("res://scripts/core/battle_boot_warmup_controller.gd") as Script
	_expect(warmup_script != null, "transition bundle includes the production warmup controller")
	if warmup_script != null:
		var warmup: Object = warmup_script.new()
		var logo_owner := LogoOwner.new()
		root.add_child(logo_owner)
		warmup.boot_warmup_step = 2
		warmup.run_logo_intro_warmup_step(Callable(logo_owner, "_get_module"))
		_expect(logo_owner.work.count > 0 and logo_owner.work.count <= 2,
			"production logo callback advances ready cache slices within its cooperative 8ms budget")
		_expect(warmup.boot_warmup_step == 2 and not warmup.boot_warmup_finished,
			"logo cache work preserves the ordered boot frontier and completion barrier")
		logo_owner.queue_free()
	host.queue_free()
	await process_frame
	_finish()


func _expect(value: bool, message: String) -> void:
	if not value:
		failures.append(message)


func _finish() -> void:
	for failure in failures:
		push_error(failure)
	print("stutter_h_rev2_transition_smoke: %s failures=%d" % ["ok" if failures.is_empty() else "FAILED", failures.size()])
	quit(0 if failures.is_empty() else 1)

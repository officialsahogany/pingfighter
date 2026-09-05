extends RefCounted

const BootScriptQueue := preload("res://scripts/resources/boot_script_request_queue.gd")

const SERVICE_SCRIPT_PATH_BY_FIELD := {
	"_reward_plan_builder": "res://scripts/core/stage_clear_result_reward_plan_builder.gd",
	"_stage_snapshot_builder": "res://scripts/core/stage_clear_result_stage_snapshot_builder.gd",
	"_finish_flow_handler": "res://scripts/core/stage_clear_result_finish_flow_handler.gd",
	"_immediate_reward_flow_handler": "res://scripts/core/stage_clear_result_immediate_reward_flow_handler.gd",
	"_input_flow_handler": "res://scripts/core/stage_clear_result_input_flow_handler.gd",
	"_plaza_enter_flow_handler": "res://scripts/core/stage_clear_result_plaza_enter_flow_handler.gd",
	"_prewarm_flow_handler": "res://scripts/core/stage_clear_result_prewarm_flow_handler.gd",
	"_reward_grant_handler": "res://scripts/core/stage_clear_result_reward_grant_handler.gd",
	"_mythic_acquisition_handler": "res://scripts/core/stage_clear_result_mythic_acquisition_handler.gd",
	"_runtime_context_handler": "res://scripts/core/stage_clear_result_runtime_context_handler.gd",
	"_scene_config_builder": "res://scripts/core/stage_clear_result_scene_config_builder.gd",
	"_scene_shell_handler": "res://scripts/core/stage_clear_result_scene_shell_handler.gd",
	"_scene_spawn_flow_handler": "res://scripts/core/stage_clear_result_scene_spawn_flow_handler.gd",
	"_screen_status_handler": "res://scripts/core/stage_clear_result_screen_status_handler.gd",
	"_screen_state_handler": "res://scripts/core/stage_clear_result_screen_state_handler.gd",
	"_show_flow_handler": "res://scripts/core/stage_clear_result_show_flow_handler.gd",
	"_starpoint_choice_handler": "res://scripts/core/stage_clear_result_starpoint_choice_handler.gd",
	"_update_flow_handler": "res://scripts/core/stage_clear_result_update_flow_handler.gd",
	"_plaza_save_store": "res://scripts/plaza/plaza_save_store.gd",
	"_plaza_progress_handler": "res://scripts/core/stage_clear_result_plaza_progress_handler.gd",
	"_plaza_scene_handler": "res://scripts/core/stage_clear_result_plaza_scene_handler.gd",
}

const FIELD_NAMES := [
	"_reward_plan_builder",
	"_stage_snapshot_builder",
	"_finish_flow_handler",
	"_immediate_reward_flow_handler",
	"_input_flow_handler",
	"_plaza_enter_flow_handler",
	"_prewarm_flow_handler",
	"_reward_grant_handler",
	"_mythic_acquisition_handler",
	"_runtime_context_handler",
	"_scene_config_builder",
	"_scene_shell_handler",
	"_scene_spawn_flow_handler",
	"_screen_status_handler",
	"_screen_state_handler",
	"_show_flow_handler",
	"_starpoint_choice_handler",
	"_update_flow_handler",
	"_plaza_save_store",
	"_plaza_progress_handler",
	"_plaza_scene_handler",
]
const PREWARM_SERVICE_FIELDS := FIELD_NAMES
const PREWARM_SERVICE_TIME_BUDGET_USEC := 8000
const SLOW_SERVICE_PHASE_USEC := 50_000
const MAX_CONCURRENT_SERVICE_REQUESTS := 8

static var _shared_service_request_queue: Array[String] = []
static var _shared_service_active_paths: Dictionary = {}
static var _shared_service_submitted_paths: Dictionary = {}
static var _shared_service_requests_initialized := false

var _prewarm_service_index := 0
var _threaded_service_requests: Dictionary = {}
var _prewarm_services_complete := false
var _prewarm_requests_submitted := false
var _prewarm_pending_fields: Array[String] = []
var _prewarm_pending_cursor := 0


func build_services() -> Dictionary:
	var services: Dictionary = {}
	for field_name in FIELD_NAMES:
		services[field_name] = create_service(str(field_name))
	return services


func apply_to_screen(screen: Object) -> void:
	if screen == null:
		return
	for field_name in FIELD_NAMES:
		screen.set(str(field_name), null)


func create_service(field_name: String) -> Object:
	var path := str(SERVICE_SCRIPT_PATH_BY_FIELD.get(field_name, ""))
	if path == "":
		return null
	var script: Variant = load(path)
	if script is Script:
		return script.new()
	return null


static func request_all_service_scripts_threaded() -> void:
	if BootScriptQueue.active:
		return
	# The result shell is requested after audio at boot step 8. Queue every lazy
	# service at that boundary. A small worker window avoids the measured memory
	# exhaustion from 21 independent compilers while pump calls across steps 9-17
	# still overlap the entire queue with unrelated boot work.
	if not _shared_service_requests_initialized:
		_shared_service_request_queue.clear()
		_shared_service_active_paths.clear()
		_shared_service_submitted_paths.clear()
		for field_name_value in PREWARM_SERVICE_FIELDS:
			var path := str(SERVICE_SCRIPT_PATH_BY_FIELD.get(str(field_name_value), ""))
			if path != "":
				_shared_service_request_queue.append(path)
		_shared_service_requests_initialized = true
		print("[BootWarmup-Slice] result_services=request_window max_concurrent=%d total=%d" % [
			MAX_CONCURRENT_SERVICE_REQUESTS,
			_shared_service_request_queue.size(),
		])
	# The boot controller opens the measured-safe bounded dispatch window after the
	# latency-critical step-11 script barrier. Direct result-screen callers pump
	# from prewarm_services_step().


static func pump_service_script_requests() -> void:
	if BootScriptQueue.active:
		for path in SERVICE_SCRIPT_PATH_BY_FIELD.values():
			BootScriptQueue.enqueue(str(path), false)
		BootScriptQueue.pump()
		return
	if not _shared_service_requests_initialized:
		return
	for path_value in _shared_service_active_paths.keys():
		var path := str(path_value)
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_shared_service_active_paths.erase(path)
	while (
		_shared_service_active_paths.size() < MAX_CONCURRENT_SERVICE_REQUESTS
		and not _shared_service_request_queue.is_empty()
	):
		var path := str(_shared_service_request_queue.pop_front())
		_shared_service_submitted_paths[path] = true
		var status: int = ResourceLoader.load_threaded_get_status(path)
		if status == 0:
			ResourceLoader.load_threaded_request(path, "Script", false)
			status = ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_shared_service_active_paths[path] = true


static func is_service_script_request_submitted(path: String) -> bool:
	return _shared_service_submitted_paths.has(path)


static func has_queued_or_active_service_script_request() -> bool:
	if BootScriptQueue.active:
		for path in SERVICE_SCRIPT_PATH_BY_FIELD.values():
			if not BootScriptQueue.is_ready(str(path)):
				return true
		return false
	return (
		not _shared_service_request_queue.is_empty()
		or not _shared_service_active_paths.is_empty()
	)


func prewarm_services_step(
	screen: Object,
	budget_usec: int = PREWARM_SERVICE_TIME_BUDGET_USEC
) -> bool:
	if _prewarm_services_complete:
		return true
	if screen == null:
		_reset_prewarm_state()
		return true
	_ensure_all_service_requests_submitted()
	var deadline_usec := Time.get_ticks_usec() + maxi(budget_usec, 0)
	var checked_without_completion := 0
	while (
		not _prewarm_pending_fields.is_empty()
		and checked_without_completion < _prewarm_pending_fields.size()
	):
		if _prewarm_pending_cursor >= _prewarm_pending_fields.size():
			_prewarm_pending_cursor = 0
		var field_name := _prewarm_pending_fields[_prewarm_pending_cursor]
		_set_prewarm_service_index_from_field(field_name)
		var existing: Variant = (
			screen.call("get_cached_service", field_name)
			if screen.has_method("get_cached_service")
			else screen.get(field_name)
		)
		if existing is Object:
			_complete_current_pending_service()
			checked_without_completion = 0
		elif not _try_harvest_pending_service(screen, field_name):
			_prewarm_pending_cursor += 1
			checked_without_completion += 1
		else:
			_complete_current_pending_service()
			checked_without_completion = 0
		if Time.get_ticks_usec() >= deadline_usec:
			break
	if _prewarm_pending_fields.is_empty():
		_prewarm_service_index = 0
		_prewarm_services_complete = true
		return true
	return false


func _ensure_all_service_requests_submitted() -> void:
	if _prewarm_requests_submitted:
		return
	request_all_service_scripts_threaded()
	_prewarm_pending_fields.clear()
	for field_name_value in PREWARM_SERVICE_FIELDS:
		var field_name := str(field_name_value)
		var path := str(SERVICE_SCRIPT_PATH_BY_FIELD.get(field_name, ""))
		_prewarm_pending_fields.append(field_name)
		if path != "":
			_threaded_service_requests[path] = true
	_prewarm_pending_cursor = 0
	_prewarm_requests_submitted = true


func _try_harvest_pending_service(screen: Object, field_name: String) -> bool:
	var path := str(SERVICE_SCRIPT_PATH_BY_FIELD.get(field_name, ""))
	if path == "":
		return true
	if BootScriptQueue.jobs.has(path):
		if not BootScriptQueue.is_ready(path):
			return false
		var boot_script: Variant = BootScriptQueue.scripts.get(path)
		if boot_script is Script:
			screen.set(field_name, boot_script.new())
		else:
			screen.set(field_name, create_service(field_name))
		_threaded_service_requests.erase(path)
		return true
	pump_service_script_requests()
	if not is_service_script_request_submitted(path):
		return false
	var status := ResourceLoader.load_threaded_get_status(path)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return false
	_threaded_service_requests.erase(path)
	var started_usec := Time.get_ticks_usec()
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		var script: Variant = ResourceLoader.load_threaded_get(path)
		if script is Script:
			screen.set(field_name, script.new())
	else:
		screen.set(field_name, create_service(field_name))
	_log_slow_service_phase(field_name, path, Time.get_ticks_usec() - started_usec)
	pump_service_script_requests()
	return true


func _complete_current_pending_service() -> void:
	if _prewarm_pending_fields.is_empty():
		return
	_prewarm_pending_fields.remove_at(_prewarm_pending_cursor)
	if _prewarm_pending_cursor >= _prewarm_pending_fields.size():
		_prewarm_pending_cursor = 0


func _set_prewarm_service_index_from_field(field_name: String) -> void:
	_prewarm_service_index = PREWARM_SERVICE_FIELDS.find(field_name)


func _log_slow_service_phase(field_name: String, path: String, elapsed_usec: int) -> void:
	if elapsed_usec < SLOW_SERVICE_PHASE_USEC:
		return
	print("[BootWarmup-Slice] result_service=%s path=%s phase=harvest elapsed=%.2fms" % [
		field_name,
		path,
		float(elapsed_usec) / 1000.0,
	])


func _reset_prewarm_state() -> void:
	_prewarm_service_index = 0
	_prewarm_pending_cursor = 0
	_prewarm_pending_fields.clear()
	_threaded_service_requests.clear()
	_prewarm_requests_submitted = false


func ensure_prewarm_services(screen: Object) -> void:
	if screen == null:
		return
	for field_name_value in PREWARM_SERVICE_FIELDS:
		var field_name := str(field_name_value)
		var existing: Variant = (
			screen.call("get_cached_service", field_name)
			if screen.has_method("get_cached_service")
			else screen.get(field_name)
		)
		if not (existing is Object):
			screen.set(field_name, create_service(field_name))
	_reset_prewarm_state()
	_prewarm_services_complete = true


func get_prewarm_services_debug_label() -> String:
	if _prewarm_services_complete:
		return "handler_services_done"
	if _prewarm_pending_fields.is_empty():
		return "handler_services_finalize"
	if _prewarm_pending_cursor >= _prewarm_pending_fields.size():
		return "handler_services_poll"
	var field_name := _prewarm_pending_fields[_prewarm_pending_cursor]
	return "handler_%02d_%s" % [
		PREWARM_SERVICE_FIELDS.find(field_name),
		field_name.trim_prefix("_"),
	]


func are_prewarm_services_complete() -> bool:
	return _prewarm_services_complete


func has_prewarm_service_request_in_flight() -> bool:
	if has_queued_or_active_service_script_request():
		return true
	for path_value in _threaded_service_requests.keys():
		if ResourceLoader.load_threaded_get_status(str(path_value)) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return true
	return false


func get_field_names() -> Array:
	return FIELD_NAMES.duplicate()


func has_service_field(field_name: String) -> bool:
	return FIELD_NAMES.has(field_name)

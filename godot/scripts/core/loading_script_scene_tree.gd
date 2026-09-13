extends SceneTree

const ScriptLoadingCursor := preload("res://scripts/resources/loading_prewarm_cursor.gd")
const ScriptResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")


func _initialize() -> void:
	# Native SceneTree routes window close through its root Window, rather than
	# forwarding that notification to every custom MainLoop script.
	root.close_requested.connect(_close_loading_script)


func _notification(what: int) -> void:
	if what == Window.NOTIFICATION_WM_CLOSE_REQUEST:
		_close_loading_script()


func _close_loading_script() -> void:
	_finish_script_loading()
	quit()


func _finalize() -> void:
	# MainLoop finalization runs after the root has been deleted. Do not access
	# scene nodes here; script resources and native threads still have owners.
	_finish_script_loading()
	if OS.get_environment("L1_SCRIPT_SHUTDOWN_TRACE") == "1":
		var state := ScriptResourceLoader.get_threaded_resource_harvest_diagnostics_for_tests()
		print("L1_SCRIPT_FINALIZED pool=%d worker_retained=%s" % [ScriptLoadingCursor.active_task_count(), state.worker_retained])


func _finish_script_loading() -> void:
	if OS.get_environment("L1_DISABLE_SCRIPT_SHUTDOWN") == "1":
		return
	ScriptLoadingCursor.begin_shutdown()
	ScriptResourceLoader.finish_loading_harvest()

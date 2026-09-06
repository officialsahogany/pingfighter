@tool
extends EditorPlugin

var _timer: Timer = null
var _lifecycle_only := false
var _lifecycle_started_msec := 0
var _lifecycle_play_requested := false
var _lifecycle_idle_samples := 0
var _lifecycle_result_path := ""


func _enter_tree() -> void:
	if OS.get_environment("STUTTER_F_EDITOR_OBSERVER_OUTPUT").is_empty():
		return
	_lifecycle_only = OS.get_environment("STUTTER_F_EDITOR_LIFECYCLE_ONLY") == "1"
	_lifecycle_started_msec = Time.get_ticks_msec()
	if _lifecycle_only:
		var case_path := OS.get_environment("STUTTER_F_EDITOR_CASE")
		var control: Variant = JSON.parse_string(FileAccess.get_file_as_string(case_path))
		if control is Dictionary:
			_lifecycle_result_path = str(control.get("output", "")).path_join("battle.json")
	_timer = Timer.new()
	_timer.wait_time = 5.0
	_timer.timeout.connect(_record_output_count)
	add_child(_timer)
	_timer.start()


func _exit_tree() -> void:
	if is_instance_valid(_timer):
		_timer.stop()
		_timer.queue_free()
	_timer = null


func _record_output_count() -> void:
	if not is_inside_tree():
		return
	var base: Control = EditorInterface.get_base_control()
	if base == null or not base.is_inside_tree() or base.get_window() == null:
		return
	var counts: Array[Dictionary] = []
	for label: RichTextLabel in base.find_children("*", "RichTextLabel", true, false):
		var ancestor: Node = label.get_parent()
		while ancestor != null and ancestor != base:
			if ancestor.get_class() == "EditorLog":
				counts.append({"path": str(label.get_path()), "line_count": label.get_line_count()})
				break
			ancestor = ancestor.get_parent()
	var path := OS.get_environment("STUTTER_F_EDITOR_OBSERVER_OUTPUT")
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file == null:
		return
	file.seek_end()
	file.store_line(JSON.stringify({"msec": Time.get_ticks_msec(), "unix_sec": Time.get_unix_time_from_system(),
		"editor_pid": OS.get_process_id(), "playing": EditorInterface.is_playing_scene(),
		"window_mode": base.get_window().mode, "output_counts": counts}))
	file.close()
	_tick_owned_lifecycle()


func _tick_owned_lifecycle() -> void:
	if not _lifecycle_only or not is_inside_tree():
		return
	# This opt-in checks only the tool host's lifecycle. Window placement and the
	# covered/minimized observer comparison remain manual, with separate evidence.
	if Time.get_ticks_msec() - _lifecycle_started_msec > 600_000:
		push_error("F7 lifecycle diagnostic timed out")
		EditorInterface.stop_playing_scene()
		get_tree().quit(1)
		return
	if not _lifecycle_play_requested:
		var filesystem := EditorInterface.get_resource_filesystem()
		if filesystem == null or filesystem.is_scanning():
			return
		_lifecycle_play_requested = true
		EditorInterface.play_main_scene()
		print("F7_LIFECYCLE_PLAY_REQUESTED placement=unchanged acceptance=lifecycle_only")
		return
	if EditorInterface.is_playing_scene() or not FileAccess.file_exists(_lifecycle_result_path):
		_lifecycle_idle_samples = 0
		return
	var result: Variant = JSON.parse_string(FileAccess.get_file_as_string(_lifecycle_result_path))
	if not (result is Dictionary) or not bool(result.get("collected", false)):
		push_error("F7 lifecycle game did not collect; shutting down owned editor")
		_timer.stop()
		get_tree().quit(1)
		return
	_lifecycle_idle_samples += 1
	if _lifecycle_idle_samples >= 2:
		_timer.stop()
		print("F7_LIFECYCLE_NORMAL_QUIT game_collected=true game_playing=false idle_samples=2")
		get_tree().quit(0)

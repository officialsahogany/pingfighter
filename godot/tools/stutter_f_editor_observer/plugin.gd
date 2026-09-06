@tool
extends EditorPlugin

var _timer: Timer = null


func _enter_tree() -> void:
	if OS.get_environment("STUTTER_F_EDITOR_OBSERVER_OUTPUT").is_empty():
		return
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

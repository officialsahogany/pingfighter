extends SceneTree

const PrivateProject := preload("res://tests/support/tower_ascent_resume_private_project.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var token := "tower_s4_s7_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var project := PrivateProject.create(token)
	if not bool(project.ok):
		push_error("S7 private project failed: " + str(project))
		quit(1)
		return
	if not PrivateProject.child_launch_allowed():
		quit(75)
		return
	var log := str(project.path).path_join("s7_%d.log" % OS.get_process_id())
	var args := PackedStringArray(["--headless", "--path", project.path, "--log-file", log,
		"--script", "res://tests/support/tower_ascent_resume_entry_polish_fixture.gd", "--", "--s4-token=" + token])
	var pid := OS.create_process(OS.get_executable_path(), args, false)
	if pid <= 0:
		quit(1)
		return
	var deadline := Time.get_ticks_msec() + 240000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		await create_timer(0.05).timeout
	if OS.is_process_running(pid):
		OS.kill(pid) # Only this supervisor's child.
		push_error("S7 child timed out")
		quit(1)
		return
	var code := OS.get_process_exit_code(pid)
	var output := FileAccess.get_file_as_string(log)
	print(output)
	print("S7_CHILD_EXIT=%d log=%s" % [code, log])
	var ok := code == 0 and output.contains("S7_CHILD: ok") and not output.contains("ERROR:")
	if ok: print("tower_ascent_resume_entry_polish_smoke: ok")
	quit(0 if ok else 1)

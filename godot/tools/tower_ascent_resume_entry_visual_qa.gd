extends SceneTree

const PrivateProject := preload("res://tests/support/tower_ascent_resume_private_project.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var token := "tower_s4_visual_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var project := PrivateProject.create(token)
	if not bool(project.ok):
		push_error("S4 visual private project failed: " + str(project))
		quit(1)
		return
	var log := str(project.path).path_join("visual_%d.log" % OS.get_process_id())
	var arguments := PackedStringArray([
		"--path", project.path, "--windowed", "--resolution", "2020x1246",
		"--rendering-method", "mobile", "--rendering-driver", "vulkan",
		"--log-file", log, "--script", "res://tests/support/tower_ascent_resume_visual_fixture.gd",
		"--", "--s4-token=" + token])
	if OS.get_cmdline_user_args().has("--s4-menu-only"): arguments.append("--s4-menu-only")
	if not PrivateProject.child_launch_allowed():
		quit(75)
		return
	var pid := OS.create_process(OS.get_executable_path(), arguments, false)
	if pid <= 0:
		quit(1)
		return
	print("S4_VULKAN_CHILD pid=%d token=%s" % [pid, token])
	var deadline := Time.get_ticks_msec() + 360000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline: await create_timer(0.1).timeout
	if OS.is_process_running(pid):
		OS.kill(pid) # Only this QA child.
		push_error("S4 Vulkan child timed out")
		quit(1)
		return
	var code := OS.get_process_exit_code(pid)
	var output := FileAccess.get_file_as_string(log)
	print(output)
	print("S4_VULKAN_CHILD_EXIT=%d log=%s" % [code, log])
	var ok := code == 0 and output.contains("S4_VULKAN_CHILD: ok") and not output.contains("ERROR:")
	if ok: print("tower_ascent_resume_entry_visual_qa: ok")
	quit(0 if ok else 1)

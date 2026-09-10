extends SceneTree

const PrivateProject := preload("res://tests/support/tower_ascent_resume_private_project.gd")
var _failures: Array[String] = []
var _checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var token := "tower_s6_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var project := PrivateProject.create(token)
	_expect(bool(project.ok), "private project before autoloads: " + str(project.get("reason", "ok")))
	if bool(project.ok):
		for mode in ["write", "read"]:
			if not PrivateProject.child_launch_allowed():
				quit(75)
				return
			var log := str(project.path).path_join("s6_%s_%d.log" % [mode, OS.get_process_id()])
			var args := PackedStringArray(["--headless", "--path", str(project.path), "--log-file", log,
				"--script", "res://tests/support/tower_ascent_run_end_discard_fixture.gd", "--",
				"--s6-mode=" + mode, "--s6-token=" + token])
			var pid := OS.create_process(OS.get_executable_path(), args, false)
			_expect(pid > 0, "fresh child started: " + mode)
			if pid <= 0: break
			var deadline := Time.get_ticks_msec() + 180000
			while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
				await create_timer(0.05).timeout
			if OS.is_process_running(pid):
				OS.kill(pid) # Only the child created here.
				_expect(false, "child timeout: " + mode)
				break
			var code := OS.get_process_exit_code(pid)
			var output := FileAccess.get_file_as_string(log)
			print(output)
			print("S6_CHILD_EXIT mode=%s pid=%d exit=%d log=%s" % [mode, pid, code, log])
			_expect(code == 0, "real child exit: " + mode)
			_expect(output.contains("S6_CHILD_DONE mode=%s failures=0" % mode), "terminal proof: " + mode)
			_expect(not output.contains("SCRIPT ERROR:") and not output.contains("ERROR:"), "no engine errors: " + mode)
	print("S6_SUPERVISOR assertions=%d failures=%s ember=%s" % [_checks, JSON.stringify(_failures), OS.get_environment("TOWER_ASCENT_EMBER_RULES")])
	if _failures.is_empty(): print("tower_ascent_run_end_discard_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)

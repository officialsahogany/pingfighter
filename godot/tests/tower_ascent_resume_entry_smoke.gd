extends SceneTree

# The supervisor never reads or writes a live save slot. Both children receive
# their own project/user directory before the engine creates any autoload.
const PrivateProject := preload("res://tests/support/tower_ascent_resume_private_project.gd")
var _failures: Array[String] = []
var _checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var token := "tower_s4_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var project := PrivateProject.create(token)
	_expect(bool(project.ok), "private project created before autoloads: " + str(project.get("reason", "ok")))
	if bool(project.ok):
		for mode in ["write", "read"]:
			if not PrivateProject.child_launch_allowed():
				quit(75) # BLOCKED, not a semantic counterproof.
				return
			var log := str(project.path).path_join("s4_%s_%d.log" % [mode, OS.get_process_id()])
			var args := PackedStringArray(["--headless", "--path", str(project.path), "--log-file", log,
				"--script", "res://tests/support/tower_ascent_resume_entry_fixture.gd", "--",
				"--s4-mode=" + mode, "--s4-token=" + token])
			var pid := OS.create_process(OS.get_executable_path(), args, false)
			_expect(pid > 0, "fresh process started: " + mode)
			if pid <= 0: break
			var deadline := Time.get_ticks_msec() + 240000
			while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
				await create_timer(0.05).timeout
			if OS.is_process_running(pid):
				OS.kill(pid) # Only the child this seal created.
				_expect(false, "child timed out: " + mode)
				break
			var child_exit: int = int(OS.call("get_process_exit_code", pid)) if OS.has_method("get_process_exit_code") else -1
			print("S4_CHILD_EXIT mode=%s pid=%d exit=%d" % [mode, pid, child_exit])
			_expect(child_exit == 0, "real child exit code: " + mode)
			var output := FileAccess.get_file_as_string(log) if FileAccess.file_exists(log) else ""
			print(output)
			_expect(output.contains("S4_CHILD_DONE mode=%s failures=0" % mode), "child terminal proof: " + mode)
			_expect(not output.contains("SCRIPT ERROR:") and not output.contains("ERROR:"), "child has no engine errors: " + mode)
			if not _failures.is_empty(): break
	print("S4_RESUME_SUPERVISOR assertions=%d failures=%s ember=%s" % [_checks, JSON.stringify(_failures), OS.get_environment("TOWER_ASCENT_EMBER_RULES")])
	if _failures.is_empty(): print("tower_ascent_resume_entry_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)

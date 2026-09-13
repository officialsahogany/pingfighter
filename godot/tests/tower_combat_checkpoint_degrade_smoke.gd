extends SceneTree

const PrivateProject := preload("res://tests/support/tower_ascent_resume_private_project.gd")
var _failures: Array[String] = []
var _checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var token := "tower_s5_s10_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var project := PrivateProject.create(token)
	_expect(bool(project.ok), "private source and user project exists before child autoloads")
	if bool(project.ok):
		for mode in ["write", "read"]:
			if not PrivateProject.child_launch_allowed(): quit(75); return
			var log := str(project.path).path_join("s10_%s_%d.log" % [mode, OS.get_process_id()])
			var args := PackedStringArray(["--headless", "--path", str(project.path), "--log-file", log,
				"--script", "res://tests/support/tower_combat_degrade_fixture.gd", "--", "--s5-mode=" + mode, "--s5-token=" + token])
			var pid := OS.create_process(OS.get_executable_path(), args, false)
			_expect(pid > 0, "fresh child started " + mode)
			if pid <= 0: break
			if OS.get_name() == "Windows":
				var command := "$p=Get-Process -Id %d; $p.PriorityClass='BelowNormal'; if($p.PriorityClass -ne 'BelowNormal'){exit 1}" % pid
				_expect(OS.execute("powershell.exe", PackedStringArray(["-NoProfile", "-NonInteractive", "-Command", command]), [], true, false) == 0, "child BelowNormal priority verified")
			var deadline := Time.get_ticks_msec() + 180000
			var killed := false
			while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
				if mode == "write" and FileAccess.file_exists(log) and FileAccess.get_file_as_string(log).contains("S10_ABRUPT_READY"):
					_expect(OS.kill(pid) == OK, "owned writer forcibly stopped without graceful shutdown")
					killed = true
					break
				await create_timer(0.05).timeout
			while killed and OS.is_process_running(pid): await create_timer(0.01).timeout
			if OS.is_process_running(pid):
				OS.kill(pid)
				_expect(false, "owned child timed out " + mode)
			var actual_exit: int = int(OS.call("get_process_exit_code", pid)) if OS.has_method("get_process_exit_code") else -1
			var output := FileAccess.get_file_as_string(log) if FileAccess.file_exists(log) else ""
			print(output)
			print("S10_CHILD_EXIT mode=%s pid=%d exit=%d forced=%s log=%s" % [mode, pid, actual_exit, killed, log])
			_expect(not output.contains("SCRIPT ERROR:") and not output.contains("ERROR:"), "no engine errors " + mode)
			_expect(output.contains("S10_CHECKS mode=" + mode) and output.contains("failures=[]"), "nonempty child assertion report " + mode)
			if mode == "write":
				_expect(killed and output.contains("S10_ABRUPT_READY"), "writer reached successful abrupt-stop boundary")
				var section := output.get_slice("S10_SKIP_LOG_BEGIN", 1).get_slice("S10_SKIP_LOG_END", 0)
				_expect(section.count("TOWER_COMBAT_CHECKPOINT_SKIPPED ") == 1, "one actual skip log per battle across three accepted scores")
			else:
				_expect(actual_exit == 0 and output.contains("S5_CHILD_DONE mode=read failures=0"), "fresh restore child real exit and terminal line")
			if not _failures.is_empty(): break
	print("S10_SUPERVISOR assertions=%d failures=%s ember=%s reverse=%s" % [_checks, JSON.stringify(_failures), OS.get_environment("TOWER_ASCENT_EMBER_RULES"), OS.get_environment("S10_REVERSE")])
	if _failures.is_empty(): print("tower_combat_checkpoint_degrade_smoke: ok")
	quit(0 if _failures.is_empty() else 1)

func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)

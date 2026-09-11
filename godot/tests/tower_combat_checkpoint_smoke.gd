extends SceneTree

const PrivateProject := preload("res://tests/support/tower_ascent_resume_private_project.gd")
var _failures: Array[String] = []
var _checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var token := "tower_s5_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var project := PrivateProject.create(token)
	var capture := "--s5-capture" in OS.get_cmdline_user_args()
	_expect(bool(project.ok), "private source/user project before autoloads")
	if bool(project.ok):
		var modes := ["write", "read", "wait"] if OS.get_environment("S5_REVERSE").is_empty() else ["write", "read"]
		for mode: String in modes:
			if not PrivateProject.child_launch_allowed():
				quit(75)
				return
			var log := str(project.path).path_join("s5_%s_%d.log" % [mode, OS.get_process_id()])
			var args := PackedStringArray(["--headless", "--path", str(project.path), "--log-file", log,
				"--script", "res://tests/support/tower_combat_checkpoint_fixture.gd", "--", "--s5-mode=" + mode, "--s5-token=" + token])
			if capture and mode == "wait":
				args.remove_at(0)
				args = PackedStringArray(["--windowed", "--rendering-method", "mobile", "--rendering-driver", "vulkan"]) + args
				args.append("--s5-capture")
			var pid := OS.create_process(OS.get_executable_path(), args, false)
			_expect(pid > 0, "fresh child started " + mode)
			if pid <= 0: break
			if OS.get_name() == "Windows":
				var priority_command := "$p=Get-Process -Id %d; $p.PriorityClass='BelowNormal'; if($p.PriorityClass -ne 'BelowNormal'){exit 1}" % pid
				var priority_exit := OS.execute("powershell.exe", PackedStringArray(["-NoProfile", "-NonInteractive", "-Command", priority_command]), [], true, false)
				_expect(priority_exit == 0, "owned child BelowNormal priority verified " + mode)
			var deadline := Time.get_ticks_msec() + 240000
			while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
				await create_timer(0.05).timeout
			if OS.is_process_running(pid):
				OS.kill(pid)
				_expect(false, "owned child timed out " + mode)
				break
			var child_exit: int = int(OS.call("get_process_exit_code", pid)) if OS.has_method("get_process_exit_code") else -1
			print("S5_CHILD_EXIT mode=%s pid=%d exit=%d log=%s" % [mode, pid, child_exit, log])
			_expect(child_exit == 0, "actual child exit " + mode)
			var output := FileAccess.get_file_as_string(log) if FileAccess.file_exists(log) else ""
			print(output)
			_expect(output.contains("S5_CHILD_DONE mode=%s failures=0" % mode), "child terminal " + mode)
			_expect(not output.contains("SCRIPT ERROR:") and not output.contains("ERROR:"), "no engine errors " + mode)
			if not _failures.is_empty(): break
	print("S5_COMBAT_SUPERVISOR assertions=%d failures=%s ember=%s reverse=%s" % [_checks, JSON.stringify(_failures), OS.get_environment("TOWER_ASCENT_EMBER_RULES"), OS.get_environment("S5_REVERSE")])
	if _failures.is_empty(): print("tower_combat_checkpoint_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)

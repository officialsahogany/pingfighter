extends SceneTree

const PrivateProject := preload("res://tests/support/tower_ascent_resume_private_project.gd")
var failures: Array[String] = []
var assertions := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var token := "tower_s12_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var project := PrivateProject.create(token)
	check(bool(project.ok), "private child project")
	if bool(project.ok):
		for mode: String in ["write", "read"]:
			if not PrivateProject.child_launch_allowed():
				quit(75)
				return
			var log := str(project.path).path_join("s12_%s_%d.log" % [mode, OS.get_process_id()])
			var args := PackedStringArray(["--headless", "--path", str(project.path), "--log-file", log,
				"--script", "res://tests/support/tower_ascent_equipped_chosik_fixture.gd", "--",
				"--s12-mode=" + mode, "--s12-token=" + token])
			var pid := OS.create_process(OS.get_executable_path(), args, false)
			check(pid > 0, "fresh " + mode + " process")
			if pid <= 0: break
			if OS.get_name() == "Windows":
				var command := "$p=Get-Process -Id %d; $p.PriorityClass='BelowNormal'; if($p.PriorityClass -ne 'BelowNormal'){exit 1}" % pid
				check(OS.execute("powershell.exe", PackedStringArray(["-NoProfile", "-NonInteractive", "-Command", command]), [], true, false) == 0, "verified BelowNormal " + mode)
			var deadline := Time.get_ticks_msec() + 110000
			while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
				await create_timer(0.05).timeout
			if OS.is_process_running(pid):
				OS.kill(pid)
				check(false, "owned child timeout " + mode)
				break
			var code: int = int(OS.call("get_process_exit_code", pid))
			var output := FileAccess.get_file_as_string(log) if FileAccess.file_exists(log) else ""
			print(output)
			print("S12_CHILD_EXIT mode=%s pid=%d exit=%d log=%s" % [mode, pid, code, log])
			check(code == 0, "actual child exit " + mode)
			check(output.contains("S12_CHILD_DONE mode=%s failures=0" % mode), "child terminal " + mode)
			check(not output.contains("SCRIPT ERROR:") and not output.contains("ERROR:"), "no engine errors " + mode)
			if not failures.is_empty(): break
	print("S12_SUPERVISOR assertions=%d failures=%s ember=%s reverse=%s" % [assertions, JSON.stringify(failures), OS.get_environment("TOWER_ASCENT_EMBER_RULES"), OS.get_environment("S12_REVERSE")])
	if failures.is_empty(): print("tower_ascent_equipped_chosik_resume_smoke: ok")
	quit(0 if failures.is_empty() else 1)


func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition: failures.append(message)

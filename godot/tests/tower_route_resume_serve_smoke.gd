extends SceneTree

const PrivateProject := preload("res://tests/support/tower_ascent_resume_private_project.gd")
var _failures: Array[String] = []
var _checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var token := "tower_s9_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var project := PrivateProject.create(token)
	_expect(bool(project.ok), "private project before child autoloads")
	if bool(project.ok):
		var modes: Array[String] = _get_modes()
		_expect(modes.size() == 2, "writer and fresh reader are both required")
		for mode: String in modes:
			if not PrivateProject.child_launch_allowed(): quit(75); return
			var log := str(project.path).path_join("s9_%s.log" % mode)
			var args := PackedStringArray(["--headless", "--path", str(project.path), "--log-file", log,
				"--script", "res://tests/support/tower_route_resume_serve_fixture.gd", "--",
				"--s9-mode=" + mode, "--s9-token=" + token, "--ringpia-headless-sync-prewarm"])
			if OS.get_environment("S9_VISUAL") == "1":
				args.remove_at(0)
				args = PackedStringArray(["--windowed", "--rendering-method", "forward_plus", "--rendering-driver", "vulkan"]) + args
			var pid := OS.create_process(OS.get_executable_path(), args, false)
			_expect(pid > 0, "fresh child: " + mode)
			if pid <= 0: break
			var command := "$p=Get-Process -Id %d; $p.PriorityClass='BelowNormal'; if($p.PriorityClass -ne 'BelowNormal'){exit 1}" % pid
			_expect(OS.execute("powershell.exe", PackedStringArray(["-NoProfile", "-NonInteractive", "-Command", command]), [], true, false) == 0, "child priority: " + mode)
			# Windowed processes can be reprioritized after boot by the host.
			# Monitor only the PID/start time we just created, never other games.
			var receipt := str(project.path).path_join("s9_%s_priority.json" % mode)
			var monitor_command := "$ErrorActionPreference='Stop'; $p=Get-Process -Id %d; $started=$p.StartTime; $samples=0; $drifts=0; try { while(-not $p.HasExited) { $p.Refresh(); if($p.HasExited){break}; if($p.StartTime -ne $started){throw 'PID reused'}; if($p.PriorityClass -ne 'BelowNormal'){$drifts++;$p.PriorityClass='BelowNormal'}; if($p.PriorityClass -ne 'BelowNormal'){throw 'Priority verification failed'}; $samples++; Start-Sleep -Milliseconds 200 } } finally { @{pid=%d;samples=$samples;corrected_drifts=$drifts;priority='BelowNormal'} | ConvertTo-Json | Set-Content -LiteralPath '%s' -Encoding UTF8 }" % [pid, pid, receipt.replace("'", "''")]
			var monitor_pid := OS.create_process("powershell.exe", PackedStringArray(["-NoProfile", "-NonInteractive", "-Command", monitor_command]), false)
			_expect(monitor_pid > 0, "owned priority monitor: " + mode)
			var deadline := Time.get_ticks_msec() + 360000
			while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline: await create_timer(0.1).timeout
			if OS.is_process_running(pid): OS.kill(pid); _expect(false, "owned child timeout"); break
			var code := int(OS.call("get_process_exit_code", pid))
			if monitor_pid > 0:
				var monitor_deadline := Time.get_ticks_msec() + 10000
				while OS.is_process_running(monitor_pid) and Time.get_ticks_msec() < monitor_deadline: await create_timer(0.1).timeout
				_expect(not OS.is_process_running(monitor_pid) and int(OS.call("get_process_exit_code", monitor_pid)) == 0, "priority maintained until child exit: " + mode)
				_expect(FileAccess.file_exists(receipt), "priority receipt: " + mode)
				if FileAccess.file_exists(receipt): print("S9_PRIORITY " + FileAccess.get_file_as_string(receipt).strip_edges())
			var output := FileAccess.get_file_as_string(log)
			print(output)
			print("S9_CHILD_EXIT mode=%s pid=%d exit=%d log=%s" % [mode, pid, code, log])
			_expect(code == 0, "real child exit: " + mode)
			_expect(output.contains("S9_CHILD_DONE mode=%s failures=0" % mode), "child terminal: " + mode)
			_expect(not output.contains("SCRIPT ERROR:") and not output.contains("ERROR:"), "no engine errors: " + mode)
	print("S9_SUPERVISOR assertions=%d failures=%s ember=%s reverse=%s" % [_checks, JSON.stringify(_failures), OS.get_environment("TOWER_ASCENT_EMBER_RULES"), OS.get_environment("S9_REVERSE")])
	if _failures.is_empty(): print(str(get_script().resource_path).get_file().get_basename() + ": ok")
	quit(0 if _failures.is_empty() else 1)

func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)

func _get_modes() -> Array[String]:
	if OS.get_environment("S9_CHECKPOINT") == "1": return ["checkpoint_write", "checkpoint_read"]
	return ["normal", "resume"]

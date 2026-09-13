extends SceneTree

const PrivateProject := preload("res://tests/support/tower_ascent_resume_private_project.gd")
var _failures: Array[String] = []
var _checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var visual := OS.get_environment("S11_VISUAL") == "1"
	var visual_kind := OS.get_environment("S11_VISUAL_KIND")
	if visual_kind.is_empty(): visual_kind = "defeat"
	_expect(visual_kind in ["defeat", "standard_clear", "true_ending", "standard_descend"], "known visual result kind")
	var cases := [visual_kind] if visual else ["defeat", "standard_clear", "true_ending", "standard_descend", "fallback_defeat"]
	if OS.get_environment("S11_REVERSE") in ["blocking", "no_wait", "order", "menu", "boundary"]:
		cases = [] # These counterproofs target the contracts child directly.
	for label: String in cases:
		var token := "tower_s6_s11_%s_%d_%d" % [label, OS.get_process_id(), Time.get_ticks_usec()]
		var project := PrivateProject.create(token)
		_expect(bool(project.ok), "private project: " + label)
		if not bool(project.ok): continue
		for mode in ["kill_" + label, "read_" + label]:
			await _child(project, token, mode, visual)
	if not visual:
		var token := "tower_s6_s11_contracts_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
		var project := PrivateProject.create(token)
		_expect(bool(project.ok), "private contracts project")
		if bool(project.ok): await _child(project, token, "contracts", false)
	print("S11_SUPERVISOR assertions=%d failures=%s ember=%s reverse=%s visual=%s" % [_checks, JSON.stringify(_failures), OS.get_environment("TOWER_ASCENT_EMBER_RULES"), OS.get_environment("S11_REVERSE"), visual])
	if _failures.is_empty(): print("tower_ascent_settlement_no_resume_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _child(project: Dictionary, token: String, mode: String, visual: bool) -> void:
	if not PrivateProject.child_launch_allowed():
		_expect(false, "measurement lane available: " + mode)
		return
	var log := str(project.path).path_join("s11_%s_%d.log" % [mode, OS.get_process_id()])
	var args := PackedStringArray(["--path", project.path, "--log-file", log])
	if visual:
		args.append_array(["--windowed", "--resolution", "2020x1246", "--rendering-method", "mobile", "--rendering-driver", "vulkan"])
	else: args.append("--headless")
	args.append_array(["--script", "res://tests/support/tower_ascent_settlement_no_resume_fixture.gd", "--", "--s6-mode=" + mode, "--s6-token=" + token])
	var pid := OS.create_process(OS.get_executable_path(), args, false)
	_expect(pid > 0, "child launched: " + mode)
	if pid <= 0: return
	var deadline := Time.get_ticks_msec() + 120000
	var killed := false
	# PrivateProject configures custom_user_dir_name=token. Its directory is
	# rooted at the OS data directory, independently of this supervisor's project.
	var marker_path := OS.get_data_dir().path_join(token).path_join("kill_ready.cfg")
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		if mode.begins_with("kill_") and FileAccess.file_exists(marker_path):
			var marker := ConfigFile.new()
			if marker.load(marker_path) == OK and int(marker.get_value("kill", "pid", -1)) == pid:
				_expect(OS.kill(pid) == OK, "actual OS kill of owned writer: " + mode)
				killed = true
				break
		await create_timer(0.01).timeout
	if OS.is_process_running(pid):
		if not killed: OS.kill(pid)
		for _frame in range(100):
			if not OS.is_process_running(pid): break
			await create_timer(0.01).timeout
	var code := OS.get_process_exit_code(pid)
	var output := FileAccess.get_file_as_string(log)
	print(output)
	print("S11_CHILD_EXIT mode=%s pid=%d exit=%d killed=%s log=%s" % [mode, pid, code, killed, log])
	_expect(not output.contains("SCRIPT ERROR:") and not output.contains("ERROR:"), "no engine errors: " + mode)
	if mode.begins_with("kill_"):
		_expect(killed and not OS.is_process_running(pid), "writer force-killed at open handshake: " + mode)
	else:
		_expect(code == 0, "real child exit: " + mode)
		_expect(output.contains("S11_CHILD_DONE mode=%s failures=0" % mode), "terminal assertions: " + mode)


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)

extends RefCounted

# The Windows console launcher creates the rendering process with its own
# startup priority. Do not begin the probe until the wrapper verifies that PID.
static func wait_for_wrapper(tree: SceneTree) -> bool:
	if OS.get_environment("STUTTER_F_PROBE_PRIORITY_GATE") != "1":
		return true
	var output := OS.get_environment("STUTTER_F_PROBE_OUTPUT")
	var request := FileAccess.open(output.path_join("priority_request.json"), FileAccess.WRITE)
	if request == null:
		return false
	var pid := OS.get_process_id()
	request.store_string(JSON.stringify({"pid": pid}))
	request.close()
	var grant_path := output.path_join("priority_granted.json")
	var deadline := Time.get_ticks_usec() + 15_000_000
	while Time.get_ticks_usec() < deadline:
		if FileAccess.file_exists(grant_path):
			var grant: Variant = JSON.parse_string(FileAccess.get_file_as_string(grant_path))
			if grant is Dictionary and int(grant.get("pid", -1)) == pid:
				return true
		await tree.process_frame
	return false

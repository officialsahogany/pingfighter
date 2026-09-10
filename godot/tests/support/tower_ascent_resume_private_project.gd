extends RefCounted

# Only test projects/configuration are created. Resource directories resolve to
# the identical source/.import files. Only imported artifacts are shared read-
# only; editor/import passes are never launched, and logs/shaders stay private.
static func create(token: String) -> Dictionary:
	var destination := OS.get_cache_dir().path_join(token).path_join("project")
	if DirAccess.dir_exists_absolute(destination): return {"ok": false, "reason": "destination_exists"}
	if DirAccess.make_dir_recursive_absolute(destination) != OK: return {"ok": false, "reason": "mkdir"}
	var access := DirAccess.open(destination)
	for directory in ["assets", "scripts", "scenes", "shaders", "tests", "tools", "addons"]:
		var source := ProjectSettings.globalize_path("res://" + directory)
		if not DirAccess.dir_exists_absolute(source): continue
		if not _link(access, source, destination.path_join(directory)):
			return {"ok": false, "reason": "resource_link_" + directory}
	DirAccess.make_dir_recursive_absolute(destination.path_join(".godot"))
	var imported := ProjectSettings.globalize_path("res://.godot/imported")
	if not DirAccess.dir_exists_absolute(imported) or not _link(access, imported, destination.path_join(".godot/imported")):
		return {"ok": false, "reason": "imported_artifacts_missing"}
	var config := ConfigFile.new()
	if config.load("res://project.godot") != OK: return {"ok": false, "reason": "project_config"}
	config.set_value("application", "config/use_custom_user_dir", true)
	config.set_value("application", "config/custom_user_dir_name", token)
	config.set_value("application", "config/icon", "")
	config.set_value("editor_plugins", "enabled", PackedStringArray())
	if config.save(destination.path_join("project.godot")) != OK: return {"ok": false, "reason": "private_config_write"}
	return {"ok": true, "path": destination, "token": token}


static func _link(access: DirAccess, source: String, target: String) -> bool:
	if OS.get_name() != "Windows": return access.create_link(source, target) == OK
	# Junction creation needs no symlink privilege on Windows. These paths are
	# exact children of our newly created test project; no delete/move is used.
	var command := "$ErrorActionPreference='Stop'; New-Item -ItemType Junction -Path '%s' -Target '%s' | Out-Null" % [target.replace("'", "''"), source.replace("'", "''")]
	return OS.execute("powershell.exe", PackedStringArray(["-NoProfile", "-NonInteractive", "-Command", command]), [], true, false) == 0


static func child_launch_allowed() -> bool:
	# The outer wrapper's admission does not cover a later fresh child. M3 can
	# acquire a window while the preceding writer/reader is still finishing.
	if OS.get_name() == "Windows":
		var guard := ProjectSettings.globalize_path("res://tools/assert_no_interactive_godot_game.ps1")
		var command := "$ErrorActionPreference='Stop'; . '%s'; Assert-MeasurementLaneFree -OperationName 'S4 fresh child launch'" % guard.replace("'", "''")
		var output := []
		var code := OS.execute("powershell.exe", PackedStringArray(["-NoProfile", "-NonInteractive", "-Command", command]), output, true, false)
		if code != 0: print("S4_VALIDATION_BLOCKED: ", output)
		return code == 0
	var flag := OS.get_environment("PINGFIGHTER_MEASUREMENT_LANE_FLAG")
	if not flag.is_empty() and FileAccess.file_exists(flag):
		print("S4_VALIDATION_BLOCKED: measurement lane flag exists")
		return false
	return true

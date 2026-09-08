extends RefCounted

# S1 disk owner only. No autoload, selection mutation, Flow or trigger calls.
# S2 must provide one writer per save path; this synchronous API is not a
# cross-process transaction service. Every load rereads disk (no stale cache).
const Codec := preload("res://scripts/tower_ascent/tower_ascent_run_save_codec.gd")
const SAVE_PATH := "user://tower_run_save.cfg"
const BACKUP_SUFFIX := ".last_good"
const TOMBSTONE_SUFFIX := ".tombstone"

var save_path := SAVE_PATH
var last_status: Dictionary = {"ok": true, "reason": "not_loaded"}
var _generation := 0
var _dirty := false
var _pending_session := {}
var _pending_snapshot := {}
var _pending_delete := ""
var _codec := Codec.new()
var _serial := 0


func set_save_path(path: String) -> bool:
	var normalized := path.strip_edges()
	if normalized.is_empty() or normalized.begins_with("res://") or not (normalized.is_absolute_path() or normalized.begins_with("user://")):
		return false
	save_path = normalized
	_generation = 0
	_clear_pending()
	last_status = {"ok": true, "reason": "path_set"}
	return true


func get_generation() -> int:
	return _generation


func is_dirty() -> bool:
	return _dirty


func load() -> Dictionary:
	var disk := _read_disk(true)
	if not disk.ok:
		last_status = disk.duplicate(true)
		return {"found": false, "reason": disk.reason}
	_generation = maxi(_generation, int(disk.generation))
	if not disk.barrier.is_empty() and str(_pending_snapshot.get("run_id", "")) == str(disk.barrier.meta.run_id):
		_clear_pending()
	var chosen: Dictionary = disk.chosen
	if chosen.is_empty():
		last_status = {"ok": true, "reason": disk.reason, "generation": _generation}
		return {"found": false, "reason": disk.reason, "generation": _generation}
	last_status = {"ok": true, "reason": disk.reason, "generation": _generation}
	return {"found": true, "reason": disk.reason, "generation": int(chosen.meta.generation),
		"session": chosen.session, "snapshot": chosen.snapshot, "meta": chosen.meta}


func save(selection: Dictionary, snapshot: Dictionary) -> Dictionary:
	# Invalid caller data cannot become a retry buffer (or commit an older one).
	_clear_pending()
	_dirty = true
	var session := Codec.select_session(selection)
	var validation := _codec.encode(session, snapshot, 1)
	if not validation.ok: return _fail("validate_" + str(validation.reason), ERR_INVALID_DATA)
	_pending_session = session.duplicate(true)
	_pending_snapshot = snapshot.duplicate(true)
	_pending_delete = ""
	return retry()


func delete(run_id: String) -> Dictionary:
	_dirty = true
	if run_id.strip_edges().is_empty() or run_id.length() > Codec.MAX_TEXT_FIELD:
		return _fail("delete_run_id", ERR_INVALID_PARAMETER)
	_pending_session.clear()
	_pending_snapshot.clear()
	_pending_delete = run_id
	return retry()


func retry() -> Dictionary:
	if not _dirty or (_pending_delete.is_empty() and _pending_snapshot.is_empty()):
		return _fail("no_retry_payload", ERR_UNCONFIGURED)
	var disk := _read_disk(false)
	if not disk.ok: return _fail(str(disk.reason), int(disk.get("error", ERR_INVALID_DATA)))
	var baseline := maxi(_generation, int(disk.generation))
	# Loading an already committed generation is not advancement of a failed write.
	_generation = baseline
	if baseline == 9223372036854775807: return _fail("generation_exhausted", ERR_OUT_OF_MEMORY)
	var barrier: Dictionary = disk.barrier
	var deleting := not _pending_delete.is_empty()
	var next_generation := baseline + 1
	if deleting:
		if not disk.chosen.is_empty() and str(disk.chosen.meta.run_id) != _pending_delete:
			return _fail("delete_run_id_mismatch", ERR_INVALID_PARAMETER)
		if not barrier.is_empty() and str(barrier.meta.run_id) == _pending_delete and disk.chosen.is_empty():
			_clear_pending()
			last_status = {"ok": true, "reason": "already_deleted", "generation": _generation}
			return last_status.duplicate(true)
	elif not barrier.is_empty() and str(barrier.meta.run_id) == str(_pending_snapshot.run_id):
		return _fail("run_deleted", ERR_INVALID_DATA)
	var envelope := _codec.encode(_pending_session, _pending_snapshot, next_generation, _pending_delete)
	if not envelope.ok: return _fail("encode_" + str(envelope.reason), ERR_INVALID_DATA)
	var target := save_path + TOMBSTONE_SUFFIX if deleting else save_path
	var committed := _commit(target, envelope.bytes)
	if not committed.ok: return committed
	_generation = next_generation # Only the final successful rename commits.
	_clear_pending()
	last_status = {"ok": true, "reason": "deleted" if deleting else "saved",
		"generation": _generation, "file_bytes": envelope.bytes.size(), "payload_bytes": envelope.payload_bytes}
	return last_status.duplicate(true)


func _read_disk(quarantine: bool) -> Dictionary:
	var barrier := {}
	var generation := 0
	# A durable slot-wide generation barrier revokes BOTH data files. Keep the
	# barrier forever, including across a new run. Corrupt barriers fail closed.
	for path in [save_path + TOMBSTONE_SUFFIX, save_path + TOMBSTONE_SUFFIX + BACKUP_SUFFIX]:
		var entry := _read_file(path)
		if entry.get("missing", false): continue
		if not entry.ok or str(entry.meta.kind) != "tombstone":
			return {"ok": false, "reason": "tombstone_unreadable", "error": entry.get("error", ERR_INVALID_DATA)}
		if int(entry.meta.generation) > generation:
			barrier = entry
			generation = int(entry.meta.generation)
	var barrier_generation := generation
	var chosen := {}
	var reason := "deleted" if not barrier.is_empty() else "missing"
	var failures: Array[Dictionary] = []
	for path in [save_path, save_path + BACKUP_SUFFIX]:
		var entry := _read_file(path)
		if entry.get("missing", false): continue
		if not entry.ok or str(entry.meta.kind) != "snapshot":
			failures.append({"path": path, "reason": entry.get("reason", "data_kind"), "error": entry.get("error", ERR_INVALID_DATA)})
			continue
		generation = maxi(generation, int(entry.meta.generation))
		if int(entry.meta.generation) <= barrier_generation: continue
		if chosen.is_empty():
			chosen = entry
			reason = "primary" if path == save_path else "recovered_last_good"
	for failure in failures:
		print("TOWER_SAVE_REJECT path=%s reason=%s error=%d" % [failure.path, failure.reason, failure.error])
		# Read/permission/lock errors are not evidence of corruption. Preserve them.
		if failure.error != ERR_INVALID_DATA:
			return {"ok": false, "reason": "read_io_failure", "error": failure.error}
		if quarantine:
			var destination := _unique_path(str(failure.path) + ".quarantine")
			var moved := _rename(str(failure.path), destination)
			if moved != OK: return {"ok": false, "reason": "quarantine_rename_failed", "error": moved}
			print("TOWER_SAVE_QUARANTINE path=%s reason=%s" % [destination, failure.reason])
	if chosen.is_empty() and not failures.is_empty() and barrier.is_empty(): reason = "invalid_no_save"
	return {"ok": true, "generation": generation, "chosen": chosen, "barrier": barrier, "reason": reason}


func _commit(target: String, bytes: PackedByteArray) -> Dictionary:
	var absolute := ProjectSettings.globalize_path(target)
	var directory := absolute.get_base_dir()
	var made := DirAccess.make_dir_recursive_absolute(directory)
	if made != OK: return _fail("directory_create", made)
	var access := DirAccess.open(directory)
	if access == null: return _fail("directory_open", DirAccess.get_open_error())
	var free_bytes := access.get_space_left()
	if free_bytes > 0 and free_bytes < bytes.size() + 65536:
		return _fail("disk_full", ERR_FILE_CANT_WRITE)
	var temporary := _unique_path(target + ".tmp")
	var wrote := _write_temporary(temporary, bytes)
	if wrote != OK:
		_remove_temporary(temporary)
		return _fail("temporary_write", wrote)
	var interrupted := _checkpoint("before_verify", temporary)
	if interrupted != OK:
		_remove_temporary(temporary)
		return _fail("before_verify", interrupted)
	var verified := _read_file(temporary)
	if not verified.ok or verified.get("bytes", PackedByteArray()) != bytes:
		_remove_temporary(temporary)
		return _fail("temporary_verification", ERR_INVALID_DATA)
	interrupted = _checkpoint("before_rotate", temporary)
	if interrupted != OK:
		_remove_temporary(temporary)
		return _fail("before_rotate", interrupted)
	var current := _read_file(target)
	if not current.get("missing", false):
		if not current.ok and int(current.get("error", ERR_INVALID_DATA)) != ERR_INVALID_DATA:
			_remove_temporary(temporary)
			return _fail("primary_read", int(current.error))
		# Only a fully decoded/validated generation may replace .last_good.
		var rotated_to := target + BACKUP_SUFFIX if current.ok else _unique_path(target + ".quarantine")
		var rotated := _rename(target, rotated_to)
		if rotated != OK:
			_remove_temporary(temporary)
			return _fail("rotate_rename", rotated)
		if not current.ok: print("TOWER_SAVE_QUARANTINE path=%s reason=%s" % [rotated_to, current.reason])
	interrupted = _checkpoint("before_promote", temporary)
	if interrupted != OK:
		_remove_temporary(temporary)
		return _fail("before_promote", interrupted)
	# target is absent. Godot/Windows rename must NEVER delete an existing primary.
	if FileAccess.file_exists(target):
		_remove_temporary(temporary)
		return _fail("concurrent_writer", ERR_ALREADY_IN_USE)
	var promoted := _rename(temporary, target)
	if promoted != OK:
		_remove_temporary(temporary)
		return _fail("promote_rename", promoted)
	return {"ok": true}


func _read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "missing": true, "reason": "missing"}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return {"ok": false, "reason": "open", "error": FileAccess.get_open_error()}
	var length := file.get_length()
	if length <= 0 or length > Codec.MAX_FILE_BYTES:
		file.close()
		return {"ok": false, "reason": "file_size", "error": ERR_INVALID_DATA}
	var bytes := file.get_buffer(length)
	var error := file.get_error()
	file.close()
	if bytes.size() != length or error != OK:
		return {"ok": false, "reason": "read", "error": error if error != OK else ERR_FILE_CANT_READ}
	var decoded := _codec.decode(bytes)
	if not decoded.ok: decoded.error = ERR_INVALID_DATA
	else: decoded.bytes = bytes
	return decoded


func _write_temporary(path: String, bytes: PackedByteArray) -> int:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null: return FileAccess.get_open_error()
	var midpoint := bytes.size() / 2
	file.store_buffer(bytes.slice(0, midpoint))
	var error := _checkpoint("during_write", path)
	if error == OK:
		file.store_buffer(bytes.slice(midpoint))
		file.flush()
		error = file.get_error()
	file.close()
	return error


# Narrow virtual I/O seams let the seal stop actual writes/renames. No environment
# switch, live callback or test override is installed on a production instance.
func _checkpoint(_point: String, _temporary: String) -> int:
	return OK


func _rename(source: String, destination: String) -> int:
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(source), ProjectSettings.globalize_path(destination))


func _unique_path(prefix: String) -> String:
	while true:
		_serial += 1
		var candidate := "%s.%d.%d.%d.%d" % [prefix, OS.get_process_id(), get_instance_id(), Time.get_ticks_usec(), _serial]
		if not FileAccess.file_exists(candidate) and not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(candidate)):
			return candidate
	return ""


func _remove_temporary(path: String) -> void:
	if FileAccess.file_exists(path):
		var removed := DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		if removed != OK: print("TOWER_SAVE_TEMP_RETAINED path=%s error=%d" % [path, removed])


func _clear_pending() -> void:
	_dirty = false
	_pending_session.clear()
	_pending_snapshot.clear()
	_pending_delete = ""


func _fail(reason: String, error: int) -> Dictionary:
	last_status = {"ok": false, "reason": reason, "error": error,
		"error_text": error_string(error), "generation": _generation, "dirty": _dirty}
	print("TOWER_SAVE_FAILURE reason=%s error=%d generation=%d dirty=%s" % [reason, error, _generation, _dirty])
	return last_status.duplicate(true)

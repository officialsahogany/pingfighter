extends Node

const Job := preload("res://scripts/tower_ascent/tower_ascent_run_save_async_job.gd")
const Codec := preload("res://scripts/tower_ascent/tower_ascent_run_save_codec.gd")
const Receipt := preload("res://scripts/tower_ascent/tower_ascent_run_save_receipt.gd")
const CaptureBudget := preload("res://scripts/tower_ascent/tower_combat_capture_budget.gd")
const DEFAULT_SAVE_PATH := "user://tower_run_save.cfg"
const DRAIN_TIMEOUT_MSEC := 4000
const RECEIPT_HISTORY_LIMIT := 256

var _save_path := DEFAULT_SAVE_PATH
var _writer: RefCounted
var _pending := {}
var _pending_ready := false
var _thread: Thread
var _job: RefCounted
var _generation := 0
var _next_request_id := 0
var _last_result := {}
var _closing := false
var _shutdown_pending_id := 0
var _deadline_msec := 0
var _drain_budget_msec := 0
var _drain_timed_out := false
var _timeout_logged := false
var _scene: WeakRef
var _receipts: Dictionary = {}
var _deleting_run_id := ""
var _durable_snapshot: Dictionary = {}
var _combat_capture: RefCounted
var _combat_capture_frame := -1


# Main-thread owner reference only. No export, copy, receipt or worker launch on
# the accepted-score edge. A process-frame fence also covers physics catch-up
# and callers that poll repeatedly in the same rendered frame.
func queue_combat_capture(capture: RefCounted, source_scene: Node) -> bool:
	if _closing or not _deleting_run_id.is_empty(): return false
	if _combat_capture != capture: _cancel_combat_capture("combat_capture_replaced")
	_combat_capture = capture
	_combat_capture_frame = Engine.get_process_frames()
	_bind_scene(source_scene)
	set_process(true)
	return true


func cancel_combat_capture(capture: RefCounted) -> void:
	if _combat_capture == capture: _cancel_combat_capture("combat_capture_detached")


func flush_combat_capture(capture: RefCounted) -> void:
	if _combat_capture == capture: _flush_combat_capture(true)


func _cancel_combat_capture(reason: String) -> void:
	var capture := _combat_capture
	_combat_capture = null
	if capture != null: capture.cancel_deferred_capture(reason)


func _flush_combat_capture(for_shutdown: bool = false) -> void:
	if _combat_capture == null: return
	if not for_shutdown and Engine.get_process_frames() <= _combat_capture_frame: return
	var capture := _combat_capture
	_combat_capture = null # Callback may submit; it cannot cancel itself.
	var logger: Object = capture.get_capture_perf_logger() if capture.has_method("get_capture_perf_logger") else null
	var started := int(logger.begin_sample()) if logger != null else 0
	var complete := true
	if capture.has_method("advance_deferred_capture"):
		complete = bool(capture.advance_deferred_capture(for_shutdown))
	else:
		capture.capture_deferred()
	if logger != null: logger.finish_sample("process.frame.combat_capture", started)
	if not complete and _combat_capture == null:
		_combat_capture = capture
		_combat_capture_frame = Engine.get_process_frames()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(is_dirty())


func set_save_path(path: String) -> bool:
	if is_dirty() or _thread != null: return false
	var normalized := path.strip_edges()
	if normalized.is_empty() or normalized.begins_with("res://") or not (normalized.is_absolute_path() or normalized.begins_with("user://")):
		return false
	_save_path = normalized
	_writer = null
	_generation = 0
	_last_result.clear()
	_closing = false
	_drain_timed_out = false
	_timeout_logged = false
	_deleting_run_id = ""
	_receipts.clear()
	_durable_snapshot.clear()
	return true


func get_save_path() -> String:
	return _save_path


func get_durable_snapshot() -> Dictionary:
	return {"snapshot": _durable_snapshot.duplicate(true), "generation": _generation}


func get_durable_combat_base() -> Dictionary:
	# The prior combat image is not part of the stable base. Do not deep-copy
	# that large image merely to erase it again on the main thread.
	return {"snapshot": Codec.CombatCheckpoint.base_snapshot(_durable_snapshot),
		"generation": int(_durable_snapshot.get("combat_checkpoint", {}).get("base_generation", _generation))}


func begin_durable_combat_base_capture() -> Dictionary:
	# Durable base fields are immutable after publication. The only in-place
	# writer binding is combat_checkpoint.generation, excluded from this view.
	var base := _durable_snapshot.duplicate(false)
	base.erase("combat_checkpoint")
	var image := CaptureBudget.new()
	image.begin(base)
	return {"image": image, "run_id": str(base.get("run_id", "")),
		"generation": int(_durable_snapshot.get("combat_checkpoint", {}).get("base_generation", _generation))}


func adopt_loaded_snapshot(snapshot: Dictionary, generation: int) -> bool:
	if is_dirty() or generation < 1: return false
	_durable_snapshot = snapshot.duplicate(true)
	_generation = generation
	return true


func request_snapshot(snapshot: Dictionary, session: Dictionary, source_scene: Node = null) -> Dictionary:
	# Empty export is a strict no-op, including counters, scheduling and dirty.
	if snapshot.is_empty(): return {"accepted": false, "reason": "empty_snapshot", "durable": false}
	if _closing: return {"accepted": false, "reason": "shutting_down", "durable": false}
	if not _deleting_run_id.is_empty(): return {"accepted": false, "reason": "delete_in_progress", "durable": false}
	var saved_session := Codec.select_session(session)
	if saved_session.is_empty() or _has_live_reference(snapshot):
		return {"accepted": false, "reason": "invalid_handoff", "durable": false}
	return _admit_private_snapshot(_copy_snapshot(snapshot), saved_session, source_scene)


func request_prepared_snapshot(image: CaptureBudget, session: Dictionary, source_scene: Node = null) -> Dictionary:
	if _closing: return {"accepted": false, "reason": "shutting_down", "durable": false}
	if not _deleting_run_id.is_empty(): return {"accepted": false, "reason": "delete_in_progress", "durable": false}
	var saved_session := Codec.select_session(session)
	if image == null or not image.is_complete() or saved_session.is_empty():
		return {"accepted": false, "reason": "invalid_handoff", "durable": false}
	var snapshot := image.take_snapshot()
	if snapshot.is_empty(): return {"accepted": false, "reason": "empty_snapshot", "durable": false}
	return _admit_private_snapshot(snapshot, saved_session, source_scene)


func _admit_private_snapshot(snapshot: Dictionary, saved_session: Dictionary, source_scene: Node) -> Dictionary:
	_cancel_combat_capture("combat_capture_superseded")
	_next_request_id += 1
	var receipt := _new_receipt("snapshot")
	_replace_pending({"snapshot": snapshot, "session": saved_session, "id": _next_request_id})
	_pending_ready = true
	_bind_scene(source_scene)
	# All requests in this main-thread turn coalesce before the next process pass.
	# Only data admission/copy occurs here; encoding, semantic validation, disk
	# access and thread joins belong to execution/completion, never this call site.
	set_process(true)
	return {"accepted": true, "reason": "queued_latest", "durable": false, "request_id": _next_request_id, "completion": receipt}


func request_delete(run_id: String) -> Dictionary:
	if _closing or not _deleting_run_id.is_empty():
		return {"accepted": false, "reason": "writer_busy", "durable": false}
	if run_id.strip_edges().is_empty() or run_id.length() > Codec.MAX_TEXT_FIELD:
		return {"accepted": false, "reason": "delete_run_id", "durable": false}
	# Cancel before queuing the serial generation barrier. Even after deletion
	# finishes, no retained callback may re-admit the old run.
	_cancel_combat_capture("combat_capture_deleted")
	_next_request_id += 1
	var receipt := _new_receipt("delete")
	_deleting_run_id = run_id
	# An already-running write finishes first. The same serial S1 writer then
	# commits its generation barrier; no primary/backup or pending job can revive it.
	_replace_pending({"snapshot": {}, "session": {}, "id": _next_request_id, "delete_run_id": run_id})
	_pending_ready = true
	set_process(true)
	return {"accepted": true, "reason": "delete_queued", "durable": false, "request_id": _next_request_id, "completion": receipt}


func get_request_status(request_id: int) -> Dictionary:
	var receipt: RefCounted = _receipts.get(request_id)
	return receipt.get_status() if receipt != null else {
		"request_id": request_id, "state": "unknown", "durable": false, "terminal": true,
		"reason": "unknown_or_expired_keep_completion_receipt",
	}


func _new_receipt(operation: String) -> RefCounted:
	var receipt := Receipt.new()
	receipt.request_id = _next_request_id
	receipt.operation = operation
	_receipts[_next_request_id] = receipt
	# Active/retry receipts remain queryable. Callers may retain the admission's
	# completion object for arbitrarily long waits, without growing this history.
	for id: int in _receipts.keys():
		if _receipts.size() <= RECEIPT_HISTORY_LIMIT: break
		if bool(_receipts[id].get_status().terminal): _receipts.erase(id)
	return receipt


func _update_receipt(id: int, state: String, reason: String = "", generation: int = 0) -> void:
	var receipt: RefCounted = _receipts.get(id)
	if receipt != null: receipt.update(state, reason, generation)


func _copy_snapshot(snapshot: Dictionary) -> Dictionary:
	return snapshot.duplicate(true)


static func _has_live_reference(value: Variant, depth: int = 0) -> bool:
	# duplicate(true) preserves Object references. Reject them BEFORE handoff,
	# including typed-container script references, and bound cyclic containers.
	if depth > 64 or typeof(value) in [TYPE_OBJECT, TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID]: return true
	if value is Array:
		if value.get_typed_builtin() == TYPE_OBJECT: return true
		for entry: Variant in value:
			if _has_live_reference(entry, depth + 1): return true
	elif value is Dictionary:
		if value.get_typed_key_builtin() == TYPE_OBJECT or value.get_typed_value_builtin() == TYPE_OBJECT: return true
		for key: Variant in value:
			if _has_live_reference(key, depth + 1) or _has_live_reference(value[key], depth + 1): return true
	return false


func _replace_pending(request: Dictionary) -> void:
	if not _pending.is_empty():
		_update_receipt(int(_pending.id), "superseded", "replaced_before_write")
	_pending = request


func is_dirty() -> bool:
	return _combat_capture != null or _thread != null or not _pending.is_empty()


func get_generation() -> int:
	return _generation


func get_status() -> Dictionary:
	return {"dirty": is_dirty(), "generation": _generation,
		"pending_count": get_pending_count(), "active_count": get_active_count(),
		"capture_pending": _combat_capture != null,
		"accepted_requests": _next_request_id, "last_result": _last_result.duplicate(true),
		"drain_timed_out": _drain_timed_out, "timeout_logged": _timeout_logged}


func get_pending_count() -> int:
	return 0 if _pending.is_empty() else 1


func get_active_count() -> int:
	return 0 if _thread == null else 1


func retry() -> bool:
	if _closing or _pending.is_empty(): return false
	_update_receipt(int(_pending.id), "queued", "retry_requested")
	_pending_ready = true
	set_process(true)
	return true


func _process(_delta: float) -> void:
	poll()


func poll() -> void:
	_reap_completed()
	if _closing:
		set_process(not advance_shutdown())
		return
	_flush_combat_capture()
	if not _drain_timed_out:
		_start_pending()
	set_process(_combat_capture != null or _thread != null or _pending_ready or (_closing and is_dirty() and not _drain_timed_out))


func _start_pending() -> void:
	if _thread != null or _pending.is_empty() or not _pending_ready: return
	if _closing and Time.get_ticks_msec() >= _deadline_msec: return
	if _writer == null:
		_writer = Job.WriterState.new()
		_writer.path = _save_path
	_job = _make_job()
	_job.writer = _writer
	_job.snapshot = _pending.snapshot
	_job.session = _pending.session
	_job.request_id = int(_pending.id)
	_job.delete_run_id = str(_pending.get("delete_run_id", ""))
	_update_receipt(_job.request_id, "writing")
	_pending = {}
	_pending_ready = false
	_thread = Thread.new()
	var error := _thread.start(Callable(_job, "run"), Thread.PRIORITY_LOW)
	if error != OK:
		_thread = null
		_accept_completion({"status": {"ok": false, "reason": "thread_start", "error": error}})


func _make_job() -> RefCounted:
	return Job.new()


func _reap_completed() -> void:
	if _thread == null or _thread.is_alive(): return
	var result: Dictionary = _thread.wait_to_finish()
	_thread = null
	_accept_completion(result)


func _accept_completion(result: Dictionary) -> void:
	_last_result = result
	var status: Dictionary = result.status
	if bool(status.get("ok", false)):
		_generation = int(status.generation)
		# The worker has joined; take ownership of the already-private admission
		# image. Public readers still receive a deep copy.
		_durable_snapshot = _job.snapshot
		if _durable_snapshot.has("combat_checkpoint"):
			_durable_snapshot.combat_checkpoint.generation = _generation
		_update_receipt(_job.request_id, "durable", str(status.get("reason", "saved")), _generation)
		if not _job.delete_run_id.is_empty(): _deleting_run_id = ""
		print("TOWER_SAVE_DURABLE request=%d generation=%d worker_usec=%d" % [_job.request_id, _generation, int(result.get("worker_usec", 0))])
	elif _is_validation_rejection(status):
		_update_receipt(_job.request_id, "rejected", str(status.reason))
		print("TOWER_SAVE_ASYNC_REJECTED request=%d reason=%s generation=%d" % [_job.request_id, status.reason, _generation])
	else:
		if _pending.is_empty():
			_pending = {"snapshot": _job.snapshot, "session": _job.session, "id": _job.request_id, "delete_run_id": _job.delete_run_id,
				"write_error": int(status.get("error", FAILED))}
			_pending_ready = false
			_update_receipt(_job.request_id, "retrying", str(status.get("reason", "write_failed")))
		else:
			_update_receipt(_job.request_id, "superseded", "failed_write_replaced")
		print("TOWER_SAVE_ASYNC_FAILURE reason=%s error=%d generation=%d dirty=true" % [status.get("reason", "unknown"), int(status.get("error", FAILED)), _generation])
	_job = null


func _is_validation_rejection(status: Dictionary) -> bool:
	# S1 returns this prefix only before disk admission. Preserve its disk and
	# codec contract; IO failures and cooperative cancellation remain retryable.
	return str(status.get("reason", "")).begins_with("validate_")


func begin_shutdown(timeout_msec: int = DRAIN_TIMEOUT_MSEC) -> void:
	if _closing: return
	# Graceful quit may arrive before the next frame. Capture while owners are
	# alive and admission is open, then use the existing bounded worker drain.
	_flush_combat_capture(true)
	_cancel_combat_capture("combat_capture_shutdown_incomplete")
	_closing = true
	_drain_timed_out = false
	_timeout_logged = false
	_drain_budget_msec = maxi(timeout_msec, 0)
	_deadline_msec = Time.get_ticks_msec() + _drain_budget_msec
	_reap_completed()
	# Freeze the one normal pending request at shutdown entry. It may follow
	# the active worker, but a failure during drain cannot refill this allowance.
	_shutdown_pending_id = 0
	if _shutdown_pending_is_normal():
		_shutdown_pending_id = int(_pending.id)
	elif not _pending.is_empty():
		if not bool(get_request_status(int(_pending.id)).terminal):
			_update_receipt(int(_pending.id), "cancelled", "shutdown_not_writing")
		_pending = {}
	_pending_ready = false
	_start_shutdown_pending()
	set_process(_thread != null or _shutdown_pending_id != 0)


func _shutdown_pending_is_normal() -> bool:
	if _pending.is_empty(): return false
	var status := get_request_status(int(_pending.id))
	if bool(status.terminal): return false
	if status.state == "queued": return true
	# Previously failed disk work gets one final attempt. Semantic rejection,
	# malformed data and cooperative timeout are not IO retry candidates.
	return status.state == "retrying" and int(_pending.get("write_error", FAILED)) in [
		ERR_FILE_NOT_FOUND, ERR_FILE_BAD_DRIVE, ERR_FILE_BAD_PATH,
		ERR_FILE_NO_PERMISSION, ERR_FILE_ALREADY_IN_USE, ERR_FILE_CANT_OPEN, ERR_FILE_CANT_READ,
		ERR_FILE_CANT_WRITE, ERR_CANT_OPEN, ERR_CANT_CREATE, ERR_UNAUTHORIZED,
		ERR_ALREADY_IN_USE]


func _start_shutdown_pending() -> void:
	if _thread != null or _shutdown_pending_id == 0: return
	if _drain_timed_out or Time.get_ticks_msec() >= _deadline_msec: return
	var request_id := _shutdown_pending_id
	_shutdown_pending_id = 0 # Consume before launch, including thread-start failure.
	if _pending.is_empty() or int(_pending.id) != request_id: return
	_pending_ready = true
	_start_pending()


func advance_shutdown() -> bool:
	_reap_completed()
	if _thread == null and _shutdown_pending_id == 0: return true
	if _drain_timed_out: return true
	if Time.get_ticks_msec() >= _deadline_msec:
		_drain_timed_out = true
		_shutdown_pending_id = 0
		_pending_ready = false
		if _job != null: _job.cancel()
		_log_drain_timeout()
		return true
	_start_shutdown_pending()
	return _thread == null


func _log_drain_timeout() -> void:
	_timeout_logged = true
	print("TOWER_SAVE_DRAIN_TIMEOUT budget_msec=%d active=%d pending=%d dirty=true" % [_drain_budget_msec, get_active_count(), get_pending_count()])


func drain_scene_exit(timeout_msec: int = DRAIN_TIMEOUT_MSEC) -> Dictionary:
	begin_shutdown(timeout_msec)
	while not advance_shutdown(): OS.delay_msec(1)
	# Cancelled work cannot outlive its owner. A system call already executing is
	# not forcibly interruptible by Godot; expose any cleanup tail, never hide it.
	_join_cancelled_worker()
	var result := get_status()
	_closing = false
	_drain_timed_out = false
	_pending_ready = false
	return result


func _join_cancelled_worker() -> void:
	if _thread == null: return
	var started := Time.get_ticks_msec()
	_job.cancel()
	var result: Dictionary = _thread.wait_to_finish()
	_thread = null
	_accept_completion(result)
	print("TOWER_SAVE_WORKER_REAP cleanup_msec=%d timed_out=%s active=0" % [Time.get_ticks_msec() - started, _drain_timed_out])


func _bind_scene(source_scene: Node) -> void:
	if source_scene == null or not source_scene.is_inside_tree(): return
	var previous: Node = _scene.get_ref() if _scene != null else null
	if previous == source_scene: return
	if previous != null and previous.tree_exiting.is_connected(_on_scene_exiting):
		previous.tree_exiting.disconnect(_on_scene_exiting)
	_scene = weakref(source_scene)
	source_scene.tree_exiting.connect(_on_scene_exiting, CONNECT_ONE_SHOT)


func _on_scene_exiting() -> void:
	_scene = null
	# ApplicationQuitCoordinator already owns the bounded application drain.
	if not _closing: drain_scene_exit()


func _exit_tree() -> void:
	if not _closing: begin_shutdown()
	while not advance_shutdown(): OS.delay_msec(1)
	_join_cancelled_worker()

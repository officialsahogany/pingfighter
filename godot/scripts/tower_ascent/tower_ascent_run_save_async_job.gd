extends RefCounted

# A job owns plain input data and a writer state. It never owns a Node, Flow,
# selection singleton, gameplay registry, or a callback into the scene tree.
class Cancellation:
	extends RefCounted
	var _mutex := Mutex.new()
	var _cancelled := false
	func cancel() -> void:
		_mutex.lock()
		_cancelled = true
		_mutex.unlock()
	func is_cancelled() -> bool:
		_mutex.lock()
		var result := _cancelled
		_mutex.unlock()
		return result


class CancellableStore:
	extends "res://scripts/tower_ascent/tower_ascent_run_save_store.gd"
	var cancellation: RefCounted
	func _checkpoint(_point: String, _temporary: String) -> int:
		return ERR_TIMEOUT if cancellation != null and cancellation.is_cancelled() else OK


class WriterState:
	extends RefCounted
	var path := ""
	var _store: CancellableStore
	# Only the serial worker accesses this instance, including its construction.
	# Retain S1's known generation watermark and retry state between jobs.
	func save_snapshot(session: Dictionary, snapshot: Dictionary, token: RefCounted) -> Dictionary:
		if _store == null:
			_store = CancellableStore.new()
			if not _store.set_save_path(path):
				return {"ok": false, "reason": "invalid_save_path", "error": ERR_INVALID_PARAMETER}
		_store.cancellation = token
		var result := _store.save(session, snapshot)
		_store.cancellation = null
		return result
	func delete_run(run_id: String, token: RefCounted) -> Dictionary:
		if _store == null:
			_store = CancellableStore.new()
			if not _store.set_save_path(path):
				return {"ok": false, "reason": "invalid_save_path", "error": ERR_INVALID_PARAMETER}
		_store.cancellation = token
		var result := _store.delete(run_id)
		_store.cancellation = null
		return result


var writer: RefCounted
var snapshot: Dictionary
var session: Dictionary
var request_id := 0
var delete_run_id := ""
var cancellation := Cancellation.new()


func cancel() -> void:
	cancellation.cancel()


func run() -> Dictionary:
	var started := Time.get_ticks_usec()
	var prepared := _before_save()
	var result: Dictionary
	if cancellation.is_cancelled():
		result = {"ok": false, "reason": "cancelled_before_write", "error": ERR_TIMEOUT}
	elif prepared != OK:
		result = {"ok": false, "reason": "prepare_worker", "error": prepared}
	elif not delete_run_id.is_empty():
		result = writer.delete_run(delete_run_id, cancellation)
	else:
		result = writer.save_snapshot(session, snapshot, cancellation)
	return {"status": result, "request_id": request_id,
		"worker_usec": Time.get_ticks_usec() - started}


# A narrow cooperative seam for deterministic slow/failing worker seals.
func _before_save() -> int:
	return OK

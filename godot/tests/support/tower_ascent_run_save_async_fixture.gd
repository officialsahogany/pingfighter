extends RefCounted

const Coordinator := preload("res://scripts/tower_ascent/tower_ascent_run_save_coordinator.gd")


class DelayedJob:
	extends "res://scripts/tower_ascent/tower_ascent_run_save_async_job.gd"
	var delay_msec := 0
	var fail := false
	func _before_save() -> int:
		var deadline := Time.get_ticks_msec() + delay_msec
		while Time.get_ticks_msec() < deadline:
			if cancellation.is_cancelled(): return ERR_TIMEOUT
			OS.delay_msec(1)
		return ERR_FILE_CANT_WRITE if fail else OK


class Service:
	extends "res://scripts/tower_ascent/tower_ascent_run_save_coordinator.gd"
	var delay_msec := 0
	var fail_next := false
	var reverse := ""
	var queue: Array[Dictionary] = []
	func request_snapshot(snapshot: Dictionary, session: Dictionary, source_scene: Node = null) -> Dictionary:
		if reverse == "empty" and snapshot.is_empty():
			# A deliberately broken empty-save policy, only on an injected test path.
			assert(get_save_path().is_absolute_path() and not get_save_path().begins_with("user://"))
			var file := FileAccess.open(get_save_path(), FileAccess.WRITE)
			file.close()
		return super.request_snapshot(snapshot, session, source_scene)
	func _make_job() -> RefCounted:
		var value := DelayedJob.new()
		value.delay_msec = delay_msec
		value.fail = fail_next
		fail_next = false
		return value
	func _copy_snapshot(snapshot: Dictionary) -> Dictionary:
		return snapshot if reverse == "alias" else super._copy_snapshot(snapshot)
	func is_dirty() -> bool:
		return false if reverse == "durable" else super.is_dirty() or not queue.is_empty()
	func _replace_pending(request: Dictionary) -> void:
		if reverse == "queue" and not _pending.is_empty():
			queue.append(request)
		else:
			super._replace_pending(request)
	func _start_pending() -> void:
		if _pending.is_empty() and not queue.is_empty():
			_pending = queue.pop_front()
			_pending_ready = true
		super._start_pending()
	func get_pending_count() -> int:
		return super.get_pending_count() + queue.size()
	func _log_drain_timeout() -> void:
		if reverse != "timeout": super._log_drain_timeout()
	func _join_cancelled_worker() -> void:
		if reverse != "leak": super._join_cancelled_worker()
	func _reap_completed() -> void:
		if reverse != "leak": super._reap_completed()


class NoTriggerFlow:
	extends "res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
	func _request_scripted_event_autosave(_before: Dictionary, _result: Dictionary) -> void:
		pass


class QuitProbe:
	extends "res://scripts/core/application_quit_coordinator.gd"
	var service: Node
	var reverse := ""
	var finalized := false
	var real_quit := false
	var on_finalize: Callable
	func _get_save_coordinator() -> Node:
		return service
	func _advance_save_drain() -> bool:
		return true if reverse == "quit" else super._advance_save_drain()
	func _finalize_quit() -> void:
		finalized = true
		set_process(false)
		if on_finalize.is_valid(): _quit_exit_code = int(on_finalize.call())
		if real_quit: super._finalize_quit()

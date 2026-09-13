extends RefCounted

const Store := preload("res://scripts/tower_ascent/tower_ascent_run_save_store.gd")

class Latch:
	extends RefCounted
	var mutex := Mutex.new()
	var reached := false
	var released := false
	func hold() -> void:
		mutex.lock(); reached = true; mutex.unlock()
		while true:
			mutex.lock()
			var done := released
			mutex.unlock()
			if done: return
			OS.delay_msec(1)
	func is_reached() -> bool:
		mutex.lock()
		var value := reached
		mutex.unlock()
		return value
	func release() -> void:
		mutex.lock(); released = true; mutex.unlock()

class QueueStore:
	extends "res://scripts/tower_ascent/tower_ascent_run_save_store.gd"
	var latch: RefCounted
	var fail := false
	var writes := 0
	func _checkpoint(point: String, _temporary: String) -> int:
		if point == "during_write":
			writes += 1
			if latch != null and writes == 1: latch.hold()
			if fail: return ERR_FILE_CANT_WRITE
		return OK

class Writer:
	extends RefCounted
	var store := QueueStore.new()
	func save_snapshot(session: Dictionary, snapshot: Dictionary, _token: RefCounted) -> Dictionary:
		return store.save(session, snapshot)

class DelayedRejectedJob:
	extends "res://scripts/tower_ascent/tower_ascent_run_save_async_job.gd"
	var delay_rejected := false
	func _before_save() -> int:
		if delay_rejected and snapshot.has("invalid_s10_queue_probe"):
			var until := Time.get_ticks_msec() + 600
			while Time.get_ticks_msec() < until and not cancellation.is_cancelled(): OS.delay_msec(1)
		return OK

class Service:
	extends "res://scripts/tower_ascent/tower_ascent_run_save_coordinator.gd"
	var launches := 0
	var reverse := ""
	var delay_rejected := false
	func _make_job() -> RefCounted:
		launches += 1
		var job := DelayedRejectedJob.new()
		job.delay_rejected = delay_rejected
		return job
	func _shutdown_pending_is_normal() -> bool:
		if reverse == "queue_rejected" and not _pending.is_empty(): return true
		return super._shutdown_pending_is_normal()
	func _start_shutdown_pending() -> void:
		if reverse == "queue_drop" and _shutdown_pending_id != 0:
			_update_receipt(_shutdown_pending_id, "cancelled", "shutdown_not_writing")
			_pending = {}
			_shutdown_pending_id = 0
			return
		super._start_shutdown_pending()

func run(h: SceneTree) -> void:
	var before: int = h._checks
	await _normal_queue(h, false)
	await _normal_queue(h, true)
	await _rejected_queue(h)
	await _io_retry(h, true)
	await _io_retry(h, false)
	print("S10_SHUTDOWN_QUEUE_CHECKS assertions=%d failures=%s ember=%s reverse=%s" % [h._checks - before, JSON.stringify(h._failures), OS.get_environment("TOWER_ASCENT_EMBER_RULES"), h._s10_reverse])

func _fresh(h: SceneTree, label: String) -> Service:
	var service := Service.new()
	service.reverse = h._s10_reverse
	var path := OS.get_user_data_dir().path_join("shutdown_queue_" + label + ".cfg")
	h._expect(service.set_save_path(path), "queue seal private path " + label)
	var writer := Writer.new()
	writer.store.set_save_path(path)
	service.set("_writer", writer)
	h.root.add_child(service)
	return service

func _wait_latch(h: SceneTree, latch: Latch) -> void:
	var until := Time.get_ticks_msec() + 15000
	while not latch.is_reached() and Time.get_ticks_msec() < until: await h.create_timer(0.01).timeout
	h._expect(latch.is_reached(), "first worker owns the real S1 partial-file write")

func _finish(h: SceneTree, service: Service) -> int:
	var started := Time.get_ticks_usec()
	while not service.advance_shutdown() and Time.get_ticks_usec() - started < 5000000: OS.delay_msec(1)
	h._expect(service.advance_shutdown(), "queue drain terminates within its bounded budget")
	return Time.get_ticks_usec() - started

func _read(service: Service) -> Dictionary:
	var store := Store.new()
	store.set_save_path(service.get_save_path())
	return store.load()

func _normal_queue(h: SceneTree, expired: bool) -> void:
	var service := _fresh(h, "expired" if expired else "normal")
	var writer: RefCounted = service.get("_writer")
	var latch := Latch.new()
	writer.store.latch = latch
	var first: Dictionary = service.request_snapshot(h._base, h._session)
	service.poll()
	await _wait_latch(h, latch)
	var next: Dictionary = h._base.duplicate(true)
	next.run_state.gold += 17
	var second: Dictionary = service.request_snapshot(next, h._session)
	h._expect(first.accepted and second.accepted and service.get_active_count() == 1 and service.get_pending_count() == 1, "N is writing while normal boundary N+1 waits")
	service.begin_shutdown(0 if expired else 4000)
	service.set_process(false) # Explicitly exercise advance_shutdown, independent of idle poll.
	latch.release()
	var elapsed := _finish(h, service)
	# Timeout may leave the first worker to reap; joining never admits N+1.
	service.call("_join_cancelled_worker")
	var loaded := _read(service)
	if expired:
		h._expect(service.launches == 1 and service.get_status().drain_timed_out and not second.completion.is_durable(), "expired budget never starts the queued boundary")
	else:
		h._expect(service.launches == 2 and first.completion.is_durable() and second.completion.is_durable(), "normal shutdown serially writes N then N+1 exactly once")
		h._expect(loaded.found and loaded.generation == 2 and loaded.snapshot == next, "fresh S1 reopen contains N+1 and its exact newer boundary bytes")
		h._expect(not service.is_dirty() and not service.get_status().drain_timed_out, "normal queue drain has no lost or waiting payload")
	print("S10_QUEUE_NORMAL expired=%s generation=%d launches=%d elapsed_usec=%d durable_next=%s" % [expired, loaded.get("generation", 0), service.launches, elapsed, second.completion.is_durable()])
	service.free()

func _rejected_queue(h: SceneTree) -> void:
	var service := _fresh(h, "rejected")
	var invalid := {"invalid_s10_queue_probe": true}
	var rejected: Dictionary = service.request_snapshot(invalid, h._session)
	service.poll()
	await h._await_worker(service)
	h._expect(rejected.completion.get_status().state == "rejected", "terminal queue seal starts with a real S1 validation rejection")
	var writer: RefCounted = service.get("_writer")
	var latch := Latch.new()
	writer.store.latch = latch
	service.delay_rejected = true
	var first: Dictionary = service.request_snapshot(h._base, h._session)
	service.poll()
	await _wait_latch(h, latch)
	# A rejected request is normally absent from pending. Retain the actual
	# rejected receipt and image here to test defensive shutdown eligibility.
	service.set("_pending", {"id": rejected.request_id, "snapshot": invalid, "session": h._session})
	service.set("_pending_ready", true)
	var before := service.launches
	service.begin_shutdown(200)
	service.set_process(false)
	h._expect(not service.advance_shutdown(), "terminal backlog does not skip the active disk worker")
	latch.release()
	var elapsed := _finish(h, service)
	service.call("_join_cancelled_worker")
	var loaded := _read(service)
	h._expect(service.launches == before and rejected.completion.get_status().state == "rejected", "terminal pending receipt is discarded without another worker attempt")
	h._expect(elapsed < 100000 and not service.get_status().drain_timed_out, "terminal backlog consumes no drain budget after N completes")
	h._expect(first.completion.is_durable() and loaded.found and loaded.generation == 1 and loaded.snapshot == h._base, "terminal backlog leaves only the exact N disk boundary")
	print("S10_QUEUE_REJECTED generation=%d extra_launches=%d elapsed_usec=%d timed_out=%s" % [loaded.get("generation", 0), service.launches - before, elapsed, service.get_status().drain_timed_out])
	service.free()

func _io_retry(h: SceneTree, repaired: bool) -> void:
	var service := _fresh(h, "io_repaired" if repaired else "io_failed")
	var writer: RefCounted = service.get("_writer")
	writer.store.fail = true
	var request: Dictionary = service.request_snapshot(h._base, h._session)
	service.poll()
	await h._await_worker(service)
	h._expect(request.completion.get_status().state == "retrying" and service.get_pending_count() == 1, "real IO-only failure is retained before shutdown")
	writer.store.fail = not repaired
	service.begin_shutdown(4000)
	# Exercise idle poll as well as the direct drain path used above.
	await h._await_worker(service)
	for attempt in range(3): service.poll()
	h._expect(service.advance_shutdown() and service.launches == 2, "preexisting IO failure receives one final attempt and no drain retry loop")
	var loaded := _read(service)
	h._expect(request.completion.is_durable() == repaired and bool(loaded.found) == repaired, "final IO attempt reports real disk outcome without false durability")
	print("S10_QUEUE_IO repaired=%s launches=%d durable=%s dirty=%s" % [repaired, service.launches, request.completion.is_durable(), service.is_dirty()])
	service.free()

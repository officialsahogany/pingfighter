extends RefCounted

const Budget := preload("res://scripts/tower_ascent/tower_combat_capture_budget.gd")

# Exercise the production queue with real private-path worker/store/barriers.
# The probe replaces only live-owner export; S5 separately covers real export.
class Capture:
	extends RefCounted
	var service: Node
	var snapshot: Dictionary
	var session: Dictionary
	var calls := 0
	var cancelled := ""
	func capture_deferred() -> void:
		calls += 1
		service.request_snapshot(snapshot, session)
	func cancel_deferred_capture(reason: String) -> void:
		cancelled = reason


func _capture(h: Object, service: Node) -> Capture:
	var capture := Capture.new()
	capture.service = service
	capture.snapshot = h._snapshot.duplicate(true)
	capture.session = h._fixture.session(capture.snapshot)
	return capture


func run(h: Object) -> void:
	var before: int = h._failures.size()
	var service: Node = h._fresh("capture_frame")
	var capture := _capture(h, service)
	h._expect(service.queue_combat_capture(capture, null), "capture scalar slot accepted")
	service.poll()
	service.poll()
	h._expect(capture.calls == 0 and service.is_dirty() and service.get_status().accepted_requests == 0, "same-frame repeated poll leaves capture queued without snapshot admission")
	await h.process_frame
	await h.process_frame
	service.poll()
	h._wait(service)
	h._expect(capture.calls == 1 and h._read(service.get_save_path()).found, "next frame exports once and really persists")
	var deleted := _capture(h, service)
	service.queue_combat_capture(deleted, null)
	var admission: Dictionary = service.request_delete(str(h._snapshot.run_id))
	h._expect(admission.accepted and deleted.cancelled == "combat_capture_deleted", "delete cancels deferred capture before barrier")
	h._wait(service)
	await h.process_frame
	await h.process_frame
	h._expect(deleted.calls == 0 and not h._read(service.get_save_path()).found, "completed delete barrier cannot be resurrected by a late capture")
	service.free()

	service = h._fresh("capture_shutdown")
	capture = _capture(h, service)
	service.queue_combat_capture(capture, null)
	service.begin_shutdown(4000)
	h._expect(capture.calls == 1, "shutdown exports before closing admission")
	while not service.advance_shutdown(): OS.delay_msec(1)
	h._expect(not service.is_dirty() and h._read(service.get_save_path()).found, "same-frame graceful shutdown drains capture to real disk")
	service.free()

	service = h._fresh("capture_scene_exit")
	var scene := Node.new()
	h.root.add_child(scene)
	capture = _capture(h, service)
	service.queue_combat_capture(capture, scene)
	scene.free()
	h._expect(capture.calls == 1 and not service.is_dirty() and h._read(service.get_save_path()).found, "source tree exit flushes and drains queued capture")
	service.free()

	service = h._fresh("capture_detach")
	capture = _capture(h, service)
	service.queue_combat_capture(capture, null)
	service.cancel_combat_capture(capture)
	await h.process_frame
	await h.process_frame
	h._expect(capture.calls == 0 and capture.cancelled == "combat_capture_detached" and not service.is_dirty(), "reset cancellation retires callback without a delayed write")
	service.free()
	h._seal("deferred_combat_capture", before, "frame_fence+delete_barrier+shutdown+scene_exit+reset")
	_test_prepared_admission(h)


func _test_prepared_admission(h: Object) -> void:
	var before: int = h._failures.size()
	var service: Node = h._fresh("prepared_capture")
	var source: Dictionary = h._snapshot.duplicate(true)
	var image := Budget.new()
	image.begin(source)
	var session: Dictionary = h._fixture.session(source)
	var partial: Dictionary = service.request_prepared_snapshot(image, session)
	h._expect(not partial.accepted and not service.is_dirty() and service.get_status().accepted_requests == 0, "partial prepared image cannot enter writer or allocate receipt")
	while not image.advance(0): pass
	var accepted: Dictionary = service.request_prepared_snapshot(image, session)
	h._expect(accepted.accepted and service.is_dirty(), "completed checked image enters real coordinator")
	source.run_id = "changed_after_handoff"
	h._wait(service)
	var loaded: Dictionary = h._read(service.get_save_path())
	h._expect(loaded.found and loaded.snapshot.run_id == h._snapshot.run_id, "prepared image persists without mutable source alias")
	h._expect(not service.request_prepared_snapshot(image, session).accepted, "prepared image cannot be admitted twice")
	image.begin(h._snapshot)
	while not image.advance(0): pass
	var deletion: Dictionary = service.request_delete(str(h._snapshot.run_id))
	h._expect(deletion.accepted and not service.request_prepared_snapshot(image, session).accepted, "delete barrier rejects completed prepared admission")
	h._wait(service)
	h._expect(not h._read(service.get_save_path()).found, "prepared path preserves real disk tombstone")
	service.free()
	h._seal("budgeted_capture_admission", before, "partial_reject+copy_ownership+single_use+delete_barrier")

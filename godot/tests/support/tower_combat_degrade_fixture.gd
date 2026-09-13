extends "res://tests/support/tower_combat_checkpoint_fixture.gd"

const Gate := preload("res://scripts/tower_ascent/tower_combat_checkpoint_gate.gd")
const Coordinator := preload("res://scripts/tower_ascent/tower_ascent_run_save_coordinator.gd")
const Events := preload("res://scripts/tower_ascent/tower_event_encounter_catalog.gd")
const Overlay := preload("res://scripts/tower_ascent/tower_combat_save_overlay.gd")

class BlockingGate:
	extends "res://scripts/tower_ascent/tower_combat_checkpoint_gate.gd"
	func _skip_checkpoint(reason: String) -> void:
		failure_reason = reason
		_capture_required = true
		_deadline_usec = _now_usec() + WAIT_BUDGET_USEC
		_set_wait_state("waiting")

class SpamGate:
	extends "res://scripts/tower_ascent/tower_combat_checkpoint_gate.gd"
	func accepted_score(flow: Object, owner: Node, registry: Object) -> bool:
		_checkpoint_skipped = false
		return super.accepted_score(flow, owner, registry)

class RejectedGate:
	extends "res://scripts/tower_ascent/tower_combat_checkpoint_gate.gd"
	func _capture_assemble() -> void:
		super._capture_assemble()
		_checkpoint.encounter.stage += 1 # Valid capture, rejected by the real S1 validator.

class NoModalGate:
	extends "res://scripts/tower_ascent/tower_combat_checkpoint_gate.gd"
	func _set_wait_state(value: String) -> void:
		super._set_wait_state("idle" if value == "failed" else value)

class CountService:
	extends "res://scripts/tower_ascent/tower_ascent_run_save_coordinator.gd"
	var launches := 0
	var reverse := ""
	func _make_job() -> RefCounted:
		launches += 1
		return super._make_job()
	func _is_validation_rejection(status: Dictionary) -> bool:
		return false if reverse == "retry" else super._is_validation_rejection(status)

class IncompleteCapture:
	extends RefCounted
	var cancelled := false
	func advance_deferred_capture(_shutdown: bool) -> bool: return false
	func cancel_deferred_capture(_reason: String) -> void: cancelled = true

class OldDrainService:
	extends "res://scripts/tower_ascent/tower_ascent_run_save_coordinator.gd"
	func begin_shutdown(timeout_msec: int = 4000) -> void:
		_flush_combat_capture(true)
		_closing = true
		_deadline_msec = Time.get_ticks_msec() + timeout_msec
	func advance_shutdown() -> bool:
		return not is_dirty() or Time.get_ticks_msec() >= _deadline_msec

class WriteLatch:
	extends RefCounted
	var mutex := Mutex.new()
	var reached := false
	var released := false
	var temporary := ""
	func hold(path: String) -> void:
		mutex.lock()
		reached = true
		temporary = path
		mutex.unlock()
		while not is_released(): OS.delay_msec(1)
	func is_released() -> bool:
		mutex.lock()
		var value := released
		mutex.unlock()
		return value
	func state() -> Dictionary:
		mutex.lock()
		var value := {"reached": reached, "temporary": temporary}
		mutex.unlock()
		return value
	func release() -> void:
		mutex.lock()
		released = true
		mutex.unlock()

class WriteStore:
	extends "res://scripts/tower_ascent/tower_ascent_run_save_store.gd"
	var latch: RefCounted
	var fail := false
	func _checkpoint(point: String, temporary: String) -> int:
		if point == "during_write":
			if fail: return ERR_FILE_CANT_WRITE
			if latch != null: latch.hold(temporary)
		return OK

class WriteState:
	extends RefCounted
	var store: RefCounted
	func save_snapshot(session: Dictionary, snapshot: Dictionary, _token: RefCounted) -> Dictionary:
		return store.save(session, snapshot)

class NoWaitService:
	extends "res://scripts/tower_ascent/tower_ascent_run_save_coordinator.gd"
	func advance_shutdown() -> bool: return true

var _s10_reverse := ""
var _last_combat: Dictionary = {}

func _write() -> void:
	_s10_reverse = OS.get_environment("S10_REVERSE")
	var fixture := SaveFixture.new()
	_base = fixture.build(OS.get_user_data_dir()).MAP_TRANSITION
	for failure in fixture.failures: _expect(false, failure)
	_expect(_base.schema_version == 12 and _base.has("guest_guardian"), "S10 captures the current v12 guest-aware stable boundary")
	_session = fixture.session(_base)
	_expect(_flow.restore_snapshot(_base), "S10 stable boundary restores")
	for node: Dictionary in _flow.get_graph_nodes():
		var resolved := BossRegistry.new().resolve_battle_encounter_for_node(node)
		if int(resolved.get("stage", 0)) != 1: continue
		_encounter = resolved
		_flow.set("_current_node_id", str(node.id))
		break
	_expect(not _encounter.is_empty(), "S10 generated combat node exists")
	if _encounter.is_empty(): return
	_flow.set("_phase", 0)
	_prepare_runtime(int(_encounter.stage))
	_session.stage_boss_variant = _encounter.variant
	for key: String in _session: root.get_node("GameSelectionState").set(key, _session[key])
	if Flags.is_ember_rules_enabled():
		var run: Object = _flow.get_ember_run_state()
		run.ember_max = 9
		run.ember_current = 9
		_deps.score_state.configure_ember_goal(9, 5)
		_registry.get_instance("ember_run_life_state").begin_battle(run, _deps.score_state)
	var store := Store.new()
	store.set_save_path(_service.get_save_path())
	_expect(store.save(_session, _base).ok, "S10 stable disk image exists before combat")
	_service.adopt_loaded_snapshot(_base, store.load().generation)
	await _validation_rejection()
	await _shutdown_incomplete()
	await _writing_drain()
	await preload("res://tests/support/tower_shutdown_queue_fixture.gd").new().run(self)
	await _write_failure_modal()
	await _encounter_policy()
	await _missing_owner()
	_expect(_s10_reverse in ["", "block", "log", "retry", "drain", "write", "modal", "resume", "queue_drop", "queue_rejected"], "known S10 reverse")
	print("S10_CHECKS mode=write assertions=%d failures=%s ember=%s reverse=%s" % [_checks, JSON.stringify(_failures), OS.get_environment("TOWER_ASCENT_EMBER_RULES"), _s10_reverse])
	if not _failures.is_empty(): return
	print("S10_ABRUPT_READY")
	# Supervisor terminates this owned process without scene/worker shutdown.
	while true: await process_frame

func _install_gate(gate: RefCounted) -> void:
	_flow.combat_checkpoint_gate.detach_scene()
	_flow.combat_checkpoint_gate = gate
	gate.begin_entry(_encounter)
	_deps.scoreboard_state.combat_checkpoint_gate = null

func _score() -> void:
	_deps.score_state.force_score(0, 1)
	ScoreEvents.new().handle_score_event("boss", _deps, {})

func _await_worker(service: Node) -> void:
	var deadline := Time.get_ticks_msec() + 15000
	while service.get_active_count() > 0 and Time.get_ticks_msec() < deadline:
		await create_timer(0.01).timeout
		service.poll()
	_expect(service.get_active_count() == 0, "S10 owned worker reaped")

func _await_capture() -> void:
	for frame in range(300):
		await process_frame
		_service.poll()
		if not _service.get_status().capture_pending: return
	_expect(false, "S10 capture terminates")

func _validation_rejection() -> void:
	var service := CountService.new()
	service.reverse = _s10_reverse
	service.set_save_path(OS.get_user_data_dir().path_join("rejected.cfg"))
	root.add_child(service)
	var invalid := _base.duplicate(true)
	invalid["combat_checkpoint"] = {"complete": false}
	var request := service.request_snapshot(invalid, _session)
	service.poll()
	await _await_worker(service)
	var status: Dictionary = request.completion.get_status()
	_expect(status.state == "rejected" and status.terminal and not status.durable, "validation rejection is terminal and never durable")
	for attempt in range(3):
		_expect(not service.retry(), "rejected input has no retry admission")
		service.poll()
		await _await_worker(service)
	_expect(service.launches == 1, "deterministic input runs the worker exactly once")
	var started := Time.get_ticks_usec()
	service.begin_shutdown()
	var done := service.advance_shutdown()
	var elapsed := Time.get_ticks_usec() - started
	_expect(done and elapsed < 100000 and not service.get_status().drain_timed_out, "rejected-only shutdown returns immediately")
	print("S10_REJECT state=%s launches=%d drain_usec=%d" % [status.state, service.launches, elapsed])
	service.free()
	var gate := RejectedGate.new()
	_install_gate(gate)
	_score()
	await _await_capture()
	await _await_worker(_service)
	var receipt: RefCounted = gate.get("_receipt")
	_expect(receipt != null and receipt.get_status().state == "rejected", "production combat envelope reaches the real rejecting validator")
	_expect(_deps.scoreboard_state.update_scoreboard(100.0) == 1 and gate.wait_state == "idle", "worker validation rejection releases the actual scoreboard without modal")
	_expect(not _service.is_dirty() and not gate.is_dirty(), "rejected combat request does not remain dirty")

func _shutdown_incomplete() -> void:
	var service: Node = OldDrainService.new() if _s10_reverse == "drain" else Coordinator.new()
	service.set_save_path(OS.get_user_data_dir().path_join("incomplete.cfg"))
	root.add_child(service)
	var capture := IncompleteCapture.new()
	service.queue_combat_capture(capture, _owner)
	var started := Time.get_ticks_usec()
	service.begin_shutdown(4000)
	while not service.advance_shutdown(): await create_timer(0.01).timeout
	var elapsed := Time.get_ticks_usec() - started
	_expect(elapsed < 100000 and capture.cancelled, "incomplete-only shutdown cancels capture and never waits four seconds")
	_expect(service.get_active_count() == 0, "incomplete shutdown never starts a writer")
	print("S10_INCOMPLETE_DRAIN elapsed_usec=%d cancelled=%s" % [elapsed, capture.cancelled])
	service.cancel_combat_capture(capture)
	service.free()

func _writing_drain() -> void:
	var service: Node = NoWaitService.new() if _s10_reverse == "write" else Coordinator.new()
	var path := OS.get_user_data_dir().path_join("mid_write.cfg")
	service.set_save_path(path)
	root.add_child(service)
	var latch := WriteLatch.new()
	var writer := WriteState.new()
	writer.store = WriteStore.new()
	writer.store.set_save_path(path)
	writer.store.latch = latch
	service.set("_writer", writer)
	var request: Dictionary = service.request_snapshot(_base, _session)
	service.poll()
	var until := Time.get_ticks_msec() + 15000
	while not latch.state().reached and Time.get_ticks_msec() < until: await create_timer(0.01).timeout
	_expect(latch.state().reached, "worker reached actual S1 half-file write seam")
	var temporary := str(latch.state().temporary)
	_expect(FileAccess.file_exists(temporary) and not FileAccess.file_exists(path), "only the unfinished temporary exists mid-write")
	service.begin_shutdown(4000)
	_expect(not service.advance_shutdown() and not request.completion.is_durable(), "shutdown waits for the real disk writer")
	latch.release()
	await _await_worker(service)
	var store := Store.new()
	store.set_save_path(path)
	var loaded := store.load()
	_expect(service.advance_shutdown() and request.completion.is_durable() and loaded.found, "released writer commits before drain completes")
	_expect(loaded.get("snapshot", {}) == _base and not FileAccess.file_exists(temporary), "no partial file remains after drain")
	print("S10_WRITING_DRAIN half_file=true durable=%s active=%d" % [request.completion.is_durable(), service.get_active_count()])
	service.free()

func _write_failure_modal() -> void:
	var writer := WriteState.new()
	writer.store = WriteStore.new()
	writer.store.set_save_path(_service.get_save_path())
	writer.store.fail = true
	_service.set("_writer", writer)
	var gate: RefCounted = NoModalGate.new() if _s10_reverse == "modal" else Gate.new()
	_install_gate(gate)
	var overlay := Overlay.prepare(_owner, gate)
	_score()
	await _await_capture()
	await _await_worker(_service)
	var receipt: RefCounted = gate.get("_receipt")
	_expect(receipt != null and receipt.get_status().state == "retrying", "actual S1 disk write failure remains retryable")
	gate.set_clock_for_tests(int(gate.get("_deadline_usec")) + 1)
	gate.poll_wait()
	_expect(gate.wait_state == "failed" and overlay.retry_button.visible and _deps.scoreboard_state.update_scoreboard(100.0) == 0, "disk-full-equivalent IO failure retains failure modal and serve lock")
	writer.store.fail = false
	gate.retry_wait()
	_service.retry()
	_service.poll()
	await _await_worker(_service)
	_expect(receipt != null and receipt.is_durable(), "same IO request can succeed after repair")
	_last_combat = _service.get_durable_snapshot().snapshot
	gate.filter_result(1)
	gate.release_failure_modal()
	overlay.free()
	print("S10_WRITE_FAILURE retry_durable=%s" % [receipt != null and receipt.is_durable()])

func _encounter_policy() -> void:
	var live: Dictionary = _flow.export_snapshot(false)
	var node_id := str(live.current_node_id)
	live.scripted_event_state = {"visits": [{"node_id": node_id, "combat": {"status": "in_combat", "encounter_id": "sanjeok", "node_resolution_id": "s10"}}]}
	var encounter := Checkpoint.resolve_encounter(live)
	_expect(encounter.stage == Events.ENCOUNTERS.sanjeok.stage and encounter.variant == Events.ENCOUNTERS.sanjeok.variant, "Sanjeok identity comes from the authored encounter catalog")
	var events: Object = _flow.get("_scripted_event_node")
	var previous: Dictionary = events.get_combat_state(node_id)
	events.call("_store_combat", node_id, live.scripted_event_state.visits[0].combat)
	var gate := Gate.new()
	_install_gate(gate)
	_expect(not gate.accepted_score(_flow, _owner, _registry) and gate.failure_reason == "event_combat_checkpoint_out_of_scope", "Sanjeok remains S4 event-boundary restart, without a combat checkpoint")
	_expect(gate.filter_result(1) == 1, "excluded event result passes immediately")
	events.call("_store_combat", node_id, previous)
	var mismatch := _last_combat.duplicate(true)
	# Stage mismatch is checked after owner schema validation; keep real owners
	# and alter encounter stage instead to reproduce the exact validator reason.
	mismatch.combat_checkpoint.encounter.stage = 7
	var reason := Checkpoint.validate(mismatch)
	_expect(reason == "combat_encounter", "encounter versus captured-stage mismatch yields exact combat_encounter refusal")
	print("S10_SANJEOK resolve=%s policy=event_boundary_restart mismatch_reason=%s" % [JSON.stringify(encounter), reason])
	gate = Gate.new()
	_install_gate(gate)
	# Exercise unresolved identity at the actual cursor step using a private
	# same-run export with no graph node; never alter the live lane's logic.
	gate.set("_live_image", {"run_id": _base.run_id, "current_node_id": "missing"})
	gate.set("_registry", _registry)
	gate.call("_capture_score_identity")
	_expect(gate.failure_reason == "combat_encounter_unresolved" and gate.filter_result(1) == 1, "unresolved encounter retires capture immediately")

func _missing_owner() -> void:
	# Restore an actual stable disk boundary, then test an entire battle with a
	# removed owner. Its original disk bytes must survive abrupt process death.
	_service.set("_writer", null)
	var path := OS.get_user_data_dir().path_join("skipped.cfg")
	_expect(_service.set_save_path(path), "skipped battle uses its private clean slot")
	var store := Store.new()
	store.set_save_path(path)
	_expect(store.save(_session, _base).ok, "pre-battle boundary is durable")
	_service.adopt_loaded_snapshot(_base, store.load().generation)
	var gate: RefCounted = Gate.new()
	if _s10_reverse == "block": gate = BlockingGate.new()
	elif _s10_reverse == "log": gate = SpamGate.new()
	_install_gate(gate)
	var stage: int = _owner.current_stage
	var key: String = str(Owners.STAGES[stage].keys().back()).get_slice(".", 0)
	_expect(Owners.resolve(key, _owner, _registry) != null, "removed owner is selected from the current prepared manifest")
	_registry.overrides[key] = null
	var before: int = _service.get_status().accepted_requests
	var before_hash := FileAccess.get_sha256(path)
	print("S10_SKIP_LOG_BEGIN")
	for point in range(3):
		var started := Time.get_ticks_usec()
		_score()
		var result: int = _deps.scoreboard_state.update_scoreboard(100.0)
		var elapsed := Time.get_ticks_usec() - started
		_expect(result == 1 and gate.wait_state == "idle" and elapsed < 100000, "missing owner opens next serve immediately point=" + str(point))
		_expect(not gate.is_dirty() and gate.get("_receipt") == null, "skipped point has no fabricated checkpoint or receipt")
	print("S10_SKIP_LOG_END")
	if _s10_reverse == "block":
		gate.set_clock_for_tests(int(gate.get("_deadline_usec")) + 1)
		gate.poll_wait()
		print("S10_BLOCK_COUNTERPROOF wait_state=%s budget_usec=%d" % [gate.wait_state, gate.WAIT_BUDGET_USEC])
	_expect(_service.get_status().accepted_requests == before and FileAccess.get_sha256(path) == before_hash, "skipped combat never replaces its pre-battle durable bytes")
	_registry.overrides.erase(key)
	if _s10_reverse == "resume": _expect(store.save(_session, _last_combat).ok, "reverse commits an incorrectly retained combat checkpoint")
	var manifest := ConfigFile.new()
	manifest.set_value("skip", "writer_pid", OS.get_process_id())
	manifest.set_value("skip", "fingerprint", Checkpoint.fingerprint(_base))
	manifest.set_value("skip", "sha256", before_hash)
	_expect(manifest.save("user://s10_manifest.cfg") == OK, "abrupt-restart expectations recorded outside the save slot")
	gate.begin_entry(_encounter)

func _read() -> void:
	var manifest := ConfigFile.new()
	_expect(manifest.load("user://s10_manifest.cfg") == OK, "abrupt writer manifest exists")
	_expect(int(manifest.get_value("skip", "writer_pid", 0)) != OS.get_process_id(), "resume runs in a genuinely fresh process")
	var path := OS.get_user_data_dir().path_join("skipped.cfg")
	var store := Store.new()
	store.set_save_path(path)
	var loaded := store.load()
	_expect(loaded.found and not loaded.snapshot.has("combat_checkpoint"), "abrupt skipped battle resumes the prior stable boundary")
	_expect(loaded.snapshot.schema_version == 12 and loaded.snapshot.has("guest_guardian"), "fresh S10 process reopens the v12 stable boundary")
	_expect(FileAccess.get_sha256(path) == manifest.get_value("skip", "sha256"), "abrupt shutdown preserves exact pre-battle disk bytes")
	_expect(Checkpoint.fingerprint(loaded.snapshot) == manifest.get_value("skip", "fingerprint"), "resumed boundary matches the original stable snapshot")
	var entry := ResumeEntry.new()
	entry.inspect_slot(path)
	_expect(entry.install(root.get_node("GameSelectionState")), "production resume selection installs the stable boundary")
	_expect(_flow.prepare_resume_snapshot(loaded.snapshot, _owner, _registry), "production flow prepares pre-battle resume")
	_expect(_flow.activate_prepared_resume(Callable(self, "_route"), Callable(), Callable()), "production flow activates the pre-battle boundary")
	_expect(str(_flow.get("_current_node_id")) == str(loaded.snapshot.current_node_id), "activated resume retains the exact saved boundary node")
	_expect(not _flow.combat_checkpoint_gate.has_restore(), "skipped battle never claims a score-checkpoint restore")
	# Activation enters the production modal lifecycle. Release its owner-bound
	# cooldown leases before the inherited fixture frees the scene owner.
	_flow.call("_reset_runtime_state")
	print("S10_CHECKS mode=read assertions=%d failures=%s ember=%s reverse=%s" % [_checks, JSON.stringify(_failures), OS.get_environment("TOWER_ASCENT_EMBER_RULES"), OS.get_environment("S10_REVERSE")])

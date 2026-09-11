extends SceneTree
# expect-zero-object-leaks

const Coordinator := preload("res://scripts/tower_ascent/tower_ascent_run_save_coordinator.gd")
const Store := preload("res://scripts/tower_ascent/tower_ascent_run_save_store.gd")
const Codec := preload("res://scripts/tower_ascent/tower_ascent_run_save_codec.gd")
const Fixture := preload("res://tests/support/tower_ascent_run_save_fixture.gd")
const AsyncFixture := preload("res://tests/support/tower_ascent_run_save_async_fixture.gd")
const EventFixture := preload("res://tests/support/tower_scripted_event_test_fixture.gd")
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Arrival := preload("res://tests/tower_ascent_node_arrival_test_fixture.gd")
const Catalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")
const EventNode := preload("res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")

var _checks := 0
var _failures: Array[String] = []
var _reverse := ""
var _private_root := ""
var _serial := 0
var _fixture := Fixture.new()
var _snapshot := {}
var _live_before := ""
var _quit_service: Node
var _quit_started := 0
var _event_seed := 0
var _completed_seals: Array[String] = []


func _initialize() -> void:
	_reverse = OS.get_environment("S2_REVERSE")
	_private_root = OS.get_cache_dir().path_join("tower_s2_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	_expect(DirAccess.make_dir_recursive_absolute(_private_root) == OK, "isolated directory created")
	_live_before = _digest(Store.SAVE_PATH)
	call_deferred("_run")


func _run() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	# Injection precedes every action on a current scene. Fixture-only Flow
	# owners are null, so unrelated tower smokes never write the user's slot.
	var production: Node = root.get_node("TowerRunSaveCoordinator")
	_expect(root.get_node("ApplicationQuitCoordinator").call("_get_save_coordinator") == production, "production quit autoload lookup resolves the writer")
	_expect(production.set_save_path(_path("trigger")), "autoload path injected before I/O")
	var snapshots := _fixture.build(_private_root)
	for failure in _fixture.failures: _expect(false, failure)
	_expect(snapshots.has("NODE_MODAL"), "real export fixture exists")
	if not snapshots.has("NODE_MODAL"):
		quit(_finish())
		return
	_snapshot = snapshots.NODE_MODAL
	_verify_coalescing()
	_verify_handoff_and_durable()
	_verify_live_reference_rejection()
	_verify_active_replacement_and_retry()
	_verify_empty_noop()
	_verify_scene_and_timeout()
	await preload("res://tests/support/tower_combat_capture_queue_fixture.gd").new().run(self)
	_verify_trigger(production)
	if _reverse.is_empty(): _measure_trigger(production)
	await _verify_timeout_quit()
	_start_normal_quit()


func _path(label: String) -> String:
	_serial += 1
	return _private_root.path_join("%s_%d.cfg" % [label, _serial])


func _fresh(label: String, reverse: String = "") -> AsyncFixture.Service:
	var service := AsyncFixture.Service.new()
	_expect(service.set_save_path(_path(label)), "private path injection " + label)
	_expect(service.get_save_path().begins_with(_private_root + "/") and service.get_save_path() != Store.SAVE_PATH, "isolation before I/O " + label)
	service.reverse = reverse
	root.add_child(service)
	return service


func _read(path: String) -> Dictionary:
	_expect(path.begins_with(_private_root + "/"), "read path isolated")
	var store := Store.new()
	_expect(store.set_save_path(path), "reader path injected")
	return store.load()


func _wait(service: Node, timeout_msec: int = 10000) -> void:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while service.get_active_count() > 0 or service.get_pending_count() > 0:
		service.poll()
		if Time.get_ticks_msec() >= deadline: break
		OS.delay_msec(1)
	_expect(service.get_active_count() == 0 and service.get_pending_count() == 0, "worker completed within test budget")


func _verify_coalescing() -> void:
	var before := _failures.size()
	var service := _fresh("coalesce", "queue" if _reverse == "queue" else "")
	for value in [1, 2, 3]:
		var snapshot := _snapshot.duplicate(true)
		snapshot.s2_probe = value
		var receipt: Dictionary = service.request_snapshot(snapshot, _fixture.session(snapshot))
		_expect(receipt.accepted and not receipt.durable, "request receipt is not durable")
	_expect(service.get_pending_count() == 1 and service.get_active_count() == 0, "three requests occupy one deferred slot")
	_expect(service.get_generation() == 0 and not FileAccess.file_exists(service.get_save_path()), "request does not touch disk or generation")
	_wait(service)
	var loaded := _read(service.get_save_path())
	_expect(loaded.get("found", false), "coalesced disk file exists")
	if loaded.get("found", false):
		_expect(loaded.snapshot.get("s2_probe") == 3, "only newest snapshot on disk")
		_expect(loaded.generation == 1 and service.get_generation() == 1, "coalescing advances exactly one generation")
	_expect(not FileAccess.file_exists(service.get_save_path() + Store.BACKUP_SUFFIX), "no intermediate generation left in backup")
	_seal("coalescing", before, "requests=3 expected_generation=1 pending_max=1")
	service.free()


func _verify_handoff_and_durable() -> void:
	var before := _failures.size()
	var service := _fresh("handoff", _reverse if _reverse in ["alias", "durable"] else "")
	service.delay_msec = 120
	var snapshot := _snapshot.duplicate(true)
	snapshot.s2_probe = {"nested": [11, 22]}
	var session := _fixture.session(snapshot)
	service.request_snapshot(snapshot, session)
	_expect(service.is_dirty() and service.get_generation() == 0, "dirty immediately after acceptance")
	snapshot.s2_probe.nested[0] = 999
	session.character_name = "mutated caller"
	service.poll()
	_expect(service.get_active_count() == 1 and service.is_dirty(), "dirty throughout active worker")
	_expect(service.get_generation() == 0 and not FileAccess.file_exists(service.get_save_path()), "delayed worker cannot report early durable")
	_wait(service)
	var loaded := _read(service.get_save_path())
	_expect(loaded.get("found", false), "handoff file exists")
	if loaded.get("found", false):
		_expect(loaded.snapshot.s2_probe.nested[0] == 11, "snapshot nested alias rejected")
		_expect(loaded.session.character_name != "mutated caller", "session alias rejected")
	_expect(not service.is_dirty() and service.get_generation() == 1, "clean only after durable result reaped")
	_seal("handoff_durable", before, "caller_mutated=true completion_generation=1")
	service.reverse = ""
	service.free()


func _verify_active_replacement_and_retry() -> void:
	var before := _failures.size()
	var service := _fresh("active")
	service.delay_msec = 80
	service.request_snapshot(_snapshot, _fixture.session(_snapshot))
	service.poll()
	for value in [2, 3, 4]:
		var snapshot := _snapshot.duplicate(true)
		snapshot.s2_probe = value
		service.request_snapshot(snapshot, _fixture.session(snapshot))
		_expect(service.get_pending_count() == 1 and service.get_active_count() == 1, "one active plus latest pending")
	_wait(service)
	var loaded := _read(service.get_save_path())
	_expect(loaded.get("found", false) and loaded.get("generation") == 2, "active job plus one coalesced commit")
	if loaded.get("found", false): _expect(loaded.snapshot.s2_probe == 4, "latest pending after active job")
	service.free()
	service = _fresh("retry")
	service.fail_next = true
	service.request_snapshot(_snapshot, _fixture.session(_snapshot))
	service.poll()
	while service.get_active_count() != 0:
		service.poll()
		OS.delay_msec(1)
	var status: Dictionary = service.get_status()
	_expect(status.dirty and status.generation == 0 and status.pending_count == 1, "failure remains dirty retryable at same generation")
	_expect(not status.last_result.status.ok and int(status.last_result.status.error) != OK, "failure has reason and error")
	_expect(service.retry(), "explicit retry accepted")
	_wait(service)
	_expect(service.get_generation() == 1 and not service.is_dirty(), "retry commits exactly once")
	_seal("active_retry", before, "active_max=1 pending_max=1 failure_dirty=true retry_generation=1")
	service.free()


func _verify_live_reference_rejection() -> void:
	var service := _fresh("object_rejection")
	var snapshot := _snapshot.duplicate(true)
	var object := Node.new()
	for value: Variant in [object, Callable(object, "get_name"), RID()]:
		snapshot.s2_probe = {"nested": [value]}
		var receipt: Dictionary = service.request_snapshot(snapshot, _fixture.session(snapshot))
		_expect(not receipt.accepted and receipt.reason == "invalid_handoff", "live reference rejected on main before dispatch")
	_expect(service.get_pending_count() == 0 and service.get_active_count() == 0 and not service.is_dirty(), "invalid handoff never reaches worker")
	_expect(not FileAccess.file_exists(service.get_save_path()), "invalid handoff never writes")
	object.free()
	service.free()


func _verify_empty_noop() -> void:
	var before := _failures.size()
	var service := _fresh("empty", "empty" if _reverse == "empty" else "")
	service.request_snapshot(_snapshot, _fixture.session(_snapshot))
	_wait(service)
	var path := service.get_save_path()
	var digest := _digest(path)
	var modified := FileAccess.get_modified_time(path)
	var status: Dictionary = service.get_status()
	var flow := Flow.new()
	flow.set_record_store_path_for_tests(_path("empty_records"))
	_expect(flow.begin_vertical_slice(null, Callable(), {"map_seed": 771122, "run_id": "s2-empty"}), "real route starts")
	for phase in [Flow.PHASE_ROUTE_AIM, Flow.PHASE_COMBAT]:
		# Ordinary combat has no unresolved scripted combat exception.
		flow.set("_phase", phase)
		var empty: Dictionary = flow.export_persistable_snapshot()
		_expect(empty.is_empty(), "production empty export phase=%d" % phase)
		var result: Dictionary = service.request_snapshot(empty, _fixture.session(_snapshot))
		service.poll()
		_expect(not result.accepted, "empty request rejected")
		_expect(_digest(path) == digest and FileAccess.get_modified_time(path) == modified, "empty export preserves bytes and mtime")
		_expect(service.get_status() == status, "empty export preserves generation counters dirty and status")
	flow.call("_reset_runtime_state")
	_seal("empty_noop", before, "phases=ROUTE_AIM,ordinary_COMBAT bytes_generation_mtime_unchanged=true")
	service.free()


func _verify_scene_and_timeout() -> void:
	var before := _failures.size()
	var service := _fresh("scene")
	service.delay_msec = 150
	var scene := Node.new()
	root.add_child(scene)
	current_scene = scene
	service.request_snapshot(_snapshot, _fixture.session(_snapshot), scene)
	service.poll()
	current_scene = null
	scene.free() # Real tree_exiting owns the scene transition drain.
	_expect(service.get_active_count() == 0 and not service.is_dirty(), "scene exit reaps worker and commits")
	_expect(_read(service.get_save_path()).get("found", false), "scene exit disk complete")
	# Changing scenes does not permanently close the autoload for the next run.
	_expect(service.request_snapshot(_snapshot, _fixture.session(_snapshot)).accepted, "new scene may submit after drain")
	_wait(service)
	service.free()
	service = _fresh("timeout", _reverse if _reverse in ["timeout", "leak"] else "")
	service.delay_msec = 2000
	service.request_snapshot(_snapshot, _fixture.session(_snapshot))
	service.poll()
	var started := Time.get_ticks_msec()
	var status: Dictionary = service.drain_scene_exit(25)
	var elapsed := Time.get_ticks_msec() - started
	_expect(status.drain_timed_out and status.timeout_logged, "timeout recorded with an emitted log")
	_expect(elapsed < 500, "cooperative timeout exits within budget plus scheduler tolerance")
	_expect(service.get_active_count() == 0, "timeout reaps worker with zero remnants")
	_expect(service.is_dirty() and service.get_generation() == 0, "cancelled write stays dirty without generation advancement")
	print("S2_TIMEOUT elapsed_msec=%d budget_msec=25 active=%d logged=%s" % [elapsed, service.get_active_count(), status.timeout_logged])
	_seal("scene_timeout_reap", before, "scene_exit=real_tree_exiting timeout_cancel=cooperative")
	service.reverse = ""
	service.delay_msec = 0
	service.free()


func _event_flow(no_trigger: bool = false, history_pairs: int = 0) -> Object:
	if _event_seed == 0: _event_seed = Arrival.find_initial_question_route_seed("taiji_elder")
	var flow: Object = AsyncFixture.NoTriggerFlow.new() if no_trigger else Flow.new()
	EventFixture.install_pool(flow)
	flow.set("_scripted_event_catalog", EventFixture.catalog())
	flow.set("_scripted_event_node", EventFixture.node())
	flow.set_record_store_path_for_tests(_path("event_records"))
	_expect(flow.begin_vertical_slice(null, Callable(), {"run_id": "s2-event", "map_seed": _event_seed}), "production event begin")
	_expect(Arrival.advance_to_node_modal(flow, "question", null, "scripted_event"), "production event arrival with descriptor fixture")
	_fixture.call("_drain", flow)
	var run_state: Object = flow.get("_run_state")
	for _entry in range(history_pairs):
		run_state.apply_ember_delta(-1, "round_lost")
		run_state.apply_ember_delta(1, "route_pickup")
	return flow


func _verify_trigger(service: Node) -> void:
	var before := _failures.size()
	_expect(not Catalog.new().get_descriptor_ids().has(EventFixture.EVENT_ID), "test-only event stays out of production catalog")
	var scene := Node.new()
	root.add_child(scene)
	current_scene = scene
	var flow := _event_flow(_reverse == "trigger")
	flow.set("_active_owner", scene)
	var result: Dictionary = flow.execute_node_action(EventFixture.ACTION_PREFIX + "remain", "s2:phase")
	_expect(result.get("accepted", false) and not result.get("applied", true) and result.get("reason") == "phase_advanced", "real phase_advanced accepted without applied")
	var expected: Dictionary = flow.export_persistable_snapshot()
	_expect(service.get_pending_count() == 1 and service.get_active_count() == 0, "outermost hook queues exactly once")
	_wait(service)
	var loaded := _read(service.get_save_path())
	_expect(loaded.get("found", false), "real trigger produces disk file")
	if loaded.get("found", false):
		_expect(var_to_bytes(loaded.snapshot) == var_to_bytes(expected), "disk equals complete postprocessing snapshot including presentation")
		_expect(loaded.snapshot.scripted_event_state.visits[0].get("current_phase_id") == "q2_remain", "intermediate answer phase persisted")
	var request_count: int = service.get_status().accepted_requests
	flow.execute_node_action("scripted_event:unknown:invalid", "s2:reject")
	_expect(service.get_status().accepted_requests == request_count, "rejected action adds no request")
	for suffix in ["afraid", "deep", "accept"]:
		_fixture.call("_drain", flow)
		result = flow.execute_node_action(EventFixture.ACTION_PREFIX + suffix, "s2:" + suffix)
		_expect(result.get("accepted", false), "real subsequent choice " + suffix)
	expected = flow.export_persistable_snapshot()
	_wait(service)
	loaded = _read(service.get_save_path())
	if loaded.get("found", false):
		_expect(var_to_bytes(loaded.snapshot) == var_to_bytes(expected), "final history and presentation captured after wrapper completes")
		_expect(not loaded.snapshot.scripted_event_history.is_empty(), "final choice history is durable")
	else:
		_expect(false, "final trigger file exists")
	# Replaying an accepted idempotent owner result changes no event state.
	request_count = service.get_status().accepted_requests
	flow.call("_execute_scripted_event_action", EventFixture.ACTION_PREFIX + "accept", "s2:accept")
	_expect(service.get_status().accepted_requests == request_count, "accepted duplicate does not save")
	flow.set("_active_owner", null)
	flow.call("_reset_runtime_state")
	current_scene = null
	scene.free()
	_expect(service.get_active_count() == 0, "trigger scene release leaves no worker")
	_seal("one_trigger", before, "wrapper=scripted_event phase_advanced=true descriptor_source=test_only")


func _measure_trigger(service: Node) -> void:
	for history_pairs in [0, 120]:
		var elapsed: Array[int] = []
		var synchronous: Array[int] = []
		var worker: Array[int] = []
		var payload_bytes := 0
		for _sample in range(5):
			_expect(service.set_save_path(_path("measure_async")), "measure path isolated")
			var scene := Node.new()
			root.add_child(scene)
			current_scene = scene
			var flow := _event_flow(false, history_pairs)
			flow.set("_active_owner", scene)
			var initial: Dictionary = flow.export_persistable_snapshot()
			service.request_snapshot(initial, root.get_node("GameSelectionState").get_selection(), scene)
			_wait(service)
			var control := Store.new()
			_expect(control.set_save_path(_path("measure_sync")), "sync control path isolated")
			_expect(control.save(root.get_node("GameSelectionState").get_selection(), initial).ok, "sync control primary primed")
			var started := Time.get_ticks_usec()
			var result: Dictionary = flow.execute_node_action(EventFixture.ACTION_PREFIX + "remain", "s2:measure")
			elapsed.append(Time.get_ticks_usec() - started)
			_expect(result.get("reason") == "phase_advanced", "measurement uses actual trigger")
			var snapshot: Dictionary = flow.export_persistable_snapshot()
			payload_bytes = var_to_bytes(snapshot).size()
			_wait(service)
			worker.append(int(service.get_status().last_result.get("worker_usec", 0)))
			started = Time.get_ticks_usec()
			var saved := control.save(root.get_node("GameSelectionState").get_selection(), snapshot)
			synchronous.append(Time.get_ticks_usec() - started)
			_expect(saved.ok, "same snapshot synchronous S1 control commits")
			flow.set("_active_owner", null)
			flow.call("_reset_runtime_state")
			current_scene = null
			scene.free()
		elapsed.sort()
		synchronous.sort()
		worker.sort()
		print("S2_MAIN_THREAD samples=5 existing_primary=true history_pairs=%d payload_bytes=%d trigger_usec=%s s1_sync_usec=%s worker_usec=%s performance_accepted=false" % [history_pairs, payload_bytes, elapsed, synchronous, worker])


func _verify_timeout_quit() -> void:
	var before := _failures.size()
	var service := _fresh("quit_timeout")
	service.delay_msec = 2000
	service.request_snapshot(_snapshot, _fixture.session(_snapshot))
	service.poll()
	service.begin_shutdown(25)
	var probe := AsyncFixture.QuitProbe.new()
	probe.service = service
	root.add_child(probe)
	var started := Time.get_ticks_msec()
	probe.request_quit()
	while not probe.finalized and Time.get_ticks_msec() - started < 2000: await process_frame
	_expect(probe.finalized, "real quit pipeline reaches finalization after save timeout")
	var status: Dictionary = service.get_status()
	_expect(status.drain_timed_out and status.timeout_logged, "quit timeout has diagnostic")
	probe.free()
	service.free()
	_seal("quit_timeout", before, "request_quit_to_finalize=true wait_abandoned=true")


func _start_normal_quit() -> void:
	_quit_service = _fresh("quit")
	_quit_service.delay_msec = 900
	var scene := Node.new()
	root.add_child(scene)
	current_scene = scene
	_quit_service.request_snapshot(_snapshot, _fixture.session(_snapshot), scene)
	_quit_service.poll()
	_expect(_quit_service.get_active_count() == 1, "quit starts while worker active")
	var probe := AsyncFixture.QuitProbe.new()
	probe.service = _quit_service
	probe.reverse = "quit" if _reverse == "quit" else ""
	probe.real_quit = true
	probe.on_finalize = _before_actual_quit
	root.add_child(probe)
	_quit_started = Time.get_ticks_msec()
	probe.request_quit()


func _before_actual_quit() -> int:
	var before := _failures.size()
	_expect(not _quit_service.is_dirty() and _quit_service.get_active_count() == 0, "normal quit waits for durable and reaps worker")
	var loaded := _read(_quit_service.get_save_path())
	_expect(loaded.get("found", false), "disk complete before actual SceneTree.quit")
	if loaded.get("found", false): _expect(var_to_bytes(loaded.snapshot) == var_to_bytes(_snapshot), "quit disk exact complete snapshot")
	_expect(current_scene == null, "existing quit coordinator releases current scene")
	print("S2_QUIT elapsed_msec=%d active=%d disk_complete=%s" % [Time.get_ticks_msec() - _quit_started, _quit_service.get_active_count(), loaded.get("found", false)])
	_seal("normal_quit", before, "actual_SceneTree_quit=true delayed_worker_msec=900")
	return _finish()


func _digest(path: String) -> String:
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "missing"


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)


func _seal(label: String, before: int, detail: String) -> void:
	_completed_seals.append(label)
	print("S2_SEAL %s %s %s" % [label, "PASS" if _failures.size() == before else "FAIL", detail])


func _finish() -> int:
	for label in ["coalescing", "handoff_durable", "active_retry", "empty_noop", "scene_timeout_reap", "one_trigger", "quit_timeout", "normal_quit"]:
		_expect(_completed_seals.has(label), "required seal reached terminal: " + label)
	_expect(_digest(Store.SAVE_PATH) == _live_before, "live user slot unchanged")
	Flags.debug_clear_vertical_slice_override()
	print("S2_CHECKS assertions=%d failures=%s reverse=%s private_root=%s" % [_checks, _failures, _reverse, _private_root])
	if _failures.is_empty(): print("tower_ascent_run_save_async_smoke: ok")
	else:
		for failure in _failures: push_error(failure)
	return 0 if _failures.is_empty() else 1

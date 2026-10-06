extends SceneTree

const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Store := preload("res://scripts/tower_ascent/tower_ascent_run_save_store.gd")
const Entry := preload("res://scripts/tower_ascent/tower_ascent_resume_entry.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Settlement := preload("res://scripts/tower_ascent/tower_ascent_settlement_state.gd")
const Records := preload("res://scripts/tower_ascent/tower_ascent_record_store.gd")
const Unlocks := preload("res://scripts/tower_ascent/tower_ascent_unlock_store.gd")
const Codex := preload("res://scripts/lingpet/guardian_codex_store.gd")
const BuildConfig := preload("res://scripts/tower_ascent/tower_audition_build_config.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const Localization := preload("res://scripts/tower_ascent/tower_ascent_settlement_localization.gd")
const Ports := preload("res://tests/support/tower_ascent_run_save_fanout_fixture.gd")
const SaveFixture := preload("res://tests/support/tower_ascent_run_save_fixture.gd")
const AsyncFixture := preload("res://tests/support/tower_ascent_run_save_async_fixture.gd")
const Discard := preload("res://scripts/tower_ascent/tower_ascent_run_end_discard.gd")

var _failures: Array[String] = []
var _checks := 0
var _mode := ""
var _token := ""
var _private := ""
var _reverse := ""
var _service: Node
var _manifest := ConfigFile.new()
var _exits := 0


class ShortWait:
	extends "res://scripts/tower_ascent/tower_ascent_run_end_discard.gd"
	func _timeout_msec() -> int: return 20


class LateRecords:
	extends "res://scripts/tower_ascent/tower_ascent_record_store.gd"
	# Deliberately reverse the production order: record events are visible in
	# memory at settlement entry but reach disk only after run discard.
	func save() -> bool: return true
	func flush_after_discard() -> bool: return super.save()


class BrokenFlow:
	extends "res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
	var reverse := ""
	func _discard_settlement_save() -> bool:
		if reverse == "no_delete": return true
		if reverse == "defeat_only" and str(get_settlement_state_snapshot().result_kind) != TowerAscentSettlementState.RESULT_DEFEAT:
			return true
		return await super._discard_settlement_save()


class BarrierlessStore:
	extends "res://scripts/tower_ascent/tower_ascent_run_save_store.gd"
	func delete(_run_id: String) -> Dictionary:
		# Deliberate primary-only bug. The same pending/worker path still executes.
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
		return {"ok": true, "reason": "broken_primary_only", "generation": get_generation() + 1}


class BarrierlessWriter:
	extends RefCounted
	var path := ""
	func save_snapshot(session: Dictionary, snapshot: Dictionary, _token: RefCounted) -> Dictionary:
		var store := Store.new()
		store.set_save_path(path)
		return store.save(session, snapshot)
	func delete_run(run_id: String, _token: RefCounted) -> Dictionary:
		var store := BarrierlessStore.new()
		store.set_save_path(path)
		return store.delete(run_id)


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--s6-mode="): _mode = argument.trim_prefix("--s6-mode=")
		if argument.begins_with("--s6-token="): _token = argument.trim_prefix("--s6-token=")
	_private = OS.get_user_data_dir().replace("\\", "/")
	_reverse = OS.get_environment("S6_REVERSE")
	if not _token.begins_with("tower_s6_") or not _private.ends_with("/" + _token):
		push_error("S6 private userdir guard rejected")
		quit(1)
		return
	call_deferred("_run")


func _run() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	# 재클리어 선택(하산/더 오른다)·신선계 길을 시험한다: 신선계 깃발(기본 꺼짐, 2026-10-07)을 켠다.
	Flags.debug_set_immortal_realm_enabled(true)
	Language.set_test_locale_override("ko")
	var original := root.get_node("TowerRunSaveCoordinator")
	root.remove_child(original)
	original.free()
	_service = AsyncFixture.Service.new()
	_service.name = "TowerRunSaveCoordinator"
	root.add_child(_service)
	_expect(_reverse in ["", "no_delete", "defeat_only", "barrier", "permanent", "order", "menu", "new_journey"], "known counterproof (S11 supersedes early-delete RED)")
	if _mode == "write":
		_manifest.set_value("writer", "pid", OS.get_process_id())
		for kind: String in Settlement.VALID_RESULT_KINDS:
			await _write_kind(kind)
		await _write_kind(Settlement.RESULT_STANDARD_CLEAR, "standard_descend")
		if _reverse.is_empty():
			for kind: String in Settlement.VALID_RESULT_KINDS:
				await _verify_entry_in_flight(kind)
			await _verify_failure_and_timeout()
			await _verify_reset_pending()
			await _verify_source_freed_pending()
		_expect(_manifest.save(_path("manifest")) == OK, "manifest committed")
	elif _mode == "read":
		_expect(_manifest.load(_path("manifest")) == OK, "manifest reloaded")
		_expect(int(_manifest.get_value("writer", "pid", 0)) > 0 and int(_manifest.get_value("writer", "pid", 0)) != OS.get_process_id(), "reader is a fresh process")
		for kind: String in Settlement.VALID_RESULT_KINDS:
			await _read_kind(kind)
		await _read_kind("standard_descend")
		if _reverse.is_empty():
			for kind: String in Settlement.VALID_RESULT_KINDS:
				_expect(not bool(_load("entry_pending_" + kind).found), "fresh-process entry worker cannot resurrect: " + kind)
		await _verify_new_journey()
	else:
		_expect(false, "known child mode")
	await _wait_clean()
	print("S6_CHECKS mode=%s assertions=%d failures=%s ember=%s reverse=%s" % [_mode, _checks, JSON.stringify(_failures), OS.get_environment("TOWER_ASCENT_EMBER_RULES"), _reverse])
	print("S6_CHILD_DONE mode=%s failures=%d" % [_mode, _failures.size()])
	Flags.debug_clear_vertical_slice_override()
	Flags.debug_clear_immortal_realm_override()
	Language.set_test_locale_override("")
	quit(0 if _failures.is_empty() else 1)


func _open(kind: String, label: String) -> Dictionary:
	_expect(_service.set_save_path(_path(label)), "private serial writer: " + label)
	var selection := root.get_node("GameSelectionState")
	selection.tower_map_seed = 771122
	selection.tower_map_seed_available = true
	var owner := Ports.owner()
	if kind == Settlement.RESULT_DEFEAT: owner.values["current_stage"] = 4
	root.add_child(owner)
	var registry := Ports.registry(_private)
	var flow: Object = _make_flow()
	flow.set("_route_serve_runtime", Ports.RouteServe.new())
	if flow is BrokenFlow: flow.reverse = _reverse
	if _reverse == "order": flow.set("_record_store", LateRecords.new())
	flow.set_record_store_path_for_tests(_path(label + "_records"))
	if flow.get("record_path") != null: flow.set("record_path", _path(label + "_records"))
	registry.instances["tower_ascent_flow_owner"] = flow
	registry.instances["scoreboard_state"] = Ports.DefeatScoreboard.new()
	# Seed determines only graph layout. End conditions use production resolvers.
	_expect(flow.begin_vertical_slice(owner, Callable(self, "_exit"), {
		"run_id": "s6-" + label, "map_seed": 771122, "registry": registry,
		"run_state": {"chance_gems": 0},
	}), "production begin: " + label)
	# Persist a real pre-ending map boundary, including a rotation. S11 must
	# discard this checkpoint, not merely stop saving the final dashboard.
	flow.debug_launch_at_target(0)
	flow.update_selective(SaveFixture.Arrival.REFERENCE_FLIGHT_SECONDS * SaveFixture.Arrival.REFERENCE_SERVE_SPEED_PER_SECOND / SaveFixture.Tuning.TEMP_ROUTE_AIM_SERVE_SPEED_PER_SECOND)
	flow.update_selective(SaveFixture.Flash.DURATION_SEC)
	var before_snapshot: Dictionary = flow.export_persistable_snapshot()
	_expect(not before_snapshot.is_empty(), "pre-ending boundary exists: " + label)
	var before_store := Store.new()
	before_store.set_save_path(_path(label))
	if not before_snapshot.is_empty():
		for _rotation in range(2):
			_expect(bool(before_store.save(selection.get_selection(), before_snapshot).ok), "pre-ending boundary durable")
	var baseline := Store.new()
	baseline.set_save_path(_path(label + "_before"))
	if not before_snapshot.is_empty(): _expect(bool(baseline.save(selection.get_selection(), before_snapshot).ok), "separate living-run fixture")
	var clear_floor := BuildConfig.get_clear_floor()
	if kind != Settlement.RESULT_DEFEAT:
		SaveFixture.new().call("_place_gate", flow, clear_floor)
		if kind == Settlement.RESULT_TRUE_ENDING or label == "standard_descend":
			_expect(bool(flow.get("_record_store").record_clear(clear_floor, Records.ENDING_STANDARD, false, label + ":prior").accepted), "prior standard clear unlocks choice")
		_expect(bool(flow.begin_floor_nine_resolution(label + ":judgment", Callable(self, "_exit"), owner, registry).accepted), "production ending judgment")
		if kind == Settlement.RESULT_TRUE_ENDING:
			_expect(bool(flow.choose_ending_route("continue").accepted), "production true-route choice")
			_expect(bool(flow.call("_activate_graph_phase", 1)), "production true graph activates")
			SaveFixture.new().call("_place_gate", flow, 11)
			flow.set("_phase", flow.PHASE_COMBAT)
			_expect(bool(flow.begin_floor_eleven_gauntlet(label + ":gauntlet").accepted), "gauntlet starts")
			var count: int = flow.get("_gauntlet_state").ENCOUNTER_COUNT
			for index in range(count):
				_expect(bool(flow.resolve_gauntlet_victory(Callable(), owner, registry, label + ":victory:" + str(index)).accepted), "gauntlet victory")
				if index < count - 1: flow.call("_confirm_gauntlet_transition")
	# Only the final settlement entry publishes through the live current scene.
	current_scene = owner
	flow.set("_active_owner", owner)
	flow.set("_active_registry", registry)
	selection.tower_map_seed = flow.get_map_seed()
	selection.tower_map_seed_available = true
	if label == "timeout": flow.set("_settlement_discard", ShortWait.new())
	if _reverse == "barrier":
		var writer := BarrierlessWriter.new()
		writer.path = _service.get_save_path()
		_service.set("_writer", writer)
	var pre_entry_pending := {}
	if label.begins_with("entry_pending_"):
		_service.request_snapshot(before_snapshot, selection.get_selection(), owner)
		_service.poll()
		_expect(_service.get_active_count() == 1, "previous checkpoint worker active before settlement")
		pre_entry_pending = _service.request_snapshot(before_snapshot, selection.get_selection(), owner)
	var entry_start := Time.get_ticks_usec()
	if kind == Settlement.RESULT_DEFEAT:
		_expect(flow.resolve_defeat(registry, owner, Callable(), Callable(self, "_exit")), "production defeat opens settlement")
	elif kind == Settlement.RESULT_STANDARD_CLEAR:
		if label == "standard_descend":
			_expect(bool(flow.choose_ending_route("descend").accepted), "production descend choice opens settlement")
		else:
			flow.call("_dismiss_fake_ending_teaser")
	else:
		_expect(bool(flow.begin_floor_twelve_true_ending(label + ":true", Callable(self, "_exit"), owner, registry).accepted), "production true ending opens settlement")
	# Facades report admission; entry owns the bounded wait before display.
	while flow.get("_settlement_entry_pending"): await process_frame
	_expect(flow.get_phase_name() == "RUN_SETTLEMENT", "settlement phase: " + label)
	_expect(flow.get_settlement_state_snapshot().result_kind == kind, "expected result kind: " + label)
	return {"owner": owner, "registry": registry, "flow": flow, "label": label, "before_snapshot": before_snapshot, "entry_usec": Time.get_ticks_usec() - entry_start, "pre_entry_pending": pre_entry_pending}


func _make_flow() -> Object:
	return BrokenFlow.new() if _reverse in ["no_delete", "defeat_only"] else Flow.new()


func _write_kind(result_kind: String, label: String = "") -> void:
	var kind := result_kind if label.is_empty() else label
	var start_checks := _checks
	var start_failures := _failures.size()
	var bundle := await _open(result_kind, kind)
	var flow: Object = bundle.flow
	await _wait_clean()
	var opened := _load(kind)
	_expect(not bool(opened.get("found", false)), "S11 unconfirmed settlement is already discarded: " + kind)
	_expect(flow.export_persistable_snapshot().is_empty(), "S11 RUN_SETTLEMENT is not a stable export")
	var snapshot: Dictionary = bundle.before_snapshot
	var session: Dictionary = root.get_node("GameSelectionState").get_selection()
	var preserved := Store.new()
	preserved.set_save_path(_path(kind + "_open"))
	var legacy: Dictionary = flow.export_snapshot()
	legacy.stable_boundary = true
	_expect(bool(preserved.save(session, legacy).ok), "seed legacy settlement for fresh-process rejection")
	var records := Records.new()
	records.set_save_path(_path(kind + "_records"))
	var record_snapshot := records.get_snapshot()
	var income: Dictionary = flow.get_settlement_state_snapshot().persistent_income.record_snapshot
	var durable_fields := record_snapshot.duplicate(true)
	var displayed_fields := income.duplicate(true)
	# These two diagnostic strings describe different store instances, not data.
	for field in ["load", "save"]:
		durable_fields.erase(field)
		displayed_fields.erase(field)
	var records_before_discard := durable_fields == displayed_fields
	_expect(records_before_discard, "records durable before confirmation and equal displayed gains")
	_expect(int(record_snapshot.highest_floor) >= int(flow.get_settlement_state_snapshot().floor), "floor record already committed")
	if result_kind != Settlement.RESULT_DEFEAT: _expect(int(record_snapshot.clear_count) > 0, "clear recorded before discard")
	if result_kind == Settlement.RESULT_TRUE_ENDING: _expect(bool(record_snapshot.true_ending_cleared), "true clear recorded before discard")
	for name in ["unlocks", "codex", "settings"]:
		var config := ConfigFile.new()
		config.set_value("preserved", "value", "s6:" + name)
		_expect(config.save(_permanent_path(kind, name)) == OK, "production permanent path sentinel seeded")
	var hashes := _permanent_hashes(kind)
	_manifest.set_value(kind, "hashes", hashes)
	var exits_before := _exits
	var requests_before: int = _service.get_status().accepted_requests
	_confirm(flow)
	_confirm(flow)
	_expect(int(_service.get_status().accepted_requests) == requests_before, "confirmation reuses durable entry deletion")
	await _wait_clean()
	await process_frame
	_expect(_exits == exits_before + 1, "exit exactly once after durable barrier")
	_expect(not bool(_load(kind).get("found", false)), "confirmed run discarded: " + kind)
	_expect(FileAccess.file_exists(_path(kind) + Store.BACKUP_SUFFIX), "backup existed and is covered by barrier")
	var stale := Store.new()
	stale.set_save_path(_path(kind))
	var late := stale.save(session, snapshot)
	_expect(not bool(late.ok) and str(late.reason) == "run_deleted", "late stale writer cannot revive confirmed run")
	_expect(not bool(_load(kind).get("found", false)), "no resurrection after late write")
	if _reverse == "order": flow.get("_record_store").flush_after_discard()
	if _reverse == "permanent":
		DirAccess.remove_absolute(_permanent_path(kind, "codex"))
	_expect(_permanent_hashes(kind) == hashes, "all permanent data unchanged across discard")
	_service.delay_msec = 0
	_close(bundle)
	print("S6_SEAL kind=%s assertions=%d failures=%d records_before_discard=%s" % [kind, _checks - start_checks, _failures.size() - start_failures, records_before_discard])


func _read_kind(kind: String) -> void:
	_expect(not bool(_load(kind).get("found", false)), "fresh-process confirmed slot absent: " + kind)
	_expect(_permanent_hashes(kind) == _manifest.get_value(kind, "hashes", {}), "fresh-process permanent data unchanged: " + kind)
	var entry := Entry.new()
	entry.inspect_slot(_path(kind + "_open"))
	_expect(not entry.has_save(), "S11 fresh-process legacy settlement unavailable: " + kind)
	_expect(not Flow.new().restore_snapshot(_load(kind + "_open").get("snapshot", {})), "S11 legacy settlement restore rejects: " + kind)
	_expect(_service.set_save_path(_path(kind)), "menu reads confirmed slot")
	var menu := await _menu()
	if _reverse == "menu": menu.touch_start_prompt.set_prompt_text(Language.translate("main_menu.continue"))
	_expect(not menu.run_entry.has_save(), "menu entry has no confirmed run")
	_expect(menu.start_button.text != Language.translate("main_menu.continue"), "Continue absent after discard")
	_expect(menu.touch_start_prompt.prompt_label.text == Language.translate("main_menu.start_prompt"), "drawn label offers the production fresh-start entry")
	_expect(not menu.run_controls.new_button.visible, "no separate abandon-existing-run button")
	await _close_menu(menu)
	print("S6_FRESH_READ kind=%s confirmed_found=%s unconfirmed_found=%s pid=%d" % [kind, _load(kind).get("found", false), entry.has_save(), OS.get_process_id()])


func _verify_entry_in_flight(kind: String) -> void:
	# Keep a pre-entry write active and another snapshot coalesced. The real
	# settlement entry supersedes the latter and queues deletion after the worker.
	_service.delay_msec = 180
	var label := "entry_pending_" + kind
	var bundle := await _open(kind, label)
	_service.poll()
	_expect(_service.get_active_count() == 1, "pre-entry worker finishes before serial entry deletion: " + kind)
	_expect(str(bundle.pre_entry_pending.completion.get_status().state) == "superseded", "entry deletion supersedes coalesced previous checkpoint: " + kind)
	var pending: Dictionary = _service.request_snapshot(bundle.before_snapshot, root.get_node("GameSelectionState").get_selection(), bundle.owner)
	var exits_before := _exits
	_confirm(bundle.flow)
	_expect(_exits == exits_before, "entry worker finishes before run exit: " + kind)
	_expect(not bool(pending.accepted) and pending.reason == "delete_in_progress", "entry deletion refuses late snapshots: " + kind)
	_expect(bundle.flow.get_settlement_state_snapshot().active, "dashboard opens after bounded entry wait: " + kind)
	_expect(bundle.flow.get_settlement_view_model().closing_line == Localization.text(Localization.KEY_DISCARD_PENDING), "dashboard displays pending delete: " + kind)
	await _wait_clean()
	await process_frame
	_expect(_exits == exits_before + 1 and not bool(_load(label).found), "entry worker followed by durable discard: " + kind)
	_service.delay_msec = 0
	_close(bundle)
	print("S6_ENTRY_WORKER kind=%s actual_entry_delete=true discarded=true confirmation_waited=true" % kind)


func _verify_failure_and_timeout() -> void:
	for label in ["failure", "timeout"]:
		if label == "failure": _service.fail_next = true
		else: _service.delay_msec = 180
		var bundle := await _open(Settlement.RESULT_DEFEAT, label)
		var flow: Object = bundle.flow
		var exits_before := _exits
		var deadline := Time.get_ticks_msec() + 10000
		while not flow.get("_settlement_discard").failed and Time.get_ticks_msec() < deadline: await process_frame
		_expect(_exits == exits_before and flow.get_settlement_state_snapshot().active, label + " keeps settlement visible")
		_expect(flow.get("_settlement_discard").failed and not flow.get("_settlement_discard").busy, label + " releases input for retry")
		_expect(flow.get_settlement_view_model().prompt == Localization.text(Localization.KEY_DISCARD_FAILED), label + " shows failure rather than success")
		_expect(flow.get_settlement_view_model().closing_line == Localization.text(Localization.KEY_DISCARD_FAILED), label + " dashboard footer replaces closing copy with retry failure")
		if label == "failure":
			_expect(bool(_load(label).found), "failed barrier has not falsely deleted previous checkpoint")
			_expect(not bool(_service.request_snapshot(flow.export_persistable_snapshot(), root.get_node("GameSelectionState").get_selection(), bundle.owner).accepted), "failed pending deletion blocks late saves")
		else:
			await _wait_clean()
		_service.delay_msec = 0
		_confirm(flow)
		await _wait_clean()
		await process_frame
		_expect(_exits == exits_before + 1 and not bool(_load(label).found), label + " reconfirm completes same receipt once")
		_close(bundle)
	print("S6_FAILURE_POLICY retry=true bounded_wait=true false_success=false")


func _verify_new_journey() -> void:
	var source := _load(Settlement.RESULT_DEFEAT + "_before")
	_expect(bool(source.get("found", false)), "living run fixture exists for new journey seal")
	if not bool(source.get("found", false)): return
	var store := Store.new()
	store.set_save_path(_path("new_journey"))
	_expect(bool(store.save(source.session, source.snapshot).ok), "new journey starts with saved run")
	_expect(_service.set_save_path(_path("new_journey")), "new journey private slot")
	var scene := load("res://scenes/main_menu.tscn") as PackedScene
	var menu := scene.instantiate()
	# Replace only the transition endpoint; preserve S4's real UI/delete path.
	menu.set_script(load("res://tests/support/tower_ascent_run_end_menu_fixture.gd"))
	root.add_child(menu)
	current_scene = menu
	await process_frame
	menu.get_node("RevealLayer").call("_finish_reveal")
	menu.run_controls.new_button.pressed.emit()
	_expect(menu.run_controls.is_confirmation_open(), "S4 new journey confirmation opens")
	if _reverse != "new_journey": menu.run_controls.confirm_button.pressed.emit()
	await _wait_clean()
	await process_frame
	_expect(menu.fresh_entries == 1 and not bool(store.load().found), "S4 new journey still deletes before transition")
	await _close_menu(menu)


func _verify_reset_pending() -> void:
	_service.delay_msec = 800
	var bundle := await _open(Settlement.RESULT_DEFEAT, "reset_pending")
	var flow: Object = bundle.flow
	var exits_before := _exits
	_confirm(flow)
	flow.call("_reset_runtime_state")
	_expect(flow.begin_vertical_slice(bundle.owner, Callable(self, "_exit"), {
		"run_id": "s6-replacement-run", "map_seed": 771122, "registry": bundle.registry,
	}), "new run starts while old discard completion is pending")
	await _wait_clean()
	await process_frame
	_expect(_exits == exits_before and flow.is_active() and flow.get_run_id() == "s6-replacement-run", "old completion cannot finish replacement run")
	_expect(not bool(_load("reset_pending").found), "authorized old deletion still completes")
	_service.delay_msec = 0
	_close(bundle)
	print("S6_RESET_PENDING old_completion_cannot_finish_new_run=true")


func _verify_source_freed_pending() -> void:
	for confirm_pending: bool in [false, true]:
		_service.delay_msec = 800
		var label := "source_freed_pending_%s" % confirm_pending
		var bundle := await _open(Settlement.RESULT_DEFEAT, label)
		var flow: Object = bundle.flow
		var exits_before := _exits
		if confirm_pending: _confirm(flow)
		# Battle teardown drops registry references and frees the scene. It does
		# not promise to reset every RefCounted Flow before an entry receipt returns.
		current_scene = null
		bundle.registry.instances.clear()
		bundle.owner.free()
		await _wait_clean()
		await process_frame
		_expect(_exits == exits_before, "freed source cannot dispatch settlement exit")
		_expect(flow.get("_settlement_discard").reason == "source_scene_left", "entry waiter retires when source is freed")
		_expect(not bool(_load(label).found), "authorized discard survives source retirement")
		_service.delay_msec = 0
		print("S6_SOURCE_FREED_PENDING confirm_pending=%s source_retired=true exit_calls=0 discarded=true" % confirm_pending)


func _menu() -> Node:
	var menu := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	menu.get_node("RevealLayer").call("_finish_reveal")
	await process_frame
	return menu


func _close_menu(menu: Node) -> void:
	menu.call("_stop_main_menu_bgm")
	menu.call("_stop_start_transition_sfx")
	current_scene = null
	menu.queue_free()
	await process_frame


func _permanent_hashes(kind: String) -> Dictionary:
	var result := {}
	for name in ["records", "unlocks", "codex", "settings"]:
		var path := _permanent_path(kind, name)
		result[name] = FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "missing"
	return result


func _permanent_path(kind: String, name: String) -> String:
	if name == "records": return _path(kind + "_records")
	var paths := {"unlocks": Unlocks.SAVE_PATH, "codex": Codex.SAVE_PATH, "settings": Language.SETTINGS_PATH}
	return ProjectSettings.globalize_path(str(paths[name]))


func _confirm(flow: Object) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = KEY_SPACE
	flow.handle_input(event)


func _exit() -> void:
	_exits += 1


func _close(bundle: Dictionary) -> void:
	current_scene = null
	bundle.flow.call("_reset_runtime_state")
	bundle.owner.free()


func _wait_clean() -> void:
	var deadline := Time.get_ticks_msec() + 12000
	while _service.is_dirty() and Time.get_ticks_msec() < deadline: await process_frame
	_expect(not _service.is_dirty(), "serial writer terminal within deadline")


func _load(label: String) -> Dictionary:
	var store := Store.new()
	store.set_save_path(_path(label))
	return store.load()


func _path(label: String) -> String:
	return _private.path_join(label + ".cfg")


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)

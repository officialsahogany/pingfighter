extends "res://tests/support/tower_ascent_run_end_discard_fixture.gd"

# Private child only. Reverse switches never enter production scripts.
const Visual := preload("res://tests/support/tower_ascent_run_end_discard_visual_fixture.gd")
var _s11_reverse := OS.get_environment("S11_REVERSE")


class NoEntryWait:
	extends "res://scripts/tower_ascent/tower_ascent_run_end_discard.gd"
	func wait_for_entry(_source: Node, _started_msec: int) -> void: pass


class ProbeFlow:
	extends "res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
	var reverse := ""
	var record_durable_at_discard := false
	var record_path := ""
	var entry_returned := false
	var entry_started_usec := 0
	var entry_elapsed_usec := 0
	var input_blocked_during_entry := false
	func begin_run_settlement(result_kind: String, floor: int, resolution_id: String, finish_callback: Callable = Callable(), owner: Object = null, registry: Object = null) -> Dictionary:
		entry_returned = false
		entry_started_usec = Time.get_ticks_usec()
		if reverse == "no_budget": _settlement_discard = NoEntryWait.new()
		var result: Dictionary = await super.begin_run_settlement(result_kind, floor, resolution_id, finish_callback, owner, registry)
		entry_elapsed_usec = Time.get_ticks_usec() - entry_started_usec
		entry_returned = true
		return result
	func _begin_settlement_discard() -> void:
		var confirm := InputEventKey.new()
		confirm.pressed = true
		confirm.keycode = KEY_SPACE
		input_blocked_during_entry = _settlement_entry_pending and blocks_battle_physics() and handle_input(confirm) and _settlement_state.is_active()
		var disk := TowerAscentRecordStore.new()
		disk.set_save_path(record_path)
		var saved := disk.get_snapshot()
		record_durable_at_discard = int(saved.highest_floor) >= int(_settlement_state.export_state().floor)
		var kind := str(_settlement_state.export_state().result_kind)
		if kind == TowerAscentSettlementState.RESULT_DEFEAT:
			record_durable_at_discard = record_durable_at_discard and _run_defeat_count > 0
		if kind != TowerAscentSettlementState.RESULT_DEFEAT:
			record_durable_at_discard = record_durable_at_discard and int(saved.clear_count) > 0
		if kind == TowerAscentSettlementState.RESULT_TRUE_ENDING:
			record_durable_at_discard = record_durable_at_discard and bool(saved.true_ending_cleared)
		if reverse == "confirm_only":
			var legacy := export_snapshot()
			legacy.stable_boundary = true
			var tree: SceneTree = _active_owner.get_tree()
			tree.root.get_node("TowerRunSaveCoordinator").request_snapshot(legacy, tree.root.get_node("GameSelectionState").get_selection(), _active_owner)
			return
		if reverse == "skip_only": return
		if reverse == "defeat_only" and kind != TowerAscentSettlementState.RESULT_DEFEAT: return
		if reverse == "blocking": OS.delay_msec(800)
		super._begin_settlement_discard()
	func _discard_settlement_save() -> bool:
		if reverse == "no_wait" and _settlement_discard.busy: return true
		return await super._discard_settlement_save()
	func export_persistable_snapshot() -> Dictionary:
		if reverse == "boundary" and _phase == PHASE_RUN_SETTLEMENT:
			var data := export_snapshot()
			data.stable_boundary = true
			return data
		return super.export_persistable_snapshot()


func _make_flow() -> Object:
	var flow := ProbeFlow.new()
	flow.reverse = _s11_reverse
	if _s11_reverse == "order": flow.set("_record_store", LateRecords.new())
	return flow


class OldEntry:
	extends "res://scripts/tower_ascent/tower_ascent_resume_entry.gd"
	func inspect_slot(path: String) -> Dictionary:
		var store := Store.new()
		store.set_save_path(path)
		_loaded = store.load()
		return _loaded.duplicate(true)


func _menu() -> Node:
	if _s11_reverse != "menu": return await super._menu()
	var menu := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	menu.run_entry = OldEntry.new()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	menu.get_node("RevealLayer").call("_finish_reveal")
	await process_frame
	return menu


func _run() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	# 재클리어 선택(하산/더 오른다)·신선계 길을 시험한다: 신선계 깃발(기본 꺼짐, 2026-10-07)을 켠다.
	Flags.debug_set_immortal_realm_enabled(true)
	Language.set_test_locale_override("ko")
	_service = root.get_node("TowerRunSaveCoordinator")
	_expect(_s11_reverse in ["", "confirm_only", "skip_only", "defeat_only", "blocking", "no_wait", "order", "menu", "boundary", "no_budget"], "known S11 counterproof")
	if _mode == "contracts" or _mode == "kill_fallback_defeat":
		root.remove_child(_service)
		_service.free()
		_service = AsyncFixture.Service.new()
		_service.name = "TowerRunSaveCoordinator"
		root.add_child(_service)
		if _mode == "contracts": await _contracts()
		else: _service.delay_msec = 1200
	if _mode.begins_with("kill_"):
		await _kill_writer(_mode.trim_prefix("kill_"))
		return # Parent kills this process, never graceful quit/drain.
	elif _mode.begins_with("read_"):
		await _read_killed(_mode.trim_prefix("read_"))
	elif _mode != "contracts":
		_expect(false, "known S11 mode")
	print("S11_CHECKS mode=%s assertions=%d failures=%s ember=%s reverse=%s" % [_mode, _checks, JSON.stringify(_failures), OS.get_environment("TOWER_ASCENT_EMBER_RULES"), _s11_reverse])
	if _failures.is_empty(): print("S11_CHILD_DONE mode=%s failures=0" % _mode)
	quit(0 if _failures.is_empty() else 1)


func _contracts() -> void:
	_service.delay_msec = 1200
	var frames_before := Engine.get_process_frames()
	var bundle := await _open(Settlement.RESULT_DEFEAT, "contracts")
	_expect(bundle.flow.entry_returned, "production entry coroutine actually returned")
	_expect(bundle.flow.input_blocked_during_entry, "pending entry owns modal physics and consumes confirm without closing")
	_expect(int(bundle.flow.entry_elapsed_usec) >= 299000 and int(bundle.flow.entry_elapsed_usec) < 350000, "entry stops at 300ms budget plus frame scheduling tolerance")
	_expect(Engine.get_process_frames() - frames_before >= 2, "entry yields frames instead of blocking main thread")
	_expect(bundle.flow.get_settlement_state_snapshot().active and not bundle.flow.get("_settlement_entry_pending"), "dashboard visible after budget expires")
	_expect(bool(_load("contracts").found), "budget fallback openly retains prior boundary until durable")
	_expect(bundle.flow.get_settlement_view_model().prompt == Localization.text(Localization.KEY_DISCARD_PENDING), "budget fallback shows pending discard prompt")
	_expect(bundle.flow.record_durable_at_discard, "record committed before request_delete")
	_expect(bundle.flow.export_persistable_snapshot().is_empty(), "settlement export is empty")
	var exits_before := _exits
	_confirm(bundle.flow)
	_confirm(bundle.flow)
	_expect(_exits == exits_before, "confirmation joins pending receipt before exit")
	await _wait_clean()
	await process_frame
	_expect(_exits == exits_before + 1, "pending confirmation exits exactly once after durable deletion")
	print("S11_ENTRY_BUDGET entry_usec=%d budget_msec=300 delayed_worker_msec=1200 confirmation_waited=true prior_boundary_at_timeout=true" % bundle.flow.entry_elapsed_usec)
	_close(bundle)
	_service.delay_msec = 0
	var fixture := SaveFixture.new()
	var legacy: Dictionary = fixture.build(_private).RUN_SETTLEMENT
	for failure in fixture.failures: _expect(false, failure)
	var store := Store.new()
	store.set_save_path(_path("legacy"))
	_expect(bool(store.save(fixture.session(legacy), legacy).ok), "old settlement file physically present")
	_expect(_service.set_save_path(_path("legacy")), "menu inspects legacy private slot")
	var entry := Entry.new()
	var inspected := entry.inspect_slot(_path("legacy"))
	_expect(not entry.has_save() and inspected.get("reason") == "run_ended", "legacy inspected as ended run")
	_expect(not Flow.new().restore_snapshot(legacy), "legacy restore rejects")
	var menu := await _menu()
	_expect(not menu.run_entry.has_save(), "legacy menu never offers Continue")
	_expect(menu.touch_start_prompt.prompt_label.text == Language.translate("main_menu.start_prompt"), "legacy menu offers fresh start")
	await _wait_clean()
	_expect(not bool(store.load().found), "legacy menu requests durable tombstone")
	await _close_menu(menu)
	print("S11_LEGACY_MENU continue=false deleted=%s" % (not bool(store.load().found)))


func _kill_writer(label: String) -> void:
	var fallback := label == "fallback_defeat"
	var kind := Settlement.RESULT_DEFEAT if fallback else (Settlement.RESULT_STANDARD_CLEAR if label == "standard_descend" else label)
	var bundle := await _open(kind, label)
	_expect(bundle.flow.entry_returned, "kill follows actual production entry coroutine return")
	_expect(not bundle.flow.get("_settlement_entry_pending"), "kill follows displayed settlement entry")
	_expect(int(bundle.flow.entry_elapsed_usec) < 350000, "display delay bounded by 300ms plus frame tolerance")
	_expect(bool(_load(label).found) == fallback, "durable at normal entry; explicit crash window only on timeout")
	_expect(bundle.flow.record_durable_at_discard, "records durable at entry request: " + label)
	_expect(bundle.flow.export_persistable_snapshot().is_empty(), "no settlement autosave: " + label)
	var visual := OS.get_environment("S11_VISUAL") == "1"
	if visual:
		_expect(RenderingServer.get_current_rendering_driver_name() == "vulkan", "real Vulkan writer")
		root.size = Visual.VIEW
		root.content_scale_size = Visual.VIEW
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		var canvas := Visual.SettlementCanvas.new()
		canvas.flow = bundle.flow
		canvas.position = Vector2((Visual.VIEW.x - 760) / 2.0, (Visual.VIEW.y - 750) / 2.0)
		bundle.owner.add_child(canvas)
		canvas.queue_redraw()
		# Let the production entry animation become legible; this is a render
		# readiness wait, never a save receipt or shutdown-drain wait.
		await create_timer(0.65).timeout
		await _capture_s11("settlement_" + label)
		var drawn: Dictionary = bundle.flow.get("_renderer").get_settlement_renderer().get_debug_state().get("draw", {})
		_expect(not drawn.is_empty(), "production settlement renderer actually drew")
	else:
		await process_frame
	# Only production entry awaited its budget. No extra receipt/drain wait or
	# confirmation precedes the next-frame handshake and owned-process kill.
	var marker := ConfigFile.new()
	marker.set_value("kill", "pid", OS.get_process_id())
	marker.set_value("kill", "durable_at_marker", not bool(_load(label).found))
	marker.set_value("kill", "entry_usec", bundle.flow.entry_elapsed_usec)
	marker.set_value("kill", "entry_returned", bundle.flow.entry_returned)
	marker.set_value("kill", "assertions", _checks)
	marker.set_value("kill", "failures", _failures)
	_expect(marker.save(_path("kill_ready")) == OK, "kill handshake published")
	print("S11_KILL_READY kind=%s pid=%d assertions=%d failures=%s durable_at_marker=%s entry_usec=%d entry_returned=%s" % [label, OS.get_process_id(), _checks, JSON.stringify(_failures), not bool(_load(label).found), bundle.flow.entry_elapsed_usec, bundle.flow.entry_returned])


func _read_killed(label: String) -> void:
	var fallback := label == "fallback_defeat"
	var marker := ConfigFile.new()
	_expect(marker.load(_path("kill_ready")) == OK, "kill writer manifest reloads")
	_expect(int(marker.get_value("kill", "pid", 0)) != OS.get_process_id(), "reader is new process")
	_expect(int(marker.get_value("kill", "assertions", 0)) > 10 and marker.get_value("kill", "failures", ["missing"]).is_empty(), "writer assertions are nonempty and passed")
	_expect(bool(marker.get_value("kill", "entry_returned", false)), "fresh reader proves entry-return-before-kill handshake")
	_expect(bool(marker.get_value("kill", "durable_at_marker", false)) != fallback, "marker classifies normal durability versus timeout window")
	_expect(bool(_load(label).found) == fallback, "fresh disk proves no resume, or explicit timeout crash window: " + label)
	_expect(_service.set_save_path(_path(label)), "reader menu uses killed slot")
	var menu := await _menu()
	_expect(menu.run_entry.has_save() == fallback, "Continue absent normally and retained by forced slow-writer kill: " + label)
	var prompt_key := "main_menu.continue" if fallback else "main_menu.start_prompt"
	_expect(menu.touch_start_prompt.prompt_label.text == Language.translate(prompt_key), "restart prompt matches observed durability: " + label)
	if OS.get_environment("S11_VISUAL") == "1":
		_expect(RenderingServer.get_current_rendering_driver_name() == "vulkan", "real Vulkan reader")
		for _frame in range(20): await process_frame
		await _capture_s11("restart_menu_" + label)
	await _close_menu(menu)
	await _wait_clean()
	print("S11_FRESH_READ kind=%s save_found=%s assertions=%d failures=%s entry_usec=%d entry_returned=%s" % [label, _load(label).found, _checks, JSON.stringify(_failures), int(marker.get_value("kill", "entry_usec", -1)), marker.get_value("kill", "entry_returned", false)])


func _capture_s11(label: String) -> void:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var path := _path(label).trim_suffix(".cfg") + ".png"
	_expect(frame.get_size() == Visual.VIEW, "2020x1246 capture: " + label)
	_expect(frame.save_png(path) == OK, "capture saved: " + label)
	print("S11_VULKAN_CAPTURE " + path)

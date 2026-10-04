extends RefCounted

const Gate := preload("res://scripts/tower_ascent/tower_combat_checkpoint_gate.gd")
const Overlay := preload("res://scripts/tower_ascent/tower_combat_save_overlay.gd")
const Store := preload("res://scripts/tower_ascent/tower_ascent_run_save_store.gd")
const Resume := preload("res://scripts/tower_ascent/tower_ascent_resume_entry.gd")
const Scores := preload("res://scripts/core/match_score_event_controller.gd")
const Owners := preload("res://scripts/tower_ascent/tower_combat_owner_checkpoint.gd")
const Bosses := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const Events := preload("res://scripts/tower_ascent/tower_event_encounter_catalog.gd")
const AsyncFixture := preload("res://tests/support/tower_ascent_run_save_async_fixture.gd")
const InputFixture := preload("res://tests/support/tower_combat_save_input_fixture.gd")
const Picker := preload("res://scripts/core/stage_debug_picker.gd")

class WaitLatch:
	extends RefCounted
	var _mutex := Mutex.new()
	var _released := false
	func release() -> void:
		_mutex.lock()
		_released = true
		_mutex.unlock()
	func is_released() -> bool:
		_mutex.lock()
		var result := _released
		_mutex.unlock()
		return result

class HeldJob:
	extends "res://scripts/tower_ascent/tower_ascent_run_save_async_job.gd"
	var latch: RefCounted
	func _before_save() -> int:
		while not latch.is_released():
			if cancellation.is_cancelled(): return ERR_TIMEOUT
			OS.delay_msec(1)
		return OK

class WaitService:
	extends AsyncFixture.Service
	var latch: RefCounted
	func _make_job() -> RefCounted:
		if latch == null: return super._make_job()
		var job := HeldJob.new()
		job.latch = latch
		return job

class EventGuardRemoved:
	extends "res://scripts/tower_ascent/tower_combat_checkpoint_gate.gd"
	func _event_combat_is_excluded(_flow: Object) -> bool: return false

class SkipBeforeDebug:
	extends "res://scripts/tower_ascent/tower_combat_checkpoint_gate.gd"
	func accepted_score(flow: Object, owner: Node, registry: Object) -> bool:
		if _checkpoint_skipped: return true # Deliberately reverse the conflict resolution.
		return super.accepted_score(flow, owner, registry)

var h: Object
var ui: Control
var gate: RefCounted
var reverse := ""
var capture := false
var captures: Array[String] = []
var _pointer := Vector2.ZERO
var _input_seal := InputFixture.new()


func run(harness: Object) -> void:
	h = harness
	h.root.remove_child(h._service)
	h._service.free()
	h._service = WaitService.new()
	h._service.name = "TowerRunSaveCoordinator"
	h._service.set_save_path(OS.get_user_data_dir().path_join("checkpoint.cfg"))
	h.root.add_child(h._service)
	reverse = OS.get_environment("S5_WAIT_REVERSE")
	capture = "--s5-capture" in OS.get_cmdline_user_args()
	Language.set_test_locale_override("ko")
	var store := Store.new()
	store.set_save_path(OS.get_user_data_dir().path_join("roundtrip.cfg"))
	var loaded := store.load()
	h._expect(bool(loaded.found), "wait seal uses writer's real combat disk image")
	if not bool(loaded.found): return
	h._session = loaded.session
	var entry := Resume.new()
	entry.inspect_slot(store.save_path)
	h._expect(entry.install(h.root.get_node("GameSelectionState")), "wait seal installs production resume selection")
	h._prepare_runtime(int(loaded.snapshot.combat_checkpoint.encounter.stage))
	h._expect(h._flow.prepare_resume_snapshot(loaded.snapshot, h._owner, h._registry), "wait seal prepares production combat resume")
	h._expect(h._flow.activate_prepared_resume(Callable(h, "_route"), Callable(), Callable()), "wait seal activates production combat resume")
	gate = h._flow.combat_checkpoint_gate
	h._expect(gate.finish_restore(h._flow, h._owner, h._registry), "wait seal restores owners and score before new point")
	ui = Overlay.prepare(h._owner, gate, h._registry)
	_input_seal.prepare(h, self)
	if capture:
		h.root.size = Vector2i(760, 750)
		h.root.content_scale_size = Vector2i(760, 750)
		h.root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		h._expect(DisplayServer.get_name() != "headless" and RenderingServer.get_rendering_device() != null, "capture is a real Vulkan window")
	_test_history_paths()
	await _normal()
	await _debug_override()
	_debug_after_skip()
	await _timeout_retry()
	await _skip()
	await _missing_and_stage8()
	await _missing_base()
	_test_event_exclusion()
	# Event exclusion uses a separate gate; retain the live flow gate for the
	# new physical/input lifecycle proofs and run destructive reset last.
	gate = h._flow.combat_checkpoint_gate
	await _input_seal.modal_lifecycle()
	h._expect(reverse in ["", "timeout", "retry_twice", "skip_success", "missing_owner", "normal_surface", "event", "history", "waiting_input", "failure_lifecycle", "debug_override", "debug_skip_order"], "known wait reverse")
	print("S5_WAIT_DONE reverse=%s captures=%s performance_accepted=false" % [reverse, JSON.stringify(captures)])
	Language.set_test_locale_override("")


func _new_score() -> void:
	h._deps.score_state.force_score(0, 3)
	gate.set_clock_for_tests(-1)
	Scores.new().handle_score_event("boss", h._deps, {})


func _normal() -> void:
	h._service.delay_msec = 0
	var latch := hold_new_score()
	h._expect(ui.visible and ui.waiting_label.visible and not ui.retry_button.visible, "waiting surface appears before timeout")
	await _input_seal.normal_input()
	latch.release()
	h._service.latch = null
	await _drain()
	gate.poll_wait()
	if reverse == "normal_surface": gate.call("_set_wait_state", "failed")
	h._expect(gate.wait_state != "failed" and not ui.title_label.visible, "normal durable path never shows failure surface")
	h._expect(h._deps.scoreboard_state.update_scoreboard(100.0) == 1, "normal durable score opens serve")


func _debug_override() -> void:
	# F5 디버그 피커가 고른 전투는 런의 현재 노드가 아니다. 피커가 registry 경유로
	# 실 플로우 게이트에 오버라이드를 표시하면 (1) 직전 자연 득점이 내구 해제된 뒤에도
	# 새 득점이 대기를 무장하지 않고 서브가 바로 열리며, (2) 미승인 캡처 도중이면 그
	# 경계가 폐기되어 마감 뒤에도 낡은 실패면이 뜨지 않고, (3) 승인된 쓰기 대기 도중이면
	# 게이트만 풀리고 쓰기는 코디네이터에서 끝까지 내구화된다. 자연 전환의 begin_entry
	# 가 해제하고 그 다음 득점은 다시 체크포인트된다.
	var entry_encounter: Dictionary = gate.encounter.duplicate(true)
	var mark := reverse != "debug_override"
	# (1) released natural score
	if mark: Picker.new()._mark_debug_combat_override(h._registry)
	h._expect(gate.is_debug_combat_override(), "picker marks the live flow gate through the registry")
	var before: int = h._service.get_status().accepted_requests
	_new_score()
	h._expect(not gate.is_dirty() and gate.wait_state == "idle" and gate.failure_reason == "debug_combat_override" and not ui.visible, "debug battle score never arms the save wait")
	h._expect(h._service.get_status().accepted_requests == before, "debug battle sends nothing to the coordinator")
	h._expect(h._deps.scoreboard_state.update_scoreboard(100.0) == 1, "debug battle score opens serve immediately after a released natural score")
	gate.begin_entry(entry_encounter)
	h._expect(not gate.is_debug_combat_override(), "natural transition entry clears the debug override")
	# (2) F5 while a natural capture is still unadmitted (same frame as the score edge)
	before = h._service.get_status().accepted_requests
	_new_score()
	h._expect(gate.is_dirty() and gate.wait_state == "waiting" and bool(gate.get("_capture_required")), "control: natural score is mid-capture before F5")
	var deadline: int = int(gate.get("_deadline_usec"))
	if mark: Picker.new()._mark_debug_combat_override(h._registry)
	h._expect(not gate.is_dirty() and gate.wait_state == "idle" and not bool(gate.get("_capture_required")), "F5 during an unadmitted capture retires the natural boundary")
	gate.set_clock_for_tests(deadline + 1)
	for frame in range(3):
		await h.process_frame
		h._service.poll()
		gate.poll_wait()
	h._expect(gate.wait_state == "idle" and not ui.visible and h._service.get_status().accepted_requests == before, "retired capture never reaches admission nor resurfaces as a stale failure after its deadline")
	gate.set_clock_for_tests(-1)
	h._expect(h._deps.scoreboard_state.update_scoreboard(100.0) == 1, "scoreboard hold from the retired score releases")
	gate.begin_entry(entry_encounter)
	# (3) F5 while an admitted natural write is still pending (worker held)
	var latch := hold_new_score()
	await _await_capture()
	h._expect(gate.get("_receipt") != null and gate.wait_state == "waiting" and h._service.is_dirty(), "control: natural write is admitted and pending before F5")
	deadline = int(gate.get("_deadline_usec"))
	if mark: Picker.new()._mark_debug_combat_override(h._registry)
	h._expect(not gate.is_dirty() and gate.wait_state == "idle" and gate.get("_receipt") == null, "F5 during a pending write releases the gate without waiting")
	h._expect(h._service.is_dirty(), "admitted natural write keeps running in the coordinator")
	gate.set_clock_for_tests(deadline + 1)
	gate.poll_wait()
	h._expect(gate.wait_state == "idle", "released gate has no deadline left to fail")
	gate.set_clock_for_tests(-1)
	latch.release()
	h._service.latch = null
	await _drain()
	h._expect(not h._service.is_dirty(), "admitted natural write still completes durably")
	h._expect(gate.wait_state == "idle" and not ui.visible, "completed natural write does not resurface a wait or failure in the debug battle")
	h._expect(h._deps.scoreboard_state.update_scoreboard(100.0) == 1, "scoreboard hold from the pending-write score releases")
	gate.begin_entry(entry_encounter)
	h._expect(not gate.is_debug_combat_override(), "natural transition entry clears the debug override again")
	# control: the natural battle checkpoints again after the override is cleared
	latch = hold_new_score()
	h._expect(gate.is_dirty() and gate.wait_state == "waiting", "natural battle after the debug override checkpoints again")
	latch.release()
	h._service.latch = null
	await _drain()
	gate.poll_wait()
	h._expect(h._deps.scoreboard_state.update_scoreboard(100.0) == 1, "post-override durable score opens serve")


func _debug_after_skip() -> void:
	var before_checks: int = h._checks
	var entry_encounter: Dictionary = gate.encounter.duplicate(true)
	gate.begin_entry(entry_encounter)
	var key: String = str(Owners.STAGES[h._owner.current_stage].keys().back()).get_slice(".", 0)
	h._registry.overrides[key] = null
	_new_score()
	h._expect(bool(gate.get("_checkpoint_skipped")) and not gate.is_dirty(), "control: unavailable natural battle enters the S10 skip policy")
	h._expect(h._deps.scoreboard_state.update_scoreboard(100.0) == 1, "skipped natural score releases before F5")
	var before: int = h._service.get_status().accepted_requests
	if reverse != "debug_override": Picker.new()._mark_debug_combat_override(h._registry)
	h._expect(gate.is_debug_combat_override() and not bool(gate.get("_checkpoint_skipped")), "F5 retires the natural skip latch and owns the next battle")
	h._registry.overrides.erase(key)
	h._expect(not gate.accepted_score(h._flow, h._owner, h._registry) and gate.failure_reason == "debug_combat_override", "F5 refuses checkpoint admission even after capability becomes available")
	h._expect(gate.filter_result(1) == 1 and h._service.get_status().accepted_requests == before and gate.wait_state == "idle", "F5 after skip passes the score without a save or failure surface")
	# Defensive overlap: debug exclusion must win even if a stale skip flag survives.
	var overlap_gate: RefCounted = SkipBeforeDebug.new() if reverse == "debug_skip_order" else gate
	overlap_gate.set("_debug_combat_override", true)
	overlap_gate.set("_checkpoint_skipped", true)
	h._expect(not overlap_gate.accepted_score(h._flow, h._owner, h._registry), "F5 exclusion precedes the S10 pass-through admission when flags overlap")
	gate.begin_entry(entry_encounter)
	h._expect(not gate.is_debug_combat_override() and not bool(gate.get("_checkpoint_skipped")), "natural entry resets both independent battle policies")
	print("S10_F5_SKIP_CHECKS assertions=%d failures=%s" % [h._checks - before_checks, JSON.stringify(h._failures)])


func hold_new_score() -> RefCounted:
	var latch := WaitLatch.new()
	h._service.latch = latch
	_new_score()
	h._service.poll()
	return latch


func _timeout_retry() -> void:
	# Keep the real worker outstanding until the GUI action, independent of how
	# long seven locale captures take. The first timeout still uses wall time.
	var latch := WaitLatch.new()
	h._service.latch = latch
	var started := Time.get_ticks_usec()
	_new_score()
	h._service.poll()
	await h.create_timer(0.1).timeout
	await _capture("ko_waiting")
	if reverse == "timeout": gate.set("_deadline_usec", Time.get_ticks_usec() + 60000000)
	var until := Time.get_ticks_usec() + Gate.WAIT_BUDGET_USEC + 500000
	while gate.wait_state != "failed" and Time.get_ticks_usec() < until:
		gate.poll_wait()
		await h.create_timer(0.02).timeout
	h._expect(gate.wait_state == "failed" and ui.title_label.visible and ui.retry_button.visible, "real delayed worker reaches finite failure surface")
	print("S5_WAIT_TIMEOUT elapsed_usec=%d worker_held=true" % (Time.get_ticks_usec() - started))
	h._expect(h._deps.scoreboard_state.update_scoreboard(100.0) == 0, "timeout never silently starts serve")
	# A broken cap must finish with an assertion, never hang the test runner.
	if gate.wait_state != "failed": gate.call("_set_wait_state", "failed")
	ui.retry_button.release_focus()
	await _motion(Vector2(10, 10))
	h._expect(not ui.retry_button.is_hovered(), "production GUI hover exits retry button")
	for locale: String in Language.SUPPORTED_LANGUAGES:
		Language.set_test_locale_override(locale)
		ui.refresh_language()
		await h.process_frame
		await h.process_frame
		# Headless has no platform CJK faces. The Vulkan leg checks all seven
		# locales, including nonempty outlines (has_char alone misses blank CJK).
		if capture or locale not in ["zh", "ja"]:
			var missing: Array[String] = []
			for label: Label in [ui.waiting_label, ui.title_label, ui.body_label, ui.retry_button.label, ui.continue_button.label]:
				missing.append_array(_missing_glyphs(label.get_theme_font("font"), label.text))
			h._expect(missing.is_empty(), "localized copy has visible glyph outlines " + locale + " missing=" + str(missing))
		h._expect(ui.body_label.get_minimum_size().y <= 120, "failure body fits measured D2 window " + locale)
		for button: Button in [ui.retry_button, ui.continue_button]:
			h._expect(button.label.get_minimum_size().y <= 50, "localized action fits unified safe height " + locale)
			h._expect(button.last_receipt.get("route") == "unified_nine_patch", "approved unified button chrome is used " + locale)
		if locale != "ko": h._expect(ui.body_label.text != Overlay.COPY[4], "failure consequence is translated " + locale)
		await _capture(locale + "_failure")
	Language.set_test_locale_override("ko")
	ui.refresh_language()
	if capture:
		h._expect(not _missing_glyphs(ui.get("_font"), "保存").is_empty(), "glyph seal detects shipped Korean face's blank CJK outlines")
	await _capture("ko_failure_idle")
	await _motion(ui.retry_button.get_global_rect().get_center())
	h._expect(ui.retry_button.is_hovered(), "production GUI hover enters retry button")
	await _capture("ko_retry_hover")
	await _mouse(true)
	h._expect(ui.retry_button.is_pressed(), "production GUI press enters retry button")
	await _capture("ko_retry_pressed")
	await _mouse(false)
	h._expect(gate.wait_state == "waiting", "retry button rearms finite wait")
	latch.release()
	h._service.latch = null
	await _drain()
	# Hold the scoreboard after the write lands, as an open overlay does. The
	# release record must keep the durable time apart from the later release.
	await h.create_timer(0.6).timeout
	if reverse == "durable_seen": gate.set("_durable_seen_usec", 0)
	var first: int = h._deps.scoreboard_state.update_scoreboard(100.0)
	if reverse == "retry_twice": gate.set("_released", false)
	var second: int = gate.filter_result(1)
	h._expect(first == 1 and second == 0, "retry durable release occurs exactly once")
	var metrics: Dictionary = gate.last_release_metrics
	var durable_seen := int(metrics.get("durable_seen_usec", 0))
	h._expect(durable_seen >= Gate.WAIT_BUDGET_USEC and int(metrics.get("score_to_release_usec", 0)) - durable_seen >= 250000
		and int(metrics.get("frames", 0)) > 0,
		"release record keeps the held write's durable time apart from the later release")


func _skip() -> void:
	h._service.delay_msec = 500
	h._service.fail_next = true
	_new_score()
	await _await_capture()
	var receipt: RefCounted = gate.get("_receipt")
	gate.set_clock_for_tests(int(gate.get("_deadline_usec")) + 1)
	gate.poll_wait()
	h._expect(gate.wait_state == "failed", "skip starts at explicit failure surface")
	ui.retry_button.release_focus()
	await _motion(ui.continue_button.get_global_rect().get_center())
	h._expect(ui.continue_button.is_hovered(), "production GUI hover enters continue button")
	await _capture("ko_continue_hover")
	await _mouse(true)
	h._expect(ui.continue_button.is_pressed(), "production GUI press enters continue button")
	await _capture("ko_continue_pressed")
	await _mouse(false)
	if reverse == "skip_success": receipt.update("durable", "injected_false_success")
	h._expect(h._deps.scoreboard_state.update_scoreboard(100.0) == 1, "explicit continue opens round")
	h._expect(h._service.is_dirty() and gate.is_dirty() and not receipt.is_durable(), "continue retains dirty work and never falsifies durable receipt")
	h._expect(gate.filter_result(1) == 0, "continue choice cannot open round twice")
	await h.create_timer(0.7).timeout
	h._service.delay_msec = 0
	h._service.retry()
	await _drain()


func _missing_and_stage8() -> void:
	# S10 supersedes the old ten-second missing-owner modal. Remove a current
	# manifest owner explicitly; no production stage is assumed to lack one.
	var stage: int = h._owner.current_stage
	var key: String = str(Owners.STAGES[stage].keys().back()).get_slice(".", 0)
	h._registry.overrides[key] = null
	gate.begin_entry({"stage": stage})
	h._expect(gate.accepted_score(h._flow, h._owner, h._registry), "incomplete owner accepts a pass-through score gate")
	await _await_capture()
	if reverse == "missing_owner": gate.set("_checkpoint_skipped", false); gate.set("_capture_required", true)
	gate.poll_wait()
	h._expect(not gate.is_dirty() and gate.get("_receipt") == null, "unavailable checkpoint is retired without a durable receipt")
	h._expect(gate.filter_result(1) == 1 and gate.wait_state == "idle" and not ui.retry_button.visible, "missing owner immediately opens serve without a failure surface")
	h._registry.overrides.erase(key)
	gate.begin_entry({"stage": stage})
	gate.set_clock_for_tests(-1)


func _missing_base() -> void:
	var base: Dictionary = h._service.get("_durable_snapshot")
	h._service.set("_durable_snapshot", {})
	_new_score()
	await _await_capture()
	gate.set_clock_for_tests(int(gate.get("_deadline_usec")) + 1)
	gate.poll_wait()
	h._expect(gate.wait_state == "idle" and gate.failure_reason == "combat_durable_base_missing" and not gate.is_dirty(), "missing durable base skips the battle without a modal")
	h._expect(h._deps.scoreboard_state.update_scoreboard(100.0) == 1, "missing base immediately passes the score result")
	h._service.set("_durable_snapshot", base)
	gate.begin_entry({"stage": h._owner.current_stage})
	_new_score()
	await _drain()
	h._expect(h._deps.scoreboard_state.update_scoreboard(100.0) == 1, "a new battle with a durable base can checkpoint again")


func _test_event_exclusion() -> void:
	if reverse == "event": gate = EventGuardRemoved.new()
	else: gate = Gate.new()
	var node: Object = h._flow.get("_scripted_event_node")
	var id: String = h._flow.get("_current_node_id")
	var prior: Dictionary = node.get_combat_state(id)
	var prior_durable: Dictionary = h._service.get("_durable_snapshot")
	node.call("_store_combat", id, {"status": "in_combat", "encounter_id": Events.ENCOUNTERS.keys()[0], "node_resolution_id": "s5_event_rejection"})
	h._expect(node.has_unresolved_combat(id), "event rejection fixture has real unresolved COMBAT owner")
	var before: int = h._service.get_status().accepted_requests
	# Keep the deliberate bypass leg data-only after it proves acceptance; an
	# invalid event envelope must not create unrelated worker-error evidence.
	if reverse == "event": h._service.set("_durable_snapshot", {})
	var accepted: bool = gate.accepted_score(h._flow, h._owner, h._registry)
	h._expect(not accepted and gate.failure_reason == "event_combat_checkpoint_out_of_scope" and h._service.get_status().accepted_requests == before, "unresolved event COMBAT explicitly refuses S5 checkpoint")
	print("S5_EVENT_CHECKPOINT accepted=%s reason=%s" % [str(accepted), gate.failure_reason])
	node.call("_store_combat", id, prior)
	h._service.set("_durable_snapshot", prior_durable)


func _test_history_paths() -> void:
	var snapshot := {"ember_history": [{"msec": 71}], "run_state": {"ember_history": [{"msec": 72}]}, "future_gameplay": {"msec": 73}}
	Gate._clear_history_clocks(snapshot)
	if reverse == "history": snapshot.future_gameplay.msec = 0
	h._expect(snapshot.ember_history[0].msec == 0 and snapshot.run_state.ember_history[0].msec == 0 and snapshot.future_gameplay.msec == 73, "clock normalization changes only explicit Ember history paths")


func _await_capture() -> void:
	for frame in range(120):
		await h.process_frame
		h._service.poll()
		if not h._service.get_status().capture_pending or gate.failure_reason == "combat_durable_base_missing": return
	h._expect(false, "budgeted capture reaches admission or explicit failure within scoreboard hold")


func _drain() -> void:
	var until := Time.get_ticks_msec() + 20000
	while h._service.is_dirty() and Time.get_ticks_msec() < until: await h.create_timer(0.02).timeout
	h._expect(not h._service.is_dirty(), "wait test actual async worker completes")


func _motion(point: Vector2) -> void:
	_pointer = point
	var event := InputEventMouseMotion.new()
	event.position = point
	h.root.push_input(event, true)
	await h.process_frame


func _mouse(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = _pointer
	h.root.push_input(event, true)
	await h.process_frame


func _capture(label: String) -> void:
	if not capture: return
	await RenderingServer.frame_post_draw
	var path := OS.get_environment("S5_CAPTURE_DIR")
	if path.is_empty(): path = OS.get_user_data_dir().path_join("s5_rev2_captures")
	DirAccess.make_dir_recursive_absolute(path)
	var image: Image = h.root.get_texture().get_image()
	var file := path.path_join(label + ".png")
	h._expect(image != null and image.save_png(file) == OK, "Vulkan capture saved " + label)
	captures.append(file)


func _missing_glyphs(font: Font, caption: String) -> Array[String]:
	var line := TextLine.new()
	line.add_string(caption, font, 21)
	var server := TextServerManager.get_primary_interface()
	var missing: Array[String] = []
	for glyph: Dictionary in server.shaped_text_get_glyphs(line.get_rid()):
		var fragment := caption.substr(int(glyph.start), int(glyph.end) - int(glyph.start))
		if fragment.strip_edges().is_empty(): continue
		var rid: RID = glyph.font_rid
		if not rid.is_valid() or int(glyph.index) == 0:
			missing.append(fragment)
			continue
		var contours := server.font_get_glyph_contours(rid, 21, int(glyph.index))
		if contours.get("points", PackedVector3Array()).is_empty(): missing.append(fragment)
	return missing

extends SceneTree

const BattlePerfLiveGate := preload("res://scripts/core/battle_perf_live_gate.gd")
const BattlePerfLogger := preload("res://scripts/core/battle_perf_logger.gd")
const CharacterSelectScreen := preload("res://scripts/ui/character_select_screen.gd")
const BattleSceneIntroFrameController := preload("res://scripts/core/battle_scene_intro_frame_controller.gd")
const BattleFrameFlowController := preload("res://scripts/core/battle_frame_flow_controller.gd")
const MatchScoreEventController := preload("res://scripts/core/match_score_event_controller.gd")
const BattleEntryBackgroundPrewarm := preload("res://scripts/ui/battle_entry_background_prewarm.gd")

var _failed := false
var _intro_modules: Dictionary = {}


class FakeBoundaryLogger:
	extends RefCounted
	var boundaries := PackedStringArray()

	func mark_boundary(boundary_name: String) -> void:
		boundaries.append(boundary_name)

	func mark_live_gate_boundary(boundary_name: String) -> void:
		mark_boundary(boundary_name)


class FakeReadiness:
	extends RefCounted

	func is_boot_warmup_finished(_module_getter: Callable) -> bool:
		return true


class FakeOwner:
	extends RefCounted

	func queue_redraw() -> void:
		pass


class FakeScoreState:
	extends RefCounted
	var player_score := 0
	var boss_score := 0

	func score_for(scoring_side: String) -> Dictionary:
		if scoring_side == "player":
			player_score += 1
		else:
			boss_score += 1
		return {
			"player_score": player_score,
			"boss_score": boss_score,
			"match_finished": false,
			"next_player_serves": false,
			"win_goal": 5,
			"deuce_mode": false,
			"deuce_goal": 7,
		}

	func get_snapshot() -> Dictionary:
		return {
			"player_score": player_score,
			"boss_score": boss_score,
			"win_goal": 5,
			"deuce_mode": false,
			"deuce_goal": 7,
		}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if OS.get_environment("STUTTER_L_REV2_WINDOWED_ONLY").strip_edges() == "1":
		await _test_collected_process_frames_reach_pass()
		_test_environment_reason_table_and_real_headless_capture()
		_finish()
		return
	_test_production_boundary_owners_emit_once_in_order()
	if OS.get_environment("STUTTER_L_DROP_BOUNDARY").strip_edges() != "":
		_finish()
		return
	_test_slow_environment_probe_stays_outside_idle_window()
	_test_suppressed_gamepad_events_do_not_starve_idle()
	_test_character_select_reentry_frames_are_informational()
	_test_confirm_frame_enters_loading_population()
	if OS.get_environment("STUTTER_L_REV2_FAST").strip_edges() == "1":
		_test_environment_reason_table_and_real_headless_capture()
		_test_wrapper_fixture_exit_and_install_contract()
		_finish()
		return
	# Keep the real-frame acceptance window ahead of the PowerShell/CIM seals below.
	# Those helpers are intentionally bounded, but their process teardown can still
	# contaminate the strict zero-over-50ms idle verdict on a loaded CI host.
	await _test_collected_process_frames_reach_pass()
	_test_pass_branch_and_idle_transition_exclusion()
	_test_transition_frame_carry_and_idle_population_bounds()
	_test_borderline_branch()
	_test_fail_branch()
	_test_invalid_branch_when_boundary_is_removed()
	_test_logger_reuses_sample_funnel()
	_test_baseline_loader_with_real_json_files()
	_test_environment_reason_table_and_real_headless_capture()
	_test_wrapper_fixture_exit_and_install_contract()
	await _test_async_measurement_window_environment_snapshots()
	_emit_headless_missing_boundary_json()
	_finish()


func _finish() -> void:
	if _failed:
		print("stutter_l_live_gate_smoke: FAILED")
		quit(1)
		return
	print("stutter_l_live_gate_smoke: ok")
	quit(0)


func _test_production_boundary_owners_emit_once_in_order() -> void:
	var recorder: Node = BattlePerfLiveGate.new()
	recorder.debug_begin(_valid_environment(), _valid_baseline())
	var prewarm := BattleEntryBackgroundPrewarm.new()
	prewarm.update("smasher", 1)
	_expect(prewarm.get_job_count() > 0, "cold production idle must build the real entry-prewarm job list")
	_expect(prewarm.is_idle_prewarm_settled(), "cold production update must reach the deferred-idle settled state")
	var screen: Control = CharacterSelectScreen.new()
	screen.debug_set_battle_perf_live_gate(recorder)
	screen.entry_background_prewarm = prewarm
	screen._mark_live_gate_idle_boundary_if_ready()
	screen._mark_live_gate_idle_boundary_if_ready()
	screen.characters = [{"id": "ufo_player", "runtime_id": "smasher", "unlocked": true}]
	screen.selected_index = 0
	screen.auto_start_battle = false
	screen._confirm_selection()
	screen.free()
	var reentry: Control = CharacterSelectScreen.new()
	reentry.debug_set_battle_perf_live_gate(recorder)
	reentry.entry_background_prewarm = prewarm
	reentry.characters = [{"id": "ufo_player", "runtime_id": "smasher", "unlocked": true}]
	reentry.selected_index = 0
	reentry.auto_start_battle = false
	reentry._mark_live_gate_idle_boundary_if_ready()
	reentry._confirm_selection()
	reentry.free()
	var perf_logger: Object = BattlePerfLogger.new()
	perf_logger.live_gate = recorder
	perf_logger.live_gate_active = true

	var readiness := FakeReadiness.new()
	_intro_modules = {
		"battle_perf_logger": perf_logger,
		"battle_scene_readiness_controller": readiness,
	}
	var intro: Object = BattleSceneIntroFrameController.new()
	intro.process_idle(
		0.016,
		FakeOwner.new(),
		null,
		Callable(self, "_get_intro_module"),
		{
			"is_battle_initialized": func() -> bool: return true,
			"is_stage_landing_intro_started": func() -> bool: return false,
		}
	)
	intro.process_idle(
		0.016,
		FakeOwner.new(),
		null,
		Callable(self, "_get_intro_module"),
		{
			"is_battle_initialized": func() -> bool: return true,
			"is_stage_landing_intro_started": func() -> bool: return false,
		}
	)

	var frame_flow: Object = BattleFrameFlowController.new()
	frame_flow.update(0.016, {"perf_logger": perf_logger}, {})
	frame_flow.update(0.016, {"perf_logger": perf_logger}, {})

	var score_controller: Object = MatchScoreEventController.new()
	var score_deps := {
		"perf_logger": perf_logger,
		"score_state": FakeScoreState.new(),
		"current_stage": 1,
	}
	score_controller.handle_score_event("boss", score_deps, {})
	_expect(not recorder.has_boundary("first_score"), "boss score must not emit the player first-score boundary")
	score_controller.handle_score_event("player", score_deps, {})
	score_controller.handle_score_event("player", score_deps, {})

	var expected := PackedStringArray([
		"charselect_idle_begin",
		"selection_confirm",
		"boot_warmup_finished",
		"battle_playable",
		"first_score",
	])
	var snapshot: Dictionary = recorder.debug_build_snapshot("production_boundaries")
	var boundaries: Dictionary = snapshot.get("boundaries", {})
	_expect(PackedStringArray(boundaries.get("order", [])) == expected, "production owners must emit all five boundaries once and in order: %s" % [boundaries.get("order", [])])
	for boundary_name: String in expected:
		_expect_eq(int((boundaries.get(boundary_name, {}) as Dictionary).get("count", 0)), 1, "%s must be retained once across character-select reentry" % boundary_name)
	prewarm.clear_runtime_state()
	recorder.free()


func _test_slow_environment_probe_stays_outside_idle_window() -> void:
	var gate: Node = BattlePerfLiveGate.new()
	gate.call("_begin_collection")
	gate.set("_debug_mode", false)
	var pending_environment := _environment_table_base()
	pending_environment["process_probe_exit"] = -1
	gate.set("_environment_first_boundary", pending_environment)
	_expect(not gate.prepare_idle_measurement(), "pending environment probe must delay idle measurement")
	for _frame: int in range(12):
		gate.observe_process_frame_usec(100_000)
	var completed_environment := _environment_table_base()
	completed_environment["invalid_reasons"] = gate.debug_environment_invalid_reasons(completed_environment)
	gate.set("_environment_first_boundary", completed_environment)
	_expect(gate.prepare_idle_measurement(), "completed environment probe must release idle measurement")
	gate.set("_debug_mode", true)
	gate.set("_environment", _valid_environment())
	gate.set("_headless_baseline", _valid_baseline())
	gate.mark_boundary("charselect_idle_begin")
	gate.observe_process_frame_usec(900_000)
	for _frame: int in range(4286):
		gate.observe_process_frame_usec(14_000)
	gate.mark_boundary("selection_confirm")
	gate.observe_process_frame_usec(14_000)
	for _frame: int in range(200):
		gate.observe_process_frame_usec(10_000)
	gate.mark_boundary("boot_warmup_finished")
	for _frame: int in range(10):
		gate.observe_process_frame_usec(10_000)
	gate.mark_boundary("battle_playable")
	for _frame: int in range(310):
		gate.observe_process_frame_usec(10_000)
	gate.mark_boundary("first_score")
	var result: Dictionary = gate.debug_build_snapshot("slow_probe_outside_idle")
	var idle: Dictionary = (result.get("populations", {}) as Dictionary).get("charselect_idle", {})
	_expect_eq(result.get("verdict", ""), "pass", "slow pre-idle environment probe must leave the nominal verdict unchanged")
	_expect_eq(int(idle.get("over_50ms", -1)), 0, "slow environment probe frames must not enter idle scoring")
	gate.free()


func _test_suppressed_gamepad_events_do_not_starve_idle() -> void:
	var gate: Node = BattlePerfLiveGate.new()
	gate.debug_begin(_valid_environment(), _valid_baseline())
	var screen: Control = CharacterSelectScreen.new()
	screen.debug_set_battle_perf_live_gate(gate)
	gate.mark_boundary("charselect_idle_begin")
	gate.observe_process_frame_usec(900_000)
	var drift := InputEventJoypadMotion.new()
	drift.axis = JOY_AXIS_RIGHT_X
	drift.axis_value = 0.25
	for _frame: int in range(4287):
		screen._handle_gamepad_unhandled_input(drift)
		gate.observe_process_frame_usec(14_000)
	gate.call("_close_open_frame")
	var populations: Dictionary = gate.call("_build_population_snapshots")
	var idle: Dictionary = populations.get("charselect_idle", {})
	var interaction: Dictionary = populations.get("charselect_idle_interaction", {})
	_expect(float(idle.get("total_ms", 0.0)) >= 60_000.0, "suppressed right-stick drift must still allow a complete idle grant")
	_expect_eq(int(interaction.get("n", -1)), 0, "suppressed right-stick drift must not create interaction frames")
	screen.free()
	gate.free()


func _test_character_select_reentry_frames_are_informational() -> void:
	var gate: Node = BattlePerfLiveGate.new()
	gate.debug_begin(_valid_environment(), _valid_baseline())
	gate.mark_boundary("charselect_idle_begin")
	gate.observe_process_frame_usec(900_000)
	gate.observe_process_frame_usec(14_000)
	var prewarm := BattleEntryBackgroundPrewarm.new()
	prewarm.update("smasher", 1)
	var reentry: Control = CharacterSelectScreen.new()
	reentry.debug_set_battle_perf_live_gate(gate)
	reentry.entry_background_prewarm = prewarm
	gate.observe_process_frame_usec(800_000)
	gate.observe_process_frame_usec(14_000)
	reentry._mark_live_gate_idle_boundary_if_ready()
	gate.observe_process_frame_usec(700_000)
	gate.observe_process_frame_usec(14_000)
	gate.call("_close_open_frame")
	var populations: Dictionary = gate.call("_build_population_snapshots")
	var idle: Dictionary = populations.get("charselect_idle", {})
	var interaction: Dictionary = populations.get("charselect_idle_interaction", {})
	var idle_collection: Dictionary = gate.call("_build_idle_collection_snapshot", populations)
	_expect_eq(float(idle.get("max_ms", 0.0)), 14.0, "reentry rebuild stalls must not enter the scored idle population")
	var interaction_max: Variant = interaction.get("max_ms", 0.0)
	_expect_eq(float(interaction_max if interaction_max != null else 0.0), 800.0, "reentry rebuild frames must stay visible in the informational population")
	_expect_eq(int(idle_collection.get("reentry_events", 0)), 1, "character-select reentry must be recorded once")
	_expect_eq(float(gate.get("_idle_transition_excluded_usec")) / 1000.0, 700.0, "first stable post-reentry frame must re-arm transition exclusion")
	prewarm.clear_runtime_state()
	reentry.free()
	gate.free()


func _test_confirm_frame_enters_loading_population() -> void:
	var result: Dictionary = _build_session("confirm_stall")
	var selection: Dictionary = (result.get("populations", {}) as Dictionary).get("selection_to_warmup", {})
	var reasons: Array = (result.get("decision", {}) as Dictionary).get("fail_reasons", [])
	_expect_eq(float(selection.get("max_ms", 0.0)), 1100.0, "confirm-triggered stall must enter selection-to-warmup")
	_expect_eq(result.get("verdict", ""), "fail", "large confirm-triggered loading stall must fail")
	_expect(reasons.has("selection_to_warmup_over_1s"), "confirm-triggered stall must name the loading criterion")


func _test_pass_branch_and_idle_transition_exclusion() -> void:
	var result: Dictionary = _build_session("pass")
	_expect_eq(result.get("verdict", ""), "pass", "nominal session verdict")
	var idle: Dictionary = (result.get("populations", {}) as Dictionary).get("charselect_idle", {})
	_expect_eq(float(idle.get("max_ms", 0.0)), 14.0, "idle transition frame must be excluded from max")
	_expect(float(idle.get("total_ms", 0.0)) >= 60_000.0, "idle population must cover 60 seconds")
	var excluded: Dictionary = result.get("idle_transition_excluded", {})
	_expect_eq(float(excluded.get("delta_ms", 0.0)), 900.0, "excluded transition frame must be recorded separately")


func _test_transition_frame_carry_and_idle_population_bounds() -> void:
	var gate: Node = BattlePerfLiveGate.new()
	gate.debug_begin(_valid_environment(), _valid_baseline())
	gate.mark_boundary("charselect_idle_begin")
	gate.observe_process_frame_usec(900_000)
	for _frame: int in range(4286):
		gate.observe_process_frame_usec(14_000)
	gate.note_idle_interaction("preview_one_shot")
	gate.observe_process_frame_usec(120_000)
	gate.observe_process_frame_usec(14_000)
	gate.mark_boundary("selection_confirm")
	gate.observe_process_frame_usec(14_000)
	gate.observe_process_frame_usec(700_000)
	gate.mark_boundary("boot_warmup_finished")
	gate.observe_process_frame_usec(650_000)
	gate.observe_process_frame_usec(14_000)
	gate.mark_boundary("battle_playable")
	gate.observe_process_frame_usec(450_000)
	for _frame: int in range(216):
		gate.observe_process_frame_usec(14_000)
	gate.mark_boundary("first_score")
	var result: Dictionary = gate.debug_build_snapshot("frame_attribution")
	var populations: Dictionary = result.get("populations", {})
	var idle: Dictionary = populations.get("charselect_idle", {})
	var idle_interaction: Dictionary = populations.get("charselect_idle_interaction", {})
	var idle_overflow: Dictionary = populations.get("charselect_idle_overflow", {})
	var selection: Dictionary = populations.get("selection_to_warmup", {})
	var warmup_to_playable: Dictionary = populations.get("warmup_to_playable", {})
	var first3: Dictionary = populations.get("battle_first_3s", {})
	_expect(float(idle.get("total_ms", 0.0)) < 60_020.0, "idle judged population must stop after its 60-second grant")
	_expect_eq(int(idle_interaction.get("n", 0)), 1, "general idle interaction frames must remain informational")
	_expect(int(idle_overflow.get("n", 0)) > 0, "post-grant idle frames must move to the overflow population")
	_expect_eq(float(selection.get("max_ms", 0.0)), 700.0, "warmup completion stall must remain in selection-to-warmup")
	_expect_eq(float(warmup_to_playable.get("max_ms", 0.0)), 450.0, "playable transition stall must remain pre-playable")
	_expect(float(first3.get("max_ms", 0.0)) < 100.0, "pre-playable transition must not be reassigned into battle first-3s")
	var idle_collection: Dictionary = result.get("idle_collection", {})
	_expect_eq(int(idle_collection.get("interaction_frames", 0)), 1, "idle interaction exclusion count must be reported")
	gate.free()


func _test_borderline_branch() -> void:
	var result: Dictionary = _build_session("borderline")
	_expect_eq(result.get("verdict", ""), "borderline", "near-limit p95 must be borderline")
	var reasons: Array = (result.get("decision", {}) as Dictionary).get("borderline_reasons", [])
	_expect(reasons.has("charselect_idle_p95"), "borderline reason must name idle p95")


func _test_fail_branch() -> void:
	var result: Dictionary = _build_session("fail")
	_expect_eq(result.get("verdict", ""), "fail", "hard warmup spike must fail")
	var reasons: Array = (result.get("decision", {}) as Dictionary).get("fail_reasons", [])
	_expect(reasons.has("selection_to_warmup_over_1s"), "fail reason must name >1s warmup frame")


func _test_invalid_branch_when_boundary_is_removed() -> void:
	var result: Dictionary = _build_session("missing_boundary")
	_expect_eq(result.get("verdict", ""), "invalid", "a removed boundary must invalidate rather than fail")
	var reasons: Array = (result.get("decision", {}) as Dictionary).get("invalid_reasons", [])
	_expect(reasons.has("missing_boundary:boot_warmup_finished"), "invalid reason must identify the removed boundary")


func _test_logger_reuses_sample_funnel() -> void:
	var gate: Node = BattlePerfLiveGate.new()
	gate.debug_begin(_valid_environment(), _valid_baseline())
	gate.mark_boundary("charselect_idle_begin")
	gate.observe_process_frame_usec(900_000)
	gate.observe_process_frame_usec(14_000)
	var logger: Object = BattlePerfLogger.new()
	logger.live_gate = gate
	logger.live_gate_active = true
	logger._store_sample("draw.shell.total", 9_000)
	gate.mark_boundary("selection_confirm")
	gate.observe_process_frame_usec(10_000)
	gate.mark_boundary("boot_warmup_finished")
	gate.observe_process_frame_usec(10_000)
	gate.mark_boundary("battle_playable")
	logger._store_sample("physics.shell.total", 3_000)
	logger._store_sample("draw.shell.total", 7_000)
	gate.observe_process_frame_usec(10_000)
	gate.mark_boundary("first_score")
	var result: Dictionary = gate.debug_build_snapshot("sample_funnel")
	var first_samples: Dictionary = result.get("first_frame_samples", {})
	_expect(first_samples.has("first_physics"), "logger sample funnel must capture first physics label")
	_expect(first_samples.has("first_draw"), "logger sample funnel must capture first draw label")
	gate.free()


func _emit_headless_missing_boundary_json() -> void:
	var gate: Node = BattlePerfLiveGate.new()
	gate.debug_begin(
		{"headless": true, "invalid_reasons": ["headless_not_live_f5"]},
		{"valid": false, "status": "n/a", "h_ms": null, "runs_ms": []}
	)
	var result: Dictionary = gate.emit_summary("headless_smoke_missing_boundaries")
	_expect_eq(result.get("verdict", ""), "invalid", "headless missing-boundary JSON verdict")
	var populations: Dictionary = result.get("populations", {})
	_expect_eq((populations.get("charselect_idle", {}) as Dictionary).get("status", ""), "n/a", "headless missing population status")
	gate.free()


func _test_baseline_loader_with_real_json_files() -> void:
	var gate: Node = BattlePerfLiveGate.new()
	var root := "user://stutter_l_baseline_loader_%d" % OS.get_process_id()
	var environment := {"tip": "expected-tip"}
	_remove_temp_file(root + "_missing.json")
	var missing: Dictionary = gate.debug_load_headless_baseline(environment, root + "_missing.json")
	_expect_eq(missing.get("reason", ""), "baseline_file_missing", "missing baseline file reason")
	_write_temp_text(root + "_parse.json", "{not-json")
	var parse_failed: Dictionary = gate.debug_load_headless_baseline(environment, root + "_parse.json")
	_expect_eq(parse_failed.get("reason", ""), "baseline_parse_failed", "baseline parse failure reason")
	_write_temp_json(root + "_tip.json", {"valid": true, "tip": "other-tip", "h_ms": 100.0, "runs_ms": [99.0, 101.0]})
	var tip_failed: Dictionary = gate.debug_load_headless_baseline(environment, root + "_tip.json")
	_expect_eq(tip_failed.get("reason", ""), "baseline_tip_mismatch", "baseline tip mismatch reason")
	_write_temp_json(root + "_one.json", {"valid": true, "tip": "expected-tip", "h_ms": 100.0, "runs_ms": [100.0]})
	var one_failed: Dictionary = gate.debug_load_headless_baseline(environment, root + "_one.json")
	_expect_eq(one_failed.get("reason", ""), "baseline_requires_two_runs", "one-run baseline reason")
	_write_temp_json(root + "_valid.json", {"valid": true, "tip": "expected-tip", "h_ms": 100.0, "runs_ms": [99.0, 101.0]})
	var valid: Dictionary = gate.debug_load_headless_baseline(environment, root + "_valid.json")
	_expect(bool(valid.get("valid", false)), "two-run same-tip baseline must load from a real JSON file")
	for suffix: String in ["_parse.json", "_tip.json", "_one.json", "_valid.json"]:
		_remove_temp_file(root + suffix)
	gate.free()


func _test_environment_reason_table_and_real_headless_capture() -> void:
	var gate: Node = BattlePerfLiveGate.new()
	var previous_max_fps := Engine.max_fps
	Engine.max_fps = 48
	var boot_capture: Dictionary = gate.call("_capture_environment_base", "boot_test", false)
	Engine.max_fps = 72
	var measured_capture: Dictionary = gate.call("_capture_environment_base", "measurement_test", false)
	Engine.max_fps = previous_max_fps
	_expect_eq(int(boot_capture.get("fps_cap", -1)), 48, "boot environment must retain the bootstrap cap")
	_expect_eq(int(measured_capture.get("fps_cap", -1)), 72, "measurement environment must re-read the applied cap")
	var valid := _environment_table_base()
	_expect(gate.debug_environment_invalid_reasons(valid).is_empty(), "valid environment table row must have no reasons")
	var cases := [
		{"key": "fps", "reason": "fps_cap_not_72", "mutate": func(row: Dictionary) -> void: row["fps_cap"] = 48},
		{"key": "vsync", "reason": "vsync_not_disabled", "mutate": func(row: Dictionary) -> void: row["vsync"] = "on"},
		{"key": "refresh", "reason": "refresh_under_72hz", "mutate": func(row: Dictionary) -> void: row["refresh_hz"] = 60.0},
		{"key": "flag", "reason": "live_gate_flag_missing", "mutate": func(row: Dictionary) -> void: row["flags"] = {"live_gate": false, "live_gate_disabled": false}},
		{"key": "contention", "reason": "companion_godot_contention", "mutate": func(row: Dictionary) -> void: row["contention_count"] = 1},
	]
	for case_value: Variant in cases:
		var case: Dictionary = case_value
		var row: Dictionary = valid.duplicate(true)
		var mutator: Callable = case.get("mutate", Callable())
		mutator.call(row)
		var reasons: Array[String] = gate.debug_environment_invalid_reasons(row)
		_expect(reasons.has(str(case.get("reason", ""))), "environment table must expose %s" % case.get("key", ""))
	var missing_asset: Dictionary = valid.duplicate(true)
	missing_asset["representative_assets"] = [_asset_row("res://missing.png", false, false)]
	var missing_reasons: Array[String] = gate.debug_environment_invalid_reasons(missing_asset)
	_expect(missing_reasons.has("representative_asset_missing:res://missing.png"), "missing source must be named separately")
	_expect(not missing_reasons.has("lfs_pointer_not_materialized:res://missing.png"), "missing source must not masquerade as an LFS pointer")
	var pointer_asset: Dictionary = valid.duplicate(true)
	pointer_asset["representative_assets"] = [_asset_row("res://pointer.png", true, true)]
	var pointer_reasons: Array[String] = gate.debug_environment_invalid_reasons(pointer_asset)
	_expect(pointer_reasons.has("lfs_pointer_not_materialized:res://pointer.png"), "unmaterialized LFS pointer must have its own reason")
	var f5_first: Dictionary = valid.duplicate(true)
	f5_first["phase"] = "first_boundary"
	f5_first["tip"] = "same-tip"
	f5_first["godot_processes"] = [
		{"pid": 101, "parent_pid": 100, "role": "game", "current": true, "session": true},
		{"pid": 100, "parent_pid": 1, "role": "editor", "current": false, "session": false},
	]
	f5_first["invalid_reasons"] = gate.debug_environment_invalid_reasons(f5_first)
	var f5_summary: Dictionary = f5_first.duplicate(true)
	f5_summary["phase"] = "summary"
	f5_summary["captured_mono_usec"] = int(f5_first.get("captured_mono_usec", 0)) + 1
	f5_summary["invalid_reasons"] = gate.debug_environment_invalid_reasons(f5_summary)
	gate.set("_environment_boot", boot_capture)
	gate.set("_environment_first_boundary", f5_first)
	gate.set("_environment_summary", f5_summary)
	var effective_f5: Dictionary = gate.call("_build_effective_environment")
	var effective_f5_reasons: Array = effective_f5.get("invalid_reasons", [])
	print("__LIVE_GATE_EFFECTIVE_F5_ENVIRONMENT_SEAL_JSON=", JSON.stringify({
		"editor_f5": effective_f5.get("editor_f5", false),
		"contention_count": effective_f5.get("contention_count", -1),
		"invalid_reasons": effective_f5_reasons,
	}))
	_expect(effective_f5_reasons.is_empty(), "production _build_effective_environment must return no invalid reasons for a valid uncontended F5 session")
	var first_snapshot: Dictionary = valid.duplicate(true)
	first_snapshot["tip"] = "same-tip"
	first_snapshot["invalid_reasons"] = []
	first_snapshot["godot_processes"] = [{"pid": 10, "role": "game", "session": true}]
	var summary_snapshot: Dictionary = valid.duplicate(true)
	summary_snapshot["tip"] = "same-tip"
	summary_snapshot["invalid_reasons"] = ["companion_godot_contention"]
	summary_snapshot["godot_processes"] = [
		{"pid": 10, "role": "game", "session": true},
		{"pid": 20, "role": "smoke", "session": false},
	]
	gate.set("_environment_boot", boot_capture)
	gate.set("_environment_first_boundary", first_snapshot)
	gate.set("_environment_summary", summary_snapshot)
	var merged: Dictionary = gate.call("_build_effective_environment")
	_expect(merged.has("first_boundary") and merged.has("summary"), "effective environment must retain both measurement snapshots")
	_expect_eq(int(merged.get("contention_count", 0)), 1, "process union must retain contention from either measurement snapshot")
	_expect((merged.get("invalid_reasons", []) as Array).has("companion_godot_contention"), "snapshot union contention must invalidate")
	var actual: Dictionary = gate.debug_capture_environment_now()
	var actual_reasons: Array = actual.get("invalid_reasons", [])
	if DisplayServer.get_name() == "headless":
		_expect(bool(actual.get("headless", false)), "real smoke environment capture must observe headless display")
		_expect(actual_reasons.has("headless_not_live_f5"), "real headless capture must emit headless_not_live_f5")
		var actual_driver := str(actual.get("rendering_driver", "")).to_lower()
		_expect(not actual_driver.is_empty(), "real headless capture must report its rendering driver")
		_expect_eq(actual_reasons.has("rendering_driver_not_vulkan"), not actual_driver.contains("vulkan"), "rendering-driver reason must match the captured driver")
	else:
		_expect(not bool(actual.get("headless", true)), "real windowed environment capture must not report headless")
		_expect(str(actual.get("rendering_driver", "")).to_lower().contains("vulkan"), "real windowed capture must observe Vulkan")
		_expect(not actual_reasons.has("headless_not_live_f5"), "real windowed capture must not emit headless_not_live_f5")
		_expect(not actual_reasons.has("rendering_driver_not_vulkan"), "real Vulkan capture must not emit rendering_driver_not_vulkan")
	_expect_eq(int(actual.get("process_probe_exit", -1)), 0, "real headless process snapshot must complete")
	gate.free()


func _test_wrapper_fixture_exit_and_install_contract() -> void:
	var root := "user://stutter_l_wrapper_%d" % OS.get_process_id()
	var valid_fixture := root + "_cost.json"
	var valid_baseline := root + "_cost_baseline.json"
	_write_temp_json(valid_fixture, {"runs": [
		_wrapper_run("off", 1, 100.0, 1000, 72, false, 0),
		_wrapper_run("on", 1, 120.0, 1000, 72, true, 0),
		_wrapper_run("off", 2, 100.0, 1000, 72, false, 0),
		_wrapper_run("on", 2, 120.0, 1000, 72, true, 0),
	]})
	_remove_temp_file(valid_baseline)
	var valid_exit := _run_baseline_wrapper_fixture(valid_fixture, valid_baseline)
	_expect_eq(valid_exit, 0, "reported instrumentation slowdown must not block baseline installation")
	_expect(FileAccess.file_exists(valid_baseline), "valid fixture must install the baseline JSON")
	if FileAccess.file_exists(valid_baseline):
		var installed_value: Variant = JSON.parse_string(FileAccess.get_file_as_string(valid_baseline))
		var installed: Dictionary = installed_value if installed_value is Dictionary else {}
		var cost: Dictionary = installed.get("cost", {})
		_expect(bool(cost.get("slower_than_noise_floor", false)), "cost fixture must report one-way slowdown above noise")
		_expect(not bool(cost.get("affects_baseline_validity", true)), "cost report must not affect baseline validity")
	var normalized_fixture := root + "_normalized.json"
	var normalized_baseline := root + "_normalized_baseline.json"
	_write_temp_json(normalized_fixture, {"runs": [
		_wrapper_run("off", 1, 1000.0, 1000, 72, false, 0),
		_wrapper_run("on", 1, 900.0, 900, 72, true, 0),
		_wrapper_run("off", 2, 1000.0, 1000, 72, false, 0),
		_wrapper_run("on", 2, 900.0, 900, 72, true, 0),
	]})
	_remove_temp_file(normalized_baseline)
	_expect_eq(_run_baseline_wrapper_fixture(normalized_fixture, normalized_baseline), 0, "shorter run with fewer frames must remain a valid normalized baseline")
	if FileAccess.file_exists(normalized_baseline):
		var normalized_value: Variant = JSON.parse_string(FileAccess.get_file_as_string(normalized_baseline))
		var normalized: Dictionary = normalized_value if normalized_value is Dictionary else {}
		var normalized_cost: Dictionary = normalized.get("cost", {})
		_expect_eq(normalized_cost.get("frame_metric", ""), "wall_ms_per_frame", "frame cost must identify its normalized metric")
		_expect(not bool(normalized_cost.get("slower_than_noise_floor", true)), "raw frame-count drift must not produce a false slowdown")
	var cap_fixture := root + "_cap.json"
	var cap_baseline := root + "_cap_baseline.json"
	_write_temp_json(cap_fixture, {"runs": [
		_wrapper_run("off", 1, 100.0, 1000, 72, false, 0),
		_wrapper_run("on", 1, 100.0, 1000, 48, true, 0),
		_wrapper_run("off", 2, 100.0, 1000, 72, false, 0),
		_wrapper_run("on", 2, 100.0, 1000, 72, true, 0),
	]})
	_remove_temp_file(cap_baseline)
	_expect_eq(_run_baseline_wrapper_fixture(cap_fixture, cap_baseline), 1, "cap-invalid fixture must exit 1")
	_expect(not FileAccess.file_exists(cap_baseline), "cap-invalid fixture must not install a baseline")
	var contention_fixture := root + "_contention.json"
	var contention_baseline := root + "_contention_baseline.json"
	_write_temp_json(contention_fixture, {"runs": [
		_wrapper_run("off", 1, 100.0, 1000, 72, false, 0),
		_wrapper_run("on", 1, 100.0, 1000, 72, true, 1),
		_wrapper_run("off", 2, 100.0, 1000, 72, false, 0),
		_wrapper_run("on", 2, 100.0, 1000, 72, true, 0),
	]})
	_remove_temp_file(contention_baseline)
	_expect_eq(_run_baseline_wrapper_fixture(contention_fixture, contention_baseline), 1, "contention-invalid fixture must exit 1")
	_expect(not FileAccess.file_exists(contention_baseline), "contention-invalid fixture must not install a baseline")
	var end_contention_fixture := root + "_end_contention.json"
	var end_contention_baseline := root + "_end_contention_baseline.json"
	_write_temp_json(end_contention_fixture, {"runs": [
		_wrapper_run("off", 1, 100.0, 1000, 72, false, 0),
		_wrapper_run("on", 1, 100.0, 1000, 72, true, 0, 1),
		_wrapper_run("off", 2, 100.0, 1000, 72, false, 0),
		_wrapper_run("on", 2, 100.0, 1000, 72, true, 0),
	]})
	_remove_temp_file(end_contention_baseline)
	_expect_eq(_run_baseline_wrapper_fixture(end_contention_fixture, end_contention_baseline), 1, "post-leg contention fixture must exit 1")
	_expect(not FileAccess.file_exists(end_contention_baseline), "post-leg contention must not install a baseline")
	for path: String in [valid_fixture, valid_baseline, normalized_fixture, normalized_baseline, cap_fixture, cap_baseline, contention_fixture, contention_baseline, end_contention_fixture, end_contention_baseline]:
		_remove_temp_file(path)


func _test_async_measurement_window_environment_snapshots() -> void:
	var gate: Node = BattlePerfLiveGate.new()
	root.add_child(gate)
	gate.call("_begin_collection")
	gate.set("_debug_mode", false)
	gate.set("_environment_boot", gate.call("_capture_environment_base", "boot", false))
	gate.set_process(true)
	_expect(not gate.prepare_idle_measurement(), "first pre-idle environment request must remain pending")
	var first_ready_deadline_usec := Time.get_ticks_usec() + 8_000_000
	while not gate.prepare_idle_measurement() and Time.get_ticks_usec() < first_ready_deadline_usec:
		await process_frame
	_expect(gate.prepare_idle_measurement(), "first-boundary process snapshot must complete before idle begins")
	gate.mark_boundary("charselect_idle_begin")
	gate.emit_summary("environment_snapshot_seal")
	var deadline_usec := Time.get_ticks_usec() + 8_000_000
	while not bool(gate.get("_summary_emitted")) and Time.get_ticks_usec() < deadline_usec:
		await process_frame
	_expect(bool(gate.get("_summary_emitted")), "asynchronous first-boundary and summary process snapshots must finish within timeout")
	var result: Dictionary = gate.emit_summary("environment_snapshot_seal")
	var environment: Dictionary = result.get("environment", {})
	var first_boundary: Dictionary = environment.get("first_boundary", {})
	var summary: Dictionary = environment.get("summary", {})
	_expect(not first_boundary.is_empty() and not summary.is_empty(), "measurement environment must retain first-boundary and summary snapshots")
	_expect_eq(int(first_boundary.get("process_probe_exit", -1)), 0, "first-boundary process snapshot exit")
	_expect_eq(int(summary.get("process_probe_exit", -1)), 0, "summary process snapshot exit")
	var idle_boundary: Dictionary = (result.get("boundaries", {}) as Dictionary).get("charselect_idle_begin", {})
	_expect(int(first_boundary.get("process_probe_completed_mono_usec", 0)) <= int(idle_boundary.get("mono_usec", -1)), "environment process probe must finish before the scored idle boundary")
	_expect(int(first_boundary.get("captured_mono_usec", -1)) <= int(summary.get("captured_mono_usec", -1)), "environment snapshots must preserve measurement-window order")
	root.remove_child(gate)
	gate.free()


func _test_collected_process_frames_reach_pass() -> void:
	var previous_max_fps := Engine.max_fps
	var previous_low_processor_mode := OS.low_processor_usage_mode
	var previous_low_processor_sleep_usec := OS.low_processor_usage_mode_sleep_usec
	var headless := DisplayServer.get_name() == "headless"
	var previous_vsync_mode := DisplayServer.VSYNC_ENABLED
	if not headless:
		previous_vsync_mode = DisplayServer.window_get_vsync_mode()
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	# Headless defaults to a 6.9 ms low-processor sleep on this runner, which is
	# absent from a windowed F5 session and otherwise quantizes p95 near 16 ms.
	OS.low_processor_usage_mode = false
	OS.low_processor_usage_mode_sleep_usec = 0
	# R7 separately seals the 72-FPS F5 prerequisite through the production
	# environment builder; this real-callback path uses headroom for deterministic
	# pass-branch traversal on Windows CI.
	Engine.max_fps = 144
	var gate: Node = BattlePerfLiveGate.new()
	gate.debug_begin_actual_frame_collection(_valid_environment(), _valid_baseline())
	# Let process scheduling, rendering-device startup and script cleanup settle
	# before opening the strict zero-over-50ms idle population.
	await _collect_process_frames(gate, 3_000)
	gate.mark_boundary("charselect_idle_begin")
	var started_usec := Time.get_ticks_usec()
	await _collect_process_frames(gate, 60_200)
	gate.mark_boundary("selection_confirm")
	await _collect_process_frames(gate, 250)
	gate.mark_boundary("boot_warmup_finished")
	await _collect_process_frames(gate, 150)
	gate.mark_boundary("battle_playable")
	await _collect_process_frames(gate, 3_250)
	gate.mark_boundary("first_score")
	var result: Dictionary = gate.debug_build_snapshot("collected_process_frames")
	var elapsed_ms := float(Time.get_ticks_usec() - started_usec) / 1000.0
	print("__LIVE_GATE_COLLECTED_FRAME_PASS_JSON=", JSON.stringify({
		"verdict": result.get("verdict", "invalid"),
		"runner_fps_cap": Engine.max_fps,
		"low_processor_usage_mode": OS.low_processor_usage_mode,
		"elapsed_ms": elapsed_ms,
		"display_server": DisplayServer.get_name(),
		"collection": result.get("collection", {}),
		"boundaries": result.get("boundaries", {}),
		"populations": result.get("populations", {}),
	}))
	var verdict := str(result.get("verdict", ""))
	if headless:
		_expect(["pass", "borderline"].has(verdict), "headless real-frame diagnostics must remain valid and non-failing")
		_expect((result.get("decision", {}) as Dictionary).get("invalid_reasons", []).is_empty(), "headless real-frame diagnostics must not become invalid")
		_expect((result.get("decision", {}) as Dictionary).get("fail_reasons", []).is_empty(), "headless real-frame diagnostics must not fail")
	else:
		_expect_eq(verdict, "pass", "windowed Vulkan process-frame deltas must reach the pass branch")
	_expect_eq((result.get("collection", {}) as Dictionary).get("frame_source", ""), "monotonic_process_frame", "pass proof must identify its real frame source")
	gate.free()
	Engine.max_fps = previous_max_fps
	OS.low_processor_usage_mode = previous_low_processor_mode
	OS.low_processor_usage_mode_sleep_usec = previous_low_processor_sleep_usec
	if not headless:
		DisplayServer.window_set_vsync_mode(previous_vsync_mode)


func _collect_process_frames(gate: Node, duration_msec: int) -> void:
	var started_usec := Time.get_ticks_usec()
	var previous_usec := started_usec
	while Time.get_ticks_usec() - started_usec < duration_msec * 1000:
		await process_frame
		var now_usec := Time.get_ticks_usec()
		gate.observe_process_frame_usec(now_usec - previous_usec)
		previous_usec = now_usec


func _build_session(profile: String) -> Dictionary:
	var gate: Node = BattlePerfLiveGate.new()
	gate.debug_begin(_valid_environment(), _valid_baseline())
	if profile == "missing_boundary":
		gate.debug_set_drop_boundary("boot_warmup_finished")
	gate.mark_boundary("charselect_idle_begin")
	gate.observe_process_frame_usec(900_000)
	var idle_delta_usec := 16_000 if profile == "borderline" else 14_000
	var idle_frames := int(ceil(60_000_000.0 / float(idle_delta_usec)))
	for _frame: int in range(idle_frames):
		gate.observe_process_frame_usec(idle_delta_usec)
	gate.mark_boundary("selection_confirm")
	gate.observe_process_frame_usec(1_100_000 if profile == "confirm_stall" else 14_000)
	if profile == "fail":
		gate.observe_process_frame_usec(1_100_000)
	for _frame: int in range(200):
		gate.observe_process_frame_usec(10_000)
		gate.observe_sample("process.intro.boot_warmup_batch_detail.step_12_to_12.test", 4_000)
	gate.mark_boundary("boot_warmup_finished")
	for _frame: int in range(10):
		gate.observe_process_frame_usec(10_000)
	gate.mark_boundary("battle_playable")
	gate.observe_sample("physics.shell.total", 3_000)
	gate.observe_sample("draw.shell.total", 7_000)
	for _frame: int in range(310):
		gate.observe_process_frame_usec(10_000)
	gate.mark_boundary("first_score")
	var result: Dictionary = gate.debug_build_snapshot(profile)
	gate.free()
	return result


func _valid_environment() -> Dictionary:
	return {
		"headless": false,
		"fps_cap": 72,
		"fps_mode": "72_FPS",
		"vsync": "off",
		"refresh_hz": 144.0,
		"rendering_driver": "vulkan",
		"flags": {"live_gate": true, "live_gate_disabled": false},
		"representative_assets_valid": true,
		"editor_f5": true,
		"contention_count": 0,
		"invalid_reasons": [],
	}


func _environment_table_base() -> Dictionary:
	return {
		"headless": false,
		"rendering_driver": "vulkan",
		"fps_cap": 72,
		"vsync": "off",
		"refresh_hz": 144.0,
		"flags": {"live_gate": true, "live_gate_disabled": false},
		"representative_assets_checked": true,
		"representative_assets": [_asset_row("res://valid.png", true, false)],
		"process_probe_exit": 0,
		"editor_f5": true,
		"contention_count": 0,
	}


func _asset_row(path: String, source_exists: bool, lfs_pointer: bool) -> Dictionary:
	return {
		"path": path,
		"source_exists": source_exists,
		"lfs_pointer": lfs_pointer,
		"header_valid": source_exists and not lfs_pointer,
		"import_sidecar_exists": source_exists and not lfs_pointer,
		"imported_exists": source_exists and not lfs_pointer,
		"valid": source_exists and not lfs_pointer,
	}


func _wrapper_run(
	mode: String,
	ordinal: int,
	wall_ms: float,
	frame_count: int,
	fps_cap: int,
	gate_active: bool,
	contention_count: int,
	contention_end_count: int = -1
) -> Dictionary:
	if contention_end_count < 0:
		contention_end_count = contention_count
	return {
		"mode": mode,
		"ordinal": ordinal,
		"wall_ms": wall_ms,
		"frame_count": frame_count,
		"fps_cap": fps_cap,
		"gate_active": gate_active,
		"contention_count": contention_count,
		"contention_start_count": contention_count,
		"contention_end_count": contention_end_count,
	}


func _run_baseline_wrapper_fixture(fixture_path: String, baseline_path: String) -> int:
	var output: Array = []
	var arguments := PackedStringArray([
		"-NoProfile",
		"-NonInteractive",
		"-ExecutionPolicy",
		"Bypass",
		"-File",
		ProjectSettings.globalize_path("res://tools/run_live_gate_headless_baseline.ps1"),
		"-ProjectPath",
		ProjectSettings.globalize_path("res://"),
		"-FixturePath",
		ProjectSettings.globalize_path(fixture_path),
		"-BaselinePath",
		ProjectSettings.globalize_path(baseline_path),
	])
	return OS.execute("powershell.exe", arguments, output, true, false)


func _write_temp_json(path: String, value: Variant) -> void:
	_write_temp_text(path, JSON.stringify(value))


func _write_temp_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_expect(false, "failed to open temp file: %s" % path)
		return
	file.store_string(text)
	file.close()


func _remove_temp_file(path: String) -> void:
	var absolute := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(absolute)


func _valid_baseline() -> Dictionary:
	return {
		"valid": true,
		"status": "measured",
		"h_ms": 2000.0,
		"runs_ms": [1990.0, 2010.0],
		"tip": "smoke-tip",
	}


func _get_intro_module(key: String) -> Object:
	var value: Variant = _intro_modules.get(key, null)
	return value as Object if value is Object else null


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("stutter_l_live_gate_smoke: %s" % message)
	print("FAIL: %s" % message)


func _expect_eq(actual: Variant, expected: Variant, message: String) -> void:
	_expect(actual == expected, "%s (expected=%s actual=%s)" % [message, expected, actual])

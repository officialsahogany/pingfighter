extends SceneTree

## Seals the fullscreen geometry verify/repair contract in battle_view_layout.gd.
## Incident (2026-09-21): on a 4K@150% + laptop-below layout, the boot fullscreen
## switch sometimes left the OS window at the windowed position (899,376) with the
## fullscreen size (3842x2160), straddling both monitors while Godot still
## reported fullscreen on screen 0. The layout now re-checks the live OS rect after
## every fullscreen request and re-anchors it a bounded number of times.

const SourceContractFunctionBody := preload("res://tests/source_contract_function_body.gd")

const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")

const PRIMARY_POSITION := Vector2i(0, 0)
const PRIMARY_SIZE := Vector2i(3840, 2160)
const STRADDLED_POSITION := Vector2i(899, 376)

var _failures: Array[String] = []


func _init() -> void:
	_verify_judgment_detects_observed_straddle()
	_verify_judgment_detects_mode_and_size_drift()
	_verify_judgment_accepts_exact_cover()
	_verify_plausible_windowed_size()
	_verify_apply_display_mode_schedules_verify()
	_verify_async_verify_contract()
	_verify_repair_contract()
	_verify_remember_geometry_guard()
	_verify_summary_exposes_verify_state()
	var live_layout: Object = BattleViewLayout.new()
	if DisplayServer.get_name().to_lower() != "headless" and live_layout._can_manage_os_window():
		call_deferred("_verify_live_fullscreen_geometry", live_layout)
		return
	_finish()


func _finish() -> void:
	if _failures.is_empty():
		print("fullscreen_geometry_verify_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_live_fullscreen_geometry(layout: Object) -> void:
	var window: Window = root
	layout.apply_display_mode(window, BattleViewLayout.DISPLAY_MODE_FULLSCREEN)
	var pending_summary: String = BattleViewLayout.get_fullscreen_verify_summary()
	_expect(pending_summary == "pending", "a fullscreen request must mark the verify as pending immediately, got: %s" % pending_summary)
	# Immediate check (+2 frames) plus every late re-check (+1s, +2s, ...) must settle.
	for _i in range(4):
		await process_frame
	var late_check_count := BattleViewLayout.FULLSCREEN_GEOMETRY_LATE_CHECK_COUNT
	var late_window_sec := BattleViewLayout.FULLSCREEN_GEOMETRY_LATE_CHECK_SEC * float(late_check_count * (late_check_count + 1)) / 2.0
	await create_timer(late_window_sec + 0.75).timeout
	var mismatch: String = BattleViewLayout.describe_fullscreen_geometry_mismatch(window, BattleViewLayout.DISPLAY_MODE_FULLSCREEN)
	_expect(mismatch == "", "live fullscreen window should cover its screen exactly, got: %s" % mismatch)
	var summary: String = BattleViewLayout.get_fullscreen_verify_summary()
	_expect(summary.begins_with("ok_repairs="), "live verify summary should settle as ok, got: %s" % summary)
	print("fullscreen_geometry_verify_smoke: live screen=%d os_pos=%s os_size=%s summary=%s" % [
		window.current_screen, DisplayServer.window_get_position(), DisplayServer.window_get_size(), summary])
	layout.apply_display_mode(window, BattleViewLayout.DISPLAY_MODE_WINDOWED)
	await process_frame
	_finish()


func _verify_judgment_detects_observed_straddle() -> void:
	# Exactly the state captured from the user's screenshots: fullscreen size,
	# windowed position, Godot still believing fullscreen on screen 0.
	var verdict: String = BattleViewLayout.judge_fullscreen_geometry(
		Window.MODE_FULLSCREEN, Window.MODE_FULLSCREEN,
		STRADDLED_POSITION, PRIMARY_SIZE, PRIMARY_POSITION, PRIMARY_SIZE, 0)
	_expect(verdict.begins_with("position="), "straddled fullscreen window must be judged as a position mismatch, got: %s" % verdict)
	_expect(verdict.find("(899, 376)") >= 0 and verdict.find("(0, 0)") >= 0, "position verdict should carry both observed and expected origins: %s" % verdict)


func _verify_judgment_detects_mode_and_size_drift() -> void:
	var mode_verdict: String = BattleViewLayout.judge_fullscreen_geometry(
		Window.MODE_WINDOWED, Window.MODE_FULLSCREEN,
		PRIMARY_POSITION, PRIMARY_SIZE, PRIMARY_POSITION, PRIMARY_SIZE, 0)
	_expect(mode_verdict.begins_with("mode="), "a window that fell back to windowed must be judged by mode first, got: %s" % mode_verdict)
	var size_verdict: String = BattleViewLayout.judge_fullscreen_geometry(
		Window.MODE_FULLSCREEN, Window.MODE_FULLSCREEN,
		PRIMARY_POSITION, Vector2i(2020, 1246), PRIMARY_POSITION, PRIMARY_SIZE, 0)
	_expect(size_verdict.begins_with("size="), "a fullscreen window that kept the windowed size must be judged as a size mismatch, got: %s" % size_verdict)
	var exclusive_verdict: String = BattleViewLayout.judge_fullscreen_geometry(
		Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN,
		PRIMARY_POSITION, PRIMARY_SIZE, PRIMARY_POSITION, PRIMARY_SIZE, 0)
	_expect(exclusive_verdict.begins_with("mode="), "exclusive requests must not accept borderless fullscreen, got: %s" % exclusive_verdict)


func _verify_judgment_accepts_exact_cover() -> void:
	var primary: String = BattleViewLayout.judge_fullscreen_geometry(
		Window.MODE_FULLSCREEN, Window.MODE_FULLSCREEN,
		PRIMARY_POSITION, PRIMARY_SIZE, PRIMARY_POSITION, PRIMARY_SIZE, 0)
	_expect(primary == "", "exact primary-screen cover must pass, got: %s" % primary)
	# Secondary monitor as Godot's system-DPI-aware coordinate space reports it.
	var secondary_position := Vector2i(701, 3240)
	var secondary_size := Vector2i(2400, 1500)
	var secondary: String = BattleViewLayout.judge_fullscreen_geometry(
		Window.MODE_FULLSCREEN, Window.MODE_FULLSCREEN,
		secondary_position, secondary_size, secondary_position, secondary_size, 1)
	_expect(secondary == "", "exact secondary-screen cover must pass, got: %s" % secondary)


func _verify_plausible_windowed_size() -> void:
	_expect(BattleViewLayout.is_plausible_windowed_size(Vector2i(2020, 1246), PRIMARY_SIZE), "the project window size is a plausible windowed size")
	_expect(BattleViewLayout.is_plausible_windowed_size(Vector2i(3072, 1670), PRIMARY_SIZE), "the 80 percent monitor-fit size is a plausible windowed size")
	_expect(not BattleViewLayout.is_plausible_windowed_size(Vector2i(3842, 2160), PRIMARY_SIZE), "a monitor-spanning size must never be remembered as windowed geometry")
	_expect(not BattleViewLayout.is_plausible_windowed_size(PRIMARY_SIZE, PRIMARY_SIZE), "an exact monitor-size window must never be remembered as windowed geometry")
	_expect(BattleViewLayout.is_plausible_windowed_size(Vector2i(2020, 1246), Vector2i.ZERO), "unknown screen size must fail open (headless)")


func _verify_apply_display_mode_schedules_verify() -> void:
	var source := _layout_source()
	var body := _function_body(source, "func apply_display_mode")
	_expect(body.find("_display_mode_request_serial += 1") >= 0, "every display-mode request must bump the serial so stale verifies abort")
	_expect(body.count("_schedule_fullscreen_geometry_verify(window, normalized_mode)") == 2, "both fullscreen branches must schedule the geometry verify (even when already fullscreen)")
	var restore_index := body.find("_restore_windowed(window)")
	var schedule_index := body.rfind("_schedule_fullscreen_geometry_verify(")
	_expect(restore_index > schedule_index, "windowed requests must not schedule a fullscreen verify")
	var schedule_body := _function_body(source, "func _schedule_fullscreen_geometry_verify")
	_expect(schedule_body.find("\"headless\"") >= 0, "headless runs must skip the OS geometry verify")


func _verify_async_verify_contract() -> void:
	var body := _function_body(_layout_source(), "static func _verify_fullscreen_geometry_async")
	_expect(body.find("_fullscreen_verify_still_wanted(window, serial)") >= 0, "the verify must abort once a newer display-mode request superseded it")
	_expect(body.find("describe_fullscreen_geometry_mismatch(window, requested_mode)") >= 0, "the verify must judge the live OS rect, not cached node values")
	_expect(body.find("FULLSCREEN_GEOMETRY_MAX_REPAIRS") >= 0, "repairs must stay bounded")
	_expect(body.find("FULLSCREEN_GEOMETRY_LATE_CHECK_SEC") >= 0, "a late re-check must catch delayed OS repositioning")
	_expect(body.find("push_warning(") >= 0, "an unrepairable geometry must leave a warning in the log")
	_expect(BattleViewLayout.FULLSCREEN_GEOMETRY_MAX_REPAIRS >= 1 and BattleViewLayout.FULLSCREEN_GEOMETRY_MAX_REPAIRS <= 3, "repair budget should stay small (1..3)")


func _verify_repair_contract() -> void:
	var body := _function_body(_layout_source(), "static func _repair_fullscreen_geometry")
	var windowed_index := body.find("window.mode = Window.MODE_WINDOWED")
	var fullscreen_index := body.find("window.mode = Window.MODE_FULLSCREEN")
	var park_index := body.find("build_window_rect_for_usable_rect(")
	_expect(windowed_index >= 0 and fullscreen_index > windowed_index, "repair must leave fullscreen before re-entering it (fullscreen windows ignore position writes)")
	_expect(park_index > windowed_index and park_index < fullscreen_index, "repair must park the window inside the target monitor between the two mode switches")
	_expect(body.find("_remember_windowed_geometry") < 0, "repair must not overwrite the remembered windowed geometry")


func _verify_remember_geometry_guard() -> void:
	var body := _function_body(_layout_source(), "func _remember_windowed_geometry")
	_expect(body.find("is_plausible_windowed_geometry(window)") >= 0, "remembering windowed geometry must reject monitor-spanning rects")


func _verify_summary_exposes_verify_state() -> void:
	var summary: String = BattleViewLayout.get_configure_window_summary()
	_expect(summary.find("fs_verify=") >= 0, "configure summary must expose the fullscreen verify state for BattlePerf display snapshots")


func _layout_source() -> String:
	return FileAccess.get_file_as_string("res://scripts/core/battle_view_layout.gd")


func _function_body(source: String, signature: String) -> String:
	return SourceContractFunctionBody.extract(source, signature)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

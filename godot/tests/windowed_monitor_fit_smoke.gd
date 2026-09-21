extends SceneTree

const SourceContractFunctionBody := preload("res://tests/source_contract_function_body.gd")

const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")

var _failures: Array[String] = []


func _init() -> void:
	_verify_primary_monitor_fit()
	_verify_offset_monitor_fit()
	_verify_invalid_monitor_rect()
	_verify_startup_windowed_mode_uses_monitor_fit()
	_verify_monitor_change_invalidates_old_geometry()
	var live_layout: Object = BattleViewLayout.new()
	if DisplayServer.get_name().to_lower() != "headless" and live_layout._can_manage_os_window():
		call_deferred("_verify_live_monitor_fit", live_layout)
		return
	_finish()


func _finish() -> void:

	if _failures.is_empty():
		print("windowed_monitor_fit_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_live_monitor_fit(layout: Object) -> void:
	var window: Window = root
	layout.configure_window(window)
	await process_frame
	await process_frame
	var usable_rect: Rect2i = DisplayServer.screen_get_usable_rect(window.current_screen)
	var expected_rect := BattleViewLayout.build_window_rect_for_usable_rect(usable_rect)
	_expect(
		window.size == expected_rect.size,
		"live window size %s should match current-monitor target %s" % [window.size, expected_rect.size]
	)
	print(
		"windowed_monitor_fit_smoke: live screen=%d usable=%s actual=%s expected=%s" % [
			window.current_screen,
			usable_rect,
			window.size,
			expected_rect.size,
		]
	)
	_finish()


func _verify_primary_monitor_fit() -> void:
	var usable_rect := Rect2i(0, 0, 2560, 1392)
	var target_rect := BattleViewLayout.build_window_rect_for_usable_rect(usable_rect)
	_expect(target_rect.size == Vector2i(2048, 1114), "window size should be exactly 80% of the current monitor work area")
	_expect(target_rect.position == Vector2i(256, 139), "window should be centered in the current monitor work area")


func _verify_offset_monitor_fit() -> void:
	var usable_rect := Rect2i(468, 2160, 1920, 1152)
	var target_rect := BattleViewLayout.build_window_rect_for_usable_rect(usable_rect)
	_expect(target_rect.size == Vector2i(1536, 922), "secondary-monitor size should be calculated from that monitor instead of a fixed project size")
	_expect(target_rect.position == Vector2i(660, 2275), "secondary-monitor window should stay centered inside the offset work area")


func _verify_invalid_monitor_rect() -> void:
	_expect(
		BattleViewLayout.build_window_rect_for_usable_rect(Rect2i()) == Rect2i(),
		"invalid monitor geometry should fail closed"
	)


func _verify_startup_windowed_mode_uses_monitor_fit() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/core/battle_view_layout.gd")
	var body := _function_body(source, "func configure_window")
	_expect(
		body.find("if remember_display_mode and saved_display_mode != DISPLAY_MODE_WINDOWED:") >= 0,
		"remembering windowed mode must not preserve project.godot's fixed startup dimensions"
	)
	_expect(
		body.find("if _apply_default_window_geometry(window):") >= 0,
		"the first windowed configure should apply monitor-relative geometry"
	)


func _verify_monitor_change_invalidates_old_geometry() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/core/battle_view_layout.gd")
	var body := _function_body(source, "func _restore_windowed")
	_expect(
		body.find("_last_windowed_screen != screen_index") >= 0,
		"returning to windowed mode on another monitor should recalculate the 80% geometry"
	)
	_expect(
		body.find("_build_default_window_rect(screen_index)") >= 0,
		"window restore should query the monitor that currently owns the window"
	)


func _function_body(source: String, signature: String) -> String:
	return SourceContractFunctionBody.extract(source, signature)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

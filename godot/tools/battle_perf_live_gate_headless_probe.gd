extends SceneTree

const LiveGateEvaluator := preload("res://scripts/core/battle_perf_live_gate_evaluator.gd")
const TIMEOUT_MSEC := 120_000
const TARGET_FPS_CAP := 72
const TARGET_PHYSICS_TICKS := 72

var _mode := "on"
var _started_usec: int = 0
var _previous_frame_usec: int = 0
var _frame_deltas := PackedInt32Array()
var _finished := false


func _init() -> void:
	call_deferred("_start")


func _start() -> void:
	_mode = _get_mode(OS.get_cmdline_user_args())
	# Headless has no display refresh manager and project startup can restore the
	# Stable-60 fallback after CLI parsing. Pin both comparison legs explicitly.
	Engine.max_fps = TARGET_FPS_CAP
	Engine.physics_ticks_per_second = TARGET_PHYSICS_TICKS
	var selection: Node = root.get_node_or_null("GameSelectionState")
	if selection != null:
		selection.set_character({
			"id": "ufo_player",
			"runtime_id": "smasher",
			"name": "한미량",
		})
		selection.set_league_mode("champion")
		selection.set_stage(1)
		selection.request_skip_battle_logo_once()
	var gate: Node = root.get_node_or_null("BattlePerfLiveGate")
	if _mode == "on" and gate != null:
		gate.debug_begin(
			{
				"headless": true,
				"fps_cap": int(Engine.get("max_fps")),
				"fps_mode": "headless_probe",
				"invalid_reasons": ["headless_not_live_f5"],
			},
			{"valid": false, "status": "n/a", "h_ms": null, "reason": "probe_has_no_prior_h"}
		)
		gate.mark_boundary("selection_confirm")
	_started_usec = Time.get_ticks_usec()
	_previous_frame_usec = _started_usec
	var error: int = change_scene_to_file("res://scenes/main.tscn")
	if error != OK:
		_finish("scene_change_failed:%d" % error, 1)
		return
	process_frame.connect(_on_process_frame)


func _on_process_frame() -> void:
	if _finished:
		return
	# The production window configuration may reapply the saved live cap after
	# this probe starts. Keep both controlled comparison legs pinned identically.
	if Engine.max_fps != TARGET_FPS_CAP:
		Engine.max_fps = TARGET_FPS_CAP
	if Engine.physics_ticks_per_second != TARGET_PHYSICS_TICKS:
		Engine.physics_ticks_per_second = TARGET_PHYSICS_TICKS
	var now_usec: int = Time.get_ticks_usec()
	var delta_usec: int = now_usec - _previous_frame_usec
	_previous_frame_usec = now_usec
	if delta_usec > 0:
		_frame_deltas.append(delta_usec)
	if now_usec - _started_usec > TIMEOUT_MSEC * 1000:
		_finish("timeout", 1)
		return
	var scene: Node = current_scene
	if scene == null or not scene.has_method("_is_boot_warmup_finished"):
		return
	if bool(scene.call("_is_boot_warmup_finished")):
		_finish("boot_warmup_finished", 0)


func _finish(reason: String, exit_code: int) -> void:
	if _finished:
		return
	_finished = true
	var ended_usec: int = Time.get_ticks_usec()
	var metrics: Dictionary = LiveGateEvaluator.build_metrics(_frame_deltas)
	var gate: Node = root.get_node_or_null("BattlePerfLiveGate")
	if _mode == "on" and gate != null:
		gate.emit_summary("headless_probe")
	var run_result := {
		"mode": _mode,
		"reason": reason,
		"wall_ms": float(ended_usec - _started_usec) / 1000.0,
		"frame_count": _frame_deltas.size(),
		"frame_metrics": metrics,
		"fps_cap": int(Engine.get("max_fps")),
		"display_server": DisplayServer.get_name(),
		"exit_code": exit_code,
	}
	print("__LIVE_GATE_HEADLESS_RUN_JSON=", JSON.stringify(run_result))
	quit(exit_code)


func _get_mode(arguments: PackedStringArray) -> String:
	for argument_value: String in arguments:
		var argument := str(argument_value)
		if argument.begins_with("--live-gate-probe-mode="):
			var value := argument.trim_prefix("--live-gate-probe-mode=").strip_edges().to_lower()
			return "off" if value == "off" else "on"
	return "on"

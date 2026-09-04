extends SceneTree

const LiveGateEvaluator := preload("res://scripts/core/battle_perf_live_gate_evaluator.gd")
const BattleEntryBackgroundPrewarm := preload(
	"res://scripts/ui/battle_entry_background_prewarm.gd"
)
const TIMEOUT_MSEC := 120_000
const TARGET_FPS_CAP := 72
const TARGET_PHYSICS_TICKS := 72
const ProbePacing := preload("res://tools/battle_perf_probe_pacing.gd")

var _mode := "on"
var _stop_boundary := "boot_warmup_finished"
var _started_usec: int = 0
var _previous_frame_usec: int = 0
var _frame_deltas := PackedInt32Array()
var _finished := false
var _loading_pacing_observed := false
var _loading_pacing_observed_fps := 0
var _last_classification_serial := 0
var _classified_frame_count := 0
var _classification_totals: Dictionary = {}
var _classification_by_step: Dictionary = {}
var _classification_step_work: Dictionary = {}
var _last_post_warmup_gate_serial := 0
var _post_warmup_classified_frame_count := 0
var _post_warmup_classification_totals: Dictionary = {}
var _post_warmup_classification_by_phase: Dictionary = {}
var _post_warmup_classification_by_label: Dictionary = {}


func _init() -> void:
	call_deferred("_start")


func _start() -> void:
	_mode = _get_mode(OS.get_cmdline_user_args())
	_stop_boundary = _get_stop_boundary(OS.get_cmdline_user_args())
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
	# This probe bypasses the character-select scene. Invoke the same production
	# confirmed-loading owner that its exit flash calls so E-3 request overlap is
	# represented before the battle scene adopts and harvests those requests.
	var entry_prewarm := BattleEntryBackgroundPrewarm.new()
	entry_prewarm.update("smasher", 1)
	entry_prewarm.update_for_confirmed_loading("smasher", 1)
	var gate: Node = root.get_node_or_null("BattlePerfLiveGate")
	if _mode == "on" and gate != null and gate.is_active():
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
	if ProbePacing.apply_pin(current_scene, TARGET_FPS_CAP, TARGET_PHYSICS_TICKS):
		_loading_pacing_observed = true
		_loading_pacing_observed_fps = Engine.max_fps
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
	_capture_boot_warmup_classification(scene, delta_usec)
	var warmup_finished := bool(scene.call("_is_boot_warmup_finished"))
	if _stop_boundary == "boot_warmup_finished" and warmup_finished:
		_finish("boot_warmup_finished", 0)
		return
	var gate: Node = root.get_node_or_null("BattlePerfLiveGate")
	if warmup_finished:
		_capture_post_warmup_classification(scene, gate)
	if (
		_stop_boundary == "battle_playable"
		and (
			(
				gate != null
				and gate.has_method("has_boundary")
				and bool(gate.has_boundary("battle_playable"))
			)
			or _is_scene_playable(scene)
		)
	):
		_finish("battle_playable", 0)


func _finish(reason: String, exit_code: int) -> void:
	if _finished:
		return
	_finished = true
	var ended_usec: int = Time.get_ticks_usec()
	var metrics: Dictionary = LiveGateEvaluator.build_metrics(_frame_deltas)
	var gate: Node = root.get_node_or_null("BattlePerfLiveGate")
	var gate_active := gate != null and gate.has_method("is_active") and bool(gate.is_active())
	var live_gate_warmup_to_playable: Dictionary = {}
	if (
		_stop_boundary == "battle_playable"
		and gate_active
		and gate.has_method("debug_build_snapshot")
	):
		var gate_snapshot: Dictionary = gate.debug_build_snapshot("headless_probe_boundary")
		var populations: Dictionary = gate_snapshot.get("populations", {})
		live_gate_warmup_to_playable = populations.get("warmup_to_playable", {})
	var run_result := {
		"mode": _mode,
		"stop_boundary": _stop_boundary,
		"reason": reason,
		"wall_ms": float(ended_usec - _started_usec) / 1000.0,
		"frame_count": _frame_deltas.size(),
		"frame_metrics": metrics,
		"fps_cap": int(Engine.get("max_fps")),
		"loading_pacing_observed": _loading_pacing_observed,
		"loading_pacing_observed_fps": _loading_pacing_observed_fps,
		"display_server": DisplayServer.get_name(),
		"gate_active": gate_active,
		"boot_warmup_classification": {
			"ready_wait_max_usec": 1000,
			"classified_frame_count": _classified_frame_count,
			"unclassified_frame_count": maxi(0, _frame_deltas.size() - _classified_frame_count),
			"totals": _classification_totals,
			"by_step": _classification_by_step,
			"step_work": _classification_step_work,
		},
		"post_warmup_classification": {
			"ready_wait_max_usec": 1000,
			"classified_frame_count": _post_warmup_classified_frame_count,
			"totals": _post_warmup_classification_totals,
			"by_phase": _post_warmup_classification_by_phase,
			"by_primary_label": _post_warmup_classification_by_label,
			"live_gate_population": live_gate_warmup_to_playable,
		},
		"exit_code": exit_code,
	}
	print("__LIVE_GATE_HEADLESS_RUN_JSON=", JSON.stringify(run_result))
	quit(exit_code)


func _capture_boot_warmup_classification(scene: Node, frame_wall_usec: int) -> void:
	if not scene.has_method("_get_boot_warmup_controller"):
		return
	var warmup: Object = scene.call("_get_boot_warmup_controller")
	if warmup == null or not warmup.has_method("get_last_frame_classification"):
		return
	var snapshot: Dictionary = warmup.get_last_frame_classification()
	var serial := int(snapshot.get("serial", 0))
	if serial <= 0 or serial == _last_classification_serial:
		return
	_last_classification_serial = serial
	_classified_frame_count += 1
	var classification := str(snapshot.get("classification", "other"))
	var work_usec := int(snapshot.get("work_usec", 0))
	var primary_label := str(snapshot.get("primary_label", "")).strip_edges()
	if primary_label == "":
		primary_label = "unattributed"
	_accumulate_frame_bucket(_classification_totals, classification, frame_wall_usec, work_usec)
	var step_buckets: Dictionary = _classification_by_step.get(primary_label, {})
	_accumulate_frame_bucket(step_buckets, classification, frame_wall_usec, work_usec)
	_classification_by_step[primary_label] = step_buckets
	var step_work_usec: Dictionary = snapshot.get("step_work_usec", {})
	var step_calls: Dictionary = snapshot.get("step_calls", {})
	for label_value in step_work_usec.keys():
		var label := str(label_value)
		var step_summary: Dictionary = _classification_step_work.get(label, {"calls": 0, "work_usec": 0})
		step_summary["calls"] = int(step_summary.get("calls", 0)) + int(step_calls.get(label_value, 0))
		step_summary["work_usec"] = int(step_summary.get("work_usec", 0)) + int(step_work_usec.get(label_value, 0))
		_classification_step_work[label] = step_summary


func _accumulate_frame_bucket(buckets: Dictionary, classification: String, frame_wall_usec: int, work_usec: int) -> void:
	var bucket: Dictionary = buckets.get(classification, {"frames": 0, "wall_usec": 0, "work_usec": 0})
	bucket["frames"] = int(bucket.get("frames", 0)) + 1
	bucket["wall_usec"] = int(bucket.get("wall_usec", 0)) + maxi(0, frame_wall_usec)
	bucket["work_usec"] = int(bucket.get("work_usec", 0)) + maxi(0, work_usec)
	buckets[classification] = bucket


func _capture_post_warmup_classification(scene: Node, gate: Node) -> void:
	if gate == null or not gate.has_method("get_last_closed_frame_work_snapshot"):
		return
	var snapshot: Dictionary = gate.get_last_closed_frame_work_snapshot()
	var serial := int(snapshot.get("serial", 0))
	if serial <= 0 or serial == _last_post_warmup_gate_serial:
		return
	_last_post_warmup_gate_serial = serial
	if str(snapshot.get("population", "")) != "warmup_to_playable":
		return
	_post_warmup_classified_frame_count += 1
	var frame_wall_usec := int(snapshot.get("delta_usec", 0))
	var work_usec := int(snapshot.get("primary_work_usec", 0))
	var classification := "ready_wait_poll" if work_usec < 1000 else "other"
	var phase := _get_post_warmup_phase(scene)
	var primary_label := str(snapshot.get("primary_label", "")).strip_edges()
	if primary_label == "":
		primary_label = "unattributed"
	_accumulate_frame_bucket(
		_post_warmup_classification_totals,
		classification,
		frame_wall_usec,
		work_usec
	)
	var phase_buckets: Dictionary = _post_warmup_classification_by_phase.get(phase, {})
	_accumulate_frame_bucket(phase_buckets, classification, frame_wall_usec, work_usec)
	_post_warmup_classification_by_phase[phase] = phase_buckets
	var label_buckets: Dictionary = _post_warmup_classification_by_label.get(primary_label, {})
	_accumulate_frame_bucket(label_buckets, classification, frame_wall_usec, work_usec)
	_post_warmup_classification_by_label[primary_label] = label_buckets


func _get_post_warmup_phase(scene: Node) -> String:
	if scene == null or not scene.has_method("_get_module"):
		return "handoff_or_loading_fade"
	var prologue: Object = scene.call(
		"_get_module",
		"stage1_han_miryang_prologue_presentation"
	)
	if _module_call_bool(prologue, "is_active"):
		return "stage1_han_miryang_prologue"
	var landing: Object = scene.call("_get_module", "stage_landing_intro")
	if _module_call_bool(landing, "is_active"):
		return "stage_landing_intro"
	var ball_spawn: Object = scene.call("_get_module", "stage_ball_spawn_intro")
	if (
		_module_call_bool(ball_spawn, "is_active")
		or _module_call_bool(ball_spawn, "is_overlay_active")
	):
		return "stage_ball_spawn_intro"
	var loading_renderer: Object = scene.call("_get_module", "battle_loading_screen_renderer")
	if loading_renderer != null and loading_renderer.has_method("get_completion_timing_snapshot"):
		var loading_timing: Dictionary = loading_renderer.get_completion_timing_snapshot()
		if bool(loading_timing.get("visible", false)):
			return "loading_completion_fade"
	return "handoff_or_loading_fade"


func _module_call_bool(module: Object, method_name: String) -> bool:
	return module != null and module.has_method(method_name) and bool(module.call(method_name))


func _get_mode(arguments: PackedStringArray) -> String:
	for argument_value: String in arguments:
		var argument := str(argument_value)
		if argument.begins_with("--live-gate-probe-mode="):
			var value := argument.trim_prefix("--live-gate-probe-mode=").strip_edges().to_lower()
			return "off" if value == "off" else "on"
	return "on"


func _get_stop_boundary(arguments: PackedStringArray) -> String:
	for argument_value: String in arguments:
		var argument := str(argument_value)
		if argument.begins_with("--live-gate-probe-stop="):
			var value := argument.trim_prefix("--live-gate-probe-stop=").strip_edges().to_lower()
			return "battle_playable" if value == "battle_playable" else "boot_warmup_finished"
	return "boot_warmup_finished"


func _is_scene_playable(scene: Node) -> bool:
	if scene == null or not scene.has_method("_is_mobile_touch_scene_ready"):
		return false
	return bool(scene.call("_is_mobile_touch_scene_ready"))

extends SceneTree

const Diagnostic := preload("res://scripts/core/stutter_g_loading_diagnostics.gd")
const Evaluator := preload("res://scripts/core/battle_perf_live_gate_evaluator.gd")
const ProbePacing := preload("res://tools/battle_perf_probe_pacing.gd")
const RenderBreakdown := preload("res://tools/stutter_g_render_breakdown.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const CAPACITY := 65536
# Entry loading budget (docs/entry_loading_budget.md): the runner snapshots this
# process's CPU time and read bytes at the exact confirm/warmup boundaries. The
# probe writes <name>.marker, then sleeps (no CPU, no reads) until <name>.ack.
const MARKER_HANDSHAKE_ENV := "STUTTER_G_MARKER_HANDSHAKE"
const MARKER_ACK_TIMEOUT_MSEC := 5000
const TOWER_MAP_SEED_ENV := "STUTTER_G_TOWER_MAP_SEED"
var _output := ""
var _started := 0
var _confirm := 0
var _warmup := 0
var _playable := 0
var _previous := 0
var _next_pacing_log := 0
var _frame_count := 0
var _mono := PackedInt64Array()
var _wall := PackedInt32Array()
var _phase := PackedByteArray()
var _logger: Object = null
var _render_start := 0
var _pacing := []
var _finished := false
var _render_breakdown: RefCounted = null
var _character := "smasher"
var _dwell_seconds := 1.0
var _boot_diagnostics: Dictionary = {}
var _boot_step_totals: Dictionary = {}
var _boot_group_frames: Dictionary = {}
var _last_boot_serial := 0
var _scene_phases: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_output = OS.get_environment("STUTTER_G_PROBE_OUTPUT")
	if _output.is_empty() or not OS.get_environment("APPDATA").contains("stutter_g_"):
		push_error("stutter_g_loading_probe: isolated wrapper required")
		quit(1)
		return
	if not OS.get_user_data_dir().replace("\\", "/").begins_with(
		OS.get_environment("APPDATA").replace("\\", "/") + "/"
	):
		push_error("stutter_g_loading_probe: userdata isolation failed")
		quit(1)
		return
	_mono.resize(CAPACITY)
	_wall.resize(CAPACITY)
	_phase.resize(CAPACITY)
	_started = Time.get_ticks_usec()
	if OS.get_environment("STUTTER_G_LOADING_DIAGNOSTICS") == "1":
		Diagnostic.arm()
		if OS.get_environment("STUTTER_G_RENDER_BREAKDOWN") == "1":
			_render_breakdown = RenderBreakdown.new()
			_render_breakdown.arm(root.get_viewport_rid())
		RenderingServer.frame_pre_draw.connect(_render_begin)
		RenderingServer.frame_post_draw.connect(_render_end)
	var selection: Node = root.get_node("GameSelectionState")
	if not OS.get_environment("STUTTER_G_CHARACTER").is_empty():
		_character = OS.get_environment("STUTTER_G_CHARACTER")
	if not OS.get_environment("STUTTER_G_DWELL_SECONDS").is_empty():
		_dwell_seconds = clampf(float(OS.get_environment("STUTTER_G_DWELL_SECONDS")), 0.0, 120.0)
	selection.set_character({"id": "ufo_player", "runtime_id": "smasher", "name": "한미량"})
	selection.set_stage(1)
	selection.set_league_mode("champion")
	if change_scene_to_file("res://scenes/character_select.tscn") != OK:
		await _finish("character_select_load_failed", 1)
		return
	await process_frame
	await process_frame
	var screen := current_scene
	if screen == null or not screen.has_method("_confirm_selection"):
		await _finish("character_select_owner_missing", 1)
		return
	var characters: Array = screen.get("characters")
	var selected := -1
	for index in range(characters.size()):
		if str(characters[index].get("runtime_id", "")) == _character:
			selected = index
			break
	if selected < 0:
		await _finish("requested_character_catalog_missing", 1)
		return
	screen.call("_select_index", selected)
	# Dwell includes the production menu prewarm; H compares 1, 3, and 60 seconds.
	var dwell_end := Time.get_ticks_usec() + int(_dwell_seconds * 1_000_000)
	while Time.get_ticks_usec() < dwell_end:
		await process_frame
	var idle_owner: Object = screen.get("entry_background_prewarm")
	if idle_owner != null:
		_boot_diagnostics["idle_snapshot"] = idle_owner.get_diagnostic_snapshot()
		var jobs: Array = idle_owner.get("_jobs")
		var paths: Array[String] = []
		for job in jobs:
			paths.append(str(job.get("path", "")))
		_boot_diagnostics["idle_job_paths"] = paths
		_boot_diagnostics["idle_completed_jobs"] = idle_owner.get_job_index()
	_handshake_marker("confirm")
	_confirm = Time.get_ticks_usec()
	_previous = _confirm
	process_frame.connect(_observe_frame)
	screen.call("_confirm_selection")
	# Entry budget fixture: the tower map seed picks the floor-1 opening boss, and
	# each boss loads different sheets. Confirm rolls a fresh seed
	# (GameSelectionState.request_tower_start_card_entry) and the battle reads it
	# only after the scene change, so the runner's pin lands right here.
	var pinned_seed := int(OS.get_environment(TOWER_MAP_SEED_ENV))
	if pinned_seed > 0:
		selection.call("debug_set_tower_map_seed", pinned_seed)
		_boot_diagnostics["tower_map_seed_pinned"] = pinned_seed
	if not bool(screen.get("auto_start_battle")):
		await _finish("auto_start_battle_disabled", 1)


func _render_begin() -> void:
	if _finished:
		return
	_render_start = Diagnostic.begin()
	if _render_breakdown != null:
		_render_breakdown.before_frame()


func _render_end() -> void:
	if _finished:
		return
	Diagnostic.finish(10, _render_start)
	_render_start = 0
	if _render_breakdown != null:
		_render_breakdown.after_frame()


func _observe_frame() -> void:
	if _finished:
		return
	var now := Time.get_ticks_usec()
	if _frame_count >= CAPACITY or now - _started > 600_000_000:
		_finish("timeout_or_overflow", 1)
		return
	_mono[_frame_count] = now
	_wall[_frame_count] = int(now - _previous)
	_phase[_frame_count] = 0 if _warmup == 0 else 1
	_frame_count += 1
	_previous = now
	var scene := current_scene
	var phase_name := "transition" if scene == null else str(scene.scene_file_path)
	if not _scene_phases.has(phase_name):
		_scene_phases[phase_name] = {"first_usec": now, "frames": 0, "wall_usec": 0, "fps_caps": []}
	var phase_record: Dictionary = _scene_phases[phase_name]
	phase_record["frames"] += 1
	phase_record["wall_usec"] += _wall[_frame_count - 1]
	if not phase_record["fps_caps"].has(Engine.max_fps):
		phase_record["fps_caps"].append(Engine.max_fps)
	if scene == null or not scene.has_method("_is_boot_warmup_finished"):
		return
	if Diagnostic.enabled:
		_collect_boot_classification(scene)
	if _logger == null and Diagnostic.enabled:
		var registry: Object = scene.get("gameplay_modules")
		_logger = registry.get_cached_instance("battle_perf_logger")
	if now >= _next_pacing_log:
		_next_pacing_log = now + 1_000_000
		var pacing := {
			"mono_usec": now, "fps": Engine.max_fps,
			"vsync": DisplayServer.window_get_vsync_mode(),
			"loading_active": ProbePacing.loading_is_active(scene),
		}
		if Diagnostic.enabled:
			pacing["reverse_fixture"] = OS.has_environment(
				"STUTTER_E_REV1_DISABLE_LOADING_PACING_FIXTURE"
			)
			if scene.has_method("_finish_loading_frame_pacing"):
				var pacing_owner: Object = scene.get("_loading_frame_pacing")
				if pacing_owner != null:
					pacing["owner_snapshot"] = pacing_owner.get_snapshot_for_tests()
		_pacing.append(pacing)
		# G3 off/perf legs retain only the buffered minimum boundary clock.
		if Diagnostic.enabled:
			print("[StutterG-Pacing] ", JSON.stringify(pacing))
	if _warmup == 0 and bool(scene.call("_is_boot_warmup_finished")):
		_boot_diagnostics["selected_character_type"] = str(scene.get("selected_character_type"))
		var boot_owner: Object = scene.call("_get_boot_warmup_controller")
		_boot_diagnostics["resource_script_wait_frames"] = boot_owner.get("resource_script_wait_frames")
		var registry: Object = scene.get("gameplay_modules")
		_boot_diagnostics["viper_skill_runtime_cached"] = registry.get_cached_instance("viper_skill_runtime") != null
		var active: Object = registry.get_cached_instance("active_item_runtime")
		_boot_diagnostics["active_initialized"] = active != null and str(active.get_initialization_prewarm_debug_label()) == "done"
		_boot_diagnostics["boot_texture_request_paths"] = ProjectResourceLoader.boot_texture_request_paths.keys()
		var mythic: Object = registry.get_cached_instance("mythic_item_runtime")
		if mythic != null and mythic.get("acquisition_cinematic_runtime") != null:
			_boot_diagnostics["mythic_host_build_usec"] = mythic.get("acquisition_cinematic_runtime").get("host_build_elapsed_usec")
		if str(scene.get("selected_character_type")) != _character:
			_finish("selected_character_mismatch", 1)
			return
		_warmup = now
		_handshake_marker("warmup")
		if OS.get_environment("STUTTER_G_STOP_AT_WARMUP") == "1":
			_finish("boot_warmup_finished", 0)
			return
	if scene.has_method("_is_mobile_touch_scene_ready") and bool(
		scene.call("_is_mobile_touch_scene_ready")
	):
		_playable = now
		_finish("battle_playable", 0)


func _finish(reason: String, exit_code: int) -> void:
	if _finished:
		return
	_finished = true
	_boot_diagnostics["script_requests"] = preload("res://scripts/resources/boot_script_request_queue.gd").snapshot()
	_boot_diagnostics["audio_requests"] = preload("res://scripts/resources/project_resource_loader.gd").get_boot_audio_snapshot()
	_boot_diagnostics["substeps"] = _boot_step_totals
	_boot_diagnostics["group_frames"] = _boot_group_frames
	var selected_deltas := PackedInt32Array()
	var all_deltas := PackedInt32Array()
	var lines := PackedStringArray(["mono_usec\twall_usec\tphase"])
	for index in range(_frame_count):
		all_deltas.append(_wall[index])
		if _phase[index] == 0:
			selected_deltas.append(_wall[index])
		lines.append("%d\t%d\t%d" % [_mono[index], _wall[index], _phase[index]])
	var result := {
		"schema": 1, "reason": reason, "exit": exit_code,
		"started_usec": _started, "selection_confirm_poll_usec": _confirm,
		"boot_warmup_finished_poll_usec": _warmup, "battle_playable_poll_usec": _playable,
		"poll_selection_to_warmup_ms": float(_warmup - _confirm) / 1000.0 if _warmup else null,
		"poll_selection_to_playable_ms": float(_playable - _confirm) / 1000.0 if _playable else null,
		"selection_to_warmup_frames": Evaluator.build_metrics(selected_deltas),
		"selection_to_playable_frames": Evaluator.build_metrics(all_deltas),
		"frame_count": _frame_count, "pacing": _pacing,
		"scene_phases": _scene_phases,
		"fixture": "real character_select confirm; %s champion S1; %.1f second dwell" % [_character, _dwell_seconds],
		"boot_diagnostics": _boot_diagnostics,
		"character": _character, "dwell_seconds": _dwell_seconds,
		"acceptance": "diagnostic_only", "display_server": DisplayServer.get_name(),
		"rendering_method": RenderingServer.get_current_rendering_method(),
		"rendering_driver": RenderingServer.get_current_rendering_driver_name(),
		"video_adapter_api": RenderingServer.get_video_adapter_api_version(),
	}
	var gate: Node = root.get_node_or_null("BattlePerfLiveGate")
	if gate != null and gate.is_active():
		result["live_gate"] = gate.debug_build_snapshot("stutter_g_loading_boundary")
	if _logger != null and _logger.frame_ring != null:
		_logger.frame_ring.set_active(false)
		result["ring_path"] = _logger.frame_ring.dump_to_file(_output.path_join("frames.tsv"))
	if Diagnostic.enabled:
		if _render_breakdown != null:
			result["render_breakdown"] = _render_breakdown.dump(_output)
		result["events"] = Diagnostic.dump(_output.path_join("events.tsv"))
		Diagnostic.enabled = false
	var frame_file := FileAccess.open(_output.path_join("wall_frames.tsv"), FileAccess.WRITE)
	if frame_file != null:
		frame_file.store_string("\n".join(lines) + "\n")
		frame_file.close()
	var file := FileAccess.open(_output.path_join("loading.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(result, "\t"))
		file.close()
	else:
		exit_code = 1
	print("stutter_g_loading_probe: %s reason=%s frames=%d" % [
		"ok" if exit_code == 0 else "FAILED", reason, _frame_count,
	])
	_logger = null
	if _render_breakdown != null and DisplayServer.get_name() != "headless":
		# Pixel capture is after all measured boundaries and buffered dumps.
		await create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_output.path_join("probe_boundary.png"))
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
	await process_frame
	await process_frame
	quit(exit_code)


func _handshake_marker(marker_name: String) -> void:
	if OS.get_environment(MARKER_HANDSHAKE_ENV) != "1":
		return
	# Delimits the measured window in stdout (with --verbose, the runner's
	# read-set report keeps only "Loading resource:" lines between the two).
	print("ENTRY_LOADING_WINDOW ", marker_name)
	var marker := FileAccess.open(_output.path_join(marker_name + ".marker"), FileAccess.WRITE)
	if marker == null:
		_boot_diagnostics["marker_error_" + marker_name] = FileAccess.get_open_error()
		return
	marker.store_string(str(Time.get_ticks_usec()))
	marker.close()
	var ack_path := _output.path_join(marker_name + ".ack")
	var deadline_msec := Time.get_ticks_msec() + MARKER_ACK_TIMEOUT_MSEC
	while not FileAccess.file_exists(ack_path) and Time.get_ticks_msec() < deadline_msec:
		OS.delay_msec(2)
	_boot_diagnostics["marker_ack_" + marker_name] = FileAccess.file_exists(ack_path)


func _collect_boot_classification(scene: Node) -> void:
	var registry: Object = scene.get("gameplay_modules")
	var warmup: Object = registry.get_cached_instance("battle_boot_warmup_controller") if registry != null else null
	if warmup == null:
		return
	var sample: Dictionary = warmup.get_last_frame_classification()
	var serial := int(sample.get("serial", 0))
	if serial <= _last_boot_serial:
		return
	_last_boot_serial = serial
	var calls: Dictionary = sample.get("step_calls", {})
	var work: Dictionary = sample.get("step_work_usec", {})
	var frame_work := 0
	for usec in work.values():
		frame_work += int(usec)
	_boot_diagnostics["measured_work_frames"] = int(_boot_diagnostics.get("measured_work_frames", 0)) + 1
	if frame_work < 1000:
		_boot_diagnostics["empty_work_frames"] = int(_boot_diagnostics.get("empty_work_frames", 0)) + 1
		if warmup.has_method("get_empty_frame_wait_inventory"):
			var inventory: Dictionary = warmup.get_empty_frame_wait_inventory(scene, calls)
			var transition := root.get_node_or_null("BattleTransitionPrewarm")
			if transition != null and transition.has_method("get_wait_diagnostics"):
				inventory["transition_worker"] = transition.get_wait_diagnostics()
			inventory["serial"] = serial
			inventory["step_work_usec"] = frame_work
			inventory["primary_label"] = sample.get("primary_label", "")
			if not _boot_diagnostics.has("empty_wait_inventory"):
				_boot_diagnostics["empty_wait_inventory"] = []
			_boot_diagnostics["empty_wait_inventory"].append(inventory)
	var groups: Dictionary = {}
	for label in calls:
		var total: Dictionary = _boot_step_totals.get(label, {"frames": 0, "calls": 0, "work_usec": 0})
		total["frames"] += 1
		total["calls"] += int(calls[label])
		total["work_usec"] += int(work.get(label, 0))
		_boot_step_totals[label] = total
		var group := str(label).get_slice(".", 0) + "." + str(label).get_slice(".", 1)
		groups[group] = true
	for group in groups:
		_boot_group_frames[group] = int(_boot_group_frames.get(group, 0)) + 1

extends SceneTree

const Diagnostic := preload("res://scripts/core/stutter_g_loading_diagnostics.gd")
const Evaluator := preload("res://scripts/core/battle_perf_live_gate_evaluator.gd")
const ProbePacing := preload("res://tools/battle_perf_probe_pacing.gd")
const RenderBreakdown := preload("res://tools/stutter_g_render_breakdown.gd")
const CAPACITY := 65536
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
		if str(characters[index].get("runtime_id", "")) == "smasher":
			selected = index
			break
	if selected < 0:
		await _finish("smasher_catalog_missing", 1)
		return
	screen.call("_select_index", selected)
	# Fixed one-second dwell, including the real menu prewarm. Identical in all
	# legs. This intentionally does not certify the LiveGate 60-second idle gate.
	var dwell_end := Time.get_ticks_usec() + 1_000_000
	while Time.get_ticks_usec() < dwell_end:
		await process_frame
	_confirm = Time.get_ticks_usec()
	_previous = _confirm
	process_frame.connect(_observe_frame)
	screen.call("_confirm_selection")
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
	if scene == null or not scene.has_method("_is_boot_warmup_finished"):
		return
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
		_warmup = now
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
		"fixture": "real character_select confirm; smasher champion S1; 1 second dwell",
		"acceptance": "diagnostic_only", "display_server": DisplayServer.get_name(),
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

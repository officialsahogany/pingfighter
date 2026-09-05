extends SceneTree

const EntryPrewarm := preload("res://scripts/ui/battle_entry_background_prewarm.gd")
const TIMEOUT_USEC := 600_000_000
const COMPONENT_LABELS := [
	"00.playfield_frame_total", "01.actors.total", "01b.mystic_dice_paddle",
	"02.stage1_butterfly", "03.stage1_balloon_bg", "04.stage_obstacles",
	"05.stage2_monkey_banana", "07.ball_effects", "08.power_smash",
	"08b.lingpet", "09.ball", "12.stage_overlay", "23b.runtime_perk_timers",
	"draw.frame.pillar_overlay", "draw.scene.pillar_scene", "draw.scene.post_pillar_hud",
	"physics.lingpet.prewarm_step", "physics.scoreboard_result.victory_presentation",
	"34.scoreboard_overlay", "context.build_all", "28.weather", "29.active_item_field",
	"30.mythic_item_field", "31b.stage_foreground_overlay", "35.tower_ascent_flow",
	"draw.frame.battle_scene", "draw.pillar_hud_overlay.context",
	"draw.pillar_hud_overlay.states", "draw.pillar_hud_overlay.stage_draw",
]

var _mode := "item"
var _item := "grenade"
var _pet := "maribo"
var _stage := 1
var _seconds := 120.0
var _diagnose_clear := false
var _native_window_size := false
var _retire_stage4_cache := false
var _started_usec := 0
var _output_dir := ""
var _scene: Node = null
var _registry: Object = null
var _logger: Object = null
var _result: Dictionary = {}
var _keys: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--mode="):
			_mode = argument.trim_prefix("--mode=")
		elif argument.begins_with("--item="):
			_item = argument.trim_prefix("--item=")
		elif argument.begins_with("--stage="):
			_stage = argument.trim_prefix("--stage=").to_int()
		elif argument.begins_with("--pet="):
			_pet = argument.trim_prefix("--pet=")
		elif argument.begins_with("--seconds="):
			_seconds = argument.trim_prefix("--seconds=").to_float()
		elif argument == "--diagnose-clear":
			_diagnose_clear = true
		elif argument == "--native-window-size":
			_native_window_size = true
		elif argument == "--retire-stage4-cache":
			_retire_stage4_cache = true
	_started_usec = Time.get_ticks_usec()
	_output_dir = OS.get_environment("STUTTER_F_PROBE_OUTPUT")
	_result = {"schema": 1, "mode": _mode, "item": _item, "stage": _stage}
	_result["clear_diagnostics_enabled"] = _diagnose_clear
	_result["retire_stage4_cache_diagnostic"] = _retire_stage4_cache
	if (
		_mode not in ["item", "clear", "transition", "steady"]
		or _stage < 1 or _stage > 7 or _seconds <= 0.0 or _seconds > 180.0
		or (_mode == "transition" and _stage < 2)
	):
		_finish("invalid arguments", false)
		return
	if not OS.get_environment("APPDATA").contains("stutter_f_probe_") or not (
		OS.get_user_data_dir().replace("\\", "/").begins_with(
			OS.get_environment("APPDATA").replace("\\", "/") + "/"
		)
	):
		_finish("isolated userdata wrapper required", false)
		return
	if _output_dir.is_empty() or DirAccess.make_dir_recursive_absolute(_output_dir) != OK:
		_finish("output directory unavailable", false)
		return
	Engine.max_fps = 72
	Engine.physics_ticks_per_second = 72
	var boot_stage := _stage - 1 if _mode == "transition" else _stage
	var selection: Node = root.get_node_or_null("GameSelectionState")
	if selection == null:
		_finish("selection autoload missing", false)
		return
	selection.set_character({"id": "ufo_player", "runtime_id": "smasher", "name": "한미량"})
	selection.set_league_mode("champion")
	selection.set_stage(boot_stage)
	selection.request_skip_battle_logo_once()
	var entry := EntryPrewarm.new()
	entry.update("smasher", boot_stage)
	entry.update_for_confirmed_loading("smasher", boot_stage)
	if change_scene_to_file("res://scenes/main.tscn") != OK:
		_finish("main scene load rejected", false)
		return
	while not _timed_out():
		await process_frame
		Engine.max_fps = 72
		Engine.physics_ticks_per_second = 72
		_scene = current_scene
		if _is_playable():
			break
	if not _is_playable():
		_finish("boot/playable timeout", false)
		return
	_registry = _scene.get("gameplay_modules")
	_logger = _registry.get_instance("battle_perf_logger")
	if _logger == null or not _logger.has_method("dump_frame_ring_after_battle"):
		_finish("production ring bridge absent", false)
		return
	_result["boot_playable_wall_usec"] = Time.get_ticks_usec() - _started_usec
	_result["boot_input_gate_open"] = bool(_scene.call("_is_boot_warmup_finished"))
	if not bool(_result["boot_input_gate_open"]):
		_finish("playable predicate passed while production boot input gate is closed", false)
		return
	_result["boot_tail_samples"] = _logger.samples.duplicate(true)
	print("[StutterF] playable stage=%d wall_us=%d mode=%s" % [
		boot_stage, _result["boot_playable_wall_usec"], _mode,
	])
	# Production configure_window applies 80% desktop geometry after CLI parsing.
	# Fix only this owned probe window, after the real boot/input barrier and before
	# any measured operation. The reverse option retains the original fixture.
	_result["window_before_measurement"] = [root.size.x, root.size.y]
	_result["native_window_size"] = _native_window_size
	if not _native_window_size:
		root.size = Vector2i(760, 750)
		await process_frame
		await process_frame
		_scene.call("request_battle_redraw")
		await RenderingServer.frame_post_draw
		if root.size != Vector2i(760, 750):
			_finish("760x750 measurement window unavailable", false)
			return
	_result["measurement_window"] = [root.size.x, root.size.y]
	# Pin a bounded diagnostic ring at an explicit battle boundary. Normal games
	# retain the production 2048/trigger/post-trigger defaults.
	_logger.debug_enable_frame_ring()
	_logger.ring_battle_armed = true
	_logger.frame_ring.configure(16000, 32000, 1024, 2_000_000_000, 16000)
	_logger.frame_ring.configure_component_labels(PackedStringArray(COMPONENT_LABELS))
	_logger.frame_ring.set_active(true)
	_logger.log_interval_checked = true
	_logger.log_interval_sec = 3600.0
	_logger.next_log_msec = Time.get_ticks_msec() + 3_600_000
	_logger.samples.clear()
	match _mode:
		"item":
			await _measure_item()
		"clear":
			await _measure_clear()
		"transition":
			await _measure_transition()
		"steady":
			await _measure_steady()


func _measure_item() -> void:
	var runtime: Object = _registry.get_instance("active_item_runtime")
	# Empty inventory is case setup, not the measured operation. Acquisition still
	# goes through the production grant policy; unavailable cases fail explicitly.
	_scene.set("active_item_slots", [])
	if not bool(runtime.grant_item_to_slot(_item, _scene, _registry)):
		_finish("item acquisition rejected:" + _item, false)
		return
	var round_state: Object = _registry.get_instance("round_flow_state")
	var ready_deadline := Time.get_ticks_usec() + 15_000_000
	while bool(round_state.is_waiting_for_serve()) and Time.get_ticks_usec() < ready_deadline:
		await _pulse_key(KEY_SPACE)
		await process_frame
	if bool(round_state.is_waiting_for_serve()):
		_finish("serve did not begin", false)
		return
	_logger.samples.clear()
	var leaf := "physics.items.active_runtime." + _item
	var use_started := Time.get_ticks_usec()
	await _pulse_key(KEY_1)
	# Include throw/windup follow-through, without calling an effect helper.
	await _observe_seconds(2.0)
	_result["first_use_wall_usec"] = Time.get_ticks_usec() - use_started
	_result["item_leaf"] = _logger.samples.get(leaf, {}).duplicate(true)
	_result["slots_after"] = _scene.get("active_item_slots").duplicate(true)
	if int(_result["item_leaf"].get("count", 0)) != 1:
		_finish("first-use leaf must be invoked exactly once:" + leaf, false)
		return
	_finish("first use collected", true)


func _measure_clear() -> void:
	# Feed the real recorder several live frames, then establish match point and
	# invoke the shell's production score-event owner (not a presentation helper).
	await _pulse_key(KEY_SPACE)
	await _observe_seconds(5.0)
	if _diagnose_clear:
		_result["clear_before_score"] = _clear_diagnostic_snapshot()
	var score: Object = _registry.get_instance("match_score_state")
	if score == null:
		_finish("match score owner missing", false)
		return
	score.force_score(int(score.get_win_goal()) - 1, 0)
	_logger.samples.clear()
	var event_driver: Object = _registry.get_instance("battle_scene_match_event_driver")
	var score_usec := Time.get_ticks_usec()
	event_driver.handle_score_event("player", _scene, _registry)
	if _diagnose_clear:
		_result["clear_after_score"] = _clear_diagnostic_snapshot()
	var playback: Object = _registry.get_instance("victory_highlight_playback_state")
	var end_usec := Time.get_ticks_usec() + 40_000_000
	while Time.get_ticks_usec() < end_usec:
		await process_frame
		if playback != null and bool(playback.is_active()):
			_result["highlight_active_after_score_usec"] = Time.get_ticks_usec() - score_usec
			await RenderingServer.frame_post_draw
			_result["first_capture_after_score_usec"] = Time.get_ticks_usec() - score_usec
			_result["capture"] = _save_capture("highlight_first.png")
			_result["highlight_first_state"] = playback.get_host_debug_snapshot()
			await _observe_seconds(1.0)
			await RenderingServer.frame_post_draw
			_result["highlight_one_second_capture"] = _save_capture("highlight_1sec.png")
			_result["highlight_one_second_state"] = playback.get_host_debug_snapshot()
			_finish("victory presentation collected", true)
			return
	if _diagnose_clear:
		_result["clear_timeout"] = _clear_diagnostic_snapshot()
	_finish("highlight never became active; no first-frame proof", false)


func _clear_diagnostic_snapshot() -> Dictionary:
	# Read existing owners only, outside the score-event timing interval.
	var recorder: Object = _registry.get_instance("victory_highlight_recorder")
	var score: Object = _registry.get_instance("match_score_state")
	var round_state: Object = _registry.get_instance("round_flow_state")
	var times: Array = recorder.get_visual_times_for_tests() if recorder != null else []
	var now_sec := Time.get_ticks_usec() / 1_000_000.0
	return {
		"boot_input_gate_open": bool(_scene.call("_is_boot_warmup_finished")),
		"ball_active": bool(_scene.get("ball_active")),
		"waiting_for_serve": bool(round_state.is_waiting_for_serve()) if round_state != null else false,
		"score": score.get_snapshot() if score != null else {},
		"recorder": recorder.get_debug_snapshot() if recorder != null else {},
		"last_visual_age_sec": now_sec - float(times[-1]) if not times.is_empty() else -1.0,
		"recent_visual_count": times.filter(func(value: float) -> bool: return value >= now_sec - 1.5).size(),
	}


func _measure_transition() -> void:
	var driver: Object = _registry.get_instance("battle_scene_match_event_driver")
	var companion: Object = _registry.get_instance("lingpet_egg_runtime")
	if not bool(companion.debug_grant_and_activate_pet(_pet, _scene, false, "", "", _registry)):
		_finish("real companion fixture activation rejected:" + _pet, false)
		return
	_result["companion_fixture"] = _pet
	_result["companion_active_before_transition"] = bool(companion.is_companion_active(_pet))
	_logger.samples.clear()
	var transition_start := Time.get_ticks_usec()
	# This is the same transition entry called by the tower flow. It retains all
	# staged loading steps, assets, final reveal and intro readiness checks.
	if not bool(driver.begin_tower_boss_transition(_scene, _registry, {"stage": _stage})):
		_finish("tower transition rejected", false)
		return
	while not _timed_out():
		await process_frame
		if not bool(driver.is_stage_transition_loading_active()) and _is_playable():
			break
	if _timed_out():
		_finish("transition timeout", false)
		return
	_result["transition_wall_usec"] = Time.get_ticks_usec() - transition_start
	_result["transition_samples"] = _logger.samples.duplicate(true)
	_result["transition_ring"] = _logger.frame_ring.dump_to_file(_output_dir.path_join("transition_frames.tsv"))
	_logger.samples.clear()
	_logger.frame_ring.reset()
	await _observe_seconds(5.0)
	_result["capture"] = _save_capture("entry_5sec.png")
	_finish("entry first five seconds collected", true)


func _measure_steady() -> void:
	var end_usec := Time.get_ticks_usec() + int(_seconds * 1_000_000.0)
	var round_state: Object = _registry.get_instance("round_flow_state")
	var score: Object = _registry.get_instance("match_score_state")
	var serve_pulses := 0
	while Time.get_ticks_usec() < end_usec:
		if bool(round_state.is_waiting_for_serve()):
			await _pulse_key(KEY_SPACE)
			serve_pulses += 1
		# Repeated rallies are diagnostic stimulus; avoid ending the match. Do not
		# certify this controlled no-loadout fixture as user-play acceptance.
		if score != null and (int(score.player_score) >= 3 or int(score.boss_score) >= 3):
			score.force_score(0, 0)
		await process_frame
	_result["duration_sec"] = _seconds
	_result["serve_pulses"] = serve_pulses
	_result["fixture"] = "smasher default loadout repeated serve; score reset before match end"
	_finish("steady diagnostic collected", true)


func _observe_seconds(seconds: float) -> void:
	var until_usec := Time.get_ticks_usec() + int(seconds * 1_000_000.0)
	while Time.get_ticks_usec() < until_usec:
		await process_frame


func _pulse_key(keycode: Key) -> void:
	var pressed := InputEventKey.new()
	pressed.keycode = keycode
	pressed.pressed = true
	_keys[keycode] = true
	Input.parse_input_event(pressed)
	await physics_frame
	await process_frame
	var released := InputEventKey.new()
	released.keycode = keycode
	released.pressed = false
	Input.parse_input_event(released)
	_keys.erase(keycode)
	await physics_frame


func _is_playable() -> bool:
	return _scene != null and _scene.has_method("_is_mobile_touch_scene_ready") and bool(
		_scene.call("_is_mobile_touch_scene_ready")
	)


func _timed_out() -> bool:
	return Time.get_ticks_usec() - _started_usec > TIMEOUT_USEC


func _save_capture(file_name: String) -> Dictionary:
	var capture := root.get_texture().get_image()
	if capture == null or capture.is_empty():
		return {"captured": false}
	var size := capture.get_size()
	var path := _output_dir.path_join(file_name)
	return {
		"captured": capture.save_png(path) == OK, "path": path,
		"size": [size.x, size.y], "exact_760x750": size == Vector2i(760, 750),
	}


func _finish(reason: String, accepted: bool) -> void:
	for keycode: int in _keys:
		var released := InputEventKey.new()
		released.keycode = keycode
		released.pressed = false
		Input.parse_input_event(released)
	_result["reason"] = reason
	_result["collected"] = accepted
	_result["wall_usec"] = Time.get_ticks_usec() - _started_usec
	if _logger != null:
		_result["samples"] = _logger.samples.duplicate(true)
		if _logger.frame_ring != null:
			_logger.frame_ring.set_active(false)
			_result["ring"] = _logger.frame_ring.dump_to_file(_output_dir.path_join("frames.tsv"))
			_result["ring_summary"] = _logger.frame_ring.build_doubling_tick_summary()
	if accepted and not _result.has("capture"):
		# Capture after measured samples/ring are frozen; PNG I/O is not gameplay.
		_result["capture"] = _save_capture("final.png")
	if accepted and (
		not bool(_result.get("capture", {}).get("captured", false))
		or (not _native_window_size and not bool(_result["capture"].get("exact_760x750", false)))
	):
		accepted = false
		reason = "required measurement capture unavailable or wrong size"
		_result["reason"] = reason
		_result["collected"] = false
	if not _output_dir.is_empty():
		var file := FileAccess.open(_output_dir.path_join("battle.json"), FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(_result, "\t"))
			file.close()
	print("[StutterF] mode=%s stage=%d item=%s collected=%s reason=%s" % [
		_mode, _stage, _item, accepted, reason,
	])
	if accepted:
		print("stutter_f_battle_perf_probe: ok")
	else:
		push_error("stutter_f_battle_perf_probe: " + reason)
	call_deferred("_shutdown_probe", 0 if accepted else 1)


func _shutdown_probe(exit_code: int) -> void:
	# Release the real shell through its teardown owner before the SceneTree exits.
	# Keeping the registry in this probe until process shutdown retains resources.
	var retirement := _prepare_retirement_diagnostic()
	var background_ref: WeakRef = retirement.get("background_ref", null)
	retirement.erase("background_ref")
	_logger = null
	_registry = null
	_scene = null
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
	await process_frame
	await process_frame
	retirement["background_alive_after_scene_teardown"] = (
		background_ref != null and background_ref.get_ref() != null
	)
	if not _output_dir.is_empty():
		var file := FileAccess.open(_output_dir.path_join("retirement.json"), FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(retirement, "\t"))
			file.close()
	quit(exit_code)


func _prepare_retirement_diagnostic() -> Dictionary:
	# Runs only after measured samples/captures are frozen. The opt-in reset is a
	# causal diagnostic, never a production teardown fix or performance acceptance.
	var background: Object = _registry.get_cached_instance("stage4_pillar_background") if _registry != null else null
	var result := {"cache_reset_diagnostic": _retire_stage4_cache, "background_present": background != null}
	if background == null:
		return result
	var deps: Dictionary = background.get("last_stage4_deps")
	var self_keys: Array[String] = []
	for key: String in deps:
		if is_same(deps[key], background):
			self_keys.append(key)
	result["self_reference_keys"] = self_keys
	result["cached_dependency_count"] = deps.size()
	result["background_ref"] = weakref(background)
	if _retire_stage4_cache:
		background.reset()
	return result

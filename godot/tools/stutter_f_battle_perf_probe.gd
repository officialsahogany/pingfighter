extends SceneTree

const ThrowPolicy := preload("res://scripts/items/active_item_throw_policy.gd")
const EventTrace := preload("res://scripts/core/battle_perf_event_trace.gd")
const S57TraceProfile := preload("res://tools/stutter_s57_trace_profile.gd")
const TIMEOUT_USEC := 600_000_000

class BootInputGuard extends Node:
	var block_input := true
	var event_classes: Dictionary = {}

	func _input(event: InputEvent) -> void:
		var kind := event.get_class()
		event_classes[kind] = int(event_classes.get(kind, 0)) + 1
		if block_input:
			get_viewport().set_input_as_handled()


class PhysicsAction extends Node:
	var callback: Callable
	var done := false
	func _physics_process(_delta: float) -> void:
		set_physics_process(false)
		callback.call()
		done = true

const COMPONENT_LABELS := [
	"context.scene",
	"context.deps",
	"context.actor",
	"context.build_all",
	"01.actors.total",
	"process.frame.intro",
	"process.intro.parallel_prewarm",
	"process.intro.parallel_prewarm.harvest",
	"process.intro.parallel_prewarm.result",
	"process.intro.parallel_prewarm.overflow",
	"actors.stage2.playfield",
	"actors.stage3.playfield",
	"04.stage_obstacles",
	"05.stage2_monkey_banana",
	"06.timer_stack_begin",
	"07.ball_effects",
	"08.power_smash",
	"08b.lingpet",
	"09.ball",
	"09a.void_phantom",
	"actors.stage2.player",
	"actors.stage3.player",
	"12.stage_overlay",
	"physics.player_control.build_deps",
	"physics.player_control.apply",
	"ball.update.motion_step",
	"ball.update.motion_apply",
	"ball.update.frame_context",
	"ball.update.stage_collision",
	"ball.update.effects",
	"stage1.pillar_ui.gauge_orb",
	"stage1.pillar_ui.player_dash",
	"stage1.pillar_ui.boss_dash",
	"scoreboard.overlay.shadow",
	"scoreboard.overlay.score_panel",
	"scoreboard.overlay.header",
	"scoreboard.overlay.footer",
	"stage3.playfield.stadium",
	"23b.runtime_perk_timers",
	"stage2.pillar.background",
	"stage2.pillar.hud",
	"stage2.pillar.active_item_hud",
	"stage3.playfield.kuromi",
	"27.impact_combo",
	"28.weather",
	"29.active_item_field",
	"29b.victory_loot_boxes",
	"30.mythic_item_field",
	"31.timer_stack_end",
	"31b.stage_foreground_overlay",
	"32.skill_banners",
	"33.active_item_pickup",
	"34.scoreboard_overlay",
	"35.tower_ascent_flow",
	"00.playfield_frame_total",
	"physics.update_driver.lookup",
	"physics.update_driver.total",
	"physics.update_driver.build_callbacks",
	"physics.update_driver.scoreboard_result",
	"physics.update_driver.build_deps",
	"physics.update_driver.flow_update",
	"process.scoreboard_visuals",
	"process.reset_ball.callback.ball_driver",
	"process.reset_ball.callback.boss_health",
	"physics.callback.player_control",
	"physics.callback.weather",
	"physics.callback.mythic_items",
	"physics.callback.active_items",
	"physics.callback.runtime_perk_resume",
	"physics.callback.boss_ai",
	"physics.callback.viper_wall_leap_observe",
	"physics.callback.lingpet.update",
	"physics.callback.lingpet.save",
	"physics.callback.lingpet",
	"physics.callback.serve_ball",
	"physics.callback.ball",
	"physics.effects.consume_boss_health_defeat",
	"physics.callback.effects",
	"physics.callback.scoreboard",
	"draw.frame.battle_scene",
	"draw.scene.pillar_scene",
	"draw.scene.post_pillar_hud",
	"physics.lingpet.prewarm_step",
	"physics.scoreboard_result.victory_presentation",
	"actors.lookup_renderer",
	"actors.renderer_draw",
	"draw.pillar_overlay.hud",
	"stage1.pillar.ui_renderer",
	"stage1.pillar.post_active_hud",
	"stage1.pillar.gold_hud",
	"stage1.pillar_ui.skill_orbs",
	"physics.player_control.build_config",
	"physics.player_control.controller",
	"physics.ball.build_context",
	"physics.ball.controller",
	"physics.ball.apply_and_events",
	"stage1.pillar_ui.layout",
	"stage1.pillar_ui.skill_context",
	"stage1.pillar_ui.skill_underlay",
	"stage1.pillar_ui.sensor",
	"stage1.pillar_ui.commando_selector",
	"stage1.pillar_ui.combo",
	"physics.lingpet.contact.release_control",
	"physics.lingpet.contact.bounce",
	"physics.lingpet.contact.audio",
	"physics.lingpet.contact.gauge",
	"diagnostic.logger.boundary",
	"diagnostic.logger.gap",
	"diagnostic.logger.spikes",
	"diagnostic.logger.spike_window",
	"diagnostic.logger.physics",
	"diagnostic.logger.samples",
	"diagnostic.logger.total",
	"diagnostic.logger.gap.hot",
	"diagnostic.logger.gap.nodes",
	"diagnostic.logger.gap.display",
	"diagnostic.logger.gap.counters",
	"diagnostic.logger.display",
	"diagnostic.logger.display.refresh",
	"diagnostic.logger.display.cap",
	"diagnostic.logger.display.settings",
	"diagnostic.logger.display.metadata",
	"diagnostic.logger.display.adapter",
	"input.shell.controller_lookup",
	"input.shell.dispatch",
	"input.shell.total",
	"stage1.pillar_ui.cluster_bounds",
	"stage1.pillar_ui.boost_begin",
	"stage1.pillar_ui.boost_end",
	"stage1.pillar_ui.firearm_hide",
]

const DEBUG_PROBE_MODULE_KEYS := [
	"battle_scene_overlay_input_controller", "battle_scene_modal_gate_controller",
	"character_debug_picker", "active_item_runtime", "mythic_item_runtime",
	"runtime_perk_debug_picker", "stage_debug_picker", "weather_debug_picker",
	"lingpet_debug_picker",
]

var _mode := "item"
var _m3_arm := ""
var _m3_source_log := ""
var _m3_source_row_sha256 := ""
var _m3_fixture: Object = null
var _ember_rules_fixture := false
var _p1_checkpoint_context := false
var _item := "grenade"
var _pet := "maribo"
var _stage := 1
var _seconds := 120.0
var _diagnose_clear := false
var _native_window_size := false
var _retire_stage4_cache := false
var _canonical := false
var _canonical_ring := false
var _samples_only := false
var _started_usec := 0
var _output_dir := ""
var _scene: Node = null
var _registry: Object = null
var _logger: Object = null
var _result: Dictionary = {}
var _keys: Dictionary = {}
var _boot_input_guard: BootInputGuard = null
var _boot_input_probe_injected := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if OS.get_environment("STUTTER_F5_BOOT_PHASE_DIAGNOSTICS") == "1":
		preload("res://scripts/core/stutter_f_boot_phase_diagnostics.gd").arm()
	if not await preload("res://tools/stutter_f_probe_priority.gd").wait_for_wrapper(self):
		push_error("stutter_f_battle_perf_probe: wrapper priority verification missing")
		quit(1)
		return
	# F7 launches this same script through editor/run/main_run_args. A second
	# named SceneTree subclass retained the probe's dependency graph when the
	# standard warning scanner reloaded both scripts; keep one execution owner.
	var editor_case := OS.get_environment("STUTTER_F_EDITOR_CASE")
	if not editor_case.is_empty():
		var control: Variant = JSON.parse_string(FileAccess.get_file_as_string(editor_case))
		_mode = "steady"
		_canonical = true
		_stage = -1
		if control is Dictionary:
			_stage = int(control.get("stage", -1))
			_seconds = float(control.get("seconds", 120.0))
			OS.set_environment("STUTTER_F_PROBE_OUTPUT", str(control.get("output", "")))
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--mode="):
			_mode = argument.trim_prefix("--mode=")
		elif argument.begins_with("--m3-arm="):
			_m3_arm = argument.trim_prefix("--m3-arm=")
		elif argument.begins_with("--m3-source-log="):
			_m3_source_log = argument.trim_prefix("--m3-source-log=")
		elif argument.begins_with("--m3-source-row-sha256="):
			_m3_source_row_sha256 = argument.trim_prefix("--m3-source-row-sha256=")
		elif argument == "--ember-rules":
			_ember_rules_fixture = true
		elif argument == "--p1-checkpoint-context":
			_p1_checkpoint_context = true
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
		elif argument == "--canonical":
			_canonical = true
		elif argument == "--canonical-ring":
			_canonical_ring = true
		elif argument == "--samples-only":
			_samples_only = true
	_started_usec = Time.get_ticks_usec()
	_output_dir = OS.get_environment("STUTTER_F_PROBE_OUTPUT")
	_result = {"schema": 1, "mode": _mode, "item": _item, "stage": _stage}
	_result["samples_only"] = _samples_only
	_result["repair_reverse_flags"] = {
		"callback_query": OS.get_environment("STUTTER_S57_CALLBACK_QUERY_REVERSE"),
		"logger": OS.get_environment("STUTTER_F_REV4_LOGGER_REVERSE"),
		"input": OS.get_environment("STUTTER_F_REV4_INPUT_ENTRY_REVERSE"),
		"overflow": OS.get_environment("STUTTER_F_REV4_OVERFLOW_ENTRY_REVERSE"),
		"restart_all_deps": "1" if OS.get_environment("STUTTER_F5_RESTART_ALL_DEPS") == "1" else "0",
	}
	_result["debug_boot_reverse"] = OS.get_environment("STUTTER_F5_DEBUG_BOOT_REVERSE") == "1"
	_result["f6_reverse_flags"] = {
		"frame": OS.get_environment("STUTTER_F6_FRAME_COLD_REVERSE") == "1",
		"intro": OS.get_environment("STUTTER_F6_INTRO_COLD_REVERSE") == "1",
		"resource": OS.get_environment("STUTTER_F6_RESOURCE_EARLY_REVERSE") == "1",
	}
	_result["restart_lookup_diagnostics"] = OS.get_environment("STUTTER_F5_RESTART_LOOKUPS") == "1"
	_result["samples_only"] = _samples_only
	_result["editor_observer_only"] = not editor_case.is_empty()
	_result["clear_diagnostics_enabled"] = _diagnose_clear
	_result["retire_stage4_cache_diagnostic"] = _retire_stage4_cache
	if (
		_mode not in ["item", "clear", "transition", "steady", "serve_guard", "companion_contact", "round_restart", "debug"]
		or _stage < 1 or _stage > 7 or _seconds <= 0.0 or _seconds > 180.0
		or (_mode == "transition" and _stage < 2)
		or (_canonical and _mode != "steady")
		or (_samples_only and (_canonical or _canonical_ring))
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
	# The production shell creates its input controller before the controller's
	# boot gate rejects an event. Incidental OS input must not secretly prewarm a
	# BEFORE fixture. This probe-only guard is removed before measured input.
	_boot_input_guard = BootInputGuard.new()
	_boot_input_guard.block_input = OS.get_environment("STUTTER_F_BOOT_INPUT_GUARD_REVERSE") != "1"
	root.add_child(_boot_input_guard)
	var boot_stage := _stage - 1 if _mode == "transition" else _stage
	var selection: Node = root.get_node_or_null("GameSelectionState")
	if selection == null:
		_finish("selection autoload missing", false)
		return
	selection.set_character({"id": "ufo_player", "runtime_id": "smasher", "name": "한미량"})
	selection.set_league_mode("champion")
	selection.set_stage(boot_stage)
	selection.request_skip_battle_logo_once()
	# The editor's debugger can send SceneTree messages while this large graph's
	# static initializers run. Load it after our deferred SceneTree entry exists.
	var entry_script: Script = load("res://scripts/ui/battle_entry_background_prewarm.gd")
	var entry: Object = entry_script.new()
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
		if not _boot_input_probe_injected and OS.get_environment("STUTTER_F_BOOT_INPUT_GUARD_PROBE") == "1" and _scene != null:
			if _scene.has_method("_is_boot_warmup_finished") and not bool(_scene.call("_is_boot_warmup_finished")):
				var boot_registry: Object = _scene.get("gameplay_modules")
				_result["injected_boot_input_cache_before"] = boot_registry.get_cached_instance("battle_scene_input_controller") != null
				var motion := InputEventMouseMotion.new()
				motion.position = Vector2(380, 375)
				motion.relative = Vector2.ONE
				Input.parse_input_event(motion)
				_boot_input_probe_injected = true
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
	var frame_preparation: Object = _scene.get("_boot_frame_preparation")
	_result["boot_frame_preparation"] = {
		"finished": frame_preparation.finished,
		"requested": frame_preparation.requested.keys(),
		"completed": frame_preparation.completed.keys(),
	}
	_result["boot_phase_diagnostics"] = preload("res://scripts/core/stutter_f_boot_phase_diagnostics.gd").snapshot()
	if bool(_result["boot_phase_diagnostics"]["enabled"]):
		_result["boot_script_queue_diagnostics"] = preload("res://scripts/resources/boot_script_request_queue.gd").snapshot()
	_result["boot_input_gate_open"] = bool(_scene.call("_is_boot_warmup_finished"))
	if not bool(_result["boot_input_gate_open"]):
		_finish("playable predicate passed while production boot input gate is closed", false)
		return
	if _mode == "debug":
		_result["debug_cache_at_playable"] = _debug_cache_snapshot()
		_result["debug_assets_at_playable"] = _debug_asset_snapshot()
	_result["boot_tail_samples"] = _logger.samples.duplicate(true)
	_result["display_metadata_at_playable"] = _logger.get_display_metadata_status()
	if not _display_boot_contract_holds(_result["display_metadata_at_playable"]):
		_finish("display metadata must be captured once in production boot with zero periodic queries", false)
		return
	var input_cache: Dictionary = {}
	for key in ["battle_scene_input_controller", "battle_scene_overlay_input_controller", "battle_scene_intro_input_controller", "commando_input_reader"]:
		input_cache[key] = _registry.get_cached_instance(key) != null
	_result["input_modules_cached_at_playable"] = input_cache
	print("[StutterF] playable stage=%d wall_us=%d mode=%s" % [
		boot_stage, _result["boot_playable_wall_usec"], _mode,
	])
	# Production configure_window applies 80% desktop geometry after CLI parsing.
	# Fix only this owned probe window, after the real boot/input barrier and before
	# any measured operation. The reverse option retains the original fixture.
	_result["window_before_measurement"] = [root.size.x, root.size.y]
	_result["native_window_size"] = _native_window_size
	if not OS.get_environment("STUTTER_M1_DISPLAY_PROFILE").is_empty():
		var display_contract: Dictionary = await preload("res://tools/stutter_m1_display_profile.gd").apply(self, _scene)
		_result["m1_display"] = display_contract
		if not bool(display_contract.get("ok", false)):
			_finish("M1 display contract failed: " + str(display_contract.get("reason", "unknown")), false)
			return
	elif not _native_window_size:
		root.size = Vector2i(760, 750)
		await process_frame
		await process_frame
		_scene.call("request_battle_redraw")
		await RenderingServer.frame_post_draw
		if root.size != Vector2i(760, 750):
			_finish("760x750 measurement window unavailable", false)
			return
	_result["measurement_window"] = [root.size.x, root.size.y]
	if not OS.get_environment("STUTTER_M1_DISPLAY_PROFILE").is_empty():
		_result["m1_loadout_before"] = {
			"entries": _logger.loadout_entry_count,
			"capture_usec": _logger.last_loadout_capture_usec,
			"print_usec": _logger.last_loadout_print_usec,
			"snapshot": _logger.last_loadout_snapshot.duplicate(true),
		}
		if _logger.loadout_entry_count != 1 or not bool(_logger.last_loadout_snapshot.get("complete", false)):
			_finish("M1 entry snapshot missing, incomplete, or repeated before steady battle", false)
			return
	var input_cache_before_measurement: Dictionary = {}
	for key in input_cache:
		input_cache_before_measurement[key] = _registry.get_cached_instance(key) != null
	_result["input_modules_cached_before_measurement"] = input_cache_before_measurement
	var input_samples_before_measurement: Dictionary = {}
	for label in ["input.shell.controller_lookup", "input.shell.dispatch", "input.shell.total"]:
		input_samples_before_measurement[label] = _logger.samples.get(label, {}).duplicate(true)
	_result["input_samples_before_measurement"] = input_samples_before_measurement
	_release_boot_input_guard()
	if OS.get_environment("STUTTER_F_REV4_INPUT_ENTRY_REVERSE") == "1":
		for cached: bool in input_cache_before_measurement.values():
			if cached:
				_finish("cold input fixture was prewarmed before the measurement boundary", false)
				return
	if _p1_checkpoint_context:
		if _mode != "steady" or _stage != 7 or _m3_arm != "O" or _ember_rules_fixture:
			_finish("P1 checkpoint context requires S7 steady O without alternate rules fixture", false)
			return
		var context := preload("res://tools/stutter_f_ember_rules_fixture.gd").prepare_checkpoint_context(_registry, _scene, _output_dir)
		_result["p1_checkpoint_context"] = context
		if not bool(context.get("ok", false)):
			_finish("P1 context rejected: " + str(context.get("reason", "")), false)
			return
	if _ember_rules_fixture:
		if not preload("res://tools/stutter_f_ember_rules_fixture.gd").prepare(_registry, _scene):
			_finish("ember rules fixture did not enter tower battle", false)
			return
		_result["ember_rules_fixture"] = true
		_result["ember_entry_rules"] = _registry.get_instance("match_score_state").get_snapshot()
		_result["ember_rearm_count"] = 0
	if not _m3_arm.is_empty():
		if _mode != "steady" or _stage != 7:
			_finish("M3 requires the S7 steady production path", false)
			return
		_m3_fixture = preload("res://tools/stutter_m3_loadout_fixture.gd").new()
		if not _m3_fixture.install(_scene, _registry, _m3_arm, _m3_source_log, _m3_source_row_sha256):
			_finish("M3 loadout injection rejected", false)
			return
		# These polls are confined to entry preparation, never measured ticks.
		while not bool(_m3_fixture.guardian.prewarm_current_companion_runtime_step(_scene)):
			if _timed_out():
				_finish("M3 guardian prewarm timed out", false)
				return
			await process_frame
		await _observe_seconds(3.0)
		if OS.get_environment("STUTTER_M3_REVERSE_STOWED") == "1":
			_m3_fixture.guardian.call("_set_guardian_stowed", true, _scene, _registry, true)
			_result["m3_reverse_stowed"] = true
		print("[M3-Loadout] ", JSON.stringify(_m3_fixture.result))
		_m3_fixture.begin_observation()
		_logger.reset_content_window()
	if _p1_checkpoint_context:
		var entry_gate: Object = _registry.get_instance("tower_ascent_flow_owner").combat_checkpoint_gate
		while not preload("res://tools/stutter_f_ember_rules_fixture.gd").checkpoint_can_advance(entry_gate):
			if _timed_out() or not str(entry_gate.failure_reason).is_empty():
				_finish("P1 entry checkpoint did not become durable", false)
				return
			await process_frame
	# Pin a bounded diagnostic ring at an explicit battle boundary. Normal games
	# retain the production 2048/trigger/post-trigger defaults.
	if (not _canonical and not _samples_only) or _canonical_ring:
		_logger.debug_enable_frame_ring()
		_logger.ring_battle_armed = true
		_logger.frame_ring.configure(16000, 32000, 131072, 2_000_000_000, 16000)
		var labels := PackedStringArray(COMPONENT_LABELS)
		if _stage >= 5 and _stage <= 7:
			labels = S57TraceProfile.build(_stage, COMPONENT_LABELS)
			_result["s57_trace_profile"] = "stage_detail_v1"
			if _mode == "transition":
				var prewarm_owner: Object = _registry.get_cached_instance("battle_boot_resource_prewarm_controller")
				if prewarm_owner == null:
					_finish("entry trace requires an already-created production prewarm owner", false)
					return
				labels = S57TraceProfile.build_entry(_stage, COMPONENT_LABELS, prewarm_owner)
				_result["s57_trace_profile"] = "entry_followup_detail_v2"
		_logger.frame_ring.configure_component_labels(labels)
		_logger.frame_ring.set_active(true)
		EventTrace.attach(Callable(_logger.frame_ring, "mark_event"))
	_logger.log_interval_checked = true
	_logger.log_interval_sec = 3600.0
	_logger.next_log_msec = Time.get_ticks_msec() + 3_600_000
	_logger.samples.clear()
	if _samples_only:
		_logger.debug_enable_frame_ring(false)
		_result["measurement_flags"] = ["battle_perf_log", "battle_perf_samples"]
	if _canonical:
		if not _canonical_ring:
			_logger.debug_enable_frame_ring(false)
		_logger.log_interval_sec = 2.0
		_logger.next_log_msec = Time.get_ticks_msec() + 2000
		_result["canonical_windows"] = true
		_result["canonical_ring"] = _canonical_ring
		_result["measurement_begin_usec"] = Time.get_ticks_usec()
		_result["measurement_begin_unix_msec"] = int(Time.get_unix_time_from_system() * 1000.0)
		if _canonical_ring:
			_result["first_ring_interval_partial"] = _logger.frame_ring.begin_capture_interval()
		_result["measurement_flags"] = ["battle_perf_log", "battle_perf_samples"]
		print("[StutterF-CanonicalBegin] stage=%d duration_sec=%.3f" % [_stage, _seconds])
		_result["canonical_begin_print_usec"] = Time.get_ticks_usec() - int(_result["measurement_begin_usec"])
	match _mode:
		"item":
			await _measure_item()
		"clear":
			await _measure_clear()
		"serve_guard":
			await _measure_serve_guard()
		"transition":
			await _measure_transition()
		"companion_contact":
			await _measure_companion_contact()
		"steady":
			await _measure_steady()
		"round_restart":
			await _measure_round_restart()
		"debug":
			await _measure_debug_menus()


func _debug_registry_cache_snapshot() -> Dictionary:
	# Probe-only observation surrounds the timed synchronous input dispatch.
	# Include every registry path, including consumers outside the menu key list.
	var cache: Object = _registry.get("cache")
	var instances: Dictionary = cache.get("instance_cache")
	var scripts: Dictionary = cache.get("script_cache")
	return {"instances": instances.keys(), "scripts": scripts.keys()}


func _debug_cache_snapshot() -> Dictionary:
	var snapshot: Dictionary = {}
	for key: String in DEBUG_PROBE_MODULE_KEYS:
		snapshot[key] = _registry.get_cached_instance(key) != null
	return snapshot


func _debug_asset_snapshot() -> Dictionary:
	var perk: Object = _registry.get_cached_instance("runtime_perk_debug_picker")
	var pet: Object = _registry.get_cached_instance("lingpet_debug_picker")
	return {
		"perk_text_ready": perk != null and bool(perk.get("_text_prewarmed")),
		"pet_cards_ready": pet != null and bool(pet.get("_assets_prewarmed")),
	}


func _debug_menu_open(menu: String) -> bool:
	var overlay_input: Object = _registry.get_cached_instance("battle_scene_overlay_input_controller")
	var shortcut_router: Object = overlay_input.get("_debug_menu_shortcut_router") if overlay_input != null else null
	var switcher: Object = shortcut_router.get("_debug_menu_switcher") if shortcut_router != null else null
	return switcher != null and bool(switcher._is_debug_menu_open(menu, Callable(_registry, "get_instance")))


func _measure_debug_menus() -> void:
	var routes := [
		{"menu": "character_picker", "key": KEY_F1, "label": "F1"},
		{"menu": "item_spawn", "key": KEY_F2, "label": "F2"},
		{"menu": "item_management", "key": KEY_F3, "label": "F3"},
		{"menu": "perk_picker", "key": KEY_F4, "label": "F4"},
		{"menu": "stage_picker", "key": KEY_F5, "label": "F5"},
		{"menu": "weather_picker", "key": KEY_F6, "label": "F6"},
		{"menu": "lingpet_picker", "key": KEY_F7, "label": "F7"},
	]
	var cache_at_playable: Dictionary = _result["debug_cache_at_playable"]
	var assets_at_playable: Dictionary = _result["debug_assets_at_playable"]
	var prepared := not cache_at_playable.values().has(false) and not assets_at_playable.values().has(false)
	var functional := true
	_result["debug_input_delivery"] = "Input.parse_input_event + Input.flush_buffered_events; production shell dispatch counted"
	_result["debug_excluded_key"] = "F9 is owned by pre-intro force-stage-clear before the legacy ball-speed shortcut"
	var rows: Array[Dictionary] = []
	var character_before: String = str(_scene.get("selected_character_type"))
	var stage_before: int = int(_scene.get("current_stage"))
	for route: Dictionary in routes:
		for repetition in range(2):
			var before := _debug_cache_snapshot()
			_logger.samples.clear()
			await _pulse_key(int(route["key"]) as Key)
			var after := _debug_cache_snapshot()
			var cold: Array[String] = []
			for key: String in after:
				if bool(after[key]) and not bool(before[key]):
					cold.append(key)
			var input_rows: Array = _result.get("input_dispatch_samples", [])
			var pressed: Dictionary = input_rows.back() if not input_rows.is_empty() else {}
			var opened := _debug_menu_open(str(route["menu"]))
			var row: Dictionary = {"menu": route["menu"], "key": route["label"],
				"repetition": repetition + 1, "opened": opened, "cold_modules": cold,
				"press_usec": int(pressed.get("elapsed_usec", -1)),
				"dispatch_cold_instances": pressed.get("cold_instances", []),
				"dispatch_cold_scripts": pressed.get("cold_scripts", []),
				"shell_dispatch_delta": int(pressed.get("shell_dispatch_delta", 0)),
				"samples": _logger.samples.duplicate(true), "cache_before": before,
				"cache_after": after, "assets_after": _debug_asset_snapshot()}
			functional = functional and opened and int(row["shell_dispatch_delta"]) > 0
			if repetition == 0:
				await RenderingServer.frame_post_draw
				row["capture"] = _save_capture("debug_%s_first.png" % str(route["label"]))
				functional = functional and bool(row["capture"].get("captured", false)) and bool(row["capture"].get("exact_760x750", false))
			await _pulse_key(int(route["key"]) as Key)
			row["same_key_closed"] = not _debug_menu_open(str(route["menu"]))
			functional = functional and bool(row["same_key_closed"])
			rows.append(row)
			await _observe_seconds(0.1)
	await _pulse_key(KEY_F5)
	await _pulse_key(KEY_F6)
	var direct_switch := not _debug_menu_open("stage_picker") and _debug_menu_open("weather_picker")
	await _pulse_key(KEY_F6)
	_result["debug_rows"] = rows
	_result["debug_loading_prepared"] = prepared
	_result["debug_functional"] = functional
	_result["debug_direct_switch"] = direct_switch
	_result["debug_selection_unchanged"] = character_before == str(_scene.get("selected_character_type")) and stage_before == int(_scene.get("current_stage"))
	_result["fixture"] = "real F1/F2/F3/F4/F5/F6/F7 input: first/repeat open, same-key close, direct F5-to-F6 switch; no grant/selection"
	var no_cold := true
	for row: Dictionary in rows:
		no_cold = no_cold and (row["cold_modules"] as Array).is_empty()
		no_cold = no_cold and (row["dispatch_cold_instances"] as Array).is_empty() and (row["dispatch_cold_scripts"] as Array).is_empty()
	_result["debug_no_cold_open"] = no_cold
	_finish("debug menus collected; loading readiness and cold-open contract", prepared and functional and direct_switch and no_cold and bool(_result["debug_selection_unchanged"]))


func _measure_round_restart() -> void:
	var required := [
		"battle_scene_match_event_driver", "battle_scene_match_flow_driver",
		"match_flow_controller", "match_round_restart_controller",
		"round_flow_state", "game_audio", "battle_scene_actor_update_driver",
	]
	var cache_before := {}
	for key in required:
		cache_before[key] = _registry.get_cached_instance(key) != null
	_result["restart_cache_before"] = cache_before
	if cache_before.values().has(false):
		_finish("restart production owner missing from loading prewarm", false)
		return
	# Invoke the real event owner once on a physics tick. Stop the shell's normal
	# updates so an unrelated serve cannot consume RNG between the two snapshots.
	_scene.set_process(false)
	_scene.set_physics_process(false)
	var action := PhysicsAction.new()
	action.callback = Callable(self, "_invoke_restart_event")
	root.add_child(action)
	while not action.done and not _timed_out():
		await process_frame
	var completed := action.done
	action.queue_free()
	if not completed:
		_finish("restart physics action timeout", false)
		return
	_scene.call("request_battle_redraw")
	await RenderingServer.frame_post_draw
	_finish("round restart diagnostic collected; cross-leg acceptance required", true)


func _invoke_restart_event() -> void:
	_result["restart_before"] = _restart_state_snapshot()
	_result["restart_physics_tick"] = Engine.get_physics_frames()
	_result["restart_seed"] = 5_072_026
	var event_driver: Object = _registry.get_cached_instance("battle_scene_match_event_driver")
	seed(5_072_026)
	var started := Time.get_ticks_usec()
	event_driver.handle_round_restart_event("rematch", _scene, _registry)
	_result["restart_event_usec"] = Time.get_ticks_usec() - started
	var rng_tail: Array[int] = []
	for _index in range(8):
		rng_tail.append(randi())
	_result["restart_global_rng_tail"] = rng_tail
	_result["restart_after"] = _restart_state_snapshot()
	_result["restart_samples"] = _logger.samples.duplicate(true)
	print("[StutterF-RoundRestart] stage=%d physics_tick=%d elapsed_usec=%d" % [
		_stage, _result["restart_physics_tick"], _result["restart_event_usec"],
	])


func _restart_state_snapshot() -> Dictionary:
	var score: Object = _registry.get_cached_instance("match_score_state")
	var round_state: Object = _registry.get_cached_instance("round_flow_state")
	var state := {
		"score": [score.player_score, score.boss_score, score.deuce_mode, score.deuce_goal],
		"round": {}, "owner": {},
	}
	for key in ["waiting_for_serve", "player_serves", "serve_timer", "serve_target_delay",
		"serve_banner_timer", "round_restart_notice_timer", "deuce_entry_announcement_timer"]:
		state["round"][key] = round_state.get(key)
	for key in ["current_stage", "selected_character_type", "ball_pos", "ball_vel", "special_gauge"]:
		state["owner"][key] = var_to_str(_scene.get(key))
	return state


func _measure_item() -> void:
	var runtime: Object = _registry.get_instance("active_item_runtime")
	if not await _prepare_item_case():
		return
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
	_result["item_throw_release"] = _logger.samples.get(leaf + ".release", {}).duplicate(true)
	_result["first_use_observation_sec"] = 2.0
	_result["slots_after"] = _scene.get("active_item_slots").duplicate(true)
	_result["item_consumed"] = true
	for slot: Dictionary in _result["slots_after"]:
		if str(slot.get("name", "")) == _item:
			_result["item_consumed"] = false
	if int(_result["item_leaf"].get("count", 0)) != 1:
		_finish("first-use leaf must be invoked exactly once:" + leaf, false)
		return
	if not bool(_result["item_consumed"]):
		_finish("effect rejected or unconsumed; invocation alone is not first-use proof:" + _item, false)
		return
	if ThrowPolicy.is_throw_windup_item(_item) and int(_result["item_throw_release"].get("count", 0)) != 1:
		_finish("windup item must complete exactly one production release:" + _item, false)
		return
	_finish("first use collected", true)


func _prepare_item_case() -> bool:
	var catalog: Object = _registry.get_instance("active_item_runtime").item_catalog
	var item_data: Dictionary = catalog.build_item_by_name(_item)
	if str(item_data.get("character_restriction", "")) not in ["", "smasher"]:
		_finish("item is excluded by smasher acquisition policy:" + _item, false)
		return false
	_result["item_case_setup"] = "default"
	if _item == "lingpet_egg":
		var perks: Object = _registry.get_instance("runtime_perk_state")
		if not bool(perks.debug_set_perk_level(
			"unlock_soul_summon_art", 1, _scene, _registry,
			_registry.get_instance("runtime_perk_catalog")
		)):
			_finish("soul summon acquisition prerequisite rejected", false)
			return false
		# Unlocking Soul Summoning immediately deploys its starter egg. Complete
		# that prerequisite outside the measured coexisting-item deployment.
		var companion: Object = _registry.get_instance("lingpet_egg_runtime")
		if not bool(companion.debug_grant_and_activate_pet(_pet, _scene, false, "", "", _registry)):
			_finish("egg requires completed starter incubation", false)
			return false
		_result["item_case_setup"] = "soul summon unlocked; starter maribo active; coexisting egg first use"
		await _observe_seconds(1.0)
	elif _item == "elixir_of_mastery":
		var perks: Object = _registry.get_instance("runtime_perk_state")
		if not bool(perks.debug_set_perk_level(
			"common_swiftness", 1, _scene, _registry,
			_registry.get_instance("runtime_perk_catalog")
		)):
			_finish("mastery item requires an owned non-maximal perk", false)
			return false
		_result["item_case_setup"] = "production debug grant common_swiftness=1"
	elif _item == "lingpet_spirit_water":
		var companion: Object = _registry.get_instance("lingpet_egg_runtime")
		if not bool(companion.debug_grant_and_activate_pet(_pet, _scene, false, "", "", _registry)):
			_finish("spirit water requires owned guardian", false)
			return false
		var duration: Object = companion.get("_guardian_run_state")
		duration.set_duration_pool_for_tests(30.0, 100.0)
		_result["item_case_setup"] = "owned maribo; duration pool 30/100"
		await _observe_seconds(1.0)
	return true


func _measure_serve_guard() -> void:
	# No direct score-event injection: use the actual ball update driver and its
	# production event owner on both legs. This proves the measured S5 Smasher
	# route; Commando's configured boss-health route is a separate population.
	if _stage != 5:
		_finish("serve guard requires stage 5", false)
		return
	var round_state: Object = _registry.get_instance("round_flow_state")
	var score: Object = _registry.get_instance("match_score_state")
	var health: Object = _registry.get_instance("battle_scene_boss_health_flow")
	var ball_driver: Object = _registry.get_instance("battle_scene_ball_update_driver")
	var event_driver: Object = _registry.get_instance("battle_scene_match_event_driver")
	var callback := Callable(event_driver, "handle_score_event").bind(_scene, _registry)
	if bool(_scene.ball_active) or not bool(round_state.is_waiting_for_serve()):
		_finish("serve guard did not start in a production serve wait", false)
		return
	score.force_score(int(score.get_win_goal()) - 1, 0)
	# Inspect the actual wait synchronously. Waiting three seconds here lets the
	# production auto-serve advance to an active rally and invalidates this leg.
	_result["serve_guard_before"] = _clear_diagnostic_snapshot()
	_result["serve_guard_health"] = {"max": _scene.get("boss_max_health"), "current": _scene.get("boss_current_health"),
		"pending": health.is_defeat_pending(_scene) if health != null else false}
	var before_score := int(score.player_score)
	var original_pos: Vector2 = _scene.ball_pos
	# Even stale goal geometry cannot cross the production inactive-ball guard.
	_scene.ball_pos = Vector2(380.0, -100.0)
	_scene.ball_vel = Vector2(0.0, -10.0)
	for _tick in range(100):
		ball_driver.update_ball(_scene, _registry, 1.0 / 72.0, callback)
	_result["serve_guard_after"] = _clear_diagnostic_snapshot()
	var blocked := int(score.player_score) == before_score and not bool(_scene.ball_active)
	_scene.ball_pos = original_pos
	_scene.ball_vel = Vector2.ZERO
	if not blocked or int(_result["serve_guard_before"]["recent_visual_count"]) != 0 or int(_scene.get("boss_max_health")) != 0:
		_finish("production serve-wait guard failed or health route is enabled", false)
		return
	await _pulse_key(KEY_SPACE)
	var deadline := Time.get_ticks_usec() + 8_000_000
	while Time.get_ticks_usec() < deadline:
		await process_frame
		if bool(_scene.ball_active) and int(_clear_diagnostic_snapshot()["recent_visual_count"]) >= 2:
			break
	if not bool(_scene.ball_active):
		_finish("production serve never activated the ball", false)
		return
	_scene.ball_pos = Vector2(380.0, -100.0)
	_scene.ball_vel = Vector2(0.0, -10.0)
	ball_driver.update_ball(_scene, _registry, 1.0 / 72.0, callback)
	_result["serve_guard_active_counterproof"] = _clear_diagnostic_snapshot()
	var scored := int(score.player_score) == before_score + 1
	_finish("production inactive guard and active goal counterproof collected", blocked and scored)


func _measure_clear() -> void:
	# Feed the real recorder several live frames, then establish match point and
	# invoke the shell's production score-event owner (not a presentation helper).
	var round_state: Object = _registry.get_instance("round_flow_state")
	var setup_score: Object = _registry.get_instance("match_score_state")
	var setup_ember: Object = _registry.get_instance("ember_run_life_state")
	var setup_run: Object = _registry.get_instance("tower_ascent_flow_owner").get_ember_run_state()
	var minimum_prepare_until := Time.get_ticks_usec() + 5_000_000
	var prepare_deadline := minimum_prepare_until + 15_000_000
	var recorder_ready := false
	while Time.get_ticks_usec() < prepare_deadline:
		if preload("res://tools/stutter_f_ember_rules_fixture.gd").should_rearm(setup_score):
			preload("res://tools/stutter_f_ember_rules_fixture.gd").rearm(setup_score, setup_ember, setup_run)
			if _ember_rules_fixture:
				_result["ember_rearm_count"] += 1
		if bool(round_state.is_waiting_for_serve()):
			await _pulse_key(KEY_SPACE)
		await process_frame
		# A five-second timer can end during the real post-point scoreboard.
		# Require fresh production poses from an active rally before match point.
		if Time.get_ticks_usec() >= minimum_prepare_until and bool(_scene.get("ball_active")):
			var readiness := _clear_diagnostic_snapshot()
			if int(readiness["recent_visual_count"]) >= 2 and float(readiness["last_visual_age_sec"]) < 0.10:
				recorder_ready = true
				break
	_result["clear_fixture_before_score"] = _clear_diagnostic_snapshot()
	if not recorder_ready:
		_finish("clear fixture never reached a fresh recorded rally", false)
		return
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
	if _ember_rules_fixture:
		_result["ember_clear_rules"] = score.get_snapshot()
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
	_logger.frame_ring.reset()
	var transition_start := Time.get_ticks_usec()
	_result["transition_begin_usec"] = transition_start
	_result["transition_first_interval_partial"] = _logger.frame_ring.begin_capture_interval()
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
	_result["transition_end_usec"] = Time.get_ticks_usec()
	await RenderingServer.frame_post_draw
	if not _logger.frame_ring.has_closed_interval_through(int(_result["transition_end_usec"])):
		_finish("last transition frame interval did not close", false)
		return
	_result["transition_samples"] = _logger.samples.duplicate(true)
	_logger.samples.clear()
	# Keep one continuous ring across the boundary. Writing a TSV here would
	# inject disk latency into the next engine delta and manufacture entry ticks.
	_result["transition_dump_deferred"] = true
	_result["measurement_begin_usec"] = Time.get_ticks_usec()
	_result["measurement_begin_unix_msec"] = int(Time.get_unix_time_from_system() * 1000.0)
	_result["first_ring_interval_partial"] = true
	await _observe_seconds(5.0)
	_result["measurement_end_usec"] = Time.get_ticks_usec()
	_result["duration_sec"] = 5.0
	await RenderingServer.frame_post_draw
	if not _logger.frame_ring.has_closed_interval_through(int(_result["measurement_end_usec"])):
		_finish("last entry observation interval did not close", false)
		return
	_logger.frame_ring.set_active(false)
	_result["transition_ring"] = _logger.frame_ring.dump_to_file(_output_dir.path_join("transition_frames.tsv"))
	_result["capture"] = _save_capture("entry_5sec.png")
	_finish("entry first five seconds collected", true)


func _measure_companion_contact() -> void:
	var companion: Object = _registry.get_instance("lingpet_egg_runtime")
	if not bool(companion.debug_grant_and_activate_pet(_pet, _scene, false, "", "", _registry)):
		_finish("companion contact fixture activation failed", false)
		return
	var body_hit: Object = companion.get("_companion_body_hit_state")
	var round_state: Object = _registry.get_instance("round_flow_state")
	var deadline := Time.get_ticks_usec() + 15_000_000
	while not bool(_scene.get("ball_active")) and Time.get_ticks_usec() < deadline:
		if bool(round_state.is_waiting_for_serve()):
			await _pulse_key(KEY_SPACE)
		await process_frame
	if not bool(_scene.get("ball_active")) or int(body_hit.get("contact_count")) != 0:
		_finish("cold companion contact fixture unavailable", false)
		return
	_result["fixture"] = "diagnostic only: live serve, ball placed inside companion, main physics owns contact"
	_result["companion_fixture"] = _pet
	_logger.samples.clear()
	for _attempt in range(8):
		var companion_pos: Vector2 = companion.get("_companion_pos")
		if companion_pos == Vector2.ZERO:
			await process_frame
			continue
		var player_pos: Vector2 = _scene.get("player_pos")
		player_pos.x = 0.0 if companion_pos.x > 380.0 else 605.0
		_scene.set("player_pos", player_pos)
		_scene.set("ball_pos", companion_pos)
		_scene.set("ball_vel", Vector2(0.0, 5.0))
		await physics_frame
		await process_frame
		if int(body_hit.get("contact_count")) > 0:
			_result["contact_count"] = int(body_hit.get("contact_count"))
			_result["contact_position"] = str(body_hit.get("last_contact_pos"))
			_result["ball_velocity_after"] = str(_scene.get("ball_vel"))
			_finish("first production companion contact collected", true)
			return
	_finish("production physics did not resolve the arranged companion contact", false)


func _measure_steady() -> void:
	if OS.get_cmdline_user_args().has("--m6-highlight"):
		_result["m6"] = await preload("res://tools/stutter_m6_highlight_probe.gd").run(self, _scene, _registry, _logger, _seconds)
		_finish("M6 production score window", int(_result["m6"].get("player_goals", 0)) >= 1)
		return
	var setup_start := Time.get_ticks_usec()
	var end_usec := Time.get_ticks_usec() + int(_seconds * 1_000_000.0)
	var round_state: Object = _registry.get_instance("round_flow_state")
	var score: Object = _registry.get_instance("match_score_state")
	_result["steady_setup_lookup_usec"] = Time.get_ticks_usec() - setup_start
	var ember: Object = _registry.get_instance("ember_run_life_state")
	var tower: Object = _registry.get_instance("tower_ascent_flow_owner")
	var ember_run: Object = tower.get_ember_run_state() if tower != null else null
	var serve_pulses := 0
	var checkpoint_gate: Object = tower.combat_checkpoint_gate if _p1_checkpoint_context else null
	var starting_sequence: int = int(checkpoint_gate.sequence) if checkpoint_gate != null else 0
	var durable_sequences: Array[int] = []
	while Time.get_ticks_usec() < end_usec:
		if checkpoint_gate != null:
			if str(checkpoint_gate.wait_state) == "failed" or not str(checkpoint_gate.failure_reason).is_empty():
				_finish("P1 checkpoint failed: " + str(checkpoint_gate.failure_reason), false)
				return
		if bool(round_state.is_waiting_for_serve()):
			if checkpoint_gate != null:
				if not preload("res://tools/stutter_f_ember_rules_fixture.gd").checkpoint_can_advance(checkpoint_gate):
					_finish("P1 serve opened before real durable completion", false)
					return
				var sequence: int = int(checkpoint_gate.sequence)
				if sequence > starting_sequence and not durable_sequences.has(sequence): durable_sequences.append(sequence)
				# Only after durable release, before the next serve; never change
				# score scalars while dde2ea8b5's capture is pending.
				if preload("res://tools/stutter_f_ember_rules_fixture.gd").should_rearm(score):
					preload("res://tools/stutter_f_ember_rules_fixture.gd").rearm(score, ember, ember_run)
			await _pulse_key(KEY_SPACE)
			serve_pulses += 1
		# Repeated rallies are diagnostic stimulus; avoid ending the match. Do not
		# certify this controlled no-loadout fixture as user-play acceptance.
		if not _p1_checkpoint_context and preload("res://tools/stutter_f_ember_rules_fixture.gd").should_rearm(score):
			preload("res://tools/stutter_f_ember_rules_fixture.gd").rearm(score, ember, ember_run)
			if _ember_rules_fixture:
				_result["ember_rearm_count"] += 1
		await process_frame
	_result["duration_sec"] = _seconds
	_result["serve_pulses"] = serve_pulses
	if checkpoint_gate != null:
		_result["p1_checkpoint_progress"] = {"starting_sequence": starting_sequence, "accepted_sequence": int(checkpoint_gate.sequence),
			"durable_serve_sequences": durable_sequences, "next_serve_pulses": serve_pulses,
			"tail_dirty": bool(checkpoint_gate.is_dirty())}
		if durable_sequences.size() < 3:
			_finish("P1 requires at least three real durable-to-serve boundaries", false)
			return
	if _m3_fixture != null:
		var verified: bool = bool(_m3_fixture.finish(_scene, _registry))
		if not verified:
			_finish("M3 production loadout stability or companion uptime verification failed", false)
			return
	if not OS.get_environment("STUTTER_M1_DISPLAY_PROFILE").is_empty():
		_result["m1_loadout_after_entries"] = _logger.loadout_entry_count
		if _logger.loadout_entry_count != int(_result["m1_loadout_before"]["entries"]):
			_finish("M1 loadout serialization entered measured steady frames", false)
			return
	_result["fixture"] = "smasher default loadout repeated serve; score reset before match end"
	if _m3_fixture != null:
		_result["fixture"] = "M3 %s: one-time canonical production loadout; default repeated serve and score rearm" % _m3_arm
	if _canonical:
		_result["measurement_end_usec"] = Time.get_ticks_usec()
		print("[StutterF-CanonicalEnd] stage=%d" % _stage)
		# process_frame resumes this probe before the shell's matching _process.
		# Let that boundary close the final measured interval before freezing the
		# ring. Apply the same end fence to ON and OFF; samples beyond the explicit
		# CanonicalEnd marker are outside the requested window in both cases.
		if OS.get_environment("STUTTER_F_CAPTURE_FENCE_REVERSE") != "1":
			await RenderingServer.frame_post_draw
		if _canonical_ring and not _logger.frame_ring.has_closed_interval_through(int(_result["measurement_end_usec"])):
			_finish("last measured frame interval did not close", false)
			return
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
	var debug_dispatch_before: Dictionary = {}
	var debug_shell_count_before := 0
	if _mode == "debug":
		Input.flush_buffered_events()
		debug_dispatch_before = _debug_registry_cache_snapshot()
		debug_shell_count_before = int(_logger.samples.get("input.shell.dispatch", {}).get("count", 0))
	var input_started := Time.get_ticks_usec()
	Input.parse_input_event(pressed)
	if _mode == "debug":
		Input.flush_buffered_events()
	var input_finished := Time.get_ticks_usec()
	if not _result.has("input_dispatch_samples"):
		_result["input_dispatch_samples"] = []
	_result["input_dispatch_samples"].append({
		"started_usec": input_started, "finished_usec": input_finished,
		"elapsed_usec": input_finished - input_started, "keycode": keycode,
	})
	if _mode == "debug":
		var dispatch_row: Dictionary = _result["input_dispatch_samples"].back()
		dispatch_row["shell_dispatch_delta"] = int(_logger.samples.get("input.shell.dispatch", {}).get("count", 0)) - debug_shell_count_before
		var debug_dispatch_after := _debug_registry_cache_snapshot()
		for group: String in ["instances", "scripts"]:
			var added: Array[String] = []
			for path: String in debug_dispatch_after[group]:
				if not (debug_dispatch_before[group] as Array).has(path):
					added.append(path)
			dispatch_row["cold_" + group] = added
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
	_release_boot_input_guard()
	EventTrace.detach()
	if _m3_fixture != null:
		_result["m3_fixture"] = _m3_fixture.result
	for keycode: int in _keys:
		var released := InputEventKey.new()
		released.keycode = keycode
		released.pressed = false
		Input.parse_input_event(released)
	_result["reason"] = reason
	_result["collected"] = accepted
	_result["wall_usec"] = Time.get_ticks_usec() - _started_usec
	if _logger != null:
		_result["display_metadata_at_finish"] = _logger.get_display_metadata_status()
		if accepted and not _display_boot_contract_holds(_result["display_metadata_at_finish"]):
			accepted = false
			reason = "periodic display settings/monitor query detected after boot"
			_result["reason"] = reason
			_result["collected"] = false
		_result["samples"] = _logger.samples.duplicate(true)
		if _logger.frame_ring != null:
			_logger.frame_ring.set_active(false)
			_result["ring"] = _logger.frame_ring.dump_to_file(_output_dir.path_join("frames.tsv"))
			_result["ring_summary"] = _logger.frame_ring.build_doubling_tick_summary()
	if accepted and not _result.has("capture"):
		# Capture after measured samples/ring are frozen; PNG I/O is not gameplay.
		_result["capture"] = _save_capture("final.png")
	var capture_size_matches := _native_window_size or bool(_result.get("capture", {}).get("exact_760x750", false))
	if _result.has("m1_display"):
		capture_size_matches = (
			bool(_result["m1_display"].get("ok", false))
			and _result.get("capture", {}).get("size", []) == _result["m1_display"].get("framebuffer_size", [])
		)
	if accepted and (
		not bool(_result.get("capture", {}).get("captured", false))
		or not capture_size_matches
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


func _display_boot_contract_holds(status: Dictionary) -> bool:
	return (
		bool(status.get("ready", false))
		and int(status.get("boot_queries", 0)) == 1
		and int(status.get("periodic_queries", -1)) == 0
		and int(status.get("captured_usec", 0)) > 0
	)


func _release_boot_input_guard() -> void:
	if _boot_input_guard == null:
		return
	_result["boot_input_guard"] = {
		"enabled": _boot_input_guard.block_input,
		"event_classes": _boot_input_guard.event_classes.duplicate(),
		"probe_injected": _boot_input_probe_injected,
		"released_usec": Time.get_ticks_usec(),
	}
	_boot_input_guard.free()
	_boot_input_guard = null


func _shutdown_probe(exit_code: int) -> void:
	var p1_drain: Dictionary = {}
	if _p1_checkpoint_context:
		# Measured window is already closed. Keep the source scene alive while
		# production shutdown flushes any last deferred capture and disk worker.
		var save_service := root.get_node("TowerRunSaveCoordinator")
		save_service.begin_shutdown()
		while not save_service.advance_shutdown():
			await process_frame
		p1_drain = save_service.get_status()
		if bool(p1_drain.dirty) or bool(p1_drain.drain_timed_out): exit_code = 1
	# Release the real shell through its teardown owner before the SceneTree exits.
	# Keeping the registry in this probe until process shutdown retains resources.
	var retirement := _prepare_retirement_diagnostic()
	if _p1_checkpoint_context: retirement["p1_save_drain"] = p1_drain
	if _ember_rules_fixture:
		retirement["ember_fixture"] = preload("res://tools/stutter_f_ember_rules_fixture.gd").retire(_registry)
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

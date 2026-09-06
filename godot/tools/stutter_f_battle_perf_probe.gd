extends SceneTree

const EntryPrewarm := preload("res://scripts/ui/battle_entry_background_prewarm.gd")
const ThrowPolicy := preload("res://scripts/items/active_item_throw_policy.gd")
const TIMEOUT_USEC := 600_000_000
const COMPONENT_LABELS := [
	"context.scene",
	"context.deps",
	"context.actor",
	"context.build_all",
	"01.actors.total",
	"01b.mystic_dice_paddle",
	"01c.perk_fusion_byproduct",
	"01c2.perk_fusion_ward_fx",
	"01c3.perk_fusion_reverb_fx",
	"01d.smasher_overdrive_meteor",
	"02.stage1_butterfly",
	"03.stage1_balloon_bg",
	"04.stage_obstacles",
	"05.stage2_monkey_banana",
	"06.timer_stack_begin",
	"07.ball_effects",
	"08.power_smash",
	"08b.lingpet",
	"09.ball",
	"09a.void_phantom",
	"10.stage1_balloon_fg",
	"11.stage1_spinning_top",
	"12.stage_overlay",
	"13.dash_spirit",
	"14.recovery",
	"15.cleanse",
	"16.warp_gate",
	"17.smasher_wheel",
	"17b.dalji_vision_chosik",
	"17d.gaksital_vision_chosik",
	"17c.cheongringwi_vision_chosik",
	"18.plasma",
	"19.shield_kiting",
	"19b.blacksmith_thor_shield",
	"20.laurel_leaf_shield",
	"21.magnum_grip",
	"22.dash_acceleration",
	"23.boost_charging",
	"23b.runtime_perk_timers",
	"24.viper_skill",
	"25.commando_supply",
	"26.monkey_blessing",
	"26b.commando_reload",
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
]

var _mode := "item"
var _item := "grenade"
var _pet := "maribo"
var _stage := 1
var _seconds := 120.0
var _diagnose_clear := false
var _native_window_size := false
var _retire_stage4_cache := false
var _canonical := false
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
	_started_usec = Time.get_ticks_usec()
	_output_dir = OS.get_environment("STUTTER_F_PROBE_OUTPUT")
	_result = {"schema": 1, "mode": _mode, "item": _item, "stage": _stage}
	_result["editor_observer_only"] = not editor_case.is_empty()
	_result["clear_diagnostics_enabled"] = _diagnose_clear
	_result["retire_stage4_cache_diagnostic"] = _retire_stage4_cache
	if (
		_mode not in ["item", "clear", "transition", "steady", "serve_guard"]
		or _stage < 1 or _stage > 7 or _seconds <= 0.0 or _seconds > 180.0
		or (_mode == "transition" and _stage < 2)
		or (_canonical and _mode != "steady")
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
	if not _canonical:
		_logger.debug_enable_frame_ring()
		_logger.ring_battle_armed = true
		_logger.frame_ring.configure(16000, 32000, 1024, 2_000_000_000, 16000)
		_logger.frame_ring.configure_component_labels(PackedStringArray(COMPONENT_LABELS))
		_logger.frame_ring.set_active(true)
	_logger.log_interval_checked = true
	_logger.log_interval_sec = 3600.0
	_logger.next_log_msec = Time.get_ticks_msec() + 3_600_000
	_logger.samples.clear()
	if _canonical:
		_logger.debug_enable_frame_ring(false)
		_logger.log_interval_sec = 2.0
		_logger.next_log_msec = Time.get_ticks_msec() + 2000
		_result["canonical_windows"] = true
		_result["measurement_flags"] = ["battle_perf_log", "battle_perf_samples"]
		print("[StutterF-CanonicalBegin] stage=%d duration_sec=%.3f" % [_stage, _seconds])
	match _mode:
		"item":
			await _measure_item()
		"clear":
			await _measure_clear()
		"serve_guard":
			await _measure_serve_guard()
		"transition":
			await _measure_transition()
		"steady":
			await _measure_steady()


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
	var minimum_prepare_until := Time.get_ticks_usec() + 5_000_000
	var prepare_deadline := minimum_prepare_until + 15_000_000
	var recorder_ready := false
	while Time.get_ticks_usec() < prepare_deadline:
		if int(setup_score.player_score) >= 3 or int(setup_score.boss_score) >= 3:
			setup_score.force_score(0, 0)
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
	if _canonical:
		print("[StutterF-CanonicalEnd] stage=%d" % _stage)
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

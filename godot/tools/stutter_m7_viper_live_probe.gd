extends SceneTree

# Real production S1 match: input injection only after the initial loadout restore.
# No ball teleports, score resets, timing/logger changes or item-spawn suppression.
const Loadout := preload("res://scripts/core/battle_perf_loadout_snapshot.gd")
const LABELS := ["process.shell.delta", "physics.player_control.controller", "physics.ball.controller", "draw.shell.total"]
const CAPACITY := 40000

class Monitor extends Node:
	var callback: Callable
	func _process(delta: float) -> void:
		callback.call(delta)

var scene: Node
var registry: Object
var logger: Object
var round_state: Object
var modal: Object
var monitor: Monitor
var output := OS.get_environment("STUTTER_M7_OUTPUT")
var seconds := 90.0
var started := 0
var measured := false
var finished := false
var rows := PackedInt64Array()
var row_count := 0
var refs: Array[Dictionary] = [{}, {}, {}, {}]
var last_count := PackedInt64Array([0, 0, 0, 0])
var last_total := PackedInt64Array([0, 0, 0, 0])
var diff_count := PackedInt64Array([0, 0, 0, 0])
var diff_total := PackedInt64Array([0, 0, 0, 0])
var held: Dictionary = {}
var previous_active := false
var result: Dictionary = {}

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	if not output.contains("m7_viper_") or not OS.get_user_data_dir().replace("\\", "/").begins_with(OS.get_environment("APPDATA").replace("\\", "/") + "/"):
		push_error("M7 isolated wrapper required")
		quit(1)
		return
	var duration := OS.get_environment("STUTTER_M7_SECONDS")
	if duration.is_valid_float(): seconds = clampf(duration.to_float(), 10.0, 300.0)
	rows.resize(CAPACITY * 12)
	Engine.max_fps = 72
	Engine.physics_ticks_per_second = 72
	seed(549586487)
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": "viper", "runtime_id": "viper", "name": "세린"})
	selection.set_league_mode("champion")
	selection.request_tower_start_card_entry()
	selection.debug_set_tower_map_seed(549586487)
	selection.set_stage(1, "podo", true, "podo")
	selection.request_skip_battle_logo_once()
	var entry_script: Script = load("res://scripts/ui/battle_entry_background_prewarm.gd")
	var entry: Object = entry_script.new()
	entry.update("viper", 1)
	entry.update_for_confirmed_loading("viper", 1)
	var boot_started := Time.get_ticks_usec()
	if change_scene_to_file("res://scenes/main.tscn") != OK:
		await _finish("scene_load_failed")
		return
	while Time.get_ticks_usec() - boot_started < 600000000:
		await process_frame
		scene = current_scene
		if scene != null:
			var boot_registry: Object = scene.get("gameplay_modules")
			if boot_registry != null:
				var cards: Object = boot_registry.get_cached_instance("tower_start_card_state")
				if cards != null and cards.is_active(): cards.select_slot(0, false)
		if scene != null and scene.has_method("_is_mobile_touch_scene_ready") and bool(scene.call("_is_mobile_touch_scene_ready")): break
	if scene == null or not bool(scene.call("_is_mobile_touch_scene_ready")):
		await _finish("boot_timeout")
		return
	registry = scene.get("gameplay_modules")
	logger = registry.get_instance("battle_perf_logger")
	round_state = registry.get_instance("round_flow_state")
	modal = registry.get_instance("battle_scene_modal_gate_controller")
	# A direct main.tscn diagnostic entry does not traverse the loading scene's
	# checkpoint-owner preparation. Use that production entry hook before play.
	var tower: Object = registry.get_instance("tower_ascent_flow_owner")
	result["checkpoint_owners_prepared"] = tower.combat_checkpoint_gate.prepare_owners(scene, registry)
	if not bool(result["checkpoint_owners_prepared"]):
		await _finish("checkpoint_owner_preparation_failed")
		return
	var config: Object = registry.get_instance("viper_skill_config")
	var perks: Object = registry.get_instance("runtime_perk_state")
	result["perk_restore"] = perks.apply_unlock_save_snapshot({"runtime_skill_levels": {"unlock_nerve_strike": 1}}, scene, registry)
	result["skill_restore"] = config.restore_save_snapshot({"equipped_skills": ["shadow_step", "marshal_kick", "blade_rush", "nerve_strike"]})
	result["loadout_start"] = Loadout.build(scene, registry, 1)
	result["baseline"] = OS.get_environment("STUTTER_M7_BASELINE")
	result["profile"] = OS.get_environment("STUTTER_M7_PROFILE")
	result["display"] = {"size": str(DisplayServer.window_get_size()), "mode": DisplayServer.window_get_mode(), "vsync": DisplayServer.window_get_vsync_mode(), "max_fps": Engine.max_fps, "physics_hz": Engine.physics_ticks_per_second, "renderer": RenderingServer.get_current_rendering_method(), "driver": RenderingServer.get_current_rendering_driver_name()}
	result["boot_usec"] = Time.get_ticks_usec() - boot_started
	result["fixture"] = "production S1; run8 authoritative tower seed 549586487 and entry1 skills/perks; seeded global RNG; natural spawns; input-only autoplayer"
	monitor = Monitor.new()
	monitor.process_priority = 100
	monitor.callback = Callable(self, "_tick")
	root.add_child(monitor)
	started = Time.get_ticks_usec()
	var combat_deadline := started + 300000000
	while not (previous_active and diff_count[1] > 0 and diff_count[2] > 0) and Time.get_ticks_usec() < combat_deadline:
		await process_frame
	if Time.get_ticks_usec() >= combat_deadline:
		await _finish("first_combat_timeout")
		return
	started = Time.get_ticks_usec()
	while Time.get_ticks_usec() - started < 1000000:
		await process_frame
	await RenderingServer.frame_post_draw
	var capture := root.get_texture().get_image()
	result["capture_error"] = capture.save_png(output.path_join("warmup.png"))
	result["capture_size"] = str(capture.get_size())
	result["capture_active_combat"] = previous_active and diff_count[1] > 0 and diff_count[2] > 0
	# Capture readback is outside the measurement; drain another two seconds.
	var drain_until := Time.get_ticks_usec() + 1000000
	while Time.get_ticks_usec() < drain_until: await process_frame
	started = Time.get_ticks_usec()
	measured = true
	result["measurement_begin_unix"] = Time.get_unix_time_from_system()
	print("M7_MEASURE_BEGIN baseline=", result["baseline"], " seconds=", seconds)
	while Time.get_ticks_usec() - started < int(seconds * 1000000.0) and row_count < CAPACITY and current_scene == scene:
		await process_frame
	measured = false
	result["measurement_end_unix"] = Time.get_unix_time_from_system()
	await _finish("complete" if current_scene == scene and row_count < CAPACITY else "scene_changed_or_capacity")

func _harvest(index: int) -> void:
	# The logger clears its parent map at the normal flush interval. Retain the
	# child dictionary to harvest its last update even after that parent clear.
	var old: Dictionary = refs[index]
	diff_count[index] = int(old.get("count", 0)) - last_count[index]
	diff_total[index] = int(old.get("total_usec", 0)) - last_total[index]
	var current: Dictionary = logger.samples.get(LABELS[index], {})
	if not is_same(old, current):
		diff_count[index] += int(current.get("count", 0))
		diff_total[index] += int(current.get("total_usec", 0))
		refs[index] = current
	last_count[index] = int(current.get("count", 0))
	last_total[index] = int(current.get("total_usec", 0))

func _tick(delta: float) -> void:
	if finished or scene == null or current_scene != scene: return
	for index in range(4): _harvest(index)
	var active := bool(scene.get("ball_active")) and not bool(round_state.is_waiting_for_serve()) and not bool(modal.should_block_battle_physics(Callable(registry, "get_cached_instance")))
	if measured and row_count < CAPACITY:
		var at := row_count * 12
		rows[at] = Time.get_ticks_usec() - started
		rows[at + 1] = int(delta * 1000000.0)
		rows[at + 2] = int(active and previous_active and diff_count[0] == 1 and diff_count[1] > 0 and diff_count[2] > 0)
		rows[at + 3] = int(active) + 2 * int(previous_active)
		for index in range(4):
			rows[at + 4 + index * 2] = diff_count[index]
			rows[at + 5 + index * 2] = diff_total[index]
		row_count += 1
	previous_active = active
	var elapsed := Time.get_ticks_usec() - started
	var player: Vector2 = scene.get("player_pos")
	var ball: Vector2 = scene.get("ball_pos")
	var velocity: Vector2 = scene.get("ball_vel")
	# Paddle origin is left/top; read the production width, with its base fallback.
	var player_width := 155.0
	var width_value: Variant = scene.get("player_paddle_width")
	if width_value is float or width_value is int: player_width = float(width_value)
	var target_x := ball.x
	if velocity.y > 0.01:
		target_x += velocity.x * maxf(0.0, (player.y - ball.y) / velocity.y)
		target_x = fposmod(target_x, 1520.0)
		if target_x > 760.0: target_x = 1520.0 - target_x
	var error := target_x - (player.x + player_width * 0.5)
	_key(KEY_A, active and error < -18.0)
	_key(KEY_D, active and error > 18.0)
	# Every five seconds hold thrust for 350ms, then let the real glide/fall run.
	_key(KEY_SPACE, (not active and elapsed % 1000000 < 100000) or (active and velocity.y < 0.0 and elapsed % 5000000 < 350000))

func _key(key: Key, pressed: bool) -> void:
	if bool(held.get(key, false)) == pressed: return
	held[key] = pressed
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)

func _finish(reason: String) -> void:
	finished = true
	measured = false
	for key: int in held.keys(): _key(key, false)
	result["reason"] = reason
	result["rows"] = row_count
	if registry != null:
		result["loadout_end"] = Loadout.build(scene, registry, 1)
		var board: Object = registry.get_cached_instance("scoreboard_state")
		result["scoreboard_end"] = {"active": board.active, "timer": board.timer, "pending_game_reset": board.pending_game_reset}
		result["stage1_boss_variant"] = scene.get("stage1_boss_variant")
		var tower: Object = registry.get_cached_instance("tower_ascent_flow_owner")
		result["checkpoint_end"] = {"wait_state": tower.combat_checkpoint_gate.wait_state, "reason": tower.combat_checkpoint_gate.failure_reason}
	var file := FileAccess.open(output.path_join("frames.tsv"), FileAccess.WRITE)
	file.store_line("elapsed_us\tdelta_us\tvalid\tactive_bits\tshell_n\tshell_us\tplayer_n\tplayer_us\tball_n\tball_us\tdraw_n\tdraw_us")
	for row in range(row_count):
		var values := PackedStringArray()
		for column in range(12): values.append(str(rows[row * 12 + column]))
		file.store_line("\t".join(values))
	file.close()
	file = FileAccess.open(output.path_join("result.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "\t"))
	file.close()
	print("M7_LIVE_PROBE_END reason=", reason, " rows=", row_count)
	# Complete any real isolated save work after the measurement has closed.
	var service: Node = root.get_node("TowerRunSaveCoordinator")
	service.begin_shutdown()
	while not service.advance_shutdown(): await process_frame
	logger = null
	registry = null
	round_state = null
	modal = null
	scene = null
	if monitor != null: monitor.queue_free()
	await _release_probe_scene()
	_quit_after_probe(0 if reason == "complete" else 1)


func _release_probe_scene() -> void:
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
	await process_frame
	await process_frame


func _quit_after_probe(exit_code: int) -> void:
	quit(exit_code)

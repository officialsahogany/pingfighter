extends SceneTree

const FeatureFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const VIEW_SIZE := Vector2i(2020, 1246)
const TARGETS := {"cotton_throw": 25.0, "cotton_bomb": 18.0, "deadly_hug": 60.0, "heart_beam": 15.0}
var _main: Node
var _registry: Object
var _output := ""
var _case := "new_run"
var _failures: Array[String] = []
var _captures: Dictionary = {}
var _capture_images: Dictionary = {}
var _trace: FileAccess
var _events: Dictionary = {}
var _previous_cooldowns: Dictionary = {}
var _result_written := false
var _ring_sample: Dictionary = {}

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output-dir="):
			_output = arg.trim_prefix("--output-dir=")
		if arg.begins_with("--case="):
			_case = arg.trim_prefix("--case=")
	_expect(not _output.is_empty(), "output directory required")
	_expect(RenderingServer.get_rendering_device() != null, "Vulkan device required")
	_expect(not DisplayServer.get_name().contains("headless"), "real window required")
	if not _failures.is_empty():
		_finish()
		return
	DirAccess.make_dir_recursive_absolute(_output)
	_trace = FileAccess.open(_output.path_join("frames.jsonl"), FileAccess.WRITE)
	Engine.max_fps = 60
	FeatureFlags.debug_set_vertical_slice_enabled(true)
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": "smasher", "runtime_id": "smasher", "name": "한미량"})
	selection.set_league_mode("transcendent" if _case == "teddy" else "champion")
	selection.set_stage(3 if _case == "teddy" else 1, "dalji", false, "teddy_bear" if _case == "teddy" else "")
	if _case == "new_run":
		selection.request_tower_start_card_entry()
		selection.debug_set_tower_map_seed(59001)
		selection.request_character_prologue_entry()
	selection.request_skip_battle_logo_once()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	_registry = _main.get("gameplay_modules")
	# MainScene's display owner applies default desktop geometry in _ready.
	# Override only this QA window after that setup, without persisting settings.
	root.mode = Window.MODE_WINDOWED
	root.size = VIEW_SIZE
	Engine.max_fps = 60
	if _case == "teddy":
		await _run_teddy_match()
	else:
		await _run_new_run()
	_finish()

func _run_new_run() -> void:
	var started_usec := Time.get_ticks_usec()
	var last_usec := started_usec
	var map_start_usec := 0
	var title_start_usec := 0
	var title_end_usec := 0
	var title_starts := 0
	var obscured := 0
	var previous_title := false
	var seen_prologue := false
	var launch_sent := false
	var primary_down := false
	var launch_attempts := 0
	var max_entry_frame_ms := 0.0
	var capture_gap := false
	while Time.get_ticks_usec() - started_usec < 240000000:
		await process_frame
		if primary_down:
			_primary_pointer(false)
			primary_down = false
		var now := Time.get_ticks_usec()
		var frame_ms := float(now - last_usec) / 1000.0
		last_usec = now
		var card: Object = _registry.get_cached_instance("tower_start_card_state")
		if card != null and bool(card.is_active()):
			card.select_slot(0)
		var prologue: Object = _registry.get_cached_instance("stage1_han_miryang_prologue_presentation")
		seen_prologue = seen_prologue or (prologue != null and bool(prologue.is_active()))
		var tower: Object = _registry.get_cached_instance("tower_ascent_flow_owner")
		if tower == null:
			continue
		var phase := str(tower.get_phase_name())
		var title: Dictionary = tower.get_floor_reveal_visual_model()
		var title_active := bool(title.get("active", false)) and int(title.get("target_floor", 0)) == 1
		if title_active and not previous_title:
			title_starts += 1
			title_start_usec = now
		if not title_active and previous_title:
			title_end_usec = now
		previous_title = title_active
		if tower.is_active() and map_start_usec == 0:
			map_start_usec = now
			_expect(seen_prologue, "first map must follow the real prologue")
			_expect(tower.is_map_overlay_active(), "first map must open its fullscreen graph")
		if map_start_usec > 0 and now - map_start_usec < 3000000 and not capture_gap:
			max_entry_frame_ms = maxf(max_entry_frame_ms, frame_ms)
		capture_gap = false
		if title_active and float(tower.get_fullscreen_fade_alpha()) > 0.0:
			obscured += 1
		_trace.store_line(JSON.stringify({"usec": now, "frame_ms": frame_ms, "phase": phase, "active": tower.is_active(), "title": title}))
		if title_active and float(title.get("progress", 0.0)) >= 0.45 and not _captures.has("first_map_title"):
			await _capture("first_map_title")
			capture_gap = true
		if map_start_usec > 0 and phase == "ROUTE_AIM" and not tower.is_map_overlay_closing() and not tower.is_floor_reveal_pending() and not tower.is_selector_launched():
			var gauge: Dictionary = tower.get_route_aim_gauge_model()
			var targets: Array = tower.get_route_aim_targets()
			if bool(gauge.get("visible", false)) and not targets.is_empty():
				var ball: Vector2 = _main.get("ball_pos")
				var target: Vector2 = targets[0].get("position", Vector2(380.0, 165.0))
				var wanted_angle := rad_to_deg(atan2(target.x - ball.x, ball.y - target.y))
				if absf(float(gauge.get("angle_degrees", 999.0)) - wanted_angle) < 1.5:
					# Use the live input reader and serve owner. debug_launch_at_target
					# is a fixture helper and does not release a production serve wait.
					_primary_pointer(true)
					primary_down = true
					launch_attempts += 1
		if tower.is_selector_launched():
			launch_sent = true
		if launch_sent and tower.is_selector_launched() and not _captures.has("first_node_flight"):
			await _capture("first_node_flight")
			capture_gap = true
		if launch_sent and not tower.is_active() and phase == "COMBAT":
			var event_driver: Object = _registry.get_cached_instance("battle_scene_match_event_driver")
			var flow: Object = _registry.get_cached_instance("battle_scene_flow_controller")
			var spawn: Object = _registry.get_cached_instance("stage_ball_spawn_intro")
			if event_driver != null and not event_driver.is_stage_transition_loading_active() and flow.is_ball_spawn_intro_started() and spawn != null and not spawn.is_active():
				await _capture("first_node_combat")
				break
	_expect(_captures.size() == 3, "new-run replay must capture map title, route flight and arrived combat")
	_expect(title_starts == 1 and obscured == 0, "floor 1 title must start once without blackout")
	var duration := float(title_end_usec - title_start_usec) / 1000000.0
	_expect(duration >= 1.95 and duration < 2.25, "visible floor 1 title must last about two seconds")
	var result := {"title_starts": title_starts, "title_duration_sec": duration, "obscured_frames": obscured, "first_map_max_frame_ms": max_entry_frame_ms, "capture_gap_excluded": true, "launch_attempts": launch_attempts, "captures": _captures}
	_write_result(result)
	print("[FB23CNewRunLive] %s" % JSON.stringify(result))

func _run_teddy_match() -> void:
	var started_usec := Time.get_ticks_usec()
	var playable_usec := 0
	var last_serve_usec := 0
	var primary_down := false
	for skill in TARGETS:
		_events[skill] = []
	while Time.get_ticks_usec() - started_usec < 300000000:
		await process_frame
		if primary_down:
			_primary_pointer(false)
			primary_down = false
		var now := Time.get_ticks_usec()
		var flow: Object = _registry.get_cached_instance("battle_scene_flow_controller")
		var spawn: Object = _registry.get_cached_instance("stage_ball_spawn_intro")
		if flow == null or not flow.is_ball_spawn_intro_started() or spawn == null or spawn.is_active():
			continue
		if playable_usec == 0:
			playable_usec = now
		var elapsed := float(now - playable_usec) / 1000000.0
		var variant: Object = _registry.get_cached_instance("stage3_boss_skill_state")
		if variant == null:
			continue
		var teddy: Object = variant.get("teddy_bear_state")
		var scoreboard: Object = _registry.get_cached_instance("scoreboard_state")
		var sample := {"elapsed_sec": elapsed, "player_score": scoreboard.get_player_points(), "boss_score": scoreboard.get_boss_points()}
		for skill: String in TARGETS:
			var remaining := float(teddy.get(skill + "_cooldown"))
			if _previous_cooldowns.has(skill) and remaining > float(_previous_cooldowns[skill]) + 2.0:
				(_events[skill] as Array).append(elapsed)
				print("[FB23CTeddyActivation] skill=%s elapsed_sec=%.4f reload=%.4f" % [skill, elapsed, remaining])
			_previous_cooldowns[skill] = remaining
			sample[skill] = remaining
		_trace.store_line(JSON.stringify(sample))
		if float(teddy.deadly_hug_cooldown) > 40.0 and float(teddy.deadly_hug_cooldown) < 50.0 and not _captures.has("teddy_hug_60sec_ring"):
			# Casting intentionally displays a full card. Capture the actual
			# charging phase and record the same HUD model the renderer consumes.
			var hud: Dictionary = teddy.get_hud_context()
			for skill: Dictionary in hud.get("stage3_boss_skill_hud_skills", []):
				if str(skill.get("id", "")) == "deadly_hug" and str(skill.get("status", "")) == "charging":
					_ring_sample = skill.duplicate(true)
					_expect(is_equal_approx(float(skill.cooldown_total), 60.0), "live hug HUD must use the 60-second total")
					_expect(is_equal_approx(float(skill.progress), 1.0 - float(skill.cooldown_remaining) / 60.0), "live hug ring must use the 60-second denominator")
					await _capture("teddy_hug_60sec_ring")
		# QA paddle assistance sustains a rally through real boss collision and
		# state update owners. Skill clocks, trigger conditions and scores stay live.
		var ball: Vector2 = _main.get("ball_pos")
		var player: Vector2 = _main.get("player_pos")
		var width := float(_main.get("player_paddle_width"))
		_main.set("player_pos", Vector2(clampf(ball.x - width * 0.5, 0.0, 760.0 - width), player.y))
		if not bool(_main.get("ball_active")) and now - last_serve_usec > 800000:
			_primary_pointer(true)
			primary_down = true
			last_serve_usec = now
		var enough := true
		for skill in TARGETS:
			enough = enough and (_events[skill] as Array).size() >= 2
		if enough:
			break
		if bool(scoreboard.pending_game_reset):
			break
	for skill: String in TARGETS:
		var times: Array = _events[skill]
		_expect(times.size() >= 2, "live Teddy match must observe first and repeat activation: " + skill)
		for index in range(1, times.size()):
			_expect(float(times[index]) - float(times[index - 1]) >= float(TARGETS[skill]) - 0.1, "repeat interval below accepted cooldown: " + skill)
	_expect(_captures.has("teddy_hug_60sec_ring"), "60-second cooldown ring capture required")
	_write_result({"events_sec": _events, "targets_sec": TARGETS, "assistance": "player paddle tracking and live primary-click serve", "hug_ring_hud": _ring_sample, "captures": _captures})
	print("[FB23CTeddyLive] events=%s" % JSON.stringify(_events))

func _primary_pointer(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = Vector2(root.size) * Vector2(0.5, 0.88)
	Input.parse_input_event(event)

func _capture(name: String) -> void:
	await RenderingServer.frame_post_draw
	var capture := root.get_texture().get_image()
	var path := _output.path_join(name + ".png")
	_expect(capture != null, "capture image must exist: " + name)
	_expect(capture != null and capture.get_size() == VIEW_SIZE, "capture must be 2020x1246: " + name)
	_capture_images[name] = capture
	_captures[name] = path
	print("[FB23CCapture] %s" % path)

func _write_result(result: Dictionary) -> void:
	# Encode and write only after timed gameplay has ended. Keep screenshot
	# PNG compression and disk I/O out of the first-map frame measurements.
	for name: String in _capture_images:
		var capture: Image = _capture_images[name]
		_expect(capture != null and capture.save_png(str(_captures[name])) == OK, "capture must save: " + name)
	_capture_images.clear()
	result["failures"] = _failures
	var file := FileAccess.open(_output.path_join("result.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "\t"))
	file.close()
	_result_written = true

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

func _finish() -> void:
	_expect(_result_written, "QA case must reach its result assertions")
	if _trace != null:
		_trace.close()
	# QA-only workaround: the CF-owned presentation destructor synchronously
	# detaches its root-parented host while MainScene teardown locks that parent.
	# Detach before scene teardown; keep the production defect unchanged.
	if is_instance_valid(_registry):
		var tower: Object = _registry.get_cached_instance("tower_ascent_flow_owner")
		if tower != null:
			var modal: Object = tower.get("_node_modal_state")
			var presentation: Object = modal.get("_guardian_spring_presentation") if modal != null else null
			var host: Node = presentation.get_ritual_fx_host() if presentation != null else null
			if is_instance_valid(host) and host.get_parent() != null:
				host.detach_from_parent()
				print("[FB23CQAWorkaround] ritual host detached before scene teardown; production defect remains")
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback23_c_production_qa: ok case=" + _case)
	var coordinator: Node = root.get_node_or_null("ApplicationQuitCoordinator")
	if coordinator != null:
		coordinator.request_quit(0 if _failures.is_empty() else 1)
	else:
		quit(0 if _failures.is_empty() else 1)

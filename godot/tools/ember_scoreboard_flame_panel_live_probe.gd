extends "res://tools/stutter_f_battle_perf_probe.gd"

# Real MainScene boot and score-event/process/physics owners; only the scoring
# contact is injected. This probe observes serve state without changing it.
func _measure_steady() -> void:
	_ember_rules_fixture = true
	if not preload("res://tools/stutter_f_ember_rules_fixture.gd").prepare(_registry, _scene):
		_finish("Ember fixture could not enter real battle", false)
		return
	var tower: Object = _registry.get_instance("tower_ascent_flow_owner")
	var run: Object = tower.get_ember_run_state()
	var score: Object = _registry.get_instance("match_score_state")
	var ember: Object = _registry.get_instance("ember_run_life_state")
	var board: Object = _registry.get_instance("scoreboard_state")
	var round_state: Object = _registry.get_instance("round_flow_state")
	score.configure_ember_goal(7, 3)
	ember.begin_battle(run, score)
	# Enter a served rally through the real round owner, then score once.
	round_state.begin_serve(Time.get_ticks_msec())
	_scene.set("ball_active", false)
	_registry.get_instance("battle_scene_match_event_driver").handle_score_event("player", _scene, _registry)
	var started := Time.get_ticks_msec()
	var frames: Array[Dictionary] = []
	var overlap := 0
	var active_frames := 0
	var captured := false
	while Time.get_ticks_msec() - started < 2400:
		var active: bool = board.is_active()
		var waiting: bool = round_state.is_waiting_for_serve()
		var elapsed := Time.get_ticks_msec() - started
		frames.append({"msec": elapsed, "timer": board.get_timer(), "active": active, "waiting": waiting})
		print("EMBER_PANEL_FRAME msec=%d timer=%.6f active=%s waiting=%s" % [elapsed, board.get_timer(), active, waiting])
		if active:
			active_frames += 1
			if waiting:
				overlap += 1
		if not captured and active and board.get_timer() >= 0.82:
			await RenderingServer.frame_post_draw
			_save_capture("live_boss_loss.png")
			captured = true
		_scene.set("ball_active", false)
		await process_frame
	_result["ember_panel_probe"] = {"frames": frames, "active_frames": active_frames,
		"overlap_frames": overlap, "captured": captured, "injected_score_contacts": 1}
	var valid: bool = active_frames > 10 and captured and score.player_score == 1 and ember.boss_current == 2
	if valid:
		print("EMBER_PANEL_LIVE_PROBE_OK active_frames=%d waiting_overlap_frames=%d" % [active_frames, overlap])
	_finish("Ember scoreboard serve-wait observation", valid)

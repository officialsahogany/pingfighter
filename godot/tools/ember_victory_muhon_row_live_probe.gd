extends "res://tools/stutter_f_battle_perf_probe.gd"

const RowFx := preload("res://scripts/hud/ember_victory_fx_host.gd")
var _row_captures: Array[Dictionary] = []


func _measure_steady() -> void:
	var dimensions := OS.get_environment("EMBER_ROW_RESOLUTION").split("x")
	root.size = Vector2i(int(dimensions[0]), int(dimensions[1]))
	await process_frame
	await process_frame
	_ember_rules_fixture = true
	if not preload("res://tools/stutter_f_ember_rules_fixture.gd").prepare(_registry, _scene):
		_finish("Ember fixture could not enter real battle", false)
		return
	var count := maxi(3, int(OS.get_environment("EMBER_ROW_COUNT")))
	var tower: Object = _registry.get_instance("tower_ascent_flow_owner")
	if not _prepare_durable_battle(tower):
		_finish("private durable checkpoint fixture preparation failed", false)
		return
	var run: Object = tower.get_ember_run_state()
	var score: Object = _registry.get_instance("match_score_state")
	var ember: Object = _registry.get_instance("ember_run_life_state")
	var board: Object = _registry.get_instance("scoreboard_state")
	var round_state: Object = _registry.get_instance("round_flow_state")
	score.configure_ember_goal(7, count)
	ember.begin_battle(run, score)
	var before: int = int(tower.get_run_state_snapshot().get("muhon", 0))
	for contact in range(count):
		round_state.begin_serve(Time.get_ticks_msec())
		_scene.set("ball_active", false)
		_registry.get_instance("battle_scene_match_event_driver").handle_score_event("player", _scene, _registry)
		var deadline := Time.get_ticks_msec() + 18000
		while Time.get_ticks_msec() < deadline:
			_scene.set("ball_active", false)
			await process_frame
			if board.is_ember_victory_transform_active() or (not board.is_active() and not board.is_final_victory_handoff_pending()):
				break
		var gate: Object = board.combat_checkpoint_gate
		print("EMBER_ROW_SCORE contact=%d score=%d boss=%d transform=%s active=%s timer=%.3f pending=%s gate=%s failure=%s" % [contact + 1, score.player_score, ember.boss_current, board.is_ember_victory_transform_active(), board.is_active(), board.get_timer(), board.is_final_victory_handoff_pending(), gate.wait_state if gate != null else "none", gate.failure_reason if gate != null else "none"])
		if gate != null and gate.wait_state == "failed":
			_finish("real score blocked by checkpoint: " + gate.failure_reason, false)
			return
	if not board.is_ember_victory_transform_active():
		_finish("real final score did not start transformation", false)
		return
	var host: Object = board.get_ember_victory_fx_host()
	var settled: int = int(tower.get_run_state_snapshot().get("muhon", 0))
	var valid: bool = score.player_score == count and settled == before + count and host.spawned_count == count
	# Capture readbacks must not skip intermediate phases. Freeze wall-driven
	# clocks only after the actual production scoring/handoff has started.
	Engine.time_scale = 0.0
	if OS.get_environment("EMBER_ROW_LOD") == "1":
		Engine.max_fps = 144
	await _capture_row(board, host, "row", RowFx.collection_start(count) - 0.08, settled)
	host.set("_playing", false)
	host.visible = false
	await process_frame
	await RenderingServer.frame_post_draw
	_row_captures.append(_save_capture("row_off.png"))
	host.set("_playing", true)
	await _capture_row(board, host, "flight", RowFx.collection_start(count) + 0.37, settled)
	host.set("_playing", false)
	host.visible = false
	await process_frame
	await RenderingServer.frame_post_draw
	_row_captures.append(_save_capture("flight_off.png"))
	host.set("_playing", true)
	await _capture_row(board, host, "arrival", RowFx.hud_arrival_time(count, 0) + 0.06, settled)
	var halos: Array = host.get("_halos")
	for halo: Sprite2D in halos:
		halo.modulate.a = 0.0
	# Disable automatic zero-delta samples during the OFF countercapture.
	host.set("_playing", false)
	await process_frame
	await RenderingServer.frame_post_draw
	_row_captures.append(_save_capture("arrival_off.png"))
	host.set("_playing", true)
	await _capture_row(board, host, "end", RowFx.total_duration(count) - 0.01, settled)
	if count == 8 and OS.get_environment("EMBER_ROW_PERF") == "1":
		await _measure_row_ab(host, count)
	var transform_px: Transform2D = root.get_final_transform() * host.get_global_transform_with_canvas()
	_result["ember_row"] = {"count": count, "before": before, "settled": settled,
		"injected_score_contacts": count, "captures": _row_captures, "lod": host.reduced_fx,
		"target": _vector(host.get("_target")), "radius": host.get("_target_radius"),
		"offset": _vector(host.get("_offset")), "game_size": _vector(host.get("_size")),
		"window": [host.window_rect.position.x, host.window_rect.position.y, host.window_rect.size.x, host.window_rect.size.y],
		"canvas_to_framebuffer": [transform_px.x.x, transform_px.x.y, transform_px.y.x, transform_px.y.y, transform_px.origin.x, transform_px.origin.y],
		"hud_available": host.hud_available, "duration": RowFx.total_duration(count)}
	valid = valid and host.hud_available and board.get_ember_victory_display_amount(settled) == settled
	Engine.time_scale = 1.0
	var finish_deadline := Time.get_ticks_msec() + 3000
	while board.is_ember_victory_transform_active() and Time.get_ticks_msec() < finish_deadline:
		await process_frame
	valid = valid and not board.is_ember_victory_transform_active() and not host.visible
	await RenderingServer.frame_post_draw
	_row_captures.append(_save_capture("handoff.png"))
	if valid:
		print("EMBER_VICTORY_ROW_LIVE_OK n=%d before=%d settled=%d captures=%d" % [count, before, settled, _row_captures.size()])
	_finish("Ember victory row production scoring and pixel capture", valid)


func _capture_row(board: Object, host: Object, label: String, time: float, settled: int) -> void:
	board.set("_victory_margin_elapsed", time)
	host.sample(time, 0.0)
	_scene.request_battle_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var receipt := _save_capture(label + ".png")
	receipt["phase"] = label
	receipt["elapsed"] = time
	receipt["display"] = board.get_ember_victory_display_amount(settled)
	receipt["arrived"] = host.arrived_count
	var positions: Array = []
	for body: Sprite2D in host.get("_flames"):
		if body.visible:
			positions.append(_vector(body.position))
	receipt["visible_orbs"] = positions
	_row_captures.append(receipt)
	print("EMBER_ROW_CAPTURE ", JSON.stringify(receipt))


func _vector(value: Vector2) -> Array:
	return [value.x, value.y]


func _prepare_durable_battle(tower: Object) -> bool:
	# The older panel probe stops before score-save completion. This final-victory
	# probe needs a real durable base and prepared checkpoint owners, like S7 P1.
	var fixture := preload("res://tests/support/tower_ascent_run_save_fixture.gd").new()
	var snapshots: Dictionary = fixture.build(_output_dir)
	if not fixture.failures.is_empty():
		print("EMBER_ROW_PREP_FAIL fixture=", fixture.failures)
		return false
	var base: Dictionary = snapshots.MAP_TRANSITION
	if not tower.restore_snapshot(base):
		print("EMBER_ROW_PREP_FAIL restore")
		return false
	var boss_registry := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd").new()
	var encounter: Dictionary = {}
	var wanted_variant := str(_scene.get("stage1_boss_variant"))
	if wanted_variant.is_empty():
		wanted_variant = "dalji"
	for node: Dictionary in tower.get_graph_nodes():
		var candidate: Dictionary = boss_registry.resolve_battle_encounter_for_node(node)
		if int(candidate.get("stage", 0)) != 1 or str(candidate.get("variant", "")) != wanted_variant:
			continue
		encounter = candidate
		tower.set("_current_node_id", str(node.id))
		tower.set("_route_source_node_id", str(node.id))
		tower.set("_route_target_ids", tower.call("_outgoing_target_ids", str(node.id)))
		tower.set("_selected_target_id", "")
		tower.call("_refresh_route_target_cache")
		break
	if encounter.is_empty():
		print("EMBER_ROW_PREP_FAIL encounter stage1=", _scene.get("stage1_boss_variant"), " nodes=", tower.get_graph_nodes().size())
		return false
	tower.set("_phase", 0)
	tower.set("_active", false)
	tower.set("_active_owner", _scene)
	tower.set("_active_registry", _registry)
	if not tower.combat_checkpoint_gate.prepare_owners(_scene, _registry):
		print("EMBER_ROW_PREP_FAIL owners")
		return false
	var session: Dictionary = fixture.session(base)
	session.stage_boss_variant = str(encounter.get("variant", ""))
	var selection: Node = root.get_node("GameSelectionState")
	for key: String in session:
		selection.set(key, session[key])
	var service: Node = root.get_node("TowerRunSaveCoordinator")
	var store := preload("res://scripts/tower_ascent/tower_ascent_run_save_store.gd").new()
	var path := _output_dir.path_join("row_checkpoint.cfg")
	if not service.set_save_path(path):
		print("EMBER_ROW_PREP_FAIL path dirty=", service.is_dirty())
		return false
	store.set_save_path(path)
	var saved: Dictionary = store.save(session, base)
	if not bool(saved.get("ok", false)):
		print("EMBER_ROW_BASE_SAVE ", saved)
		return false
	var loaded: Dictionary = store.load()
	if not loaded.get("found", false) or not service.adopt_loaded_snapshot(base, int(loaded.generation)):
		print("EMBER_ROW_PREP_FAIL load/adopt ", loaded)
		return false
	if not tower.configure_ember_battle(_registry):
		print("EMBER_ROW_PREP_FAIL configure")
		return false
	tower.combat_checkpoint_gate.begin_entry(encounter)
	print("EMBER_ROW_DURABLE_BASE generation=%d run=%s" % [loaded.generation, base.run_id])
	return true


func _measure_row_ab(host: Object, count: int) -> void:
	# Filled by the paired sampler below; no PNG readback during timed legs.
	var legacy: Object = load("res://tools/fixtures/ember_victory_legacy_7b.gd").new()
	legacy.prewarm(16)
	legacy.attach_to_canvas(host.get_parent().get_parent())
	legacy.sync_layout(_scene, host.get("_offset"), host.get("_size"))
	var row_host := RowFx.new()
	row_host.prewarm(16)
	row_host.attach_to_canvas(host.get_parent().get_parent())
	row_host.sync_layout(_scene, host.get("_offset"), host.get("_size"))
	row_host.sync_hud_target(host.get("_target"), host.get("_target_radius"), false)
	host.set("_playing", false)
	host.visible = false
	var all_legs: Array[Dictionary] = []
	for leg in range(4):
		var candidate := leg == 1 or leg == 2
		var sampled: Object = row_host if candidate else legacy
		row_host.visible = candidate
		legacy.visible = not candidate
		sampled.begin(count)
		var duration: float = RowFx.total_duration(count) if candidate else 2.4
		var costs: Array[int] = []
		for frame in range(240):
			await process_frame
			var started: int = _logger.begin_sample()
			sampled.sample(duration * float(frame) / 239.0, duration / 239.0)
			var cost: int = Time.get_ticks_usec() - started
			_logger.finish_sample("process.ember_row_ab.candidate" if candidate else "process.ember_row_ab.baseline", started)
			costs.append(cost)
		var total := 0
		for cost in costs:
			total += cost
		var row := {"leg": leg, "candidate": candidate, "samples_usec": costs, "mean_ms": total / 240000.0}
		all_legs.append(row)
		print("EMBER_ROW_PERF leg=%d candidate=%s mean_ms=%.6f" % [leg, candidate, row.mean_ms])
	legacy.tear_down(true)
	row_host.tear_down(true)
	host.set("_playing", true)
	host.sample(RowFx.total_duration(count) - 0.01, 0.0)
	_result["ember_row_perf"] = all_legs

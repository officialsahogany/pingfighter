extends "res://tools/feedback23_r1_meta_perf_probe.gd"

const Boot := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
const MatchFlow := preload("res://scripts/core/battle_scene_match_flow_driver.gd")
const FlowFixture := preload("res://tests/tower_ascent_vertical_slice_smoke.gd")

class PrepareOwner extends Node2D:
	var current_stage := 4
	var selected_character_type := "viper"
	var gameplay_modules: Object = null
	var player_score := 7
	var boss_score := 3
	var ball_position := Vector2(310, 420)
	var chance_gems_count := 0
	var chance_gems_max := 5
	func request_battle_redraw() -> void:
		queue_redraw()


func _measure(size: Vector2i) -> bool:
	root.size = size
	var owner := PrepareOwner.new()
	root.add_child(owner)
	var selection: Object = owner.get_node_or_null("/root/GameSelectionState")
	if selection == null:
		push_error("FB23 prepare requires the production selection autoload")
		return false
	selection.request_tower_start_card_entry()
	selection.debug_set_tower_map_seed(59001)
	if int(selection.get_selection().get("tower_map_seed", 0)) != 59001:
		push_error("FB23 prepare seed mismatch")
		return false
	var logger := FrameMetrics.new()
	logger.log_checked = true
	logger.log_enabled = true
	var registry := CaptureRegistry.new()
	var flow := FlowOwner.new()
	var driver := MatchFlow.new()
	var transition := FlowFixture.FakeTransition.new()
	registry.instances = {"tower_ascent_flow_owner": flow,
		"battle_scene_match_flow_driver": driver,
		"battle_perf_logger": logger,
		"runtime_perk_state": FlowFixture.FakeTowerModalRuntime.new(),
		"battle_scene_match_event_driver": transition}
	owner.gameplay_modules = registry
	# Isolate graph/preparation from already-loaded stage-entry image resources.
	# Report this excluded priming separately; this is not a cold-boot acceptance.
	var started := Time.get_ticks_usec()
	var cold_boot_assets := OS.get_cmdline_user_args().has("--cold-boot-assets")
	if not cold_boot_assets:
		flow.call("_prewarm_map_scroll_assets")
		flow.prewarm_guardian_spring_presentation_assets()
		flow.prewarm_campfire_presentation_assets()
		flow.prewarm_rpg_dialogue_chrome_assets()
		flow.get("_route_pickup_state").prewarm_candidates()
	var priming_usec := Time.get_ticks_usec() - started
	var boot := Boot.new()
	# Reuse the existing deterministic selector-flight fixture to reach COMBAT;
	# boot and victory preparation themselves retain the in-tree Node owner.
	var route_owner := FlowFixture.FakeOwner.new()
	route_owner.selection_state = selection
	var boot_steps: Array[Dictionary] = []
	var c_present := boot.has_method("_prewarm_tower_new_run_map")
	var accepted := true
	if c_present:
		accepted = false
		for index in range(512):
			logger.pending.clear()
			logger.recording = true
			started = Time.get_ticks_usec()
			var done: bool = bool(boot.call("_prewarm_tower_new_run_map", owner, Callable(registry, "get_instance")))
			var elapsed := Time.get_ticks_usec() - started
			logger.recording = false
			var detail := str(flow.get_new_run_map_prewarm_detail()) if flow.has_method("get_new_run_map_prewarm_detail") else "legacy_monolithic"
			boot_steps.append({"index": index, "usec": elapsed, "detail": detail, "done": done, "leaves": logger.pending.duplicate()})
			if done:
				accepted = true
				break
			await process_frame
		if accepted:
			accepted = bool(driver.call("try_start_tower_new_run_map", registry, route_owner))
		if accepted:
			flow.set_map_overlay_fade_progress_for_qa(1.0)
			flow.call("_mark_new_run_map_visible")
			for index in range(180):
				flow.update_selective(1.0 / 60.0, route_owner)
			flow.debug_launch_at_target(0)
			var flight_seconds: float = (
				FlowFixture.TowerAscentNodeArrivalTestFixture.REFERENCE_FLIGHT_SECONDS
				* FlowFixture.TowerAscentNodeArrivalTestFixture.REFERENCE_SERVE_SPEED_PER_SECOND
				/ maxf(1.0, FlowFixture.TowerAscentTuning.TEMP_ROUTE_AIM_SERVE_SPEED_PER_SECOND)
			)
			flow.update_selective(flight_seconds, route_owner)
			for index in range(600):
				flow.update_selective(1.0 / 60.0, route_owner)
				if not flow.is_active():
					break
			accepted = not flow.is_active() and flow.get_phase_name() == "COMBAT" and transition.tower_begin_calls == 1
	if not accepted:
		print("FB23_R1_ROUTE_RED phase=%s active=%s transitions=%d prepare=%s" % [flow.get_phase_name(), flow.is_active(), transition.tower_begin_calls, flow.get_last_prepare_status()])
		push_error("FB23 prepare fixture did not reach production first combat")
		flow.get("_modal_lifecycle").leave()
		flow.call("_reset_runtime_state")
		owner.gameplay_modules = null
		registry.instances.clear()
		owner.queue_free()
		await process_frame
		return false
	var graph_present_before: bool = not flow.get_graph_nodes().is_empty()
	logger.pending.clear()
	logger.recording = true
	started = Time.get_ticks_usec()
	accepted = bool(driver.call("_prepare_tower_ascent_vertical_slice", registry, owner))
	var victory_usec := Time.get_ticks_usec() - started
	logger.recording = false
	var victory_leaves := logger.pending.duplicate()
	var boot_max := 0
	for step: Dictionary in boot_steps:
		boot_max = maxi(boot_max, int(step.usec))
	var generator: Object = flow.get("_map_generator")
	var generation_receipt: Dictionary = generator.get_tower_generation_receipt() if generator.has_method("get_tower_generation_receipt") else {}
	var report := {"schema": 1, "acceptance": "diagnostic_only",
		"cold_boot_assets": cold_boot_assets,
		"budget": {"boot_limit_usec": 24000, "boot_max_usec": boot_max,
			"victory_limit_usec": 8000, "victory_usec": victory_usec,
			"passed": boot_max <= 24000 and victory_usec <= 8000},
		"graph_generation": generation_receipt,
		"selector_flight": "existing deterministic RefCounted fixture",
		"c_present": c_present, "map_seed": 59001, "size": [size.x, size.y], "static_asset_priming_usec": priming_usec,
		"boot_steps": boot_steps, "victory_prepare_usec": victory_usec,
		"victory_leaves": victory_leaves, "accepted": accepted,
		"first_combat_transitions": transition.tower_begin_calls,
		"graph_present_before_victory": graph_present_before,
		"prepare_status": flow.get_last_prepare_status()}
	var file := FileAccess.open(_output.path_join("prepare.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print("FB23_R1_PREPARE c_present=%s boot_steps=%d victory_us=%d accepted=%s" % [c_present, boot_steps.size(), victory_usec, accepted])
	flow.get("_modal_lifecycle").leave()
	flow.call("_reset_runtime_state")
	owner.gameplay_modules = null
	registry.instances.clear()
	owner.queue_free()
	await process_frame
	return accepted

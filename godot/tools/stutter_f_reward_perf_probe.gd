extends "res://tools/tower_reward_pick_visual_qa.gd"

# Reuse the visual QA fixtures, but traverse BattleSceneDrawer -> loot owner ->
# reward owner -> production renderer. No timer surrounds a fake draw helper.
const SAMPLE_FRAMES := 200
const WARM_FRAMES := 20
const TARGET_LABEL := "draw.scene.tower_reward_pick"

var _probe_viewport: SubViewport = null
var _probe_reward_state: Object = null

class FrameLogger:
	extends "res://scripts/core/battle_perf_logger.gd"
	var capturing := false
	var frame_costs := PackedInt64Array()
	var leaf_costs: Dictionary = {}
	var pending_leaf_costs: Dictionary = {}

	func _store_sample(label: String, elapsed_usec: int) -> void:
		super._store_sample(label, elapsed_usec)
		if not capturing:
			return
		if label == "draw.scene.tower_reward_pick":
			frame_costs.append(elapsed_usec)
			# A card leaf occurs several times in one draw. Sum within that draw
			# before taking percentiles; per-card p95 is not frame contribution.
			for leaf: String in pending_leaf_costs:
				if not leaf_costs.has(leaf):
					var previous_frames: Array = []
					previous_frames.resize(frame_costs.size() - 1)
					previous_frames.fill(0)
					leaf_costs[leaf] = previous_frames
			for leaf: String in leaf_costs:
				leaf_costs[leaf].append(int(pending_leaf_costs.get(leaf, 0)))
			pending_leaf_costs.clear()
		if label.begins_with("draw.reward_pick."):
			pending_leaf_costs[label] = int(pending_leaf_costs.get(label, 0)) + elapsed_usec


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail_probe("real Vulkan window required")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail_probe("Vulkan device required")
		return
	if not OS.get_user_data_dir().replace("\\", "/").begins_with(
		OS.get_environment("APPDATA").replace("\\", "/") + "/"
	) or not OS.get_environment("APPDATA").contains("stutter_f_probe_"):
		_fail_probe("isolated user data wrapper required")
		return
	Engine.max_fps = 72
	LanguageSettings.set_test_locale_override("ko")
	var result_dir := OS.get_environment("STUTTER_F_PROBE_OUTPUT")
	if result_dir.is_empty() or DirAccess.make_dir_recursive_absolute(result_dir) != OK:
		_fail_probe("output directory unavailable")
		return
	var results: Array[Dictionary] = []
	var sets: Array[Dictionary] = [
		{"name": "general", "choices": _build_general_choices()},
		{"name": "vision", "choices": _build_vision_choices()},
		{"name": "dowsing_five", "choices": _build_dowsing_five_card_choices()},
	]
	for choice_set in sets:
		var result: Dictionary = await _measure_choice_set(choice_set, result_dir)
		if result.is_empty():
			return
		results.append(result)
	var output := {
		"schema": 3,
		"acceptance": "diagnostic_only",
		"source_fixture": "9a0144540 reward probe; no deferred cache runtime imported",
		"leaf_alignment": "one value per target draw; repeated leaf calls summed; absent calls zero",
		"cache_reverse": OS.get_environment("STUTTER_F3_REWARD_CACHE_REVERSE") == "1",
		"route": "BattleSceneDrawer/VictoryLootPhaseState/TowerRewardPickState/RuntimePerkOverlayRenderer",
		"renderer": RenderingServer.get_current_rendering_method(),
		"size": [760, 750], "warm_frames": WARM_FRAMES,
		"sample_frames": SAMPLE_FRAMES, "results": results,
	}
	var file := FileAccess.open(result_dir.path_join("reward.json"), FileAccess.WRITE)
	if file == null:
		_fail_probe("cannot write result")
		return
	file.store_string(JSON.stringify(output, "\t"))
	file.close()
	LanguageSettings.set_test_locale_override("")
	print("stutter_f_reward_perf_probe: measured_sets=3 frames_per_set=200 route=production")
	print("stutter_f_reward_perf_probe: ok")
	quit(0)


func _measure_choice_set(choice_set: Dictionary, result_dir: String) -> Dictionary:
	seed(90503)
	var registry := CaptureRegistry.new()
	var flow := CaptureFlowOwner.new()
	var runtime_state := RuntimePerkState.new()
	runtime_state.runtime_skill_levels = {
		"common_swiftness": 2, "megingjord": 1, "dowsing_goggles": 3,
	}
	var renderer_proxy := ProductionRendererProxy.new()
	renderer_proxy.renderer.set_training_stat_preview_draw_msec_for_tests(200)
	var logger := FrameLogger.new()
	logger.log_checked = true
	logger.log_enabled = true
	if logger.has_method("debug_enable_frame_ring"):
		logger.call("debug_enable_frame_ring", false)
	logger.log_interval_checked = true
	logger.log_interval_sec = 3600.0
	registry.instances = {
		"battle_scene_readiness_controller": CaptureReadiness.new(),
		"battle_view_layout": BattleViewLayout.new(),
		"tower_ascent_flow_owner": flow,
		"runtime_perk_state": runtime_state,
		"runtime_perk_catalog": RuntimePerkCatalog.new(),
		"runtime_perk_overlay_renderer": renderer_proxy,
		"runtime_perk_icon_renderer": RuntimePerkIconRenderer.new(),
		"battle_perf_logger": logger,
	}
	var choices: Array[Dictionary] = []
	for choice: Dictionary in choice_set["choices"]:
		choices.append(choice.duplicate(true))
	var offer_builder := CaptureOfferBuilder.new()
	offer_builder.offer = {
		"accepted": true, "boss_slot_id": "floor_01_dalji",
		"choices": choices, "requested_card_count": choices.size(),
	}
	var reward_state := TowerRewardPickState.new()
	_probe_reward_state = reward_state
	reward_state.set("_offer_builder", offer_builder)
	var owner := CaptureOwner.new()
	if not reward_state.start(owner, registry, Callable()):
		_fail_probe("reward owner start rejected")
		return {}
	reward_state.update(1.0)
	var loot := VictoryLootPhaseState.new()
	loot.active = true
	loot.set("_reward_pick_state", reward_state)
	registry.instances["victory_loot_phase_state"] = loot
	var viewport := SubViewport.new()
	_probe_viewport = viewport
	viewport.size = COMPACT_GAME_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := ProductionRewardCanvas.new(registry, Vector2(COMPACT_GAME_SIZE))
	viewport.add_child(canvas)
	for index in range(WARM_FRAMES + SAMPLE_FRAMES):
		logger.capturing = index >= WARM_FRAMES
		canvas.queue_redraw()
		await RenderingServer.frame_post_draw
		logger.capturing = false
		await process_frame
	if logger.frame_costs.size() != SAMPLE_FRAMES:
		_fail_probe("expected 200 actual draw samples, got %d" % logger.frame_costs.size())
		return {}
	# HEAD does not contain the deferred F3 cache/leaf instrumentation candidate.
	# Target draw count is mandatory; optional leaf coverage is reported as missing.
	if canvas.production_draw_count < SAMPLE_FRAMES or renderer_proxy.reward_pick_draw_count < SAMPLE_FRAMES:
		_fail_probe("production reward renderer did not execute for every sample")
		return {}
	var capture := viewport.get_texture().get_image()
	var set_name := str(choice_set["name"])
	if capture == null or capture.get_size() != COMPACT_GAME_SIZE:
		_fail_probe("760x750 capture unavailable")
		return {}
	if capture.save_png(result_dir.path_join(set_name + ".png")) != OK:
		_fail_probe("capture write failed")
		return {}
	var costs := logger.frame_costs.duplicate()
	costs.sort()
	var result := {
		"set": set_name, "count": costs.size(),
		"p95_usec": costs[189], "max_usec": costs[costs.size() - 1],
		"costs_usec": Array(logger.frame_costs), "leaf_costs_usec": logger.leaf_costs,
		"leaf_coverage_complete": logger.leaf_costs.has("draw.reward_pick.renderer.cards"),
		"production_draws": canvas.production_draw_count,
		"renderer_draws": renderer_proxy.reward_pick_draw_count,
		"p95_le_4ms": costs[189] <= 4000,
	}
	print("[StutterF3] set=%s n=%d p95=%dus max=%dus cache_reverse=%s" % [
		set_name, costs.size(), costs[189], costs[costs.size() - 1],
		OS.get_environment("STUTTER_F3_REWARD_CACHE_REVERSE") == "1",
	])
	reward_state.reset()
	_probe_reward_state = null
	get_root().remove_child(viewport)
	viewport.queue_free()
	_probe_viewport = null
	await process_frame
	return result


func _fail_probe(message: String) -> void:
	push_error("stutter_f_reward_perf_probe: " + message)
	if _probe_reward_state != null:
		_probe_reward_state.reset()
	_probe_reward_state = null
	if is_instance_valid(_probe_viewport):
		get_root().remove_child(_probe_viewport)
		_probe_viewport.queue_free()
	_probe_viewport = null
	call_deferred("_finish_failed_probe")


func _finish_failed_probe() -> void:
	# Let failed-case locals and the owned capture viewport release before quit.
	await process_frame
	await process_frame
	LanguageSettings.set_test_locale_override("")
	quit(1)

extends "res://tools/tower_reward_pick_visual_qa.gd"

const FlowOwner := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const MetaPerf := preload("res://scripts/core/meta_screen_perf.gd")
const UiFixture := preload("res://tests/ui007_node_modal_unified_button_smoke.gd")
const SAMPLES := 120
const WARMUP := 20
var _output := ""
var _case_name := "reward"
var _size := Vector2i(3840, 2160)
var _require_leaves := false
var _rows: Array[Dictionary] = []

class FrameMetrics extends "res://scripts/core/battle_perf_logger.gd":
	var target := "draw.scene.tower_reward_pick"
	var recording := false
	var pending: Dictionary = {}
	var frames: Array[Dictionary] = []
	func _store_sample(label: String, elapsed_usec: int) -> void:
		if not recording:
			return
		pending[label] = int(pending.get(label, 0)) + elapsed_usec
		if label == target:
			frames.append(pending.duplicate())
			pending.clear()

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--require-leaves":
			_require_leaves = true
		if arg.begins_with("--output-dir="):
			_output = arg.trim_prefix("--output-dir=")
		if arg.begins_with("--case="):
			_case_name = arg.trim_prefix("--case=")
		if arg.begins_with("--size="):
			var dimensions := arg.trim_prefix("--size=").split("x")
			_size = Vector2i(int(dimensions[0]), int(dimensions[1]))
	if _output.is_empty() or RenderingServer.get_rendering_device() == null:
		push_error("FB23 R1 requires output directory and real Vulkan window")
		quit(1)
		return
	Engine.max_fps = 72
	LanguageSettings.set_test_locale_override("ko")
	Flags.debug_set_vertical_slice_enabled(true)
	DirAccess.make_dir_recursive_absolute(_output)
	var admission_path := _output.path_join("priority_admitted.json")
	var deadline := Time.get_ticks_msec() + 30000
	while not FileAccess.file_exists(admission_path):
		if Time.get_ticks_msec() > deadline:
			push_error("FB23 child priority admission timed out")
			quit(1)
			return
		await process_frame
	var admitted: Variant = JSON.parse_string(FileAccess.get_file_as_string(admission_path).trim_prefix("\ufeff"))
	if not admitted is Dictionary or int(admitted.get("pid", 0)) != OS.get_process_id() or admitted.get("priority", "") != "BelowNormal":
		push_error("FB23 invalid child priority admission")
		quit(1)
		return
	for size in [_size]:
		if not await _measure(size):
			quit(1)
			return
	var file := FileAccess.open(_output.path_join("measurements.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"schema": 1, "case": _case_name,
		"acceptance": "diagnostic_only", "samples": SAMPLES, "warmup": WARMUP,
		"renderer": RenderingServer.get_current_rendering_method(), "rows": _rows}, "\t"))
	file.close()
	LanguageSettings.set_test_locale_override("")
	Flags.debug_set_vertical_slice_enabled(false)
	print("feedback23_r1_meta_perf_probe: ok case=%s rows=%d" % [_case_name, _rows.size()])
	quit(0)

func _measure(size: Vector2i) -> bool:
	seed(90503)
	var logger := FrameMetrics.new()
	logger.log_checked = true
	logger.log_enabled = true
	var registry := CaptureRegistry.new()
	registry.instances = {
		"battle_scene_readiness_controller": CaptureReadiness.new(),
		"battle_view_layout": BattleViewLayout.new(),
		"battle_perf_logger": logger,
	}
	var reward: Object = null
	var flow: Object = null
	var prepare_usec := 0
	var construction_usec := 0
	var prepare_leaves: Dictionary = {}
	if _case_name in ["reward", "external"]:
		var runtime := RuntimePerkState.new()
		runtime.runtime_skill_levels = {"common_swiftness": 2, "megingjord": 1, "dowsing_goggles": 3}
		var renderer := ProductionRendererProxy.new()
		renderer.renderer.set_training_stat_preview_draw_msec_for_tests(200)
		registry.instances.merge({
			"tower_ascent_flow_owner": CaptureFlowOwner.new(),
			"runtime_perk_state": runtime,
			"runtime_perk_catalog": RuntimePerkCatalog.new(),
			"runtime_perk_overlay_renderer": renderer,
			"runtime_perk_icon_renderer": RuntimePerkIconRenderer.new(),
		})
		var choices := _build_general_choices()
		choices.resize(3)
		var builder := CaptureOfferBuilder.new()
		builder.offer = {"accepted": true, "boss_slot_id": "floor_01_dalji", "choices": choices, "requested_card_count": 3}
		reward = TowerRewardPickState.new()
		reward.set("_offer_builder", builder)
		var started := Time.get_ticks_usec()
		if not reward.start(CaptureOwner.new(), registry, Callable()):
			push_error("FB23 reward production owner start failed")
			return false
		prepare_usec = Time.get_ticks_usec() - started
		reward.update(1.0)
		var loot := VictoryLootPhaseState.new()
		loot.active = true
		loot.set("_reward_pick_state", reward)
		registry.instances["victory_loot_phase_state"] = loot
		if _case_name == "external":
			logger.target = "draw.scene.reward_external_modal"
			renderer.renderer.prewarm_assets()
			registry.instances["runtime_perk_overlay_renderer"] = renderer.renderer
			runtime.choice_active = true
			runtime.pending_unlock_swap = {
				"unlocks_skill": "dive_strike", "new_name": "천뢰진각",
				"candidates": [{"skill_id": "shadow_step", "name": "선풍각"},
					{"skill_id": "marshal_kick", "name": "무영발"},
					{"skill_id": "blade_rush", "name": "월영참"}],
				"dialog_title": "초식 교체", "dialog_new_label": "새 초식: {name}",
				"dialog_hint": "교체할 초식을 선택하세요",
			}
			reward.set("_pending_external_kind", "vision_swap")
	elif _case_name == "node":
		logger.target = "draw.scene.tower_fullscreen_map"
		flow = UiFixture.ProbeFlow.new()
		var actions: Array[Dictionary] = []
		for index in range(6):
			actions.append({"id": "fixture:%d" % index, "label": "초식 %d" % (index + 1),
				"enabled": true, "payload": {"choice": {"name": "초식 %d" % (index + 1)}}})
		flow.modal.set_clock_msec_for_tests(1000)
		flow.modal.open("fb23-r1-shop", "shop", {"gold": 2400, "muhon": 20}, actions)
		registry.instances["tower_ascent_flow_owner"] = flow
	else:
		logger.target = "draw.scene.tower_fullscreen_map"
		var started := Time.get_ticks_usec()
		flow = FlowOwner.new()
		construction_usec = Time.get_ticks_usec() - started
		started = Time.get_ticks_usec()
		logger.recording = true
		if not flow.begin_vertical_slice(null, Callable(), {"run_id": "fb23-r1", "map_seed": 83521, "registry": registry}):
			push_error("FB23 map production flow start failed")
			return false
		if not flow.open_map_overlay(null, null):
			push_error("FB23 map overlay did not open")
			return false
		flow.set_map_overlay_fade_progress_for_qa(1.0)
		if not is_zero_approx(float(flow.get_fullscreen_fade_alpha())):
			push_error("FB23 map must be fully uncovered before first measured draw")
			return false
		if _case_name == "map_title":
			var reveal: Object = flow.get("_floor_reveal_state")
			reveal.begin_if_needed(2, 1)
			reveal.begin_visible_animation()
			for step in range(8):
				reveal.update(0.1)
		prepare_usec = Time.get_ticks_usec() - started
		prepare_leaves = logger.pending.duplicate()
		logger.pending.clear()
		logger.recording = false
		registry.instances["tower_ascent_flow_owner"] = flow
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := ProductionRewardCanvas.new(registry, Vector2(size))
	viewport.add_child(canvas)
	var map_prewarm_steps: Array[int] = []
	if OS.get_cmdline_user_args().has("--prewarm-map") and _case_name in ["map", "map_title"]:
		canvas.visible = false
		for step in range(512):
			var started := Time.get_ticks_usec()
			var done: bool = flow.prewarm_new_run_map_render_step(canvas, registry)
			map_prewarm_steps.append(Time.get_ticks_usec() - started)
			if done:
				break
			await process_frame
		canvas.visible = true
	root.size = size
	var display := TextureRect.new()
	display.texture = viewport.get_texture()
	display.size = Vector2(size)
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(display)
	var cold: Array[Dictionary] = []
	for index in range(WARMUP + SAMPLES):
		logger.pending.clear()
		logger.recording = true
		canvas.queue_redraw()
		await RenderingServer.frame_post_draw
		logger.recording = false
		if index == WARMUP - 1:
			cold.assign(logger.frames)
			logger.frames.clear()
		await process_frame
	var frames := logger.frames.duplicate(true)
	var valid := frames.size() == SAMPLES
	if _require_leaves:
		var required: Array = {
			"reward": ["draw.reward_pick.model_snapshot", "draw.reward_pick.renderer.cards", "draw.reward_pick.stats.rows"],
			"external": ["draw.reward_external.swap.panel_blit", "draw.reward_external.swap.text"],
			"map": ["draw.tower_map.model", "draw.tower_map.nodes_marker"],
			"map_title": ["draw.tower_map.model", "draw.tower_map.floor_title.d_chrome", "draw.tower_map.floor_title.e_backdrop", "draw.tower_map.floor_title.e_overlay"],
			"node": ["draw.tower_map.button.chrome", "draw.tower_map.button.text"],
		}.get(_case_name, [])
		for frame: Dictionary in cold + frames:
			for label: String in required:
				if not frame.has(label):
					push_error("FB23_R1_MISSING_LEAF " + label)
					valid = false
					break
			if not valid:
				break
	var maxima: Dictionary = {}
	for frame: Dictionary in frames:
		for label: String in frame:
			maxima[label] = maxi(int(maxima.get(label, 0)), int(frame[label]))
	var cold_max := 0
	for frame: Dictionary in cold:
		cold_max = maxi(cold_max, int(frame.get(logger.target, 0)))
	var budget := {"limit_usec": 8000, "cold_max_usec": cold_max,
		"warm_max_usec": int(maxima.get(logger.target, 0)),
		"passed": cold_max <= 8000 and int(maxima.get(logger.target, 0)) <= 8000}
	var capture := viewport.get_texture().get_image()
	var png := "%s_%dx%d.png" % [_case_name, size.x, size.y]
	valid = valid and capture != null and capture.get_size() == size
	if capture != null:
		valid = capture.save_png(_output.path_join(png)) == OK and valid
	_rows.append({"size": [size.x, size.y], "prepare_usec": prepare_usec, "construction_usec": construction_usec, "prepare_leaves": prepare_leaves,
		"target": logger.target, "frames": frames, "cold_frames": cold,
		"max_usec": maxima, "capture": png, "valid": valid,
		"budget": budget,
		"map_prewarm_steps_usec": map_prewarm_steps,
		"production_draws": canvas.production_draw_count})
	print("FB23_R1_MEASURE case=%s size=%s frames=%d max_us=%d prepare_us=%d" % [
		_case_name, size, frames.size(), int(maxima.get(logger.target, -1)), prepare_usec])
	if reward != null:
		reward.reset()
	if flow != null:
		flow.get("_modal_lifecycle").leave()
		flow.call("_reset_runtime_state")
	registry.instances.clear()
	root.remove_child(display)
	display.queue_free()
	root.remove_child(viewport)
	viewport.queue_free()
	await process_frame
	if not valid:
		push_error("FB23 probe missing draws or capture")
	return valid

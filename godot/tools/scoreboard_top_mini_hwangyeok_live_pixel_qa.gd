extends SceneTree

# Windowed Vulkan capture and pixel gates for the production top-mini scoreboard.
# The 4K leg uses a 3840x2160 root render target even when the attached monitor
# is smaller, so layout, filtering, and pixel counts still run at the shipped
# fullscreen dimensions.

const MainScene := preload("res://scenes/main.tscn")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const BattleCoreTexturePaths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const GAME_SIZE := Vector2(760.0, 750.0)
const BOARD_ASPECT := 3.585
const OUTPUT_DIR := "res://../.tmp/codex_scoreboard_top_mini_hwangyeok/polish_v2"
const STRONG_MASK_ALPHA := 192.0 / 255.0

const VIEW_SPECS := [
	{"id": "window", "size": Vector2i(2020, 1246), "board": Vector2i(212, 59)},
	{"id": "4k", "size": Vector2i(3840, 2160), "board": Vector2i(366, 102)},
]

const STAGE_CAPTURE_PLANS := [
	{
		"stage": 1,
		"captures": [
			{"state": "normal", "player": 3, "boss": 1, "sparkle": false},
			{"state": "score_pulse_peak", "player": 3, "boss": 1, "sparkle": true},
			{"state": "deuce10", "player": 10, "boss": 10, "sparkle": false},
		],
	},
	{
		"stage": 5,
		"captures": [
			{"state": "normal", "player": 3, "boss": 1, "sparkle": false},
			{"state": "boss_matchpoint", "player": 2, "boss": 6, "sparkle": false},
		],
	},
	{
		"stage": 7,
		"captures": [
			{"state": "normal", "player": 3, "boss": 1, "sparkle": false},
			{"state": "player_matchpoint_sparkle", "player": 6, "boss": 2, "sparkle": true},
		],
	},
]

var _failures: Array[String] = []
var _capture_metrics: Dictionary = {}
var _capture_images: Dictionary = {}
var _frame_image: Image = null
var _glow_image: Image = null
var _view_layout: Object = BattleViewLayout.new()


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("windowed renderer required")
		call_deferred("_finish")
		return
	if RenderingServer.get_current_rendering_method() != "mobile":
		_fail("Vulkan mobile renderer required, got %s" % RenderingServer.get_current_rendering_method())
		call_deferred("_finish")
		return

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	_prewarm_scoreboard_textures()
	_verify_asset_alignment()
	if not _failures.is_empty():
		call_deferred("_finish")
		return

	_prepare_selection_state(1)
	var main_node: Node = MainScene.instantiate()
	root.add_child(main_node)
	for _frame in range(3):
		await process_frame
	for view_spec in VIEW_SPECS:
		var view_size: Vector2i = view_spec["size"]
		_set_view_geometry(view_size)
		for _frame in range(4):
			await process_frame
		for stage_plan in STAGE_CAPTURE_PLANS:
			await _capture_stage_plan(main_node, view_spec, stage_plan)
	main_node.queue_free()
	for _frame in range(5):
		await process_frame

	_verify_state_deltas()
	call_deferred("_finish")


func _prewarm_scoreboard_textures() -> void:
	for path in [
		BattleCoreTexturePaths.SCOREBOARD_TOP_MINI_HWANGYEOK_FRAME_TEXTURE_PATH,
		BattleCoreTexturePaths.SCOREBOARD_TOP_MINI_HWANGYEOK_GLOW_TEXTURE_PATH,
		BattleCoreTexturePaths.SCOREBOARD_TOP_MINI_HWANGYEOK_DIGITS_TEXTURE_PATH,
	]:
		var texture: Texture2D = ProjectResourceLoader.load_texture(path)
		_expect(texture != null, "scoreboard texture failed to prewarm: %s" % path)
	if _frame_image == null:
		_frame_image = Image.load_from_file(ProjectSettings.globalize_path(
			BattleCoreTexturePaths.SCOREBOARD_TOP_MINI_HWANGYEOK_FRAME_TEXTURE_PATH
		))
	if _glow_image == null:
		_glow_image = Image.load_from_file(ProjectSettings.globalize_path(
			BattleCoreTexturePaths.SCOREBOARD_TOP_MINI_HWANGYEOK_GLOW_TEXTURE_PATH
		))
	_expect(_frame_image != null and not _frame_image.is_empty(), "frame source image failed to load")
	_expect(_glow_image != null and not _glow_image.is_empty(), "glow source image failed to load")
	if _frame_image != null and _glow_image != null:
		_expect(_frame_image.get_size() == Vector2i(1176, 328), "frame source must stay 1176x328")
		_expect(_glow_image.get_size() == _frame_image.get_size(), "A/B source sizes must match")


func _verify_asset_alignment() -> void:
	if _frame_image == null or _glow_image == null:
		return
	var glow_outside_frame := 0
	var strong_mask_pixels := 0
	for y in range(_glow_image.get_height()):
		for x in range(_glow_image.get_width()):
			var glow_alpha: float = _glow_image.get_pixel(x, y).a
			if glow_alpha >= STRONG_MASK_ALPHA:
				strong_mask_pixels += 1
			if glow_alpha > 0.0 and _frame_image.get_pixel(x, y).a <= 0.0:
				glow_outside_frame += 1
	_expect(glow_outside_frame == 0, "A/B alignment must have zero glow pixels outside A alpha support")
	_expect(strong_mask_pixels > 0, "B must retain strong-alpha glow pixels")
	print("[TopMiniPixelQA] asset_alignment outside_a=%d strong_mask=%d" % [glow_outside_frame, strong_mask_pixels])


func _capture_stage_plan(main_node: Node, view_spec: Dictionary, stage_plan: Dictionary) -> void:
	var view_size: Vector2i = view_spec["size"]
	var stage: int = int(stage_plan["stage"])
	main_node.set_process(true)
	main_node.set_physics_process(true)
	_prepare_selection_state(stage)
	_set_view_geometry(view_size)
	_prepare_battle_scene(main_node, stage)
	# Battle initialization/teardown owns the shared resource cache. Refill A/B/C
	# after each real stage boot, then let texture_ready invalidate the retained key.
	_prewarm_scoreboard_textures()
	for _frame in range(10):
		await process_frame
	main_node.set_process(false)
	main_node.set_physics_process(false)

	for capture_spec in stage_plan["captures"]:
		_force_scoreboard_state(main_node, capture_spec)
		_request_redraw(main_node)
		for _frame in range(5):
			await process_frame
		await _save_capture(main_node, view_spec, stage, capture_spec)


func _prepare_selection_state(stage: int) -> void:
	var selection_state := root.get_node_or_null("GameSelectionState")
	if selection_state == null:
		return
	if selection_state.has_method("set_character"):
		selection_state.set_character({
			"id": "smasher",
			"runtime_id": "smasher",
			"name": "스매셔",
		})
	if selection_state.has_method("set_stage"):
		selection_state.set_stage(stage)
	if selection_state.has_method("set_league_mode"):
		selection_state.set_league_mode("champion")
	if selection_state.has_method("request_skip_battle_logo_once"):
		selection_state.request_skip_battle_logo_once()


func _prepare_battle_scene(main_node: Node, stage: int) -> void:
	main_node.set("current_stage", stage)
	main_node.set("selected_character_type", "smasher")
	main_node.set("selected_runtime_character_id", "smasher")
	main_node.set("selected_character_id", "smasher")
	main_node.set("selected_character_name", "스매셔")
	if main_node.has_method("_initialize_battle"):
		main_node.call("_initialize_battle", false)
	if main_node.has_method("configure_player_character"):
		main_node.call("configure_player_character", "smasher")
	var warmup: Object = _get_module(main_node, "battle_boot_warmup_controller")
	if warmup != null:
		warmup.set("boot_warmup_finished", true)
		warmup.set("boot_warmup_step", 999)
	var logo_intro: Object = _get_module(main_node, "penguin_logo_intro")
	if logo_intro != null:
		logo_intro.set("active", false)
	var flow: Object = _get_module(main_node, "battle_scene_flow_controller")
	if flow != null:
		flow.set("_battle_initialized", true)
		flow.set("_stage_landing_intro_started", true)
		flow.set("_ball_spawn_intro_started", true)
	var landing_intro: Object = _get_module(main_node, "stage_landing_intro")
	if landing_intro != null:
		landing_intro.set("active", false)
	var ball_spawn_intro: Object = _get_module(main_node, "stage_ball_spawn_intro")
	if ball_spawn_intro != null:
		if ball_spawn_intro.has_method("reset"):
			ball_spawn_intro.reset()
		ball_spawn_intro.set("active", false)
		ball_spawn_intro.set("overlay_active", false)
	var round_state: Object = _get_module(main_node, "round_flow_state")
	if round_state != null and round_state.has_method("begin_serve"):
		round_state.begin_serve(Time.get_ticks_msec())
	main_node.set("ball_active", false)
	main_node.set("boss_pos", Vector2(325.0, 25.0))
	main_node.set("player_pos", Vector2(310.0, 650.0))
	_request_redraw(main_node)


func _force_scoreboard_state(main_node: Node, capture_spec: Dictionary) -> void:
	var player_score: int = int(capture_spec["player"])
	var boss_score: int = int(capture_spec["boss"])
	var score_state: Object = _get_module(main_node, "match_score_state")
	_expect(score_state != null and score_state.has_method("force_score"), "production match score state must be available")
	if score_state != null and score_state.has_method("force_score"):
		score_state.force_score(player_score, boss_score)
	var scoreboard_state: Object = _get_module(main_node, "scoreboard_state")
	_expect(scoreboard_state != null, "production scoreboard state must be available")
	if scoreboard_state != null:
		if bool(capture_spec.get("sparkle", false)):
			# Half of the 0.16s contract captures sin(progress * PI) at its peak.
			scoreboard_state.set("top_mini_score_sparkle_timer", 0.08)
		else:
			scoreboard_state.set("top_mini_score_sparkle_timer", 0.0)


func _save_capture(
	main_node: Node,
	view_spec: Dictionary,
	stage: int,
	capture_spec: Dictionary
) -> void:
	var image: Image = root.get_texture().get_image()
	var view_size: Vector2i = view_spec["size"]
	var view_id: String = view_spec["id"]
	var state_id: String = capture_spec["state"]
	_expect(image != null and not image.is_empty(), "%s stage%d %s capture must not be empty" % [view_id, stage, state_id])
	if image == null or image.is_empty():
		return
	_expect(image.get_size() == view_size, "%s capture size must be %s, got %s" % [view_id, view_size, image.get_size()])
	var board_rect: Rect2i = _get_board_rect(view_size)
	var expected_board_size: Vector2i = view_spec["board"]
	_expect(board_rect.size == expected_board_size, "%s board rect must be %s, got %s" % [view_id, expected_board_size, board_rect.size])
	var board_crop: Image = image.get_region(board_rect)
	var base_name := "%s_stage%d_%s" % [view_id, stage, state_id]
	var full_path := ProjectSettings.globalize_path(OUTPUT_DIR.path_join(base_name + "_full.png"))
	var crop_path := ProjectSettings.globalize_path(OUTPUT_DIR.path_join(base_name + "_board.png"))
	_expect(image.save_png(full_path) == OK, "full capture save failed: %s" % full_path)
	_expect(board_crop.save_png(crop_path) == OK, "board crop save failed: %s" % crop_path)
	var metrics: Dictionary = _analyze_board_crop(board_crop)
	metrics["board_size"] = board_crop.get_size()
	metrics["full_path"] = full_path
	metrics["crop_path"] = crop_path
	metrics["renderer"] = RenderingServer.get_current_rendering_method()
	var key := "%s_stage%d_%s" % [view_id, stage, state_id]
	_capture_metrics[key] = metrics
	_capture_images[key] = board_crop.duplicate()
	_expect(int(metrics["magenta_count"]) == 0, "%s must have zero magenta fringe pixels" % key)
	print(
		"[TopMiniPixelQA] %s board=%s mask=%d gold=%d red=%d teal=%d magenta=%d crop=%s"
		% [
			key,
			str(board_crop.get_size()),
			int(metrics["strong_mask_samples"]),
			int(metrics["strong_gold_count"]),
			int(metrics["strong_red_count"]),
			int(metrics["strong_teal_count"]),
			int(metrics["magenta_count"]),
			crop_path,
		]
	)
	# Keep the production owner visibly in scope: the capture must have attached
	# the retained top-mini host rather than drawing an isolated test renderer.
	var retained_host := main_node.get_node_or_null("TopMiniScoreboardRetainedHost")
	_expect(retained_host != null, "%s must traverse the production retained-host route" % key)


func _analyze_board_crop(board_crop: Image) -> Dictionary:
	var strong_mask_samples := 0
	var strong_gold_count := 0
	var strong_red_count := 0
	var strong_teal_count := 0
	var magenta_count := 0
	for y in range(board_crop.get_height()):
		var source_y := clampi(int((float(y) + 0.5) * 328.0 / float(board_crop.get_height())), 0, 327)
		for x in range(board_crop.get_width()):
			var pixel: Color = board_crop.get_pixel(x, y)
			if pixel.r > 200.0 / 255.0 and pixel.b > 200.0 / 255.0 and pixel.g < 80.0 / 255.0:
				magenta_count += 1
			var source_x := clampi(int((float(x) + 0.5) * 1176.0 / float(board_crop.get_width())), 0, 1175)
			if _glow_image.get_pixel(source_x, source_y).a < STRONG_MASK_ALPHA:
				continue
			strong_mask_samples += 1
			if pixel.r > 200.0 / 255.0 and pixel.g > 170.0 / 255.0 and pixel.b < 160.0 / 255.0:
				strong_gold_count += 1
			if pixel.r > 180.0 / 255.0 and pixel.g < 140.0 / 255.0 and pixel.b < 120.0 / 255.0:
				strong_red_count += 1
			if pixel.r < 155.0 / 255.0 and pixel.g > 80.0 / 255.0 and pixel.b > 70.0 / 255.0:
				strong_teal_count += 1
	return {
		"strong_mask_samples": strong_mask_samples,
		"strong_gold_count": strong_gold_count,
		"strong_red_count": strong_red_count,
		"strong_teal_count": strong_teal_count,
		"magenta_count": magenta_count,
	}


func _verify_state_deltas() -> void:
	for view_spec in VIEW_SPECS:
		var view_id: String = view_spec["id"]
		var stage5_normal: Dictionary = _capture_metrics.get("%s_stage5_normal" % view_id, {})
		var stage5_danger: Dictionary = _capture_metrics.get("%s_stage5_boss_matchpoint" % view_id, {})
		var stage7_normal: Dictionary = _capture_metrics.get("%s_stage7_normal" % view_id, {})
		var stage7_opportunity: Dictionary = _capture_metrics.get("%s_stage7_player_matchpoint_sparkle" % view_id, {})
		var stage1_normal: Image = _capture_images.get("%s_stage1_normal" % view_id, null) as Image
		var stage1_pulse: Image = _capture_images.get("%s_stage1_score_pulse_peak" % view_id, null) as Image
		_expect(not stage5_normal.is_empty() and not stage5_danger.is_empty(), "%s stage5 comparison captures must exist" % view_id)
		_expect(not stage7_normal.is_empty() and not stage7_opportunity.is_empty(), "%s stage7 comparison captures must exist" % view_id)
		if not stage5_normal.is_empty() and not stage5_danger.is_empty():
			var red_delta := int(stage5_danger["strong_red_count"]) - int(stage5_normal["strong_red_count"])
			_expect(red_delta > 0, "%s boss danger must increase strong red B-mask pixels" % view_id)
			print("[TopMiniPixelQA] %s danger_red_delta=%d" % [view_id, red_delta])
		if not stage7_normal.is_empty() and not stage7_opportunity.is_empty():
			var gold_delta := int(stage7_opportunity["strong_gold_count"]) - int(stage7_normal["strong_gold_count"])
			_expect(gold_delta > 0, "%s player opportunity/sparkle must increase strong gold B-mask pixels" % view_id)
			print("[TopMiniPixelQA] %s opportunity_gold_delta=%d" % [view_id, gold_delta])
		_verify_digit_only_score_pulse(view_id, stage1_normal, stage1_pulse)


func _verify_digit_only_score_pulse(view_id: String, normal: Image, pulse: Image) -> void:
	_expect(normal != null and pulse != null, "%s score-pulse comparison captures must exist" % view_id)
	if normal == null or pulse == null:
		return
	_expect(normal.get_size() == pulse.get_size(), "%s score-pulse images must have equal sizes" % view_id)
	if normal.get_size() != pulse.get_size():
		return
	var strong_diff_pixels := 0
	var central_diff_pixels := 0
	var center_x0 := int(round(float(normal.get_width()) * 0.442))
	var center_x1 := int(round(float(normal.get_width()) * 0.558))
	for y in range(normal.get_height()):
		for x in range(normal.get_width()):
			var before: Color = normal.get_pixel(x, y)
			var after: Color = pulse.get_pixel(x, y)
			var peak_delta := maxf(
				absf(after.r - before.r),
				maxf(absf(after.g - before.g), absf(after.b - before.b))
			)
			if peak_delta < 4.0 / 255.0:
				continue
			strong_diff_pixels += 1
			if x >= center_x0 and x < center_x1:
				central_diff_pixels += 1
	_expect(strong_diff_pixels >= 50, "%s score pulse must visibly change digit pixels" % view_id)
	_expect(
		central_diff_pixels == 0,
		"%s score pulse must not alter the central ornament column" % view_id
	)
	print(
		"[TopMiniPixelQA] %s pulse_strong_delta=%d central_delta=%d"
		% [view_id, strong_diff_pixels, central_diff_pixels]
	)


func _get_board_rect(view_size: Vector2i) -> Rect2i:
	var layout: Dictionary = _view_layout.build_game_layout(Vector2(view_size), GAME_SIZE.x, GAME_SIZE.y)
	var game_offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var game_size: Vector2 = layout.get("game_size", Vector2.ZERO)
	var scale_factor: float = game_size.x / GAME_SIZE.x
	var box_height: float = max(30.0, floor(41.0 * scale_factor))
	box_height = min(box_height, game_offset.y * 0.86)
	var box_size := Vector2(box_height * BOARD_ASPECT, box_height)
	var box_position := Vector2(
		game_offset.x + (game_size.x - box_size.x) * 0.5,
		max(2.0, (game_offset.y - box_height) * 0.5)
	)
	return Rect2i(Vector2i(roundi(box_position.x), roundi(box_position.y)), Vector2i(roundi(box_size.x), roundi(box_size.y)))


func _set_view_geometry(view_size: Vector2i) -> void:
	root.content_scale_size = view_size
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.size = view_size
	DisplayServer.window_set_size(view_size)


func _request_redraw(main_node: Node) -> void:
	# This tool freezes main._process() between states, so the physics-side dirty
	# flag has no end-of-frame flusher. A capture driver is an idle-path caller and
	# may request one immediate redraw directly.
	if main_node.has_method("queue_redraw"):
		main_node.queue_redraw()


func _get_module(main_node: Node, key: String) -> Object:
	if main_node == null or not main_node.has_method("_get_module"):
		return null
	var value: Variant = main_node.call("_get_module", key)
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _fail(message: String) -> void:
	_failures.append(message)


func _finish() -> void:
	ProjectResourceLoader.clear_caches()
	_frame_image = null
	_glow_image = null
	_view_layout = null
	_capture_metrics.clear()
	_capture_images.clear()
	for _frame in range(2):
		await process_frame
	if _failures.is_empty():
		print("scoreboard_top_mini_hwangyeok_live_pixel_qa: evidence=%s" % ProjectSettings.globalize_path(OUTPUT_DIR))
		print("scoreboard_top_mini_hwangyeok_live_pixel_qa: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error("scoreboard_top_mini_hwangyeok_live_pixel_qa: %s" % failure)
		quit(1)

extends SceneTree

const Fixture := preload("res://tests/support/ember_scoreboard_currency_fixture.gd")
const Overlay := preload("res://scripts/hud/scoreboard_overlay_renderer.gd")
const Cache := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const Flames := preload("res://scripts/hud/scoreboard_overlay_ember_panel_renderer.gd")
const ScrollFrame := preload("res://scripts/hud/scoreboard_overlay_frame_renderer.gd")
const VictoryHost := preload("res://scripts/hud/ember_victory_fx_host.gd")

class EmptyPanel:
	extends RefCounted
	func draw(_canvas: Node2D, _rect: Rect2, _player: int, _boss: int, _alpha: float, _emphasis: String,
		_player_alpha: float, _boss_alpha: float, _finished: bool, _texture: Texture2D, _deduction: Dictionary, _context: Dictionary) -> void:
		pass

class Samples:
	extends RefCounted
	var values: Array[int] = []
	func begin_sample() -> int:
		return Time.get_ticks_usec()
	func finish_sample(label: String, start: int) -> void:
		if label == "scoreboard.overlay.score_panel":
			values.append(Time.get_ticks_usec() - start)

class QaCanvas:
	extends Node2D
	var fixture: Object
	var overlay: Object
	var layout: Dictionary
	var view_size: Vector2
	var context: Dictionary
	var samples := Samples.new()
	var flames_only := false
	var body_only := false
	var core_only := false
	var halo_only := false
	var omit_flames := false
	@warning_ignore("native_method_override")
	func draw_primitive(points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, texture: Texture2D = null) -> void:
		var atlas := Flames.atlas_texture()
		var is_atlas := atlas != null and texture == atlas
		# Atlas path: "body" = painted flame cells (top half of the atlas); no separate core/halo layers exist.
		var is_atlas_flame := is_atlas and uvs.size() > 0 and uvs[0].y < 0.5
		if omit_flames and (is_atlas or texture in [Cache.get_texture(Cache.PIECE_FLAME_PANEL), Cache.get_texture(Cache.PIECE_FLAME_PANEL_CORE), Cache.get_texture(Cache.PIECE_HALO), Cache.get_texture(Cache.PIECE_SMOKE), Cache.get_texture(Cache.PIECE_SPARK)]):
			return
		if body_only and not (is_atlas_flame or (atlas == null and texture == Cache.get_texture(Cache.PIECE_FLAME_PANEL))):
			return
		if core_only and (atlas != null or texture != Cache.get_texture(Cache.PIECE_FLAME_PANEL_CORE)):
			return
		if halo_only and (atlas != null or texture != Cache.get_texture(Cache.PIECE_HALO)):
			return
		super.draw_primitive(points, colors, uvs, texture)
	func _draw() -> void:
		var sf: float = layout.render_scale
		if not flames_only:
			draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.07, 0.075, 0.085))
			draw_rect(Rect2(layout.game_offset, layout.game_size), Color(0.045, 0.055, 0.067))
		draw_set_transform(layout.game_offset, 0.0, Vector2.ONE * sf)
		if flames_only:
			var board_size: Vector2 = overlay._resolve_scroll_board_size(760, 750)
			var board := Rect2((Vector2(760, 750) - board_size) * 0.5, board_size)
			var panel: Object = overlay.score_panel_renderer
			# The payload carries the burn-out-local clock (scroll timer - BURN_OUT_DELAY).
			var payload: Dictionary = overlay._build_ember_panel_payload(fixture.board)
			Flames.draw(self, panel._get_score_field_rect(board, false), panel._get_score_field_rect(board, true),
				payload, float(payload.timer), 1.0, 1.0, body_only)
		else:
			overlay.draw(self, fixture.board, 760, 750, 7, 0.25, context, samples)
		draw_set_transform(Vector2.ZERO)

var output := ""
var canvas: QaCanvas
var captures := 0
var failures: Array[String] = []
var layouts: Dictionary = {}
var baseline_overlay: Object

func _init() -> void:
	Engine.max_fps = 90
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_driver_name() != "vulkan":
		push_error("Windowed Vulkan required")
		quit(1)
		return
	output = OS.get_environment("EMBER_PANEL_QA_OUTPUT")
	if output.is_empty():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(output)
	var pid_file := FileAccess.open(output.path_join("engine_pid.txt"), FileAccess.WRITE)
	pid_file.store_string(str(OS.get_process_id()))
	pid_file.close()
	var priority_deadline := Time.get_ticks_msec() + 20000
	while not FileAccess.file_exists(output.path_join("priority_ready.txt")):
		if Time.get_ticks_msec() > priority_deadline:
			push_error("QA engine BelowNormal handshake timed out")
			quit(1)
			return
		await process_frame
	if FileAccess.get_file_as_string(output.path_join("priority_ready.txt")).strip_edges() != str(OS.get_process_id()):
		push_error("QA engine priority PID mismatch")
		quit(1)
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	var size := Vector2(root.size)
	if OS.get_environment("EMBER_SINGLE_WINDOW_REV1_QA") == "1":
		await _run_single_window_rev1(size)
		return
	Cache.prewarm()
	print("EMBER_PANEL_PREWARM expected_steps=%d baked_roles=%d pixels_per_step_limit=%d" % [Cache.expected_prewarm_steps(), Cache.get_bake_count(), Cache.MAX_PIXELS_PER_STEP])
	# v3: the painted atlas must be in the loader cache exactly as the battle boot prewarm leaves it.
	var atlas := Loader.load_imported_texture(Paths.EMBER_PANEL_FLAMES_TEXTURE_PATH)
	if atlas == null or Flames.atlas_texture() == null:
		push_error("QA needs the imported ember panel flame atlas: " + Paths.EMBER_PANEL_FLAMES_TEXTURE_PATH)
		quit(1)
		return
	print("EMBER_PANEL_ATLAS size=%dx%d mode_probe=%s" % [atlas.get_width(), atlas.get_height(), "atlas" if Flames.atlas_texture() != null else "procedural"])
	# prepare_ember_scoreboard_flame_panel_qa.py owns these Git comparison files.
	var old_cache: Script = load(ProjectSettings.globalize_path("res://.godot/ember_batch6_rev2/baseline_ember_cache.gd"))
	old_cache.prewarm()
	var old_image: Image = old_cache.get_texture(old_cache.PIECE_FLAME).get_image()
	var legacy_image := Cache.get_texture(Cache.PIECE_FLAME).get_image()
	var legacy_hash := _image_hash(legacy_image)
	var old_hash := _image_hash(old_image)
	if legacy_hash != old_hash:
		failures.append("legacy flame byte hash changed")
	print("EMBER_PANEL_LEGACY_HASH baseline=%s candidate=%s equal=%s" % [old_hash, legacy_hash, old_hash == legacy_hash])
	var panel_image := Cache.get_texture(Cache.PIECE_FLAME_PANEL).get_image()
	var previous_panel: Image = old_cache.get_texture(old_cache.PIECE_FLAME_PANEL).get_image()
	var panel_alpha_diff := 0
	for y in panel_image.get_height():
		for x in panel_image.get_width():
			if panel_image.get_pixel(x, y).a != previous_panel.get_pixel(x, y).a:
				panel_alpha_diff += 1
	if panel_alpha_diff != 0:
		failures.append("rev1 panel alpha silhouette changed")
	print("EMBER_PANEL_ALPHA_DIFF pixels=%d baseline=799b53cf4" % panel_alpha_diff)
	panel_image.save_png(output.path_join("panel_atlas.png"))
	Cache.get_texture(Cache.PIECE_FLAME_PANEL_CORE).get_image().save_png(output.path_join("panel_core_atlas.png"))
	for frame in 3:
		var cell := panel_image.get_region(Rect2i(frame * Cache.PANEL_FLAME_CELL, 0, Cache.PANEL_FLAME_CELL, Cache.PANEL_FLAME_CELL))
		cell.resize(Cache.PANEL_FLAME_CELL * 4, Cache.PANEL_FLAME_CELL * 4, Image.INTERPOLATE_NEAREST)
		cell.save_png(output.path_join("panel_frame_%d_4x.png" % frame))
	var digit := Loader.load_texture(Paths.SCOREBOARD_OVERLAY_HWANGYEOK_DIGITS_TEXTURE_PATH)
	var current := Overlay.new()
	var baseline_script: Script = load(ProjectSettings.globalize_path("res://.godot/ember_batch6/baseline_scoreboard_overlay_renderer.gd"))
	if baseline_script == null or digit == null or current.frame_renderer.get_scroll_texture() == null:
		push_error("QA needs baseline script and real scroll/digit textures")
		quit(1)
		return
	var baseline: Object = baseline_script.new()
	canvas = QaCanvas.new()
	canvas.overlay = current
	canvas.view_size = size
	canvas.layout = Layout.new().build_game_layout(size, 760, 750)
	canvas.context = {"current_stage": 1, "selected_character_type": "smasher", "stage1_boss_variant": "dalji",
		"textures": {"scoreboard_overlay_hwangyeok_digits_texture": digit}}
	canvas.fixture = Fixture.new()
	canvas.fixture.score_for("player")
	root.add_child(canvas)
	for timer: float in [0.35, 0.60, 0.85, 1.60]:
		canvas.fixture.board.timer = Flames.BURN_OUT_DELAY + timer
		await _capture("boss_loss_%.2f" % timer)
	canvas.fixture = Fixture.new()
	canvas.fixture.score_for("boss")
	canvas.fixture.board.timer = Flames.BURN_OUT_DELAY + 0.85
	await _capture("player_loss_0.85")
	canvas.fixture = Fixture.new(12, 7, 12)
	canvas.fixture.score_for("player")
	canvas.fixture.board.timer = Flames.BURN_OUT_DELAY + 0.35
	await _capture("maximum_12_7")
	canvas.fixture = Fixture.new(5, 2)
	canvas.fixture.score_for("player")
	canvas.fixture.board.timer = Flames.BURN_OUT_DELAY + 0.35
	await _capture("reference_5_2")
	canvas.omit_flames = true
	await _capture("reference_5_2_paper")
	canvas.omit_flames = false
	canvas.fixture = Fixture.new(14, 8, 14)
	canvas.fixture.score_for("player")
	canvas.fixture.board.timer = Flames.BURN_OUT_DELAY + .35
	await _capture("maximum_14_8")
	canvas.fixture = Fixture.new(7, 1)
	canvas.fixture.score_for("player")
	canvas.fixture.board.timer = Flames.BURN_OUT_DELAY + 1.60
	await _capture("final_empty_boss")
	canvas.fixture = Fixture.new(7, 3, 9, false)
	canvas.fixture.score_for("player")
	canvas.fixture.board.timer = Flames.BURN_OUT_DELAY + 0.85
	await _capture("legacy_candidate")
	canvas.overlay = baseline
	await _capture("legacy_baseline")
	canvas.overlay = current
	canvas.fixture = Fixture.new(10, 9, 14, false)
	canvas.fixture.board.start(10, 9, false, "player", 10, true, 10)
	canvas.fixture.board.timer = .85
	await _capture_with_paper("legacy_round_10_9")
	canvas.fixture.board.start(10, 9, true, "player", 10, true, 10)
	canvas.fixture.board.update_scoreboard(Fixture.Board.SCOREBOARD_FINAL_VICTORY_TOTAL_DURATION)
	if not canvas.fixture.board.start_victory_margin_transform(null, 1, Callable()):
		failures.append("legacy production deduction could not start")
	var deduction_elapsed := 0.0
	for phase: Dictionary in [{"name": "minus_reveal", "time": .75}, {"name": "score_mirage", "time": 2.0}, {"name": "deduction_reveal", "time": 3.125}]:
		canvas.fixture.board.update_victory_margin_transform(float(phase.time) - deduction_elapsed)
		deduction_elapsed = float(phase.time)
		await _capture_with_paper("legacy_" + str(phase.name))
	canvas.fixture = Fixture.new(7, 3)
	canvas.fixture.score_for("player")
	for phase: Dictionary in [{"name": "ember_7_3_static", "time": .35}, {"name": "ember_7_3_burn_0_35", "time": Flames.FLARE_START + .35}, {"name": "ember_7_3_settled", "time": 1.70}]:
		canvas.fixture.board.timer = Flames.BURN_OUT_DELAY + float(phase.time)
		await _capture_with_paper(str(phase.name))
	canvas.fixture = Fixture.new(7, 1)
	canvas.fixture.score_for("player")
	canvas.fixture.board.prewarm_ember_victory_fx(1, canvas)
	canvas.fixture.board.update_scoreboard(4.0)
	canvas.fixture.board.sync_ember_victory_fx(canvas, canvas.layout.game_offset, canvas.layout.game_size)
	if not canvas.fixture.board.start_ember_victory_transform(null, {"amount": 1, "record": {"boss_ember_total": 1}}, Callable()):
		failures.append("Ember production transform could not start")
	# Batch 7-B: sample the transform while the Muhon row is complete and still
	# inside the window (collection to the HUD leaves the frame by design).
	canvas.fixture.board.update_victory_margin_transform(VictoryHost.collection_start(1) - 0.02)
	canvas.fixture.board.sync_ember_victory_fx(canvas, canvas.layout.game_offset, canvas.layout.game_size)
	await _capture("ember_victory_transform")
	var fx: Node2D = canvas.fixture.board.get_ember_victory_fx_host()
	if fx != null:
		fx.visible = false
		await _capture("ember_victory_empty_window")
	canvas.fixture.board.reset()
	canvas.fixture = Fixture.new()
	canvas.fixture.score_for("player")
	for index in 30:
		canvas.fixture.board.timer = Flames.BURN_OUT_DELAY + 0.30 + index * (1.30 / 29.0)
		await _capture("motion_%02d" % index)
	# Transparent render receipts isolate the real flame pixels for bbox checks.
	root.transparent_bg = true
	canvas.flames_only = true
	for timer: float in [0.35, 0.85]:
		canvas.fixture.board.timer = Flames.BURN_OUT_DELAY + timer
		await _capture("flames_%.2f" % timer)
	canvas.body_only = true
	for timer: float in [0.35, 0.85]:
		canvas.fixture.board.timer = Flames.BURN_OUT_DELAY + timer
		await _capture("body_%.2f" % timer)
	canvas.fixture = Fixture.new(12, 7, 12)
	canvas.fixture.score_for("player")
	canvas.fixture.board.timer = Flames.BURN_OUT_DELAY + 0.35
	canvas.body_only = false
	await _capture("maximum_flames")
	canvas.fixture = Fixture.new(14, 8, 14)
	canvas.fixture.score_for("player")
	canvas.fixture.board.timer = Flames.BURN_OUT_DELAY + .35
	await _capture("maximum_14_8_flames")
	canvas.fixture = Fixture.new(5, 2)
	canvas.fixture.score_for("player")
	canvas.fixture.board.timer = Flames.BURN_OUT_DELAY + 0.35
	canvas.body_only = true
	await _capture("reference_5_2_body")
	canvas.body_only = false
	await _capture("reference_5_2_flames")
	canvas.core_only = true
	await _capture("reference_5_2_core")
	canvas.core_only = false
	canvas.halo_only = true
	await _capture("reference_5_2_halo")
	canvas.halo_only = false
	canvas.flames_only = false
	root.transparent_bg = false
	canvas.fixture = Fixture.new()
	canvas.fixture.score_for("player")
	var perf: Array[Dictionary] = []
	# Same framebuffer/process and matched timer sequence, reverse order included.
	var arms: Array[String] = ["baseline", "candidate", "candidate", "baseline"]
	if OS.get_environment("EMBER_PANEL_SKIP_PERF") == "1":
		arms.clear()
	for arm: String in arms:
		canvas.overlay = baseline if arm == "baseline" else current
		canvas.samples.values.clear()
		for frame in 121:
			canvas.fixture.board.timer = Flames.BURN_OUT_DELAY + 0.38 + (frame % 120) * (1.36 / 120.0)
			canvas.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
		var values := canvas.samples.values.slice(1)
		var sum_usec := 0
		for value: int in values:
			sum_usec += value
		var mean := float(sum_usec) / maxi(1, values.size())
		perf.append({"arm": arm, "samples_usec": values, "mean_usec": mean, "excluded_first": canvas.samples.values[0]})
		print("EMBER_PANEL_PERF arm=%s n=%d mean_usec=%.3f" % [arm, values.size(), mean])
	var receipt := {"resolution": [int(size.x), int(size.y)], "content_scale_mode": root.content_scale_mode,
		"renderer": RenderingServer.get_current_rendering_driver_name(), "captures": captures, "perf": perf,
		"base": "ad68b4484c7353d028ac92e93c0d522f381a1c3d", "revision": "v4", "mode": Flames.get_last_mode(),
		"score_half_rects": _half_receipts(),
		"score_window_rect": _half_receipts(true)[0],
		"frame_source_sha256": FileAccess.get_file_as_string("res://scripts/hud/scoreboard_overlay_frame_renderer.gd").sha256_text(),
		"atlas_path": Paths.EMBER_PANEL_FLAMES_TEXTURE_PATH, "layouts": layouts,
		"cache_source_sha256": FileAccess.get_file_as_string("res://scripts/hud/ember_presentation_texture_cache.gd").sha256_text(),
		"drawer_source_sha256": FileAccess.get_file_as_string("res://scripts/hud/scoreboard_overlay_ember_panel_renderer.gd").sha256_text(),
		"prewarm_steps": Cache.expected_prewarm_steps(), "baked_roles": Cache.get_bake_count(),
		"panel_alpha_diff_pixels": panel_alpha_diff,
		"legacy_flame_baseline_hash": old_hash, "legacy_flame_candidate_hash": legacy_hash, "failures": failures}
	var file := FileAccess.open(output.path_join("receipt.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(receipt, "\t"))
	file.close()
	canvas.queue_free()
	await process_frame
	print("ember_scoreboard_flame_panel_visual_qa: %s captures=%d resolution=%dx%d content_scale=DISABLED" % ["ok" if failures.is_empty() else "FAILED", captures, int(size.x), int(size.y)])
	quit(0 if failures.is_empty() else 1)

func _half_receipts(window: bool = false) -> Array[Dictionary]:
	var board_size: Vector2 = canvas.overlay._resolve_scroll_board_size(760, 750)
	var board := Rect2((Vector2(760, 750) - board_size) * .5, board_size)
	var result: Array[Dictionary] = []
	for boss in [false, true]:
		if window and boss:
			break
		var half := ScrollFrame.get_score_window_rect(board) if window else ScrollFrame.get_score_half_rect(board, boss)
		var pos: Vector2 = half.position * float(canvas.layout.render_scale) + Vector2(canvas.layout.game_offset)
		var size: Vector2 = half.size * float(canvas.layout.render_scale)
		result.append({"position": [pos.x, pos.y], "size": [size.x, size.y]})
	return result

func _capture_with_paper(label: String) -> void:
	await _capture(label)
	var panel: Object = canvas.overlay.score_panel_renderer
	canvas.overlay.score_panel_renderer = EmptyPanel.new()
	# Layout metadata must still come from the production owner in _capture.
	canvas.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var captured := root.get_texture().get_image()
	if captured.save_png(output.path_join(label + "_paper.png")) != OK:
		failures.append("paper capture failed " + label)
	captures += 1
	canvas.overlay.score_panel_renderer = panel

func _capture(label: String) -> void:
	var board_size: Vector2 = canvas.overlay._resolve_scroll_board_size(760, 750)
	var board := Rect2((Vector2(760, 750) - board_size) * 0.5, board_size)
	var player_field: Rect2 = canvas.overlay.score_panel_renderer._get_score_field_rect(board, false)
	var boss_field: Rect2 = canvas.overlay.score_panel_renderer._get_score_field_rect(board, true)
	var payload := Overlay.new()._build_ember_panel_payload(canvas.fixture.board)
	var size := Flames.shared_flame_size(player_field, boss_field, payload)
	var bodies: Array[Dictionary] = []
	for side: String in ["player", "boss"]:
		var field := player_field if side == "player" else boss_field
		var count := Flames.display_count(payload, side)
		for index in count:
			var center: Vector2 = Flames.flame_center(field, count, index, size) * float(canvas.layout.render_scale) + Vector2(canvas.layout.game_offset)
			bodies.append({"side": side, "index": index, "center": [center.x, center.y]})
	layouts[label] = {"size": [size.x * canvas.layout.render_scale, size.y * canvas.layout.render_scale], "bodies": bodies}
	canvas.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var captured := root.get_texture().get_image()
	if captured.get_size() != root.size or captured.save_png(output.path_join(label + ".png")) != OK:
		failures.append("capture failed " + label)
	captures += 1


func _image_hash(image: Image) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(image.get_data())
	return context.finish().hex_encode()


func _run_single_window_rev1(size: Vector2) -> void:
	Cache.prewarm()
	Loader.load_imported_texture(Paths.EMBER_PANEL_FLAMES_TEXTURE_PATH)
	var digit := Loader.load_texture(Paths.SCOREBOARD_OVERLAY_HWANGYEOK_DIGITS_TEXTURE_PATH)
	var current := Overlay.new()
	var baseline_script: Script = load(ProjectSettings.globalize_path("res://.godot/ember_batch6/baseline_scoreboard_overlay_renderer.gd"))
	baseline_overlay = baseline_script.new()
	canvas = QaCanvas.new()
	canvas.overlay = current
	canvas.view_size = size
	canvas.layout = Layout.new().build_game_layout(size, 760, 750)
	canvas.context = {"current_stage": 1, "selected_character_type": "smasher", "stage1_boss_variant": "dalji",
		"textures": {"scoreboard_overlay_hwangyeok_digits_texture": digit}}
	canvas.fixture = Fixture.new(7, 3, 9, false)
	canvas.fixture.score_for("player")
	canvas.fixture.board.timer = 1.35
	root.add_child(canvas)
	await _capture_rev1_pair("legacy_round")
	canvas.fixture.board.start(10, 9, false, "player", 10, true, 10)
	canvas.fixture.board.timer = .85
	await _capture_rev1_pair("legacy_10_9")
	canvas.fixture.board.start(10, 9, true, "player", 10, true, 10)
	canvas.fixture.board.update_scoreboard(Fixture.Board.SCOREBOARD_FINAL_VICTORY_TOTAL_DURATION)
	if not canvas.fixture.board.start_victory_margin_transform(null, 1, Callable()):
		failures.append("legacy deduction did not start")
	var elapsed := 0.0
	for phase: Dictionary in [{"name": "minus_reveal", "time": .75}, {"name": "score_mirage", "time": 2.0}, {"name": "deduction_reveal", "time": 3.125}]:
		canvas.fixture.board.update_victory_margin_transform(float(phase.time) - elapsed)
		elapsed = float(phase.time)
		await _capture_rev1_pair("legacy_" + str(phase.name))
	canvas.fixture = Fixture.new(5, 2)
	canvas.fixture.score_for("player")
	canvas.fixture.board.timer = Flames.BURN_OUT_DELAY + .35
	await _capture_rev1_pair("ember_5_2")
	canvas.fixture = Fixture.new(7, 3)
	canvas.fixture.score_for("player")
	for phase: Dictionary in [{"name": "static", "time": .35}, {"name": "burn", "time": Flames.FLARE_START + .35}, {"name": "settled", "time": 1.70}]:
		canvas.fixture.board.timer = Flames.BURN_OUT_DELAY + float(phase.time)
		await _capture_rev1_pair("ember_7_3_" + str(phase.name))
	canvas.fixture = Fixture.new(7, 1)
	canvas.fixture.score_for("player")
	canvas.fixture.board.prewarm_ember_victory_fx(1, canvas)
	canvas.fixture.board.update_scoreboard(4.0)
	canvas.fixture.board.sync_ember_victory_fx(canvas, canvas.layout.game_offset, canvas.layout.game_size)
	await _capture("transform_before")
	if not canvas.fixture.board.start_ember_victory_transform(null, {"amount": 1, "record": {"boss_ember_total": 1}}, Callable()):
		failures.append("Ember transform did not start")
	var previous_time := 0.0
	for seconds: float in [0.0, .075, .15, .35, 1.74]:
		canvas.fixture.board.update_victory_margin_transform(seconds - previous_time)
		previous_time = seconds
		canvas.fixture.board.sync_ember_victory_fx(canvas, canvas.layout.game_offset, canvas.layout.game_size)
		await _capture("transform_%.3f" % seconds)
	var fx: Node2D = canvas.fixture.board.get_ember_victory_fx_host()
	fx.visible = false
	await _capture("transform_empty")
	# At the identical state/timer, v1 is an independent chrome-only counterfactual.
	var actual_frame: Object = canvas.overlay.frame_renderer
	var old_frame: Object = baseline_overlay.frame_renderer
	canvas.overlay.frame_renderer = LegacyFrameAdapter.new(old_frame)
	await _capture("transform_v1_counterfactual")
	canvas.overlay.frame_renderer = actual_frame
	canvas.fixture.board.reset()
	var receipt := {"revision": "v4-rev1", "base": "ad68b4484c7353d028ac92e93c0d522f381a1c3d",
		"resolution": [int(size.x), int(size.y)], "renderer": RenderingServer.get_current_rendering_driver_name(),
		"captures": captures, "failures": failures, "score_window_rect": _half_receipts(true)[0],
		"chrome_texture_steps_before": 1, "chrome_texture_steps_after": ScrollFrame.SCROLL_PREWARM_TEXTURE_COUNT,
		"sources": {}}
	for name in ["scoreboard_overlay_renderer", "scoreboard_overlay_frame_renderer", "scoreboard_overlay_score_panel_renderer", "scoreboard_overlay_ember_panel_renderer"]:
		receipt.sources[name] = FileAccess.get_file_as_string("res://scripts/hud/" + name + ".gd").sha256_text()
	var file := FileAccess.open(output.path_join("receipt.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(receipt, "\t"))
	file.close()
	canvas.queue_free()
	await process_frame
	print("ember_scoreboard_flame_panel_visual_qa: %s captures=%d resolution=%dx%d revision=v4-rev1" % ["ok" if failures.is_empty() else "FAILED", captures, int(size.x), int(size.y)])
	quit(0 if failures.is_empty() else 1)


class LegacyFrameAdapter:
	extends RefCounted
	var delegate: Object
	func _init(frame: Object) -> void:
		delegate = frame
	func draw(target: Node2D, rect: Rect2, alpha: float, _transform: bool = false) -> void:
		delegate.draw(target, rect, alpha)


func _capture_rev1_pair(label: String) -> void:
	await _capture(label)
	var current: Object = canvas.overlay
	canvas.overlay = baseline_overlay
	await _capture(label + "_baseline")
	canvas.overlay = current

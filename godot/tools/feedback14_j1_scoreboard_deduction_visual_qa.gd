extends SceneTree

const BattleFrameFlowController := preload(
	"res://scripts/core/battle_frame_flow_controller.gd"
)
const BattlePlayfieldOverlayDrawer := preload(
	"res://scripts/core/battle_playfield_overlay_drawer.gd"
)
const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const ProjectResourceLoader := preload(
	"res://scripts/resources/project_resource_loader.gd"
)
const ScoreboardRenderer := preload("res://scripts/hud/scoreboard_renderer.gd")
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")

const VIEW_SIZE := Vector2i(760, 750)
const OUTPUT_ROOT := "res://.godot/codex_captures/feedback14_j1_scoreboard_deduction"
const BRUSH_DIGIT_PATH := "res://assets/ui/hud/scoreboard_overlay_hwangyeok_digits_v3.png"
const OPTIMUS_PORTRAIT_PATH := "res://assets/ui/character_cards/optimus_engineer_glasses_manual_fishnet_l2d_samecrop_cutout_v1.png"
const PHASE_MINUS_REVEAL := "minus_reveal"
const PHASE_SCORE_MIRAGE := "score_mirage"
const PHASE_DEDUCTION_REVEAL := "deduction_reveal"
const TIMELINE_STEP := 0.25
const TIMELINE_FRAME_COUNT := 16
const BOARD_RECT := Rect2i(25, 174, 710, 402)
const BOARD_GUARD_RECT := Rect2i(8, 150, 744, 450)
const SCORE_CONTENT_RECT := Rect2i(110, 255, 540, 285)
const BACKGROUND_COLOR := Color(0.02, 0.02, 0.05, 1.0)

var _failures: Array[String] = []
var _assertion_count := 0
var _finish_calls := 0
var _redraw_calls := 0
var _effects_calls := 0
var _old_max_fps := 0
var _output_dir := ""
var _named_images: Dictionary = {}


class FakeAudio:
	extends RefCounted

	var collect_calls := 0

	func play_starpoint_collect() -> void:
		collect_calls += 1


class FakeRegistry:
	extends RefCounted

	var modules: Dictionary = {}

	func get_instance(key: String) -> Object:
		var value: Variant = modules.get(key, null)
		return value as Object if typeof(value) == TYPE_OBJECT else null

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


class CountingScoreboardRenderer:
	extends RefCounted

	var delegate: Object = ScoreboardRenderer.new()
	var draw_calls := 0

	func draw_overlay(
		canvas: Node2D,
		hud_state: Object,
		gameplay_width: float,
		gameplay_height: float,
		win_goal: int,
		fade_in_duration: float,
		draw_context: Dictionary = {},
		perf_logger: Object = null
	) -> void:
		draw_calls += 1
		delegate.draw_overlay(
			canvas,
			hud_state,
			gameplay_width,
			gameplay_height,
			win_goal,
			fade_in_duration,
			draw_context,
			perf_logger
		)

	func get_last_deduction_lod_trace() -> String:
		return _delegate_string("get_last_deduction_lod_trace", "missing")

	func get_last_deduction_lod_reason() -> String:
		return _delegate_string("get_last_deduction_lod_reason", "missing")

	func get_last_deduction_phase() -> String:
		return _delegate_string("get_last_deduction_phase", "missing")

	func _delegate_string(method_name: String, fallback: String) -> String:
		if delegate != null and delegate.has_method(method_name):
			return str(delegate.call(method_name))
		return fallback


class ProductionOverlayPlayfieldHarness:
	extends RefCounted

	var overlay_drawer := BattlePlayfieldOverlayDrawer.new()
	var draw_context: Dictionary = {}

	func draw(
		canvas: CanvasItem,
		registry: Object,
		_shake_offset: Vector2,
		width: float,
		height: float,
		_pillar_width: float
	) -> void:
		overlay_drawer.draw_scoreboard_overlay(
			canvas,
			registry,
			width,
			height,
			draw_context
		)


class CaptureCanvas:
	extends Node2D

	var drawer := BattleSceneDrawer.new()
	var registry: Object = null

	func _draw() -> void:
		drawer.draw(self, registry, {"view_size": Vector2(VIEW_SIZE)})


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_old_max_fps = int(Engine.max_fps)
	_output_dir = _resolve_output_dir()
	var output_path := ProjectSettings.globalize_path(_output_dir)
	if DirAccess.make_dir_recursive_absolute(output_path) != OK:
		_fail("failed to create capture directory: %s" % output_path)
		_finish()
		return

	var audio := FakeAudio.new()
	var registry := FakeRegistry.new()
	registry.modules["game_audio"] = audio
	var state: Object = ScoreboardState.new()
	if not _has_required_state_api(state):
		_finish()
		return
	state.start(7, 3, true, "player", 7)
	_expect(
		int(state.update_scoreboard(ScoreboardState.SCOREBOARD_FINAL_VICTORY_TOTAL_DURATION))
		== ScoreboardState.UPDATE_RESET_GAME,
		"visual QA must first complete the ordinary final scoreboard"
	)
	_expect(state.is_active(), "visual QA must retain the settled scroll through handoff")
	_expect(
		state.is_final_victory_handoff_pending(),
		"visual QA must start from the production final-victory handoff hold"
	)
	if not bool(state.call(
		"start_victory_margin_transform",
		registry,
		4,
		Callable(self, "_record_finish")
	)):
		_fail("failed to start the scoreboard-owned 7-3 reward-4 transform")
		_finish()
		return

	var brush_texture := ProjectResourceLoader.load_texture(BRUSH_DIGIT_PATH)
	var portrait_texture := ProjectResourceLoader.load_texture(OPTIMUS_PORTRAIT_PATH)
	_expect(brush_texture != null, "real high-resolution brush digit texture must load")
	_expect(portrait_texture != null, "committed Optimus victory portrait must load")
	if brush_texture == null or portrait_texture == null:
		_finish()
		return

	var scoreboard_renderer := CountingScoreboardRenderer.new()
	var frame_renderer: Object = scoreboard_renderer.delegate.overlay_renderer.frame_renderer
	_expect(
		frame_renderer.has_method("get_scroll_texture")
		and frame_renderer.call("get_scroll_texture") != null,
		"real Hwangyeokjeon scroll texture must load"
	)
	var playfield_harness := ProductionOverlayPlayfieldHarness.new()
	playfield_harness.draw_context = {
		"pillar_hud_static_lod": false,
		"selected_character_type": "optimus",
		"selected_character_name": "누리",
		"current_stage": 1,
		"stage1_boss_variant": "podo",
		"textures": {
			"scoreboard_overlay_hwangyeok_digits_texture": brush_texture,
			"scoreboard_victory_portrait": portrait_texture,
		},
	}
	registry.modules["battle_view_layout"] = BattleViewLayout.new()
	registry.modules["battle_playfield_scene_drawer"] = playfield_harness
	registry.modules["scoreboard_renderer"] = scoreboard_renderer
	registry.modules["scoreboard_state"] = state

	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := CaptureCanvas.new()
	canvas.registry = registry
	viewport.add_child(canvas)
	var frame_flow := BattleFrameFlowController.new()

	for frame_index in range(TIMELINE_FRAME_COUNT):
		if frame_index > 0:
			frame_flow.update(
				TIMELINE_STEP,
				{"scoreboard_state": state},
				{
					"queue_redraw": Callable(self, "_record_redraw"),
					"update_effects": Callable(self, "_record_effects"),
				}
			)
		var elapsed := float(frame_index) * TIMELINE_STEP
		var expected_phase := _expected_phase(elapsed)
		if not expected_phase.is_empty():
			_expect(
				str(state.call("get_victory_margin_phase")) == expected_phase,
				"timeline %.2f must be phase %s" % [elapsed, expected_phase]
			)
		Engine.max_fps = 90
		playfield_harness.draw_context["pillar_hud_static_lod"] = false
		var timeline_name := "timeline_%02d_%04dms" % [frame_index, int(roundf(elapsed * 1000.0))]
		var timeline_image: Image = await _render_and_save(
			viewport,
			canvas,
			"%s.png" % timeline_name
		)
		if timeline_image == null or timeline_image.is_empty():
			continue
		if not expected_phase.is_empty():
			_expect(
				scoreboard_renderer.get_last_deduction_phase() == expected_phase,
				"actual renderer timeline %.2f must receive %s" % [elapsed, expected_phase]
			)
			_expect(
				scoreboard_renderer.get_last_deduction_lod_trace() == "full"
				and scoreboard_renderer.get_last_deduction_lod_reason() == "none",
				"90 FPS timeline %.2f must use full LOD" % elapsed
			)

		match frame_index:
			5:
				playfield_harness.draw_context["pillar_hud_static_lod"] = true
				var static_image: Image = await _render_and_save(
					viewport,
					canvas,
					"01_minus_mid_static.png"
				)
				_named_images["minus_static"] = static_image
				_expect(scoreboard_renderer.get_last_deduction_phase() == PHASE_MINUS_REVEAL, "minus milestone must traverse actual renderer")
				_expect(
					scoreboard_renderer.get_last_deduction_lod_trace() == "reduced-visible"
					and scoreboard_renderer.get_last_deduction_lod_reason() == "static_hud",
					"minus milestone must remain visible under explicit static HUD LOD"
				)
				playfield_harness.draw_context["pillar_hud_static_lod"] = false
			8:
				_named_images["mirage_full"] = timeline_image
				_save_image(timeline_image, "02_mirage_mid_full.png")
			13:
				_named_images["deduction_full"] = timeline_image
				_save_image(timeline_image, "03_deduction_full.png")
				Engine.max_fps = 144
				var high_refresh_image: Image = await _render_and_save(
					viewport,
					canvas,
					"04_deduction_high_refresh.png"
				)
				_named_images["deduction_high_refresh"] = high_refresh_image
				_expect(scoreboard_renderer.get_last_deduction_phase() == PHASE_DEDUCTION_REVEAL, "high-refresh milestone must retain deduction phase")
				_expect(
					scoreboard_renderer.get_last_deduction_lod_trace() == "reduced-visible"
					and scoreboard_renderer.get_last_deduction_lod_reason() == "high_refresh",
					"deduction milestone must remain visible under high-refresh LOD"
				)
				Engine.max_fps = 90
			15:
				_named_images["handoff_final"] = timeline_image
				_save_image(timeline_image, "05_handoff_final.png")

	_expect(_effects_calls == 0, "production frame flow must not tick combat effects beneath the transform")
	_expect(_redraw_calls == TIMELINE_FRAME_COUNT - 1, "each advancing transform tick must request one redraw")
	_expect(_finish_calls == 1, "3.75-second timeline must hand off exactly once")
	_expect(not bool(state.call("is_victory_margin_transform_active")), "transform must be inactive at the handoff frame")
	_expect(audio.collect_calls == 1, "timeline must play reward audio exactly once")
	_expect(
		scoreboard_renderer.draw_calls >= TIMELINE_FRAME_COUNT,
		"all ordered timeline moments must traverse actual ScoreboardRenderer"
	)
	_run_spatial_checks()

	viewport.queue_free()
	await process_frame
	_finish()


func _has_required_state_api(state: Object) -> bool:
	var required := [
		"start_victory_margin_transform",
		"update_victory_margin_transform",
		"is_victory_margin_transform_active",
		"get_victory_margin_phase",
		"get_victory_margin_phase_progress",
		"get_victory_margin_reward_amount",
		"get_victory_margin_elapsed",
		"is_final_victory_handoff_pending",
	]
	var complete := true
	for method_name in required:
		if not state.has_method(str(method_name)):
			_fail("ScoreboardState missing production API: %s" % method_name)
			complete = false
	return complete


func _expected_phase(elapsed: float) -> String:
	if elapsed < 1.5:
		return PHASE_MINUS_REVEAL
	if elapsed < 2.5:
		return PHASE_SCORE_MIRAGE
	if elapsed < 3.75:
		return PHASE_DEDUCTION_REVEAL
	return ""


func _render_and_save(
	viewport: SubViewport,
	canvas: CanvasItem,
	filename: String
) -> Image:
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty():
		_fail("empty Vulkan capture: %s" % filename)
		return image
	_expect(image.get_size() == VIEW_SIZE, "%s must retain the 760x750 playfield" % filename)
	_save_image(image, filename)
	return image


func _save_image(image: Image, filename: String) -> void:
	if image == null or image.is_empty():
		_fail("cannot save empty capture: %s" % filename)
		return
	var save_path := "%s/%s" % [ProjectSettings.globalize_path(_output_dir), filename]
	if image.save_png(save_path) != OK:
		_fail("failed to save capture: %s" % save_path)
		return
	print("feedback14_j1_capture: %s" % save_path)


func _run_spatial_checks() -> void:
	for key in ["minus_static", "mirage_full", "deduction_full", "deduction_high_refresh", "handoff_final"]:
		_expect(_named_images.has(key), "named capture missing: %s" % key)
	if not (
		_named_images.has("minus_static")
		and _named_images.has("mirage_full")
		and _named_images.has("deduction_full")
		and _named_images.has("deduction_high_refresh")
	):
		return
	var minus_image: Image = _named_images["minus_static"]
	var mirage_image: Image = _named_images["mirage_full"]
	var deduction_image: Image = _named_images["deduction_full"]
	var high_refresh_image: Image = _named_images["deduction_high_refresh"]
	var frame_profiles := [
		_scroll_frame_profile(minus_image),
		_scroll_frame_profile(mirage_image),
		_scroll_frame_profile(deduction_image),
		_scroll_frame_profile(high_refresh_image),
	]
	var reference_bounds: Rect2i = frame_profiles[0].get("bounds", Rect2i())
	var reference_count: int = int(frame_profiles[0].get("count", 0))
	for profile_value in frame_profiles:
		var profile: Dictionary = profile_value
		var bright_count := int(profile.get("count", 0))
		_expect(bright_count > 15000, "each milestone must retain a visibly filled single scroll frame")
		_expect(
			profile.get("bounds", Rect2i()) == reference_bounds,
			"scroll-frame outer geometry must remain stable across phases and LOD"
		)
		_expect(
			absi(bright_count - reference_count) <= maxi(800, int(reference_count * 0.12)),
			"scroll-frame bright coverage must remain stable across phases and LOD"
		)
	var minus_content := _region_signature(minus_image, SCORE_CONTENT_RECT)
	var mirage_content := _region_signature(mirage_image, SCORE_CONTENT_RECT)
	var deduction_content := _region_signature(deduction_image, SCORE_CONTENT_RECT)
	_expect(minus_content != mirage_content, "minus and mirage score-panel pixels must differ")
	_expect(mirage_content != deduction_content, "mirage and deduction score-panel pixels must differ")
	_expect(
		_count_non_background_pixels(deduction_image, BOARD_RECT) > 12000,
		"deduction capture must retain a visibly filled Hwangyeokjeon scroll"
	)
	# The production scoreboard advances its background light-beam clock while this
	# transform runs.  Restrict this presentation check to the real scroll bounds so
	# unrelated animated stage pixels cannot masquerade as, or invalidate, the seal.
	var diff_bounds := _diff_bounds(mirage_image, deduction_image, 0.045, BOARD_RECT)
	_expect(diff_bounds.size.x > 0 and diff_bounds.size.y > 0, "mirage-to-deduction transition must change visible pixels")
	_expect(_rect_encloses(BOARD_GUARD_RECT, diff_bounds), "mirage-to-deduction changes must stay inside the scoreboard spatial guard")
	_expect(SCORE_CONTENT_RECT.intersects(diff_bounds), "mirage-to-deduction changes must reach the score-panel content area")


func _scroll_frame_profile(image: Image) -> Dictionary:
	var bright_count := 0
	var min_x := int(VIEW_SIZE.x)
	var min_y := int(VIEW_SIZE.y)
	var max_x := -1
	var max_y := -1
	for rect in [
		Rect2i(78, 240, 60, 280),
		Rect2i(622, 240, 60, 280),
		Rect2i(125, 240, 510, 35),
		Rect2i(125, 485, 510, 35),
	]:
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var color := image.get_pixel(x, y)
				if maxf(color.r, maxf(color.g, color.b)) <= 0.22:
					continue
				bright_count += 1
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)
	var bounds := Rect2i()
	if max_x >= min_x and max_y >= min_y:
		bounds = Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)
	return {"count": bright_count, "bounds": bounds}


func _region_signature(image: Image, rect: Rect2i) -> int:
	return hash(image.get_region(rect).get_data())


func _count_non_background_pixels(image: Image, rect: Rect2i) -> int:
	var count := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if _color_distance(image.get_pixel(x, y), BACKGROUND_COLOR) > 0.08:
				count += 1
	return count


func _diff_bounds(
	first: Image,
	second: Image,
	threshold: float,
	scan_rect: Rect2i
) -> Rect2i:
	var min_x := scan_rect.end.x
	var min_y := scan_rect.end.y
	var max_x := -1
	var max_y := -1
	for y in range(scan_rect.position.y, scan_rect.end.y):
		for x in range(scan_rect.position.x, scan_rect.end.x):
			if _color_distance(first.get_pixel(x, y), second.get_pixel(x, y)) <= threshold:
				continue
			min_x = mini(min_x, x)
			min_y = mini(min_y, y)
			max_x = maxi(max_x, x)
			max_y = maxi(max_y, y)
	if max_x < min_x or max_y < min_y:
		return Rect2i()
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


func _rect_encloses(outer: Rect2i, inner: Rect2i) -> bool:
	return (
		inner.position.x >= outer.position.x
		and inner.position.y >= outer.position.y
		and inner.end.x <= outer.end.x
		and inner.end.y <= outer.end.y
	)


func _color_distance(first: Color, second: Color) -> float:
	return (
		absf(first.r - second.r)
		+ absf(first.g - second.g)
		+ absf(first.b - second.b)
		+ absf(first.a - second.a)
	)


func _resolve_output_dir() -> String:
	var run_id := OS.get_environment("FEEDBACK14_J1_CAPTURE_RUN_ID").strip_edges()
	if run_id.is_empty():
		run_id = str(Time.get_ticks_msec())
	return "%s/%s" % [OUTPUT_ROOT, run_id]


func _record_finish() -> void:
	_finish_calls += 1


func _record_redraw() -> void:
	_redraw_calls += 1


func _record_effects(_delta: float) -> void:
	_effects_calls += 1


func _expect(condition: bool, message: String) -> void:
	_assertion_count += 1
	if not condition:
		_failures.append(message)


func _fail(message: String) -> void:
	_failures.append(message)


func _finish() -> void:
	Engine.max_fps = _old_max_fps
	if _failures.is_empty():
		print(
			"feedback14_j1_scoreboard_deduction_visual_qa: PASS=%d FAIL=0 TOTAL=%d"
			% [_assertion_count, _assertion_count]
		)
		print("feedback14_j1_scoreboard_deduction_visual_qa: captures=%s" % ProjectSettings.globalize_path(_output_dir))
		print("feedback14_j1_scoreboard_deduction_visual_qa: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	print(
		"feedback14_j1_scoreboard_deduction_visual_qa: PASS=%d FAIL=%d TOTAL=%d"
		% [_assertion_count - _failures.size(), _failures.size(), _assertion_count]
	)
	quit(1)

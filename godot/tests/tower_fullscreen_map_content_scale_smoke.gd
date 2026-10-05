extends SceneTree

const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const TowerAscentTuning := preload(
	"res://scripts/tower_ascent/tower_ascent_tuning.gd"
)

const REPORTED_VIEWPORT := Rect2(Vector2.ZERO, Vector2(3839.0, 2160.0))
const SOURCE_TILE_SIZE := Vector2(692.0, 320.0)
const SOURCE_ART_SIZE := 32.0
const SOURCE_ROUTE_WIDTH := 18.0
const SOURCE_PLAQUE_SIZE := Vector2(184.0, 24.0)

var _failures: Array[String] = []


class DrawSpyRenderer:
	extends TowerAscentFlowRenderer
	var draw_builds := 0
	func build_fullscreen_map_model_for_draw(_flow: Object, _viewport_rect: Rect2) -> Dictionary:
		draw_builds += 1
		return {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	_verify_m_key_content_scale_and_walking_zoom_reverse_leg()
	_verify_draw_path_uses_staged_builder()
	_verify_staged_rebuild_keeps_previous_map()
	_verify_loading_prewarm_bakes_walking_geometry()
	await _verify_live_viewport_wins_over_fallback()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	if _failures.is_empty():
		print("tower_fullscreen_map_content_scale_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_m_key_content_scale_and_walking_zoom_reverse_leg() -> void:
	var flow := TowerAscentFlowOwner.new()
	_expect(flow.begin_vertical_slice(null, Callable(), {
		"run_id": "fullscreen-map-content-scale",
		"map_seed": 83521,
	}), "fullscreen-map scale fixture must enter the production Tower flow")
	var renderer := TowerAscentFlowRenderer.new()
	var map_model := renderer.build_fullscreen_map_model(flow, REPORTED_VIEWPORT)
	var content_rect: Rect2 = map_model.get("content_rect", Rect2())
	var world_rect: Rect2 = map_model.get("world_rect", Rect2())
	var map_scale := float(map_model.get("map_scale", 0.0))
	var expected_scale := content_rect.size.x / SOURCE_TILE_SIZE.x
	_expect(is_equal_approx(map_scale, expected_scale), "M-key map must derive one uniform scale from the live content width")
	_expect(is_equal_approx(world_rect.size.x, content_rect.size.x), "M-key scroll world must span the fullscreen content rect instead of staying 692px")
	_expect(is_equal_approx(world_rect.position.x, content_rect.position.x), "scaled M-key scroll world must remain aligned to the content rect")
	_expect(
		is_equal_approx(
			float((map_model.get("camera", {}) as Dictionary).get("render_zoom_multiplier", 0.0)),
			clampf(
				float(map_model.get("minimum_cover_zoom", 0.0))
					/ TowerAscentTuning.TEMP_MAP_DEFAULT_ZOOMOUT_DIVISOR,
				float(map_model.get("minimum_fit_all_zoom", 0.0)),
				float(map_model.get("minimum_cover_zoom", 0.0))
			)
		),
		"M-key overview must derive its default from four wheel-down notches"
	)
	_expect(bool(map_model.get("subcover_active", false)), "M-key default must enable the scroll surround")
	var plaque_size: Vector2 = map_model.get("plaque_size", Vector2.ZERO)
	_expect(plaque_size.is_equal_approx(SOURCE_PLAQUE_SIZE * expected_scale), "floor plaques must follow the same fullscreen map scale")
	_expect(is_equal_approx(float(map_model.get("art_size", 0.0)), SOURCE_ART_SIZE * expected_scale), "node icons must follow the same fullscreen map scale")

	var floor_bands: Array = map_model.get("floor_bands", [])
	_expect(not floor_bands.is_empty(), "scaled map must retain its production floor bands")
	if not floor_bands.is_empty():
		var band_rect: Rect2 = (floor_bands[0] as Dictionary).get("rect", Rect2())
		_expect(band_rect.size.is_equal_approx(SOURCE_TILE_SIZE * expected_scale), "scroll art tiles must preserve their 692:320 aspect ratio under fullscreen scale")
	var brush_width := _first_route_brush_width(map_model.get("edges", []))
	_expect(is_equal_approx(brush_width, SOURCE_ROUTE_WIDTH * expected_scale), "route brush thickness must follow the same fullscreen map scale")

	var target_ids: Array[String] = flow.get_route_target_ids()
	_expect(not target_ids.is_empty(), "walking reverse leg must expose a route target")
	if target_ids.is_empty():
		return
	flow.call("_resolve_route_target", target_ids[0])
	var total := (
		TowerAscentTuning.TEMP_MAP_TRANSITION_BATTLE_FADE_OUT_SEC
		+ TowerAscentTuning.TEMP_MAP_TRANSITION_MAP_FADE_IN_SEC
		+ TowerAscentTuning.TEMP_MAP_TRANSITION_CAMERA_ZOOM_IN_SEC
		+ TowerAscentTuning.TEMP_MAP_TRANSITION_TRAVEL_SEC
		+ TowerAscentTuning.TEMP_MAP_TRANSITION_ARRIVE_VANISH_SEC
		+ TowerAscentTuning.TEMP_MAP_TRANSITION_MAP_FADE_OUT_SEC
	)
	flow.set_transition_progress_for_qa(
		(
			TowerAscentTuning.TEMP_MAP_TRANSITION_BATTLE_FADE_OUT_SEC
			+ TowerAscentTuning.TEMP_MAP_TRANSITION_MAP_FADE_IN_SEC
		) / total
	)
	var walking_model := renderer.build_fullscreen_map_model(flow, REPORTED_VIEWPORT)
	var walking_camera: Dictionary = walking_model.get("camera", {})
	_expect(is_equal_approx(float(walking_model.get("map_scale", 0.0)), 1.0), "walking path must retain the approved source-art coordinate scale instead of inheriting M-key expansion")
	_expect(is_equal_approx(float((walking_model.get("world_rect", Rect2()) as Rect2).size.x), SOURCE_TILE_SIZE.x), "walking path must retain the approved 692px source band before camera zoom")
	var expected_walking_zoom := clampf(
		float(walking_model.get("minimum_cover_zoom", 0.0))
			/ TowerAscentTuning.TEMP_MAP_DEFAULT_ZOOMOUT_DIVISOR,
		float(walking_model.get("minimum_fit_all_zoom", 0.0)),
		float(walking_model.get("minimum_cover_zoom", 0.0))
	)
	_expect(is_equal_approx(float(walking_camera.get("render_zoom_multiplier", 0.0)), expected_walking_zoom), "walking transition must begin at the same four-notch-out base")
	_expect(is_equal_approx(float(walking_model.get("art_size", 0.0)) * expected_walking_zoom, SOURCE_ART_SIZE * expected_walking_zoom), "walking icon scale must follow the effective default camera zoom")


func _verify_draw_path_uses_staged_builder() -> void:
	var flow := TowerAscentFlowOwner.new()
	_expect(flow.begin_vertical_slice(null, Callable(), {
		"run_id": "fullscreen-map-staged-draw",
		"map_seed": 83521,
	}), "staged draw fixture must enter the production Tower flow")
	var spy := DrawSpyRenderer.new(false)
	var canvas := Node2D.new()
	spy.draw_fullscreen_map(canvas, flow, Rect2(Vector2.ZERO, Vector2(1920.0, 1080.0)))
	_expect(spy.draw_builds == 1, "production fullscreen draw must ask the staged draw builder, not the synchronous one")
	canvas.free()


func _verify_staged_rebuild_keeps_previous_map() -> void:
	# A new graph revision whose route geometry is not cached. Dropping the pure
	# geometry cache forces that rebuild through the draw path here.
	var flow := TowerAscentFlowOwner.new()
	_expect(flow.begin_vertical_slice(null, Callable(), {
		"run_id": "fullscreen-map-staged-rebuild",
		"map_seed": 83521,
	}), "staged rebuild fixture must enter the production Tower flow")
	var renderer := TowerAscentFlowRenderer.new()
	var map_model: Object = renderer.get("_map_render_model")
	var viewport := Rect2(Vector2.ZERO, Vector2(1920.0, 1080.0))
	var first: Dictionary = renderer.build_fullscreen_map_model_for_draw(flow, viewport)
	var start: Dictionary = renderer.get_render_cache_debug_state()
	_expect(not first.is_empty() and int(start.fullscreen_stale_frame_count) == 0, "first map draw builds synchronously when no previous map can stand in")
	(map_model.get("_route_geometry_cache") as Dictionary).clear()
	flow.set("_map_render_revision", int(flow.get("_map_render_revision")) + 1)
	var staged: Dictionary = renderer.build_fullscreen_map_model_for_draw(flow, viewport)
	var after_first: Dictionary = renderer.get_render_cache_debug_state()
	_expect(not staged.is_empty(), "staged rebuild keeps drawing a map on its first frame")
	_expect(staged.get("overview_edges") == first.get("overview_edges") and staged.get("world_rect") == first.get("world_rect"), "stand-in frame draws the previous static map")
	_expect(int(after_first.fullscreen_build_count) == int(start.fullscreen_build_count), "first staged frame must not finish the route rebuild")
	_expect(int(after_first.fullscreen_stale_frame_count) == 1, "stand-in frame is counted once")
	var frames := 1
	var finished: Dictionary = {}
	while frames < 512:
		frames += 1
		finished = renderer.build_fullscreen_map_model_for_draw(flow, viewport)
		if int(renderer.get_render_cache_debug_state().fullscreen_build_count) > int(start.fullscreen_build_count):
			break
	var done: Dictionary = renderer.get_render_cache_debug_state()
	_expect(frames > 2 and frames < 512, "route rebuild must span several bounded frames (frames=%d)" % frames)
	_expect(int(done.fullscreen_build_count) == int(start.fullscreen_build_count) + 1, "staged rebuild publishes exactly one new map")
	_expect(int(done.route_geometry_build_count) == int(start.route_geometry_build_count) + 1, "staged rebuild builds route geometry exactly once")
	var expected: Dictionary = TowerAscentFlowRenderer.new().build_fullscreen_map_model(flow, viewport)
	_expect(
		finished.get("overview_edges") == expected.get("overview_edges")
		and finished.get("world_rect") == expected.get("world_rect")
		and is_equal_approx(float(finished.get("map_scale", 0.0)), float(expected.get("map_scale", -1.0))),
		"staged map must equal the synchronous production map"
	)
	var stale_before := int(done.fullscreen_stale_frame_count)
	(map_model.get("_route_geometry_cache") as Dictionary).clear()
	flow.set("_map_render_revision", int(flow.get("_map_render_revision")) + 1)
	var direct: Dictionary = renderer.build_fullscreen_map_model(flow, viewport)
	_expect(not direct.is_empty() and int(renderer.get_render_cache_debug_state().fullscreen_stale_frame_count) == stale_before, "synchronous callers still rebuild in one call without a stand-in")
	(map_model.get("_route_geometry_cache") as Dictionary).clear()
	flow.set("_map_render_revision", int(flow.get("_map_render_revision")) + 1)
	var resized: Dictionary = renderer.build_fullscreen_map_model_for_draw(flow, Rect2(Vector2.ZERO, Vector2(1280.0, 720.0)))
	_expect(not resized.is_empty() and int(renderer.get_render_cache_debug_state().fullscreen_stale_frame_count) == stale_before, "a resized map rebuilds synchronously instead of drawing the old size")


func _verify_loading_prewarm_bakes_walking_geometry() -> void:
	# 10/05 live: each run's first route travel after its first victory switched
	# the map to walking_source and built that geometry in one draw (57.8 and
	# 60.8 ms). The loading path bakes both modes; the reverse leg skips loading.
	var viewport := Rect2(Vector2.ZERO, Vector2(1920.0, 1080.0))
	var travel_start := (
		(
			TowerAscentTuning.TEMP_MAP_TRANSITION_BATTLE_FADE_OUT_SEC
			+ TowerAscentTuning.TEMP_MAP_TRANSITION_MAP_FADE_IN_SEC
		)
		/ (
			TowerAscentTuning.TEMP_MAP_TRANSITION_BATTLE_FADE_OUT_SEC
			+ TowerAscentTuning.TEMP_MAP_TRANSITION_MAP_FADE_IN_SEC
			+ TowerAscentTuning.TEMP_MAP_TRANSITION_CAMERA_ZOOM_IN_SEC
			+ TowerAscentTuning.TEMP_MAP_TRANSITION_TRAVEL_SEC
			+ TowerAscentTuning.TEMP_MAP_TRANSITION_ARRIVE_VANISH_SEC
			+ TowerAscentTuning.TEMP_MAP_TRANSITION_MAP_FADE_OUT_SEC
		)
	)
	for baked: bool in [true, false]:
		var flow := TowerAscentFlowOwner.new()
		_expect(flow.begin_vertical_slice(null, Callable(), {
			"run_id": "fullscreen-map-walking-prewarm-%s" % str(baked),
			"map_seed": 83521,
		}), "walking prewarm fixture must enter the production Tower flow")
		var renderer := TowerAscentFlowRenderer.new()
		if baked:
			var yields := 0
			while renderer.build_fullscreen_map_model(flow, viewport, true).is_empty() and yields < 512:
				yields += 1
			var loaded: Dictionary = renderer.get_render_cache_debug_state()
			_expect(yields > 2 and yields < 512, "loading must stage its map work across bounded steps (yields=%d)" % yields)
			_expect(
				int(loaded.alternate_geometry_build_count) == 1 and int(loaded.route_geometry_entries) == 2,
				"loading must bake the overview and walking route geometry together"
			)
		else:
			_expect(not renderer.build_fullscreen_map_model_for_draw(flow, viewport).is_empty(), "reverse leg draws its overview map without loading")
		var target_ids: Array[String] = flow.get_route_target_ids()
		_expect(not target_ids.is_empty(), "walking prewarm fixture must expose a route target")
		if target_ids.is_empty():
			return
		flow.call("_resolve_route_target", target_ids[0])
		flow.set_transition_progress_for_qa(travel_start)
		_expect(flow.get_phase_name() == "MAP_TRANSITION", "route travel must run in MAP_TRANSITION")
		var before := int(renderer.get_render_cache_debug_state().route_geometry_build_count)
		var walking: Dictionary = renderer.build_fullscreen_map_model_for_draw(flow, viewport)
		var built := int(renderer.get_render_cache_debug_state().route_geometry_build_count) - before
		_expect(
			not walking.is_empty() and is_equal_approx(float(walking.get("map_scale", 0.0)), 1.0),
			"the travel draw must use the walking_source map"
		)
		if baked:
			_expect(built == 0, "first travel draw after loading must reuse the baked walking geometry")
		else:
			_expect(built == 1, "reverse leg: without loading the first travel draw builds walking geometry in that frame")


func _verify_live_viewport_wins_over_fallback() -> void:
	var canvas := Node2D.new()
	get_root().add_child(canvas)
	await process_frame
	var fallback := Rect2(Vector2.ZERO, Vector2(760.0, 750.0))
	var resolved := TowerAscentFlowRenderer.new().resolve_fullscreen_rect(canvas, fallback)
	_expect(resolved == canvas.get_viewport_rect(), "GRT-044: in-tree fullscreen map must use canvas.get_viewport_rect()")
	_expect(resolved != fallback, "GRT-044: live viewport must not degrade to the playfield fallback")
	get_root().remove_child(canvas)
	canvas.free()


func _first_route_brush_width(edges_value: Variant) -> float:
	var edges: Array = edges_value if edges_value is Array else []
	for edge_value in edges:
		if not (edge_value is Dictionary):
			continue
		var quads: Array = (edge_value as Dictionary).get("brush_quads", [])
		if not quads.is_empty() and quads[0] is Dictionary:
			return float((quads[0] as Dictionary).get("target_width", 0.0))
	return 0.0


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

extends RefCounted

# Owns cached map render models, prepared fullscreen geometry, camera projection and hit testing. Generation and camera state remain external.

const MapRouteGeometry := preload("res://scripts/tower_ascent/tower_map_route_geometry.gd")

var _routes: MapRouteGeometry

const TowerAscentMapIconography := preload("res://scripts/tower_ascent/tower_ascent_map_iconography.gd")

var _map_iconography: TowerAscentMapIconography

const TowerAscentMapCloudLayer := preload("res://scripts/tower_ascent/tower_ascent_map_cloud_layer.gd")

var _map_cloud_layer: TowerAscentMapCloudLayer
const MetaPerf := preload("res://scripts/core/meta_screen_perf.gd")

const FloorTitleChrome := preload("res://scripts/tower_ascent/tower_floor_title_chrome_drawer.gd")

const TowerAscentTuning := preload(
	"res://scripts/tower_ascent/tower_ascent_tuning.gd"
)

const TowerAscentMapCameraModel := preload(
	"res://scripts/tower_ascent/tower_ascent_map_camera_model.gd"
)

const TowerAscentMapPathGeometry := preload(
	"res://scripts/tower_ascent/tower_ascent_map_path_geometry.gd"
)

const TowerMapScrollAssetCatalog := preload(
	"res://scripts/tower_ascent/tower_map_scroll_asset_catalog.gd"
)

const NODE_ART_PATHS := {
	"boss": "res://assets/sprites/stage1/dalji/dalji_boss_portrait_2x2.png",
	"combat": "res://assets/sprites/stage1/dalji/dalji_boss_portrait_2x2.png",
	"enraged": "res://assets/sprites/stage1/dalji/dalji_boss_portrait_2x2.png",
	"shop": "res://assets/ui/plaza/interior/plaza_shop_strewn_coin_pile_autosprite_static_v1.png",
	"training": "res://assets/sprites/perks/common_training_perk_icon.png",
	"fallen_monk": "res://assets/sprites/perks/soul_summon_art_manual_icon.png",
	"guardian_spring": "res://assets/sprites/lingpet/guardian_spirit_egg_traditional_item_icon_v1.png",
	"rest": "res://assets/sprites/items/campfire_icon_hq_v1.png",
}

const MAP_RECT := Rect2(34.0, 24.0, 692.0, 702.0)

const MAP_SCROLL_TILE_SIZE := Vector2(692.0, 320.0)

const MAP_SCROLL_BAND_SEAM_OVERLAP_WORLD_PX := 16.0

const MAP_SCROLL_BAND_SOURCE_EDGE_GUARD_WORLD_PX := 0.0

const MAP_SCROLL_ROW_PITCH := 160.0

const MAP_SCROLL_NODE_ART_SIZE := 32.0

const MAP_SCROLL_ROUTE_ENDPOINT_CLEARANCE_RATIO := 0.42

const MAP_SCROLL_PLAQUE_SIZE := Vector2(184.0, 24.0)

const MAP_SURROUND_HUMAN := Color(0.018, 0.012, 0.01, 1.0)

const MAP_SURROUND_IMMORTAL := Color(0.018, 0.03, 0.035, 1.0)

const SUBCOVER_ZOOM_EPSILON := 0.0001

var _cached_graph_key := ""

var _cached_render_model: Dictionary = {}

var _cached_fullscreen_key := ""

var _fullscreen_geometry_prewarm: Dictionary = {}

# Loading also bakes the other fullscreen mode's route geometry. The first
# MAP_TRANSITION after a run's first victory switches to walking_source and
# otherwise builds that geometry in one draw (10/05 live: 57.8 and 60.8 ms).
const ROUTE_GEOMETRY_CACHE_CAPACITY := 2

var _alternate_geometry_ready_key := ""

var _alternate_geometry_build_count := 0

# Draw-path rebuilds keep the previous static map of the same flow phase,
# viewport and mode on screen while new route geometry is staged across frames.
var _previous_fullscreen_model: Dictionary = {}

var _previous_fullscreen_signature := ""

var _fullscreen_stale_frame_count := 0

var _route_geometry_cache: Dictionary = {}

var _route_geometry_hit_count := 0

var _route_geometry_build_count := 0

var _cached_fullscreen_model: Dictionary = {}

var _last_fullscreen_model: Dictionary = {}

var _graph_cache_build_count := 0

var _fullscreen_cache_build_count := 0

var _path_cache_build_count := 0

var _path_cached_dot_count := 0

var _path_cached_dot_gap := 0.0

var _path_cached_brush_segment_count := 0


func _init(routes: MapRouteGeometry, map_iconography: TowerAscentMapIconography, map_cloud_layer: TowerAscentMapCloudLayer) -> void:
	_routes = routes
	_map_iconography = map_iconography
	_map_cloud_layer = map_cloud_layer


static func surround_color_for_realm(realm_kind: String) -> Color:
	return MAP_SURROUND_IMMORTAL if realm_kind == "immortal_realm" else MAP_SURROUND_HUMAN


func build_fullscreen_map_model(
	flow: Object,
	viewport_rect: Rect2,
	allow_yield: bool = false,
	keep_previous_while_building: bool = false
) -> Dictionary:
	var base := build_render_model(flow)
	if base.is_empty() or viewport_rect.size.x <= 0.0 or viewport_rect.size.y <= 0.0:
		_last_fullscreen_model = {}
		return {}
	var fit_content_width := str(flow.get_phase_name()) != "MAP_TRANSITION"
	var fullscreen_key := "%s:%0.3f:%0.3f:%s" % [
		_cached_graph_key,
		viewport_rect.size.x,
		viewport_rect.size.y,
		"overview_fit" if fit_content_width else "walking_source",
	]
	var static_model := _cached_fullscreen_model
	if fullscreen_key != _cached_fullscreen_key:
		# Revision-only rebuilds reuse cached route geometry. When a draw-path
		# rebuild must recompute it, stage the work and keep the previous map of the
		# same flow phase, size and mode on screen meanwhile.
		var progressive := (
			keep_previous_while_building
			and not _previous_fullscreen_model.is_empty()
			and _previous_fullscreen_signature == _fullscreen_display_signature(fullscreen_key)
		)
		var static_base := _build_full_tower_overview_base(flow, base) if fit_content_width else base
		var prepared_model := _build_static_fullscreen_map_model(
			static_base,
			viewport_rect,
			fit_content_width,
			fullscreen_key,
			allow_yield or progressive
		)
		if prepared_model.is_empty():
			if not progressive:
				return {}
			_fullscreen_stale_frame_count += 1
			static_model = _previous_fullscreen_model
		else:
			_cached_fullscreen_key = fullscreen_key
			_cached_fullscreen_model = prepared_model
			_previous_fullscreen_model = {}
			_previous_fullscreen_signature = ""
			_fullscreen_cache_build_count += 1
			static_model = prepared_model
	if static_model.is_empty():
		return {}
	if allow_yield and not keep_previous_while_building and _alternate_geometry_ready_key != fullscreen_key:
		if not _prewarm_alternate_mode_geometry(flow, base, viewport_rect, fit_content_width):
			return {}
		_alternate_geometry_ready_key = fullscreen_key
	var model := static_model.duplicate(false)
	model["floor_ember_preview"] = flow.get_pending_floor_ember_preview() if flow.has_method("get_pending_floor_ember_preview") else {}
	model["active_candidate_ids"] = base.get("active_candidate_ids", [])
	model["current_node_id"] = str(base.get("current_node_id", ""))
	model["selected_target_id"] = str(base.get("selected_target_id", ""))
	model["pointer_selected_node_id"] = (
		str(flow.get_map_pointer_selected_node_id())
		if flow.has_method("get_map_pointer_selected_node_id")
		else ""
	)
	model["route_history"] = base.get("route_history", [])
	model["floor_reveal_visual"] = (
		flow.get_floor_reveal_visual_model()
		if flow.has_method("get_floor_reveal_visual_model")
		else {"revealed_floor": 0}
	)
	model["run_intro_title_visual"] = (
		flow.get_run_intro_title_visual_model()
		if flow.has_method("get_run_intro_title_visual_model")
		else {}
	)
	model["transition_marker"] = _build_fullscreen_transition_marker(
		flow,
		base,
		model.get("world_rect", Rect2()),
		model.get("position_by_id", {}),
		model.get("edges", [])
	)
	var transition_marker: Dictionary = model.get("transition_marker", {})
	var focus_world_position: Vector2 = (
		transition_marker.get("world_position", Vector2.ZERO)
		if not transition_marker.is_empty()
		else model.get("position_by_id", {}).get(
			str(base.get("current_node_id", "")),
			(model.get("world_rect", Rect2()) as Rect2).end
		)
	)
	var camera_intro_multiplier := maxf(
		1.0,
		float(transition_marker.get("camera_zoom_multiplier", 1.0))
	)
	var minimum_cover_zoom := float(model.get("minimum_cover_zoom", 1.0))
	var minimum_fit_all_zoom := float(model.get("minimum_fit_all_zoom", 1.0))
	var default_camera_base_multiplier := clampf(
		minimum_cover_zoom / TowerAscentTuning.TEMP_MAP_DEFAULT_ZOOMOUT_DIVISOR,
		minimum_fit_all_zoom,
		minimum_cover_zoom
	)
	var camera_base_multiplier := lerpf(
		default_camera_base_multiplier,
		float(model.get("preferred_camera_zoom", minimum_cover_zoom)),
		float(transition_marker.get("camera_zoom_progress", 0.0))
	)
	var camera_render_multiplier := camera_base_multiplier * camera_intro_multiplier
	var camera_focus_x_blend := clampf(
		inverse_lerp(
			TowerAscentTuning.TEMP_MAP_CAMERA_INTRO_START_MULTIPLIER,
			TowerAscentTuning.TEMP_MAP_CAMERA_INTRO_END_MULTIPLIER,
			camera_intro_multiplier
		),
		0.0,
		1.0
	)
	var has_manual_zoom := (
		flow.has_method("has_map_camera_manual_zoom_override")
		and bool(flow.has_map_camera_manual_zoom_override())
		and flow.has_method("get_map_camera_manual_zoom_multiplier")
	)
	if has_manual_zoom:
		camera_render_multiplier = clampf(
			float(flow.get_map_camera_manual_zoom_multiplier()),
			float(model.get("minimum_fit_all_zoom", 1.0)),
			maxf(
				float(model.get("minimum_cover_zoom", 1.0)),
				TowerAscentTuning.TEMP_MAP_WHEEL_ZOOM_MAX
			)
		)
	var subcover_active := (
		camera_render_multiplier + SUBCOVER_ZOOM_EPSILON < minimum_cover_zoom
	)
	var camera_world_rect: Rect2 = (
		model.get("fit_all_camera_world_rect", model.get("camera_world_rect", Rect2()))
		if subcover_active
		else model.get("camera_world_rect", Rect2())
	)
	model["camera_world_rect"] = camera_world_rect
	if subcover_active:
		model["nodes"] = model.get("overview_nodes", model.get("nodes", []))
		model["edges"] = model.get("overview_edges", model.get("edges", []))
		model["floor_bands"] = model.get(
			"overview_floor_bands",
			model.get("floor_bands", [])
		)
		model["scroll_background"] = model.get(
			"overview_scroll_background",
			model.get("scroll_background", {})
		)
		model["position_by_id"] = model.get(
			"overview_position_by_id",
			model.get("position_by_id", {})
		)
	var camera_model := TowerAscentMapCameraModel.build(
		model.get("camera_view_rect", Rect2()),
		camera_world_rect,
		focus_world_position,
		0.0,
		TowerAscentTuning.TEMP_MAP_CAMERA_FOCUS_Y_RATIO,
		camera_render_multiplier,
		camera_focus_x_blend
	)
	if (
		flow.has_method("has_map_camera_manual_override")
		and bool(flow.has_map_camera_manual_override())
		and flow.has_method("get_map_camera_manual_offset")
	):
		var manual_camera_offset: Vector2 = flow.get_map_camera_manual_offset()
		var previous_camera: Dictionary = _last_fullscreen_model.get("camera", {})
		if (
			not has_manual_zoom
			and not previous_camera.is_empty()
			and flow.has_method("reanchor_map_camera_manual_offset")
		):
			var previous_zoom := float(previous_camera.get(
				"render_zoom_multiplier",
				previous_camera.get("zoom_multiplier", camera_render_multiplier)
			))
			if not is_equal_approx(previous_zoom, camera_render_multiplier):
				var previous_view_rect: Rect2 = previous_camera.get(
					"view_rect",
					model.get("camera_view_rect", Rect2())
				)
				var previous_manual_camera_offset: Vector2 = previous_camera.get(
					"manual_camera_offset",
					manual_camera_offset
				)
				manual_camera_offset = flow.reanchor_map_camera_manual_offset(
					previous_view_rect.get_center(),
					previous_camera.get("offset", manual_camera_offset),
					previous_manual_camera_offset,
					previous_zoom,
					camera_render_multiplier
				)
		TowerAscentMapCameraModel.apply_offset_override(
			camera_model,
			manual_camera_offset
		)
		# Keep the last requested offset beside the clamped presentation offset.
		# The next zoom step may carry only pointer movement accumulated since this
		# frame; fitted-axis overflow must not become a latent pan when cover opens.
		camera_model["manual_camera_offset"] = manual_camera_offset
	camera_model["base_zoom_multiplier"] = camera_base_multiplier
	camera_model["render_zoom_multiplier"] = camera_render_multiplier
	# Keep the established intro-only diagnostic field stable; all drawing and
	# hit testing read render_zoom_multiplier.
	camera_model["zoom_multiplier"] = camera_intro_multiplier
	camera_model["minimum_cover_zoom"] = float(model.get("minimum_cover_zoom", 1.0))
	camera_model["minimum_fit_all_zoom"] = float(model.get("minimum_fit_all_zoom", 1.0))
	camera_model["maximum_zoom"] = maxf(
		float(model.get("minimum_cover_zoom", 1.0)),
		TowerAscentTuning.TEMP_MAP_WHEEL_ZOOM_MAX
	)
	model["subcover_active"] = subcover_active
	model["surround_color"] = surround_color_for_realm(str(model.get(
		"realm_kind",
		"human_realm"
	)))
	model["camera"] = camera_model
	_last_fullscreen_model = model
	return model


func _prewarm_alternate_mode_geometry(
	flow: Object,
	base: Dictionary,
	viewport_rect: Rect2,
	fit_content_width: bool
) -> bool:
	# Only the route geometry cache entry matters; the alternate static model is
	# rebuilt cheaply from it when that mode is first drawn.
	var alternate_fit := not fit_content_width
	var alternate_base := _build_full_tower_overview_base(flow, base) if alternate_fit else base
	if _build_static_fullscreen_map_model(alternate_base, viewport_rect, alternate_fit, "", true).is_empty():
		return false
	_alternate_geometry_build_count += 1
	return true


static func _fullscreen_display_signature(fullscreen_key: String) -> String:
	# "<flow>:<phase>:<revision>:<width>:<height>:<mode>" minus the revision: a
	# previous map may stand in only for the same flow phase, size and mode.
	var parts := fullscreen_key.split(":")
	if parts.size() != 6:
		return ""
	parts.remove_at(2)
	return ":".join(parts)


func _build_full_tower_overview_base(flow: Object, active_base: Dictionary) -> Dictionary:
	if not flow.has_method("get_graph_phases"):
		return active_base
	var phases: Array = flow.get_graph_phases()
	if phases.size() <= 1:
		return active_base
	var overview := active_base.duplicate(false)
	var floors: Array[Dictionary] = []
	var nodes: Array[Dictionary] = []
	var edges: Array[Dictionary] = []
	var active_phase: Dictionary = active_base.get("phase", {})
	var active_phase_id := str(active_phase.get("id", ""))
	for phase_variant in phases:
		if not (phase_variant is Dictionary):
			continue
		var phase := phase_variant as Dictionary
		var realm_kind := str(phase.get("realm_kind", "human_realm"))
		var phase_is_active := str(phase.get("id", "")) == active_phase_id
		for floor_variant in phase.get("floors", []):
			if not (floor_variant is Dictionary):
				continue
			var floor_data := (floor_variant as Dictionary).duplicate(true)
			floor_data["realm_kind"] = realm_kind
			floor_data["overview_active_phase"] = phase_is_active
			floors.append(floor_data)
		for node_variant in phase.get("nodes", []):
			if not (node_variant is Dictionary):
				continue
			var node := (node_variant as Dictionary).duplicate(true)
			node["realm_kind"] = realm_kind
			node["overview_active_phase"] = phase_is_active
			# Locked registry-only data contributes layout and cloud bounds, but it
			# is neither rendered nor hittable until the gameplay content unlocks.
			node["overview_hidden"] = str(node.get(
				"content_state",
				"generated"
			)) != "generated"
			nodes.append(node)
		for edge_variant in phase.get("edges", []):
			if edge_variant is Dictionary:
				edges.append((edge_variant as Dictionary).duplicate(true))
	if floors.is_empty() or nodes.is_empty():
		return active_base
	overview["floors"] = floors
	overview["nodes"] = nodes
	overview["edges"] = edges
	overview["full_tower_overview"] = true
	return overview


func _build_static_fullscreen_map_model(
	base: Dictionary,
	viewport_rect: Rect2,
	fit_content_width: bool = true,
	_prewarm_key: String = "",
	allow_yield: bool = false
) -> Dictionary:
	var outer_margin := minf(viewport_rect.size.x, viewport_rect.size.y) * TowerAscentTuning.TEMP_MAP_OUTER_MARGIN_RATIO
	var safe_content_bounds := viewport_rect.grow(-outer_margin)
	var panel_rect := viewport_rect
	var side_gutter := safe_content_bounds.size.x * TowerAscentTuning.TEMP_MAP_SIDE_GUTTER_RATIO
	var top_inset := viewport_rect.size.y * TowerAscentTuning.TEMP_MAP_CONTENT_TOP_RATIO
	var bottom_inset := viewport_rect.size.y * TowerAscentTuning.TEMP_MAP_CONTENT_BOTTOM_RATIO
	var content_rect := Rect2(
		safe_content_bounds.position + Vector2(side_gutter, top_inset),
		Vector2(
			maxf(1.0, safe_content_bounds.size.x - side_gutter * 2.0),
			maxf(1.0, safe_content_bounds.size.y - top_inset - bottom_inset)
		)
	)
	var map_scale := (
		maxf(0.001, content_rect.size.x / MAP_SCROLL_TILE_SIZE.x)
		if fit_content_width
		else 1.0
	)
	var scaled_tile_size := MAP_SCROLL_TILE_SIZE * map_scale
	var scaled_row_pitch := MAP_SCROLL_ROW_PITCH * map_scale
	var nodes: Array = base.get("nodes", [])
	var source_min_x := INF
	var source_max_x := -INF
	var source_min_y := INF
	var source_max_y := -INF
	var unique_rows: Dictionary = {}
	for node_variant in nodes:
		if not (node_variant is Dictionary):
			continue
		var source_position := _vector2((node_variant as Dictionary).get("position", Vector2.ZERO))
		source_min_x = minf(source_min_x, source_position.x)
		source_max_x = maxf(source_max_x, source_position.x)
		source_min_y = minf(source_min_y, source_position.y)
		source_max_y = maxf(source_max_y, source_position.y)
		unique_rows[int(round(source_position.y))] = true
	if not is_finite(source_min_y) or not is_finite(source_max_y):
		return {}
	var sorted_source_rows: Array = unique_rows.keys()
	sorted_source_rows.sort()
	var row_index_by_source_y: Dictionary = {}
	for row_index in range(sorted_source_rows.size()):
		row_index_by_source_y[int(sorted_source_rows[row_index])] = row_index
	var active_first_row_index := 0
	var found_active_row := false
	for node_variant in nodes:
		if not (node_variant is Dictionary):
			continue
		var node := node_variant as Dictionary
		if not bool(node.get("overview_active_phase", true)):
			continue
		var source_position := _vector2(node.get("position", Vector2.ZERO))
		var source_row_index := int(row_index_by_source_y.get(
			int(round(source_position.y)),
			0
		))
		active_first_row_index = (
			mini(active_first_row_index, source_row_index)
			if found_active_row
			else source_row_index
		)
		found_active_row = true
	var world_rect := Rect2(
		Vector2(
			content_rect.get_center().x - scaled_tile_size.x * 0.5,
			content_rect.position.y - float(active_first_row_index) * scaled_row_pitch
		),
		Vector2(
			scaled_tile_size.x,
			maxf(
				scaled_row_pitch,
				float(maxi(0, sorted_source_rows.size() - 1)) * scaled_row_pitch
			)
		)
	)
	var art_size := MAP_SCROLL_NODE_ART_SIZE * map_scale
	var lane_span := world_rect.size.x * TowerAscentTuning.TEMP_MAP_LANE_SPAN_RATIO
	var center_x := world_rect.get_center().x
	var position_by_id: Dictionary = {}
	var projected_node_by_id: Dictionary = {}
	var projected_nodes: Array[Dictionary] = []
	for node_variant in nodes:
		if not (node_variant is Dictionary):
			continue
		var node := (node_variant as Dictionary).duplicate(true)
		var source_position := _vector2(node.get("position", Vector2.ZERO))
		var source_x_ratio := (
			lerpf(-1.0, 1.0, inverse_lerp(source_min_x, source_max_x, source_position.x))
			if not is_equal_approx(source_min_x, source_max_x)
			else 0.0
		)
		var source_row_index := int(row_index_by_source_y.get(int(round(source_position.y)), 0))
		var screen_position := Vector2(
			center_x + source_x_ratio * lane_span,
			world_rect.position.y
				+ float(source_row_index) * scaled_row_pitch
		)
		var node_kind := str(node.get("kind", ""))
		node["world_position"] = screen_position
		node["world_art_rect"] = Rect2(
			screen_position - Vector2.ONE * art_size * 0.5,
			Vector2.ONE * art_size
		)
		node["art_path"] = str(NODE_ART_PATHS.get(node_kind, NODE_ART_PATHS["combat"]))
		var node_id := str(node.get("id", ""))
		position_by_id[node_id] = screen_position
		projected_node_by_id[node_id] = node
		projected_nodes.append(node)
	var node_hit_cell_size := maxf(1.0, art_size)
	var node_hit_ids_by_cell: Dictionary = {}
	for node in projected_nodes:
		if bool(node.get("overview_hidden", false)):
			continue
		var hit_node_id := str(node.get("id", ""))
		var hit_rect: Rect2 = node.get("world_art_rect", Rect2())
		var minimum_cell := Vector2i(
			floori(hit_rect.position.x / node_hit_cell_size),
			floori(hit_rect.position.y / node_hit_cell_size)
		)
		var maximum_cell := Vector2i(
			floori((hit_rect.end.x - 0.001) / node_hit_cell_size),
			floori((hit_rect.end.y - 0.001) / node_hit_cell_size)
		)
		for cell_y in range(minimum_cell.y, maximum_cell.y + 1):
			for cell_x in range(minimum_cell.x, maximum_cell.x + 1):
				var cell := Vector2i(cell_x, cell_y)
				if not node_hit_ids_by_cell.has(cell):
					node_hit_ids_by_cell[cell] = []
				(node_hit_ids_by_cell[cell] as Array).append(hit_node_id)
	var straight_edges: Array[Dictionary] = []
	for edge_variant in base.get("edges", []):
		if not (edge_variant is Dictionary):
			continue
		var edge := edge_variant as Dictionary
		var from_id := str(edge.get("from", ""))
		var to_id := str(edge.get("to", ""))
		if not position_by_id.has(from_id) or not position_by_id.has(to_id):
			continue
		if (
			bool((projected_node_by_id.get(from_id, {}) as Dictionary).get(
				"overview_hidden",
				false
			))
			or bool((projected_node_by_id.get(to_id, {}) as Dictionary).get(
				"overview_hidden",
				false
			))
		):
			continue
		straight_edges.append({
			"from": from_id,
			"to": to_id,
			"from_position": position_by_id[from_id],
			"to_position": position_by_id[to_id],
		})
	# Graph revisions can update completion/selection without changing paths.
	# Cache only pure route geometry, never node visibility or camera state.
	var geometry_key := var_to_bytes([straight_edges, int(base.get("map_seed", 0)),
		art_size, map_scale, TowerAscentMapCloudLayer.estimate_draw_calls(projected_nodes, art_size, map_scale)]).hex_encode().sha256_text()
	var prepared_geometry: Dictionary = _route_geometry_cache.get(geometry_key, {})
	if prepared_geometry.is_empty():
		# The exact geometry algorithms and edge order are shared by synchronous
		# callers and the loading owner. Loading yields between stages and after
		# eight brush edges; no route, sample, polygon or texture is removed.
		if geometry_key.is_empty() or str(_fullscreen_geometry_prewarm.get("key", "")) != geometry_key:
			_fullscreen_geometry_prewarm = {"key": geometry_key}
		if not _fullscreen_geometry_prewarm.has("curves"):
			var geometry_start := MetaPerf.begin()
			var curved_edges := TowerAscentMapPathGeometry.build(
				straight_edges,
				int(base.get("map_seed", 0)),
				art_size,
				TowerAscentTuning.TEMP_MAP_PATH_CURVE_MIN_RATIO,
				TowerAscentTuning.TEMP_MAP_PATH_CURVE_MAX_RATIO,
				TowerAscentTuning.TEMP_MAP_PATH_CURVE_SKEW_RATIO,
				MAP_SCROLL_ROUTE_ENDPOINT_CLEARANCE_RATIO,
				TowerAscentTuning.TEMP_MAP_PATH_SAMPLE_MIN,
				TowerAscentTuning.TEMP_MAP_PATH_SAMPLE_MAX
			)
			MetaPerf.finish("geometry.curves", geometry_start)
			_fullscreen_geometry_prewarm["curves"] = curved_edges
			if allow_yield:
				return {}
		var curved_edges: Array[Dictionary] = _fullscreen_geometry_prewarm["curves"]
		if not _fullscreen_geometry_prewarm.has("dots"):
			var geometry_start := MetaPerf.begin()
			var dot_gap := art_size * TowerAscentTuning.TEMP_MAP_PATH_DOT_GAP_ART_RATIO
			var dotted_edges: Array[Dictionary] = []
			var cloud_draw_call_reserve := TowerAscentMapCloudLayer.estimate_draw_calls(
				projected_nodes,
				art_size,
				map_scale
			)
			var route_draw_call_budget := maxi(
				2,
				TowerAscentTuning.TEMP_MAP_PATH_DRAW_CALL_BUDGET - cloud_draw_call_reserve - FloorTitleChrome.BITMAP_DRAW_BUDGET
			)
			# This loop runs only while rebuilding the cached graph projection. If a
			# wider v7 graph exceeds the draw budget, it keeps every route and expresses
			# the same paths with wider dot spacing instead of clipping connections.
			for _budget_attempt in range(4):
				dotted_edges = TowerAscentMapPathGeometry.attach_dots(
					curved_edges,
					dot_gap,
					art_size * TowerAscentTuning.TEMP_MAP_PATH_DOT_OUTER_RADIUS_ART_RATIO,
					art_size * TowerAscentTuning.TEMP_MAP_PATH_DOT_INNER_RADIUS_ART_RATIO,
					TowerAscentTuning.TEMP_MAP_PATH_DOT_CIRCLE_SEGMENTS
				)
				var draw_call_count := TowerAscentMapPathGeometry.dot_count(dotted_edges) * 2
				if draw_call_count <= route_draw_call_budget:
					break
				dot_gap *= maxf(
					1.05,
					float(draw_call_count) / float(route_draw_call_budget)
				)
			MetaPerf.finish("geometry.dots", geometry_start)
			_fullscreen_geometry_prewarm["dots"] = dotted_edges
			_fullscreen_geometry_prewarm["dot_gap"] = dot_gap
			_fullscreen_geometry_prewarm["brushes"] = [] as Array[Dictionary]
			if allow_yield:
				return {}
		var dotted_edges: Array[Dictionary] = _fullscreen_geometry_prewarm["dots"]
		var dot_gap := float(_fullscreen_geometry_prewarm["dot_gap"])
		var projected_edges: Array[Dictionary] = _fullscreen_geometry_prewarm["brushes"]
		var geometry_start := MetaPerf.begin()
		var edge_end := mini(dotted_edges.size(), projected_edges.size() + 8) if allow_yield else dotted_edges.size()
		for edge_index in range(projected_edges.size(), edge_end):
			projected_edges.append_array(_routes._attach_route_brush_strips([dotted_edges[edge_index]], map_scale))
		MetaPerf.finish("geometry.brush_strips", geometry_start)
		if projected_edges.size() < dotted_edges.size():
			return {}
		_fullscreen_geometry_prewarm.clear()
		prepared_geometry = {"edges": projected_edges, "dot_gap": dot_gap}
		# Least-recently-used eviction keeps the overview and walking entries of
		# the current graph together; clearing everything would drop the pair.
		while _route_geometry_cache.size() >= ROUTE_GEOMETRY_CACHE_CAPACITY:
			_route_geometry_cache.erase(_route_geometry_cache.keys()[0])
		_route_geometry_cache[geometry_key] = prepared_geometry
		_route_geometry_build_count += 1
	else:
		_route_geometry_hit_count += 1
		_route_geometry_cache.erase(geometry_key)
		_route_geometry_cache[geometry_key] = prepared_geometry
	var projected_edges: Array[Dictionary] = prepared_geometry["edges"]
	var dot_gap := float(prepared_geometry["dot_gap"])
	var active_projected_nodes: Array[Dictionary] = []
	var active_position_by_id: Dictionary = {}
	for node in projected_nodes:
		if not bool(node.get("overview_active_phase", true)):
			continue
		active_projected_nodes.append(node)
		var active_node_id := str(node.get("id", ""))
		active_position_by_id[active_node_id] = node.get("world_position", Vector2.ZERO)
	var active_projected_edges: Array[Dictionary] = []
	for edge in projected_edges:
		if (
			active_position_by_id.has(str(edge.get("from", "")))
			and active_position_by_id.has(str(edge.get("to", "")))
		):
			active_projected_edges.append(edge)
	_path_cache_build_count += 1
	_path_cached_dot_count = TowerAscentMapPathGeometry.dot_count(projected_edges)
	_path_cached_dot_gap = dot_gap
	_path_cached_brush_segment_count = _routes._route_brush_segment_count(projected_edges)
	var segment_y_bounds: Dictionary = {}
	for node in projected_nodes:
		var segment_floor := int(node.get("segment_floor", node.get("floor", 0)))
		if segment_floor <= 0:
			continue
		var node_y := float((node.get("world_position", Vector2.ZERO) as Vector2).y)
		var y_bounds: Vector2 = segment_y_bounds.get(
			segment_floor,
			Vector2(node_y, node_y)
		)
		y_bounds.x = minf(y_bounds.x, node_y)
		y_bounds.y = maxf(y_bounds.y, node_y)
		segment_y_bounds[segment_floor] = y_bounds
	var floor_bands: Array[Dictionary] = []
	for floor_variant in base.get("floors", []):
		if not (floor_variant is Dictionary):
			continue
		var floor_data := floor_variant as Dictionary
		var rows: Array = floor_data.get("rows", [])
		if rows.is_empty() or not (rows[rows.size() - 1] is Dictionary):
			continue
		var gate_ids: Array = (rows[rows.size() - 1] as Dictionary).get("node_ids", [])
		if gate_ids.is_empty() or not position_by_id.has(str(gate_ids[0])):
			continue
		var floor_number := int(floor_data.get("floor", 0))
		var band_y := float((position_by_id[str(gate_ids[0])] as Vector2).y)
		var segment_bounds: Vector2 = segment_y_bounds.get(
			floor_number,
			Vector2(band_y, band_y)
		)
		# Segment ownership is half-open at the midpoint between adjacent
		# rows. A normal two-row floor remains one native 320px band, while
		# the expanded first-floor segment grows from its actual row extent.
		var band_rect := Rect2(
			world_rect.position.x,
			segment_bounds.x - scaled_row_pitch * 0.5,
			scaled_tile_size.x,
			segment_bounds.y - segment_bounds.x + scaled_row_pitch
		)
		floor_bands.append({
			"floor": floor_number,
			"segment_floor": floor_number,
			"realm_kind": str(floor_data.get(
				"realm_kind",
				base.get("realm_kind", "human_realm")
			)),
			"overview_active_phase": bool(floor_data.get(
				"overview_active_phase",
				true
			)),
			"y": band_y,
			# `rect` remains the approved 692:320 art tile contract.
			# `segment_rect` is the authoritative half-open ownership band and
			# may span multiple native tiles when a floor gains more rows.
			"rect": Rect2(
				world_rect.position.x,
				band_y - scaled_tile_size.y * 0.5,
				scaled_tile_size.x,
				scaled_tile_size.y
			),
			"segment_rect": band_rect,
		})
	var active_floor_bands: Array[Dictionary] = []
	var active_camera_world_rect := Rect2()
	var has_active_camera_world_rect := false
	for band_variant in floor_bands:
		if not (band_variant is Dictionary):
			continue
		var band := band_variant as Dictionary
		if not bool(band.get("overview_active_phase", true)):
			continue
		active_floor_bands.append(band)
		var band_rect: Rect2 = band.get("segment_rect", band.get("rect", Rect2()))
		active_camera_world_rect = (
			active_camera_world_rect.merge(band_rect)
			if has_active_camera_world_rect
			else band_rect
		)
		has_active_camera_world_rect = true
	var scroll_background := build_scroll_background_model(
		active_floor_bands,
		world_rect,
		str(base.get("realm_kind", "human_realm")),
		base.get("map_scroll_assets", {}),
		scaled_tile_size
	)
	var overview_scroll_background := build_scroll_background_model(
		floor_bands,
		world_rect,
		str(base.get("realm_kind", "human_realm")),
		base.get("map_scroll_assets", {}),
		scaled_tile_size
	)
	# The node layout keeps the established safe gutters, while the camera and
	# scroll artwork own the whole screen. `world_rect` is the exact opaque
	# map-art extent, so clamping against it cannot reveal the paper panel when a
	# cover crop tracks near an edge.
	var camera_view_rect := viewport_rect
	var fit_all_camera_world_rect: Rect2 = overview_scroll_background.get(
		"world_rect",
		Rect2(
			Vector2(world_rect.position.x, world_rect.position.y - scaled_tile_size.y * 0.5),
			Vector2(world_rect.size.x, world_rect.size.y + scaled_tile_size.y)
		)
	)
	var camera_world_rect: Rect2 = scroll_background.get(
		"world_rect",
		active_camera_world_rect
		if has_active_camera_world_rect
		else fit_all_camera_world_rect
	)
	var minimum_cover_zoom := TowerAscentMapCameraModel.minimum_cover_zoom(
		camera_view_rect,
		camera_world_rect
	)
	var minimum_fit_all_zoom := TowerAscentMapCameraModel.minimum_fit_all_zoom(
		camera_view_rect,
		fit_all_camera_world_rect
	)
	var preferred_camera_zoom := maxf(
		minimum_cover_zoom,
		TowerAscentTuning.TEMP_MAP_CAMERA_ZOOM if not fit_content_width else 1.0
	)
	var cloud_layer_model := _map_cloud_layer.build(
		projected_nodes,
		fit_all_camera_world_rect,
		int(base.get("map_seed", 0)),
		art_size,
		base.get("map_scroll_assets", {}),
		map_scale
	)
	return {
		"viewport_rect": viewport_rect,
		"panel_rect": panel_rect,
		"safe_content_bounds": safe_content_bounds,
		"content_rect": content_rect,
		"world_rect": world_rect,
		"camera_view_rect": camera_view_rect,
		"camera_world_rect": camera_world_rect,
		"fit_all_camera_world_rect": fit_all_camera_world_rect,
		"minimum_cover_zoom": minimum_cover_zoom,
		"minimum_fit_all_zoom": minimum_fit_all_zoom,
		"preferred_camera_zoom": preferred_camera_zoom,
		"cloud_layer": cloud_layer_model,
		"map_scale": map_scale,
		"plaque_size": MAP_SCROLL_PLAQUE_SIZE * map_scale,
		"nodes": active_projected_nodes,
		"edges": active_projected_edges,
		"floor_bands": active_floor_bands,
		"overview_nodes": projected_nodes,
		"overview_edges": projected_edges,
		"overview_floor_bands": floor_bands,
		"scroll_background": scroll_background,
		"overview_scroll_background": overview_scroll_background,
		"map_scroll_assets": base.get("map_scroll_assets", {}),
		"position_by_id": active_position_by_id,
		"overview_position_by_id": position_by_id,
		"node_by_id": projected_node_by_id,
		"node_hit_cell_size": node_hit_cell_size,
		"node_hit_ids_by_cell": node_hit_ids_by_cell,
		"art_size": art_size,
		"map_seed": int(base.get("map_seed", 0)),
		"phase": base.get("phase", {}),
		"realm_kind": str(base.get("realm_kind", "human_realm")),
		"locked_phase_hints": base.get("locked_phase_hints", []),
		"full_tower_overview": bool(base.get("full_tower_overview", false)),
	}


func _build_fullscreen_transition_marker(
	flow: Object,
	base: Dictionary,
	world_rect: Rect2,
	position_by_id: Dictionary,
	edges_value: Variant
) -> Dictionary:
	if str(flow.get_phase_name()) != "MAP_TRANSITION":
		return {}
	var source_id := str(flow.get_route_source_node_id())
	var target_id := str(base.get("selected_target_id", ""))
	var target_position: Vector2 = position_by_id.get(
		target_id,
		world_rect.position + Vector2(world_rect.size.x * 0.5, world_rect.size.y * 0.12)
	)
	var visual_model: Dictionary = (
		flow.get_map_transition_visual_model()
		if flow.has_method("get_map_transition_visual_model")
		else {"travel_progress": flow.get_map_transition_progress(), "marker_scale": 1.0, "marker_alpha": 1.0}
	)
	var route_edge: Dictionary = {}
	var edges: Array = edges_value if edges_value is Array else []
	for edge_variant in edges:
		if not (edge_variant is Dictionary):
			continue
		var edge := edge_variant as Dictionary
		if str(edge.get("from", "")) == source_id and str(edge.get("to", "")) == target_id:
			route_edge = edge
			break
	var travel_progress := float(visual_model.get("travel_progress", 0.0))
	var from_position: Vector2 = position_by_id.get(
		source_id,
		Vector2(world_rect.get_center().x, world_rect.end.y)
	)
	var world_position := (
		TowerAscentMapPathGeometry.sample_travel_position(route_edge, travel_progress)
		if not route_edge.is_empty()
		else from_position.lerp(target_position, travel_progress)
	)
	var facing_probe := (
		TowerAscentMapPathGeometry.sample_travel_position(
			route_edge,
			minf(1.0, travel_progress + 0.015)
		)
		if not route_edge.is_empty()
		else target_position
	)
	return {
		"from_position": from_position,
		"to_position": target_position,
		"world_position": world_position,
		"facing_right": facing_probe.x >= world_position.x,
		"progress": travel_progress,
		"scale": float(visual_model.get("marker_scale", 1.0)),
		"alpha": float(visual_model.get("marker_alpha", 1.0)),
		"camera_zoom_multiplier": float(
			visual_model.get("camera_zoom_multiplier", 1.0)
		),
		"camera_zoom_progress": float(
			visual_model.get("camera_zoom_progress", 0.0)
		),
		"segment": str(visual_model.get("segment", "")),
		"phase_entry": bool(flow.is_phase_entry_transition()),
	}


func get_last_fullscreen_camera_offset() -> Vector2:
	if _last_fullscreen_model.is_empty():
		return Vector2.ZERO
	var camera: Dictionary = _last_fullscreen_model.get("camera", {})
	return camera.get("offset", Vector2.ZERO)


func get_last_fullscreen_camera_model() -> Dictionary:
	if _last_fullscreen_model.is_empty():
		return {}
	var camera_value: Variant = _last_fullscreen_model.get("camera", {})
	return (camera_value as Dictionary).duplicate(true) if camera_value is Dictionary else {}


func resolve_fullscreen_node_id_at_screen_position(
	screen_position: Vector2
) -> String:
	if _last_fullscreen_model.is_empty():
		return ""
	var view_rect: Rect2 = _last_fullscreen_model.get("camera_view_rect", Rect2())
	if not view_rect.has_point(screen_position):
		return ""
	var camera: Dictionary = _last_fullscreen_model.get("camera", {})
	var zoom := _camera_render_zoom(camera)
	var offset: Vector2 = camera.get("offset", Vector2.ZERO)
	var world_position := (screen_position - offset) / zoom
	var cell_size := float(_last_fullscreen_model.get("node_hit_cell_size", 0.0))
	if cell_size <= 0.0:
		return ""
	var cell := Vector2i(
		floori(world_position.x / cell_size),
		floori(world_position.y / cell_size)
	)
	var hit_index: Dictionary = _last_fullscreen_model.get(
		"node_hit_ids_by_cell",
		{}
	)
	if not hit_index.has(cell):
		return ""
	var node_by_id: Dictionary = _last_fullscreen_model.get("node_by_id", {})
	var nearest_node_id := ""
	var nearest_distance_squared := INF
	for node_id_value in hit_index[cell] as Array:
		var node_id := str(node_id_value)
		var node_value: Variant = node_by_id.get(node_id, null)
		if not (node_value is Dictionary):
			continue
		var world_art_rect: Rect2 = (node_value as Dictionary).get(
			"world_art_rect",
			Rect2()
		)
		if not world_art_rect.has_point(world_position):
			continue
		var distance_squared := world_art_rect.get_center().distance_squared_to(
			world_position
		)
		if distance_squared < nearest_distance_squared:
			nearest_distance_squared = distance_squared
			nearest_node_id = node_id
	return nearest_node_id


func build_render_model(flow: Object) -> Dictionary:
	if flow == null:
		return {}
	var revision := int(flow.get_map_render_revision()) if flow.has_method("get_map_render_revision") else 0
	var phase_index := int(flow.get_active_graph_phase_index()) if flow.has_method("get_active_graph_phase_index") else 0
	var graph_key := "%d:%d:%d" % [flow.get_instance_id(), phase_index, revision]
	if graph_key != _cached_graph_key:
		_map_iconography.invalidate_boss_node_cache()
		var nodes: Array = flow.get_graph_nodes() if flow.has_method("get_graph_nodes") else []
		if nodes.is_empty():
			return {}
		var phase: Dictionary = (
			flow.peek_active_graph_phase()
			if flow.has_method("peek_active_graph_phase")
			else flow.get_active_graph_phase()
			if flow.has_method("get_active_graph_phase")
			else {}
		)
		_cached_graph_key = graph_key
		_cached_render_model = {
			"floors": flow.get_graph_floors() if flow.has_method("get_graph_floors") else [],
			"nodes": nodes,
			"edges": flow.get_graph_edges() if flow.has_method("get_graph_edges") else [],
			"phase": phase,
			"realm_kind": str(phase.get("realm_kind", "human_realm")),
			"locked_phase_hints": phase.get("locked_phase_hints", []),
			"map_seed": flow.get_map_seed() if flow.has_method("get_map_seed") else 0,
			"map_scroll_assets": _collect_map_scroll_asset_resolutions(flow),
		}
		_cached_render_model["legacy_route_edges"] = _build_legacy_route_edges(
			_cached_render_model.get("edges", []),
			nodes
		)
		_cached_render_model["legacy_scroll_background"] = build_scroll_background_model(
			_build_legacy_floor_band_markers(
				_cached_render_model.get("floors", []),
				nodes
			),
			MAP_RECT,
			str(_cached_render_model.get("realm_kind", "human_realm")),
			_cached_render_model.get("map_scroll_assets", {})
		)
		if not _cached_fullscreen_model.is_empty():
			_previous_fullscreen_model = _cached_fullscreen_model
			_previous_fullscreen_signature = _fullscreen_display_signature(_cached_fullscreen_key)
		_cached_fullscreen_key = ""
		_cached_fullscreen_model = {}
		_graph_cache_build_count += 1
	var result := _cached_render_model.duplicate(false)
	result["active_candidate_ids"] = flow.get_route_target_ids() if flow.has_method("get_route_target_ids") else []
	result["current_node_id"] = str(flow.get_current_node_id()) if flow.has_method("get_current_node_id") else ""
	result["selected_target_id"] = str(flow.get_selected_target_id()) if flow.has_method("get_selected_target_id") else ""
	result["route_history"] = flow.get_route_history() if flow.has_method("get_route_history") else []
	return result


func build_scroll_background_model(
	floor_bands_value: Variant,
	world_rect: Rect2,
	realm_kind: String,
	resolution_by_key_value: Variant,
	tile_size: Vector2 = MAP_SCROLL_TILE_SIZE
) -> Dictionary:
	if world_rect.size.x <= 0.0 or world_rect.size.y <= 0.0:
		return {"ready": false, "reason": "invalid_world_rect", "tiles": []}
	var floor_bands: Array = floor_bands_value.duplicate(true) if floor_bands_value is Array else []
	if floor_bands.is_empty():
		return {"ready": false, "reason": "missing_floor_bands", "tiles": []}
	floor_bands.sort_custom(func(a: Variant, b: Variant) -> bool:
		return float((a as Dictionary).get("y", 0.0)) < float((b as Dictionary).get("y", 0.0))
	)
	var resolution_by_key: Dictionary = (
		resolution_by_key_value as Dictionary
		if resolution_by_key_value is Dictionary
		else {}
	)
	var paper_resolution: Dictionary = resolution_by_key.get(
		TowerMapScrollAssetCatalog.COMMON_HANJI_PAPER,
		{}
	)
	var paper_texture := paper_resolution.get("texture", null) as Texture2D
	if not bool(paper_resolution.get("ready", false)) or paper_texture == null:
		return {"ready": false, "reason": "paper_unavailable", "tiles": []}
	var tiles: Array[Dictionary] = []
	var draw_chunks: Array[Dictionary] = []
	var seam_overlap_world_px := (
		MAP_SCROLL_BAND_SEAM_OVERLAP_WORLD_PX
		* tile_size.y
		/ MAP_SCROLL_TILE_SIZE.y
	)
	var previous_asset_key := ""
	for index in range(floor_bands.size()):
		var band := floor_bands[index] as Dictionary
		var floor_number := int(band.get("segment_floor", band.get("floor", 0)))
		var band_realm_kind := str(band.get("realm_kind", realm_kind))
		var band_rect: Rect2 = band.get("segment_rect", band.get("rect", Rect2(
			Vector2(
				world_rect.position.x,
				float(band.get("y", world_rect.get_center().y)) - tile_size.y * 0.5
			),
			tile_size
		)))
		if not band_rect.has_area():
			continue
		# Variant ownership is per rendered floor, not per native-size draw
		# chunk. Expanded three-row floors need one full chunk plus a cropped
		# half chunk, but both chunks must repeat the floor's selected artwork;
		# otherwise the trailing chunk perturbs the next floor's selection.
		var asset_key := TowerMapScrollAssetCatalog.resolve_band_asset_key(
			band_realm_kind,
			floor_number,
			previous_asset_key
		)
		var resolution: Dictionary = resolution_by_key.get(asset_key, {})
		var texture := resolution.get("texture", null) as Texture2D
		if not bool(resolution.get("ready", false)) or texture == null:
			return {
				"ready": false,
				"reason": "band_unavailable",
				"missing_asset_key": asset_key,
				"tiles": [],
			}
		var repeat_texture := resolution.get("repeat_texture", null) as CanvasTexture
		if (
			repeat_texture == null
			or repeat_texture.diffuse_texture != texture
			or repeat_texture.texture_repeat != CanvasItem.TEXTURE_REPEAT_ENABLED
		):
			return {
				"ready": false,
				"reason": "band_repeat_texture_unavailable",
				"missing_asset_key": asset_key,
				"tiles": [],
			}
		var chunk_y := band_rect.position.y
		while chunk_y < band_rect.end.y - 0.001:
			var chunk_height := minf(tile_size.y, band_rect.end.y - chunk_y)
			var paper_rect := Rect2(
				Vector2(world_rect.position.x, chunk_y),
				Vector2(tile_size.x, chunk_height)
			)
			var seam_kind := "map_top"
			var alpha_ramp_world_px := 0.0
			var body_source_phase_world_px := 0.0
			if not draw_chunks.is_empty():
				var previous_chunk := draw_chunks[-1] as Dictionary
				var previous_chunk_key := str(previous_chunk.get("asset_key", ""))
				if previous_chunk_key == asset_key:
					seam_kind = "same_asset_butt"
					var previous_paper_rect: Rect2 = previous_chunk.get(
						"paper_rect",
						Rect2()
					)
					body_source_phase_world_px = fposmod(
						float(previous_chunk.get("body_source_phase_world_px", 0.0))
							+ previous_paper_rect.size.y,
						tile_size.y
					)
				else:
					seam_kind = "cross_asset_forward"
					alpha_ramp_world_px = minf(
						seam_overlap_world_px,
						chunk_height * 0.25
					)
					body_source_phase_world_px = alpha_ramp_world_px
			var paper_source_rect := Rect2(
				Vector2.ZERO,
				Vector2(1.0, chunk_height / tile_size.y)
			)
			# A different-art entry consumes [0, r]. The full native-scale body then
			# starts at r and wraps vertically, so it never rewinds or needs a tail.
			# Same-art chunks carry the preceding modulo phase and meet as a butt joint.
			var normalized_source_rect := Rect2(
				Vector2(0.0, body_source_phase_world_px / tile_size.y),
				paper_source_rect.size
			)
			var seam_entry_rect := Rect2()
			var seam_entry_source_rect := Rect2()
			if seam_kind == "cross_asset_forward":
				var normalized_ramp := alpha_ramp_world_px / tile_size.y
				seam_entry_rect = Rect2(
					Vector2(world_rect.position.x, paper_rect.position.y - alpha_ramp_world_px),
					Vector2(tile_size.x, alpha_ramp_world_px)
				)
				seam_entry_source_rect = Rect2(
					Vector2.ZERO,
					Vector2(1.0, normalized_ramp)
				)
			draw_chunks.append({
				"floor": floor_number,
				"realm_kind": band_realm_kind,
				"asset_key": asset_key,
				"paper_rect": paper_rect,
				"paper_source_rect": paper_source_rect,
				"rect": paper_rect,
				"seam_kind": seam_kind,
				"alpha_ramp_world_px": alpha_ramp_world_px,
				"forward_dissolve_world_px": alpha_ramp_world_px,
				"source_edge_guard_world_px": 0.0,
				"body_source_phase_world_px": body_source_phase_world_px,
				"normalized_source_rect": normalized_source_rect,
				"seam_entry_rect": seam_entry_rect,
				"seam_entry_source_rect": seam_entry_source_rect,
				"paper_texture": paper_texture,
				"source_texture": texture,
				"texture": repeat_texture,
			})
			chunk_y += chunk_height
		previous_asset_key = asset_key
		tiles.append({
			"floor": floor_number,
			"realm_kind": band_realm_kind,
			"asset_key": asset_key,
			# `tiles` remains the one-approved-art-per-floor contract used
			# by content-scale seals. Rendering consumes draw_chunks so an
			# expanded segment repeats/crops art instead of stretching it.
			"rect": Rect2(
				Vector2(
					world_rect.position.x,
					float(band.get("y", band_rect.get_center().y))
						- tile_size.y * 0.5
				),
				tile_size
			),
			"band_rect": band_rect,
			"paper_texture": paper_texture,
			"texture": texture,
		})
	if tiles.is_empty() or draw_chunks.is_empty():
		return {"ready": false, "reason": "missing_band_tiles", "tiles": []}
	var first_tile_rect: Rect2 = (draw_chunks[0] as Dictionary).get("paper_rect", Rect2())
	var last_tile_rect: Rect2 = (draw_chunks[-1] as Dictionary).get("paper_rect", Rect2())
	var tile_world_rect := Rect2(
		Vector2(world_rect.position.x, first_tile_rect.position.y),
		Vector2(tile_size.x, last_tile_rect.end.y - first_tile_rect.position.y)
	)
	return {
		"ready": true,
		"reason": "approved_tiles_ready",
		"world_rect": tile_world_rect,
		"realm_kind": realm_kind,
		"tiles": tiles,
		"draw_chunks": draw_chunks,
		# One native paper draw and one phase-mapped art draw per existing chunk.
		"draw_call_count": draw_chunks.size() * 2,
	}


func get_map_scroll_band_seam_overlap_world_px() -> float:
	return MAP_SCROLL_BAND_SEAM_OVERLAP_WORLD_PX


func get_map_scroll_band_source_edge_guard_world_px() -> float:
	return MAP_SCROLL_BAND_SOURCE_EDGE_GUARD_WORLD_PX


func resolve_segment_floor_for_world_y(
	floor_bands_value: Variant,
	world_y: float
) -> int:
	var floor_bands: Array = (
		floor_bands_value as Array
		if floor_bands_value is Array
		else []
	)
	var boundary_epsilon := 0.01
	var maximum_bottom := -INF
	for band_variant in floor_bands:
		if band_variant is Dictionary:
			var band_rect: Rect2 = (band_variant as Dictionary).get(
				"segment_rect",
				(band_variant as Dictionary).get("rect", Rect2())
			)
			maximum_bottom = maxf(maximum_bottom, band_rect.end.y)
	for band_variant in floor_bands:
		if not (band_variant is Dictionary):
			continue
		var band := band_variant as Dictionary
		var band_rect: Rect2 = band.get("segment_rect", band.get("rect", Rect2()))
		if not band_rect.has_area():
			continue
		var inside_half_open := (
			world_y >= band_rect.position.y - boundary_epsilon
			and world_y < band_rect.end.y - boundary_epsilon
		)
		var closes_outer_bottom := (
			is_equal_approx(band_rect.end.y, maximum_bottom)
			and is_equal_approx(world_y, band_rect.end.y)
		)
		if inside_half_open or closes_outer_bottom:
			return int(band.get("segment_floor", band.get("floor", 0)))
	return 0


func _collect_map_scroll_asset_resolutions(flow: Object) -> Dictionary:
	var result: Dictionary = {}
	if flow == null or not flow.has_method("get_map_scroll_asset_resolution"):
		return result
	for asset_key in TowerMapScrollAssetCatalog.ASSET_SPECS.keys():
		result[str(asset_key)] = flow.get_map_scroll_asset_resolution(str(asset_key))
	return result


func _build_legacy_floor_band_markers(floors_value: Variant, nodes: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var floors: Array = floors_value if floors_value is Array else []
	for floor_variant in floors:
		if not (floor_variant is Dictionary):
			continue
		var floor_data := floor_variant as Dictionary
		var rows: Array = floor_data.get("rows", [])
		if rows.is_empty() or not (rows[rows.size() - 1] is Dictionary):
			continue
		var gate_ids: Array = (rows[rows.size() - 1] as Dictionary).get("node_ids", [])
		if gate_ids.is_empty():
			continue
		result.append({
			"floor": int(floor_data.get("floor", 0)),
			"y": _find_node_position(nodes, str(gate_ids[0])).y,
		})
	return result


func _build_legacy_route_edges(edges_value: Variant, nodes: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var edges: Array = edges_value if edges_value is Array else []
	for edge_variant in edges:
		if not (edge_variant is Dictionary):
			continue
		var edge := (edge_variant as Dictionary).duplicate(true)
		var from_position := _find_node_position(nodes, str(edge.get("from", "")))
		var to_position := _find_node_position(nodes, str(edge.get("to", "")))
		edge["from_position"] = from_position
		edge["to_position"] = to_position
		var route_points := PackedVector2Array([from_position, to_position])
		edge["brush_quads"] = _routes.build_route_brush_strip(route_points)
		edge["completed_brush_quads"] = _routes.build_completed_route_brush_strip(
			route_points
		)
		result.append(edge)
	return result


func get_render_cache_debug_state() -> Dictionary:
	var cloud_model: Dictionary = _cached_fullscreen_model.get("cloud_layer", {})
	var cloud_draw_calls := int(cloud_model.get("draw_call_count", 0))
	return {
		"graph_key": _cached_graph_key,
		"route_geometry_build_count": _route_geometry_build_count,
		"route_geometry_hit_count": _route_geometry_hit_count,
		"route_geometry_entries": _route_geometry_cache.size(),
		"alternate_geometry_build_count": _alternate_geometry_build_count,
		"graph_build_count": _graph_cache_build_count,
		"fullscreen_key": _cached_fullscreen_key,
		"fullscreen_build_count": _fullscreen_cache_build_count,
		"fullscreen_stale_frame_count": _fullscreen_stale_frame_count,
		"path_build_count": _path_cache_build_count,
		"path_dot_count": _path_cached_dot_count,
		"path_dot_gap": _path_cached_dot_gap,
		"path_draw_call_budget": _path_cached_dot_count * 2,
		"cloud_draw_call_budget": cloud_draw_calls,
		"floor_title_bitmap_draw_call_budget": FloorTitleChrome.BITMAP_DRAW_BUDGET,
		"total_map_draw_call_budget": _path_cached_dot_count * 2 + cloud_draw_calls + FloorTitleChrome.BITMAP_DRAW_BUDGET,
		"path_brush_segment_count": _path_cached_brush_segment_count,
		"path_brush_draw_call_budget": _path_cached_brush_segment_count,
	}


func _find_node_position(nodes: Array, node_id: String) -> Vector2:
	for node_variant in nodes:
		var node: Dictionary = node_variant
		if str(node.get("id", "")) == node_id:
			return _vector2(node.get("position", Vector2.ZERO))
	return Vector2.ZERO


func _camera_world_to_screen(camera_model: Dictionary, point: Vector2) -> Vector2:
	return _screen_point(
		point,
		_camera_render_zoom(camera_model),
		_vector2(camera_model.get("offset", Vector2.ZERO))
	)


func _camera_world_rect_to_screen(camera_model: Dictionary, rect: Rect2) -> Rect2:
	return _screen_rect(
		rect,
		_camera_render_zoom(camera_model),
		_vector2(camera_model.get("offset", Vector2.ZERO))
	)


func _camera_render_zoom(camera_model: Dictionary) -> float:
	return maxf(
		0.001,
		float(camera_model.get(
			"render_zoom_multiplier",
			camera_model.get("zoom_multiplier", 1.0)
		))
	)


func _screen_point(point: Vector2, scale_value: float, offset: Vector2) -> Vector2:
	return offset + point * scale_value


func _screen_rect(rect: Rect2, scale_value: float, offset: Vector2) -> Rect2:
	return Rect2(_screen_point(rect.position, scale_value, offset), rect.size * scale_value)


func _vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value as Vector2
	if value is Vector2i:
		return Vector2(value as Vector2i)
	if value is Array and (value as Array).size() >= 2:
		return Vector2(float((value as Array)[0]), float((value as Array)[1]))
	return Vector2.ZERO

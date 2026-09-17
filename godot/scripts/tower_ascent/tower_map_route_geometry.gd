extends RefCounted

# Pure prepared map-route brush strips, path sampling and viewport culling. No gameplay state or renderer cache.

const TowerMapScrollAssetCatalog := preload(
	"res://scripts/tower_ascent/tower_map_scroll_asset_catalog.gd"
)

const MAP_SCROLL_ROUTE_BRUSH_WIDTH := 18.0

const MAP_SCROLL_ROUTE_BRUSH_TILE_LENGTH := (
	MAP_SCROLL_ROUTE_BRUSH_WIDTH * 320.0 / 72.0
)

const MAP_SCROLL_ROUTE_BRUSH_TILE_STRIDE := 28.0


func resolve_route_brush_asset_key(
	edge: Dictionary,
	route_history_value: Variant,
	active_candidate_ids_value: Variant,
	current_node_id: String
) -> String:
	var from_id := str(edge.get("from", ""))
	var to_id := str(edge.get("to", ""))
	var route_history: Array = route_history_value if route_history_value is Array else []
	for route_variant in route_history:
		if not (route_variant is Dictionary):
			continue
		var route := route_variant as Dictionary
		if str(route.get("from", "")) == from_id and str(route.get("to", "")) == to_id:
			return TowerMapScrollAssetCatalog.ROUTE_BRUSH_COMPLETED_GOLD
	var active_candidate_ids: Array = (
		active_candidate_ids_value
		if active_candidate_ids_value is Array
		else []
	)
	if from_id == current_node_id and active_candidate_ids.has(to_id):
		return TowerMapScrollAssetCatalog.ROUTE_BRUSH_AVAILABLE
	return TowerMapScrollAssetCatalog.ROUTE_BRUSH_UNSELECTED


func should_draw_route_edge_in_view(
	edge: Dictionary,
	asset_key: String,
	clip_rect: Rect2,
	camera_model: Dictionary = {}
) -> bool:
	if asset_key == TowerMapScrollAssetCatalog.ROUTE_BRUSH_COMPLETED_GOLD:
		return true
	var from_screen := _camera_world_to_screen(
		camera_model,
		edge.get("from_position", Vector2.ZERO) as Vector2
	)
	var to_screen := _camera_world_to_screen(
		camera_model,
		edge.get("to_position", Vector2.ZERO) as Vector2
	)
	return _segment_intersects_rect(from_screen, to_screen, clip_rect)


func _segment_intersects_rect(from_pos: Vector2, to_pos: Vector2, rect: Rect2) -> bool:
	if rect.has_point(from_pos) or rect.has_point(to_pos):
		return true
	var top_left: Vector2 = rect.position
	var top_right := Vector2(rect.end.x, rect.position.y)
	var bottom_right: Vector2 = rect.end
	var bottom_left := Vector2(rect.position.x, rect.end.y)
	return (
		Geometry2D.segment_intersects_segment(from_pos, to_pos, top_left, top_right) != null
		or Geometry2D.segment_intersects_segment(from_pos, to_pos, top_right, bottom_right) != null
		or Geometry2D.segment_intersects_segment(from_pos, to_pos, bottom_right, bottom_left) != null
		or Geometry2D.segment_intersects_segment(from_pos, to_pos, bottom_left, top_left) != null
	)


func build_route_brush_strip(
	points: PackedVector2Array,
	map_scale: float = 1.0
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if points.size() < 2:
		return result
	var cumulative_distances := PackedFloat32Array([0.0])
	var total_distance := 0.0
	for index in range(1, points.size()):
		total_distance += points[index - 1].distance_to(points[index])
		cumulative_distances.append(total_distance)
	if total_distance <= 0.001:
		return result
	var safe_scale := maxf(0.001, map_scale)
	var target_width := MAP_SCROLL_ROUTE_BRUSH_WIDTH * safe_scale
	var tile_length := MAP_SCROLL_ROUTE_BRUSH_TILE_LENGTH * safe_scale
	var tile_stride := MAP_SCROLL_ROUTE_BRUSH_TILE_STRIDE * safe_scale
	var half_width := target_width * 0.5
	var tile_start_distance := 0.0
	var tile_index := 0
	while tile_start_distance < total_distance - 0.001:
		var tile_end_distance := minf(
			tile_start_distance + tile_length,
			total_distance
		)
		var start_point := _sample_polyline_at_distance(
			points,
			cumulative_distances,
			tile_start_distance
		)
		var end_point := _sample_polyline_at_distance(
			points,
			cumulative_distances,
			tile_end_distance
		)
		var path_direction := (end_point - start_point).normalized()
		if not path_direction.is_zero_approx():
			var path_normal := Vector2(-path_direction.y, path_direction.x)
			var quad := PackedVector2Array([
				start_point - path_normal * half_width,
				start_point + path_normal * half_width,
				end_point + path_normal * half_width,
				end_point - path_normal * half_width,
			])
			var end_v := clampf(
				(tile_end_distance - tile_start_distance)
					/ tile_length,
				0.0,
				1.0
			)
			result.append({
				"points": quad,
				"uvs": PackedVector2Array([
					Vector2(0.0, 0.0),
					Vector2(1.0, 0.0),
					Vector2(1.0, end_v),
					Vector2(0.0, end_v),
				]),
				"bounds": _packed_points_bounds(quad),
				"world_length": tile_end_distance - tile_start_distance,
				"target_width": target_width,
				"tile_index": tile_index,
				"tile_start_distance": tile_start_distance,
				"tile_stride": tile_stride,
				"path_direction": path_direction,
			})
		tile_start_distance += tile_stride
		tile_index += 1
	return result


func build_completed_route_brush_strip(
	points: PackedVector2Array,
	map_scale: float = 1.0
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if points.size() < 2:
		return result
	var cumulative_distances := PackedFloat32Array([0.0])
	var total_distance := 0.0
	for index in range(1, points.size()):
		total_distance += points[index - 1].distance_to(points[index])
		cumulative_distances.append(total_distance)
	if total_distance <= 0.001:
		return result
	var break_distances := PackedFloat32Array([0.0])
	for index in range(1, cumulative_distances.size() - 1):
		break_distances.append(cumulative_distances[index])
	var safe_scale := maxf(0.001, map_scale)
	var target_width := MAP_SCROLL_ROUTE_BRUSH_WIDTH * safe_scale
	var tile_length := MAP_SCROLL_ROUTE_BRUSH_TILE_LENGTH * safe_scale
	var tile_boundary := tile_length
	while tile_boundary < total_distance - 0.001:
		break_distances.append(tile_boundary)
		tile_boundary += tile_length
	break_distances.append(total_distance)
	break_distances.sort()
	var half_width := target_width * 0.5
	for index in range(1, break_distances.size()):
		var start_distance := float(break_distances[index - 1])
		var end_distance := float(break_distances[index])
		if end_distance - start_distance <= 0.001:
			continue
		var start_point := _sample_polyline_at_distance(
			points,
			cumulative_distances,
			start_distance
		)
		var end_point := _sample_polyline_at_distance(
			points,
			cumulative_distances,
			end_distance
		)
		var start_normal := _polyline_normal_at_distance(
			points,
			cumulative_distances,
			start_distance
		)
		var end_normal := _polyline_normal_at_distance(
			points,
			cumulative_distances,
			end_distance
		)
		var tile_start_distance := floorf(
			(start_distance + 0.001) / tile_length
		) * tile_length
		var start_v := clampf(
			(start_distance - tile_start_distance) / tile_length,
			0.0,
			1.0
		)
		var end_v := clampf(
			(end_distance - tile_start_distance) / tile_length,
			0.0,
			1.0
		)
		if is_zero_approx(end_v) or end_distance >= tile_start_distance + tile_length - 0.001:
			end_v = 1.0
		var quad := PackedVector2Array([
			start_point - start_normal * half_width,
			start_point + start_normal * half_width,
			end_point + end_normal * half_width,
			end_point - end_normal * half_width,
		])
		result.append({
			"points": quad,
			"uvs": PackedVector2Array([
				Vector2(0.0, start_v),
				Vector2(1.0, start_v),
				Vector2(1.0, end_v),
				Vector2(0.0, end_v),
			]),
			"bounds": _packed_points_bounds(quad),
			"world_length": end_distance - start_distance,
			"target_width": target_width,
		})
	return result


func _sample_polyline_at_distance(
	points: PackedVector2Array,
	cumulative_distances: PackedFloat32Array,
	distance: float
) -> Vector2:
	var safe_distance := clampf(distance, 0.0, float(cumulative_distances[-1]))
	for index in range(1, cumulative_distances.size()):
		var segment_end := float(cumulative_distances[index])
		if safe_distance > segment_end and index < cumulative_distances.size() - 1:
			continue
		var segment_start := float(cumulative_distances[index - 1])
		var segment_length := maxf(0.001, segment_end - segment_start)
		return points[index - 1].lerp(
			points[index],
			clampf((safe_distance - segment_start) / segment_length, 0.0, 1.0)
		)
	return points[-1]


func _polyline_normal_at_distance(
	points: PackedVector2Array,
	cumulative_distances: PackedFloat32Array,
	distance: float
) -> Vector2:
	var total_distance := float(cumulative_distances[-1])
	var sample_radius := minf(1.0, total_distance * 0.01)
	var before := _sample_polyline_at_distance(
		points,
		cumulative_distances,
		maxf(0.0, distance - sample_radius)
	)
	var after := _sample_polyline_at_distance(
		points,
		cumulative_distances,
		minf(total_distance, distance + sample_radius)
	)
	var tangent := (after - before).normalized()
	if tangent.is_zero_approx():
		tangent = Vector2.UP
	return Vector2(-tangent.y, tangent.x)


func _attach_route_brush_strips(
	edges_value: Variant,
	map_scale: float = 1.0
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var edges: Array = edges_value if edges_value is Array else []
	for edge_variant in edges:
		if not (edge_variant is Dictionary):
			continue
		var edge := (edge_variant as Dictionary).duplicate(true)
		var points: PackedVector2Array = edge.get("path_points", PackedVector2Array())
		edge["brush_quads"] = build_route_brush_strip(points, map_scale)
		edge["completed_brush_quads"] = build_completed_route_brush_strip(
			points,
			map_scale
		)
		result.append(edge)
	return result


func _route_brush_quads_for_asset(edge: Dictionary, asset_key: String) -> Array:
	if asset_key == TowerMapScrollAssetCatalog.ROUTE_BRUSH_COMPLETED_GOLD:
		var completed_value: Variant = edge.get("completed_brush_quads", [])
		return completed_value if completed_value is Array else []
	var dense_value: Variant = edge.get("brush_quads", [])
	return dense_value if dense_value is Array else []


func _route_brush_segment_count(edges_value: Variant) -> int:
	var count := 0
	var edges: Array = edges_value if edges_value is Array else []
	for edge_variant in edges:
		if edge_variant is Dictionary:
			count += ((edge_variant as Dictionary).get("brush_quads", []) as Array).size()
	return count


func _packed_points_bounds(points: PackedVector2Array) -> Rect2:
	if points.is_empty():
		return Rect2()
	var minimum := points[0]
	var maximum := points[0]
	for point in points:
		minimum.x = minf(minimum.x, point.x)
		minimum.y = minf(minimum.y, point.y)
		maximum.x = maxf(maximum.x, point.x)
		maximum.y = maxf(maximum.y, point.y)
	return Rect2(minimum, maximum - minimum)


func _camera_world_to_screen(camera_model: Dictionary, point: Vector2) -> Vector2:
	return _screen_point(
		point,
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


func _vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value as Vector2
	if value is Vector2i:
		return Vector2(value as Vector2i)
	if value is Array and (value as Array).size() >= 2:
		return Vector2(float((value as Array)[0]), float((value as Array)[1]))
	return Vector2.ZERO


func _clip_line_to_rect(
	start: Vector2,
	finish: Vector2,
	rect: Rect2
) -> PackedVector2Array:
	var delta := finish - start
	var minimum_t := 0.0
	var maximum_t := 1.0
	var checks := [
		Vector2(-delta.x, start.x - rect.position.x),
		Vector2(delta.x, rect.end.x - start.x),
		Vector2(-delta.y, start.y - rect.position.y),
		Vector2(delta.y, rect.end.y - start.y),
	]
	for check_variant in checks:
		var check: Vector2 = check_variant
		var denominator: float = check.x
		var numerator: float = check.y
		if is_zero_approx(denominator):
			if numerator < 0.0:
				return PackedVector2Array()
			continue
		var ratio: float = numerator / denominator
		if denominator < 0.0:
			minimum_t = maxf(minimum_t, ratio)
		else:
			maximum_t = minf(maximum_t, ratio)
		if minimum_t > maximum_t:
			return PackedVector2Array()
	return PackedVector2Array([
		start + delta * minimum_t,
		start + delta * maximum_t,
	])

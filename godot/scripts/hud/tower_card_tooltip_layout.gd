extends RefCounted

# Shared S5 placement math. Both Chosik and Mugong card tooltips use this owner.
static func resolve_view_size(canvas: CanvasItem, fallback_view_size: Vector2) -> Vector2:
	if canvas != null and canvas.is_inside_tree():
		var actual := canvas.get_viewport_rect().size
		if actual.x > 0.0 and actual.y > 0.0:
			return actual
	return fallback_view_size


static func resolve_position(
	hover_context: Dictionary,
	view_size: Vector2,
	tooltip_width: float,
	tooltip_height: float,
	scale_factor: float
) -> Vector2:
	var margin := 10.0
	var gap := 14.0 * maxf(0.5, scale_factor)
	var safe_rect := Rect2(
		Vector2(margin, margin),
		Vector2(
			maxf(0.0, view_size.x - margin * 2.0),
			maxf(0.0, view_size.y - margin * 2.0)
		)
	)
	var anchor: Rect2 = hover_context.get("card_tooltip_anchor_rect", Rect2())
	var avoid_rects: Array[Rect2] = []
	for value in hover_context.get("card_tooltip_avoid_rects", []) as Array:
		if value is Rect2 and (value as Rect2).size.x > 0.0 and (value as Rect2).size.y > 0.0:
			avoid_rects.append(value as Rect2)
	if avoid_rects.is_empty() and anchor.size.x > 0.0 and anchor.size.y > 0.0:
		avoid_rects.append(anchor)
	var avoid_bounds := anchor
	for rect in avoid_rects:
		avoid_bounds = rect if avoid_bounds.size == Vector2.ZERO else avoid_bounds.merge(rect)
	var tooltip_size := Vector2(tooltip_width, tooltip_height)
	var candidates: Array[Vector2] = [
		Vector2(
			avoid_bounds.position.x - tooltip_width - gap,
			anchor.get_center().y - tooltip_height * 0.5
		),
		Vector2(
			avoid_bounds.end.x + gap,
			anchor.get_center().y - tooltip_height * 0.5
		),
		Vector2(
			anchor.get_center().x - tooltip_width * 0.5,
			avoid_bounds.position.y - tooltip_height - gap
		),
		Vector2(
			anchor.get_center().x - tooltip_width * 0.5,
			avoid_bounds.end.y + gap
		),
	]
	for candidate in candidates:
		var candidate_rect := Rect2(candidate, tooltip_size)
		if _rect_is_inside(candidate_rect, safe_rect) and not _rect_overlaps_any(candidate_rect, avoid_rects):
			return candidate
	for candidate in candidates:
		var clamped := Vector2(
			clampf(candidate.x, safe_rect.position.x, maxf(safe_rect.position.x, safe_rect.end.x - tooltip_width)),
			clampf(candidate.y, safe_rect.position.y, maxf(safe_rect.position.y, safe_rect.end.y - tooltip_height))
		)
		if not _rect_overlaps_any(Rect2(clamped, tooltip_size), avoid_rects):
			return clamped
	# Extremely small windows may have no non-overlapping solution. Keep the
	# panel fully clipped to the viewport and choose the least-overlapping
	# candidate rather than hiding the canonical tooltip.
	var best_position := safe_rect.position
	var best_overlap := INF
	for candidate in candidates:
		var clamped := Vector2(
			clampf(candidate.x, safe_rect.position.x, maxf(safe_rect.position.x, safe_rect.end.x - tooltip_width)),
			clampf(candidate.y, safe_rect.position.y, maxf(safe_rect.position.y, safe_rect.end.y - tooltip_height))
		)
		var overlap := _rect_overlap_area(Rect2(clamped, tooltip_size), avoid_rects)
		if overlap < best_overlap:
			best_overlap = overlap
			best_position = clamped
	return best_position


static func _rect_is_inside(inner: Rect2, outer: Rect2) -> bool:
	return (
		inner.position.x >= outer.position.x
		and inner.position.y >= outer.position.y
		and inner.end.x <= outer.end.x
		and inner.end.y <= outer.end.y
	)


static func _rect_overlaps_any(rect: Rect2, avoid_rects: Array[Rect2]) -> bool:
	for avoid_rect in avoid_rects:
		if rect.intersects(avoid_rect):
			return true
	return false


static func _rect_overlap_area(rect: Rect2, avoid_rects: Array[Rect2]) -> float:
	var total := 0.0
	for avoid_rect in avoid_rects:
		var overlap := rect.intersection(avoid_rect)
		total += maxf(0.0, overlap.size.x) * maxf(0.0, overlap.size.y)
	return total

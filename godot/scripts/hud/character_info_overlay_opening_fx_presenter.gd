extends RefCounted

# Stateless, controller-clocked opening projection for the TAB character ledger.
# The authored cloud PNG carries the readable silhouette; deterministic geometry
# supplies only the halo and small motes so the draw path never allocates RNG state.

const BACK_CLOUD_COUNT := 8
const FRONT_CLOUD_COUNT := 6
const MOTE_COUNT := 18


static func normalized_progress(animation_time: float, duration: float) -> float:
	if duration <= 0.0:
		return 1.0
	return clampf(animation_time / duration, 0.0, 1.0)


static func presentation_progress(animation_time: float, duration: float, closing: bool, closing_start_animation_time: float) -> float:
	var raw_progress := normalized_progress(animation_time, duration)
	if not closing:
		return raw_progress
	var start_progress := normalized_progress(closing_start_animation_time, duration)
	if start_progress <= 0.0:
		return 0.0
	var remaining_ratio := clampf(raw_progress / start_progress, 0.0, 1.0)
	# Closing needs a quicker visual commitment than a literal reversal of the
	# opening back-out curve; squaring the remaining phase exposes the fold by
	# its midpoint while preserving continuity for an interrupted opening.
	return start_progress * remaining_ratio * remaining_ratio


static func panel_scale(progress: float) -> Vector2:
	var p := clampf(progress, 0.0, 1.0)
	var x_unfurl := _back_out(_smooth_range(p, 0.03, 0.58))
	var y_unfurl := _back_out(_smooth_range(p, 0.12, 0.76))
	var scale := Vector2(
		lerpf(0.10, 1.0, x_unfurl),
		lerpf(0.035, 1.0, y_unfurl)
	)
	var settle := _smooth_range(p, 0.78, 1.0)
	return scale.lerp(Vector2.ONE, settle)


static func panel_transform_origin(panel_rect: Rect2, scale: Vector2) -> Vector2:
	var center := panel_rect.get_center()
	return center - center * scale


static func projected_panel_rect(panel_rect: Rect2, scale: Vector2) -> Rect2:
	var projected_size := panel_rect.size * scale
	return Rect2(panel_rect.get_center() - projected_size * 0.5, projected_size)


static func cloud_envelope(progress: float) -> float:
	var p := clampf(progress, 0.0, 1.0)
	return _smooth_range(p, 0.02, 0.18) * (1.0 - _smooth_range(p, 0.66, 1.0))


static func draw_backdrop(canvas: CanvasItem, view_size: Vector2, panel_rect: Rect2, progress: float) -> void:
	if canvas == null:
		return
	var dim_alpha := 0.72 * _smooth_range(progress, 0.0, 0.28)
	canvas.draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.0, 0.0, 0.0, dim_alpha))
	var pulse := sin(clampf(progress / 0.58, 0.0, 1.0) * PI)
	if pulse <= 0.001:
		return
	var center := panel_rect.get_center()
	var radius := lerpf(22.0, minf(panel_rect.size.x, panel_rect.size.y) * 0.34, _smooth_range(progress, 0.0, 0.58))
	canvas.draw_circle(center, radius, Color(0.32, 0.58, 0.64, 0.055 * pulse))
	canvas.draw_arc(center, radius * 0.72, 0.0, TAU, 64, Color(0.73, 0.92, 0.94, 0.22 * pulse), 2.0, true)
	canvas.draw_arc(center, radius, 0.0, TAU, 72, Color(0.72, 0.52, 0.22, 0.16 * pulse), 1.4, true)


static func draw_cloud_layer(canvas: CanvasItem, cloud_texture: Texture2D, panel_rect: Rect2, projected_rect: Rect2, progress: float, foreground: bool) -> void:
	if canvas == null or cloud_texture == null:
		return
	var envelope := cloud_envelope(progress)
	if envelope <= 0.001:
		return
	# Clouds belong to the moving top/bottom reveal edges. As the ledger grows,
	# those anchors peel apart with it instead of floating through the final UI.
	var release := _smooth_range(progress, 0.08, 0.90)
	var count := FRONT_CLOUD_COUNT if foreground else BACK_CLOUD_COUNT
	var lane_count := maxi(1, int(ceil(float(count) * 0.5)))
	var base_size := clampf(panel_rect.size.x * (0.16 if foreground else 0.18), 148.0, 270.0)
	for index in range(count):
		var edge_side := -1.0 if index % 2 == 0 else 1.0
		var lane := float(index >> 1)
		var lane_t := lane / float(maxi(1, lane_count - 1))
		var wave := sin(float(index) * 1.71 + progress * PI * 3.0)
		var edge_x := lerpf(projected_rect.position.x, projected_rect.end.x, lane_t)
		var edge_y := projected_rect.position.y if edge_side < 0.0 else projected_rect.end.y
		# The expanding panel edges already provide most of the travel. Keep the
		# cloud cores straddling those edges so the mid-beat does not push them
		# entirely beyond a near-fullscreen ledger before their fade completes.
		var outward := lerpf(-base_size * 0.16, base_size * (0.12 if foreground else 0.06), release)
		var pos := Vector2(
			edge_x + wave * projected_rect.size.x * 0.018,
			edge_y + edge_side * outward
		)
		var piece_scale := lerpf(0.58, 1.0 + absf(lane_t - 0.5) * 0.20, release)
		var size := base_size * (0.78 + float(index % 3) * 0.12)
		var alpha := envelope * (0.48 if foreground else 0.34) * (0.86 + 0.14 * wave)
		var tint := Color(0.78, 0.88, 0.86, alpha) if foreground else Color(0.52, 0.66, 0.65, alpha)
		var flip_x := -1.0 if lane_t < 0.5 else 1.0
		var rotation := edge_side * (0.04 + absf(lane_t - 0.5) * 0.10) * (1.0 - release)
		canvas.draw_set_transform(pos, rotation, Vector2(flip_x * piece_scale, edge_side * piece_scale))
		canvas.draw_texture_rect(cloud_texture, Rect2(Vector2(-size, -size) * 0.5, Vector2(size, size)), false, tint)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func draw_reveal_edge_glow(canvas: CanvasItem, projected_rect: Rect2, progress: float) -> void:
	if canvas == null:
		return
	var envelope := cloud_envelope(progress)
	if envelope <= 0.001:
		return
	canvas.draw_rect(projected_rect.grow(3.0), Color(0.64, 0.84, 0.86, envelope * 0.20), false, 3.0, true)
	canvas.draw_rect(projected_rect.grow(1.0), Color(0.91, 0.69, 0.31, envelope * 0.30), false, 1.5, true)


static func draw_foreground_accents(canvas: CanvasItem, projected_rect: Rect2, progress: float) -> void:
	if canvas == null:
		return
	var envelope := cloud_envelope(progress)
	if envelope <= 0.001:
		return
	var release := _smooth_range(progress, 0.10, 0.92)
	var lane_count := maxi(1, int(ceil(float(MOTE_COUNT) * 0.5)))
	for index in range(MOTE_COUNT):
		var edge_side := -1.0 if index % 2 == 0 else 1.0
		var lane_t := float(index >> 1) / float(maxi(1, lane_count - 1))
		var edge_y := projected_rect.position.y if edge_side < 0.0 else projected_rect.end.y
		var pos := Vector2(
			lerpf(projected_rect.position.x, projected_rect.end.x, lane_t),
			edge_y + edge_side * lerpf(4.0, 28.0 + float(index % 4) * 5.0, release)
		)
		var twinkle := 0.55 + 0.45 * sin(progress * PI * 7.0 + float(index) * 2.13)
		var mote_radius := 1.2 + float(index % 3) * 0.65
		canvas.draw_circle(pos, mote_radius, Color(0.93, 0.77, 0.39, envelope * twinkle * 0.62))


static func _smooth_range(value: float, start: float, end: float) -> float:
	if end <= start:
		return 1.0 if value >= end else 0.0
	var t := clampf((value - start) / (end - start), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _back_out(value: float) -> float:
	var t := clampf(value, 0.0, 1.0) - 1.0
	const OVERSHOOT := 1.32
	return 1.0 + (OVERSHOOT + 1.0) * t * t * t + OVERSHOOT * t * t

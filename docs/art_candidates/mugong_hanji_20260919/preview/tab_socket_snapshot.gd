extends RefCounted

# Verbatim source-function snapshot for isolated TAB socket composites.
# Source: godot/scripts/hud/character_info_overlay_texture_drawer.gd
static var _mugong_seal_rim_trace_enabled_for_tests := false
static var _mugong_seal_rim_draw_count_for_tests := 0

static func draw_empty_state_diamond(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	canvas.draw_colored_polygon(
		PackedVector2Array([
			center + Vector2(0.0, -radius),
			center + Vector2(radius * 0.56, 0.0),
			center + Vector2(0.0, radius),
			center + Vector2(-radius * 0.56, 0.0),
		]),
		color
	)



static func _draw_cardinal_knots(canvas: CanvasItem, center: Vector2, radius: float, color: Color, size: float) -> void:
	for direction in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		draw_empty_state_diamond(canvas, center + direction * radius, size, color)


# Round hanji-seal socket for the Mugong grid. The accepted Mugong art is an
# irregular circular takbon plate, so the frame follows that silhouette instead
# of clipping or visually boxing it inside the retired sci-fi hexagon.

static func draw_mugong_seal_cell(canvas: CanvasItem, rect: Rect2, fill: Color, border: Color, border_width: float) -> void:
	var center := rect.get_center()
	var radius: float = maxf(1.0, minf(rect.size.x, rect.size.y) * 0.5 - 1.0)
	canvas.draw_circle(center, radius + 2.5, Color(0.10, 0.070, 0.035, 0.76))
	canvas.draw_circle(center, radius, Color(0.49, 0.39, 0.22, 0.94) if fill.a > 0.0 else fill)
	canvas.draw_circle(center, radius - 4.0, Color(0.76, 0.70, 0.56, 0.94))
	canvas.draw_circle(center + Vector2(-radius * 0.10, -radius * 0.12), radius * 0.74, Color(0.56, 0.47, 0.31, 0.075))
	# Fixed, non-random patina marks make the round socket read as an old bronze
	# mirror even when an icon covers most of its central paper face.
	for patina_index in range(7):
		var patina_angle := float(patina_index) * 2.17 + 0.42
		var patina_radius := radius * (0.35 + 0.075 * float(patina_index % 4))
		var patina_center := center + Vector2(cos(patina_angle), sin(patina_angle)) * patina_radius
		canvas.draw_circle(patina_center, maxf(1.0, radius * (0.018 + 0.006 * float(patina_index % 3))), Color(0.16, 0.34, 0.29, 0.16))
	# A quiet talisman slip beneath the icon gives empty and padded Mugong art a
	# shared paper/ink material without boxing the circular silhouette.
	var talisman_half_w := radius * 0.18
	var talisman_top := center.y - radius * 0.58
	var talisman_bottom := center.y + radius * 0.58
	canvas.draw_rect(Rect2(Vector2(center.x - talisman_half_w, talisman_top), Vector2(talisman_half_w * 2.0, talisman_bottom - talisman_top)), Color(0.88, 0.78, 0.56, 0.13))
	canvas.draw_line(Vector2(center.x, talisman_top + radius * 0.14), Vector2(center.x, talisman_bottom - radius * 0.14), Color(0.32, 0.12, 0.075, 0.18), 1.0, true)
	for seal_bar_index in range(3):
		var bar_y := center.y + (float(seal_bar_index) - 1.0) * radius * 0.22
		canvas.draw_line(Vector2(center.x - talisman_half_w * 0.62, bar_y), Vector2(center.x + talisman_half_w * 0.62, bar_y), Color(0.32, 0.12, 0.075, 0.16), 1.0, true)
	draw_mugong_seal_rim(canvas, rect, border, border_width)
	_draw_cardinal_knots(canvas, center, radius + 1.0, Color(0.49, 0.32, 0.12, 0.74), 3.0)



static func draw_mugong_seal_rim(canvas: CanvasItem, rect: Rect2, border: Color, border_width: float) -> void:
	if _mugong_seal_rim_trace_enabled_for_tests:
		_mugong_seal_rim_draw_count_for_tests += 1
	var center := rect.get_center()
	var radius: float = maxf(1.0, minf(rect.size.x, rect.size.y) * 0.5 - 1.0)
	var inner_radius: float = maxf(1.0, radius - maxf(3.0, rect.size.x * 0.055))
	canvas.draw_arc(center, radius, 0.0, TAU, 64, border, border_width, true)
	canvas.draw_arc(
		center,
		inner_radius,
		0.0,
		TAU,
		64,
		Color(border.r, border.g, border.b, border.a * 0.42),
		maxf(0.75, border_width * 0.55),
		true
	)
	for etch_index in range(12):
		var angle := TAU * float(etch_index) / 12.0
		var direction := Vector2(cos(angle), sin(angle))
		canvas.draw_line(center + direction * (radius - 1.0), center + direction * (radius - 5.0), Color(0.62, 0.44, 0.22, 0.55), 1.0, true)

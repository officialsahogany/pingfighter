extends RefCounted

var _vertical_panel := StyleBoxFlat.new()

func _init() -> void:
	_vertical_panel.bg_color = Color(0.07, 0.08, 0.125, 0.78)
	_vertical_panel.border_color = Color(0.47, 0.59, 0.75)
	_vertical_panel.set_border_width_all(1)
	_vertical_panel.set_corner_radius_all(6)


func draw_slot_panel(canvas: Node2D, rect: Rect2, fill_color: Color, border_color: Color, vertical: bool = false) -> void:
	if vertical:
		canvas.draw_style_box(_vertical_panel, rect)
		return
	canvas.draw_rect(rect, fill_color)
	canvas.draw_rect(rect, border_color, false, 1.0)
	canvas.draw_line(rect.position + Vector2(1.0, 1.0), Vector2(rect.end.x - 1.0, rect.position.y + 1.0), Color(1.0, 1.0, 1.0, 0.05), 1.0)
	canvas.draw_line(Vector2(rect.position.x + 1.0, rect.end.y - 1.0), rect.end - Vector2(1.0, 1.0), Color(0.0, 0.0, 0.0, 0.22), 1.0)

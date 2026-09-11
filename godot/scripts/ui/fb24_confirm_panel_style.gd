extends StyleBoxTexture
## Five horizontal spans preserve the center ornaments and both corner knots.


func draw_segmented(item: RID, rect: Rect2) -> void:
	if texture == null:
		return
	var edge := minf(78.0, rect.size.x * 0.20)
	var center := minf(36.0, rect.size.x * 0.10)
	var cap := minf(62.0, rect.size.y * 0.25)
	for row in range(3):
		var sy := 0.0 if row == 0 else (200.0 if row == 1 else 383.0)
		var sh := 200.0 if row == 0 else (183.0 if row == 1 else 180.0)
		var dy := 0.0 if row == 0 else (cap if row == 1 else rect.size.y - cap)
		var dh := cap if row != 1 else rect.size.y - cap * 2.0
		for col in range(5):
			var sx := _source_x(col)
			var sw := _source_x(col + 1) - sx
			var dx := _target_x(col, rect.size.x, edge, center)
			var dw := _target_x(col + 1, rect.size.x, edge, center) - dx
			RenderingServer.canvas_item_add_texture_rect_region(item, Rect2(rect.position + Vector2(dx, dy), Vector2(dw, dh)), texture.get_rid(), Rect2(sx, sy, sw, sh))


func _source_x(index: int) -> float:
	match index:
		0: return 0.0
		1: return 250.0
		2: return 992.0
		3: return 1088.0
		4: return 1829.0
	return 2079.0


func _target_x(index: int, width: float, edge: float, center: float) -> float:
	match index:
		0: return 0.0
		1: return edge
		2: return (width - center) * 0.5
		3: return (width + center) * 0.5
		4: return width - edge
	return width

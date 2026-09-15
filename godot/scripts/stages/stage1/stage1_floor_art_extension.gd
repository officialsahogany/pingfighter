extends RefCounted

const CORNER_SIZE := 11.0


static func draw_floor(canvas: Object, texture: Texture2D, width: float, height: float) -> void:
	if canvas == null or texture == null:
		return
	var source_size := texture.get_size()
	if width <= source_size.x or source_size.x <= 0.0:
		canvas.draw_texture_rect(texture, Rect2(0.0, 0.0, width, height), false)
		return
	var gap := (width - source_size.x) * 0.5
	canvas.draw_texture_rect(texture, Rect2(gap, 0.0, source_size.x, height), false)
	# Negative destination width mirrors in place; its x remains the left edge.
	var remaining := gap
	while remaining > 0.0:
		var strip_width := minf(remaining, source_size.x)
		canvas.draw_texture_rect_region(texture,
			Rect2(remaining - strip_width, 0.0, -strip_width, height),
			Rect2(0.0, 0.0, strip_width, source_size.y))
		canvas.draw_texture_rect_region(texture,
			Rect2(width - remaining, 0.0, -strip_width, height),
			Rect2(source_size.x - strip_width, 0.0, strip_width, source_size.y))
		remaining -= strip_width


static func draw_border(canvas: Object, texture: Texture2D, width: float, height: float) -> void:
	if canvas == null or texture == null:
		return
	var source := texture.get_size()
	if width <= source.x or source.x <= CORNER_SIZE * 2.0 or height <= CORNER_SIZE * 2.0:
		canvas.draw_texture_rect(texture, Rect2(0.0, 0.0, width, height), false)
		return
	var corner := CORNER_SIZE
	for bottom in [false, true]:
		var source_y := source.y - corner if bottom else 0.0
		var target_y := height - corner if bottom else 0.0
		for right in [false, true]:
			canvas.draw_texture_rect_region(texture,
				Rect2(width - corner if right else 0.0, target_y, corner, corner),
				Rect2(source.x - corner if right else 0.0, source_y, corner, corner))
		var x := corner
		while x < width - corner:
			var tile_width := minf(source.x - corner * 2.0, width - corner - x)
			canvas.draw_texture_rect_region(texture, Rect2(x, target_y, tile_width, corner),
				Rect2(corner, source_y, tile_width, corner))
			x += tile_width
	for right in [false, true]:
		canvas.draw_texture_rect_region(texture,
			Rect2(width - corner if right else 0.0, corner, corner, height - corner * 2.0),
			Rect2(source.x - corner if right else 0.0, corner, corner, source.y - corner * 2.0))

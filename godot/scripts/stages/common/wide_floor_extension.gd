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

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")


# A legacy 760-wide floor sample retains its scale at any framebuffer size.
# Source rectangles support cover-cropped originals without a runtime image bake.
static func draw_in_rect(
	canvas: Object, texture: Texture2D, target: Rect2, field_width: float,
	modulate: Color = Color.WHITE, source: Rect2 = Rect2()
) -> void:
	if canvas == null or texture == null or target.size.x <= 0.0 or target.size.y <= 0.0:
		return
	if source.size.x <= 0.0 or source.size.y <= 0.0:
		source = Rect2(Vector2.ZERO, texture.get_size())
	if not Policy.is_full_bleed(field_width):
		canvas.draw_texture_rect_region(texture, target, source, modulate)
		return
	var center_width := target.size.x * Policy.DEFAULT_PLAYFIELD_WIDTH / field_width
	var gap := (target.size.x - center_width) * 0.5
	canvas.draw_texture_rect_region(texture,
		Rect2(target.position + Vector2(gap, 0.0), Vector2(center_width, target.size.y)),
		source, modulate)
	var remaining := gap
	while remaining > 0.0:
		var strip_width := minf(remaining, center_width)
		var source_width := source.size.x * strip_width / center_width
		canvas.draw_texture_rect_region(texture,
			Rect2(target.position + Vector2(remaining - strip_width, 0.0), Vector2(-strip_width, target.size.y)),
			Rect2(source.position, Vector2(source_width, source.size.y)), modulate)
		canvas.draw_texture_rect_region(texture,
			Rect2(target.position + Vector2(target.size.x - remaining, 0.0), Vector2(-strip_width, target.size.y)),
			Rect2(source.position + Vector2(source.size.x - source_width, 0.0), Vector2(source_width, source.size.y)), modulate)
		remaining -= strip_width


static func is_wide_rect(game_size: Vector2) -> bool:
	var scale_y := game_size.y / Policy.PLAYFIELD_HEIGHT
	return scale_y > 0.0 and Policy.is_full_bleed(game_size.x / scale_y)


static func draw_cover_floor(canvas: Object, texture: Texture2D, target: Rect2, field_width: float) -> void:
	if texture == null:
		return
	var sample_size := target.size
	if Policy.is_full_bleed(field_width):
		sample_size.x *= Policy.DEFAULT_PLAYFIELD_WIDTH / field_width
	var source_size := texture.get_size()
	var cover_scale := maxf(sample_size.x / source_size.x, sample_size.y / source_size.y)
	var visible_size := sample_size / maxf(cover_scale, 0.001)
	draw_in_rect(canvas, texture, target, field_width, Color.WHITE,
		Rect2((source_size - visible_size) * 0.5, visible_size))

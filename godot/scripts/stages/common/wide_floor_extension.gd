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
# band_above/band_below > 0 이면 target 위/아래의 세로 레터박스 띠(창이 16:9 보다 세로로 길 때)를 바닥의 가장자리
# rows 를 세로로 거울 이어붙여 채운다(실플레이 8차, 2026-09-16: 상단 띠는 창에 붙였는데 하단 여백이 남았다).
static func draw_in_rect(
	canvas: Object, texture: Texture2D, target: Rect2, field_width: float,
	modulate: Color = Color.WHITE, source: Rect2 = Rect2(),
	band_above: float = 0.0, band_below: float = 0.0
) -> void:
	if canvas == null or texture == null or target.size.x <= 0.0 or target.size.y <= 0.0:
		return
	if source.size.x <= 0.0 or source.size.y <= 0.0:
		source = Rect2(Vector2.ZERO, texture.get_size())
	_draw_composed(canvas, texture, target, field_width, modulate, source)
	draw_vertical_bands(canvas, texture, target, band_above, band_below, field_width, modulate, source)


# 세로 띠 채움: 위 띠 = 바닥 위쪽 rows 를 뒤집어 [top − band, top), 아래 띠 = 아래쪽 rows 를 뒤집어 [bottom, bottom + band).
# 음수 높이 rect 는 그 자리([pos, pos + |h|])에서 세로로 뒤집혀 그려진다(가로 미러 스트립과 같은 규약).
static func draw_vertical_bands(
	canvas: Object, texture: Texture2D, field_rect: Rect2, band_above: float, band_below: float,
	field_width: float, modulate: Color = Color.WHITE, source: Rect2 = Rect2()
) -> void:
	if canvas == null or texture == null or field_rect.size.x <= 0.0 or field_rect.size.y <= 0.0:
		return
	if source.size.x <= 0.0 or source.size.y <= 0.0:
		source = Rect2(Vector2.ZERO, texture.get_size())
	if band_above > 0.0:
		var rows := minf(source.size.y, band_above * source.size.y / field_rect.size.y)
		_draw_composed(canvas, texture,
			Rect2(field_rect.position.x, field_rect.position.y - band_above, field_rect.size.x, -band_above),
			field_width, modulate, Rect2(source.position, Vector2(source.size.x, rows)))
	if band_below > 0.0:
		var rows := minf(source.size.y, band_below * source.size.y / field_rect.size.y)
		_draw_composed(canvas, texture,
			Rect2(field_rect.position.x, field_rect.end.y, field_rect.size.x, -band_below),
			field_width, modulate, Rect2(Vector2(source.position.x, source.end.y - rows), Vector2(source.size.x, rows)))


static func _draw_composed(canvas: Object, texture: Texture2D, target: Rect2, field_width: float, modulate: Color, source: Rect2) -> void:
	if target.size.x <= 0.0 or target.size.y == 0.0:
		return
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


static func draw_cover_floor(canvas: Object, texture: Texture2D, target: Rect2, field_width: float, band_above: float = 0.0, band_below: float = 0.0) -> void:
	if texture == null:
		return
	var sample_size := target.size
	if Policy.is_full_bleed(field_width):
		sample_size.x *= Policy.DEFAULT_PLAYFIELD_WIDTH / field_width
	var source_size := texture.get_size()
	var cover_scale := maxf(sample_size.x / source_size.x, sample_size.y / source_size.y)
	var visible_size := sample_size / maxf(cover_scale, 0.001)
	draw_in_rect(canvas, texture, target, field_width, Color.WHITE,
		Rect2((source_size - visible_size) * 0.5, visible_size), band_above, band_below)


# 전장 좌표계 플레이필드 렌더러용 띠 두께(전장 단위): 세로 레터박스 = game_offset.y / render_scale.
static func vertical_band_field_px(context: Dictionary) -> float:
	var offset_value: Variant = context.get("game_offset", Vector2.ZERO)
	var offset: Vector2 = offset_value if offset_value is Vector2 else Vector2.ZERO
	var scale := maxf(0.001, float(context.get("render_scale", 1.0)))
	return maxf(0.0, offset.y) / scale


# 풀블리드 세로 띠 그레이드(PW-10 E, 실플레이 10차 2026-09-16): 필드 위에 덮이는 전폭 그레이드 패스(무드·먹·분위기 그늘·
# 레이지 틴트·바닥 음영)는 필드 사각형이 아니라 이 사각형에 그린다. 띠는 바닥 가장자리 rows 의 거울이라 같은 그레이드를
# 받아야 필드 끝과 띠 사이에 밝기 경계선이 안 생긴다. 760 레거시·모바일은 띠 0 = 필드 사각형 그대로.
# 전장 크기만 아는 렌더러용: 이미 구한 세로 띠 두께(전장 단위)로 전면 덮개 사각형을 만든다(좌우는 넓히지 않는다).
static func cover_rect_for_band(field_size: Vector2, letterbox_band: float) -> Rect2:
	var band := maxf(0.0, letterbox_band)
	return Rect2(0.0, -band, field_size.x, field_size.y + band * 2.0)


static func grade_rect(context: Dictionary, width: float, height: float) -> Rect2:
	var band := grade_band_field_px(context, width)
	return Rect2(0.0, -band, width, height + band * 2.0)


# 그레이드 확장용 띠 두께(전장 단위): 풀블리드일 때만 세로 레터박스 두께, 아니면 0.
static func grade_band_field_px(context: Dictionary, width: float) -> float:
	if not Policy.is_full_bleed(width):
		return 0.0
	return vertical_band_field_px(context)

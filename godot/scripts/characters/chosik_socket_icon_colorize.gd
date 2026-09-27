extends RefCounted

# 초식 소켓 강화 아이콘 색 변화(docs/chosik_socket_upgrade_design.md §5.2: 섬영계는 검게, 염암계는 붉게).
# 곱셈 색만으로는 푸른 그림이 붉어지지 않는다(파랑 × 빨강 = 어둠). 그래서 아이콘의 밝기(회색조 + 알파)
# 사본을 프리웜 때 한 번 굽고, 그릴 때는 원본 위에 그 사본을 종파 색 × 단 세기로 한 번 더 얹는다.
# 결과 = 원본 × (1 - 세기) + 밝기 × 종파 색 × 세기. 셰이더도, 그리기 중 이미지 작업도 없다.
# 사본이 아직 없으면(헤드리스·프리웜 전) 곱셈 색 한 번으로 대신한다.
#
# 색 값: rgb = 종파 색(1 을 넘으면 밝은 부분이 더 밝게 물듦), a = 세기(0..1). Color.WHITE = 원본 그대로.

const MAX_BAKE_EDGE := 256

static var _entries: Dictionary = {}


static func is_colorize_tint(tint: Variant) -> bool:
	return tint is Color and (tint as Color) != Color.WHITE and (tint as Color).a > 0.0


# 프리웜 전용(부트·스테이지 진입·보상 화면 시작). 같은 텍스처는 한 번만 굽는다.
static func prewarm_texture(texture: Texture2D) -> bool:
	if texture == null:
		return false
	var key := texture.get_instance_id()
	var existing: Dictionary = _entries.get(key, {})
	if not existing.is_empty():
		var source_ref: WeakRef = existing.get("source", null)
		if source_ref != null and source_ref.get_ref() == texture:
			return true
	var image: Image = texture.get_image()
	if image == null or image.is_empty():
		return false
	if image.is_compressed() and image.decompress() != OK:
		return false
	var longest := maxi(image.get_width(), image.get_height())
	if longest > MAX_BAKE_EDGE:
		var ratio := float(MAX_BAKE_EDGE) / float(longest)
		image.resize(
			maxi(1, int(round(float(image.get_width()) * ratio))),
			maxi(1, int(round(float(image.get_height()) * ratio))),
			Image.INTERPOLATE_BILINEAR
		)
	image.convert(Image.FORMAT_LA8)
	_entries[key] = {
		"source": weakref(texture),
		"luminance": ImageTexture.create_from_image(image),
		"source_size": texture.get_size(),
	}
	return true


static func peek_luminance(texture: Texture2D) -> Texture2D:
	if texture == null:
		return null
	var entry: Dictionary = _entries.get(texture.get_instance_id(), {})
	if entry.is_empty():
		return null
	var source_ref: WeakRef = entry.get("source", null)
	if source_ref == null or source_ref.get_ref() != texture:
		return null
	return entry.get("luminance", null)


static func draw_texture_rect(
	canvas: CanvasItem,
	texture: Texture2D,
	rect: Rect2,
	modulate: Color,
	tint: Color
) -> void:
	var luminance := peek_luminance(texture)
	if luminance == null:
		canvas.draw_texture_rect(texture, rect, false, _fallback_modulate(modulate, tint))
		return
	canvas.draw_texture_rect(texture, rect, false, modulate)
	canvas.draw_texture_rect(luminance, rect, false, _overlay_modulate(modulate, tint))


static func draw_texture_rect_region(
	canvas: CanvasItem,
	texture: Texture2D,
	rect: Rect2,
	region: Rect2,
	modulate: Color,
	tint: Color
) -> void:
	var luminance := peek_luminance(texture)
	if luminance == null:
		canvas.draw_texture_rect_region(texture, rect, region, _fallback_modulate(modulate, tint))
		return
	canvas.draw_texture_rect_region(texture, rect, region, modulate)
	var source_size: Vector2 = texture.get_size()
	var scale := Vector2(luminance.get_size()) / Vector2(maxf(1.0, source_size.x), maxf(1.0, source_size.y))
	canvas.draw_texture_rect_region(
		luminance,
		rect,
		Rect2(region.position * scale, region.size * scale),
		_overlay_modulate(modulate, tint)
	)


static func clear_for_tests() -> void:
	_entries.clear()


static func _overlay_modulate(modulate: Color, tint: Color) -> Color:
	return Color(modulate.r * tint.r, modulate.g * tint.g, modulate.b * tint.b, modulate.a * clampf(tint.a, 0.0, 1.0))


static func _fallback_modulate(modulate: Color, tint: Color) -> Color:
	var strength := clampf(tint.a, 0.0, 1.0)
	var multiply := Color.WHITE.lerp(Color(minf(tint.r, 1.0), minf(tint.g, 1.0), minf(tint.b, 1.0)), strength)
	return Color(modulate.r * multiply.r, modulate.g * multiply.g, modulate.b * multiply.b, modulate.a)

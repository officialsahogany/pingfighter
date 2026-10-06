extends RefCounted

# 초식 소켓 강화 아이콘 색 변화(docs/chosik_socket_upgrade_design.md §5.2: 섬영계는 검게, 염암계는 붉게).
# 곱셈 색만으로는 푸른 그림이 붉어지지 않는다(파랑 × 빨강 = 어둠). 그래서 아이콘의 밝기(회색조 + 알파)
# 사본을 프리웜 때 한 번 굽고, 그릴 때는 원본 위에 그 사본을 종파 색 × 단 세기로 한 번 더 얹는다.
# 결과 = 원본 × (1 - 세기) + 밝기 × 종파 색 × 세기. 셰이더도, 그리기 중 이미지 작업도 없다.
# 사본이 아직 없으면(헤드리스·프리웜 전) 곱셈 색 한 번으로 대신한다.
# 같은 해독에서 큰 그림용 원본 해상도 사본(luminance_hd)과 선형 필터 원본(art_linear)도 굽는다. 전투 HUD 는 256 사본을,
# 종파 선택 그림·구슬 채우기 원판은 draw_hd_region 으로 큰 사본을 쓴다(보상 모달 캔버스는 가장 가까운 화소 필터라 계단이 진다).
#
# 색 값: rgb = 종파 색(1 을 넘으면 밝은 부분이 더 밝게 물듦), a = 세기(0..1). Color.WHITE = 원본 그대로.

const MAX_BAKE_EDGE := 256
# 큰 그림(종파 선택 그림·구슬 채우기 원판)용 밝기 사본의 긴 변 상한. 같은 해독에서 함께 굽는다(사용자 2026-10-06 "해상도 올리는걸로").
const MAX_HD_BAKE_EDGE := 1280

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
	var source_image: Image = texture.get_image()
	if source_image == null or source_image.is_empty():
		return false
	# 헤드리스·호환 렌더러는 텍스처가 들고 있는 이미지를 복사 없이 돌려줄 수 있다. 제자리 해독·축소가 그 이미지를 바꾸지 않게 복사본에서 작업한다.
	var image := source_image.duplicate() as Image
	if image.is_compressed() and image.decompress() != OK:
		return false
	if image.has_mipmaps():
		image.clear_mipmaps()
	# 큰 그림용 사본: 원본 해상도(상한 MAX_HD_BAKE_EDGE). 원본이 HUD 사본 크기 이하면 HUD 사본을 그대로 쓴다.
	var hd_image: Image = null
	if maxi(image.get_width(), image.get_height()) > MAX_BAKE_EDGE:
		hd_image = image.duplicate() as Image
		_fit_longest_edge(hd_image, MAX_HD_BAKE_EDGE)
		hd_image.convert(Image.FORMAT_LA8)
		hd_image.generate_mipmaps()
	_fit_longest_edge(image, MAX_BAKE_EDGE)
	image.convert(Image.FORMAT_LA8)
	var luminance := ImageTexture.create_from_image(image)
	# 큰 그림은 이 캔버스의 가장 가까운 화소 필터 대신 선형 필터로 그린다(크게 늘리면 계단이 진다).
	var art_linear := CanvasTexture.new()
	art_linear.diffuse_texture = texture
	art_linear.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var luminance_hd := CanvasTexture.new()
	luminance_hd.diffuse_texture = ImageTexture.create_from_image(hd_image) if hd_image != null else luminance
	luminance_hd.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_entries[key] = {
		"source": weakref(texture),
		"luminance": luminance,
		"luminance_hd": luminance_hd,
		"art_linear": art_linear,
		"source_size": texture.get_size(),
	}
	return true


static func _fit_longest_edge(image: Image, max_edge: int) -> void:
	var longest := maxi(image.get_width(), image.get_height())
	if longest <= max_edge:
		return
	var ratio := float(max_edge) / float(longest)
	image.resize(
		maxi(1, int(round(float(image.get_width()) * ratio))),
		maxi(1, int(round(float(image.get_height()) * ratio))),
		Image.INTERPOLATE_BILINEAR
	)


# 큰 그림 전용 조회(만들지 않음): {art_linear, luminance_hd}. 프리웜 전이면 빈 값.
static func peek_hd(texture: Texture2D) -> Dictionary:
	if texture == null:
		return {}
	var entry: Dictionary = _entries.get(texture.get_instance_id(), {})
	if entry.is_empty():
		return {}
	var source_ref: WeakRef = entry.get("source", null)
	if source_ref == null or source_ref.get_ref() != texture:
		return {}
	return entry


# 큰 그림: 원본(선형 필터)의 region_uv 부분을 그리고, 같은 부분의 원본 해상도 밝기 사본을 종파 색 × 세기로 얹는다.
# 프리웜 전이면 false(호출자가 원래 경로로 그린다). region_uv = 아이콘 기준 비율 사각형(전체 = Rect2(0, 0, 1, 1)).
static func draw_hd_region(
	canvas: CanvasItem,
	texture: Texture2D,
	rect: Rect2,
	region_uv: Rect2,
	modulate: Color,
	tint: Color
) -> bool:
	var entry := peek_hd(texture)
	if canvas == null or entry.is_empty():
		return false
	var art: Texture2D = entry["art_linear"]
	var source_size := Vector2(texture.get_size())
	canvas.draw_texture_rect_region(art, rect, Rect2(region_uv.position * source_size, region_uv.size * source_size), modulate)
	if is_colorize_tint(tint):
		var luminance: Texture2D = entry["luminance_hd"]
		var luminance_size := Vector2(luminance.get_size())
		canvas.draw_texture_rect_region(
			luminance,
			rect,
			Rect2(region_uv.position * luminance_size, region_uv.size * luminance_size),
			_overlay_modulate(modulate, tint)
		)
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

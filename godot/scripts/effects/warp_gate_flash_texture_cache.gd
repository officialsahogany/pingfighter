extends RefCounted

# 건곤환문 "차원문 번쩍" 전용 절차 베이크 조각 캐시.
#
# 입장 섬광은 원본 포탈 디스크 위에 겹을 더하는 연출이라 공용 임팩트 조각
# (glow / burst / sparkle / ring)만으로는 문틀 실루엣이 살지 않는다. 여기서
# 굽는 3종은 전부 알파 전용 흰색 조각이고, 색은 그리는 쪽에서 곱한다.
#
#   seam   — 문틀 세로 광검. 좁은 핫코어 + 넓은 블룸 + 위아래 테이퍼.
#   streak — 가로 렌즈 스트릭. 문에서 필드 안쪽으로 터지는 옆광.
#   crown  — 26갈래 방사 스파이크 관. 공용 18레이 burst 보다 촘촘하고
#            어깨 링이 있어 "봉인이 열린다"는 읽기를 준다.
#
# 프리웜은 smasher_warp_gate_fx_host.prewarm_assets() 사슬에서 한 번만 돈다.
# _draw / _process 안에서 굽지 마라(GRT-003 · GRT-042).

const SEAM_TEXTURE_WIDTH := 64
const SEAM_TEXTURE_HEIGHT := 256
const STREAK_TEXTURE_WIDTH := 256
const STREAK_TEXTURE_HEIGHT := 64
const CROWN_TEXTURE_SIZE := 192
const CROWN_SPIKE_COUNT := 26

static var _seam_texture: ImageTexture = null
static var _streak_texture: ImageTexture = null
static var _crown_texture: ImageTexture = null


static func prewarm() -> void:
	while not prewarm_step():
		pass


static func reset_for_test() -> void:
	_seam_texture = null
	_streak_texture = null
	_crown_texture = null


static func prewarm_step() -> bool:
	if _seam_texture == null:
		get_seam_texture()
		return false
	if _streak_texture == null:
		get_streak_texture()
		return false
	if _crown_texture == null:
		get_crown_texture()
		return false
	return true


static func is_prewarmed() -> bool:
	return _seam_texture != null and _streak_texture != null and _crown_texture != null


static func get_seam_texture() -> ImageTexture:
	if _seam_texture != null:
		return _seam_texture
	_seam_texture = _build_seam_texture()
	return _seam_texture


static func get_streak_texture() -> ImageTexture:
	if _streak_texture != null:
		return _streak_texture
	_streak_texture = _build_streak_texture()
	return _streak_texture


static func get_crown_texture() -> ImageTexture:
	if _crown_texture != null:
		return _crown_texture
	_crown_texture = _build_crown_texture()
	return _crown_texture


static func draw_seam(canvas: CanvasItem, center: Vector2, half_extents: Vector2, color: Color, alpha: float) -> void:
	_draw_centered(canvas, get_seam_texture(), center, half_extents, color, alpha)


static func draw_streak(canvas: CanvasItem, center: Vector2, half_extents: Vector2, color: Color, alpha: float) -> void:
	_draw_centered(canvas, get_streak_texture(), center, half_extents, color, alpha)


static func draw_crown(canvas: CanvasItem, center: Vector2, half_extents: Vector2, color: Color, alpha: float) -> void:
	_draw_centered(canvas, get_crown_texture(), center, half_extents, color, alpha)


static func _draw_centered(
	canvas: CanvasItem,
	texture: Texture2D,
	center: Vector2,
	half_extents: Vector2,
	color: Color,
	alpha: float
) -> void:
	if canvas == null or texture == null or alpha <= 0.0:
		return
	if half_extents.x <= 0.0 or half_extents.y <= 0.0:
		return
	canvas.draw_texture_rect(
		texture,
		Rect2(center - half_extents, half_extents * 2.0),
		false,
		Color(color.r, color.g, color.b, alpha)
	)


static func _build_seam_texture() -> ImageTexture:
	var data := PackedByteArray()
	data.resize(SEAM_TEXTURE_WIDTH * SEAM_TEXTURE_HEIGHT * 4)
	var half_w: float = (float(SEAM_TEXTURE_WIDTH) - 1.0) * 0.5
	var half_h: float = (float(SEAM_TEXTURE_HEIGHT) - 1.0) * 0.5
	var offset := 0
	for y in range(SEAM_TEXTURE_HEIGHT):
		var v: float = (float(y) - half_h) / half_h
		var abs_v: float = abs(v)
		# 위아래로 갈수록 얇아지는 방추형 문틀. 가운데가 가장 두껍다.
		var waist: float = 0.42 + 0.58 * pow(max(0.0, 1.0 - abs_v * abs_v), 0.62)
		var taper: float = pow(max(0.0, 1.0 - abs_v), 0.58)
		for x in range(SEAM_TEXTURE_WIDTH):
			var u: float = abs((float(x) - half_w) / half_w) / max(0.05, waist)
			var core: float = pow(clamp(1.0 - u / 0.16, 0.0, 1.0), 2.4)
			var bloom: float = pow(clamp(1.0 - u / 0.52, 0.0, 1.0), 2.0) * 0.46
			var haze: float = pow(clamp(1.0 - u, 0.0, 1.0), 1.05) * 0.16
			var alpha: float = clamp((core + bloom + haze) * taper, 0.0, 1.0)
			_write_pixel(data, offset, 255, 255, 255, _alpha_to_byte(alpha))
			offset += 4
	return _create_texture(SEAM_TEXTURE_WIDTH, SEAM_TEXTURE_HEIGHT, data)


static func _build_streak_texture() -> ImageTexture:
	var data := PackedByteArray()
	data.resize(STREAK_TEXTURE_WIDTH * STREAK_TEXTURE_HEIGHT * 4)
	var half_w: float = (float(STREAK_TEXTURE_WIDTH) - 1.0) * 0.5
	var half_h: float = (float(STREAK_TEXTURE_HEIGHT) - 1.0) * 0.5
	var offset := 0
	for y in range(STREAK_TEXTURE_HEIGHT):
		var v: float = abs((float(y) - half_h) / half_h)
		for x in range(STREAK_TEXTURE_WIDTH):
			var u: float = abs((float(x) - half_w) / half_w)
			# 중앙에서 멀어질수록 얇아지는 렌즈 스트릭.
			var pinch: float = 0.20 + 0.80 * pow(max(0.0, 1.0 - u), 1.35)
			var band: float = pow(clamp(1.0 - v / max(0.04, 0.30 * pinch), 0.0, 1.0), 2.2)
			var reach: float = pow(max(0.0, 1.0 - u), 1.10)
			var knot: float = pow(clamp(1.0 - sqrt(u * u * 2.4 + v * v * 6.0), 0.0, 1.0), 2.6) * 0.85
			var alpha: float = clamp(band * reach + knot, 0.0, 1.0)
			_write_pixel(data, offset, 255, 255, 255, _alpha_to_byte(alpha))
			offset += 4
	return _create_texture(STREAK_TEXTURE_WIDTH, STREAK_TEXTURE_HEIGHT, data)


static func _build_crown_texture() -> ImageTexture:
	var data := PackedByteArray()
	data.resize(CROWN_TEXTURE_SIZE * CROWN_TEXTURE_SIZE * 4)
	var center_coord: float = (float(CROWN_TEXTURE_SIZE) - 1.0) * 0.5
	var max_dist: float = max(1.0, center_coord)
	var spike_spacing: float = TAU / float(CROWN_SPIKE_COUNT)
	var offset := 0
	for y in range(CROWN_TEXTURE_SIZE):
		var dy: float = float(y) - center_coord
		for x in range(CROWN_TEXTURE_SIZE):
			var dx: float = float(x) - center_coord
			var dist_ratio: float = sqrt(dx * dx + dy * dy) / max_dist
			if dist_ratio > 1.0:
				_write_pixel(data, offset, 255, 255, 255, 0)
				offset += 4
				continue
			var angle: float = atan2(dy, dx)
			# 스파이크 간격이 최대 스파이크 폭보다 넓으므로 한 픽셀에는 최대
			# 한 갈래만 기여한다 — 26 갈래 전수 검사는 부트 CPU 낭비다.
			var spike_index: int = wrapi(int(round(angle / spike_spacing)), 0, CROWN_SPIKE_COUNT)
			var spike_angle: float = spike_spacing * float(spike_index)
			var angle_delta: float = abs(wrapf(angle - spike_angle, -PI, PI))
			var long_spike: bool = spike_index % 2 == 0
			var spike_width: float = 0.030 if long_spike else 0.020
			var spike_reach: float = 1.00 if long_spike else 0.62
			var spike: float = pow(clamp(1.0 - angle_delta / spike_width, 0.0, 1.0), 2.6)
			spike *= pow(clamp(1.0 - dist_ratio / spike_reach, 0.0, 1.0), 1.05)
			# 어깨 링 — 봉인이 풀리는 테두리.
			var shoulder: float = pow(clamp(1.0 - abs(dist_ratio - 0.34) / 0.075, 0.0, 1.0), 1.8) * 0.34
			var core: float = pow(max(0.0, 1.0 - dist_ratio * 3.10), 2.1) * 0.88
			var haze: float = pow(max(0.0, 1.0 - dist_ratio), 3.0) * 0.16
			var alpha: float = clamp(spike + shoulder + core + haze, 0.0, 1.0)
			_write_pixel(data, offset, 255, 255, 255, _alpha_to_byte(alpha))
			offset += 4
	return _create_texture(CROWN_TEXTURE_SIZE, CROWN_TEXTURE_SIZE, data)


static func _create_texture(width: int, height: int, data: PackedByteArray) -> ImageTexture:
	var image: Image = Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, data)
	return ImageTexture.create_from_image(image)


static func _write_pixel(data: PackedByteArray, offset: int, r: int, g: int, b: int, a: int) -> void:
	data[offset] = r
	data[offset + 1] = g
	data[offset + 2] = b
	data[offset + 3] = a


static func _alpha_to_byte(alpha: float) -> int:
	return int(clamp(round(alpha * 255.0), 0.0, 255.0))

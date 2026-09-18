extends RefCounted

const LoadingCursor := preload("res://scripts/resources/loading_prewarm_cursor.gd")

const GLOW_TEXTURE_SIZE := 128
const BURST_TEXTURE_SIZE := 192
const SPARKLE_TEXTURE_SIZE := 128
const BURST_RAY_COUNT := 18

static var _glow_texture: ImageTexture = null
static var _burst_texture: ImageTexture = null
static var _sparkle_texture: ImageTexture = null


static var _raster_data := PackedByteArray()
static var _raster_row := 0
static var _raster_kind := ""


static func prewarm() -> void:
	while not prewarm_step():
		pass


static func reset_for_test() -> void:
	_glow_texture = null
	_burst_texture = null
	_sparkle_texture = null
	_raster_kind = ""
	_raster_row = 0
	_raster_data = PackedByteArray()


static func prewarm_step() -> bool:
	if _glow_texture == null:
		return _prewarm_raster_step("glow", GLOW_TEXTURE_SIZE)
	if _burst_texture == null:
		return _prewarm_raster_step("burst", BURST_TEXTURE_SIZE)
	if _sparkle_texture == null:
		return _prewarm_raster_step("sparkle", SPARKLE_TEXTURE_SIZE)
	return true


static func _prewarm_raster_step(kind: String, size: int) -> bool:
	if _raster_kind != kind:
		_raster_kind = kind
		_raster_row = 0
		_raster_data = PackedByteArray()
		_raster_data.resize(size * size * 4)
	var deadline := LoadingCursor.deadline_usec()
	while _raster_row < size and LoadingCursor.has_time(deadline):
		match kind:
			"glow": _fill_glow_rows(_raster_data, _raster_row, _raster_row + 1)
			"burst": _fill_burst_rows(_raster_data, _raster_row, _raster_row + 1)
			"sparkle": _fill_sparkle_rows(_raster_data, _raster_row, _raster_row + 1)
		_raster_row += 1
	if _raster_row < size:
		return false
	# Upload is its own cursor call; it cannot extend the final raster slice.
	if LoadingCursor.slicing_enabled() and _raster_row == size:
		_raster_row += 1
		return false
	var texture := _create_texture(size, size, _raster_data)
	match kind:
		"glow": _glow_texture = texture
		"burst": _burst_texture = texture
		"sparkle": _sparkle_texture = texture
	_raster_data = PackedByteArray()
	_raster_kind = ""
	return _glow_texture != null and _burst_texture != null and _sparkle_texture != null


static func get_prewarm_debug_label() -> String:
	return "%s.row_or_upload_%d" % [_raster_kind, _raster_row]


# 피드백29-13: 드로우 경로용 읽기 전용 접근 — 프리웜 전이면 null 을 돌려 굽지 않는다(GRT-003).
static func peek_glow_texture() -> ImageTexture:
	return _glow_texture


static func peek_sparkle_texture() -> ImageTexture:
	return _sparkle_texture


static func get_glow_texture() -> ImageTexture:
	if _glow_texture != null:
		return _glow_texture
	_glow_texture = _build_glow_texture()
	return _glow_texture


static func get_burst_texture() -> ImageTexture:
	if _burst_texture != null:
		return _burst_texture
	_burst_texture = _build_burst_texture()
	return _burst_texture


static func get_sparkle_texture() -> ImageTexture:
	if _sparkle_texture != null:
		return _sparkle_texture
	_sparkle_texture = _build_sparkle_texture()
	return _sparkle_texture


static func draw_glow(canvas: CanvasItem, center: Vector2, radius: float, color: Color, alpha: float) -> void:
	_draw_centered_texture(canvas, get_glow_texture(), center, radius * 2.0, color, alpha)


static func draw_burst(canvas: CanvasItem, center: Vector2, radius: float, color: Color, alpha: float) -> void:
	_draw_centered_texture(canvas, get_burst_texture(), center, radius * 2.0, color, alpha)


static func draw_sparkle(canvas: CanvasItem, center: Vector2, radius: float, color: Color, alpha: float) -> void:
	_draw_centered_texture(canvas, get_sparkle_texture(), center, radius * 2.0, color, alpha)


static func _draw_centered_texture(
	canvas: CanvasItem,
	texture: Texture2D,
	center: Vector2,
	size_px: float,
	color: Color,
	alpha: float
) -> void:
	if canvas == null or texture == null or size_px <= 0.0 or alpha <= 0.0:
		return
	var size := Vector2(size_px, size_px)
	canvas.draw_texture_rect(
		texture,
		Rect2(center - size * 0.5, size),
		false,
		Color(color.r, color.g, color.b, alpha)
	)


static func _build_glow_texture() -> ImageTexture:
	var data := PackedByteArray()
	data.resize(GLOW_TEXTURE_SIZE * GLOW_TEXTURE_SIZE * 4)
	_fill_glow_rows(data, 0, GLOW_TEXTURE_SIZE)
	return _create_texture(GLOW_TEXTURE_SIZE, GLOW_TEXTURE_SIZE, data)


static func _fill_glow_rows(data: PackedByteArray, start_row: int, end_row: int) -> void:
	var center_coord: float = (float(GLOW_TEXTURE_SIZE) - 1.0) * 0.5
	var max_dist: float = max(1.0, center_coord)
	var offset := start_row * GLOW_TEXTURE_SIZE * 4
	for y in range(start_row, end_row):
		var dy: float = float(y) - center_coord
		for x in range(GLOW_TEXTURE_SIZE):
			var dx: float = float(x) - center_coord
			var t: float = clamp(sqrt(dx * dx + dy * dy) / max_dist, 0.0, 1.0)
			var core: float = pow(max(0.0, 1.0 - t * 1.80), 3.2) * 0.92
			var bloom: float = pow(max(0.0, 1.0 - t), 2.0) * 0.34
			var halo: float = pow(max(0.0, 1.0 - t), 0.95) * 0.14
			_write_pixel(data, offset, 255, 255, 255, _alpha_to_byte(clamp(core + bloom + halo, 0.0, 1.0)))
			offset += 4


static func _build_burst_texture() -> ImageTexture:
	var data := PackedByteArray()
	data.resize(BURST_TEXTURE_SIZE * BURST_TEXTURE_SIZE * 4)
	_fill_burst_rows(data, 0, BURST_TEXTURE_SIZE)
	return _create_texture(BURST_TEXTURE_SIZE, BURST_TEXTURE_SIZE, data)


static func _fill_burst_rows(data: PackedByteArray, start_row: int, end_row: int) -> void:
	var center_coord: float = (float(BURST_TEXTURE_SIZE) - 1.0) * 0.5
	var max_dist: float = max(1.0, center_coord)
	var ray_spacing := TAU / float(BURST_RAY_COUNT)
	var offset := start_row * BURST_TEXTURE_SIZE * 4
	for y in range(start_row, end_row):
		var dy: float = float(y) - center_coord
		for x in range(BURST_TEXTURE_SIZE):
			var dx: float = float(x) - center_coord
			var dist_ratio: float = sqrt(dx * dx + dy * dy) / max_dist
			if dist_ratio > 1.0:
				_write_pixel(data, offset, 255, 255, 255, 0)
				offset += 4
				continue
			var angle: float = atan2(dy, dx)
			# Rays are TAU / 18 apart while the widest ray is only 0.095 rad,
			# so at most one ray can contribute to a pixel. Checking all 18 rays
			# made this tiny shared texture a hundreds-of-ms boot-time CPU job.
			var ray_idx := wrapi(int(round(angle / ray_spacing)), 0, BURST_RAY_COUNT)
			var ray_angle := ray_spacing * float(ray_idx)
			var angle_delta: float = abs(wrapf(angle - ray_angle, -PI, PI))
			var ray_width: float = 0.055 + 0.020 * float(ray_idx % 3)
			var ray_shape: float = pow(clamp(1.0 - angle_delta / ray_width, 0.0, 1.0), 3.4)
			ray_shape *= pow(max(0.0, 1.0 - dist_ratio), 1.25)
			ray_shape *= 0.70 + 0.30 * sin(float(ray_idx) * 1.73)
			var core: float = pow(max(0.0, 1.0 - dist_ratio * 2.35), 2.3) * 0.72
			var haze: float = pow(max(0.0, 1.0 - dist_ratio), 2.8) * 0.20
			_write_pixel(data, offset, 255, 255, 255, _alpha_to_byte(clamp(ray_shape + core + haze, 0.0, 1.0)))
			offset += 4


static func _build_sparkle_texture() -> ImageTexture:
	var data := PackedByteArray()
	data.resize(SPARKLE_TEXTURE_SIZE * SPARKLE_TEXTURE_SIZE * 4)
	_fill_sparkle_rows(data, 0, SPARKLE_TEXTURE_SIZE)
	return _create_texture(SPARKLE_TEXTURE_SIZE, SPARKLE_TEXTURE_SIZE, data)


static func _fill_sparkle_rows(data: PackedByteArray, start_row: int, end_row: int) -> void:
	var center_coord: float = (float(SPARKLE_TEXTURE_SIZE) - 1.0) * 0.5
	var max_dist: float = max(1.0, center_coord)
	var offset := start_row * SPARKLE_TEXTURE_SIZE * 4
	for y in range(start_row, end_row):
		var dy: float = (float(y) - center_coord) / max_dist
		for x in range(SPARKLE_TEXTURE_SIZE):
			var dx: float = (float(x) - center_coord) / max_dist
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist > 1.0:
				_write_pixel(data, offset, 255, 255, 255, 0)
				offset += 4
				continue
			var horizontal: float = _line_alpha(abs(dy), abs(dx), 0.055, 0.95)
			var vertical: float = _line_alpha(abs(dx), abs(dy), 0.055, 0.95)
			var diag_a: float = _line_alpha(abs(dx - dy) * 0.7071, abs(dx + dy) * 0.7071, 0.045, 0.66) * 0.56
			var diag_b: float = _line_alpha(abs(dx + dy) * 0.7071, abs(dx - dy) * 0.7071, 0.045, 0.66) * 0.56
			var center: float = pow(max(0.0, 1.0 - dist * 5.0), 2.0) * 0.85
			var alpha: float = clamp(max(max(horizontal, vertical), max(diag_a, diag_b)) + center, 0.0, 1.0)
			_write_pixel(data, offset, 255, 255, 255, _alpha_to_byte(alpha))
			offset += 4


static func _line_alpha(distance_to_line: float, distance_along_line: float, width: float, length: float) -> float:
	var line_width: float = pow(clamp(1.0 - distance_to_line / width, 0.0, 1.0), 2.2)
	var line_length: float = pow(clamp(1.0 - distance_along_line / length, 0.0, 1.0), 1.6)
	return line_width * line_length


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

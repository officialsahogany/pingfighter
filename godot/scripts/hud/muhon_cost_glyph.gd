extends RefCounted

# Draws a 무혼 cost as "<amount> <soul orb>" instead of the "<amount> 무혼"
# copy. The number keeps the caller's font, size and colour; the orb is the
# shared soul-orb icon (`CommonStarpointVisualHost.draw_muhon_fallback`) so the
# cost glyph never splits from the pickup, balance row and result-screen looks.
# Producers keep `cost_text` for tooltips / receipts and add the numeric
# `cost_muhon`; renderers route through here only when that number is > 0.
#
# Draw-path contract (GRT-003): no allocation beyond the string measure the
# caller already paid; the orb reads the prewarmed halo/orb textures through
# the host's static peeks and falls back to vector discs before prewarm.

const CommonStarpointVisualHost := preload("res://scripts/effects/common_starpoint_visual_host.gd")

# All in font-size units so the glyph scales with every caller's text lane.
const ICON_RADIUS_PER_FONT_PX := 0.46
const GAP_PER_FONT_PX := 0.34
# Digit cap height sits ~0.72 em above the baseline; centre the orb on it.
const ICON_CENTER_RISE_PER_FONT_PX := 0.36
const ICON_GLOW := 0.62
const ICON_HALO_EXTENT_PER_RADIUS := 4.0


static func icon_radius(font_size: int) -> float:
	return maxf(3.0, float(font_size) * ICON_RADIUS_PER_FONT_PX)


static func gap(font_size: int) -> float:
	return maxf(2.0, float(font_size) * GAP_PER_FONT_PX)


static func amount_text(amount: int) -> String:
	return str(maxi(0, amount))


# Total advance of "<amount> <orb>" at `font_size`; y is the font height so
# callers can reuse their text-row math.
static func measure(font: Font, amount: int, font_size: int) -> Vector2:
	if font == null or font_size <= 0:
		return Vector2.ZERO
	var text_size: Vector2 = font.get_string_size(
		amount_text(amount),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size
	)
	return Vector2(
		text_size.x + gap(font_size) + icon_radius(font_size) * 2.0,
		maxf(text_size.y, font.get_height(font_size))
	)


# Largest size in [min_font_size, font_size] whose glyph fits `max_width`.
static func fit_font_size(
	font: Font,
	amount: int,
	font_size: int,
	min_font_size: int,
	max_width: float
) -> int:
	var size: int = maxi(1, font_size)
	var floor_size: int = clampi(min_font_size, 1, size)
	while size > floor_size and measure(font, amount, size).x > max_width:
		size -= 1
	return size


# Draws the glyph with the number's baseline at `baseline_left` and the orb
# trailing it. Returns the advance so callers can chain further text.
static func draw(
	canvas: CanvasItem,
	font: Font,
	amount: int,
	baseline_left: Vector2,
	font_size: int,
	color: Color,
	alpha: float = 1.0
) -> float:
	if canvas == null or font == null or font_size <= 0:
		return 0.0
	var safe_alpha: float = clampf(alpha, 0.0, 1.0)
	if safe_alpha <= 0.001:
		return 0.0
	var text: String = amount_text(amount)
	var text_width: float = font.get_string_size(
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size
	).x
	canvas.draw_string(
		font,
		baseline_left,
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size,
		Color(color.r, color.g, color.b, color.a * safe_alpha)
	)
	var radius: float = icon_radius(font_size)
	var icon_center := Vector2(
		baseline_left.x + text_width + gap(font_size) + radius,
		baseline_left.y - float(font_size) * ICON_CENTER_RISE_PER_FONT_PX
	)
	CommonStarpointVisualHost.draw_muhon_fallback(
		canvas,
		icon_center,
		radius,
		safe_alpha,
		ICON_GLOW,
		false,
		0.0
	)
	return text_width + gap(font_size) + radius * 2.0


# Aligns the glyph inside the lane [box_left.x, box_left.x + width] with the
# number's baseline at `box_left.y`.
static func draw_aligned(
	canvas: CanvasItem,
	font: Font,
	amount: int,
	box_left: Vector2,
	width: float,
	alignment: HorizontalAlignment,
	font_size: int,
	color: Color,
	alpha: float = 1.0
) -> float:
	var advance: float = measure(font, amount, font_size).x
	var start_x: float = box_left.x
	match alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			start_x = box_left.x + (width - advance) * 0.5
		HORIZONTAL_ALIGNMENT_RIGHT:
			start_x = box_left.x + width - advance
		_:
			pass
	return draw(canvas, font, amount, Vector2(start_x, box_left.y), font_size, color, alpha)


# Centres the whole glyph on `center`, shrinking the font toward
# `min_font_size` until it fits `max_width` (mirrors the renderers'
# `_draw_text_centered_fitted` baseline placement so the number lands where
# the old copy did).
static func draw_centered_fitted(
	canvas: CanvasItem,
	font: Font,
	amount: int,
	center: Vector2,
	font_size: int,
	color: Color,
	max_width: float,
	min_font_size: int = 10,
	alpha: float = 1.0
) -> Rect2:
	if canvas == null or font == null or max_width <= 0.0:
		return Rect2()
	var fitted: int = fit_font_size(font, amount, font_size, min_font_size, max_width)
	var size: Vector2 = measure(font, amount, fitted)
	var baseline := center - Vector2(size.x * 0.5, -size.y * 0.35)
	draw(canvas, font, amount, baseline, fitted, color, alpha)
	return Rect2(
		Vector2(baseline.x, baseline.y - font.get_ascent(fitted)),
		Vector2(size.x, font.get_height(fitted))
	)

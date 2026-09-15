extends RefCounted

const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

# FB23-D1: one cached v1 chrome and one geometry owner for all sustained timers.
const Stack := preload("res://scripts/hud/horizontal_timer_gauge_stack.gd")
const Geometry := preload("res://scripts/hud/sustained_timer_gauge_geometry.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const RenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const DURATION_GAUGE_FRAME_PATH := "res://assets/ui/hud/active_item_duration_gauge_frame_imagegen_v1.png"
const DURATION_GAUGE_STACK_ROW_SPAN := Stack.SUSTAINED_ROW_SPAN
const DURATION_GAUGE_FRAME_SOURCE_SIZE := Geometry.DURATION_GAUGE_FRAME_SOURCE_SIZE
const DURATION_GAUGE_FRAME_ALPHA_BOUNDS := Geometry.DURATION_GAUGE_FRAME_ALPHA_BOUNDS
const DURATION_GAUGE_FRAME_CHANNEL_RECT := Geometry.DURATION_GAUGE_FRAME_CHANNEL_RECT
const DURATION_GAUGE_FRAME_ICON_APERTURE_RECT := Geometry.DURATION_GAUGE_FRAME_ICON_APERTURE_RECT
const DURATION_GAUGE_FRAME_BAR_SOURCE_RECT := Geometry.DURATION_GAUGE_FRAME_BAR_SOURCE_RECT
const DURATION_GAUGE_FRAME_COLLAR_SOURCE_RECT := Geometry.DURATION_GAUGE_FRAME_COLLAR_SOURCE_RECT
const DURATION_GAUGE_ICON_APERTURE_HEIGHT := 22.0
const DURATION_GAUGE_ICON_DRAW_SIZE := 18.0
const DURATION_GAUGE_CHANNEL_BACKGROUND := Color(0.025, 0.018, 0.012, 0.90)
const PALETTES := {
	&"gold": Color(1.0, 0.84, 0.22, 0.98),
	&"violet": Color(0.58, 0.31, 1.0, 0.98),
	&"red": Color(1.0, 0.32, 0.18, 0.98),
	&"cyan": Color(0.39, 0.78, 1.0, 0.98),
	&"jade": Color(0.26, 1.0, 0.57, 0.98),
	&"pink": Color(0.95, 0.50, 1.0, 0.98),
}
static var frame_texture: Texture2D
static var _glow_texture: Texture2D
static var _prewarm_attempted := false
static var prewarm_load_count := 0
static var receipts_enabled := false
static var receipts: Dictionary = {}


static func prewarm() -> void:
	if _prewarm_attempted:
		return
	_prewarm_attempted = true
	prewarm_load_count += 1
	frame_texture = ProjectResourceLoader.load_imported_texture(DURATION_GAUGE_FRAME_PATH)
	_glow_texture = ImpactFlareTextureCache.get_glow_texture()
	if frame_texture != null:
		frame_texture.get_size()


static func is_reduced_lod() -> bool:
	return RenderQuality.is_fps_cap_lod_active()


static func claim_stack_index(timer_stack: Object, key: String, fallback_index: int = 0) -> int:
	if timer_stack != null and timer_stack.has_method("claim_rows"):
		return maxi(0, int(timer_stack.claim_rows(key, true, Stack.SUSTAINED_ROW_SPAN)))
	if timer_stack != null and timer_stack.has_method("claim"):
		return maxi(0, int(timer_stack.claim(key, true))) * Stack.SUSTAINED_ROW_SPAN
	return fallback_index


static func get_timer_bar_position(row: int, field_width: float = 760.0) -> Vector2:
	return Stack.get_timer_bar_position(row, field_width)


static func get_fill_rect(row: int, ratio: float, field_width: float = 760.0) -> Rect2:
	var channel := Rect2(get_timer_bar_position(row, field_width), Stack.TIMER_BAR_SIZE)
	return Rect2(channel.position + Vector2(2.0, 2.0),
		Vector2((channel.size.x - 4.0) * clampf(ratio, 0.0, 1.0), channel.size.y - 4.0))


# icon is a warmed Texture2D or a callback(canvas, center, size) returning its draw count.
# Receipts allocate only in explicit QA mode, never in the production frame loop.
static func draw(canvas: CanvasItem, row: int, ratio: float, icon: Variant,
	label: String, palette_key: StringName, reduced_lod: bool, route: StringName) -> void:
	if canvas == null:
		return
	var field_width := PlayfieldWidthPolicy.get_width(canvas)
	var channel := Rect2(get_timer_bar_position(row, field_width), Stack.TIMER_BAR_SIZE)
	var fill := get_fill_rect(row, ratio, field_width)
	var color: Color = PALETTES.get(palette_key, PALETTES[&"gold"])
	var draw_ops := 1
	canvas.draw_rect(channel, DURATION_GAUGE_CHANNEL_BACKGROUND)
	if fill.has_area():
		canvas.draw_rect(fill, color)
		canvas.draw_rect(Rect2(fill.position, Vector2(fill.size.x, 2.0)), color.lightened(0.40))
		draw_ops += 2
	var chrome_draws := draw_chrome(canvas, channel)
	draw_ops += chrome_draws
	var center := get_duration_gauge_icon_center(channel)
	var glow_draws := 0
	var icon_draws := 0
	if icon is Texture2D or (icon is Callable and icon.is_valid()):
		if not reduced_lod and _glow_texture != null:
			canvas.draw_texture_rect(_glow_texture, Rect2(center - Vector2(14.0, 14.0), Vector2(28.0, 28.0)),
				false, Color(color.r, color.g, color.b, 0.18))
			glow_draws = 1
		if icon is Texture2D:
			canvas.draw_texture_rect(icon, Rect2(center - Vector2.ONE * DURATION_GAUGE_ICON_DRAW_SIZE * 0.5,
				Vector2.ONE * DURATION_GAUGE_ICON_DRAW_SIZE), false)
			icon_draws = 1
		else:
			icon_draws = int(icon.call(canvas, center, DURATION_GAUGE_ICON_DRAW_SIZE))
	draw_ops += glow_draws + icon_draws
	var font := ThemeDB.fallback_font
	var font_size := 10
	var drawn_label := label
	var label_width := 0.0
	var available_width := channel.size.x - 12.0
	if not label.is_empty() and font != null:
		label_width = font.get_string_size(drawn_label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		while label_width > available_width and font_size > 7:
			font_size -= 1
			label_width = font.get_string_size(drawn_label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		while label_width > available_width and drawn_label.length() > 1:
			drawn_label = drawn_label.left(drawn_label.length() - 2) + "…"
			label_width = font.get_string_size(drawn_label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		# Hangul ink at size 10 spans ~9px above the baseline with almost no descender; a baseline
		# at +9 pushed glyph tops onto the chrome's inner gold border. +10.5 centers the ink in the 12px channel.
		canvas.draw_string(font, channel.position + Vector2(6.0, channel.size.y - 1.5),
			drawn_label, HORIZONTAL_ALIGNMENT_LEFT, available_width, font_size, Color(1.0, 0.96, 0.85))
		draw_ops += 1
	if receipts_enabled:
		receipts[route] = {"row": row, "ratio": clampf(ratio, 0.0, 1.0), "fill_rect": fill,
			"channel": channel, "chrome_draws": chrome_draws, "glow_draws": glow_draws,
			"icon_draws": icon_draws, "draw_ops": draw_ops, "reduced_lod": reduced_lod,
			"label": drawn_label, "source_label": label, "label_width": label_width,
			"label_available_width": available_width, "font_size": font_size}


static func draw_chrome(canvas: CanvasItem, channel: Rect2) -> int:
	if frame_texture == null:
		return 0
	canvas.draw_texture_rect_region(frame_texture, get_duration_gauge_bar_destination(channel),
		DURATION_GAUGE_FRAME_BAR_SOURCE_RECT, Color.WHITE, false, true)
	canvas.draw_texture_rect_region(frame_texture, get_duration_gauge_collar_destination(channel),
		DURATION_GAUGE_FRAME_COLLAR_SOURCE_RECT, Color.WHITE, false, true)
	return 2


static func get_duration_gauge_chrome_layout(frame_rect: Rect2) -> Dictionary:
	var bar_destination: Rect2 = get_duration_gauge_bar_destination(frame_rect)
	var collar_destination: Rect2 = get_duration_gauge_collar_destination(frame_rect)
	return {
		"bar_destination": bar_destination,
		"bar_source": DURATION_GAUGE_FRAME_BAR_SOURCE_RECT,
		"bounds": bar_destination.merge(collar_destination),
		"channel_destination": frame_rect,
		"collar_destination": collar_destination,
		"collar_source": DURATION_GAUGE_FRAME_COLLAR_SOURCE_RECT,
		"icon_center": get_duration_gauge_icon_center(frame_rect),
	}


static func get_duration_gauge_bar_destination(frame_rect: Rect2) -> Rect2:
	var channel_scale := Vector2(
		frame_rect.size.x / DURATION_GAUGE_FRAME_CHANNEL_RECT.size.x,
		frame_rect.size.y / DURATION_GAUGE_FRAME_CHANNEL_RECT.size.y
	)
	return Rect2(
		frame_rect.position - Vector2(
			(DURATION_GAUGE_FRAME_CHANNEL_RECT.position.x - DURATION_GAUGE_FRAME_BAR_SOURCE_RECT.position.x) * channel_scale.x,
			(DURATION_GAUGE_FRAME_CHANNEL_RECT.position.y - DURATION_GAUGE_FRAME_BAR_SOURCE_RECT.position.y) * channel_scale.y
		),
		DURATION_GAUGE_FRAME_BAR_SOURCE_RECT.size * channel_scale
	)


static func get_duration_gauge_icon_center(frame_rect: Rect2) -> Vector2:
	var channel_scale := Vector2(
		frame_rect.size.x / DURATION_GAUGE_FRAME_CHANNEL_RECT.size.x,
		frame_rect.size.y / DURATION_GAUGE_FRAME_CHANNEL_RECT.size.y
	)
	return frame_rect.get_center() + Vector2(
		(DURATION_GAUGE_FRAME_ICON_APERTURE_RECT.get_center().x - DURATION_GAUGE_FRAME_CHANNEL_RECT.get_center().x) * channel_scale.x,
		(DURATION_GAUGE_FRAME_ICON_APERTURE_RECT.get_center().y - DURATION_GAUGE_FRAME_CHANNEL_RECT.get_center().y) * channel_scale.y
	)


static func get_duration_gauge_collar_destination(frame_rect: Rect2) -> Rect2:
	var icon_center: Vector2 = get_duration_gauge_icon_center(frame_rect)
	var collar_scale: float = (
		DURATION_GAUGE_ICON_APERTURE_HEIGHT
		/ DURATION_GAUGE_FRAME_ICON_APERTURE_RECT.size.y
	)
	return Rect2(
		icon_center - (
			DURATION_GAUGE_FRAME_ICON_APERTURE_RECT.get_center()
			- DURATION_GAUGE_FRAME_COLLAR_SOURCE_RECT.position
		) * collar_scale,
		DURATION_GAUGE_FRAME_COLLAR_SOURCE_RECT.size * collar_scale
	)


static func get_duration_gauge_chrome_bounds(frame_rect: Rect2) -> Rect2:
	return get_duration_gauge_bar_destination(frame_rect).merge(
		get_duration_gauge_collar_destination(frame_rect)
	)

extends RefCounted

const INK := Color("171713")
const NIGHT := Color("09111b")
const NIGHT_SOFT := Color("152536")
const HANJI := Color("eadfbf")
const HANJI_DEEP := Color("c7b98e")
const AGED_GOLD := Color("b99348")
const CINNABAR := Color("8e2f2a")

const CHROME_ASSET_PANEL := "panel"
const CHROME_ASSET_NAMEPLATE := "nameplate"
const CHROME_ASSET_ADVANCE_MARKER := "advance_marker"

# The measured base-resolution inner window is about 20px high after the
# 768x304 bitmap is mapped into its 224x58 chrome destination.
const NAMEPLATE_REFERENCE_HEIGHT := 20.223684
const NAMEPLATE_HORIZONTAL_PADDING := 2.0
const NAMEPLATE_VERTICAL_PADDING := 1.0
const NAMEPLATE_BASE_FONT_SIZE := 22
const NAMEPLATE_MIN_FONT_SIZE := 9
# UI-009 base-resolution contract: the measured inner content window guarantees
# up to fourteen Korean glyphs, shrinking before any draw reaches its border.
const NAMEPLATE_SAFE_KOREAN_GLYPH_COUNT := 14


static func build_lod_contract(static_hud_lod: bool) -> Dictionary:
	return {
		"mode": "static" if static_hud_lod else "full",
		"panel_shadow_layers": 1 if static_hud_lod else 3,
		"portrait_aura_layers": 1 if static_hud_lod else 4,
		"ambient_mote_count": 0 if static_hud_lod else 9,
	}


static func build_nameplate_text_layout(
	model: Dictionary,
	font: Font = null
) -> Dictionary:
	var nameplate: Rect2 = model.get(
		"nameplate_content_rect",
		model.get("nameplate_rect", Rect2())
	)
	var copy := str(model.get("speaker_name", "")).strip_edges()
	if copy.is_empty() or not nameplate.has_area():
		return {"enabled": false}
	var safe_font := font if font != null else ThemeDB.fallback_font
	var scale_value := maxf(0.01, nameplate.size.y / NAMEPLATE_REFERENCE_HEIGHT)
	var padding := Vector2(
		NAMEPLATE_HORIZONTAL_PADDING * scale_value,
		NAMEPLATE_VERTICAL_PADDING * scale_value
	)
	var available_rect := Rect2(
		nameplate.position + padding,
		Vector2(
			maxf(1.0, nameplate.size.x - padding.x * 2.0),
			maxf(1.0, nameplate.size.y - padding.y * 2.0)
		)
	)
	var font_size := maxi(1, int(round(float(NAMEPLATE_BASE_FONT_SIZE) * scale_value)))
	var min_font_size := maxi(1, int(round(float(NAMEPLATE_MIN_FONT_SIZE) * scale_value)))
	var text_width := 0.0
	var ascent := 0.0
	var descent := 0.0
	while font_size >= min_font_size:
		text_width = safe_font.get_string_size(
			copy,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			font_size
		).x
		ascent = safe_font.get_ascent(font_size)
		descent = safe_font.get_descent(font_size)
		if (
			text_width <= available_rect.size.x
			and ascent + descent <= available_rect.size.y
		):
			break
		font_size -= 1
	font_size = maxi(min_font_size, font_size)
	text_width = safe_font.get_string_size(
		copy,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size
	).x
	ascent = safe_font.get_ascent(font_size)
	descent = safe_font.get_descent(font_size)
	var glyph_size := Vector2(text_width, ascent + descent)
	var glyph_rect := Rect2(
		Vector2(
			available_rect.position.x + (available_rect.size.x - glyph_size.x) * 0.5,
			available_rect.position.y + (available_rect.size.y - glyph_size.y) * 0.5
		),
		glyph_size
	)
	return {
		"enabled": true,
		"text": copy,
		"font_size": font_size,
		"available_rect": available_rect,
		"content_rect": nameplate,
		"glyph_rect": glyph_rect,
		"baseline": Vector2(available_rect.position.x, glyph_rect.position.y + ascent),
		"draw_width": available_rect.size.x,
		"ascent": ascent,
		"descent": descent,
		"fits": available_rect.grow(0.01).encloses(glyph_rect),
		"safe_korean_glyph_count": NAMEPLATE_SAFE_KOREAN_GLYPH_COUNT,
	}


static func draw(
	canvas: CanvasItem,
	model: Dictionary,
	static_hud_lod: bool = false,
	scene_bitmap_ready: bool = false,
	chrome_asset_bundle: Dictionary = {},
	body_text_color: Color = Color("fff8e2"),
	portrait_already_drawn: bool = false
) -> Dictionary:
	var receipt := {
		"render_mode": "none",
		"bundle_ready": false,
		"panel_bitmap_draw_count": 0,
		"nameplate_bitmap_draw_count": 0,
		"advance_marker_bitmap_draw_count": 0,
		"procedural_chrome_draw_count": 0,
		"procedural_prompt_draw_count": 0,
	}
	if canvas == null or not bool(model.get("enabled", false)):
		return receipt
	var lod := build_lod_contract(static_hud_lod)
	# The approved dialogue-scene bitmap already owns both the elder and the
	# moonlit background. Keep this procedure only as the resource-failure leg;
	# drawing it over the bitmap would duplicate the character silhouette.
	# A scripted-event shadow also owns its portrait without a scene bitmap.
	if not scene_bitmap_ready and not portrait_already_drawn:
		_draw_portrait(
			canvas,
			model.get("npc_portrait_rect", Rect2()),
			int(lod.get("portrait_aura_layers", 1)),
			int(lod.get("ambient_mote_count", 0))
		)
	var bitmap_bundle_ready := is_chrome_bundle_ready(chrome_asset_bundle)
	var bitmap_textures: Dictionary = {}
	var bitmap_textures_value: Variant = chrome_asset_bundle.get("textures", {})
	if bitmap_textures_value is Dictionary:
		bitmap_textures = bitmap_textures_value as Dictionary
	receipt["bundle_ready"] = bitmap_bundle_ready
	if bitmap_bundle_ready:
		receipt["render_mode"] = "bitmap"
		var dialogue_rect: Rect2 = model.get("dialogue_box_rect", Rect2())
		if dialogue_rect.has_area():
			canvas.draw_texture_rect(
				bitmap_textures.get(CHROME_ASSET_PANEL, null) as Texture2D,
				dialogue_rect,
				false,
				Color.WHITE
			)
			receipt["panel_bitmap_draw_count"] = 1
		var live_nameplate_rect: Rect2 = model.get("nameplate_rect", Rect2())
		var nameplate_chrome_rect: Rect2 = model.get(
			"nameplate_chrome_rect",
			Rect2()
		)
		if live_nameplate_rect.has_area() and nameplate_chrome_rect.has_area():
			canvas.draw_texture_rect(
				bitmap_textures.get(CHROME_ASSET_NAMEPLATE, null) as Texture2D,
				nameplate_chrome_rect,
				false,
				Color.WHITE
			)
			receipt["nameplate_bitmap_draw_count"] = 1
	else:
		receipt["render_mode"] = "procedural_fallback"
		_draw_dialogue_chrome(
			canvas,
			model.get("dialogue_box_rect", Rect2()),
			model.get("nameplate_rect", Rect2()),
			int(lod.get("panel_shadow_layers", 1))
		)
		if _variant_rect_has_area(model.get("dialogue_box_rect", Rect2())):
			receipt["procedural_chrome_draw_count"] = 1
	_draw_copy(canvas, model, not bitmap_bundle_ready, body_text_color)
	if not bool(model.get("typing", false)):
		if bitmap_bundle_ready:
			var marker_rect: Rect2 = model.get(
				"advance_marker_chrome_rect",
				Rect2()
			)
			if marker_rect.has_area():
				canvas.draw_texture_rect(
					bitmap_textures.get(CHROME_ASSET_ADVANCE_MARKER, null) as Texture2D,
					marker_rect,
					false,
					Color.WHITE
				)
				receipt["advance_marker_bitmap_draw_count"] = 1
		elif _variant_rect_has_area(model.get("continue_prompt_rect", Rect2())):
			receipt["procedural_prompt_draw_count"] = 1
	return receipt


static func is_chrome_bundle_ready(chrome_asset_bundle: Dictionary) -> bool:
	if not bool(chrome_asset_bundle.get("ready", false)):
		return false
	var textures_value: Variant = chrome_asset_bundle.get("textures", {})
	if not (textures_value is Dictionary):
		return false
	var textures := textures_value as Dictionary
	return (
		textures.get(CHROME_ASSET_PANEL, null) is Texture2D
		and textures.get(CHROME_ASSET_NAMEPLATE, null) is Texture2D
		and textures.get(CHROME_ASSET_ADVANCE_MARKER, null) is Texture2D
	)


static func _variant_rect_has_area(rect_value: Variant) -> bool:
	return rect_value is Rect2 and (rect_value as Rect2).has_area()


static func _draw_portrait(
	canvas: CanvasItem,
	rect_value: Variant,
	aura_layers: int,
	ambient_mote_count: int
) -> void:
	if not (rect_value is Rect2) or not (rect_value as Rect2).has_area():
		return
	var rect := rect_value as Rect2
	var scale_value := rect.size.y / 466.0
	var center := rect.position + Vector2(rect.size.x * 0.46, rect.size.y * 0.50)
	for layer_index in range(aura_layers, 0, -1):
		canvas.draw_circle(
			center + Vector2(0.0, rect.size.y * 0.08),
			(94.0 + float(layer_index) * 15.0) * scale_value,
			Color(0.78, 0.70, 0.46, 0.025 + float(layer_index) * 0.018)
		)
	for mote_index in range(ambient_mote_count):
		var mote := rect.position + Vector2(
			fposmod(float(mote_index * 83 + 29), rect.size.x),
			fposmod(float(mote_index * 47 + 61), rect.size.y * 0.72)
		)
		canvas.draw_circle(mote, (1.3 + float(mote_index % 3)) * scale_value, Color(0.90, 0.82, 0.58, 0.24))
	var robe := PackedVector2Array([
		center + Vector2(-146.0, 218.0) * scale_value,
		center + Vector2(-86.0, 42.0) * scale_value,
		center + Vector2(-38.0, -5.0) * scale_value,
		center + Vector2(38.0, -5.0) * scale_value,
		center + Vector2(88.0, 46.0) * scale_value,
		center + Vector2(146.0, 218.0) * scale_value,
	])
	canvas.draw_colored_polygon(robe, Color("26323b"))
	canvas.draw_polyline(robe, Color(AGED_GOLD, 0.78), 2.2 * scale_value)
	canvas.draw_line(
		center + Vector2(-82.0, 38.0) * scale_value,
		center + Vector2(-120.0, 230.0) * scale_value,
		Color("79552d"),
		8.0 * scale_value
	)
	var head := center + Vector2(0.0, -64.0) * scale_value
	canvas.draw_circle(head, 49.0 * scale_value, Color("c9a97c"))
	canvas.draw_arc(head - Vector2(0.0, 3.0) * scale_value, 51.0 * scale_value, PI, TAU, 28, Color("e7e0ca"), 12.0 * scale_value)
	canvas.draw_arc(head + Vector2(0.0, 16.0) * scale_value, 34.0 * scale_value, 0.12, PI - 0.12, 24, Color("e9e2cb"), 5.0 * scale_value)
	canvas.draw_line(head + Vector2(-19.0, -2.0) * scale_value, head + Vector2(-5.0, 0.0) * scale_value, INK, 2.4 * scale_value)
	canvas.draw_line(head + Vector2(5.0, 0.0) * scale_value, head + Vector2(19.0, -2.0) * scale_value, INK, 2.4 * scale_value)


static func _draw_dialogue_chrome(
	canvas: CanvasItem,
	dialogue_rect_value: Variant,
	nameplate_rect_value: Variant,
	shadow_layers: int
) -> void:
	if not (dialogue_rect_value is Rect2) or not (dialogue_rect_value as Rect2).has_area():
		return
	var rect := dialogue_rect_value as Rect2
	var scale_value := rect.size.x / 664.0
	for shadow_index in range(shadow_layers, 0, -1):
		canvas.draw_rect(
			rect.grow(float(shadow_index) * 5.0 * scale_value),
			Color(0.0, 0.0, 0.0, 0.10 + float(shadow_index) * 0.06),
			false,
			4.0 * scale_value
		)
	canvas.draw_rect(rect, Color(NIGHT, 0.96), true)
	canvas.draw_rect(rect.grow(-5.0 * scale_value), Color(NIGHT_SOFT, 0.96), true)
	canvas.draw_rect(rect, AGED_GOLD, false, 3.0 * scale_value)
	canvas.draw_rect(rect.grow(-8.0 * scale_value), Color(HANJI_DEEP, 0.62), false, 1.0 * scale_value)
	for corner in [
		rect.position + Vector2(14.0, 14.0) * scale_value,
		Vector2(rect.end.x - 14.0 * scale_value, rect.position.y + 14.0 * scale_value),
		Vector2(rect.position.x + 14.0 * scale_value, rect.end.y - 14.0 * scale_value),
		rect.end - Vector2(14.0, 14.0) * scale_value,
	]:
		canvas.draw_circle(corner, 4.5 * scale_value, CINNABAR)
	if nameplate_rect_value is Rect2 and (nameplate_rect_value as Rect2).has_area():
		var nameplate := nameplate_rect_value as Rect2
		canvas.draw_rect(nameplate, Color("101922"), true)
		canvas.draw_rect(nameplate, AGED_GOLD, false, 2.0 * scale_value)
		canvas.draw_line(
			Vector2(nameplate.position.x + 12.0 * scale_value, nameplate.end.y - 7.0 * scale_value),
			Vector2(nameplate.end.x - 12.0 * scale_value, nameplate.end.y - 7.0 * scale_value),
			CINNABAR,
			2.0 * scale_value
		)


static func _draw_copy(
	canvas: CanvasItem,
	model: Dictionary,
	draw_procedural_prompt: bool,
	body_text_color: Color
) -> void:
	var font := ThemeDB.fallback_font
	var nameplate: Rect2 = model.get("nameplate_rect", Rect2())
	var body_rect: Rect2 = model.get("body_text_rect", Rect2())
	var prompt_rect: Rect2 = model.get("continue_prompt_rect", Rect2())
	var scale_value := maxf(0.5, body_rect.size.x / 608.0)
	var nameplate_layout := build_nameplate_text_layout(model, font)
	if bool(nameplate_layout.get("enabled", false)):
		canvas.draw_string(
			font,
			nameplate_layout.get("baseline", nameplate.position),
			str(nameplate_layout.get("text", "")),
			HORIZONTAL_ALIGNMENT_CENTER,
			float(nameplate_layout.get("draw_width", nameplate.size.x)),
			int(nameplate_layout.get("font_size", NAMEPLATE_BASE_FONT_SIZE)),
			Color("f5e9bd")
		)
	_draw_wrapped_text(
		canvas,
		str(model.get("visible_text", "")),
		body_rect,
		maxi(14, int(round(21.0 * scale_value))),
		body_text_color,
		3
	)
	if draw_procedural_prompt and not bool(model.get("typing", false)):
		canvas.draw_string(
			font,
			prompt_rect.position + Vector2(0.0, prompt_rect.size.y * 0.74),
			"▼",
			HORIZONTAL_ALIGNMENT_CENTER,
			prompt_rect.size.x,
			maxi(11, int(round(15.0 * scale_value))),
			Color("d8c77f")
		)


static func _draw_wrapped_text(
	canvas: CanvasItem,
	text_value: String,
	rect: Rect2,
	font_size: int,
	color: Color,
	max_lines: int
) -> void:
	if text_value.is_empty() or not rect.has_area():
		return
	var font := ThemeDB.fallback_font
	var lines: Array[String] = []
	var current := ""
	for word_value in text_value.split(" ", false):
		var word := str(word_value)
		var candidate := word if current.is_empty() else "%s %s" % [current, word]
		if (
			not current.is_empty()
			and font.get_string_size(
				candidate,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				font_size
			).x > rect.size.x
		):
			lines.append(current)
			current = word
		else:
			current = candidate
	if not current.is_empty():
		lines.append(current)
	if lines.size() > max_lines:
		lines.resize(max_lines)
	var line_height := float(font_size) * 1.35
	for line_index in range(lines.size()):
		canvas.draw_string(
			font,
			Vector2(
				rect.position.x,
				rect.position.y + float(font_size) + float(line_index) * line_height
			),
			lines[line_index],
			HORIZONTAL_ALIGNMENT_LEFT,
			rect.size.x,
			font_size,
			color
		)

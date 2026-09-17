extends RefCounted

const MuhonCostGlyph := preload("res://scripts/hud/muhon_cost_glyph.gd")

# Owns bounded text measurement/fitting caches and the prepared fonts.
# Card and panel presenters share this instance through the overlay facade.

const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const TEXT_FIT_CACHE_LIMIT := 160

const TEXT_SIZE_CACHE_LIMIT := 160

var _fallback_font: Font = null

var _tower_node_compact_font: FontVariation = null

var _tower_node_compact_font_base: Font = null

var _tower_node_compact_font_spacing := -1

var _text_fit_cache: Dictionary = {}

var _text_size_cache: Dictionary = {}

var _text_cache_font_id := 0


func _wrap_text_px(text: String, font_size: int, max_px: float, max_lines: int) -> Array:
	return _wrap_text_px_with_budget(text, font_size, max_px, max_lines).get("lines", [])


func _wrap_text_px_with_budget(
	text: String,
	font_size: int,
	max_px: float,
	max_lines: int,
	font_override: Font = null
) -> Dictionary:
	var font: Font = font_override if font_override != null else _get_font()
	if font == null or text == "" or max_lines <= 0 or max_px <= 4.0:
		return _empty_wrap_result()
	var source_lines: Array = _wrap_text_px_all(font, text, font_size, max_px)
	var appended_lines: Array = source_lines.slice(0, mini(max_lines, source_lines.size()))
	var discarded_line_count: int = maxi(0, source_lines.size() - appended_lines.size())
	var discarded_character_count := 0
	if discarded_line_count > 0:
		for line_index in range(appended_lines.size(), source_lines.size()):
			discarded_character_count += str(source_lines[line_index]).length()
		if not appended_lines.is_empty():
			var unclipped_last := str(appended_lines[appended_lines.size() - 1])
			var clipped_last := _append_clip_ellipsis(font, unclipped_last, font_size, max_px)
			discarded_character_count += maxi(0, unclipped_last.length() - maxi(0, clipped_last.length() - 3))
			appended_lines[appended_lines.size() - 1] = clipped_last
	return {
		"lines": appended_lines,
		"source_line_count": source_lines.size(),
		"appended_line_count": appended_lines.size(),
		"discarded_line_count": discarded_line_count,
		"discarded_character_count": discarded_character_count,
	}


func _empty_wrap_result() -> Dictionary:
	return {
		"lines": [],
		"source_line_count": 0,
		"appended_line_count": 0,
		"discarded_line_count": 0,
		"discarded_character_count": 0,
	}


func _wrap_text_px_all(font: Font, text: String, font_size: int, max_px: float) -> Array:
	var lines: Array = []
	var normalized_text := text.replace("\r\n", "\n").replace("\r", "\n")
	for paragraph_value in normalized_text.split("\n", true):
		var paragraph := str(paragraph_value)
		if paragraph == "":
			lines.append("")
			continue
		lines.append_array(_wrap_text_px_paragraph(font, paragraph, font_size, max_px))
	return lines


func _wrap_text_px_paragraph(font: Font, text: String, font_size: int, max_px: float) -> Array:
	var lines: Array = []
	var current := ""
	for word in text.split(" ", false):
		# A single token wider than the column -- a long word, or a space-less CJK run
		# (Korean/Japanese/Chinese text often has no break spaces at all) -- must be split
		# at the character level, or it overflows the card. Flush the pending line first.
		if _get_text_size(font, word, font_size).x > max_px:
			if current != "":
				lines.append(current)
				current = ""
			for ch in word:
				if current != "" and _get_text_size(font, current + ch, font_size).x > max_px:
					lines.append(current)
					current = ch
				else:
					current += ch
			continue
		var trial: String = word if current == "" else current + " " + word
		if current != "" and _get_text_size(font, trial, font_size).x > max_px:
			lines.append(current)
			current = word
		else:
			current = trial
	if current != "":
		lines.append(current)
	return lines


func _append_clip_ellipsis(font: Font, line: String, font_size: int, max_px: float) -> String:
	var suffix := "..."
	var trimmed := line.strip_edges(false, true)
	while trimmed != "" and _get_text_size(font, trimmed + suffix, font_size).x > max_px:
		trimmed = trimmed.substr(0, trimmed.length() - 1).strip_edges(false, true)
	if trimmed == "":
		return suffix
	return trimmed + suffix


func _wrap_text(text: String, max_chars: int, max_lines: int) -> Array:
	var lines: Array = []
	var remaining := text.strip_edges()
	while remaining.length() > max_chars and lines.size() < max_lines:
		lines.append(remaining.substr(0, max_chars))
		remaining = remaining.substr(max_chars).strip_edges()
	if remaining != "" and lines.size() < max_lines:
		lines.append(remaining)
	return lines


func _draw_text(canvas: CanvasItem, text: String, baseline: Vector2, font_size: int, color: Color) -> void:
	text = LanguageSettings.translate_text(text)
	var font: Font = _get_font()
	if font == null or text == "":
		return
	canvas.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _draw_text_fitted(
	canvas: CanvasItem,
	text: String,
	baseline: Vector2,
	font_size: int,
	color: Color,
	max_width: float,
	min_font_size: int = 10,
	font_override: Font = null
) -> void:
	text = LanguageSettings.translate_text(text)
	var font: Font = font_override if font_override != null else _get_font()
	if font == null or text == "" or max_width <= 0.0:
		return
	var fit: Dictionary = _get_fitted_text(font, text, font_size, min_font_size, max_width)
	var fitted_text: String = str(fit.get("text", ""))
	var fitted_size: int = int(fit.get("font_size", font_size))
	if fitted_text == "":
		return
	canvas.draw_string(font, baseline, fitted_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fitted_size, color)


func _draw_text_centered_fitted(
	canvas: CanvasItem,
	text: String,
	center: Vector2,
	font_size: int,
	color: Color,
	max_width: float,
	min_font_size: int = 10
) -> void:
	var draw_layout := _centered_fitted_text_layout(
		text,
		center,
		font_size,
		max_width,
		min_font_size
	)
	if draw_layout.is_empty():
		return
	var font: Font = draw_layout.get("font", null)
	canvas.draw_string(
		font,
		draw_layout.get("baseline", center),
		str(draw_layout.get("text", "")),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		int(draw_layout.get("font_size", font_size)),
		color
	)


func _centered_fitted_text_bounds(
	text: String,
	center: Vector2,
	font_size: int,
	max_width: float,
	min_font_size: int = 10
) -> Rect2:
	return _get_rect2(_centered_fitted_text_layout(
		text,
		center,
		font_size,
		max_width,
		min_font_size
	).get("bounds", Rect2()))


func _centered_fitted_text_layout(
	text: String,
	center: Vector2,
	font_size: int,
	max_width: float,
	min_font_size: int
) -> Dictionary:
	text = LanguageSettings.translate_text(text)
	var font: Font = _get_font()
	if font == null or text == "" or max_width <= 0.0:
		return {}
	var fit: Dictionary = _get_fitted_text(font, text, font_size, min_font_size, max_width)
	var fitted_text: String = str(fit.get("text", ""))
	var fitted_size: int = int(fit.get("font_size", font_size))
	if fitted_text.is_empty():
		return {}
	var measured: Vector2 = _get_text_size(font, fitted_text, fitted_size)
	var baseline := center - Vector2(measured.x * 0.5, -measured.y * 0.35)
	return {
		"font": font,
		"text": fitted_text,
		"font_size": fitted_size,
		"baseline": baseline,
		"bounds": Rect2(
			Vector2(baseline.x, baseline.y - font.get_ascent(fitted_size)),
			Vector2(measured.x, font.get_height(fitted_size))
		),
	}


func _draw_text_right(canvas: CanvasItem, text: String, right_baseline: Vector2, font_size: int, color: Color) -> void:
	text = LanguageSettings.translate_text(text)
	var font: Font = _get_font()
	if font == null or text == "":
		return
	var measured: Vector2 = _get_text_size(font, text, font_size)
	canvas.draw_string(font, right_baseline - Vector2(measured.x, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _get_fitted_text(font: Font, text: String, font_size: int, min_font_size: int, max_width: float) -> Dictionary:
	var cache_key: String = "%d|%d|%d|%d|%s" % [
		font.get_instance_id(),
		font_size,
		min_font_size,
		int(ceil(max_width)),
		text,
	]
	if _text_fit_cache.has(cache_key):
		var cached_fit: Variant = _text_fit_cache[cache_key]
		if cached_fit is Dictionary:
			return cached_fit
	var fitted_size: int = font_size
	while fitted_size > min_font_size and _get_text_size(font, text, fitted_size).x > max_width:
		fitted_size -= 1
	var fitted_text: String = text
	if _get_text_size(font, fitted_text, fitted_size).x > max_width:
		fitted_text = _ellipsize_to_width(font, text, max_width, fitted_size)
	var fit := {
		"text": fitted_text,
		"font_size": fitted_size,
	}
	_store_limited_cache(_text_fit_cache, cache_key, fit, TEXT_FIT_CACHE_LIMIT)
	return fit


func _ellipsize_to_width(font: Font, text: String, max_width: float, font_size: int) -> String:
	var suffix := "..."
	if _get_text_size(font, suffix, font_size).x > max_width:
		return ""
	var output := text
	while output.length() > 0:
		var candidate := output + suffix
		if _get_text_size(font, candidate, font_size).x <= max_width:
			return candidate
		output = output.substr(0, output.length() - 1)
	return suffix


func _draw_text_centered(
	canvas: CanvasItem,
	text: String,
	center: Vector2,
	font_size: int,
	color: Color,
	font_override: Font = null
) -> void:
	text = LanguageSettings.translate_text(text)
	var font: Font = font_override if font_override != null else _get_font()
	if font == null or text == "":
		return
	var size: Vector2 = _get_text_size(font, text, font_size)
	canvas.draw_string(font, center - Vector2(size.x * 0.5, -size.y * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _prepare_text_caches() -> void:
	var font: Font = _get_font()
	var font_id := 0
	if font != null:
		font_id = font.get_instance_id()
	if _text_cache_font_id == font_id:
		return
	_text_cache_font_id = font_id
	_text_fit_cache.clear()
	_text_size_cache.clear()


func _get_tower_node_compact_font(compact_scale: float) -> Font:
	var base := _get_font()
	if base == null:
		return base
	# At the rail's 8-10px Korean size the fallback font can let adjacent
	# syllable boxes touch. Keep the adjustment scoped to compact tower cards;
	# wider cards and every other HUD surface retain the canonical font metrics.
	var spacing := maxi(1, int(round(compact_scale)))
	if (
		_tower_node_compact_font == null
		or _tower_node_compact_font_base != base
		or _tower_node_compact_font_spacing != spacing
	):
		var variation := FontVariation.new()
		variation.base_font = base
		variation.set_spacing(TextServer.SPACING_GLYPH, spacing)
		_tower_node_compact_font = variation
		_tower_node_compact_font_base = base
		_tower_node_compact_font_spacing = spacing
	return _tower_node_compact_font


func _get_text_size(font: Font, text: String, font_size: int) -> Vector2:
	var cache_key: String = "%d|%d|%s" % [font.get_instance_id(), font_size, text]
	if _text_size_cache.has(cache_key):
		var cached_size: Variant = _text_size_cache[cache_key]
		if cached_size is Vector2:
			return cached_size
	var size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	_store_limited_cache(_text_size_cache, cache_key, size, TEXT_SIZE_CACHE_LIMIT)
	return size


func _store_limited_cache(cache: Dictionary, key: String, value: Variant, limit: int) -> void:
	if limit <= 0:
		return
	if not cache.has(key) and cache.size() >= limit:
		var keys: Array = cache.keys()
		if not keys.is_empty():
			cache.erase(keys[0])
	cache[key] = value


func _get_font() -> Font:
	if _fallback_font == null:
		_fallback_font = ThemeDB.fallback_font
	return _fallback_font


func _get_rect2(value: Variant) -> Rect2:
	if value is Rect2:
		return value
	return Rect2()


func _draw_action_cost_centered_fitted(
	canvas: CanvasItem,
	action: Dictionary,
	center: Vector2,
	font_size: int,
	color: Color,
	max_width: float,
	min_font_size: int = 10
) -> void:
	var cost_muhon := int(action.get("cost_muhon", 0))
	if cost_muhon > 0:
		MuhonCostGlyph.draw_centered_fitted(
			canvas,
			_get_font(),
			cost_muhon,
			center,
			font_size,
			color,
			max_width,
			min_font_size
		)
		return
	_draw_text_centered_fitted(
		canvas,
		str(action.get("cost_text", "")),
		center,
		font_size,
		color,
		max_width,
		min_font_size
	)

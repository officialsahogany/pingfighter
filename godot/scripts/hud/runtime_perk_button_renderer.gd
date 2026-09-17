extends RefCounted

# Owns shared perk-button drawing, text-pair fitting and the existing prepared chrome drawer. Uses the common text cache.

const OverlayTextRenderer := preload("res://scripts/hud/runtime_perk_overlay_text_renderer.gd")

var _text: OverlayTextRenderer
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const HwangyeokUnifiedButtonDrawer := preload(
	"res://scripts/ui/hwangyeok_unified_button_drawer.gd"
)

var _hwangyeok_unified_button_drawer: Object = HwangyeokUnifiedButtonDrawer.new()


func _init(text: OverlayTextRenderer) -> void:
	_text = text


func _draw_tower_reward_modal_back_arrow(
	canvas: CanvasItem,
	rect: Rect2,
	hovered: bool = false,
	pressed: bool = false
) -> void:
	if not rect.has_area():
		return
	var center := rect.get_center() + (Vector2(0.0, 2.0) if pressed else Vector2.ZERO)
	var radius: float = minf(rect.size.x, rect.size.y) * (0.37 if pressed else 0.42)
	if hovered:
		canvas.draw_circle(center, radius + 7.0, Color(0.32, 0.86, 0.82, 0.15))
	canvas.draw_circle(center, radius, Color(16.0 / 255.0, 45.0 / 255.0, 52.0 / 255.0, 0.98) if hovered else Color(12.0 / 255.0, 22.0 / 255.0, 31.0 / 255.0, 0.97))
	canvas.draw_arc(center, radius, 0.0, TAU, 32, Color(1.0, 207.0 / 255.0, 96.0 / 255.0, 1.0 if hovered else 0.95), 3.0 if hovered else 2.0)
	var left := center - Vector2(radius * 0.50, 0.0)
	var right := center + Vector2(radius * 0.43, 0.0)
	canvas.draw_line(left, right, Color(1.0, 232.0 / 255.0, 177.0 / 255.0), 4.0)
	canvas.draw_line(left, center - Vector2(radius * 0.12, radius * 0.36), Color(1.0, 232.0 / 255.0, 177.0 / 255.0), 4.0)
	canvas.draw_line(left, center + Vector2(-radius * 0.12, radius * 0.36), Color(1.0, 232.0 / 255.0, 177.0 / 255.0), 4.0)


func _draw_tower_reward_modal_button(
	canvas: CanvasItem,
	rect: Rect2,
	label: String,
	enabled: bool,
	primary: bool,
	secondary: String = "",
	hovered: bool = false,
	pressed: bool = false,
	reduced_lod: bool = false
) -> void:
	draw_hwangyeok_unified_button(
		canvas,
		rect,
		label,
		enabled,
		primary,
		secondary,
		hovered,
		pressed,
		reduced_lod
	)


func draw_hwangyeok_unified_button(
	canvas: CanvasItem,
	rect: Rect2,
	label: String,
	enabled: bool,
	primary: bool,
	secondary: String = "",
	hovered: bool = false,
	pressed: bool = false,
	reduced_lod: bool = false
) -> Dictionary:
	if not rect.has_area():
		return {}
	var chrome_receipt: Dictionary = _hwangyeok_unified_button_drawer.draw_chrome(
		canvas,
		rect,
		enabled,
		primary,
		hovered,
		pressed,
		reduced_lod
	)
	var label_rect := _get_rect2(chrome_receipt.get("label_rect", Rect2()))
	if not label_rect.has_area():
		label_rect = Rect2(
			rect.position + Vector2(34.0, 7.0),
			Vector2(maxf(0.0, rect.size.x - 68.0), maxf(0.0, rect.size.y - 14.0))
		)
		if pressed and enabled:
			label_rect.position += Vector2(0.0, 2.0)
	var press_offset_y := label_rect.get_center().y - rect.get_center().y
	var label_font_size := clampi(int(round(rect.size.y * 0.31)), 13, 25)
	var label_min_font_size := 11
	var secondary_font_size := 0
	var secondary_min_font_size := 0
	var label_center := Vector2(label_rect.get_center().x, rect.get_center().y + press_offset_y)
	var secondary_center := label_center
	var two_line_vertical_gap := 0.0
	var label_max_width := maxf(20.0, label_rect.size.x)
	var label_fit: Dictionary = {}
	var secondary_fit: Dictionary = {}
	if not secondary.is_empty():
		# Fit and place both baselines from real font ascent/descent inside the
		# measured ornament-safe rect. At the 420x560 contract that rect is only
		# about 91x19, so full-hit-rect percentages can look separated while still
		# clipping the approved frame's safe center.
		label_font_size = clampi(int(round(rect.size.y * 0.27)), 10, 25)
		label_min_font_size = 7
		secondary_font_size = clampi(int(round(rect.size.y * 0.15)), 7, 14)
		secondary_min_font_size = 5
		var pair_fit := _fit_live_button_text_pair(
			label,
			secondary,
			label_font_size,
			label_min_font_size,
			secondary_font_size,
			secondary_min_font_size,
			label_max_width,
			label_rect.size.y
		)
		label_fit = _get_dict(pair_fit.get("label_fit", {}))
		secondary_fit = _get_dict(pair_fit.get("secondary_fit", {}))
		label_font_size = int(label_fit.get("font_size", label_font_size))
		secondary_font_size = int(secondary_fit.get(
			"font_size",
			secondary_font_size
		))
		var requested_gap := float(pair_fit.get("vertical_gap", 0.0))
		var label_line_height := _live_button_fit_line_height(label_fit)
		var secondary_line_height := _live_button_fit_line_height(secondary_fit)
		var block_height := label_line_height + requested_gap + secondary_line_height
		var block_top := label_rect.position.y + maxf(
			0.0,
			(label_rect.size.y - block_height) * 0.5
		)
		var label_baseline := block_top + float(label_fit.get("ascent", 0.0))
		var secondary_baseline := (
			block_top
			+ label_line_height
			+ requested_gap
			+ float(secondary_fit.get("ascent", 0.0))
		)
		label_center.y = label_baseline - float(label_fit.get(
			"measured_height",
			0.0
		)) * 0.35
		secondary_center = Vector2(
			label_rect.get_center().x,
			secondary_baseline - float(secondary_fit.get(
				"measured_height",
				0.0
			)) * 0.35
		)
	else:
		label_fit = _get_live_button_text_fit(
			label,
			label_font_size,
			label_min_font_size,
			label_max_width
		)
		label_font_size = int(label_fit.get("font_size", label_font_size))
	var label_draw_bounds := _live_button_text_draw_bounds(label_fit, label_center)
	var secondary_draw_bounds := Rect2()
	if not secondary.is_empty():
		secondary_draw_bounds = _live_button_text_draw_bounds(
			secondary_fit,
			secondary_center
		)
		two_line_vertical_gap = secondary_draw_bounds.position.y - label_draw_bounds.end.y
	_text._draw_text_centered_fitted(
		canvas,
		label,
		label_center,
		label_font_size,
		Color(247.0 / 255.0, 234.0 / 255.0, 198.0 / 255.0, 1.0 if enabled else 0.55),
		label_max_width,
		label_min_font_size
	)
	if not secondary.is_empty():
		_text._draw_text_centered_fitted(
			canvas,
			secondary,
			secondary_center,
			secondary_font_size,
			Color(230.0 / 255.0, 205.0 / 255.0, 143.0 / 255.0, 0.92),
			label_max_width,
			secondary_min_font_size
		)
	chrome_receipt["label"] = label
	chrome_receipt["secondary"] = secondary
	chrome_receipt["live_text"] = true
	chrome_receipt["label_center"] = label_center
	chrome_receipt["label_font_size"] = label_font_size
	chrome_receipt["secondary_center"] = secondary_center
	chrome_receipt["secondary_font_size"] = secondary_font_size
	chrome_receipt["label_fit"] = label_fit
	chrome_receipt["secondary_fit"] = secondary_fit
	chrome_receipt["label_max_width"] = label_max_width
	chrome_receipt["label_draw_bounds"] = label_draw_bounds
	chrome_receipt["secondary_draw_bounds"] = secondary_draw_bounds
	chrome_receipt["label_safe_vertical_contained"] = (
		label_rect.grow(0.01).encloses(label_draw_bounds)
		and (
			secondary.is_empty()
			or label_rect.grow(0.01).encloses(secondary_draw_bounds)
		)
	)
	chrome_receipt["two_line_vertical_gap"] = two_line_vertical_gap
	chrome_receipt["two_line_overlap_free"] = (
		secondary.is_empty() or two_line_vertical_gap >= -0.01
	)
	return chrome_receipt


func _get_live_button_text_fit(
	text: String,
	font_size: int,
	min_font_size: int,
	max_width: float
) -> Dictionary:
	var translated_text := LanguageSettings.translate_text(text)
	var font := _text._get_font()
	if font == null or translated_text.is_empty() or max_width <= 0.0:
		return {
			"source_text": text,
			"translated_text": translated_text,
			"text": "",
			"font_size": font_size,
			"width": 0.0,
			"measured_height": 0.0,
			"ascent": 0.0,
			"descent": 0.0,
			"max_width": max_width,
			"ellipsized": false,
		}
	var fit := _text._get_fitted_text(
		font,
		translated_text,
		font_size,
		min_font_size,
		max_width
	)
	var fitted_text := str(fit.get("text", ""))
	var fitted_font_size := int(fit.get("font_size", font_size))
	var measured_size := _text._get_text_size(font, fitted_text, fitted_font_size)
	return {
		"source_text": text,
		"translated_text": translated_text,
		"text": fitted_text,
		"font_size": fitted_font_size,
		"width": measured_size.x,
		"measured_height": measured_size.y,
		"ascent": font.get_ascent(fitted_font_size),
		"descent": font.get_descent(fitted_font_size),
		"max_width": max_width,
		"ellipsized": fitted_text != translated_text,
	}


func _fit_live_button_text_pair(
	label: String,
	secondary: String,
	label_font_size: int,
	label_min_font_size: int,
	secondary_font_size: int,
	secondary_min_font_size: int,
	max_width: float,
	max_height: float
) -> Dictionary:
	var requested_label_size := label_font_size
	var requested_secondary_size := secondary_font_size
	var vertical_gap := minf(2.0, maxf(1.0, max_height * 0.08))
	var label_fit: Dictionary = {}
	var secondary_fit: Dictionary = {}
	for _attempt in range(32):
		label_fit = _get_live_button_text_fit(
			label,
			requested_label_size,
			label_min_font_size,
			max_width
		)
		secondary_fit = _get_live_button_text_fit(
			secondary,
			requested_secondary_size,
			secondary_min_font_size,
			max_width
		)
		var line_height := (
			_live_button_fit_line_height(label_fit)
			+ _live_button_fit_line_height(secondary_fit)
		)
		if line_height + vertical_gap <= max_height + 0.01:
			break
		var fitted_label_size := int(label_fit.get(
			"font_size",
			requested_label_size
		))
		var fitted_secondary_size := int(secondary_fit.get(
			"font_size",
			requested_secondary_size
		))
		var label_room := fitted_label_size - label_min_font_size
		var secondary_room := fitted_secondary_size - secondary_min_font_size
		if label_room > 0 and label_room >= secondary_room:
			requested_label_size = fitted_label_size - 1
		elif secondary_room > 0:
			requested_secondary_size = fitted_secondary_size - 1
		else:
			vertical_gap = maxf(0.0, max_height - line_height)
			break
	return {
		"label_fit": label_fit,
		"secondary_fit": secondary_fit,
		"vertical_gap": vertical_gap,
	}


func _live_button_fit_line_height(fit: Dictionary) -> float:
	return maxf(
		0.0,
		float(fit.get("ascent", 0.0)) + float(fit.get("descent", 0.0))
	)


func _live_button_text_draw_bounds(fit: Dictionary, center: Vector2) -> Rect2:
	var width := maxf(0.0, float(fit.get("width", 0.0)))
	var measured_height := maxf(0.0, float(fit.get("measured_height", 0.0)))
	var ascent := maxf(0.0, float(fit.get("ascent", 0.0)))
	var descent := maxf(0.0, float(fit.get("descent", 0.0)))
	var baseline_y := center.y + measured_height * 0.35
	return Rect2(
		Vector2(center.x - width * 0.5, baseline_y - ascent),
		Vector2(width, ascent + descent)
	)


func _get_dict(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	return {}


func _get_rect2(value: Variant) -> Rect2:
	if value is Rect2:
		return value
	return Rect2()

extends RefCounted

# Static text fitting for D chrome and UI-007. Keys include the translated
# string and exact available bounds. Font.changed invalidates in-place edits.
# Returned layouts are read-only to consumers; input/hit rectangles stay owned
# by the existing layout and modal state modules.
const MAX_LAYOUTS := 256
const MAX_MEASUREMENTS := 512
const MAX_FONTS := 8
var _fonts: Dictionary = {}
var _font_callbacks: Dictionary = {}
var _layouts: Dictionary = {}
var _measurements: Dictionary = {}
var _build_count := 0
var _measurement_count := 0
var _generation := 0


func _use_font(font: Font) -> void:
	var font_id := font.get_instance_id()
	if _fonts.has(font_id):
		return
	if _fonts.size() >= MAX_FONTS:
		for previous_id: int in _fonts:
			var previous: Font = _fonts[previous_id]
			var callback: Callable = _font_callbacks[previous_id]
			if previous.changed.is_connected(callback):
				previous.changed.disconnect(callback)
		_fonts.clear()
		_font_callbacks.clear()
		clear()
	_fonts[font_id] = font
	var callback := Callable(self, "_on_font_changed").bind(font_id)
	_font_callbacks[font_id] = callback
	font.changed.connect(callback)


func _on_font_changed(_font_id: int) -> void:
	clear()


func clear() -> void:
	_layouts.clear()
	_measurements.clear()
	_generation += 1


func measure(font: Font, text: String, size: int) -> Vector2:
	_use_font(font)
	var key := "%d:%d:%s" % [font.get_instance_id(), size, text]
	if _measurements.has(key):
		return _measurements[key]
	if _measurements.size() >= MAX_MEASUREMENTS:
		_measurements.clear()
	var measured := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size)
	_measurements[key] = measured
	_measurement_count += 1
	return measured


func fit_size(font: Font, text: String, preferred: int, width: float, height: float = INF, minimum: int = 1) -> int:
	_use_font(font)
	var key := var_to_str([font.get_instance_id(), "fit", text, preferred, width, height, minimum])
	if _layouts.has(key):
		return int(_layouts[key])
	var size := preferred
	while size > minimum and (measure(font, text, size).x > width or font.get_height(size) > height):
		size -= 1
	_store(key, size)
	return size


func two_line_layout(font: Font, text: String, preferred: int, width: float, wrap: bool) -> Dictionary:
	_use_font(font)
	var key := var_to_str([font.get_instance_id(), "two_line", text, preferred, width, wrap])
	if _layouts.has(key):
		return _layouts[key]
	var fitted := maxi(9, preferred)
	if wrap and measure(font, text, fitted).x > width:
		var best_lines: Array[String] = []
		while fitted >= 9:
			var best_width := INF
			for split in range(1, text.length()):
				if text.contains(" ") and text.substr(split, 1) != " ":
					continue
				var left := text.left(split).strip_edges()
				var right := text.substr(split).strip_edges()
				var line_width := maxf(measure(font, left, fitted).x, measure(font, right, fitted).x)
				if line_width < best_width:
					best_width = line_width
					best_lines = [left, right]
			if best_width <= width:
				var wrapped := {"size": fitted, "lines": best_lines, "wrapped": true, "fits": true}
				_store(key, wrapped)
				return wrapped
			fitted -= 1
		fitted = 9
	fitted = fit_size(font, text, fitted, width, INF, 9)
	var layout := {"size": fitted, "lines": [text], "wrapped": false, "fits": measure(font, text, fitted).x <= width}
	_store(key, layout)
	return layout


func _store(key: String, value: Variant) -> void:
	if _layouts.size() >= MAX_LAYOUTS:
		_layouts.clear()
	_layouts[key] = value
	_build_count += 1


func get_status() -> Dictionary:
	return {"build_count": _build_count, "measurement_count": _measurement_count,
		"generation": _generation,
		"layout_entries": _layouts.size(), "measurement_entries": _measurements.size(), "font_count": _fonts.size()}

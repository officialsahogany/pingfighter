extends RefCounted

# Shared node balance-row geometry, text and currency icon painting. Economy remains in the runtime owners.

const CommonStarpointVisualHost := preload(
	"res://scripts/effects/common_starpoint_visual_host.gd"
)

const BALANCE_ROW_RECT := Rect2(170.0, 106.0, 420.0, 34.0)

const BALANCE_ENTRY_GAP := 36.0

const BALANCE_ICON_SIZE := 20.0

const BALANCE_ICON_LEFT_PAD := 12.0

const BALANCE_TEXT_GAP := 10.0

const BALANCE_FONT_SIZE := 18.0

const BALANCE_TEXT_OUTLINE_SIZE := 2.0

const INK := Color("30271f")

const PAPER := Color("f1dfb8")


func build_balance_row_layout(
	content_scale: float = 1.0,
	content_offset: Vector2 = Vector2.ZERO
) -> Dictionary:
	var safe_scale := maxf(0.001, content_scale)
	var row_rect := _screen_rect(BALANCE_ROW_RECT, safe_scale, content_offset)
	var gap := BALANCE_ENTRY_GAP * safe_scale
	var entry_width := (row_rect.size.x - gap) * 0.5
	var entry_size := Vector2(entry_width, row_rect.size.y)
	var entries: Array[Dictionary] = []
	for index in range(2):
		var entry_rect := Rect2(
			row_rect.position + Vector2(float(index) * (entry_width + gap), 0.0),
			entry_size
		)
		var icon_size := BALANCE_ICON_SIZE * safe_scale
		var icon_center := Vector2(
			entry_rect.position.x + BALANCE_ICON_LEFT_PAD * safe_scale + icon_size * 0.5,
			entry_rect.get_center().y
		)
		var text_left := icon_center.x + icon_size * 0.5 + BALANCE_TEXT_GAP * safe_scale
		entries.append({
			"currency": "muhon" if index == 0 else "gold",
			"rect": entry_rect,
			"icon_center": icon_center,
			"icon_size": icon_size,
			"text_rect": Rect2(
				Vector2(text_left, entry_rect.position.y),
				Vector2(maxf(0.0, entry_rect.end.x - text_left), entry_rect.size.y)
			),
		})
	return {
		"row_rect": row_rect,
		"entries": entries,
		"uses_background_box": false,
	}


func _draw_balance_entry(
	canvas: CanvasItem,
	entry: Dictionary,
	label: String,
	content_scale: float = 1.0
) -> void:
	var rect: Rect2 = entry.get("rect", Rect2())
	var icon_center: Vector2 = entry.get("icon_center", rect.get_center())
	var icon_size := maxf(1.0, float(entry.get("icon_size", BALANCE_ICON_SIZE * content_scale)))
	if str(entry.get("currency", "")) == "muhon":
		CommonStarpointVisualHost.draw_muhon_fallback(
			canvas,
			icon_center,
			icon_size * 0.34,
			1.0,
			0.62,
			false,
			0.0
		)
	else:
		_draw_gold_coin_icon(canvas, icon_center, icon_size, content_scale)
	var text_rect: Rect2 = entry.get("text_rect", rect)
	var font_size := maxi(10, int(round(BALANCE_FONT_SIZE * content_scale)))
	var baseline := Vector2(
		text_rect.position.x,
		rect.position.y + (rect.size.y - float(font_size)) * 0.5 + float(font_size) * 0.82
	)
	var outline_size := maxi(1, int(round(BALANCE_TEXT_OUTLINE_SIZE * content_scale)))
	canvas.draw_string_outline(
		ThemeDB.fallback_font,
		baseline,
		label,
		HORIZONTAL_ALIGNMENT_LEFT,
		text_rect.size.x,
		font_size,
		outline_size,
		Color(PAPER, 0.94)
	)
	canvas.draw_string(
		ThemeDB.fallback_font,
		baseline,
		label,
		HORIZONTAL_ALIGNMENT_LEFT,
		text_rect.size.x,
		font_size,
		INK
	)


func _draw_gold_coin_icon(
	canvas: CanvasItem,
	center: Vector2,
	size: float,
	content_scale: float
) -> void:
	var radius := maxf(4.0, size * 0.5)
	canvas.draw_circle(center, radius, Color(0.78, 0.55, 0.14, 1.0))
	canvas.draw_circle(
		center,
		maxf(1.0, radius - 1.8 * content_scale),
		Color(1.0, 0.82, 0.26, 1.0)
	)
	canvas.draw_arc(
		center,
		maxf(1.0, radius - 3.0 * content_scale),
		0.0,
		TAU,
		20,
		Color(0.80, 0.56, 0.16, 0.45),
		maxf(1.0, content_scale),
		true
	)
	canvas.draw_circle(
		center + Vector2(-radius * 0.26, -radius * 0.30),
		maxf(1.0, radius * 0.26),
		Color(1.0, 0.95, 0.66, 0.55)
	)


func _screen_point(point: Vector2, scale_value: float, offset: Vector2) -> Vector2:
	return offset + point * scale_value


func _screen_rect(rect: Rect2, scale_value: float, offset: Vector2) -> Rect2:
	return Rect2(_screen_point(rect.position, scale_value, offset), rect.size * scale_value)

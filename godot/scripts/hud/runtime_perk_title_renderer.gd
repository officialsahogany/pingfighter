extends RefCounted

# Owns perk title/plaque drawing and language/font-aware title caches. Shares the prepared text owner.

const OverlayTextRenderer := preload("res://scripts/hud/runtime_perk_overlay_text_renderer.gd")

var _text: OverlayTextRenderer
const ChoiceCards := preload("res://scripts/hud/runtime_perk_choice_card_renderer.gd")

const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const RuntimePerkTraditionalChrome := preload("res://scripts/hud/runtime_perk_traditional_chrome.gd")

const CARD_SELECTION_LIFT = ChoiceCards.CARD_SELECTION_LIFT

const CARD_SELECTION_SCALE = ChoiceCards.CARD_SELECTION_SCALE

const TITLE_TEXT := "무공 수련!"

const TITLE_FONT_SIZE := 44

const TITLE_SHADOW_DRAW_COUNT := 1

var _title_text_size := Vector2.ZERO

var _title_text_line: TextLine = null

var _title_text_line_font_id := 0

var _title_text_line_font_size := 0

var _title_text_line_language := ""

var _title_text_line_source := ""


func _init(text: OverlayTextRenderer) -> void:
	_text = text


func _fit_tower_reward_title_position(
	title_pos: Vector2,
	title_source: String,
	title_scale: float,
	card_rects: Array,
	selected_index: int
) -> Vector2:
	var font := _text._get_font()
	if font == null or card_rects.is_empty():
		return title_pos
	var title_font_size := clampi(
		int(round(float(TITLE_FONT_SIZE) * title_scale)),
		34,
		58
	)
	var text_size := _get_title_text_size(font, title_font_size, title_source)
	var plaque_height := maxf(72.0, text_size.y + 34.0 * title_scale)
	var first_drawn_y := INF
	for index in range(card_rects.size()):
		if not (card_rects[index] is Rect2):
			continue
		var rect := card_rects[index] as Rect2
		var drawn_y := rect.position.y
		if index == selected_index:
			drawn_y -= CARD_SELECTION_LIFT + rect.size.y * CARD_SELECTION_SCALE * 0.5
		first_drawn_y = minf(first_drawn_y, drawn_y)
	if not is_finite(first_drawn_y):
		return title_pos
	return Vector2(title_pos.x, minf(title_pos.y, first_drawn_y - plaque_height * 0.5))


func _draw_title(
	canvas: CanvasItem,
	center: Vector2,
	animation_time: float,
	layout_scale: float = 1.0,
	title_source: String = TITLE_TEXT
) -> void:
	var font: Font = _text._get_font()
	if font == null:
		return
	var alpha: float = clamp(animation_time / 0.22, 0.0, 1.0)
	if alpha <= 0.001:
		return
	var title_font_size: int = clampi(int(round(float(TITLE_FONT_SIZE) * layout_scale)), 34, 58)
	var title_line: TextLine = _get_title_text_line(font, title_font_size, title_source)
	if title_line == null:
		return
	var text_size: Vector2 = _get_title_text_size(font, title_font_size, title_source)
	var plaque_size := Vector2(max(300.0, text_size.x + 128.0 * layout_scale), max(72.0, text_size.y + 34.0 * layout_scale))
	var plaque_rect := Rect2(center - plaque_size * 0.5, plaque_size)
	RuntimePerkTraditionalChrome.draw_title_plaque(canvas, plaque_rect, alpha)
	var pos := center - Vector2(text_size.x * 0.5, text_size.y * 0.28)
	var canvas_rid: RID = canvas.get_canvas_item()
	for glow in range(TITLE_SHADOW_DRAW_COUNT, 0, -1):
		title_line.draw(
			canvas_rid,
			pos + Vector2(float(glow), float(glow)) * 0.75,
			Color(1.0, 190.0 / 255.0, 70.0 / 255.0, alpha * 0.24 * float(glow))
		)
	title_line.draw(canvas_rid, pos, Color(230.0 / 255.0, 190.0 / 255.0, 98.0 / 255.0, alpha))


func _draw_training_signage(canvas: CanvasItem, view_size: Vector2, alpha: float) -> void:
	if alpha <= 0.001 or view_size.x < 620.0:
		return
	var plaque_size := Vector2(31.0, min(126.0, view_size.y * 0.19))
	var y: float = max(82.0, view_size.y * 0.20)
	_draw_vertical_plaque(canvas, Rect2(Vector2(18.0, y), plaque_size), "수련", alpha)
	_draw_vertical_plaque(canvas, Rect2(Vector2(view_size.x - plaque_size.x - 18.0, y), plaque_size), "환격전", alpha)


func _draw_vertical_plaque(canvas: CanvasItem, rect: Rect2, text: String, alpha: float) -> void:
	canvas.draw_rect(Rect2(rect.position + Vector2(2.0, 3.0), rect.size), Color(0.0, 0.0, 0.0, 0.28 * alpha))
	canvas.draw_rect(rect, Color(20.0 / 255.0, 30.0 / 255.0, 37.0 / 255.0, 0.94 * alpha))
	canvas.draw_rect(rect, Color(151.0 / 255.0, 112.0 / 255.0, 52.0 / 255.0, 0.80 * alpha), false, 1.5)
	var chars: Array[String] = []
	for character: String in LanguageSettings.translate_text(text):
		chars.append(character)
	if chars.is_empty():
		return
	var step: float = min(24.0, (rect.size.y - 16.0) / float(chars.size()))
	var start_y: float = rect.get_center().y - step * float(chars.size() - 1) * 0.5
	for index: int in range(chars.size()):
		_text._draw_text_centered(
			canvas,
			chars[index],
			Vector2(rect.get_center().x, start_y + float(index) * step),
			14,
			Color(214.0 / 255.0, 181.0 / 255.0, 111.0 / 255.0, alpha)
		)


func _get_title_text_size(
	font: Font,
	font_size: int = TITLE_FONT_SIZE,
	title_source: String = TITLE_TEXT
) -> Vector2:
	if (
		_title_text_size == Vector2.ZERO
		or _title_text_line_font_size != font_size
		or _title_text_line_source != title_source
	):
		var title_line: TextLine = _get_title_text_line(font, font_size, title_source)
		if title_line != null:
			_title_text_size = title_line.get_size()
		else:
			_title_text_size = font.get_string_size(
				LanguageSettings.translate_text(title_source),
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				font_size
			)
	return _title_text_size


func _get_title_text_line(
	font: Font,
	font_size: int = TITLE_FONT_SIZE,
	title_source: String = TITLE_TEXT
) -> TextLine:
	if font == null:
		return null
	var font_id: int = font.get_instance_id()
	var language := LanguageSettings.get_language()
	if (
		_title_text_line != null
		and _title_text_line_font_id == font_id
		and _title_text_line_font_size == font_size
		and _title_text_line_language == language
		and _title_text_line_source == title_source
	):
		return _title_text_line
	var title_line := TextLine.new()
	if not title_line.add_string(LanguageSettings.translate_text(title_source), font, font_size):
		return null
	_title_text_line = title_line
	_title_text_line_font_id = font_id
	_title_text_line_font_size = font_size
	_title_text_line_language = language
	_title_text_line_source = title_source
	_title_text_size = title_line.get_size()
	return _title_text_line

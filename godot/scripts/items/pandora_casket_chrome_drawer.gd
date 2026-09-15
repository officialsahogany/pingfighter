extends RefCounted

const Layout := preload("res://scripts/items/pandora_casket_layout.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const ViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const TopBar := preload("res://scripts/hud/ember_top_bar_chrome.gd")
const TextLayout := preload("res://scripts/hud/meta_screen_text_layout_cache.gd")
const ROOT := "res://assets/ui/feedback25_c/"
const ASSETS := ["body", "lid", "item_box", "item_box_glow"]
const WHITE := Color.WHITE
var textures: Array[Texture2D] = [null, null, null, null]
var texture_loads := 0
var _step := 0
var _prewarm_pending := false
var _font: Font
var _brush: Font
var _view := Vector2.ZERO
var _view_layout := ViewLayout.new()
var _text_layout := TextLayout.new()
var _items: Array = []
var _names: Array[String] = []
var _badges: Array[String] = []
var _colors: Array[Color] = []
var _icons: Array[Texture2D] = []
var _name_layouts: Array[Dictionary] = []
var _badge_sizes: Array[int] = []
var _title := ""
var _subtitle := ""
var _hint := ""
var _title_y := 0.0
var _title_size := 30
var _locale := ""
var _lid_points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _uv := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
var _quad_colors := PackedColorArray([WHITE, WHITE, WHITE, WHITE])
var last_receipt := {"body": 0, "lid": 0, "boxes": 0, "glow": 0, "content_cards": 0, "rect_outlines": 0,
	"draw_loads": 0, "fallback": true, "minimum_box_width": 0.0, "minimum_painted_width": 0.0, "text_fits": true}


func prewarm_step(equipped: bool) -> bool:
	# Owned-but-unequipped, converted-perk-only and ordinary runs request zero chrome.
	if not equipped:
		_prewarm_pending = false
		return true
	_prewarm_pending = true
	if _step < ASSETS.size():
		var path: String = ROOT + "forbidden_casket_" + ASSETS[_step] + "_imagegen_v1.png"
		var result := Loader.prewarm_texture_threaded_step(path, "", "", Loader.THREADED_TEXTURE_PREWARM_MAX_MSEC,
			Loader.THREADED_TEXTURE_PREWARM_MAX_POLLS, false, false, false)
		if not bool(result.get("done", false)):
			return false
		var source: Texture2D = result.get("texture")
		if source != null:
			var linear := CanvasTexture.new()
			linear.diffuse_texture = source
			linear.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			textures[_step] = linear
			texture_loads += 1
		_step += 1
		return false
	_prewarm_pending = false
	return true


func is_prewarmed() -> bool:
	return textures[0] != null and textures[1] != null and textures[2] != null and textures[3] != null


func prepare_selection(renderer: Object, items: Array, cache: Dictionary, names: Dictionary, view: Vector2, field_width: float = 760.0) -> void:
	# Entry preparation also covers an item equipped after the boot prewarm lane.
	if _brush == null:
		var source := load("res://assets/fonts/NanumBrushScript-Regular.ttf") as FontFile
		if source != null:
			_brush = source.duplicate() as FontFile
			_brush.fallbacks = [ThemeDB.fallback_font]
	_items = items
	_names.clear()
	_badges.clear()
	_colors.clear()
	_icons.clear()
	for item: Dictionary in items:
		_names.append(renderer.get_choice_title(item, names))
		_badges.append(renderer.get_choice_source_label(item))
		_colors.append(renderer.get_choice_source_color(item))
		# Called at selection entry (scoreboard boundary), never inside draw/update.
		_icons.append(renderer.get_choice_icon_texture(item, cache))
	_locale = Language.get_language()
	_title = Language.translate_text("금기개함")
	_subtitle = Language.translate_text("아이템을 선택하세요")
	_hint = Language.translate_text("←/→ / 클릭 / Enter")
	_font = ThemeDB.fallback_font
	_view = Vector2.ZERO
	prepare_view(view, field_width)


var _field_width := 760.0

func prepare_view(view: Vector2, field_width: float = 760.0) -> void:
	if (_view == view and _field_width == field_width) or view.x <= 0.0 or view.y <= 0.0 or _font == null:
		return
	_view = view
	_field_width = field_width
	var game := _view_layout.build_game_layout(view, field_width, 750.0)
	var bar := TopBar.build_layout(game.game_offset, game.game_size, field_width)
	var board: Rect2 = bar.get("board_rect", Rect2())
	_title_y = Layout.title_y(view, board.end.y)
	_title_size = int(clampf(view.y * 0.041, 30.0, 64.0))
	_name_layouts.clear()
	_badge_sizes.clear()
	last_receipt.text_fits = true
	for i in range(_names.size()):
		var box := Layout.card_rect(i, view)
		var name_window := Layout.window_rect(box, Layout.NAME_WINDOW)
		var fitted := _text_layout.two_line_layout(_font, _names[i], int(clampf(box.size.x * 0.11, 12.0, 26.0)), name_window.size.x * 0.94, true)
		_name_layouts.append(fitted)
		var badge := Layout.window_rect(box, Layout.BADGE_WINDOW)
		_badge_sizes.append(_text_layout.fit_size(_font, _badges[i], int(clampf(box.size.x * 0.072, 11.0, 18.0)), badge.size.x, INF, 9))
		last_receipt.text_fits = bool(last_receipt.text_fits) and bool(fitted.fits) and _font.get_height(int(fitted.size)) * fitted.lines.size() <= name_window.size.y
	# Prime glyphs at the entry/resize boundary; no text-layout work in draw.
	var rid := RenderingServer.canvas_item_create()
	for i in range(_names.size()):
		_font.draw_string(rid, Vector2.ZERO, _names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, int(_name_layouts[i].size))
		_font.draw_string(rid, Vector2.ZERO, _badges[i], HORIZONTAL_ALIGNMENT_LEFT, -1, _badge_sizes[i])
	_title_font().draw_string(rid, Vector2.ZERO, _title, HORIZONTAL_ALIGNMENT_LEFT, -1, _title_size)
	RenderingServer.free_rid(rid)


func _title_font() -> Font:
	return _brush if _brush != null and _locale in ["ko", "ja", "zh"] else _font


func draw(canvas: CanvasItem, state: Object, view: Vector2, count: int) -> void:
	if _font == null:
		return
	last_receipt.body = 0
	last_receipt.lid = 0
	last_receipt.boxes = 0
	last_receipt.glow = 0
	last_receipt.content_cards = 0
	var ready := is_prewarmed()
	last_receipt.fallback = not ready
	last_receipt.minimum_box_width = Layout.card_rect(0, view, count).size.x
	last_receipt.minimum_painted_width = float(last_receipt.minimum_box_width) * Layout.BOX_PAINTED_WIDTH_RATIO
	var t: float = state.timer_frames / 60.0
	var alpha := clampf(t / Layout.INTRO_END, 0.0, 1.0)
	canvas.draw_rect(Rect2(Vector2.ZERO, view), Color(0.02, 0.01, 0.04, 0.72 * alpha))
	var body := Layout.animated_body_rect(view, t)
	if ready:
		canvas.draw_texture_rect(textures[0], body, false, Color(1, 1, 1, alpha))
		last_receipt.body = 1
		for corner in range(4):
			_lid_points[corner] = Layout.lid_point(Layout.LID_CORNERS[corner], body, t)
			_quad_colors[corner] = Color(1, 1, 1, alpha)
		canvas.draw_primitive(_lid_points, _quad_colors, _uv, textures[1])
		last_receipt.lid = 1
	var selectable := Layout.phase(t) == Layout.Phase.SELECTABLE
	var tail: float = state.confirm_progress()
	for i in range(mini(count, _icons.size())):
		if t < Layout.LAUNCH_START + i * Layout.LAUNCH_STAGGER:
			continue
		var box := Layout.animated_card_rect(i, view, t, count)
		var selected: bool = i == state.selected_index
		var box_alpha := alpha
		if state.confirming:
			if selected:
				box.position.y -= tail * 16.0
			else:
				box_alpha *= 1.0 - tail
		var tint := Color(1, 1, 1, box_alpha)
		if ready:
			canvas.draw_texture_rect(textures[2], box, false, tint)
			last_receipt.boxes += 1
			if selected and selectable:
				canvas.draw_texture_rect(textures[3], Layout.window_rect(box, Layout.GLOW_WINDOW), false, Color(1, 1, 1, box_alpha * (0.60 + tail * 0.4)))
				last_receipt.glow += 1
		_draw_content(canvas, i, box, box_alpha)
		last_receipt.content_cards += 1
	var text_alpha := smoothstep(Layout.SELECTABLE_START, Layout.SELECTABLE_START + 0.20, t)
	if text_alpha > 0.0:
		_text(canvas, _title_font(), _title, Vector2(view.x * 0.5, _title_y), _title_size, Color(1.0, 0.86, 0.46, text_alpha), view.x * 0.8)
		_text(canvas, _font, _subtitle, Vector2(view.x * 0.5, _title_y + _title_size), maxi(14, _title_size / 2), Color(0.88, 0.88, 0.82, text_alpha), view.x * 0.8)
		_text(canvas, _font, _hint, Vector2(view.x * 0.5, body.end.y + 20.0), maxi(13, _title_size / 2), Color(0.84, 0.82, 0.75, text_alpha), view.x * 0.8)


func _draw_content(canvas: CanvasItem, index: int, box: Rect2, alpha: float) -> void:
	var icon := Layout.window_rect(box, Layout.ICON_WINDOW)
	var side := minf(icon.size.x, icon.size.y) * 0.92
	if _icons[index] != null:
		canvas.draw_texture_rect(_icons[index], Rect2(icon.get_center() - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, Color(1, 1, 1, alpha))
	var badge := Layout.window_rect(box, Layout.BADGE_WINDOW)
	var color := _colors[index]
	color.a = alpha
	_text(canvas, _font, _badges[index], badge.get_center(), _badge_sizes[index], color, badge.size.x)
	var name_window := Layout.window_rect(box, Layout.NAME_WINDOW)
	var fitted: Dictionary = _name_layouts[index]
	var lines: Array = fitted.lines
	var size: int = fitted.size
	var line_height := _font.get_height(size)
	for line in range(lines.size()):
		var center := name_window.get_center() + Vector2(0, (line - float(lines.size() - 1) * 0.5) * line_height)
		_text(canvas, _font, lines[line], center, size, Color(0.97, 0.93, 0.80, alpha), name_window.size.x)


func _text(canvas: CanvasItem, font: Font, text: String, center: Vector2, size: int, color: Color, width: float) -> void:
	var pos := center + Vector2(-width * 0.5, (font.get_ascent(size) - font.get_descent(size)) * 0.5)
	canvas.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, 2, Color(0.02, 0.01, 0.0, color.a * 0.90))
	canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, color)

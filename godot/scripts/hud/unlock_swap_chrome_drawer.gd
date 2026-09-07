extends RefCounted

const MetaPerf := preload("res://scripts/core/meta_screen_perf.gd")
const TextLayoutCache := preload("res://scripts/hud/meta_screen_text_layout_cache.gd")
var _text_layout_cache := TextLayoutCache.new()

const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const Layout := preload("res://scripts/characters/runtime_perk_unlock_swap_layout.gd")
const ROOT := "res://assets/ui/feedback23_d/"
const ASSETS := ["d2_panel", "d2_card", "d2_selection", "d2_socket"]
const BRUSH_PATH := "res://assets/fonts/NanumBrushScript-Regular.ttf"
const GLOW_OFFSETS := [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]
var _textures: Dictionary = {}
var _brush: Font = null
var _step := 0
var _prepared_title_glyphs: Dictionary = {}
var last_receipt: Dictionary = {}
var remove_chrome_for_tests := false


func prewarm_assets_step() -> bool:
	if _step < ASSETS.size():
		var key: String = ASSETS[_step]
		var result := Loader.prewarm_texture_threaded_step(ROOT + key + "_imagegen_c01.png")
		if not bool(result.get("done", false)):
			return false
		_textures[key] = _linear_texture(result.get("texture"))
		_step += 1
		return false
	_prepare_font()
	prewarm_title_text(Vector2(DisplayServer.window_get_size()))
	return true


func prewarm_assets() -> void:
	for key in ASSETS:
		if not _textures.has(key):
			_textures[key] = _linear_texture(Loader.load_texture(ROOT + key + "_imagegen_c01.png"))
	_step = ASSETS.size()
	_prepare_font()
	prewarm_title_text(Vector2(DisplayServer.window_get_size()))


func prewarm_title_text(view_size: Vector2) -> void:
	if _brush == null or view_size.x <= 0 or view_size.y <= 0:
		return
	var layout := Layout.new().build_layout({}, view_size)
	var panel: Rect2 = layout.panel_rect
	var scale := float(layout.scale)
	var font := title_font(Language.get_language())
	for raw in ["초식 교체", "화기 슬롯 교체"]:
		var text := Language.translate_text(raw)
		var fitted := _text_layout_cache.two_line_layout(font, text, int(36 * scale), panel.size.x * 0.60, false)
		var key := var_to_str([font.get_instance_id(), text, int(fitted.size), _text_layout_cache.get_status().generation])
		if _prepared_title_glyphs.has(key):
			continue
		var canvas_rid := RenderingServer.canvas_item_create()
		font.draw_string(canvas_rid, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fitted.size))
		RenderingServer.free_rid(canvas_rid)
		if _prepared_title_glyphs.size() >= 32:
			_prepared_title_glyphs.clear()
		_prepared_title_glyphs[key] = true


func _prepare_font() -> void:
	if _brush != null:
		return
	var source := load(BRUSH_PATH) as FontFile
	if source != null:
		var owned := source.duplicate() as FontFile
		owned.fallbacks = [ThemeDB.fallback_font]
		_brush = owned
	for text in ["초식 교체", "招式替换", "技の入れ替え"]:
		if _brush != null:
			_brush.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 36)


func _linear_texture(texture: Texture2D) -> Texture2D:
	if texture == null:
		return null
	var filtered := CanvasTexture.new()
	filtered.diffuse_texture = texture
	filtered.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return filtered


func title_font(locale: String) -> Font:
	return _brush if locale in ["ko", "ja", "zh"] and _brush != null else ThemeDB.fallback_font


func is_prewarmed() -> bool:
	return _step == ASSETS.size() and _brush != null


func draw(canvas: CanvasItem, swap: Dictionary, selected: int, layout: Dictionary, rects: Array, icons: Object, mouse: Vector2 = Vector2(-1, -1)) -> void:
	last_receipt = {"panel": 0, "cards": 0, "selection": 0, "sockets": 0, "circular_icons": 0, "hover_alpha": 0.0, "text_fits": true, "text_overflows": [], "draw_loads": 0}
	if remove_chrome_for_tests or _textures.size() != ASSETS.size():
		return
	for key in ASSETS:
		if _textures[key] == null:
			return
	var panel: Rect2 = layout["panel_rect"]
	var panel_start := MetaPerf.begin()
	canvas.draw_texture_rect(_textures["d2_panel"], panel, false)
	MetaPerf.finish("swap.panel_blit", panel_start)
	last_receipt["panel"] = 1
	var scale: float = layout["scale"]
	var locale := Language.get_language()
	last_receipt["brush_title"] = locale in ["ko", "ja", "zh"]
	_text(canvas, str(swap.get("dialog_title", "화기 슬롯 교체")), layout["title_pos"], int(36 * scale), panel.size.x * 0.60, title_font(locale), Color("292a25"))
	var new_name := str(swap.get("new_name", swap.get("unlocks_skill", "")))
	_text(canvas, str(swap.get("dialog_new_label", "새 화기: {name}")).format({"name": new_name}), layout["new_skill_pos"], int(15 * scale), panel.size.x * 0.8, ThemeDB.fallback_font, Color("67502e"))
	var candidates: Array = swap.get("candidates", [])
	for index in range(mini(candidates.size(), rects.size())):
		var rect: Rect2 = rects[index]
		var candidate: Dictionary = candidates[index]
		var card_start := MetaPerf.begin()
		canvas.draw_texture_rect(_textures["d2_card"], rect, false)
		last_receipt["cards"] += 1
		var hover := rect.has_point(mouse)
		if index == selected or hover:
			var glow_alpha := 0.5 if hover else 0.92
			# Alpha spread of the approved inner bitmap, never a rectangle stroke.
			# Source inset is >2 display pixels, so these soft taps stay inside card.
			for offset in GLOW_OFFSETS:
				canvas.draw_texture_rect(_textures["d2_selection"], Rect2(rect.position + offset * scale * 0.7, rect.size), false, Color(1, 0.91, 0.65, glow_alpha * 0.13))
			canvas.draw_texture_rect(_textures["d2_selection"], rect, false, Color(1, 1, 1, glow_alpha))
			last_receipt["selection"] += 1
			if hover:
				last_receipt["hover_alpha"] = glow_alpha
		MetaPerf.finish("swap.card_selection_blit", card_start)
		var content := Layout.build_option_content_layout(rect)
		var icon_rect: Rect2 = content["icon_rect"]
		if icons != null and icons.has_method("draw_icon_circular") and icons.draw_icon_circular(canvas, str(candidate.get("skill_id", "")), icon_rect):
			last_receipt["circular_icons"] += 1
		canvas.draw_texture_rect(_textures["d2_socket"], content["socket_rect"], false)
		last_receipt["sockets"] += 1
		_text(canvas, str(candidate.get("name", "")), content["label_baseline"], int(content["label_font_size"]), rect.size.x * 0.90, ThemeDB.fallback_font, Color("352d25"), true)
	_text(canvas, str(swap.get("dialog_hint", "Enter 선택 / Esc 취소")), layout["hint_pos"], int(13 * scale), panel.size.x * 0.8, ThemeDB.fallback_font, Color("685536"))


func _text(canvas: CanvasItem, raw: String, center: Vector2, size: int, width: float, font: Font, color: Color, wrap: bool = false) -> void:
	var text_start := MetaPerf.begin()
	_text_unmeasured(canvas, raw, center, size, width, font, color, wrap)
	MetaPerf.finish("swap.text", text_start)


func _text_unmeasured(canvas: CanvasItem, raw: String, center: Vector2, size: int, width: float, font: Font, color: Color, wrap: bool) -> void:
	if font == null:
		last_receipt["text_fits"] = false
		return
	var text := Language.translate_text(raw)
	var layout := _text_layout_cache.two_line_layout(font, text, size, width, wrap)
	var fitted := int(layout["size"])
	if bool(layout["wrapped"]):
		var lines: Array = layout["lines"]
		var height := font.get_height(fitted)
		var baseline := center + Vector2(-width * 0.5, -height * 0.5 + (font.get_ascent(fitted) - font.get_descent(fitted)) * 0.5)
		canvas.draw_string(font, baseline, lines[0], HORIZONTAL_ALIGNMENT_CENTER, width, fitted, color)
		canvas.draw_string(font, baseline + Vector2(0, height), lines[1], HORIZONTAL_ALIGNMENT_CENTER, width, fitted, color)
		return
	last_receipt["text_fits"] = bool(last_receipt["text_fits"]) and bool(layout["fits"])
	if not bool(layout["fits"]):
		last_receipt["text_overflows"].append({"text": text, "font_size": fitted, "width": width})
	canvas.draw_string(font, center + Vector2(-width * 0.5, (font.get_ascent(fitted) - font.get_descent(fitted)) * 0.5), text, HORIZONTAL_ALIGNMENT_CENTER, width, fitted, color)


func get_text_layout_cache_status() -> Dictionary:
	return _text_layout_cache.get_status()

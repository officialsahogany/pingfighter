extends SceneTree

const Screen := preload("res://scripts/ui/character_select_screen.gd")
const Preview := preload("res://scripts/ui/character_live_preview.gd")
const Layout := preload("res://scripts/ui/character_select_layout.gd")
const Data := preload("res://scripts/ui/character_select_data.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
var _failures: Array[String] = []
var _draws := 0
var _texts := 0


class TextScreen:
	extends Screen
	var receipts: Array[Dictionary] = []
	var container := Rect2()
	var scope := "screen"

	func _ready() -> void:
		set_process(false)
		_ensure_cache_dictionaries()

	func _draw() -> void:
		receipts.clear()
		container = Rect2(Vector2.ZERO, size)
		scope = "screen"
		super._draw()

	func _draw_character_card(index: int, rect: Rect2) -> void:
		var prior_container := container
		var prior_scope := scope
		container = rect
		scope = "roster"
		super._draw_character_card(index, rect)
		container = prior_container
		scope = prior_scope

	func _draw_button(rect: Rect2, label: String, border: Color, fill: Color, prominent: bool) -> void:
		var prior_container := container
		var prior_scope := scope
		container = rect
		scope = "button"
		super._draw_button(rect, label, border, fill, prominent)
		container = prior_container
		scope = prior_scope

	func _draw_league_button(rect: Rect2, label: String, mode: String, border_color: Color) -> void:
		var prior_container := container
		var prior_scope := scope
		container = rect
		scope = "league"
		super._draw_league_button(rect, label, mode, border_color)
		container = prior_container
		scope = prior_scope

	func _draw_full_body_live2d_panel(rect: Rect2, character_index: int, character_data: Dictionary, accent: Color) -> void:
		var prior_container := container
		var prior_scope := scope
		container = rect
		scope = "rail"
		super._draw_full_body_live2d_panel(rect, character_index, character_data, accent)
		container = prior_container
		scope = prior_scope

	func _draw_info_panel(rect: Rect2) -> void:
		var prior_container := container
		var prior_scope := scope
		container = rect
		scope = "info"
		super._draw_info_panel(rect)
		container = prior_container
		scope = prior_scope

	func _draw_seal_badge(rect: Rect2, title: String, hint: String, compact: bool) -> void:
		var prior_container := container
		var prior_scope := scope
		container = rect
		scope = "seal"
		super._draw_seal_badge(rect, title, hint, compact)
		container = prior_container
		scope = prior_scope

	func _draw_skill_hover_tooltip(view_size: Vector2) -> void:
		var first := receipts.size()
		super._draw_skill_hover_tooltip(view_size)
		for index in range(first, receipts.size()):
			receipts[index]["container"] = _skill_tooltip_draw_rect
			receipts[index]["scope"] = "tooltip"

	func _draw_text_left(font: Font, text: String, top_left: Vector2, font_size: int, color: Color) -> void:
		_record(font, text, top_left + Vector2(0, font_size), font_size)
		super._draw_text_left(font, text, top_left, font_size, color)

	func _draw_text_center(font: Font, text: String, center: Vector2, font_size: int, color: Color) -> void:
		var extent := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		_record(font, text, center + Vector2(-extent.x * 0.5, extent.y * 0.34), font_size)
		super._draw_text_center(font, text, center, font_size, color)

	func _record(font: Font, text: String, baseline: Vector2, font_size: int) -> void:
		if text.is_empty():
			return
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var ascent := font.get_ascent(font_size)
		var descent := font.get_descent(font_size)
		receipts.append({"text": text, "rect": Rect2(baseline - Vector2(0, ascent), Vector2(width, ascent + descent)), "container": container, "scope": scope, "size": font_size})


class TextPreview:
	extends Preview
	var receipts: Array[Dictionary] = []

	func _ready() -> void:
		set_process(false)

	func _draw() -> void:
		receipts.clear()
		_draw_nameplate(Color.WHITE, Color.WHITE)

	func _draw_left_text(font: Font, text: String, top_left: Vector2, font_size: int, color: Color) -> void:
		_record(font, text, top_left + Vector2(0, font_size), font_size)
		super._draw_left_text(font, text, top_left, font_size, color)

	func _draw_centered_text(font: Font, text: String, center: Vector2, font_size: int, color: Color) -> void:
		var extent := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		_record(font, text, center + Vector2(-extent.x * 0.5, extent.y * 0.34), font_size)
		super._draw_centered_text(font, text, center, font_size, color)

	func _record(font: Font, text: String, baseline: Vector2, font_size: int) -> void:
		if text.is_empty():
			return
		var extent := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var ascent := font.get_ascent(font_size)
		var descent := font.get_descent(font_size)
		receipts.append({"text": text, "rect": Rect2(baseline - Vector2(0, ascent), Vector2(extent.x, ascent + descent)), "container": Rect2(Vector2.ZERO, size), "scope": "preview", "size": font_size})


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(2020, 1246)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var screen := TextScreen.new()
	viewport.add_child(screen)
	var preview := TextPreview.new()
	viewport.add_child(preview)
	for locale in ["ko", "en", "zh", "ja", "es", "pt-BR", "ru"]:
		LanguageSettings.set_test_locale_override(locale)
		screen.characters = LanguageSettings.localize_character_list(Data.get_characters())
		screen.call("_refresh_visible_indices")
		screen.call("_prepare_hover_state")
		for resolution in [Vector2(2020, 1246), Vector2(1456, 1086), Vector2(900, 1200), Vector2(560, 900)]:
			screen.size = resolution
			screen.preview = preview
			screen.call("_update_preview_layout")
			screen.preview = null
			for index in range(screen.characters.size()):
				screen.selected_index = index
				screen.hovered_skill_index = 0
				preview.character = screen.characters[index]
				screen.queue_redraw()
				preview.queue_redraw()
				await process_frame
				await process_frame
				_draws += 1
				_check_receipts(screen.receipts, "%s/%s/%d" % [locale, resolution, index])
				_check_receipts(preview.receipts, "%s/%s/%d" % [locale, resolution, index])
				if Layout.full_body_rail_rect(resolution).has_area():
					var art_rect: Rect2 = screen.get("_full_body_art_rect")
					if art_rect.size.y < 120.0:
						_failures.append("%s desktop art card lost its minimum height" % locale)
					print("FB23_A1_ART locale=%s character=%d art_height=%.1f rows=%d" % [locale, index, art_rect.size.y, screen.get("_full_body_info_rows_drawn")])
	LanguageSettings.set_test_locale_override("")
	viewport.queue_free()
	await process_frame
	# 캐릭터 수는 선택 화면 데이터가 정본(5종 → 7종으로 늘어난 뒤에도 씰이 따라가도록 유도).
	var character_count: int = Data.get_characters().size()
	var expected_draws: int = 7 * character_count * 4
	if character_count < 5 or _draws != expected_draws:
		_failures.append("expected 7 locales x %d characters x 4 layouts, got %d" % [character_count, _draws])
	if _failures.is_empty():
		print("feedback23_a_character_text_seal: draws=%d measured_texts=%d overflow=0" % [_draws, _texts])
		print("feedback23_a_character_text_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _check_receipts(receipts: Array[Dictionary], label: String) -> void:
	if receipts.is_empty():
		_failures.append("%s production draw emitted no text receipts" % label)
	for receipt in receipts:
		_texts += 1
		var bounds: Rect2 = receipt.container
		var text_rect: Rect2 = receipt.rect
		if not bounds.grow(0.01).encloses(text_rect):
			_failures.append("%s %s text=%s size=%d text_rect=%s container=%s" % [label, receipt.scope, receipt.text, receipt.size, text_rect, bounds])
	for index in range(receipts.size()):
		if receipts[index].scope != "preview":
			continue
		for other in range(index + 1, receipts.size()):
			var first: Rect2 = receipts[index].rect
			var second: Rect2 = receipts[other].rect
			if first.intersects(second):
				_failures.append("%s preview text overlap: %s / %s rects=%s / %s" % [label, receipts[index].text, receipts[other].text, first, second])

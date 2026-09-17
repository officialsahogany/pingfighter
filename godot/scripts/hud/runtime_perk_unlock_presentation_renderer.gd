extends RefCounted

# Owns unlock showcase, prepared reveal textures and standalone unlock-swap chrome. Receives shared text/cards and the sampled presentation time.

const OverlayTextRenderer := preload("res://scripts/hud/runtime_perk_overlay_text_renderer.gd")

var _text: OverlayTextRenderer

const ChoiceCards := preload("res://scripts/hud/runtime_perk_choice_card_renderer.gd")

var _cards: ChoiceCards

const PresentationClock := preload("res://scripts/hud/runtime_perk_presentation_clock.gd")

var _clock: PresentationClock
const UnlockSwapChromeDrawer := preload("res://scripts/hud/unlock_swap_chrome_drawer.gd")

const UnlockSwapLayout := preload("res://scripts/characters/runtime_perk_unlock_swap_layout.gd")

const TutorialHintKeycapRenderer := preload("res://scripts/hud/tutorial_hint_keycap_renderer.gd")

const UNLOCK_SHOWCASE_PANEL_ASPECT := 1939.0 / 811.0

const UNLOCK_SHOWCASE_PANEL_MIN_WIDTH := 520.0

const UNLOCK_SHOWCASE_PANEL_MAX_WIDTH := 690.0

const UNLOCK_SHOWCASE_PANEL_HORIZONTAL_MARGIN := 84.0

const UNLOCK_SHOWCASE_TITLE_TEXT := "새 초식 습득!"

const UNLOCK_SHOWCASE_PROMPT_TEXT := "아무 키나 눌러 계속"

const MYTHIC_REVEAL_DURATION := 1.5

var _unlock_swap_chrome := UnlockSwapChromeDrawer.new()

var _unlock_showcase_panel_texture: Texture2D = null

var _mythic_reveal_lightburst_texture: Texture2D = null

var _mythic_reveal_smoke_texture: Texture2D = null


func _init(text: OverlayTextRenderer, cards: ChoiceCards, clock: PresentationClock) -> void:
	_text = text
	_cards = cards
	_clock = clock


func _draw_unlock_showcase(canvas: CanvasItem, snapshot: Dictionary, view_size: Vector2, icon_renderer: Object) -> void:
	var showcase: Dictionary = _get_dict(snapshot.get("unlock_showcase", {}))
	if not bool(showcase.get("active", false)):
		return
	var font: Font = _text._get_font()
	if font == null:
		return
	var age: float = float(showcase.get("age", 0.0))
	var alpha: float = clamp(age / 0.18, 0.0, 1.0)
	if alpha <= 0.001:
		return
	var skill_id: String = str(showcase.get("skill_id", ""))
	var skill_data: Dictionary = _get_dict(showcase.get("skill_data", {}))
	var choice: Dictionary = _get_dict(showcase.get("choice", {}))
	var color: Color = _get_color(skill_data.get("color", choice.get("icon_color", Color(90.0 / 255.0, 190.0 / 255.0, 1.0))))
	var skill_name: String = str(skill_data.get("korean", skill_data.get("name", choice.get("name", skill_id))))
	var how_to_use: String = _normalize_keycap_message(str(skill_data.get("how_to_use", "")))
	var motion_hint: String = str(skill_data.get("motion_hint", ""))
	var panel_width: float = min(max(UNLOCK_SHOWCASE_PANEL_MIN_WIDTH, view_size.x - UNLOCK_SHOWCASE_PANEL_HORIZONTAL_MARGIN), UNLOCK_SHOWCASE_PANEL_MAX_WIDTH)
	var panel_height: float = panel_width / UNLOCK_SHOWCASE_PANEL_ASPECT
	var panel_rect := Rect2(
		Vector2(floor((view_size.x - panel_width) * 0.5), floor((view_size.y - panel_height) * 0.5)),
		Vector2(panel_width, panel_height)
	)
	var pulse: float = 0.5 + 0.5 * sin(float(_clock._get_draw_msec()) * 0.006)
	_draw_unlock_showcase_backplate(canvas, panel_rect, color, alpha, pulse)

	var title_center := panel_rect.position + Vector2(panel_rect.size.x * 0.5, panel_rect.size.y * 0.165)
	_text._draw_text_centered(canvas, UNLOCK_SHOWCASE_TITLE_TEXT, title_center + Vector2(0.0, 1.0), 25, Color(color.r, color.g * 0.62, color.b, 0.24 * alpha))
	_text._draw_text_centered(canvas, UNLOCK_SHOWCASE_TITLE_TEXT, title_center, 25, Color(1.0, 235.0 / 255.0, 150.0 / 255.0, alpha))

	var icon_size: float = clamp(panel_rect.size.y * 0.31, 76.0, 92.0)
	var icon_center := panel_rect.position + Vector2(panel_rect.size.x * 0.157, panel_rect.size.y * 0.515)
	var icon_rect := Rect2(icon_center - Vector2(icon_size, icon_size) * 0.5, Vector2(icon_size, icon_size))
	canvas.draw_circle(icon_center, icon_size * (0.78 + 0.04 * pulse), Color(color.r, color.g, color.b, 0.14 * alpha))
	canvas.draw_circle(icon_center, icon_size * 0.62, Color(4.0 / 255.0, 7.0 / 255.0, 15.0 / 255.0, 0.82 * alpha))
	canvas.draw_arc(icon_center, icon_size * 0.63, 0.0, TAU, 32, Color(color.r, color.g, color.b, 0.66 * alpha), 2.0)
	var icon_choice := choice.duplicate(true)
	icon_choice["id"] = skill_id
	icon_choice["icon_id"] = skill_id
	icon_choice["icon_color"] = color
	_cards._draw_icon(canvas, icon_renderer, icon_choice, icon_rect.grow(-8.0), alpha)

	var text_left: float = panel_rect.position.x + panel_rect.size.x * 0.30
	var text_width: float = max(110.0, panel_rect.end.x - text_left - panel_rect.size.x * 0.075)
	var name_y: float = panel_rect.position.y + panel_rect.size.y * (0.49 if motion_hint != "" else 0.53)
	_text._draw_text_fitted(canvas, skill_name, Vector2(text_left, name_y), 30, Color(0.97, 0.99, 1.0, alpha), text_width, 18)
	if motion_hint != "":
		_text._draw_text_fitted(canvas, motion_hint, Vector2(text_left, name_y + 32.0), 15, Color(185.0 / 255.0, 205.0 / 255.0, 230.0 / 255.0, 0.94 * alpha), text_width, 11)

	if how_to_use != "":
		var keycap_y: float = panel_rect.position.y + panel_rect.size.y * 0.735
		var available_width: float = max(120.0, text_width)
		var keycap_font_size: int = TutorialHintKeycapRenderer.fit_font_size(font, how_to_use, available_width, 23, 13)
		TutorialHintKeycapRenderer.draw_centered_line(canvas, font, how_to_use, Vector2(text_left + text_width * 0.5, keycap_y), keycap_font_size, alpha)

	var blink: float = 0.55 + 0.45 * sin(float(_clock._get_draw_msec()) * 0.005)
	_text._draw_text_centered(
		canvas,
		UNLOCK_SHOWCASE_PROMPT_TEXT,
		Vector2(panel_rect.get_center().x, min(view_size.y - 26.0, panel_rect.end.y + 20.0)),
		14,
		Color(185.0 / 255.0, 200.0 / 255.0, 225.0 / 255.0, (0.58 + 0.34 * blink) * alpha)
	)


func _draw_unlock_showcase_backplate(canvas: CanvasItem, panel_rect: Rect2, color: Color, alpha: float, pulse: float) -> void:
	for grow in [12.0, 6.0]:
		canvas.draw_rect(panel_rect.grow(grow), Color(color.r, color.g, color.b, (0.055 + 0.035 * pulse) * alpha), false, max(1.0, 3.0 - grow * 0.12))
	var texture: Texture2D = _get_unlock_showcase_panel_texture()
	if texture != null:
		canvas.draw_texture_rect(texture, panel_rect, false, Color(1.0, 1.0, 1.0, alpha))
		return
	canvas.draw_rect(panel_rect, Color(12.0 / 255.0, 18.0 / 255.0, 32.0 / 255.0, 0.95 * alpha))
	canvas.draw_rect(panel_rect, Color(color.r, color.g, color.b, 0.76 * alpha), false, 2.4)
	canvas.draw_line(panel_rect.position + Vector2(24.0, panel_rect.size.y * 0.30), Vector2(panel_rect.end.x - 24.0, panel_rect.position.y + panel_rect.size.y * 0.30), Color(color.r, color.g, color.b, 0.34 * alpha), 1.0)


func _get_unlock_showcase_panel_texture() -> Texture2D:
	return _unlock_showcase_panel_texture


func _get_mythic_reveal_lightburst_texture() -> Texture2D:
	return _mythic_reveal_lightburst_texture


func _get_mythic_reveal_smoke_texture() -> Texture2D:
	return _mythic_reveal_smoke_texture


func _draw_mythic_reveal_backdrop(
	canvas: CanvasItem,
	_runtime_state: Object,
	choices: Array,
	view_size: Vector2,
	animation_time: float
) -> void:
	if canvas == null or view_size.x <= 1.0 or view_size.y <= 1.0:
		return
	if not _choices_include_mythic(choices):
		return
	var age: float = clampf(animation_time, 0.0, MYTHIC_REVEAL_DURATION)
	var alpha: float = clampf(age / 0.20, 0.0, 1.0) * clampf((MYTHIC_REVEAL_DURATION - age) / 0.72, 0.0, 1.0)
	if alpha <= 0.003:
		return
	var center := view_size * 0.5
	var base_size: float = max(view_size.x, view_size.y)
	var pulse: float = 0.5 + 0.5 * sin(float(_clock._get_draw_msec()) * 0.004)
	var lightburst: Texture2D = _get_mythic_reveal_lightburst_texture()
	if lightburst != null:
		var light_size := Vector2(base_size * (0.82 + 0.05 * pulse), base_size * (0.54 + 0.03 * pulse))
		canvas.draw_texture_rect(
			lightburst,
			Rect2(center - light_size * 0.5, light_size),
			false,
			Color(1.0, 1.0, 1.0, 0.42 * alpha)
		)
	else:
		canvas.draw_circle(center, base_size * 0.30, Color(1.0, 0.72, 0.18, 0.10 * alpha))
	var smoke: Texture2D = _get_mythic_reveal_smoke_texture()
	if smoke != null:
		var drift := Vector2(sin(float(_clock._get_draw_msec()) * 0.0017) * 18.0, -age * 12.0)
		var smoke_size := Vector2(base_size * 0.94, base_size * 0.50)
		canvas.draw_texture_rect(
			smoke,
			Rect2(center - smoke_size * 0.5 + drift, smoke_size),
			false,
			Color(1.0, 0.92, 0.72, 0.26 * alpha)
		)


func _choices_include_mythic(choices: Array) -> bool:
	for choice in choices:
		if choice is Dictionary and str(choice.get("rarity", "")).to_lower() == "mythic":
			return true
	return false


func _normalize_keycap_message(text: String) -> String:
	var words: Array = []
	for raw_word in text.split(" ", false):
		words.append(_normalize_joined_keycap_token(str(raw_word)))
	return " ".join(words)


func _normalize_joined_keycap_token(token: String) -> String:
	for separator in ["/", "-", "+"]:
		if token.find(separator) < 0:
			continue
		var pieces: PackedStringArray = token.split(separator, false)
		if pieces.size() < 2:
			continue
		var normalized: Array = []
		var all_key_tokens := true
		for piece in pieces:
			var clean_piece: String = str(piece).strip_edges()
			if clean_piece == "" or not TutorialHintKeycapRenderer.KEYCAP_TOKENS.has(clean_piece):
				all_key_tokens = false
				break
			normalized.append(clean_piece)
		if all_key_tokens:
			return (" %s " % separator).join(normalized)
	return token


func draw_standalone_unlock_swap_dialog(
	canvas: CanvasItem,
	runtime_state: Object,
	snapshot: Dictionary,
	view_size: Vector2,
	icon_renderer: Object = null
) -> bool:
	_text._prepare_text_caches()
	canvas.draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.0, 0.0, 20.0 / 255.0, 0.68))
	_draw_unlock_swap_dialog(canvas, runtime_state, snapshot, view_size, icon_renderer)
	return true


func build_unlock_swap_option_content_layout(rect: Rect2) -> Dictionary:
	return UnlockSwapLayout.build_option_content_layout(rect)


func get_unlock_swap_chrome_receipt() -> Dictionary:
	return _unlock_swap_chrome.last_receipt.duplicate(true)


func _draw_unlock_swap_dialog(canvas: CanvasItem, runtime_state: Object, snapshot: Dictionary, view_size: Vector2, icon_renderer: Object) -> void:
	var swap: Dictionary = _get_dict(snapshot.get("pending_unlock_swap", {}))
	var candidates: Array = _get_array(swap.get("candidates", []))
	if candidates.is_empty():
		return
	var selected_index: int = clampi(int(snapshot.get("unlock_swap_selected_index", 0)), 0, candidates.size() - 1)
	var layout: Dictionary = runtime_state.build_unlock_swap_layout(view_size)
	var rects: Array = runtime_state.get_unlock_swap_option_rects(view_size)
	var mouse: Vector2 = runtime_state.get_status_hover_mouse_pos() if runtime_state.has_method("get_status_hover_mouse_pos") else Vector2(-1, -1)
	_unlock_swap_chrome.draw(canvas, swap, selected_index, layout, rects, icon_renderer, mouse)


func _get_color(value: Variant) -> Color:
	if value is Color:
		return value
	return Color.WHITE


func _get_array(value: Variant) -> Array:
	if value is Array:
		return value
	return []


func _get_dict(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	return {}

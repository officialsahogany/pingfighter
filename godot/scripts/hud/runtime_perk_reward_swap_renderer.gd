extends RefCounted

# Owns reward Mugong replacement layout, options and modal painting. Uses existing shared unlock-option geometry and button/text/card owners.

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const OverlayTextRenderer := preload("res://scripts/hud/runtime_perk_overlay_text_renderer.gd")

var _text: OverlayTextRenderer

const ChoiceCards := preload("res://scripts/hud/runtime_perk_choice_card_renderer.gd")

var _cards: ChoiceCards

const OverlayButtons := preload("res://scripts/hud/runtime_perk_button_renderer.gd")

var _buttons: OverlayButtons

const PresentationClock := preload("res://scripts/hud/runtime_perk_presentation_clock.gd")

var _clock: PresentationClock
const UnlockSwapLayout := preload("res://scripts/characters/runtime_perk_unlock_swap_layout.gd")

const RuntimePerkTraditionalChrome := preload("res://scripts/hud/runtime_perk_traditional_chrome.gd")

const TowerRewardPickLocalization := preload(
	"res://scripts/tower_ascent/tower_reward_pick_localization.gd"
)

const TowerRewardPickMugongSwapLayout := preload(
	"res://scripts/tower_ascent/tower_reward_pick_mugong_swap_layout.gd"
)

var _tower_reward_mugong_swap_layout: Object = TowerRewardPickMugongSwapLayout.new()


func _init(text: OverlayTextRenderer, cards: ChoiceCards, buttons: OverlayButtons, clock: PresentationClock) -> void:
	_text = text
	_cards = cards
	_buttons = buttons
	_clock = clock


func build_tower_reward_mugong_swap_layout(
	view_size: Vector2,
	modal_model: Dictionary
) -> Dictionary:
	return _tower_reward_mugong_swap_layout.build_layout(
		_get_array(modal_model.get("candidates", [])).size(),
		view_size
	)


func get_tower_reward_mugong_swap_option_index_at(
	position: Vector2,
	view_size: Vector2,
	modal_model: Dictionary
) -> int:
	var layout: Dictionary = _get_dict(modal_model.get("layout", {}))
	if layout.is_empty():
		layout = build_tower_reward_mugong_swap_layout(view_size, modal_model)
	return int(_tower_reward_mugong_swap_layout.get_option_index_at(layout, position))


func is_tower_reward_mugong_swap_cancel_at(
	position: Vector2,
	view_size: Vector2,
	modal_model: Dictionary
) -> bool:
	var layout: Dictionary = _get_dict(modal_model.get("layout", {}))
	if layout.is_empty():
		layout = build_tower_reward_mugong_swap_layout(view_size, modal_model)
	return bool(_tower_reward_mugong_swap_layout.is_cancel_at(layout, position))


func draw_tower_reward_mugong_swap_modal(
	canvas: CanvasItem,
	modal_model: Dictionary,
	icon_renderer: Object,
	view_size: Vector2
) -> bool:
	if canvas == null:
		return false
	var candidates: Array = _get_array(modal_model.get("candidates", []))
	if candidates.is_empty():
		return false
	var layout: Dictionary = _get_dict(modal_model.get("layout", {}))
	if layout.is_empty():
		layout = build_tower_reward_mugong_swap_layout(view_size, modal_model)
	var panel_rect: Rect2 = _get_rect2(layout.get("panel_rect", Rect2()))
	if not panel_rect.has_area():
		return false
	canvas.draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.0, 0.0, 12.0 / 255.0, 0.78))
	RuntimePerkTraditionalChrome.draw_status_ledger(canvas, panel_rect, 1.0)
	var scale: float = float(layout.get("scale", 1.0))
	_text._draw_text_centered(
		canvas,
		str(modal_model.get(
			"title",
			TowerRewardPickLocalization.text("mugong_swap_title")
		)),
		_get_vector2(layout.get("title_pos", panel_rect.get_center())),
		clampi(int(round(24.0 * scale)), 16, 27),
		Color(1.0, 225.0 / 255.0, 125.0 / 255.0)
	)
	var new_name := str(modal_model.get("new_name", ""))
	_text._draw_text_centered(
		canvas,
		str(modal_model.get(
			"new_label",
			TowerRewardPickLocalization.text("mugong_swap_new_label", {"name": new_name})
		)),
		_get_vector2(layout.get("new_skill_pos", panel_rect.get_center())),
		clampi(int(round(15.0 * scale)), 11, 17),
		Color(210.0 / 255.0, 225.0 / 255.0, 240.0 / 255.0)
	)
	var selected_index: int = clampi(
		int(modal_model.get("selected_index", 0)),
		0,
		candidates.size() - 1
	)
	var option_rects: Array = _get_array(layout.get("option_rects", []))
	for index in range(mini(candidates.size(), option_rects.size())):
		if not (candidates[index] is Dictionary) or not (option_rects[index] is Rect2):
			continue
		_draw_tower_reward_mugong_swap_option(
			canvas,
			candidates[index] as Dictionary,
			option_rects[index] as Rect2,
			index == selected_index,
			icon_renderer
		)
	_text._draw_text_centered(
		canvas,
		str(modal_model.get(
			"hint_text",
			TowerRewardPickLocalization.text("mugong_swap_hint")
		)),
		_get_vector2(layout.get("hint_pos", panel_rect.end - Vector2(panel_rect.size.x * 0.5, 58.0))),
		clampi(int(round(13.0 * scale)), 10, 15),
		Color(170.0 / 255.0, 180.0 / 255.0, 210.0 / 255.0)
	)
	_buttons._draw_tower_reward_modal_button(
		canvas,
		_get_rect2(layout.get("cancel_rect", Rect2())),
		str(modal_model.get("cancel_text", TowerRewardPickLocalization.text("upgrade_back"))),
		true,
		false
	)
	return true


func _draw_tower_reward_mugong_swap_option(
	canvas: CanvasItem,
	candidate_model: Dictionary,
	rect: Rect2,
	selected: bool,
	icon_renderer: Object
) -> void:
	var entry: Dictionary = _get_dict(
		candidate_model.get("entry", candidate_model)
	).duplicate(true)
	var draw_id := str(candidate_model.get(
		"draw_key",
		entry.get("id", entry.get("_draw_id", ""))
	))
	entry["id"] = draw_id
	var locked := bool(candidate_model.get("locked", false))
	var pulse: float = 0.5 + 0.5 * sin(float(_clock._get_draw_msec()) * 0.006)
	if selected and not locked:
		canvas.draw_rect(
			rect.grow(6.0),
			Color(1.0, 190.0 / 255.0, 80.0 / 255.0, 0.18 + 0.10 * pulse),
			false,
			2.0
		)
	canvas.draw_rect(rect, Color(24.0 / 255.0, 31.0 / 255.0, 46.0 / 255.0, 0.96))
	var border_color := Color(1.0, 205.0 / 255.0, 90.0 / 255.0, 0.90 if selected else 0.42)
	if locked:
		border_color = Color(150.0 / 255.0, 150.0 / 255.0, 160.0 / 255.0, 0.70 if selected else 0.35)
	canvas.draw_rect(rect, border_color, false, 2.0 if selected else 1.2)
	var content_layout := build_unlock_swap_option_content_layout(rect)
	var icon_rect: Rect2 = _get_rect2(content_layout.get("icon_rect", Rect2()))
	canvas.draw_rect(icon_rect, Color(10.0 / 255.0, 14.0 / 255.0, 24.0 / 255.0, 0.88))
	_cards._draw_icon(canvas, icon_renderer, entry, icon_rect.grow(-4.0), 1.0)
	var label := str(candidate_model.get("name", entry.get("name", draw_id)))
	var rank_text := str(candidate_model.get(
		"rank_text",
		entry.get("_level_text", "")
	))
	if not rank_text.is_empty() and not locked:
		label = "%s  %s" % [label, rank_text]
	var label_layout := build_tower_reward_mugong_swap_label_layout(candidate_model, rect)
	var label_center: Vector2 = _get_vector2(label_layout.get("label_center", rect.get_center()))
	var label_font_size := int(label_layout.get("label_font_size", 14))
	var label_font: Font = _text._get_font()
	if label_font != null:
		# 라벨 자리는 가운데 앵커다. 왼쪽 정렬로 그리면 이름이 카드 중앙에서
		# 시작해 오른쪽 테두리 밖으로 넘친다(형제 unlock_swap_chrome_drawer 와 동일).
		var fit: Dictionary = _text._get_fitted_text(
			label_font,
			LanguageSettings.translate_text(label),
			label_font_size,
			10,
			float(label_layout.get("name_max_width", rect.size.x - 24.0))
		)
		var fitted_text := str(fit.get("text", ""))
		if not fitted_text.is_empty():
			var fitted_size := int(fit.get("font_size", label_font_size))
			var measured: Vector2 = _text._get_text_size(label_font, fitted_text, fitted_size)
			canvas.draw_string(
				label_font,
				Vector2(label_center.x - measured.x * 0.5, label_center.y),
				fitted_text,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				fitted_size,
				Color(0.66, 0.68, 0.74) if locked else Color(0.94, 0.97, 1.0)
			)
	if locked:
		# 잠금 칸: 아이콘·이름은 읽히되 선택 가능한 칸과 구분되도록 어둡게 덮고,
		# "교체 불가" 배지는 그 위에 통째로 얹는다(말줄임 없음).
		canvas.draw_rect(rect, Color(6.0 / 255.0, 8.0 / 255.0, 14.0 / 255.0, 0.48))
		var tag_rect: Rect2 = _get_rect2(label_layout.get("tag_rect", Rect2()))
		var locked_tag := str(label_layout.get("tag_text", ""))
		if tag_rect.has_area() and not locked_tag.is_empty():
			canvas.draw_rect(tag_rect, Color(10.0 / 255.0, 12.0 / 255.0, 20.0 / 255.0, 0.92))
			canvas.draw_rect(tag_rect, Color(0.86, 0.72, 0.42, 0.55), false, 1.0)
			_text._draw_text_right(
				canvas,
				locked_tag,
				_get_vector2(label_layout.get("tag_baseline", tag_rect.end)),
				int(label_layout.get("tag_font_size", 11)),
				Color(0.90, 0.76, 0.46, 0.98)
			)


func build_tower_reward_mugong_swap_label_layout(
	candidate_model: Dictionary,
	rect: Rect2
) -> Dictionary:
	# 이름은 카드 라벨 폭 전체를 가운데 정렬로 쓰고 말줄임한다. 잠금 칸의
	# "교체 불가" 태그는 이름 줄과 폭을 다투지 않도록 카드 우상단 배지 자리에
	# 통째로(말줄임 없이) 그린다. 이름과 한 문자열로 합치면 긴 합일 이름이
	# 말줄임될 때 태그가 먼저 잘려 사라진다.
	var content_layout := build_unlock_swap_option_content_layout(rect)
	var label_font_size := int(content_layout.get("label_font_size", 14))
	var full_width: float = rect.size.x - 24.0
	var label_center: Vector2 = _get_vector2(
		content_layout.get("label_baseline", rect.get_center())
	)
	var locked := bool(candidate_model.get("locked", false))
	var tag_text := str(candidate_model.get("locked_tag_text", "")) if locked else ""
	var tag_font_size: int = maxi(9, label_font_size - 3)
	var tag_width := 0.0
	var tag_rect := Rect2()
	var tag_baseline := Vector2.ZERO
	var font: Font = _text._get_font()
	if not tag_text.is_empty() and font != null:
		var translated_tag := LanguageSettings.translate_text(tag_text)
		tag_width = _text._get_text_size(font, translated_tag, tag_font_size).x
		var tag_height: float = font.get_height(tag_font_size)
		var pad_x := 5.0
		var pad_y := 2.0
		var tag_size := Vector2(tag_width + pad_x * 2.0, tag_height + pad_y * 2.0)
		tag_rect = Rect2(
			Vector2(rect.end.x - 6.0 - tag_size.x, rect.position.y + 6.0),
			tag_size
		)
		tag_baseline = Vector2(
			tag_rect.end.x - pad_x,
			tag_rect.position.y + pad_y + font.get_ascent(tag_font_size)
		)
	return {
		"label_baseline": label_center,
		"label_center": label_center,
		"label_font_size": label_font_size,
		"label_top": label_center.y - (font.get_ascent(label_font_size) if font != null else float(label_font_size)),
		"full_width": full_width,
		"name_max_width": full_width,
		"tag_text": tag_text,
		"tag_font_size": tag_font_size,
		"tag_width": tag_width,
		"tag_rect": tag_rect,
		"tag_baseline": tag_baseline,
	}


func build_unlock_swap_option_content_layout(rect: Rect2) -> Dictionary:
	return UnlockSwapLayout.build_option_content_layout(rect)


func _get_array(value: Variant) -> Array:
	if value is Array:
		return value
	return []


func _get_dict(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	return {}


func _get_vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value
	return Vector2.ZERO


func _get_rect2(value: Variant) -> Rect2:
	if value is Rect2:
		return value
	return Rect2()

extends RefCounted

# Owns Tower start-card screen painting using the same title/card/description/effect/tooltip presenters. The facade validates, starts timing and samples the shared clock before dispatch.

const OverlayTextRenderer := preload("res://scripts/hud/runtime_perk_overlay_text_renderer.gd")

var _text: OverlayTextRenderer

const ChoiceCards := preload("res://scripts/hud/runtime_perk_choice_card_renderer.gd")

var _cards: ChoiceCards

const CardDescriptions := preload("res://scripts/hud/runtime_perk_card_description_renderer.gd")

var _descriptions: CardDescriptions

const SelectionEffects := preload("res://scripts/hud/runtime_perk_selection_effect_renderer.gd")

var _effects: SelectionEffects

const TitlePresentation := preload("res://scripts/hud/runtime_perk_title_renderer.gd")

var _titles: TitlePresentation

const CardTooltipDispatch := preload("res://scripts/hud/runtime_perk_card_tooltip_dispatcher.gd")

var _tooltips: CardTooltipDispatch
const TowerAscentTuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")

const TOWER_START_NOTICE_OFFSET_Y := 24.0

const TOWER_START_COUNTDOWN_OFFSET_Y := 62.0


func _init(text: OverlayTextRenderer, cards: ChoiceCards, descriptions: CardDescriptions, effects: SelectionEffects, titles: TitlePresentation, tooltips: CardTooltipDispatch) -> void:
	_text = text
	_cards = cards
	_descriptions = descriptions
	_effects = effects
	_titles = titles
	_tooltips = tooltips


func draw_tower_start_card(
	canvas: CanvasItem,
	view_model: Dictionary,
	runtime_state: Object,
	_catalog: Object,
	icon_renderer: Object,
	view_size: Vector2,
	_snapshot: Dictionary,
	mouse_pos: Vector2,
	perf_logger: Object = null,
	sample_start: int = 0
) -> void:
	_text._prepare_text_caches()
	_perf_end(perf_logger, "draw.tower_start_card.prepare", sample_start)
	sample_start = _perf_begin(perf_logger)
	var animation_time := float(view_model.get("animation_time", 0.0))
	var alpha := clampf(
		animation_time / TowerAscentTuning.TEMP_START_CARD_INTRO_ANIM_SEC,
		0.0,
		1.0
	)
	var layout: Dictionary = _get_dict(view_model.get("layout", {}))
	var choices: Array = _get_array(view_model.get("choices", []))
	var rects: Array = _get_array(view_model.get("card_rects", []))
	var selected_index := int(view_model.get("selected_index", 0))
	var layout_scale := float(layout.get("layout_scale", 1.0))
	canvas.draw_rect(
		Rect2(Vector2.ZERO, view_size),
		Color(0.0, 0.0, 0.0, TowerAscentTuning.TEMP_START_CARD_BACKDROP_ALPHA),
		true
	)
	_effects._draw_particles(canvas, _snapshot)
	_titles._draw_title(
		canvas,
		_get_vector2(layout.get("title_pos", Vector2(view_size.x * 0.5, 72.0))),
		animation_time,
		minf(layout_scale, 1.0),
		str(view_model.get("title", ""))
	)
	_cards._sync_choice_visual_selection(choices, selected_index)
	_perf_end(perf_logger, "draw.tower_start_card.chrome", sample_start)
	sample_start = _perf_begin(perf_logger)
	var absorb_elapsed := float(view_model.get("absorb_elapsed_sec", -1.0))
	var absorb_duration := maxf(
		0.001,
		float(view_model.get("absorb_duration_sec", 1.0))
	)
	var absorb_progress := clampf(absorb_elapsed / absorb_duration, 0.0, 1.0)
	var absorption: Dictionary = _get_dict(view_model.get("absorption_effect", {}))
	for index in range(mini(choices.size(), rects.size())):
		if not (choices[index] is Dictionary) or not (rects[index] is Rect2):
			continue
		var choice := choices[index] as Dictionary
		var rect := rects[index] as Rect2
		var selected := index == selected_index
		var was_selected := bool(choice.get("start_card_selected", false))
		if was_selected and absorb_elapsed >= 0.0 and not absorption.is_empty():
			var animated_rect := _effects._build_tower_reward_absorbing_rect(rect, absorption)
			_effects._draw_tower_reward_absorption(canvas, rect, absorption)
			_cards._draw_card(
				canvas,
				choice,
				animated_rect,
				false,
				1.0,
				icon_renderer,
				_cards._choice_visual_blend(index),
				index
			)
			continue
		if was_selected and absorb_elapsed >= 0.0:
			var pulse := sin(absorb_progress * PI)
			canvas.draw_rect(
				rect.grow(4.0 + 8.0 * pulse),
				Color(0.96, 0.76, 0.32, (0.30 + 0.28 * pulse) * alpha),
				false,
				2.0 + pulse
			)
		_cards._draw_card(
			canvas,
			choice,
			rect,
			selected,
			animation_time,
			icon_renderer,
			_cards._choice_visual_blend(index),
			index
		)
		if not bool(choice.get("enabled", true)) and not was_selected:
			canvas.draw_rect(rect, Color(0.0, 0.0, 0.0, 0.46 * alpha), true)
	_perf_end(perf_logger, "draw.tower_start_card.cards", sample_start)
	sample_start = _perf_begin(perf_logger)
	_descriptions._draw_per_card_descriptions(
		canvas,
		runtime_state,
		choices,
		selected_index,
		layout,
		animation_time,
		_descriptions._hovered_card_index(view_model, mouse_pos)
	)
	_perf_end(perf_logger, "draw.tower_start_card.descriptions", sample_start)
	sample_start = _perf_begin(perf_logger)
	var hint_pos := _get_vector2(
		layout.get("hint_pos", Vector2(view_size.x * 0.5, view_size.y - 34.0))
	)
	_text._draw_text_centered(
		canvas,
		str(view_model.get("status_text", "")),
		hint_pos,
		clampi(int(round(16.0 * layout_scale)), 13, 21),
		Color(0.91, 0.86, 0.72, alpha)
	)
	var notice_text := str(view_model.get("random_autoselect_notice_text", ""))
	if not notice_text.is_empty():
		_text._draw_text_centered(
			canvas,
			notice_text,
			hint_pos + Vector2(0.0, TOWER_START_NOTICE_OFFSET_Y * layout_scale),
			clampi(int(round(14.0 * layout_scale)), 12, 18),
			Color(0.82, 0.80, 0.72, alpha)
		)
	var countdown_seconds := int(view_model.get("countdown_seconds", 0))
	if countdown_seconds > 0:
		_text._draw_text_centered(
			canvas,
			str(countdown_seconds),
			hint_pos + Vector2(0.0, TOWER_START_COUNTDOWN_OFFSET_Y * layout_scale),
			clampi(int(round(34.0 * layout_scale)), 26, 42),
			Color(0.96, 0.76, 0.32, alpha)
		)
	_perf_end(perf_logger, "draw.tower_start_card.footer", sample_start)
	sample_start = _perf_begin(perf_logger)
	# MC-D: 무공 카드는 카드 안에서 설명↔능력치 전환(위 descriptions). 떠 있는 패널은 초식 카드만.
	_tooltips._draw_hovered_tower_chosik_tooltip(canvas, view_model, view_size, mouse_pos)
	_perf_end(perf_logger, "draw.tower_start_card.tooltip", sample_start)


func _get_dict(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	return {}


func _get_array(value: Variant) -> Array:
	if value is Array:
		return value
	return []


func _get_rect2(value: Variant) -> Rect2:
	if value is Rect2:
		return value
	return Rect2()


func _get_vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value
	return Vector2.ZERO


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)

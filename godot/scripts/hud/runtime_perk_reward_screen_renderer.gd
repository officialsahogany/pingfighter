extends RefCounted

# Owns reward-pick screen composition, balance/acquisition rows and absorption draw receipts. Receives prepared presenters; preserves explicit status receipt and shared stat font/time forwarding.

const OverlayTextRenderer := preload("res://scripts/hud/runtime_perk_overlay_text_renderer.gd")

var _text: OverlayTextRenderer

const PresentationClock := preload("res://scripts/hud/runtime_perk_presentation_clock.gd")

var _clock: PresentationClock

const ChoiceCards := preload("res://scripts/hud/runtime_perk_choice_card_renderer.gd")

var _cards: ChoiceCards

const CardDescriptions := preload("res://scripts/hud/runtime_perk_card_description_renderer.gd")

var _descriptions: CardDescriptions

const OverlayButtons := preload("res://scripts/hud/runtime_perk_button_renderer.gd")

var _buttons: OverlayButtons

const SelectionEffects := preload("res://scripts/hud/runtime_perk_selection_effect_renderer.gd")

var _effects: SelectionEffects

const TitlePresentation := preload("res://scripts/hud/runtime_perk_title_renderer.gd")

var _titles: TitlePresentation

const CardTooltipDispatch := preload("res://scripts/hud/runtime_perk_card_tooltip_dispatcher.gd")

var _tooltips: CardTooltipDispatch

const RewardUpgrades := preload("res://scripts/hud/runtime_perk_reward_upgrade_renderer.gd")

var _upgrades: RewardUpgrades

const RewardSwap := preload("res://scripts/hud/runtime_perk_reward_swap_renderer.gd")

var _swap: RewardSwap

const StatusPanel := preload("res://scripts/hud/runtime_perk_status_panel_renderer.gd")

var _status_panel: StatusPanel

const StatsPanelRenderer := preload("res://scripts/hud/runtime_perk_stats_panel_renderer.gd")

var _stats_panel_renderer: StatsPanelRenderer
const MetaPerf := preload("res://scripts/core/meta_screen_perf.gd")

const RuntimePerkTraditionalChrome := preload("res://scripts/hud/runtime_perk_traditional_chrome.gd")

const CommonStarpointVisualHost := preload("res://scripts/effects/common_starpoint_visual_host.gd")

const MuhonCostGlyph := preload("res://scripts/hud/muhon_cost_glyph.gd")

const TowerRewardPickLocalization := preload(
	"res://scripts/tower_ascent/tower_reward_pick_localization.gd"
)

const TOWER_REWARD_BALANCE_FONT_SIZE := 52.0

const TOWER_REWARD_BALANCE_MIN_FONT_SIZE := 42

const TOWER_REWARD_BALANCE_ICON_FONT_RATIO := 0.92

const TOWER_REWARD_BALANCE_TEXT_GAP_ICON_RATIO := 0.42

const TOWER_REWARD_BALANCE_ROW_HEIGHT_FONT_RATIO := 1.32

const TOWER_REWARD_BALANCE_TITLE_OFFSET := 164.0

const TOWER_REWARD_BALANCE_RIGHT_MARGIN := 18.0

const TOWER_REWARD_BALANCE_OUTLINE_FONT_RATIO := 0.10

const TOWER_REWARD_ACQUISITION_FONT_RATIO := 0.65

const TOWER_REWARD_ACQUISITION_MIN_FONT_SIZE := 14

const TOWER_REWARD_ACQUISITION_TOP_GAP := 2.0

const TOWER_REWARD_ACQUISITION_ROW_HEIGHT_FONT_RATIO := 1.28

var _last_tower_reward_absorption_draw_receipt: Dictionary = {}

var _last_tower_reward_polish_receipt: Dictionary = {}


func _init(text: OverlayTextRenderer, clock: PresentationClock, cards: ChoiceCards, descriptions: CardDescriptions, buttons: OverlayButtons, effects: SelectionEffects, titles: TitlePresentation, tooltips: CardTooltipDispatch, upgrades: RewardUpgrades, swap: RewardSwap, status_panel: StatusPanel, stats_panel_renderer: StatsPanelRenderer) -> void:
	_text = text
	_clock = clock
	_cards = cards
	_descriptions = descriptions
	_buttons = buttons
	_effects = effects
	_titles = titles
	_tooltips = tooltips
	_upgrades = upgrades
	_swap = swap
	_status_panel = status_panel
	_stats_panel_renderer = stats_panel_renderer


func draw_tower_reward_pick(
	canvas: CanvasItem,
	view_model: Dictionary,
	runtime_state: Object,
	catalog: Object,
	icon_renderer: Object,
	view_size: Vector2,
	snapshot: Dictionary,
	mouse_pos: Vector2
) -> void:
	_text._prepare_text_caches()
	var animation_time := float(view_model.get("animation_time", 0.0))
	var alpha := clampf(animation_time / 0.18, 0.0, 1.0)
	var layout: Dictionary = _get_dict(view_model.get("layout", {}))
	var choices: Array = _get_array(view_model.get("choices", []))
	var rects: Array = _get_array(view_model.get("card_rects", []))
	var inline_modal: Dictionary = _get_dict(
		view_model.get("inline_modal", view_model.get("modal", {}))
	)
	var board_mouse_pos := mouse_pos if inline_modal.is_empty() else Vector2(-1.0, -1.0)
	var reward_hover_preview := _status_panel._resolve_tower_reward_hover_preview(
		choices,
		rects,
		board_mouse_pos,
		snapshot
	)
	var absorption_by_slot: Dictionary = _tower_reward_absorption_by_slot(view_model)
	var absorption_target_keys: Dictionary = {}
	var absorption_target_key_list: Array[String] = []
	var absorption_trail_counts: Array[int] = []
	var absorption_static_hud_lod := false
	var absorption_high_refresh_lod := false
	var continue_enabled := bool(view_model.get("continue_enabled", true))
	var continue_blocked_reason := str(view_model.get(
		"continue_blocked_reason",
		""
	))
	for effect_value: Variant in _get_array(
		view_model.get("purchase_absorption_effects", [])
	):
		var effect := _get_dict(effect_value)
		var target_key := str(effect.get("target_key", ""))
		if (
			bool(effect.get("blank_destination_cell", false))
			and not target_key.is_empty()
		):
			absorption_target_keys[target_key] = true
			if target_key not in absorption_target_key_list:
				absorption_target_key_list.append(target_key)
		absorption_trail_counts.append(int(effect.get("trail_count", 3)))
		absorption_static_hud_lod = (
			absorption_static_hud_lod
			or bool(effect.get("static_hud_lod", false))
		)
		absorption_high_refresh_lod = (
			absorption_high_refresh_lod
			or bool(effect.get("high_refresh_lod", false))
		)
	var absorption_draw_sequence: Array[String] = []
	_last_tower_reward_absorption_draw_receipt = {
		"flight_count": 0,
		"blanked_target_count": 0,
		"blanked_target_keys": [],
		"target_keys": absorption_target_key_list.duplicate(),
		"overlay_after_ledger": false,
		"draw_sequence": absorption_draw_sequence,
		"static_hud_lod": absorption_static_hud_lod,
		"high_refresh_lod": absorption_high_refresh_lod,
		"trail_counts": absorption_trail_counts,
		"continue_enabled": continue_enabled,
		"continue_blocked": not continue_enabled,
		"continue_blocked_reason": continue_blocked_reason,
	}
	var selected_index := int(view_model.get("selected_index", 0))
	var reward_part_start := MetaPerf.begin()
	RuntimePerkTraditionalChrome.draw_backdrop(
		canvas,
		view_size,
		alpha,
		_cards._traditional_ornament_atlas_texture
	)
	MetaPerf.finish("renderer.backdrop", reward_part_start)
	reward_part_start = MetaPerf.begin()
	_effects._draw_particles(canvas, snapshot)
	var font := _text._get_font()
	var title_pos := _get_vector2(layout.get("title_pos", Vector2(view_size.x * 0.5, 72.0)))
	var layout_scale := float(layout.get("layout_scale", 1.0))
	var reward_title_scale := minf(layout_scale, 1.0)
	var top_bar: Dictionary = _get_dict(view_model.get("top_bar_layout", {}))
	var board_rect: Rect2 = top_bar.get("board_rect", Rect2())
	var caption := build_tower_reward_caption(view_model, view_size)
	var caption_rect: Rect2 = caption.title_caption_rect
	title_pos = caption_rect.get_center()
	_last_tower_reward_polish_receipt = caption.duplicate()
	canvas.draw_string(font, caption.baseline, str(view_model.get("title", "")),
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, int(caption.font_size), Color(0.93, 0.80, 0.50, alpha))
	var balance_rows := build_tower_reward_balance_rows(
		view_size,
		title_pos,
		reward_title_scale,
		str(view_model.get("balance_text", ""))
	)
	for balance_row in balance_rows:
		if not board_rect.has_area():
			_draw_tower_reward_balance_row(canvas, balance_row, alpha)
	var acquisition_rows := build_tower_reward_acquisition_rows(
		view_size,
		balance_rows,
		str(view_model.get("acquisition_text", ""))
	)
	for acquisition_row in acquisition_rows:
		_draw_tower_reward_acquisition_row(canvas, acquisition_row, alpha)
	_last_tower_reward_polish_receipt["acquisition_rows"] = acquisition_rows
	MetaPerf.finish("renderer.title_text_particles", reward_part_start)
	reward_part_start = MetaPerf.begin()
	_cards._sync_choice_visual_selection(choices, selected_index)
	var deferred_absorptions: Array[Dictionary] = []
	for index in range(mini(choices.size(), rects.size())):
		if not (choices[index] is Dictionary) or not (rects[index] is Rect2):
			continue
		var choice := choices[index] as Dictionary
		var rect := rects[index] as Rect2
		var selected := index == selected_index
		var spent := bool(choice.get("reward_pick_spent", false))
		var absorption: Dictionary = _get_dict(absorption_by_slot.get(index, {}))
		if spent:
			if not absorption.is_empty():
				deferred_absorptions.append({
					"choice": choice,
					"rect": rect,
					"effect": absorption,
					"choice_index": index,
				})
			continue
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
		var strip := Rect2(rect.position + Vector2(0.0, rect.size.y + 3.0), Vector2(rect.size.x, 28.0))
		var enabled := bool(choice.get("reward_pick_enabled", true))
		canvas.draw_rect(strip, Color(0.07, 0.055, 0.04, 0.92 * alpha), true)
		canvas.draw_rect(strip, Color(0.74, 0.55, 0.25, 0.85 * alpha), false, 1.0)
		var strip_color := (
			Color(0.62, 0.62, 0.62, alpha)
			if spent or not enabled
			else Color(0.96, 0.84, 0.52, alpha)
		)
		if not spent and choice.has("reward_pick_cost"):
			# Card price reads "<amount> <soul orb>"; the localized
			# `reward_pick_price_text` stays for receipts and tooltips.
			MuhonCostGlyph.draw_aligned(
				canvas,
				font,
				int(choice.get("reward_pick_cost", 0)),
				strip.position + Vector2(0.0, 21.0),
				strip.size.x,
				HORIZONTAL_ALIGNMENT_CENTER,
				19,
				strip_color
			)
		else:
			canvas.draw_string(
				font,
				strip.position + Vector2(0.0, 20.0),
				str(view_model.get("spent_text", "")) if spent else str(choice.get("reward_pick_price_text", "")),
				HORIZONTAL_ALIGNMENT_CENTER,
				strip.size.x,
				16,
				strip_color
			)
		if not enabled:
			canvas.draw_rect(rect, Color(0.02, 0.02, 0.025, 0.28 * alpha), true)
	MetaPerf.finish("renderer.cards", reward_part_start)
	reward_part_start = MetaPerf.begin()
	_descriptions._draw_per_card_descriptions(
		canvas,
		runtime_state,
		choices,
		selected_index,
		layout,
		animation_time,
		_descriptions._hovered_card_index(view_model, board_mouse_pos)
	)
	MetaPerf.finish("renderer.descriptions", reward_part_start)
	reward_part_start = MetaPerf.begin()
	_draw_status_panel(
		canvas,
		runtime_state,
		snapshot,
		catalog,
		_get_rect2(layout.get("panel_rect", Rect2())),
		icon_renderer,
		view_size,
		board_mouse_pos,
		int(view_model.get("reward_session_id", -1)),
		reward_hover_preview,
		(
			_get_dict(view_model.get("status_interaction_model", {}))
			if reward_hover_preview.is_empty()
			else {}
		),
		str(view_model.get(
			"status_title",
			TowerRewardPickLocalization.text("owned_upgrade_title")
		)),
		str(view_model.get(
			"status_upgrade_cta",
			TowerRewardPickLocalization.text("owned_upgrade_cta")
		)),
		str(view_model.get(
			"status_max_rank_text",
			TowerRewardPickLocalization.text("upgrade_max_rank")
		)),
		absorption_target_keys,
		true
	)
	MetaPerf.finish("renderer.status_panel", reward_part_start)
	reward_part_start = MetaPerf.begin()
	absorption_draw_sequence.append("ledger")
	for deferred_value: Dictionary in deferred_absorptions:
		var deferred_choice := _get_dict(deferred_value.get("choice", {}))
		var source_rect := _get_rect2(deferred_value.get("rect", Rect2()))
		var absorption := _get_dict(deferred_value.get("effect", {}))
		if str(absorption.get("destination_kind", "")) == "top_bar_muhon":
			continue # The late pass paints this flight above the top bar.
		var choice_index := int(deferred_value.get("choice_index", -1))
		var animated_rect := _effects._build_tower_reward_absorbing_rect(
			source_rect,
			absorption
		)
		_effects._draw_tower_reward_absorption(canvas, source_rect, absorption)
		_cards._draw_card(
			canvas,
			deferred_choice,
			animated_rect,
			false,
			1.0,
			icon_renderer,
			_cards._choice_visual_blend(choice_index),
			choice_index
		)
		absorption_draw_sequence.append("flight:%d" % choice_index)
	_last_tower_reward_absorption_draw_receipt["flight_count"] = (
		deferred_absorptions.size()
	)
	_last_tower_reward_absorption_draw_receipt["overlay_after_ledger"] = (
		not deferred_absorptions.is_empty()
		and not absorption_draw_sequence.is_empty()
		and absorption_draw_sequence[0] == "ledger"
	)
	_draw_stats_band(
		canvas,
		runtime_state,
		snapshot,
		_get_rect2(layout.get("stats_rect", Rect2())),
		view_size,
		icon_renderer,
		board_mouse_pos,
		choices,
		rects,
		true
	)
	_last_tower_reward_polish_receipt.merge(_stats_panel_renderer.get_reward_stats_title_receipt())
	MetaPerf.finish("renderer.absorption_stats", reward_part_start)
	var continue_rect := _get_rect2(view_model.get("continue_rect", Rect2()))
	const CONTINUE_FONT_SIZE := 28
	var continue_baseline := Vector2(continue_rect.position.x,
		continue_rect.get_center().y + float(CONTINUE_FONT_SIZE) * 0.36)
	_last_tower_reward_polish_receipt["continue_rect"] = continue_rect
	_last_tower_reward_polish_receipt["continue_font_size"] = CONTINUE_FONT_SIZE
	_last_tower_reward_polish_receipt["continue_baseline"] = continue_baseline
	var status_size := _titles._get_title_text_size(font, 14, str(view_model.get("status_text", "")))
	_last_tower_reward_polish_receipt["status_text_rect"] = Rect2(
		Vector2(continue_rect.position.x - 22.0 - status_size.x,
			continue_rect.get_center().y + 5.0 - font.get_ascent(14)), status_size)
	_last_tower_reward_polish_receipt["status_counter_text_count"] = int(
		_status_panel._last_tower_reward_status_badge_draw_receipt.get("status_counter_text_count", 0))
	_buttons._hwangyeok_unified_button_drawer.draw_chrome(
		canvas, continue_rect, continue_enabled, true,
		continue_rect.has_point(board_mouse_pos),
		continue_rect.has_point(board_mouse_pos) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),
		false
	)
	canvas.draw_string(
		font,
		continue_baseline,
		str(view_model.get("continue_text", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		continue_rect.size.x,
		CONTINUE_FONT_SIZE,
		(
			Color(0.98, 0.92, 0.76, alpha)
			if continue_enabled
			else Color(0.58, 0.56, 0.50, 0.82 * alpha)
		)
	)
	canvas.draw_string(
		font,
		Vector2(36.0, continue_rect.get_center().y + 5.0),
		str(view_model.get("status_text", "")),
		HORIZONTAL_ALIGNMENT_RIGHT,
		maxf(0.0, continue_rect.position.x - 58.0),
		14,
		Color(0.82, 0.80, 0.72, alpha)
	)
	# MC-D: 무공 카드는 카드 안에서 설명↔능력치 전환(위 descriptions). 떠 있는 패널은 초식 카드만.
	_tooltips._draw_hovered_tower_chosik_tooltip(canvas, view_model, view_size, board_mouse_pos)
	if not inline_modal.is_empty():
		_draw_tower_reward_inline_modal(
			canvas,
			inline_modal,
			icon_renderer,
			view_size
		)
	else:
		_upgrades.reset_tower_reward_upgrade_success_fx()


func get_tower_reward_polish_receipt() -> Dictionary:
	return _last_tower_reward_polish_receipt.duplicate(true)


func build_tower_reward_caption(view_model: Dictionary, view_size: Vector2) -> Dictionary:
	var layout := _get_dict(view_model.get("layout", {}))
	var font := _text._get_font()
	var font_size := clampi(int(round(20.0 * minf(float(layout.get("layout_scale", 1.0)), 1.0))), 16, 22)
	var title := str(view_model.get("title", ""))
	var text_size := _titles._get_title_text_size(font, font_size, title)
	var center := _get_vector2(layout.get("title_pos", Vector2(view_size.x * 0.5, 72.0)))
	var board: Rect2 = _get_dict(view_model.get("top_bar_layout", {})).get("board_rect", Rect2())
	var first_drawn_y := INF
	var drawn_rects: Array[Rect2] = []
	var cards := _get_array(view_model.get("card_rects", []))
	for index in range(cards.size()):
		var rect := _get_rect2(cards[index])
		# Reserve the full selection lift, including the outgoing card during hover transitions.
		var drawn_size := rect.size * (1.0 + ChoiceCards.CARD_SELECTION_SCALE)
		var drawn := Rect2(rect.get_center() - Vector2(0.0, ChoiceCards.CARD_SELECTION_LIFT) - drawn_size * 0.5, drawn_size)
		drawn_rects.append(drawn)
		first_drawn_y = minf(first_drawn_y, drawn.position.y)
	if board.has_area() and is_finite(first_drawn_y):
		center.y = (board.end.y + first_drawn_y) * 0.5
		if first_drawn_y - board.end.y < float(font_size) + 6.0:
			center.y = board.end.y + 4.0 + text_size.y * 0.5
	var rect := Rect2(Vector2(view_size.x * 0.5, center.y) - text_size * 0.5, text_size)
	return {"title_caption_rect": rect, "font_size": font_size,
		"baseline": rect.position + Vector2(0.0, font.get_ascent(font_size)),
		"board_rect": board, "drawn_card_rects": drawn_rects}


func draw_tower_reward_top_bar_absorptions(
	canvas: CanvasItem,
	view_model: Dictionary,
	icon_renderer: Object
) -> void:
	var choices: Array = _get_array(view_model.get("choices", []))
	var rects: Array = _get_array(view_model.get("card_rects", []))
	for value: Variant in _get_array(view_model.get("purchase_absorption_effects", [])):
		var effect := _get_dict(value)
		if str(effect.get("destination_kind", "")) != "top_bar_muhon":
			continue
		var index := int(effect.get("slot_index", -1))
		if index < 0 or index >= choices.size() or index >= rects.size():
			continue
		var source: Rect2 = rects[index]
		_effects._draw_tower_reward_absorption(canvas, source, effect)
		_cards._draw_card(
			canvas, choices[index], _effects._build_tower_reward_absorbing_rect(source, effect),
			false, 1.0, icon_renderer, _cards._choice_visual_blend(index), index
		)


func _draw_tower_reward_inline_modal(
	canvas: CanvasItem,
	modal_model: Dictionary,
	icon_renderer: Object,
	view_size: Vector2
) -> void:
	match str(modal_model.get("kind", "")):
		"upgrade", "chosik_socket":
			_upgrades.draw_tower_reward_upgrade_modal(canvas, modal_model, icon_renderer, view_size)
		"mugong_replace", "mugong_swap":
			_swap.draw_tower_reward_mugong_swap_modal(canvas, modal_model, icon_renderer, view_size)


func build_tower_reward_balance_rows(
	view_size: Vector2,
	title_pos: Vector2,
	title_scale: float,
	text: String
) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var font := _text._get_font()
	if font == null or text.is_empty() or view_size.x <= 0.0 or view_size.y <= 0.0:
		return rows
	var safe_scale := maxf(0.1, title_scale)
	var font_size := maxi(
		TOWER_REWARD_BALANCE_MIN_FONT_SIZE,
		int(round(TOWER_REWARD_BALANCE_FONT_SIZE * safe_scale))
	)
	var icon_size := float(font_size) * TOWER_REWARD_BALANCE_ICON_FONT_RATIO
	var text_gap := icon_size * TOWER_REWARD_BALANCE_TEXT_GAP_ICON_RATIO
	var font_ascent := font.get_ascent(font_size)
	var font_descent := font.get_descent(font_size)
	var row_height := maxf(
		float(font_size) * TOWER_REWARD_BALANCE_ROW_HEIGHT_FONT_RATIO,
		font_ascent + font_descent
	)
	var text_size := font.get_string_size(
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size
	)
	var row_width := icon_size + text_gap + text_size.x
	var row_rect := Rect2(
		Vector2(
			title_pos.x + TOWER_REWARD_BALANCE_TITLE_OFFSET * safe_scale,
			title_pos.y - row_height * 0.5
		),
		Vector2(row_width, row_height)
	)
	var right_margin := TOWER_REWARD_BALANCE_RIGHT_MARGIN * safe_scale
	if (
		row_rect.position.x < 0.0
		or row_rect.position.y < 0.0
		or row_rect.end.x > view_size.x - right_margin
		or row_rect.end.y > view_size.y
	):
		return rows
	var icon_center := Vector2(
		row_rect.position.x + icon_size * 0.5,
		row_rect.get_center().y
	)
	var text_left := icon_center.x + icon_size * 0.5 + text_gap
	var text_baseline_y := (
		row_rect.get_center().y + (font_ascent - font_descent) * 0.5
	)
	var text_glyph_bounds := Rect2(
		Vector2(text_left, text_baseline_y - font_ascent),
		Vector2(text_size.x, font_ascent + font_descent)
	)
	rows.append({
		"rect": row_rect,
		"icon_center": icon_center,
		"icon_size": icon_size,
		"text": text,
		"text_rect": Rect2(
			Vector2(text_left, row_rect.position.y),
			Vector2(maxf(0.0, row_rect.end.x - text_left), row_rect.size.y)
		),
		"font_size": font_size,
		"text_baseline": Vector2(text_left, text_baseline_y),
		"text_glyph_bounds": text_glyph_bounds,
		"icon_text_center_delta_y": absf(
			icon_center.y - text_glyph_bounds.get_center().y
		),
	})
	return rows


func _draw_tower_reward_balance_row(
	canvas: CanvasItem,
	row: Dictionary,
	alpha: float
) -> void:
	var rect: Rect2 = row.get("rect", Rect2())
	var icon_center: Vector2 = row.get("icon_center", rect.get_center())
	var icon_size := float(row.get("icon_size", 0.0))
	CommonStarpointVisualHost.draw_muhon_fallback(
		canvas,
		icon_center,
		icon_size * 0.34,
		alpha,
		0.72,
		false,
		0.0
	)
	var text_rect: Rect2 = row.get("text_rect", rect)
	var font_size := int(row.get("font_size", TOWER_REWARD_BALANCE_MIN_FONT_SIZE))
	var font := _text._get_font()
	if font == null:
		return
	var baseline: Vector2 = row.get(
		"text_baseline",
		Vector2(
			text_rect.position.x,
			text_rect.get_center().y
			+ (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
		)
	)
	var outline_size := maxi(
		1,
		int(round(float(font_size) * TOWER_REWARD_BALANCE_OUTLINE_FONT_RATIO))
	)
	canvas.draw_string_outline(
		font,
		baseline,
		str(row.get("text", "")),
		HORIZONTAL_ALIGNMENT_LEFT,
		text_rect.size.x,
		font_size,
		outline_size,
		Color(0.02, 0.015, 0.01, alpha * 0.92)
	)
	canvas.draw_string(
		font,
		baseline,
		str(row.get("text", "")),
		HORIZONTAL_ALIGNMENT_LEFT,
		text_rect.size.x,
		font_size,
		Color(0.96, 0.82, 0.45, alpha)
	)


func build_tower_reward_acquisition_rows(
	view_size: Vector2,
	balance_rows: Array[Dictionary],
	text: String
) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var font := _text._get_font()
	if font == null or text.is_empty() or balance_rows.size() != 1:
		return rows
	var balance_row: Dictionary = balance_rows[0]
	var balance_rect: Rect2 = balance_row.get("rect", Rect2())
	var balance_text_rect: Rect2 = balance_row.get("text_rect", balance_rect)
	var balance_font_size := int(balance_row.get(
		"font_size",
		TOWER_REWARD_BALANCE_MIN_FONT_SIZE
	))
	var font_size := maxi(
		TOWER_REWARD_ACQUISITION_MIN_FONT_SIZE,
		int(round(float(balance_font_size) * TOWER_REWARD_ACQUISITION_FONT_RATIO))
	)
	var row_height := float(font_size) * TOWER_REWARD_ACQUISITION_ROW_HEIGHT_FONT_RATIO
	var text_size := font.get_string_size(
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size
	)
	var row_rect := Rect2(
		Vector2(
			balance_text_rect.position.x,
			balance_rect.end.y + TOWER_REWARD_ACQUISITION_TOP_GAP
		),
		Vector2(text_size.x, row_height)
	)
	if (
		row_rect.position.x < 0.0
		or row_rect.position.y < 0.0
		or row_rect.end.x > view_size.x - TOWER_REWARD_BALANCE_RIGHT_MARGIN
		or row_rect.end.y > view_size.y
	):
		return rows
	rows.append({
		"rect": row_rect,
		"text": text,
		"font_size": font_size,
	})
	return rows


func _draw_tower_reward_acquisition_row(
	canvas: CanvasItem,
	row: Dictionary,
	alpha: float
) -> void:
	var font := _text._get_font()
	if font == null:
		return
	var rect: Rect2 = row.get("rect", Rect2())
	var font_size := int(row.get("font_size", TOWER_REWARD_ACQUISITION_MIN_FONT_SIZE))
	var baseline := Vector2(
		rect.position.x,
		rect.position.y + (rect.size.y - float(font_size)) * 0.5 + font.get_ascent(font_size)
	)
	var text := str(row.get("text", ""))
	canvas.draw_string_outline(
		font,
		baseline,
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		rect.size.x,
		font_size,
		1,
		Color(0.02, 0.015, 0.01, alpha * 0.88)
	)
	canvas.draw_string(
		font,
		baseline,
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		rect.size.x,
		font_size,
		Color(0.91, 0.76, 0.44, alpha)
	)


func _tower_reward_absorption_by_slot(view_model: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for value in _get_array(view_model.get("purchase_absorption_effects", [])):
		var effect: Dictionary = _get_dict(value)
		var slot_index: int = int(effect.get("slot_index", -1))
		if slot_index >= 0:
			result[slot_index] = effect
	return result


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


func _draw_status_panel(
	canvas: CanvasItem,
	runtime_state: Object,
	snapshot: Dictionary,
	catalog: Object,
	rect: Rect2,
	icon_renderer: Object,
	view_size: Vector2 = Vector2.ZERO,
	mouse_pos_override: Variant = null,
	reward_session_id: int = -1,
	reward_hover_preview: Dictionary = {},
	interaction_model: Dictionary = {},
	title_text: String = "",
	upgrade_cta_text: String = "",
	max_rank_text: String = "",
	absorption_target_keys: Dictionary = {},
	owner_raw_projection: bool = false
) -> void:
	_status_panel._draw_status_panel(
		canvas,
		runtime_state,
		snapshot,
		catalog,
		rect,
		icon_renderer,
		view_size,
		mouse_pos_override,
		reward_session_id,
		reward_hover_preview,
		interaction_model,
		title_text,
		upgrade_cta_text,
		max_rank_text,
		absorption_target_keys,
		owner_raw_projection,
		_last_tower_reward_absorption_draw_receipt
	)


func _draw_stats_band(
	canvas: CanvasItem,
	runtime_state: Object,
	snapshot: Dictionary,
	rect: Rect2,
	view_size: Vector2 = Vector2.ZERO,
	icon_renderer: Object = null,
	mouse_pos_override: Variant = null,
	preview_choices: Array = [],
	preview_card_rects: Array = [],
	reward_personal_title: bool = false
) -> void:
	_stats_panel_renderer._draw_stats_band(
		canvas,
		runtime_state,
		snapshot,
		rect,
		view_size,
		icon_renderer,
		mouse_pos_override,
		preview_choices,
		preview_card_rects,
		_text._get_font(),
		_clock._get_draw_msec(),
		reward_personal_title
	)

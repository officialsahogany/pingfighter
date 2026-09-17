extends RefCounted

# Owns Tower service-card layouts, hover cache, canonical/hero painting and feedback receipts. Receives shared text, labels, cards and icons.

const OverlayTextRenderer := preload("res://scripts/hud/runtime_perk_overlay_text_renderer.gd")

var _text: OverlayTextRenderer

const ChoiceLabels := preload("res://scripts/hud/runtime_perk_choice_labels.gd")

var _labels: ChoiceLabels

const ChoiceCards := preload("res://scripts/hud/runtime_perk_choice_card_renderer.gd")

var _cards: ChoiceCards

const TowerCardIcons := preload("res://scripts/hud/runtime_perk_tower_card_icon_renderer.gd")

var _icons: TowerCardIcons
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const RuntimePerkTraditionalChrome := preload("res://scripts/hud/runtime_perk_traditional_chrome.gd")

const TowerAscentNodeModalLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd"
)

const TOWER_NODE_HOVER_ICON_SCALE := 1.08

const TOWER_NODE_HOVER_LIFT := 5.0

const TOWER_NODE_HOVER_DETAIL_ROW_LIMIT := 3

const TOWER_NODE_COMPACT_CARD_MAX_ASPECT := 0.70

const TOWER_NODE_COMPACT_CARD_BASE_WIDTH := 216.66667

const TOWER_NODE_COMPACT_CARD_BASE_HEIGHT := 106.0

const TOWER_NODE_DESCRIPTION_ROW_LIMIT := 3

const TOWER_NODE_BONUS_BADGE_ROW_LIMIT := 1

var _tower_node_hover_layout_signature := 0

var _tower_node_hover_layout_model: Dictionary = {}

var _tower_node_hover_layout_build_count := 0

var _tower_node_feedback_dynamic_layer_draw_count := 0


func _init(text: OverlayTextRenderer, labels: ChoiceLabels, cards: ChoiceCards, icons: TowerCardIcons) -> void:
	_text = text
	_labels = labels
	_cards = cards
	_icons = icons


func build_tower_node_card_text_layout(
	action: Dictionary,
	rect: Rect2,
	visual_state: Dictionary = {}
) -> Dictionary:
	_text._prepare_text_caches()
	var choice := _tower_node_card_choice(action)
	var description := str(choice.get("description", "")).strip_edges()
	if description.is_empty():
		description = str(choice.get("detail", "")).strip_edges()
	# The card rect is already in screen space. An absolute pixel-height gate
	# would flip back to the legacy layout at a large Vulkan viewport, so the
	# compact service-card profile is identified by its scale-invariant aspect.
	var compact_card := (
		rect.size.y / maxf(1.0, rect.size.x)
		<= TOWER_NODE_COMPACT_CARD_MAX_ASPECT
	)
	var compact_scale := (
		maxf(0.01, minf(
			rect.size.x / TOWER_NODE_COMPACT_CARD_BASE_WIDTH,
			rect.size.y / TOWER_NODE_COMPACT_CARD_BASE_HEIGHT
		))
		if compact_card
		else 1.0
	)
	var font_size := (
		clampi(int(round(12.0 * compact_scale)), 11, 18)
		if compact_card
		else clampi(int(round(rect.size.x * 0.056)), 11, 13)
	)
	var training_c01_chrome := bool(visual_state.get("training_c01_chrome", false))
	var text_width := (
		maxf(24.0, rect.size.x * 0.63)
		if training_c01_chrome
		else maxf(24.0, rect.size.x - (22.0 if compact_card else 28.0))
	)
	var text_font := (
		_text._get_tower_node_compact_font(compact_scale)
		if compact_card
		else _text._get_font()
	)
	var description_wrap := _text._wrap_text_px_with_budget(
		description,
		font_size,
		text_width,
		TOWER_NODE_DESCRIPTION_ROW_LIMIT,
		text_font
	)
	var description_rows: Array = description_wrap.get("lines", [])
	var unreserved_description_row_count := description_rows.size()
	var unavailable_reason_row_reserved := (
		compact_card
		and not bool(action.get("enabled", true))
		and not str(action.get("unavailable_reason", "")).strip_edges().is_empty()
		and not description_rows.is_empty()
	)
	var unavailable_reason_row_omitted_count := 0
	if unavailable_reason_row_reserved:
		# GRT-021: the unavailable receipt owns the lower compact text lane. Yield
		# one complete description row; vertically clipping the last row can turn
		# its remaining glyphs into a different promise. At the 760px logical size
		# the same sentence may wrap to one extra row, so keep yielding whole rows
		# until the last retained baseline clears the fixed receipt lane.
		while not description_rows.is_empty():
			description_rows.resize(description_rows.size() - 1)
			unavailable_reason_row_omitted_count += 1
			if description_rows.is_empty():
				break
			var last_description_baseline := (
				rect.position.y
				+ 64.0 * compact_scale
				+ float(description_rows.size() - 1) * 12.0 * compact_scale
			)
			var unavailable_reason_center_y := rect.end.y - 31.0 * compact_scale
			if (
				absf(last_description_baseline - unavailable_reason_center_y)
				>= float(font_size)
			):
				break
	var description_row_budget := description_rows.size()
	var strict_text_budget := bool(choice.get("tower_node_strict_text_budget", false))
	var description_hidden_by_budget := (
		strict_text_budget
		and (
			int(description_wrap.get("discarded_line_count", 0)) > 0
			or unavailable_reason_row_reserved
		)
	)
	if description_hidden_by_budget:
		# GRT-021: Spring/Rest presentation sentences are semantic contracts.
		# When the entire sentence cannot fit, omit it instead of drawing a clipped
		# fragment that can be read as a different outcome.
		description_rows = []
	var bonus_badge_text := str(choice.get("bonus_badge_text", "")).strip_edges()
	var bonus_badge_font_size := clampi(int(round(10.0 * compact_scale)), 9, 18)
	var bonus_badge_rows: Array[String] = []
	var bonus_badge_hidden_by_budget := false
	if compact_card and not bonus_badge_text.is_empty():
		while (
			bonus_badge_font_size > 9
			and text_font != null
			and _text._get_text_size(
				text_font,
				bonus_badge_text,
				bonus_badge_font_size
			).x > text_width
		):
			bonus_badge_font_size -= 1
		var badge_fits_one_row := (
			text_font != null
			and _text._get_text_size(text_font, bonus_badge_text, bonus_badge_font_size).x <= text_width
		)
		if badge_fits_one_row and TOWER_NODE_BONUS_BADGE_ROW_LIMIT >= 1:
			bonus_badge_rows.append(bonus_badge_text)
		else:
			# GRT-021: the bonus promise is semantic. If the complete Korean copy
			# cannot consume one additional row, omit the entire badge instead of
			# showing an ellipsis that can be mistaken for a different rule.
			bonus_badge_hidden_by_budget = true
	return {
		"choice": choice,
		"compact_card": compact_card,
		"compact_scale": compact_scale,
		"training_c01_chrome": training_c01_chrome,
		"text_width": text_width,
		"text_font": text_font,
		"description_font_size": font_size,
		"description_rows": description_rows,
		"unreserved_description_row_count": unreserved_description_row_count,
		"description_row_budget": description_row_budget,
		"unavailable_reason_row_reserved": unavailable_reason_row_reserved,
		"unavailable_reason_row_omitted_count": unavailable_reason_row_omitted_count,
		# GRT-021: this is the count of rows actually appended by the same
		# width-aware builder consumed by draw_tower_node_card below.
		"appended_description_row_count": description_rows.size(),
		"source_description_row_count": int(description_wrap.get("source_line_count", 0)),
		"description_hidden_by_budget": description_hidden_by_budget,
		"bonus_badge_text": bonus_badge_text,
		"bonus_badge_font_size": bonus_badge_font_size,
		"bonus_badge_rows": bonus_badge_rows,
		"bonus_badge_visible": bonus_badge_rows.size() == 1,
		"bonus_badge_hidden_by_budget": bonus_badge_hidden_by_budget,
		"appended_bonus_badge_row_count": bonus_badge_rows.size(),
		"appended_text_row_count": description_rows.size() + bonus_badge_rows.size(),
	}


func build_tower_node_hover_detail_layout(
	action: Dictionary,
	rect: Rect2
) -> Dictionary:
	_text._prepare_text_caches()
	var payload_value: Variant = action.get("payload", {})
	var payload: Dictionary = payload_value as Dictionary if payload_value is Dictionary else {}
	var presentation_value: Variant = payload.get("presentation", {})
	var presentation: Dictionary = (
		(presentation_value as Dictionary).duplicate(true)
		if presentation_value is Dictionary
		else {}
	)
	var choice := _tower_node_card_choice(action)
	if bool(choice.get("hide_hover_detail", false)):
		return {
			"rows": [],
			"font_size": 10,
			"appended_hover_row_count": 0,
			"source_hover_semantic_row_count": 0,
			"hidden_by_budget": false,
			"hidden_by_spoiler_gate": true,
		}
	var layout_signature := hash([
		action,
		rect.size,
		LanguageSettings.get_language(),
		_text._text_cache_font_id,
	])
	if (
		layout_signature == _tower_node_hover_layout_signature
		and not _tower_node_hover_layout_model.is_empty()
	):
		return _tower_node_hover_layout_model.duplicate(true)
	_tower_node_hover_layout_signature = layout_signature
	_tower_node_hover_layout_build_count += 1
	var current_text := str(presentation.get("current", "")).strip_edges()
	var result_text := str(presentation.get("result", "")).strip_edges()
	var target_text := str(presentation.get(
		"target",
		choice.get("name", action.get("label", ""))
	)).strip_edges()
	var cost_text := str(action.get("cost_text", "")).strip_edges()
	var reason_text := str(action.get("unavailable_reason", "")).strip_edges()
	var accumulated_text := str(
		choice.get("training_accumulated_tooltip", "")
	).strip_edges()
	var source_rows: Array[String] = []
	if not accumulated_text.is_empty():
		# Feedback20 DA-2: the card already owns its name and cost. Give the
		# training-only hover budget to the requested count/accumulated row so long
		# Spanish and Russian copies cannot be truncated behind duplicate card text.
		source_rows.append(accumulated_text)
	else:
		if not current_text.is_empty() or not result_text.is_empty():
			source_rows.append(TowerAscentNodeModalLocalization.text(
				TowerAscentNodeModalLocalization.KEY_HOVER_CURRENT_RESULT,
				{"current": current_text, "result": result_text}
			))
		if not target_text.is_empty() and not cost_text.is_empty():
			source_rows.append(TowerAscentNodeModalLocalization.text(
				TowerAscentNodeModalLocalization.KEY_HOVER_TARGET_COST,
				{"target": target_text, "cost": cost_text}
			))
		elif not target_text.is_empty():
			source_rows.append(target_text)
		elif not cost_text.is_empty():
			source_rows.append(cost_text)
	if not reason_text.is_empty():
		source_rows.append(TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_HOVER_REJECTION,
			{"reason": reason_text}
		))
	var font_size := clampi(int(round(rect.size.x * 0.050)), 10, 12)
	var rows: Array[String] = []
	var strict_text_budget := bool(presentation.get("strict_text_budget", false))
	var hidden_by_budget := false
	if strict_text_budget:
		var font := _text._get_font()
		if font != null:
			var complete_rows: Array[String] = []
			for source_row in source_rows:
				for wrapped_row in _text._wrap_text_px_all(
					font,
					source_row,
					font_size,
					maxf(24.0, rect.size.x - 24.0)
				):
					complete_rows.append(str(wrapped_row))
			if complete_rows.size() <= TOWER_NODE_HOVER_DETAIL_ROW_LIMIT:
				rows = complete_rows
			else:
				hidden_by_budget = true
	else:
		for source_row in source_rows:
			var remaining := TOWER_NODE_HOVER_DETAIL_ROW_LIMIT - rows.size()
			if remaining <= 0:
				break
			var wrapped := _text._wrap_text_px(
				source_row,
				font_size,
				maxf(24.0, rect.size.x - 24.0),
				remaining
			)
			for wrapped_row in wrapped:
				rows.append(str(wrapped_row))
	_tower_node_hover_layout_model = {
		"rows": rows,
		"font_size": font_size,
		# GRT-021: this is the actual append count after all semantic rows have
		# competed for the shared three-row budget.
		"appended_hover_row_count": rows.size(),
		"source_hover_semantic_row_count": source_rows.size(),
		"hidden_by_budget": hidden_by_budget,
	}
	return _tower_node_hover_layout_model.duplicate(true)


static func tower_node_compact_hover_owns_description_lane(
	compact_card: bool,
	hover_detail_row_count: int
) -> bool:
	# GRT-021 whole-row yield: the compact training card has no reserved bottom
	# hover lane, so while any hover detail row is visible it owns the
	# description grid whole-row instead of overprinting the idle rows.
	return compact_card and hover_detail_row_count > 0


static func tower_node_compact_hover_consumes_badge_lane(
	compact_card: bool,
	hover_detail_row_count: int
) -> bool:
	# A full three-row hover detail spills into the compact footer lane, so a
	# fixed-exception badge yields as a whole for that frame rather than overprinting.
	return compact_card and hover_detail_row_count >= TOWER_NODE_HOVER_DETAIL_ROW_LIMIT


static func tower_node_hover_detail_alpha(
	compact_card: bool,
	hover_blend: float
) -> float:
	# 코덱스 리뷰(8/23): compact 카드는 설명 행이 통째로 양보하므로 상세가
	# 블렌드로 떠오르면 진입 120ms·이탈 90ms 동안 레인이 비어 보인다.
	# 콘텐츠 교체는 원자적으로 — 호버가 살아 있는 동안 상세는 완전 불투명,
	# 하강 페이드는 양보 없는 레거시 프로파일만 유지한다.
	if compact_card:
		return 1.0 if hover_blend > 0.0 else 0.0
	return clampf(hover_blend, 0.0, 1.0)


static func tower_node_hover_detail_row_baseline(
	rect: Rect2,
	compact_card: bool,
	compact_scale: float,
	detail_index: int
) -> float:
	# Compact cards route the hover detail through the scaled description grid;
	# only the tall legacy profile keeps the reserved bottom-anchored 58px lane.
	if compact_card:
		return (
			rect.position.y
			+ 64.0 * compact_scale
			+ float(detail_index) * 12.0 * compact_scale
		)
	return rect.end.y - 58.0 + float(detail_index) * 17.0


static func should_draw_tower_node_bonus_badge(
	text_layout: Dictionary,
	visual_state: Dictionary
) -> bool:
	return (
		bool(text_layout.get("compact_card", false))
		and (text_layout.get("bonus_badge_rows", []) as Array).size() == 1
		and float(visual_state.get("success_progress", -1.0)) < 0.0
		and float(visual_state.get("rejection_progress", -1.0)) < 0.0
	)


func draw_tower_node_card(
	canvas: CanvasItem,
	action: Dictionary,
	rect: Rect2,
	selected: bool,
	icon_renderer: Object,
	paper_variant: int = 0,
	active_item_hud_visuals: Object = null,
	visual_state: Dictionary = {}
) -> Dictionary:
	if canvas == null or not rect.has_area():
		return {}
	var text_layout := build_tower_node_card_text_layout(action, rect, visual_state)
	var choice: Dictionary = text_layout.get("choice", {})
	if str(choice.get("presentation_mode", "")) == "hero":
		return _draw_tower_node_hero_card(
			canvas,
			action,
			rect,
			selected,
			icon_renderer,
			paper_variant,
			active_item_hud_visuals,
			visual_state,
			text_layout
		)
	if bool(visual_state.get("canonical_reward_card_spec", false)):
		return _draw_tower_node_canonical_reward_card(
			canvas,
			action,
			rect,
			selected,
			icon_renderer,
			paper_variant,
			visual_state,
			text_layout
		)
	var compact_card := bool(text_layout.get("compact_card", false))
	var compact_scale := float(text_layout.get("compact_scale", 1.0))
	var visual_plan := build_tower_node_card_visual_plan(visual_state)
	var hover_blend := float(visual_plan.get("hover_blend", 0.0))
	var pressed := bool(visual_state.get("pressed", false))
	var rejection_progress := float(visual_state.get("rejection_progress", -1.0))
	var success_progress := float(visual_state.get("success_progress", -1.0))
	var content_offset: Vector2 = visual_plan.get("content_offset", Vector2.ZERO)
	var rejection_shake := content_offset.x
	var enabled := bool(action.get("enabled", true))
	var rarity := str(choice.get("rarity", "common"))
	var premium := (
		bool(choice.get("is_unique", false))
		or rarity in ["legendary", "mythic"]
	)
	var training_c01_chrome := bool(visual_state.get("training_c01_chrome", false))
	var paper_rect := rect.grow(-7.0 * compact_scale)
	if not training_c01_chrome:
		paper_rect = RuntimePerkTraditionalChrome.draw_card_base(
			canvas,
			rect,
			false,
			premium,
			1.0,
			0.5,
			paper_variant,
			_cards._traditional_ornament_atlas_texture,
			_cards._traditional_card_paper_texture
		)
	if selected and not training_c01_chrome:
		canvas.draw_rect(rect.grow(-1.0), Color(1.0, 0.86, 0.47, 0.96), false, 3.0)
	if not visual_state.is_empty() and (hover_blend > 0.0 or pressed):
		var node_accent: Color = _get_color(visual_state.get("node_accent", Color(1.0, 0.72, 0.30)))
		if not training_c01_chrome:
			var inner_rect := rect.grow(-float(visual_plan.get("border_inset", 4.0)))
			var pointer_strength := maxf(hover_blend, 0.58 if pressed else 0.0)
			canvas.draw_rect(
				Rect2(inner_rect.position + Vector2(2.0, 3.0), inner_rect.size),
				Color(0.06, 0.04, 0.02, 0.22 * pointer_strength),
				false,
				3.0
			)
			canvas.draw_rect(
				inner_rect,
				Color(node_accent, 0.94 * pointer_strength),
				false,
				1.0 + 1.4 * hover_blend
			)
			_tower_node_feedback_dynamic_layer_draw_count += 2

	var icon_color := _get_color(choice.get(
		"icon_color",
		Color(100.0 / 255.0, 150.0 / 255.0, 1.0)
	))
	var training_icon_content_rect: Rect2 = visual_state.get(
		"training_c01_icon_content_rect",
		Rect2()
	)
	var icon_center := (
		(
			training_icon_content_rect.get_center()
			if training_icon_content_rect.has_area()
			else rect.position + Vector2(rect.size.x * 0.18, rect.size.y * 0.285)
		) + content_offset
		if training_c01_chrome
		else rect.position + (
			Vector2(25.0, 25.0) * compact_scale
			if compact_card
			else Vector2(38.0, 39.0)
		) + content_offset
	)
	var icon_radius := (
		minf(rect.size.x * 0.055, rect.size.y * 0.18)
		if training_c01_chrome
		else (15.0 * compact_scale if compact_card else 24.0)
	)
	if not training_c01_chrome:
		canvas.draw_circle(icon_center, icon_radius + 4.0, Color(0.17, 0.12, 0.08, 0.96))
		canvas.draw_circle(icon_center, icon_radius, Color(0.07, 0.10, 0.12, 0.97))
		canvas.draw_arc(icon_center, icon_radius, 0.0, TAU, 28, Color(icon_color, 0.76), 1.6)
	elif selected or hover_blend > 0.0 or pressed:
		var c01_focus_strength := maxf(0.68 if selected else 0.0, hover_blend)
		if pressed:
			c01_focus_strength = 1.0
		canvas.draw_arc(
			icon_center,
			icon_radius + 3.0 * compact_scale,
			0.0,
			TAU,
			32,
			Color(icon_color, 0.74 + 0.24 * c01_focus_strength),
			1.4 + 1.2 * c01_focus_strength
		)
		_tower_node_feedback_dynamic_layer_draw_count += 1
	_icons._draw_tower_node_card_icon(
		canvas,
		choice,
		Rect2(
			icon_center
			- Vector2.ONE
			* (13.0 * compact_scale if compact_card else 20.0)
			* float(visual_plan.get("icon_scale", 1.0)),
			Vector2.ONE
			* (26.0 * compact_scale if compact_card else 40.0)
			* float(visual_plan.get("icon_scale", 1.0))
		),
		icon_renderer,
		active_item_hud_visuals
	)

	var nameplate := (
		Rect2(
			rect.position + Vector2(rect.size.x * 0.285, rect.size.y * 0.17) + content_offset,
			Vector2(rect.size.x * 0.59, rect.size.y * 0.23)
		)
		if training_c01_chrome
		else Rect2(
			Vector2(
				rect.position.x + (48.0 * compact_scale if compact_card else 70.0),
				rect.position.y + (8.0 * compact_scale if compact_card else 14.0)
			) + content_offset,
			Vector2(
				maxf(48.0, rect.size.x - (60.0 * compact_scale if compact_card else 83.0)),
				22.0 * compact_scale if compact_card else 29.0
			)
		)
	)
	if not training_c01_chrome:
		RuntimePerkTraditionalChrome.draw_nameplate(
			canvas,
			nameplate,
			selected,
			premium,
			1.0
		)
	var node_accent: Color = _get_color(visual_state.get("node_accent", Color(1.0, 0.72, 0.30)))
	if hover_blend > 0.0 and not training_c01_chrome:
		canvas.draw_rect(nameplate.grow(-2.0), Color(node_accent, 0.88 * hover_blend), false, 2.0)
		_tower_node_feedback_dynamic_layer_draw_count += 1
	var name := str(choice.get("name", action.get("label", "")))
	_text._draw_text_centered_fitted(
		canvas,
		name,
		nameplate.get_center() + Vector2(0.0, 1.0),
		clampi(int(round(13.0 * compact_scale)), 11, 22) if compact_card else 15,
		Color(0.94, 0.87, 0.72).lerp(node_accent, 0.76 * hover_blend),
		nameplate.size.x - 12.0,
		clampi(int(round(9.0 * compact_scale)), 9, 16) if compact_card else 10
	)
	var rank_text := _labels._level_text(choice)
	_text._draw_text_centered_fitted(
		canvas,
		rank_text,
		(
			Vector2(
				rect.position.x
				+ (rect.size.x * 0.43 if training_c01_chrome else 88.0 * compact_scale)
				+ content_offset.x,
				rect.position.y
				+ (rect.size.y * 0.48 if training_c01_chrome else 45.0 * compact_scale)
				+ content_offset.y
			)
			if compact_card
			else Vector2(nameplate.get_center().x, rect.position.y + 58.0 + content_offset.y)
		),
		clampi(int(round(10.0 * compact_scale)), 9, 18) if compact_card else 12,
		_labels._level_color(choice, premium, 1.0),
		(
			rect.size.x * 0.27
			if training_c01_chrome
			else 80.0 * compact_scale
		) if compact_card else nameplate.size.x - 8.0,
		clampi(int(round(9.0 * compact_scale)), 9, 16) if compact_card else 9
	)
	if compact_card and hover_blend <= 0.0:
		var training_cost_content_rect: Rect2 = visual_state.get(
			"training_c01_cost_content_rect",
			Rect2()
		)
		_text._draw_action_cost_centered_fitted(
			canvas,
			action,
			(
				training_cost_content_rect.get_center() + content_offset
				if training_c01_chrome and training_cost_content_rect.has_area()
				else Vector2(
					rect.end.x
						- (
							rect.size.x * 0.13
							if training_c01_chrome
							else 43.0 * compact_scale
						)
						+ content_offset.x,
					rect.position.y
						+ (
							rect.size.y * 0.48
							if training_c01_chrome
							else 45.0 * compact_scale
						)
						+ content_offset.y
				)
			),
			clampi(int(round(14.0 * compact_scale)), 11, 24),
			Color(0.35, 0.22, 0.09) if enabled else Color(0.35, 0.30, 0.26),
			(
				maxf(1.0, training_cost_content_rect.size.x - 2.0 * compact_scale)
				if training_c01_chrome and training_cost_content_rect.has_area()
				else 78.0 * compact_scale
			),
			clampi(int(round(9.0 * compact_scale)), 9, 16)
		)
	canvas.draw_line(
		Vector2(
			(
				rect.position.x + rect.size.x * 0.29
				if training_c01_chrome
				else paper_rect.position.x + (10.0 * compact_scale if compact_card else 10.0)
			),
			rect.position.y + (
				rect.size.y * 0.53
				if training_c01_chrome
				else (54.0 * compact_scale if compact_card else 76.0)
			)
		) + content_offset,
		Vector2(
			(
				rect.position.x + rect.size.x * 0.87
				if training_c01_chrome
				else paper_rect.end.x - (10.0 * compact_scale if compact_card else 10.0)
			),
			rect.position.y + (
				rect.size.y * 0.53
				if training_c01_chrome
				else (54.0 * compact_scale if compact_card else 76.0)
			)
		) + content_offset,
		Color(0.45, 0.34, 0.20, 0.48),
		compact_scale if compact_card else 1.0
	)

	var description_rows: Array = text_layout.get("description_rows", [])
	var description_font_size := int(text_layout.get("description_font_size", 12))
	var text_font_value: Variant = text_layout.get("text_font", null)
	var text_font: Font = text_font_value as Font if text_font_value is Font else _text._get_font()
	var description_row_step := 12.0 * compact_scale if compact_card else 16.0
	var detail_layout := {}
	var suppress_hover_detail := _tower_node_strict_receipt_owns_detail_area(
		action,
		success_progress,
		rejection_progress
	)
	if hover_blend > 0.0 and not suppress_hover_detail:
		detail_layout = build_tower_node_hover_detail_layout(
			action,
			Rect2(
				rect.position + Vector2(rect.size.x * 0.28, 0.0),
				Vector2(rect.size.x * 0.66, rect.size.y)
			) if training_c01_chrome else rect
		)
	var detail_rows: Array = detail_layout.get("rows", [])
	var compact_hover_detail_active := tower_node_compact_hover_owns_description_lane(
		compact_card,
		detail_rows.size()
	)
	if not compact_hover_detail_active:
		for row_index in range(description_rows.size()):
			_text._draw_text_fitted(
				canvas,
				str(description_rows[row_index]),
				Vector2(
					(
						rect.position.x + rect.size.x * 0.29
						if training_c01_chrome
						else rect.position.x + (11.0 * compact_scale if compact_card else 14.0)
					),
						rect.position.y
						+ (
							rect.size.y * 0.64
							if training_c01_chrome
							else (64.0 * compact_scale if compact_card else 96.0)
						)
						+ float(row_index) * description_row_step
						+ content_offset.y
				),
				description_font_size,
				Color(0.24, 0.19, 0.14, 0.96),
				(
					rect.size.x * 0.63
					if training_c01_chrome
					else rect.size.x - (22.0 * compact_scale if compact_card else 28.0)
				),
				clampi(int(round(11.0 * compact_scale)), 11, 16) if compact_card else 10,
				text_font
			)
	var bonus_badge_rows: Array = text_layout.get("bonus_badge_rows", [])
	# The compact rail has one shared footer lane. A success/rejection receipt
	# temporarily owns that lane, so keep a steady fixed-exception badge intact at idle
	# but remove it as a whole while the authoritative receipt is visible
	# (GRT-021). Drawing both makes two complete Korean promises collide.
	var bonus_badge_drawn := (
		should_draw_tower_node_bonus_badge(text_layout, visual_state)
		and not tower_node_compact_hover_consumes_badge_lane(
			compact_card,
			detail_rows.size()
		)
	)
	if bonus_badge_drawn:
		# The old footer baseline sat on the lower brass edge at the live Vulkan
		# scale. An 18-unit bottom inset leaves the complete fourth row above the
		# frame while the 64/10 description grid retains all three budgeted rows.
		var badge_rect := Rect2(
			Vector2(
				(
					rect.position.x + rect.size.x * 0.29
					if training_c01_chrome
					else rect.position.x + 10.0 * compact_scale
				),
				rect.end.y - (
					26.0 * compact_scale
					if training_c01_chrome
					else 18.0 * compact_scale
				)
			) + content_offset,
			Vector2(
				rect.size.x * 0.63
				if training_c01_chrome
				else rect.size.x - 20.0 * compact_scale,
				11.0 * compact_scale
			)
		)
		canvas.draw_rect(badge_rect, Color(0.54, 0.31, 0.08, 0.12), true)
		_text._draw_text_centered_fitted(
			canvas,
			str(bonus_badge_rows[0]),
			badge_rect.get_center(),
			int(text_layout.get("bonus_badge_font_size", 10)),
			Color(0.50, 0.22, 0.06, 0.96),
			badge_rect.size.x - 8.0 * compact_scale,
			9
		)

	var reason := str(action.get("unavailable_reason", "")).strip_edges()
	if detail_rows.size() > 0:
		var detail_font_size := int(detail_layout.get("font_size", 11))
		if compact_card:
			detail_font_size = mini(detail_font_size, description_font_size)
		for detail_index in range(detail_rows.size()):
			var detail_color := Color(0.30, 0.20, 0.10).lerp(node_accent, 0.35)
			detail_color.a = tower_node_hover_detail_alpha(compact_card, hover_blend)
			_text._draw_text_fitted(
				canvas,
				str(detail_rows[detail_index]),
				Vector2(
					(
						rect.position.x + rect.size.x * 0.29
						if training_c01_chrome
						else rect.position.x
							+ (11.0 * compact_scale if compact_card else 12.0)
					)
						+ content_offset.x,
					tower_node_hover_detail_row_baseline(
						rect,
						compact_card,
						compact_scale,
						detail_index
					) + content_offset.y
				),
				detail_font_size,
				detail_color,
				(
					rect.size.x * 0.63
					if training_c01_chrome
					else rect.size.x - (22.0 * compact_scale if compact_card else 24.0)
				),
				clampi(int(round(9.0 * compact_scale)), 9, 16) if compact_card else 9,
				text_font if compact_card else null
			)
		_tower_node_feedback_dynamic_layer_draw_count += detail_rows.size()
	if not enabled and hover_blend <= 0.0:
		canvas.draw_rect(
			rect.grow(-7.0 * compact_scale if training_c01_chrome else -5.0),
			Color(0.10, 0.09, 0.08, 0.32),
			true
		)
		_text._draw_text_centered_fitted(
			canvas,
			reason,
			Vector2(
				rect.get_center().x,
				rect.end.y - (31.0 * compact_scale if compact_card else 42.0)
			),
			clampi(int(round(11.0 * compact_scale)), 10, 19) if compact_card else 11,
			Color(0.49, 0.12, 0.10),
			rect.size.x - 22.0,
			clampi(int(round(9.0 * compact_scale)), 9, 16) if compact_card else 9
		)
	if hover_blend <= 0.0 and not compact_card:
		_text._draw_action_cost_centered_fitted(
			canvas,
			action,
			Vector2(rect.get_center().x + content_offset.x, rect.end.y - 17.0 + content_offset.y),
			12,
			Color(0.35, 0.22, 0.09) if enabled else Color(0.35, 0.30, 0.26),
			rect.size.x - 22.0,
			9
		)
	var receipt_message := str(visual_state.get("receipt_message", "")).strip_edges()
	if success_progress >= 0.0:
		_draw_tower_node_success_receipt(
			canvas,
			rect,
			receipt_message,
			success_progress,
			node_accent
		)
	if rejection_progress >= 0.0 and not receipt_message.is_empty():
		canvas.draw_rect(rect.grow(-7.0), Color(0.62, 0.10, 0.08, 0.18 + 0.18 * (1.0 - rejection_progress)), false, 3.0)
		_text._draw_text_centered_fitted(
			canvas,
			receipt_message,
			Vector2(rect.get_center().x + rejection_shake, rect.end.y - 27.0),
			11,
			Color(0.63, 0.08, 0.06),
			rect.size.x - 22.0,
			9
		)
		_tower_node_feedback_dynamic_layer_draw_count += 2
	var other_dim_amount := clampf(float(visual_state.get("other_dim_amount", 0.0)), 0.0, 0.12)
	if other_dim_amount > 0.0:
		canvas.draw_rect(
			rect.grow(-7.0 * compact_scale if training_c01_chrome else -2.0),
			Color(0.03, 0.025, 0.02, other_dim_amount),
			true
		)
		_tower_node_feedback_dynamic_layer_draw_count += 1
	text_layout["bonus_badge_drawn"] = bonus_badge_drawn
	text_layout["hover_detail_layout"] = detail_layout
	return text_layout


func _draw_tower_node_canonical_reward_card(
	canvas: CanvasItem,
	action: Dictionary,
	rect: Rect2,
	selected: bool,
	icon_renderer: Object,
	paper_variant: int,
	visual_state: Dictionary,
	text_layout: Dictionary
) -> Dictionary:
	var choice: Dictionary = _get_dict(text_layout.get("choice", {})).duplicate(true)
	var visual_plan := build_tower_node_card_visual_plan(visual_state)
	var hover_blend := float(visual_plan.get("hover_blend", 0.0))
	var pressed := bool(visual_state.get("pressed", false))
	var success_progress := float(visual_state.get("success_progress", -1.0))
	var rejection_progress := float(visual_state.get("rejection_progress", -1.0))
	var content_offset: Vector2 = visual_plan.get("content_offset", Vector2.ZERO)
	var node_accent := _get_color(visual_state.get(
		"node_accent",
		Color(1.0, 0.72, 0.30)
	))
	_cards._draw_card(
		canvas,
		choice,
		rect,
		selected,
		1.0,
		icon_renderer,
		hover_blend,
		paper_variant
	)
	if hover_blend > 0.0 or pressed:
		var pointer_strength := maxf(hover_blend, 0.58 if pressed else 0.0)
		canvas.draw_rect(
			rect.grow(-float(visual_plan.get("border_inset", 4.0))),
			Color(node_accent, 0.94 * pointer_strength),
			false,
			1.5 + 1.5 * hover_blend
		)
		_tower_node_feedback_dynamic_layer_draw_count += 1
	var detail_layout: Dictionary = {}
	if (
		hover_blend > 0.0
		and not _tower_node_strict_receipt_owns_detail_area(
			action,
			success_progress,
			rejection_progress
		)
	):
		detail_layout = build_tower_node_hover_detail_layout(action, rect)
	var detail_rows: Array = _get_array(detail_layout.get("rows", []))
	var visible_rows: Array = (
		detail_rows
		if not detail_rows.is_empty()
		else _get_array(text_layout.get("description_rows", []))
	)
	var font_size := (
		int(detail_layout.get("font_size", 11))
		if not detail_rows.is_empty()
		else int(text_layout.get("description_font_size", 12))
	)
	var first_baseline_y := rect.position.y + rect.size.y * 0.63
	# GRT-021 / AA1: the live Korean maximum-level summaries can wrap to
	# multiple rows. Derive the step from the same font that paints those rows;
	# a fixed 14px step let adjacent glyph bounds touch even after the four-card
	# layout received more vertical room.
	var canonical_description_font := _text._get_font()
	var row_step := maxf(
		14.0,
		canonical_description_font.get_height(font_size) + 2.0
		if canonical_description_font != null
		else 14.0
	)
	var description_text_rects: Array[Rect2] = []
	for row_index in range(visible_rows.size()):
		var row_color := Color(0.24, 0.19, 0.14, 0.96)
		if not detail_rows.is_empty():
			row_color = Color(0.30, 0.20, 0.10).lerp(node_accent, 0.35)
			row_color.a = hover_blend
		var row_center := Vector2(
			rect.get_center().x + content_offset.x,
			first_baseline_y + float(row_index) * row_step + content_offset.y
		)
		description_text_rects.append(_text._centered_fitted_text_bounds(
			str(visible_rows[row_index]),
			row_center,
			font_size,
			rect.size.x * 0.82,
			9
		))
		_text._draw_text_centered_fitted(
			canvas,
			str(visible_rows[row_index]),
			row_center,
			font_size,
			row_color,
			rect.size.x * 0.82,
			9
		)
	if not detail_rows.is_empty():
		_tower_node_feedback_dynamic_layer_draw_count += detail_rows.size()
	var enabled := bool(action.get("enabled", true))
	var reason := str(action.get("unavailable_reason", "")).strip_edges()
	if not enabled and hover_blend <= 0.0:
		canvas.draw_rect(rect.grow(-6.0), Color(0.10, 0.09, 0.08, 0.30), true)
		_text._draw_text_centered_fitted(
			canvas,
			reason,
			Vector2(rect.get_center().x, rect.end.y - 36.0),
			11,
			Color(0.49, 0.12, 0.10),
			rect.size.x - 28.0,
			9
		)
	if hover_blend <= 0.0:
		_text._draw_action_cost_centered_fitted(
			canvas,
			action,
			Vector2(
				rect.get_center().x + content_offset.x,
				rect.end.y - 16.0 + content_offset.y
			),
			12,
			Color(0.35, 0.22, 0.09) if enabled else Color(0.35, 0.30, 0.26),
			rect.size.x - 28.0,
			9
		)
	var receipt_message := str(visual_state.get("receipt_message", "")).strip_edges()
	if success_progress >= 0.0:
		_draw_tower_node_success_receipt(
			canvas,
			rect,
			receipt_message,
			success_progress,
			node_accent
		)
	if rejection_progress >= 0.0 and not receipt_message.is_empty():
		canvas.draw_rect(rect.grow(-7.0), Color(0.62, 0.10, 0.08, 0.22), false, 3.0)
		_text._draw_text_centered_fitted(
			canvas,
			receipt_message,
			Vector2(rect.get_center().x + content_offset.x, rect.end.y - 27.0),
			11,
			Color(0.63, 0.08, 0.06),
			rect.size.x - 28.0,
			9
		)
		_tower_node_feedback_dynamic_layer_draw_count += 2
	var other_dim_amount := clampf(float(visual_state.get("other_dim_amount", 0.0)), 0.0, 0.12)
	if other_dim_amount > 0.0:
		canvas.draw_rect(rect.grow(-2.0), Color(0.03, 0.025, 0.02, other_dim_amount), true)
		_tower_node_feedback_dynamic_layer_draw_count += 1
	text_layout["canonical_reward_card_spec"] = true
	text_layout["medallion_geometry"] = _cards.get_card_medallion_geometry(rect)
	text_layout["hover_detail_layout"] = detail_layout
	text_layout["description_text_rects"] = description_text_rects
	return text_layout


func _draw_tower_node_hero_card(
	canvas: CanvasItem,
	action: Dictionary,
	rect: Rect2,
	selected: bool,
	icon_renderer: Object,
	paper_variant: int,
	active_item_hud_visuals: Object,
	visual_state: Dictionary,
	text_layout: Dictionary
) -> Dictionary:
	var choice: Dictionary = text_layout.get("choice", {})
	var visual_plan := build_tower_node_card_visual_plan(visual_state)
	var hover_blend := float(visual_plan.get("hover_blend", 0.0))
	var pressed := bool(visual_state.get("pressed", false))
	var rejection_progress := float(visual_state.get("rejection_progress", -1.0))
	var success_progress := float(visual_state.get("success_progress", -1.0))
	var content_offset: Vector2 = visual_plan.get("content_offset", Vector2.ZERO)
	var enabled := bool(action.get("enabled", true))
	var node_accent: Color = _get_color(visual_state.get(
		"node_accent",
		Color(0.24, 0.55, 0.76)
	))
	var paper_rect := RuntimePerkTraditionalChrome.draw_card_base(
		canvas,
		rect,
		false,
		false,
		1.0,
		0.5,
		paper_variant,
		_cards._traditional_ornament_atlas_texture,
		_cards._traditional_card_paper_texture
	)
	if selected:
		canvas.draw_rect(rect.grow(-1.0), Color(1.0, 0.86, 0.47, 0.96), false, 3.0)
	if hover_blend > 0.0 or pressed:
		var pointer_strength := maxf(hover_blend, 0.58 if pressed else 0.0)
		var inner_rect := rect.grow(-float(visual_plan.get("border_inset", 4.0)))
		canvas.draw_rect(
			Rect2(inner_rect.position + Vector2(3.0, 4.0), inner_rect.size),
			Color(0.03, 0.06, 0.10, 0.24 * pointer_strength),
			false,
			4.0
		)
		canvas.draw_rect(
			inner_rect,
			Color(node_accent, 0.94 * pointer_strength),
			false,
			1.0 + 1.6 * hover_blend
		)
		_tower_node_feedback_dynamic_layer_draw_count += 2

	var icon_size := minf(rect.size.x * 0.31, rect.size.y * 0.29)
	var icon_center := Vector2(
		rect.get_center().x,
		rect.position.y + rect.size.y * 0.25
	) + content_offset
	var icon_scale := float(visual_plan.get("icon_scale", 1.0))
	var icon_rect := Rect2(
		icon_center - Vector2.ONE * icon_size * 0.5 * icon_scale,
		Vector2.ONE * icon_size * icon_scale
	)
	canvas.draw_circle(icon_center, icon_size * 0.58, Color(0.14, 0.11, 0.08, 0.96))
	canvas.draw_circle(icon_center, icon_size * 0.52, Color(0.06, 0.10, 0.14, 0.97))
	canvas.draw_arc(
		icon_center,
		icon_size * 0.52,
		0.0,
		TAU,
		36,
		Color(node_accent, 0.76),
		2.0
	)
	_icons._draw_tower_node_card_icon(
		canvas,
		choice,
		icon_rect.grow(-icon_size * 0.10),
		icon_renderer,
		active_item_hud_visuals
	)

	var nameplate := Rect2(
		Vector2(rect.position.x + rect.size.x * 0.12, rect.position.y + rect.size.y * 0.43)
			+ content_offset,
		Vector2(rect.size.x * 0.76, rect.size.y * 0.105)
	)
	RuntimePerkTraditionalChrome.draw_nameplate(canvas, nameplate, selected, false, 1.0)
	if hover_blend > 0.0:
		canvas.draw_rect(nameplate.grow(-2.0), Color(node_accent, 0.88 * hover_blend), false, 2.0)
		_tower_node_feedback_dynamic_layer_draw_count += 1
	_text._draw_text_centered_fitted(
		canvas,
		str(choice.get("name", action.get("label", ""))),
		nameplate.get_center() + Vector2(0.0, 1.0),
		clampi(int(round(rect.size.x * 0.047)), 16, 26),
		Color(0.94, 0.87, 0.72).lerp(node_accent, 0.76 * hover_blend),
		nameplate.size.x - 18.0,
		13
	)
	_text._draw_text_centered_fitted(
		canvas,
		_labels._level_text(choice),
		Vector2(rect.get_center().x + content_offset.x, rect.position.y + rect.size.y * 0.59 + content_offset.y),
		clampi(int(round(rect.size.x * 0.035)), 13, 20),
		Color(0.16, 0.31, 0.40) if enabled else Color(0.35, 0.30, 0.26),
		rect.size.x * 0.76,
		11
	)
	canvas.draw_line(
		Vector2(paper_rect.position.x + rect.size.x * 0.10, rect.position.y + rect.size.y * 0.63),
		Vector2(paper_rect.end.x - rect.size.x * 0.10, rect.position.y + rect.size.y * 0.63),
		Color(0.45, 0.34, 0.20, 0.48),
		1.0
	)
	var description_rows: Array = text_layout.get("description_rows", [])
	var description_font_size := clampi(int(text_layout.get("description_font_size", 13)) + 1, 12, 18)
	for row_index in range(description_rows.size()):
		_text._draw_text_centered_fitted(
			canvas,
			str(description_rows[row_index]),
			Vector2(
				rect.get_center().x + content_offset.x,
				rect.position.y + rect.size.y * 0.69 + float(row_index) * 20.0 + content_offset.y
			),
			description_font_size,
			Color(0.24, 0.19, 0.14, 0.96),
			rect.size.x * 0.82,
			10
		)

	var detail_layout := {}
	var suppress_hover_detail := _tower_node_strict_receipt_owns_detail_area(
		action,
		success_progress,
		rejection_progress
	)
	if hover_blend > 0.0 and not suppress_hover_detail:
		detail_layout = build_tower_node_hover_detail_layout(action, rect)
		var detail_rows: Array = detail_layout.get("rows", [])
		var detail_font_size := int(detail_layout.get("font_size", 11))
		for detail_index in range(detail_rows.size()):
			var detail_color := Color(0.20, 0.26, 0.30).lerp(node_accent, 0.38)
			detail_color.a = hover_blend
			_text._draw_text_centered_fitted(
				canvas,
				str(detail_rows[detail_index]),
				Vector2(
					rect.get_center().x + content_offset.x,
					rect.end.y - 74.0 + float(detail_index) * 18.0 + content_offset.y
				),
				detail_font_size,
				detail_color,
				rect.size.x - 32.0,
				9
			)
		_tower_node_feedback_dynamic_layer_draw_count += detail_rows.size()
	if not enabled and hover_blend <= 0.0:
		canvas.draw_rect(rect.grow(-7.0), Color(0.07, 0.08, 0.10, 0.30), true)
		_text._draw_text_centered_fitted(
			canvas,
			str(action.get("unavailable_reason", "")),
			Vector2(rect.get_center().x, rect.end.y - 42.0),
			13,
			Color(0.49, 0.12, 0.10),
			rect.size.x - 36.0,
			10
		)
	if hover_blend <= 0.0:
		_text._draw_action_cost_centered_fitted(
			canvas,
			action,
			Vector2(rect.get_center().x + content_offset.x, rect.end.y - 18.0 + content_offset.y),
			13,
			Color(0.23, 0.30, 0.36) if enabled else Color(0.35, 0.30, 0.26),
			rect.size.x - 36.0,
			10
		)
	var receipt_message := str(visual_state.get("receipt_message", "")).strip_edges()
	if success_progress >= 0.0:
		_draw_tower_node_success_receipt(
			canvas,
			rect,
			receipt_message,
			success_progress,
			node_accent
		)
	if rejection_progress >= 0.0 and not receipt_message.is_empty():
		canvas.draw_rect(rect.grow(-9.0), Color(0.62, 0.10, 0.08, 0.22), false, 3.0)
		_text._draw_text_centered_fitted(
			canvas,
			receipt_message,
			Vector2(rect.get_center().x + content_offset.x, rect.end.y - 31.0),
			12,
			Color(0.63, 0.08, 0.06),
			rect.size.x - 36.0,
			9
		)
		_tower_node_feedback_dynamic_layer_draw_count += 2
	var other_dim_amount := clampf(float(visual_state.get("other_dim_amount", 0.0)), 0.0, 0.12)
	if other_dim_amount > 0.0:
		canvas.draw_rect(rect.grow(-2.0), Color(0.03, 0.025, 0.02, other_dim_amount), true)
		_tower_node_feedback_dynamic_layer_draw_count += 1
	text_layout["hover_detail_layout"] = detail_layout
	return text_layout


func _tower_node_strict_receipt_owns_detail_area(
	action: Dictionary,
	success_progress: float,
	rejection_progress: float
) -> bool:
	if success_progress < 0.0 and rejection_progress < 0.0:
		return false
	var payload_value: Variant = action.get("payload", {})
	if not (payload_value is Dictionary):
		return false
	var presentation_value: Variant = (payload_value as Dictionary).get(
		"presentation",
		{}
	)
	return (
		presentation_value is Dictionary
		and bool((presentation_value as Dictionary).get("strict_text_budget", false))
	)


func build_tower_node_card_visual_plan(visual_state: Dictionary) -> Dictionary:
	var hover_blend := clampf(float(visual_state.get("hover_blend", 0.0)), 0.0, 1.0)
	var pressed := bool(visual_state.get("pressed", false))
	var rejection_progress := float(visual_state.get("rejection_progress", -1.0))
	var rejection_shake := 0.0
	if rejection_progress >= 0.0:
		rejection_shake = (
			sin(rejection_progress * TAU * 3.0)
			* 6.0
			* (1.0 - clampf(rejection_progress, 0.0, 1.0))
		)
	return {
		"hover_blend": hover_blend,
		"content_offset": Vector2(
			rejection_shake,
			-TOWER_NODE_HOVER_LIFT * hover_blend + (2.0 if pressed else 0.0)
		),
		"border_inset": 6.0 if pressed else 4.0,
		"icon_scale": lerpf(1.0, TOWER_NODE_HOVER_ICON_SCALE, hover_blend),
	}


func reset_tower_node_feedback_debug_counters() -> void:
	_tower_node_feedback_dynamic_layer_draw_count = 0
	_tower_node_hover_layout_signature = 0
	_tower_node_hover_layout_model.clear()
	_tower_node_hover_layout_build_count = 0


func _draw_tower_node_success_receipt(
	canvas: CanvasItem,
	rect: Rect2,
	message: String,
	progress: float,
	accent: Color
) -> void:
	var safe_progress := clampf(progress, 0.0, 1.0)
	var pulse := sin(safe_progress * PI)
	var alpha := clampf(1.0 - maxf(0.0, safe_progress - 0.74) / 0.26, 0.0, 1.0)
	var center := Vector2(rect.get_center().x, rect.end.y - 47.0)
	canvas.draw_circle(center, 31.0 + 7.0 * pulse, Color(accent, (0.16 + 0.20 * pulse) * alpha))
	canvas.draw_arc(center, 25.0, 0.0, TAU, 28, Color(accent, 0.92 * alpha), 3.0)
	canvas.draw_line(center + Vector2(-10.0, 0.0), center + Vector2(-2.0, 9.0), Color(1.0, 0.94, 0.70, alpha), 4.0, true)
	canvas.draw_line(center + Vector2(-2.0, 9.0), center + Vector2(13.0, -10.0), Color(1.0, 0.94, 0.70, alpha), 4.0, true)
	if not message.is_empty():
		_text._draw_text_centered_fitted(
			canvas,
			message,
			Vector2(rect.get_center().x, rect.end.y - 17.0),
			11,
			Color(accent, alpha),
			rect.size.x - 18.0,
			9
		)
	_tower_node_feedback_dynamic_layer_draw_count += 5


func _tower_node_card_choice(action: Dictionary) -> Dictionary:
	var payload_value: Variant = action.get("payload", {})
	if payload_value is Dictionary:
		var choice_value: Variant = (payload_value as Dictionary).get("choice", {})
		if choice_value is Dictionary and not (choice_value as Dictionary).is_empty():
			return (choice_value as Dictionary).duplicate(true)
	return {
		"id": str(action.get("id", "")),
		"name": str(action.get("label", "")),
		"description": "",
		"level_text": "",
	}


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

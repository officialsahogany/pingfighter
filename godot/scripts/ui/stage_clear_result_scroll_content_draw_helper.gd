extends RefCounted

const PLAZA_BUTTON_DISABLED := false

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const StageClearResultRewardCardDrawHelper := preload("res://scripts/ui/stage_clear_result_reward_card_draw_helper.gd")
const StageClearResultLayoutHelper := preload("res://scripts/ui/stage_clear_result_layout_helper.gd")
const StageClearResultScrollButtonDrawHelper := preload("res://scripts/ui/stage_clear_result_scroll_button_draw_helper.gd")
const StageClearResultScrollDrawHelper := preload("res://scripts/ui/stage_clear_result_scroll_draw_helper.gd")
const StageClearResultRewardTextResolver := preload("res://scripts/ui/stage_clear_result_reward_text_resolver.gd")
const StageClearResultSummaryBuilder := preload("res://scripts/ui/stage_clear_result_summary_builder.gd")
const StageClearResultSummaryDrawHelper := preload("res://scripts/ui/stage_clear_result_summary_draw_helper.gd")
const StageClearResultTextLayoutHelper := preload("res://scripts/ui/stage_clear_result_text_layout_helper.gd")
const RESULT_TITLE_FONT := preload("res://assets/fonts/NanumBrushScript-Regular.ttf")

const PLACEHOLDER_GOLD := 1240


# 융합 보상 카드 아이콘의 준비 크기: 실 카드 fitter 체인(스크롤 영역 →
# 콘텐츠 rect → 섹션 밴드 스택 레이아웃)을 관통해 card_scale을 얻는다 —
# 외곽 뷰포트 스케일을 그대로 쓰면 합성 텍스처가 실 카드와 다르게 준비돼
# 리샘플 흐림이 생긴다. 아이콘 종횡비는 리워드 카드의 64×54 그대로.
# 융합 상세 패널 예약은 두지 않는다: 패널 렌더러가 실재하지 않는 상태의
# 선예약은 실 레이아웃과 준비 크기를 갈라놓는 가공 규격이 된다(코덱스
# 재리뷰 P2) — 상세 패널은 융합 core 슬라이스에서 렌더러와 함께 온다.
static func get_fusion_reward_card_icon_size(
	_view_size: Vector2,
	ui_scale: float,
	stage_snapshot: Dictionary,
	_reserved: Array = []
) -> Vector2:
	var scroll_state: Object = load("res://scripts/ui/stage_clear_result_scroll_state.gd")
	var full_rect: Rect2 = scroll_state.get_region_full_rect(ui_scale, Vector2.ZERO)
	var content_rect: Rect2 = StageClearResultLayoutHelper.get_scroll_content_rect(
		full_rect,
		ui_scale,
		scroll_state.SCROLL_CONTENT_MARGIN
	)
	# draw_scroll_contents의 실 섹션 rect 공식 미러(헤더 188/버튼 90/여백 22).
	var section_top: float = content_rect.position.y + 180.0 * ui_scale
	var button_top: float = content_rect.position.y + content_rect.size.y - 90.0 * ui_scale
	var section_bottom: float = button_top - 22.0 * ui_scale
	var body_rect := Rect2(
		Vector2(content_rect.position.x + 34.0 * ui_scale, section_top),
		Vector2(content_rect.size.x - 68.0 * ui_scale, max(150.0 * ui_scale, section_bottom - section_top))
	)
	var item_counts: Array = []
	for band_key in ["perks", "active_items", "passive_items"]:
		var band_value: Variant = stage_snapshot.get(band_key, [])
		if band_value is Array and not (band_value as Array).is_empty():
			item_counts.append((band_value as Array).size())
	if item_counts.is_empty():
		item_counts.append(1)
	var band_layout: Dictionary = StageClearResultLayoutHelper.calculate_reward_band_stack_layout(item_counts, body_rect, ui_scale)
	var card_scale: float = float(band_layout.get("card_scale", ui_scale))
	return StageClearResultLayoutHelper.REWARD_CARD_ICON_BASE_SIZE * card_scale


static func draw_scroll_contents(
	canvas: CanvasItem,
	font: Font,
	rect: Rect2,
	scale: float,
	alpha: float,
	draw_context: Dictionary
) -> Dictionary:
	if canvas == null or alpha <= 0.02:
		return {}
	var accent := Color(0.52, 0.075, 0.045, alpha)
	var muted := Color(0.29, 0.20, 0.13, alpha * 0.86)
	var current_stage: int = int(draw_context.get("current_stage", 1))
	var title_font: Font = RESULT_TITLE_FONT if RESULT_TITLE_FONT != null else font

	var header_rect := Rect2(rect.position + Vector2(0.0, -2.0 * scale), Vector2(rect.size.x, 64.0 * scale))
	_draw_result_title(
		canvas,
		title_font,
		LanguageSettings.format_stage_result_label(current_stage),
		header_rect,
		int(round(52.0 * scale)),
		scale,
		alpha,
		accent
	)
	var divider_y: float = rect.position.y + 68.0 * scale
	_draw_title_divider(canvas, rect, divider_y, scale, alpha)

	var reward_summary_state: Dictionary = StageClearResultSummaryBuilder.build_result_summary_state(
		_get_dictionary(draw_context, "stage_reward_snapshot"),
		_get_array(draw_context, "boxes")
	)

	var strip_rect := Rect2(
		rect.position + Vector2(34.0 * scale, 86.0 * scale),
		Vector2(rect.size.x - 68.0 * scale, 80.0 * scale)
	)
	var runtime_perk_state: Object = draw_context.get("runtime_perk_state", null) as Object
	var display_gold: int = StageClearResultSummaryBuilder.resolve_display_gold(
		runtime_perk_state,
		int(draw_context.get("placeholder_gold", PLACEHOLDER_GOLD))
	)
	var player_score: int = int(draw_context.get("player_score", 0))
	var boss_score: int = int(draw_context.get("boss_score", 0))
	var reward_snapshot: Dictionary = draw_context.get("stage_reward_snapshot", {})
	var rating: int = StageClearResultSummaryBuilder.calculate_score_rating(
		player_score, boss_score, bool(reward_snapshot.get("ember_mode", false)),
		int(reward_snapshot.get("boss_ember", 0))
	)
	StageClearResultSummaryDrawHelper.draw_result_summary_strip(
		canvas,
		font,
		strip_rect,
		scale,
		alpha,
		display_gold,
		int(reward_snapshot.get("display_player_score", player_score)),
		int(reward_snapshot.get("display_boss_score", boss_score)),
		rating,
		LanguageSettings.translate_text("획득 골드"),
		LanguageSettings.translate_text("최종 스코어"),
		LanguageSettings.translate_text("평가")
	)

	var perks: Array = _get_summary_array(reward_summary_state, "perk_rewards")
	var item_rewards: Array = _get_summary_array(reward_summary_state, "item_rewards")
	var sections: Array = _build_reward_sections(perks, item_rewards)

	var section_top: float = rect.position.y + 180.0 * scale
	var button_top: float = rect.position.y + rect.size.y - 90.0 * scale
	var section_bottom: float = button_top - 22.0 * scale
	var body_rect := Rect2(
		Vector2(rect.position.x + 34.0 * scale, section_top),
		Vector2(rect.size.x - 68.0 * scale, max(150.0 * scale, section_bottom - section_top))
	)
	StageClearResultScrollDrawHelper.draw_section_group_panel(canvas, body_rect, scale, alpha)
	if sections.is_empty():
		StageClearResultTextLayoutHelper.draw_centered_text(
			canvas,
			font,
			LanguageSettings.translate_text("획득 보상 없음"),
			body_rect,
			int(round(22.0 * scale)),
			muted
		)
	else:
		StageClearResultRewardCardDrawHelper.draw_reward_section_stack(
			canvas,
			font,
			sections,
			body_rect,
			scale,
			alpha,
			Callable(),
			{
				"timer": float(draw_context.get("timer", 0.0)),
				"perk_catalog": draw_context.get("perk_catalog", null),
				"perk_icon_renderer": draw_context.get("perk_icon_renderer", null),
				"reward_icon_cache": _get_dictionary(draw_context, "reward_icon_cache"),
				"reward_detail_fallback_text": str(draw_context.get("reward_detail_fallback_text", StageClearResultRewardTextResolver.REWARD_DETAIL_FALLBACK_TEXT)),
				"reward_starpoint_title_prefix": str(draw_context.get("reward_starpoint_title_prefix", StageClearResultRewardTextResolver.REWARD_STARPOINT_TITLE_PREFIX)),
			}
		)

	return StageClearResultScrollButtonDrawHelper.draw_scroll_buttons(
		canvas,
		font,
		rect,
		scale,
		alpha,
		str(draw_context.get("scroll_phase", "")),
		str(draw_context.get("hovered_button", "")),
		LanguageSettings.translate_text("다음 스테이지"),
		LanguageSettings.translate_text("광장으로"),
		LanguageSettings.translate_text("나가기"),
		PLAZA_BUTTON_DISABLED
	)


static func _build_reward_sections(perks: Array, item_rewards: Array) -> Array:
	var item_groups: Dictionary = StageClearResultSummaryBuilder.split_item_rewards_by_type(item_rewards)
	var active_items: Array = _get_summary_array(item_groups, "active_items")
	var passive_items: Array = _get_summary_array(item_groups, "passive_items")
	var mythic_items: Array = _get_summary_array(item_groups, "mythic_items")
	var sections: Array = []
	if not perks.is_empty():
		sections.append({"title": _get_mugong_section_title(), "rewards": perks})
	if not active_items.is_empty():
		sections.append({"title": LanguageSettings.translate_text("액티브 아이템"), "rewards": active_items})
	if not passive_items.is_empty():
		sections.append({"title": LanguageSettings.translate_text("패시브 아이템"), "rewards": passive_items})
	if not mythic_items.is_empty():
		sections.append({"title": LanguageSettings.translate_text("신화 아이템"), "rewards": mythic_items})
	return sections


static func _get_mugong_section_title() -> String:
	var localized_perk_title: String = LanguageSettings.translate_text("획득 퍽")
	if localized_perk_title == "획득 퍽":
		return "획득 무공"
	return localized_perk_title


static func _draw_result_title(
	canvas: CanvasItem,
	font: Font,
	title: String,
	rect: Rect2,
	font_size: int,
	scale: float,
	alpha: float,
	accent: Color
) -> void:
	var baseline: Vector2 = StageClearResultTextLayoutHelper.get_centered_baseline(font, title, rect, font_size)
	var stroke_offset: float = max(0.65, 1.05 * scale)
	var shadow_offset := Vector2(max(1.0, 1.8 * scale), max(1.0, 2.0 * scale))
	canvas.draw_string(
		font,
		baseline + shadow_offset,
		title,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size,
		Color(0.12, 0.045, 0.02, 0.34 * alpha)
	)
	var stroke_color := Color(0.37, 0.035, 0.02, 0.78 * alpha)
	var stroke_offsets: Array[Vector2] = [
		Vector2(-stroke_offset, 0.0),
		Vector2(stroke_offset, 0.0),
		Vector2(0.0, -stroke_offset),
		Vector2(0.0, stroke_offset),
	]
	for offset: Vector2 in stroke_offsets:
		canvas.draw_string(font, baseline + offset, title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, stroke_color)
	canvas.draw_string(font, baseline, title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, accent)


static func _draw_title_divider(canvas: CanvasItem, rect: Rect2, divider_y: float, scale: float, alpha: float) -> void:
	var center_x: float = rect.get_center().x
	var line_color := Color(0.36, 0.20, 0.09, alpha * 0.54)
	var ornament_color := Color(0.62, 0.36, 0.12, alpha * 0.72)
	var half_gap: float = 20.0 * scale
	canvas.draw_line(
		Vector2(rect.position.x + 34.0 * scale, divider_y),
		Vector2(center_x - half_gap, divider_y),
		line_color,
		max(1.0, 1.4 * scale)
	)
	canvas.draw_line(
		Vector2(center_x + half_gap, divider_y),
		Vector2(rect.end.x - 34.0 * scale, divider_y),
		line_color,
		max(1.0, 1.4 * scale)
	)
	var diamond_radius: float = 6.0 * scale
	var diamond := PackedVector2Array([
		Vector2(center_x, divider_y - diamond_radius),
		Vector2(center_x + diamond_radius, divider_y),
		Vector2(center_x, divider_y + diamond_radius),
		Vector2(center_x - diamond_radius, divider_y),
	])
	canvas.draw_colored_polygon(diamond, ornament_color)


static func _get_dictionary(source: Dictionary, key: String) -> Dictionary:
	var value: Variant = source.get(key, {})
	if value is Dictionary:
		return value
	return {}


static func _get_array(source: Dictionary, key: String) -> Array:
	var value: Variant = source.get(key, [])
	if value is Array:
		return value
	return []


static func _get_summary_array(summary_state: Dictionary, key: String) -> Array:
	var value: Variant = summary_state.get(key, [])
	if value is Array:
		return value
	return []

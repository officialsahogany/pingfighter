extends RefCounted

const RewardCardSpec = preload("res://scripts/tower_ascent/tower_reward_card_spec.gd")

const REFERENCE_SIZE := Vector2(1400.0, 1050.0)
const REFERENCE_PANEL_RECT := Rect2(149.0, 79.0, 1123.0, 916.0)
const REFERENCE_BACK_ARROW_RECT := Rect2(180.0, 108.0, 82.0, 82.0)
const REFERENCE_CARD_BAND_RECT := Rect2(205.0, 247.0, 1035.0, 550.0)
const REFERENCE_CHECKBOX_RECT := Rect2(550.0, 806.0, 320.0, 60.0)
const REFERENCE_BACK_BUTTON_RECT := Rect2(340.0, 876.0, 330.0, 88.0)
const REFERENCE_CONFIRM_BUTTON_RECT := Rect2(713.0, 876.0, 360.0, 88.0)

# Approved V3 chrome source-space anchors. The 1536x1024 bitmap is always
# aspect-fitted as one uniform surface; every live hit target and content rect
# is transformed from these measured anchors by the same origin and scale.
const APPROVED_CHROME_SOURCE_SIZE := Vector2(1536.0, 1024.0)
const APPROVED_CHROME_PANEL_RECT := Rect2(8.0, 8.0, 1520.0, 1008.0)
const APPROVED_CHROME_BACK_ARROW_RECT := Rect2(62.0, 34.0, 112.0, 112.0)
const APPROVED_CHROME_LEFT_CARD_RECT := Rect2(210.0, 147.0, 482.0, 646.0)
const APPROVED_CHROME_RIGHT_CARD_RECT := Rect2(848.0, 147.0, 514.0, 654.0)
const APPROVED_CHROME_LEFT_CARD_INTERIOR := Rect2(232.0, 174.0, 438.0, 580.0)
const APPROVED_CHROME_RIGHT_CARD_INTERIOR := Rect2(872.0, 174.0, 466.0, 580.0)
const APPROVED_CHROME_ARROW_RECT := Rect2(704.0, 426.0, 132.0, 130.0)
const APPROVED_CHROME_CHECKBOX_RECT := Rect2(642.0, 806.0, 214.0, 58.0)
# 체크박스 자리에 그림으로 박힌 금테 네모(1536x1024 원본에서 실측, 2026-09-27). 초식 소켓 강화 안내의 ◆ 자리.
const APPROVED_CHROME_CHECKBOX_BOX_RECT := Rect2(644.0, 815.0, 40.0, 38.0)
const APPROVED_CHROME_BACK_BUTTON_RECT := Rect2(201.0, 868.0, 537.0, 122.0)
const APPROVED_CHROME_CONFIRM_BUTTON_RECT := Rect2(783.0, 868.0, 581.0, 122.0)

const COMPARE_CARD_WIDTH := 438.0
const COMPARE_CARD_GAP := 72.0
const ALL_LEVEL_CARD_GAP := 18.0
const ALL_LEVEL_MIN_CARD_WIDTH := 180.0


func build_layout(
	view_size: Vector2,
	card_count_value: int,
	show_all_levels: bool,
	has_next_level: bool = true,
	approved_chrome: bool = false
) -> Dictionary:
	if approved_chrome:
		return _build_approved_chrome_layout(
			view_size,
			card_count_value,
			show_all_levels,
			has_next_level
		)
	var safe_view := Vector2(maxf(1.0, view_size.x), maxf(1.0, view_size.y))
	var scale: float = minf(
		safe_view.x / REFERENCE_SIZE.x,
		safe_view.y / REFERENCE_SIZE.y
	)
	var origin: Vector2 = (safe_view - REFERENCE_SIZE * scale) * 0.5
	var panel_rect := _transform_rect(REFERENCE_PANEL_RECT, origin, scale)
	var card_band_rect := _transform_rect(REFERENCE_CARD_BAND_RECT, origin, scale)
	var card_count: int = max(1, card_count_value)
	var card_rects: Array[Rect2] = []
	var columns := 1
	var rows := 1
	if show_all_levels:
		columns = mini(RewardCardSpec.MAX_GRID_COLUMNS, card_count)
		rows = ceili(float(card_count) / float(columns))
		card_rects = RewardCardSpec.build_grid_rects(
			card_band_rect,
			card_count,
			columns,
			rows,
			ALL_LEVEL_CARD_GAP * scale
		)
	else:
		var visible_count: int = 2 if has_next_level and card_count > 1 else 1
		columns = visible_count
		if visible_count == 1:
			card_rects.append(RewardCardSpec.build_centered_rect(
				card_band_rect,
				COMPARE_CARD_WIDTH * scale
			))
		else:
			card_rects = RewardCardSpec.build_grid_rects(
				card_band_rect,
				visible_count,
				visible_count,
				1,
				COMPARE_CARD_GAP * scale
			)
	var arrow_rect := Rect2()
	if not show_all_levels and card_rects.size() == 2:
		var left_rect: Rect2 = card_rects[0]
		var right_rect: Rect2 = card_rects[1]
		var arrow_size := Vector2.ONE * minf(72.0 * scale, right_rect.position.x - left_rect.end.x)
		arrow_rect = Rect2(
			Vector2(
				(left_rect.end.x + right_rect.position.x - arrow_size.x) * 0.5,
				card_band_rect.get_center().y - arrow_size.y * 0.5
			),
			arrow_size
		)
	return {
		"layout_source": "procedural_reference",
		"content_only_chrome": false,
		"canonical_reward_card_spec": true,
		"reference_scale": scale,
		"reference_origin": origin,
		"panel_rect": panel_rect,
		"back_arrow_rect": _transform_rect(REFERENCE_BACK_ARROW_RECT, origin, scale),
		"card_band_rect": card_band_rect,
		"card_rects": card_rects,
		"transition_card_rect": RewardCardSpec.build_centered_rect(
			card_band_rect,
			COMPARE_CARD_WIDTH * scale
		),
		"columns": columns,
		"rows": rows,
		"arrow_rect": arrow_rect,
		"checkbox_rect": _transform_rect(REFERENCE_CHECKBOX_RECT, origin, scale),
		"back_button_rect": _transform_rect(REFERENCE_BACK_BUTTON_RECT, origin, scale),
		"confirm_button_rect": _transform_rect(REFERENCE_CONFIRM_BUTTON_RECT, origin, scale),
	}


func _build_approved_chrome_layout(
	view_size: Vector2,
	card_count_value: int,
	show_all_levels: bool,
	has_next_level: bool
) -> Dictionary:
	var safe_view := Vector2(maxf(1.0, view_size.x), maxf(1.0, view_size.y))
	var scale: float = minf(
		safe_view.x / APPROVED_CHROME_SOURCE_SIZE.x,
		safe_view.y / APPROVED_CHROME_SOURCE_SIZE.y
	)
	var origin: Vector2 = (safe_view - APPROVED_CHROME_SOURCE_SIZE * scale) * 0.5
	var card_count: int = maxi(1, card_count_value)
	var card_rects: Array[Rect2] = []
	var columns := 1
	var rows := 1
	var source_band: Rect2 = APPROVED_CHROME_LEFT_CARD_RECT.merge(
		APPROVED_CHROME_RIGHT_CARD_RECT
	)
	if show_all_levels:
		columns = mini(RewardCardSpec.MAX_GRID_COLUMNS, card_count)
		rows = ceili(float(card_count) / float(columns))
		for source_rect: Rect2 in RewardCardSpec.build_grid_rects(
			source_band,
			card_count,
			columns,
			rows,
			ALL_LEVEL_CARD_GAP
		):
			card_rects.append(_transform_rect(source_rect, origin, scale))
	else:
		var visible_count := 2 if has_next_level and card_count > 1 else 1
		columns = visible_count
		if visible_count == 1:
			card_rects.append(_transform_rect(
				RewardCardSpec.build_centered_rect(
					source_band,
					(source_band.size.x - APPROVED_CHROME_ARROW_RECT.size.x) * 0.5
				),
				origin,
				scale
			))
		else:
			for source_rect: Rect2 in RewardCardSpec.build_grid_rects(
				source_band,
				visible_count,
				visible_count,
				1,
				APPROVED_CHROME_ARROW_RECT.size.x
			):
				card_rects.append(_transform_rect(source_rect, origin, scale))
	var transition_source_rect := RewardCardSpec.build_centered_rect(
		source_band,
		(source_band.size.x - APPROVED_CHROME_ARROW_RECT.size.x) * 0.5
	)
	return {
		"layout_source": "approved_imagegen_v1",
		"content_only_chrome": true,
		"source_size": APPROVED_CHROME_SOURCE_SIZE,
		"reference_scale": scale,
		"reference_origin": origin,
		"chrome_rect": Rect2(origin, APPROVED_CHROME_SOURCE_SIZE * scale),
		"panel_rect": _transform_rect(APPROVED_CHROME_PANEL_RECT, origin, scale),
		"back_arrow_rect": _transform_rect(
			APPROVED_CHROME_BACK_ARROW_RECT,
			origin,
			scale
		),
		"card_band_rect": _transform_rect(source_band, origin, scale),
		"card_rects": card_rects,
		"transition_card_rect": _transform_rect(transition_source_rect, origin, scale),
		"cover_baked_card_band": true,
		"draw_card_shells": true,
		"canonical_reward_card_spec": true,
		"columns": columns,
		"rows": rows,
		"arrow_rect": (
			_transform_rect(APPROVED_CHROME_ARROW_RECT, origin, scale)
			if not show_all_levels and card_rects.size() == 2
			else Rect2()
		),
		"checkbox_rect": _transform_rect(
			APPROVED_CHROME_CHECKBOX_RECT,
			origin,
			scale
		),
		"checkbox_box_rect": _transform_rect(
			APPROVED_CHROME_CHECKBOX_BOX_RECT,
			origin,
			scale
		),
		"back_button_rect": _transform_rect(
			APPROVED_CHROME_BACK_BUTTON_RECT,
			origin,
			scale
		),
		"confirm_button_rect": _transform_rect(
			APPROVED_CHROME_CONFIRM_BUTTON_RECT,
			origin,
			scale
		),
	}


func get_card_index_at(layout: Dictionary, position: Vector2) -> int:
	var rects: Array = layout.get("card_rects", []) as Array
	for index in range(rects.size()):
		var rect_value: Variant = rects[index]
		if rect_value is Rect2 and (rect_value as Rect2).has_point(position):
			return index
	return -1


func action_at(layout: Dictionary, position: Vector2) -> String:
	var rect_keys := {
		"back_arrow": "back_arrow_rect",
		"checkbox": "checkbox_rect",
		"back": "back_button_rect",
		"confirm": "confirm_button_rect",
	}
	for action_name: String in rect_keys:
		var rect_key: String = str(rect_keys[action_name])
		var rect_value: Variant = layout.get(rect_key, Rect2())
		if rect_value is Rect2 and (rect_value as Rect2).has_point(position):
			return action_name
	return ""


func _transform_rect(rect: Rect2, origin: Vector2, scale: float) -> Rect2:
	return Rect2(origin + rect.position * scale, rect.size * scale)

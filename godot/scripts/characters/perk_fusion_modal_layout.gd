extends RefCounted

const TowerRewardCardSpec := preload(
	"res://scripts/tower_ascent/tower_reward_card_spec.gd"
)

const PANEL_MAX_SIZE := Vector2(720.0, 690.0)
const PANEL_MARGIN := 12.0
const CONTENT_MARGIN := 22.0
const GRID_GAP := 10.0
const MIN_CARD_WIDTH := 132.0
const MAX_COLUMNS := TowerRewardCardSpec.MAX_GRID_COLUMNS
const MAX_ROWS := 3
const BUTTON_GAP := 10.0
const BUTTON_MAX_WIDTH := 200.0
const BUTTON_MAX_HEIGHT := 54.0
const HEADER_MAX_HEIGHT := 150.0
const FOOTER_MAX_HEIGHT := 140.0
const DENSE_MATERIAL_PANEL_MAX_HEIGHT := 726.0
const DENSE_MATERIAL_HEADER_MAX_HEIGHT := 144.0
const DENSE_MATERIAL_FOOTER_MAX_HEIGHT := 92.0
const PAIR_MAX_GAP := 140.0
const PAIR_MAX_HEIGHT := 170.0
const OUTCOME_MEDALLION_COUNT := 5
const OUTCOME_MEDALLION_MAX_SPAN := 110.0

# 상승무공 발현(S4) 전용 세로 보상 레이아웃. 외곽 셸은 모든 합일 결과가
# 공유하되, 세 장의 카드는 패널 폭 64%(760 플레이필드의 약 61%)를 쓰는 한
# 행으로 고정한다. 각 카드의
# 이름/아이콘/설명 비율은 피드백15 P 계약(15/40/45)의 단일 권위다.
const ASCENSION_SLOT_COUNT := 3
const ASCENSION_CARD_BAND_WIDTH_RATIO := 0.64
const ASCENSION_CARD_HEIGHT_RATIO := 0.39
const ASCENSION_CARD_TOP_RATIO := 0.51
const ASCENSION_CARD_GAP := 12.0
const ASCENSION_NAME_RATIO := 0.15
const ASCENSION_ICON_RATIO := 0.40
const ASCENSION_DESCRIPTION_RATIO := 0.45
const ASCENSION_MAIN_ICON_SIZE_RATIO := 0.16
const ASCENSION_CONTINUE_HEIGHT := 36.0
const ASCENSION_CONTINUE_BOTTOM_MARGIN := 15.0


func build_layout(snapshot: Dictionary, view_size: Vector2) -> Dictionary:
	var safe_view := Vector2(maxf(1.0, view_size.x), maxf(1.0, view_size.y))
	var candidate_ids: Array = _as_array(snapshot.get("candidate_ids", []))
	var candidate_count: int = candidate_ids.size()
	var dense_material_grid := (
		str(snapshot.get("phase", "")) == "materials" and candidate_count >= 4
	)
	var outer_margin: float = minf(PANEL_MARGIN, maxf(0.0, minf(safe_view.x, safe_view.y) * 0.12))
	var panel_max_height := (
		DENSE_MATERIAL_PANEL_MAX_HEIGHT if dense_material_grid else PANEL_MAX_SIZE.y
	)
	var panel_size := Vector2(
		minf(PANEL_MAX_SIZE.x, maxf(1.0, safe_view.x - outer_margin * 2.0)),
		minf(panel_max_height, maxf(1.0, safe_view.y - outer_margin * 2.0))
	)
	var panel_rect := Rect2((safe_view - panel_size) * 0.5, panel_size)
	var inner_margin: float = minf(CONTENT_MARGIN, panel_size.x * 0.08)
	var header_height: float = minf(
		DENSE_MATERIAL_HEADER_MAX_HEIGHT if dense_material_grid else HEADER_MAX_HEIGHT,
		panel_size.y * 0.24
	)
	var footer_height: float = minf(
		DENSE_MATERIAL_FOOTER_MAX_HEIGHT if dense_material_grid else FOOTER_MAX_HEIGHT,
		panel_size.y * 0.22
	)
	var grid_rect := Rect2(
		panel_rect.position + Vector2(inner_margin, header_height),
		Vector2(
			maxf(1.0, panel_size.x - inner_margin * 2.0),
			maxf(1.0, panel_size.y - header_height - footer_height)
		)
	)

	var column_capacity: int = clampi(
		int(floor((grid_rect.size.x + GRID_GAP) / (MIN_CARD_WIDTH + GRID_GAP))),
		1,
		MAX_COLUMNS
	)
	var columns: int = mini(column_capacity, maxi(1, candidate_count))
	var page_size: int = maxi(1, columns * MAX_ROWS)
	var highlighted_index: int = clampi(int(snapshot.get("highlight_index", 0)), 0, maxi(0, candidate_count - 1))
	var page_index: int = floori(float(highlighted_index) / float(page_size))
	var page_start: int = page_index * page_size
	var page_end: int = mini(candidate_count, page_start + page_size)
	var visible_count: int = maxi(0, page_end - page_start)
	var rows: int = maxi(1, ceili(float(maxi(1, visible_count)) / float(columns)))
	var visible_card_rects: Array[Rect2] = TowerRewardCardSpec.build_grid_rects(
		grid_rect,
		visible_count,
		columns,
		rows,
		GRID_GAP
	)
	var candidate_rects: Array = []
	for _candidate_index in range(candidate_count):
		candidate_rects.append(Rect2())
	var visible_candidate_indices: Array[int] = []
	for candidate_index in range(page_start, page_end):
		var local_index: int = candidate_index - page_start
		candidate_rects[candidate_index] = visible_card_rects[local_index]
		visible_candidate_indices.append(candidate_index)

	var button_height: float = minf(BUTTON_MAX_HEIGHT, maxf(1.0, footer_height - 8.0))
	var button_y: float = panel_rect.end.y - footer_height + maxf(4.0, (footer_height - button_height) * 0.5)
	var button_area_width: float = maxf(1.0, panel_size.x - inner_margin * 2.0)
	var button_width: float = minf(BUTTON_MAX_WIDTH, maxf(1.0, (button_area_width - BUTTON_GAP) * 0.5))
	var back_rect := Rect2(
		Vector2(panel_rect.position.x + inner_margin, button_y),
		Vector2(button_width, button_height)
	)
	var confirm_rect := Rect2(
		Vector2(panel_rect.end.x - inner_margin - button_width, button_y),
		Vector2(button_width, button_height)
	)

	var pair_gap: float = minf(PAIR_MAX_GAP, grid_rect.size.x * 0.21)
	var pair_width: float = minf(230.0, maxf(1.0, (grid_rect.size.x - pair_gap) * 0.5))
	var pair_height: float = minf(PAIR_MAX_HEIGHT, maxf(1.0, grid_rect.size.y * 0.43))
	var pair_total_width: float = pair_width * 2.0 + pair_gap
	var pair_start := Vector2(
		grid_rect.get_center().x - pair_total_width * 0.5,
		grid_rect.position.y + maxf(0.0, grid_rect.size.y * 0.06)
	)
	var pair_rects: Array[Rect2] = [
		Rect2(pair_start, Vector2(pair_width, pair_height)),
		Rect2(pair_start + Vector2(pair_width + pair_gap, 0.0), Vector2(pair_width, pair_height)),
	]
	var probability_y: float = pair_start.y + pair_height + minf(18.0, grid_rect.size.y * 0.05)
	var probability_rect := Rect2(
		Vector2(grid_rect.position.x, probability_y),
		Vector2(grid_rect.size.x, maxf(1.0, grid_rect.end.y - probability_y))
	)
	var outcome_medallion_rects := build_outcome_medallion_rects(probability_rect)

	var result := {
		"panel_rect": panel_rect,
		"grid_rect": grid_rect,
		"candidate_rects": candidate_rects,
		"visible_candidate_indices": visible_candidate_indices,
		"candidate_card_spec": "tower_reward_card_spec",
		"candidate_card_aspect": TowerRewardCardSpec.CANONICAL_ASPECT,
		"candidate_columns": columns,
		"candidate_rows": rows,
		"dense_material_grid": dense_material_grid,
		"page_index": page_index,
		"page_count": maxi(1, ceili(float(maxi(1, candidate_count)) / float(page_size))),
		"page_size": page_size,
		"pair_rects": pair_rects,
		"probability_rect": probability_rect,
		"outcome_medallion_rects": outcome_medallion_rects,
		"result_rect": grid_rect,
		"back_rect": back_rect,
		"confirm_rect": confirm_rect,
	}
	if _is_ascension_reveal(snapshot):
		result.merge(_build_ascension_reveal_layout(panel_rect, safe_view), true)
	return result


func _build_ascension_reveal_layout(panel_rect: Rect2, _view_size: Vector2) -> Dictionary:
	var continue_width := minf(320.0, panel_rect.size.x * 0.58)
	var continue_rect := Rect2(
		Vector2(
			panel_rect.get_center().x - continue_width * 0.5,
			panel_rect.end.y - ASCENSION_CONTINUE_BOTTOM_MARGIN - ASCENSION_CONTINUE_HEIGHT
		),
		Vector2(continue_width, ASCENSION_CONTINUE_HEIGHT)
	)
	# Keep the reward row tied to the painted panel. A screen-width ratio made
	# the cards expand to almost the full panel in wide QA windows even though
	# the canonical 760-wide playfield was correct.
	var card_band_width := minf(
		panel_rect.size.x * ASCENSION_CARD_BAND_WIDTH_RATIO,
		panel_rect.size.x - CONTENT_MARGIN * 2.0
	)
	var card_top := panel_rect.position.y + panel_rect.size.y * ASCENSION_CARD_TOP_RATIO
	var available_card_height := maxf(1.0, continue_rect.position.y - card_top - 24.0)
	var card_height := minf(panel_rect.size.y * ASCENSION_CARD_HEIGHT_RATIO, available_card_height)
	var gap := minf(ASCENSION_CARD_GAP, card_band_width * 0.04)
	var card_width := maxf(
		1.0,
		(card_band_width - gap * float(ASCENSION_SLOT_COUNT - 1))
		/ float(ASCENSION_SLOT_COUNT)
	)
	var measured_band_width := card_width * float(ASCENSION_SLOT_COUNT) + gap * float(ASCENSION_SLOT_COUNT - 1)
	var band_rect := Rect2(
		Vector2(panel_rect.get_center().x - measured_band_width * 0.5, card_top),
		Vector2(measured_band_width, card_height)
	)
	var slot_rects: Array[Rect2] = []
	var slot_sections: Array[Dictionary] = []
	for slot_index in range(ASCENSION_SLOT_COUNT):
		var slot_rect := Rect2(
			band_rect.position + Vector2(float(slot_index) * (card_width + gap), 0.0),
			Vector2(card_width, card_height)
		)
		var name_height := slot_rect.size.y * ASCENSION_NAME_RATIO
		var icon_height := slot_rect.size.y * ASCENSION_ICON_RATIO
		var name_rect := Rect2(slot_rect.position, Vector2(slot_rect.size.x, name_height))
		var icon_rect := Rect2(
			slot_rect.position + Vector2(0.0, name_height),
			Vector2(slot_rect.size.x, icon_height)
		)
		var description_rect := Rect2(
			slot_rect.position + Vector2(0.0, name_height + icon_height),
			Vector2(slot_rect.size.x, slot_rect.size.y * ASCENSION_DESCRIPTION_RATIO)
		)
		slot_rects.append(slot_rect)
		slot_sections.append({
			"name_rect": name_rect,
			"icon_rect": icon_rect,
			"description_rect": description_rect,
		})
	var main_icon_size := clampf(
		minf(panel_rect.size.x, panel_rect.size.y) * ASCENSION_MAIN_ICON_SIZE_RATIO,
		56.0,
		128.0
	)
	var main_icon_rect := Rect2(
		Vector2(
			panel_rect.get_center().x - main_icon_size * 0.5,
			panel_rect.position.y + panel_rect.size.y * 0.215
		),
		Vector2.ONE * main_icon_size
	)
	var header_icon_size := clampf(panel_rect.size.y * 0.050, 24.0, 36.0)
	# The pair-name baseline is kept close to the reward icon, while the fixed
	# ascension heading sits just above the cards. The renderer resolves the
	# final pair-name center against actual font/glyph bounds and seals a 12px
	# gap, so these anchors preserve density without relying on baseline guesses.
	var header_center_y := band_rect.position.y - 24.0
	return {
		# Ascension reveal owns one centered continue target. Leaving the legacy
		# two-button hit zones alive would make invisible back/confirm areas
		# consume pointer input underneath the new reward cards.
		"back_rect": Rect2(),
		"confirm_rect": Rect2(),
		"ascension_main_icon_rect": main_icon_rect,
		"ascension_pair_name_center": Vector2(panel_rect.get_center().x, main_icon_rect.end.y + 23.0),
		"ascension_header_icon_rect": Rect2(
			Vector2(panel_rect.get_center().x - 111.0, header_center_y - header_icon_size * 0.5),
			Vector2.ONE * header_icon_size
		),
		"ascension_header_text_center": Vector2(panel_rect.get_center().x + 27.0, header_center_y),
		"ascension_card_band_rect": band_rect,
		"ascension_slot_rects": slot_rects,
		"ascension_slot_sections": slot_sections,
		"ascension_continue_rect": continue_rect,
	}


func _is_ascension_reveal(snapshot: Dictionary) -> bool:
	if str(snapshot.get("phase", "")) != "reveal":
		return false
	var record_value: Variant = snapshot.get("committed_record", {})
	if not (record_value is Dictionary):
		return false
	return str((record_value as Dictionary).get("outcome", "")) == "byproduct"


func get_candidate_index_at(snapshot: Dictionary, position: Vector2, view_size: Vector2) -> int:
	# Candidate cells only exist as interactive targets during material
	# selection. Later phases deliberately reuse grid_rect for the confirmation
	# and result card, so hit-testing stale candidate rects there can consume a
	# one-shot commit/finish request without the state owner seeing its result.
	if str(snapshot.get("phase", "")) != "materials":
		return -1
	var layout: Dictionary = build_layout(snapshot, view_size)
	var candidate_rects: Array = _as_array(layout.get("candidate_rects", []))
	for candidate_index in range(candidate_rects.size()):
		var candidate_rect: Rect2 = _as_rect2(candidate_rects[candidate_index])
		if candidate_rect.size.x > 0.0 and candidate_rect.size.y > 0.0 and candidate_rect.has_point(position):
			return candidate_index
	return -1


func hit_test_candidate(snapshot: Dictionary, position: Vector2, view_size: Vector2) -> int:
	return get_candidate_index_at(snapshot, position, view_size)


func get_outcome_medallion_index_at(
	snapshot: Dictionary,
	position: Vector2,
	view_size: Vector2
) -> int:
	if str(snapshot.get("phase", "")) != "confirm":
		return -1
	var layout := build_layout(snapshot, view_size)
	var medallion_rects: Array = _as_array(layout.get("outcome_medallion_rects", []))
	for medallion_index in range(medallion_rects.size()):
		var medallion_rect := _as_rect2(medallion_rects[medallion_index])
		if medallion_rect.has_area() and medallion_rect.has_point(position):
			return medallion_index
	return -1


static func build_outcome_medallion_rects(probability_rect: Rect2) -> Array[Rect2]:
	var result: Array[Rect2] = []
	if not probability_rect.has_area():
		return result
	var column_width := probability_rect.size.x / float(OUTCOME_MEDALLION_COUNT)
	var medallion_span := minf(
		OUTCOME_MEDALLION_MAX_SPAN,
		minf(probability_rect.size.y * 0.58, probability_rect.size.x * 0.15)
	)
	var center_y := probability_rect.position.y + probability_rect.size.y * 0.46
	for medallion_index in range(OUTCOME_MEDALLION_COUNT):
		var center_x := (
			probability_rect.position.x
			+ column_width * (float(medallion_index) + 0.5)
		)
		result.append(Rect2(
			Vector2(center_x, center_y) - Vector2.ONE * medallion_span * 0.5,
			Vector2.ONE * medallion_span
		))
	return result


func get_action_at(snapshot: Dictionary, position: Vector2, view_size: Vector2) -> String:
	var layout: Dictionary = build_layout(snapshot, view_size)
	if _as_rect2(layout.get("ascension_continue_rect", Rect2())).has_point(position):
		return "confirm"
	if _as_rect2(layout.get("back_rect", Rect2())).has_point(position):
		return "back"
	if _as_rect2(layout.get("confirm_rect", Rect2())).has_point(position):
		return "confirm"
	return ""


func _as_array(value: Variant) -> Array:
	return value if value is Array else []


func _as_rect2(value: Variant) -> Rect2:
	return value if value is Rect2 else Rect2()

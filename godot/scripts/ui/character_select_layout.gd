extends RefCounted

const DESKTOP_BREAKPOINT := 980.0
const NARROW_MOBILE_BREAKPOINT := 640.0
const INFO_CONTENT_INSET_LEFT := 40.0
const INFO_CONTENT_INSET_RIGHT := 40.0
const INFO_CONTENT_INSET_BOTTOM := 24.0
const SIGNATURE_SKILL_COUNT := 3
const SIGNATURE_SKILL_SOCKET_SIZE := 72.0
const SIGNATURE_SKILL_SOCKET_GLOW_MARGIN := 5.0
const SIGNATURE_SKILL_GAP := 14.0
const RAIL_PAINTED_SAFE_INSET_X := 48.0
# 피드백30-3(2026-09-19): "<이름> 선택" 패는 너무 작았다 → 더 넓고(안쪽 여백 54→40) 높게(50→66).
const RAIL_CTA_INSET_X := 40.0
const RAIL_CTA_BOTTOM_INSET := 42.0
const RAIL_CTA_HEIGHT := 66.0
const RAIL_CTA_PANEL_GAP := 12.0
# 피드백30-6: 뒤로 / LANGUAGE 는 환격전 규격 버튼(hwangyeok_unified_button_drawer, secondary) 크기로.
const BACK_BUTTON_SIZE := Vector2(132.0, 44.0)
const LANGUAGE_BUTTON_HEIGHT := 40.0
# 피드백30-6 코덱스 리뷰(2026-09-19): compact(<980px) 규격 버튼 폭. 드로어 라벨 안전 여백 34+34 과 화면의 8px 을 빼고도
# "뒤로"(18px 두 글자)와 "LANGUAGE  KO"(18px) 가 줄임표 없이 들어가는 폭이다.
const COMPACT_BACK_BUTTON_WIDTH := 132.0
const COMPACT_LANGUAGE_BUTTON_WIDTH := 216.0
# 코덱스 재리뷰 P3(2026-09-19): compact 제목("주인공 선택", 최소 24px = 126px)은 LANGUAGE 버튼 왼쪽까지가 자리다. 좁은 화면(420)에서
# 버튼이 216 이면 제목 자리가 120 으로 줄어 `주인공…` 이 됐다. 제목 왼쪽 34 + 최소 폭 134 + 간격 16 을 예약하고 버튼이 양보한다
# (420 에서 버튼 202 → LANGUAGE 라벨은 17px 로 맞춰 들어간다).
const COMPACT_HEADER_TITLE_LEFT := 34.0
const COMPACT_HEADER_TITLE_GAP := 16.0
const COMPACT_HEADER_TITLE_MIN_WIDTH := 134.0
# 피드백30-10: 주인공을 바꾸면 즉시 갈아끼우지 않고 배경은 천천히 교차하고(1.1초) 주인공·정보는 떠오르며 드러난다(0.55초).
const SWITCH_REVEAL_SECONDS := 0.55
const SWITCH_REVEAL_RISE_PX := 14.0
const BACKDROP_CROSSFADE_SECONDS := 1.1
# 피드백30-7: 직업 패(牌) 기하 — 옻칠 판 + 청동 이중 테두리(모서리 깎음) + 왼쪽 주사 낙관.
const CLASS_PLAQUE_HEIGHT := 26.0
const CLASS_PLAQUE_CORNER_CUT := 5.0
const CLASS_PLAQUE_SEAL_INSET := 12.0
const CLASS_PLAQUE_TEXT_INSET_LEFT := 24.0
const CLASS_PLAQUE_TEXT_INSET_RIGHT := 12.0
# 피드백30-11: 초상화 카드 왼쪽 인장의 문양 = 주인공의 계열(격령사 뇌령 / 산군포수 조준 / 독영객 검영 / 발토르 망치 /
# 옵티머스 기관 / 파계승 연꽃 / 탈꾼 탈). 표에 없는 주인공은 예전 다각형 인장으로 돌아간다.
const ROSTER_EMBLEM_BY_CHARACTER_ID := {
	"ufo_player": "thunder",
	"soldier": "crosshair",
	"viper": "blade",
	"blacksmith": "hammer",
	"optimus": "gear",
	"yeonhwa": "lotus",
	"geumgarak": "mask",
}
const PLAQUE_LACQUER := Color(0.030, 0.026, 0.020, 0.94)
const PLAQUE_BRONZE := Color(0.72, 0.60, 0.34, 1.0)
const PLAQUE_CINNABAR := Color(0.66, 0.18, 0.11, 0.96)
const PLAQUE_IVORY := Color(0.94, 0.88, 0.72, 0.98)
const RAIL_CTA_FOOTER_RESERVE := RAIL_CTA_BOTTOM_INSET + RAIL_CTA_HEIGHT + RAIL_CTA_PANEL_GAP - 8.0
const FULL_BODY_RAIL_WIDTH_RATIO := 0.23
const FULL_BODY_RAIL_MIN_WIDTH := 360.0
const FULL_BODY_RAIL_MAX_WIDTH := 460.0
const FULL_BODY_RAIL_TOP := 88.0
const FULL_BODY_RAIL_BOTTOM_MARGIN := 54.0


static func action_bar_layout(view_size: Vector2, league_buttons: Array) -> Dictionary:
	var league_count: int = maxi(1, league_buttons.size())
	if view_size.x < DESKTOP_BREAKPOINT:
		var bottom_y := mobile_action_bar_bottom_y(view_size)
		var row_y := bottom_y + 2.0
		# 피드백30-6 코덱스 리뷰(2026-09-19): 규격 secondary 버튼은 좌우 34px 라벨 안전 여백(9-patch 모서리 그림)을 쓴다.
		# compact 뒤로 버튼 폭 78/90 은 글자 자리가 2~14px 뿐이라 "뒤로" 가 `…` 로 잘렸다. 규격 폭(132)으로 맞춘다.
		if view_size.x < NARROW_MOBILE_BREAKPOINT:
			var confirm_width: float = minf(170.0, view_size.x - 48.0)
			var back := Rect2(24.0, row_y, COMPACT_BACK_BUTTON_WIDTH, 34.0)
			var gap := 6.0
			var available_width: float = view_size.x - 24.0 - back.size.x - 12.0 - 24.0 - gap * float(league_count - 1)
			var league_width: float = clampf(available_width / float(league_count), 44.0, 118.0)
			var confirm := Rect2(view_size.x - 24.0 - confirm_width, bottom_y - 58.0, confirm_width, 50.0)
			var layout: Dictionary = {"back": back, "confirm": confirm}
			layout.merge(build_league_button_layout(league_buttons, back.end.x + 12.0, row_y - 2.0, league_width, 38.0, gap), true)
			return layout
		var confirm_width := 170.0
		var back_width := COMPACT_BACK_BUTTON_WIDTH
		var gap := 6.0
		var available_width: float = view_size.x - 24.0 - back_width - 12.0 - confirm_width - 12.0 - 24.0 - gap * float(league_count - 1)
		var league_width: float = clampf(available_width / float(league_count), 64.0, 118.0)
		var back := Rect2(24.0, row_y, back_width, 34.0)
		var confirm := Rect2(view_size.x - 24.0 - confirm_width, bottom_y - 8.0, confirm_width, 50.0)
		var layout: Dictionary = {"back": back, "confirm": confirm}
		layout.merge(build_league_button_layout(league_buttons, back.end.x + 12.0, row_y - 2.0, league_width, 38.0, gap), true)
		return layout

	var bottom_y: float = view_size.y - 98.0
	var rail := full_body_rail_rect(view_size)
	var confirm := Rect2(view_size.x - view_size.x * 0.09 - 214.0, bottom_y - 8.0, 214.0, 50.0)
	if rail.has_area():
		confirm = Rect2(
			rail.position.x + RAIL_CTA_INSET_X,
			rail.end.y - RAIL_CTA_BOTTOM_INSET - RAIL_CTA_HEIGHT,
			rail.size.x - RAIL_CTA_INSET_X * 2.0,
			RAIL_CTA_HEIGHT
		)
	var league_gap := 12.0
	var league_height := 44.0
	var league_row_y: float = bottom_y - 3.0
	# 피드백30-6: 뒤로 버튼은 리그 탭과 같은 줄·같은 높이의 규격 버튼.
	var back := Rect2(Vector2(card_column_rect(view_size).position.x + 14.0, league_row_y), BACK_BUTTON_SIZE)
	# League tabs share the bottom band with back/confirm. A fixed 150px width
	# centered on the screen overlaps back (left) and the floating confirm
	# (right) at 980~1300px desktop widths, so size and clamp the row into the
	# free span between them instead.
	var league_left_bound: float = back.end.x + 16.0
	var league_right_bound: float = (rail.position.x - 24.0) if rail.has_area() else (confirm.position.x - 16.0)
	var available_width: float = league_right_bound - league_left_bound
	var league_width: float = clampf((available_width - league_gap * float(league_count - 1)) / float(league_count), 64.0, 150.0)
	var total_width: float = league_width * float(league_count) + league_gap * float(league_count - 1)
	var league_start: float = clampf(view_size.x * 0.5 - total_width * 0.5, league_left_bound, maxf(league_left_bound, league_right_bound - total_width))
	var layout: Dictionary = {
		"back": back,
		"confirm": confirm,
	}
	layout.merge(build_league_button_layout(league_buttons, league_start, league_row_y, league_width, league_height, league_gap), true)
	return layout


static func build_league_button_layout(
	league_buttons: Array,
	start_x: float,
	row_y: float,
	button_width: float,
	button_height: float,
	gap: float
) -> Dictionary:
	var result: Dictionary = {}
	for index in range(league_buttons.size()):
		var button_value: Variant = league_buttons[index]
		if not (button_value is Dictionary):
			continue
		var mode := str((button_value as Dictionary).get("mode", ""))
		result[mode] = Rect2(start_x + (button_width + gap) * float(index), row_y, button_width, button_height)
	return result


static func layout_cards(
	view_size: Vector2,
	visible_indices: Array,
	hover_scales: Array,
	hover_lifts: Array
) -> Dictionary:
	var rects: Dictionary = {}
	var count: int = visible_indices.size()
	if count <= 0:
		return rects
	var column := card_column_rect(view_size)
	if view_size.x < DESKTOP_BREAKPOINT:
		var card_width: float = min(172.0, (column.size.x - 18.0) / float(count))
		var card_height: float = column.size.y - 26.0
		var step_x: float = (column.size.x - card_width) / float(max(1, count - 1))
		for position_index in range(count):
			var character_index := int(visible_indices[position_index])
			var scale_factor := float(hover_scales[character_index])
			var card_size := Vector2(card_width, card_height) * scale_factor
			var center := Vector2(
				column.position.x + card_width * 0.5 + float(position_index) * step_x,
				column.position.y + column.size.y * 0.54 - float(hover_lifts[character_index])
			)
			rects[character_index] = Rect2(center - card_size * 0.5, card_size)
		return rects

	var padding := 8.0
	var top_padding := 96.0
	var gap := 10.0
	var card_width: float = column.size.x - padding * 2.0
	var available_height: float = column.size.y - top_padding - 92.0 - gap * float(max(0, count - 1))
	var card_height: float = min(126.0, available_height / float(count))
	for position_index in range(count):
		var character_index := int(visible_indices[position_index])
		var scale_factor := float(hover_scales[character_index])
		var card_size := Vector2(card_width, card_height) * scale_factor
		var x := column.position.x + padding
		var y := column.position.y + top_padding + float(position_index) * (card_height + gap) - float(hover_lifts[character_index]) * 0.35
		var center := Vector2(x + card_width * 0.5, y + card_height * 0.5)
		rects[character_index] = Rect2(center - card_size * 0.5, card_size)
	return rects


static func card_column_rect(view_size: Vector2) -> Rect2:
	if view_size.x < DESKTOP_BREAKPOINT:
		return Rect2(24.0, view_size.y - 248.0, view_size.x - 48.0, 172.0)
	var top := 106.0
	var left: float = clamp(view_size.x * 0.085, 86.0, 150.0)
	var width: float = clamp(view_size.x * 0.152, 246.0, 292.0)
	return Rect2(left, top, width, view_size.y - top - 84.0)


static func language_button_rect(view_size: Vector2) -> Rect2:
	if view_size.x < DESKTOP_BREAKPOINT:
		var title_reserve: float = COMPACT_HEADER_TITLE_LEFT + COMPACT_HEADER_TITLE_MIN_WIDTH + COMPACT_HEADER_TITLE_GAP
		var width: float = min(COMPACT_LANGUAGE_BUTTON_WIDTH, max(132.0, view_size.x - 34.0 - title_reserve))
		return Rect2(view_size.x - width - 34.0, 34.0, width, 32.0)
	var column := card_column_rect(view_size)
	return Rect2(column.position.x + 14.0, column.end.y - 72.0 - (LANGUAGE_BUTTON_HEIGHT - 34.0), column.size.x - 28.0, LANGUAGE_BUTTON_HEIGHT)


# compact 머리글 제목의 가용 폭 = LANGUAGE 버튼 왼쪽까지(desktop 은 카드 열 폭 기준이라 화면이 따로 계산한다).
static func compact_header_title_width(view_size: Vector2) -> float:
	return language_button_rect(view_size).position.x - COMPACT_HEADER_TITLE_LEFT - COMPACT_HEADER_TITLE_GAP

static func mobile_action_bar_bottom_y(view_size: Vector2) -> float:
	return card_column_rect(view_size).position.y - 46.0


static func mobile_action_band_top(view_size: Vector2) -> float:
	var bottom_y := mobile_action_bar_bottom_y(view_size)
	if view_size.x < NARROW_MOBILE_BREAKPOINT:
		return bottom_y - 58.0
	return bottom_y - 8.0


static func preview_rect(view_size: Vector2) -> Rect2:
	if view_size.x < DESKTOP_BREAKPOINT:
		var top := 108.0
		var total_budget: float = mobile_action_band_top(view_size) - 12.0 - top
		var info_reserve := 0.0
		if total_budget >= 176.0:
			info_reserve = 112.0
		var height: float = clampf(view_size.y * 0.44, 64.0, maxf(64.0, total_budget - info_reserve))
		return Rect2(34.0, top, view_size.x - 68.0, height)
	var column := card_column_rect(view_size)
	var x := column.end.x + 24.0
	var rail := full_body_rail_rect(view_size)
	var right_edge: float = rail.position.x - 24.0 if rail.has_area() else view_size.x - layout_right_margin(view_size)
	var width: float = clamp(right_edge - x, 560.0, 1560.0)
	return Rect2(x, 116.0, width, max(360.0, view_size.y - 238.0))


static func full_body_rail_rect(view_size: Vector2) -> Rect2:
	if view_size.x < DESKTOP_BREAKPOINT:
		return Rect2()
	var column := card_column_rect(view_size)
	var x := column.end.x + 24.0
	var right_margin := layout_right_margin(view_size)
	var width: float = clamp(
		view_size.x * FULL_BODY_RAIL_WIDTH_RATIO,
		FULL_BODY_RAIL_MIN_WIDTH,
		FULL_BODY_RAIL_MAX_WIDTH
	)
	if view_size.x - right_margin - x < 560.0 + 24.0 + width:
		return Rect2()
	return Rect2(
		view_size.x - right_margin - width,
		FULL_BODY_RAIL_TOP,
		width,
		max(360.0, view_size.y - FULL_BODY_RAIL_TOP - FULL_BODY_RAIL_BOTTOM_MARGIN)
	)


static func info_panel_rect(view_size: Vector2, preview: Rect2) -> Rect2:
	if view_size.x < DESKTOP_BREAKPOINT:
		var top := preview.end.y + 16.0
		var bottom: float = mobile_action_band_top(view_size) - 12.0
		var height: float = min(250.0, bottom - top)
		if height < 1.0:
			return Rect2()
		return Rect2(34.0, top, view_size.x - 68.0, height)
	return Rect2()


static func layout_right_margin(view_size: Vector2) -> float:
	return clamp(view_size.x * 0.080, 84.0, 156.0)


static func info_panel_width(view_size: Vector2) -> float:
	return clamp(view_size.x * 0.245, 390.0, 500.0)


static func build_info_panel_layout(rect: Rect2, character: Dictionary, font: Font) -> Dictionary:
	var content_left := rect.position.x + INFO_CONTENT_INSET_LEFT
	var content_width: float = max(80.0, rect.size.x - INFO_CONTENT_INSET_LEFT - INFO_CONTENT_INSET_RIGHT)
	var content_right := content_left + content_width
	var y := rect.position.y + 22.0
	var layout := {
		"role_top_left": Vector2(content_left, y),
		"safe_content_rect": Rect2(
			Vector2(content_left, rect.position.y + 16.0),
			Vector2(content_width, maxf(0.0, rect.size.y - 16.0 - INFO_CONTENT_INSET_BOTTOM))
		),
	}
	var role_lines := wrapped_text_lines(font, str(character.get("role", "")), content_width, 17, 2)
	layout["role_lines"] = role_lines
	y += max(22.0, float(role_lines.size()) * 22.0)

	var name_top_left := Vector2(content_left, y + 6.0)
	layout["name_top_left"] = name_top_left
	var character_name := str(character.get("character_name", character.get("name", "")))
	var class_label := str(character.get("class_name", character.get("name", "")))
	var name_font_size := fitted_font_size(font, character_name, content_width, 37, 20)
	layout["name_font_size"] = name_font_size
	var name_size := font.get_string_size(character_name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, name_font_size)
	var resolved_badge_size := badge_size(font, class_label, 14)
	var badge_top_left := Vector2(content_left + name_size.x + 18.0, name_top_left.y + 1.0)
	var name_bottom: float = name_top_left.y + 45.0
	if class_label.strip_edges() != "" and badge_top_left.x + resolved_badge_size.x > content_right:
		badge_top_left = Vector2(content_left, name_top_left.y + 48.0)
		name_bottom = max(name_bottom, badge_top_left.y + resolved_badge_size.y + 6.0)
	layout["badge_top_left"] = badge_top_left
	y = name_bottom

	var tagline_lines := wrapped_text_lines(font, str(character.get("tagline", "")), content_width, 20, 2)
	var tagline_top_left := Vector2(content_left, y)
	layout["tagline_top_left"] = tagline_top_left
	layout["tagline_lines"] = tagline_lines
	if not tagline_lines.is_empty():
		y = tagline_top_left.y + float(tagline_lines.size()) * 26.0
	else:
		y += 4.0

	var description_lines := wrapped_text_lines(font, str(character.get("description", "")), content_width, 17, 3)
	var description_top_left := Vector2(content_left, y + 5.0)
	layout["description_top_left"] = description_top_left
	layout["description_lines"] = description_lines
	if not description_lines.is_empty():
		y = description_top_left.y + float(description_lines.size()) * 25.0
	else:
		y = description_top_left.y

	var difficulty_top_left := Vector2(content_left, y + 6.0)
	layout["difficulty_top_left"] = difficulty_top_left
	y = difficulty_top_left.y + 24.0

	if bool(character.get("unlocked", false)):
		var skills_label_top_left := Vector2(content_left, y + 2.0)
		var skill_rect := Rect2(Vector2(content_left, skills_label_top_left.y + 26.0), Vector2(content_width, 82.0))
		layout["skills_label_top_left"] = skills_label_top_left
		layout["skill_rect"] = skill_rect
		y = skill_rect.end.y
	else:
		var locked_status_rect := Rect2(Vector2(content_left, y + 4.0), Vector2(content_width, 76.0))
		layout["locked_status_rect"] = locked_status_rect
		y = locked_status_rect.end.y

	var full_body_top: float = max(rect.position.y + 252.0, y + 22.0)
	var full_body_height: float = rect.end.y - full_body_top - 20.0
	if full_body_height < 120.0:
		layout["full_body_rect"] = Rect2()
	else:
		layout["full_body_rect"] = Rect2(
			Vector2(content_left, full_body_top),
			Vector2(content_width, full_body_height)
		)
	return layout


static func signature_skill_icon_rects(rect: Rect2, requested_count: int) -> Array[Rect2]:
	var result: Array[Rect2] = []
	var count := mini(SIGNATURE_SKILL_COUNT, maxi(0, requested_count))
	if count <= 0 or not rect.has_area():
		return result
	var safe_rect := rect.grow(-SIGNATURE_SKILL_SOCKET_GLOW_MARGIN)
	if not safe_rect.has_area():
		return result
	var icon_size := minf(SIGNATURE_SKILL_SOCKET_SIZE, safe_rect.size.y)
	var gap := SIGNATURE_SKILL_GAP
	var total_width := icon_size * float(count) + gap * float(maxi(0, count - 1))
	if total_width > safe_rect.size.x:
		icon_size = maxf(8.0, floorf((safe_rect.size.x - gap * float(maxi(0, count - 1))) / float(count)))
		total_width = icon_size * float(count) + gap * float(maxi(0, count - 1))
	var start_x := safe_rect.get_center().x - total_width * 0.5
	var start_y := safe_rect.get_center().y - icon_size * 0.5
	for icon_index in range(count):
		result.append(Rect2(Vector2(start_x + float(icon_index) * (icon_size + gap), start_y), Vector2.ONE * icon_size))
	return result


static func fitted_font_size(font: Font, text: String, max_width: float, preferred_size: int, minimum_size: int) -> int:
	var resolved_preferred := maxi(1, preferred_size)
	var resolved_minimum := clampi(minimum_size, 1, resolved_preferred)
	for candidate_size in range(resolved_preferred, resolved_minimum - 1, -1):
		if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, candidate_size).x <= max_width:
			return candidate_size
	return resolved_minimum


static func ellipsized_text(font: Font, text: String, max_width: float, font_size: int) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x <= max_width:
		return text
	var ellipsis := "…"
	if font.get_string_size(ellipsis, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x > max_width:
		return ""
	var resolved := text
	while not resolved.is_empty():
		resolved = resolved.left(resolved.length() - 1).strip_edges()
		var candidate := resolved + ellipsis
		if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x <= max_width:
			return candidate
	return ellipsis


static func info_panel_visible_blocks(rect: Rect2, layout: Dictionary, unlocked: bool) -> Dictionary:
	var content_bottom: float = rect.end.y - 10.0
	var blocks := {}
	var name_top: Vector2 = layout.get("name_top_left", rect.position)
	blocks["name"] = name_top.y + 45.0 <= content_bottom
	var tagline_top: Vector2 = layout.get("tagline_top_left", rect.position)
	var tagline_count := layout_string_lines(layout, "tagline_lines").size()
	blocks["tagline"] = tagline_count > 0 and tagline_top.y + float(tagline_count) * 26.0 <= content_bottom
	var description_top: Vector2 = layout.get("description_top_left", rect.position)
	var description_count := layout_string_lines(layout, "description_lines").size()
	blocks["description"] = description_count > 0 and description_top.y + float(description_count) * 25.0 <= content_bottom
	var difficulty_top: Vector2 = layout.get("difficulty_top_left", rect.position)
	blocks["difficulty"] = difficulty_top.y + 20.0 <= content_bottom
	if unlocked:
		var skill_rect: Rect2 = layout.get("skill_rect", Rect2())
		blocks["skills"] = skill_rect.has_area() and skill_rect.end.y <= content_bottom
	else:
		var locked_rect: Rect2 = layout.get("locked_status_rect", Rect2())
		blocks["locked"] = locked_rect.has_area() and locked_rect.end.y <= content_bottom
	return blocks


static func layout_string_lines(layout: Dictionary, key: String) -> Array[String]:
	var result: Array[String] = []
	var lines_value: Variant = layout.get(key, [])
	if lines_value is Array:
		for line_value in lines_value:
			result.append(str(line_value))
	return result


static func wrapped_text_lines(font: Font, source_text: String, max_width: float, font_size: int, max_lines: int) -> Array[String]:
	var result: Array[String] = []
	if source_text.strip_edges() == "" or max_lines <= 0:
		return result
	var paragraphs := source_text.split("\n", false)
	for paragraph_value in paragraphs:
		var paragraph := str(paragraph_value).strip_edges()
		if paragraph == "":
			continue
		var words := paragraph.split(" ", false)
		var current_line := ""
		for word_value in words:
			var word := str(word_value)
			# CJK paragraphs and long localized compounds may exceed one line
			# without containing spaces. Split those at measured glyph boundaries.
			while font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x > max_width:
				if not current_line.is_empty():
					result.append(current_line)
					current_line = ""
					if result.size() >= max_lines:
						return result
				var length := 1
				while length < word.length() and font.get_string_size(word.left(length + 1), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x <= max_width:
					length += 1
				result.append(ellipsized_text(font, word.left(length), max_width, font_size))
				word = word.substr(length)
				if result.size() >= max_lines:
					return result
			var candidate := word if current_line == "" else "%s %s" % [current_line, word]
			if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x <= max_width or current_line == "":
				current_line = candidate
			else:
				result.append(current_line)
				if result.size() >= max_lines:
					return result
				current_line = word
		if current_line != "":
			result.append(current_line)
			if result.size() >= max_lines:
				return result
	return result


static func badge_size(font: Font, label: String, font_size: int) -> Vector2:
	if label.strip_edges() == "":
		return Vector2.ZERO
	var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	return Vector2(text_size.x + CLASS_PLAQUE_TEXT_INSET_LEFT + CLASS_PLAQUE_TEXT_INSET_RIGHT, CLASS_PLAQUE_HEIGHT)


# 피드백30-7: 직업 패 윤곽(모서리를 깎은 팔각). 화면과 라이브 프리뷰가 같은 기하를 쓴다.
static func class_plaque_points(rect: Rect2) -> PackedVector2Array:
	var cut: float = minf(CLASS_PLAQUE_CORNER_CUT, minf(rect.size.x, rect.size.y) * 0.25)
	return PackedVector2Array([
		rect.position + Vector2(cut, 0.0),
		Vector2(rect.end.x - cut, rect.position.y),
		Vector2(rect.end.x, rect.position.y + cut),
		Vector2(rect.end.x, rect.end.y - cut),
		Vector2(rect.end.x - cut, rect.end.y),
		rect.position + Vector2(cut, rect.size.y),
		Vector2(rect.position.x, rect.end.y - cut),
		rect.position + Vector2(0.0, cut),
	])


# 직업 패: 옻칠 판 + 청동 이중 테두리 + 왼쪽 주사 낙관(마름모) + 상아색 글자. 반환 = 그린 사각.
# canvas 는 CanvasItem(실전) 또는 draw_* 를 가진 기록기(씰) — 정적 타입은 Object.
static func draw_class_plaque(canvas: Object, top_left: Vector2, label: String, accent: Color, font: Font, font_size: int = 13, alpha: float = 1.0) -> Rect2:
	var text := label.strip_edges()
	if canvas == null or text == "":
		return Rect2()
	var opacity := clampf(alpha, 0.0, 1.0)
	var rect := Rect2(top_left, badge_size(font, text, font_size))
	var outline := class_plaque_points(rect)
	var closed := outline.duplicate()
	closed.append(outline[0])
	canvas.draw_colored_polygon(outline, Color(PLAQUE_LACQUER.r, PLAQUE_LACQUER.g, PLAQUE_LACQUER.b, PLAQUE_LACQUER.a * opacity))
	# 안쪽 은은한 계열색 물결(위에서 아래로 옅어짐).
	var inner := rect.grow(-2.0)
	canvas.draw_rect(inner, Color(accent.r, accent.g, accent.b, 0.10 * opacity))
	canvas.draw_polyline(closed, Color(PLAQUE_BRONZE.r, PLAQUE_BRONZE.g, PLAQUE_BRONZE.b, 0.90 * opacity), 1.3)
	var inner_outline := class_plaque_points(rect.grow(-2.5))
	inner_outline.append(inner_outline[0])
	canvas.draw_polyline(inner_outline, Color(accent.r, accent.g, accent.b, 0.42 * opacity), 1.0)
	# 왼쪽 주사 낙관: 마름모 + 청동 테.
	var seal_center := Vector2(rect.position.x + CLASS_PLAQUE_SEAL_INSET, rect.get_center().y)
	var seal := 4.2
	var seal_points := PackedVector2Array([
		seal_center + Vector2(0.0, -seal),
		seal_center + Vector2(seal, 0.0),
		seal_center + Vector2(0.0, seal),
		seal_center + Vector2(-seal, 0.0),
	])
	canvas.draw_colored_polygon(seal_points, Color(PLAQUE_CINNABAR.r, PLAQUE_CINNABAR.g, PLAQUE_CINNABAR.b, PLAQUE_CINNABAR.a * opacity))
	var seal_outline := seal_points.duplicate()
	seal_outline.append(seal_points[0])
	canvas.draw_polyline(seal_outline, Color(PLAQUE_BRONZE.r, PLAQUE_BRONZE.g, PLAQUE_BRONZE.b, 0.80 * opacity), 1.0)
	canvas.draw_circle(seal_center, 1.1, Color(PLAQUE_IVORY.r, PLAQUE_IVORY.g, PLAQUE_IVORY.b, 0.85 * opacity))
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var baseline := Vector2(rect.position.x + CLASS_PLAQUE_TEXT_INSET_LEFT, rect.get_center().y + text_size.y * 0.34)
	canvas.draw_string(font, baseline + Vector2(1.0, 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color(0.0, 0.0, 0.0, 0.70 * opacity))
	canvas.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color(PLAQUE_IVORY.r, PLAQUE_IVORY.g, PLAQUE_IVORY.b, PLAQUE_IVORY.a * opacity))
	return rect


# 피드백30-10: 주인공 교체 드러남 진행도(0..1, smoothstep). started_at < 0 이면 드러남 없음(=1).
static func switch_reveal_progress(now_seconds: float, started_at: float, duration: float = SWITCH_REVEAL_SECONDS) -> float:
	if started_at < 0.0 or duration <= 0.0:
		return 1.0
	var linear := clampf((now_seconds - started_at) / duration, 0.0, 1.0)
	return linear * linear * (3.0 - 2.0 * linear)


static func roster_emblem_kind(character: Dictionary) -> String:
	return str(ROSTER_EMBLEM_BY_CHARACTER_ID.get(str(character.get("id", "")), ""))


static func full_body_microstat_rows(character: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for entry_value in [
		{"label": "신장", "key": "lore_height"},
		{"label": "체중", "key": "lore_weight"},
		{"label": "소속", "key": "lore_affiliation"},
	]:
		var entry: Dictionary = entry_value
		var value := str(character.get(str(entry.get("key", "")), "")).strip_edges()
		if value != "":
			rows.append({"label": str(entry.get("label", "")), "value": value})
	return rows

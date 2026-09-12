extends RefCounted

# 상단 통합 띠의 금화·무혼·불씨 호버 툴팁(사용자 요청 9/12).
#
# 규약
# - 히트 사각은 마지막 draw_top_mini 가 발행한다(지도/정보창 힌트와 같은 "그린 자리 = 호버 자리"
#   계약, GRT-022). 금화/무혼 = 명판 좌우 반쪽(currency 레이아웃의 gold_rect / muhon_rect),
#   불씨 = 양옆 불꽃 줄의 소켓 포함 bounds(EmberTopMiniRowRenderer.build_side_bounds).
# - 판정은 scoreboard_renderer 가 포인터로 하고 stakes["top_bar_tooltip_kind"] 로 싣는다.
#   툴팁 판은 리테인드 호스트가 아니라 캔버스 즉시 경로에 그린다(호버 중에는
#   pillar_hud_retained_policy 가 프레임 전체를 인라인으로 돌려 형제 리테인드 위에 남는다).
# - 판은 띠 아래로 내려 앉는다(띠는 화면 맨 위). 절차 드로우만 쓴다: 그림자 2겹 + 옻칠 판 +
#   놋쇠 이중 테 + 위쪽 광택 그라디언트 + 앵커를 가리키는 노치. 아이콘은 재화 HUD 와 같은
#   드로어(금화 원판·무혼 보옥·불꽃 조각)를 재사용해 한 벌로 읽힌다.
# - 문구는 LanguageSettings.translate 키(hud.top_bar.tooltip.*) 7개 언어. 한국어 카피에
#   엠대시 없음. 수치는 stakes 의 현재 값에서 읽는다(재화 컨텍스트·ember_row).
# - 드로우 예산: 판 9 + 아이콘 ≤4 + 글자(외곽선 포함) ≤ 2×(1+1+본문 6) → 30 이하.

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const CommonStarpointVisualHost := preload("res://scripts/effects/common_starpoint_visual_host.gd")
const TextureCache := preload("res://scripts/hud/ember_presentation_texture_cache.gd")

const KIND_GOLD := "gold"
const KIND_MUHON := "muhon"
const KIND_EMBER_PLAYER := "ember_player"
const KIND_EMBER_BOSS := "ember_boss"
const KINDS: Array[String] = [KIND_GOLD, KIND_MUHON, KIND_EMBER_PLAYER, KIND_EMBER_BOSS]

# 판 치수(ui_scale 배). 폭은 본문 두 문장이 3~4줄에 들어가는 크기.
const BASE_WIDTH := 300.0
const BASE_PADDING := 14.0
const BASE_GAP_FROM_ANCHOR := 12.0
const NOTCH_SOURCE_HALF_WIDTH := 9.0
const NOTCH_SOURCE_HEIGHT := 8.0
const ICON_SOURCE_SIZE := 22.0
const MAX_BODY_LINES := 6

# 띠 크롬과 같은 옻칠·놋쇠·한지 팔레트.
const SHADOW_OUTER := Color(0.0, 0.0, 0.0, 0.30)
const SHADOW_INNER := Color(0.0, 0.0, 0.0, 0.50)
const PANEL_FILL := Color(0.075, 0.048, 0.038, 0.965)
const PANEL_SHEEN_TOP := Color(0.34, 0.24, 0.14, 0.34)
const PANEL_SHEEN_BOTTOM := Color(0.34, 0.24, 0.14, 0.0)
const BORDER_DARK := Color(0.16, 0.10, 0.05, 0.95)
const BORDER_BRASS := Color(0.84, 0.64, 0.30, 0.95)
const DIVIDER_COLOR := Color(0.62, 0.46, 0.22, 0.55)
const TITLE_COLOR := Color(0.99, 0.94, 0.78)
const BODY_COLOR := Color(0.90, 0.86, 0.77)
const TEXT_OUTLINE := Color(0.0, 0.0, 0.0, 0.92)
const ACCENT_BY_KIND := {
	KIND_GOLD: Color(1.0, 0.86, 0.32),
	KIND_MUHON: Color(0.86, 0.64, 1.0),
	KIND_EMBER_PLAYER: Color(0.58, 0.82, 1.0),
	KIND_EMBER_BOSS: Color(1.0, 0.64, 0.42),
}

static var _hit_rects: Dictionary = {}
static var _last_panel_rect := Rect2()
static var _last_draw_count := 0


static func publish_hit_rect(kind: String, rect: Rect2) -> void:
	if rect.has_area():
		_hit_rects[kind] = rect
	else:
		_hit_rects.erase(kind)


static func clear_hit_rects() -> void:
	_hit_rects.clear()


static func get_hit_rects() -> Dictionary:
	return _hit_rects


static func get_hit_rect(kind: String) -> Rect2:
	return _hit_rects.get(kind, Rect2())


static func get_last_panel_rect() -> Rect2:
	return _last_panel_rect


static func get_last_draw_count() -> int:
	return _last_draw_count


static func reset_for_test() -> void:
	_hit_rects.clear()
	_last_panel_rect = Rect2()
	_last_draw_count = 0


# 포인터가 어느 히트 사각 위에 있는지. 금화·무혼 명판 반쪽이 불씨 bounds 와 겹칠 일은 없지만
# 순서는 KINDS 고정(첫 일치 우선)이라 판정이 결정적이다.
static func resolve_hovered_kind(pointer: Vector2) -> String:
	for kind: String in KINDS:
		var rect: Rect2 = _hit_rects.get(kind, Rect2())
		if rect.has_area() and rect.has_point(pointer):
			return kind
	return ""


static func build_tooltip_data(kind: String, stakes: Dictionary) -> Dictionary:
	var currency: Dictionary = stakes.get("top_bar_currency_context", {})
	var row: Dictionary = stakes.get("ember_row", {})
	match kind:
		KIND_GOLD:
			return {
				"title": LanguageSettings.translate("hud.top_bar.tooltip.gold.title", "금화"),
				"value": LanguageSettings.translate("hud.top_bar.tooltip.gold.value", "보유 %s") % _format_amount(int(currency.get("gold_hud_amount", 0)), stakes),
				"body": LanguageSettings.translate("hud.top_bar.tooltip.gold.body", "등정 중에 모으는 재화입니다. 상점 구매와 수호령 샘터에 씁니다.\n경로 선택 화면에서 금화 픽업을 공으로 맞추면 얻습니다."),
			}
		KIND_MUHON:
			return {
				"title": LanguageSettings.translate("hud.top_bar.tooltip.muhon.title", "무혼"),
				"value": LanguageSettings.translate("hud.top_bar.tooltip.muhon.value", "보유 %s") % _format_amount(int(currency.get("tower_muhon_hud_amount", 0)), stakes),
				"body": LanguageSettings.translate("hud.top_bar.tooltip.muhon.body", "적을 꺾어 얻는 혼의 재화입니다. 전투 뒤 무공 카드를 고를 때 씁니다.\n적의 불씨를 모두 꺼뜨리면 그 최대치만큼 얻습니다."),
			}
		KIND_EMBER_PLAYER:
			return {
				"title": LanguageSettings.translate("hud.top_bar.tooltip.ember_player.title", "내 불씨"),
				"value": LanguageSettings.translate("hud.top_bar.tooltip.ember.value", "%d / %d") % [int(row.get("player_current", 0)), int(row.get("player_max", 0))],
				"body": LanguageSettings.translate("hud.top_bar.tooltip.ember_player.body", "등정 내내 이어지는 생명입니다. 실점하면 하나 꺼지고, 모두 꺼지면 등정이 끝납니다.\n층을 오르면 2개 되살아나고, 모닥불 정화·경로 픽업·상점으로도 되살릴 수 있습니다."),
			}
		KIND_EMBER_BOSS:
			return {
				"title": LanguageSettings.translate("hud.top_bar.tooltip.ember_boss.title", "적의 불씨"),
				"value": LanguageSettings.translate("hud.top_bar.tooltip.ember.value", "%d / %d") % [int(row.get("boss_current", 0)), int(row.get("boss_max", 0))],
				"body": LanguageSettings.translate("hud.top_bar.tooltip.ember_boss.body", "득점할 때마다 하나 꺼집니다. 모두 꺼뜨리면 승리하고, 그 수만큼 무혼을 얻습니다."),
			}
	return {}


# 판 사각만 계산(그리지 않음). 앵커 아래, 가로 중앙 정렬, 화면 안으로 클램프.
static func build_panel_layout(kind: String, stakes: Dictionary, anchor_rect: Rect2, view_size: Vector2, scale_factor: float) -> Dictionary:
	var font: Font = ThemeDB.fallback_font
	if font == null or not anchor_rect.has_area():
		return {}
	var data: Dictionary = build_tooltip_data(kind, stakes)
	if data.is_empty():
		return {}
	var ui_scale: float = clampf(scale_factor, 0.85, 1.35)
	var width: float = minf(BASE_WIDTH * ui_scale, maxf(180.0, view_size.x - 16.0))
	var padding: float = BASE_PADDING * ui_scale
	var icon_size: float = ICON_SOURCE_SIZE * ui_scale
	var text_width: float = maxf(120.0, width - padding * 2.0)
	var title_size: int = maxi(14, int(round(17.0 * ui_scale)))
	var value_size: int = maxi(12, int(round(14.0 * ui_scale)))
	var body_size: int = maxi(12, int(round(13.0 * ui_scale)))
	var header_height: float = maxf(icon_size, 22.0 * ui_scale)
	var value_line_height: float = 19.0 * ui_scale
	var body_line_height: float = 19.0 * ui_scale
	var body_lines: Array[String] = wrap_text(font, str(data.get("body", "")), body_size, text_width, MAX_BODY_LINES)
	var height: float = padding * 2.0 + header_height + 4.0 * ui_scale + value_line_height
	if not body_lines.is_empty():
		height += 9.0 * ui_scale + float(body_lines.size()) * body_line_height
	var notch_height: float = NOTCH_SOURCE_HEIGHT * ui_scale
	var gap: float = BASE_GAP_FROM_ANCHOR * ui_scale
	var position := Vector2(anchor_rect.get_center().x - width * 0.5, anchor_rect.end.y + gap)
	var notch_up := true
	if position.y + height > view_size.y - 8.0:
		# 아래 여백이 없으면 앵커 위로 (띠가 맨 위라 실전에서는 거의 안 탄다).
		position.y = anchor_rect.position.y - gap - height
		notch_up = false
	position.x = clampf(position.x, 8.0, maxf(8.0, view_size.x - width - 8.0))
	position.y = clampf(position.y, 8.0, maxf(8.0, view_size.y - height - 8.0))
	var notch_x: float = clampf(anchor_rect.get_center().x, position.x + padding, position.x + width - padding)
	return {
		"panel_rect": Rect2(position, Vector2(width, height)),
		"ui_scale": ui_scale, "padding": padding, "icon_size": icon_size,
		"title_size": title_size, "value_size": value_size, "body_size": body_size,
		"header_height": header_height, "value_line_height": value_line_height,
		"body_line_height": body_line_height, "body_lines": body_lines,
		"notch_x": notch_x, "notch_up": notch_up, "notch_height": notch_height,
		"data": data,
	}


# 반환값 = 발행한 드로우 수(0 = 그리지 않음).
static func draw(
	canvas: Object,
	kind: String,
	stakes: Dictionary,
	anchor_rect: Rect2,
	view_size: Vector2,
	scale_factor: float
) -> int:
	_last_panel_rect = Rect2()
	_last_draw_count = 0
	if canvas == null or kind == "":
		return 0
	var layout: Dictionary = build_panel_layout(kind, stakes, anchor_rect, view_size, scale_factor)
	if layout.is_empty():
		return 0
	var font: Font = ThemeDB.fallback_font
	var panel: Rect2 = layout.panel_rect
	var ui_scale: float = layout.ui_scale
	var padding: float = layout.padding
	var accent: Color = ACCENT_BY_KIND.get(kind, TITLE_COLOR)
	var count := 0

	# 그림자 2겹(바깥 흐림 → 안쪽 진함) → 옻칠 판 → 위쪽 광택 → 놋쇠 이중 테.
	canvas.draw_rect(panel.grow(3.0 * ui_scale), SHADOW_OUTER)
	canvas.draw_rect(Rect2(panel.position + Vector2(0.0, 2.0 * ui_scale), panel.size), SHADOW_INNER)
	canvas.draw_rect(panel, PANEL_FILL)
	count += 3
	var sheen_height: float = minf(panel.size.y * 0.45, float(layout.header_height) + padding)
	canvas.draw_primitive(
		PackedVector2Array([panel.position, Vector2(panel.end.x, panel.position.y),
			Vector2(panel.end.x, panel.position.y + sheen_height), Vector2(panel.position.x, panel.position.y + sheen_height)]),
		PackedColorArray([PANEL_SHEEN_TOP, PANEL_SHEEN_TOP, PANEL_SHEEN_BOTTOM, PANEL_SHEEN_BOTTOM]),
		PackedVector2Array()
	)
	count += 1
	var border_width: float = maxf(1.0, 1.0 * ui_scale)
	canvas.draw_rect(panel, BORDER_DARK, false, border_width)
	canvas.draw_rect(panel.grow(-2.0 * ui_scale), BORDER_BRASS, false, border_width)
	count += 2
	# 앵커를 가리키는 노치(판 위 또는 아래 변에 붙는 삼각형, 테와 같은 놋쇠).
	var notch_half: float = NOTCH_SOURCE_HALF_WIDTH * ui_scale
	var notch_h: float = float(layout.notch_height)
	var notch_x: float = float(layout.notch_x)
	if bool(layout.notch_up):
		var base_y: float = panel.position.y + border_width * 0.5
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(notch_x - notch_half, base_y), Vector2(notch_x, base_y - notch_h), Vector2(notch_x + notch_half, base_y)]), BORDER_BRASS)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(notch_x - notch_half + 2.0 * ui_scale, base_y + 2.0 * ui_scale), Vector2(notch_x, base_y - notch_h + 3.0 * ui_scale), Vector2(notch_x + notch_half - 2.0 * ui_scale, base_y + 2.0 * ui_scale)]), PANEL_FILL)
	else:
		var base_y: float = panel.end.y - border_width * 0.5
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(notch_x - notch_half, base_y), Vector2(notch_x, base_y + notch_h), Vector2(notch_x + notch_half, base_y)]), BORDER_BRASS)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(notch_x - notch_half + 2.0 * ui_scale, base_y - 2.0 * ui_scale), Vector2(notch_x, base_y + notch_h - 3.0 * ui_scale), Vector2(notch_x + notch_half - 2.0 * ui_scale, base_y - 2.0 * ui_scale)]), PANEL_FILL)
	count += 2

	# 머리: 아이콘 + 제목(제목은 아이콘 오른쪽, 세로 중앙).
	var x: float = panel.position.x + padding
	var y: float = panel.position.y + padding
	var icon_size: float = float(layout.icon_size)
	var header_height: float = float(layout.header_height)
	var icon_center := Vector2(x + icon_size * 0.5, y + header_height * 0.5)
	count += _draw_icon(canvas, kind, icon_center, icon_size, ui_scale, stakes)
	var title_size: int = int(layout.title_size)
	var title_x: float = x + icon_size + 8.0 * ui_scale
	var title_baseline: float = y + (header_height - font.get_height(title_size)) * 0.5 + font.get_ascent(title_size)
	count += _draw_text(canvas, font, str(layout.data.get("title", "")), Vector2(title_x, title_baseline), title_size, TITLE_COLOR)
	y += header_height + 4.0 * ui_scale
	# 수치 줄(종류별 강조색).
	var value_size: int = int(layout.value_size)
	count += _draw_text(canvas, font, str(layout.data.get("value", "")), Vector2(title_x, y + font.get_ascent(value_size)), value_size, accent)
	y += float(layout.value_line_height)
	# 본문.
	var body_lines: Array[String] = layout.body_lines
	if not body_lines.is_empty():
		y += 9.0 * ui_scale
		canvas.draw_line(Vector2(x, y - 4.0 * ui_scale), Vector2(panel.end.x - padding, y - 4.0 * ui_scale), DIVIDER_COLOR, 1.0)
		count += 1
		var body_size: int = int(layout.body_size)
		for line: String in body_lines:
			count += _draw_text(canvas, font, line, Vector2(x, y + font.get_ascent(body_size)), body_size, BODY_COLOR)
			y += float(layout.body_line_height)
	_last_panel_rect = panel
	_last_draw_count = count
	return count


static func _draw_icon(canvas: Object, kind: String, center: Vector2, size: float, ui_scale: float, stakes: Dictionary) -> int:
	match kind:
		KIND_GOLD:
			var renderer: Object = stakes.get("top_bar_currency_renderer", null)
			if renderer != null and renderer.has_method("draw_gold_coin_icon"):
				renderer.draw_gold_coin_icon(canvas, center, size, ui_scale)
				return 4
			canvas.draw_circle(center, size * 0.5, ACCENT_BY_KIND[KIND_GOLD])
			return 1
		KIND_MUHON:
			if canvas is CanvasItem:
				CommonStarpointVisualHost.draw_muhon_fallback(canvas as CanvasItem, center, size * 0.44, 1.0, 0.62, false, 0.0)
				return 4
			canvas.draw_circle(center, size * 0.44, ACCENT_BY_KIND[KIND_MUHON])
			return 1
		KIND_EMBER_PLAYER, KIND_EMBER_BOSS:
			var role: String = TextureCache.PIECE_HUD_FLAME_BLUE if kind == KIND_EMBER_PLAYER else TextureCache.PIECE_HUD_FLAME_RED
			var flame: Texture2D = TextureCache.get_texture(role)
			var tint := Color.WHITE
			if flame == null:
				flame = TextureCache.get_texture(TextureCache.PIECE_FLAME)
				tint = ACCENT_BY_KIND[kind]
			if flame != null and TextureCache.draw_quad(canvas, flame, center + Vector2(0.0, size * 0.06), Vector2(size * 0.86, size) * 1.25, 0.0, tint, tint, TextureCache.flame_frame_uv(0)):
				return 1
			canvas.draw_circle(center, size * 0.4, ACCENT_BY_KIND[kind])
			return 1
	return 0


static func _format_amount(amount: int, stakes: Dictionary) -> String:
	var renderer: Object = stakes.get("top_bar_currency_renderer", null)
	if renderer != null and renderer.has_method("format_gold_amount"):
		return str(renderer.format_gold_amount(amount))
	return str(maxi(0, amount))


# 어절 단위로 접되, 한 어절이 줄 폭을 넘으면(중국어·일본어처럼 공백이 없는 문장) 글자 단위로 자른다.
static func wrap_text(font: Font, text: String, font_size: int, max_width: float, max_lines: int) -> Array[String]:
	var lines: Array[String] = []
	for paragraph: String in text.split("\n"):
		var current := ""
		for word: String in paragraph.split(" ", false):
			var candidate: String = word if current == "" else "%s %s" % [current, word]
			if current != "" and _text_width(font, candidate, font_size) > max_width:
				lines.append(current)
				current = ""
				if lines.size() >= max_lines:
					return lines
				candidate = word
			if _text_width(font, candidate, font_size) <= max_width:
				current = candidate
				continue
			# 어절 자체가 넘친다: 글자 단위로 채운다.
			var prefix: String = "" if current == "" else current + " "
			var chunk := ""
			for character: String in word:
				if _text_width(font, prefix + chunk + character, font_size) > max_width and (chunk != "" or prefix != ""):
					lines.append(prefix + chunk)
					if lines.size() >= max_lines:
						return lines
					prefix = ""
					chunk = character
				else:
					chunk += character
			current = prefix + chunk
		if current != "" and lines.size() < max_lines:
			lines.append(current)
		if lines.size() >= max_lines:
			break
	return lines


static func _text_width(font: Font, text: String, font_size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x


static func _draw_text(canvas: Object, font: Font, text: String, baseline: Vector2, font_size: int, color: Color) -> int:
	if text == "":
		return 0
	canvas.draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, 2, TEXT_OUTLINE)
	canvas.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)
	return 2

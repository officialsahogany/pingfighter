extends RefCounted

# 상단 통합 띠의 "캐릭터 정보창 TAB" 힌트. "지도 M" 힌트 왼쪽(지도가 숨겨진 해상도면
# 명판 왼쪽), 같은 띠 높이에 캐릭터 상반신 실루엣 + TAB 키캡을 그린다(사용자 요청 9/12).
#
# 규약
# - 실루엣은 imagegen 이 아니라 부트 프리웜에서 한 번 굽는 절차 조각이다(머리 원 +
#   어깨 돔 SDF, 한지→놋쇠 세로 그라디언트, 안쪽 림 음영, 머리 하이라이트). 닫힌 둘레
#   선은 긋지 않는다 — 채움 + 그림자 판으로 읽힌다. 사용자가 비트맵 실루엣을 원하면
#   ICON 텍스처만 imagegen 결과로 교체하면 된다(레이아웃·클릭·호버 계약 불변).
# - 표시 + 클릭 진입점: TAB 키와 힌트 클릭(press-arm → release-open) 둘 다
#   battle_character_info_input_router 가 소유한다. 이 모듈은 마지막으로 그린 히트
#   사각만 발행한다(get_hit_rect). 가시성 게이트는 scoreboard_renderer.get_info_hint_hit_rect.
# - 호버/프레스·키캡·발광은 지도 힌트와 같은 도구(ember_top_bar_map_hint.draw_keycap /
#   draw_hover_glow)를 써서 두 힌트가 한 벌로 읽힌다. 두 플래그는 리테인드 키에 실린다.
# - 레이아웃 앵커: 지도 힌트가 그려지면 그 bounds 왼쪽(RAIL_GAP), 아니면 명판 바깥 끝
#   왼쪽. 여백 부족·왼쪽 HUD 충돌이면 통째로 숨긴다(지도 힌트는 그대로).
# - GRT-003/063: texture() 는 캐시 조회 전용. 부트 소유자 = 지도 힌트 스텝 바로 뒤
#   (battle_boot_resource_prewarm_controller.prewarm_runtime_perk_overlay_assets_step).

const EmberTopBarMapHint := preload("res://scripts/hud/ember_top_bar_map_hint.gd")

const KEY_LABEL := "TAB"

# 실루엣 조각(픽셀). 셀 가장자리 6px 는 비워 둔다(회전은 없지만 축소 필터 번짐 방지).
const SILHOUETTE_CELL := 128
const SILHOUETTE_HEAD_CENTER := Vector2(64.0, 41.0)
const SILHOUETTE_HEAD_RADIUS := 23.0
const SILHOUETTE_SHOULDER_CENTER := Vector2(64.0, 120.0)
const SILHOUETTE_SHOULDER_RADIUS := 46.0
const SILHOUETTE_SHOULDER_FLOOR := 118.0
const SILHOUETTE_FEATHER := 0.9
const SILHOUETTE_RIM_DEPTH := 7.0
const SILHOUETTE_TOP := Color(0.99, 0.94, 0.76)
const SILHOUETTE_BOTTOM := Color(0.84, 0.64, 0.33)
const SILHOUETTE_RIM_DARKEN := 0.22
const SILHOUETTE_HIGHLIGHT_CENTER := Vector2(55.0, 33.0)
const SILHOUETTE_HIGHLIGHT_RADIUS := 11.0
const SILHOUETTE_HIGHLIGHT_GAIN := 0.14

# 띠 소스 px 단위(크롬 scale 배). 상반신은 두루마리보다 조밀하니 조금 작게, TAB 키캡 글자는
# M 보다 한 단계 작게(세 글자라 폭이 이미 넓다).
const ICON_SOURCE_SIZE := 112.0
const KEYCAP_SOURCE_HEIGHT := 74.0
const KEYCAP_SOURCE_MIN_WIDTH := 70.0
const KEYCAP_FONT_SOURCE_SIZE := 40.0
const ICON_KEYCAP_SOURCE_GAP := 8.0
const RAIL_SOURCE_GAP := 30.0
const SHADOW_SOURCE_DROP := 3.0
const SHADOW_COLOR := Color(0.0, 0.0, 0.0, 0.55)
const ICON_MODULATE_IDLE := Color(1.0, 1.0, 1.0, 1.0)
const ICON_MODULATE_HOVER := Color(1.12, 1.09, 1.02, 1.0)
const ICON_MODULATE_PRESSED := Color(1.04, 0.98, 0.90, 1.0)

static var _texture: Texture2D = null
static var _prewarm_attempted := false
static var _hit_rect := Rect2()


# 부트 사다리 한 스텝. 128px 조각 한 장을 통째로 굽는다(16k 픽셀, 로딩 프레임 안).
static func prewarm_step() -> bool:
	if _prewarm_attempted:
		return true
	_prewarm_attempted = true
	var image := Image.create(SILHOUETTE_CELL, SILHOUETTE_CELL, false, Image.FORMAT_RGBA8)
	for y in range(SILHOUETTE_CELL):
		for x in range(SILHOUETTE_CELL):
			image.set_pixel(x, y, _silhouette_pixel(Vector2(float(x) + 0.5, float(y) + 0.5)))
	image.generate_mipmaps()
	var baked := ImageTexture.create_from_image(image)
	var filtered := CanvasTexture.new()
	filtered.diffuse_texture = baked
	filtered.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_texture = filtered
	return true


static func prewarm() -> void:
	while not prewarm_step():
		pass


static func texture() -> Texture2D:
	return _texture


static func is_prewarmed() -> bool:
	return _prewarm_attempted


static func reset_cache_for_test() -> void:
	_texture = null
	_prewarm_attempted = false
	_hit_rect = Rect2()


static func get_hit_rect() -> Rect2:
	return _hit_rect


static func clear_hit_rect() -> void:
	_hit_rect = Rect2()


static func is_enabled() -> bool:
	return _texture != null


# 머리 원 + 어깨 돔(바닥 평탄) 합집합 SDF. 픽셀 좌표 = 셀 좌표(0..128).
static func silhouette_distance(p: Vector2) -> float:
	var head: float = p.distance_to(SILHOUETTE_HEAD_CENTER) - SILHOUETTE_HEAD_RADIUS
	var dome: float = p.distance_to(SILHOUETTE_SHOULDER_CENTER) - SILHOUETTE_SHOULDER_RADIUS
	dome = maxf(dome, p.y - SILHOUETTE_SHOULDER_FLOOR)
	return minf(head, dome)


static func _silhouette_pixel(p: Vector2) -> Color:
	var margin: float = 6.0
	if p.x < margin or p.y < margin or p.x > float(SILHOUETTE_CELL) - margin or p.y > float(SILHOUETTE_CELL) - margin:
		return Color(1.0, 1.0, 1.0, 0.0)
	var d: float = silhouette_distance(p)
	var alpha: float = 1.0 - smoothstep(-SILHOUETTE_FEATHER, SILHOUETTE_FEATHER, d)
	if alpha <= 0.0:
		return Color(1.0, 1.0, 1.0, 0.0)
	var t: float = clampf((p.y - 18.0) / 100.0, 0.0, 1.0)
	var color: Color = SILHOUETTE_TOP.lerp(SILHOUETTE_BOTTOM, t)
	# 안쪽 림 음영: 가장자리 RIM_DEPTH px 안쪽으로 어두워져 판이 아니라 덩어리로 읽힌다.
	var rim: float = clampf((d + SILHOUETTE_RIM_DEPTH) / SILHOUETTE_RIM_DEPTH, 0.0, 1.0)
	color = color.darkened(SILHOUETTE_RIM_DARKEN * rim)
	# 머리 왼쪽 위 부드러운 하이라이트.
	var highlight: float = clampf(1.0 - p.distance_to(SILHOUETTE_HIGHLIGHT_CENTER) / SILHOUETTE_HIGHLIGHT_RADIUS, 0.0, 1.0)
	color = color.lightened(SILHOUETTE_HIGHLIGHT_GAIN * highlight * highlight)
	return Color(color.r, color.g, color.b, alpha)


# chrome = 띠 크롬 레이아웃. 지도 힌트가 켜져 있으면 그 왼쪽에, 아니면 명판 왼쪽에 앉는다.
static func build_layout(chrome: Dictionary, hud_rects: Dictionary = {}) -> Dictionary:
	if chrome.is_empty() or not bool(chrome.get("left_plaque_visible", false)):
		return {}
	var scale: float = float(chrome.get("scale", 0.0))
	if scale <= 0.0:
		return {}
	var plaque: Rect2 = chrome.get("left_plaque_rect", Rect2())
	if not plaque.has_area():
		return {}
	var right_edge: float = plaque.position.x - EmberTopBarMapHint.PLAQUE_SOURCE_GAP * scale
	var map_layout: Dictionary = EmberTopBarMapHint.build_layout(chrome, hud_rects) if EmberTopBarMapHint.is_enabled() else {}
	if not map_layout.is_empty():
		right_edge = (map_layout.bounds as Rect2).position.x - RAIL_SOURCE_GAP * scale
	var well: Rect2 = chrome.get("currency_rect", Rect2())
	var center_y: float = well.get_center().y if well.has_area() else float(chrome.get("groove_center_y", plaque.get_center().y))
	var icon_size: float = ICON_SOURCE_SIZE * scale
	var keycap_height: float = KEYCAP_SOURCE_HEIGHT * scale
	var font_size: int = maxi(8, int(round(KEYCAP_FONT_SOURCE_SIZE * scale)))
	var keycap_width: float = maxf(KEYCAP_SOURCE_MIN_WIDTH * scale, _glyph_width(font_size) + keycap_height * 0.55)
	var gap: float = ICON_KEYCAP_SOURCE_GAP * scale
	var total_width: float = icon_size + gap + keycap_width
	var left_edge: float = right_edge - total_width
	if bool(chrome.get("full_bleed", false)):
		left_edge = (map_layout.bounds as Rect2).end.x + RAIL_SOURCE_GAP * scale if not map_layout.is_empty() else plaque.end.x + EmberTopBarMapHint.PLAQUE_SOURCE_GAP * scale
	if left_edge < EmberTopBarMapHint.SCREEN_EDGE_SOURCE_MARGIN * scale:
		return {}
	var icon_rect := Rect2(Vector2(left_edge, center_y - icon_size * 0.5), Vector2(icon_size, icon_size))
	var keycap_rect := Rect2(
		Vector2(icon_rect.end.x + gap, center_y - keycap_height * 0.5),
		Vector2(keycap_width, keycap_height)
	)
	var bounds: Rect2 = icon_rect.merge(keycap_rect)
	for rect_value in hud_rects.get("left", []):
		if rect_value is Rect2 and (rect_value as Rect2).has_area() and bounds.grow(6.0).intersects(rect_value):
			return {}
	return {
		"icon_rect": icon_rect,
		"keycap_rect": keycap_rect,
		"bounds": bounds,
		"scale": scale,
		"font_size": font_size,
		"anchored_to_map": not map_layout.is_empty(),
	}


# 반환값 = 발행한 드로우 수(0 = 숨김/미준비). 리테인드 호스트 안에서만 불린다.
static func draw(
	canvas: Object,
	chrome: Dictionary,
	hud_rects: Dictionary = {},
	hover: bool = false,
	pressed: bool = false,
	enabled: bool = true
) -> int:
	_hit_rect = Rect2()
	if canvas == null or not is_enabled():
		return 0
	var layout: Dictionary = build_layout(chrome, hud_rects)
	if layout.is_empty():
		return 0
	_hit_rect = layout.bounds if enabled else Rect2()
	hover = hover and enabled
	pressed = pressed and enabled
	var alpha := 1.0 if enabled else 0.45
	var scale: float = float(layout.scale)
	var icon_rect: Rect2 = layout.icon_rect
	var draw_count := 0
	if hover or pressed:
		draw_count += EmberTopBarMapHint.draw_hover_glow(canvas, icon_rect, pressed)
	var drawn_icon: Rect2 = icon_rect
	var modulate: Color = ICON_MODULATE_IDLE
	if pressed:
		modulate = ICON_MODULATE_PRESSED
		drawn_icon = Rect2(icon_rect.position + Vector2(0.0, EmberTopBarMapHint.PRESSED_SOURCE_DROP * scale), icon_rect.size)
	elif hover:
		modulate = ICON_MODULATE_HOVER
	# 먹 그림자 판 → 실루엣. 둘 다 같은 조각이라 윤곽이 정확히 겹친다.
	modulate.a *= alpha
	canvas.draw_texture_rect(_texture, Rect2(drawn_icon.position + Vector2(0.0, SHADOW_SOURCE_DROP * scale), drawn_icon.size), false, Color(SHADOW_COLOR, SHADOW_COLOR.a * alpha))
	canvas.draw_texture_rect(_texture, drawn_icon, false, modulate)
	draw_count += 2
	draw_count += EmberTopBarMapHint.draw_keycap(canvas, layout.keycap_rect, scale, int(layout.font_size), hover or pressed, KEY_LABEL, alpha)
	return draw_count


static func _glyph_width(font_size: int) -> float:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return float(font_size) * 0.8 * 3.0
	return font.get_string_size(KEY_LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x

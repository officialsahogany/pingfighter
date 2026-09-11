extends RefCounted

# 상단 통합 띠의 "지도 M" 힌트. 금화·무혼 명판(왼쪽 명판)의 바깥 끝 왼쪽, 같은 띠 높이에
# 두루마리 지도 그림(수용된 imagegen 아이콘) + 가운데 M 키캡을 그린다(사용자 결정 9/12,
# 이전 좌측 필러 중단 힌트는 제거됨).
#
# 규약
# - 표시 전용 힌트다. M 키 지도 개폐는 battle_tower_map_overlay_input_router 가 소유한다.
# - 좌표계는 띠 크롬(ember_top_bar_chrome.build_layout)의 화면 좌표·`scale` 을 그대로 쓴다.
#   명판이 안 보이는 해상도(letterbox 부족)나 왼쪽 HUD 사각과 겹치면 통째로 숨긴다 —
#   잘라 그리지 않는다(GRT-021 자매).
# - GRT-003/004: texture() 는 캐시 조회 전용이다. 아이콘은 prewarm_step() 이 부트 사다리에서
#   한 번 로드해 밉맵을 만들고 CanvasTexture 로 감싼다. 배틀 캔버스가 NEAREST 필터라
#   256px 아이콘을 40px 대로 줄이면 점선 행로가 깨지므로 CanvasTexture 자체 필터를
#   LINEAR_WITH_MIPMAPS 로 못 박는다(runtime_perk_icon_renderer 와 같은 기법).
# - GRT-063: 부트 소유자 = battle_boot_resource_prewarm_controller.prewarm_runtime_perk_overlay_assets_step
#   (불씨 조각 사다리 바로 뒤). 소유자가 없으면 힌트는 조용히 안 그려진다.

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)

# 수용된 imagegen 두루마리 지도 아이콘(docs/tower_map_iconography_report.md, 소비자 0 이던 것).
const ICON_PATH := "res://assets/sprites/tower/map_icons/map_hint_imagegen_v1.png"
const KEY_LABEL := "M"

# 띠 소스 px 단위(크롬 `scale` 을 곱해 화면 px 가 된다). 아이콘은 명판 우물(111)보다 조금
# 크게(두루마리 실루엣이 우물 글자와 같은 무게로 읽히도록), 키캡 글자는 명판 글자보다 한 단계 크게.
const ICON_SOURCE_SIZE := 122.0
const KEYCAP_SOURCE_HEIGHT := 74.0
const KEYCAP_SOURCE_MIN_WIDTH := 70.0
const KEYCAP_FONT_SOURCE_SIZE := 50.0
const ICON_KEYCAP_SOURCE_GAP := 10.0
const PLAQUE_SOURCE_GAP := 22.0
const SCREEN_EDGE_SOURCE_MARGIN := 16.0

# 띠 팔레트: 먹 바탕 + 놋쇠 테 + 한지색 글자(명판 금화 글자 계열).
const KEYCAP_SHADOW := Color(0.0, 0.0, 0.0, 0.62)
const KEYCAP_FILL := Color(0.075, 0.048, 0.032, 0.94)
const KEYCAP_BORDER := Color(0.76, 0.56, 0.22, 0.96)
const KEYCAP_TEXT := Color(0.98, 0.90, 0.68, 1.0)
const KEYCAP_TEXT_OUTLINE := Color(0.02, 0.012, 0.008, 0.88)

static var _texture: Texture2D = null
static var _prewarm_attempted := false
static var _keycap_style: StyleBoxFlat = null


# 부트 사다리 한 스텝. 256px 아이콘 한 장이라 한 스텝에 끝난다. true = 준비 완료(또는
# 자산 부재로 더 시도하지 않음).
static func prewarm_step() -> bool:
	if _prewarm_attempted:
		return true
	_prewarm_attempted = true
	var source: Texture2D = ProjectResourceLoader.load_imported_texture(
		ICON_PATH,
		"Top bar map hint icon is missing; the M hint stays hidden",
		"Top bar map hint icon failed to load; the M hint stays hidden"
	)
	if source == null:
		return true
	var image: Image = source.get_image()
	if image == null or image.is_empty():
		return true
	if image.is_compressed():
		image.decompress()
	image.generate_mipmaps()
	var mipmapped := ImageTexture.create_from_image(image)
	var filtered := CanvasTexture.new()
	filtered.diffuse_texture = mipmapped
	filtered.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_texture = filtered
	_keycap_style = StyleBoxFlat.new()
	return true


static func prewarm() -> void:
	while not prewarm_step():
		pass


# 캐시 조회 전용(GRT-003).
static func texture() -> Texture2D:
	return _texture


static func is_prewarmed() -> bool:
	return _prewarm_attempted


static func reset_cache_for_test() -> void:
	_texture = null
	_prewarm_attempted = false
	_keycap_style = null


# 힌트가 그려질 조건: 탑 수직 슬라이스(M 지도)가 켜져 있고 아이콘이 준비돼 있다.
# 리테인드 상태 키(scoreboard_renderer._build_top_mini_state_key)가 이 값을 실어
# 준비 전→후 전환 프레임에 한 번 다시 그린다.
static func is_enabled() -> bool:
	return _texture != null and TowerAscentFeatureFlags.is_vertical_slice_enabled()


# chrome = ember_top_bar_chrome.build_layout 결과. hud_rects = 같은 호출에 준 좌/우 HUD 사각.
# 반환: {} = 숨김. 아니면 icon_rect / keycap_rect / bounds / scale / font_size.
static func build_layout(chrome: Dictionary, hud_rects: Dictionary = {}) -> Dictionary:
	if chrome.is_empty() or not bool(chrome.get("left_plaque_visible", false)):
		return {}
	var scale: float = float(chrome.get("scale", 0.0))
	if scale <= 0.0:
		return {}
	var plaque: Rect2 = chrome.get("left_plaque_rect", Rect2())
	if not plaque.has_area():
		return {}
	var well: Rect2 = chrome.get("currency_rect", Rect2())
	var center_y: float = well.get_center().y if well.has_area() else float(chrome.get("groove_center_y", plaque.get_center().y))
	var icon_size: float = ICON_SOURCE_SIZE * scale
	var keycap_height: float = KEYCAP_SOURCE_HEIGHT * scale
	var font_size: int = maxi(8, int(round(KEYCAP_FONT_SOURCE_SIZE * scale)))
	var keycap_width: float = maxf(KEYCAP_SOURCE_MIN_WIDTH * scale, _glyph_width(font_size) + keycap_height * 0.55)
	var gap: float = ICON_KEYCAP_SOURCE_GAP * scale
	var total_width: float = icon_size + gap + keycap_width
	var right_edge: float = plaque.position.x - PLAQUE_SOURCE_GAP * scale
	var left_edge: float = right_edge - total_width
	if left_edge < SCREEN_EDGE_SOURCE_MARGIN * scale:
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
	}


# 반환값 = 발행한 드로우 수(0 = 숨김/미준비). 리테인드 호스트 안에서만 불린다.
static func draw(canvas: Object, chrome: Dictionary, hud_rects: Dictionary = {}) -> int:
	if canvas == null or not is_enabled():
		return 0
	var layout: Dictionary = build_layout(chrome, hud_rects)
	if layout.is_empty():
		return 0
	var draw_count := 0
	canvas.draw_texture_rect(_texture, layout.icon_rect, false)
	draw_count += 1
	draw_count += _draw_keycap(canvas, layout.keycap_rect, float(layout.scale), int(layout.font_size))
	return draw_count


static func _glyph_width(font_size: int) -> float:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return float(font_size) * 0.8
	return font.get_string_size(KEY_LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x


static func _draw_keycap(canvas: Object, rect: Rect2, scale: float, font_size: int) -> int:
	var draw_count := 0
	var shadow_drop: float = maxf(1.0, round(3.0 * scale))
	if _keycap_style != null and canvas.has_method("draw_style_box"):
		var radius: int = maxi(2, int(round(rect.size.y * 0.24)))
		var border: int = maxi(1, int(round(3.4 * scale)))
		_keycap_style.set_corner_radius_all(radius)
		_keycap_style.set_border_width_all(border)
		# 살짝 떠 보이도록 아래에 먹 그림자 판을 먼저 깐 뒤 몸체를 올린다.
		_keycap_style.bg_color = KEYCAP_SHADOW
		_keycap_style.border_color = Color(0.0, 0.0, 0.0, 0.0)
		canvas.draw_style_box(_keycap_style, Rect2(rect.position + Vector2(0.0, shadow_drop), rect.size))
		_keycap_style.bg_color = KEYCAP_FILL
		_keycap_style.border_color = KEYCAP_BORDER
		canvas.draw_style_box(_keycap_style, rect)
		draw_count += 2
	else:
		canvas.draw_rect(Rect2(rect.position + Vector2(0.0, shadow_drop), rect.size), KEYCAP_SHADOW, true)
		canvas.draw_rect(rect, KEYCAP_FILL, true)
		canvas.draw_rect(rect, KEYCAP_BORDER, false, maxf(1.0, 3.4 * scale))
		draw_count += 3
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return draw_count
	var glyph_size: Vector2 = font.get_string_size(KEY_LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var baseline := Vector2(
		rect.position.x + (rect.size.x - glyph_size.x) * 0.5,
		rect.get_center().y - glyph_size.y * 0.5 + font.get_ascent(font_size)
	)
	canvas.draw_string_outline(
		font, baseline, KEY_LABEL,
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, maxi(1, int(round(2.0 * scale))), KEYCAP_TEXT_OUTLINE
	)
	canvas.draw_string(font, baseline, KEY_LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, KEYCAP_TEXT)
	return draw_count + 2

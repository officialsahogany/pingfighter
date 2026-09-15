extends RefCounted

# 상단 통합 띠의 "지도 M" 힌트. 금화·무혼 명판(왼쪽 명판)의 바깥 끝 왼쪽, 같은 띠 높이에
# 두루마리 지도 그림(수용된 imagegen 아이콘) + 가운데 M 키캡을 그린다(사용자 결정 9/12,
# 이전 좌측 필러 중단 힌트는 제거됨).
#
# 규약
# - 표시 + 클릭 진입점. M 키와 힌트 클릭(press-arm → release-open) 둘 다
#   battle_tower_map_overlay_input_router 가 소유한다. 이 모듈은 마지막으로 그린
#   히트 사각만 발행한다(get_hit_rect) — 그린 자리와 클릭 자리가 한 레이아웃에서
#   나오므로 갈라질 수 없다(GRT-022 자매). 호스트 가시성 게이트는
#   scoreboard_renderer.get_map_hint_hit_rect 가 얹는다.
# - 호버/프레스: UI-001. 호버 = 아이콘 둘레 따뜻한 빛(불씨 halo 조각 2겹, 사각 테두리
#   없음 — UI-008) + 아이콘 밝기 리프트 + 키캡 테 밝힘. 프레스 = 빛이 조이고 아이콘이
#   한 px 내려앉는다. 두 플래그는 리테인드 상태 키에 실린다(GRT-020).
# - 좌표계는 띠 크롬(ember_top_bar_chrome.build_layout)의 화면 좌표·`scale` 을 그대로 쓴다.
#   명판이 안 보이는 해상도(letterbox 부족)나 왼쪽 HUD 사각과 겹치면 통째로 숨긴다 —
#   잘라 그리지 않는다(GRT-021 자매).
# - GRT-003/004: texture() 는 캐시 조회 전용이다. 아이콘은 prewarm_step() 이 부트 사다리에서
#   한 번 로드해 밉맵을 만들고 CanvasTexture 로 감싼다. 배틀 캔버스가 NEAREST 필터라
#   256px 아이콘을 40px 대로 줄이면 점선 행로가 깨지므로 CanvasTexture 자체 필터를
#   LINEAR_WITH_MIPMAPS 로 못 박는다(runtime_perk_icon_renderer 와 같은 기법).
# - GRT-063: 부트 소유자 = battle_boot_resource_prewarm_controller.prewarm_runtime_perk_overlay_assets_step
#   (불씨 조각 사다리 바로 뒤 — 호버 빛이 쓰는 halo 조각도 그 사다리가 굽는다).
#   소유자가 없으면 힌트는 조용히 안 그려진다.

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const EmberPresentationTextureCache := preload(
	"res://scripts/hud/ember_presentation_texture_cache.gd"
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
const KEYCAP_BORDER_HOVER := Color(1.0, 0.82, 0.40, 1.0)
const KEYCAP_TEXT := Color(0.98, 0.90, 0.68, 1.0)
const KEYCAP_TEXT_OUTLINE := Color(0.02, 0.012, 0.008, 0.88)

# 호버 빛: 불씨 halo 조각(흰 알파 마스크)을 금빛으로 틴트해 아이콘 뒤에 두 겹 깐다.
# 바깥 겹은 넓고 옅게(둘레가 은은히 빛남), 안쪽 겹은 실루엣 바로 뒤를 채운다.
# halo 조각의 밝은 띠 피크는 반지름 0.34(쿼드 반폭 기준)라 바깥 겹 2.6배 = 피크가
# 아이콘 가장자리(0.44 아이콘)에 앉고 0.85 아이콘 안에서 사그라든다 — 명판(0.9+ 아이콘
# 거리)에는 닿지 않는다.
const GLOW_TOP := Color(1.0, 0.90, 0.58)
const GLOW_BOTTOM := Color(1.0, 0.72, 0.30)
const GLOW_OUTER_SCALE_HOVER := 2.6
const GLOW_INNER_SCALE_HOVER := 1.9
const GLOW_OUTER_SCALE_PRESSED := 2.3
const GLOW_INNER_SCALE_PRESSED := 1.7
const GLOW_OUTER_ALPHA_HOVER := 0.55
const GLOW_INNER_ALPHA_HOVER := 0.60
const GLOW_OUTER_ALPHA_PRESSED := 0.70
const GLOW_INNER_ALPHA_PRESSED := 0.78
const ICON_MODULATE_IDLE := Color(1.0, 1.0, 1.0, 1.0)
const ICON_MODULATE_HOVER := Color(1.14, 1.10, 1.02, 1.0)
const ICON_MODULATE_PRESSED := Color(1.06, 1.00, 0.90, 1.0)
const PRESSED_SOURCE_DROP := 3.0

static var _texture: Texture2D = null
static var _prewarm_attempted := false
# 키캡 판 스타일(지도·정보창 힌트 공용). 스크립트 로드 시 한 번 만들고 draw 에서는 값만 바꾼다.
static var _keycap_style: StyleBoxFlat = StyleBoxFlat.new()
# 마지막 draw 가 발행한 클릭 사각(화면 좌표). 숨김/미준비 프레임은 빈 사각.
static var _hit_rect := Rect2()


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
	_hit_rect = Rect2()


# 마지막 draw 가 실제로 그린 힌트(아이콘 + 키캡)의 화면 사각. 빈 사각 = 지금 안 보임.
static func get_hit_rect() -> Rect2:
	return _hit_rect


static func clear_hit_rect() -> void:
	_hit_rect = Rect2()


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
	if bool(chrome.get("full_bleed", false)):
		left_edge = plaque.end.x + PLAQUE_SOURCE_GAP * scale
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
# hover/pressed 는 scoreboard_renderer 가 포인터로 판정해 stakes 로 넘긴다.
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
	var scale: float = float(layout.scale)
	var icon_rect: Rect2 = layout.icon_rect
	var draw_count := 0
	if hover or pressed:
		draw_count += draw_hover_glow(canvas, icon_rect, pressed)
	var modulate: Color = ICON_MODULATE_IDLE
	var drawn_icon: Rect2 = icon_rect
	if pressed:
		modulate = ICON_MODULATE_PRESSED
		drawn_icon = Rect2(icon_rect.position + Vector2(0.0, PRESSED_SOURCE_DROP * scale), icon_rect.size)
	elif hover:
		modulate = ICON_MODULATE_HOVER
	modulate.a *= 1.0 if enabled else 0.45
	canvas.draw_texture_rect(_texture, drawn_icon, false, modulate)
	draw_count += 1
	draw_count += draw_keycap(canvas, layout.keycap_rect, scale, int(layout.font_size), hover or pressed, KEY_LABEL, 1.0 if enabled else 0.45)
	return draw_count


# 아이콘 둘레의 따뜻한 빛(지도·정보창 힌트 공용). 조각이 아직 없으면(부트 사다리 전) 빛만
# 생략한다 — 폴백 원/선 없음.
static func draw_hover_glow(canvas: Object, icon_rect: Rect2, pressed: bool) -> int:
	var halo: Texture2D = EmberPresentationTextureCache.get_texture(EmberPresentationTextureCache.PIECE_HALO)
	if halo == null or not canvas.has_method("draw_primitive"):
		return 0
	var center: Vector2 = icon_rect.get_center()
	var outer_scale: float = GLOW_OUTER_SCALE_PRESSED if pressed else GLOW_OUTER_SCALE_HOVER
	var inner_scale: float = GLOW_INNER_SCALE_PRESSED if pressed else GLOW_INNER_SCALE_HOVER
	var outer_alpha: float = GLOW_OUTER_ALPHA_PRESSED if pressed else GLOW_OUTER_ALPHA_HOVER
	var inner_alpha: float = GLOW_INNER_ALPHA_PRESSED if pressed else GLOW_INNER_ALPHA_HOVER
	var drawn := 0
	if EmberPresentationTextureCache.draw_quad(
		canvas, halo, center, icon_rect.size * outer_scale, 0.0,
		Color(GLOW_TOP.r, GLOW_TOP.g, GLOW_TOP.b, outer_alpha),
		Color(GLOW_BOTTOM.r, GLOW_BOTTOM.g, GLOW_BOTTOM.b, outer_alpha * 0.85)
	):
		drawn += 1
	if EmberPresentationTextureCache.draw_quad(
		canvas, halo, center, icon_rect.size * inner_scale, 0.0,
		Color(GLOW_TOP.r, GLOW_TOP.g, GLOW_TOP.b, inner_alpha),
		Color(GLOW_BOTTOM.r, GLOW_BOTTOM.g, GLOW_BOTTOM.b, inner_alpha)
	):
		drawn += 1
	return drawn


static func _glyph_width(font_size: int) -> float:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return float(font_size) * 0.8
	return font.get_string_size(KEY_LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x


# 키캡 한 개(지도·정보창 힌트 공용): 먹 그림자 판 → 몸체(놋쇠 테) → 글자.
static func draw_keycap(canvas: Object, rect: Rect2, scale: float, font_size: int, lit: bool = false, label: String = KEY_LABEL, alpha: float = 1.0) -> int:
	var draw_count := 0
	var shadow_drop: float = maxf(1.0, round(3.0 * scale))
	var border_color: Color = KEYCAP_BORDER_HOVER if lit else KEYCAP_BORDER
	border_color.a *= alpha
	var shadow := Color(KEYCAP_SHADOW, KEYCAP_SHADOW.a * alpha)
	var fill := Color(KEYCAP_FILL, KEYCAP_FILL.a * alpha)
	if _keycap_style != null and canvas.has_method("draw_style_box"):
		var radius: int = maxi(2, int(round(rect.size.y * 0.24)))
		var border: int = maxi(1, int(round(3.4 * scale)))
		_keycap_style.set_corner_radius_all(radius)
		_keycap_style.set_border_width_all(border)
		# 살짝 떠 보이도록 아래에 먹 그림자 판을 먼저 깐 뒤 몸체를 올린다.
		_keycap_style.bg_color = shadow
		_keycap_style.border_color = Color(0.0, 0.0, 0.0, 0.0)
		canvas.draw_style_box(_keycap_style, Rect2(rect.position + Vector2(0.0, shadow_drop), rect.size))
		_keycap_style.bg_color = fill
		_keycap_style.border_color = border_color
		canvas.draw_style_box(_keycap_style, rect)
		draw_count += 2
	else:
		canvas.draw_rect(Rect2(rect.position + Vector2(0.0, shadow_drop), rect.size), shadow, true)
		canvas.draw_rect(rect, fill, true)
		canvas.draw_rect(rect, border_color, false, maxf(1.0, 3.4 * scale))
		draw_count += 3
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return draw_count
	var glyph_size: Vector2 = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var baseline := Vector2(
		rect.position.x + (rect.size.x - glyph_size.x) * 0.5,
		rect.get_center().y - glyph_size.y * 0.5 + font.get_ascent(font_size)
	)
	canvas.draw_string_outline(
		font, baseline, label,
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, maxi(1, int(round(2.0 * scale))), Color(KEYCAP_TEXT_OUTLINE, KEYCAP_TEXT_OUTLINE.a * alpha)
	)
	canvas.draw_string(font, baseline, label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color(KEYCAP_TEXT, KEYCAP_TEXT.a * alpha))
	return draw_count + 2

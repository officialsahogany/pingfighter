extends RefCounted

# 즉살 연출 그림(2026-10-05). 상태는 instant_kill_state.gd, 겹·좌표·생명주기는 instant_kill_fx_host.gd.
# 사용자 "보스가 공을 바로앞에 두고있을 때 … 공이 보스 뒤로 넘어가면서 보스가 패배 … '즉살!' 이라는 연출" → "이런 득점이
# 나올때마다" → "즉살은 여러경우에서 발동이되는데 … 무공이름이 나타나게하지않고 그냥 즉살자체를 고유기 느낌으로".
# 즉살은 무엇이 공을 되돌렸든(회천비륜·선풍각·지맥진동 바위 …) 공이 보스를 뚫고 지나간 득점이다. 그래서 친 기술 이름 대신
# 즉살이라는 고유기의 이름판을 건다: 화면을 가로지르는 먹 띠, 그 위에 내리꽂히는 큰 붓글씨 "즉살", 끝에 찍히는 주홍 낙관.
#
# 박자(state.frame, 60fps 프레임 단위. 시계는 이 하나다: GRT-007). 득점판 두루마리는 FRAME_TOTAL 동안 서서 기다린다
# (scoreboard_state.set_impact_hold). 그래서 이 연출은 두루마리가 덮기 전, 멈춘 전장 위에서 처음부터 끝까지 보인다.
#   0~4    일획   공이 지나간 길이 보스 몸을 가르는 먹 한 획으로 아래에서 위로 그어진다. 같은 순간 보스 그림 자체가
#                 그 선을 따라 두 쪽으로 어긋나고(화면 읽기 셰이더, 대상 자체를 변형) 하얗게 질린다. 꿰뚫린 자리에
#                 금빛 섬광, 가른 틈에 주홍 빛, 공이 날아간 쪽으로 불티.
#   2~26   먹방울 가른 선 양쪽으로 먹방울이 튄다.
#   3~9    먹 띠  보스 아래 전장 가운데를 굵은 붓이 왼쪽에서 오른쪽으로 쓸고 지나간다(머리는 먹이 고이고 꼬리는 마른 붓).
#   6~14   이름   먹 띠 위에 종이빛 큰 붓글씨 "즉살"(7개 언어, 붓 글꼴 + CJK 폴백, 화면 픽셀 크기 래스터)이 크게 떠서
#                 내리꽂히고(9) 금빛이 터지며 먹방울이 띠 가장자리로 튄다.
#   12~19  낙관   띠 오른쪽 끝에 세로 주홍 낙관(즉살, 백문인)이 찍힌다(15).
#   20~32  아묾   어긋난 몸이 제자리로 돌아온다. 획은 마르며 조금 옅어진다.
#   40~54  여운   획·이름판이 사라진다(FRAME_TOTAL).
#
# 아트 방향(docs/art/art_direction.md §11): 붓·먹·주홍 인주·금빛 영기. 선으로 두른 닫힌 둘레 금지(열린 붓 획과 빛의 겹만),
# 네온 금지, 일본식 칼 섬광 대신 붓 일획·붓글씨. 붓 획·먹방울·낙관 텍스처와 붓 글꼴은 반전결 연출(foul_whistle_reversal_renderer)이
# 부트에서 구운 것을 같이 쓴다(같은 수묵 어휘, 굽기 한 번). 빛은 공용 섬광 캐시.
# 그리기는 게임 좌표(전장 클립 안, 호스트가 game_offset·render_scale 을 건다)와 화면 좌표(이름판)로 나뉜다.
# draw 는 굽기·로드·할당 없이 미리 만든 배열만 채워 제출한다(GRT-003/066). 흩어짐은 회차 시드의 결정적 해시라
# 전역 RNG 를 소비하지 않는다.

const InkTextures := preload("res://scripts/items/foul_whistle_reversal_renderer.gd")
const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const FRAME_TOTAL := 54.0
const SLASH_END := 4.0
const CUT_OPEN_END := 4.0
const CUT_CLOSE_START := 20.0
const CUT_CLOSE_END := 32.0
const FLASH_FRAMES := 10.0
const SEAM_FRAMES := 16.0
const DRY_START := 22.0
const DRY_END := 38.0
const BAND_START := 3.0
const BAND_END := 9.0
const TITLE_START := 6.0
const TITLE_SLAM := 9.0
const TITLE_SETTLE := 14.0
const SEAL_START := 12.0
const SEAL_STAMP := 15.0
const SEAL_SETTLE := 19.0
const FADE_START := 40.0

const KILL_TEXT_KEY := "즉살"
# 낙관 글자(세로 두 자). 장식이라 번역하지 않는다: 이름판 글자는 언어를 따르고 낙관은 기술의 도장이다.
const SEAL_GLYPHS := ["즉", "살"]

const COLOR_INK := Color(0.075, 0.068, 0.092)
const COLOR_VERMILION := Color(0.74, 0.13, 0.09)
const COLOR_VERMILION_LIGHT := Color(1.0, 0.44, 0.24)
const COLOR_GOLD := Color(1.0, 0.80, 0.44)
const COLOR_WHITE_GOLD := Color(1.0, 0.95, 0.82)
const COLOR_PAPER := Color(0.97, 0.92, 0.80)

# 획 기하(게임 좌표). 보스 그림의 몸 중심(pierce)을 지나 공이 간 쪽(dir)으로 긋는다: 공의 물리 x 는 머리 높이
# 히트박스 어딘가지만, 연출은 "보스를 베었다"로 읽혀야 하므로 획과 가름은 그려진 몸을 가로지른다.
const STROKE_WIDTH := 40.0
const STROKE_BELOW := 132.0
const STROKE_ABOVE := 150.0
const STROKE_SEGMENTS := 18
const STROKE_SEGMENTS_LOD := 10
# 비백(마른 붓 털): 본 획 양옆을 따라가는 가는 획들(옆 오프셋 비율, 폭, 앞뒤로 잘린 정도).
const BRISTLE_OFFSETS := [-0.56, -0.30, 0.34, 0.60]
const BRISTLE_WIDTHS := [5.0, 7.0, 6.0, 4.0]
const BRISTLE_TRIM := [0.10, 0.04, 0.07, 0.16]
# 획 아래 주홍 번짐(혼합): 밝은 바닥에서도 먹 획 둘레가 붉게 달아올라 낙관과 같은 색으로 묶인다.
const UNDERWASH_WIDTH_RATIO := 2.6
const SEAM_BAND_WIDTH := 86.0
# 거의 수직인 공 길도 "베었다"로 읽히게 최소 기울기를 준다(라디안, 화면 수직 기준).
const MIN_TILT := 0.20
# 보스 그림을 어긋나게 하는 화면 읽기 영역(보스 시각 중심 기준 반지름)과 양.
const CUT_RADIUS := 120.0
const CUT_SHIFT := 9.0
const CUT_GAP := 3.0
const CUT_SEAM_WIDTH := 5.0
# 이름판 자리(게임 좌표): 전장 가로 가운데, 보스 아래(획 머리보다 아래, 가운데 선보다 위).
const TITLE_Y := 292.0

const SPLASH_COUNT := 10
const SPLASH_COUNT_LOD := 6
const SPARK_COUNT := 14
const SPARK_COUNT_LOD := 8
const TITLE_DROP_COUNT := 12
const TITLE_DROP_COUNT_LOD := 6
const SEAL_DROP_COUNT := 6
const SEAL_DROP_COUNT_LOD := 3

# 이름판(게임 좌표 단위, 그릴 때 render_scale 을 곱한다).
const BAND_HEIGHT := 150.0
const BAND_MIN_WIDTH := 520.0
const BAND_PADDING_X := 120.0
const BAND_FIELD_MARGIN := 24.0
const BAND_TILT := -0.045
const BAND_UNDERWASH_RATIO := 1.55
const BAND_BRISTLE_OFFSET := 0.43
const BAND_BRISTLE_HEIGHT := 0.16
const TITLE_TEXT_SIZE := 112.0
const TITLE_TEXT_MAX_WIDTH := 600.0
const SEAL_SIZE := Vector2(60.0, 112.0)
const SEAL_GLYPH_SIZE := 42.0
const SEAL_TILT_EXTRA := 0.07

var last_draw_count := 0
var _quad_points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _quad_colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _quad_uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
var _strip_points := PackedVector2Array()
var _strip_colors := PackedColorArray()
var _strip_uvs := PackedVector2Array()
var _strip_index_cache: Dictionary = {}


func _init() -> void:
	_strip_points.resize((STROKE_SEGMENTS + 1) * 2)
	_strip_colors.resize((STROKE_SEGMENTS + 1) * 2)
	_strip_uvs.resize((STROKE_SEGMENTS + 1) * 2)
	for segments in [STROKE_SEGMENTS, STROKE_SEGMENTS_LOD]:
		_strip_index_cache[segments] = _build_strip_indices(segments)


# ---------------------------------------------------------------- 부트 프리웜

static func prewarm_textures() -> void:
	InkTextures.prewarm_textures()
	ImpactFlareTextureCache.prewarm()


static func is_prewarmed() -> bool:
	return (
		InkTextures.is_prewarmed()
		and ImpactFlareTextureCache.peek_glow_texture() != null
		and ImpactFlareTextureCache.peek_sparkle_texture() != null
	)


# 발동마다 한 번(호스트 활성화 때): 현재 언어의 이름판 글자. 친 기술 이름은 싣지 않는다(즉살 자체가 고유기다).
static func resolve_texts() -> Dictionary:
	return {
		"kill": LanguageSettings.translate_text(KILL_TEXT_KEY),
	}


# ---------------------------------------------------------------- 기하(득점 때 한 번, 순수 함수)

# hit_pos / hit_vel: 스킬이 공을 친 자리와 친 뒤 속도. boss_rect: 보스 히트박스. boss_center: 보스 그림 시각 중심.
# 반환 키: pierce, dir, start, end, title_center, boss_center.
static func build_geometry(
	hit_pos: Vector2,
	hit_vel: Vector2,
	boss_rect: Rect2,
	boss_center: Vector2,
	field_width: float
) -> Dictionary:
	var dir: Vector2 = hit_vel.normalized() if hit_vel.length_squared() > 0.0001 else Vector2.UP
	if dir.y > -0.2:
		dir = Vector2(signf(dir.x) if absf(dir.x) > 0.001 else 1.0, -2.0).normalized()
	var tilt: float = atan2(absf(dir.x), -dir.y)
	if tilt < MIN_TILT:
		var lean: float = signf(dir.x) if absf(dir.x) > 0.001 else 1.0
		dir = Vector2(sin(MIN_TILT) * lean, -cos(MIN_TILT))
	# 공은 히트박스(머리 높이) 어딘가를 지났다. 획은 그 x 쪽으로 조금만 기울인 그려진 몸 중심을 지난다.
	var pierce := boss_center
	if boss_rect.size.x > 0.0 and hit_vel.y < -0.001 and hit_pos.y > boss_rect.get_center().y:
		var crossing_x: float = hit_pos.x + hit_vel.x * (hit_pos.y - boss_rect.get_center().y) / -hit_vel.y
		pierce.x = lerpf(boss_center.x, clampf(crossing_x, boss_rect.position.x, boss_rect.end.x), 0.25)
	var width: float = maxf(1.0, field_width)
	return {
		"pierce": pierce,
		"dir": dir,
		"start": pierce - dir * STROKE_BELOW,
		"end": pierce + dir * STROKE_ABOVE,
		"title_center": Vector2(width * 0.5, maxf(TITLE_Y, boss_center.y + 150.0)),
		"boss_center": boss_center,
	}


# ---------------------------------------------------------------- 박자(순수 함수, 씰이 직접 읽는다)

static func window(frame: float, from_frame: float, to_frame: float) -> float:
	return clampf((frame - from_frame) / maxf(0.001, to_frame - from_frame), 0.0, 1.0)


static func ease_out_cubic(t: float) -> float:
	var k := 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - k * k * k


static func ease_in_cubic(t: float) -> float:
	var k := clampf(t, 0.0, 1.0)
	return k * k * k


static func ease_in_out(t: float) -> float:
	var k := clampf(t, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


static func ease_out_back(t: float) -> float:
	var k := clampf(t, 0.0, 1.0) - 1.0
	return 1.0 + 2.70158 * k * k * k + 1.70158 * k * k


static func fade(frame: float) -> float:
	return 1.0 - ease_in_out(window(frame, FADE_START, FRAME_TOTAL))


# 획이 그어진 정도(0..1). 첫 프레임부터 조금 보인다(공백 프레임 금지).
static func slash_reveal(frame: float) -> float:
	return maxf(0.18, ease_out_cubic(window(frame, 0.0, SLASH_END)))


static func stroke_alpha(frame: float) -> float:
	return (1.0 - 0.22 * ease_in_out(window(frame, DRY_START, DRY_END))) * fade(frame)


# 보스 그림이 어긋난 정도(0..1): 일획과 함께 벌어지고, 버티다가, 아문다. 끝날 때 정확히 0.
static func cut_amount(frame: float) -> float:
	return ease_out_cubic(window(frame, 0.0, CUT_OPEN_END)) * (1.0 - ease_in_out(window(frame, CUT_CLOSE_START, CUT_CLOSE_END)))


static func cut_flash(frame: float) -> float:
	var k := 1.0 - window(frame, 0.0, FLASH_FRAMES)
	return k * k


static func seam_strength(frame: float) -> float:
	return pow(1.0 - window(frame, 0.0, SEAM_FRAMES), 1.4)


# 먹 띠가 쓸고 지나간 정도(0..1).
static func band_reveal(frame: float) -> float:
	return ease_out_cubic(window(frame, BAND_START, BAND_END))


static func title_alpha(frame: float) -> float:
	return window(frame, TITLE_START, TITLE_START + 2.0) * fade(frame)


# 이름 글자: 크게 떠서 가속하며 내리꽂히고(TITLE_SLAM 에 살짝 눌렸다가) 튕기듯 자리 잡는다.
static func title_scale(frame: float) -> float:
	if frame < TITLE_SLAM:
		return lerpf(1.55, 0.93, ease_in_cubic(window(frame, TITLE_START, TITLE_SLAM)))
	return lerpf(0.93, 1.0, ease_out_back(window(frame, TITLE_SLAM, TITLE_SETTLE)))


static func title_impact(frame: float) -> float:
	if frame < TITLE_SLAM - 0.5:
		return 0.0
	return pow(1.0 - window(frame, TITLE_SLAM - 0.5, TITLE_SLAM + 12.0), 1.6)


static func seal_alpha(frame: float) -> float:
	return window(frame, SEAL_START, SEAL_START + 2.0) * fade(frame)


static func seal_scale(frame: float) -> float:
	if frame < SEAL_STAMP:
		return lerpf(1.7, 0.92, ease_in_cubic(window(frame, SEAL_START, SEAL_STAMP)))
	return lerpf(0.92, 1.0, ease_out_back(window(frame, SEAL_STAMP, SEAL_SETTLE)))


static func seal_impact(frame: float) -> float:
	if frame < SEAL_STAMP - 0.5:
		return 0.0
	return pow(1.0 - window(frame, SEAL_STAMP - 0.5, SEAL_STAMP + 8.0), 1.6)


# 이름판 크기(화면 픽셀): 글자 폭에 맞추되 전장 폭을 넘지 않는다. 반환 [띠 폭, 글자 크기, 글자 폭].
static func title_metrics(font: Font, text: String, render_scale: float, field_width: float) -> Array:
	var scale_px: float = maxf(0.01, render_scale)
	var text_size: int = font_size_px(TITLE_TEXT_SIZE, scale_px)
	var text_width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size).x if font != null else 0.0
	var band_cap: float = maxf(BAND_MIN_WIDTH * 0.6, maxf(1.0, field_width) - BAND_FIELD_MARGIN * 2.0) * scale_px
	var max_text: float = minf(TITLE_TEXT_MAX_WIDTH * scale_px, band_cap - BAND_PADDING_X * 2.0 * scale_px)
	if text_width > max_text and text_width > 0.0:
		text_size = maxi(8, int(floor(float(text_size) * max_text / text_width)))
		text_width = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size).x
	var band_width: float = minf(band_cap, maxf(BAND_MIN_WIDTH * scale_px, text_width + BAND_PADDING_X * 2.0 * scale_px))
	return [band_width, text_size, text_width]


static func font_size_px(game_size: float, render_scale: float) -> int:
	return maxi(8, int(round(game_size * render_scale)))


# 회차 시드의 결정적 해시(0..1). 전역 RNG 를 쓰지 않는다.
static func rand01(index: int, salt: int, seed_value: int) -> float:
	var h := (index * 374761393 + salt * 668265263 + seed_value * 1274126177) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return float(h & 0xFFFF) / 65535.0


# ---------------------------------------------------------------- 그리기: 게임 좌표 레이어 (호스트의 전장 클립 안)

# 가산 빛(아래): 가른 틈의 주홍 빛 띠, 꿰뚫린 자리의 금빛 섬광.
func draw_glow_layer(canvas: CanvasItem, frame: float, start: Vector2, end: Vector2, pierce: Vector2, quality: float) -> int:
	last_draw_count = 0
	var band := InkTextures.get_texture("band")
	if canvas == null:
		return 0
	var seam := seam_strength(frame) * fade(frame)
	var reveal := slash_reveal(frame)
	var tip := start.lerp(end, reveal)
	if band != null and seam > 0.01:
		_line_quad(canvas, band, start, tip, SEAM_BAND_WIDTH, 0.0, 1.0, Color(COLOR_VERMILION_LIGHT, 0.85 * seam))
		_line_quad(canvas, band, start, tip, SEAM_BAND_WIDTH * 0.38, 0.0, 1.0, Color(COLOR_WHITE_GOLD, 0.70 * seam))
	var flash := cut_flash(frame)
	if flash > 0.01:
		ImpactFlareTextureCache.draw_glow(canvas, pierce, 150.0 * (0.75 + 0.25 * flash), COLOR_GOLD, 0.85 * flash)
		ImpactFlareTextureCache.draw_burst(canvas, pierce, 96.0 * (1.2 - 0.2 * flash), COLOR_WHITE_GOLD, 0.65 * flash)
		last_draw_count += 2
	if quality >= 0.5 and seam > 0.01:
		ImpactFlareTextureCache.draw_glow(canvas, pierce, 80.0, COLOR_VERMILION_LIGHT, 0.45 * seam)
		last_draw_count += 1
	return last_draw_count


# 먹(혼합): 주홍 번짐 → 일획(가운데가 부푸는 붓 띠) → 비백(마른 붓 털 획) → 가른 선 양쪽으로 튀는 먹방울.
func draw_ink_layer(
	canvas: CanvasItem, frame: float, start: Vector2, end: Vector2, seed_value: int, quality: float
) -> int:
	last_draw_count = 0
	var brush := InkTextures.get_texture("brush")
	var band := InkTextures.get_texture("band")
	var drop := InkTextures.get_texture("drop")
	if canvas == null or brush == null:
		return 0
	var alpha := stroke_alpha(frame)
	if alpha <= 0.01:
		return 0
	var reveal := slash_reveal(frame)
	var segments := STROKE_SEGMENTS if quality >= 0.75 else STROKE_SEGMENTS_LOD
	if band != null:
		var wash := (0.42 + 0.30 * seam_strength(frame)) * alpha
		_line_quad(canvas, band, start, start.lerp(end, reveal), STROKE_WIDTH * UNDERWASH_WIDTH_RATIO, 0.0, 1.0, Color(COLOR_VERMILION, wash))
	# 붓 텍스처는 u=1 이 먹이 고인 머리, u=0 이 마른 꼬리다: 아래(시작)를 머리로, 위(끝)를 꼬리로 긋는다.
	_draw_brush_strip(canvas, brush, start, end, 0.0, 0.0, reveal, STROKE_WIDTH, Color(COLOR_INK, 0.97 * alpha), segments, seed_value)
	var direction := (end - start).normalized()
	var normal := Vector2(-direction.y, direction.x)
	var bristle_count := BRISTLE_OFFSETS.size() if quality >= 0.75 else 2
	for index in bristle_count:
		var delay := 0.6 + 0.5 * float(index)
		var bristle_reveal := ease_out_cubic(window(frame, delay, SLASH_END + delay))
		if bristle_reveal <= 0.02:
			continue
		var side := float(BRISTLE_OFFSETS[index]) * STROKE_WIDTH
		var trim := float(BRISTLE_TRIM[index])
		_draw_brush_strip(canvas, brush, start + normal * side, end + normal * side, trim, trim * 0.5, bristle_reveal,
			float(BRISTLE_WIDTHS[index]), Color(COLOR_INK, (0.62 - 0.08 * float(index)) * alpha), segments, seed_value + 31 * (index + 1))
	if drop != null:
		_draw_splash(canvas, drop, frame, start, end, seed_value, quality)
	return last_draw_count


# 가산 빛(위): 공이 날아간 쪽으로 흩어지는 불티.
func draw_spark_layer(canvas: CanvasItem, frame: float, pierce: Vector2, dir: Vector2, seed_value: int, quality: float) -> int:
	last_draw_count = 0
	if canvas == null:
		return 0
	var count := SPARK_COUNT if quality >= 0.75 else SPARK_COUNT_LOD
	var base_angle := dir.angle()
	for index in count:
		var start_frame := 3.0 * rand01(index, 1, seed_value)
		var life := 12.0 + 14.0 * rand01(index, 2, seed_value)
		var age := frame - start_frame
		if age < 0.0 or age > life:
			continue
		var angle := base_angle + (rand01(index, 3, seed_value) - 0.5) * 1.1
		var speed := 4.0 + 5.0 * rand01(index, 4, seed_value)
		var travel := speed * age * (1.0 - 0.35 * age / life)
		var pos := pierce + Vector2(cos(angle), sin(angle)) * travel
		var remain := 1.0 - age / life
		var spark_alpha := pow(remain, 1.5)
		var color := COLOR_GOLD if index % 3 != 0 else COLOR_VERMILION_LIGHT
		ImpactFlareTextureCache.draw_sparkle(canvas, pos, 6.0 + 5.0 * rand01(index, 5, seed_value), color, 0.9 * spark_alpha)
		ImpactFlareTextureCache.draw_glow(canvas, pos, 14.0, color, 0.35 * spark_alpha)
		last_draw_count += 2
	return last_draw_count


# ---------------------------------------------------------------- 그리기: 화면 좌표 레이어 (이름판)

# title_screen: 이름판 가운데의 화면 좌표(셰이크 포함). field_width: 전장 폭(게임 좌표). texts/글꼴은 호스트가 활성화 때 캐시한다.
func draw_title_layer(
	canvas: CanvasItem, frame: float, title_screen: Vector2, render_scale: float, field_width: float, texts: Dictionary,
	seed_value: int, quality: float
) -> int:
	last_draw_count = 0
	var brush := InkTextures.get_texture("brush")
	var band := InkTextures.get_texture("band")
	var seal := InkTextures.get_texture("seal")
	var drop := InkTextures.get_texture("drop")
	var font := InkTextures.peek_brush_font()
	if canvas == null or brush == null or font == null:
		return 0
	var scale_px: float = maxf(0.01, render_scale)
	var overall := fade(frame)
	var kill_text := str(texts.get("kill", ""))
	var metrics: Array = title_metrics(font, kill_text, scale_px, field_width)
	var band_width: float = float(metrics[0])
	var text_size: int = int(metrics[1])
	var text_width: float = float(metrics[2])
	var band_height: float = BAND_HEIGHT * scale_px
	var along := Vector2(cos(BAND_TILT), sin(BAND_TILT))
	var across := Vector2(-along.y, along.x)
	var left := title_screen - along * band_width * 0.5
	var right := title_screen + along * band_width * 0.5
	# 1) 먹 띠: 주홍 번짐 → 굵은 붓(머리 왼쪽, 마른 꼬리 오른쪽) → 위아래 비백 털 획. 왼쪽에서 오른쪽으로 쓸고 지나간다.
	var reveal := band_reveal(frame)
	if reveal > 0.001 and overall > 0.003:
		var tip := left.lerp(right, reveal)
		if band != null:
			_line_quad(canvas, band, left, tip, band_height * BAND_UNDERWASH_RATIO, 0.0, 1.0, Color(COLOR_VERMILION, 0.55 * overall))
		# 쓸고 지나가는 동안에도 보이는 부분 전체가 붓 텍스처 한 벌이라 끝은 늘 마른 붓 꼬리다(잘린 단면이 없다).
		_line_quad(canvas, brush, left, tip, band_height, 1.0, 0.0, Color(COLOR_INK, 0.95 * overall))
		# 비백: 띠 위아래를 비껴 지나는 가는 붓 획 둘(머리는 굵고 꼬리는 마른 붓, 길이·시작이 어긋난다).
		var bristle_reveal := ease_out_cubic(window(frame, BAND_START + 1.0, BAND_END + 1.5))
		var segments := STROKE_SEGMENTS if quality >= 0.75 else STROKE_SEGMENTS_LOD
		for index in 2:
			var side := -1.0 if index == 0 else 1.0
			var offset := across * band_height * BAND_BRISTLE_OFFSET * side
			var from_ratio := 0.06 if index == 0 else 0.20
			var to_ratio := 0.94 if index == 0 else 0.99
			_draw_brush_strip(canvas, brush, left.lerp(right, from_ratio) + offset, left.lerp(right, to_ratio) + offset, 0.0, 0.0,
				bristle_reveal, band_height * BAND_BRISTLE_HEIGHT, Color(COLOR_INK, (0.58 - 0.10 * float(index)) * overall), segments,
				seed_value + 71 * (index + 1))
	# 2) 띠 가장자리로 튀는 먹방울(글자가 내리꽂힐 때), 낙관 둘레 주홍·먹방울(낙관이 찍힐 때).
	if drop != null:
		_draw_title_drops(canvas, drop, frame, title_screen, along, across, band_width, band_height, seed_value, quality)
	# 3) 이름 글자: 종이빛 붓글씨, 먹 외곽으로 띠 밖에서도 선다.
	var title_a := title_alpha(frame)
	if title_a > 0.01 and kill_text != "":
		canvas.draw_set_transform(title_screen, BAND_TILT, Vector2.ONE * title_scale(frame))
		var baseline := Vector2(-text_width * 0.5, (font.get_ascent(text_size) - font.get_descent(text_size)) * 0.5)
		var weight := maxi(2, int(round(float(text_size) * 0.05)))
		var outline := maxi(4, int(round(9.0 * scale_px)))
		canvas.draw_string_outline(font, baseline, kill_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size, outline + weight * 2, Color(COLOR_INK, 0.85 * title_a))
		canvas.draw_string_outline(font, baseline, kill_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size, weight, Color(COLOR_PAPER, title_a))
		canvas.draw_string(font, baseline, kill_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size, Color(COLOR_PAPER, title_a))
		last_draw_count += 3
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 4) 세로 주홍 낙관(백문인): 띠 오른쪽 끝, 아래로 조금 걸쳐 찍는다.
	var seal_a := seal_alpha(frame)
	if seal_a > 0.01 and seal != null:
		var seal_center := seal_anchor(title_screen, band_width, band_height)
		var seal_size := SEAL_SIZE * scale_px
		canvas.draw_set_transform(seal_center, BAND_TILT + SEAL_TILT_EXTRA, Vector2.ONE * seal_scale(frame))
		canvas.draw_texture_rect(seal, Rect2(-seal_size * 0.5 + Vector2(2.0, 4.0) * scale_px, seal_size), false, Color(COLOR_INK, 0.30 * seal_a))
		canvas.draw_texture_rect(seal, Rect2(-seal_size * 0.5, seal_size), false, Color(COLOR_VERMILION, 0.97 * seal_a))
		var glyph_size := font_size_px(SEAL_GLYPH_SIZE, scale_px)
		var glyph_weight := maxi(1, int(round(float(glyph_size) * 0.06)))
		for index in SEAL_GLYPHS.size():
			var glyph := str(SEAL_GLYPHS[index])
			var glyph_width := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1.0, glyph_size).x
			var row_y := (float(index) - 0.5) * seal_size.y * 0.44
			var glyph_base := Vector2(-glyph_width * 0.5, row_y + (font.get_ascent(glyph_size) - font.get_descent(glyph_size)) * 0.5)
			canvas.draw_string_outline(font, glyph_base, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1.0, glyph_size, glyph_weight, Color(COLOR_PAPER, seal_a))
			canvas.draw_string(font, glyph_base, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1.0, glyph_size, Color(COLOR_PAPER, seal_a))
		last_draw_count += 2 + SEAL_GLYPHS.size() * 2
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return last_draw_count


# 이름판 위 가산 빛: 글자가 내리꽂힐 때 금빛이 크게 한 번, 낙관이 찍힐 때 작게 한 번.
func draw_title_glow_layer(
	canvas: CanvasItem, frame: float, title_screen: Vector2, render_scale: float, field_width: float, texts: Dictionary
) -> int:
	last_draw_count = 0
	var glow := ImpactFlareTextureCache.peek_glow_texture()
	var font := InkTextures.peek_brush_font()
	if canvas == null or glow == null:
		return 0
	var scale_px: float = maxf(0.01, render_scale)
	var title_flash := title_impact(frame)
	if title_flash > 0.01:
		_quad(canvas, glow, title_screen, Vector2(620.0, 260.0) * scale_px, BAND_TILT, Color(1.0, 0.86, 0.60, 0.80 * title_flash))
	var seal_flash := seal_impact(frame)
	if seal_flash > 0.01 and font != null:
		var metrics: Array = title_metrics(font, str(texts.get("kill", "")), scale_px, field_width)
		var seal_center := seal_anchor(title_screen, float(metrics[0]), BAND_HEIGHT * scale_px)
		_quad(canvas, glow, seal_center, Vector2(220.0, 260.0) * scale_px, 0.0, Color(1.0, 0.55, 0.32, 0.70 * seal_flash))
	return last_draw_count


# 낙관 자리(화면 좌표): 띠 오른쪽 끝에서 조금 안, 띠 아래쪽으로 걸친다.
static func seal_anchor(title_screen: Vector2, band_width: float, band_height: float) -> Vector2:
	var along := Vector2(cos(BAND_TILT), sin(BAND_TILT))
	var across := Vector2(-along.y, along.x)
	return title_screen + along * (band_width * 0.5 - band_height * 0.16) + across * band_height * 0.30


# ---------------------------------------------------------------- 그리기 세부

func _draw_splash(
	canvas: CanvasItem, drop: Texture2D, frame: float, start: Vector2, end: Vector2, seed_value: int, quality: float
) -> void:
	var direction := (end - start).normalized()
	var normal := Vector2(-direction.y, direction.x)
	var overall := fade(frame)
	var count := SPLASH_COUNT if quality >= 0.75 else SPLASH_COUNT_LOD
	for index in count:
		var start_frame := 2.0 + 4.0 * rand01(index, 11, seed_value)
		var life := 16.0 + 10.0 * rand01(index, 12, seed_value)
		var age := frame - start_frame
		if age < 0.0 or age > life:
			continue
		var along := lerpf(0.34, 0.78, rand01(index, 13, seed_value))
		var side := 1.0 if index % 2 == 0 else -1.0
		var out := normal.rotated((rand01(index, 14, seed_value) - 0.5) * 0.9) * side + direction * 0.25
		var speed := 1.2 + 2.6 * rand01(index, 15, seed_value)
		var travel := speed * age * (1.0 - 0.5 * age / life)
		var pos := start.lerp(end, along) + out.normalized() * (10.0 + travel)
		var remain := 1.0 - age / life
		var size := (10.0 + 14.0 * rand01(index, 16, seed_value)) * (0.55 + 0.45 * remain)
		_quad(canvas, drop, pos, Vector2(size, size), 6.2832 * rand01(index, 17, seed_value), Color(COLOR_INK, 0.88 * pow(remain, 1.3) * overall))


func _draw_title_drops(
	canvas: CanvasItem, drop: Texture2D, frame: float, title_screen: Vector2, along: Vector2, across: Vector2,
	band_width: float, band_height: float, seed_value: int, quality: float
) -> void:
	var overall := fade(frame)
	var title_age := frame - TITLE_SLAM
	if title_age >= 0.0:
		var count := TITLE_DROP_COUNT if quality >= 0.75 else TITLE_DROP_COUNT_LOD
		for index in count:
			var life := 12.0 + 8.0 * rand01(index, 31, seed_value)
			if title_age > life:
				continue
			var side := 1.0 if index % 2 == 0 else -1.0
			var origin := title_screen + along * band_width * lerpf(-0.42, 0.42, rand01(index, 32, seed_value)) + across * band_height * 0.42 * side
			var out := (across * side).rotated((rand01(index, 33, seed_value) - 0.5) * 0.9)
			var reach := (14.0 + 48.0 * rand01(index, 34, seed_value)) * ease_out_cubic(title_age / life) * (band_height / BAND_HEIGHT)
			var remain := 1.0 - title_age / life
			var size := (10.0 + 14.0 * rand01(index, 35, seed_value)) * (0.6 + 0.4 * remain) * (band_height / BAND_HEIGHT)
			_quad(canvas, drop, origin + out * reach, Vector2(size, size), 6.2832 * rand01(index, 36, seed_value), Color(COLOR_INK, 0.85 * pow(remain, 1.2) * overall))
	var seal_age := frame - SEAL_STAMP
	if seal_age >= 0.0:
		var seal_center := seal_anchor(title_screen, band_width, band_height)
		var count := SEAL_DROP_COUNT if quality >= 0.75 else SEAL_DROP_COUNT_LOD
		for index in count:
			var life := 10.0 + 6.0 * rand01(index, 41, seed_value)
			if seal_age > life:
				continue
			var angle := 6.2832 * (float(index) + rand01(index, 42, seed_value) * 0.7) / float(count)
			var out := Vector2(cos(angle), sin(angle))
			var reach := (SEAL_SIZE.y * 0.45 + 30.0 * rand01(index, 43, seed_value) * ease_out_cubic(seal_age / life)) * (band_height / BAND_HEIGHT)
			var remain := 1.0 - seal_age / life
			var size := (7.0 + 9.0 * rand01(index, 44, seed_value)) * (0.6 + 0.4 * remain) * (band_height / BAND_HEIGHT)
			var color := COLOR_VERMILION if index % 2 == 0 else COLOR_INK
			_quad(canvas, drop, seal_center + out * reach, Vector2(size, size), 6.2832 * rand01(index, 45, seed_value), Color(color, 0.85 * pow(remain, 1.2) * overall))


# 4점 텍스처 쿼드(GRT-066): 미리 만든 배열만 고쳐 제출한다.
func _quad(canvas: CanvasItem, texture: Texture2D, center: Vector2, size: Vector2, rotation: float, color: Color) -> void:
	if color.a <= 0.003 or size.x <= 0.1 or size.y <= 0.1:
		return
	var half_x := Vector2(cos(rotation), sin(rotation)) * size.x * 0.5
	var half_y := Vector2(-sin(rotation), cos(rotation)) * size.y * 0.5
	_quad_points[0] = center - half_x - half_y
	_quad_points[1] = center + half_x - half_y
	_quad_points[2] = center + half_x + half_y
	_quad_points[3] = center - half_x + half_y
	_quad_uvs[0] = Vector2(0.0, 0.0)
	_quad_uvs[1] = Vector2(1.0, 0.0)
	_quad_uvs[2] = Vector2(1.0, 1.0)
	_quad_uvs[3] = Vector2(0.0, 1.0)
	for index in 4:
		_quad_colors[index] = color
	canvas.draw_primitive(_quad_points, _quad_colors, _quad_uvs, texture)
	last_draw_count += 1


# a→b 를 따라 늘인 텍스처 띠 한 장. u 는 a 에서 u_a, b 에서 u_b(텍스처의 가로가 선을 따라간다).
func _line_quad(
	canvas: CanvasItem, texture: Texture2D, a: Vector2, b: Vector2, width: float, u_a: float, u_b: float, color: Color
) -> void:
	if color.a <= 0.003 or width <= 0.5 or a.distance_squared_to(b) < 0.25:
		return
	var direction := (b - a).normalized()
	var half := Vector2(-direction.y, direction.x) * width * 0.5
	_quad_points[0] = a - half
	_quad_points[1] = b - half
	_quad_points[2] = b + half
	_quad_points[3] = a + half
	_quad_uvs[0] = Vector2(u_a, 0.0)
	_quad_uvs[1] = Vector2(u_b, 0.0)
	_quad_uvs[2] = Vector2(u_b, 1.0)
	_quad_uvs[3] = Vector2(u_a, 1.0)
	for index in 4:
		_quad_colors[index] = color
	canvas.draw_primitive(_quad_points, _quad_colors, _quad_uvs, texture)
	last_draw_count += 1


# a→b 를 따라 늘인 붓 띠(삼각형 배열 한 번). t=0(a, 먹이 고인 머리)에서 t=1(b, 마른 꼬리)까지의 굵기 윤곽을 따르고,
# 앞 trim_start·뒤 trim_end 만큼 잘라 낸 뒤 reveal 만큼만 그린다(그어지는 중). u 는 보이는 부분 위에서 머리(1)→꼬리(0).
func _draw_brush_strip(
	canvas: CanvasItem, texture: Texture2D, a: Vector2, b: Vector2, trim_start: float, trim_end: float, reveal: float,
	width: float, color: Color, segments: int, seed_value: int
) -> void:
	if color.a <= 0.003 or width <= 0.5 or reveal <= 0.001 or a.distance_squared_to(b) < 1.0:
		return
	var direction := (b - a).normalized()
	var normal := Vector2(-direction.y, direction.x)
	var t0 := clampf(trim_start, 0.0, 0.9)
	var t1 := t0 + (1.0 - t0 - clampf(trim_end, 0.0, 0.9)) * clampf(reveal, 0.0, 1.0)
	var phase := rand01(seed_value, 41, 7) * 6.2832
	for step in segments + 1:
		var k := float(step) / float(segments)
		var t := lerpf(t0, t1, k)
		var half := width * 0.5 * brush_profile(t) * (1.0 + 0.07 * sin(t * 23.0 + phase))
		var point := a.lerp(b, t)
		_strip_points[step * 2] = point + normal * half
		_strip_points[step * 2 + 1] = point - normal * half
		# 보이는 부분 전체가 텍스처 한 벌(머리 → 마른 꼬리): 그어지는 동안에도 끝이 잘린 단면이 아니라 마른 붓이다.
		_strip_uvs[step * 2] = Vector2(1.0 - k, 0.0)
		_strip_uvs[step * 2 + 1] = Vector2(1.0 - k, 1.0)
		_strip_colors[step * 2] = color
		_strip_colors[step * 2 + 1] = color
	# count 인자는 삼각형 수다(정점 수가 아니다). 이 세그먼트 수 전용 인덱스 배열을 통째로 쓴다(-1).
	var indices: PackedInt32Array = _strip_index_cache[segments]
	RenderingServer.canvas_item_add_triangle_array(
		canvas.get_canvas_item(), indices, _strip_points, _strip_colors, _strip_uvs,
		PackedInt32Array(), PackedFloat32Array(), texture.get_rid(), -1
	)
	last_draw_count += 1


# 붓 굵기 윤곽(0..1): 머리는 눌러 찍어 굵게 시작해, 몸통(보스를 지나는 자리)에서 가장 굵고, 꼬리로 마른 붓처럼 가늘어진다.
static func brush_profile(t: float) -> float:
	var k := clampf(t, 0.0, 1.0)
	var head := 0.62 + 0.38 * smoothstep(0.0, 0.30, k)
	var tail := 1.0 - 0.78 * smoothstep(0.58, 1.0, k)
	return head * tail


static func _build_strip_indices(segments: int) -> PackedInt32Array:
	var indices := PackedInt32Array()
	indices.resize(segments * 6)
	for step in segments:
		var a := step * 2
		indices[step * 6] = a
		indices[step * 6 + 1] = a + 1
		indices[step * 6 + 2] = a + 2
		indices[step * 6 + 3] = a + 1
		indices[step * 6 + 4] = a + 3
		indices[step * 6 + 5] = a + 2
	return indices

extends RefCounted

# 즉살 연출 그림(2026-10-05). 상태는 instant_kill_state.gd, 겹·좌표·생명주기는 instant_kill_fx_host.gd.
# 사용자 "보스가 공을 바로앞에 두고있을 때 회천비륜으로 공을 맞추거나, 세린의 선풍각으로 공을 맞췄을 때 공이 보스 뒤로
# 넘어가면서 보스가 패배하잖아. 그런 경우에는 '즉살!' 이라는 연출이 뜨게" → "이런 득점이 나올때마다 띄우는걸로".
#
# 박자(state.frame, 60fps 프레임 단위. 시계는 이 하나다: GRT-007). 득점판 두루마리는 FRAME_TOTAL 동안 서서 기다린다
# (scoreboard_state.set_impact_hold). 그래서 이 연출은 두루마리가 덮기 전, 멈춘 전장 위에서 처음부터 끝까지 보인다.
#   0~4    일획   공이 지나간 길이 보스 몸을 가르는 먹 한 획으로 아래에서 위로 그어진다. 같은 순간 보스 그림 자체가
#                 그 선을 따라 두 쪽으로 어긋나고(화면 읽기 셰이더, 대상 자체를 변형) 하얗게 질린다. 꿰뚫린 자리에
#                 금빛 섬광, 가른 틈에 주홍 빛, 공이 날아간 쪽으로 불티.
#   2~26   먹방울 가른 선 양쪽으로 먹방울이 튄다.
#   5~16   낙관   보스 아래에 주홍 낙관 "즉살!"(백문인, 붓 글꼴 + CJK 폴백, 화면 픽셀 크기 래스터)이 내려찍히고(11) 먹방울이
#                 튀며, 아래에 친 무공 이름(회천비륜 / 선풍각, 7개 언어)이 선다.
#   20~32  아묾   어긋난 몸이 제자리로 돌아온다. 획은 마르며 조금 옅어진다.
#   40~54  여운   획·낙관·글자가 사라진다(FRAME_TOTAL).
#
# 아트 방향(docs/art/art_direction.md §11): 붓·먹·주홍 인주·금빛 영기. 선으로 두른 닫힌 둘레 금지(열린 붓 획과 빛의 겹만),
# 네온 금지, 일본식 칼 섬광 대신 붓 일획. 붓 획·먹방울·낙관 텍스처와 붓 글꼴은 반전결 연출(foul_whistle_reversal_renderer)이
# 부트에서 구운 것을 같이 쓴다(같은 수묵 어휘, 굽기 한 번). 빛은 공용 섬광 캐시.
# 그리기는 게임 좌표(전장 클립 안, 호스트가 game_offset·render_scale 을 건다)와 화면 좌표(낙관·글자)로 나뉜다.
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
const STAMP_START := 5.0
const STAMP_LAND := 11.0
const STAMP_SETTLE := 16.0
const CAPTION_START := 13.0
const FADE_START := 40.0

const KILL_TEXT_KEY := "즉살!"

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
# 낙관 자리: 보스 시각 중심 아래(획 머리보다 아래). 전장 가장자리에서는 안으로 들인다.
const STAMP_BELOW_CENTER := 190.0
const STAMP_MARGIN_X := 140.0

const SPLASH_COUNT := 10
const SPLASH_COUNT_LOD := 6
const SPARK_COUNT := 14
const SPARK_COUNT_LOD := 8
const SEAL_DROP_COUNT := 10
const SEAL_DROP_COUNT_LOD := 6

const SEAL_HEIGHT := 112.0
const SEAL_MIN_WIDTH := 206.0
const SEAL_PADDING_X := 22.0
const SEAL_TEXT_SIZE := 74.0
const SEAL_TILT := -0.09
const CAPTION_TEXT_SIZE := 34.0
const CAPTION_GAP := 30.0
const TEXT_MAX_WIDTH := 440.0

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


# 발동마다 한 번(호스트 활성화 때): 현재 언어의 글자. caption 은 상태가 득점 때 정해 둔 무공 이름.
static func resolve_texts(caption: String) -> Dictionary:
	return {
		"kill": LanguageSettings.translate_text(KILL_TEXT_KEY),
		"caption": caption,
	}


# ---------------------------------------------------------------- 기하(득점 때 한 번, 순수 함수)

# hit_pos / hit_vel: 스킬이 공을 친 자리와 친 뒤 속도. boss_rect: 보스 히트박스. boss_center: 보스 그림 시각 중심.
# 반환 키: pierce, dir, start, end, stamp_center, boss_center.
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
	var margin: float = minf(STAMP_MARGIN_X, width * 0.5)
	return {
		"pierce": pierce,
		"dir": dir,
		"start": pierce - dir * STROKE_BELOW,
		"end": pierce + dir * STROKE_ABOVE,
		"stamp_center": Vector2(clampf(boss_center.x, margin, width - margin), boss_center.y + STAMP_BELOW_CENTER),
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


static func seal_alpha(frame: float) -> float:
	return window(frame, STAMP_START, STAMP_START + 3.0) * fade(frame)


# 낙관이 위에서 내려찍힌다: 크게 시작해 가속하며 내려앉고(착지 프레임에 살짝 눌렸다가) 튕기듯 자리 잡는다.
static func seal_scale(frame: float) -> float:
	if frame < STAMP_LAND:
		return lerpf(1.75, 0.94, ease_in_cubic(window(frame, STAMP_START, STAMP_LAND)))
	return lerpf(0.94, 1.0, ease_out_back(window(frame, STAMP_LAND, STAMP_SETTLE)))


static func seal_rotation(frame: float) -> float:
	return SEAL_TILT + 0.14 * (1.0 - window(frame, STAMP_START, STAMP_LAND))


static func stamp_impact(frame: float) -> float:
	if frame < STAMP_LAND - 0.5:
		return 0.0
	return pow(1.0 - window(frame, STAMP_LAND - 0.5, STAMP_LAND + 10.0), 1.6)


static func caption_alpha(frame: float) -> float:
	return window(frame, CAPTION_START, CAPTION_START + 5.0) * fade(frame)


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


# ---------------------------------------------------------------- 그리기: 화면 좌표 레이어 (낙관·글자)

# stamp_screen: 낙관 자리의 화면 좌표(셰이크 포함). texts/글꼴은 호스트가 활성화 때 캐시한다.
func draw_seal_layer(
	canvas: CanvasItem, frame: float, stamp_screen: Vector2, render_scale: float, texts: Dictionary, seed_value: int, quality: float
) -> int:
	last_draw_count = 0
	var seal := InkTextures.get_texture("seal")
	var drop := InkTextures.get_texture("drop")
	var font := InkTextures.peek_brush_font()
	if canvas == null or seal == null or font == null:
		return 0
	var scale_px: float = maxf(0.01, render_scale)
	if drop != null:
		_draw_seal_drops(canvas, drop, frame, stamp_screen, scale_px, seed_value, quality)
	var seal_a := seal_alpha(frame)
	if seal_a > 0.01:
		var kill_text := str(texts.get("kill", ""))
		var text_size := font_size_px(SEAL_TEXT_SIZE, scale_px)
		var text_width := font.get_string_size(kill_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size).x
		var max_text := (TEXT_MAX_WIDTH - 2.0 * SEAL_PADDING_X) * scale_px
		if text_width > max_text and text_width > 0.0:
			text_size = maxi(8, int(floor(float(text_size) * max_text / text_width)))
			text_width = font.get_string_size(kill_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size).x
		var seal_size := Vector2(maxf(SEAL_MIN_WIDTH * scale_px, text_width + 2.0 * SEAL_PADDING_X * scale_px), SEAL_HEIGHT * scale_px)
		canvas.draw_set_transform(stamp_screen, seal_rotation(frame), Vector2.ONE * seal_scale(frame))
		# 찍힌 인주 아래로 번진 먹빛 그림자(바닥이 밝아도 낙관 가장자리가 선다).
		canvas.draw_texture_rect(seal, Rect2(-seal_size * 0.5 + Vector2(3.0, 5.0) * scale_px, seal_size), false,
			Color(COLOR_INK, 0.30 * seal_a))
		canvas.draw_texture_rect(seal, Rect2(-seal_size * 0.5, seal_size), false, Color(COLOR_VERMILION, 0.97 * seal_a))
		last_draw_count += 2
		var ascent := font.get_ascent(text_size)
		var descent := font.get_descent(text_size)
		var baseline := Vector2(-text_width * 0.5, (ascent - descent) * 0.5)
		# 백문인: 인주 바탕에 종이빛 글자. 붓 글꼴이 가늘어 같은 색 외곽선으로 획을 굵힌다.
		var weight := maxi(2, int(round(float(text_size) * 0.05)))
		canvas.draw_string_outline(font, baseline + Vector2(1.5, 2.0) * scale_px, kill_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0,
			text_size, weight, Color(0.32, 0.03, 0.02, 0.50 * seal_a))
		canvas.draw_string_outline(font, baseline, kill_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size, weight, Color(COLOR_PAPER, seal_a))
		canvas.draw_string(font, baseline, kill_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size, Color(COLOR_PAPER, seal_a))
		last_draw_count += 3
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var caption_a := caption_alpha(frame)
	var caption := str(texts.get("caption", ""))
	if caption_a > 0.01 and caption != "":
		var y := stamp_screen.y + (SEAL_HEIGHT * 0.5 + CAPTION_GAP) * scale_px
		last_draw_count += _draw_outlined_text(canvas, font, caption, Vector2(stamp_screen.x, y),
			font_size_px(CAPTION_TEXT_SIZE, scale_px), Color(COLOR_GOLD.lerp(COLOR_PAPER, 0.45), caption_a), caption_a, scale_px)
	return last_draw_count


# 낙관 위 가산 빛: 내려찍히는 순간 한 번 달아오른다.
func draw_seal_glow_layer(canvas: CanvasItem, frame: float, stamp_screen: Vector2, render_scale: float) -> int:
	last_draw_count = 0
	var glow := ImpactFlareTextureCache.peek_glow_texture()
	if canvas == null or glow == null:
		return 0
	var impact := stamp_impact(frame)
	if impact <= 0.01:
		return 0
	var scale_px: float = maxf(0.01, render_scale)
	_quad(canvas, glow, stamp_screen, Vector2(440.0, 300.0) * scale_px, 0.0, Color(1.0, 0.86, 0.62, 0.70 * impact))
	return last_draw_count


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


func _draw_seal_drops(
	canvas: CanvasItem, drop: Texture2D, frame: float, center: Vector2, scale_px: float, seed_value: int, quality: float
) -> void:
	var age := frame - STAMP_LAND
	if age < 0.0:
		return
	var count := SEAL_DROP_COUNT if quality >= 0.75 else SEAL_DROP_COUNT_LOD
	var overall := fade(frame)
	for index in count:
		var life := 12.0 + 8.0 * rand01(index, 21, seed_value)
		if age > life:
			continue
		var angle := 6.2832 * (float(index) + rand01(index, 22, seed_value) * 0.7) / float(count)
		var out := Vector2(cos(angle), sin(angle) * 0.62)
		var reach := (SEAL_MIN_WIDTH * 0.42 + (30.0 + 46.0 * rand01(index, 23, seed_value)) * ease_out_cubic(age / life)) * scale_px
		var remain := 1.0 - age / life
		var size := (9.0 + 12.0 * rand01(index, 24, seed_value)) * (0.6 + 0.4 * remain) * scale_px
		var color := COLOR_VERMILION if index % 3 == 0 else COLOR_INK
		_quad(canvas, drop, center + out * reach, Vector2(size, size), 6.2832 * rand01(index, 25, seed_value), Color(color, 0.85 * pow(remain, 1.2) * overall))


func _draw_outlined_text(
	canvas: CanvasItem, font: Font, text: String, center: Vector2, size: int, color: Color, alpha: float, scale_px: float
) -> int:
	if text == "":
		return 0
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
	var max_width := TEXT_MAX_WIDTH * scale_px
	if width > max_width and width > 0.0:
		size = maxi(8, int(floor(float(size) * max_width / width)))
		width = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
	var baseline := Vector2(center.x - width * 0.5, center.y + (font.get_ascent(size) - font.get_descent(size)) * 0.5)
	var outline := maxi(3, int(round(7.0 * scale_px)))
	var weight := maxi(1, int(round(float(size) * 0.04)))
	canvas.draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, outline + weight * 2, Color(COLOR_INK, 0.80 * alpha))
	canvas.draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, weight, color)
	canvas.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, color)
	return 3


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
# 앞 trim_start·뒤 trim_end 만큼 잘라 낸 뒤 reveal 만큼만 그린다(그어지는 중). u 는 텍스처 머리(1)→꼬리(0).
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
		var t := lerpf(t0, t1, float(step) / float(segments))
		var half := width * 0.5 * brush_profile(t) * (1.0 + 0.07 * sin(t * 23.0 + phase))
		var point := a.lerp(b, t)
		_strip_points[step * 2] = point + normal * half
		_strip_points[step * 2 + 1] = point - normal * half
		_strip_uvs[step * 2] = Vector2(1.0 - t, 0.0)
		_strip_uvs[step * 2 + 1] = Vector2(1.0 - t, 1.0)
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

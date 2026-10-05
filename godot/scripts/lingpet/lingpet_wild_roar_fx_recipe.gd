extends RefCounted

# 산왕호령(잔나몽 수호령 monkeyring_wild_roar · 탑 원숭이 숲 적 원숭이 monkey_wild_roar) 연출 그림책 (2026-10-06).
# 사용자 2026-10-06 "산왕호령 이펙트좀 구리지않나?": 얇은 선 고리 6겹·빙글 도는 바퀴살 10개·1.8 초 노란 화면 덮개·단색 점
# 파티클(전부 draw_circle/draw_arc/draw_line)을 걷어 내고, 화면을 읽어 공기를 일그러뜨리는 충격파(호스트 셰이더) 위에
# 앞쪽 부채꼴 등불빛 광대·금빛 영기 바람결(마른 붓 소용돌이)·솔잎·흙먼지·금빛 티끌을 얹는다.
#
# 박자(발동 순간 = 0 초. 공은 발동 틱에 이미 되받아쳐졌다 — 포효가 공을 쳐 낸 그 순간이 0 이다):
#   0.00~0.12  섬광     화면 전체(세로 레터박스 띠까지) 따뜻한 흰빛이 번쩍이고 사그라진다(렌더러 즉시 그리기).
#   0.00~0.58  첫 포효  충격파가 반경을 조금 넘어 퍼진다(화면 읽기 왜곡 + 파면의 끊긴 등불빛 광대). 위(공을 쳐 보내는 쪽)가 세다.
#              포효 핵(머리 자리)이 확 피었다 지고, 금빛 영기 바람결이 파면을 타고 나가 소용돌이로 감기며 흩어진다.
#   0.26~0.72  메아리   시전 포즈가 두 팔을 하늘로 펼치는 박자(시트 11~13칸)에 앞쪽 부채꼴로 약한 두 번째 파면·바람결·티끌.
#   0.00~1.40  잔해     솔잎·잎이 튀어 날리다 떨어지고(혼합), 흙먼지가 바닥을 따라 퍼진다. 금빛 티끌은 빠르게 흩어진다(가산).
#   공(반사)   0.00~0.32 맞은 자리 섬광·십자 반짝임·쳐 보낸 방향 빛 획. 그 뒤 가속이 풀릴 때까지 공 뒤에 금빛 바람 꼬리.
#
# 아트 방향(docs/art/art_direction.md §11): 붓·바람·영기·불씨 어휘, 네온·SF 금지, 화면 전체를 덮는 파티클 금지.
# 선으로 두른 닫힌 둘레 금지(사용자 2026-08-13): 파면은 화면 왜곡 + 넓고 옅은 빛 띠의 열린 호 조각, 바람은 열린 붓 획이다.
# 색: 등불 주황·은은한 금(빛, 가산), 한지·흙갈색·이끼·황토(물질, 혼합).
# 그리기는 전부 게임 좌표다(호스트 겹은 전장 클립 안에서 game_offset·render_scale 을 받고, 즉시 그리기 폴백은 전장 변환 안).
# draw_set_transform 을 부르지 않는다(GRT-061): 회전은 쿼드 꼭짓점으로 직접 만든다.
# 난수 없음: 흩어짐은 발동 시드(스킬의 연출 전용 RandomNumberGenerator)와 입자 번호의 해시다(연출 난수 ≠ 게임 난수).
# draw 는 굽기·로드·할당 없이 미리 만든 배열만 고쳐 제출한다. 텍스처 5장은 prewarm_textures() 가 한 번 굽는다.

const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")

# ---------------------------------------------------------------- 박자(초)
const FLASH_HOLD := 0.02
const FLASH_FADE := 0.10
const WAVE_SECONDS := 0.50
const WAVE_END := 0.58
const WAVE_REACH := 1.18
const WAVE_AMP := 9.0
const WAVE_HALF_WIDTH_START := 14.0
const WAVE_HALF_WIDTH_END := 34.0
const WAVE_LIGHT := 0.42
const ECHO_START := 0.26
const ECHO_SECONDS := 0.40
const ECHO_END := 0.72
const ECHO_REACH := 0.92
const ECHO_AMP := 5.0
const ECHO_LIGHT := 0.22
# 뒤쪽(공을 쳐 보내는 반대쪽) 세기 = 1 - BIAS. 메아리는 앞 부채꼴에 몰린다.
const WAVE_FORWARD_BIAS := 0.45
const ECHO_FORWARD_BIAS := 0.85
const DEBRIS_END := 1.40
const BALL_FX_END := 0.32
const TRAIL_POINT_LIFE := 0.22
const TRAIL_CAPTURE_MAX_SECONDS := 1.50

# ---------------------------------------------------------------- 양(풀 / LOD)
# 기본 화면 설정(72 FPS 고정)은 BattleRenderQuality LOD(0.58)라 실제 플레이는 LOD 쪽 양이다: 겹 밀도가 꺼지지 않게 넉넉히 둔다.
const WIND_MAIN := 9
const WIND_MAIN_LOD := 7
const WIND_ECHO := 4
const WIND_ECHO_LOD := 3
# 바람결 꼬리가 머리 반지름의 이만큼까지 안으로 말린다(소용돌이 곡선).
const WIND_CURL := 0.80
const LEAF_COUNT := 16
const LEAF_COUNT_LOD := 12
const DUST_COUNT := 8
const DUST_COUNT_LOD := 6
const MOTE_MAIN := 22
const MOTE_MAIN_LOD := 16
const MOTE_ECHO := 10
const MOTE_ECHO_LOD := 6
const LIGHT_SEGMENTS := 4
const ECHO_LIGHT_SEGMENTS := 3
const STROKE_SEGMENTS := 18
const STROKE_SEGMENTS_LOD := 10
const LOD_QUALITY := 0.75

# ---------------------------------------------------------------- 색
const COLOR_LANTERN := Color(1.0, 0.58, 0.22)
const COLOR_GOLD := Color(1.0, 0.80, 0.44)
const COLOR_HOT := Color(1.0, 0.93, 0.78)
const COLOR_PAPER := Color(0.97, 0.93, 0.83)
const COLOR_DUST := Color(0.80, 0.72, 0.59)
const LEAF_COLORS := [
	Color(0.30, 0.42, 0.20),
	Color(0.47, 0.49, 0.22),
	Color(0.74, 0.54, 0.22),
	Color(0.21, 0.32, 0.17),
]

# ---------------------------------------------------------------- 텍스처(흰색 + 알파, 그릴 때 색을 입힌다)
const TEXTURE_KEYS := ["brush", "band", "dust", "leaf", "needle"]
const BRUSH_W := 192
const BRUSH_H := 48
const BAND_W := 64
const BAND_H := 32
const DUST_SIZE := 64
const LEAF_W := 32
const LEAF_H := 16
const NEEDLE_W := 32
const NEEDLE_H := 8
const NOISE_SEED := 20261006

static var _textures: Dictionary = {}
static var _last_bake_usec := 0


# 한 번의 발동이 그리기에 넘기는 값(게임 좌표). 스킬·탑 원숭이·호스트가 하나씩 들고 제자리에서 고쳐 쓴다(프레임 할당 없음).
class CastView extends RefCounted:
	var serial := -1
	var seed_value := 0
	var elapsed := 0.0
	var duration := 1.8
	# 반경(게임 판정)의 중심. 포효 핵·파면은 머리 자리(origin + head_offset)에서 퍼진다.
	var origin := Vector2.ZERO
	var head_offset := Vector2(0.0, -18.0)
	var radius := 180.0
	# 공을 쳐 보내는 쪽(수호령은 위, 탑 원숭이는 플레이어 쪽 아래). 파면·바람·잔해가 이쪽으로 몰린다.
	var forward := Vector2(0.0, -1.0)
	# 바닥에 선 수호령이면 발밑(origin + feet_offset)에서 흙먼지가 바닥을 따라 퍼진다.
	var ground := true
	var feet_offset := Vector2(0.0, 34.0)
	var reflected := false
	var ball_pos := Vector2.ZERO
	var reflect_dir := Vector2(0.0, -1.0)
	# 가속된 공의 자취(물리 틱마다 한 점)와 그 점을 찍은 발동 뒤 시각.
	var trail_points := PackedVector2Array()
	var trail_times := PackedFloat32Array()
	var last_update_msec := 0
	var quality := 1.0

	# trail 배열은 원소만 고쳐 쓴다(같은 크기면 새로 잡지 않는다). mirror_width > 0 이면 x 를 그 폭 기준으로 뒤집는다.
	func copy_from(other: CastView, mirror_width: float = 0.0) -> void:
		serial = other.serial
		seed_value = other.seed_value
		elapsed = other.elapsed
		duration = other.duration
		radius = other.radius
		ground = other.ground
		reflected = other.reflected
		last_update_msec = other.last_update_msec
		quality = other.quality
		var flip := mirror_width > 0.0
		origin = Vector2(mirror_width - other.origin.x, other.origin.y) if flip else other.origin
		head_offset = Vector2(-other.head_offset.x, other.head_offset.y) if flip else other.head_offset
		forward = Vector2(-other.forward.x, other.forward.y) if flip else other.forward
		feet_offset = Vector2(-other.feet_offset.x, other.feet_offset.y) if flip else other.feet_offset
		ball_pos = Vector2(mirror_width - other.ball_pos.x, other.ball_pos.y) if flip else other.ball_pos
		reflect_dir = Vector2(-other.reflect_dir.x, other.reflect_dir.y) if flip else other.reflect_dir
		var count := mini(other.trail_points.size(), other.trail_times.size())
		if trail_points.size() != count:
			trail_points.resize(count)
			trail_times.resize(count)
		for index in count:
			var point: Vector2 = other.trail_points[index]
			trail_points[index] = Vector2(mirror_width - point.x, point.y) if flip else point
			trail_times[index] = other.trail_times[index]


var last_draw_count := 0
var _quad_points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _quad_colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _quad_uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
var _strip_points := PackedVector2Array()
var _strip_colors := PackedColorArray()
var _strip_uvs := PackedVector2Array()
var _strip_index_cache: Dictionary = {}
var _no_bones := PackedInt32Array()
var _no_weights := PackedFloat32Array()
# _wind_stroke 가 채우는 바람결 한 획의 모양(그리기마다 제자리에서 고쳐 쓴다).
var _wind_head_angle := 0.0
var _wind_span := 0.0
var _wind_radius := 0.0
var _wind_width := 0.0
var _wind_alpha := 0.0


func _init() -> void:
	_strip_points.resize((STROKE_SEGMENTS + 1) * 2)
	_strip_colors.resize((STROKE_SEGMENTS + 1) * 2)
	_strip_uvs.resize((STROKE_SEGMENTS + 1) * 2)
	for segments in [STROKE_SEGMENTS, STROKE_SEGMENTS_LOD]:
		_strip_index_cache[segments] = _build_strip_indices(segments)


# ---------------------------------------------------------------- 프리웜

static func prewarm_textures() -> void:
	if is_prewarmed():
		return
	var started := Time.get_ticks_usec()
	# 공용 섬광 텍스처(글로우·십자 반짝임): 부트가 이미 구웠으면 그대로 쓴다.
	ImpactFlareTextureCache.get_glow_texture()
	ImpactFlareTextureCache.get_sparkle_texture()
	var data := _blank(BRUSH_W, BRUSH_H)
	_fill_wind_brush(data, BRUSH_W, BRUSH_H)
	_textures["brush"] = _make_texture(BRUSH_W, BRUSH_H, data)
	data = _blank(BAND_W, BAND_H)
	_fill_band(data, BAND_W, BAND_H)
	_textures["band"] = _make_texture(BAND_W, BAND_H, data)
	data = _blank(DUST_SIZE, DUST_SIZE)
	_fill_dust(data, DUST_SIZE, DUST_SIZE)
	_textures["dust"] = _make_texture(DUST_SIZE, DUST_SIZE, data)
	data = _blank(LEAF_W, LEAF_H)
	_fill_leaf(data, LEAF_W, LEAF_H)
	_textures["leaf"] = _make_texture(LEAF_W, LEAF_H, data)
	data = _blank(NEEDLE_W, NEEDLE_H)
	_fill_needle(data, NEEDLE_W, NEEDLE_H)
	_textures["needle"] = _make_texture(NEEDLE_W, NEEDLE_H, data)
	_last_bake_usec = Time.get_ticks_usec() - started


static func is_prewarmed() -> bool:
	for key in TEXTURE_KEYS:
		if not _textures.has(key) or _textures[key] == null:
			return false
	return ImpactFlareTextureCache.peek_glow_texture() != null and ImpactFlareTextureCache.peek_sparkle_texture() != null


static func get_texture(key: String) -> Texture2D:
	return _textures.get(key, null) as Texture2D


static func get_last_bake_usec() -> int:
	return _last_bake_usec


static func reset_for_test() -> void:
	_textures.clear()
	_last_bake_usec = 0


# ---------------------------------------------------------------- 박자 함수(정적, 결정적)

static func window(t: float, from_t: float, to_t: float) -> float:
	return clampf((t - from_t) / maxf(0.0001, to_t - from_t), 0.0, 1.0)


static func ease_out_cubic(t: float) -> float:
	var k := 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - k * k * k


static func ease_out_quad(t: float) -> float:
	var k := 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - k * k


static func flash_amount(elapsed: float) -> float:
	if elapsed < 0.0:
		return 0.0
	if elapsed <= FLASH_HOLD:
		return 1.0
	var k := 1.0 - window(elapsed, FLASH_HOLD, FLASH_HOLD + FLASH_FADE)
	return k * k


static func wave_radius(elapsed: float, radius: float) -> float:
	return radius * WAVE_REACH * ease_out_cubic(elapsed / WAVE_SECONDS)


static func wave_half_width(elapsed: float) -> float:
	return lerpf(WAVE_HALF_WIDTH_START, WAVE_HALF_WIDTH_END, window(elapsed, 0.0, WAVE_END))


static func wave_strength(elapsed: float) -> float:
	if elapsed < 0.0 or elapsed >= WAVE_END:
		return 0.0
	return window(elapsed, 0.0, 0.015) * pow(1.0 - elapsed / WAVE_END, 1.6)


static func echo_radius(elapsed: float, radius: float) -> float:
	return radius * ECHO_REACH * ease_out_cubic((elapsed - ECHO_START) / ECHO_SECONDS)


static func echo_half_width(elapsed: float) -> float:
	return lerpf(WAVE_HALF_WIDTH_START * 0.8, WAVE_HALF_WIDTH_END * 0.8, window(elapsed, ECHO_START, ECHO_END))


static func echo_strength(elapsed: float) -> float:
	var local := elapsed - ECHO_START
	var span := ECHO_END - ECHO_START
	if local < 0.0 or local >= span:
		return 0.0
	return window(local, 0.0, 0.04) * pow(1.0 - local / span, 1.4)


static func is_shockwave_active(elapsed: float) -> bool:
	return wave_strength(elapsed) > 0.001 or echo_strength(elapsed) > 0.001


# 충격파 화면 읽기 사각형의 반지름(게임 좌표, 머리 자리 중심): 첫 파면이 가장 멀리 간 자리 + 띠 폭 + 밀림.
static func shockwave_extent(radius: float) -> float:
	return radius * WAVE_REACH + WAVE_HALF_WIDTH_END * 2.6 + WAVE_AMP * 2.0


static func facing_weight(angle: float, forward_angle: float, rear: float) -> float:
	return lerpf(rear, 1.0, smoothstep(-0.6, 0.7, cos(angle - forward_angle)))


static func core_amount(elapsed: float) -> float:
	return window(elapsed, 0.0, 0.025) * (1.0 - smoothstep(0.05, 0.42, elapsed))


static func echo_core_amount(elapsed: float) -> float:
	return window(elapsed, ECHO_START, ECHO_START + 0.05) * (1.0 - smoothstep(ECHO_START + 0.12, ECHO_END, elapsed))


static func ball_fx_amount(elapsed: float) -> float:
	return 1.0 - smoothstep(0.0, BALL_FX_END, elapsed)


static func is_visible_at(view: CastView) -> bool:
	if view == null:
		return false
	if view.elapsed < maxf(DEBRIS_END, view.duration):
		return true
	return _has_live_trail(view)


# 스냅숏용: 이 시각에 살아 있는 잔해·티끌 수(그리기와 같은 수명식).
static func count_live_particles(seed_value: int, elapsed: float, ground: bool, quality: float = 1.0) -> int:
	var lod := quality < LOD_QUALITY
	var count := 0
	for index in (LEAF_COUNT_LOD if lod else LEAF_COUNT):
		var life := 0.95 + 0.45 * _hash01(index, 3, seed_value + 101)
		var t := elapsed - 0.005 * _hash01(index, 4, seed_value + 101)
		if t >= 0.0 and t <= life:
			count += 1
	if ground:
		for index in (DUST_COUNT_LOD if lod else DUST_COUNT):
			var life := 0.85 + 0.40 * _hash01(index, 3, seed_value + 201)
			var t := elapsed - 0.01 * _hash01(index, 4, seed_value + 201)
			if t >= 0.0 and t <= life:
				count += 1
	var mote_main := MOTE_MAIN_LOD if lod else MOTE_MAIN
	var mote_total := mote_main + (MOTE_ECHO_LOD if lod else MOTE_ECHO)
	for index in mote_total:
		var echo := index >= mote_main
		var start := (ECHO_START + 0.05 * _hash01(index, 2, seed_value + 301)) if echo else 0.012 * _hash01(index, 2, seed_value + 301)
		var life := 0.32 + 0.40 * _hash01(index, 3, seed_value + 301)
		var t := elapsed - start
		if t >= 0.0 and t <= life:
			count += 1
	return count


static func _has_live_trail(view: CastView) -> bool:
	var count := mini(view.trail_points.size(), view.trail_times.size())
	return count > 0 and view.elapsed - view.trail_times[count - 1] < TRAIL_POINT_LIFE


# ---------------------------------------------------------------- 겹 그리기
# canvas: 호스트 겹(재질이 블렌드를 정한다) 또는 즉시 그리기 폴백 캔버스(전부 혼합).
# offset: 즉시 그리기 폴백에서 더하는 배우 셰이크(호스트는 겹 노드 위치가 셰이크를 진다). alpha_scale: 폴백 가산 겹 감쇠.

# 가산(아래): 포효 핵의 등불빛 덩어리·파면의 끊긴 광대·공 맞은 자리 빛무리·가속 꼬리 빛.
func draw_glow_layer(canvas: CanvasItem, view: CastView, offset: Vector2 = Vector2.ZERO, alpha_scale: float = 1.0) -> int:
	last_draw_count = 0
	var glow := ImpactFlareTextureCache.peek_glow_texture()
	var band := get_texture("band")
	if canvas == null or view == null or glow == null or band == null:
		return 0
	var e := view.elapsed
	var lod := view.quality < LOD_QUALITY
	var head := view.origin + view.head_offset + offset
	var forward_angle := _forward(view).angle()
	var r := view.radius
	# 1) 포효 핵: 확 피었다 진다. 메아리 박자(팔을 펼칠 때)에 앞쪽으로 한 번 더 부푼다.
	var core := core_amount(e)
	if core > 0.003:
		var grow := 0.55 + 0.45 * ease_out_cubic(window(e, 0.0, 0.10))
		_quad(canvas, glow, head, Vector2.ONE * r * 1.65 * grow, 0.0, Color(COLOR_LANTERN, 0.46 * core * alpha_scale))
	var echo_core := echo_core_amount(e)
	if echo_core > 0.003:
		var swell := 0.80 + 0.20 * ease_out_cubic(window(e, ECHO_START, ECHO_START + 0.10))
		_quad(canvas, glow, head + _forward(view) * r * 0.12, Vector2.ONE * r * 1.05 * swell, 0.0,
			Color(COLOR_GOLD, 0.26 * echo_core * alpha_scale))
	var segments := STROKE_SEGMENTS_LOD if lod else STROKE_SEGMENTS
	# 2) 파면의 광대: 앞쪽 부채꼴(약 ±70°)에만 넓고 옅은 빛 띠를 끊긴 조각으로 얹는다. 뒤쪽 둘레는 화면 굴절만 남겨
	#    닫힌 빛 고리가 생기지 않게 한다(2026-10-06 실창 1차: 여섯 조각이 이어져 빛나는 원 테두리로 읽혔다).
	var strength := wave_strength(e)
	if strength > 0.003:
		var front := wave_radius(e, r)
		var width := clampf(front * 0.30, 30.0, 90.0)
		var middle := float(LIGHT_SEGMENTS - 1) * 0.5
		for seg in LIGHT_SEGMENTS:
			var h1 := _hash01(seg, 1, view.seed_value + 11)
			var h2 := _hash01(seg, 2, view.seed_value + 11)
			var center_angle := forward_angle + (float(seg) - middle) * 0.66 + (h1 - 0.5) * 0.16
			var span := 0.40 + 0.16 * h2
			var weight := 1.0 - 0.35 * absf(float(seg) - middle) / maxf(1.0, middle)
			var alpha := 0.20 * strength * weight * alpha_scale
			_arc_strip(canvas, band, head, center_angle - span * 0.5, span, front, width * 1.8, Color(COLOR_LANTERN, alpha * 0.45), segments, false)
			_arc_strip(canvas, band, head, center_angle - span * 0.5, span, front, width, Color(COLOR_GOLD, alpha), segments, false)
	# 3) 바람결(영기): 파면을 타고 나가며 옆으로 감기는 금빛 마른 붓 획. 꼬리가 안쪽으로 말려 소용돌이 곡선이 되고,
	#    머리(젖은 쪽)가 감기는 쪽을 이끈다. 넓은 등불빛 띠가 아래를 받친다(가산: 어두운 층에서는 빛, 밝은 모래에서는 금빛 결).
	var brush := get_texture("brush")
	if brush != null:
		var main_count := WIND_MAIN_LOD if lod else WIND_MAIN
		var total := main_count + (WIND_ECHO_LOD if lod else WIND_ECHO)
		for index in total:
			if not _wind_stroke(view, index, main_count, forward_angle):
				continue
			_arc_strip(canvas, band, head, _wind_head_angle, _wind_span, _wind_radius, _wind_width * 2.6,
				Color(COLOR_LANTERN, 0.14 * _wind_alpha * alpha_scale), segments, false, WIND_CURL)
			_arc_strip(canvas, brush, head, _wind_head_angle, _wind_span, _wind_radius, _wind_width,
				Color(COLOR_GOLD, 0.66 * _wind_alpha * alpha_scale), segments, true, WIND_CURL)
	var echo := echo_strength(e)
	if echo > 0.003:
		var echo_front := echo_radius(e, r)
		var echo_width := clampf(echo_front * 0.26, 24.0, 72.0)
		for seg in ECHO_LIGHT_SEGMENTS:
			var h1 := _hash01(seg, 3, view.seed_value + 13)
			var center_angle := forward_angle + (float(seg) - float(ECHO_LIGHT_SEGMENTS - 1) * 0.5) * 0.70 + (h1 - 0.5) * 0.16
			var span := 0.44 + 0.14 * h1
			_arc_strip(canvas, band, head, center_angle - span * 0.5, span, echo_front, echo_width * 1.7,
				Color(COLOR_LANTERN, 0.08 * echo * alpha_scale), segments, false)
			_arc_strip(canvas, band, head, center_angle - span * 0.5, span, echo_front, echo_width,
				Color(COLOR_GOLD, 0.18 * echo * alpha_scale), segments, false)
	# 4) 공 맞은 자리 빛무리.
	if view.reflected:
		var ball := ball_fx_amount(e)
		if ball > 0.003:
			_quad(canvas, glow, view.ball_pos + offset, Vector2.ONE * 190.0 * (0.80 + 0.20 * ease_out_cubic(window(e, 0.0, 0.06))), 0.0,
				Color(COLOR_GOLD, 0.50 * ball * alpha_scale))
	# 5) 가속 꼬리 빛: 공 자취를 따라 넓은 등불빛 띠.
	_draw_trail_glow(canvas, view, glow, offset, alpha_scale)
	return last_draw_count


# 바람결 한 획의 이 시각 모양을 멤버에 담는다(할당 없음). 그릴 것이 없으면 false.
# 첫 포효 획은 앞쪽으로 몰린 부채(뒤쪽은 0.55 세기), 메아리 획은 앞쪽 부채꼴 안에서만 나간다.
func _wind_stroke(view: CastView, index: int, main_count: int, forward_angle: float) -> bool:
	var echo := index >= main_count
	var seed_base := view.seed_value + 401
	var h1 := _hash01(index, 1, seed_base)
	var h2 := _hash01(index, 2, seed_base)
	var h3 := _hash01(index, 3, seed_base)
	var h4 := _hash01(index, 4, seed_base)
	var h5 := _hash01(index, 5, seed_base)
	var h6 := _hash01(index, 6, seed_base)
	var start := (ECHO_START + 0.04 * h2) if echo else 0.015 * h2
	var life := (0.55 if echo else 0.62) + 0.10 * h5
	var t := view.elapsed - start
	if t < 0.0 or t > life:
		return false
	var base_angle: float
	var reach: float
	if echo:
		base_angle = forward_angle + (h1 - 0.5) * 2.0
		reach = view.radius * ECHO_REACH * (0.70 + 0.30 * h3)
	else:
		var spread := (((float(index) + 0.5) / float(main_count)) - 0.5) * TAU * 0.92 + (h1 - 0.5) * 0.30
		base_angle = forward_angle + wrapf(spread, -PI, PI) * 0.62
		reach = view.radius * WAVE_REACH * (0.74 + 0.30 * h3)
	var swirl := 1.0 if (index + view.seed_value) % 2 == 0 else -1.0
	_wind_radius = reach * (0.28 + 0.72 * ease_out_cubic(t / 0.42)) + 26.0 * maxf(0.0, t - 0.35)
	var angle := base_angle + swirl * (0.18 + 0.30 * h4) * ease_out_quad(t / life)
	var span := (0.62 + 0.40 * h5) * (0.40 + 0.60 * ease_out_cubic(t / 0.18))
	_wind_width = (10.0 + 7.0 * h6) * clampf(_wind_radius / 190.0, 0.80, 1.40) * (1.0 - 0.35 * window(t, 0.0, life))
	_wind_alpha = window(t, 0.0, 0.04) * (1.0 - smoothstep(life * 0.45, life, t)) * (0.85 if echo else 1.0)
	_wind_alpha *= facing_weight(angle, forward_angle, 0.55)
	_wind_head_angle = angle + swirl * span * 0.5
	_wind_span = -swirl * span
	return _wind_alpha > 0.01


# 혼합(가운데): 흙먼지 → 솔잎·잎 → 꼬리 바람 가닥.
func draw_ink_layer(canvas: CanvasItem, view: CastView, offset: Vector2 = Vector2.ZERO) -> int:
	last_draw_count = 0
	var band := get_texture("band")
	var dust := get_texture("dust")
	var leaf := get_texture("leaf")
	var needle := get_texture("needle")
	if canvas == null or view == null or band == null or dust == null or leaf == null or needle == null:
		return 0
	var e := view.elapsed
	var lod := view.quality < LOD_QUALITY
	var head := view.origin + view.head_offset + offset
	var forward := _forward(view)
	var forward_angle := forward.angle()
	var r := view.radius
	var size_scale := clampf(r / 190.0, 0.85, 1.35)
	# 1) 흙먼지: 바닥에 선 수호령의 발밑에서 바닥을 따라 양옆으로 퍼지며 피어오른다(바닥보다 밝은 마른 흙빛).
	if view.ground:
		var feet := view.origin + view.feet_offset + offset
		for index in (DUST_COUNT_LOD if lod else DUST_COUNT):
			var h1 := _hash01(index, 1, view.seed_value + 201)
			var h2 := _hash01(index, 2, view.seed_value + 201)
			var h3 := _hash01(index, 3, view.seed_value + 201)
			var h4 := _hash01(index, 4, view.seed_value + 201)
			var h5 := _hash01(index, 5, view.seed_value + 201)
			var life := 0.85 + 0.40 * h3
			var t := e - 0.01 * h4
			if t < 0.0 or t > life:
				continue
			var side := 1.0 if index % 2 == 0 else -1.0
			var spread := 0.06 + 0.40 * h1
			var direction := Vector2(side * cos(spread), -sin(spread))
			var speed := 150.0 + 150.0 * h2
			var travel := speed * (1.0 - exp(-4.2 * t)) / 4.2
			var pos := feet + direction * (16.0 + travel) + Vector2(0.0, -16.0 * t)
			var size := (30.0 + 30.0 * h5) * (0.55 + 0.75 * ease_out_cubic(t / life * 1.4)) * size_scale
			var alpha := 0.24 * window(t, 0.0, 0.05) * (1.0 - smoothstep(0.35 * life, life, t))
			var tint := COLOR_DUST.lightened(0.10 * h4)
			_quad(canvas, dust, pos, Vector2(size * 1.25, size), h5 * TAU + 0.6 * t * side, Color(tint, alpha))
	# 2) 솔잎·잎: 머리 자리에서 앞쪽 반원으로 튀어 날리다 느려지며 팔랑이고 떨어진다.
	for index in (LEAF_COUNT_LOD if lod else LEAF_COUNT):
		var h1 := _hash01(index, 1, view.seed_value + 101)
		var h2 := _hash01(index, 2, view.seed_value + 101)
		var h3 := _hash01(index, 3, view.seed_value + 101)
		var h4 := _hash01(index, 4, view.seed_value + 101)
		var h5 := _hash01(index, 5, view.seed_value + 101)
		var h6 := _hash01(index, 6, view.seed_value + 101)
		var h7 := _hash01(index, 7, view.seed_value + 101)
		var life := 0.95 + 0.45 * h3
		var t := e - 0.005 * h4
		if t < 0.0 or t > life:
			continue
		var angle := forward_angle + (h1 - 0.5) * 4.2
		var direction := Vector2(cos(angle), sin(angle))
		var perp := Vector2(-direction.y, direction.x)
		var speed := 240.0 + 220.0 * h2
		var travel := speed * (1.0 - exp(-2.6 * t)) / 2.6
		var flutter := sin(6.0 * t + h5 * TAU) * 9.0 * minf(1.0, t * 3.0)
		var pos := head + direction * (10.0 + 18.0 * h6 + travel) + perp * flutter + Vector2(0.0, 60.0 * t * t)
		var spin := (4.0 + 6.0 * h7) * (1.0 if h7 > 0.5 else -1.0)
		var flip := 0.30 + 0.70 * absf(cos(4.0 * t + h5 * TAU))
		var alpha := 0.95 * window(t, 0.0, 0.03) * (1.0 - smoothstep(0.62 * life, life, t))
		var tint: Color = LEAF_COLORS[index % LEAF_COLORS.size()]
		tint = tint.lightened(0.12 * h6)
		if index % 5 == 0:
			_quad(canvas, needle, pos, Vector2(27.0, 7.0) * size_scale, h1 * TAU + spin * t, Color(tint, alpha))
		else:
			_quad(canvas, leaf, pos, Vector2(20.0 + 9.0 * h6, (10.0 + 4.0 * h3) * flip) * size_scale, h1 * TAU + spin * t, Color(tint, alpha))
	# 3) 꼬리 바람 가닥: 공 자취 양옆으로 한지빛 가닥 둘이 꼬이며 따라온다(가운데 빛은 비워 둔다).
	_draw_trail_wisps(canvas, view, band, offset)
	return last_draw_count


# 가산(위): 포효 핵의 흰 심·십자 반짝임 → 금빛 티끌 → 공 맞은 자리 반짝임·쳐 보낸 방향 빛 획 → 꼬리 심.
func draw_spark_layer(canvas: CanvasItem, view: CastView, offset: Vector2 = Vector2.ZERO, alpha_scale: float = 1.0) -> int:
	last_draw_count = 0
	var glow := ImpactFlareTextureCache.peek_glow_texture()
	var sparkle := ImpactFlareTextureCache.peek_sparkle_texture()
	var band := get_texture("band")
	if canvas == null or view == null or glow == null or sparkle == null or band == null:
		return 0
	var e := view.elapsed
	var lod := view.quality < LOD_QUALITY
	var head := view.origin + view.head_offset + offset
	var forward_angle := _forward(view).angle()
	var r := view.radius
	# 1) 포효 핵의 흰 심과 짧은 십자 반짝임.
	var hot := window(e, 0.0, 0.015) * (1.0 - smoothstep(0.02, 0.22, e))
	if hot > 0.003:
		_quad(canvas, glow, head, Vector2.ONE * r * 0.60, 0.0, Color(COLOR_HOT, 0.70 * hot * alpha_scale))
	var glint := 1.0 - smoothstep(0.0, 0.16, e)
	if glint > 0.003:
		_quad(canvas, sparkle, head, Vector2.ONE * r * 0.52, 0.2 + e * 1.5, Color(COLOR_HOT, 0.50 * glint * alpha_scale))
	# 2) 금빛 티끌: 빠르게 튀어 나가 느려지며 사그라든다(속도 방향으로 늘인 빛).
	var mote_main := MOTE_MAIN_LOD if lod else MOTE_MAIN
	var mote_total := mote_main + (MOTE_ECHO_LOD if lod else MOTE_ECHO)
	for index in mote_total:
		var echo := index >= mote_main
		var h1 := _hash01(index, 1, view.seed_value + 301)
		var h2 := _hash01(index, 2, view.seed_value + 301)
		var h3 := _hash01(index, 3, view.seed_value + 301)
		var h4 := _hash01(index, 4, view.seed_value + 301)
		var h5 := _hash01(index, 5, view.seed_value + 301)
		var start := (ECHO_START + 0.05 * h2) if echo else 0.012 * h2
		var life := 0.32 + 0.40 * h3
		var t := e - start
		if t < 0.0 or t > life:
			continue
		var angle: float
		if echo:
			angle = forward_angle + (h1 - 0.5) * 1.9
		else:
			angle = forward_angle + wrapf((h1 - 0.5) * TAU * 0.85, -PI, PI) * 0.80
		var direction := Vector2(cos(angle), sin(angle))
		var speed := 380.0 + 380.0 * h2
		var travel := speed * (1.0 - exp(-3.4 * t)) / 3.4
		var velocity := speed * exp(-3.4 * t)
		var length := 6.0 + velocity * 0.045
		var width := 6.0 + 3.0 * h4
		var alpha := 0.90 * window(t, 0.0, 0.02) * pow(1.0 - t / life, 1.4) * alpha_scale
		var tint := COLOR_GOLD.lerp(COLOR_HOT, h5)
		_quad(canvas, glow, head + direction * (8.0 + travel), Vector2(length, width) * 2.2, angle, Color(tint, alpha))
	# 3) 공 맞은 자리: 흰 심 + 십자 반짝임 + 쳐 보낸 방향으로 그어지는 빛 획.
	if view.reflected:
		var ball_amount := ball_fx_amount(e)
		if ball_amount > 0.003:
			var ball := view.ball_pos + offset
			var dir := view.reflect_dir.normalized() if view.reflect_dir.length_squared() > 0.0001 else Vector2.UP
			_quad(canvas, glow, ball, Vector2.ONE * 68.0, 0.0, Color(COLOR_HOT, 0.85 * (1.0 - smoothstep(0.0, 0.18, e)) * alpha_scale))
			_quad(canvas, sparkle, ball, Vector2.ONE * 124.0, 0.4 + e * 2.0, Color(COLOR_HOT, 0.80 * (1.0 - smoothstep(0.0, 0.22, e)) * alpha_scale))
			var kick := 0.60 + 0.40 * ease_out_cubic(window(e, 0.0, 0.08))
			_quad(canvas, band, ball + dir * 72.0 * kick, Vector2(150.0 * kick, 24.0), dir.angle(),
				Color(COLOR_GOLD, 0.55 * (1.0 - smoothstep(0.02, 0.28, e)) * alpha_scale))
	# 4) 꼬리 심: 가속된 공 바로 뒤의 흰 금빛.
	_draw_trail_core(canvas, view, glow, offset, alpha_scale)
	return last_draw_count


func _draw_trail_glow(canvas: CanvasItem, view: CastView, glow: Texture2D, offset: Vector2, alpha_scale: float) -> void:
	var count := mini(view.trail_points.size(), view.trail_times.size())
	for index in range(1, count):
		var fade := _trail_fade(view, index)
		if fade <= 0.0:
			continue
		var a: Vector2 = view.trail_points[index - 1]
		var b: Vector2 = view.trail_points[index]
		_segment(canvas, glow, a + offset, b + offset, 46.0 * fade, Color(COLOR_LANTERN, 0.42 * pow(fade, 1.3) * alpha_scale))


func _draw_trail_core(canvas: CanvasItem, view: CastView, glow: Texture2D, offset: Vector2, alpha_scale: float) -> void:
	var count := mini(view.trail_points.size(), view.trail_times.size())
	for index in range(1, count):
		var fade := _trail_fade(view, index)
		if fade <= 0.0:
			continue
		var a: Vector2 = view.trail_points[index - 1]
		var b: Vector2 = view.trail_points[index]
		_segment(canvas, glow, a + offset, b + offset, 20.0 * fade, Color(COLOR_HOT, 0.55 * pow(fade, 1.5) * alpha_scale))


func _draw_trail_wisps(canvas: CanvasItem, view: CastView, band: Texture2D, offset: Vector2) -> void:
	var count := mini(view.trail_points.size(), view.trail_times.size())
	for side in [-1.0, 1.0]:
		var previous := Vector2.ZERO
		for index in count:
			var fade := _trail_fade(view, index)
			var point: Vector2 = view.trail_points[index]
			var along := Vector2.UP
			if index > 0:
				along = point - Vector2(view.trail_points[index - 1])
			elif count > 1:
				along = Vector2(view.trail_points[1]) - point
			var perp := Vector2(-along.y, along.x).normalized() if along.length_squared() > 0.0001 else Vector2.RIGHT
			var age := view.elapsed - view.trail_times[index]
			var lateral := float(side) * (11.0 + 5.0 * sin(28.0 * age + float(side) * 1.7))
			var wisp := point + perp * lateral + offset
			if index > 0 and fade > 0.0:
				_segment(canvas, band, previous, wisp, 8.0 * (0.5 + 0.5 * fade), Color(COLOR_PAPER, 0.40 * fade))
			previous = wisp


func _trail_fade(view: CastView, index: int) -> float:
	var age := view.elapsed - view.trail_times[index]
	return clampf(1.0 - age / TRAIL_POINT_LIFE, 0.0, 1.0)


static func _forward(view: CastView) -> Vector2:
	return view.forward.normalized() if view.forward.length_squared() > 0.0001 else Vector2.UP


# ---------------------------------------------------------------- 그리기 도구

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
	for index in 4:
		_quad_colors[index] = color
	canvas.draw_primitive(_quad_points, _quad_colors, _quad_uvs, texture)
	last_draw_count += 1


# 두 점을 잇는 늘인 쿼드(끝에 폭만큼 여유를 둬 이어 붙인 마디가 둥글게 겹친다).
func _segment(canvas: CanvasItem, texture: Texture2D, a: Vector2, b: Vector2, width: float, color: Color) -> void:
	var delta := b - a
	var length := delta.length()
	_quad(canvas, texture, (a + b) * 0.5, Vector2(length + width, width), delta.angle() if length > 0.001 else 0.0, color)


# 호를 따라 늘인 텍스처 띠(삼각형 배열 한 번). u=1 이 머리(head_angle), u=0 이 꼬리(head_angle + span). span 은 부호가 있다.
# tail_radius_scale < 1 이면 꼬리 쪽 반지름이 그만큼 줄어 안으로 말린다(소용돌이 곡선).
func _arc_strip(
	canvas: CanvasItem, texture: Texture2D, center: Vector2, head_angle: float, span: float,
	radius: float, width: float, color: Color, segments: int, taper: bool, tail_radius_scale: float = 1.0
) -> void:
	if absf(span) <= 0.02 or width <= 0.5 or radius <= 0.5 or color.a <= 0.003:
		return
	for step in segments + 1:
		var k := float(step) / float(segments)
		var angle := head_angle + span * k
		var direction := Vector2(cos(angle), sin(angle))
		var u := 1.0 - k
		var half := width * 0.5
		if taper:
			# 붓 누름: 머리 쪽이 굵고(살짝 부푼다) 꼬리로 갈수록 마른 붓처럼 가늘어진다.
			half *= (0.40 + 0.60 * smoothstep(0.0, 0.55, u)) * (1.0 + 0.10 * smoothstep(0.70, 0.92, u))
		var ring := radius * lerpf(1.0, tail_radius_scale, k * k)
		_strip_points[step * 2] = center + direction * (ring + half)
		_strip_points[step * 2 + 1] = center + direction * maxf(0.0, ring - half)
		_strip_uvs[step * 2] = Vector2(u, 0.0)
		_strip_uvs[step * 2 + 1] = Vector2(u, 1.0)
		_strip_colors[step * 2] = color
		_strip_colors[step * 2 + 1] = color
	# count 인자는 삼각형 수다(정점 수가 아니다). 이 세그먼트 수 전용 인덱스 배열을 통째로 쓴다(-1).
	var indices: PackedInt32Array = _strip_index_cache[segments]
	RenderingServer.canvas_item_add_triangle_array(
		canvas.get_canvas_item(), indices, _strip_points, _strip_colors, _strip_uvs,
		_no_bones, _no_weights, texture.get_rid(), -1
	)
	last_draw_count += 1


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


# ---------------------------------------------------------------- 텍스처 굽기
# 부트 한 번. RGB 는 네이티브 fill 로 255, 픽셀마다 알파 바이트만 쓴다. 2차원 노이즈는 격자 값을 미리 뽑아 보간한다.

static func _blank(width: int, height: int) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(width * height * 4)
	data.fill(255)
	return data


static func _make_texture(width: int, height: int, data: PackedByteArray) -> ImageTexture:
	var image := Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, data)
	return ImageTexture.create_from_image(image)


static func _hash01(x: int, y: int, seed_value: int) -> float:
	var h := (x * 374761393 + y * 668265263 + seed_value * 1274126177) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return float(h & 0xFFFF) / 65535.0


static func _alpha_byte(alpha: float) -> int:
	return int(clampf(alpha * 255.0 + 0.5, 0.0, 255.0))


# 매끈한 1차원 값 노이즈(cells 칸, 0..1).
static func _noise_1d(count: int, cells: int, seed_value: int) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	values.resize(count)
	for index in count:
		var x := float(index) / float(maxi(1, count - 1)) * float(cells)
		var cell := int(floor(x))
		var t := x - float(cell)
		t = t * t * (3.0 - 2.0 * t)
		values[index] = lerpf(_hash01(cell, 0, seed_value), _hash01(cell + 1, 0, seed_value), t)
	return values


# 2차원 값 노이즈 격자((cols + 1) x (rows + 1) 꼭짓점).
static func _lattice(cols: int, rows: int, seed_value: int) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	values.resize((cols + 1) * (rows + 1))
	for y in rows + 1:
		for x in cols + 1:
			values[y * (cols + 1) + x] = _hash01(x, y, seed_value)
	return values


static func _lattice_at(values: PackedFloat32Array, cols: int, rows: int, u: float, v: float) -> float:
	var x := clampf(u, 0.0, 0.9999) * float(cols)
	var y := clampf(v, 0.0, 0.9999) * float(rows)
	var ix := int(x)
	var iy := int(y)
	var fx := x - float(ix)
	var fy := y - float(iy)
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var row := cols + 1
	var a := values[iy * row + ix]
	var b := values[iy * row + ix + 1]
	var c := values[(iy + 1) * row + ix]
	var d := values[(iy + 1) * row + ix + 1]
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


# 바람결 마른 붓: 머리(u=1)는 둥글게 먹(빛)이 고이고, 꼬리(u=0)로 갈수록 가늘어지며 결 사이가 비어 갈라진다.
static func _fill_wind_brush(data: PackedByteArray, width: int, height: int) -> void:
	var top_noise := _noise_1d(width, 7, NOISE_SEED + 1)
	var bottom_noise := _noise_1d(width, 9, NOISE_SEED + 2)
	var bristle := _noise_1d(height, 19, NOISE_SEED + 3)
	var dry_cols := 10
	var dry_rows := 22
	var dry := _lattice(dry_cols, dry_rows, NOISE_SEED + 4)
	for x in width:
		var u := float(x) / float(width - 1)
		var top := 0.16 + 0.10 * top_noise[x]
		var bottom := 0.84 - 0.10 * bottom_noise[x]
		var half := (bottom - top) * 0.5
		if u > 0.90:
			var k := (u - 0.90) / 0.10
			half *= sqrt(maxf(0.0, 1.0 - k * k))
		half *= 0.30 + 0.70 * smoothstep(0.0, 0.45, u)
		var middle := (top + bottom) * 0.5
		var threshold := lerpf(0.38, 0.97, smoothstep(0.05, 0.50, u))
		var load := smoothstep(0.0, 0.25, u) * (0.75 + 0.25 * smoothstep(0.0, 0.60, u))
		var inv_half := 1.0 / maxf(0.001, half)
		for y in height:
			var v := float(y) / float(height - 1)
			var dist := absf(v - middle) * inv_half
			var alpha := 0.0
			if dist < 1.0:
				var dry_value := _lattice_at(dry, dry_cols, dry_rows, u, v)
				alpha = (1.0 - smoothstep(0.70, 1.0, dist)) * (0.62 + 0.38 * bristle[y]) * load
				alpha *= 1.0 - smoothstep(threshold - 0.12, threshold, dry_value)
			data[(y * width + x) * 4 + 3] = _alpha_byte(alpha)


# 빛 띠: 가로로 고르고 세로로 부드럽게 퍼지며 양 끝이 사그라든다(파면 광대·공 획·꼬리 가닥).
static func _fill_band(data: PackedByteArray, width: int, height: int) -> void:
	for y in height:
		var v := (float(y) / float(height - 1) - 0.5) / 0.24
		var across := exp(-v * v)
		for x in width:
			var u := float(x) / float(width - 1)
			data[(y * width + x) * 4 + 3] = _alpha_byte(across * smoothstep(0.0, 0.22, u) * (1.0 - smoothstep(0.78, 1.0, u)))


# 흙먼지 한 덩이: 가장자리가 일렁이는 부드러운 뭉게(가운데가 차 있다).
static func _fill_dust(data: PackedByteArray, width: int, height: int) -> void:
	var rim := _noise_1d(96, 9, NOISE_SEED + 5)
	var grain_cells := 8
	var grain := _lattice(grain_cells, grain_cells, NOISE_SEED + 6)
	for y in height:
		for x in width:
			var p := Vector2(float(x) / float(width - 1) - 0.5, float(y) / float(height - 1) - 0.5) * 2.0
			var rim_index := clampi(int((atan2(p.y, p.x) + PI) / TAU * 95.0), 0, 95)
			var edge := 0.70 + 0.22 * rim[rim_index]
			var body := 1.0 - smoothstep(edge * 0.35, edge, p.length())
			var fine := _lattice_at(grain, grain_cells, grain_cells, float(x) / float(width - 1), float(y) / float(height - 1))
			data[(y * width + x) * 4 + 3] = _alpha_byte(pow(body, 1.3) * (0.70 + 0.30 * fine))


# 잎 한 장: 끝이 뾰족한 타원 + 밝은 잎맥 + 짧은 꼭지(u=0 쪽).
static func _fill_leaf(data: PackedByteArray, width: int, height: int) -> void:
	for x in width:
		var u := float(x) / float(width - 1)
		var body_u := clampf((u - 0.08) / 0.92, 0.0, 1.0)
		var half := 0.44 * pow(sin(PI * body_u), 0.75)
		var bend := 0.05 * sin(PI * body_u)
		for y in height:
			var v := float(y) / float(height - 1) - 0.5 - bend
			var alpha := 0.0
			if half > 0.0:
				alpha = 1.0 - smoothstep(half * 0.78, half, absf(v))
				alpha *= 1.0 - 0.38 * exp(-(v / 0.05) * (v / 0.05)) * smoothstep(0.10, 0.30, u) * (1.0 - smoothstep(0.85, 1.0, u))
			if u < 0.12:
				alpha = maxf(alpha, (1.0 - smoothstep(0.035, 0.07, absf(float(y) / float(height - 1) - 0.5))) * 0.90)
			data[(y * width + x) * 4 + 3] = _alpha_byte(alpha)


# 솔잎 두 가닥(V 자로 벌어진 가는 바늘).
static func _fill_needle(data: PackedByteArray, width: int, height: int) -> void:
	for x in width:
		var u := float(x) / float(width - 1)
		var spread := 0.30 * u
		var half := 0.10 * (1.0 - smoothstep(0.55, 1.0, u)) + 0.04
		for y in height:
			var v := float(y) / float(height - 1) - 0.5
			var a := 1.0 - smoothstep(half * 0.6, half, absf(v - spread * 0.5))
			var b := 1.0 - smoothstep(half * 0.6, half, absf(v + spread * 0.5))
			data[(y * width + x) * 4 + 3] = _alpha_byte(maxf(a, b) * smoothstep(0.0, 0.06, u) * (1.0 - smoothstep(0.92, 1.0, u)))

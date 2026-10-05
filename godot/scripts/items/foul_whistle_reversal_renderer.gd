extends RefCounted

# 반전결(foul_whistle) 발동 연출 "먹바람 되감기" (2026-10-05).
# 사용자 2026-10-05 "반전결의 재시작 무효! 이거 연출이 지금 너무 허접하지않냐": 사각형·원으로 그린 심판 + 얇은 고리 2개 +
# 기본 글꼴 "무효!" 와, 같은 순간에 겹쳐 뜨던 일반 "재시작!" 알림을 걷어 내고 무공 아이콘(먹 붓 원·주홍 되돌림 화살·
# 풍백의 입김이 공을 되밀어 냄)의 어휘로 다시 그린다.
#
# 박자(state.animation_frame, 60fps 프레임 단위. 시계는 이 하나다: GRT-007):
#   0~9    멈춤   전장이 먹빛 수묵으로 가라앉는다(화면 읽기 등급, 호스트 셰이더). 실점 자리에서 주홍·금빛이 공을 붙든다.
#   3~34   되감기 풍백의 입김(구름문)이 실점한 공을 시계 반대 방향 소용돌이로 되밀어 가운데로 데려온다. 먹 붓 획 세 줄이
#                 시계 반대로 돌며 그려지고, 바깥 획 머리에 주홍 되돌림 화살이 붙는다. 먹방울·금빛 티끌이 안으로 빨려 든다.
#   32~42  낙관   공이 가운데에 닿는 순간 주홍 낙관 "무효!" 가 찍힌다(먹방울 튐). 위에 무공 이름(반전결).
#   70     재시작 라운드 리셋 박자(RESET_FRAME, 런타임과 같은 값): 색이 가운데서부터 번져 돌아오고, 붓 획은 시계 방향으로
#                 풀리며 흩어지고, 금빛이 터진다. 낙관 아래 "재시작!".
#   112~132 여운  낙관·글자가 사라진다(TOTAL).
#
# 아트 방향(docs/art/art_direction.md §11): 붓·먹·영기·부적 어휘. 선으로 두른 닫힌 둘레 금지(열린 붓 획과 빛의 겹만),
# 네온 금지. 글자는 붓 글꼴 + CJK 폴백(Nanum 단독은 한자를 빈칸으로 그린다).
# 그리기는 게임 좌표(전장 클립 안, 호스트가 game_offset·render_scale 을 건다)와 화면 좌표(낙관·글자: 확대해도 글자가
# 흐려지지 않게 화면 픽셀 크기로 래스터)로 나뉜다. draw 는 굽기·로드·할당 없이 미리 만든 배열만 채워 제출한다.
# 텍스처 6장은 prewarm_textures() 가 부트에서 한 번 굽는다(결정적 해시 노이즈, 전역 RNG 소비 없음).

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const BRUSH_FONT_SOURCE: FontFile = preload("res://assets/fonts/NanumBrushScript-Regular.ttf")

const FRAME_RESET := 70.0
const FRAME_TOTAL := 132.0
const GRADE_IN_FRAMES := 9.0
const RESTORE_FRAMES := 18.0
const BALL_START := 3.0
const BALL_ARRIVE := 34.0
const STAMP_START := 32.0
const STAMP_SETTLE := 42.0
const FADE_START := 112.0

const PERK_ID := "foul_whistle"
const PERK_NAME_KO := "반전결"
const VOID_TEXT_KEY := "무효!"
const RESTART_TEXT_KEY := "재시작!"

const COLOR_INK := Color(0.075, 0.068, 0.092)
const COLOR_VERMILION := Color(0.74, 0.13, 0.09)
const COLOR_VERMILION_LIGHT := Color(1.0, 0.44, 0.24)
const COLOR_GOLD := Color(1.0, 0.80, 0.44)
const COLOR_PAPER := Color(0.97, 0.92, 0.80)
const COLOR_WIND := Color(0.88, 0.97, 0.93)
const COLOR_JADE := Color(0.58, 0.92, 0.84)

# 먹 붓 획(시계 반대 = 화면에서 각도가 줄어드는 쪽). 반지름·폭은 게임 좌표, 속도 rad/s, 지연은 프레임.
const STROKE_RADIUS := [150.0, 198.0, 244.0]
const STROKE_WIDTH := [30.0, 40.0, 27.0]
const STROKE_SPAN := [3.6, 2.9, 4.1]
const STROKE_SPEED := [-2.1, -1.5, -2.7]
const STROKE_PHASE := [0.6, 2.9, 4.7]
const STROKE_DELAY := [5.0, 8.0, 3.0]
const STROKE_SEGMENTS := 36
const STROKE_SEGMENTS_LOD := 20
const ARROW_STROKE := 2
const ARROW_SPAN_RATIO := 0.30
# 풀릴 때(재시작) 시계 방향으로 이만큼 빠르게 돈다.
const UNWIND_SPEED_RATIO := 1.4

const BALL_TURNS := 0.85
const BALL_TAIL_COUNT := 18
const UNWIND_SPRAY_PER_STROKE := 7
const WIND_CURL_COUNT := 4
const INK_DROP_COUNT := 16
const GOLD_MOTE_COUNT := 18
const RESTART_MOTE_COUNT := 24
const BREACH_SPLASH_COUNT := 8
const SEAL_SPLASH_COUNT := 10
# 공 몸통 크기(게임 좌표): 본 공(energy_ball_renderer 반지름 약 26.6)과 같은 덩치로 읽히게.
const BALL_CORE_RADIUS := 24.0

# 낙관·글자(게임 좌표 치수. 화면 픽셀로 바꿔 래스터한다).
const SEAL_OFFSET_Y := -8.0
const SEAL_HEIGHT := 128.0
const SEAL_MIN_WIDTH := 196.0
const SEAL_PADDING_X := 24.0
const SEAL_TEXT_SIZE := 80.0
const SEAL_TILT := -0.06
const CAPTION_TEXT_SIZE := 42.0
const RESTART_TEXT_SIZE := 54.0
const CAPTION_GAP := 30.0
const RESTART_GAP := 52.0
const TEXT_MAX_WIDTH := 520.0

const TEXTURE_KEYS := ["brush", "band", "cloud", "drop", "seal", "arrow"]
const BRUSH_W := 256
const BRUSH_H := 64
const BAND_W := 64
const BAND_H := 32
const CLOUD_SIZE := 96
const DROP_SIZE := 48
const SEAL_W := 256
const SEAL_H := 168
const ARROW_SIZE := 64
const NOISE_SEED := 20261005

static var _textures: Dictionary = {}
static var _brush_font: Font = null
static var _last_bake_usec := 0

var last_draw_count := 0
var _quad_points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _quad_colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _quad_uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
var _strip_points := PackedVector2Array()
var _strip_colors := PackedColorArray()
var _strip_uvs := PackedVector2Array()
var _strip_indices := PackedInt32Array()
var _strip_index_cache: Dictionary = {}


func _init() -> void:
	_strip_points.resize((STROKE_SEGMENTS + 1) * 2)
	_strip_colors.resize((STROKE_SEGMENTS + 1) * 2)
	_strip_uvs.resize((STROKE_SEGMENTS + 1) * 2)
	for segments in [STROKE_SEGMENTS, STROKE_SEGMENTS_LOD]:
		_strip_index_cache[segments] = _build_strip_indices(segments)


# ---------------------------------------------------------------- 부트 프리웜

static func prewarm_textures() -> void:
	if is_prewarmed():
		return
	var started := Time.get_ticks_usec()
	var data := _blank(BRUSH_W, BRUSH_H)
	_fill_brush(data, BRUSH_W, BRUSH_H)
	_textures["brush"] = _make_texture(BRUSH_W, BRUSH_H, data)
	data = _blank(BAND_W, BAND_H)
	_fill_band(data, BAND_W, BAND_H)
	_textures["band"] = _make_texture(BAND_W, BAND_H, data)
	data = _blank(CLOUD_SIZE, CLOUD_SIZE)
	_fill_cloud(data, CLOUD_SIZE, CLOUD_SIZE)
	_textures["cloud"] = _make_texture(CLOUD_SIZE, CLOUD_SIZE, data)
	data = _blank(DROP_SIZE, DROP_SIZE)
	_fill_drop(data, DROP_SIZE, DROP_SIZE)
	_textures["drop"] = _make_texture(DROP_SIZE, DROP_SIZE, data)
	data = _blank(SEAL_W, SEAL_H)
	_fill_seal(data, SEAL_W, SEAL_H)
	_textures["seal"] = _make_texture(SEAL_W, SEAL_H, data)
	data = _blank(ARROW_SIZE, ARROW_SIZE)
	_fill_arrow(data, ARROW_SIZE, ARROW_SIZE)
	_textures["arrow"] = _make_texture(ARROW_SIZE, ARROW_SIZE, data)
	get_brush_font()
	_last_bake_usec = Time.get_ticks_usec() - started


static func is_prewarmed() -> bool:
	for key in TEXTURE_KEYS:
		if not _textures.has(key) or _textures[key] == null:
			return false
	return _brush_font != null


static func get_texture(key: String) -> Texture2D:
	return _textures.get(key, null) as Texture2D


static func get_last_bake_usec() -> int:
	return _last_bake_usec


static func reset_for_test() -> void:
	_textures.clear()
	_brush_font = null
	_last_bake_usec = 0


# 붓 글꼴 + 폴백(한자·가나·키릴은 기본 폴백 체인이 그린다). 프리웜에서만 만든다.
static func get_brush_font() -> Font:
	if _brush_font != null:
		return _brush_font
	if BRUSH_FONT_SOURCE != null:
		var brush := BRUSH_FONT_SOURCE.duplicate() as FontFile
		if brush != null:
			brush.fallbacks = [ThemeDB.fallback_font]
			_brush_font = brush
	if _brush_font == null:
		_brush_font = ThemeDB.fallback_font
	return _brush_font


static func peek_brush_font() -> Font:
	return _brush_font


# 발동마다 한 번(호스트 활성화 때): 현재 언어의 글자.
static func resolve_texts() -> Dictionary:
	return {
		"void": LanguageSettings.translate_text(VOID_TEXT_KEY),
		"caption": LanguageSettings.localize_perk_name(PERK_ID, PERK_NAME_KO),
		"restart": LanguageSettings.translate_text(RESTART_TEXT_KEY),
	}


# ---------------------------------------------------------------- 박자(순수 함수, 씰이 직접 읽는다)

static func window(frame: float, from_frame: float, to_frame: float) -> float:
	return clampf((frame - from_frame) / maxf(0.001, to_frame - from_frame), 0.0, 1.0)


static func ease_out_cubic(t: float) -> float:
	var k := 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - k * k * k


static func ease_in_out(t: float) -> float:
	var k := clampf(t, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


static func ease_out_back(t: float) -> float:
	var k := clampf(t, 0.0, 1.0) - 1.0
	return 1.0 + 2.70158 * k * k * k + 1.70158 * k * k


# 수묵 등급 양(0..1): 빠르게 가라앉고, 재시작 뒤에는 복원 파동이 가운데서부터 걷어 낸다.
static func grade_amount(frame: float) -> float:
	if frame >= FRAME_RESET + RESTORE_FRAMES:
		return 0.0
	return ease_out_cubic(window(frame, 0.0, GRADE_IN_FRAMES))


# 색 복원 파동 진행(0..1): 재시작 박자부터 RESTORE_FRAMES 동안.
static func restore_progress(frame: float) -> float:
	return ease_in_out(window(frame, FRAME_RESET, FRAME_RESET + RESTORE_FRAMES))


# 전장 비틀림(라디안, 양수 = 화면에서 시계 반대로 감겨 보인다). 복원 전에 0 으로 돌아온다.
static func swirl_amount(frame: float) -> float:
	return 0.15 * ease_in_out(window(frame, 2.0, 26.0)) * (1.0 - ease_in_out(window(frame, 52.0, 68.0)))


static func fade_out(frame: float) -> float:
	return 1.0 - ease_in_out(window(frame, FADE_START, FRAME_TOTAL))


static func ball_progress(frame: float) -> float:
	return ease_in_out(window(frame, BALL_START, BALL_ARRIVE))


static func ball_alpha(frame: float) -> float:
	return window(frame, 1.0, 5.0) * (1.0 - window(frame, BALL_ARRIVE - 1.0, BALL_ARRIVE + 3.0))


# 실점한 공이 시계 반대 소용돌이로 가운데에 감겨 든다. 시작은 정확히 실점 자리, 끝은 정확히 가운데.
static func ball_position(frame: float, origin: Vector2, center: Vector2) -> Vector2:
	return spiral_point(ball_progress(frame), origin, center)


static func spiral_point(progress: float, origin: Vector2, center: Vector2) -> Vector2:
	var s := clampf(progress, 0.0, 1.0)
	var offset := origin - center
	var radius0 := offset.length()
	if radius0 <= 0.001:
		return center
	var angle0 := offset.angle()
	var angle := angle0 - BALL_TURNS * TAU * s
	var radius := radius0 * pow(1.0 - s, 1.25)
	# 반경은 전장 안(가운데 기준 가로 center.x - 40, 세로 ±330)으로 눌러 둔다. 출발 직후에는 실점 자리에서 부드럽게 떠오른다
	# (실점 자리와 눌린 소용돌이 점이 둘 다 전장 안이라 그 사이 보간도 전장 안이다).
	var horizontal_limit := minf(1.0, maxf(1.0, center.x - 40.0) / radius0)
	var vertical_limit := minf(1.0, 330.0 / radius0)
	var spiral := center + Vector2(cos(angle) * radius * horizontal_limit, sin(angle) * radius * vertical_limit)
	return origin.lerp(spiral, ease_in_out(clampf(s / 0.22, 0.0, 1.0)))


static func stroke_head_angle(index: int, frame: float) -> float:
	var phase: float = STROKE_PHASE[index]
	var speed: float = STROKE_SPEED[index]
	var seconds := frame / 60.0
	var reset_seconds := FRAME_RESET / 60.0
	if frame <= FRAME_RESET:
		return phase + speed * seconds
	return phase + speed * reset_seconds - speed * UNWIND_SPEED_RATIO * (seconds - reset_seconds)


static func stroke_span(index: int, frame: float) -> float:
	var delay: float = STROKE_DELAY[index]
	return float(STROKE_SPAN[index]) * ease_out_cubic(window(frame, delay, delay + 22.0))


static func stamp_impact(frame: float) -> float:
	return window(frame, STAMP_START - 2.0, STAMP_START + 2.0) * (1.0 - window(frame, STAMP_START + 2.0, STAMP_START + 14.0))


static func unwind(frame: float) -> float:
	return ease_in_out(window(frame, FRAME_RESET, FRAME_RESET + 20.0))


static func stroke_radius(index: int, frame: float) -> float:
	return float(STROKE_RADIUS[index]) * (1.0 - 0.06 * stamp_impact(frame)) * (1.0 + 0.32 * unwind(frame))


static func stroke_width(index: int, frame: float) -> float:
	return float(STROKE_WIDTH[index]) * (0.86 + 0.14 * stamp_impact(frame)) * (1.0 - 0.15 * unwind(frame))


static func stroke_alpha(index: int, frame: float) -> float:
	var delay: float = STROKE_DELAY[index]
	var fade := 1.0 - ease_out_cubic(window(frame, FRAME_RESET, FRAME_RESET + 13.0))
	return window(frame, delay, delay + 6.0) * (1.0 - 0.28 * window(frame, 44.0, FRAME_RESET)) * fade


static func seal_alpha(frame: float) -> float:
	return window(frame, STAMP_START, STAMP_START + 3.0) * fade_out(frame)


static func seal_scale(frame: float) -> float:
	return lerpf(1.55, 1.0, ease_out_back(window(frame, STAMP_START, STAMP_SETTLE)))


static func seal_rotation(frame: float) -> float:
	return SEAL_TILT + 0.10 * (1.0 - ease_out_cubic(window(frame, STAMP_START, STAMP_SETTLE)))


static func caption_alpha(frame: float) -> float:
	return window(frame, STAMP_START + 4.0, STAMP_START + 12.0) * fade_out(frame)


static func restart_text_alpha(frame: float) -> float:
	return window(frame, FRAME_RESET, FRAME_RESET + 8.0) * fade_out(frame)


static func restart_flash(frame: float) -> float:
	var t := window(frame, FRAME_RESET, FRAME_RESET + 14.0)
	return (1.0 - t) * (1.0 - t) * window(frame, FRAME_RESET - 1.0, FRAME_RESET + 1.0)


static func breach_flash(frame: float) -> float:
	var t := window(frame, 0.0, 14.0)
	return (1.0 - t) * (1.0 - t)


# ---------------------------------------------------------------- 그리기: 게임 좌표 레이어 (전장 클립 안)

# 아래 빛(가산): 실점 자리의 붙듦, 붓 획 아래 광대, 공의 후광, 낙관 뒤 금빛, 재시작 금빛 터짐.
func draw_glow_layer(canvas: CanvasItem, frame: float, origin: Vector2, center: Vector2, quality: float) -> int:
	last_draw_count = 0
	var glow := ImpactFlareTextureCache.peek_glow_texture()
	if canvas == null or glow == null:
		return 0
	var catch_flash := breach_flash(frame)
	if catch_flash > 0.01:
		_quad(canvas, glow, origin, Vector2.ONE * 300.0, 0.0, Color(COLOR_VERMILION_LIGHT, 0.85 * catch_flash))
		_quad(canvas, glow, origin, Vector2.ONE * 150.0, 0.0, Color(COLOR_GOLD, 0.95 * catch_flash))
	for index in STROKE_RADIUS.size():
		var alpha := stroke_alpha(index, frame)
		if alpha <= 0.01:
			continue
		var head := stroke_head_angle(index, frame)
		var head_point := center + Vector2(cos(head), sin(head)) * stroke_radius(index, frame)
		_quad(canvas, glow, head_point, Vector2.ONE * stroke_width(index, frame) * 3.4, 0.0,
			Color(COLOR_GOLD, 0.22 * alpha))
	var ball_a := ball_alpha(frame)
	if ball_a > 0.01:
		var ball := ball_position(frame, origin, center)
		for step in 6:
			var k := float(step + 1) / 6.0
			var trail := ball_position(frame - k * 10.0, origin, center)
			_quad(canvas, glow, trail, Vector2.ONE * (150.0 - 70.0 * k), 0.0,
				Color(COLOR_VERMILION_LIGHT, 0.30 * (1.0 - k) * ball_a))
		_quad(canvas, glow, ball, Vector2.ONE * 230.0, 0.0, Color(COLOR_VERMILION_LIGHT, 0.55 * ball_a))
		_quad(canvas, glow, ball, Vector2.ONE * 118.0, 0.0, Color(COLOR_GOLD, 0.75 * ball_a))
	var seal_a := seal_alpha(frame)
	if seal_a > 0.01:
		var seal_center := center + Vector2(0.0, SEAL_OFFSET_Y)
		var hold := 0.16 + 0.05 * sin(frame * 0.21)
		_quad(canvas, glow, seal_center, Vector2(560.0, 420.0), 0.0,
			Color(COLOR_GOLD, (hold + 0.55 * stamp_impact(frame)) * seal_a))
	var burst := 1.0 - window(frame, FRAME_RESET, FRAME_RESET + 26.0)
	if frame >= FRAME_RESET and burst > 0.01:
		var reach := ease_out_cubic(window(frame, FRAME_RESET, FRAME_RESET + 26.0))
		_quad(canvas, glow, center, Vector2.ONE * (300.0 + 820.0 * reach), 0.0, Color(COLOR_GOLD, 0.70 * pow(burst, 1.5)))
		_quad(canvas, glow, center, Vector2.ONE * (180.0 + 300.0 * reach), 0.0, Color(1.0, 0.97, 0.88, 0.80 * pow(burst, 2.0)))
	return last_draw_count


# 먹(혼합): 실점 자리 먹 튐, 붓 획 셋, 주홍 되돌림 화살, 풍백의 입김(구름문), 공의 먹 꼬리, 빨려 드는 먹방울, 낙관 튐.
func draw_ink_layer(canvas: CanvasItem, frame: float, origin: Vector2, center: Vector2, quality: float) -> int:
	last_draw_count = 0
	var brush := get_texture("brush")
	var drop := get_texture("drop")
	var cloud := get_texture("cloud")
	var arrow := get_texture("arrow")
	if canvas == null or brush == null or drop == null or cloud == null or arrow == null:
		return 0
	var lod := quality < 0.75
	# 0) 실점 자리 먹 튐: 공이 붙들리는 순간 가운데 쪽으로 튀는 먹방울(열린 점, 둘레 고리 아님).
	var splash_t := window(frame, 0.0, 16.0)
	if splash_t < 1.0:
		var inward := (center - origin).normalized() if origin.distance_to(center) > 1.0 else Vector2.UP
		var splash_count := (BREACH_SPLASH_COUNT >> 1) if lod else BREACH_SPLASH_COUNT
		for index in splash_count:
			var h1 := _hash01(index, 11, NOISE_SEED)
			var h2 := _hash01(index, 12, NOISE_SEED)
			var direction := inward.rotated((h1 - 0.5) * 2.4)
			var distance := (26.0 + 70.0 * h2) * ease_out_cubic(splash_t)
			var size := (10.0 + 9.0 * h2) * (1.0 - 0.45 * splash_t)
			_quad(canvas, drop, origin + direction * distance, Vector2.ONE * size, h1 * TAU,
				Color(COLOR_INK, 0.82 * (1.0 - splash_t)))
	# 1) 붓 획 셋(먹): 시계 반대로 돌며 그려지고(머리는 굵고 꼬리는 마른 붓으로 가늘다), 아래에 먹 번짐이 깔린다.
	#    재시작에는 시계 방향으로 풀리며 굵기를 지닌 채 옅어지고 먹 보라가 바깥으로 흩어진다.
	var band := get_texture("band")
	for index in STROKE_RADIUS.size():
		var alpha := stroke_alpha(index, frame)
		if alpha <= 0.01:
			continue
		var head := stroke_head_angle(index, frame)
		var span := stroke_span(index, frame)
		var radius := stroke_radius(index, frame)
		var width := stroke_width(index, frame)
		if band != null:
			_draw_arc_strip(canvas, band, center, head, span, radius, width * 2.4, Color(COLOR_INK, 0.16 * alpha), quality, true)
		_draw_arc_strip(canvas, brush, center, head, span, radius, width, Color(COLOR_INK, 0.88 * alpha), quality, true)
	var spray_t := window(frame, FRAME_RESET, FRAME_RESET + 22.0)
	if frame >= FRAME_RESET and spray_t < 1.0:
		var spray_count := (UNWIND_SPRAY_PER_STROKE >> 1) + 1 if lod else UNWIND_SPRAY_PER_STROKE
		for index in STROKE_RADIUS.size():
			var head := stroke_head_angle(index, FRAME_RESET)
			var span := float(STROKE_SPAN[index])
			for step in spray_count:
				var h1 := _hash01(index * 31 + step, 61, NOISE_SEED)
				var h2 := _hash01(index * 31 + step, 62, NOISE_SEED)
				var angle := head + span * (float(step) + 0.5 * h1) / float(spray_count) - 0.9 * ease_out_cubic(spray_t) * (-1.0 if float(STROKE_SPEED[index]) < 0.0 else 1.0)
				var radius := float(STROKE_RADIUS[index]) * (1.0 + 0.30 * ease_out_cubic(spray_t)) + (30.0 + 70.0 * h2) * ease_out_cubic(spray_t)
				var size := (9.0 + 12.0 * h2) * (1.0 - 0.5 * spray_t)
				_quad(canvas, drop, center + Vector2(cos(angle), sin(angle)) * radius, Vector2.ONE * size, h1 * TAU,
					Color(COLOR_INK, 0.75 * (1.0 - spray_t)))
	# 2) 주홍 되돌림 화살: 바깥 획 머리 쪽 한 토막 + 화살촉(아이콘의 붉은 화살).
	var arrow_alpha := stroke_alpha(ARROW_STROKE, frame) * (1.0 - window(frame, FRAME_RESET, FRAME_RESET + 6.0))
	if arrow_alpha > 0.01:
		var head := stroke_head_angle(ARROW_STROKE, frame)
		var span := stroke_span(ARROW_STROKE, frame) * ARROW_SPAN_RATIO
		var radius := stroke_radius(ARROW_STROKE, frame)
		var width := stroke_width(ARROW_STROKE, frame)
		_draw_arc_strip(canvas, brush, center, head, span, radius, width * 0.70,
			Color(COLOR_VERMILION, 0.94 * arrow_alpha), quality, true)
		var tip_angle := head - 0.05
		var tip := center + Vector2(cos(tip_angle), sin(tip_angle)) * radius
		# 시계 반대(각도 감소)로 나아가는 접선.
		var heading := Vector2(sin(tip_angle), -cos(tip_angle))
		# 화살촉 = 붓 두 획(획과 같은 마른 붓 결). 머리(젖은 쪽, u=1)가 촉 끝에 모인다.
		var tip_point := tip + heading * width * 0.35
		var barb_length := width * 2.1
		var barb_width := width * 0.82
		for side in [-1.0, 1.0]:
			var back := (-heading).rotated(0.62 * float(side))
			_quad(canvas, brush, tip_point + back * barb_length * 0.5, Vector2(barb_length, barb_width), (-back).angle(),
				Color(COLOR_VERMILION, 0.95 * arrow_alpha))
		_quad(canvas, arrow, tip_point - heading * width * 0.15, Vector2(width * 1.5, width * 1.3), heading.angle(),
			Color(COLOR_VERMILION, 0.80 * arrow_alpha))
	# 3) 풍백의 입김: 실점 자리에서 구름문 한 송이가 피어나 흩어지고, 마른 붓 바람결(한지빛)이 공 뒤를 따라 소용돌이를 탄다.
	var puff_t := window(frame, 0.0, 22.0)
	if puff_t < 1.0:
		var puff_lift := (center - origin).normalized() * 40.0 * ease_out_cubic(puff_t) if origin.distance_to(center) > 1.0 else Vector2.ZERO
		_quad(canvas, cloud, origin + puff_lift, Vector2.ONE * (130.0 + 80.0 * ease_out_cubic(puff_t)), -0.8 - frame * 0.05,
			Color(COLOR_WIND, 0.90 * window(frame, 0.0, 3.0) * (1.0 - ease_in_out(puff_t))))
	var ribbon_count := (WIND_CURL_COUNT >> 1) + 1 if lod else WIND_CURL_COUNT + 1
	for index in ribbon_count:
		var lag := 2.0 + 3.0 * float(index)
		var local := frame - lag
		var alpha := window(local, BALL_START, BALL_START + 5.0) * (1.0 - window(local, BALL_ARRIVE - 10.0, BALL_ARRIVE + 4.0))
		if alpha <= 0.01:
			continue
		var pos := ball_position(local, origin, center)
		var offset := pos - center
		if offset.length() < 24.0:
			continue
		var side := 1.0 if index % 2 == 0 else -1.0
		var radius := offset.length() + side * (14.0 + 9.0 * float(index))
		var head := offset.angle() + 0.10
		var span := clampf((150.0 + 34.0 * float(index % 3)) / maxf(60.0, radius), 0.35, 1.25)
		_draw_arc_strip(canvas, brush, center, head, span, radius, 15.0 + 4.0 * float(index % 3),
			Color(COLOR_WIND, 0.58 * alpha), quality, true)
	# 4) 공의 먹 꼬리: 지나온 소용돌이 자리에 먹방울이 줄지어 옅어진다.
	var ball_a := ball_alpha(frame)
	if ball_a > 0.01:
		var tail_count := (BALL_TAIL_COUNT >> 1) if lod else BALL_TAIL_COUNT
		for index in range(tail_count, 0, -1):
			var k := float(index) / float(tail_count)
			var tail_frame := frame - k * 13.0
			var pos := ball_position(tail_frame, origin, center)
			var size := BALL_CORE_RADIUS * 2.3 * (1.0 - 0.70 * k)
			_quad(canvas, drop, pos, Vector2.ONE * size, k * 3.1, Color(COLOR_INK, 0.70 * (1.0 - k) * ball_a))
		var ball := ball_position(frame, origin, center)
		_quad(canvas, drop, ball, Vector2.ONE * BALL_CORE_RADIUS * 2.6, frame * 0.12, Color(COLOR_INK, 0.55 * ball_a))
	# 5) 빨려 드는 먹방울.
	var drop_count := (INK_DROP_COUNT >> 1) if lod else INK_DROP_COUNT
	for index in drop_count:
		var h1 := _hash01(index, 21, NOISE_SEED)
		var h2 := _hash01(index, 22, NOISE_SEED)
		var h3 := _hash01(index, 23, NOISE_SEED)
		var h4 := _hash01(index, 24, NOISE_SEED)
		var birth := 4.0 + 28.0 * h1
		var life := 26.0 + 12.0 * h2
		var t := (frame - birth) / life
		if t <= 0.0 or t >= 1.0:
			continue
		var angle := TAU * h3 - 2.4 * t
		var radius := (210.0 + 130.0 * h4) * (1.0 - 0.80 * t * t)
		var pos := center + Vector2(cos(angle), sin(angle) * 0.86) * radius
		var size := (8.0 + 9.0 * h2) * (1.0 - 0.5 * t)
		var alpha := window(t, 0.0, 0.18) * (1.0 - window(t, 0.70, 1.0))
		_quad(canvas, drop, pos, Vector2.ONE * size, h1 * TAU, Color(COLOR_INK, 0.80 * alpha))
	# 6) 낙관이 찍히는 순간 먹방울이 바깥으로 튄다.
	var seal_t := window(frame, STAMP_START + 1.0, STAMP_START + 18.0)
	if frame >= STAMP_START + 1.0 and seal_t < 1.0:
		var seal_center := center + Vector2(0.0, SEAL_OFFSET_Y)
		var seal_count := (SEAL_SPLASH_COUNT >> 1) if lod else SEAL_SPLASH_COUNT
		for index in seal_count:
			var h1 := _hash01(index, 31, NOISE_SEED)
			var h2 := _hash01(index, 32, NOISE_SEED)
			var direction := Vector2.RIGHT.rotated(TAU * (float(index) + 0.5 * h1) / float(seal_count))
			var start := Vector2(direction.x * 120.0, direction.y * 78.0)
			var distance := (30.0 + 80.0 * h2) * ease_out_cubic(seal_t)
			var size := (7.0 + 10.0 * h2) * (1.0 - 0.4 * seal_t)
			_quad(canvas, drop, seal_center + start + direction * distance, Vector2.ONE * size, h2 * TAU,
				Color(COLOR_INK, 0.78 * (1.0 - seal_t)))
	return last_draw_count


# 위 빛(가산): 공의 심지, 빨려 드는 금빛 티끌, 화살촉 반짝임, 재시작에 바깥으로 흩어지는 금빛.
func draw_spark_layer(canvas: CanvasItem, frame: float, origin: Vector2, center: Vector2, quality: float) -> int:
	last_draw_count = 0
	var glow := ImpactFlareTextureCache.peek_glow_texture()
	var sparkle := ImpactFlareTextureCache.peek_sparkle_texture()
	if canvas == null or glow == null or sparkle == null:
		return 0
	var lod := quality < 0.75
	var ball_a := ball_alpha(frame)
	if ball_a > 0.01:
		var ball := ball_position(frame, origin, center)
		_quad(canvas, glow, ball, Vector2.ONE * BALL_CORE_RADIUS * 2.6, 0.0, Color(1.0, 0.98, 0.92, 0.95 * ball_a))
		_quad(canvas, glow, ball, Vector2.ONE * BALL_CORE_RADIUS * 1.3, 0.0, Color(1.0, 1.0, 1.0, 0.90 * ball_a))
	var mote_count := (GOLD_MOTE_COUNT >> 1) if lod else GOLD_MOTE_COUNT
	for index in mote_count:
		var h1 := _hash01(index, 41, NOISE_SEED)
		var h2 := _hash01(index, 42, NOISE_SEED)
		var h3 := _hash01(index, 43, NOISE_SEED)
		var birth := 6.0 + 40.0 * h1
		var life := 24.0 + 12.0 * h2
		var t := (frame - birth) / life
		if t <= 0.0 or t >= 1.0 or frame > FRAME_RESET:
			continue
		var angle := TAU * h3 - 2.9 * t
		var radius := (250.0 + 60.0 * h2) * (1.0 - 0.85 * t)
		var pos := center + Vector2(cos(angle), sin(angle) * 0.86) * radius
		var alpha := window(t, 0.0, 0.2) * (1.0 - window(t, 0.75, 1.0))
		_quad(canvas, sparkle, pos, Vector2.ONE * (12.0 + 10.0 * h1), angle, Color(COLOR_GOLD, 0.85 * alpha))
	var arrow_alpha := stroke_alpha(ARROW_STROKE, frame) * (1.0 - window(frame, FRAME_RESET, FRAME_RESET + 6.0))
	if arrow_alpha > 0.01:
		var tip_angle := stroke_head_angle(ARROW_STROKE, frame) - 0.05
		var tip := center + Vector2(cos(tip_angle), sin(tip_angle)) * stroke_radius(ARROW_STROKE, frame)
		var glint := 0.55 + 0.45 * sin(frame * 0.35)
		_quad(canvas, sparkle, tip, Vector2.ONE * 46.0, frame * 0.05, Color(COLOR_VERMILION_LIGHT, 0.70 * glint * arrow_alpha))
	if frame >= FRAME_RESET:
		var restart_count := (RESTART_MOTE_COUNT >> 1) if lod else RESTART_MOTE_COUNT
		for index in restart_count:
			var h1 := _hash01(index, 51, NOISE_SEED)
			var h2 := _hash01(index, 52, NOISE_SEED)
			var t := window(frame, FRAME_RESET, FRAME_RESET + 22.0 + 12.0 * h1)
			if t >= 1.0:
				continue
			var angle := TAU * (float(index) + 0.6 * h2) / float(restart_count)
			var radius := 34.0 + (300.0 + 160.0 * h1) * ease_out_cubic(t)
			var pos := center + Vector2(cos(angle), sin(angle) * 0.82) * radius
			_quad(canvas, sparkle, pos, Vector2.ONE * (20.0 - 10.0 * t), angle, Color(COLOR_GOLD, 0.95 * (1.0 - t)))
	return last_draw_count


# ---------------------------------------------------------------- 그리기: 화면 좌표 레이어 (낙관·글자)

# layout: center_screen(가운데의 화면 좌표, 셰이크 포함), render_scale. texts/sizes 는 호스트가 활성화 때 캐시한다.
func draw_seal_layer(canvas: CanvasItem, frame: float, layout: Dictionary, texts: Dictionary) -> int:
	last_draw_count = 0
	var seal := get_texture("seal")
	var font := peek_brush_font()
	if canvas == null or seal == null or font == null:
		return 0
	var render_scale: float = maxf(0.01, float(layout.get("render_scale", 1.0)))
	var seal_center: Vector2 = Vector2(layout.get("center_screen", Vector2.ZERO)) + Vector2(0.0, SEAL_OFFSET_Y * render_scale)
	var seal_a := seal_alpha(frame)
	if seal_a > 0.01:
		var void_text := str(texts.get("void", ""))
		var text_size := font_size_px(SEAL_TEXT_SIZE, render_scale)
		var text_width := font.get_string_size(void_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size).x
		var max_text := (TEXT_MAX_WIDTH - 2.0 * SEAL_PADDING_X) * render_scale
		if text_width > max_text and text_width > 0.0:
			text_size = maxi(8, int(floor(float(text_size) * max_text / text_width)))
			text_width = font.get_string_size(void_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size).x
		var seal_size := Vector2(maxf(SEAL_MIN_WIDTH * render_scale, text_width + 2.0 * SEAL_PADDING_X * render_scale),
			SEAL_HEIGHT * render_scale)
		canvas.draw_set_transform(seal_center, seal_rotation(frame), Vector2.ONE * seal_scale(frame))
		canvas.draw_texture_rect(seal, Rect2(-seal_size * 0.5, seal_size), false, Color(COLOR_VERMILION, 0.97 * seal_a))
		last_draw_count += 1
		var ascent := font.get_ascent(text_size)
		var descent := font.get_descent(text_size)
		var baseline := Vector2(-text_width * 0.5, (ascent - descent) * 0.5)
		# 백문인: 인주 바탕에 종이빛 글자. 붓 글꼴이 가늘어 같은 색 외곽선으로 획을 굵힌다.
		var weight := maxi(2, int(round(float(text_size) * 0.045)))
		canvas.draw_string_outline(font, baseline + Vector2(1.5, 2.0) * render_scale, void_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0,
			text_size, weight, Color(0.32, 0.03, 0.02, 0.50 * seal_a))
		canvas.draw_string_outline(font, baseline, void_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size, weight, Color(COLOR_PAPER, seal_a))
		canvas.draw_string(font, baseline, void_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size, Color(COLOR_PAPER, seal_a))
		last_draw_count += 3
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var caption_a := caption_alpha(frame)
	if caption_a > 0.01:
		var top := seal_center.y - SEAL_HEIGHT * 0.5 * render_scale - CAPTION_GAP * render_scale
		last_draw_count += _draw_outlined_text(canvas, font, str(texts.get("caption", "")), Vector2(seal_center.x, top),
			font_size_px(CAPTION_TEXT_SIZE, render_scale), Color(COLOR_PAPER, caption_a), caption_a, render_scale)
	var restart_a := restart_text_alpha(frame)
	if restart_a > 0.01:
		var rise := 10.0 * (1.0 - ease_out_cubic(window(frame, FRAME_RESET, FRAME_RESET + 10.0)))
		var y := seal_center.y + SEAL_HEIGHT * 0.5 * render_scale + (RESTART_GAP + rise) * render_scale
		last_draw_count += _draw_outlined_text(canvas, font, str(texts.get("restart", "")), Vector2(seal_center.x, y),
			font_size_px(RESTART_TEXT_SIZE, render_scale), Color(COLOR_GOLD.lerp(COLOR_PAPER, 0.35), restart_a), restart_a, render_scale)
	return last_draw_count


# 낙관 위 가산 빛: 재시작 박자에 낙관이 금빛으로 한 번 달아오른다.
func draw_seal_glow_layer(canvas: CanvasItem, frame: float, layout: Dictionary) -> int:
	last_draw_count = 0
	var glow := ImpactFlareTextureCache.peek_glow_texture()
	if canvas == null or glow == null:
		return 0
	var flash := restart_flash(frame) + 0.65 * stamp_impact(frame)
	if flash <= 0.01:
		return 0
	var render_scale: float = maxf(0.01, float(layout.get("render_scale", 1.0)))
	var seal_center: Vector2 = Vector2(layout.get("center_screen", Vector2.ZERO)) + Vector2(0.0, SEAL_OFFSET_Y * render_scale)
	_quad(canvas, glow, seal_center, Vector2(420.0, 300.0) * render_scale, 0.0, Color(1.0, 0.92, 0.72, 0.75 * minf(1.0, flash)))
	return last_draw_count


static func font_size_px(game_size: float, render_scale: float) -> int:
	return maxi(8, int(round(game_size * render_scale)))


func _draw_outlined_text(
	canvas: CanvasItem, font: Font, text: String, center: Vector2, size: int, color: Color, alpha: float, render_scale: float
) -> int:
	if text == "":
		return 0
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
	var max_width := TEXT_MAX_WIDTH * render_scale
	if width > max_width and width > 0.0:
		size = maxi(8, int(floor(float(size) * max_width / width)))
		width = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
	var baseline := Vector2(center.x - width * 0.5, center.y + (font.get_ascent(size) - font.get_descent(size)) * 0.5)
	var outline := maxi(3, int(round(7.0 * render_scale)))
	var weight := maxi(1, int(round(float(size) * 0.04)))
	canvas.draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, outline + weight * 2, Color(COLOR_INK, 0.80 * alpha))
	canvas.draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, weight, color)
	canvas.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, color)
	return 3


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


# 호를 따라 늘인 텍스처 띠(삼각형 배열 한 번). u=1 이 머리(head_angle), u=0 이 꼬리(head_angle + span).
func _draw_arc_strip(
	canvas: CanvasItem, texture: Texture2D, center: Vector2, head_angle: float, span: float,
	radius: float, width: float, color: Color, quality: float, taper: bool = false
) -> void:
	if span <= 0.02 or width <= 0.5 or color.a <= 0.003:
		return
	var segments := STROKE_SEGMENTS_LOD if quality < 0.75 else STROKE_SEGMENTS
	for step in segments + 1:
		var k := float(step) / float(segments)
		var angle := head_angle + span * k
		var direction := Vector2(cos(angle), sin(angle))
		var u := 1.0 - k
		var half := width * 0.5
		if taper:
			# 붓 누름: 머리 쪽이 굵고(살짝 부푼다) 꼬리로 갈수록 마른 붓처럼 가늘어진다.
			half *= (0.40 + 0.60 * smoothstep(0.0, 0.55, u)) * (1.0 + 0.10 * smoothstep(0.70, 0.92, u))
		_strip_points[step * 2] = center + direction * (radius + half)
		_strip_points[step * 2 + 1] = center + direction * maxf(0.0, radius - half)
		_strip_uvs[step * 2] = Vector2(u, 0.0)
		_strip_uvs[step * 2 + 1] = Vector2(u, 1.0)
		_strip_colors[step * 2] = color
		_strip_colors[step * 2 + 1] = color
	# count 인자는 삼각형 수다(정점 수가 아니다). 이 세그먼트 수 전용 인덱스 배열을 통째로 쓴다(-1).
	var indices: PackedInt32Array = _strip_index_cache[segments]
	RenderingServer.canvas_item_add_triangle_array(
		canvas.get_canvas_item(), indices, _strip_points, _strip_colors, _strip_uvs,
		PackedInt32Array(), PackedFloat32Array(), texture.get_rid(), -1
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


# ---------------------------------------------------------------- 텍스처 굽기(흰색 + 알파, 그릴 때 색을 입힌다)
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


# 2차원 값 노이즈 격자((cols + 1) x (rows + 1) 꼭짓점). _lattice_at 이 매끈하게 보간한다.
static func _lattice(cols: int, rows: int, seed_value: int) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	values.resize((cols + 1) * (rows + 1))
	for y in rows + 1:
		for x in cols + 1:
			values[y * (cols + 1) + x] = _hash01(x, y, seed_value)
	return values


# 한 축의 격자 표: [칸 번호, 매끈한 비율] 을 픽셀마다 미리 계산한다(안쪽 루프에서 floor·함수 호출을 없앤다).
static func _axis_table(count: int, cells: int) -> Array:
	var cell_index := PackedInt32Array()
	var cell_t := PackedFloat32Array()
	cell_index.resize(count)
	cell_t.resize(count)
	for index in count:
		var x := clampf(float(index) / float(maxi(1, count - 1)), 0.0, 0.9999) * float(cells)
		var cell := int(x)
		var t := x - float(cell)
		cell_index[index] = cell
		cell_t[index] = t * t * (3.0 - 2.0 * t)
	return [cell_index, cell_t]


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


# 마른 붓 획: 위아래 가장자리가 들쭉날쭉하고 결(털)이 길게 지나가며, 꼬리(u=0)는 갈라지고 머리(u=1)는 둥글게 먹이 고인다.
static func _fill_brush(data: PackedByteArray, width: int, height: int) -> void:
	var top_noise := _noise_1d(width, 9, NOISE_SEED + 1)
	var bottom_noise := _noise_1d(width, 11, NOISE_SEED + 2)
	var bristle := _noise_1d(height, 23, NOISE_SEED + 3)
	var dry_cols := 12
	var dry_rows := 28
	var dry := _lattice(dry_cols, dry_rows, NOISE_SEED + 4)
	var col_table := _axis_table(width, dry_cols)
	var row_table := _axis_table(height, dry_rows)
	var col_index: PackedInt32Array = col_table[0]
	var col_t: PackedFloat32Array = col_table[1]
	var row_index: PackedInt32Array = row_table[0]
	var row_t: PackedFloat32Array = row_table[1]
	var row_stride := dry_cols + 1
	for x in width:
		var u := float(x) / float(width - 1)
		var top := 0.12 + 0.10 * top_noise[x]
		var bottom := 0.88 - 0.10 * bottom_noise[x]
		var half := (bottom - top) * 0.5
		if u > 0.88:
			var k := (u - 0.88) / 0.12
			half *= sqrt(maxf(0.0, 1.0 - k * k))
		half *= 0.35 + 0.65 * smoothstep(0.0, 0.20, u)
		var middle := (top + bottom) * 0.5
		var threshold := lerpf(0.42, 0.98, smoothstep(0.04, 0.42, u))
		var ink_load := (0.80 + 0.20 * smoothstep(0.0, 0.55, u)) * smoothstep(0.0, 0.22, u)
		var inv_half := 1.0 / maxf(0.001, half)
		var cx := col_index[x]
		var fx := col_t[x]
		for y in height:
			var v := float(y) / float(height - 1)
			var dist := absf(v - middle) * inv_half
			var alpha := 0.0
			if dist < 1.0:
				var cy := row_index[y]
				var fy := row_t[y]
				var base := cy * row_stride + cx
				var top_mix := lerpf(dry[base], dry[base + 1], fx)
				var bottom_mix := lerpf(dry[base + row_stride], dry[base + row_stride + 1], fx)
				var dry_value := lerpf(top_mix, bottom_mix, fy)
				# 마른 붓: 꼬리 쪽으로 갈수록 결 사이가 비어 종이가 비친다(마지막 꼬리는 머리카락 선이 남지 않게 사그라든다).
				alpha = (1.0 - smoothstep(0.78, 1.0, dist)) * (0.70 + 0.30 * bristle[y]) * ink_load
				alpha *= 1.0 - smoothstep(threshold - 0.10, threshold, dry_value)
			data[(y * width + x) * 4 + 3] = int(clampf(alpha * 255.0 + 0.5, 0.0, 255.0))


# 붓 획 아래 광대: 가로로 고르고 세로로 부드럽게 퍼지는 빛 띠(양 끝은 사그라든다).
static func _fill_band(data: PackedByteArray, width: int, height: int) -> void:
	for y in height:
		var v := (float(y) / float(height - 1) - 0.5) / 0.24
		var across := exp(-v * v)
		for x in width:
			var u := float(x) / float(width - 1)
			data[(y * width + x) * 4 + 3] = _alpha_byte(across * smoothstep(0.0, 0.22, u) * (1.0 - smoothstep(0.78, 1.0, u)))


# 구름문(운문) 한 송이: 굵게 한 바퀴 반 말린 구름 머리 + 덩어리 몸(가는 나선 선이 아니라 면).
static func _fill_cloud(data: PackedByteArray, width: int, height: int) -> void:
	var turns := 1.45
	var edge_cols := 9
	var edge := _lattice(edge_cols, edge_cols, NOISE_SEED + 5)
	for y in height:
		for x in width:
			var px := float(x) / float(width - 1) - 0.5
			var py := float(y) / float(height - 1) - 0.5
			var r := sqrt(px * px + py * py) / 0.5
			var alpha := 0.0
			if r < 1.0:
				var angle := atan2(py, px)
				if angle < 0.0:
					angle += TAU
				var band := 0.0
				for wrap in 2:
					var theta := angle + TAU * float(wrap)
					if theta > turns * TAU:
						continue
					var progress := theta / (turns * TAU)
					var spiral_r := 0.20 + 0.60 * progress
					var half_width := 0.11 + 0.08 * progress
					var d := absf(r - spiral_r)
					band = maxf(band, (1.0 - smoothstep(half_width * 0.62, half_width, d)) * (0.62 + 0.38 * smoothstep(0.0, 0.3, progress)))
				var body := (1.0 - smoothstep(0.40, 0.90, r)) * 0.62
				var grain := _lattice_at(edge, edge_cols, edge_cols, px + 0.5, py + 0.5)
				alpha = maxf(band, body) * (0.80 + 0.20 * grain) * (1.0 - smoothstep(0.88, 1.0, r))
			data[(y * width + x) * 4 + 3] = int(clampf(alpha * 255.0 + 0.5, 0.0, 255.0))


# 먹방울: 들쭉날쭉한 덩이 + 작은 위성 방울 둘.
static func _fill_drop(data: PackedByteArray, width: int, height: int) -> void:
	var rim := _noise_1d(64, 7, NOISE_SEED + 6)
	for y in height:
		for x in width:
			var p := Vector2(float(x) / float(width - 1) - 0.5, float(y) / float(height - 1) - 0.5)
			var rim_index := clampi(int((atan2(p.y, p.x) + PI) / TAU * 63.0), 0, 63)
			var rim_edge := 0.27 + 0.07 * rim[rim_index]
			var alpha := 1.0 - smoothstep(rim_edge - 0.05, rim_edge, p.length())
			alpha = maxf(alpha, 1.0 - smoothstep(0.035, 0.06, p.distance_to(Vector2(0.30, -0.27))))
			alpha = maxf(alpha, 1.0 - smoothstep(0.035, 0.06, p.distance_to(Vector2(-0.28, 0.31))))
			data[(y * width + x) * 4 + 3] = int(clampf(alpha * 255.0 + 0.5, 0.0, 255.0))


# 주홍 낙관(백문인): 거친 테두리의 둥근 네모. 안은 고르게 찍히고(잔결만), 인주가 덜 묻은 자리는 가장자리에 몰린다.
static func _fill_seal(data: PackedByteArray, width: int, height: int) -> void:
	var edge_x := _noise_1d(height, 8, NOISE_SEED + 7)
	var edge_y := _noise_1d(width, 10, NOISE_SEED + 8)
	var grain_cols := 40
	var grain_rows := 26
	var grain := _lattice(grain_cols, grain_rows, NOISE_SEED + 9)
	var void_cols := 14
	var void_rows := 9
	var voids := _lattice(void_cols, void_rows, NOISE_SEED + 10)
	var grain_x: Array = _axis_table(width, grain_cols)
	var grain_y: Array = _axis_table(height, grain_rows)
	var void_x: Array = _axis_table(width, void_cols)
	var void_y: Array = _axis_table(height, void_rows)
	var gx_index: PackedInt32Array = grain_x[0]
	var gx_t: PackedFloat32Array = grain_x[1]
	var gy_index: PackedInt32Array = grain_y[0]
	var gy_t: PackedFloat32Array = grain_y[1]
	var vx_index: PackedInt32Array = void_x[0]
	var vx_t: PackedFloat32Array = void_x[1]
	var vy_index: PackedInt32Array = void_y[0]
	var vy_t: PackedFloat32Array = void_y[1]
	var grain_stride := grain_cols + 1
	var void_stride := void_cols + 1
	var aspect := float(width) / float(height)
	var corner := 0.10 - 0.02
	for y in height:
		var v := float(y) / float(height - 1)
		var py := absf(v - 0.5)
		var half_x := 0.5 * aspect - 0.05 - 0.020 * edge_x[y] - corner
		var g_row := gy_index[y] * grain_stride
		var g_fy := gy_t[y]
		var v_row := vy_index[y] * void_stride
		var v_fy := vy_t[y]
		for x in width:
			var u := float(x) / float(width - 1)
			var qx := absf(u - 0.5) * aspect - half_x
			var qy := py - (0.45 - 0.020 * edge_y[x] - corner)
			var ox := maxf(qx, 0.0)
			var oy := maxf(qy, 0.0)
			var outside := sqrt(ox * ox + oy * oy) + minf(maxf(qx, qy), 0.0) - corner
			var alpha := 1.0 - smoothstep(-0.010, 0.004, outside)
			if alpha > 0.0:
				var vb := v_row + vx_index[x]
				var blotch := lerpf(lerpf(voids[vb], voids[vb + 1], vx_t[x]), lerpf(voids[vb + void_stride], voids[vb + void_stride + 1], vx_t[x]), v_fy)
				var gb := g_row + gx_index[x]
				var fine := lerpf(lerpf(grain[gb], grain[gb + 1], gx_t[x]), lerpf(grain[gb + grain_stride], grain[gb + grain_stride + 1], gx_t[x]), g_fy)
				var border := 1.0 - smoothstep(0.0, 0.13, -outside)
				alpha *= (1.0 - 0.70 * border * smoothstep(0.52, 0.70, blotch)) * (1.0 - 0.35 * smoothstep(0.82, 0.92, blotch)) * (0.90 + 0.10 * fine)
			data[(y * width + x) * 4 + 3] = int(clampf(alpha * 255.0 + 0.5, 0.0, 255.0))


# 붓 화살촉: +x 를 향한 세모, 뒤가 오목하고 가장자리는 붓끝처럼 갈라진다.
static func _fill_arrow(data: PackedByteArray, width: int, height: int) -> void:
	var rim := _noise_1d(width, 6, NOISE_SEED + 11)
	for y in height:
		var v := absf(float(y) / float(height - 1) - 0.5)
		var notch := 0.18 * (1.0 - smoothstep(0.0, 0.46, v))
		for x in width:
			var u := float(x) / float(width - 1)
			var half := 0.46 * pow(maxf(0.0, 1.0 - u), 0.9) * (0.92 + 0.08 * rim[x])
			var alpha := 0.0
			if v < half and u > notch and u < 0.98:
				alpha = (1.0 - smoothstep(half * 0.80, half, v)) * smoothstep(notch, notch + 0.06, u)
			data[(y * width + x) * 4 + 3] = int(clampf(alpha * 255.0 + 0.5, 0.0, 255.0))

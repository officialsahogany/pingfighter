extends RefCounted

# 득점의 손맛 실험 연출 (제안서 B1·B2·B4, 2026-09-29, Claude 절차 FX 레인).
#
#  - 흔들림 게이지: 보스 발밑(플레이어 쪽) 얇은 빛의 띠. 그을음 겹 위에 금빛이 차오르고,
#    가득 차 무너짐을 기다릴 때는 띠 전체가 깜빡이며 가운데가 핀다.
#  - 무너짐: 보스 중심에서 금빛 터짐 + 짧은 결정적 셰이크. 헬렐레 자체는 보스 스턴 시트·별이 맡는다.
#  - 정타: 접촉점의 작은 흰 금빛 섬광.
#  - 결정타: 골라인 교차점의 큰 금빛 빛무리 + "결정타!" 문구.
#
# 규칙:
#  - 선을 쓰지 않는다(사용자 규칙 "이펙트=선 금지, 빛으로"). 부트에서 프리웜된
#    ImpactFlareTextureCache 의 베이크 텍스처만 늘여 그린다. 새 셰이더가 없어 PSO 프리웜 단계도 늘지 않는다.
#  - 그을음이 먼저, 빛이 그 위(밝은 한지 바닥은 그을음이, 어두운 바닥은 빛이 대비를 만든다 — 실점 파단 실측 선례).
#  - 전역 RNG 를 쓰지 않는다. 셰이크는 결정적 push_fixed_shake_offset 채널이다.
#  - 드로우 무할당: 슬롯은 고정 배열이고 드로우는 읽기만 한다.
#  - 시계 하나(GRT-007): update(delta) 가 모든 수명을 민다. 드로우는 시간을 만들지 않는다.
#  - 정리(GRT-062): 리셋·취소·스테이지 전환에서 clear(). 득점 직후의 서브 리셋에서는 지우지 않는다
#    (결정타 연출이 막 시작한 프레임이다).

const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const BattleUiLocalization := preload("res://scripts/core/battle_ui_localization.gd")

const DECISIVE_TEXT := "결정타!"
const LOCALES: Array[String] = ["ko", "en", "zh", "ja", "es", "pt-BR", "ru"]

const GOLD_CORE := Color(1.0, 0.96, 0.82)
const GOLD_HALO := Color(1.0, 0.72, 0.30)
const GOLD_SOOT := Color(0.13, 0.08, 0.03)
const INK_COLOR := Color(0.05, 0.02, 0.02)
# 베이크 글로우의 실제 가시 반경은 요청 반경의 약 0.55배다(impact_flare_glow_texture_visible_radius).
const GLOW_VISIBLE_RATIO := 0.55

# 게이지 띠(보스 발밑). 폭은 보스 패들 폭 기준, 두께는 얇게.
# 보스 패들 히트박스는 머리 높이에 있고 몸은 그 아래로 내려온다(실창 캡처 9/29: 히트박스 바로 아래에 두면 달지 눈을
# 가렸다). 보스 스프라이트는 "히트박스 중심 + 25" 를 시각 중심으로 두고 발을 그 아래 44~70(달지 70, 포도대장 +30/67)에
# 둔다(battle_draw_actor_context boss_visual_center_y_offset, 보스별 FOOT_BELOW_CENTER). 가장 긴 다리 아래로 띠를 놓는다.
const GAUGE_WIDTH_RATIO := 0.96
const GAUGE_MIN_WIDTH := 84.0
const GAUGE_TOP_BELOW_BOSS_CENTER := 101.0
const GAUGE_TRACK_HEIGHT := 13.0
const GAUGE_FILL_HEIGHT := 8.0
const GAUGE_CORE_HEIGHT := 3.4
# 띠 모양: 가운데가 평평하고 가장자리만 부드럽게 사라지는 캡슐 텍스처(부트 베이크). 반지름 방향 가우스 글로우를
# 가늘게 늘이면 실창에서 한두 줄짜리 반짝임으로만 보였다(9/29 2차 캡처) — 빈 칸(먹)과 찬 칸(금)이 둘 다 읽혀야 한다.
const CAPSULE_TEXTURE_SIZE := Vector2i(256, 32)
const CAPSULE_CORE_RATIO := 0.5
const GAUGE_TRACK_ALPHA := 0.58
const GAUGE_UNDERGLOW_ALPHA := 0.16
const GAUGE_FADE_IN_SEC := 0.18
const GAUGE_FADE_OUT_SEC := 0.45
const GAUGE_HOT_RATIO := 0.8
const GAUGE_PULSE_HZ := 3.2
const GAUGE_PENDING_FLICKER_HZ := 9.0

const SWEET_SLOTS := 3
const SWEET_LIFE_SEC := 0.24
const SWEET_BURST_RADIUS := 30.0
const SWEET_SPARKLE_RADIUS := 17.0

const BREAK_LIFE_SEC := 0.55
const BREAK_BURST_RADIUS := 78.0
const BREAK_SPARKLES := 6
const BREAK_SPARKLE_TRAVEL := 58.0
const BREAK_SHAKE_SEC := 0.20
const BREAK_SHAKE_PX := 5.0
const BREAK_SHAKE_HZ := 13.0

const DECISIVE_LIFE_SEC := 1.15
const DECISIVE_BLOOM_RADIUS := 170.0
const DECISIVE_BURST_RADIUS := 128.0
const DECISIVE_SHAKE_SEC := 0.32
const DECISIVE_SHAKE_PX := 9.0
const DECISIVE_SHAKE_HZ := 10.0
const DECISIVE_TEXT_SIZE := 46
const DECISIVE_TEXT_Y := 150.0
const DECISIVE_TEXT_EDGE_MARGIN := 150.0
const DECISIVE_TEXT_POP_SEC := 0.12
const DECISIVE_TEXT_FADE_START := 0.8

static var _font: Font = null
static var _capsule_texture: ImageTexture = null

var _time := 0.0
var _gauge_visibility := 0.0
var _sweet_pos: Array[Vector2] = []
var _sweet_age: Array[float] = []
var _sweet_next := 0
var _break_active := false
var _break_age := 0.0
var _break_center := Vector2.ZERO
var _decisive_active := false
var _decisive_age := 0.0
var _decisive_pos := Vector2.ZERO
var _decisive_field_width := 1334.0
var _decisive_text := DECISIVE_TEXT
var _sweet_trigger_count := 0
var _break_trigger_count := 0
var _decisive_trigger_count := 0


func _init() -> void:
	_sweet_pos.resize(SWEET_SLOTS)
	_sweet_age.resize(SWEET_SLOTS)
	for index in range(SWEET_SLOTS):
		_sweet_pos[index] = Vector2.ZERO
		_sweet_age[index] = -1.0


static func prewarm_assets() -> void:
	ImpactFlareTextureCache.prewarm()
	bake_capsule_texture()
	var font := _get_font()
	if font == null:
		return
	# 7개 언어 문구 글리프를 미리 모양 잡아 둔다(첫 결정타 프레임의 래스터 스톨 방지).
	for locale in LOCALES:
		font.get_string_size(translate_for(DECISIVE_TEXT, locale), HORIZONTAL_ALIGNMENT_LEFT, -1.0, DECISIVE_TEXT_SIZE)


static func translate_for(source: String, locale: String) -> String:
	if locale == "ko":
		return source
	var text := BattleUiLocalization.translate_text(source, locale)
	return source if text.is_empty() else text


func trigger_sweet_spot(contact_pos: Vector2) -> void:
	_sweet_pos[_sweet_next] = contact_pos
	_sweet_age[_sweet_next] = 0.0
	_sweet_next = (_sweet_next + 1) % SWEET_SLOTS
	_sweet_trigger_count += 1


func trigger_break(boss_center: Vector2) -> void:
	_break_active = true
	_break_age = 0.0
	_break_center = boss_center
	_break_trigger_count += 1


func trigger_decisive(breach_pos: Vector2, field_width: float) -> void:
	_decisive_active = true
	_decisive_age = 0.0
	_decisive_field_width = maxf(1.0, field_width)
	_decisive_pos = Vector2(clampf(breach_pos.x, 0.0, _decisive_field_width), 0.0)
	var translated := LanguageSettings.translate_text(DECISIVE_TEXT)
	_decisive_text = DECISIVE_TEXT if translated.is_empty() else translated
	_decisive_trigger_count += 1


# 프레임당 1회. feedback 이 있으면 결정적 셰이크 오프셋을 민다(feedback.update 이후여야 한다).
func update(delta: float, feedback: Object, gauge_wanted: bool) -> void:
	var step: float = maxf(0.0, delta)
	_time += step
	if gauge_wanted:
		_gauge_visibility = minf(1.0, _gauge_visibility + step / GAUGE_FADE_IN_SEC)
	else:
		_gauge_visibility = maxf(0.0, _gauge_visibility - step / GAUGE_FADE_OUT_SEC)
	for index in range(SWEET_SLOTS):
		if _sweet_age[index] >= 0.0:
			_sweet_age[index] += step
			if _sweet_age[index] >= SWEET_LIFE_SEC:
				_sweet_age[index] = -1.0
	if _break_active:
		_break_age += step
		if _break_age >= BREAK_LIFE_SEC:
			_break_active = false
	if _decisive_active:
		_decisive_age += step
		if _decisive_age >= DECISIVE_LIFE_SEC:
			_decisive_active = false
	_push_shake(feedback)


func has_visible_work() -> bool:
	if _gauge_visibility > 0.0 or _break_active or _decisive_active:
		return true
	for index in range(SWEET_SLOTS):
		if _sweet_age[index] >= 0.0:
			return true
	return false


func clear() -> void:
	_gauge_visibility = 0.0
	for index in range(SWEET_SLOTS):
		_sweet_age[index] = -1.0
	_break_active = false
	_break_age = 0.0
	_decisive_active = false
	_decisive_age = 0.0


# 플레이필드 즉시 드로우(타격 이펙트 층, 같은 shake_offset). 반환 = 그린 명령 수.
func draw(
	canvas: CanvasItem,
	shake_offset: Vector2,
	boss_pos: Vector2,
	boss_size: Vector2,
	fill_ratio: float,
	pending_break: bool
) -> int:
	if canvas == null:
		return 0
	var drawn := 0
	drawn += _draw_gauge(canvas, shake_offset, boss_pos, boss_size, fill_ratio, pending_break)
	drawn += _draw_break(canvas, shake_offset)
	drawn += _draw_sweet(canvas, shake_offset)
	drawn += _draw_decisive(canvas, shake_offset)
	return drawn


func get_debug_state() -> Dictionary:
	var live_sweet := 0
	for index in range(SWEET_SLOTS):
		if _sweet_age[index] >= 0.0:
			live_sweet += 1
	return {
		"gauge_visibility": _gauge_visibility,
		"live_sweet": live_sweet,
		"break_active": _break_active,
		"break_age": _break_age,
		"break_center": _break_center,
		"decisive_active": _decisive_active,
		"decisive_age": _decisive_age,
		"decisive_pos": _decisive_pos,
		"decisive_text": _decisive_text,
		"sweet_trigger_count": _sweet_trigger_count,
		"break_trigger_count": _break_trigger_count,
		"decisive_trigger_count": _decisive_trigger_count,
	}


static func gauge_rect(boss_pos: Vector2, boss_size: Vector2) -> Rect2:
	var width: float = maxf(GAUGE_MIN_WIDTH, boss_size.x * GAUGE_WIDTH_RATIO)
	var center_x: float = boss_pos.x + boss_size.x * 0.5
	var top: float = boss_pos.y + boss_size.y * 0.5 + GAUGE_TOP_BELOW_BOSS_CENTER
	return Rect2(Vector2(center_x - width * 0.5, top), Vector2(width, GAUGE_TRACK_HEIGHT))


func _draw_gauge(
	canvas: CanvasItem,
	shake_offset: Vector2,
	boss_pos: Vector2,
	boss_size: Vector2,
	fill_ratio: float,
	pending_break: bool
) -> int:
	if _gauge_visibility <= 0.0 or boss_size.x <= 0.0:
		return 0
	var glow: Texture2D = ImpactFlareTextureCache.get_glow_texture()
	if glow == null:
		return 0
	# 드로우는 베이크된 캡슐을 peek 만 한다(GRT-003). 부트가 아직 굽지 않았으면 글로우로 대신 그린다.
	var band: Texture2D = _capsule_texture if _capsule_texture != null else glow
	var rect: Rect2 = gauge_rect(boss_pos, boss_size)
	rect.position += shake_offset
	var visibility: float = _gauge_visibility
	var ratio: float = clampf(fill_ratio, 0.0, 1.0)
	var mid_y: float = rect.position.y + rect.size.y * 0.5
	var track_center := Vector2(rect.position.x + rect.size.x * 0.5, mid_y)
	var drawn := 0
	# 빈 띠: 먹빛 캡슐(가장자리가 스스로 사라져 선이 생기지 않는다) + 아래에 옅은 따뜻한 빛무리.
	_draw_stretched(canvas, glow, track_center, Vector2(rect.size.x * 1.35, GAUGE_TRACK_HEIGHT * 3.2), GOLD_HALO, GAUGE_UNDERGLOW_ALPHA * visibility)
	_draw_stretched(canvas, band, track_center, Vector2(rect.size.x + GAUGE_TRACK_HEIGHT, GAUGE_TRACK_HEIGHT), GOLD_SOOT, GAUGE_TRACK_ALPHA * visibility)
	drawn += 2
	var hot: float = 0.0
	if ratio >= GAUGE_HOT_RATIO:
		hot = 0.5 + 0.5 * sin(TAU * GAUGE_PULSE_HZ * _time)
	if pending_break:
		ratio = 1.0
		hot = 0.55 + 0.45 * absf(sin(TAU * GAUGE_PENDING_FLICKER_HZ * _time))
	if ratio > 0.0:
		var fill_width: float = maxf(GAUGE_FILL_HEIGHT, rect.size.x * ratio)
		var fill_center := Vector2(rect.position.x + fill_width * 0.5, mid_y)
		# 찬 칸: 금빛 캡슐 + 밝은 심. 캡슐 끝이 둥글어 머리가 어디까지 찼는지 한눈에 읽힌다.
		_draw_stretched(canvas, band, fill_center, Vector2(fill_width + GAUGE_FILL_HEIGHT * 0.5, GAUGE_FILL_HEIGHT), GOLD_HALO, (0.82 + 0.18 * hot) * visibility)
		_draw_stretched(canvas, band, fill_center, Vector2(maxf(GAUGE_CORE_HEIGHT, fill_width - GAUGE_CORE_HEIGHT), GAUGE_CORE_HEIGHT), GOLD_CORE, (0.78 + 0.22 * hot) * visibility)
		drawn += 2
		# 차오르는 머리: 작은 스파클 하나.
		var head := Vector2(rect.position.x + fill_width, mid_y)
		ImpactFlareTextureCache.draw_sparkle(canvas, head, 7.0 + 5.0 * hot, GOLD_CORE, (0.45 + 0.4 * hot) * visibility)
		drawn += 1
	if pending_break:
		var center := Vector2(rect.position.x + rect.size.x * 0.5, mid_y)
		ImpactFlareTextureCache.draw_burst(canvas, center, 30.0 + 10.0 * hot, GOLD_HALO, 0.55 * hot * visibility)
		drawn += 1
	return drawn


func _draw_break(canvas: CanvasItem, shake_offset: Vector2) -> int:
	if not _break_active:
		return 0
	var progress: float = clampf(_break_age / BREAK_LIFE_SEC, 0.0, 1.0)
	var alpha: float = pow(1.0 - progress, 1.6)
	if alpha <= 0.01:
		return 0
	var center: Vector2 = _break_center + shake_offset
	var radius: float = BREAK_BURST_RADIUS * (0.7 + 0.5 * progress)
	ImpactFlareTextureCache.draw_glow(canvas, center, radius * 1.3 / GLOW_VISIBLE_RATIO, GOLD_SOOT, 0.4 * alpha)
	ImpactFlareTextureCache.draw_glow(canvas, center, radius / GLOW_VISIBLE_RATIO, GOLD_HALO, 0.72 * alpha)
	ImpactFlareTextureCache.draw_burst(canvas, center, radius, GOLD_CORE, 0.6 * alpha)
	var drawn := 3
	# 결정적 각도의 스파클 고리(선이 아니라 빛점).
	for index in range(BREAK_SPARKLES):
		var angle: float = TAU * float(index) / float(BREAK_SPARKLES) + 0.35
		var point: Vector2 = center + Vector2(cos(angle), sin(angle)) * BREAK_SPARKLE_TRAVEL * (0.35 + 0.75 * progress)
		ImpactFlareTextureCache.draw_sparkle(canvas, point, 11.0 * (1.0 - 0.4 * progress), GOLD_CORE, 0.85 * alpha)
		drawn += 1
	return drawn


func _draw_sweet(canvas: CanvasItem, shake_offset: Vector2) -> int:
	var drawn := 0
	for index in range(SWEET_SLOTS):
		var age: float = _sweet_age[index]
		if age < 0.0:
			continue
		var progress: float = clampf(age / SWEET_LIFE_SEC, 0.0, 1.0)
		var alpha: float = 1.0 - progress * progress
		if alpha <= 0.01:
			continue
		var center: Vector2 = _sweet_pos[index] + shake_offset
		ImpactFlareTextureCache.draw_glow(canvas, center, SWEET_BURST_RADIUS * (0.8 + 0.6 * progress) / GLOW_VISIBLE_RATIO, GOLD_HALO, 0.55 * alpha)
		ImpactFlareTextureCache.draw_burst(canvas, center, SWEET_BURST_RADIUS * (0.7 + 0.7 * progress), GOLD_CORE, 0.7 * alpha)
		ImpactFlareTextureCache.draw_sparkle(canvas, center, SWEET_SPARKLE_RADIUS * (1.0 - 0.3 * progress), GOLD_CORE, 0.95 * alpha)
		drawn += 3
	return drawn


func _draw_decisive(canvas: CanvasItem, shake_offset: Vector2) -> int:
	if not _decisive_active:
		return 0
	var progress: float = clampf(_decisive_age / DECISIVE_LIFE_SEC, 0.0, 1.0)
	var bloom_alpha: float = pow(1.0 - progress, 1.3)
	var origin: Vector2 = _decisive_pos + shake_offset
	ImpactFlareTextureCache.draw_glow(canvas, origin, DECISIVE_BLOOM_RADIUS * 1.25 / GLOW_VISIBLE_RATIO, GOLD_SOOT, 0.45 * bloom_alpha)
	ImpactFlareTextureCache.draw_glow(canvas, origin, DECISIVE_BLOOM_RADIUS * (0.8 + 0.35 * progress) / GLOW_VISIBLE_RATIO, GOLD_HALO, 0.85 * bloom_alpha)
	ImpactFlareTextureCache.draw_burst(canvas, origin, DECISIVE_BURST_RADIUS * (0.75 + 0.6 * progress), GOLD_CORE, 0.75 * bloom_alpha)
	var drawn := 3
	drawn += _draw_decisive_text(canvas, shake_offset)
	return drawn


func _draw_decisive_text(canvas: CanvasItem, shake_offset: Vector2) -> int:
	var font := _get_font()
	if font == null or _decisive_text.is_empty():
		return 0
	var alpha := 1.0
	if _decisive_age > DECISIVE_TEXT_FADE_START:
		alpha = clampf(1.0 - (_decisive_age - DECISIVE_TEXT_FADE_START) / maxf(0.001, DECISIVE_LIFE_SEC - DECISIVE_TEXT_FADE_START), 0.0, 1.0)
	if alpha <= 0.01:
		return 0
	var pop: float = clampf(_decisive_age / DECISIVE_TEXT_POP_SEC, 0.0, 1.0)
	var font_size: int = int(round(float(DECISIVE_TEXT_SIZE) * lerpf(1.28, 1.0, pop)))
	var text_size: Vector2 = font.get_string_size(_decisive_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var center_x: float = clampf(_decisive_pos.x, DECISIVE_TEXT_EDGE_MARGIN, maxf(DECISIVE_TEXT_EDGE_MARGIN, _decisive_field_width - DECISIVE_TEXT_EDGE_MARGIN))
	var baseline := Vector2(center_x - text_size.x * 0.5, DECISIVE_TEXT_Y + font.get_ascent(font_size) * 0.5) + shake_offset
	# 글자 뒤 빛받침(가운데가 찬 빛): 어두운 바닥에서 글자가 떠 보이게.
	ImpactFlareTextureCache.draw_glow(canvas, Vector2(center_x, DECISIVE_TEXT_Y) + shake_offset, text_size.x * 0.72 / GLOW_VISIBLE_RATIO, GOLD_HALO, 0.34 * alpha)
	canvas.draw_string_outline(font, baseline + Vector2(0.0, 3.0), _decisive_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, 10, Color(INK_COLOR.r, INK_COLOR.g, INK_COLOR.b, 0.8 * alpha))
	canvas.draw_string_outline(font, baseline, _decisive_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, 4, Color(GOLD_HALO.r, GOLD_HALO.g, GOLD_HALO.b, 0.55 * alpha))
	canvas.draw_string(font, baseline, _decisive_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color(GOLD_CORE.r, GOLD_CORE.g, GOLD_CORE.b, alpha))
	return 4


func _push_shake(feedback: Object) -> void:
	if feedback == null or not feedback.has_method("push_fixed_shake_offset"):
		return
	var offset := Vector2.ZERO
	if _break_active and _break_age < BREAK_SHAKE_SEC:
		var envelope: float = (1.0 - _break_age / BREAK_SHAKE_SEC) * BREAK_SHAKE_PX
		offset += Vector2(0.0, -1.0) * envelope * sin(TAU * BREAK_SHAKE_HZ * _break_age)
	if _decisive_active and _decisive_age < DECISIVE_SHAKE_SEC:
		var decisive_envelope: float = exp(-7.0 * _decisive_age) * DECISIVE_SHAKE_PX
		offset += Vector2(0.0, -1.0) * decisive_envelope * sin(TAU * DECISIVE_SHAKE_HZ * _decisive_age)
	if offset != Vector2.ZERO:
		feedback.push_fixed_shake_offset(offset)


# 가로로 긴 캡슐 알파 텍스처를 한 번 굽는다(부트 프리웜). 가운데 CAPSULE_CORE_RATIO 안은 불투명, 그 밖은 부드럽게 0.
# 색은 그릴 때 입힌다(흰색 RGB).
static func bake_capsule_texture() -> ImageTexture:
	if _capsule_texture != null:
		return _capsule_texture
	var width: int = CAPSULE_TEXTURE_SIZE.x
	var height: int = CAPSULE_TEXTURE_SIZE.y
	var data := PackedByteArray()
	data.resize(width * height * 4)
	var radius: float = float(height) * 0.5 - 0.5
	var core: float = radius * CAPSULE_CORE_RATIO
	var mid_y: float = float(height) * 0.5
	var left: float = radius + 0.5
	var right: float = float(width) - radius - 0.5
	var offset := 0
	for y in range(height):
		for x in range(width):
			var px: float = float(x) + 0.5
			var py: float = float(y) + 0.5
			var dx: float = px - clampf(px, left, right)
			var distance: float = sqrt(dx * dx + (py - mid_y) * (py - mid_y))
			var alpha: float = 1.0 - smoothstep(core, radius, distance)
			data[offset] = 255
			data[offset + 1] = 255
			data[offset + 2] = 255
			data[offset + 3] = int(round(clampf(alpha, 0.0, 1.0) * 255.0))
			offset += 4
	var image := Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, data)
	_capsule_texture = ImageTexture.create_from_image(image)
	return _capsule_texture


static func peek_capsule_texture() -> ImageTexture:
	return _capsule_texture


static func _draw_stretched(canvas: CanvasItem, texture: Texture2D, center: Vector2, size: Vector2, color: Color, alpha: float) -> void:
	if texture == null or alpha <= 0.0 or size.x <= 0.0 or size.y <= 0.0:
		return
	canvas.draw_texture_rect(texture, Rect2(center - size * 0.5, size), false, Color(color.r, color.g, color.b, alpha))


static func _get_font() -> Font:
	if _font == null:
		_font = ThemeDB.fallback_font
	return _font

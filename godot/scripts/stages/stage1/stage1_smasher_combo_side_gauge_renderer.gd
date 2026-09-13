extends RefCounted

## 한미량(스매셔) 콤보 게이지 — 캐릭터 몸 왼쪽의 세로 바.
##
## 좌측 필러 배경의 가로형 COMBO 게이지(smasher_combo_gauge_renderer.gd)를
## 대체한다. 활주구슬 소진 충전 게이지(stage1_dash_side_gauge_renderer.gd)와
## 같은 패들-중심 기준 슬롯에 앉아 캐릭터 몸을 따라다니고, 두 바가 동시에
## 보일 때는 콤보 바가 안쪽(몸 쪽) 슬롯을 갖고 충전 게이지가 한 칸 왼쪽으로
## 비켜선다(대시 렌더러의 SMASHER_COMBO_PAIR_SHIFT).
##
## 입력은 smasher_combo_state.write_side_gauge_draw_context() 가 actor
## 컨텍스트에 써 둔 평면 키만 읽는다(상태 객체 직접 참조 없음).

const Stage1DashSideGaugeRenderer := preload("res://scripts/stages/stage1/stage1_dash_side_gauge_renderer.gd")

const BAR_HEIGHT := 40.0
const BAR_WIDTH := 5.0
# 패들 중심 정렬(구름 높이)보다 위, 캐릭터 몸통 높이로 올린다(사용자 요청 2026-09-13).
# 스프라이트가 player_paddle_scale 로 커지므로 리프트도 같은 배율로 따라간다.
# 정본 상수는 대시 렌더러(SMASHER_SIDE_BAR_LIFT) — 한미량의 대시 충전 게이지도 같은
# 높이로 맞춘다(2026-09-14).
const BAR_BODY_LIFT := Stage1DashSideGaugeRenderer.SMASHER_SIDE_BAR_LIFT
const LABEL_FONT_SIZE := 12
const LABEL_GAP := 7.0
const MAX_TEXT_SIZE_CACHE_ENTRIES := 32

var _text_size_cache: Dictionary = {}
# 앵커 산식만 빌려 쓴다(그리기 없음). 대시 렌더러의 1차 슬롯 산식이 단일 정본.
var _anchor_helper: Object = Stage1DashSideGaugeRenderer.new()


## 순수 판정(드로우 없음). 콤보가 살아 있거나 게이지 잔량이 남아 스르륵
## 빠지는 중이면 보인다 — 옛 필러 게이지와 같은 조건.
static func is_gauge_visible(context: Dictionary) -> bool:
	if str(context.get("selected_character_type", "")) != "smasher":
		return false
	return bool(context.get("smasher_combo_side_gauge_visible", false))


## 바의 top y. 패들 중심에서 BAR_BODY_LIFT * 패들 배율만큼 위(몸통 높이).
static func get_bar_top_y(
	context: Dictionary,
	player_pos: Vector2,
	paddle_size: Vector2,
	shake_offset: Vector2
) -> float:
	var paddle_scale: float = max(0.1, float(context.get("player_paddle_scale", 1.0)))
	return player_pos.y + paddle_size.y * 0.5 - BAR_HEIGHT * 0.5 - BAR_BODY_LIFT * paddle_scale + shake_offset.y


## 바의 x. 대시 게이지와 같은 1차 슬롯(패들 중심 - 62 * 패들 배율).
func get_bar_anchor_x(
	context: Dictionary,
	player_pos: Vector2,
	paddle_size: Vector2,
	shake_offset: Vector2
) -> float:
	return _anchor_helper.get_primary_bar_anchor_x(context, player_pos, paddle_size, shake_offset)


func draw(
	canvas: CanvasItem,
	context: Dictionary,
	player_pos: Vector2,
	paddle_size: Vector2,
	shake_offset: Vector2
) -> void:
	if canvas == null:
		return
	if not is_gauge_visible(context):
		return

	var display_combo: int = max(0, int(context.get("smasher_combo_display_count", 0)))
	var in_grace: bool = bool(context.get("smasher_combo_in_grace", false))
	var grace_ratio: float = clamp(float(context.get("smasher_combo_grace_ratio", 1.0)), 0.0, 1.0)
	var progress: float = clamp(float(context.get("smasher_combo_gauge_progress", 0.0)), 0.0, 1.0)
	var gauge_max_count: int = max(1, int(context.get("smasher_combo_gauge_max_count", 6)))
	var combo_color: Color = _as_color(context.get("smasher_combo_color", Color(1.0, 1.0, 100.0 / 255.0)))
	var glow_color: Color = _as_color(context.get("smasher_combo_glow_color", Color.WHITE))
	var fill_alpha_mult: float = 1.0
	if in_grace:
		fill_alpha_mult = 0.35 + 0.65 * grace_ratio
	var tick_ms: float = float(Time.get_ticks_msec())

	var bar_x: float = get_bar_anchor_x(context, player_pos, paddle_size, shake_offset)
	var bar_y: float = get_bar_top_y(context, player_pos, paddle_size, shake_offset)
	var bar_rect := Rect2(bar_x, bar_y, BAR_WIDTH, BAR_HEIGHT)

	# 뒤판 + 트랙: 대시 게이지와 같은 어두운 판.
	canvas.draw_rect(bar_rect.grow(1.0), Color(0.0, 0.0, 0.0, 80.0 / 255.0), true)
	canvas.draw_rect(bar_rect, Color(45.0 / 255.0, 45.0 / 255.0, 58.0 / 255.0, 1.0), true)

	# 채움: 아래에서 위로. 아래=콤보색, 위 끝=글로우색으로 밝아진다.
	var fill_h: float = BAR_HEIGHT * progress
	if fill_h >= 1.0:
		var fill_top: float = bar_y + BAR_HEIGHT - fill_h
		canvas.draw_rect(
			Rect2(bar_x, fill_top, BAR_WIDTH, fill_h),
			Color(combo_color.r, combo_color.g, combo_color.b, 0.85 * fill_alpha_mult),
			true
		)
		var cap_h: float = min(fill_h, 6.0)
		canvas.draw_rect(
			Rect2(bar_x, fill_top, BAR_WIDTH, cap_h),
			Color(glow_color.r, glow_color.g, glow_color.b, 0.55 * fill_alpha_mult),
			true
		)
		# 왼쪽 1px 하이라이트 열: 세로 바의 입체감.
		canvas.draw_rect(
			Rect2(bar_x, fill_top, 1.0, fill_h),
			Color(1.0, 1.0, 1.0, 0.28 * fill_alpha_mult),
			true
		)
		# 수면 흔들림: 채움 윗선이 살짝 출렁인다(옛 가로 게이지의 파도 잔상).
		var wave_y: float = clamp(fill_top + sin(tick_ms * 0.010) * 0.8, bar_y + 1.0, bar_y + BAR_HEIGHT - 1.0)
		canvas.draw_line(
			Vector2(bar_x, wave_y),
			Vector2(bar_x + BAR_WIDTH, wave_y),
			Color(1.0, 1.0, 1.0, 0.65 * fill_alpha_mult),
			1.0
		)

	# 구간 눈금: 가로 1px 선. 도달한 구간은 따뜻한 흰색, 미도달은 옅은 흰색.
	for seg in range(1, gauge_max_count):
		var ty: float = bar_y + BAR_HEIGHT - BAR_HEIGHT * (float(seg) / float(gauge_max_count))
		var reached: bool = display_combo > seg + 1
		var tick_color: Color = Color(1.0, 240.0 / 255.0, 200.0 / 255.0, 0.72) if reached else Color(1.0, 1.0, 1.0, 0.25)
		canvas.draw_line(Vector2(bar_x + 1.0, ty), Vector2(bar_x + BAR_WIDTH - 1.0, ty), tick_color, 1.0)

	# 테두리: 글로우색. 유예(grace) 중에는 숨 쉬듯 깜빡인다.
	var border_alpha: float = 1.0
	if in_grace:
		border_alpha = 0.47 + 0.53 * (0.5 + 0.5 * sin(tick_ms * 0.020))
	canvas.draw_rect(
		bar_rect.grow(1.0),
		Color(glow_color.r, glow_color.g, glow_color.b, border_alpha),
		false,
		1.0
	)

	# 만충: 바 전체가 은은히 맥동.
	if display_combo >= gauge_max_count:
		var max_pulse: float = 0.5 + 0.5 * sin(tick_ms * 0.012)
		canvas.draw_rect(bar_rect, Color(1.0, 240.0 / 255.0, 200.0 / 255.0, 0.22 * max_pulse), true)

	# 콤보 수: 바 바로 위 중앙.
	_draw_count_label(canvas, Vector2(bar_x + BAR_WIDTH * 0.5, bar_y - LABEL_GAP), display_combo, combo_color, fill_alpha_mult)


func _draw_count_label(canvas: CanvasItem, center: Vector2, display_combo: int, color: Color, alpha: float) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var text: String = str(display_combo)
	var text_size: Vector2 = _get_cached_text_size(font, text, LABEL_FONT_SIZE)
	var baseline: Vector2 = Vector2(center.x - text_size.x * 0.5, center.y + text_size.y * 0.35)
	var clamped_alpha: float = clamp(alpha, 0.0, 1.0)
	canvas.draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, LABEL_FONT_SIZE, 1, Color(0.0, 0.0, 0.0, clamped_alpha))
	canvas.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, LABEL_FONT_SIZE, Color(color.r, color.g, color.b, clamped_alpha))


func _get_cached_text_size(font: Font, text: String, font_size: int) -> Vector2:
	var cache_key: String = "%s|%d" % [text, font_size]
	var cached: Variant = _text_size_cache.get(cache_key, null)
	if cached is Vector2:
		return cached
	var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	if _text_size_cache.size() >= MAX_TEXT_SIZE_CACHE_ENTRIES:
		_text_size_cache.clear()
	_text_size_cache[cache_key] = text_size
	return text_size


static func _as_color(value: Variant) -> Color:
	if value is Color:
		return value
	return Color.WHITE

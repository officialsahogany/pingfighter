extends RefCounted

const FieldLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const RetainedHud := preload("res://scripts/hud/pillar_hud_retained_host.gd")

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const BossSkillTriggerClass := preload("res://scripts/stages/common/boss_skill_trigger_class.gd")

const BASE_PILLAR_WIDTH := 80.0
# 2026-07-21 카드 전체 확대(사용자 확정): 33.6x9(3.73:1) -> 38x12(3.17:1).
# 높이를 더 키워 카드 종횡비를 실제 카드 아트(스테이지 평균 ~3.0:1)에
# 붙임 — 커지면서 cover-crop의 세로 잘림도 함께 줄어드는 방향.
const CARD_WIDTH_BASE := 38.0
const CARD_HEIGHT_BASE := 12.0
const CARD_GAP_BASE := 2.0
const CARD_RIGHT_MARGIN_BASE := 3.0
const CARD_MIN_SIZE := Vector2(24.0, 10.0)
const LEFT_PILLAR_Y_MARGIN_BASE := 5.0
const COMMANDO_FIREARM_PANEL_GAP_BASE := 14.0
const COMMANDO_FIREARM_PANEL_GAP_MIN := 8.0
const TRAY_SIDE_INSET := 0.08
const TRAY_CAP_INSET := 0.16
const TRAY_MAX_PILLAR_WIDTH_RATIO := 0.62
const TRAY_CARD_SHIFT := 0.20
static var _tray_fit_key: Array = []
static var _tray_fit_metrics: Dictionary = {}
const TOOLTIP_WIDTH_BASE := 168.0
const TOOLTIP_PADDING_BASE := 10.0
const TOOLTIP_GAP_BASE := 8.0
const TOOLTIP_LINE_SPACING_BASE := 4.0
const TOOLTIP_MAX_DESC_LINES := 2
const TOOLTIP_SCALE_MIN := 0.85
const TOOLTIP_SCALE_MAX := 1.15
const TOOLTIP_MIN_LEFT_WIDTH := 120.0
const SORT_ACTIVE_REMAINING := -0.001
const SORT_INACTIVE_REMAINING := 100000000.0
# 2분법 색 계약: 보스 스킬 카드 좌측 띠 = 붉은 띠(링펫 레일은 렌더러 쪽 청록).
const BOSS_SKILL_STRIP_COLOR := Color(0.86, 0.22, 0.24, 0.95)
# 피드백22-17 타격 발동 표식: 뻗은 황동 선 4개를 폐기하고 채움 다겹 타격 인장으로
# 교체한다. 카드가 이미 쓰는 상태 색과 겹치면 안 되는 자리다 — 시전=호박금
# (1.0,0.84,0.26), 준비=녹(0.40,0.86,0.58), 충전 엣지=노랑(1.0,0.86,0.34), 수호령 레일
# 코너 배지=하늘 청록(0.333,0.855,1.0). 구형 황동은 시전 호박금과 같은 계열이라
# 폐기하고, 남아 있으면서 "때리면 터진다"는 경고 의미와도 맞는 주사(朱砂) 계열로
# 옮긴다. 주사·잉걸·먹·백열 4색이 전부다. 표식은 상태가 아니라 분류이므로 맥동시키지
# 않는다(맥동은 카드 테두리가 소유). 밝기만 준비/충전/소진에 따라 정적으로 달라진다.
const HIT_MARK_INK := Color(0.075, 0.055, 0.045, 1.0)
const HIT_MARK_CINNABAR := Color(0.95, 0.29, 0.16, 1.0)
const HIT_MARK_EMBER := Color(1.0, 0.44, 0.18, 1.0)
const HIT_MARK_CORE := Color(1.0, 0.95, 0.88, 1.0)
# 표식은 스크립트 로드(부트/로딩) 시점에 절차적으로 한 번 굽는 ImageTexture 조각이다.
# 즉시모드 채움 다겹(draw_colored_polygon/draw_circle 37회)으로 그려 보고 실측한 결과
# 표식 하나당 424us 였다 — canvas_item_add_polygon 이 호출마다 폴리곤 버퍼를 새로 만든다.
# 구형 draw_line 8회가 5.4us 였으므로 겹을 유지한 채 비용만 죽이려면 굽는 수밖에 없다.
# 굽기는 픽셀 단위 합성이라 하드 링이 아니라 진짜 감쇠 광대·부드러운 다트 가장자리를 준다.
const HIT_MARK_BAKE_SIZE := 64
const HIT_MARK_BAKE_FEATHER_PX := 1.15
# 1) 어둠받침 — 밝은 스킬카드 아트 위에서 실루엣을 세우고 어두운 아트 위에서는 사라진다.
const HIT_MARK_SHADE_ALPHA := 0.66
const HIT_MARK_SHADE_INNER := 0.30
const HIT_MARK_SHADE_OUTER := 1.00
# 2) 주사 광대 — 가우시안 감쇠. 알파와 시그마(half 기준 비율).
const HIT_MARK_BLOOM_ALPHA := 0.50
const HIT_MARK_BLOOM_SIGMA := 0.30
# 3) 파열 다트. Vector2(끝 반경, 밑변 반폭), 전부 half 기준 비율.
#    대각이 길어 X 실루엣 = 타격, 정방향은 짧은 보조광.
const HIT_MARK_LONG_INK := Vector2(1.00, 0.260)
const HIT_MARK_LONG_BODY := Vector2(0.94, 0.190)
const HIT_MARK_LONG_EMBER := Vector2(0.86, 0.125)
const HIT_MARK_LONG_CORE := Vector2(0.74, 0.075)
const HIT_MARK_SHORT_INK := Vector2(0.80, 0.185)
const HIT_MARK_SHORT_BODY := Vector2(0.74, 0.125)
const HIT_MARK_SHORT_EMBER := Vector2(0.66, 0.075)
const HIT_MARK_INK_STAR_ALPHA := 0.92
# 4) 핵: 주사 blob 위 백열 blob.
const HIT_MARK_CORE_SIGMA := 0.10
const HIT_MARK_MID_SIGMA := 0.19
# 5) 빛점: 대각 다트 끝에 얹는 불티. Vector3(중심거리, 시그마, 알파).
const HIT_MARK_TIP_SPARK := Vector3(0.70, 0.075, 0.85)
# 표식 밝기. 준비/시전=점등, 충전 중=미점등, 소진=잔상. 상태 테두리와 달리 정적이다.
const HIT_MARK_INTENSITY_READY := 1.0
const HIT_MARK_INTENSITY_CHARGING := 0.72
const HIT_MARK_INTENSITY_USED := 0.38

# 구운 조각은 CanvasTexture 로 감싸 필터를 이 그리기에만 건다. 카드 렌더러의 공유
# CanvasItem 필터를 건드리면 같은 캔버스의 다른 드로우가 함께 바뀐다.
static var _hit_mark_texture: CanvasTexture = null
# 구운 원본 이미지를 들고 있는다. 헤드리스 씰이 GPU 왕복(Texture2D.get_image) 없이
# 픽셀을 검사할 수 있어야 "구웠다"가 공허 GREEN 이 되지 않는다.
static var _hit_mark_image: Image = null
static var _hit_mark_bake_usec := 0


static func _static_init() -> void:
	_hit_mark_texture = _bake_hit_mark_texture()


static func get_scale_factor(pillar_width: float) -> float:
	return maxf(0.0, pillar_width) / BASE_PILLAR_WIDTH


static func get_card_size(scale_factor: float) -> Vector2:
	return Vector2(
		maxf(CARD_MIN_SIZE.x, round(CARD_WIDTH_BASE * scale_factor)),
		maxf(CARD_MIN_SIZE.y, round(CARD_HEIGHT_BASE * scale_factor))
	)


static func get_card_gap(scale_factor: float) -> float:
	return maxf(1.0, round(CARD_GAP_BASE * scale_factor))


static func get_right_margin(scale_factor: float) -> float:
	return maxf(1.0, round(CARD_RIGHT_MARGIN_BASE * scale_factor))


static func get_left_pillar_y_margin(scale_factor: float) -> float:
	return maxf(2.0, round(LEFT_PILLAR_Y_MARGIN_BASE * scale_factor))


static func is_wide(context: Dictionary) -> bool:
	var size: Vector2 = context.get("game_size", Vector2.ZERO)
	return PlayfieldWidthPolicy.is_full_bleed(size.x * 750.0 / maxf(0.001, size.y))


static func get_card_pillar_width(offset: Vector2, size: Vector2) -> float:
	if PlayfieldWidthPolicy.is_full_bleed(size.x * 750.0 / maxf(0.001, size.y)):
		return FieldLayout.PILLAR_UI_SURFACE_LEFT_SIZE.x * size.y / 750.0
	return maxf(0.0, offset.x)


static func get_wide_card_x(context: Dictionary, card_width: float) -> float:
	var offset: Vector2 = context.get("game_offset", Vector2.ZERO)
	var size: Vector2 = context.get("game_size", Vector2.ZERO)
	var scale := size.y / 750.0
	var anchors := FieldLayout.get_field_anchors(size.x / maxf(0.001, scale), 750.0, "smasher")
	return offset.x + float(anchors.boss_card_origin.x) * scale + card_width * TRAY_SIDE_INSET


static func get_card_metrics(pillar_width: float) -> Dictionary:
	var scale_factor: float = get_scale_factor(pillar_width)
	return {
		"scale_factor": scale_factor,
		"card_size": get_card_size(scale_factor),
		"card_gap": get_card_gap(scale_factor),
		"margin_x": get_right_margin(scale_factor),
		"margin_y": get_left_pillar_y_margin(scale_factor),
	}


static func get_stack_rect(rects: Array) -> Rect2:
	var result := Rect2()
	for value: Variant in rects:
		if value is Rect2:
			result = result.merge(value) if result.has_area() else value
	return result


static func resolve_tray_stack_start_y(
	game_offset: Vector2, pillar_height: float, cards_height: float,
	margin_y: float, card_x: float, card_width: float,
	scale_factor: float, avoid_rect: Rect2, cap_width: float = -1.0, wide: bool = false
) -> float:
	# margin_y is the reserved top boundary, including currency/owned perks.
	# Centre in the free interval; move up before asking the metrics owner to fit.
	var cap := (card_width if cap_width < 0.0 else cap_width) * TRAY_CAP_INSET
	var top_limit := game_offset.y + margin_y
	if wide:
		return top_limit + cap
	var safe_bottom := game_offset.y + pillar_height - get_left_pillar_y_margin(scale_factor)
	var lane := Rect2(card_x - card_width * (TRAY_CARD_SHIFT + TRAY_SIDE_INSET), game_offset.y,
		card_width * (1.0 + 2.0 * TRAY_SIDE_INSET), pillar_height)
	if avoid_rect.has_area() and rects_overlap_x(lane, avoid_rect):
		safe_bottom = minf(safe_bottom, avoid_rect.position.y - get_commando_firearm_panel_gap(scale_factor))
	var total_h := cards_height + cap * 2.0
	return maxf(top_limit, floor((top_limit + safe_bottom - total_h) * 0.5)) + cap


static func fit_tray_card_metrics(metrics: Dictionary, context: Dictionary, count: int, avoid_rect: Rect2) -> Dictionary:
	var offset: Vector2 = context.get("game_offset", Vector2.ZERO)
	var game_size: Vector2 = context.get("game_size", Vector2.ZERO)
	var key: Array = [offset, game_size, count, avoid_rect, context.get("boss_skill_card_top_limit"), metrics]
	if key == _tray_fit_key:
		return _tray_fit_metrics
	_tray_fit_key = key
	var result := metrics.duplicate()
	var base_size: Vector2 = metrics.card_size
	var scale: float = metrics.scale_factor
	var top_limit := maxf(offset.y + float(metrics.margin_y),
		float(context.get("boss_skill_card_top_limit", offset.y + FieldLayout.CURRENCY_BAND_BOTTOM_BASE * game_size.y / 750.0)))
	var lane := Rect2(offset.x - base_size.x * (1.0 + TRAY_CARD_SHIFT + TRAY_SIDE_INSET) - float(metrics.margin_x),
		offset.y, base_size.x * (1.0 + TRAY_SIDE_INSET * 2.0), game_size.y)
	if is_wide(context):
		var hud_scale := game_size.y / 750.0
		var anchors := FieldLayout.get_field_anchors(game_size.x / hud_scale, 750.0, "smasher", 5, 3, (top_limit - offset.y) / hud_scale)
		top_limit = offset.y + float(anchors.boss_card_origin.y) * hud_scale
		lane.position.x = get_wide_card_x(context, base_size.x) - base_size.x * TRAY_SIDE_INSET
	var bottom := offset.y + game_size.y - float(metrics.margin_y)
	if avoid_rect.has_area() and rects_overlap_x(lane, avoid_rect):
		bottom = minf(bottom, avoid_rect.position.y - get_commando_firearm_panel_gap(scale))
	# Fixed caps retain their source proportions while the card body/pitch fits.
	var cards_height := float(count) * base_size.y + float(maxi(0, count - 1)) * float(metrics.card_gap)
	var available := maxf(0.0, bottom - top_limit - base_size.x * TRAY_CAP_INSET * 2.0)
	var minimum_fit := maxf(CARD_MIN_SIZE.x / base_size.x, CARD_MIN_SIZE.y / base_size.y)
	var fit := clampf(available / maxf(1.0, cards_height), minimum_fit, 1.0)
	result["card_size"] = base_size * fit
	result["card_gap"] = float(metrics.card_gap) * fit
	result["margin_y"] = top_limit - offset.y
	result["tray_cap_width"] = base_size.x
	result["fit"] = fit
	result["top_limit"] = top_limit
	result["safe_bottom"] = bottom
	result.make_read_only()
	_tray_fit_metrics = result
	return result


# HUD 범퍼용 카드 게시(층 공용): 렌더러의 build_card_layout 과 같은 hud_context 로 카드 rect 를 만들어
# {"tray": 트레이 rect, "cards": [{skill_id, cooldown_key, rect}]} 를 돌려준다. 렌더러가 마지막으로 그린
# rect(hud_obstacle_rects)를 게시하면 셔플 중에도 그 자리를 쓴다. 표시 rect = 충돌 rect 계약의 단일 원천.
static func build_obstacle_cards(renderer: Object, hud_context: Dictionary, cooldown_key: String) -> Dictionary:
	if renderer == null or not renderer.has_method("build_card_layout"):
		return {}
	var layout: Dictionary = renderer.build_card_layout(hud_context)
	if layout.is_empty():
		return {}
	var entries: Array = layout.get("entries", [])
	var rects: Array = layout.get("rects", [])
	var displayed_value: Variant = renderer.get("hud_obstacle_rects")
	var displayed: Dictionary = displayed_value if displayed_value is Dictionary else {}
	var cards: Array[Dictionary] = []
	for index in range(mini(entries.size(), rects.size())):
		var id := str(entries[index].get("id", ""))
		cards.append({"skill_id": id, "cooldown_key": cooldown_key, "rect": displayed.get(id, rects[index])})
	return {"tray": get_tray_rect(layout.get("stack_rect", get_stack_rect(rects)), hud_context), "cards": cards}


static func get_tray_rect(stack: Rect2, context: Dictionary) -> Rect2:
	if not stack.has_area():
		return Rect2()
	# card width + source-measured frame insets, never a constant card count.
	var card_width := stack.size.x
	var offset: Vector2 = context.get("game_offset", Vector2.ZERO)
	var game_size: Vector2 = context.get("game_size", Vector2.ZERO)
	var cap := get_card_size(get_scale_factor(get_card_pillar_width(offset, game_size))).x * TRAY_CAP_INSET
	var frame := stack.grow_individual(card_width * TRAY_SIDE_INSET, cap, card_width * TRAY_SIDE_INSET, cap)
	if is_wide(context):
		return frame.intersection(Rect2(offset, game_size))
	return frame.intersection(Rect2(Vector2(0, offset.y), Vector2(offset.x, game_size.y)))


static func should_draw_trigger_marker(skill: Dictionary) -> bool:
	return str(skill.get("trigger_type", "")) == BossSkillTriggerClass.TRIGGER_ON_BOSS_HIT


static func get_trigger_marker_bounds(card_rect: Rect2, scale_factor: float) -> Rect2:
	var marker_size := maxf(7.0, round(7.0 * maxf(0.75, scale_factor)))
	var inset := maxf(1.0, round(1.0 * maxf(0.75, scale_factor)))
	return Rect2(
		Vector2(card_rect.end.x - marker_size - inset, card_rect.position.y + inset),
		Vector2(marker_size, marker_size)
	)


static func get_trigger_marker_intensity(skill: Dictionary) -> float:
	var status: String = str(skill.get("status", ""))
	if status == "used" or bool(skill.get("used", false)):
		return HIT_MARK_INTENSITY_USED
	if status == "ready" or status == "casting" or bool(skill.get("ready", false)):
		return HIT_MARK_INTENSITY_READY
	return HIT_MARK_INTENSITY_CHARGING


static func get_trigger_marker_texture() -> CanvasTexture:
	# _static_init 이 이미 구웠다. null 이면 스크립트 초기화가 깨진 것이므로 여기서
	# 다시 굽되(조용한 무표식 방지) 그 사건 자체가 계약 위반이다.
	if _hit_mark_texture == null:
		_hit_mark_texture = _bake_hit_mark_texture()
	return _hit_mark_texture


static func get_hit_mark_bake_report_for_tests() -> Dictionary:
	var texture := get_trigger_marker_texture()
	var diffuse: Texture2D = texture.diffuse_texture if texture != null else null
	return {
		"bake_usec": _hit_mark_bake_usec,
		"size": diffuse.get_size() if diffuse != null else Vector2.ZERO,
		"image": _hit_mark_image,
		"texture_filter": texture.texture_filter if texture != null else -1,
	}


static func draw_trigger_marker(canvas: CanvasItem, skill: Dictionary, card_rect: Rect2, scale_factor: float) -> void:
	if canvas == null or not should_draw_trigger_marker(skill):
		return
	var texture := get_trigger_marker_texture()
	if texture == null:
		return
	var bounds := get_trigger_marker_bounds(card_rect, scale_factor)
	if bounds.size.x <= 0.0:
		return
	# 구운 조각 한 장이 전부다. 밝기는 상태별 모듈레이트로만 갈린다.
	canvas.draw_texture_rect(texture, bounds, false, Color(1.0, 1.0, 1.0, get_trigger_marker_intensity(skill)))


static func _bake_hit_mark_texture() -> CanvasTexture:
	var start_usec := Time.get_ticks_usec()
	var size := HIT_MARK_BAKE_SIZE
	var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	var center := float(size) * 0.5
	var feather: float = HIT_MARK_BAKE_FEATHER_PX / center
	# 표식은 D4 대칭이므로 1/8 쐐기만 계산하고 나머지 7개는 그대로 비춘다.
	for px in range(int(center), size):
		var u: float = (float(px) + 0.5 - center) / center
		var mirror_x: int = size - 1 - px
		for py in range(int(center), px + 1):
			var v: float = (float(py) + 0.5 - center) / center
			var texel := _sample_hit_mark(u, v, feather)
			if texel.a <= 0.0:
				continue
			var mirror_y: int = size - 1 - py
			image.set_pixel(px, py, texel)
			image.set_pixel(py, px, texel)
			image.set_pixel(mirror_x, py, texel)
			image.set_pixel(mirror_y, px, texel)
			image.set_pixel(px, mirror_y, texel)
			image.set_pixel(py, mirror_x, texel)
			image.set_pixel(mirror_x, mirror_y, texel)
			image.set_pixel(mirror_y, mirror_x, texel)
	_hit_mark_image = image
	var canvas_texture := CanvasTexture.new()
	canvas_texture.diffuse_texture = ImageTexture.create_from_image(image)
	# 밉맵 없이 LINEAR 로 그린다. 실제 마커는 11~72px 이고 구운 64px 대비 최대 1.8배
	# 축소뿐이라, 밉맵 블러보다 겹의 날을 살리는 쪽이 즉독에 유리했다(실창 캡처 대조).
	# 필터를 CanvasTexture 에 걸어야 카드 렌더러의 공유 CanvasItem 필터를 건드리지 않는다.
	canvas_texture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_hit_mark_bake_usec = Time.get_ticks_usec() - start_usec
	return canvas_texture


static func _sample_hit_mark(u: float, v: float, feather: float) -> Color:
	var radius: float = sqrt(u * u + v * v)
	if radius > 1.0:
		return Color(0.0, 0.0, 0.0, 0.0)
	# 쐐기 안에서는 정방향(+X) 스파이크와 대각(45도) 스파이크 둘만 유효하다.
	var along_short: float = u
	var perp_short: float = absf(v)
	var along_long: float = (u + v) * 0.70710678
	var perp_long: float = absf(u - v) * 0.70710678
	var ink_star: float = maxf(
		_hit_mark_spike(along_long, perp_long, HIT_MARK_LONG_INK, feather),
		_hit_mark_spike(along_short, perp_short, HIT_MARK_SHORT_INK, feather)
	)
	var body_star: float = maxf(
		_hit_mark_spike(along_long, perp_long, HIT_MARK_LONG_BODY, feather),
		_hit_mark_spike(along_short, perp_short, HIT_MARK_SHORT_BODY, feather)
	)
	var ember_star: float = maxf(
		_hit_mark_spike(along_long, perp_long, HIT_MARK_LONG_EMBER, feather),
		_hit_mark_spike(along_short, perp_short, HIT_MARK_SHORT_EMBER, feather)
	)
	var core_star: float = _hit_mark_spike(along_long, perp_long, HIT_MARK_LONG_CORE, feather)
	var texel := Color(0.0, 0.0, 0.0, 0.0)
	# 1) 어둠받침 + 다트 먹 backing
	var vignette: float = HIT_MARK_SHADE_ALPHA * (1.0 - smoothstep(HIT_MARK_SHADE_INNER, HIT_MARK_SHADE_OUTER, radius))
	texel = _hit_mark_over(texel, HIT_MARK_INK, maxf(vignette, HIT_MARK_INK_STAR_ALPHA * ink_star))
	# 2) 주사 광대
	texel = _hit_mark_over(texel, HIT_MARK_CINNABAR, HIT_MARK_BLOOM_ALPHA * _hit_mark_gauss(radius, HIT_MARK_BLOOM_SIGMA))
	# 3) 파열 몸통 / 잉걸
	texel = _hit_mark_over(texel, HIT_MARK_CINNABAR, maxf(body_star, _hit_mark_gauss(radius, HIT_MARK_MID_SIGMA)))
	texel = _hit_mark_over(texel, HIT_MARK_EMBER, ember_star)
	# 4) 백열 핵 + 심
	texel = _hit_mark_over(texel, HIT_MARK_CORE, maxf(core_star, _hit_mark_gauss(radius, HIT_MARK_CORE_SIGMA)))
	# 5) 빛점 — 대각 다트 끝 불티
	var tip_offset: float = along_long - HIT_MARK_TIP_SPARK.x
	var tip: float = HIT_MARK_TIP_SPARK.z * _hit_mark_gauss(sqrt(tip_offset * tip_offset + perp_long * perp_long), HIT_MARK_TIP_SPARK.y)
	texel = _hit_mark_over(texel, HIT_MARK_CORE, tip)
	return texel


static func _hit_mark_spike(along: float, perp: float, shape: Vector2, feather: float) -> float:
	if along <= 0.0 or along >= shape.x:
		return 0.0
	var width: float = shape.y * (1.0 - along / shape.x)
	if width <= 0.0:
		return 0.0
	return clampf((width - perp) / maxf(feather, 0.0001), 0.0, 1.0)


static func _hit_mark_gauss(distance: float, sigma: float) -> float:
	if sigma <= 0.0:
		return 0.0
	var t: float = distance / sigma
	return exp(-t * t)


static func _hit_mark_over(below: Color, tone: Color, alpha: float) -> Color:
	var source: float = clampf(alpha, 0.0, 1.0)
	if source <= 0.0:
		return below
	var out_alpha: float = source + below.a * (1.0 - source)
	if out_alpha <= 0.0:
		return Color(0.0, 0.0, 0.0, 0.0)
	var keep: float = below.a * (1.0 - source)
	return Color(
		(tone.r * source + below.r * keep) / out_alpha,
		(tone.g * source + below.g * keep) / out_alpha,
		(tone.b * source + below.b * keep) / out_alpha,
		out_alpha
	)


static func get_commando_firearm_panel_gap(scale_factor: float) -> float:
	return maxf(COMMANDO_FIREARM_PANEL_GAP_MIN, round(COMMANDO_FIREARM_PANEL_GAP_BASE * maxf(0.0, scale_factor)))


static func get_tooltip_scale(scale_factor: float) -> float:
	return clampf(scale_factor, TOOLTIP_SCALE_MIN, TOOLTIP_SCALE_MAX)


static func get_mouse_position(canvas: CanvasItem) -> Vector2:
	if canvas == null:
		return Vector2(-100000.0, -100000.0)
	var viewport: Viewport = canvas.get_viewport()
	if viewport == null:
		return Vector2(-100000.0, -100000.0)
	return viewport.get_mouse_position()


static func compare_skill_entries_by_next_activation(a: Dictionary, b: Dictionary) -> bool:
	var remaining_a: float = get_skill_entry_next_activation_sort_value(a)
	var remaining_b: float = get_skill_entry_next_activation_sort_value(b)
	if not is_equal_approx(remaining_a, remaining_b):
		return remaining_a < remaining_b
	var priority_a: int = get_skill_entry_status_sort_priority(a)
	var priority_b: int = get_skill_entry_status_sort_priority(b)
	if priority_a != priority_b:
		return priority_a < priority_b
	return str(a.get("id", "")) < str(b.get("id", ""))


static func get_skill_entry_next_activation_sort_value(skill: Dictionary) -> float:
	var status: String = str(skill.get("status", "charging"))
	if bool(skill.get("used", false)) or status == "used" or status == "locked":
		return SORT_INACTIVE_REMAINING
	if bool(skill.get("active", false)) or status == "casting" or status == "inferno_charge":
		return SORT_ACTIVE_REMAINING
	if bool(skill.get("ready", false)) or status == "ready":
		return 0.0
	if _has_numeric_value(skill, "sort_remaining"):
		return maxf(0.0, float(skill.get("sort_remaining", 0.0)))
	if _has_numeric_value(skill, "next_activation_remaining"):
		return maxf(0.0, float(skill.get("next_activation_remaining", 0.0)))
	if _has_numeric_value(skill, "cooldown_remaining"):
		return maxf(0.0, float(skill.get("cooldown_remaining", 0.0)))
	if _has_numeric_value(skill, "remaining"):
		return maxf(0.0, float(skill.get("remaining", 0.0)))
	var progress: float = clampf(float(skill.get("progress", 0.0)), 0.0, 1.0)
	if _has_numeric_value(skill, "cooldown_total"):
		return maxf(0.0, (1.0 - progress) * maxf(0.0, float(skill.get("cooldown_total", 0.0))))
	if _has_numeric_value(skill, "total"):
		return maxf(0.0, (1.0 - progress) * maxf(0.0, float(skill.get("total", 0.0))))
	return maxf(0.0, 1.0 - progress)


static func get_skill_entry_status_sort_priority(skill: Dictionary) -> int:
	var status: String = str(skill.get("status", "charging"))
	if bool(skill.get("active", false)) or status == "casting" or status == "inferno_charge":
		return 0
	if bool(skill.get("ready", false)) or status == "ready":
		return 1
	if bool(skill.get("used", false)) or status == "used" or status == "locked":
		return 3
	return 2


# --- 툴팁 지연 드로우 ---
# 배틀 씬은 보스 카드 HUD(툴팁 포함) → 좌측 보유 무공 스트립 순으로 그리므로 즉시
# 모드에서는 스트립이 카드 옆 툴팁을 덮는다(2026-09-13 사용자 지적). 자리는 그대로
# 두고 그리기만 미룬다: battle_scene_drawer 가 보스 HUD 패스 앞에서 창을 열고
# (begin) 스트립 다음에 비운다(flush). 창이 닫혀 있으면(필러 오버레이 경로 등)
# 예전처럼 그 자리에서 바로 그린다. 리테인드 모드는 255 슬롯 자식이 이미 위에
# 있으므로 미루지 않는다. 한 프레임에 호버 카드는 하나지만 순서 보존을 위해 배열.
static var _tooltip_deferral_open := false
static var _deferred_tooltip_draws: Array[Callable] = []


static func begin_tooltip_deferral() -> void:
	_tooltip_deferral_open = true
	_deferred_tooltip_draws.clear()


# draw 는 canvas 하나를 받는 Callable(나머지 인자는 bind). 창이 열려 있을 때만
# 받아 두고 true 를 돌려준다; false 면 호출자가 즉시 그린다.
static func defer_tooltip_draw(draw: Callable) -> bool:
	if not _tooltip_deferral_open or not draw.is_valid():
		return false
	_deferred_tooltip_draws.append(draw)
	return true


static func has_deferred_tooltip() -> bool:
	return not _deferred_tooltip_draws.is_empty()


static func flush_deferred_tooltip(canvas: CanvasItem) -> void:
	var draws: Array[Callable] = _deferred_tooltip_draws.duplicate()
	_deferred_tooltip_draws.clear()
	_tooltip_deferral_open = false
	if canvas == null:
		return
	for draw in draws:
		if draw.is_valid():
			draw.call(canvas)


static func draw_skill_tooltip(
	canvas: CanvasItem,
	skill: Dictionary,
	card_rect: Rect2,
	view_size: Vector2,
	pillar_width: float,
	tooltip_info: Dictionary,
	scale_factor: float,
	style: Dictionary = {}
) -> void:
	if RetainedHud.is_active(canvas):
		var key: Array = [skill, card_rect, view_size, pillar_width, tooltip_info, scale_factor, style, ThemeDB.fallback_font, LanguageSettings.get_language()]
		if not RetainedHud.reuse(canvas, 255, key):
			RetainedHud.dispatch(canvas, 255, draw_skill_tooltip_immediate, [skill, card_rect, view_size, pillar_width, tooltip_info, scale_factor, style], key)
		return
	if defer_tooltip_draw(draw_skill_tooltip_immediate.bind(skill, card_rect, view_size, pillar_width, tooltip_info, scale_factor, style)):
		return
	draw_skill_tooltip_immediate(canvas, skill, card_rect, view_size, pillar_width, tooltip_info, scale_factor, style)


static func draw_skill_tooltip_immediate(
	canvas: CanvasItem,
	skill: Dictionary,
	card_rect: Rect2,
	view_size: Vector2,
	pillar_width: float,
	tooltip_info: Dictionary,
	scale_factor: float,
	style: Dictionary = {}
) -> void:
	var font: Font = ThemeDB.fallback_font
	if canvas == null or font == null or view_size.x <= 0.0 or view_size.y <= 0.0:
		return
	var info: Dictionary = _build_tooltip_info(skill, tooltip_info)
	if str(info.get("name", "")).is_empty() and str(info.get("description", "")).is_empty():
		return

	var tooltip_scale: float = get_tooltip_scale(scale_factor)
	var gap: float = maxf(4.0, round(TOOLTIP_GAP_BASE * tooltip_scale))
	var left_available: float = maxf(0.0, card_rect.position.x - gap - 6.0)
	var width: float = TOOLTIP_WIDTH_BASE * tooltip_scale
	if left_available >= TOOLTIP_MIN_LEFT_WIDTH:
		width = minf(width, left_available)
	var padding: float = TOOLTIP_PADDING_BASE * tooltip_scale
	var line_gap: float = TOOLTIP_LINE_SPACING_BASE * tooltip_scale
	var title_size: int = max(13, int(round(15.0 * tooltip_scale)))
	var normal_size: int = max(10, int(round(11.0 * tooltip_scale)))
	var small_size: int = max(9, int(round(9.0 * tooltip_scale)))
	var max_text_width: float = width - padding * 2.0
	var max_desc_lines: int = max(1, int(style.get("max_desc_lines", TOOLTIP_MAX_DESC_LINES)))
	var desc_lines: Array[String] = _wrap_text(LanguageSettings.translate_text(str(info.get("description", ""))), font, normal_size, max_text_width, max_desc_lines)
	var status_text: String = _get_tooltip_status_text(skill, style)
	var meta_text: String = _build_meta_text(LanguageSettings.translate_text(str(info.get("trigger", ""))), LanguageSettings.translate_text(str(info.get("cooldown", ""))), str(style.get("meta_separator", " / ")))
	var title_h: float = 20.0 * tooltip_scale
	var meta_h: float = 17.0 * tooltip_scale if not meta_text.is_empty() else 0.0
	var line_h: float = 14.0 * tooltip_scale
	var height: float = padding * 2.0 + title_h + meta_h + float(desc_lines.size()) * (line_h + line_gap)
	height = maxf(58.0 * tooltip_scale, height)

	var pos := Vector2(card_rect.position.x - width - gap, card_rect.position.y + card_rect.size.y * 0.5 - height * 0.5)
	if pos.x < 6.0:
		pos.x = minf(card_rect.end.x + gap, view_size.x - width - 6.0)
	if pos.x < pillar_width and pos.x + width > pillar_width and card_rect.position.x - width - gap >= 6.0:
		pos.x = card_rect.position.x - width - gap
	pos.y = clampf(pos.y, 6.0, maxf(6.0, view_size.y - height - 6.0))
	var rect := Rect2(pos, Vector2(width, height))

	var skill_color: Color = _as_color(skill.get("color", Color(1.0, 0.76, 0.18, 1.0)), Color(1.0, 0.76, 0.18, 1.0))
	var background_color: Color = _as_color(style.get("background_color", Color(0.055, 0.045, 0.065, 0.94)), Color(0.055, 0.045, 0.065, 0.94))
	var inner_color: Color = _as_color(style.get("inner_color", Color(0.14, 0.10, 0.12, 0.54)), Color(0.14, 0.10, 0.12, 0.54))
	canvas.draw_rect(rect, background_color)
	canvas.draw_rect(Rect2(rect.position + Vector2(2.0, 2.0), rect.size - Vector2(4.0, 4.0)), inner_color, false, maxf(1.0, round(1.0 * tooltip_scale)))
	canvas.draw_rect(rect, Color(skill_color.r, skill_color.g, skill_color.b, 0.78), false, maxf(1.0, round(1.5 * tooltip_scale)))

	var cursor_y: float = pos.y + padding
	_draw_text(canvas, font, Vector2(pos.x + padding, cursor_y), LanguageSettings.translate_text(str(info.get("name", ""))), title_size, Color(1.0, 0.92, 0.74, 1.0))
	var status_size: Vector2 = font.get_string_size(status_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, small_size)
	_draw_text(
		canvas,
		font,
		Vector2(pos.x + width - padding - status_size.x, cursor_y + 2.0 * tooltip_scale),
		status_text,
		small_size,
		_get_status_color(skill, style)
	)
	cursor_y += title_h
	if not meta_text.is_empty():
		_draw_text(canvas, font, Vector2(pos.x + padding, cursor_y), meta_text, small_size, Color(0.88, 0.76, 0.60, 1.0))
		cursor_y += meta_h
	for line in desc_lines:
		_draw_text(canvas, font, Vector2(pos.x + padding, cursor_y), line, normal_size, Color(0.88, 0.86, 0.80, 1.0))
		cursor_y += line_h + line_gap


static func resolve_stack_start_y(
	game_offset: Vector2,
	pillar_h: float,
	total_h: float,
	margin_y: float,
	card_x: float,
	card_w: float,
	scale_factor: float,
	avoid_rect: Rect2 = Rect2()
) -> float:
	var start_y: float = game_offset.y + maxf(margin_y, floor((pillar_h - total_h) * 0.5))
	if avoid_rect.size.x > 0.0 and avoid_rect.size.y > 0.0:
		var card_lane := Rect2(Vector2(card_x, game_offset.y), Vector2(card_w, pillar_h))
		if rects_overlap_x(card_lane, avoid_rect):
			var safe_bottom: float = avoid_rect.position.y - get_commando_firearm_panel_gap(scale_factor)
			if start_y + total_h > safe_bottom:
				start_y = safe_bottom - total_h
	return floor(maxf(game_offset.y + margin_y, start_y))


static func rects_overlap_x(a: Rect2, b: Rect2) -> bool:
	return a.position.x < b.end.x and b.position.x < a.end.x


# --- Skill-card reorder "shuffle" motion (single-sourced, v2 timed tween) ----
# 스킬카드 정렬(다음 발동 순)이 바뀔 때 카드게임에서 카드를 뽑아 옮겨 꽂는 듯한
# 셔플 모션. v1은 감쇠 스프링 + |vy| 비례 리프트였는데, 오버슈트 정점에서 vy가
# 0을 지나며 리프트가 꺼졌다 켜지는 더블펌프(중간 버벅거림)가 있어 폐기했다.
# v2는 고정 시간 트윈: easeInOutCubic으로 단조 이동(오버슈트 0) + 리프트는
# 이동 "진행률"의 사인 아치 sin(p*PI)라 구조적으로 단일 아치 — 버벅거림 불가.
# 위로 가는 카드에 리프트 배율을 더 줘 스왑 시 두 카드가 좌우로 벌어지며
# 지나간다(리플감). 리프트는 항상 왼쪽(필러 안쪽)이라 플레이필드 침범 없음.
# 상태는 호출부 소유 Dictionary(store)에 카드 id별 sub-dict로 저장.
const SHUFFLE_DURATION := 0.38            # 재정렬 트윈 시간(초)
const SHUFFLE_LIFT_MAX_BASE := 7.0        # 최대 가로 리프트(base px @ scale 1)
const SHUFFLE_LIFT_DIR_BIAS := 0.5        # 위로 가는 카드 추가 리프트 배율(스왑 좌우 분리)
const SHUFFLE_LIFT_TRAVEL_REF_BASE := 11.0  # 이 이동거리(base px)에서 리프트 100% (미세 재정렬은 살짝만)
const SHUFFLE_RETARGET_EPS := 0.5         # 목표 y 변경 감지 임계(px)
const CARD_FILL_DURATION := 0.30          # 권위 fill 증가를 표시값이 따라가는 시간(초)
const CARD_FILL_EPS := 0.0001
const CARD_FILL_CRITICAL_DAMPING_STRENGTH := 12.0


# `store`: 렌더러 소유 Dictionary(카드 id → 트윈 상태). 반환:
#   {"x": 이번 프레임 x, "y": 이번 프레임 y, "motion": 0..1 이동 강도}.
# 정지 시 x==target_x, y==target_y로 정확히 수렴(정지 픽셀 기존과 동일).
# 시간 점프(스톨/탭 복귀)는 트윈이 그냥 완료될 뿐이라 폭주/NaN이 없다.
static func advance_card_shuffle(
	store: Dictionary,
	key: String,
	target_x: float,
	target_y: float,
	scale_factor: float,
	time_seconds: float
) -> Dictionary:
	var sf: float = maxf(0.25, scale_factor)
	var state: Variant = store.get(key)
	if not (state is Dictionary):
		# 새 카드 첫 등장: 목적지에 스냅(트윈 완료 상태로 시작).
		store[key] = {
			"from_y": target_y,
			"target_y": target_y,
			"t0": time_seconds - SHUFFLE_DURATION,
			"lift_from": 0.0,
			"up": false,
		}
		return {"x": target_x, "y": target_y, "motion": 0.0}

	var s: Dictionary = state
	# 현재(구 목표 기준) 표시 위치/리프트 — 재타겟 연속성의 기준점.
	var p_now: float = _shuffle_progress(s, time_seconds)
	var y_now: float = lerpf(float(s.get("from_y", target_y)), float(s.get("target_y", target_y)), _shuffle_ease(p_now))
	var lift_now: float = _shuffle_lift(s, p_now, sf)

	if absf(target_y - float(s.get("target_y", target_y))) > SHUFFLE_RETARGET_EPS:
		# 정렬이 바뀜: 현재 표시 위치에서 새 트윈 시작(위치·리프트 연속, 점프 없음).
		s["from_y"] = y_now
		s["target_y"] = target_y
		s["t0"] = time_seconds
		s["lift_from"] = lift_now
		s["up"] = target_y < y_now

	var p: float = _shuffle_progress(s, time_seconds)
	var y: float = lerpf(float(s.get("from_y", target_y)), float(s.get("target_y", target_y)), _shuffle_ease(p))
	var lift: float = _shuffle_lift(s, p, sf)
	if p >= 1.0:
		y = float(s.get("target_y", target_y))
		lift = 0.0
	return {"x": target_x - lift, "y": y, "motion": sin(clampf(p, 0.0, 1.0) * PI)}


static func _shuffle_progress(s: Dictionary, time_seconds: float) -> float:
	return clampf((time_seconds - float(s.get("t0", time_seconds))) / SHUFFLE_DURATION, 0.0, 1.0)


# easeInOutCubic: 살짝 모았다가 미끄러져 들어가 감속 안착. 단조라 오버슈트 없음.
static func _shuffle_ease(p: float) -> float:
	if p < 0.5:
		return 4.0 * p * p * p
	var q: float = -2.0 * p + 2.0
	return 1.0 - q * q * q * 0.5


static func _shuffle_lift(s: Dictionary, p: float, sf: float) -> float:
	if p >= 1.0:
		return 0.0
	var travel: float = absf(float(s.get("target_y", 0.0)) - float(s.get("from_y", 0.0)))
	# 한 칸(카드높이급) 이상 이동이면 풀 리프트, 미세 조정은 비례해 살짝만.
	var travel_norm: float = clampf(travel / (SHUFFLE_LIFT_TRAVEL_REF_BASE * sf), 0.0, 1.0)
	var dir_mult: float = 1.0 + (SHUFFLE_LIFT_DIR_BIAS if bool(s.get("up", false)) else 0.0)
	var arc: float = SHUFFLE_LIFT_MAX_BASE * sf * dir_mult * travel_norm * sin(p * PI)
	# 재타겟 직후엔 이전 리프트에서 이어받아 자연 감쇠(리프트 순간 점프 방지).
	return maxf(arc, float(s.get("lift_from", 0.0)) * (1.0 - p))


# `store`: 렌더러 소유 Dictionary(카드 id → 표시 fill 감쇠 상태).
# 증가에는 시간 간격 기반 임계 감쇠를 적용하고, 감소(스킬 사용/리셋)는 권위값에
# 즉시 스냅한다. 연속 증가 권위를 고정 길이 smoothstep으로 반복 재타겟하면
# 0.30초 경계마다 속도가 0으로 돌아가므로 현재 표시 속도를 상태에 보존한다.
# 단일 단조 시간원만 사용하며 draw 호출 간격이 벌어져도 실제 경과시간만큼 따라잡는다.
static func advance_card_fill(
	store: Dictionary,
	key: String,
	target_fill: float,
	time_seconds: float
) -> float:
	var target := clampf(target_fill, 0.0, 1.0)
	var state: Variant = store.get(key)
	if not (state is Dictionary):
		store[key] = {
			"target_fill": target,
			"display_fill": target,
			"display_velocity": 0.0,
			"last_time": time_seconds,
		}
		return target

	var s: Dictionary = state
	var previous_target := clampf(float(s.get("target_fill", target)), 0.0, 1.0)
	var previous_display := clampf(float(s.get("display_fill", previous_target)), 0.0, 1.0)
	var last_time := float(s.get("last_time", time_seconds))
	if time_seconds + CARD_FILL_EPS < last_time or target < previous_target - CARD_FILL_EPS:
		_snap_card_fill_state(s, target, time_seconds)
		return target

	var elapsed := clampf(time_seconds - last_time, 0.0, CARD_FILL_DURATION)
	var velocity := maxf(0.0, float(s.get("display_velocity", 0.0)))
	var displayed := previous_display
	if elapsed > 0.0 and target > previous_display + CARD_FILL_EPS:
		var omega := CARD_FILL_CRITICAL_DAMPING_STRENGTH / CARD_FILL_DURATION
		var decay := exp(-omega * elapsed)
		var displacement := previous_display - target
		var integration := (velocity + omega * displacement) * elapsed
		displayed = target + (displacement + integration) * decay
		velocity = (velocity - omega * integration) * decay
		displayed = clampf(displayed, previous_display, target)
		velocity = maxf(0.0, velocity)
	if target - displayed <= CARD_FILL_EPS:
		displayed = target
		velocity = 0.0
	s["target_fill"] = target
	s["display_fill"] = displayed
	s["display_velocity"] = velocity
	s["last_time"] = time_seconds
	return displayed


static func _snap_card_fill_state(state: Dictionary, target: float, time_seconds: float) -> void:
	state["target_fill"] = target
	state["display_fill"] = target
	state["display_velocity"] = 0.0
	state["last_time"] = time_seconds


# 정렬에서 사라진 카드의 트윈 상태 정리(렌더러별 _prune_queue_positions 공용화).
# `entries`의 각 항목은 "id" 키를 갖는 Dictionary를 기대한다.
static func prune_shuffle_store(store: Dictionary, entries: Array) -> void:
	_prune_card_store(store, entries, false)


# fill 상태에는 링펫 레일 카드를 절대 보관하지 않는다. 링펫은 자체 렌더러가
# 표시 진행을 소유하므로, 동일 레일에서 승하차해도 보스 카드 store가 새지 않는다.
static func prune_card_fill_store(store: Dictionary, entries: Array) -> void:
	_prune_card_store(store, entries, true)


# 셔플+fill을 함께 소유하는 7개 렌더러용 단일 패스 정리. 카드 목록은 한 번만
# 훑고, 링펫 id는 셔플에는 유지하되 보스 fill에서는 제거한다.
static func prune_card_stores(shuffle_store: Dictionary, fill_store: Dictionary, entries: Array) -> void:
	var active_keys := {}
	for entry in entries:
		if entry is Dictionary:
			var card: Dictionary = entry
			active_keys[str(card.get("id", ""))] = not bool(card.get("is_lingpet", false))
	for key in shuffle_store.keys():
		if not active_keys.has(str(key)):
			shuffle_store.erase(key)
	for key in fill_store.keys():
		if not bool(active_keys.get(str(key), false)):
			fill_store.erase(key)


static func _prune_card_store(store: Dictionary, entries: Array, exclude_lingpet: bool) -> void:
	var active_keys := {}
	for entry in entries:
		if entry is Dictionary:
			var card: Dictionary = entry
			if exclude_lingpet and bool(card.get("is_lingpet", false)):
				continue
			active_keys[str(card.get("id", ""))] = true
	for key in store.keys():
		if not active_keys.has(str(key)):
			store.erase(key)


static func _build_tooltip_info(skill: Dictionary, tooltip_info: Dictionary) -> Dictionary:
	var info: Dictionary = tooltip_info.duplicate(true)
	if not info.has("name") or str(info.get("name", "")).is_empty():
		info["name"] = str(skill.get("name", skill.get("label", skill.get("short_label", ""))))
	if not info.has("trigger") or str(info.get("trigger", "")).is_empty():
		info["trigger"] = _get_trigger_label(skill)
	if not info.has("cooldown") or str(info.get("cooldown", "")).is_empty():
		info["cooldown"] = _get_cooldown_label(info, skill)
	if not info.has("description"):
		info["description"] = str(skill.get("description", ""))
	return info


static func _get_trigger_label(skill: Dictionary) -> String:
	if skill.has("trigger") and not str(skill.get("trigger", "")).is_empty():
		return LanguageSettings.translate_text(str(skill.get("trigger", "")))
	if skill.has("trigger_label") and not str(skill.get("trigger_label", "")).is_empty():
		return LanguageSettings.translate_text(str(skill.get("trigger_label", "")))
	var trigger_type: String = str(skill.get("trigger_type", ""))
	match trigger_type:
		"auto", "auto_cooldown", "timer":
			return LanguageSettings.translate_text("자동")
		"instant":
			return LanguageSettings.translate_text("즉시 발동")
		"hit", "hit_cooldown", "boss_paddle_contact", "on_boss_hit":
			return LanguageSettings.translate_text("보스 타격")
	return ""


static func _get_cooldown_label(info: Dictionary, skill: Dictionary) -> String:
	if info.has("cooldown_seconds"):
		return _format_cooldown_label(float(info.get("cooldown_seconds", 0.0)))
	var total: float = float(skill.get("cooldown_total", skill.get("total", 0.0)))
	if total > 0.0:
		return _format_cooldown_label(total)
	return ""


static func _format_cooldown_label(value: float) -> String:
	var seconds_text := _format_seconds(value)
	if seconds_text.is_empty():
		return ""
	var language := LanguageSettings.get_language()
	if language == LanguageSettings.LANGUAGE_ENGLISH:
		return "Cooldown %s" % seconds_text
	if language == LanguageSettings.LANGUAGE_SPANISH:
		return "Recarga %s" % seconds_text
	if language == LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL:
		return "Recarga %s" % seconds_text
	if language == LanguageSettings.LANGUAGE_RUSSIAN:
		return "Перезарядка %s" % seconds_text
	if language == LanguageSettings.LANGUAGE_CHINESE:
		return "冷却%s" % seconds_text
	if language == LanguageSettings.LANGUAGE_JAPANESE:
		return "クールタイム%s" % seconds_text
	return "쿨타임 %s" % seconds_text


static func _format_seconds(value: float) -> String:
	if value <= 0.0:
		return ""
	var language := LanguageSettings.get_language()
	if abs(value - round(value)) < 0.05:
		if language == LanguageSettings.LANGUAGE_ENGLISH:
			return "%ds" % int(round(value))
		if language == LanguageSettings.LANGUAGE_SPANISH:
			return "%ds" % int(round(value))
		if language == LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL:
			return "%ds" % int(round(value))
		if language == LanguageSettings.LANGUAGE_RUSSIAN:
			return "%dс" % int(round(value))
		if language == LanguageSettings.LANGUAGE_CHINESE:
			return "%d秒" % int(round(value))
		if language == LanguageSettings.LANGUAGE_JAPANESE:
			return "%d秒" % int(round(value))
		return "%d초" % int(round(value))
	if language == LanguageSettings.LANGUAGE_ENGLISH:
		return "%.1fs" % value
	if language == LanguageSettings.LANGUAGE_SPANISH:
		return "%.1fs" % value
	if language == LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL:
		return "%.1fs" % value
	if language == LanguageSettings.LANGUAGE_RUSSIAN:
		return "%.1fс" % value
	if language == LanguageSettings.LANGUAGE_CHINESE:
		return "%.1f秒" % value
	if language == LanguageSettings.LANGUAGE_JAPANESE:
		return "%.1f秒" % value
	return "%.1f초" % value


# 공개 래퍼: 자체 툴팁을 그리는 스테이지(스테이지1·5)도 같은 규칙을 쓰게 한다.
# 쿨다운이 없는 카드(상호작용 권한형 링펫 카드 등)는 "트리거 · " 꼬리표나
# "쿨타임 0초"가 아니라 트리거만 남아야 한다.
static func build_meta_line(trigger_text: String, cooldown_text: String, separator: String) -> String:
	return _build_meta_text(trigger_text, cooldown_text, separator)


static func _build_meta_text(trigger_text: String, cooldown_text: String, separator: String) -> String:
	if trigger_text.is_empty():
		return cooldown_text
	if cooldown_text.is_empty():
		return trigger_text
	return "%s%s%s" % [trigger_text, separator, cooldown_text]


static func _get_tooltip_status_text(skill: Dictionary, style: Dictionary) -> String:
	var status: String = str(skill.get("status", "charging"))
	var status_labels: Variant = style.get("status_labels", {})
	if status_labels is Dictionary and (status_labels as Dictionary).has(status):
		return LanguageSettings.translate_text(str((status_labels as Dictionary).get(status, "")))
	if status == "inferno_charge":
		return LanguageSettings.translate_text("폭염 예열")
	if status == "casting":
		return LanguageSettings.translate_text("발동 중")
	if status == "used":
		return LanguageSettings.translate_text("사용됨")
	if status == "paused" or status == "waiting":
		return LanguageSettings.translate_text("대기")
	if status == "locked":
		return LanguageSettings.translate_text("잠김")
	if bool(skill.get("ready", false)) or status == "ready":
		return LanguageSettings.translate_text("준비 완료")
	var progress_percent := int(round(clampf(float(skill.get("progress", 0.0)), 0.0, 1.0) * 100.0))
	if LanguageSettings.get_language() == LanguageSettings.LANGUAGE_ENGLISH:
		return "Charge %d%%" % progress_percent
	if LanguageSettings.get_language() == LanguageSettings.LANGUAGE_SPANISH:
		return "Carga %d%%" % progress_percent
	if LanguageSettings.get_language() == LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL:
		return "Carga %d%%" % progress_percent
	if LanguageSettings.get_language() == LanguageSettings.LANGUAGE_RUSSIAN:
		return "Заряд %d%%" % progress_percent
	if LanguageSettings.get_language() == LanguageSettings.LANGUAGE_CHINESE:
		return "充能 %d%%" % progress_percent
	if LanguageSettings.get_language() == LanguageSettings.LANGUAGE_JAPANESE:
		return "チャージ %d%%" % progress_percent
	return "충전 %d%%" % progress_percent


static func _get_status_color(skill: Dictionary, style: Dictionary) -> Color:
	var status: String = str(skill.get("status", "charging"))
	var status_colors: Variant = style.get("status_colors", {})
	if status_colors is Dictionary and (status_colors as Dictionary).has(status):
		return _as_color((status_colors as Dictionary).get(status), Color(0.78, 0.72, 0.64, 1.0))
	if status == "inferno_charge":
		return Color(1.0, 0.44, 0.28, 1.0)
	if status == "casting":
		return Color(1.0, 0.84, 0.26, 1.0)
	if status == "used" or status == "locked":
		return Color(0.58, 0.55, 0.52, 1.0)
	if bool(skill.get("ready", false)) or status == "ready":
		return Color(0.48, 1.0, 0.64, 1.0)
	return Color(0.78, 0.72, 0.64, 1.0)


static func _wrap_text(text: String, font: Font, font_size: int, max_width: float, max_lines: int) -> Array[String]:
	var lines: Array[String] = []
	var current := ""
	for i in range(text.length()):
		var character: String = text.substr(i, 1)
		if character == "\n":
			if not current.strip_edges().is_empty():
				lines.append(current.strip_edges())
				if lines.size() >= max_lines:
					return lines
			current = ""
			continue
		if character == " " and current.is_empty():
			continue
		var candidate: String = current + character
		if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x <= max_width or current.is_empty():
			current = candidate
			continue
		lines.append(current.strip_edges())
		if lines.size() >= max_lines:
			return lines
		current = "" if character == " " else character
	if not current.strip_edges().is_empty() and lines.size() < max_lines:
		lines.append(current.strip_edges())
	return lines


static func _draw_text(canvas: CanvasItem, font: Font, pos: Vector2, text: String, font_size: int, color: Color) -> void:
	canvas.draw_string(font, pos + Vector2(1.0, 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color(0.0, 0.0, 0.0, minf(0.72, color.a)))
	canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


static func _as_color(value: Variant, fallback: Color = Color.WHITE) -> Color:
	if value is Color:
		return value
	return fallback


static func _has_numeric_value(source: Dictionary, key: String) -> bool:
	if not source.has(key):
		return false
	var value: Variant = source.get(key)
	var value_type := typeof(value)
	return value_type == TYPE_INT or value_type == TYPE_FLOAT


# 스킬카드 게이지 필 공용 draw (수정14 cover-crop 통일 복원): 카드 아트를
# 종횡비 보존 cover-crop으로 배치해 찌그러짐을 없애고, 어두운 백플레이트 위에
# 좌→우 fill 비율만큼 밝은 부분을 같은 비율의 소스 크롭으로 겹친다.
# draw_texture_rect_region은 픽셀 rect를 받으므로 UV 정규화 트랩과 무관.
static func draw_skillcard_gauge_fill(
	canvas: CanvasItem,
	rect: Rect2,
	texture: Texture2D,
	source_rect: Rect2,
	fill_ratio: float,
	back_modulate: Color,
	front_modulate: Color
) -> void:
	if canvas == null or texture == null or not rect.has_area():
		return
	var cover: Rect2 = _cover_crop_source(texture, source_rect, rect.size)
	canvas.draw_texture_rect_region(texture, rect, cover, back_modulate)
	var clamped: float = clampf(fill_ratio, 0.0, 1.0)
	if clamped <= 0.0:
		return
	var lit_rect := Rect2(rect.position, Vector2(rect.size.x * clamped, rect.size.y))
	var lit_source := Rect2(cover.position, Vector2(cover.size.x * clamped, cover.size.y))
	canvas.draw_texture_rect_region(texture, lit_rect, lit_source, front_modulate)


static func _cover_crop_source(texture: Texture2D, source_rect: Rect2, target_size: Vector2) -> Rect2:
	var source := source_rect
	if not source.has_area():
		source = Rect2(Vector2.ZERO, texture.get_size())
	var source_aspect: float = source.size.x / maxf(1.0, source.size.y)
	var target_aspect: float = target_size.x / maxf(1.0, target_size.y)
	var cropped := source
	if source_aspect > target_aspect:
		cropped.size.x = source.size.y * target_aspect
		cropped.position.x += (source.size.x - cropped.size.x) * 0.5
	else:
		cropped.size.y = source.size.x / maxf(0.01, target_aspect)
		cropped.position.y += (source.size.y - cropped.size.y) * 0.5
	return cropped

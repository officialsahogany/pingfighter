extends RefCounted

# 초식 소켓 강화 "구슬 채우기" 화면(docs/chosik_socket_upgrade_design.md §10.8, 사용자 2026-10-05
# "빈구슬이 하나씩 채워지면서 강화되는 느낌"). 무공 강화의 카드 비교·카드 연소 대신, 큰 초식 그림의 특징 부위에
# 빈 구슬 4개를 두고 한 단 올릴 때마다 다음 구슬로 빛이 흘러와 아래부터 차오른 뒤 섬광과 함께 아이콘 색이 한 단계 바뀐다.
# 강화 모달의 틀(제목·뒤로가기·확인 버튼)은 그대로 쓰고 카드 띠 자리만 이 화면이 그린다.
# 그리기 중에는 텍스처를 만들지 않는다: 유리알·채움·금테·빛 원판·물결 고리는 보상 화면 시작 프리웜에서 한 번 굽는다.
# 정적 HUD LOD·고주사율 LOD 에서는 맥동·불꽃 입자를 멈추고 차오름·섬광만 그린다(UI-004).

const ChosikSocketForgeLayout := preload("res://scripts/hud/chosik_socket_forge_layout.gd")
const ChosikSocketIconColorize := preload("res://scripts/characters/chosik_socket_icon_colorize.gd")
const OverlayTextRenderer := preload("res://scripts/hud/runtime_perk_overlay_text_renderer.gd")
const RuntimePerkTraditionalChrome := preload("res://scripts/hud/runtime_perk_traditional_chrome.gd")

# 채우기 연출 시간표(초). 상태(tower_reward_pick_state)가 같은 값으로 소리를 낸다.
const FILL_DURATION_SEC := 1.5
const FILL_FINAL_DURATION_SEC := 1.8 # 넷째 구슬(5단): 네 구슬이 함께 빛나는 박자를 더한다
const FILL_COMET_END_SEC := 0.42
const FILL_LIQUID_START_SEC := 0.30
const FILL_FLASH_SEC := 0.92
const FILL_FLASH_LEN_SEC := 0.40
const FILL_TINT_END_SEC := 1.22
const FILL_ROWS_START_SEC := 1.02
const FILL_ROWS_STEP_SEC := 0.07
const FILL_ROWS_FADE_SEC := 0.16

const REFERENCE_BAND_HEIGHT := 654.0 # 승인 크롬 원본의 카드 띠 높이(배율 기준)
const FULL_ICON_REGION := Rect2(0.0, 0.0, 1.0, 1.0)
const BEAD_TEXTURE_SIZE := 96
const DISC_TEXTURE_SIZE := 64
const SPARK_COUNT := 8

const HEADER_COLOR := Color(1.0, 0.88, 0.60)
const CAPTION_COLOR := Color(0.80, 0.67, 0.42)
const ROW_COLOR := Color(0.93, 0.89, 0.80)
const PREVIEW_ROW_COLOR := Color(0.78, 0.75, 0.68)
const DELTA_COLOR := Color(0.56, 0.93, 0.62)
const COMPLETION_COLOR := Color(1.0, 0.86, 0.52)
const GOLD_RIM := Color(0.74, 0.56, 0.26)

static var _glass: Texture2D = null
static var _fill: Texture2D = null
static var _rim: Texture2D = null
static var _disc: Texture2D = null
static var _ring: Texture2D = null
static var _halo: Texture2D = null

var _text: OverlayTextRenderer
var _last_receipt: Dictionary = {}


func _init(text: OverlayTextRenderer) -> void:
	_text = text


func get_last_receipt() -> Dictionary:
	return _last_receipt.duplicate(true)


static func is_prewarmed() -> bool:
	return _glass != null and _fill != null and _rim != null and _disc != null and _ring != null and _halo != null


static func clear_for_tests() -> void:
	_glass = null
	_fill = null
	_rim = null
	_disc = null
	_ring = null
	_halo = null


# 보상 화면 시작 때 부른다(그리기에서는 굽지 않음). 여섯 장 합쳐 약 4만 5천 화소.
static func prewarm() -> void:
	if is_prewarmed():
		return
	_glass = _bake_rgba(BEAD_TEXTURE_SIZE, "glass")
	_fill = _bake_rgba(BEAD_TEXTURE_SIZE, "fill")
	_rim = _bake_rgba(BEAD_TEXTURE_SIZE, "rim")
	_disc = _bake_la(DISC_TEXTURE_SIZE, "disc")
	_ring = _bake_la(BEAD_TEXTURE_SIZE, "ring")
	_halo = _bake_la(DISC_TEXTURE_SIZE, "halo")


static func fill_duration(final: bool) -> float:
	return FILL_FINAL_DURATION_SEC if final else FILL_DURATION_SEC


func draw(
	canvas: CanvasItem,
	forge: Dictionary,
	band_rect: Rect2,
	icon_renderer: Object,
	reduced_lod: bool
) -> Dictionary:
	_last_receipt = {}
	if canvas == null or forge.is_empty():
		return {}
	var uvs_value: Variant = forge.get("uvs", [])
	var layout := ChosikSocketForgeLayout.build(band_rect, uvs_value if uvs_value is Array else [])
	if layout.is_empty():
		return {}
	var scale := maxf(0.2, band_rect.size.y / REFERENCE_BAND_HEIGHT)
	var accent: Color = forge.get("accent", Color(1.0, 0.86, 0.52))
	var fill_value: Variant = forge.get("fill", {})
	var fill: Dictionary = fill_value if fill_value is Dictionary else {}
	var filling := bool(fill.get("active", false))
	var elapsed := float(fill.get("elapsed", 0.0))
	var final := bool(fill.get("final", false))
	var filling_index := int(fill.get("bead_index", -1)) if filling else -1
	var static_lod := reduced_lod or bool(forge.get("static_lod", false))
	var pulse := 0.5 if static_lod else 0.5 + 0.5 * sin(float(forge.get("time_sec", 0.0)) * 2.4)

	var center: Vector2 = layout["medallion_center"]
	var medallion_radius := float(layout["medallion_radius"])
	var icon_rect: Rect2 = layout["icon_rect"]
	_draw_disc(canvas, center, medallion_radius * 1.55, Color(accent.r, accent.g, accent.b, 0.13 + 0.04 * pulse))
	canvas.draw_circle(center, medallion_radius + 8.0 * scale, Color(44.0 / 255.0, 31.0 / 255.0, 20.0 / 255.0, 0.96))
	canvas.draw_circle(center, medallion_radius + 1.5, Color(17.0 / 255.0, 25.0 / 255.0, 30.0 / 255.0, 0.97))
	var tint_strength := _resolve_tint_strength(forge, filling, elapsed)
	var icon_source := _draw_icon(canvas, icon_renderer, str(forge.get("icon_id", forge.get("skill_id", ""))), icon_rect, forge.get("tint_rgb", Color.WHITE), tint_strength)
	RuntimePerkTraditionalChrome.draw_medallion_finish(canvas, center, medallion_radius, false, 1.0)
	canvas.draw_arc(center, medallion_radius + 3.0 * scale, 0.0, TAU, 96, GOLD_RIM, 3.0 * scale, true)
	canvas.draw_arc(center, medallion_radius - 3.0 * scale, 0.0, TAU, 96, Color(accent.r, accent.g, accent.b, 0.42), 1.6 * scale, true)

	var flash_u := -1.0
	if filling and elapsed >= FILL_FLASH_SEC:
		flash_u = clampf((elapsed - FILL_FLASH_SEC) / FILL_FLASH_LEN_SEC, 0.0, 1.0)
	if final and flash_u >= 0.0 and flash_u < 1.0:
		_draw_ring(canvas, center, medallion_radius * (1.02 + 0.20 * flash_u), Color(accent.r, accent.g, accent.b, 0.75 * (1.0 - flash_u)))

	var centers: Array = layout["bead_centers"]
	var bead_radius := float(layout["bead_radius"])
	var filled := int(forge.get("filled", 0))
	var next_index := int(forge.get("next_index", -1))
	var hover_bead := int(forge.get("hover_bead", -1))
	var pressed_bead := int(forge.get("pressed_bead", -1))
	var affordable := bool(forge.get("affordable", false))
	var bead_receipts: Array[Dictionary] = []
	var fill_level := 0.0
	for index in range(centers.size()):
		var state := "empty"
		if index == filling_index:
			state = "filling"
		elif index < filled:
			state = "filled"
		elif index == next_index and not filling:
			state = "next"
		var radius := bead_radius
		if index == pressed_bead:
			radius *= 0.95
		elif index == hover_bead:
			radius *= 1.08
		var bead_center: Vector2 = centers[index]
		var level := 0.0
		if state == "filling":
			level = _smooth(FILL_LIQUID_START_SEC, FILL_FLASH_SEC, elapsed)
			fill_level = level
		var final_boost := 0.0
		if final and flash_u >= 0.0 and state == "filled":
			final_boost = 0.5 * (1.0 - flash_u)
		_draw_bead(canvas, bead_center, radius, state, accent, pulse, level, affordable, index == hover_bead, final_boost)
		bead_receipts.append({"index": index, "center": bead_center, "radius": radius, "state": state})

	if filling_index >= 0 and filling_index < centers.size():
		var target: Vector2 = centers[filling_index]
		var source: Vector2 = centers[filling_index - 1] if filling_index > 0 else center
		if elapsed < FILL_COMET_END_SEC + 0.2:
			_draw_comet(canvas, source, target, bead_radius, accent, elapsed, static_lod)
		if flash_u >= 0.0 and flash_u < 1.0:
			_draw_flash(canvas, target, bead_radius, accent, flash_u, filling_index, static_lod)

	var info_receipt := _draw_info(canvas, forge, layout["info_rect"], scale, accent, filling, elapsed)
	_last_receipt = {
		"view": "forge",
		"band_rect": band_rect,
		"medallion_center": center,
		"medallion_radius": medallion_radius,
		"icon_rect": icon_rect,
		"icon_source": icon_source,
		"beads": bead_receipts,
		"filling_index": filling_index,
		"fill_level": fill_level,
		"flash_progress": flash_u,
		"tint_strength": tint_strength,
		"static_lod": static_lod,
		"textures_ready": is_prewarmed(),
	}
	_last_receipt.merge(info_receipt, true)
	return _last_receipt


func _resolve_tint_strength(forge: Dictionary, filling: bool, elapsed: float) -> float:
	var to := float(forge.get("tint_to", 0.0))
	if not filling:
		return to
	var from := float(forge.get("tint_from", to))
	return lerpf(from, to, _smooth(FILL_FLASH_SEC, FILL_TINT_END_SEC, elapsed))


# 초식 아이콘. 큰 원판이라 물들이기 모듈이 구운 선형 필터 원본·원본 해상도 밝기 사본으로 그린다(보상 모달 캔버스는
# 가장 가까운 화소 필터라 아이콘을 크게 늘리면 계단이 진다). 프리웜 전·대역 객체는 아이콘 렌더러 경로로 그린다.
# 그 경로에서는 색이 있을 때만 6번째 인자를 넘긴다(덕 타이핑 대역 객체의 인자 수, GRT-048).
func _draw_icon(canvas: CanvasItem, icon_renderer: Object, icon_id: String, rect: Rect2, tint_rgb: Variant, strength: float) -> String:
	if icon_renderer == null or icon_id.is_empty():
		return "none"
	var tint := Color.WHITE
	if strength > 0.0 and tint_rgb is Color:
		var rgb: Color = tint_rgb
		tint = Color(rgb.r, rgb.g, rgb.b, strength)
	if icon_renderer.has_method("get_icon_texture"):
		var texture := icon_renderer.call("get_icon_texture", icon_id) as Texture2D
		if texture != null and ChosikSocketIconColorize.draw_hd_region(canvas, texture, rect, FULL_ICON_REGION, Color.WHITE, tint):
			return "hd"
	if not icon_renderer.has_method("draw_icon"):
		return "none"
	if tint != Color.WHITE:
		icon_renderer.draw_icon(canvas, icon_id, rect, 1.0, true, tint)
	else:
		icon_renderer.draw_icon(canvas, icon_id, rect, 1.0, true)
	return "icon_renderer"


# 구슬 한 알: 그림자 → 뒤쪽 빛 → 금테 → 유리알 → (채움·하이라이트).
func _draw_bead(
	canvas: CanvasItem,
	center: Vector2,
	radius: float,
	state: String,
	accent: Color,
	pulse: float,
	level: float,
	affordable: bool,
	hovered: bool,
	final_boost: float
) -> void:
	var lifted := Color(minf(1.0, accent.r * 1.08 + 0.10), minf(1.0, accent.g * 1.08 + 0.10), minf(1.0, accent.b * 1.08 + 0.10))
	_draw_disc(canvas, center + Vector2(0.0, radius * 0.14), radius * 1.5, Color(0.0, 0.0, 0.0, 0.50))
	# 다음에 채울 구슬은 숨 쉬듯 빛나고(무혼이 모자라면 반쯤), 다 찬 구슬은 종파 색으로 둘레까지 빛난다.
	var ready_scale := 1.0 if affordable else 0.5
	match state:
		"filled":
			_draw_halo(canvas, center, radius * 2.1, Color(accent.r, accent.g, accent.b, clampf(0.55 + 0.15 * pulse + final_boost, 0.0, 1.0)))
		"next":
			var halo := (0.45 + 0.35 * pulse) * ready_scale
			if hovered:
				halo += 0.15
			_draw_halo(canvas, center, radius * 2.2, Color(accent.r, accent.g, accent.b, clampf(halo, 0.0, 1.0)))
		"filling":
			_draw_halo(canvas, center, radius * (1.8 + 0.5 * level), Color(accent.r, accent.g, accent.b, 0.35 + 0.50 * level))
	var rim_modulate := Color(1.25, 1.2, 1.1) if hovered else Color.WHITE
	if _rim != null:
		canvas.draw_texture_rect(_rim, _square(center, radius * 1.24), false, rim_modulate)
	else:
		canvas.draw_circle(center, radius * 1.24, Color(GOLD_RIM.r, GOLD_RIM.g, GOLD_RIM.b, 0.95))
	if _glass != null:
		canvas.draw_texture_rect(_glass, _square(center, radius), false, Color(1.0, 1.0, 1.0, 0.82 if state == "empty" else 1.0))
	else:
		canvas.draw_circle(center, radius, Color(0.04, 0.04, 0.07, 0.96))
	var inner := radius * 0.92
	if state == "next":
		_draw_disc(canvas, center, inner * 0.95, Color(accent.r, accent.g, accent.b, (0.20 + 0.25 * pulse) * ready_scale))
	if state == "filled":
		_draw_fill_full(canvas, center, inner, lifted)
		_draw_disc(canvas, center, inner * 0.62, Color(1.0, 1.0, 1.0, 0.30 + 0.10 * pulse + final_boost * 0.4))
	elif state == "filling" and level > 0.0:
		_draw_fill_level(canvas, center, inner, lifted, level)
	if state != "empty" or hovered:
		_draw_disc(canvas, center + Vector2(-0.33, -0.38) * radius, radius * 0.40, Color(1.0, 1.0, 1.0, 0.70 if state != "empty" else 0.35))


func _draw_fill_full(canvas: CanvasItem, center: Vector2, inner: float, color: Color) -> void:
	if _fill != null:
		canvas.draw_texture_rect(_fill, _square(center, inner), false, color)
	else:
		canvas.draw_circle(center, inner, color)


# 아래부터 차오르는 빛: 채움 텍스처의 아래쪽 level 만큼만 같은 자리에 그리고, 수면에 납작한 빛띠를 얹는다.
func _draw_fill_level(canvas: CanvasItem, center: Vector2, inner: float, color: Color, level: float) -> void:
	var top := center.y + inner - 2.0 * inner * level
	if _fill != null:
		var size := float(BEAD_TEXTURE_SIZE)
		canvas.draw_texture_rect_region(
			_fill,
			Rect2(Vector2(center.x - inner, top), Vector2(inner * 2.0, inner * 2.0 * level)),
			Rect2(Vector2(0.0, size * (1.0 - level)), Vector2(size, size * level)),
			color
		)
	else:
		canvas.draw_circle(Vector2(center.x, center.y + inner * (1.0 - level)), inner * level, color)
	var span := sqrt(maxf(0.0, 1.0 - pow(2.0 * level - 1.0, 2.0)))
	if span > 0.05:
		var band := Vector2(inner * 2.1 * span, inner * 0.30)
		var light := color.lerp(Color.WHITE, 0.55)
		_draw_disc_rect(canvas, Rect2(Vector2(center.x - band.x * 0.5, top - band.y * 0.5), band), Color(light.r, light.g, light.b, 0.85 * sin(PI * level)))


# 앞 구슬(첫 칸은 원판 가운데)에서 이번 구슬로 흘러오는 빛. 선이 아니라 빛 덩어리와 잔광이다.
func _draw_comet(canvas: CanvasItem, source: Vector2, target: Vector2, bead_radius: float, accent: Color, elapsed: float, static_lod: bool) -> void:
	var travel := source.distance_to(target)
	if travel <= 1.0:
		return
	var direction := (target - source) / travel
	var control := (source + target) * 0.5 + Vector2(-direction.y, direction.x) * travel * 0.22
	var head := _smooth(0.0, FILL_COMET_END_SEC, elapsed)
	var fade := 1.0 - _smooth(FILL_COMET_END_SEC, FILL_COMET_END_SEC + 0.2, elapsed)
	var trail := 3 if static_lod else 8
	var core := accent.lerp(Color.WHITE, 0.65)
	for step in range(trail):
		var u := head - float(step) * 0.045
		if u < 0.0:
			break
		var a := 1.0 - u
		var point := source * a * a + control * 2.0 * a * u + target * u * u
		var falloff := 1.0 - float(step) / float(trail)
		# 바깥 빛(종파 색) + 밝은 심. 머리가 가장 크고 꼬리로 갈수록 작고 옅다.
		_draw_disc(canvas, point, bead_radius * (1.55 - 0.12 * float(step)), Color(accent.r, accent.g, accent.b, 0.75 * falloff * fade))
		_draw_disc(canvas, point, bead_radius * (0.75 - 0.07 * float(step)), Color(core.r, core.g, core.b, falloff * fade))


func _draw_flash(canvas: CanvasItem, center: Vector2, radius: float, accent: Color, u: float, bead_index: int, static_lod: bool) -> void:
	var inverse := 1.0 - u
	_draw_halo(canvas, center, radius * (2.2 + 2.2 * u), Color(accent.r, accent.g, accent.b, 0.85 * inverse))
	_draw_disc(canvas, center, radius * (1.4 + 3.0 * u), Color(1.0, 0.97, 0.88, inverse * inverse))
	_draw_ring(canvas, center, radius * (1.4 + 3.6 * u), Color(accent.r, accent.g, accent.b, inverse))
	if static_lod:
		return
	var travel := 1.0 - pow(inverse, 2.0)
	for spark in range(SPARK_COUNT):
		var angle := float(spark) * TAU / float(SPARK_COUNT) + float(bead_index) * 0.37
		var point := center + Vector2(cos(angle), sin(angle)) * radius * (1.25 + 3.0 * travel)
		_draw_disc(canvas, point, radius * 0.22 * inverse + 1.0, Color(accent.r, accent.g, accent.b, inverse))


# 오른쪽 칸: 종파·단 제목, 지금 효과, 다음 구슬(또는 hover 한 구슬) 효과. 채우는 동안에는 늘어난 값이 섬광 뒤에 떠오른다.
func _draw_info(canvas: CanvasItem, forge: Dictionary, rect: Rect2, scale: float, accent: Color, filling: bool, elapsed: float) -> Dictionary:
	var header_size := clampi(int(round(34.0 * scale)), 18, 64)
	var caption_size := clampi(int(round(17.0 * scale)), 12, 32)
	var row_size := clampi(int(round(21.0 * scale)), 13, 40)
	var row_step := float(row_size) * 1.55
	var x := rect.position.x
	var width := rect.size.x
	var y := rect.position.y + float(header_size)
	var header := str(forge.get("header", ""))
	var header_pop := 0.0
	if filling and elapsed < FILL_FLASH_SEC:
		header = str(forge.get("header_from", header))
	elif filling:
		header_pop = 1.0 - _smooth(FILL_FLASH_SEC, FILL_FLASH_SEC + 0.30, elapsed)
	var header_color := HEADER_COLOR.lerp(Color.WHITE, 0.6 * header_pop)
	_text._draw_text_fitted(canvas, header, Vector2(x, y), header_size, header_color, width, 14)
	y += 18.0 * scale
	RuntimePerkTraditionalChrome.draw_divider_knot(canvas, Vector2(x + width * 0.5, y), width * 0.5, 1.0)
	y += 14.0 * scale + float(caption_size)
	_text._draw_text_fitted(canvas, str(forge.get("current_title", "")), Vector2(x, y), caption_size, CAPTION_COLOR, width, 10)
	y += row_step * 0.95
	var delta_alpha := 1.0
	if filling:
		delta_alpha = _smooth(FILL_ROWS_START_SEC, FILL_ROWS_START_SEC + FILL_ROWS_FADE_SEC, elapsed)
	var current_rows := _rows(forge.get("current_rows", []))
	for row_index in range(current_rows.size()):
		var row_alpha := 1.0
		if filling:
			var start := FILL_ROWS_START_SEC + FILL_ROWS_STEP_SEC * float(row_index)
			row_alpha = _smooth(start, start + FILL_ROWS_FADE_SEC, elapsed)
		_draw_row(canvas, current_rows[row_index], Vector2(x, y), width, row_size, ROW_COLOR, accent, delta_alpha * row_alpha)
		y += row_step
	var completion_text := str(forge.get("completion_text", ""))
	if not completion_text.is_empty():
		_draw_row(canvas, {"text": completion_text, "delta": ""}, Vector2(x, y), width, row_size, COMPLETION_COLOR, accent, 1.0)
		y += row_step
	var preview_title := "" if filling else str(forge.get("preview_title", ""))
	# typed 배열에 조건식 리터럴을 넣지 않는다(GRT-051: 그리는 도중 함수가 멈춘다).
	var preview_rows: Array[Dictionary] = []
	if not preview_title.is_empty():
		preview_rows = _rows(forge.get("preview_rows", []))
	if not preview_title.is_empty():
		y += row_step * 0.45 + float(caption_size)
		_text._draw_text_fitted(canvas, preview_title, Vector2(x, y), caption_size, CAPTION_COLOR, width, 10)
		y += row_step * 0.95
		for row: Dictionary in preview_rows:
			_draw_row(canvas, row, Vector2(x, y), width, row_size, PREVIEW_ROW_COLOR, accent, 1.0)
			y += row_step
	return {
		"header_text": header,
		"current_row_count": current_rows.size(),
		"preview_title": preview_title,
		"preview_row_count": preview_rows.size(),
		"info_bottom": y,
		"info_rect": rect,
	}


func _draw_row(canvas: CanvasItem, row: Dictionary, baseline: Vector2, width: float, font_size: int, color: Color, accent: Color, delta_alpha: float) -> void:
	var font := _text._get_font()
	if font == null:
		return
	var bullet := "◆ "
	var bullet_width := _text._get_text_size(font, bullet, font_size).x
	_text._draw_text(canvas, bullet, baseline, font_size, accent)
	var delta := str(row.get("delta", ""))
	var delta_width := 0.0
	if not delta.is_empty() and delta_alpha > 0.0:
		delta_width = _text._get_text_size(font, delta, font_size).x
		_text._draw_text(canvas, delta, Vector2(baseline.x + width - delta_width, baseline.y), font_size, Color(DELTA_COLOR.r, DELTA_COLOR.g, DELTA_COLOR.b, delta_alpha))
	_text._draw_text_fitted(
		canvas,
		str(row.get("text", "")),
		Vector2(baseline.x + bullet_width, baseline.y),
		font_size,
		color,
		maxf(1.0, width - bullet_width - (delta_width + 8.0 if delta_width > 0.0 else 0.0)),
		10
	)


func _rows(value: Variant) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if value is Array:
		for row_value: Variant in value as Array:
			if row_value is Dictionary:
				rows.append(row_value as Dictionary)
	return rows


func _draw_disc(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	if color.a <= 0.0 or radius <= 0.0:
		return
	if _disc != null:
		canvas.draw_texture_rect(_disc, _square(center, radius), false, color)
	else:
		canvas.draw_circle(center, radius * 0.6, Color(color.r, color.g, color.b, color.a * 0.5))


func _draw_disc_rect(canvas: CanvasItem, rect: Rect2, color: Color) -> void:
	if color.a <= 0.0 or not rect.has_area():
		return
	if _disc != null:
		canvas.draw_texture_rect(_disc, rect, false, color)


# 불투명한 구슬 둘레 빛: 금테 바로 바깥(반지름의 0.6)에서 가장 밝고 바깥으로 옅어진다. 가운데가 밝은 원판은
# 구슬 뒤에 가려져 둘레가 거의 안 보이므로 따로 쓴다.
func _draw_halo(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	if color.a <= 0.0 or radius <= 0.0:
		return
	if _halo != null:
		canvas.draw_texture_rect(_halo, _square(center, radius), false, color)
	else:
		_draw_disc(canvas, center, radius, color)


func _draw_ring(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	if color.a <= 0.0 or radius <= 0.0:
		return
	if _ring != null:
		canvas.draw_texture_rect(_ring, _square(center, radius), false, color)
	else:
		canvas.draw_arc(center, radius * 0.8, 0.0, TAU, 40, color, maxf(1.0, radius * 0.12), true)


func _square(center: Vector2, radius: float) -> Rect2:
	return Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)


func _smooth(from: float, to: float, value: float) -> float:
	if to <= from:
		return 1.0 if value >= to else 0.0
	return smoothstep(from, to, value)


static func _bake_rgba(size: int, kind: String) -> ImageTexture:
	var data := PackedByteArray()
	data.resize(size * size * 4)
	var half := float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var point := Vector2((float(x) + 0.5 - half) / half, (float(y) + 0.5 - half) / half)
			var color := Color(0.0, 0.0, 0.0, 0.0)
			match kind:
				"glass":
					color = _glass_pixel(point, half)
				"fill":
					color = _fill_pixel(point, half)
				"rim":
					color = _rim_pixel(point, half)
			var offset := (y * size + x) * 4
			data[offset] = clampi(int(round(color.r * 255.0)), 0, 255)
			data[offset + 1] = clampi(int(round(color.g * 255.0)), 0, 255)
			data[offset + 2] = clampi(int(round(color.b * 255.0)), 0, 255)
			data[offset + 3] = clampi(int(round(color.a * 255.0)), 0, 255)
	return ImageTexture.create_from_image(Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, data))


static func _bake_la(size: int, kind: String) -> ImageTexture:
	var data := PackedByteArray()
	data.resize(size * size * 2)
	var half := float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var point := Vector2((float(x) + 0.5 - half) / half, (float(y) + 0.5 - half) / half)
			var alpha := _disc_pixel(point)
			if kind == "ring":
				alpha = _ring_pixel(point)
			elif kind == "halo":
				alpha = _halo_pixel(point)
			var offset := (y * size + x) * 2
			data[offset] = 255
			data[offset + 1] = clampi(int(round(alpha * 255.0)), 0, 255)
	return ImageTexture.create_from_image(Image.create_from_data(size, size, false, Image.FORMAT_LA8, data))


# 굽기 식(점 = 텍스처 가운데 기준 -1..1, half = 반지름 화소 수). 프리웜에서만 부른다.
static func _edge(distance: float, half: float) -> float:
	return clampf((1.0 - distance) * half, 0.0, 1.0)


# 빈 유리알: 어두운 속, 가장자리 반사광, 아래쪽 옅은 굴절빛, 왼쪽 위 하이라이트.
static func _glass_pixel(point: Vector2, half: float) -> Color:
	var distance := point.length()
	var alpha := _edge(distance, half)
	if alpha <= 0.0:
		return Color(0.0, 0.0, 0.0, 0.0)
	var shade := clampf(0.5 + point.y * 0.35 + point.x * 0.15, 0.0, 1.0)
	var base := Color(0.05, 0.05, 0.08).lerp(Color(0.015, 0.015, 0.03), shade)
	var fresnel := pow(clampf(distance, 0.0, 1.0), 3.0) * 0.38
	var caustic := exp(-(point - Vector2(0.12, 0.56)).length_squared() / 0.07) * 0.12
	var spec := exp(-(point - Vector2(-0.34, -0.42)).length_squared() / 0.02) * 0.45
	return Color(
		base.r + 0.22 * fresnel + 0.55 * caustic + spec,
		base.g + 0.25 * fresnel + 0.50 * caustic + spec,
		base.b + 0.34 * fresnel + 0.40 * caustic + spec,
		alpha * 0.97
	)


# 채움(곱할 색의 바탕): 가운데 밝고 가장자리로 갈수록 짙은 공, 속에 옅은 소용돌이 결.
static func _fill_pixel(point: Vector2, half: float) -> Color:
	var distance := point.length()
	var alpha := _edge(distance, half)
	if alpha <= 0.0:
		return Color(0.0, 0.0, 0.0, 0.0)
	var value := lerpf(1.0, 0.48, pow(clampf(distance, 0.0, 1.0), 1.6))
	var swirl := 0.08 * sin(atan2(point.y, point.x) * 2.0 + distance * 7.0)
	value = clampf(value + swirl * (1.0 - distance), 0.0, 1.0)
	return Color(value, value, value, alpha)


# 금테: 위는 밝고 아래는 짙은 금속, 안쪽 가장자리는 어두운 홈.
static func _rim_pixel(point: Vector2, half: float) -> Color:
	var distance := point.length()
	var inner := 0.78
	var alpha := _edge(distance, half) * clampf((distance - inner) * half, 0.0, 1.0)
	if alpha <= 0.0:
		return Color(0.0, 0.0, 0.0, 0.0)
	var vertical := clampf(0.5 - point.y * 0.5, 0.0, 1.0)
	var metal := Color(0.46, 0.30, 0.12).lerp(Color(1.0, 0.86, 0.55), vertical)
	var glint := exp(-(point - Vector2(-0.55, -0.62)).length_squared() / 0.05) * 0.35
	var groove := clampf(1.0 - (distance - inner) / 0.06, 0.0, 1.0) * 0.55
	return Color(
		metal.r * (1.0 - groove) + glint,
		metal.g * (1.0 - groove) + glint,
		metal.b * (1.0 - groove) + glint,
		alpha
	)


# 부드러운 빛 원판(가장자리에서 0).
static func _disc_pixel(point: Vector2) -> float:
	return pow(clampf(1.0 - point.length(), 0.0, 1.0), 1.8)


# 둘레 빛(반지름 0.6 에서 가장 밝고, 안쪽은 빨리 바깥은 넓게 옅어짐).
static func _halo_pixel(point: Vector2) -> float:
	var distance := point.length()
	var width := 0.10 if distance < 0.6 else 0.22
	var t := (distance - 0.6) / width
	return exp(-t * t) * clampf((1.0 - distance) / 0.12, 0.0, 1.0)


# 물결 고리(반지름 0.8 에서 가장 밝음).
static func _ring_pixel(point: Vector2) -> float:
	var distance := point.length()
	var t := (distance - 0.80) / 0.10
	return exp(-t * t) * clampf((1.0 - distance) / 0.08, 0.0, 1.0)

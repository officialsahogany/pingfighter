extends RefCounted

# 보상 화면 초식 강화 입구의 구슬 표시(docs/chosik_socket_upgrade_design.md §3.3).
# 어둠막 위에 다시 그린 초식구슬 무리에 얹는다.
# - "under" 층(구슬보다 먼저): 강화할 수 있는 구슬 뒤로 번지는 빛.
# - "over" 층(구슬 다음): 구슬 안쪽 밝힘, 다음 단 비용("5 ●"), 무리 위 표지("◆ 초식 강화하기"), hover 툴팁.
#   hover 툴팁은 전투 초식구슬 툴팁과 같은 짙은 판·종파 색 테두리이고, 2단부터 지금 단의 효과·완성 보상 줄을 적는다.
# 상태 표시는 실루엣 안쪽·뒤쪽 빛으로만 하고 사각 테두리를 쓰지 않는다(UI-008).
# 정적 HUD LOD·고주사율 LOD 에서는 맥동을 멈추고 같은 빛을 그린다(UI-004).
# 그리기 경로라 텍스처를 만들거나 불러오지 않는다: 테두리 빛 고리는 보상 화면 시작 프리웜(prewarm)에서
# 한 번 굽고, 번짐은 부트 때 구운 무혼 후광 텍스처를 빌려 쓴다. 아직 없으면 원판·호를 겹쳐 대신한다.

const RuntimePerkTraditionalChrome := preload("res://scripts/hud/runtime_perk_traditional_chrome.gd")
const MuhonCostGlyph := preload("res://scripts/hud/muhon_cost_glyph.gd")
const CommonStarpointVisualHost := preload("res://scripts/effects/common_starpoint_visual_host.gd")
const OverlayTextRenderer := preload("res://scripts/hud/runtime_perk_overlay_text_renderer.gd")
const ChosikSocketModel := preload("res://scripts/tower_ascent/tower_reward_pick_chosik_socket_model.gd")

const LAYER_UNDER := "under"
const LAYER_OVER := "over"
const TITLE_COLOR := Color(220.0 / 255.0, 185.0 / 255.0, 105.0 / 255.0)
const COST_COLOR := Color(0.96, 0.84, 0.52)
const COST_DIM_COLOR := Color(0.62, 0.62, 0.62)
const TOOLTIP_TITLE_COLOR := Color(1.0, 225.0 / 255.0, 142.0 / 255.0)
const TOOLTIP_BODY_COLOR := Color(235.0 / 255.0, 222.0 / 255.0, 188.0 / 255.0)
const TOOLTIP_FILL := Color(20.0 / 255.0, 25.0 / 255.0, 35.0 / 255.0, 0.94)
const TOOLTIP_ROW_COLOR := Color(236.0 / 255.0, 228.0 / 255.0, 210.0 / 255.0)
const TOOLTIP_COMPLETION_COLOR := Color(1.0, 222.0 / 255.0, 140.0 / 255.0)
const TOOLTIP_DEFAULT_ACCENT := Color(1.0, 0.86, 0.52)
const TOOLTIP_BULLET := "◆ "
const PULSE_SPEED := 3.2
const UNDERGLOW_EXTENT := 1.8
const FALLBACK_DISC_COUNT := 6
# 테두리 빛 고리: 텍스처 반지름의 RING_PEAK 지점이 구슬 테두리에 오도록 RING_EXTENT 배로 그린다.
const RING_TEXTURE_SIZE := 96
const RING_PEAK := 0.64
const RING_EXTENT := 1.0 / RING_PEAK
const RING_OUTER_WIDTH := 0.20
const RING_INNER_WIDTH := 0.09

static var _ring_texture: Texture2D = null

var _text: OverlayTextRenderer
var _last_receipt: Dictionary = {}
# 툴팁 판·머리띠(색만 매번 바꿔 쓴다. 그리기 중에 새로 만들지 않음).
var _tooltip_panel_style := StyleBoxFlat.new()
var _tooltip_header_style := StyleBoxFlat.new()


func _init(text: OverlayTextRenderer) -> void:
	_text = text
	_tooltip_panel_style.set_border_width_all(2)
	_tooltip_panel_style.set_corner_radius_all(8)
	_tooltip_header_style.set_corner_radius_all(6)


func get_last_receipt() -> Dictionary:
	return _last_receipt.duplicate(true)


# 보상 화면 시작 때 부른다(그리기에서는 굽지 않음). 가운데가 비고 테두리에서 가장 밝은 부드러운 고리.
static func prewarm() -> void:
	if _ring_texture != null:
		return
	var size := RING_TEXTURE_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_LA8)
	var half := float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var d := Vector2(float(x) + 0.5 - half, float(y) + 0.5 - half).length() / half
			var width := RING_OUTER_WIDTH if d >= RING_PEAK else RING_INNER_WIDTH
			var t := (d - RING_PEAK) / width
			var a := exp(-t * t) if d < 1.0 else 0.0
			if d > 0.92:
				a *= clampf((1.0 - d) / 0.08, 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_ring_texture = ImageTexture.create_from_image(image)


static func is_prewarmed() -> bool:
	return _ring_texture != null


func draw_layer(canvas: CanvasItem, model: Dictionary, layer: String, cluster: Dictionary) -> void:
	if canvas == null or model.is_empty():
		return
	var orbs_value: Variant = model.get("orbs", [])
	var orbs: Array = orbs_value if orbs_value is Array else []
	var static_lod := bool(model.get("static_lod", false))
	var pulse := 0.5 if static_lod else 0.5 + 0.5 * sin(float(model.get("time_sec", 0.0)) * PULSE_SPEED)
	if layer == LAYER_UNDER:
		var underglow_count := 0
		for orb_value: Variant in orbs:
			if orb_value is Dictionary and _draw_underglow(canvas, orb_value as Dictionary, pulse):
				underglow_count += 1
		_last_receipt = {
			"layer": LAYER_UNDER,
			"underglow_count": underglow_count,
			"static_lod": static_lod,
		}
		return
	var scale_factor := maxf(0.45, float(cluster.get("scale_factor", 1.0)))
	var inner_light_count := 0
	var cost_count := 0
	var tooltip_rect := Rect2()
	var tooltip_row_count := 0
	for orb_value: Variant in orbs:
		if not (orb_value is Dictionary):
			continue
		var orb := orb_value as Dictionary
		if _draw_rim_glow(canvas, orb, pulse):
			inner_light_count += 1
		if _draw_cost(canvas, orb, scale_factor):
			cost_count += 1
	var any_actionable := false
	for orb_value: Variant in orbs:
		if orb_value is Dictionary and bool((orb_value as Dictionary).get("actionable", false)):
			any_actionable = true
			break
	var title_rect := _draw_title(canvas, str(model.get("title", "")), _get_rect2(model.get("cluster_bounds", Rect2())), scale_factor, 1.0 if any_actionable else 0.5)
	for orb_value: Variant in orbs:
		if orb_value is Dictionary and bool((orb_value as Dictionary).get("hovered", false)):
			tooltip_rect = _draw_tooltip(canvas, orb_value as Dictionary, scale_factor)
			var rows_value: Variant = (orb_value as Dictionary).get("tooltip_rows", [])
			tooltip_row_count = (rows_value as Array).size() if rows_value is Array else 0
			break
	_last_receipt = {
		"layer": LAYER_OVER,
		"inner_light_count": inner_light_count,
		"cost_count": cost_count,
		"title_rect": title_rect,
		"title_dimmed": not any_actionable,
		"tooltip_rect": tooltip_rect,
		"tooltip_row_count": tooltip_row_count,
		"static_lod": static_lod,
	}


func _draw_underglow(canvas: CanvasItem, orb: Dictionary, pulse: float) -> bool:
	if not bool(orb.get("actionable", false)):
		return false
	var center: Vector2 = orb.get("center", Vector2.ZERO)
	var radius := float(orb.get("radius", 0.0))
	if radius <= 0.0:
		return false
	var glow: Color = orb.get("glow", Color(1.0, 0.86, 0.52))
	var strength := (0.62 + 0.38 * pulse) * (1.0 if bool(orb.get("affordable", false)) else 0.5)
	if bool(orb.get("hovered", false)) or bool(orb.get("pressed", false)):
		strength *= 1.25
	_draw_soft_disc(canvas, center, radius * UNDERGLOW_EXTENT, Color(glow.r, glow.g, glow.b, clampf(0.78 * strength, 0.0, 1.0)))
	return true


# 강화할 수 있는 구슬: 테두리에서 가장 밝고 안팎으로 번지는 빛 고리 + 옅은 가운데 밝힘.
# hover 는 고리가 밝고 조금 커지며, 누르면 가운데가 한 번 더 밝아진다. 사각 테두리 없음(UI-008).
func _draw_rim_glow(canvas: CanvasItem, orb: Dictionary, pulse: float) -> bool:
	if not bool(orb.get("actionable", false)):
		return false
	var center: Vector2 = orb.get("center", Vector2.ZERO)
	var radius := float(orb.get("radius", 0.0))
	if radius <= 0.0:
		return false
	var glow: Color = orb.get("glow", Color(1.0, 0.86, 0.52))
	var hovered := bool(orb.get("hovered", false))
	var pressed := bool(orb.get("pressed", false))
	var affordable := bool(orb.get("affordable", false))
	var ring_alpha := 0.62 + 0.30 * pulse
	var ring_extent := radius * RING_EXTENT * (1.0 + 0.04 * pulse)
	if hovered or pressed:
		ring_alpha = 1.0
		ring_extent = radius * RING_EXTENT * 1.08
	if not affordable:
		ring_alpha *= 0.45
	var ring_color := Color(minf(1.0, glow.r * 1.1), minf(1.0, glow.g * 1.05), glow.b, ring_alpha)
	if _ring_texture != null:
		canvas.draw_texture_rect(
			_ring_texture,
			Rect2(center - Vector2.ONE * ring_extent, Vector2.ONE * ring_extent * 2.0),
			false,
			ring_color
		)
	else:
		for index in range(4):
			var t := float(index) / 3.0
			canvas.draw_arc(center, radius * lerpf(0.94, 1.28, t), 0.0, TAU, 40, Color(ring_color.r, ring_color.g, ring_color.b, ring_color.a * lerpf(0.5, 0.08, t)), radius * 0.12, true)
	var lift := 0.08 + 0.05 * pulse
	if hovered:
		lift += 0.10
	if pressed:
		lift += 0.14
	if not affordable:
		lift *= 0.5
	var light := glow.lerp(Color.WHITE, 0.6)
	_draw_soft_disc(canvas, center, radius, Color(light.r, light.g, light.b, clampf(lift, 0.0, 1.0)))
	return true


func _draw_soft_disc(canvas: CanvasItem, center: Vector2, half_extent: float, color: Color) -> void:
	var halo := CommonStarpointVisualHost.peek_halo_texture()
	if halo != null:
		canvas.draw_texture_rect(
			halo,
			Rect2(center - Vector2.ONE * half_extent, Vector2.ONE * half_extent * 2.0),
			false,
			color
		)
		return
	for index in range(FALLBACK_DISC_COUNT):
		var t := float(index) / float(FALLBACK_DISC_COUNT - 1)
		canvas.draw_circle(
			center,
			half_extent * lerpf(1.0, 0.25, t),
			Color(color.r, color.g, color.b, color.a * 0.22)
		)


func _draw_cost(canvas: CanvasItem, orb: Dictionary, scale_factor: float) -> bool:
	var cost := int(orb.get("cost", -1))
	if cost < 0:
		return false
	var font := _text._get_font()
	if font == null:
		return false
	var center: Vector2 = orb.get("center", Vector2.ZERO)
	var radius := float(orb.get("radius", 0.0))
	var font_size := clampi(int(round(15.0 * scale_factor)), 11, 20)
	var color := COST_COLOR if bool(orb.get("affordable", false)) else COST_DIM_COLOR
	MuhonCostGlyph.draw_aligned(
		canvas,
		font,
		cost,
		Vector2(center.x - radius * 2.0, center.y + radius + float(font_size) * 1.02),
		radius * 4.0,
		HORIZONTAL_ALIGNMENT_CENTER,
		font_size,
		color
	)
	return true


func _draw_title(canvas: CanvasItem, title: String, bounds: Rect2, scale_factor: float, alpha: float = 1.0) -> Rect2:
	if title.is_empty() or not bounds.has_area():
		return Rect2()
	var font := _text._get_font()
	if font == null:
		return Rect2()
	var text := "◆ %s" % title
	var font_size := clampi(int(round(16.0 * scale_factor)), 13, 21)
	var text_size := _text._get_text_size(font, text, font_size)
	var ribbon_size := Vector2(text_size.x + 56.0, float(font_size) + 16.0)
	var ribbon := Rect2(
		Vector2(
			maxf(4.0, bounds.get_center().x - ribbon_size.x * 0.5),
			bounds.position.y - ribbon_size.y - 6.0 * scale_factor
		),
		ribbon_size
	)
	RuntimePerkTraditionalChrome.draw_hint_ribbon(canvas, ribbon, alpha)
	_text._draw_text_centered(canvas, text, ribbon.get_center(), font_size, Color(TITLE_COLOR.r, TITLE_COLOR.g, TITLE_COLOR.b, alpha))
	return ribbon


# 제목(머리띠) → 효과·완성 보상 줄(◆, 2단부터) → 본문(누르면 무엇이 되는지). 구슬 오른쪽에 띄우고 화면 안으로 민다.
func _draw_tooltip(canvas: CanvasItem, orb: Dictionary, scale_factor: float) -> Rect2:
	var font := _text._get_font()
	if font == null:
		return Rect2()
	var title := str(orb.get("tooltip_title", ""))
	var body := str(orb.get("tooltip_body", ""))
	var rows_value: Variant = orb.get("tooltip_rows", [])
	var rows: Array = rows_value if rows_value is Array else []
	var accent: Color = orb.get("glow", TOOLTIP_DEFAULT_ACCENT)
	var title_size := clampi(int(round(15.0 * scale_factor)), 12, 19)
	var body_size := clampi(int(round(13.0 * scale_factor)), 11, 17)
	var pad := float(body_size)
	var title_height := font.get_height(title_size)
	var line_height := font.get_height(body_size) + 2.0
	var bullet_width := _text._get_text_size(font, TOOLTIP_BULLET, body_size).x
	var content_width := maxf(
		_text._get_text_size(font, title, title_size).x,
		_text._get_text_size(font, body, body_size).x
	)
	for row_value: Variant in rows:
		if row_value is Dictionary:
			var row_text := str((row_value as Dictionary).get("text", ""))
			content_width = maxf(content_width, bullet_width + _text._get_text_size(font, row_text, body_size).x)
	var header_height := title_height + pad * 0.8
	var size := Vector2(
		content_width + pad * 2.0,
		header_height + pad * 0.5 + float(rows.size() + 1) * line_height + pad * 0.6
	)
	var center: Vector2 = orb.get("center", Vector2.ZERO)
	var radius := float(orb.get("radius", 0.0))
	var view_size := canvas.get_viewport_rect().size if canvas.is_inside_tree() else Vector2(1e6, 1e6)
	var position := Vector2(center.x + radius + 10.0 * scale_factor, center.y - size.y * 0.5)
	position.x = minf(position.x, view_size.x - size.x - 8.0)
	position.y = clampf(position.y, 8.0, maxf(8.0, view_size.y - size.y - 8.0))
	var rect := Rect2(position, size)
	_tooltip_panel_style.bg_color = TOOLTIP_FILL
	_tooltip_panel_style.border_color = accent
	canvas.draw_style_box(_tooltip_panel_style, rect)
	_tooltip_header_style.bg_color = Color(accent.r, accent.g, accent.b, 0.24)
	canvas.draw_style_box(
		_tooltip_header_style,
		Rect2(rect.position + Vector2(2.0, 2.0), Vector2(rect.size.x - 4.0, header_height - 2.0))
	)
	var left := rect.position.x + pad
	_text._draw_text(
		canvas,
		title,
		Vector2(left, rect.position.y + (header_height - title_height) * 0.5 + font.get_ascent(title_size)),
		title_size,
		TOOLTIP_TITLE_COLOR
	)
	var baseline := rect.position.y + header_height + pad * 0.5 + font.get_ascent(body_size)
	for row_value: Variant in rows:
		if not (row_value is Dictionary):
			continue
		var row := row_value as Dictionary
		var row_color := (
			TOOLTIP_COMPLETION_COLOR
			if str(row.get("kind", "")) == ChosikSocketModel.TOOLTIP_ROW_COMPLETION
			else TOOLTIP_ROW_COLOR
		)
		_text._draw_text(canvas, TOOLTIP_BULLET, Vector2(left, baseline), body_size, accent)
		_text._draw_text(canvas, str(row.get("text", "")), Vector2(left + bullet_width, baseline), body_size, row_color)
		baseline += line_height
	_text._draw_text(canvas, body, Vector2(left, baseline), body_size, TOOLTIP_BODY_COLOR)
	return rect


func _get_rect2(value: Variant) -> Rect2:
	return value if value is Rect2 else Rect2()

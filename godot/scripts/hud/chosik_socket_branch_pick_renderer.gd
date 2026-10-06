extends RefCounted

# 초식 소켓 강화 종파 선택 화면(docs/chosik_socket_upgrade_design.md §10.10, 사용자 2026-10-06 "위에 초식그림을 메인으로
# 좌, 우에 배열하고 하단에 설명을 적어줘", "그림안에 박힌 구슬 4개는 없애줘 그림 주변에 원형이나 둘러싼게 없게",
# "그림에 마우스 호버를 하면 그림이 약간 커지는 느낌으로").
# 무공 카드 틀(원판 메달·소켓 구슬·이름판) 대신 카드 자리마다 위쪽에 틀 없는 큰 초식 그림, 아래 한지에 종파 이름 붓띠·
# 한 줄 성격·효과 줄을 그린다. 카드 자리(card_rects)는 강화 모달 배치 그대로라 클릭 판정은 바뀌지 않는다(GRT-022).
# 틀 지우기: 아이콘의 둥근 금테 안쪽만 잘라(그림마다 카탈로그의 branch_art_region) 그리고, 가장자리를 바탕색으로 번지게 덮는다.
# 그리기 중에는 텍스처를 만들지 않는다: 번짐 덮개·빛무리·불티·한지 찢긴 끝·붓띠는 보상 화면 시작 프리웜에서 한 번 굽는다.
# 정적 HUD LOD·고주사율 LOD 에서는 불티가 멈추고 맥동이 없다. 커짐·선택 빛은 그대로 그린다(UI-004).

const ChosikSocketCatalog := preload("res://scripts/characters/chosik_socket_catalog.gd")
const ChosikSocketIconColorize := preload("res://scripts/characters/chosik_socket_icon_colorize.gd")
const OverlayTextRenderer := preload("res://scripts/hud/runtime_perk_overlay_text_renderer.gd")
const RuntimePerkTraditionalChrome := preload("res://scripts/hud/runtime_perk_traditional_chrome.gd")

# 카드 자리 대비 비율.
const ART_ZONE_HEIGHT_RATIO := 0.57
const PAPER_TOP_RATIO := 0.535
const ART_FIT_MARGIN_X_RATIO := 0.035
const ART_FIT_TOP_RATIO := 0.035
const ART_FIT_HEIGHT_RATIO := 0.88
const TORN_EDGE_HEIGHT_RATIO := 0.05
const MOUNTAIN_HEIGHT_RATIO := 0.16
# hover 하면 그림이 7% 커지고, 누르는 동안은 조금 덜 커진다(눌리는 느낌, UI-001).
const ART_HOVER_GROWTH := 0.07
const ART_PRESS_SHRINK := 0.035
const ART_SELECTED_LIFT_RATIO := 0.008
const UNSELECTED_DIM := 0.55
const EMBER_COUNT := 14

const BACKDROP := Color(0.035, 0.045, 0.062)
const NAME_COLOR := Color(0.97, 0.93, 0.84)
const IDENTITY_COLOR := Color(64.0 / 255.0, 48.0 / 255.0, 33.0 / 255.0)
const ROW_COLOR := Color(50.0 / 255.0, 42.0 / 255.0, 34.0 / 255.0)
const FRAME_GOLD := Color(0.62, 0.48, 0.24)

const FADE_TEXTURE_SIZE := Vector2i(160, 96)
const AURA_TEXTURE_SIZE := 96
const SPARK_TEXTURE_SIZE := 32
const TORN_TEXTURE_SIZE := Vector2i(256, 32)
const BRUSH_TEXTURE_SIZE := Vector2i(256, 64)

# 그림 사본의 긴 변 상한(화소). 4K 에서도 늘어나 보이지 않게 원본 잘린 부분을 거의 그대로 둔다.
const MAX_ART_EDGE := 1280

static var _fade: Texture2D = null
static var _aura: Texture2D = null
static var _spark: Texture2D = null
static var _torn: Texture2D = null
static var _brush: Texture2D = null
# 초식 → {source(WeakRef), region(Rect2 비율), art(CanvasTexture, 원본·선형 필터), luminance(CanvasTexture, 잘린 부분 밝기 사본)}.
# 이 화면을 그리는 캔버스는 가장 가까운 화소 필터를 써서, 물들이기 밝기 사본(256px)을 크게 늘리면 계단이 진다(2026-10-06 실창).
static var _art_entries: Dictionary = {}

var _text: OverlayTextRenderer
var _last_receipt: Dictionary = {}


func _init(text: OverlayTextRenderer) -> void:
	_text = text


func get_last_receipt() -> Dictionary:
	return _last_receipt.duplicate(true)


static func is_prewarmed() -> bool:
	return _fade != null and _aura != null and _spark != null and _torn != null and _brush != null


static func clear_for_tests() -> void:
	_fade = null
	_aura = null
	_spark = null
	_torn = null
	_brush = null
	_art_entries.clear()


# 보상 화면 시작 때 부른다(그리기에서는 굽지 않음). 장식 다섯 장 합쳐 약 4만 2천 화소 + 초식마다 그림 사본 한 장.
static func prewarm(icon_renderer: Object = null) -> void:
	if not is_prewarmed():
		_fade = _bake_la(FADE_TEXTURE_SIZE, "fade")
		_aura = _bake_la(Vector2i(AURA_TEXTURE_SIZE, AURA_TEXTURE_SIZE), "aura")
		_spark = _bake_la(Vector2i(SPARK_TEXTURE_SIZE, SPARK_TEXTURE_SIZE), "spark")
		_torn = _bake_la(TORN_TEXTURE_SIZE, "torn")
		_brush = _bake_la(BRUSH_TEXTURE_SIZE, "brush")
	prewarm_art(icon_renderer)


# 종파 선택 그림: 원본을 선형 필터로 감싸고, 그릴 부분만 원본 해상도로 잘라 밝기 사본을 굽는다(물들이기 = 원본 × (1 - 세기)
# + 밝기 × 종파 색 × 세기, chosik_socket_icon_colorize 와 같은 식). 같은 텍스처·같은 부분이면 다시 굽지 않는다.
static func prewarm_art(icon_renderer: Object) -> int:
	if icon_renderer == null or not icon_renderer.has_method("get_icon_texture"):
		return 0
	var ready := 0
	for skill_id: String in ChosikSocketCatalog.get_supported_skill_ids():
		var texture := icon_renderer.call("get_icon_texture", skill_id) as Texture2D
		if texture == null:
			continue
		var icon_path := str(icon_renderer.call("get_icon_path", skill_id)) if icon_renderer.has_method("get_icon_path") else ""
		var region_uv := ChosikSocketCatalog.get_branch_art_region(skill_id, icon_path)
		if not _peek_art_entry(skill_id, texture, region_uv).is_empty():
			ready += 1
			continue
		var image: Image = texture.get_image()
		if image == null or image.is_empty():
			continue
		if image.is_compressed() and image.decompress() != OK:
			continue
		var image_size := Vector2(image.get_size())
		var crop := Rect2i(Vector2i((region_uv.position * image_size).round()), Vector2i((region_uv.size * image_size).round()))
		crop = crop.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
		if not crop.has_area():
			continue
		var luminance := image.get_region(crop)
		var longest := maxi(luminance.get_width(), luminance.get_height())
		if longest > MAX_ART_EDGE:
			var ratio := float(MAX_ART_EDGE) / float(longest)
			luminance.resize(
				maxi(1, int(round(float(luminance.get_width()) * ratio))),
				maxi(1, int(round(float(luminance.get_height()) * ratio))),
				Image.INTERPOLATE_BILINEAR
			)
		luminance.convert(Image.FORMAT_LA8)
		var art_texture := CanvasTexture.new()
		art_texture.diffuse_texture = texture
		art_texture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var luminance_texture := CanvasTexture.new()
		luminance_texture.diffuse_texture = ImageTexture.create_from_image(luminance)
		luminance_texture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_art_entries[skill_id] = {
			"source": weakref(texture),
			"region": region_uv,
			"art": art_texture,
			"luminance": luminance_texture,
		}
		ready += 1
	return ready


# 그리기 전용 조회(만들지 않음). 원본이 바뀌었거나 잘라 둔 부분이 다르면 빈 값.
static func _peek_art_entry(skill_id: String, texture: Texture2D, region_uv: Rect2) -> Dictionary:
	var entry: Dictionary = _art_entries.get(skill_id, {})
	if entry.is_empty() or texture == null:
		return {}
	var source_ref: WeakRef = entry.get("source", null)
	if source_ref == null or source_ref.get_ref() != texture or not (entry.get("region", Rect2()) as Rect2).is_equal_approx(region_uv):
		return {}
	return entry


# 한 카드 자리의 배치. 그리는 쪽과 시험이 같이 쓴다. grow = 그림 커짐(0 = 기본), lift = 그림을 위로 올리는 화소.
static func panel_layout(rect: Rect2, art_aspect: float, grow: float = 0.0, lift: float = 0.0) -> Dictionary:
	if not rect.has_area():
		return {}
	var inset := maxf(3.0, rect.size.x * 0.012)
	var inner := rect.grow(-inset)
	var art_zone := Rect2(inner.position, Vector2(inner.size.x, rect.size.y * ART_ZONE_HEIGHT_RATIO - inset))
	var paper_top := rect.position.y + rect.size.y * PAPER_TOP_RATIO
	var paper := Rect2(Vector2(inner.position.x, paper_top), Vector2(inner.size.x, maxf(1.0, inner.end.y - paper_top)))
	var fit_box := Rect2(
		art_zone.position + Vector2(art_zone.size.x * ART_FIT_MARGIN_X_RATIO, art_zone.size.y * ART_FIT_TOP_RATIO),
		Vector2(art_zone.size.x * (1.0 - 2.0 * ART_FIT_MARGIN_X_RATIO), art_zone.size.y * ART_FIT_HEIGHT_RATIO)
	)
	var aspect := maxf(0.2, art_aspect)
	var art_size := fit_box.size
	if aspect > art_size.x / art_size.y:
		art_size.y = art_size.x / aspect
	else:
		art_size.x = art_size.y * aspect
	var base_art := Rect2(fit_box.get_center() - art_size * 0.5, art_size)
	var grown_size := art_size * (1.0 + grow)
	var art := Rect2(base_art.get_center() - grown_size * 0.5 - Vector2(0.0, lift), grown_size)
	var plate := Rect2(
		Vector2(paper.position.x + paper.size.x * 0.12, paper.position.y + paper.size.y * 0.075),
		Vector2(paper.size.x * 0.76, paper.size.y * 0.165)
	)
	var identity_center := Vector2(paper.get_center().x, plate.end.y + paper.size.y * 0.095)
	var rows_top := identity_center.y + paper.size.y * 0.075
	var rows := Rect2(
		Vector2(paper.position.x + paper.size.x * 0.08, rows_top),
		Vector2(paper.size.x * 0.84, maxf(1.0, paper.end.y - paper.size.y * 0.05 - rows_top))
	)
	return {
		"rect": rect,
		"art_zone": art_zone,
		"art_base": base_art,
		"art": art,
		"paper": paper,
		"plate": plate,
		"identity_center": identity_center,
		"rows": rows,
	}


# 강화 모달이 카드 띠를 덮은 뒤 부른다. cards[i].branch_pick 이 있는 카드만 그린다.
func draw(
	canvas: CanvasItem,
	cards: Array,
	card_rects: Array,
	icon_renderer: Object,
	ornament_atlas: Texture2D,
	paper_texture: Texture2D,
	reduced_lod: bool,
	time_sec: float
) -> Dictionary:
	_last_receipt = {}
	if canvas == null:
		return {}
	var static_lod := reduced_lod
	var clock := 0.0 if static_lod else time_sec
	var any_selected := false
	for card_value: Variant in cards:
		if card_value is Dictionary and bool((card_value as Dictionary).get("selected", false)):
			any_selected = true
	var panels: Array[Dictionary] = []
	for index in range(mini(cards.size(), card_rects.size())):
		if not (cards[index] is Dictionary) or not (card_rects[index] is Rect2):
			continue
		var card := cards[index] as Dictionary
		var panel_value: Variant = card.get("branch_pick", {})
		if not (panel_value is Dictionary) or (panel_value as Dictionary).is_empty():
			continue
		panels.append(_draw_panel(
			canvas,
			index,
			card,
			panel_value as Dictionary,
			card_rects[index] as Rect2,
			icon_renderer,
			ornament_atlas,
			paper_texture,
			any_selected,
			static_lod,
			clock
		))
	_last_receipt = {
		"view": "branch",
		"panels": panels,
		"static_lod": static_lod,
		"textures_ready": is_prewarmed(),
	}
	return _last_receipt


func _draw_panel(
	canvas: CanvasItem,
	index: int,
	card: Dictionary,
	panel: Dictionary,
	rect: Rect2,
	icon_renderer: Object,
	ornament_atlas: Texture2D,
	paper_texture: Texture2D,
	any_selected: bool,
	static_lod: bool,
	clock: float
) -> Dictionary:
	var hover := smoothstep(0.0, 1.0, clampf(float(card.get("hover_blend", 0.0)), 0.0, 1.0))
	var pressed := bool(card.get("pressed", false))
	var selected := bool(card.get("selected", false))
	var accent: Color = panel.get("accent", Color(1.0, 0.86, 0.52))
	var region_uv: Rect2 = panel.get("art_region", Rect2(0.19, 0.19, 0.62, 0.62))
	var grow := ART_HOVER_GROWTH * hover - (ART_PRESS_SHRINK if pressed else 0.0)
	var lift := rect.size.y * ART_SELECTED_LIFT_RATIO if selected else 0.0
	var layout := panel_layout(rect, region_uv.size.x / maxf(0.01, region_uv.size.y), grow, lift)
	var art: Rect2 = layout["art"]
	var art_zone: Rect2 = layout["art_zone"]
	var paper: Rect2 = layout["paper"]
	var pulse := 0.5 if static_lod else 0.5 + 0.5 * sin(clock * 2.1 + float(index) * 1.7)
	var dim := UNSELECTED_DIM if any_selected and not selected else 1.0

	# 1) 바탕: 카드 자리 전체를 먹빛으로 채운다(그림 가장자리 번짐 덮개와 같은 색이라 이음매가 없다).
	canvas.draw_rect(Rect2(rect.position + Vector2(4.0, 6.0), rect.size), Color(0.0, 0.0, 0.0, 0.35))
	canvas.draw_rect(rect, BACKDROP)
	# 2) 그림(틀 없이): 둥근 금테 안쪽만 잘라 그리고 가장자리를 바탕색으로 번지게 덮는다.
	var brightness := (1.0 + 0.10 * hover) * dim
	var art_source := _draw_art(canvas, icon_renderer, panel, art, region_uv, Color(brightness, brightness, brightness, 1.0))
	# 3) 그림 둘레 빛무리(종파 색): 가운데는 비워 그림이 흐려지지 않게 둘레만 빛난다.
	var aura_alpha := clampf((0.30 + 0.10 * pulse + 0.18 * hover + (0.20 if selected else 0.0)) * dim, 0.0, 1.0)
	_draw_texture_centered(canvas, _aura, art.get_center(), art.size * Vector2(1.30, 1.55), Color(accent.r, accent.g, accent.b, aura_alpha))
	# 4) 불티: 그림 아래에서 피어올라 사라진다(정적 LOD 는 멈춘 자리).
	_draw_embers(canvas, art_zone, index, accent, clock, clampf((0.55 + 0.25 * hover + (0.30 if selected else 0.0)) * dim, 0.0, 1.0))
	# 5) 먹 산 실루엣 → (고른 종파는 한지 뒤에서 올라오는 종파 색 빛) → 한지(찢긴 위 끝) → 장식.
	_draw_mountains(canvas, ornament_atlas, Rect2(
		Vector2(art_zone.position.x, paper.position.y - rect.size.y * MOUNTAIN_HEIGHT_RATIO * 0.80),
		Vector2(art_zone.size.x, rect.size.y * MOUNTAIN_HEIGHT_RATIO)
	), accent)
	var underglow := 0.0
	if selected:
		underglow = 0.50 + 0.12 * pulse
		_draw_texture_centered(canvas, _aura, Vector2(art_zone.get_center().x, paper.position.y), Vector2(art_zone.size.x * 1.05, rect.size.y * 0.26), Color(accent.r, accent.g, accent.b, underglow))
	_draw_paper(canvas, paper, rect.size.y * TORN_EDGE_HEIGHT_RATIO, paper_texture, ornament_atlas, index)
	canvas.draw_rect(rect, Color(FRAME_GOLD.r, FRAME_GOLD.g, FRAME_GOLD.b, 0.72), false, maxf(1.0, rect.size.x * 0.0022))
	RuntimePerkTraditionalChrome.draw_grid_corner_brackets(canvas, rect.grow(-3.0), 0.85)
	# 6) 글: 종파 이름 붓띠, 한 줄 성격, 효과 줄.
	var text_receipt := _draw_texts(canvas, layout, panel, accent, selected, hover)
	var receipt := {
		"index": index,
		"rect": rect,
		"art": art,
		"art_base": layout["art_base"],
		"art_zone": art_zone,
		"art_region": region_uv,
		"art_source": art_source,
		"grow": grow,
		"hover": hover,
		"pressed": pressed,
		"selected": selected,
		"dim": dim,
		"aura_alpha": aura_alpha,
		"underglow": underglow,
		"paper": paper,
	}
	receipt.merge(text_receipt, true)
	return receipt


# 그림 텍스처를 받을 수 있으면 금테 안쪽만 잘라 그린다(region). 못 받으면 아이콘 전체를 그리고 번짐 덮개를 두 번 얹어 금테를 가린다.
func _draw_art(canvas: CanvasItem, icon_renderer: Object, panel: Dictionary, art: Rect2, region_uv: Rect2, modulate: Color) -> String:
	var icon_id := str(panel.get("icon_id", ""))
	var tint: Color = panel.get("tint", Color.WHITE)
	var texture: Texture2D = null
	if icon_renderer != null and icon_renderer.has_method("get_icon_texture") and not icon_id.is_empty():
		texture = icon_renderer.call("get_icon_texture", icon_id) as Texture2D
	var source := "none"
	var entry := _peek_art_entry(icon_id, texture, region_uv)
	if not entry.is_empty():
		var size := Vector2(texture.get_size())
		canvas.draw_texture_rect_region(entry["art"] as Texture2D, art, Rect2(region_uv.position * size, region_uv.size * size), modulate)
		if ChosikSocketIconColorize.is_colorize_tint(tint):
			canvas.draw_texture_rect(entry["luminance"] as Texture2D, art, false, Color(
				modulate.r * tint.r,
				modulate.g * tint.g,
				modulate.b * tint.b,
				modulate.a * clampf(tint.a, 0.0, 1.0)
			))
		source = "region_hd"
		_draw_fade(canvas, art)
	elif texture != null:
		var size := Vector2(texture.get_size())
		var region := Rect2(region_uv.position * size, region_uv.size * size)
		if ChosikSocketIconColorize.is_colorize_tint(tint):
			ChosikSocketIconColorize.draw_texture_rect_region(canvas, texture, art, region, modulate, tint)
		else:
			canvas.draw_texture_rect_region(texture, art, region, modulate)
		source = "region"
		_draw_fade(canvas, art)
	elif icon_renderer != null and icon_renderer.has_method("draw_icon") and not icon_id.is_empty():
		var side := minf(art.size.x, art.size.y)
		var square := Rect2(art.get_center() - Vector2.ONE * side * 0.5, Vector2.ONE * side)
		# 덕 타이핑 대역 객체의 인자 수를 맞춘다(GRT-048): 색이 있을 때만 6번째 인자.
		if ChosikSocketIconColorize.is_colorize_tint(tint):
			icon_renderer.draw_icon(canvas, icon_id, square, modulate.a, true, tint)
		else:
			icon_renderer.draw_icon(canvas, icon_id, square, modulate.a, true)
		_draw_fade(canvas, square)
		_draw_fade(canvas, square)
		source = "icon_fallback"
	return source


func _draw_fade(canvas: CanvasItem, rect: Rect2) -> void:
	if _fade != null:
		canvas.draw_texture_rect(_fade, rect, false, BACKDROP)
		return
	# 프리웜 전 폴백: 가장자리 띠만 바탕색으로 덮는다.
	var band := minf(rect.size.x, rect.size.y) * 0.16
	canvas.draw_rect(Rect2(rect.position, Vector2(rect.size.x, band)), BACKDROP)
	canvas.draw_rect(Rect2(Vector2(rect.position.x, rect.end.y - band), Vector2(rect.size.x, band)), BACKDROP)
	canvas.draw_rect(Rect2(rect.position, Vector2(band, rect.size.y)), BACKDROP)
	canvas.draw_rect(Rect2(Vector2(rect.end.x - band, rect.position.y), Vector2(band, rect.size.y)), BACKDROP)


func _draw_embers(canvas: CanvasItem, zone: Rect2, panel_index: int, accent: Color, clock: float, strength: float) -> void:
	if _spark == null or strength <= 0.0:
		return
	var light := accent.lerp(Color.WHITE, 0.45)
	for ember in range(EMBER_COUNT):
		var seed := float(ember) * 0.618 + float(panel_index) * 0.37
		var period := 3.2 + fposmod(seed * 3.7, 1.0) * 1.8
		var phase := fposmod(clock / period + fposmod(seed * 5.1, 1.0), 1.0)
		var x := zone.position.x + zone.size.x * (0.12 + 0.76 * fposmod(seed * 7.13, 1.0))
		x += sin(clock * 1.3 + seed * 11.0) * zone.size.x * 0.018
		var y := zone.end.y - zone.size.y * (0.10 + 0.80 * phase)
		var radius := zone.size.y * 0.012 * (0.55 + fposmod(seed * 9.7, 1.0))
		var alpha := sin(PI * phase) * strength
		_draw_texture_centered(canvas, _spark, Vector2(x, y), Vector2.ONE * radius * 2.0, Color(light.r, light.g, light.b, alpha))


# 수묵 장식 묶음(2x2)의 산 칸을 먹빛으로 눌러 그림 아래쪽 산 실루엣으로 쓴다. 텍스처가 없으면 생략.
func _draw_mountains(canvas: CanvasItem, atlas: Texture2D, rect: Rect2, accent: Color) -> void:
	if atlas == null or not rect.has_area():
		return
	var cell := Vector2(atlas.get_size()) / Vector2(RuntimePerkTraditionalChrome.ORNAMENT_ATLAS_GRID)
	var origin := cell * Vector2(RuntimePerkTraditionalChrome.ORNAMENT_MOUNTAIN_CELL)
	var region := Rect2(origin + cell * Vector2(0.02, 0.60), cell * Vector2(0.97, 0.38))
	var ink := BACKDROP.lerp(accent, 0.16)
	canvas.draw_texture_rect_region(atlas, rect, region, Color(ink.r * 1.6, ink.g * 1.6, ink.b * 1.6, 0.92))


func _draw_paper(canvas: CanvasItem, paper: Rect2, torn_height: float, paper_texture: Texture2D, atlas: Texture2D, variant: int) -> void:
	var hanji := RuntimePerkTraditionalChrome.HANJI_LIGHT
	canvas.draw_rect(paper, hanji)
	if paper_texture != null:
		var texture_size := Vector2(paper_texture.get_size())
		var crop := Vector2(texture_size.x, texture_size.x * paper.size.y / maxf(1.0, paper.size.x))
		crop.y = minf(crop.y, texture_size.y)
		var source := Rect2(Vector2(0.0, (texture_size.y - crop.y) * (0.25 + 0.5 * float(variant % 2))), crop)
		canvas.draw_texture_rect_region(paper_texture, paper, source, Color(1.0, 1.0, 1.0, RuntimePerkTraditionalChrome.CARD_PAPER_TEXTURE_ALPHA))
	# 한지 결 위쪽을 찢긴 끝 색으로 부드럽게 이어 붙인다(평평한 찢긴 띠와 결 있는 한지 사이 이음매를 지운다).
	var fade_bottom := paper.position.y + paper.size.y * 0.14
	_draw_vertical_gradient(canvas, Rect2(paper.position, Vector2(paper.size.x, fade_bottom - paper.position.y)), Color(hanji.r, hanji.g, hanji.b, 1.0), Color(hanji.r, hanji.g, hanji.b, 0.0))
	if atlas != null:
		var cell := Vector2(atlas.get_size()) / Vector2(RuntimePerkTraditionalChrome.ORNAMENT_ATLAS_GRID)
		var origin := cell * Vector2(RuntimePerkTraditionalChrome.ORNAMENT_RIVER_CELL)
		var deco := Rect2(
			Vector2(paper.position.x + paper.size.x * 0.40, paper.end.y - paper.size.y * 0.30),
			Vector2(paper.size.x * 0.58, paper.size.y * 0.28)
		)
		canvas.draw_texture_rect_region(atlas, deco, Rect2(origin + cell * Vector2(0.0, 0.35), cell * Vector2(1.0, 0.6)), Color(1.0, 1.0, 1.0, RuntimePerkTraditionalChrome.PAINTED_CARD_ORNAMENT_ALPHA))
	var torn_rect := Rect2(Vector2(paper.position.x, paper.position.y - torn_height * 0.75), Vector2(paper.size.x, torn_height))
	if _torn != null:
		canvas.draw_texture_rect(_torn, torn_rect, false, hanji)
	RuntimePerkTraditionalChrome.draw_grid_corner_brackets(canvas, Rect2(paper.position + Vector2(6.0, torn_height * 0.6), paper.size - Vector2(12.0, torn_height * 0.6 + 6.0)), 0.55)


func _draw_vertical_gradient(canvas: CanvasItem, rect: Rect2, top: Color, bottom: Color) -> void:
	if not rect.has_area():
		return
	canvas.draw_primitive(
		PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]),
		PackedColorArray([top, top, bottom, bottom]),
		PackedVector2Array()
	)


func _draw_texts(canvas: CanvasItem, layout: Dictionary, panel: Dictionary, accent: Color, selected: bool, hover: float) -> Dictionary:
	var paper: Rect2 = layout["paper"]
	var plate: Rect2 = layout["plate"]
	var plate_color: Color = panel.get("plate_color", Color(0.25, 0.18, 0.12))
	if selected or hover > 0.0:
		_draw_texture_centered(canvas, _aura, plate.get_center(), plate.size * Vector2(1.25, 2.2), Color(accent.r, accent.g, accent.b, 0.30 * maxf(hover, 1.0 if selected else 0.0)))
	if _brush != null:
		canvas.draw_texture_rect(_brush, plate, false, plate_color)
	else:
		canvas.draw_rect(plate.grow_individual(0.0, -plate.size.y * 0.15, 0.0, -plate.size.y * 0.15), plate_color)
	var name_size := clampi(int(round(paper.size.x * 0.078)), 16, 72)
	_text._draw_text_centered_fitted(canvas, str(panel.get("name", "")), plate.get_center() + Vector2(0.0, plate.size.y * 0.02), name_size, NAME_COLOR, plate.size.x * 0.72, 14)
	var identity_size := clampi(int(round(paper.size.x * 0.036)), 12, 36)
	var identity_center: Vector2 = layout["identity_center"]
	_text._draw_text_centered_fitted(canvas, str(panel.get("identity", "")), identity_center, identity_size, IDENTITY_COLOR, paper.size.x * 0.86, 11)
	var rows_rect: Rect2 = layout["rows"]
	var rows: Array[String] = []
	var rows_value: Variant = panel.get("rows", [])
	if rows_value is Array:
		for row_value: Variant in rows_value as Array:
			rows.append(str(row_value))
	var font := _text._get_font()
	var row_size := clampi(int(round(paper.size.x * 0.033)), 12, 34)
	while row_size > 11 and float(rows.size()) * float(row_size) * 1.5 > rows_rect.size.y:
		row_size -= 1
	var step := float(row_size) * 1.5
	var block_width := 0.0
	if font != null:
		for row in rows:
			block_width = maxf(block_width, _text._get_text_size(font, "• " + row, row_size).x)
	block_width = minf(block_width, rows_rect.size.x)
	var x := rows_rect.position.x + (rows_rect.size.x - block_width) * 0.5
	var baseline := rows_rect.position.y + float(row_size)
	for row in rows:
		_text._draw_text_fitted(canvas, "• " + row, Vector2(x, baseline), row_size, ROW_COLOR, rows_rect.end.x - x, 10)
		baseline += step
	return {
		"plate": plate,
		"name_size": name_size,
		"identity_center": identity_center,
		"rows_rect": rows_rect,
		"row_count": rows.size(),
		"row_size": row_size,
		"rows_left": x,
		"rows_bottom": baseline - step + float(row_size) * 0.35,
		"rows_block_width": block_width,
	}


func _draw_texture_centered(canvas: CanvasItem, texture: Texture2D, center: Vector2, size: Vector2, color: Color) -> void:
	if texture == null or color.a <= 0.0 or size.x <= 0.0 or size.y <= 0.0:
		return
	canvas.draw_texture_rect(texture, Rect2(center - size * 0.5, size), false, color)


# 굽은 장식은 크게 늘려 그리므로 선형 필터로 감싼다(캔버스 기본 필터는 가장 가까운 화소).
static func _bake_la(size: Vector2i, kind: String) -> Texture2D:
	var data := PackedByteArray()
	data.resize(size.x * size.y * 2)
	for y in range(size.y):
		for x in range(size.x):
			var uv := Vector2((float(x) + 0.5) / float(size.x), (float(y) + 0.5) / float(size.y))
			var alpha := 0.0
			match kind:
				"fade":
					alpha = _fade_pixel(uv)
				"aura":
					alpha = _aura_pixel(uv)
				"spark":
					alpha = pow(clampf(1.0 - (uv * 2.0 - Vector2.ONE).length(), 0.0, 1.0), 1.6)
				"torn":
					alpha = _torn_pixel(uv)
				"brush":
					alpha = _brush_pixel(uv)
			var offset := (y * size.x + x) * 2
			data[offset] = 255
			data[offset + 1] = clampi(int(round(alpha * 255.0)), 0, 255)
	var texture := CanvasTexture.new()
	texture.diffuse_texture = ImageTexture.create_from_image(Image.create_from_data(size.x, size.y, false, Image.FORMAT_LA8, data))
	texture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return texture


# 굽기 식(uv = 0..1). 프리웜에서만 부른다. 결정적(난수 없음).
static func _hash(x: float, y: float, seed: float) -> float:
	return fposmod(sin(x * 127.1 + y * 311.7 + seed * 74.7) * 43758.5453, 1.0)


static func _noise(point: Vector2, seed: float) -> float:
	var cell := point.floor()
	var f := point - cell
	var u := f * f * (Vector2(3.0, 3.0) - 2.0 * f)
	var a := _hash(cell.x, cell.y, seed)
	var b := _hash(cell.x + 1.0, cell.y, seed)
	var c := _hash(cell.x, cell.y + 1.0, seed)
	var d := _hash(cell.x + 1.0, cell.y + 1.0, seed)
	return lerpf(lerpf(a, b, u.x), lerpf(c, d, u.x), u.y)


static func _fbm(point: Vector2, seed: float) -> float:
	return (_noise(point, seed) * 0.57 + _noise(point * 2.1, seed + 3.0) * 0.29 + _noise(point * 4.3, seed + 7.0) * 0.14)


# 번짐 덮개: 가운데는 비고 가장자리로 갈수록 바탕색으로 덮는다. 먹이 번진 듯 들쭉날쭉하고, 사각 끝은 반드시 다 덮는다.
static func _fade_pixel(uv: Vector2) -> float:
	var point := uv * 2.0 - Vector2.ONE
	var ragged := point.length() + (_fbm(uv * Vector2(5.0, 3.0), 1.0) - 0.5) * 0.22
	var cover := smoothstep(0.66, 1.0, ragged)
	var edge := smoothstep(0.86, 1.0, maxf(absf(point.x), absf(point.y)))
	return maxf(cover, edge)


# 빛무리: 반지름 0.55 근처가 가장 밝은 넓은 고리 + 옅은 속. 가장자리에서 0.
static func _aura_pixel(uv: Vector2) -> float:
	var distance := (uv * 2.0 - Vector2.ONE).length()
	var t := (distance - 0.55) / 0.30
	var ring := exp(-t * t) * 0.85
	var fill := pow(clampf(1.0 - distance, 0.0, 1.0), 2.0) * 0.10
	return clampf(ring + fill, 0.0, 1.0) * clampf((1.0 - distance) / 0.14, 0.0, 1.0)


# 한지 찢긴 위 끝: 들쭉날쭉한 선 아래는 종이, 선 바로 위로 옅은 섬유 올.
static func _torn_pixel(uv: Vector2) -> float:
	var edge := 0.46 + (_fbm(Vector2(uv.x * 9.0, 0.5), 11.0) - 0.5) * 0.55 + (_noise(Vector2(uv.x * 46.0, 0.5), 13.0) - 0.5) * 0.14
	var paper := smoothstep(edge - 0.04, edge + 0.05, uv.y)
	var strand := 1.0 if _noise(Vector2(uv.x * 90.0, uv.y * 6.0), 17.0) >= 0.62 else 0.0
	var fiber := smoothstep(edge - 0.16, edge, uv.y) * strand * 0.45
	return maxf(paper, fiber)


# 붓띠: 양끝이 가늘어지고 마른 붓 결이 남은 가로 획.
static func _brush_pixel(uv: Vector2) -> float:
	var taper := smoothstep(0.0, 0.11, uv.x) * smoothstep(1.0, 0.87, uv.x)
	var thickness := 0.40 * taper * (0.86 + 0.14 * _fbm(Vector2(uv.x * 5.0, 0.3), 21.0))
	var distance := absf(uv.y - 0.5 - (_fbm(Vector2(uv.x * 3.0, 0.7), 23.0) - 0.5) * 0.10)
	var body := smoothstep(thickness, thickness - 0.05, distance)
	var streak := _fbm(Vector2(uv.x * 2.5, uv.y * 26.0), 25.0)
	var dry := 0.80 + 0.20 * streak
	var ends := minf(uv.x, 1.0 - uv.x)
	if ends < 0.16:
		dry *= smoothstep(0.30, 0.55, streak + ends * 2.2)
	return clampf(body * dry, 0.0, 1.0)

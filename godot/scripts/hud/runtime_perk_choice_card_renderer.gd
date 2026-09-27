extends RefCounted

# Owns choice-card painting, medallions, selection transitions and character/rarity chrome.

const OverlayTextRenderer := preload("res://scripts/hud/runtime_perk_overlay_text_renderer.gd")

var _text: OverlayTextRenderer

const ChoiceLabels := preload("res://scripts/hud/runtime_perk_choice_labels.gd")

var _labels: ChoiceLabels

const PresentationClock := preload("res://scripts/hud/runtime_perk_presentation_clock.gd")

var _clock: PresentationClock
const MetaPerf := preload("res://scripts/core/meta_screen_perf.gd")

const RuntimePerkTraditionalChrome := preload("res://scripts/hud/runtime_perk_traditional_chrome.gd")

const PERK_UNLOCK_SYMBOL_ARC_SEGMENTS := 20

const PERK_FALLBACK_SYMBOL_ARC_SEGMENTS := 24

const CARD_ICON_MEDALLION_WIDTH_RATIO := 0.51

const CARD_ICON_MEDALLION_HEIGHT_RATIO := 0.315

const CARD_ICON_DRAW_SCALE := 1.04

const CARD_ICON_MEDALLION_MIN_SIZE := 34.0

const CARD_MEDALLION_RADIUS_RATIO := 0.56

const CARD_MEDALLION_RIM_PAD := 5.0

const CARD_NAMEPLATE_TOP_RATIO := 0.386

const CARD_NAMEPLATE_HEIGHT_RATIO := 0.092

const CARD_MEDALLION_TOP_CLEARANCE_RATIO := 0.017

const CARD_MEDALLION_TOP_CLEARANCE_MIN := 4.0

const CARD_MEDALLION_TOP_CLEARANCE_MAX := 9.0

const CARD_MEDALLION_BOTTOM_CLEARANCE_RATIO := 0.013

const CARD_MEDALLION_BOTTOM_CLEARANCE_MIN := 3.0

const CARD_MEDALLION_BOTTOM_CLEARANCE_MAX := 7.0

const CARD_SELECTION_TRANSITION_MSEC := 160.0

const CARD_SELECTION_LIFT := 5.0

const CARD_SELECTION_SCALE := 0.028

const MYTHIC_GOLD_DEEP := Color(1.0, 178.0 / 255.0, 44.0 / 255.0)

const MYTHIC_GOLD_BRIGHT := Color(1.0, 224.0 / 255.0, 120.0 / 255.0)

const MYTHIC_GOLD_HIGHLIGHT := Color(1.0, 247.0 / 255.0, 214.0 / 255.0)

const MYTHIC_GOLD_AMBER := Color(1.0, 150.0 / 255.0, 30.0 / 255.0)

const MYTHIC_ORNAMENT_SPARKLE_COUNT := 7

const MYTHIC_ORNAMENT_COMPACT_SPARKLE_COUNT := 5

const MYTHIC_ORNAMENT_CROWN_MIN_REF := 70.0

var _back_glow_stylebox: StyleBoxFlat = null

var _choice_visual_signature := 0

var _choice_visual_index := -1

var _choice_visual_previous_index := -1

var _choice_visual_transition_started_msec := 0

var _traditional_ornament_atlas_texture: Texture2D = null

var _traditional_card_paper_texture: Texture2D = null


func _init(text: OverlayTextRenderer, labels: ChoiceLabels, clock: PresentationClock) -> void:
	_text = text
	_labels = labels
	_clock = clock


func _draw_cards(canvas: CanvasItem, runtime_state: Object, choices: Array, selected_index: int, view_size: Vector2, animation_time: float, icon_renderer: Object) -> void:
	var rects: Array = runtime_state.get_card_rects(view_size)
	_sync_choice_visual_selection(choices, selected_index)
	for index in range(min(choices.size(), rects.size())):
		var choice: Dictionary = _get_dict(choices[index])
		var rect: Rect2 = rects[index]
		var selected: bool = index == selected_index
		_draw_card(canvas, choice, rect, selected, animation_time, icon_renderer, _choice_visual_blend(index), index)


func _sync_choice_visual_selection(choices: Array, selected_index: int) -> void:
	var signature: int = hash(choices)
	if signature != _choice_visual_signature or _choice_visual_index < 0:
		_choice_visual_signature = signature
		_choice_visual_index = selected_index
		_choice_visual_previous_index = -1
		_choice_visual_transition_started_msec = _clock._get_draw_msec() - int(CARD_SELECTION_TRANSITION_MSEC)
		return
	if selected_index == _choice_visual_index:
		return
	_choice_visual_previous_index = _choice_visual_index
	_choice_visual_index = selected_index
	_choice_visual_transition_started_msec = _clock._get_draw_msec()


func _choice_visual_blend(index: int) -> float:
	var elapsed: float = float(_clock._get_draw_msec() - _choice_visual_transition_started_msec)
	var progress: float = clamp(elapsed / CARD_SELECTION_TRANSITION_MSEC, 0.0, 1.0)
	var eased: float = progress * progress * (3.0 - 2.0 * progress)
	if index == _choice_visual_index:
		return eased
	if index == _choice_visual_previous_index:
		return 1.0 - eased
	return 0.0


static func get_card_medallion_geometry(rect: Rect2) -> Dictionary:
	var paper_top: float = rect.position.y + RuntimePerkTraditionalChrome.CARD_PAPER_INSET
	var nameplate_top: float = rect.position.y + rect.size.y * CARD_NAMEPLATE_TOP_RATIO
	var top_clearance: float = clampf(
		rect.size.y * CARD_MEDALLION_TOP_CLEARANCE_RATIO,
		CARD_MEDALLION_TOP_CLEARANCE_MIN,
		CARD_MEDALLION_TOP_CLEARANCE_MAX
	)
	var bottom_clearance: float = clampf(
		rect.size.y * CARD_MEDALLION_BOTTOM_CLEARANCE_RATIO,
		CARD_MEDALLION_BOTTOM_CLEARANCE_MIN,
		CARD_MEDALLION_BOTTOM_CLEARANCE_MAX
	)
	var band_top: float = paper_top + top_clearance
	var band_bottom: float = max(band_top, nameplate_top - bottom_clearance)
	var band_radius: float = (band_bottom - band_top) * 0.5
	var icon_size: float = min(
		rect.size.x * CARD_ICON_MEDALLION_WIDTH_RATIO,
		rect.size.y * CARD_ICON_MEDALLION_HEIGHT_RATIO
	)
	# 밴드가 비율보다 우선한다 -- 넘치면 테두리/이름판을 파고든다.
	icon_size = min(icon_size, (band_radius - CARD_MEDALLION_RIM_PAD) / CARD_MEDALLION_RADIUS_RATIO)
	icon_size = max(CARD_ICON_MEDALLION_MIN_SIZE, icon_size)
	return {
		"center": Vector2(rect.get_center().x, (band_top + band_bottom) * 0.5),
		"radius": icon_size * CARD_MEDALLION_RADIUS_RATIO,
		"icon_size": icon_size,
		"band_top": band_top,
		"band_bottom": band_bottom,
		"paper_top": paper_top,
		"nameplate_top": nameplate_top,
	}


func _draw_card(canvas: CanvasItem, choice: Dictionary, rect: Rect2, selected: bool, animation_time: float, icon_renderer: Object, selection_blend: float = 0.0, paper_variant: int = 0) -> void:
	var card_part_start := MetaPerf.begin()
	# The hit target remains the stable layout rect. Only the painted card lifts and
	# grows, so mouse/keyboard ownership cannot drift during the 160 ms transition.
	var visual_scale: float = 1.0 + CARD_SELECTION_SCALE * selection_blend
	var visual_size: Vector2 = rect.size * visual_scale
	var visual_center: Vector2 = rect.get_center() + Vector2(0.0, -CARD_SELECTION_LIFT * selection_blend)
	rect = Rect2(visual_center - visual_size * 0.5, visual_size)
	var icon_color: Color = _get_color(choice.get("icon_color", Color(100.0 / 255.0, 150.0 / 255.0, 1.0)))
	var is_gold_conversion: bool = bool(choice.get("is_gold_conversion", false))
	if is_gold_conversion:
		# The reward remains legible as gold, but its surrounding engraving uses
		# aged brass instead of the former mobile-game yellow highlight.
		icon_color = Color(148.0 / 255.0, 109.0 / 255.0, 58.0 / 255.0)
	var rarity: String = str(choice.get("rarity", "common"))
	var is_mythic: bool = rarity == "mythic"
	var is_unique: bool = bool(choice.get("is_unique", false)) or rarity == "legendary"
	# 절세무공(mythic)은 레전더리보다 상위 프리미엄 — 골드 배경/테두리/이름을 공유하고,
	# 소유 그리드와 동일한 금빛 오너먼트(뒤 글로우 + 위 프레임)를 선택 카드에도 입힌다.
	var is_premium: bool = is_unique or is_mythic
	var is_dowsing_bonus: bool = bool(choice.get("is_dowsing_goggles_bonus", false))
	var pulse: float = 0.5 + 0.5 * sin(float(_clock._get_draw_msec()) * 0.006)
	var alpha: float = clamp(animation_time / 0.24, 0.0, 1.0) * lerpf(0.89, 1.0, selection_blend)

	# 금빛 오너먼트 글로우는 카드 배경보다 뒤에 깔린다(bg 이전). 프레임은 함수 말미에.
	if is_mythic:
		_draw_mythic_ornament_glow(canvas, rect, alpha, 0.9)

	if is_dowsing_bonus:
		var jade_glow := Color(104.0 / 255.0, 169.0 / 255.0, 151.0 / 255.0, (0.16 + 0.12 * pulse) * alpha)
		canvas.draw_rect(rect.grow(7.0), jade_glow, false, 2.0)
	_draw_character_outer_glow(canvas, rect, str(choice.get("character_restriction", "")), alpha * 0.42, pulse)

	MetaPerf.finish("card.glow", card_part_start)
	card_part_start = MetaPerf.begin()
	var paper_rect: Rect2 = RuntimePerkTraditionalChrome.draw_card_base(
		canvas,
		rect,
		selected,
		is_premium,
		alpha,
		pulse,
		paper_variant,
		_traditional_ornament_atlas_texture,
		_traditional_card_paper_texture
	)
	_draw_character_edge(canvas, rect.grow(-3.0), str(choice.get("character_restriction", "")), alpha * 0.46, pulse)

	MetaPerf.finish("card.base_border", card_part_start)
	card_part_start = MetaPerf.begin()
	var medallion: Dictionary = get_card_medallion_geometry(rect)
	var icon_size: float = float(medallion.get("icon_size", 56.0))
	var icon_center: Vector2 = medallion.get("center", rect.get_center())
	var medallion_radius: float = float(medallion.get("radius", icon_size * CARD_MEDALLION_RADIUS_RATIO))
	canvas.draw_circle(icon_center, medallion_radius + CARD_MEDALLION_RIM_PAD, Color(44.0 / 255.0, 31.0 / 255.0, 20.0 / 255.0, 0.94 * alpha))
	canvas.draw_circle(icon_center, medallion_radius + 1.0, Color(17.0 / 255.0, 25.0 / 255.0, 30.0 / 255.0, 0.96 * alpha))
	canvas.draw_arc(icon_center, medallion_radius + 2.0, 0.0, TAU, 32, Color(188.0 / 255.0, 143.0 / 255.0, 66.0 / 255.0, 0.90 * alpha), 2.0)
	canvas.draw_arc(icon_center, medallion_radius - 3.0, 0.0, TAU, 32, Color(icon_color.r, icon_color.g, icon_color.b, 0.48 * alpha), 1.2)
	# Source PNGs already carry transparent breathing room around their ink disc.
	# Fill the medallion with that disc while keeping a narrow dark-metal reveal.
	var icon_draw_size: float = icon_size * CARD_ICON_DRAW_SCALE
	var icon_rect := Rect2(icon_center - Vector2.ONE * icon_draw_size * 0.5, Vector2.ONE * icon_draw_size)
	_draw_icon(canvas, icon_renderer, choice, icon_rect, alpha)
	RuntimePerkTraditionalChrome.draw_medallion_finish(
		canvas,
		icon_center,
		medallion_radius,
		is_gold_conversion,
		alpha
	)
	_draw_chosik_sockets(canvas, choice, icon_rect, alpha)

	MetaPerf.finish("card.medallion_icon", card_part_start)
	card_part_start = MetaPerf.begin()
	var nameplate_h: float = clamp(rect.size.y * CARD_NAMEPLATE_HEIGHT_RATIO, 27.0, 38.0)
	var nameplate_y: float = float(medallion.get("nameplate_top", rect.position.y + rect.size.y * CARD_NAMEPLATE_TOP_RATIO))
	var nameplate := Rect2(
		Vector2(paper_rect.position.x + 8.0, nameplate_y),
		Vector2(max(40.0, paper_rect.size.x - 16.0), nameplate_h)
	)
	RuntimePerkTraditionalChrome.draw_nameplate(canvas, nameplate, selected, is_premium, alpha)
	var name := str(choice.get("name", "알 수 없음"))
	var name_color: Color = Color(235.0 / 255.0, 222.0 / 255.0, 188.0 / 255.0, alpha)
	if is_premium:
		name_color = Color(1.0, 218.0 / 255.0, 116.0 / 255.0, alpha)
	var name_size: int = clampi(int(round(rect.size.x * 0.072)), 13, 24)
	_text._draw_text_centered_fitted(canvas, name, nameplate.get_center() + Vector2(0.0, 1.0), name_size, name_color, nameplate.size.x - 16.0, 11)
	var rank_text := _labels._level_text(choice)
	var rank_size: int = clampi(int(round(rect.size.x * 0.057)), 11, 18)
	var rank_y: float = nameplate.end.y + max(14.0, rect.size.y * 0.045)
	_text._draw_text_centered(canvas, rank_text, Vector2(rect.get_center().x, rank_y), rank_size, _labels._level_color(choice, is_premium, alpha))
	canvas.draw_line(
		Vector2(paper_rect.position.x + 13.0, rank_y + 12.0),
		Vector2(paper_rect.end.x - 13.0, rank_y + 12.0),
		Color(116.0 / 255.0, 87.0 / 255.0, 50.0 / 255.0, 0.38 * alpha),
		1.0
	)

	if is_dowsing_bonus:
		var bonus_badge := Rect2(rect.position + Vector2(8.0, 8.0), Vector2(30.0, 18.0))
		canvas.draw_rect(bonus_badge, Color(20.0 / 255.0, 52.0 / 255.0, 47.0 / 255.0, 0.94 * alpha))
		canvas.draw_rect(bonus_badge, Color(108.0 / 255.0, 169.0 / 255.0, 151.0 / 255.0, 0.82 * alpha), false, 1.0)
		_text._draw_text_centered(canvas, "+1", bonus_badge.get_center() + Vector2(0.0, 1.0), 11, Color(205.0 / 255.0, 225.0 / 255.0, 202.0 / 255.0, alpha))

	if _labels._shows_character_unlock_badge(choice):
		var badge_rect := Rect2(Vector2(rect.end.x - 32.0, rect.position.y + 8.0), Vector2(24.0, 18.0))
		canvas.draw_rect(badge_rect, Color(18.0 / 255.0, 32.0 / 255.0, 42.0 / 255.0, 0.92 * alpha))
		canvas.draw_rect(badge_rect, Color(188.0 / 255.0, 143.0 / 255.0, 66.0 / 255.0, 0.82 * alpha), false, 1.0)
		_text._draw_text_centered(canvas, "A", badge_rect.get_center() + Vector2(0.0, 1.0), 12, Color(236.0 / 255.0, 220.0 / 255.0, 178.0 / 255.0, alpha))

	# 절세무공 금빛 프레임(오너먼트)은 카드 내용 전부 위에 — 소유 그리드와 동일한 프리미엄 표현.
	if is_mythic:
		_draw_mythic_ornament_frame(canvas, rect, alpha, 0.9)
	MetaPerf.finish("card.nameplate_text_finish", card_part_start)


func _draw_character_edge(canvas: CanvasItem, rect: Rect2, restriction: String, alpha: float, pulse: float) -> void:
	if restriction == "":
		return
	var theme: Dictionary = _character_edge_theme(restriction, alpha, pulse)
	if theme.is_empty():
		return
	var main: Color = theme.get("main", Color(0.0, 0.0, 0.0, 0.0))
	var accent: Color = theme.get("accent", main)
	var highlight: Color = theme.get("highlight", accent)
	var fast_pulse: float = 0.5 + 0.5 * sin(float(_clock._get_draw_msec()) * 0.0108)
	var marker: String = str(theme.get("marker", "energy"))

	# Inner glow band (Python parity: 7-layer inset, brightest near edge fading inward).
	for inset in range(1, 8):
		var band_alpha: float = clamp((0.42 + 0.22 * pulse) - float(inset) * 0.048, 0.0, 1.0) * alpha
		if band_alpha <= 0.003:
			continue
		canvas.draw_rect(rect.grow(-float(inset)), Color(main.r, main.g, main.b, band_alpha), false, 1.0)

	# Pulsing main accent border (stronger than the card's static border).
	var main_alpha: float = (0.65 + 0.25 * pulse) * alpha
	canvas.draw_rect(rect.grow(1.0), Color(accent.r, accent.g, accent.b, main_alpha), false, 2.0)

	# Inner highlight line (close to white at peak pulse).
	var hl_alpha: float = (0.34 + 0.26 * pulse) * alpha
	canvas.draw_rect(rect.grow(-3.0), Color(highlight.r, highlight.g, highlight.b, hl_alpha), false, 1.0)

	var corner_len: float = min(18.0, rect.size.x * 0.16)
	var corner_accent := Color(accent.r, accent.g, accent.b, (0.62 + 0.22 * pulse) * alpha)
	var corner_highlight := Color(highlight.r, highlight.g, highlight.b, (0.48 + 0.24 * pulse) * alpha)
	_draw_character_edge_corners(canvas, rect, corner_accent, corner_highlight, corner_len)

	if marker == "poison":
		_draw_viper_edge_marks(canvas, rect, main, accent, highlight, alpha, pulse, fast_pulse)
	elif marker == "mecha":
		_draw_optimus_edge_marks(canvas, rect, main, accent, highlight, alpha, pulse, fast_pulse)
	elif marker == "tactical":
		_draw_soldier_edge_marks(canvas, rect, main, accent, highlight, alpha, pulse, fast_pulse)
	else:
		_draw_smasher_edge_marks(canvas, rect, main, accent, highlight, alpha, pulse, fast_pulse)


func _draw_character_outer_glow(canvas: CanvasItem, rect: Rect2, restriction: String, alpha: float, pulse: float) -> void:
	if restriction == "":
		return
	var theme: Dictionary = _character_edge_theme(restriction, alpha, pulse)
	if theme.is_empty():
		return
	var main: Color = theme.get("main", Color(0.0, 0.0, 0.0, 0.0))
	var sb: StyleBoxFlat = _get_back_glow_stylebox()
	var corner_radius: int = int(clamp(round(rect.size.y * 0.18), 8.0, 16.0))
	sb.corner_radius_top_left = corner_radius
	sb.corner_radius_top_right = corner_radius
	sb.corner_radius_bottom_left = corner_radius
	sb.corner_radius_bottom_right = corner_radius
	for grow in [8.0, 6.0, 4.0, 2.0]:
		var alpha_byte: float = (50.0 - grow * 5.0) + pulse * 25.0
		var glow_alpha: float = clamp(alpha_byte / 255.0, 0.0, 1.0) * alpha
		if glow_alpha <= 0.003:
			continue
		sb.bg_color = Color(main.r, main.g, main.b, glow_alpha)
		canvas.draw_style_box(sb, rect.grow(grow))


func _get_back_glow_stylebox() -> StyleBoxFlat:
	if _back_glow_stylebox == null:
		_back_glow_stylebox = StyleBoxFlat.new()
		_back_glow_stylebox.anti_aliasing = true
		_back_glow_stylebox.anti_aliasing_size = 1.0
	return _back_glow_stylebox


func _character_edge_theme(restriction: String, alpha: float = 1.0, pulse: float = 0.5) -> Dictionary:
	match restriction:
		"smasher":
			return {
				"main": Color(0.0, 200.0 / 255.0, 1.0, alpha),
				"accent": Color(120.0 / 255.0, 240.0 / 255.0, 1.0, alpha),
				"highlight": Color(210.0 / 255.0, 1.0, 1.0, alpha),
				"marker": "energy",
				"pulse": pulse,
			}
		"viper":
			return {
				"main": Color(160.0 / 255.0, 0.0, 220.0 / 255.0, alpha),
				"accent": Color(200.0 / 255.0, 80.0 / 255.0, 1.0, alpha),
				"highlight": Color(240.0 / 255.0, 160.0 / 255.0, 1.0, alpha),
				"marker": "poison",
				"pulse": pulse,
			}
		"optimus":
			return {
				"main": Color(1.0, 140.0 / 255.0, 0.0, alpha),
				"accent": Color(1.0, 200.0 / 255.0, 80.0 / 255.0, alpha),
				"highlight": Color(1.0, 230.0 / 255.0, 150.0 / 255.0, alpha),
				"marker": "mecha",
				"pulse": pulse,
			}
		"soldier", "commando":
			return {
				"main": Color(80.0 / 255.0, 200.0 / 255.0, 60.0 / 255.0, alpha),
				"accent": Color(150.0 / 255.0, 240.0 / 255.0, 110.0 / 255.0, alpha),
				"highlight": Color(210.0 / 255.0, 1.0, 190.0 / 255.0, alpha),
				"marker": "tactical",
				"pulse": pulse,
			}
		_:
			return {}


func _draw_character_edge_corners(canvas: CanvasItem, rect: Rect2, accent: Color, highlight: Color, corner_len: float) -> void:
	var left: float = rect.position.x + 5.0
	var right: float = rect.end.x - 5.0
	var top: float = rect.position.y + 5.0
	var bottom: float = rect.end.y - 5.0
	var corners: Array[Dictionary] = [
		{"point": Vector2(left, top), "dir": Vector2(1.0, 1.0)},
		{"point": Vector2(right, top), "dir": Vector2(-1.0, 1.0)},
		{"point": Vector2(left, bottom), "dir": Vector2(1.0, -1.0)},
		{"point": Vector2(right, bottom), "dir": Vector2(-1.0, -1.0)},
	]
	for corner in corners:
		var point: Vector2 = corner.get("point", Vector2.ZERO)
		var dir: Vector2 = corner.get("dir", Vector2.ONE)
		canvas.draw_line(point, point + Vector2(corner_len * dir.x, 0.0), accent, 2.0)
		canvas.draw_line(point, point + Vector2(0.0, corner_len * dir.y), accent, 2.0)
		canvas.draw_line(point, point + Vector2(corner_len * 0.56 * dir.x, 0.0), highlight, 1.0)


func _draw_smasher_edge_marks(
	canvas: CanvasItem,
	rect: Rect2,
	main: Color,
	accent: Color,
	highlight: Color,
	alpha: float,
	_pulse: float,
	fast_pulse: float
) -> void:
	# 4-corner lightning sparks (Python: 15-frame cycle, phases 0..9 render with
	# size 4 → 3 → 2 px depending on phase, brightest at phase 0).
	var phase_base: int = int(float(_clock._get_draw_msec()) * 0.06)
	var corners: Array[Vector2] = [
		rect.position + Vector2(6.0, 6.0),
		Vector2(rect.end.x - 7.0, rect.position.y + 6.0),
		Vector2(rect.position.x + 6.0, rect.end.y - 7.0),
		rect.end - Vector2(7.0, 7.0),
	]
	for ci in range(corners.size()):
		var spark_phase: int = (phase_base + ci * 5) % 15
		if spark_phase >= 10:
			continue
		var spark_alpha: float = clamp((220.0 - float(spark_phase) * 18.0) / 255.0, 0.0, 1.0) * alpha
		if spark_alpha <= 0.005:
			continue
		var spark_r: float = 4.0 if spark_phase < 3 else (3.0 if spark_phase < 6 else 2.0)
		if spark_phase < 3:
			canvas.draw_circle(corners[ci], spark_r + 1.0, Color(main.r, main.g, main.b, spark_alpha * 0.5))
		canvas.draw_circle(corners[ci], spark_r, Color(highlight.r, highlight.g, highlight.b, spark_alpha))

	# Top/bottom zig-zag energy lines (Python: 8 segments, jitter 3px).
	var top_y: float = rect.position.y + 2.0
	var bottom_y: float = rect.end.y - 3.0
	var inner_left: float = rect.position.x + 10.0
	var inner_w: float = rect.size.x - 20.0
	var line_alpha: float = clamp((90.0 + 50.0 * fast_pulse) / 255.0, 0.0, 1.0) * alpha
	var energy_color := Color(accent.r, accent.g, accent.b, line_alpha)
	var time_ms: float = float(_clock._get_draw_msec())
	for si in range(8):
		var sx1: float = inner_left + inner_w * float(si) / 8.0
		var sx2: float = inner_left + inner_w * float(si + 1) / 8.0
		var jitter: float = sin(time_ms * 0.024 + float(si) * 1.2) * 3.0
		canvas.draw_line(Vector2(sx1, top_y + jitter), Vector2(sx2, top_y - jitter), energy_color, 1.0)
		canvas.draw_line(Vector2(sx1, bottom_y - jitter), Vector2(sx2, bottom_y + jitter), energy_color, 1.0)

	# Left/right vertical electric lines (Python: 5 segments, jitter 2px, dimmer).
	var inner_top: float = rect.position.y + 10.0
	var inner_h: float = rect.size.y - 20.0
	var side_alpha: float = clamp((70.0 + 40.0 * fast_pulse) / 255.0, 0.0, 1.0) * alpha
	var side_color := Color(main.r, main.g, main.b, side_alpha)
	for si in range(5):
		var sy1: float = inner_top + inner_h * float(si) / 5.0
		var sy2: float = inner_top + inner_h * float(si + 1) / 5.0
		var jitter: float = sin(time_ms * 0.021 + float(si) * 1.8) * 2.0
		canvas.draw_line(Vector2(rect.position.x + 2.0 + jitter, sy1), Vector2(rect.position.x + 2.0 - jitter, sy2), side_color, 1.0)
		canvas.draw_line(Vector2(rect.end.x - 3.0 - jitter, sy1), Vector2(rect.end.x - 3.0 + jitter, sy2), side_color, 1.0)


func _draw_viper_edge_marks(
	canvas: CanvasItem,
	rect: Rect2,
	main: Color,
	accent: Color,
	highlight: Color,
	alpha: float,
	_pulse: float,
	_fast_pulse: float
) -> void:
	# 12 poison smoke particles travelling along the perimeter (Python parity).
	var poison_count := 12
	var time_ms: float = float(_clock._get_draw_msec())
	var inset := 4.0
	var inner_w: float = max(1.0, rect.size.x - inset * 2.0)
	var inner_h: float = max(1.0, rect.size.y - inset * 2.0)
	var perim: float = 2.0 * (inner_w + inner_h)
	for pi in range(poison_count):
		var vt: float = fmod(time_ms * 0.0015 + float(pi) * (TAU / float(poison_count)), TAU)
		if vt < 0.0:
			vt += TAU
		var pos_on_perim: float = (vt / TAU) * perim
		var px: float = 0.0
		var py: float = 0.0
		if pos_on_perim < inner_w:
			px = rect.position.x + inset + pos_on_perim
			py = rect.position.y + 3.0
		elif pos_on_perim < inner_w + inner_h:
			px = rect.end.x - inset
			py = rect.position.y + inset + (pos_on_perim - inner_w)
		elif pos_on_perim < 2.0 * inner_w + inner_h:
			px = rect.end.x - inset - (pos_on_perim - inner_w - inner_h)
			py = rect.end.y - inset
		else:
			px = rect.position.x + 3.0
			py = rect.end.y - inset - (pos_on_perim - 2.0 * inner_w - inner_h)
		var p_alpha: float = clamp((160.0 + 70.0 * sin(time_ms * 0.009 + float(pi))) / 255.0, 0.0, 1.0) * alpha
		if p_alpha <= 0.005:
			continue
		var pr: float = 3.0 if pi % 4 == 0 else 2.0
		var pc: Color = highlight if pi % 3 == 0 else accent
		# Soft halo around bigger particles.
		if pr >= 3.0:
			canvas.draw_circle(Vector2(px, py), pr + 2.0, Color(main.r, main.g, main.b, p_alpha * 0.33))
		canvas.draw_circle(Vector2(px, py), pr, Color(pc.r, pc.g, pc.b, p_alpha))

	# 4 corner poison puddles (Python: dim outer pool + bright inner core).
	var v_corners: Array[Vector2] = [
		rect.position + Vector2(6.0, 6.0),
		Vector2(rect.end.x - 7.0, rect.position.y + 6.0),
		Vector2(rect.position.x + 6.0, rect.end.y - 7.0),
		rect.end - Vector2(7.0, 7.0),
	]
	for vi in range(v_corners.size()):
		var va: float = clamp((100.0 + 60.0 * sin(time_ms * 0.0048 + float(vi) * 1.5)) / 255.0, 0.0, 1.0) * alpha
		if va <= 0.005:
			continue
		canvas.draw_circle(v_corners[vi], 4.0, Color(main.r, main.g, main.b, va * 0.5))
		canvas.draw_circle(v_corners[vi], 2.0, Color(accent.r, accent.g, accent.b, va))


func _draw_optimus_edge_marks(
	canvas: CanvasItem,
	rect: Rect2,
	main: Color,
	accent: Color,
	highlight: Color,
	alpha: float,
	pulse: float,
	_fast_pulse: float
) -> void:
	# L-shape gear/circuit corner decorations (Python: 4 corners, 2 thick + 2 thin lines each).
	var corner_len: float = 14.0
	var ca: float = clamp((180.0 + 60.0 * pulse) / 255.0, 0.0, 1.0) * alpha
	if ca > 0.005:
		var ax := Color(accent.r, accent.g, accent.b, ca)
		var hx := Color(highlight.r, highlight.g, highlight.b, ca * 0.5)
		var lx: float = rect.position.x
		var rx: float = rect.end.x
		var ty: float = rect.position.y
		var by: float = rect.end.y
		# top-left
		canvas.draw_line(Vector2(lx + 3.0, ty + 6.0), Vector2(lx + 3.0, ty + 6.0 + corner_len), ax, 2.0)
		canvas.draw_line(Vector2(lx + 3.0, ty + 6.0), Vector2(lx + 3.0 + corner_len, ty + 6.0), ax, 2.0)
		canvas.draw_line(Vector2(lx + 5.0, ty + 8.0), Vector2(lx + 5.0, ty + 8.0 + corner_len - 4.0), hx, 1.0)
		canvas.draw_line(Vector2(lx + 5.0, ty + 8.0), Vector2(lx + 5.0 + corner_len - 4.0, ty + 8.0), hx, 1.0)
		# top-right
		canvas.draw_line(Vector2(rx - 4.0, ty + 6.0), Vector2(rx - 4.0, ty + 6.0 + corner_len), ax, 2.0)
		canvas.draw_line(Vector2(rx - 4.0, ty + 6.0), Vector2(rx - 4.0 - corner_len, ty + 6.0), ax, 2.0)
		canvas.draw_line(Vector2(rx - 6.0, ty + 8.0), Vector2(rx - 6.0, ty + 8.0 + corner_len - 4.0), hx, 1.0)
		canvas.draw_line(Vector2(rx - 6.0, ty + 8.0), Vector2(rx - 6.0 - corner_len + 4.0, ty + 8.0), hx, 1.0)
		# bottom-left
		canvas.draw_line(Vector2(lx + 3.0, by - 7.0), Vector2(lx + 3.0, by - 7.0 - corner_len), ax, 2.0)
		canvas.draw_line(Vector2(lx + 3.0, by - 7.0), Vector2(lx + 3.0 + corner_len, by - 7.0), ax, 2.0)
		canvas.draw_line(Vector2(lx + 5.0, by - 9.0), Vector2(lx + 5.0, by - 9.0 - corner_len + 4.0), hx, 1.0)
		canvas.draw_line(Vector2(lx + 5.0, by - 9.0), Vector2(lx + 5.0 + corner_len - 4.0, by - 9.0), hx, 1.0)
		# bottom-right
		canvas.draw_line(Vector2(rx - 4.0, by - 7.0), Vector2(rx - 4.0, by - 7.0 - corner_len), ax, 2.0)
		canvas.draw_line(Vector2(rx - 4.0, by - 7.0), Vector2(rx - 4.0 - corner_len, by - 7.0), ax, 2.0)
		canvas.draw_line(Vector2(rx - 6.0, by - 9.0), Vector2(rx - 6.0, by - 9.0 - corner_len + 4.0), hx, 1.0)
		canvas.draw_line(Vector2(rx - 6.0, by - 9.0), Vector2(rx - 6.0 - corner_len + 4.0, by - 9.0), hx, 1.0)

	# 6 top/bottom circuit dots (Python: pulsing per-dot phase).
	var time_ms: float = float(_clock._get_draw_msec())
	for di in range(6):
		var dx: float = rect.position.x + rect.size.x * float(di + 1) / 7.0
		var dp: float = sin(time_ms * 0.009 + float(di) * 0.9)
		var da: float = clamp((130.0 + 70.0 * dp) / 255.0, 0.0, 1.0) * alpha
		if da <= 0.005:
			continue
		var dr: float = 2.0 if dp > 0.5 else 1.0
		canvas.draw_circle(Vector2(dx, rect.position.y + 4.0), dr, Color(accent.r, accent.g, accent.b, da))
		canvas.draw_circle(Vector2(dx, rect.end.y - 5.0), dr, Color(accent.r, accent.g, accent.b, da))

	# Vertical-sweeping scanline.
	var scan_pulse: float = 0.5 + 0.5 * sin(time_ms * 0.0036)
	var scan_y: float = rect.position.y + 6.0 + (rect.size.y - 12.0) * scan_pulse
	var scan_alpha: float = clamp((40.0 + 25.0 * pulse) / 255.0, 0.0, 1.0) * alpha
	if scan_alpha > 0.004:
		canvas.draw_line(
			Vector2(rect.position.x + 4.0, scan_y),
			Vector2(rect.end.x - 5.0, scan_y),
			Color(main.r, main.g, main.b, scan_alpha),
			1.0
		)


func _draw_soldier_edge_marks(
	canvas: CanvasItem,
	rect: Rect2,
	main: Color,
	accent: Color,
	highlight: Color,
	alpha: float,
	pulse: float,
	fast_pulse: float
) -> void:
	# 4 corner tactical crosses with bright center dot.
	var marker_corners: Array[Vector2] = [
		rect.position + Vector2(9.0, 9.0),
		Vector2(rect.end.x - 10.0, rect.position.y + 9.0),
		Vector2(rect.position.x + 9.0, rect.end.y - 10.0),
		rect.end - Vector2(10.0, 10.0),
	]
	var ma: float = clamp((180.0 + 60.0 * fast_pulse) / 255.0, 0.0, 1.0) * alpha
	if ma > 0.005:
		var marker_color := Color(accent.r, accent.g, accent.b, ma)
		var center_color := Color(highlight.r, highlight.g, highlight.b, ma)
		for mc in marker_corners:
			canvas.draw_line(mc + Vector2(-4.0, 0.0), mc + Vector2(4.0, 0.0), marker_color, 2.0)
			canvas.draw_line(mc + Vector2(0.0, -4.0), mc + Vector2(0.0, 4.0), marker_color, 2.0)
			canvas.draw_circle(mc, 1.4, center_color)

	# Vertical dashed side lines.
	var dash_len: float = 5.0
	var gap: float = 5.0
	var dl_a: float = clamp((100.0 + 50.0 * pulse) / 255.0, 0.0, 1.0) * alpha
	if dl_a <= 0.005:
		return
	var dash_color := Color(main.r, main.g, main.b, dl_a)

	var dy: float = rect.position.y + 16.0
	var dy_end: float = rect.end.y - 16.0
	while dy < dy_end:
		var dy_stop: float = min(dy + dash_len, dy_end)
		canvas.draw_line(Vector2(rect.position.x + 2.0, dy), Vector2(rect.position.x + 2.0, dy_stop), dash_color, 2.0)
		canvas.draw_line(Vector2(rect.end.x - 3.0, dy), Vector2(rect.end.x - 3.0, dy_stop), dash_color, 2.0)
		dy += dash_len + gap

	# Horizontal dashed top/bottom lines (Python parity addition).
	var dx: float = rect.position.x + 16.0
	var dx_end: float = rect.end.x - 16.0
	while dx < dx_end:
		var dx_stop: float = min(dx + dash_len, dx_end)
		canvas.draw_line(Vector2(dx, rect.position.y + 2.0), Vector2(dx_stop, rect.position.y + 2.0), dash_color, 1.0)
		canvas.draw_line(Vector2(dx, rect.end.y - 3.0), Vector2(dx_stop, rect.end.y - 3.0), dash_color, 1.0)
		dx += dash_len + gap


func _draw_mythic_ornament_glow(canvas: CanvasItem, rect: Rect2, alpha: float, intensity: float = 0.6) -> void:
	if alpha <= 0.003:
		return
	intensity = clampf(intensity, 0.0, 1.0)
	var time_ms: float = float(_clock._get_draw_msec())
	var pulse: float = 0.5 + 0.5 * sin(time_ms * 0.0042)
	var ref: float = min(rect.size.x, rect.size.y)
	var scale_ref: float = clampf(ref / 120.0, 0.42, 1.0)
	var sb: StyleBoxFlat = _get_back_glow_stylebox()
	var corner_radius: int = int(clamp(round(ref * 0.16), 6.0, 18.0))
	sb.corner_radius_top_left = corner_radius
	sb.corner_radius_top_right = corner_radius
	sb.corner_radius_bottom_left = corner_radius
	sb.corner_radius_bottom_right = corner_radius
	var bloom_base: float = (0.11 + 0.13 * pulse) * (0.58 + 0.42 * intensity)
	for grow in [16.0, 11.0, 7.0, 3.0]:
		var g: float = grow * scale_ref
		var bloom_alpha: float = clampf(bloom_base - g * 0.0048, 0.0, 1.0) * alpha
		if bloom_alpha <= 0.003:
			continue
		sb.bg_color = Color(MYTHIC_GOLD_AMBER.r, MYTHIC_GOLD_AMBER.g, MYTHIC_GOLD_AMBER.b, bloom_alpha)
		canvas.draw_style_box(sb, rect.grow(g))


func _draw_mythic_ornament_frame(canvas: CanvasItem, rect: Rect2, alpha: float, intensity: float = 0.6) -> void:
	if alpha <= 0.003:
		return
	intensity = clampf(intensity, 0.0, 1.0)
	var time_ms: float = float(_clock._get_draw_msec())
	var pulse: float = 0.5 + 0.5 * sin(time_ms * 0.0042)
	var fast_pulse: float = 0.5 + 0.5 * sin(time_ms * 0.0091)
	var ref: float = min(rect.size.x, rect.size.y)
	var scale_ref: float = clampf(ref / 120.0, 0.42, 1.0)

	# Ornate double frame.
	var outer := rect.grow(2.0 * scale_ref)
	canvas.draw_rect(outer, Color(MYTHIC_GOLD_DEEP.r, MYTHIC_GOLD_DEEP.g, MYTHIC_GOLD_DEEP.b, (0.72 + 0.20 * pulse) * alpha), false, max(1.6, 2.6 * scale_ref))
	canvas.draw_rect(rect.grow(-1.5 * scale_ref), Color(MYTHIC_GOLD_BRIGHT.r, MYTHIC_GOLD_BRIGHT.g, MYTHIC_GOLD_BRIGHT.b, (0.50 + 0.28 * pulse) * alpha), false, max(1.0, 1.4 * scale_ref))

	# Corner filigree brackets + gem studs.
	var corner_len: float = clampf(ref * 0.22, 9.0, 30.0)
	var inset: float = 3.0 * scale_ref
	var lx: float = rect.position.x + inset
	var rx: float = rect.end.x - inset
	var ty: float = rect.position.y + inset
	var by: float = rect.end.y - inset
	var bracket := Color(MYTHIC_GOLD_BRIGHT.r, MYTHIC_GOLD_BRIGHT.g, MYTHIC_GOLD_BRIGHT.b, (0.80 + 0.18 * pulse) * alpha)
	var shine := Color(MYTHIC_GOLD_HIGHLIGHT.r, MYTHIC_GOLD_HIGHLIGHT.g, MYTHIC_GOLD_HIGHLIGHT.b, (0.58 + 0.32 * fast_pulse) * alpha)
	var bracket_w: float = max(1.6, 2.4 * scale_ref)
	var corners: Array = [
		[Vector2(lx, ty), Vector2(1.0, 1.0)],
		[Vector2(rx, ty), Vector2(-1.0, 1.0)],
		[Vector2(lx, by), Vector2(1.0, -1.0)],
		[Vector2(rx, by), Vector2(-1.0, -1.0)],
	]
	var gem_r: float = max(1.8, 2.8 * scale_ref)
	for corner in corners:
		var p: Vector2 = corner[0]
		var d: Vector2 = corner[1]
		canvas.draw_line(p, p + Vector2(corner_len * d.x, 0.0), bracket, bracket_w)
		canvas.draw_line(p, p + Vector2(0.0, corner_len * d.y), bracket, bracket_w)
		canvas.draw_line(p + Vector2(2.0 * d.x, 2.0 * d.y), p + Vector2(corner_len * 0.58 * d.x, 2.0 * d.y), shine, max(1.0, bracket_w * 0.5))
		canvas.draw_circle(p, gem_r, Color(MYTHIC_GOLD_DEEP.r, MYTHIC_GOLD_DEEP.g, MYTHIC_GOLD_DEEP.b, alpha))
		canvas.draw_circle(p, gem_r * 0.5, shine)

	# Orbiting golden sparkles on a path just outside the frame.
	var sparkle_path := rect.grow(3.5 * scale_ref)
	var count: int = MYTHIC_ORNAMENT_SPARKLE_COUNT if ref >= MYTHIC_ORNAMENT_CROWN_MIN_REF else MYTHIC_ORNAMENT_COMPACT_SPARKLE_COUNT
	var perim: float = 2.0 * (sparkle_path.size.x + sparkle_path.size.y)
	for si in range(count):
		var travel: float = fmod(time_ms * 0.00017 + float(si) / float(count), 1.0) * perim
		var sp: Vector2 = _perimeter_point(sparkle_path, travel)
		var twinkle: float = 0.5 + 0.5 * sin(time_ms * 0.006 + float(si) * 1.7)
		var s_alpha: float = clampf((0.34 + 0.66 * twinkle) * (0.68 + 0.32 * intensity), 0.0, 1.0) * alpha
		if s_alpha <= 0.02:
			continue
		_draw_gold_sparkle(canvas, sp, (2.4 + 1.7 * twinkle) * scale_ref, s_alpha)

	# Crown gem accent (large surfaces only -- skipped on the compact tray cell).
	if ref >= MYTHIC_ORNAMENT_CROWN_MIN_REF:
		var crown_center := Vector2(rect.get_center().x, rect.position.y - 7.0 * scale_ref)
		var gs: float = (5.0 + 0.8 * pulse) * scale_ref
		var gem := PackedVector2Array([
			crown_center + Vector2(0.0, -gs * 1.35),
			crown_center + Vector2(gs, 0.0),
			crown_center + Vector2(0.0, gs * 1.35),
			crown_center + Vector2(-gs, 0.0),
		])
		canvas.draw_circle(crown_center, gs * 2.0, Color(MYTHIC_GOLD_AMBER.r, MYTHIC_GOLD_AMBER.g, MYTHIC_GOLD_AMBER.b, 0.42 * alpha))
		canvas.draw_colored_polygon(gem, Color(MYTHIC_GOLD_BRIGHT.r, MYTHIC_GOLD_BRIGHT.g, MYTHIC_GOLD_BRIGHT.b, alpha))
		canvas.draw_circle(crown_center, gs * 0.42, Color(MYTHIC_GOLD_HIGHLIGHT.r, MYTHIC_GOLD_HIGHLIGHT.g, MYTHIC_GOLD_HIGHLIGHT.b, alpha))


func _draw_gold_sparkle(canvas: CanvasItem, center: Vector2, size: float, alpha: float) -> void:
	canvas.draw_circle(center, size * 1.7, Color(MYTHIC_GOLD_AMBER.r, MYTHIC_GOLD_AMBER.g, MYTHIC_GOLD_AMBER.b, alpha * 0.32))
	var ray := Color(MYTHIC_GOLD_HIGHLIGHT.r, MYTHIC_GOLD_HIGHLIGHT.g, MYTHIC_GOLD_HIGHLIGHT.b, alpha)
	var diag_ray := Color(MYTHIC_GOLD_BRIGHT.r, MYTHIC_GOLD_BRIGHT.g, MYTHIC_GOLD_BRIGHT.b, alpha * 0.72)
	canvas.draw_line(center - Vector2(size, 0.0), center + Vector2(size, 0.0), ray, 1.3)
	canvas.draw_line(center - Vector2(0.0, size), center + Vector2(0.0, size), ray, 1.3)
	var diag: float = size * 0.52
	canvas.draw_line(center - Vector2(diag, diag), center + Vector2(diag, diag), diag_ray, 0.9)
	canvas.draw_line(center - Vector2(diag, -diag), center + Vector2(diag, -diag), diag_ray, 0.9)
	canvas.draw_circle(center, max(1.0, size * 0.34), ray)


func _perimeter_point(r: Rect2, dist: float) -> Vector2:
	var w: float = max(1.0, r.size.x)
	var h: float = max(1.0, r.size.y)
	var d: float = fposmod(dist, 2.0 * (w + h))
	if d < w:
		return Vector2(r.position.x + d, r.position.y)
	d -= w
	if d < h:
		return Vector2(r.end.x, r.position.y + d)
	d -= h
	if d < w:
		return Vector2(r.end.x - d, r.end.y)
	d -= w
	return Vector2(r.position.x, r.end.y - d)


func _draw_icon(canvas: CanvasItem, icon_renderer: Object, skill: Dictionary, rect: Rect2, alpha: float) -> void:
	var skill_id: String = str(skill.get("icon_id", skill.get("id", "")))
	var tint_value: Variant = skill.get("icon_tint", null)
	if icon_renderer != null and icon_renderer.has_method("draw_icon"):
		# 초식 소켓 강화 색 변화: 색이 있을 때만 6번째 인자를 넘긴다(덕 타이핑 대역 객체의 인자 수, GRT-048).
		var drawn: bool = (
			bool(icon_renderer.draw_icon(canvas, skill_id, rect, alpha, true, tint_value))
			if tint_value is Color and tint_value != Color.WHITE
			else bool(icon_renderer.draw_icon(canvas, skill_id, rect, alpha, true))
		)
		if drawn:
			return
	_draw_perk_symbol(canvas, rect, _get_color(skill.get("icon_color", Color.WHITE)), str(skill.get("tree", "")), skill_id, alpha)


# 초식 소켓 강화 소켓(목업: 금테 + 네 방향 장식 + 어두운 창, 채운 칸은 종파 색 빛).
# 좌표는 아이콘 사각형 기준 비율이라 카드 들림·배율을 그대로 따른다.
func _draw_chosik_sockets(canvas: CanvasItem, choice: Dictionary, icon_rect: Rect2, alpha: float) -> void:
	var sockets_value: Variant = choice.get("chosik_sockets", null)
	if not (sockets_value is Dictionary):
		return
	var sockets: Dictionary = sockets_value
	var uvs: Array = sockets.get("uvs", [])
	if uvs.is_empty():
		return
	var lit: int = int(sockets.get("lit", 0))
	var glow: Color = sockets.get("glow", Color(1.0, 0.86, 0.52))
	var radius: float = maxf(4.0, icon_rect.size.x * 0.074)
	var rim := Color(0.88, 0.70, 0.36, 0.98 * alpha)
	var rim_dark := Color(0.30, 0.20, 0.09, 0.90 * alpha)
	for index in range(uvs.size()):
		if not (uvs[index] is Vector2):
			continue
		var center: Vector2 = icon_rect.position + (uvs[index] as Vector2) * icon_rect.size
		for direction: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
			canvas.draw_line(center + direction * radius * 0.95, center + direction * radius * 1.62, rim_dark, maxf(2.0, radius * 0.42))
			canvas.draw_line(center + direction * radius * 0.95, center + direction * radius * 1.52, rim, maxf(1.2, radius * 0.22))
		canvas.draw_circle(center, radius * 1.16, rim_dark)
		canvas.draw_circle(center, radius, Color(0.07, 0.05, 0.09, 0.96 * alpha))
		if index < lit:
			canvas.draw_circle(center, radius * 0.86, Color(glow.r, glow.g, glow.b, 0.60 * alpha))
			canvas.draw_circle(center, radius * 0.52, Color(minf(1.0, glow.r + 0.28), minf(1.0, glow.g + 0.28), minf(1.0, glow.b + 0.28), 0.92 * alpha))
			canvas.draw_circle(center + Vector2(-0.26, -0.30) * radius, radius * 0.18, Color(1.0, 1.0, 1.0, 0.70 * alpha))
		canvas.draw_arc(center, radius, 0.0, TAU, 24, rim, maxf(1.2, radius * 0.24), true)


func _draw_perk_symbol(canvas: CanvasItem, rect: Rect2, color: Color, tree: String, skill_id: String, alpha: float) -> void:
	var center: Vector2 = rect.get_center()
	var radius: float = min(rect.size.x, rect.size.y) * 0.36
	var c := Color(color.r, color.g, color.b, alpha)
	var hi := Color(1.0, 1.0, 1.0, 0.82 * alpha)
	if skill_id == "convert_to_gold":
		canvas.draw_circle(center, radius, Color(1.0, 200.0 / 255.0, 40.0 / 255.0, 0.95 * alpha))
		_text._draw_text_centered(canvas, "G", center + Vector2(0.0, 2.0), int(radius * 1.35), Color(70.0 / 255.0, 42.0 / 255.0, 0.0, alpha))
	elif skill_id == "mystic_dice":
		# 절차 팔자윷 폴백: PNG 로드가 실패해도 미색 몸체·옻칠 캡·적색
		# 매듭의 3가락 다발로 읽히게 한다. 액티브 아이콘과 같은 실루엣이다.
		var yut_body := Color(0.94, 0.82, 0.56, alpha)
		var yut_cap := Color(0.24, 0.09, 0.035, alpha)
		var yut_outline := Color(0.035, 0.02, 0.012, alpha)
		var yut_cord := Color(0.86, 0.12, 0.09, alpha)
		for yut_spec: Array in [
			[Vector2(-0.54, 0.58), Vector2(0.38, -0.58)],
			[Vector2(-0.34, -0.62), Vector2(0.52, 0.55)],
			[Vector2(-0.64, 0.02), Vector2(0.62, -0.05)],
		]:
			var start_offset: Vector2 = yut_spec[0]
			var finish_offset: Vector2 = yut_spec[1]
			var start: Vector2 = center + start_offset * radius
			var finish: Vector2 = center + finish_offset * radius
			canvas.draw_line(start, finish, yut_outline, maxf(3.8, radius * 0.36), true)
			canvas.draw_line(start, finish, yut_body, maxf(2.4, radius * 0.22), true)
			canvas.draw_circle(start, maxf(1.5, radius * 0.13), yut_cap)
			canvas.draw_circle(finish, maxf(1.5, radius * 0.13), yut_cap)
		canvas.draw_circle(center, maxf(1.7, radius * 0.16), yut_cord)
	elif tree.find("unlock") >= 0:
		canvas.draw_circle(center, radius, Color(c.r, c.g, c.b, 0.36 * alpha))
		canvas.draw_arc(center, radius, -PI * 0.75, PI * 0.75, PERK_UNLOCK_SYMBOL_ARC_SEGMENTS, c, 3.0)
		canvas.draw_line(center + Vector2(-radius * 0.45, 0.0), center + Vector2(radius * 0.45, 0.0), hi, 2.0)
		canvas.draw_line(center + Vector2(0.0, -radius * 0.45), center + Vector2(0.0, radius * 0.45), hi, 2.0)
	elif tree == "dash":
		var points: PackedVector2Array = [
			center + Vector2(-radius * 0.8, radius * 0.5),
			center + Vector2(-radius * 0.1, -radius * 0.8),
			center + Vector2(radius * 0.05, -radius * 0.15),
			center + Vector2(radius * 0.8, -radius * 0.35),
			center + Vector2(radius * 0.05, radius * 0.8),
			center + Vector2(-radius * 0.08, radius * 0.15),
		]
		canvas.draw_colored_polygon(points, c)
		canvas.draw_polyline(points, hi, 1.2, true)
	elif tree == "item":
		canvas.draw_rect(Rect2(center - Vector2(radius * 0.75, radius * 0.52), Vector2(radius * 1.5, radius * 1.05)), Color(c.r, c.g, c.b, 0.72 * alpha))
		canvas.draw_line(center + Vector2(-radius * 0.55, -radius * 0.62), center + Vector2(radius * 0.55, -radius * 0.62), hi, 2.0)
		canvas.draw_line(center + Vector2(0.0, -radius * 0.75), center + Vector2(0.0, radius * 0.55), hi, 1.4)
	else:
		canvas.draw_circle(center, radius, Color(c.r, c.g, c.b, 0.36 * alpha))
		canvas.draw_arc(center, radius, 0.0, TAU, PERK_FALLBACK_SYMBOL_ARC_SEGMENTS, c, 2.4)
		canvas.draw_circle(center, radius * 0.36, hi)


func _get_color(value: Variant) -> Color:
	if value is Color:
		return value
	return Color.WHITE


func _get_dict(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	return {}

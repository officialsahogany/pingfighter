extends RefCounted

const ScoreboardTopMiniDeuceEmberRenderer := preload("res://scripts/hud/scoreboard_top_mini_deuce_ember_renderer.gd")

const GLOW_LAYER_COUNT := 2
const GLOW_LAYER_COUNT_LOD := 1
const FIRE_GRADIENT_BANDS := 4
const FIRE_GRADIENT_BANDS_LOD := 2
const FLAME_LAYER_COUNT := 2
const FLAME_LAYER_COUNT_LOD := 1
const FLAME_STEP := 6
const FLAME_STEP_LOD := 10
const FLAME_MIN_TONGUE_LIFT := 0.5
const OPPORTUNITY_GOLD := Color(1.0, 222.0 / 255.0, 86.0 / 255.0)

var ember_renderer: Object = ScoreboardTopMiniDeuceEmberRenderer.new()


func draw(canvas: CanvasItem, rect: Rect2, scale_factor: float, t: float, quality_scale: float = 1.0, stakes: Dictionary = {}) -> float:
	var pulse: float = get_pulse(t)
	var lod_active: bool = quality_scale < 0.85
	var stakes_boost: float = _get_stakes_global_boost(stakes)
	_draw_glow(canvas, rect, scale_factor, pulse, lod_active, stakes)
	_draw_fire_gradient(canvas, rect, t, lod_active)
	canvas.draw_rect(rect, _get_border_color(stakes), false, max(2.0, 3.0 * scale_factor))
	_draw_flame_tongues(canvas, rect, scale_factor, t, lod_active, 1.0 + _get_player_stakes_strength(stakes) * 0.18)
	if not lod_active:
		ember_renderer.draw(canvas, rect, scale_factor, t, 1.0 + _get_player_stakes_strength(stakes) * 0.22)
	return pulse + stakes_boost


func get_pulse(t: float) -> float:
	return sin(t * 8.0) * 0.3 + 0.7


# Overlay variant for the baked A/B frame. Every primitive is bounded by the
# panel rect; the low-alpha fire sits above the atlas digits without painting
# over the lacquer, meoricho, tassel, or outer chrome.
func draw_panel_overlay(
	canvas: CanvasItem,
	panel_rect: Rect2,
	scale_factor: float,
	t: float,
	quality_scale: float = 1.0,
	alpha_multiplier: float = 1.0
) -> void:
	var lod_active: bool = quality_scale < 0.85
	var band_count: int = 2 if lod_active else 3
	var band_height: float = panel_rect.size.y / float(band_count)
	for band_index in range(band_count):
		var ratio: float = (float(band_index) + 0.5) / float(band_count)
		var wave: float = sin(t * 11.0 + ratio * 7.0) * 0.08
		var color: Color = _get_fire_gradient_color(ratio, wave)
		color.a = (0.055 + ratio * 0.035) * maxf(0.0, alpha_multiplier)
		var band_y: float = panel_rect.position.y + float(band_index) * band_height
		var draw_height: float = (
			panel_rect.end.y - band_y
			if band_index == band_count - 1
			else band_height + 0.5
		)
		canvas.draw_rect(
			Rect2(
				panel_rect.position.x,
				band_y,
				panel_rect.size.x,
				draw_height
			),
			color
		)

	var layer_count: int = 1 if lod_active else 2
	for layer_index in range(layer_count):
		var points: PackedVector2Array = _build_contained_panel_flame_points(
			panel_rect,
			scale_factor,
			t,
			layer_index,
			10 if lod_active else 7
		)
		var flame_color: Color = _get_flame_layer_color(layer_index + 1)
		flame_color.a *= (0.30 if layer_index == 0 else 0.22) * maxf(0.0, alpha_multiplier)
		canvas.draw_colored_polygon(points, flame_color)
	if not lod_active:
		ember_renderer.draw_inside(canvas, panel_rect.grow(-1.0), scale_factor, t, alpha_multiplier)


func _build_contained_panel_flame_points(
	panel_rect: Rect2,
	scale_factor: float,
	t: float,
	layer_index: int,
	step_size: int
) -> PackedVector2Array:
	var baseline_y: float = panel_rect.end.y - maxf(0.5, scale_factor * 0.5)
	var max_lift: float = panel_rect.size.y * (0.34 - float(layer_index) * 0.07)
	var points := PackedVector2Array([Vector2(panel_rect.position.x, baseline_y)])
	var width_steps: int = maxi(1, int(ceil(panel_rect.size.x / float(step_size))))
	for step_index in range(width_steps + 1):
		var ratio: float = float(step_index) / float(width_steps)
		var x: float = lerpf(panel_rect.position.x, panel_rect.end.x, ratio)
		var wave: float = 0.50 + sin(t * (13.0 + float(layer_index) * 3.0) + ratio * 18.0) * 0.24
		wave += sin(t * 21.0 + ratio * 31.0 + float(layer_index)) * 0.13
		var y: float = clampf(baseline_y - max_lift * wave, panel_rect.position.y + 0.5, baseline_y)
		points.append(Vector2(x, y))
	points.append(Vector2(panel_rect.end.x, baseline_y))
	return points


func _draw_glow(canvas: CanvasItem, rect: Rect2, scale_factor: float, pulse: float, lod_active: bool, stakes: Dictionary = {}) -> void:
	var glow_layers: int = GLOW_LAYER_COUNT_LOD if lod_active else GLOW_LAYER_COUNT
	var glow_multiplier: float = 1.0 + _get_stakes_global_boost(stakes)
	var player_strength: float = _get_player_stakes_strength(stakes)
	for glow_layer in range(glow_layers):
		var glow_margin: float = (20.0 - float(glow_layer) * 3.0) * scale_factor
		var glow_alpha: float = ((40.0 - float(glow_layer) * 7.0) / 255.0) * pulse * glow_multiplier
		var glow_color := Color(1.0, (50.0 + float(glow_layer) * 20.0) / 255.0, 0.0, glow_alpha).lerp(
			Color(OPPORTUNITY_GOLD.r, OPPORTUNITY_GOLD.g, OPPORTUNITY_GOLD.b, glow_alpha),
			player_strength * 0.45
		)
		canvas.draw_rect(
			rect.grow(glow_margin),
			glow_color
		)


func _draw_fire_gradient(canvas: CanvasItem, rect: Rect2, t: float, lod_active: bool) -> void:
	var band_count: int = FIRE_GRADIENT_BANDS_LOD if lod_active else FIRE_GRADIENT_BANDS
	var band_height: float = rect.size.y / float(band_count)
	for band_idx in range(band_count):
		var ratio: float = (float(band_idx) + 0.5) / float(band_count)
		var combined: float = (
			sin(t * 12.0 + ratio * 8.0) * 0.15
			+ sin(t * 18.0 + ratio * 12.0 + 2.0) * 0.10
			+ sin(t * 25.0 + ratio * 20.0) * 0.08
		)
		var color: Color = _get_fire_gradient_color(ratio, combined)
		var y: float = rect.position.y + float(band_idx) * band_height
		var h: float = rect.end.y - y if band_idx == band_count - 1 else band_height + 0.5
		canvas.draw_rect(Rect2(rect.position.x, y, rect.size.x, h), color)


func _get_fire_gradient_color(ratio: float, wave: float) -> Color:
	var r: float
	var g: float
	var b: float
	if ratio < 0.3:
		r = 255.0
		g = 255.0 - 55.0 * ratio / 0.3
		b = 200.0 - 150.0 * ratio / 0.3
	elif ratio < 0.6:
		r = 255.0
		g = 200.0 - 100.0 * (ratio - 0.3) / 0.3
		b = 50.0 - 30.0 * (ratio - 0.3) / 0.3
	else:
		r = 255.0 - 80.0 * (ratio - 0.6) / 0.4
		g = 100.0 - 70.0 * (ratio - 0.6) / 0.4
		b = 10.0
	r = clamp(r + 60.0 * wave, 0.0, 255.0)
	g = clamp(g + 80.0 * wave, 0.0, 255.0)
	b = clamp(b + 30.0 * wave, 0.0, 255.0)
	return Color(r / 255.0, g / 255.0, b / 255.0, 245.0 / 255.0)


func _draw_flame_tongues(canvas: CanvasItem, rect: Rect2, scale_factor: float, t: float, lod_active: bool, alpha_multiplier: float = 1.0) -> void:
	var layer_count: int = FLAME_LAYER_COUNT_LOD if lod_active else FLAME_LAYER_COUNT
	var step_size: int = FLAME_STEP_LOD if lod_active else FLAME_STEP
	for layer in range(layer_count):
		canvas.draw_colored_polygon(
			build_flame_layer_points(rect, scale_factor, t, layer, step_size),
			_with_alpha_multiplier(_get_flame_layer_color(layer), alpha_multiplier)
		)


# The tongue height clamps to a small positive lift instead of 0: a tongue
# flattened exactly onto the baseline duplicates / runs collinear with the
# polygon's closing baseline edge and fails draw_colored_polygon
# triangulation. The sine stack goes non-positive every few frames, which
# spammed "Invalid polygon data" continuously during deuce (2026-06-11,
# 218MB log). A fill-skip gate would flicker the flame here, so the
# geometry itself stays simple instead.
static func build_flame_layer_points(
	rect: Rect2,
	scale_factor: float,
	t: float,
	layer: int,
	step_size: int
) -> PackedVector2Array:
	var layer_height: float = (35.0 - float(layer) * 6.0) * scale_factor
	var baseline_y: float = rect.position.y + 7.0 * scale_factor
	var points := PackedVector2Array()
	points.append(Vector2(rect.position.x - 10.0 * scale_factor, baseline_y))
	for step in range(0, int(rect.size.x + 20.0 * scale_factor), step_size):
		var fx: float = float(step)
		var h: float = layer_height * 0.4
		h += sin(t * (15.0 + float(layer) * 3.0) + fx * 0.18) * layer_height * 0.3
		h += sin(t * (22.0 + float(layer) * 5.0) + fx * 0.28) * layer_height * 0.2
		h += sin(t * (35.0 + float(layer) * 8.0) + fx * 0.45) * layer_height * 0.15
		points.append(Vector2(
			rect.position.x - 10.0 * scale_factor + fx,
			baseline_y - max(FLAME_MIN_TONGUE_LIFT, h)
		))
	points.append(Vector2(rect.end.x + 10.0 * scale_factor, baseline_y))
	return points


func _get_flame_layer_color(layer: int) -> Color:
	if layer == 0:
		return Color(1.0, 1.0, 220.0 / 255.0, 200.0 / 255.0)
	if layer == 1:
		return Color(1.0, 200.0 / 255.0, 80.0 / 255.0, 160.0 / 255.0)
	if layer == 2:
		return Color(1.0, 120.0 / 255.0, 30.0 / 255.0, 120.0 / 255.0)
	return Color(200.0 / 255.0, 60.0 / 255.0, 10.0 / 255.0, 80.0 / 255.0)


func _get_border_color(stakes: Dictionary) -> Color:
	return Color(180.0 / 255.0, 60.0 / 255.0, 20.0 / 255.0).lerp(OPPORTUNITY_GOLD, _get_player_stakes_strength(stakes) * 0.35)


func _get_stakes_global_boost(stakes: Dictionary) -> float:
	var player_strength: float = _get_player_stakes_strength(stakes)
	var boss_strength: float = _get_boss_stakes_strength(stakes)
	return player_strength * 0.20 + boss_strength * 0.08 + player_strength * boss_strength * 0.10


func _get_player_stakes_strength(stakes: Dictionary) -> float:
	return 1.0 if bool(stakes.get("player_can_win", false)) else 0.0


func _get_boss_stakes_strength(stakes: Dictionary) -> float:
	return 1.0 if bool(stakes.get("boss_can_win", false)) else 0.0


func _with_alpha_multiplier(color: Color, alpha_multiplier: float) -> Color:
	return Color(color.r, color.g, color.b, clampf(color.a * max(0.0, alpha_multiplier), 0.0, 1.0))

extends RefCounted

const ScoreboardTopMiniNormalDecorationRenderer := preload("res://scripts/hud/scoreboard_top_mini_normal_decoration_renderer.gd")

const KNOT_SOURCE_RECT := Rect2(497.0, 101.0, 182.0, 91.0)
# Compatibility budget names retained for the existing HUD layout seal. The
# procedural bands no longer execute once A/B/C are ready.
const GLOW_LAYER_COUNT := 2
const GLOW_LAYER_COUNT_LOD := 1
const BAND_COUNT := 3
const BAND_COUNT_LOD := 1
const BASE_BAY_RIM_COLOR := Color(72.0 / 255.0, 64.0 / 255.0, 44.0 / 255.0, 150.0 / 255.0)
const OPPORTUNITY_GOLD := Color(1.0, 222.0 / 255.0, 86.0 / 255.0)
const DANGER_RED := Color(1.0, 54.0 / 255.0, 52.0 / 255.0)
const NORMAL_SPIRIT_BLUE := Color(116.0 / 255.0, 190.0 / 255.0, 1.0)

var decoration_renderer: Object = ScoreboardTopMiniNormalDecorationRenderer.new()


func draw_background(
	canvas: Node2D,
	rect: Rect2,
	scale_factor: float,
	sparkle_intensity: float,
	quality_scale: float = 1.0,
	stakes: Dictionary = {},
	textures: Dictionary = {},
	status_color: Color = NORMAL_SPIRIT_BLUE,
	knot_boost: float = 0.5,
	status_boost: float = 0.0
) -> bool:
	var frame_texture: Texture2D = textures.get("frame", null) as Texture2D
	var glow_texture: Texture2D = textures.get("glow", null) as Texture2D
	if frame_texture == null or glow_texture == null:
		_draw_procedural_fallback(canvas, rect, scale_factor, sparkle_intensity, stakes)
		return false
	_draw_textured_background(
		canvas,
		rect,
		scale_factor,
		sparkle_intensity,
		quality_scale,
		frame_texture,
		glow_texture,
		status_color,
		knot_boost,
		status_boost
	)
	return true


func _draw_textured_background(
	canvas: Node2D,
	rect: Rect2,
	scale_factor: float,
	sparkle_intensity: float,
	quality_scale: float,
	frame_texture: Texture2D,
	glow_texture: Texture2D,
	status_color: Color,
	knot_boost: float,
	status_boost: float
) -> void:
	# A stays materially neutral. Only a small white brightness pulse is allowed;
	# status tint belongs to B and the digit atlas.
	var frame_brightness: float = 1.0 + sparkle_intensity * 0.055
	canvas.draw_texture_rect(
		frame_texture,
		rect,
		false,
		Color(frame_brightness, frame_brightness, frame_brightness, 1.0)
	)

	# Normal status stays restrained; match point/danger raises only B so the
	# brass material in A never turns into a flat, globally tinted silhouette.
	var aligned_status_strength: float = (
		1.0
		+ sparkle_intensity * 0.32
		+ clampf(status_boost, 0.0, 1.0) * 2.25
	)
	for alpha in [0.145, 0.080]:
		canvas.draw_texture_rect(
			glow_texture,
			rect,
			false,
			Color(status_color.r, status_color.g, status_color.b, float(alpha) * aligned_status_strength)
		)

	# LOD removes only the broad outside halo; the aligned B passes above remain
	# so metal status feedback does not disappear at the shipped low-LOD scale.
	if quality_scale >= 0.85:
		var halo_status_strength: float = (
			1.0
			+ sparkle_intensity * 0.32
			+ clampf(status_boost, 0.0, 1.0) * 0.65
		)
		for pass_index in range(2):
			var grow: float = maxf(0.8, scale_factor * (1.0 + float(pass_index) * 0.9))
			var alpha: float = (0.045 - float(pass_index) * 0.016) * halo_status_strength
			canvas.draw_texture_rect(
				glow_texture,
				rect.grow(grow),
				false,
				Color(status_color.r, status_color.g, status_color.b, alpha)
			)

	# The old colon carried sparkle/stakes intensity. Preserve that channel on
	# the norigae knot only, using the same aligned crop from B.
	var safe_knot_boost: float = clampf(knot_boost, 0.0, 1.6)
	if safe_knot_boost > 0.0:
		var knot_dest_rect: Rect2 = _map_source_rect_to_dest(
			KNOT_SOURCE_RECT,
			rect,
			glow_texture.get_size()
		)
		canvas.draw_texture_rect_region(
			glow_texture,
			knot_dest_rect,
			KNOT_SOURCE_RECT,
			Color(status_color.r, status_color.g, status_color.b, 0.12 * safe_knot_boost),
			false,
			true
		)


# Cold-start fallback only. It deliberately stays allocation-free and never
# loads a resource from _draw; the retained host will re-apply once the
# texture_ready state-key bit changes.
func _draw_procedural_fallback(
	canvas: Node2D,
	rect: Rect2,
	scale_factor: float,
	sparkle_intensity: float,
	stakes: Dictionary
) -> void:
	canvas.draw_rect(rect, Color(18.0 / 255.0, 17.0 / 255.0, 23.0 / 255.0, 0.96))
	var border_brightness: float = 148.0 + 52.0 * sparkle_intensity
	var border_color := Color(
		border_brightness / 255.0,
		border_brightness * 0.78 / 255.0,
		58.0 / 255.0
	)
	border_color = border_color.lerp(OPPORTUNITY_GOLD, _get_player_stakes_strength(stakes) * 0.34)
	canvas.draw_rect(rect, border_color, false, maxf(2.0, 2.0 * scale_factor))
	var player_rect := _get_panel_rect(rect, true)
	var boss_rect := _get_panel_rect(rect, false)
	_draw_fallback_bay(canvas, player_rect, _get_player_bay_rim_color(stakes))
	_draw_fallback_bay(canvas, boss_rect, _get_boss_bay_rim_color(stakes))


func _draw_fallback_bay(canvas: Node2D, bay_rect: Rect2, rim_color: Color) -> void:
	canvas.draw_rect(bay_rect, Color(4.0 / 255.0, 7.0 / 255.0, 14.0 / 255.0, 0.75))
	canvas.draw_rect(bay_rect, rim_color, false, 1.0)


func _get_panel_rect(rect: Rect2, player_side: bool) -> Rect2:
	var x0: float = 0.133 if player_side else 0.558
	var x1: float = 0.442 if player_side else 0.865
	return Rect2(
		rect.position + Vector2(rect.size.x * x0, rect.size.y * 0.225),
		Vector2(rect.size.x * (x1 - x0), rect.size.y * (0.789 - 0.225))
	)


func _map_source_rect_to_dest(
	source_rect: Rect2,
	dest_rect: Rect2,
	source_size: Vector2
) -> Rect2:
	if source_size.x <= 0.0 or source_size.y <= 0.0:
		return Rect2()
	return Rect2(
		dest_rect.position + Vector2(
			source_rect.position.x / source_size.x * dest_rect.size.x,
			source_rect.position.y / source_size.y * dest_rect.size.y
		),
		Vector2(
			source_rect.size.x / source_size.x * dest_rect.size.x,
			source_rect.size.y / source_size.y * dest_rect.size.y
		)
	)


func draw_sparkles(
	canvas: Node2D,
	rect: Rect2,
	scale_factor: float,
	sparkle_progress: float,
	sparkle_intensity: float,
	quality_scale: float = 1.0
) -> void:
	decoration_renderer.draw_sparkles(
		canvas,
		rect,
		scale_factor,
		sparkle_progress,
		sparkle_intensity,
		quality_scale
	)


func _get_player_bay_rim_color(stakes: Dictionary) -> Color:
	return _soft_stakes_rim_color(OPPORTUNITY_GOLD, _get_player_stakes_strength(stakes))


func _get_boss_bay_rim_color(stakes: Dictionary) -> Color:
	return _soft_stakes_rim_color(DANGER_RED, _get_boss_stakes_strength(stakes))


func _soft_stakes_rim_color(accent: Color, strength: float) -> Color:
	if strength <= 0.0:
		return BASE_BAY_RIM_COLOR
	var tint: Color = BASE_BAY_RIM_COLOR.lerp(accent, 0.5)
	tint.a = BASE_BAY_RIM_COLOR.a
	return tint


func _get_player_stakes_strength(stakes: Dictionary) -> float:
	return 1.0 if bool(stakes.get("player_can_win", false)) else 0.0


func _get_boss_stakes_strength(stakes: Dictionary) -> float:
	return 1.0 if bool(stakes.get("boss_can_win", false)) else 0.0

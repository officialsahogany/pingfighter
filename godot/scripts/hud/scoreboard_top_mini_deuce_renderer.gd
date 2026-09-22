extends RefCounted

const BattleCoreTexturePaths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const ScoreboardTopMiniDeuceEffectRenderer := preload("res://scripts/hud/scoreboard_top_mini_deuce_effect_renderer.gd")
const ScoreboardTopMiniDigitAtlasRenderer := preload("res://scripts/hud/scoreboard_top_mini_digit_atlas_renderer.gd")
const ScoreboardTopMiniNormalChromeRenderer := preload("res://scripts/hud/scoreboard_top_mini_normal_chrome_renderer.gd")
const ScoreboardTopMiniStakesLabel := preload("res://scripts/hud/scoreboard_top_mini_stakes_label.gd")
const ScoreboardTopMiniTextRenderer := preload("res://scripts/hud/scoreboard_top_mini_text_renderer.gd")

const DEUCE_BODY_COLOR := Color(1.0, 176.0 / 255.0, 84.0 / 255.0)
const DEUCE_GLOW_COLOR := Color(1.0, 92.0 / 255.0, 18.0 / 255.0)
const DEUCE_FRAME_GLOW_COLOR := Color(1.0, 128.0 / 255.0, 34.0 / 255.0)
const OPPORTUNITY_BODY_COLOR := Color(1.0, 232.0 / 255.0, 154.0 / 255.0)
const OPPORTUNITY_GLOW_COLOR := Color(1.0, 180.0 / 255.0, 28.0 / 255.0)
const DANGER_BODY_COLOR := Color(1.0, 190.0 / 255.0, 150.0 / 255.0)
const DANGER_GLOW_COLOR := Color(1.0, 32.0 / 255.0, 24.0 / 255.0)

var atlas_renderer: Object = ScoreboardTopMiniDigitAtlasRenderer.new()
var chrome_renderer: Object = ScoreboardTopMiniNormalChromeRenderer.new()
var effect_renderer: Object = ScoreboardTopMiniDeuceEffectRenderer.new()
var text_renderer: Object = ScoreboardTopMiniTextRenderer.new()


func draw(
	canvas: Node2D,
	rect: Rect2,
	scale_factor: float,
	t: float,
	sparkle_intensity: float,
	player_score: int,
	boss_score: int,
	quality_scale: float = 1.0,
	stakes: Dictionary = {},
	textures: Dictionary = {}
) -> void:
	if textures.is_empty():
		textures = _peek_hwangyeok_textures()
	var lod_active: bool = quality_scale < 0.85
	var frame_texture: Texture2D = textures.get("frame", null) as Texture2D
	var glow_texture: Texture2D = textures.get("glow", null) as Texture2D
	var digit_texture: Texture2D = textures.get("digits", null) as Texture2D
	var texture_ready: bool = frame_texture != null and glow_texture != null and digit_texture != null
	var pulse: float = effect_renderer.get_pulse(t) + _get_stakes_glow_bonus(stakes)
	var glow_strength: float = maxf(0.7, pulse + sparkle_intensity * 0.4)

	if texture_ready:
		if not stakes.has("top_bar_layout"):
			_draw_background(canvas, rect, scale_factor, quality_scale, stakes, textures)
		_draw_textured_deuce(
			canvas, rect, scale_factor, t, player_score, boss_score,
			quality_scale, stakes, digit_texture, pulse, glow_strength
		)
	else:
		if not stakes.has("top_bar_layout"):
			pulse = effect_renderer.draw(canvas, rect, scale_factor, t, quality_scale, stakes)
		_draw_segment_fallback(canvas, rect, scale_factor, t, player_score, boss_score, stakes, pulse, glow_strength)

	# 문구는 표지 소유자가 고른다: 7점제 6:6 은 "연장전!", 불씨 모드 양쪽 마지막 불씨는 "결정전!".
	text_renderer.draw_score_text(
		canvas,
		ScoreboardTopMiniStakesLabel.label_center(rect, scale_factor),
		ScoreboardTopMiniStakesLabel.resolve_text(stakes),
		ScoreboardTopMiniStakesLabel.label_font_size(scale_factor),
		ScoreboardTopMiniStakesLabel.LABEL_BODY_COLOR,
		ScoreboardTopMiniStakesLabel.LABEL_SHADOW_COLOR,
		DEUCE_GLOW_COLOR,
		pulse if not lod_active else 0.0
	)


func _draw_background(canvas: Node2D, rect: Rect2, scale_factor: float, quality_scale: float, stakes: Dictionary, textures: Dictionary) -> void:
	chrome_renderer.draw_background(
			canvas,
			rect,
			scale_factor,
			0.0,
			quality_scale,
			stakes,
			textures,
			DEUCE_FRAME_GLOW_COLOR,
			0.0
		)


func _peek_hwangyeok_textures() -> Dictionary:
	return {
		"frame": ProjectResourceLoader.get_cached_texture(
			BattleCoreTexturePaths.SCOREBOARD_TOP_MINI_HWANGYEOK_FRAME_TEXTURE_PATH
		),
		"glow": ProjectResourceLoader.get_cached_texture(
			BattleCoreTexturePaths.SCOREBOARD_TOP_MINI_HWANGYEOK_GLOW_TEXTURE_PATH
		),
		"digits": ProjectResourceLoader.get_cached_texture(
			BattleCoreTexturePaths.SCOREBOARD_TOP_MINI_HWANGYEOK_DIGITS_TEXTURE_PATH
		),
	}


func _draw_textured_deuce(
	canvas: Node2D,
	rect: Rect2,
	scale_factor: float,
	t: float,
	player_score: int,
	boss_score: int,
	quality_scale: float,
	stakes: Dictionary,
	digit_texture: Texture2D,
	pulse: float,
	glow_strength: float
) -> void:
	var center_offset := Vector2(sin(t * 20.0), cos(t * 25.0) * 0.5)
	center_offset *= scale_factor * _get_stakes_jitter_multiplier(stakes, quality_scale)
	var layout: Dictionary = _get_score_layout(rect, scale_factor, stakes.get("top_bar_layout", {}).get("windows", []))
	var core_alpha: float = 0.88 + 0.12 * clampf(pulse, 0.0, 1.0)
	atlas_renderer.draw_number(
		canvas,
		digit_texture,
		layout.get("player_rect", Rect2()),
		player_score,
		_get_player_score_color(stakes),
		_get_player_glow_color(stakes),
		glow_strength,
		core_alpha,
		quality_scale,
		center_offset
	)
	atlas_renderer.draw_number(
		canvas,
		digit_texture,
		layout.get("boss_rect", Rect2()),
		boss_score,
		_get_boss_score_color(stakes),
		_get_boss_glow_color(stakes),
		glow_strength,
		core_alpha,
		quality_scale,
		center_offset
	)

	# Reuse the existing deuce effect/ember owners, but their textured-board
	# variant is geometrically confined to each panel bay.
	effect_renderer.draw_panel_overlay(
		canvas,
		layout.get("player_rect", Rect2()),
		scale_factor,
		t,
		quality_scale,
		1.0 + _get_player_stakes_strength(stakes) * 0.18
	)
	effect_renderer.draw_panel_overlay(
		canvas,
		layout.get("boss_rect", Rect2()),
		scale_factor,
		t + 0.19,
		quality_scale,
		1.0 + _get_boss_stakes_strength(stakes) * 0.12
	)


func _draw_segment_fallback(
	canvas: Node2D,
	rect: Rect2,
	scale_factor: float,
	t: float,
	player_score: int,
	boss_score: int,
	stakes: Dictionary,
	pulse: float,
	glow_strength: float
) -> void:
	var center_offset := Vector2(sin(t * 20.0), cos(t * 25.0) * 0.5)
	center_offset *= scale_factor * _get_stakes_jitter_multiplier(stakes)
	var layout: Dictionary = _get_score_layout(rect, scale_factor, stakes.get("top_bar_layout", {}).get("windows", []))
	var player_rect: Rect2 = layout.get("player_rect", Rect2())
	var boss_rect: Rect2 = layout.get("boss_rect", Rect2())
	var digit_height: float = _get_fallback_digit_height(player_rect, boss_rect, player_score, boss_score)
	text_renderer.draw_segment_number(
		canvas,
		player_rect.get_center() + center_offset,
		player_score,
		digit_height,
		_get_player_score_color(stakes),
		_get_player_glow_color(stakes),
		maxf(pulse, glow_strength),
		1.0
	)
	text_renderer.draw_segment_number(
		canvas,
		boss_rect.get_center() + center_offset,
		boss_score,
		digit_height,
		_get_boss_score_color(stakes),
		_get_boss_glow_color(stakes),
		maxf(pulse, glow_strength),
		1.0
	)


func _get_score_layout(rect: Rect2, _scale_factor: float = 1.0, windows: Array = []) -> Dictionary:
	if windows.size() == 2:
		return {"player_rect": (windows[0] as Rect2).grow(-1.5), "boss_rect": (windows[1] as Rect2).grow(-1.5)}
	return {
		"player_rect": Rect2(
			rect.position + Vector2(rect.size.x * 0.133, rect.size.y * 0.225),
			Vector2(rect.size.x * (0.442 - 0.133), rect.size.y * (0.789 - 0.225))
		),
		"boss_rect": Rect2(
			rect.position + Vector2(rect.size.x * 0.558, rect.size.y * 0.225),
			Vector2(rect.size.x * (0.865 - 0.558), rect.size.y * (0.789 - 0.225))
		),
	}


func _get_fallback_digit_height(
	player_rect: Rect2,
	boss_rect: Rect2,
	player_score: int,
	boss_score: int
) -> float:
	var digit_height: float = minf(player_rect.size.y, boss_rect.size.y) * 0.88
	var min_digit_height: float = maxf(12.0, minf(player_rect.size.y, boss_rect.size.y) * 0.54)
	while digit_height > min_digit_height:
		var player_size: Vector2 = text_renderer.get_segment_number_size(player_score, digit_height)
		var boss_size: Vector2 = text_renderer.get_segment_number_size(boss_score, digit_height)
		if player_size.x <= player_rect.size.x * 0.88 and boss_size.x <= boss_rect.size.x * 0.88:
			break
		digit_height -= 1.0
	return digit_height


func _get_player_score_color(stakes: Dictionary) -> Color:
	return OPPORTUNITY_BODY_COLOR if _get_player_stakes_strength(stakes) > 0.0 else DEUCE_BODY_COLOR


func _get_player_glow_color(stakes: Dictionary) -> Color:
	return OPPORTUNITY_GLOW_COLOR if _get_player_stakes_strength(stakes) > 0.0 else DEUCE_GLOW_COLOR


func _get_boss_score_color(stakes: Dictionary) -> Color:
	return DANGER_BODY_COLOR if _get_boss_stakes_strength(stakes) > 0.0 else DEUCE_BODY_COLOR


func _get_boss_glow_color(stakes: Dictionary) -> Color:
	return DANGER_GLOW_COLOR if _get_boss_stakes_strength(stakes) > 0.0 else DEUCE_GLOW_COLOR


func _get_stakes_glow_bonus(stakes: Dictionary) -> float:
	var player_strength: float = _get_player_stakes_strength(stakes)
	var boss_strength: float = _get_boss_stakes_strength(stakes)
	return player_strength * 0.22 + boss_strength * 0.12 + player_strength * boss_strength * 0.12


func _get_stakes_jitter_multiplier(stakes: Dictionary, quality_scale: float = 1.0) -> float:
	return 1.0 + _get_stakes_peak_strength(stakes) * 0.18 * clampf(quality_scale, 0.0, 1.0)


func _get_player_stakes_strength(stakes: Dictionary) -> float:
	return 1.0 if bool(stakes.get("player_can_win", false)) else 0.0


func _get_boss_stakes_strength(stakes: Dictionary) -> float:
	return 1.0 if bool(stakes.get("boss_can_win", false)) else 0.0


func _get_stakes_peak_strength(stakes: Dictionary) -> float:
	var player_strength: float = _get_player_stakes_strength(stakes)
	var boss_strength: float = _get_boss_stakes_strength(stakes)
	if player_strength > 0.0 and boss_strength > 0.0:
		return 1.0
	return maxf(player_strength * 0.72, boss_strength * 0.42)

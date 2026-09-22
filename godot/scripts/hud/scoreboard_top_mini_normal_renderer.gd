extends RefCounted

const BattleCoreTexturePaths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const ScoreboardTopMiniDigitAtlasRenderer := preload("res://scripts/hud/scoreboard_top_mini_digit_atlas_renderer.gd")
const ScoreboardTopMiniNormalChromeRenderer := preload("res://scripts/hud/scoreboard_top_mini_normal_chrome_renderer.gd")
const ScoreboardTopMiniStakesLabel := preload("res://scripts/hud/scoreboard_top_mini_stakes_label.gd")
const ScoreboardTopMiniTextRenderer := preload("res://scripts/hud/scoreboard_top_mini_text_renderer.gd")

# 한쪽만 마지막 불씨일 때 정지 프레임에 얹는 "결정전!" 표지의 고정 발광. 펄스를 주지 않아
# 리테인드 호스트가 같은 상태 키를 재사용한다(재발행 0). LOD 에서는 듀스 표지처럼 발광을 끈다.
const LAST_EMBER_LABEL_GLOW_STRENGTH := 0.6

# The approved reference puts saturation on the bloom edge, while the solid
# stroke stays near the bright end of each palette.
const PLAYER_NORMAL_BODY_COLOR := Color(208.0 / 255.0, 240.0 / 255.0, 240.0 / 255.0)
const PLAYER_NORMAL_GLOW_COLOR := Color(75.0 / 255.0, 131.0 / 255.0, 209.0 / 255.0)
const BOSS_NORMAL_BODY_COLOR := Color(240.0 / 255.0, 208.0 / 255.0, 208.0 / 255.0)
const BOSS_NORMAL_GLOW_COLOR := Color(237.0 / 255.0, 76.0 / 255.0, 76.0 / 255.0)
const OPPORTUNITY_BODY_COLOR := Color(1.0, 236.0 / 255.0, 174.0 / 255.0)
const OPPORTUNITY_SCORE_COLOR := Color(1.0, 222.0 / 255.0, 86.0 / 255.0)
const OPPORTUNITY_GLOW_COLOR := Color(1.0, 176.0 / 255.0, 34.0 / 255.0)
const DANGER_GLOW_COLOR := Color(1.0, 34.0 / 255.0, 30.0 / 255.0)
# Compatibility names retained for the existing stakes seal.
const PLAYER_NORMAL_COLOR := PLAYER_NORMAL_BODY_COLOR
const BOSS_NORMAL_COLOR := BOSS_NORMAL_BODY_COLOR

var atlas_renderer: Object = ScoreboardTopMiniDigitAtlasRenderer.new()
var chrome_renderer: Object = ScoreboardTopMiniNormalChromeRenderer.new()
var text_renderer: Object = ScoreboardTopMiniTextRenderer.new()


func draw(
	canvas: Node2D, rect: Rect2, scale_factor: float, sparkle_progress: float,
	sparkle_intensity: float, player_score: int, boss_score: int, quality_scale: float = 1.0,
	stakes: Dictionary = {}, textures: Dictionary = {}
) -> void:
	draw_ember_values(canvas, rect, scale_factor, sparkle_progress, sparkle_intensity,
		player_score, boss_score, quality_scale, stakes, textures)


# Shared number body. Run projections call this directly with c07 geometry and
# a blank boss value, so they never enter the legacy normal-score dispatch.
func draw_ember_values(
	canvas: Node2D,
	rect: Rect2,
	scale_factor: float,
	_sparkle_progress: float,
	sparkle_intensity: float,
	player_score: int,
	boss_score: int,
	quality_scale: float = 1.0,
	stakes: Dictionary = {},
	textures: Dictionary = {}
) -> void:
	if textures.is_empty():
		textures = _peek_hwangyeok_textures()
	var frame_texture: Texture2D = textures.get("frame", null) as Texture2D
	var glow_texture: Texture2D = textures.get("glow", null) as Texture2D
	var digit_texture: Texture2D = textures.get("digits", null) as Texture2D
	var texture_ready: bool = frame_texture != null and glow_texture != null and digit_texture != null
	var status_color: Color = _get_frame_status_color(stakes)
	if not stakes.has("top_bar_layout"):
		_draw_background(canvas, rect, scale_factor, quality_scale, stakes, textures if texture_ready else {}, status_color)

	var chrome: Dictionary = stakes.get("top_bar_layout", {})
	var layout: Dictionary = _get_score_layout(rect, scale_factor, chrome.get("windows", []))
	var score_layout := {
		"player_rect": _get_score_pulse_rect(layout.get("player_rect", Rect2()), sparkle_intensity),
		"boss_rect": _get_score_pulse_rect(layout.get("boss_rect", Rect2()), sparkle_intensity),
	}
	_draw_scores(canvas, score_layout, player_score, boss_score, sparkle_intensity, quality_scale, stakes, digit_texture, texture_ready)
	if ScoreboardTopMiniStakesLabel.is_last_ember_label_active(stakes):
		_draw_last_ember_label(canvas, rect, scale_factor, quality_scale, stakes)


# 불씨 모드에서 어느 한쪽만 마지막 불씨: 양쪽 다 1 인 듀스 렌더러와 같은 자리·같은 문구("결정전!")를
# 상태 색(승기 금 / 위기 적) 발광으로 얹는다. 7점제 매치 포인트와 지도 투영(can_win 강제 false)은
# 게이트를 통과하지 않는다. 듀스 렌더러로 승격하지 않는 이유는 표지 소유자 머리말 참조(GRT-043).
func _draw_last_ember_label(canvas: Node2D, rect: Rect2, scale_factor: float, quality_scale: float, stakes: Dictionary) -> void:
	text_renderer.draw_score_text(
		canvas,
		ScoreboardTopMiniStakesLabel.label_center(rect, scale_factor),
		ScoreboardTopMiniStakesLabel.resolve_text(stakes),
		ScoreboardTopMiniStakesLabel.label_font_size(scale_factor),
		ScoreboardTopMiniStakesLabel.LABEL_BODY_COLOR,
		ScoreboardTopMiniStakesLabel.LABEL_SHADOW_COLOR,
		_get_frame_status_color(stakes),
		LAST_EMBER_LABEL_GLOW_STRENGTH if quality_scale >= 0.85 else 0.0
	)


func _draw_background(canvas: Node2D, rect: Rect2, scale_factor: float, quality_scale: float, stakes: Dictionary, textures: Dictionary, status_color: Color) -> void:
	chrome_renderer.draw_background(
		canvas,
		rect,
		scale_factor,
		0.0,
		quality_scale,
		stakes,
		textures,
		status_color,
		0.0,
		_get_stakes_peak_strength(stakes)
	)



func _draw_scores(canvas: Node2D, score_layout: Dictionary, player_score: int, boss_score: int, sparkle_intensity: float, quality_scale: float, stakes: Dictionary, digit_texture: Texture2D, texture_ready: bool) -> void:
	if texture_ready:
		var core_alpha: float = 0.88 + 0.12 * clampf(
			sparkle_intensity + _get_stakes_peak_strength(stakes) * 0.28,
			0.0,
			1.0
		)
		atlas_renderer.draw_number(
			canvas,
			digit_texture,
			score_layout.get("player_rect", Rect2()),
			player_score,
			_get_player_score_color(stakes),
			_get_player_glow_color(stakes),
			0.82 + sparkle_intensity * 0.45 + _get_player_stakes_strength(stakes) * 0.28,
			core_alpha,
			quality_scale
		)
		atlas_renderer.draw_number(
			canvas,
			digit_texture,
			score_layout.get("boss_rect", Rect2()),
			boss_score,
			_get_boss_score_color(stakes),
			_get_boss_glow_color(stakes),
			0.82 + sparkle_intensity * 0.45 + _get_boss_stakes_strength(stakes) * 0.18,
			core_alpha,
			quality_scale
		)
	else:
		_draw_segment_fallback(
			canvas,
			score_layout,
			player_score,
			boss_score,
			sparkle_intensity,
			stakes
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


func _get_score_pulse_rect(panel_rect: Rect2, sparkle_intensity: float) -> Rect2:
	var pulse_scale: float = 1.0 + clampf(sparkle_intensity, 0.0, 1.0) * 0.018
	var pulse_size: Vector2 = panel_rect.size * pulse_scale
	return Rect2(panel_rect.get_center() - pulse_size * 0.5, pulse_size)


func _draw_segment_fallback(
	canvas: Node2D,
	layout: Dictionary,
	player_score: int,
	boss_score: int,
	sparkle_intensity: float,
	stakes: Dictionary
) -> void:
	var player_rect: Rect2 = layout.get("player_rect", Rect2())
	var boss_rect: Rect2 = layout.get("boss_rect", Rect2())
	var digit_height: float = _get_fallback_digit_height(
		player_rect,
		boss_rect,
		player_score,
		boss_score
	)
	var pulse: float = 0.82 + sparkle_intensity * 0.45
	text_renderer.draw_segment_number(
		canvas,
		player_rect.get_center(),
		player_score,
		digit_height,
		_get_player_score_color(stakes),
		_get_player_glow_color(stakes),
		pulse + _get_player_stakes_strength(stakes) * 0.28,
		1.0
	)
	text_renderer.draw_segment_number(
		canvas,
		boss_rect.get_center(),
		boss_score,
		digit_height,
		_get_boss_score_color(stakes),
		_get_boss_glow_color(stakes),
		pulse + _get_boss_stakes_strength(stakes) * 0.18,
		1.0
	)


func _get_fallback_digit_height(
	player_rect: Rect2,
	boss_rect: Rect2,
	player_score: int,
	boss_score: int
) -> float:
	var digit_height: float = minf(player_rect.size.y, boss_rect.size.y) * 0.88
	var min_digit_height: float = maxf(12.0, minf(player_rect.size.y, boss_rect.size.y) * 0.52)
	while digit_height > min_digit_height:
		var player_size: Vector2 = text_renderer.get_segment_number_size(player_score, digit_height)
		var boss_size: Vector2 = text_renderer.get_segment_number_size(boss_score, digit_height)
		if player_size.x <= player_rect.size.x * 0.88 and boss_size.x <= boss_rect.size.x * 0.88:
			break
		digit_height -= 1.0
	return digit_height


func _get_frame_status_color(stakes: Dictionary) -> Color:
	if _get_player_stakes_strength(stakes) > 0.0:
		return OPPORTUNITY_SCORE_COLOR
	if _get_boss_stakes_strength(stakes) > 0.0:
		return BOSS_NORMAL_GLOW_COLOR
	return PLAYER_NORMAL_GLOW_COLOR


func _get_player_score_color(stakes: Dictionary) -> Color:
	return OPPORTUNITY_BODY_COLOR if _get_player_stakes_strength(stakes) > 0.0 else PLAYER_NORMAL_BODY_COLOR


func _get_player_glow_color(stakes: Dictionary) -> Color:
	return OPPORTUNITY_GLOW_COLOR if _get_player_stakes_strength(stakes) > 0.0 else PLAYER_NORMAL_GLOW_COLOR


func _get_boss_score_color(_stakes: Dictionary) -> Color:
	# Keep the solid stroke on the approved bright body color in both states.
	# Boss danger is carried by the saturated digit bloom and whole-board B mask,
	# rather than a misleading no-op body-color branch.
	return BOSS_NORMAL_BODY_COLOR


func _get_boss_glow_color(stakes: Dictionary) -> Color:
	return DANGER_GLOW_COLOR if _get_boss_stakes_strength(stakes) > 0.0 else BOSS_NORMAL_GLOW_COLOR


func _get_player_stakes_strength(stakes: Dictionary) -> float:
	return 1.0 if bool(stakes.get("player_can_win", false)) else 0.0


func _get_boss_stakes_strength(stakes: Dictionary) -> float:
	return 1.0 if bool(stakes.get("boss_can_win", false)) else 0.0


func _get_stakes_peak_strength(stakes: Dictionary) -> float:
	var player_strength: float = _get_player_stakes_strength(stakes)
	var boss_strength: float = _get_boss_stakes_strength(stakes)
	if player_strength > 0.0 and boss_strength > 0.0:
		return 1.0
	return maxf(player_strength * 0.78, boss_strength * 0.48)

extends RefCounted

const MatchScoreState := preload("res://scripts/core/match_score_state.gd")
const ScoreboardOverlayFrameRenderer := preload("res://scripts/hud/scoreboard_overlay_frame_renderer.gd")
const ScoreboardOverlayHeaderRenderer := preload("res://scripts/hud/scoreboard_overlay_header_renderer.gd")
const ScoreboardOverlayScorePanelRenderer := preload("res://scripts/hud/scoreboard_overlay_score_panel_renderer.gd")
const ScoreboardOverlayFooterRenderer := preload("res://scripts/hud/scoreboard_overlay_footer_renderer.gd")
const ScoreboardOverlayVictoryRenderer := preload("res://scripts/hud/scoreboard_overlay_victory_renderer.gd")
const ScoreboardOverlayAzaleaPetalRenderer := preload("res://scripts/hud/scoreboard_overlay_azalea_petal_renderer.gd")
const EmberPanelBurns := preload("res://scripts/hud/scoreboard_overlay_ember_panel_renderer.gd")

const DIM_ALPHA := 180.0 / 255.0
const WideFloor := preload("res://scripts/stages/common/wide_floor_extension.gd")
const SHADOW_OPENING_SLICE_COUNT := 36
const SHADOW_FEATHER_STEPS := 6
const STAGE_LIGHT_BAND_STEPS := 5
const PLAYER_RESULT_DRAW_SIZE := Vector2(160.0, 160.0)
const BOSS_VISUAL_CENTER_Y_OFFSET := 25.0
const SCROLL_BOARD_ASPECT := 680.0 / 380.0
const SCROLL_UNFURL_DURATION := 0.28
const SCROLL_CONTENT_REVEAL_START := 0.20
const SCROLL_CONTENT_REVEAL_DURATION := 0.18
const FINAL_LOSER_ALPHA_SCALE := 0.65
const ROUND_TRAILING_ALPHA_SCALE := 0.82

var frame_renderer: Object = ScoreboardOverlayFrameRenderer.new()
var header_renderer: Object = ScoreboardOverlayHeaderRenderer.new()
var score_panel_renderer: Object = ScoreboardOverlayScorePanelRenderer.new()
var footer_renderer: Object = ScoreboardOverlayFooterRenderer.new()
var victory_renderer: Object = ScoreboardOverlayVictoryRenderer.new()
var petal_renderer: Object = ScoreboardOverlayAzaleaPetalRenderer.new()
var _ember_panel_payload: Dictionary = {"active": false, "player": 0, "boss": 0, "timer": 0.0, "event": {}, "burns": {}}


func draw(
	canvas: Node2D,
	hud_state,
	gameplay_width: float,
	gameplay_height: float,
	win_goal: int,
	fade_in_duration: float,
	draw_context: Dictionary = {},
	perf_logger: Object = null
) -> void:
	petal_renderer.last_draw_count = 0
	if canvas == null or hud_state == null:
		return

	var alpha: float = _get_overlay_alpha(hud_state, fade_in_duration)
	var animation_frame: float = _get_animation_frame_time(hud_state)
	var board_size: Vector2 = _resolve_scroll_board_size(gameplay_width, gameplay_height)
	var board_rect := Rect2(
		Vector2(
			(gameplay_width - board_size.x) * 0.5,
			(gameplay_height - board_size.y) * 0.5
		),
		board_size
	)
	var scoreboard_timer: float = _get_scoreboard_timer(hud_state)
	var petal_timer: float = float(hud_state.get_victory_petal_timer()) if hud_state.has_method("get_victory_petal_timer") else scoreboard_timer
	var petal_motion_time: float = float(hud_state.get_victory_petal_motion_time()) if hud_state.has_method("get_victory_petal_motion_time") else scoreboard_timer
	var scroll_open_progress: float = _resolve_scroll_open_progress(scoreboard_timer)
	var content_alpha: float = alpha * _resolve_scroll_content_alpha(scoreboard_timer)
	var scroll_draw_size := Vector2(
		board_rect.size.x * scroll_open_progress,
		board_rect.size.y * lerpf(0.90, 1.0, scroll_open_progress)
	)
	var scroll_draw_rect := Rect2(board_rect.get_center() - scroll_draw_size * 0.5, scroll_draw_size)
	var scoring_side: String = _get_scoring_side(hud_state)
	var player_points: int = int(hud_state.get_player_points())
	var boss_points: int = int(hud_state.get_boss_points())
	var display_player: int = int(hud_state.get_player_display_points()) if hud_state.has_method("get_player_display_points") else player_points
	var display_boss: int = int(hud_state.get_boss_display_points()) if hud_state.has_method("get_boss_display_points") else boss_points
	var emphasis_side: String = resolve_emphasis_side(scoring_side, player_points, boss_points)
	var overtime_mode: bool = resolve_overtime_mode(hud_state, player_points, boss_points)
	var victory_goal: int = resolve_victory_goal(hud_state, player_points, boss_points, win_goal)
	var overtime_entry: bool = (
		overtime_mode
		and player_points == MatchScoreState.DEUCE_TRIGGER
		and boss_points == MatchScoreState.DEUCE_TRIGGER
	)
	var match_finished: bool = _is_match_finished(hud_state)
	var player_stage_clear: bool = is_player_stage_clear(hud_state)
	var player_alpha_scale: float = resolve_score_column_alpha_scale(
		resolve_player_alpha_scale(hud_state),
		"player",
		emphasis_side
	)
	var boss_alpha_scale: float = resolve_score_column_alpha_scale(
		resolve_boss_alpha_scale(hud_state),
		"boss",
		emphasis_side
	)
	var player_name: String = header_renderer.resolve_player_name(draw_context)
	var battle_textures: Dictionary = draw_context.get("textures", {}) as Dictionary
	var brush_digit_texture: Texture2D = battle_textures.get(
		"scoreboard_overlay_hwangyeok_digits_texture",
		null
	) as Texture2D
	var deduction_presentation: Dictionary = _resolve_deduction_presentation(hud_state)
	# One production state gates the transform-only chrome and hidden score panel.
	var ember_transform: bool = hud_state.has_method("is_ember_victory_transform_active") and bool(hud_state.is_ember_victory_transform_active())

	var sample_start: int = _perf_begin(perf_logger)
	_draw_shadow_backdrop(canvas, hud_state, draw_context, gameplay_width, gameplay_height, alpha)
	_perf_end(perf_logger, "scoreboard.overlay.shadow", sample_start)
	sample_start = _perf_begin(perf_logger)
	# 기존 위/양옆 진입 꽃잎 벽. 무혼 동안 흔들리고 보상 완료 뒤에만 퇴장한다.
	if alpha > 0.001 and player_stage_clear:
		petal_renderer.draw(
			canvas,
			gameplay_width,
			gameplay_height,
			WideFloor.grade_band_field_px(draw_context, gameplay_width),
			alpha,
			petal_timer,
			_get_winner_shadow_rect(_get_result_focus_side(hud_state), draw_context, gameplay_width, gameplay_height),
			petal_motion_time
		)
	_perf_end(perf_logger, "scoreboard.overlay.petals", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_stage_light_beams(canvas, hud_state, draw_context, gameplay_width, gameplay_height, alpha, animation_frame)
	_perf_end(perf_logger, "scoreboard.overlay.light", sample_start)
	sample_start = _perf_begin(perf_logger)
	if alpha > 0.001 and player_stage_clear:
		victory_renderer.draw_celebration_back(canvas, board_rect, alpha, scoreboard_timer)
	_perf_end(perf_logger, "scoreboard.overlay.celebration", sample_start)
	sample_start = _perf_begin(perf_logger)
	frame_renderer.draw(canvas, scroll_draw_rect, alpha, ember_transform)
	_perf_end(perf_logger, "scoreboard.overlay.frame", sample_start)
	sample_start = _perf_begin(perf_logger)
	if alpha > 0.001 and player_stage_clear:
		victory_renderer.draw_backflash(canvas, board_rect, alpha, scoreboard_timer)
	_perf_end(perf_logger, "scoreboard.overlay.victory_flash", sample_start)
	sample_start = _perf_begin(perf_logger)
	if content_alpha > 0.001:
		header_renderer.draw(
			canvas,
			board_rect,
			content_alpha,
			emphasis_side,
			player_points + boss_points,
			draw_context,
			player_alpha_scale,
			boss_alpha_scale
		)
	_perf_end(perf_logger, "scoreboard.overlay.header", sample_start)

	sample_start = _perf_begin(perf_logger)
	if content_alpha > 0.001 and not ember_transform:
		draw_context["ember_panel"] = _build_ember_panel_payload(hud_state)
		score_panel_renderer.draw(
			canvas,
			board_rect,
			display_player,
			display_boss,
			content_alpha,
			emphasis_side,
			player_alpha_scale,
			boss_alpha_scale,
			match_finished,
			brush_digit_texture,
			deduction_presentation,
			draw_context
		)
	_perf_end(perf_logger, "scoreboard.overlay.score_panel", sample_start)

	sample_start = _perf_begin(perf_logger)
	if alpha > 0.001 and player_stage_clear:
		victory_renderer.draw(
			canvas,
			board_rect,
			alpha,
			draw_context,
			player_name,
			scoreboard_timer
		)
	_perf_end(perf_logger, "scoreboard.overlay.victory", sample_start)

	sample_start = _perf_begin(perf_logger)
	if content_alpha > 0.001:
		footer_renderer.draw(
			canvas,
			board_rect,
			content_alpha,
			overtime_mode,
			victory_goal,
			overtime_entry,
			scoreboard_timer,
			hud_state.has_method("is_ember_mode") and bool(hud_state.is_ember_mode())
		)
	_perf_end(perf_logger, "scoreboard.overlay.footer", sample_start)


# 부트 프리웜 소유자 (GRT-063): 꽃잎 아틀라스/UV 는 여기서만 준비된다.
func prewarm_victory_petals() -> bool:
	return bool(ScoreboardOverlayAzaleaPetalRenderer.prewarm_assets())


func _build_ember_panel_payload(hud_state: Object) -> Dictionary:
	_ember_panel_payload.active = (hud_state.has_method("is_ember_mode") and bool(hud_state.is_ember_mode())
		and hud_state.has_method("has_ember_display_projection") and bool(hud_state.has_ember_display_projection()))
	if _ember_panel_payload.active:
		_ember_panel_payload.player = int(hud_state.get_player_display_points())
		_ember_panel_payload.boss = int(hud_state.get_boss_display_points())
		# Panel burn-out runs on a local clock delayed behind the scroll timer.
		var burn_out_delay: float = float(hud_state.get_ember_burn_out_delay()) if hud_state.has_method("get_ember_burn_out_delay") else 0.0
		_ember_panel_payload.timer = float(hud_state.get_timer()) - burn_out_delay
		_ember_panel_payload.event = hud_state.get_ember_round_event()
		# 혼란의 틈 라운드 요약(쪽별 from→to). 평소 득점은 빈 사전이라 위 단일 사건만 쓴다.
		_ember_panel_payload.burns = hud_state.get_ember_round_burns() if hud_state.has_method("get_ember_round_burns") else EmberPanelBurns.EMPTY_BURNS
	return _ember_panel_payload


func get_last_deduction_lod_trace() -> String:
	if score_panel_renderer != null and score_panel_renderer.has_method("get_last_deduction_lod_trace"):
		return str(score_panel_renderer.get_last_deduction_lod_trace())
	return "inactive"


func get_last_deduction_lod_reason() -> String:
	if score_panel_renderer != null and score_panel_renderer.has_method("get_last_deduction_lod_reason"):
		return str(score_panel_renderer.get_last_deduction_lod_reason())
	return "none"


func get_last_deduction_phase() -> String:
	if score_panel_renderer != null and score_panel_renderer.has_method("get_last_deduction_phase"):
		return str(score_panel_renderer.get_last_deduction_phase())
	return ""


func _resolve_deduction_presentation(hud_state: Object) -> Dictionary:
	if hud_state != null and hud_state.has_method("is_ember_victory_transform_active") and bool(hud_state.is_ember_victory_transform_active()):
		return {}
	if (
		hud_state == null
		or not hud_state.has_method("is_victory_margin_transform_active")
		or not bool(hud_state.is_victory_margin_transform_active())
	):
		return {}
	if (
		not hud_state.has_method("get_victory_margin_phase")
		or not hud_state.has_method("get_victory_margin_phase_progress")
		or not hud_state.has_method("get_victory_margin_reward_amount")
		or not hud_state.has_method("get_victory_margin_elapsed")
	):
		return {}
	return {
		"active": true,
		"phase": str(hud_state.get_victory_margin_phase()),
		"progress": clampf(float(hud_state.get_victory_margin_phase_progress()), 0.0, 1.0),
		"reward_amount": maxi(0, int(hud_state.get_victory_margin_reward_amount())),
		"elapsed": maxf(0.0, float(hud_state.get_victory_margin_elapsed())),
	}


func _resolve_scroll_board_size(gameplay_width: float, gameplay_height: float) -> Vector2:
	var board_width: float = max(1.0, min(700.0, gameplay_width - 30.0))
	var board_height: float = board_width / SCROLL_BOARD_ASPECT
	var max_height: float = max(1.0, gameplay_height - 70.0)
	if board_height > max_height:
		board_height = max_height
		board_width = board_height * SCROLL_BOARD_ASPECT
	return Vector2(board_width, board_height)


func _resolve_scroll_open_progress(timer: float) -> float:
	return _smoothstep01(timer / SCROLL_UNFURL_DURATION)


func _resolve_scroll_content_alpha(timer: float) -> float:
	return _smoothstep01(
		(timer - SCROLL_CONTENT_REVEAL_START) / SCROLL_CONTENT_REVEAL_DURATION
	)


func _smoothstep01(value: float) -> float:
	var t: float = clamp(value, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _get_scoreboard_timer(hud_state) -> float:
	if hud_state != null and hud_state.has_method("get_timer"):
		return max(0.0, float(hud_state.get_timer()))
	return 0.0


func is_player_stage_clear(hud_state) -> bool:
	if hud_state == null:
		return false
	if hud_state.has_method("is_match_won"):
		return bool(hud_state.is_match_won())
	if not hud_state.has_method("has_pending_game_reset") or not bool(hud_state.has_pending_game_reset()):
		return false
	if _get_scoring_side(hud_state) != "player":
		return false
	if not hud_state.has_method("get_player_points") or not hud_state.has_method("get_boss_points"):
		return false
	return int(hud_state.get_player_points()) > int(hud_state.get_boss_points())


func resolve_leading_side(player_points: int, boss_points: int) -> String:
	if player_points > boss_points:
		return "player"
	if boss_points > player_points:
		return "boss"
	return ""


func resolve_emphasis_side(last_scoring_side: String, player_points: int, boss_points: int) -> String:
	if last_scoring_side == "player" or last_scoring_side == "boss":
		return last_scoring_side
	return resolve_leading_side(player_points, boss_points)


func resolve_score_column_alpha_scale(
	base_alpha_scale: float,
	column_side: String,
	emphasis_side: String
) -> float:
	if column_side == emphasis_side:
		return 1.0
	return clampf(base_alpha_scale, 0.0, 1.0)


func resolve_overtime_mode(hud_state, player_points: int, boss_points: int) -> bool:
	if hud_state != null and hud_state.has_method("is_ember_mode") and hud_state.is_ember_mode():
		return bool(hud_state.is_last_ember_both())
	if hud_state != null and hud_state.has_method("is_deuce_mode"):
		return bool(hud_state.is_deuce_mode())
	if hud_state != null and hud_state.has_method("get_deuce_mode"):
		return bool(hud_state.get_deuce_mode())
	# Compatibility fallback for old scoreboard snapshots. Scores never decrease
	# inside a match, so both sides crossing the trigger also remains latched.
	return (
		player_points >= MatchScoreState.DEUCE_TRIGGER
		and boss_points >= MatchScoreState.DEUCE_TRIGGER
	)


func resolve_victory_goal(
	hud_state,
	player_points: int,
	boss_points: int,
	_win_goal: int = MatchScoreState.WIN_GOAL
) -> int:
	if hud_state != null and hud_state.has_method("is_ember_mode") and hud_state.is_ember_mode():
		return int(hud_state.get_win_goal())
	if not resolve_overtime_mode(hud_state, player_points, boss_points):
		return MatchScoreState.WIN_GOAL
	if hud_state != null and hud_state.has_method("get_deuce_goal"):
		return clampi(
			int(hud_state.get_deuce_goal()),
			MatchScoreState.DEUCE_GOAL_BASE,
			MatchScoreState.DEUCE_GOAL_MAX
		)
	return MatchScoreState.resolve_deuce_goal(mini(player_points, boss_points))


func resolve_player_alpha_scale(hud_state) -> float:
	var leading_side: String = _get_leading_side_from_state(hud_state)
	if leading_side != "boss":
		return 1.0
	return FINAL_LOSER_ALPHA_SCALE if _is_match_finished(hud_state) else ROUND_TRAILING_ALPHA_SCALE


func resolve_boss_alpha_scale(hud_state) -> float:
	var leading_side: String = _get_leading_side_from_state(hud_state)
	if leading_side != "player":
		return 1.0
	return FINAL_LOSER_ALPHA_SCALE if _is_match_finished(hud_state) else ROUND_TRAILING_ALPHA_SCALE


func _get_leading_side_from_state(hud_state) -> String:
	if hud_state == null:
		return ""
	if hud_state.has_method("is_match_won") and hud_state.is_match_won():
		return "player"
	if hud_state.has_method("is_player_defeated") and hud_state.is_player_defeated():
		return "boss"
	if not hud_state.has_method("get_player_points") or not hud_state.has_method("get_boss_points"):
		return ""
	return resolve_leading_side(
		int(hud_state.get_player_points()),
		int(hud_state.get_boss_points())
	)


func _is_match_finished(hud_state) -> bool:
	return (
		hud_state != null
		and hud_state.has_method("has_pending_game_reset")
		and bool(hud_state.has_pending_game_reset())
	)


func _draw_shadow_backdrop(
	canvas: Node2D,
	hud_state,
	draw_context: Dictionary,
	gameplay_width: float,
	gameplay_height: float,
	alpha: float
) -> void:
	var scoring_side: String = _get_result_focus_side(hud_state)
	# 풀블리드 세로 레터박스 띠(프레임 레이아웃의 상단 바 밑 여백·하단 띠, 바닥 가장자리 rows 거울)도 같은 어둡기로 덮는다.
	# 전장 750 만 덮으면 띠가 밝은 가로줄로 남는다(실플레이 12차, 2026-09-18: 4K 16:9 라운드 전광판 위·아래 얇은 줄).
	var band: float = WideFloor.grade_band_field_px(draw_context, gameplay_width)
	if scoring_side != "player" and scoring_side != "boss":
		_draw_shadow_rect(canvas, Rect2(0.0, -band, gameplay_width, gameplay_height + band * 2.0), DIM_ALPHA * alpha)
		return

	var focus_rect: Rect2 = _get_winner_shadow_rect(scoring_side, draw_context, gameplay_width, gameplay_height)
	var center: Vector2 = focus_rect.get_center()
	var inner_rx: float = max(8.0, focus_rect.size.x * 0.5)
	var inner_ry: float = max(8.0, focus_rect.size.y * 0.5)
	var feather: float = max(28.0, max(inner_rx, inner_ry) * 0.22)
	var outer_rx: float = inner_rx + feather
	var outer_ry: float = inner_ry + feather
	var shadow_alpha: float = DIM_ALPHA * clamp(alpha, 0.0, 1.0)
	var top: float = clamp(center.y - outer_ry, 0.0, gameplay_height)
	var bottom: float = clamp(center.y + outer_ry, 0.0, gameplay_height)

	_draw_shadow_rect(canvas, Rect2(0.0, -band, gameplay_width, top + band), shadow_alpha)
	_draw_shadow_rect(canvas, Rect2(0.0, bottom, gameplay_width, gameplay_height - bottom + band), shadow_alpha)
	if bottom <= top:
		return

	var slice_h: float = max(1.0, (bottom - top) / float(SHADOW_OPENING_SLICE_COUNT))
	for slice_index in range(SHADOW_OPENING_SLICE_COUNT):
		var y0: float = top + float(slice_index) * slice_h
		var y1: float = min(bottom, y0 + slice_h)
		var y_mid: float = (y0 + y1) * 0.5
		var outer_half: float = _ellipse_half_width(y_mid, center.y, outer_rx, outer_ry)
		var inner_half: float = _ellipse_half_width(y_mid, center.y, inner_rx, inner_ry)
		var outer_left: float = clamp(center.x - outer_half, 0.0, gameplay_width)
		var outer_right: float = clamp(center.x + outer_half, 0.0, gameplay_width)
		var row_h: float = y1 - y0

		_draw_shadow_rect(canvas, Rect2(0.0, y0, outer_left, row_h), shadow_alpha)
		_draw_shadow_rect(canvas, Rect2(outer_right, y0, gameplay_width - outer_right, row_h), shadow_alpha)
		_draw_shadow_feather_row(canvas, center.x, y0, row_h, outer_half, inner_half, shadow_alpha, gameplay_width)


func _get_scoring_side(hud_state) -> String:
	var last_scoring_side := ""
	if hud_state != null and hud_state.has_method("get_last_scoring_side"):
		last_scoring_side = str(hud_state.get_last_scoring_side())
	var player_points: int = 0
	var boss_points: int = 0
	if hud_state != null and hud_state.has_method("get_player_points"):
		player_points = int(hud_state.get_player_points())
	if hud_state != null and hud_state.has_method("get_boss_points"):
		boss_points = int(hud_state.get_boss_points())
	return resolve_emphasis_side(last_scoring_side, player_points, boss_points)


func _get_result_focus_side(hud_state) -> String:
	# The result window celebrates the side that won this rally, even when that
	# side still trails in the accumulated match score.
	return _get_scoring_side(hud_state)


func _draw_stage_light_beams(
	canvas: Node2D,
	hud_state,
	draw_context: Dictionary,
	gameplay_width: float,
	gameplay_height: float,
	alpha: float,
	animation_frame: float
) -> void:
	var scoring_side: String = _get_result_focus_side(hud_state)
	if scoring_side != "player" and scoring_side != "boss":
		return

	var focus_rect: Rect2 = _get_winner_shadow_rect(scoring_side, draw_context, gameplay_width, gameplay_height)
	var focus_center: Vector2 = focus_rect.get_center()
	var target_base := Vector2(focus_center.x, focus_center.y - focus_rect.size.y * 0.10)
	var target_half_width: float = max(68.0, focus_rect.size.x * 0.43)
	var color := Color(1.0, 0.92, 0.68, 1.0)
	var beam_alpha: float = 0.026 * clamp(alpha, 0.0, 1.0)
	var origin_y: float = -48.0

	var left_origin := Vector2(
		gameplay_width * 0.20 + sin(animation_frame * 0.026) * 18.0,
		origin_y
	)
	var right_origin := Vector2(
		gameplay_width * 0.80 + sin(animation_frame * 0.023 + 1.8) * 18.0,
		origin_y
	)
	var left_target := target_base + Vector2(sin(animation_frame * 0.021 + 0.6) * 16.0, 0.0)
	var right_target := target_base + Vector2(sin(animation_frame * 0.019 + 2.2) * 16.0, 0.0)

	_draw_stage_light_beam(canvas, left_origin, left_target, 12.0, target_half_width, color, beam_alpha)
	_draw_stage_light_beam(canvas, right_origin, right_target, 12.0, target_half_width, color, beam_alpha * 0.88)


func _draw_stage_light_beam(
	canvas: Node2D,
	origin: Vector2,
	target: Vector2,
	top_half_width: float,
	target_half_width: float,
	color: Color,
	alpha: float
) -> void:
	var direction: Vector2 = target - origin
	if direction.length() < 1.0:
		return
	var normal := Vector2(-direction.y, direction.x).normalized()
	for band_index in range(STAGE_LIGHT_BAND_STEPS):
		var progress: float = float(band_index) / float(max(1, STAGE_LIGHT_BAND_STEPS - 1))
		var width_scale: float = lerpf(1.0, 0.34, progress)
		var band_alpha: float = alpha * lerpf(0.20, 0.78, progress)
		var top_half: float = top_half_width * width_scale
		var bottom_half: float = target_half_width * width_scale
		var points := PackedVector2Array([
			origin - normal * top_half,
			origin + normal * top_half,
			target + normal * bottom_half,
			target - normal * bottom_half,
		])
		canvas.draw_colored_polygon(points, Color(color.r, color.g, color.b, band_alpha))


func _draw_shadow_feather_row(
	canvas: Node2D,
	center_x: float,
	y: float,
	height: float,
	outer_half: float,
	inner_half: float,
	shadow_alpha: float,
	gameplay_width: float
) -> void:
	if outer_half <= inner_half:
		return
	var previous_half: float = outer_half
	for step_index in range(SHADOW_FEATHER_STEPS):
		var t: float = float(step_index + 1) / float(SHADOW_FEATHER_STEPS)
		var next_half: float = lerpf(outer_half, inner_half, t)
		var band_alpha: float = shadow_alpha * pow(1.0 - t, 1.25)
		if band_alpha > 0.001:
			_draw_shadow_rect(
				canvas,
				Rect2(
					clamp(center_x - previous_half, 0.0, gameplay_width),
					y,
					max(0.0, previous_half - next_half),
					height
				),
				band_alpha
			)
			_draw_shadow_rect(
				canvas,
				Rect2(
					clamp(center_x + next_half, 0.0, gameplay_width),
					y,
					max(0.0, previous_half - next_half),
					height
				),
				band_alpha
			)
		previous_half = next_half


func _ellipse_half_width(y: float, center_y: float, radius_x: float, radius_y: float) -> float:
	if radius_x <= 0.0 or radius_y <= 0.0:
		return 0.0
	var dy: float = abs(y - center_y) / radius_y
	if dy >= 1.0:
		return 0.0
	return radius_x * sqrt(max(0.0, 1.0 - dy * dy))


func _draw_shadow_rect(canvas: Node2D, rect: Rect2, alpha: float) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0 or alpha <= 0.0:
		return
	canvas.draw_rect(rect, Color(0.0, 0.0, 0.0, alpha))


func _get_winner_shadow_rect(
	scoring_side: String,
	draw_context: Dictionary,
	gameplay_width: float,
	gameplay_height: float
) -> Rect2:
	if scoring_side == "boss":
		var boss_pos: Vector2 = _get_vector2(draw_context, "boss_pos", Vector2(gameplay_width * 0.5 - 50.0, 25.0))
		var boss_size: Vector2 = _get_vector2(draw_context, "boss_paddle_size", Vector2(100.0, 40.0))
		var boss_hitbox_height: float = float(draw_context.get("boss_hitbox_height", boss_size.y))
		var boss_center := Vector2(
			boss_pos.x + boss_size.x * 0.5,
			boss_pos.y + boss_hitbox_height * 0.5 + float(draw_context.get("boss_visual_center_y_offset", BOSS_VISUAL_CENTER_Y_OFFSET))
		)
		var boss_opening_size := Vector2(184.0, 154.0)
		return Rect2(boss_center - boss_opening_size * 0.5, boss_opening_size)

	var player_pos: Vector2 = _get_vector2(draw_context, "player_pos", Vector2(gameplay_width * 0.5 - 77.5, gameplay_height - 50.0))
	var player_size: Vector2 = _get_vector2(draw_context, "player_paddle_size", Vector2(155.0, 50.0))
	var player_scale: float = max(0.1, float(draw_context.get("player_paddle_scale", max(1.0, player_size.x / 155.0))))
	var draw_size: Vector2 = PLAYER_RESULT_DRAW_SIZE * player_scale
	var player_center := Vector2(
		player_pos.x + player_size.x * 0.5,
		player_pos.y + player_size.y - draw_size.y * 0.48 + 12.0
	)
	var player_opening_size := Vector2(238.0, 190.0) * player_scale
	return Rect2(player_center - player_opening_size * 0.5, player_opening_size)


func _get_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var value: Variant = source.get(key, fallback)
	if value is Vector2:
		return value
	return fallback


func _get_overlay_alpha(hud_state, fade_in_duration: float) -> float:
	if hud_state != null and hud_state.has_method("get_overlay_alpha"):
		return float(hud_state.get_overlay_alpha())
	return clamp(hud_state.get_timer() / max(0.001, fade_in_duration), 0.0, 1.0)


func _get_animation_frame_time(hud_state) -> float:
	if hud_state != null and hud_state.has_method("get_animation_frame_time"):
		return float(hud_state.get_animation_frame_time())
	return float(hud_state.get_animation_frame())


func _alpha_color(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, color.a * clamp(alpha, 0.0, 1.0))


func _rgb(r: float, g: float, b: float, alpha: float) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, clamp(alpha, 0.0, 1.0))


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)

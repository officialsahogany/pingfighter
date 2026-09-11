extends RefCounted

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const SCOREBOARD_FONT: Font = preload("res://assets/fonts/NanumSquareB.ttf")
const ScoreboardTopMiniDigitAtlasRenderer := preload("res://scripts/hud/scoreboard_top_mini_digit_atlas_renderer.gd")
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const BattleCoreTexturePaths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const EmberPanel := preload("res://scripts/hud/scoreboard_overlay_ember_panel_renderer.gd")

const INK_COLOR := Color(0.095, 0.055, 0.030, 1.0)
const MIST_INK_COLOR := Color(0.20, 0.16, 0.11, 1.0)
const WINNER_INK_COLOR := Color(0.50, 0.055, 0.035, 1.0)
const STAMP_PAPER_COLOR := Color(0.96, 0.88, 0.70, 1.0)
const FINAL_SCORE_SEAL_ALPHA_SCALE := 0.74
const FINAL_SCORE_SEAL_SIZE_SCALE := 0.90
const SCORE_BASELINE_Y_RATIO := 0.0
const SCORE_PANEL_CONTENT_SCALE := 0.87
const SCORE_ATLAS_BASE_WIDTH := ScoreboardTopMiniDigitAtlasRenderer.CELL_SIZE * 10.0
const SCORE_OPTICAL_REFERENCE_SIZE := 150.0
const SCORE_INK_COLOR := Color(0.070, 0.034, 0.018, 1.0)
const SCORE_WINNER_INK_COLOR := Color(0.455, 0.032, 0.022, 1.0)
const SCORE_INK_BLEED_ALPHA := 0.035
const SCORE_INK_BODY_ALPHA := 0.985
const SCORE_INK_CORE_ALPHA := 0.08
const SCORE_INK_BLEED_GROW_TO_CAP := 0.006
const DEDUCTION_PHASE_MINUS_REVEAL := "minus_reveal"
const DEDUCTION_PHASE_SCORE_MIRAGE := "score_mirage"
const DEDUCTION_PHASE_REVEAL := "deduction_reveal"
const MIRAGE_SLICE_COUNT := 10
const MIRAGE_SLICE_COUNT_LOD := 6
const MINUS_SLICE_COUNT := 9
const MINUS_SLICE_COUNT_LOD := 5
const FIRE_DEEP := Color(0.49, 0.045, 0.016, 1.0)
const FIRE_BODY := Color(0.93, 0.20, 0.025, 1.0)
const FIRE_HOT := Color(1.0, 0.67, 0.17, 1.0)
const WATER_DEEP := Color(0.025, 0.17, 0.39, 1.0)
const WATER_BODY := Color(0.02, 0.49, 0.76, 1.0)
const WATER_LIGHT := Color(0.42, 0.86, 1.0, 1.0)
const REWARD_CAPTION_INK := Color(0.47, 0.055, 0.025, 1.0)
const SCORE_OPTICAL_OFFSETS_AT_REFERENCE := {
	0: Vector2(0.0, 0.0),
	1: Vector2(0.0, 0.0),
	2: Vector2(-1.0, 0.0),
	3: Vector2(0.5, 0.0),
	4: Vector2(0.0, -1.0),
	5: Vector2(0.0, 0.0),
	6: Vector2(0.5, 1.0),
	7: Vector2(0.0, 0.0),
	8: Vector2(0.0, 0.0),
	9: Vector2(0.5, 0.0),
	10: Vector2(0.0, 0.0),
}

var _digit_atlas_layout_renderer: Object = ScoreboardTopMiniDigitAtlasRenderer.new()
var _last_deduction_lod_trace := "inactive"
var _last_deduction_lod_reason := "none"
var _last_deduction_phase := ""


func draw(
	canvas: Node2D,
	board_rect: Rect2,
	player_score: int,
	boss_score: int,
	alpha: float,
	emphasis_side: String = "",
	player_alpha_scale: float = 1.0,
	boss_alpha_scale: float = 1.0,
	match_finished: bool = false,
	brush_digit_texture: Texture2D = null,
	deduction_presentation: Dictionary = {},
	draw_context: Dictionary = {}
) -> void:
	if canvas == null or alpha <= 0.001:
		return
	var player_rect: Rect2 = _get_score_field_rect(board_rect, false)
	var boss_rect: Rect2 = _get_score_field_rect(board_rect, true)
	var digit_texture: Texture2D = resolve_brush_digit_texture(brush_digit_texture)
	var player_alpha: float = alpha * clampf(player_alpha_scale, 0.0, 1.0)
	var boss_alpha: float = alpha * clampf(boss_alpha_scale, 0.0, 1.0)
	_draw_panel_atmosphere(canvas, player_rect, player_alpha, emphasis_side == "player", false)
	_draw_panel_atmosphere(canvas, boss_rect, boss_alpha, emphasis_side == "boss", true)
	var deduction_active: bool = bool(deduction_presentation.get("active", false))
	if deduction_active:
		_draw_deduction_presentation(
			canvas,
			board_rect,
			player_rect,
			boss_rect,
			player_score,
			boss_score,
			player_alpha,
			boss_alpha,
			emphasis_side,
			digit_texture,
			deduction_presentation,
			draw_context
		)
	else:
		_last_deduction_lod_trace = "inactive"
		_last_deduction_lod_reason = "none"
		_last_deduction_phase = ""
		_draw_center_divider(canvas, board_rect, alpha)
		var shared_score_y_offset: float = board_rect.size.y * SCORE_BASELINE_Y_RATIO
		if not _draw_ember_panel(canvas, player_rect, boss_rect, player_alpha, boss_alpha, draw_context):
			_draw_ink_score(
				canvas,
				player_rect,
				player_score,
				player_alpha,
				emphasis_side == "player",
				Vector2(0.0, shared_score_y_offset),
				digit_texture
			)
			_draw_ink_score(
				canvas,
				boss_rect,
				boss_score,
				boss_alpha,
				emphasis_side == "boss",
				Vector2(0.0, shared_score_y_offset),
				digit_texture
			)
	if emphasis_side == "player":
		_draw_victory_seal(canvas, player_rect, player_alpha, match_finished)
	elif emphasis_side == "boss":
		_draw_victory_seal(canvas, boss_rect, boss_alpha, match_finished)


func _draw_ember_panel(canvas: Node2D, player_rect: Rect2, boss_rect: Rect2,
	player_alpha: float, boss_alpha: float, draw_context: Dictionary) -> bool:
	if not draw_context.has("ember_panel"):
		return false
	var payload: Dictionary = draw_context.ember_panel
	if not bool(payload.get("active", false)) or not EmberPanel.is_ready():
		return false
	EmberPanel.draw(canvas, player_rect, boss_rect, payload, float(payload.timer),
		player_alpha, boss_alpha, _resolve_deduction_static_lod(draw_context))
	return true


func get_last_deduction_lod_trace() -> String:
	return _last_deduction_lod_trace


func get_last_deduction_lod_reason() -> String:
	return _last_deduction_lod_reason


func get_last_deduction_phase() -> String:
	return _last_deduction_phase


func _draw_deduction_presentation(
	canvas: Node2D,
	board_rect: Rect2,
	player_rect: Rect2,
	boss_rect: Rect2,
	player_score: int,
	boss_score: int,
	player_alpha: float,
	boss_alpha: float,
	emphasis_side: String,
	digit_texture: Texture2D,
	presentation: Dictionary,
	draw_context: Dictionary
) -> void:
	var phase: String = str(presentation.get("phase", ""))
	var progress: float = clampf(float(presentation.get("progress", 0.0)), 0.0, 1.0)
	var elapsed: float = maxf(0.0, float(presentation.get("elapsed", 0.0)))
	var static_lod: bool = _resolve_deduction_static_lod(draw_context)
	_last_deduction_phase = phase
	_last_deduction_lod_trace = "reduced-visible" if static_lod else "full"
	var shared_score_y_offset: float = board_rect.size.y * SCORE_BASELINE_Y_RATIO
	match phase:
		DEDUCTION_PHASE_MINUS_REVEAL:
			_draw_ink_score(
				canvas,
				player_rect,
				player_score,
				player_alpha,
				emphasis_side == "player",
				Vector2(0.0, shared_score_y_offset),
				digit_texture
			)
			_draw_ink_score(
				canvas,
				boss_rect,
				boss_score,
				boss_alpha,
				emphasis_side == "boss",
				Vector2(0.0, shared_score_y_offset),
				digit_texture
			)
			_draw_brush_minus(canvas, board_rect, _smoothstep01(progress))
		DEDUCTION_PHASE_SCORE_MIRAGE:
			_draw_mirage_score(
				canvas,
				player_rect,
				player_score,
				player_alpha,
				emphasis_side == "player",
				Vector2(0.0, shared_score_y_offset),
				digit_texture,
				progress,
				elapsed,
				static_lod
			)
			_draw_mirage_score(
				canvas,
				boss_rect,
				boss_score,
				boss_alpha,
				emphasis_side == "boss",
				Vector2(0.0, shared_score_y_offset),
				digit_texture,
				progress,
				elapsed + 0.37,
				static_lod
			)
			_draw_mirage_minus(canvas, board_rect, progress, elapsed, static_lod)
		DEDUCTION_PHASE_REVEAL:
			_draw_deduction_reveal(
				canvas,
				board_rect,
				maxi(0, int(presentation.get("reward_amount", 0))),
				progress,
				elapsed,
				digit_texture,
				static_lod
			)
		_:
			_draw_center_divider(canvas, board_rect, maxf(player_alpha, boss_alpha))
			_draw_ink_score(
				canvas,
				player_rect,
				player_score,
				player_alpha,
				emphasis_side == "player",
				Vector2(0.0, shared_score_y_offset),
				digit_texture
			)
			_draw_ink_score(
				canvas,
				boss_rect,
				boss_score,
				boss_alpha,
				emphasis_side == "boss",
				Vector2(0.0, shared_score_y_offset),
				digit_texture
			)


func _resolve_deduction_static_lod(draw_context: Dictionary) -> bool:
	_last_deduction_lod_reason = "none"
	if bool(draw_context.get("pillar_hud_static_lod", false)):
		_last_deduction_lod_reason = "static_hud"
		return true
	if BattleRenderQuality.is_fps_cap_lod_active():
		_last_deduction_lod_reason = "fps_cap"
		return true
	if BattleRenderQuality.is_high_refresh_lod_active():
		_last_deduction_lod_reason = "high_refresh"
		return true
	return false


func _draw_brush_minus(canvas: CanvasItem, board_rect: Rect2, alpha: float) -> void:
	if alpha <= 0.001:
		return
	var center := Vector2(
		board_rect.get_center().x,
		board_rect.position.y + board_rect.size.y * 0.515
	)
	var size := Vector2(
		clampf(board_rect.size.y * 0.112, 38.0, 46.0),
		clampf(board_rect.size.y * 0.030, 9.0, 12.0)
	)
	canvas.draw_colored_polygon(
		_build_brush_minus_polygon(center, size + Vector2(4.0, 3.0)),
		Color(SCORE_INK_COLOR.r, SCORE_INK_COLOR.g, SCORE_INK_COLOR.b, 0.055 * alpha)
	)
	canvas.draw_colored_polygon(
		_build_brush_minus_polygon(center, size),
		Color(SCORE_INK_COLOR.r, SCORE_INK_COLOR.g, SCORE_INK_COLOR.b, 0.94 * alpha)
	)
	canvas.draw_colored_polygon(
		_build_brush_minus_polygon(center + Vector2(-0.5, 0.2), size * Vector2(0.84, 0.43)),
		Color(0.025, 0.012, 0.007, 0.16 * alpha)
	)


func _build_brush_minus_polygon(center: Vector2, size: Vector2) -> PackedVector2Array:
	var half := size * 0.5
	return PackedVector2Array([
		center + Vector2(-half.x, -half.y * 0.35),
		center + Vector2(-half.x * 0.72, -half.y),
		center + Vector2(half.x * 0.76, -half.y * 0.72),
		center + Vector2(half.x, -half.y * 0.12),
		center + Vector2(half.x * 0.70, half.y * 0.88),
		center + Vector2(-half.x * 0.82, half.y),
	])


func _draw_mirage_score(
	canvas: CanvasItem,
	panel_rect: Rect2,
	value: int,
	alpha: float,
	is_leading: bool,
	center_offset: Vector2,
	digit_texture: Texture2D,
	progress: float,
	elapsed: float,
	static_lod: bool
) -> void:
	if digit_texture == null or _digit_atlas_layout_renderer == null or alpha <= 0.001:
		return
	var layout: Dictionary = build_score_number_layout(panel_rect, value, center_offset)
	var draw_rects: Array = layout.get("draw_rects", [])
	var source_scale: float = resolve_brush_digit_source_scale(digit_texture)
	var body_source_rects: Array = _scale_source_rects(
		layout.get("body_source_rects", []),
		source_scale
	)
	var core_source_rects: Array = _scale_source_rects(
		layout.get("core_source_rects", []),
		source_scale
	)
	var slice_count: int = MIRAGE_SLICE_COUNT_LOD if static_lod else MIRAGE_SLICE_COUNT
	var main_color: Color = SCORE_WINNER_INK_COLOR if is_leading else SCORE_INK_COLOR
	for digit_index in range(mini(draw_rects.size(), body_source_rects.size())):
		var destination_rect: Rect2 = draw_rects[digit_index] as Rect2
		var body_source_rect: Rect2 = body_source_rects[digit_index] as Rect2
		var core_source_rect: Rect2 = core_source_rects[digit_index] as Rect2
		var destination_slice_height: float = destination_rect.size.y / float(slice_count)
		var source_slice_height: float = body_source_rect.size.y / float(slice_count)
		for slice_index in range(slice_count):
			var stagger: float = (
				float((slice_index * 3 + digit_index * 2) % slice_count)
				/ float(slice_count)
				* 0.18
			)
			var local_progress: float = clampf(
				(progress - stagger) / maxf(0.001, 1.0 - stagger),
				0.0,
				1.0
			)
			var remaining: float = 1.0 - _smoothstep01(local_progress)
			if remaining <= 0.002:
				continue
			var wave: float = sin(
				elapsed * 7.0 + float(slice_index) * 1.73 + float(digit_index) * 0.81
			)
			var offset := Vector2(
				wave * destination_rect.size.y * 0.026 * local_progress,
				-destination_rect.size.y * 0.052 * local_progress
			)
			var destination_slice := Rect2(
				Vector2(
					destination_rect.position.x,
					destination_rect.position.y + destination_slice_height * float(slice_index)
				) + offset,
				Vector2(destination_rect.size.x, destination_slice_height + 0.35)
			)
			var body_source_slice := Rect2(
				Vector2(
					body_source_rect.position.x,
					body_source_rect.position.y + source_slice_height * float(slice_index)
				),
				Vector2(body_source_rect.size.x, source_slice_height)
			)
			var core_source_slice := Rect2(
				Vector2(
					core_source_rect.position.x,
					core_source_rect.position.y + source_slice_height * float(slice_index)
				),
				Vector2(core_source_rect.size.x, source_slice_height)
			)
			var haze_alpha: float = sin(local_progress * PI) * remaining * alpha * 0.13
			if haze_alpha > 0.002:
				canvas.draw_texture_rect_region(
					digit_texture,
					Rect2(
						destination_slice.position + Vector2(-wave * 3.5, -2.0),
						destination_slice.size
					),
					body_source_slice,
					Color(MIST_INK_COLOR.r, MIST_INK_COLOR.g, MIST_INK_COLOR.b, haze_alpha),
					false,
					true
				)
			canvas.draw_texture_rect_region(
				digit_texture,
				destination_slice,
				body_source_slice,
				Color(main_color.r, main_color.g, main_color.b, SCORE_INK_BODY_ALPHA * alpha * remaining),
				false,
				true
			)
			canvas.draw_texture_rect_region(
				digit_texture,
				destination_slice,
				core_source_slice,
				Color(main_color.r * 0.82, main_color.g * 0.82, main_color.b * 0.82, SCORE_INK_CORE_ALPHA * alpha * remaining),
				false,
				true
			)


func _draw_mirage_minus(
	canvas: CanvasItem,
	board_rect: Rect2,
	progress: float,
	elapsed: float,
	static_lod: bool
) -> void:
	var center := Vector2(
		board_rect.get_center().x,
		board_rect.position.y + board_rect.size.y * 0.515
	)
	var width: float = clampf(board_rect.size.y * 0.112, 38.0, 46.0)
	var height: float = clampf(board_rect.size.y * 0.030, 9.0, 12.0)
	var slice_count: int = MINUS_SLICE_COUNT_LOD if static_lod else MINUS_SLICE_COUNT
	var slice_width: float = width / float(slice_count)
	for slice_index in range(slice_count):
		var stagger: float = float((slice_index * 2) % slice_count) / float(slice_count) * 0.16
		var local_progress: float = clampf(
			(progress - stagger) / maxf(0.001, 1.0 - stagger),
			0.0,
			1.0
		)
		var remaining: float = 1.0 - _smoothstep01(local_progress)
		if remaining <= 0.002:
			continue
		var wave: float = sin(elapsed * 7.4 + float(slice_index) * 1.61)
		var x0: float = center.x - width * 0.5 + float(slice_index) * slice_width
		var offset := Vector2(wave * 3.0 * local_progress, -height * 1.8 * local_progress)
		var segment := PackedVector2Array([
			Vector2(x0 - 0.4, center.y - height * 0.34) + offset,
			Vector2(x0 + slice_width + 0.4, center.y - height * (0.46 + wave * 0.06)) + offset,
			Vector2(x0 + slice_width, center.y + height * (0.42 - wave * 0.05)) + offset,
			Vector2(x0, center.y + height * 0.48) + offset,
		])
		var haze_alpha: float = sin(local_progress * PI) * remaining * 0.12
		if haze_alpha > 0.002:
			var ghost := PackedVector2Array()
			for point in segment:
				ghost.append(point + Vector2(-wave * 3.0, -2.0))
			canvas.draw_colored_polygon(
				ghost,
				Color(MIST_INK_COLOR.r, MIST_INK_COLOR.g, MIST_INK_COLOR.b, haze_alpha)
			)
		canvas.draw_colored_polygon(
			segment,
			Color(SCORE_INK_COLOR.r, SCORE_INK_COLOR.g, SCORE_INK_COLOR.b, 0.94 * remaining)
		)


func _draw_deduction_reveal(
	canvas: CanvasItem,
	board_rect: Rect2,
	reward_amount: int,
	progress: float,
	elapsed: float,
	digit_texture: Texture2D,
	static_lod: bool
) -> void:
	var eased: float = 1.0 - pow(1.0 - clampf(progress, 0.0, 1.0), 3.0)
	if eased <= 0.001:
		return
	var center := Vector2(
		board_rect.get_center().x,
		board_rect.position.y + board_rect.size.y * 0.475
	)
	var radius: float = board_rect.size.y * 0.195 * lerpf(0.80, 1.0, eased)
	_draw_fire_water_wreath(canvas, center, radius, eased, elapsed, static_lod)
	var reward_rect := Rect2(
		center - Vector2(board_rect.size.x * 0.145, board_rect.size.y * 0.20),
		Vector2(board_rect.size.x * 0.29, board_rect.size.y * 0.40)
	)
	_draw_ink_score(
		canvas,
		reward_rect,
		reward_amount,
		eased,
		false,
		Vector2.ZERO,
		digit_texture
	)
	_draw_reward_caption(
		canvas,
		Vector2(
			center.x,
			board_rect.position.y + board_rect.size.y * 0.720
		),
		board_rect.size.y,
		eased
	)


func _draw_fire_water_wreath(
	canvas: CanvasItem,
	center: Vector2,
	radius: float,
	alpha: float,
	elapsed: float,
	static_lod: bool
) -> void:
	var segment_count: int = 12 if static_lod else 18
	var flow: float = elapsed * 1.7
	_draw_element_ribbon(
		canvas,
		center,
		radius,
		radius * 0.24,
		PI * 0.55,
		PI * 1.45,
		flow,
		segment_count,
		Color(FIRE_DEEP.r, FIRE_DEEP.g, FIRE_DEEP.b, 0.80 * alpha)
	)
	_draw_element_ribbon(
		canvas,
		center,
		radius * 0.91,
		radius * 0.105,
		PI * 0.60,
		PI * 1.40,
		flow + 1.2,
		segment_count,
		Color(FIRE_BODY.r, FIRE_BODY.g, FIRE_BODY.b, 0.91 * alpha)
	)
	_draw_element_ribbon(
		canvas,
		center,
		radius * 0.82,
		radius * 0.045,
		PI * 0.64,
		PI * 1.36,
		flow + 2.1,
		segment_count,
		Color(FIRE_HOT.r, FIRE_HOT.g, FIRE_HOT.b, 0.88 * alpha)
	)
	_draw_element_ribbon(
		canvas,
		center,
		radius,
		radius * 0.24,
		-PI * 0.45,
		PI * 0.45,
		-flow,
		segment_count,
		Color(WATER_DEEP.r, WATER_DEEP.g, WATER_DEEP.b, 0.80 * alpha)
	)
	_draw_element_ribbon(
		canvas,
		center,
		radius * 0.91,
		radius * 0.105,
		-PI * 0.40,
		PI * 0.40,
		-flow - 1.2,
		segment_count,
		Color(WATER_BODY.r, WATER_BODY.g, WATER_BODY.b, 0.91 * alpha)
	)
	_draw_element_ribbon(
		canvas,
		center,
		radius * 0.82,
		radius * 0.045,
		-PI * 0.36,
		PI * 0.36,
		-flow - 2.1,
		segment_count,
		Color(WATER_LIGHT.r, WATER_LIGHT.g, WATER_LIGHT.b, 0.88 * alpha)
	)
	_draw_fire_tongues(canvas, center, radius, alpha, elapsed, static_lod)
	_draw_water_drops(canvas, center, radius, alpha, elapsed, static_lod)


func _draw_element_ribbon(
	canvas: CanvasItem,
	center: Vector2,
	radius: float,
	thickness: float,
	start_angle: float,
	end_angle: float,
	flow: float,
	segment_count: int,
	color: Color
) -> void:
	var points := PackedVector2Array()
	for segment_index in range(segment_count + 1):
		var t: float = float(segment_index) / float(segment_count)
		var angle: float = lerpf(start_angle, end_angle, t)
		var ripple: float = sin(angle * 4.0 + flow) * radius * 0.025
		points.append(center + Vector2.from_angle(angle) * (radius + thickness * 0.5 + ripple))
	for segment_index in range(segment_count, -1, -1):
		var t: float = float(segment_index) / float(segment_count)
		var angle: float = lerpf(start_angle, end_angle, t)
		var ripple: float = sin(angle * 4.0 + flow) * radius * 0.025
		points.append(center + Vector2.from_angle(angle) * (radius - thickness * 0.5 + ripple))
	canvas.draw_colored_polygon(points, color)


func _draw_fire_tongues(
	canvas: CanvasItem,
	center: Vector2,
	radius: float,
	alpha: float,
	elapsed: float,
	static_lod: bool
) -> void:
	var tongue_count: int = 2 if static_lod else 4
	for tongue_index in range(tongue_count):
		var lane: float = (float(tongue_index) + 0.5) / float(tongue_count)
		var angle: float = lerpf(PI * 0.67, PI * 1.33, lane)
		var radial := Vector2.from_angle(angle)
		var tangent := Vector2(-radial.y, radial.x)
		var flutter: float = sin(elapsed * 4.2 + float(tongue_index) * 1.9)
		var base: Vector2 = center + radial * radius * 0.96
		var length: float = radius * (0.24 + 0.035 * flutter)
		var half_width: float = radius * 0.075
		var points := PackedVector2Array([
			base - tangent * half_width,
			base + radial * length * 0.43 - tangent * half_width * 0.50,
			base + radial * length + tangent * flutter * half_width * 0.28,
			base + radial * length * 0.40 + tangent * half_width * 0.48,
			base + tangent * half_width,
		])
		var color: Color = FIRE_HOT if tongue_index % 2 == 0 else FIRE_BODY
		canvas.draw_colored_polygon(points, Color(color.r, color.g, color.b, 0.82 * alpha))


func _draw_water_drops(
	canvas: CanvasItem,
	center: Vector2,
	radius: float,
	alpha: float,
	elapsed: float,
	static_lod: bool
) -> void:
	var drop_count: int = 2 if static_lod else 4
	for drop_index in range(drop_count):
		var lane: float = (float(drop_index) + 0.5) / float(drop_count)
		var angle: float = lerpf(-PI * 0.34, PI * 0.34, lane)
		var radial := Vector2.from_angle(angle)
		var tangent := Vector2(-radial.y, radial.x)
		var bob: float = sin(elapsed * 3.7 + float(drop_index) * 2.2)
		var drop_center: Vector2 = center + radial * radius * (1.10 + bob * 0.025)
		var drop_length: float = radius * 0.14
		var drop_width: float = radius * 0.055
		var points := PackedVector2Array([
			drop_center + radial * drop_length,
			drop_center + tangent * drop_width,
			drop_center - radial * drop_length * 0.58,
			drop_center - tangent * drop_width,
		])
		canvas.draw_colored_polygon(
			points,
			Color(WATER_BODY.r, WATER_BODY.g, WATER_BODY.b, 0.78 * alpha)
		)
		canvas.draw_circle(
			drop_center + tangent * drop_width * 0.20 - radial * drop_length * 0.10,
			maxf(1.0, drop_width * 0.28),
			Color(WATER_LIGHT.r, WATER_LIGHT.g, WATER_LIGHT.b, 0.82 * alpha)
		)


func _reward_caption_font() -> Font:
	return SCOREBOARD_FONT if LanguageSettings.get_language() == "ko" else ThemeDB.fallback_font


func _draw_reward_caption(
	canvas: CanvasItem,
	center: Vector2,
	board_height: float,
	alpha: float
) -> void:
	var font: Font = _reward_caption_font()
	if font == null:
		return
	var text := LanguageSettings.translate_text("무혼 획득!")
	var font_size: int = int(clampf(roundf(board_height * 0.052), 17.0, 21.0))
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var baseline := Vector2(
		center.x - text_size.x * 0.5,
		center.y + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	)
	canvas.draw_string(
		font,
		baseline + Vector2(1.0, 1.0),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size,
		Color(INK_COLOR.r, INK_COLOR.g, INK_COLOR.b, 0.19 * alpha)
	)
	canvas.draw_string(
		font,
		baseline,
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size,
		Color(REWARD_CAPTION_INK.r, REWARD_CAPTION_INK.g, REWARD_CAPTION_INK.b, 0.94 * alpha)
	)


func _get_score_field_rect(board_rect: Rect2, boss_side: bool) -> Rect2:
	var x_scale: float = 0.532 if boss_side else 0.165
	return Rect2(
		board_rect.position + Vector2(board_rect.size.x * x_scale, board_rect.size.y * 0.305),
		Vector2(board_rect.size.x * 0.303, board_rect.size.y * 0.420)
	)


func _draw_panel_atmosphere(
	canvas: Node2D,
	rect: Rect2,
	alpha: float,
	is_leading: bool,
	mirrored: bool
) -> void:
	var inner := rect.grow(-6.0)
	canvas.draw_rect(
		inner,
		Color(MIST_INK_COLOR.r, MIST_INK_COLOR.g, MIST_INK_COLOR.b, 0.022 * alpha)
	)
	if is_leading:
		_draw_winner_ink_wash(canvas, inner, alpha)
	_draw_mountain_layers(canvas, inner, alpha, mirrored)
	_draw_mist_bands(canvas, inner, alpha, mirrored)
	_draw_cloud_curl(canvas, inner, alpha, mirrored)
	_draw_inner_corner_marks(canvas, inner, alpha, is_leading)


func _draw_winner_ink_wash(canvas: Node2D, rect: Rect2, alpha: float) -> void:
	var center := rect.get_center() + Vector2(-rect.size.x * 0.015, rect.size.y * 0.015)
	var radius: float = minf(rect.size.x, rect.size.y) * 0.36
	var offsets: Array[Vector2] = [
		Vector2(-0.12, 0.02),
		Vector2(-0.05, -0.09),
		Vector2(0.04, -0.05),
		Vector2(0.11, 0.04),
		Vector2(0.02, 0.10),
	]
	for index in range(offsets.size()):
		var offset: Vector2 = offsets[index]
		var blot_center := center + Vector2(offset.x * rect.size.x, offset.y * rect.size.y)
		var blot_radius: float = radius * (0.76 + float(index % 3) * 0.08)
		canvas.draw_circle(
			blot_center,
			blot_radius,
			Color(WINNER_INK_COLOR.r, WINNER_INK_COLOR.g, WINNER_INK_COLOR.b, 0.018 * alpha)
		)


func _draw_mountain_layers(canvas: Node2D, rect: Rect2, alpha: float, mirrored: bool) -> void:
	var x0: float = rect.position.x
	var y0: float = rect.position.y
	var w: float = rect.size.x
	var h: float = rect.size.y
	var far_points := PackedVector2Array([
		Vector2(x0, y0 + h * 0.82),
		Vector2(x0 + w * 0.10, y0 + h * 0.68),
		Vector2(x0 + w * 0.21, y0 + h * 0.75),
		Vector2(x0 + w * 0.36, y0 + h * 0.56),
		Vector2(x0 + w * 0.52, y0 + h * 0.73),
		Vector2(x0 + w * 0.68, y0 + h * 0.60),
		Vector2(x0 + w * 0.82, y0 + h * 0.76),
		Vector2(x0 + w, y0 + h * 0.66),
		Vector2(x0 + w, y0 + h),
		Vector2(x0, y0 + h),
	])
	var near_points := PackedVector2Array([
		Vector2(x0, y0 + h * 0.90),
		Vector2(x0 + w * 0.16, y0 + h * 0.78),
		Vector2(x0 + w * 0.31, y0 + h * 0.86),
		Vector2(x0 + w * 0.46, y0 + h * 0.70),
		Vector2(x0 + w * 0.61, y0 + h * 0.84),
		Vector2(x0 + w * 0.77, y0 + h * 0.74),
		Vector2(x0 + w, y0 + h * 0.88),
		Vector2(x0 + w, y0 + h),
		Vector2(x0, y0 + h),
	])
	if mirrored:
		far_points = _mirror_points(far_points, rect.get_center().x)
		near_points = _mirror_points(near_points, rect.get_center().x)
	canvas.draw_colored_polygon(
		far_points,
		Color(MIST_INK_COLOR.r, MIST_INK_COLOR.g, MIST_INK_COLOR.b, 0.042 * alpha)
	)
	canvas.draw_colored_polygon(
		near_points,
		Color(INK_COLOR.r, INK_COLOR.g, INK_COLOR.b, 0.052 * alpha)
	)


func _draw_mist_bands(canvas: Node2D, rect: Rect2, alpha: float, mirrored: bool) -> void:
	var direction: float = -1.0 if mirrored else 1.0
	for band_index in range(3):
		var y: float = rect.position.y + rect.size.y * (0.61 + float(band_index) * 0.105)
		var start_x: float = rect.get_center().x - direction * rect.size.x * (0.34 - float(band_index) * 0.05)
		var end_x: float = rect.get_center().x + direction * rect.size.x * (0.28 + float(band_index) * 0.04)
		canvas.draw_line(
			Vector2(start_x, y),
			Vector2(end_x, y - direction * (2.0 + float(band_index))),
			Color(MIST_INK_COLOR.r, MIST_INK_COLOR.g, MIST_INK_COLOR.b, (0.050 - float(band_index) * 0.008) * alpha),
			1.0
		)


func _draw_cloud_curl(canvas: Node2D, rect: Rect2, alpha: float, mirrored: bool) -> void:
	var direction: float = -1.0 if mirrored else 1.0
	var center := Vector2(
		rect.get_center().x - direction * rect.size.x * 0.29,
		rect.position.y + rect.size.y * 0.28
	)
	for arc_index in range(3):
		var arc_center := center + Vector2(direction * float(arc_index) * 9.0, -float(arc_index % 2) * 2.0)
		canvas.draw_arc(
			arc_center,
			7.0 + float(arc_index) * 1.5,
			PI * 1.08,
			PI * 1.92,
			10,
			Color(MIST_INK_COLOR.r, MIST_INK_COLOR.g, MIST_INK_COLOR.b, 0.075 * alpha),
			1.0,
			true
		)


func _draw_inner_corner_marks(canvas: Node2D, rect: Rect2, alpha: float, is_leading: bool) -> void:
	var color: Color = WINNER_INK_COLOR if is_leading else MIST_INK_COLOR
	var mark_alpha: float = 0.25 * alpha if is_leading else 0.13 * alpha
	var length: float = minf(rect.size.x, rect.size.y) * 0.075
	for corner in [
		Vector2(rect.position.x, rect.position.y),
		Vector2(rect.end.x, rect.position.y),
		Vector2(rect.position.x, rect.end.y),
		Vector2(rect.end.x, rect.end.y),
	]:
		var x_direction: float = 1.0 if corner.x < rect.get_center().x else -1.0
		var y_direction: float = 1.0 if corner.y < rect.get_center().y else -1.0
		var crisp_corner := _snap_to_half_pixel(corner)
		canvas.draw_line(
			crisp_corner,
			_snap_to_half_pixel(corner + Vector2(length * x_direction, 0.0)),
			Color(color.r, color.g, color.b, mark_alpha),
			1.25 if is_leading else 1.0
		)
		canvas.draw_line(
			crisp_corner,
			_snap_to_half_pixel(corner + Vector2(0.0, length * y_direction)),
			Color(color.r, color.g, color.b, mark_alpha),
			1.25 if is_leading else 1.0
		)


func _draw_center_divider(canvas: Node2D, board_rect: Rect2, alpha: float) -> void:
	var center_x: float = floorf(board_rect.get_center().x) + 0.5
	var center_y: float = floorf(board_rect.position.y + board_rect.size.y * 0.515) + 0.5
	var line_top: float = floorf(board_rect.position.y + board_rect.size.y * 0.345) + 0.5
	var line_bottom: float = floorf(board_rect.position.y + board_rect.size.y * 0.705) + 0.5
	var line_color := Color(MIST_INK_COLOR.r, MIST_INK_COLOR.g, MIST_INK_COLOR.b, 0.22 * alpha)
	canvas.draw_line(Vector2(center_x, line_top), Vector2(center_x, center_y - 13.0), line_color, 1.0)
	canvas.draw_line(Vector2(center_x, center_y + 13.0), Vector2(center_x, line_bottom), line_color, 1.0)
	for rotation_index in range(4):
		var angle: float = PI * 0.25 + float(rotation_index) * PI * 0.5
		var direction := Vector2(cos(angle), sin(angle))
		var normal := Vector2(-direction.y, direction.x)
		var petal_center := Vector2(center_x, center_y) + direction * 5.0
		var petal := PackedVector2Array([
			petal_center + direction * 4.5,
			petal_center + normal * 2.5,
			petal_center - direction * 3.0,
			petal_center - normal * 2.5,
		])
		canvas.draw_colored_polygon(
			petal,
			Color(INK_COLOR.r, INK_COLOR.g, INK_COLOR.b, 0.31 * alpha)
		)
	canvas.draw_circle(Vector2(center_x, center_y), 2.4, Color(WINNER_INK_COLOR.r, WINNER_INK_COLOR.g, WINNER_INK_COLOR.b, 0.72 * alpha))


func _draw_ink_score(
	canvas: CanvasItem,
	panel_rect: Rect2,
	value: int,
	alpha: float,
	is_leading: bool,
	center_offset: Vector2,
	digit_texture: Texture2D
) -> void:
	if digit_texture == null or _digit_atlas_layout_renderer == null:
		return
	var layout: Dictionary = build_score_number_layout(panel_rect, value, center_offset)
	var cap_height: float = float(layout.get("cap_height", 0.0))
	var draw_rects: Array = layout.get("draw_rects", [])
	var source_scale: float = resolve_brush_digit_source_scale(digit_texture)
	var body_source_rects: Array = _scale_source_rects(
		layout.get("body_source_rects", []),
		source_scale
	)
	var core_source_rects: Array = _scale_source_rects(
		layout.get("core_source_rects", []),
		source_scale
	)
	var main_color: Color = SCORE_WINNER_INK_COLOR if is_leading else SCORE_INK_COLOR
	var bleed_grow: float = maxf(0.75, cap_height * SCORE_INK_BLEED_GROW_TO_CAP)
	var bleed_color := Color(
		main_color.r,
		main_color.g,
		main_color.b,
		SCORE_INK_BLEED_ALPHA * alpha
	)
	_draw_digit_atlas_pass(canvas, digit_texture, draw_rects, body_source_rects, bleed_color, bleed_grow)
	var body_color := Color(
		main_color.r,
		main_color.g,
		main_color.b,
		SCORE_INK_BODY_ALPHA * alpha
	)
	_draw_digit_atlas_pass(canvas, digit_texture, draw_rects, body_source_rects, body_color)
	var dense_color: Color = main_color.darkened(0.18)
	dense_color.a = SCORE_INK_CORE_ALPHA * alpha
	_draw_digit_atlas_pass(canvas, digit_texture, draw_rects, core_source_rects, dense_color)


func resolve_brush_digit_texture(texture_override: Texture2D = null) -> Texture2D:
	if texture_override != null:
		return texture_override
	return ProjectResourceLoader.get_cached_texture(
		BattleCoreTexturePaths.SCOREBOARD_OVERLAY_HWANGYEOK_DIGITS_TEXTURE_PATH
	)


func resolve_brush_digit_source_scale(texture: Texture2D) -> float:
	if texture == null or texture.get_width() <= 0:
		return 1.0
	return maxf(1.0, float(texture.get_width()) / SCORE_ATLAS_BASE_WIDTH)


func _scale_source_rects(source_rects: Array, source_scale: float) -> Array:
	if is_equal_approx(source_scale, 1.0):
		return source_rects
	var scaled_rects: Array[Rect2] = []
	for source_value in source_rects:
		var source_rect: Rect2 = source_value as Rect2
		scaled_rects.append(Rect2(source_rect.position * source_scale, source_rect.size * source_scale))
	return scaled_rects


func build_score_number_layout(
	panel_rect: Rect2,
	value: int,
	center_offset: Vector2 = Vector2.ZERO
) -> Dictionary:
	if _digit_atlas_layout_renderer == null:
		return {}
	var content_size: Vector2 = panel_rect.size * SCORE_PANEL_CONTENT_SCALE
	var content_panel_rect := Rect2(
		panel_rect.get_center() - content_size * 0.5,
		content_size
	)
	var reference_cap_height: float = (
		content_panel_rect.size.y
		* ScoreboardTopMiniDigitAtlasRenderer.DIGIT_CAP_TO_PANEL_HEIGHT
	)
	var optical_offset: Vector2 = resolve_score_optical_offset(value, reference_cap_height)
	return _digit_atlas_layout_renderer.build_number_layout(
		content_panel_rect,
		value,
		center_offset + optical_offset
	)


func _draw_digit_atlas_pass(
	canvas: CanvasItem,
	digit_texture: Texture2D,
	draw_rects: Array,
	source_rects: Array,
	color: Color,
	grow: float = 0.0
) -> void:
	for digit_index in range(mini(draw_rects.size(), source_rects.size())):
		var destination_rect: Rect2 = draw_rects[digit_index]
		if grow > 0.0:
			destination_rect = destination_rect.grow(grow)
		canvas.draw_texture_rect_region(
			digit_texture,
			destination_rect,
			source_rects[digit_index],
			color,
			false,
			true
		)


func resolve_score_optical_offset(value: int, cap_height: float) -> Vector2:
	var reference_offset: Vector2 = SCORE_OPTICAL_OFFSETS_AT_REFERENCE.get(value, Vector2.ZERO)
	return reference_offset * (cap_height / SCORE_OPTICAL_REFERENCE_SIZE)


func _draw_victory_seal(canvas: Node2D, rect: Rect2, alpha: float, match_finished: bool) -> void:
	var hierarchy_alpha: float = alpha * (FINAL_SCORE_SEAL_ALPHA_SCALE if match_finished else 1.0)
	var size_scale: float = FINAL_SCORE_SEAL_SIZE_SCALE if match_finished else 1.0
	var seal_size: float = clampf(rect.size.y * 0.155, 21.0, 27.0) * size_scale
	var seal_rect := Rect2(
		Vector2(rect.end.x - seal_size - 13.0, rect.position.y + 12.0),
		Vector2.ONE * seal_size
	)
	_draw_stamp_ink_layers(canvas, seal_rect, hierarchy_alpha)
	_draw_stamp_broken_border(canvas, seal_rect.grow(-2.2), hierarchy_alpha)
	_draw_stamp_flecks(canvas, seal_rect, hierarchy_alpha)
	var font: Font = SCOREBOARD_FONT if SCOREBOARD_FONT != null else ThemeDB.fallback_font
	if font == null:
		return
	var seal_text: String = "승" if match_finished else "득"
	var font_size: int = int(clampf(roundf(seal_size * 0.68), 14.0, 18.0))
	var text_size := font.get_string_size(seal_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var baseline := Vector2(
		seal_rect.get_center().x - text_size.x * 0.5,
		seal_rect.get_center().y + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	)
	canvas.draw_string(
		font,
		baseline,
		seal_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size,
		Color(STAMP_PAPER_COLOR.r, STAMP_PAPER_COLOR.g, STAMP_PAPER_COLOR.b, hierarchy_alpha)
	)


func _draw_stamp_ink_layers(canvas: Node2D, rect: Rect2, alpha: float) -> void:
	canvas.draw_colored_polygon(
		_build_stamp_polygon(rect.grow(1.4), true),
		Color(WINNER_INK_COLOR.r, WINNER_INK_COLOR.g, WINNER_INK_COLOR.b, 0.11 * alpha)
	)
	canvas.draw_colored_polygon(
		_build_stamp_polygon(rect, false),
		Color(WINNER_INK_COLOR.r, WINNER_INK_COLOR.g, WINNER_INK_COLOR.b, 0.70 * alpha)
	)
	var dense_patch := PackedVector2Array([
		rect.position + Vector2(rect.size.x * 0.08, rect.size.y * 0.10),
		rect.position + Vector2(rect.size.x * 0.44, rect.size.y * 0.06),
		rect.position + Vector2(rect.size.x * 0.39, rect.size.y * 0.94),
		rect.position + Vector2(rect.size.x * 0.05, rect.size.y * 0.84),
	])
	canvas.draw_colored_polygon(
		dense_patch,
		Color(WINNER_INK_COLOR.r * 0.80, WINNER_INK_COLOR.g * 0.80, WINNER_INK_COLOR.b * 0.80, 0.10 * alpha)
	)


func _build_stamp_polygon(rect: Rect2, bleed_layer: bool) -> PackedVector2Array:
	var p: Vector2 = rect.position
	var w: float = rect.size.x
	var h: float = rect.size.y
	var jitter: float = 0.55 if bleed_layer else 0.35
	return PackedVector2Array([
		p + Vector2(0.8, 0.5 + jitter),
		p + Vector2(w * 0.34, 0.1),
		p + Vector2(w * 0.70, 0.7),
		p + Vector2(w - 0.4, 1.0),
		p + Vector2(w - 0.1, h * 0.38),
		p + Vector2(w - 0.7, h * 0.74),
		p + Vector2(w - 1.1, h - 0.3),
		p + Vector2(w * 0.65, h - 0.7),
		p + Vector2(w * 0.28, h - 0.1),
		p + Vector2(0.4, h - 0.9),
		p + Vector2(0.7, h * 0.64),
		p + Vector2(0.1, h * 0.27),
	])


func _draw_stamp_broken_border(canvas: Node2D, rect: Rect2, alpha: float) -> void:
	var color := Color(STAMP_PAPER_COLOR.r, STAMP_PAPER_COLOR.g, STAMP_PAPER_COLOR.b, 0.50 * alpha)
	var x0: float = rect.position.x
	var x1: float = rect.end.x
	var y0: float = rect.position.y
	var y1: float = rect.end.y
	var mx: float = rect.get_center().x
	var my: float = rect.get_center().y
	canvas.draw_line(Vector2(x0, y0 + 0.5), Vector2(mx - 1.5, y0), color, 1.0)
	canvas.draw_line(Vector2(mx + 0.8, y0 + 0.4), Vector2(x1, y0 + 0.7), color, 1.0)
	canvas.draw_line(Vector2(x1 - 0.2, y0), Vector2(x1, my - 1.0), color, 1.0)
	canvas.draw_line(Vector2(x1 - 0.5, my + 1.8), Vector2(x1 - 0.3, y1), color, 1.0)
	canvas.draw_line(Vector2(x1, y1 - 0.3), Vector2(mx + 1.2, y1), color, 1.0)
	canvas.draw_line(Vector2(mx - 1.5, y1 - 0.4), Vector2(x0, y1 - 0.2), color, 1.0)
	canvas.draw_line(Vector2(x0 + 0.4, y1), Vector2(x0, my + 1.4), color, 1.0)
	canvas.draw_line(Vector2(x0 + 0.2, my - 1.3), Vector2(x0 + 0.5, y0), color, 1.0)


func _draw_stamp_flecks(canvas: Node2D, rect: Rect2, alpha: float) -> void:
	var flecks: Array[Vector3] = [
		Vector3(0.18, 0.24, 0.55),
		Vector3(0.78, 0.18, 0.42),
		Vector3(0.14, 0.68, 0.36),
		Vector3(0.72, 0.78, 0.58),
		Vector3(0.50, 0.42, 0.30),
	]
	for fleck in flecks:
		canvas.draw_circle(
			rect.position + Vector2(fleck.x * rect.size.x, fleck.y * rect.size.y),
			fleck.z,
			Color(STAMP_PAPER_COLOR.r, STAMP_PAPER_COLOR.g, STAMP_PAPER_COLOR.b, 0.22 * alpha)
		)


func _snap_to_half_pixel(point: Vector2) -> Vector2:
	return Vector2(floorf(point.x) + 0.5, floorf(point.y) + 0.5)


func _smoothstep01(value: float) -> float:
	var t: float = clampf(value, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _mirror_points(points: PackedVector2Array, center_x: float) -> PackedVector2Array:
	var mirrored := PackedVector2Array()
	for point in points:
		mirrored.append(Vector2(center_x - (point.x - center_x), point.y))
	return mirrored

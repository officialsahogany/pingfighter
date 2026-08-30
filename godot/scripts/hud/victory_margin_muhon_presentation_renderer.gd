extends RefCounted

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const CommonStarpointVisualHost := preload(
	"res://scripts/effects/common_starpoint_visual_host.gd"
)

const SCORE_INK := Color(0.96, 0.91, 0.76, 1.0)
const MINUS_FIRE := Color(1.0, 0.36, 0.10, 1.0)
const REWARD_GOLD := Color(1.0, 0.82, 0.34, 1.0)

var _last_lod_trace := "full"
var _last_lod_reason := "none"


func draw_overlay(
	canvas: CanvasItem,
	presentation_state: Object,
	gameplay_width: float,
	gameplay_height: float,
	draw_context: Dictionary = {}
) -> void:
	if canvas == null or presentation_state == null:
		return
	var static_lod := false
	_last_lod_reason = "none"
	if bool(draw_context.get("pillar_hud_static_lod", false)):
		static_lod = true
		_last_lod_reason = "static_hud"
	elif BattleRenderQuality.is_fps_cap_lod_active():
		static_lod = true
		_last_lod_reason = "fps_cap"
	elif BattleRenderQuality.is_high_refresh_lod_active():
		static_lod = true
		_last_lod_reason = "high_refresh"
	_last_lod_trace = "reduced-visible" if static_lod else "full"
	var center := Vector2(gameplay_width * 0.5, gameplay_height * 0.5 + 28.0)
	var veil_rect := Rect2(center - Vector2(294.0, 86.0), Vector2(588.0, 172.0))
	canvas.draw_rect(veil_rect, Color(0.015, 0.02, 0.055, 0.94))
	canvas.draw_rect(veil_rect, Color(0.68, 0.25, 0.08, 0.54), false, 2.0)
	var phase := str(presentation_state.get_phase())
	var progress := float(presentation_state.get_phase_progress())
	match phase:
		"minus_reveal":
			_draw_equation(canvas, presentation_state, center, 1.0, progress)
		"score_burn":
			_draw_equation(canvas, presentation_state, center, 1.0 - progress, 1.0)
			_draw_burn(canvas, center, progress, static_lod)
		"breath":
			_draw_breath(canvas, center, progress)
		_:
			_draw_reward(canvas, presentation_state, center, progress, static_lod)


func get_last_lod_trace() -> String:
	return _last_lod_trace


func get_last_lod_reason() -> String:
	return _last_lod_reason


func _draw_equation(
	canvas: CanvasItem,
	presentation_state: Object,
	center: Vector2,
	alpha: float,
	minus_alpha: float
) -> void:
	var safe_alpha := clampf(alpha, 0.0, 1.0)
	_draw_centered_text(
		canvas,
		center + Vector2(-106.0, 8.0),
		str(presentation_state.get_player_points()),
		64,
		Color(SCORE_INK.r, SCORE_INK.g, SCORE_INK.b, safe_alpha)
	)
	_draw_centered_text(
		canvas,
		center + Vector2(-50.0, 6.0),
		"−",
		58,
		Color(MINUS_FIRE.r, MINUS_FIRE.g, MINUS_FIRE.b, safe_alpha * minus_alpha)
	)
	_draw_centered_text(
		canvas,
		center + Vector2(8.0, 8.0),
		str(presentation_state.get_boss_points()),
		64,
		Color(SCORE_INK.r, SCORE_INK.g, SCORE_INK.b, safe_alpha)
	)
	_draw_centered_text(canvas, center + Vector2(67.0, 6.0), "=", 48, Color(0.78, 0.62, 0.32, safe_alpha))
	_draw_centered_text(
		canvas,
		center + Vector2(126.0, 8.0),
		str(presentation_state.get_reward_amount()),
		64,
		Color(REWARD_GOLD.r, REWARD_GOLD.g, REWARD_GOLD.b, safe_alpha)
	)


func _draw_burn(canvas: CanvasItem, center: Vector2, progress: float, static_lod: bool) -> void:
	var count := 6 if static_lod else 14
	for ember_index in range(count):
		var lane := float(ember_index) / float(maxi(1, count - 1))
		var seed_phase := lane * TAU * 2.37
		var x := lerpf(center.x - 154.0, center.x + 154.0, lane)
		var y := center.y + 28.0 - progress * (52.0 + 22.0 * sin(seed_phase))
		var radius := lerpf(5.5, 1.5, progress) * (0.75 + 0.25 * cos(seed_phase))
		canvas.draw_circle(
			Vector2(x + sin(seed_phase + progress * 5.0) * 8.0, y),
			maxf(1.0, radius),
			Color(1.0, 0.24 + lane * 0.24, 0.035, 0.82 * (1.0 - progress))
		)


func _draw_breath(canvas: CanvasItem, center: Vector2, progress: float) -> void:
	var radius := lerpf(24.0, 78.0, progress)
	canvas.draw_arc(center, radius, 0.0, TAU, 48, Color(0.82, 0.23, 0.08, 0.22 * (1.0 - progress)), 3.0, true)


func _draw_reward(
	canvas: CanvasItem,
	presentation_state: Object,
	center: Vector2,
	progress: float,
	static_lod: bool
) -> void:
	var eased := 1.0 - pow(1.0 - clampf(progress, 0.0, 1.0), 3.0)
	var icon_center := center + Vector2(0.0, -18.0)
	var ring_radius := lerpf(24.0, 66.0, eased)
	var ring_count := 1 if static_lod else 3
	for ring_index in range(ring_count):
		var offset := float(ring_index) * 8.0
		canvas.draw_arc(
			icon_center,
			ring_radius + offset,
			-progress * 1.8 - float(ring_index) * 0.4,
			TAU - progress * 1.8 - float(ring_index) * 0.4,
			64,
			Color(1.0, 0.46, 0.08, (0.68 - float(ring_index) * 0.16) * eased),
			3.0,
			true
		)
	CommonStarpointVisualHost.draw_muhon_fallback(
		canvas,
		icon_center,
		lerpf(10.0, 23.0, eased),
		eased,
		1.0,
		false,
		float(presentation_state.get_elapsed()) * 5.0
	)
	_draw_centered_text(
		canvas,
		icon_center + Vector2(0.0, 7.0),
		"+%d" % int(presentation_state.get_reward_amount()),
		22,
		Color(1.0, 0.96, 0.78, eased)
	)
	_draw_centered_text(
		canvas,
		center + Vector2(0.0, 50.0),
		"무혼 획득!",
		31,
		Color(REWARD_GOLD.r, REWARD_GOLD.g, REWARD_GOLD.b, eased)
	)


func _draw_centered_text(
	canvas: CanvasItem,
	center: Vector2,
	text: String,
	font_size: int,
	color: Color
) -> void:
	var font := ThemeDB.fallback_font
	if font == null:
		return
	var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	canvas.draw_string(
		font,
		Vector2(center.x - size.x * 0.5, center.y + size.y * 0.35),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size,
		color
	)

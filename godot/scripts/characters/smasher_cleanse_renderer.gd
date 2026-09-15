extends RefCounted

const SustainedGauge := preload("res://scripts/hud/sustained_timer_gauge_drawer.gd")

const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const ImpactShockwaveTextureCache := preload("res://scripts/effects/impact_shockwave_texture_cache.gd")

const MAX_RENDERED_CAST_PARTICLES := 24
const TIMER_BAR_SIZE := SustainedGauge.Stack.TIMER_BAR_SIZE
const TIMER_BAR_MARGIN := SustainedGauge.Stack.TIMER_BAR_MARGIN
const TIMER_STACK_SPACING := SustainedGauge.Stack.TIMER_STACK_SPACING
const TIMER_STACK_KEY := "cleanse_immunity"
const TIMER_STACK_INDEX := 0

var _prewarm_assets_step_index := 0


func prewarm_step() -> bool:
	if _prewarm_assets_step_index == 0:
		if not bool(ImpactFlareTextureCache.prewarm_step()):
			return false
		_prewarm_assets_step_index = 1
	if _prewarm_assets_step_index == 1:
		if not bool(ImpactShockwaveTextureCache.prewarm_step()):
			return false
		_prewarm_assets_step_index = 0
		return true
	_prewarm_assets_step_index = 0
	return true


var field_width := 760.0


func draw(
	canvas: CanvasItem,
	shake_offset: Vector2,
	timer_stack: Object,
	visual_time_msec: float,
	active: bool,
	cast_timer_frames: float,
	immunity_timer_frames: float,
	immunity_total_frames: float,
	shield_transition_timer_frames: float,
	shield_transition_frames: float,
	last_player_pos: Vector2,
	last_player_size: Vector2,
	center: Vector2,
	flash_alpha: float,
	wave_rings: Array[Dictionary],
	particles: Array[Dictionary]
) -> void:
	if canvas == null:
		return
	_draw_cast_effect(
		canvas,
		shake_offset,
		active,
		cast_timer_frames,
		center,
		flash_alpha,
		wave_rings,
		particles
	)
	_draw_immunity_shield(
		canvas,
		shake_offset,
		visual_time_msec,
		active,
		immunity_timer_frames,
		immunity_total_frames,
		shield_transition_timer_frames,
		shield_transition_frames,
		last_player_pos,
		last_player_size
	)
	_draw_immunity_timer(
		canvas,
		timer_stack,
		visual_time_msec,
		immunity_timer_frames,
		immunity_total_frames
	)


func get_shield_projection_for_tests(
	visual_time_msec: float,
	immunity_timer_frames: float,
	immunity_total_frames: float,
	shield_transition_timer_frames: float,
	shield_transition_frames: float
) -> Vector4:
	var alpha_multiplier: float
	var shield_radius: float
	if shield_transition_timer_frames > 0.0:
		var transition_progress: float = shield_transition_timer_frames / max(1.0, shield_transition_frames)
		var eased: float = 1.0 - pow(1.0 - transition_progress, 2.0)
		shield_radius = lerp(100.0, 150.0, eased)
		alpha_multiplier = (1.0 - transition_progress) * 0.8 + 0.2
	else:
		shield_radius = 100.0
		alpha_multiplier = min(1.0, immunity_timer_frames / max(1.0, immunity_total_frames))
	var pulse: float = 0.85 + 0.15 * sin(visual_time_msec * 0.012)
	var base_alpha: float = clamp(0.86 * alpha_multiplier * pulse, 0.0, 0.86)
	var color_shift: float = sin(visual_time_msec * 0.003)
	return Vector4(shield_radius, base_alpha, pulse, color_shift)


func _draw_cast_effect(
	canvas: CanvasItem,
	shake_offset: Vector2,
	active: bool,
	cast_timer_frames: float,
	center: Vector2,
	flash_alpha: float,
	wave_rings: Array[Dictionary],
	particles: Array[Dictionary]
) -> void:
	if not active:
		return
	if flash_alpha > 0.01:
		canvas.draw_rect(
			Rect2(Vector2.ZERO, Vector2(field_width, 750.0)),
			Color(200.0 / 255.0, 220.0 / 255.0, 1.0, min(0.40, flash_alpha * 0.18))
		)
	for ring in wave_rings:
		if not bool(ring.get("started", false)) or float(ring.get("alpha", 0.0)) <= 0.0:
			continue
		var radius: float = float(ring.get("radius", 10.0))
		var alpha: float = float(ring.get("alpha", 0.0))
		ImpactShockwaveTextureCache.draw_full_ring(
			canvas,
			center + shake_offset,
			radius + 5.0,
			Color(100.0 / 255.0, 200.0 / 255.0, 1.0),
			alpha * 0.26
		)
		ImpactShockwaveTextureCache.draw_full_ring(
			canvas,
			center + shake_offset,
			radius,
			Color(220.0 / 255.0, 240.0 / 255.0, 1.0),
			alpha * 0.56
		)
	var particle_start: int = max(0, particles.size() - MAX_RENDERED_CAST_PARTICLES)
	for index in range(particle_start, particles.size()):
		var particle: Dictionary = particles[index]
		var alpha: float = clamp(float(particle.get("alpha", 0.0)), 0.0, 1.0)
		if alpha <= 0.0:
			continue
		var hue: float = float(particle.get("hue", 0.0))
		var color := Color((100.0 + 155.0 * hue) / 255.0, (200.0 - 100.0 * hue) / 255.0, 1.0)
		var pos: Vector2 = _as_vector2(particle.get("pos", center), center) + shake_offset
		var size: float = max(1.0, float(particle.get("size", 3.0)))
		ImpactFlareTextureCache.draw_sparkle(canvas, pos, size * 1.55, color, alpha * 0.62)
	if cast_timer_frames <= 10.0 and cast_timer_frames > 0.0:
		var shrink_progress: float = 1.0 - cast_timer_frames / 10.0
		var shrink_radius: float = 150.0 - 90.0 * shrink_progress
		var shrink_alpha: float = (100.0 + 155.0 * shrink_progress) / 255.0
		ImpactShockwaveTextureCache.draw_full_ring(
			canvas,
			center + shake_offset,
			shrink_radius,
			Color(180.0 / 255.0, 230.0 / 255.0, 1.0),
			max(0.0, shrink_alpha * 0.50)
		)


func _draw_immunity_shield(
	canvas: CanvasItem,
	shake_offset: Vector2,
	visual_time_msec: float,
	active: bool,
	immunity_timer_frames: float,
	immunity_total_frames: float,
	shield_transition_timer_frames: float,
	shield_transition_frames: float,
	last_player_pos: Vector2,
	last_player_size: Vector2
) -> void:
	if immunity_timer_frames <= 0.0 or active:
		return
	var shield_center: Vector2 = last_player_pos + last_player_size * 0.5 + shake_offset
	var projection := get_shield_projection_for_tests(
		visual_time_msec,
		immunity_timer_frames,
		immunity_total_frames,
		shield_transition_timer_frames,
		shield_transition_frames
	)
	var shield_radius: float = projection.x
	var base_alpha: float = projection.y
	var color_shift: float = projection.w
	ImpactFlareTextureCache.draw_glow(
		canvas,
		shield_center,
		shield_radius + 20.0,
		Color((80.0 + 60.0 * max(0.0, color_shift)) / 255.0, (180.0 - 40.0 * abs(color_shift)) / 255.0, 1.0),
		base_alpha * 0.22
	)
	for i in range(2):
		var ring_alpha: float = max(0.0, base_alpha * (0.90 - float(i) * 0.25))
		var phase: float = visual_time_msec * 0.008 + float(i) * 1.2
		ImpactShockwaveTextureCache.draw_full_ring(
			canvas,
			shield_center,
			shield_radius + float(i) * 4.0,
			Color((100.0 + 80.0 * sin(phase)) / 255.0, (200.0 + 40.0 * sin(phase + 1.5)) / 255.0, 1.0),
			ring_alpha * 0.54
		)
	ImpactFlareTextureCache.draw_glow(canvas, shield_center, shield_radius - 4.0, Color(130.0 / 255.0, 210.0 / 255.0, 1.0), base_alpha * 0.08)
	for arc_i in range(3):
		var angle: float = fmod(visual_time_msec * 0.006 + float(arc_i) * (TAU / 3.0), TAU)
		var p0: Vector2 = shield_center + Vector2(cos(angle), sin(angle)) * shield_radius * 0.80
		var p1: Vector2 = shield_center + Vector2(cos(angle + 0.4), sin(angle + 0.4)) * shield_radius * 0.85
		var arc_alpha: float = base_alpha * (0.5 + 0.3 * sin(visual_time_msec * 0.02 + float(arc_i)))
		canvas.draw_line(
			p0,
			p1,
			Color((150.0 + 105.0 * sin(visual_time_msec * 0.015 + float(arc_i))) / 255.0, (220.0 + 35.0 * sin(visual_time_msec * 0.02 + float(arc_i))) / 255.0, 1.0, arc_alpha),
			2.0,
			true
		)
	ImpactFlareTextureCache.draw_glow(canvas, shield_center + Vector2(0.0, -shield_radius * 0.40), shield_radius * 0.5, Color(220.0 / 255.0, 245.0 / 255.0, 1.0), base_alpha * 0.22)


func _draw_immunity_timer(
	canvas: CanvasItem,
	timer_stack: Object,
	_visual_time_msec: float,
	immunity_timer_frames: float,
	immunity_total_frames: float
) -> void:
	if immunity_timer_frames <= 0.0:
		return
	var ratio := clampf(immunity_timer_frames / maxf(1.0, immunity_total_frames), 0.0, 1.0)
	var row := _claim_timer_stack_index(timer_stack, TIMER_STACK_KEY, TIMER_STACK_INDEX)
	SustainedGauge.draw(canvas, row, ratio, _draw_timer_icon, "",
		&"cyan", SustainedGauge.is_reduced_lod(), &"cleanse_immunity")


func _draw_timer_icon(canvas: CanvasItem, center: Vector2, size: float) -> int:
	canvas.draw_line(center + Vector2(0.0, -size * 0.275), center + Vector2(0.0, size * 0.275), Color.WHITE, 2.0, true)
	canvas.draw_line(center + Vector2(-size * 0.275, 0.0), center + Vector2(size * 0.275, 0.0), Color.WHITE, 2.0, true)
	return 2


func _get_timer_bar_position(stack_index: int) -> Vector2:
	return SustainedGauge.get_timer_bar_position(stack_index)


func _claim_timer_stack_index(timer_stack: Object, key: String, fallback_index: int) -> int:
	return SustainedGauge.claim_stack_index(timer_stack, key, fallback_index)


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback

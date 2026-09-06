extends RefCounted

const SustainedGauge := preload("res://scripts/hud/sustained_timer_gauge_drawer.gd")


const ViperSkillVisibilityQuery := preload("res://scripts/characters/viper_skill_visibility_query.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

var _visibility_query := ViperSkillVisibilityQuery.new()


func draw_ignition_aura_runtime_timer_gauge(
	canvas: CanvasItem,
	timer_stack: Object,
	runtime: Object,
	bar_size: Vector2,
	margin: Vector2,
	stack_spacing: float,
	stack_key: String
) -> void:
	if not runtime.ignition_active:
		return
	draw_ignition_aura_timer_gauge(
		canvas,
		timer_stack,
		_visibility_query.get_ignition_aura_ratio(runtime),
		runtime.ignition_remaining_frames,
		bar_size,
		margin,
		stack_spacing,
		stack_key
	)


func draw_ignition_aura_timer_gauge(
	canvas: CanvasItem,
	timer_stack: Object,
	ratio: float,
	remaining_frames: float,
	_bar_size: Vector2,
	_margin: Vector2,
	_stack_spacing: float,
	stack_key: String
) -> void:
	if canvas == null:
		return
	var row := claim_timer_stack_index(timer_stack, stack_key)
	var label := "%s %.1f" % [LanguageSettings.translate_text("염화개맥"), maxf(0.0, remaining_frames / 60.0)]
	SustainedGauge.draw(canvas, row, ratio, _draw_ignition_icon, label,
		&"red", SustainedGauge.is_reduced_lod(), &"ignition_aura")


func draw_dual_glitch_runtime_timer_gauge(
	canvas: CanvasItem,
	timer_stack: Object,
	runtime: Object,
	bar_size: Vector2,
	margin: Vector2,
	stack_spacing: float,
	stack_key: String
) -> void:
	if runtime.dual_glitch_state not in ["startup", "spawn", "active"]:
		return
	var total_frames: float = max(1.0, runtime.dual_glitch_active_total_frames)
	var remaining_frames: float = _visibility_query.get_dual_glitch_remaining_frames(runtime)
	var ratio: float = clamp(remaining_frames / total_frames, 0.0, 1.0)
	var remaining_seconds: float = remaining_frames / 60.0
	draw_dual_glitch_timer_gauge(
		canvas,
		timer_stack,
		ratio,
		remaining_seconds,
		remaining_seconds <= 3.0 and runtime.dual_glitch_state == "active",
		bar_size,
		margin,
		stack_spacing,
		stack_key
	)


func draw_dual_glitch_timer_gauge(
	canvas: CanvasItem,
	timer_stack: Object,
	ratio: float,
	remaining_seconds: float,
	is_warning: bool,
	_bar_size: Vector2,
	_margin: Vector2,
	_stack_spacing: float,
	stack_key: String
) -> void:
	if canvas == null:
		return
	var row := claim_timer_stack_index(timer_stack, stack_key)
	var label := "%s %.1f" % [LanguageSettings.translate_text("쌍영분신"), maxf(0.0, remaining_seconds)]
	SustainedGauge.draw(canvas, row, ratio, _draw_dual_icon, label,
		&"pink" if is_warning else &"cyan", SustainedGauge.is_reduced_lod(), &"dual_glitch")


func get_timer_bar_position(stack_index: int, _bar_size: Vector2, _margin: Vector2, _stack_spacing: float) -> Vector2:
	return SustainedGauge.get_timer_bar_position(stack_index)


func claim_timer_stack_index(timer_stack: Object, stack_key: String) -> int:
	return SustainedGauge.claim_stack_index(timer_stack, stack_key)


func _draw_ignition_icon(canvas: CanvasItem, center: Vector2, size: float) -> int:
	canvas.draw_circle(center, size * 0.45, Color(1.0, 0.28, 0.08, 0.68))
	canvas.draw_circle(center + Vector2(0.0, -2.0), size * 0.25, Color(1.0, 0.86, 0.30, 0.70))
	return 2


func _draw_dual_icon(canvas: CanvasItem, center: Vector2, size: float) -> int:
	canvas.draw_circle(center + Vector2(-size * 0.15, 0.0), size * 0.32, Color(0.24, 0.96, 1.0, 0.58))
	canvas.draw_circle(center + Vector2(size * 0.15, 0.0), size * 0.32, Color(0.82, 0.22, 1.0, 0.58))
	return 2

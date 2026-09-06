extends RefCounted

const SustainedGauge := preload("res://scripts/hud/sustained_timer_gauge_drawer.gd")

const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const BAR_BG := Color(0.08, 0.02, 0.03, 0.95)
const BAR_FRAME := Color(0.58, 0.06, 0.10, 0.92)
const BAR_FRAME_LIGHT := Color(1.0, 0.36, 0.42, 0.82)
const BAR_FILL := Color(0.92, 0.08, 0.14, 0.98)
const BAR_FILL_LIGHT := Color(1.0, 0.54, 0.58, 0.98)
const SEED_GOLD := Color(0.96, 0.82, 0.28, 0.88)


func draw_transform_timer_gauge(
	canvas: CanvasItem,
	timer_stack: Object,
	context: Dictionary,
	_bar_size: Vector2,
	_margin: Vector2,
	_stack_spacing: float,
	stack_key: String
) -> void:
	if canvas == null or not bool(context.get("transformed", false)):
		return
	var total_sec := maxf(0.001, float(context.get("transform_duration_sec", 60.0)))
	var remaining_sec := clampf(float(context.get("transform_timer_sec", 0.0)), 0.0, total_sec)
	var row := _claim_timer_stack_index(timer_stack, stack_key)
	var label := "%s %.1f" % [LanguageSettings.translate_text("뿔딸기"), remaining_sec]
	SustainedGauge.draw(canvas, row, remaining_sec / total_sec, _draw_timer_icon, label,
		&"red", SustainedGauge.is_reduced_lod(), &"horn_strawberry_mask")


func _draw_timer_icon(canvas: CanvasItem, center: Vector2, size: float) -> int:
	var scale_factor := size / 36.0
	canvas.draw_circle(center + Vector2(0.0, 1.0) * scale_factor, 8.5 * scale_factor, Color(0.90, 0.07, 0.12, 0.88))
	canvas.draw_circle(center + Vector2(-2.8, -1.8) * scale_factor, 3.0 * scale_factor, Color(1.0, 0.58, 0.60, 0.62))
	for side in [-1, 1]:
		var base := center + Vector2(float(side) * 4.5, -7.0) * scale_factor
		var tip := center + Vector2(float(side) * 9.0, -16.0) * scale_factor
		canvas.draw_line(base, tip, Color(0.15, 0.64, 0.13, 0.92), 3.0 * scale_factor)
		canvas.draw_circle(tip, 2.8 * scale_factor, Color(0.48, 0.88, 0.32, 0.92))
	for offset in [Vector2(-2.0, 1.0), Vector2(2.8, -0.8), Vector2(0.8, 3.6)]:
		canvas.draw_circle(center + offset * scale_factor, 1.2 * scale_factor, SEED_GOLD)
	return 9


func _claim_timer_stack_index(timer_stack: Object, key: String) -> int:
	return SustainedGauge.claim_stack_index(timer_stack, key)


func _get_timer_bar_position(stack_index: int, _bar_size: Vector2, _margin: Vector2, _stack_spacing: float) -> Vector2:
	return SustainedGauge.get_timer_bar_position(stack_index)

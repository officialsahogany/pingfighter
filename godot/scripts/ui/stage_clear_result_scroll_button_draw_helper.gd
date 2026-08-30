extends RefCounted

const StageClearResultInteractionState := preload("res://scripts/ui/stage_clear_result_interaction_state.gd")
const StageClearResultShapeHelper := preload("res://scripts/ui/stage_clear_result_shape_helper.gd")
const StageClearResultTextLayoutHelper := preload("res://scripts/ui/stage_clear_result_text_layout_helper.gd")


static func draw_scroll_buttons(
	canvas: CanvasItem,
	font: Font,
	rect: Rect2,
	scale: float,
	alpha: float,
	scroll_phase: String,
	hovered_button: String,
	next_label: String,
	plaza_label: String,
	exit_label: String,
	plaza_disabled: bool = false
) -> Dictionary:
	var button_layout: Dictionary = StageClearResultInteractionState.get_scroll_button_layout(rect, scale)
	if canvas == null or font == null:
		return button_layout
	var next_rect: Rect2 = button_layout.get("next_stage_rect", Rect2())
	var plaza_rect: Rect2 = button_layout.get("plaza_rect", Rect2())
	var exit_rect: Rect2 = button_layout.get("exit_rect", Rect2())
	var clickable: bool = scroll_phase == "visible"

	var next_hovered: bool = clickable and hovered_button == StageClearResultInteractionState.BUTTON_NEXT_STAGE
	_draw_scroll_button(canvas, font, next_rect, next_label, scale, alpha, next_hovered, true, false)

	var plaza_hovered: bool = clickable and hovered_button == StageClearResultInteractionState.BUTTON_PLAZA
	_draw_scroll_button(canvas, font, plaza_rect, plaza_label, scale, alpha, plaza_hovered and not plaza_disabled, false, plaza_disabled)

	var exit_hovered: bool = clickable and hovered_button == StageClearResultInteractionState.BUTTON_EXIT
	_draw_scroll_button(canvas, font, exit_rect, exit_label, scale, alpha, exit_hovered, false, false)
	return button_layout


static func _draw_scroll_button(
	canvas: CanvasItem,
	font: Font,
	rect: Rect2,
	label: String,
	scale: float,
	alpha: float,
	hovered: bool,
	emphasized: bool,
	disabled: bool
) -> void:
	var material_alpha: float = alpha * (0.92 if disabled else 1.0)
	var outer_fill := Color(0.12, 0.065, 0.028, 0.96 * material_alpha)
	var outer_border := Color(0.62, 0.41, 0.16, 0.92 * material_alpha)
	var inner_fill := Color(0.20, 0.115, 0.05, 0.96 * material_alpha)
	var inner_border := Color(0.42, 0.25, 0.09, 0.92 * material_alpha)
	var text_color := Color(0.94, 0.84, 0.65, material_alpha)
	if emphasized:
		inner_fill = Color(0.52, 0.07, 0.04, 0.96 * material_alpha)
		inner_border = Color(0.90, 0.64, 0.24, 0.96 * material_alpha)
		text_color = Color(1.0, 0.92, 0.72, material_alpha)
	if hovered:
		inner_fill = inner_fill.lerp(Color(0.72, 0.24, 0.08, material_alpha), 0.28)
		outer_border = Color(1.0, 0.78, 0.34, material_alpha)
		text_color = Color(1.0, 0.96, 0.82, material_alpha)
	var shadow_rect := Rect2(rect.position + Vector2(0.0, 4.0 * scale), rect.size)
	StageClearResultShapeHelper.draw_panel(
		canvas,
		shadow_rect,
		Color(0.025, 0.012, 0.004, 0.42 * material_alpha),
		Color.TRANSPARENT,
		0.0,
		5.0 * scale
	)
	StageClearResultShapeHelper.draw_panel(canvas, rect, outer_fill, outer_border, max(1.5, 2.2 * scale), 5.0 * scale)
	var inner_rect: Rect2 = rect.grow(-5.0 * scale)
	StageClearResultShapeHelper.draw_panel(canvas, inner_rect, inner_fill, inner_border, max(1.0, 1.2 * scale), 2.0 * scale)
	canvas.draw_line(
		Vector2(inner_rect.position.x + 8.0 * scale, inner_rect.position.y + 5.0 * scale),
		Vector2(inner_rect.end.x - 8.0 * scale, inner_rect.position.y + 5.0 * scale),
		Color(0.94, 0.72, 0.34, 0.18 * material_alpha),
		max(0.8, 0.8 * scale)
	)
	canvas.draw_line(
		Vector2(inner_rect.position.x + 10.0 * scale, inner_rect.end.y - 5.0 * scale),
		Vector2(inner_rect.end.x - 10.0 * scale, inner_rect.end.y - 5.0 * scale),
		Color(0.045, 0.02, 0.008, 0.34 * material_alpha),
		max(0.8, 0.8 * scale)
	)
	var cap_radius: float = max(1.5, 3.0 * scale)
	var cap_color := Color(0.82, 0.59, 0.24, 0.88 * material_alpha)
	canvas.draw_circle(Vector2(rect.position.x + 12.0 * scale, rect.get_center().y), cap_radius, cap_color)
	canvas.draw_circle(Vector2(rect.end.x - 12.0 * scale, rect.get_center().y), cap_radius, cap_color)
	StageClearResultTextLayoutHelper.draw_centered_text(
		canvas,
		font,
		label,
		inner_rect,
		int(round((26.0 if emphasized else 24.0) * scale)),
		text_color,
		0.48
	)

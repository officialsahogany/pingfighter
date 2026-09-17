extends RefCounted

# Routes hovered offered Chosik cards to the existing skill-orb tooltip owner supplied by the view model. No mutable presentation state.



func _draw_hovered_tower_chosik_tooltip(
	canvas: CanvasItem,
	view_model: Dictionary,
	view_size: Vector2,
	mouse_pos: Vector2
) -> void:
	var tooltip_context := _get_dict(view_model.get("chosik_tooltip_context", {}))
	var tooltip_renderer: Object = tooltip_context.get("renderer", null)
	var registry: Object = tooltip_context.get("registry", null)
	if (
		canvas == null
		or tooltip_renderer == null
		or registry == null
		or not tooltip_renderer.has_method("draw_card_tooltip")
	):
		return
	var choices := _get_array(view_model.get("choices", []))
	var rects := _get_array(view_model.get("card_rects", []))
	var avoid_rects: Array[Rect2] = []
	for value in rects:
		if value is Rect2:
			avoid_rects.append(value as Rect2)
	for index in range(mini(choices.size(), rects.size())):
		if not (choices[index] is Dictionary) or not (rects[index] is Rect2):
			continue
		var choice := choices[index] as Dictionary
		var card_rect := rects[index] as Rect2
		if not card_rect.has_point(mouse_pos):
			continue
		if (
			bool(choice.get("reward_pick_spent", false))
			or bool(choice.get("reward_pick_absorbing", false))
			or bool(choice.get("start_card_absorbing", false))
		):
			return
		tooltip_renderer.call(
			"draw_card_tooltip",
			canvas,
			registry,
			view_size,
			_get_dict(tooltip_context.get("scene_context", {})),
			choice,
			card_rect,
			avoid_rects,
			mouse_pos
		)
		return


func _get_dict(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	return {}


func _get_array(value: Variant) -> Array:
	if value is Array:
		return value
	return []

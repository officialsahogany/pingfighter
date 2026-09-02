extends "res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"


func _campfire_wisp_gather_target(
	body_layout: Dictionary,
	fallback: Vector2
) -> Vector2:
	return super._campfire_wisp_gather_target(
		body_layout,
		fallback
	) + Vector2(24.0, 0.0)

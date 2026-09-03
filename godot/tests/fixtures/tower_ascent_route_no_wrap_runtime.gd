extends "res://scripts/tower_ascent/tower_ascent_route_serve_runtime.gd"


# Deliberate reverse fixture: bottom exit ends the round instead of wrapping.
func _wrap_route_ball_from_bottom(position: Vector2) -> Vector2:
	_set_owner_value("ball_active", false)
	return position

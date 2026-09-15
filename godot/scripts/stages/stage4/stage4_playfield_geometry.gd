extends RefCounted

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const DEFAULT_WIDTH := Policy.DEFAULT_PLAYFIELD_WIDTH
const HEIGHT := Policy.PLAYFIELD_HEIGHT


static func width(context: Dictionary) -> float:
	return maxf(1.0, float(context.get("width", DEFAULT_WIDTH)))


# Scale authored spawn/lane anchors, never a hitbox radius or sprite size.
static func x(authored_x: float, field_width: float) -> float:
	return authored_x * (field_width / DEFAULT_WIDTH)


static func entrance(field_width: float) -> Vector2:
	return Vector2(field_width * 0.5, 450.0)


static func brazier(field_width: float) -> Vector2:
	return Vector2(field_width * 0.5, 570.0)


static func brazier_hitbox(field_width: float) -> Rect2:
	return Rect2(Vector2(field_width * 0.5 - 40.0, 550.0), Vector2(80.0, 40.0))


static func temple_hitbox(field_width: float) -> Rect2:
	return Rect2(Vector2(field_width * 0.5 - 130.0, 120.0), Vector2(260.0, 330.0))


static func boss_origin(context: Dictionary) -> Vector2:
	var field_width := width(context)
	return Vector2((field_width - float(context.get("boss_paddle_width", 100.0))) * 0.5, Policy.get_boss_lane_y(field_width))


static func player_origin(context: Dictionary) -> Vector2:
	var field_width := width(context)
	return Vector2((field_width - float(context.get("paddle_width", 155.0))) * 0.5, Policy.get_player_lane_y(field_width))


static func boss_center(context: Dictionary) -> Vector2:
	var origin: Vector2 = context.get("boss_pos", boss_origin(context))
	var size: Vector2 = context.get("boss_paddle_size", Vector2(float(context.get("boss_paddle_width", 100.0)), float(context.get("boss_hitbox_height", 40.0))))
	return origin + size * 0.5

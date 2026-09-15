extends RefCounted

const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")


static func width(context: Dictionary) -> float:
	return maxf(1.0, float(context.get("width", WidthPolicy.DEFAULT_PLAYFIELD_WIDTH)))


static func center(context: Dictionary) -> Vector2:
	return Vector2(width(context) * 0.5, WidthPolicy.PLAYFIELD_HEIGHT * 0.5)


# Map authored spawn/lane positions, never sprite sizes or collision radii.
static func authored_x(value: float, field_width: float) -> float:
	return value * (field_width / WidthPolicy.DEFAULT_PLAYFIELD_WIDTH)


static func boss_origin(context: Dictionary) -> Vector2:
	var size: Vector2 = context.get("boss_paddle_size", Vector2(100.0, 50.0))
	return Vector2((width(context) - size.x) * 0.5, WidthPolicy.get_boss_lane_y(width(context)))


static func player_origin(context: Dictionary) -> Vector2:
	var size: Vector2 = context.get("player_paddle_size", Vector2(155.0, 50.0))
	return Vector2((width(context) - size.x) * 0.5, WidthPolicy.get_player_lane_y(width(context), size.y))


static func hug_zone(field_width: float) -> Rect2:
	var zone_width := authored_x(350.0, field_width)
	return Rect2((field_width - zone_width) * 0.5, 600.0, zone_width, 150.0)


# Keep the full authored bow/ears below the wide top band, including hit bob.
# This moves only presentation; the collision lane and mobile recipe stay intact.
static func variant_body_center(context: Dictionary, variant: String) -> Vector2:
	var pos: Vector2 = context.get("boss_draw_pos", context.get("boss_pos", boss_origin(context)))
	var size: Vector2 = context.get("boss_paddle_size", Vector2(100.0, 40.0))
	var offset_y := size.y * 0.55 + (40.0 if variant == "alice" else 0.0)
	if WidthPolicy.is_full_bleed(width(context)):
		offset_y = maxf(offset_y, (79.0 if variant == "alice" else 56.0) + 3.0)
	return pos + Vector2(size.x * 0.5, offset_y)

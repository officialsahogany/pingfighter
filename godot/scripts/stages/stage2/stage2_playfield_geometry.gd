extends RefCounted

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const Bounds := preload("res://scripts/stages/common/stage_playfield_bounds.gd")


static func width(context: Dictionary) -> float:
	return float(context.get("width", Bounds.get_right(context)))


# Accepted legacy coordinates are fractions of the court; radii stay in units.
static func x(legacy_x: float, context: Dictionary) -> float:
	return legacy_x * (width(context) / Policy.DEFAULT_PLAYFIELD_WIDTH)


static func boss_y(context: Dictionary) -> float:
	var pos: Variant = context.get("boss_pos")
	return float(context.get("boss_y", pos.y if pos is Vector2 else Policy.get_boss_lane_y(width(context))))


static func player_y(context: Dictionary) -> float:
	var pos: Variant = context.get("player_pos")
	return pos.y if pos is Vector2 else Policy.get_player_lane_y(width(context))


static func boss_pos(context: Dictionary, paddle_width: float = 100.0) -> Vector2:
	var pos: Variant = context.get("boss_pos")
	return pos if pos is Vector2 else Vector2((width(context) - paddle_width) * 0.5, boss_y(context))


static func player_pos(context: Dictionary) -> Vector2:
	var pos: Variant = context.get("player_pos")
	return pos if pos is Vector2 else Vector2((width(context) - 155.0) * 0.5, player_y(context))

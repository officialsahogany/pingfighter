extends RefCounted

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const DEFAULT_SIZE := Vector2(Policy.DEFAULT_PLAYFIELD_WIDTH, Policy.PLAYFIELD_HEIGHT)
const DEFAULT_BOSS_SIZE := Vector2(100.0, 40.0)
const DEFAULT_BOSS_POS := Vector2((Policy.DEFAULT_PLAYFIELD_WIDTH - DEFAULT_BOSS_SIZE.x) * 0.5, Policy.DEFAULT_BOSS_LANE_Y)

static func width(context: Dictionary) -> float:
	return maxf(1.0, float(context.get("width", Policy.DEFAULT_PLAYFIELD_WIDTH)))

static func boss_position(context: Dictionary) -> Vector2:
	var field_width := width(context)
	var boss_size: Vector2 = context.get("boss_paddle_size", DEFAULT_BOSS_SIZE)
	return context.get("boss_pos", Vector2((field_width - boss_size.x) * 0.5, Policy.get_boss_lane_y(field_width)))

static func boss_row_offset(field_width: float) -> float:
	return Policy.get_boss_lane_y(field_width) - Policy.DEFAULT_BOSS_LANE_Y

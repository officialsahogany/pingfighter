extends RefCounted

const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

static func get_left(context: Dictionary) -> float:
	return float(context.get("play_left", 0.0))


static func get_right(context: Dictionary, default_width: float = WidthPolicy.DEFAULT_PLAYFIELD_WIDTH) -> float:
	return float(context.get("play_right", context.get("width", default_width)))


static func get_height(context: Dictionary, default_height: float = WidthPolicy.PLAYFIELD_HEIGHT) -> float:
	return float(context.get("height", default_height))

extends RefCounted

const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

# Both the renderer and Node-backed hosts use this context-only geometry.
# Static calls through the host's inherited script retained unrelated script
# resources at shutdown in Godot 4.6.2, even without creating a host instance.
static func field_size(context: Dictionary) -> Vector2:
	return Vector2(float(context.get("width", WidthPolicy.DEFAULT_PLAYFIELD_WIDTH)),
		float(context.get("height", WidthPolicy.PLAYFIELD_HEIGHT)))


static func field_center(context: Dictionary) -> Vector2:
	return field_size(context) * 0.5


static func clip_rect(context: Dictionary) -> Rect2:
	var size := field_size(context)
	# Preserve the 760 cinematic overshoot and mobile pixels. PW9 clips wide FX.
	if not WidthPolicy.is_full_bleed(size.x):
		return Rect2()
	return Rect2(context.get("game_offset", Vector2.ZERO), size * float(context.get("render_scale", 1.0)))

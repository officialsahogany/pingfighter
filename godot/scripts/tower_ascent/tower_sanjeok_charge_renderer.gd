extends RefCounted

# Reuses accepted bitmap pixels; stage entry loads both textures. No generated
# geometry, shader, particle host, resource load or gameplay RNG in this layer.
const DIRECTIONS := [Vector2(1, 0), Vector2(0.707, 0.707), Vector2(0, 1), Vector2(-0.707, 0.707), Vector2(-1, 0), Vector2(-0.707, -0.707), Vector2(0, -1), Vector2(0.707, -0.707)]


static func draw(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
	if not bool(context.get("sanjeok_club_holding", false)) or str(context.get("boss_sprite_identity", "")) != "sanjeok":
		return
	var glow: Texture2D = context.get("sanjeok_charge_glow")
	var mote: Texture2D = context.get("sanjeok_charge_mote")
	var center: Vector2 = context.get("sanjeok_club_hold_ball_pos", Vector2.ZERO)
	center += shake_offset
	var progress := clampf(float(context.get("sanjeok_club_charge_progress", 0.0)), 0.0, 1.0)
	if glow != null:
		var size := Vector2.ONE * lerpf(112.0, 58.0, progress)
		canvas.draw_texture_rect(glow, Rect2(center - size * 0.5, size), false, Color(1.0, 0.84, 0.50, lerpf(0.32, 1.0, progress)))
	if mote != null:
		for index in DIRECTIONS.size():
			var phase := fposmod(progress * 1.8 + float(index) * 0.127, 1.0)
			var position: Vector2 = center + DIRECTIONS[index] * lerpf(68.0, 5.0, phase)
			var size := Vector2.ONE * lerpf(34.0, 50.0, phase)
			var alpha := sin(phase * PI) * lerpf(0.65, 1.0, progress)
			canvas.draw_texture_rect(mote, Rect2(position - size * 0.5, size), false, Color(1.0, 0.85, 0.55, alpha))

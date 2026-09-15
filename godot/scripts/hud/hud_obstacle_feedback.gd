extends RefCounted

const RetainedHud := preload("res://scripts/hud/pillar_hud_retained_host.gd")

static func draw(canvas: CanvasItem, offset: Vector2, scale: float, obstacles: Array, hits: Object, now_msec: int) -> void:
	if hits == null:
		return
	if RetainedHud.is_active(canvas):
		var slot := RetainedHud.take_boss_slots(canvas, 1, "hud_bumpers")
		RetainedHud.dispatch(canvas, slot, draw, [offset, scale, obstacles, hits, now_msec], [], true)
		return
	for obstacle: Dictionary in obstacles:
		var pulse := float(hits.brightness(str(obstacle.id), now_msec))
		if hits.has_method("get_paddle_hit") and not hits.get_paddle_hit(str(obstacle.id)).is_empty():
			pulse = float(hits.paddle_brightness(str(obstacle.id), now_msec))
		if pulse <= 0.0:
			continue
		var color := Color(1.0, 0.96, 0.80, pulse)
		if obstacle.shape == "circle":
			canvas.draw_arc(offset + obstacle.center * scale, (float(obstacle.radius) + 1.5) * scale,
				0.0, TAU, 64, color, 3.0 * scale, true)
		else:
			var rect: Rect2 = obstacle.rect
			canvas.draw_rect(Rect2(offset + rect.position * scale, rect.size * scale).grow(scale),
				color, false, 3.0 * scale)

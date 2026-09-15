extends RefCounted

# All geometry is in field units. A circle's horizontal span is its chord at
# the nearest point of the paddle band, not its diameter or visual bounding box.
static func horizontal_span(obstacle: Dictionary, band: Rect2) -> Vector2:
	if str(obstacle.get("shape", "")) == "circle":
		var center: Vector2 = obstacle.center
		var radius := float(obstacle.radius)
		var dy := absf(center.y - clampf(center.y, band.position.y, band.end.y))
		if dy >= radius:
			return Vector2(INF, -INF)
		var half_chord := sqrt(radius * radius - dy * dy)
		return Vector2(center.x - half_chord, center.x + half_chord)
	var rect: Rect2 = obstacle.get("rect", Rect2())
	if rect.end.y <= band.position.y or rect.position.y >= band.end.y or not rect.has_area():
		return Vector2(INF, -INF)
	return Vector2(rect.position.x, rect.end.x)

static func resolve(paddle_rect: Rect2, move_dir: int, dashing: bool, ropes: Array, state: Dictionary) -> Dictionary:
	var result := {"contact": false, "push_x": 0.0, "bounce_dir": 0, "kind": "", "obstacle_id": ""}
	if bool(state.get("airborne", false)) or float(state.get("cooldown_frames", 0.0)) > 0.0:
		return result
	var previous_x := float(state.get("previous_x", paddle_rect.position.x))
	for obstacle: Dictionary in ropes:
		var span := horizontal_span(obstacle, paddle_rect)
		if span.x > span.y:
			continue
		var overlaps := paddle_rect.end.x > span.x and paddle_rect.position.x < span.y
		var crossed_left := move_dir > 0 and previous_x + paddle_rect.size.x <= span.x and paddle_rect.end.x >= span.x
		var crossed_right := move_dir < 0 and previous_x >= span.y and paddle_rect.position.x <= span.y
		if not overlaps and not crossed_left and not crossed_right:
			continue
		var bounce_dir := 1 if paddle_rect.get_center().x >= (span.x + span.y) * 0.5 else -1
		if crossed_left:
			bounce_dir = -1
		elif crossed_right:
			bounce_dir = 1
		# Standing/escaping motion does not create a new impulse. Penetrating
		# spawns are still moved onto the inside tangent on their first movement.
		if move_dir == 0 or move_dir == bounce_dir:
			continue
		result.contact = true
		result.push_x = span.y - paddle_rect.position.x if bounce_dir > 0 else span.x - paddle_rect.end.x
		result.bounce_dir = bounce_dir
		result.kind = "dash" if dashing else "walk"
		result.obstacle_id = str(obstacle.id)
		return result
	return result

extends RefCounted

const EMBER_COUNT := 4


func draw(canvas: CanvasItem, rect: Rect2, scale_factor: float, t: float, alpha_multiplier: float = 1.0) -> void:
	var ember_spacing_divisor: float = float(max(1, EMBER_COUNT - 1))
	for j in range(EMBER_COUNT):
		var particle_phase: float = fmod(t * (4.0 + float(j) * 0.8) + float(j) * 0.7, 1.0)
		var particle_x: float = rect.position.x + 5.0 * scale_factor + float(j) * (rect.size.x - 10.0 * scale_factor) / ember_spacing_divisor
		particle_x += sin(t * 10.0 + float(j) * 1.2) * 5.0 * scale_factor
		var particle_y: float = rect.position.y - 5.0 * scale_factor - particle_phase * 35.0 * scale_factor
		var size_factor: float = 1.0 - particle_phase * 0.7
		var particle_size: float = max(0.0, float(2 + (j % 3)) * size_factor * scale_factor)
		var particle_alpha: float = pow(1.0 - particle_phase, 1.2) * max(0.0, alpha_multiplier)
		if particle_size <= 0.8 or particle_alpha <= 0.08:
			continue

		var particle_color: Color = _get_ember_color(1.0 - particle_phase, particle_alpha)
		var particle_center: Vector2 = Vector2(particle_x, particle_y)
		canvas.draw_circle(particle_center, particle_size * 2.0, Color(particle_color.r, particle_color.g, 0.0, particle_alpha * 0.25))
		canvas.draw_circle(particle_center, particle_size + 1.0, Color(particle_color.r, particle_color.g, particle_color.b, particle_alpha * 0.50))
		canvas.draw_circle(particle_center, particle_size, Color(1.0, 1.0, 200.0 / 255.0, particle_alpha))


# Textured scoreboard path: embers stay geometrically inside the panel bay so
# the baked chrome never receives stray fire pixels. This is a true bounds
# contract, not an immediate-draw material/clip claim.
func draw_inside(
	canvas: CanvasItem,
	rect: Rect2,
	scale_factor: float,
	t: float,
	alpha_multiplier: float = 1.0
) -> void:
	for ember_index in range(3):
		var phase: float = fmod(t * (0.85 + float(ember_index) * 0.12) + float(ember_index) * 0.31, 1.0)
		var radius: float = maxf(0.7, (1.15 + float(ember_index % 2) * 0.35) * scale_factor)
		var x_ratio: float = 0.24 + float(ember_index) * 0.26
		var x: float = rect.position.x + rect.size.x * x_ratio + sin(t * 5.0 + float(ember_index)) * scale_factor
		var y: float = rect.end.y - radius - phase * maxf(0.0, rect.size.y - radius * 2.0)
		x = clampf(x, rect.position.x + radius, rect.end.x - radius)
		y = clampf(y, rect.position.y + radius, rect.end.y - radius)
		var alpha: float = pow(1.0 - phase, 1.25) * 0.34 * maxf(0.0, alpha_multiplier)
		canvas.draw_circle(
			Vector2(x, y),
			radius,
			Color(1.0, 205.0 / 255.0, 72.0 / 255.0, alpha)
		)


func _get_ember_color(life_ratio: float, particle_alpha: float) -> Color:
	if life_ratio > 0.6:
		return Color(1.0, 1.0, (150.0 * (life_ratio - 0.6) / 0.4) / 255.0, particle_alpha)
	if life_ratio > 0.3:
		return Color(1.0, (150.0 + 105.0 * (life_ratio - 0.3) / 0.3) / 255.0, 0.0, particle_alpha)
	return Color(life_ratio / 0.3, (80.0 * life_ratio / 0.3) / 255.0, 0.0, particle_alpha)

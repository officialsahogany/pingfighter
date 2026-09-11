extends RefCounted

const REFERENCE_DRAW_SIZE := 512.0
const UNIT_OFFSETS: Array[Vector2] = [
	Vector2(1.0, 0.0),
	Vector2(0.8660254, 0.5),
	Vector2(0.5, 0.8660254),
	Vector2(0.0, 1.0),
	Vector2(-0.5, 0.8660254),
	Vector2(-0.8660254, 0.5),
	Vector2(-1.0, 0.0),
	Vector2(-0.8660254, -0.5),
	Vector2(-0.5, -0.8660254),
	Vector2(0.0, -1.0),
	Vector2(0.5, -0.8660254),
	Vector2(0.8660254, -0.5),
]


static func build_haze_passes(
	target: Rect2,
	character: Dictionary,
	base_modulate: Color = Color.WHITE,
	phase_radians: float = 0.0
) -> Array[Dictionary]:
	var passes: Array[Dictionary] = []
	if not bool(character.get("live2d_outer_haze_enabled", false)):
		return passes
	if target.size.x <= 1.0 or target.size.y <= 1.0 or base_modulate.a <= 0.001:
		return passes
	var display_scale := clampf(
		minf(target.size.x, target.size.y) / REFERENCE_DRAW_SIZE,
		0.5,
		1.75
	)
	_append_ring(
		passes,
		target,
		maxf(0.0, float(character.get("live2d_outer_haze_outer_radius_px", 25.0))) * display_scale,
		character.get("live2d_outer_haze_outer_color", Color8(188, 223, 255)),
		clampf(float(character.get("live2d_outer_haze_outer_pass_alpha", 0.022)) * base_modulate.a, 0.0, 1.0)
	)
	_append_ring(
		passes,
		target,
		maxf(0.0, float(character.get("live2d_outer_haze_broad_radius_px", 12.0))) * display_scale,
		character.get("live2d_outer_haze_broad_color", Color8(220, 235, 255)),
		clampf(float(character.get("live2d_outer_haze_broad_pass_alpha", 0.040)) * base_modulate.a, 0.0, 1.0)
	)
	_append_ring(
		passes,
		target,
		maxf(0.0, float(character.get("live2d_outer_haze_close_radius_px", 3.0))) * display_scale,
		character.get("live2d_outer_haze_close_color", Color8(255, 240, 207)),
		clampf(float(character.get("live2d_outer_haze_close_pass_alpha", 0.085)) * base_modulate.a, 0.0, 1.0)
	)
	if str(character.get("live2d_outer_haze_style", "")) == "broad_orbit":
		_append_contour_attached_orbit(
			passes,
			target,
			character,
			base_modulate.a,
			display_scale,
			phase_radians
		)
	return passes


static func draw_texture_region(
	canvas: CanvasItem,
	texture: Texture2D,
	target: Rect2,
	source: Rect2,
	character: Dictionary,
	base_modulate: Color = Color.WHITE,
	phase_radians: float = 0.0
) -> int:
	var passes := build_haze_passes(target, character, base_modulate, phase_radians)
	for pass_value in passes:
		var pass_target: Rect2 = pass_value.get("target", target)
		var pass_modulate: Color = pass_value.get("modulate", Color.TRANSPARENT)
		canvas.draw_texture_rect_region(
			texture,
			pass_target,
			source,
			pass_modulate,
			false,
			true
		)
	canvas.draw_texture_rect_region(texture, target, source, base_modulate, false, true)
	return passes.size()


static func _append_contour_attached_orbit(
	passes: Array[Dictionary],
	target: Rect2,
	character: Dictionary,
	base_alpha: float,
	display_scale: float,
	phase_radians: float
) -> void:
	var radius := maxf(0.0, float(character.get("live2d_outer_haze_orbit_radius_px", 8.0))) * display_scale
	if radius <= 0.001:
		return
	var phase_direction := Vector2.from_angle(phase_radians)
	var warm_color_value: Variant = character.get("live2d_outer_haze_orbit_color", Color8(255, 224, 166))
	var warm_color := Color.WHITE
	if warm_color_value is Color:
		warm_color = warm_color_value
	var forward_alpha := clampf(
		float(character.get("live2d_outer_haze_orbit_pass_alpha", 0.072)) * base_alpha,
		0.0,
		1.0
	)
	var opposite_alpha := clampf(
		float(character.get("live2d_outer_haze_orbit_opposite_pass_alpha", 0.030)) * base_alpha,
		0.0,
		1.0
	)
	var sharpness := maxf(1.0, float(character.get("live2d_outer_haze_orbit_lobe_sharpness", 3.5)))
	for direction: Vector2 in UNIT_OFFSETS:
		# Every sample keeps the same target for every phase. Only its opacity
		# changes, so the highlight travels without sliding a ghost silhouette
		# away from the current AutoSprite frame.
		var forward_weight := pow(clampf((direction.dot(phase_direction) + 1.0) * 0.5, 0.0, 1.0), sharpness)
		var opposite_weight := pow(clampf((-direction.dot(phase_direction) + 1.0) * 0.5, 0.0, 1.0), sharpness)
		var sample_color := warm_color
		sample_color.a = forward_alpha * forward_weight + opposite_alpha * opposite_weight
		passes.append({
			"target": Rect2(target.position + direction * radius, target.size),
			"modulate": sample_color,
			"role": "contour_attached_orbit",
		})


static func _append_ring(
	passes: Array[Dictionary],
	target: Rect2,
	radius: float,
	color_value: Variant,
	alpha: float
) -> void:
	if radius <= 0.001 or alpha <= 0.001:
		return
	var color := Color.WHITE
	if color_value is Color:
		color = color_value
	color.a = alpha
	for direction: Vector2 in UNIT_OFFSETS:
		passes.append({
			"target": Rect2(target.position + direction * radius, target.size),
			"modulate": color,
		})

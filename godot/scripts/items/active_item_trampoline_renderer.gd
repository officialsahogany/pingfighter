extends RefCounted

# Player-facing presentation is the traditional Korean neolttwigi, while the
# compatibility/runtime id remains `trampoline`. The field art is modular:
# a generated plank rotates around a fixed generated stone fulcrum, and the
# three paper seals are runtime layers so durability stays readable.

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const ActiveItemTrampolineRuntime := preload("res://scripts/items/active_item_trampoline_runtime.gd")

const PLANK_TEXTURE_PATH := "res://assets/sprites/items/neolttwigi_plank_imagegen_v2.png"
const FULCRUM_TEXTURE_PATH := "res://assets/sprites/items/neolttwigi_fulcrum_imagegen_v2.png"
const PLANK_DRAW_WIDTH_SCALE := 1.18
const PLANK_DRAW_HEIGHT := 21.0
const FULCRUM_DRAW_SIZE := Vector2(52.0, 43.0)
const PLANK_MAX_CAPTURE_ANGLE_DEGREES := 8.0
const PLANK_CAPTURE_DROP := 6.0
const PLANK_REBOUND_LIFT := 7.0
const FLOOR_MARGIN := 5.0
const SEAL_X_RATIOS := [0.25, 0.5, 0.75]
const SEAL_PAPER_COLOR := Color(0.76, 0.12, 0.08)
const SEAL_PAPER_HIGHLIGHT := Color(1.0, 0.56, 0.20)
const SEAL_USED_COLOR := Color(0.20, 0.16, 0.15, 0.62)
const FALLBACK_PLANK_COLOR := Color(0.25, 0.10, 0.055)
const FALLBACK_PLANK_EDGE_COLOR := Color(0.07, 0.035, 0.025)
const FALLBACK_FULCRUM_COLOR := Color(0.20, 0.20, 0.19)
const FALLBACK_JADE_COLOR := Color(0.18, 0.78, 0.67)

var _plank_texture: Texture2D = null
var _fulcrum_texture: Texture2D = null


func prewarm_assets() -> void:
	_touch_texture(get_plank_texture())
	_touch_texture(get_fulcrum_texture())


func get_plank_texture() -> Texture2D:
	if _plank_texture != null:
		return _plank_texture
	_plank_texture = ProjectResourceLoader.load_texture(
		PLANK_TEXTURE_PATH,
		"Missing neolttwigi plank sprite at %s",
		"Failed to load neolttwigi plank sprite at %s"
	)
	return _plank_texture


func get_fulcrum_texture() -> Texture2D:
	if _fulcrum_texture != null:
		return _fulcrum_texture
	_fulcrum_texture = ProjectResourceLoader.load_texture(
		FULCRUM_TEXTURE_PATH,
		"Missing neolttwigi fulcrum sprite at %s",
		"Failed to load neolttwigi fulcrum sprite at %s"
	)
	return _fulcrum_texture


func get_plank_angle_degrees_for_tests(trampoline: Dictionary) -> float:
	return _get_plank_angle_degrees(trampoline)


func get_plank_vertical_offset_for_tests(trampoline: Dictionary) -> float:
	return _get_plank_vertical_offset(trampoline)


func draw_trampoline_effect(canvas: CanvasItem, trampoline_context: Dictionary, shake_offset: Vector2) -> void:
	if canvas == null or trampoline_context.is_empty():
		return
	var trampolines: Array = _get_array(trampoline_context, "trampolines")
	for trampoline_value in trampolines:
		if trampoline_value is Dictionary:
			_draw_neolttwigi(canvas, trampoline_value, shake_offset)
	var particles: Array = _get_array(trampoline_context, "particles")
	for particle_value in particles:
		if particle_value is Dictionary:
			_draw_particle(canvas, particle_value, shake_offset)


func _draw_neolttwigi(canvas: CanvasItem, trampoline: Dictionary, shake_offset: Vector2) -> void:
	var rect: Rect2 = _get_rect2(trampoline, "rect")
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return

	var spawn_scale: float = _get_spawn_scale(float(trampoline.get("spawn_timer_frames", 0.0)))
	var vertical_offset: float = _get_plank_vertical_offset(trampoline)
	var layout: Dictionary = compute_neolttwigi_layout(rect, spawn_scale, vertical_offset)
	var plank_center: Vector2 = layout.get("plank_center", rect.get_center()) + shake_offset
	var plank_size: Vector2 = layout.get("plank_size", Vector2.ZERO)
	var fulcrum_rect: Rect2 = layout.get("fulcrum_rect", Rect2())
	fulcrum_rect.position += shake_offset
	var angle_degrees: float = _get_plank_angle_degrees(trampoline)

	var fulcrum_texture: Texture2D = get_fulcrum_texture()
	if fulcrum_texture != null:
		canvas.draw_texture_rect(fulcrum_texture, fulcrum_rect, false)
	else:
		_draw_fallback_fulcrum(canvas, fulcrum_rect)

	var plank_texture: Texture2D = get_plank_texture()
	if plank_texture != null:
		_draw_rotated_texture(canvas, plank_texture, plank_center, plank_size, angle_degrees)
	else:
		_draw_fallback_plank(canvas, plank_center, plank_size, angle_degrees)
	_draw_charge_seals(canvas, trampoline, plank_center, plank_size, angle_degrees, spawn_scale)


static func compute_neolttwigi_layout(
	rect: Rect2,
	spawn_scale: float,
	plank_vertical_offset: float = 0.0
) -> Dictionary:
	var draw_scale: float = clamp(spawn_scale, 0.2, 1.08)
	var settle_ratio: float = clamp((spawn_scale - 0.2) / 0.8, 0.0, 1.0)
	var plank_size := Vector2(
		max(1.0, rect.size.x * PLANK_DRAW_WIDTH_SCALE * draw_scale),
		max(4.0, PLANK_DRAW_HEIGHT * draw_scale)
	)
	var plank_center := Vector2(
		rect.get_center().x,
		rect.position.y + plank_size.y * 0.5 + plank_vertical_offset
	)
	var fulcrum_size: Vector2 = FULCRUM_DRAW_SIZE * draw_scale
	var floor_y: float = ActiveItemTrampolineRuntime.TRAMPOLINE_BOTTOM_Y + FLOOR_MARGIN
	var fulcrum_bottom: float = lerp(rect.end.y, floor_y, settle_ratio)
	var fulcrum_rect := Rect2(
		Vector2(rect.get_center().x - fulcrum_size.x * 0.5, fulcrum_bottom - fulcrum_size.y),
		fulcrum_size
	)
	return {
		"plank_center": plank_center,
		"plank_size": plank_size,
		"fulcrum_rect": fulcrum_rect,
		"floor_y": floor_y,
	}


func _get_plank_angle_degrees(trampoline: Dictionary) -> float:
	var contact_ratio: float = clamp(float(trampoline.get("capture_x_ratio", 0.5)), 0.1, 0.9)
	var contact_direction: float = (contact_ratio - 0.5) * 2.0
	var capture_depth: float = float(trampoline.get("capture_depth", 0.0))
	var bounce_timer: float = float(trampoline.get("bounce_timer_frames", 0.0))
	if bool(trampoline.get("capture_active", false)) or (capture_depth > 0.1 and bounce_timer <= 0.0):
		var capture_ratio: float = clamp(
			capture_depth / ActiveItemTrampolineRuntime.CAPTURE_MAX_SINK_DEPTH,
			0.0,
			1.0
		)
		return contact_direction * PLANK_MAX_CAPTURE_ANGLE_DEGREES * capture_ratio
	if bounce_timer <= 0.0:
		return 0.0
	var progress: float = clamp(
		1.0 - bounce_timer / ActiveItemTrampolineRuntime.TRAMPOLINE_BOUNCE_ANIM_FRAMES,
		0.0,
		1.0
	)
	var envelope: float = pow(1.0 - progress, 1.4)
	var oscillation: float = cos(progress * PI * 2.6)
	return -contact_direction * PLANK_MAX_CAPTURE_ANGLE_DEGREES * envelope * oscillation


func _get_plank_vertical_offset(trampoline: Dictionary) -> float:
	var capture_depth: float = float(trampoline.get("capture_depth", 0.0))
	var bounce_timer: float = float(trampoline.get("bounce_timer_frames", 0.0))
	if bool(trampoline.get("capture_active", false)) or (capture_depth > 0.1 and bounce_timer <= 0.0):
		return clamp(
			capture_depth / ActiveItemTrampolineRuntime.CAPTURE_MAX_SINK_DEPTH,
			0.0,
			1.0
		) * PLANK_CAPTURE_DROP
	if bounce_timer <= 0.0:
		return 0.0
	var progress: float = clamp(
		1.0 - bounce_timer / ActiveItemTrampolineRuntime.TRAMPOLINE_BOUNCE_ANIM_FRAMES,
		0.0,
		1.0
	)
	var envelope: float = pow(1.0 - progress, 1.4)
	return -PLANK_REBOUND_LIFT * envelope * cos(progress * PI * 2.6)


func _draw_rotated_texture(
	canvas: CanvasItem,
	texture: Texture2D,
	center: Vector2,
	draw_size: Vector2,
	angle_degrees: float
) -> void:
	if texture == null or draw_size.x <= 0.0 or draw_size.y <= 0.0:
		return
	var angle: float = deg_to_rad(angle_degrees)
	var half_size: Vector2 = draw_size * 0.5
	var points := PackedVector2Array([
		_rotated_local(center, Vector2(-half_size.x, -half_size.y), angle),
		_rotated_local(center, Vector2(half_size.x, -half_size.y), angle),
		_rotated_local(center, Vector2(half_size.x, half_size.y), angle),
		_rotated_local(center, Vector2(-half_size.x, half_size.y), angle),
	])
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0),
	])
	canvas.draw_polygon(
		points,
		PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]),
		uvs,
		texture
	)


func _draw_charge_seals(
	canvas: CanvasItem,
	trampoline: Dictionary,
	plank_center: Vector2,
	plank_size: Vector2,
	angle_degrees: float,
	spawn_scale: float
) -> void:
	if plank_size.x < 20.0:
		return
	var max_bounces: int = ActiveItemTrampolineRuntime.TRAMPOLINE_MAX_BOUNCES
	var bounce_count: int = clamp(int(trampoline.get("bounce_count", 0)), 0, max_bounces)
	var remaining_count: int = max_bounces - bounce_count
	var angle: float = deg_to_rad(angle_degrees)
	var reveal_alpha: float = clamp((spawn_scale - 0.2) / 0.8, 0.0, 1.0)
	var seal_size: Vector2 = Vector2(4.0, 7.0) * minf(spawn_scale, 1.0)
	for i in range(max_bounces):
		var ratio: float = float(SEAL_X_RATIOS[i])
		var local_center := Vector2(
			(ratio - 0.5) * plank_size.x,
			plank_size.y * 0.47 + seal_size.y * 0.48
		)
		var seal_center: Vector2 = _rotated_local(plank_center, local_center, angle)
		var paper_color: Color = SEAL_PAPER_COLOR if i < remaining_count else SEAL_USED_COLOR
		paper_color.a *= reveal_alpha
		_draw_rotated_rect(canvas, seal_center, seal_size, angle, paper_color)
		if i < remaining_count:
			var mark_color := Color(
				SEAL_PAPER_HIGHLIGHT.r,
				SEAL_PAPER_HIGHLIGHT.g,
				SEAL_PAPER_HIGHLIGHT.b,
				reveal_alpha
			)
			var mark_center: Vector2 = _rotated_local(seal_center, Vector2(0.0, 0.5), angle)
			_draw_rotated_rect(canvas, mark_center, Vector2(1.0, 3.5), angle, mark_color)


func _draw_rotated_rect(
	canvas: CanvasItem,
	center: Vector2,
	size: Vector2,
	angle: float,
	color: Color
) -> void:
	var half_size: Vector2 = size * 0.5
	var points := PackedVector2Array([
		_rotated_local(center, Vector2(-half_size.x, -half_size.y), angle),
		_rotated_local(center, Vector2(half_size.x, -half_size.y), angle),
		_rotated_local(center, Vector2(half_size.x, half_size.y), angle),
		_rotated_local(center, Vector2(-half_size.x, half_size.y), angle),
	])
	canvas.draw_polygon(points, PackedColorArray([color, color, color, color]))


func _draw_fallback_fulcrum(canvas: CanvasItem, rect: Rect2) -> void:
	var points := PackedVector2Array([
		Vector2(rect.position.x + rect.size.x * 0.18, rect.end.y),
		Vector2(rect.position.x + rect.size.x * 0.28, rect.position.y),
		Vector2(rect.position.x + rect.size.x * 0.72, rect.position.y),
		Vector2(rect.position.x + rect.size.x * 0.82, rect.end.y),
	])
	canvas.draw_polygon(points, PackedColorArray([
		FALLBACK_FULCRUM_COLOR,
		FALLBACK_FULCRUM_COLOR,
		FALLBACK_FULCRUM_COLOR,
		FALLBACK_FULCRUM_COLOR,
	]))


func _draw_fallback_plank(
	canvas: CanvasItem,
	center: Vector2,
	size: Vector2,
	angle_degrees: float
) -> void:
	var angle: float = deg_to_rad(angle_degrees)
	var half_size: Vector2 = size * 0.5
	var points := PackedVector2Array([
		_rotated_local(center, Vector2(-half_size.x, -half_size.y), angle),
		_rotated_local(center, Vector2(half_size.x, -half_size.y), angle),
		_rotated_local(center, Vector2(half_size.x, half_size.y), angle),
		_rotated_local(center, Vector2(-half_size.x, half_size.y), angle),
	])
	canvas.draw_polygon(points, PackedColorArray([
		FALLBACK_PLANK_COLOR,
		FALLBACK_PLANK_COLOR,
		FALLBACK_PLANK_COLOR,
		FALLBACK_PLANK_COLOR,
	]))
	var outline := PackedVector2Array(points)
	outline.append(points[0])
	canvas.draw_polyline(outline, FALLBACK_PLANK_EDGE_COLOR, 2.0)
	var jade_left: Vector2 = _rotated_local(center, Vector2(-size.x * 0.18, 0.0), angle)
	var jade_right: Vector2 = _rotated_local(center, Vector2(size.x * 0.18, 0.0), angle)
	canvas.draw_line(jade_left, jade_right, FALLBACK_JADE_COLOR, 2.0)


func _draw_particle(canvas: CanvasItem, particle: Dictionary, shake_offset: Vector2) -> void:
	var initial_frames: float = max(0.001, float(particle.get("initial_frames", 1.0)))
	var alpha: float = clamp(float(particle.get("timer_frames", 0.0)) / initial_frames, 0.0, 1.0)
	if alpha <= 0.01:
		return
	var position: Vector2 = _get_vector2(particle, "position") + shake_offset
	var radius: float = max(0.5, float(particle.get("radius", 2.0)))
	var fallback_color := Color(0.18, 0.78, 0.67)
	var color: Color = _get_color(particle.get("color", fallback_color), fallback_color)
	canvas.draw_circle(position, radius * 1.6, Color(color.r, color.g, color.b, alpha * 0.20))
	canvas.draw_circle(position, radius, Color(color.r, color.g, color.b, alpha))


func _get_spawn_scale(spawn_timer_frames: float) -> float:
	if spawn_timer_frames <= 0.0:
		return 1.0
	var progress: float = clamp(
		1.0 - spawn_timer_frames / ActiveItemTrampolineRuntime.TRAMPOLINE_SPAWN_FRAMES,
		0.0,
		1.0
	)
	var back: float = progress - 1.0
	var eased: float = 1.0 + 2.70158 * back * back * back + 1.70158 * back * back
	return clamp(0.2 + 0.8 * eased, 0.2, 1.08)


static func _rotated_local(center: Vector2, local: Vector2, angle: float) -> Vector2:
	var cosine: float = cos(angle)
	var sine: float = sin(angle)
	return center + Vector2(
		local.x * cosine - local.y * sine,
		local.x * sine + local.y * cosine
	)


func _get_array(source: Dictionary, key: String) -> Array:
	var value: Variant = source.get(key, [])
	if value is Array:
		return value
	return []


func _get_rect2(source: Dictionary, key: String) -> Rect2:
	var value: Variant = source.get(key, Rect2())
	if value is Rect2:
		return value
	return Rect2()


func _get_vector2(source: Dictionary, key: String) -> Vector2:
	var value: Variant = source.get(key, Vector2.ZERO)
	if value is Vector2:
		return value
	return Vector2.ZERO


func _get_color(value: Variant, fallback: Color) -> Color:
	if value is Color:
		return value
	return fallback


func _touch_texture(texture: Texture2D) -> void:
	if texture != null:
		texture.get_size()

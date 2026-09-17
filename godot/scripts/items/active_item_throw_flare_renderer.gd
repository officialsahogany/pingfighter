extends RefCounted

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const ActiveItemCatalog := preload("res://scripts/items/active_item_catalog.gd")

const FLARE_ICON_PATH := ActiveItemCatalog.FLARE_ICON_PATH
const HWANGWANGTAN_PROJECTILE_SHEET_PATH := FLARE_ICON_PATH
const FIELD_WIDTH := 760.0
const FIELD_HEIGHT := 750.0
const FLARE_DRAW_SIZE := 34.0
const FLARE_RADIUS := 180.0
const FLARE_FLASH_LAYERS := 1
const FLARE_GLOW_LAYERS := 1
const HWANGWANGTAN_TRAIL_POINT_LIMIT := 6

var field_width := FIELD_WIDTH
var flare_icon_texture: Texture2D
var flare_projectile_sheet_texture: Texture2D


func prewarm_assets() -> void:
	_touch_texture(get_flare_icon_texture())
	_touch_texture(get_flare_projectile_sheet_texture())


func draw_flares(canvas: CanvasItem, flares: Array, shake_offset: Vector2) -> void:
	if flares.is_empty():
		return
	var texture: Texture2D = get_flare_icon_texture()
	for flare_value in flares:
		if not (flare_value is Dictionary):
			continue
		var flare: Dictionary = flare_value
		var center: Vector2 = _get_vector2(flare, "position", Vector2.ZERO) + shake_offset
		var angle: float = float(flare.get("rotation_degrees", 0.0))
		if bool(flare.get("arrived", false)) and not bool(flare.get("exploded", false)):
			var timer_frames: int = int(flare.get("timer_frames", 0.0))
			if timer_frames % 10 < 5:
				canvas.draw_circle(center, 14.0, Color(0.62, 0.82, 1.0, 0.34))
			_draw_hwangwangtan_projectile(canvas, texture, center, angle)
			canvas.draw_circle(center, 10.0, Color(0.68, 0.42, 1.0, 0.78), false, 2.0)
			continue

		_draw_projectile_trail(canvas, flare.get("trail", []), shake_offset, 3.5, Color(0.64, 0.86, 1.0, 1.0), 0.42)

		if texture != null:
			_draw_hwangwangtan_projectile(canvas, texture, center, angle)
		else:
			draw_flare_fallback(canvas, center, 1.0)


func draw_flare_zones(canvas: CanvasItem, flare_zones: Array, shake_offset: Vector2) -> void:
	if flare_zones.is_empty():
		return
	for zone_value in flare_zones:
		if not (zone_value is Dictionary):
			continue
		var zone: Dictionary = zone_value
		var center: Vector2 = _get_vector2(zone, "position", Vector2.ZERO) + shake_offset
		var radius: float = float(zone.get("radius", FLARE_RADIUS))
		var intensity: float = clamp(float(zone.get("intensity", 1.0)), 0.0, 1.0)
		if intensity <= 0.0:
			continue

		if bool(zone.get("flash", false)):
			canvas.draw_rect(Rect2(shake_offset, Vector2(field_width, FIELD_HEIGHT)), Color(1.0, 1.0, 230.0 / 255.0, (180.0 / 255.0) * intensity))
			for i in range(FLARE_FLASH_LAYERS):
				var layer_radius: float = radius * (1.0 - float(i) * 0.18)
				var alpha: float = intensity * (1.0 - float(i) * 0.28)
				if alpha > 0.0 and layer_radius > 1.0:
					canvas.draw_circle(center, layer_radius, Color(1.0, 1.0, 240.0 / 255.0, alpha))
			if intensity > 0.85:
				var cross_length: float = radius * 2.0
				canvas.draw_line(center + Vector2(-cross_length, 0.0), center + Vector2(cross_length, 0.0), Color.WHITE, 5.0)
				canvas.draw_line(center + Vector2(0.0, -cross_length), center + Vector2(0.0, cross_length), Color.WHITE, 5.0)
		else:
			for i in range(FLARE_GLOW_LAYERS):
				var layer_radius: float = radius * (1.0 - float(i) * 0.2)
				var alpha: float = (100.0 / 255.0) * intensity * (1.0 - float(i) * 0.3)
				if alpha > 0.0 and layer_radius > 1.0:
					canvas.draw_circle(center, layer_radius, Color(0.68, 0.54, 1.0, alpha))


func draw_flare_fallback(canvas: CanvasItem, center: Vector2, scale: float = 1.0) -> void:
	canvas.draw_circle(center, 11.0 * scale, Color(0.10, 0.09, 0.13, 1.0))
	canvas.draw_circle(center, 7.0 * scale, Color(0.45, 0.30, 0.72, 1.0))
	canvas.draw_circle(center, 5.0 * scale, Color(0.72, 0.94, 1.0, 1.0))


func get_flare_icon_texture() -> Texture2D:
	if flare_icon_texture == null:
		flare_icon_texture = ProjectResourceLoader.load_texture(
			FLARE_ICON_PATH,
			"Missing flare icon at %s",
			"Failed to load flare icon at %s"
		)
	return flare_icon_texture


func get_flare_projectile_sheet_texture() -> Texture2D:
	if flare_projectile_sheet_texture == null:
		flare_projectile_sheet_texture = get_flare_icon_texture()
	return flare_projectile_sheet_texture


func _draw_hwangwangtan_projectile(
	canvas: CanvasItem,
	texture: Texture2D,
	center: Vector2,
	angle_degrees: float
) -> void:
	if texture == null:
		draw_flare_fallback(canvas, center, 1.0)
		return
	_draw_rotated_texture_region(
		canvas,
		texture,
		Rect2(Vector2.ZERO, texture.get_size()),
		center,
		Vector2(FLARE_DRAW_SIZE, FLARE_DRAW_SIZE),
		angle_degrees
	)


func _draw_projectile_trail(canvas: CanvasItem, trail: Array, shake_offset: Vector2, radius: float, color: Color, alpha_scale: float) -> void:
	var trail_count: int = trail.size()
	if trail_count <= 0:
		return
	var first_index: int = max(0, trail_count - HWANGWANGTAN_TRAIL_POINT_LIMIT)
	var visible_count: int = trail_count - first_index
	for i in range(first_index, trail_count):
		var trail_pos: Variant = trail[i]
		if not (trail_pos is Vector2):
			continue
		var trail_point: Vector2 = trail_pos
		var normalized_age: float = float(i - first_index + 1) / float(visible_count)
		var alpha: float = normalized_age * alpha_scale
		var point_radius: float = radius * lerpf(0.48, 1.0, normalized_age)
		canvas.draw_circle(trail_point + shake_offset, point_radius + 1.25, Color(0.50, 0.28, 0.92, alpha * 0.34))
		canvas.draw_circle(trail_point + shake_offset, point_radius, Color(color.r, color.g, color.b, alpha))


func _draw_rotated_texture_region(
	canvas: CanvasItem,
	texture: Texture2D,
	source_rect: Rect2,
	center: Vector2,
	draw_size: Vector2,
	angle_degrees: float
) -> void:
	if draw_size.x <= 0.0 or draw_size.y <= 0.0:
		return
	var texture_size: Vector2 = texture.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return
	var angle: float = deg_to_rad(angle_degrees)
	var half_size: Vector2 = draw_size * 0.5
	var local_corners := [
		Vector2(-half_size.x, -half_size.y),
		Vector2(half_size.x, -half_size.y),
		Vector2(half_size.x, half_size.y),
		Vector2(-half_size.x, half_size.y),
	]
	var points := PackedVector2Array()
	for corner in local_corners:
		points.append(_rotated_local(center, corner, angle))
	var uv_min := Vector2(source_rect.position.x / texture_size.x, source_rect.position.y / texture_size.y)
	var uv_max := Vector2(source_rect.end.x / texture_size.x, source_rect.end.y / texture_size.y)
	var uvs := PackedVector2Array([
		Vector2(uv_min.x, uv_min.y),
		Vector2(uv_max.x, uv_min.y),
		Vector2(uv_max.x, uv_max.y),
		Vector2(uv_min.x, uv_max.y),
	])
	canvas.draw_polygon(points, PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]), uvs, texture)


func _rotated_local(center: Vector2, local: Vector2, angle: float) -> Vector2:
	return center + Vector2(
		local.x * cos(angle) - local.y * sin(angle),
		local.x * sin(angle) + local.y * cos(angle)
	)


func _get_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var value: Variant = source.get(key, fallback)
	if value is Vector2:
		return value
	return fallback


func _touch_texture(texture: Texture2D) -> void:
	if texture != null:
		texture.get_size()

extends RefCounted

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const GrenadeExplosionDrawer := preload("res://scripts/effects/grenade_explosion_drawer.gd")
const ActiveItemCatalog := preload("res://scripts/items/active_item_catalog.gd")

const POKHWATAN_PROJECTILE_PATH := ActiveItemCatalog.GRENADE_ICON_PATH
const JINROE_TAN_PROJECTILE_PATH := POKHWATAN_PROJECTILE_PATH
const GRENADE_DRAW_SIZE := 42.0
const POKHWATAN_TRAIL_POINT_LIMIT := 6
const JINROE_TAN_TRAIL_POINT_LIMIT := POKHWATAN_TRAIL_POINT_LIMIT
const POKHWATAN_TRAIL_FRAGMENT_MODULUS := 3
const JINROE_TAN_TRAIL_FRAGMENT_MODULUS := POKHWATAN_TRAIL_FRAGMENT_MODULUS

var grenade_projectile_texture: Texture2D


func prewarm_assets() -> void:
	GrenadeExplosionDrawer.prewarm_assets()
	_touch_texture(get_grenade_projectile_texture())


func draw_grenades(canvas: CanvasItem, grenades: Array, shake_offset: Vector2) -> void:
	if grenades.is_empty():
		return
	var texture: Texture2D = get_grenade_projectile_texture()
	for grenade_value in grenades:
		if not (grenade_value is Dictionary):
			continue
		var grenade: Dictionary = grenade_value
		_draw_pokhwatan_trail(canvas, grenade.get("trail", []), shake_offset)

		var center: Vector2 = _get_vector2(grenade, "position", Vector2.ZERO) + shake_offset
		var angle: float = float(grenade.get("rotation_degrees", 0.0))
		if texture != null:
			_draw_rotated_texture_region(
				canvas,
				texture,
				Rect2(Vector2.ZERO, texture.get_size()),
				center,
				Vector2(GRENADE_DRAW_SIZE, GRENADE_DRAW_SIZE),
				angle
			)
		else:
			draw_grenade_fallback(canvas, center)


func draw_explosion_zones(canvas: CanvasItem, explosion_zones: Array, shake_offset: Vector2) -> void:
	if explosion_zones.is_empty():
		return
	for zone_value in explosion_zones:
		if not (zone_value is Dictionary):
			continue
		var zone: Dictionary = zone_value
		GrenadeExplosionDrawer.draw_zone(canvas, zone, shake_offset)


func draw_grenade_fallback(canvas: CanvasItem, center: Vector2) -> void:
	canvas.draw_circle(center, 13.0, Color(0.08, 0.075, 0.085, 1.0))
	canvas.draw_arc(center, 10.0, -PI * 0.48, PI * 0.48, 12, Color(0.42, 0.39, 0.34, 1.0), 2.0)
	canvas.draw_arc(center, 10.0, PI * 0.52, PI * 1.48, 12, Color(0.42, 0.39, 0.34, 1.0), 2.0)
	canvas.draw_line(center + Vector2(-10.0, 1.0), center + Vector2(10.0, 1.0), Color(0.20, 0.18, 0.16, 1.0), 2.0)
	canvas.draw_rect(Rect2(center + Vector2(-3.0, -17.0), Vector2(6.0, 7.0)), Color(0.38, 0.22, 0.10, 1.0))
	canvas.draw_line(center + Vector2(0.0, -17.0), center + Vector2(4.0, -21.0), Color(0.18, 0.11, 0.07, 1.0), 3.0)
	canvas.draw_circle(center + Vector2(5.0, -22.0), 2.8, Color(1.0, 0.46, 0.06, 1.0))


func get_grenade_projectile_texture() -> Texture2D:
	if grenade_projectile_texture == null:
		grenade_projectile_texture = ProjectResourceLoader.load_texture(
			POKHWATAN_PROJECTILE_PATH,
			"Missing Pokhwatan projectile texture at %s",
			"Failed to load Pokhwatan projectile texture at %s"
		)
	return grenade_projectile_texture


func _draw_pokhwatan_trail(canvas: CanvasItem, trail: Array, shake_offset: Vector2) -> void:
	var trail_count: int = trail.size()
	if trail_count <= 0:
		return
	var first_index: int = max(0, trail_count - POKHWATAN_TRAIL_POINT_LIMIT)
	var visible_count: int = trail_count - first_index
	for i in range(first_index, trail_count):
		var trail_pos: Variant = trail[i]
		if not (trail_pos is Vector2):
			continue
		var raw_trail_point: Vector2 = trail_pos
		var trail_point: Vector2 = raw_trail_point + shake_offset
		var ratio: float = float(i - first_index + 1) / float(visible_count)
		var stable_variant: int = int(posmod(
			int(floor(raw_trail_point.x)) + int(floor(raw_trail_point.y)),
			POKHWATAN_TRAIL_FRAGMENT_MODULUS
		))
		canvas.draw_circle(trail_point, 2.2 + ratio * 1.8, Color(0.16, 0.13, 0.11, 0.08 + ratio * 0.22))
		if stable_variant == 0:
			var ember_offset := Vector2(-2.0 - ratio * 2.0, 1.0)
			canvas.draw_line(trail_point, trail_point + ember_offset, Color(0.38, 0.28, 0.18, 0.12 + ratio * 0.24), 1.2, true)
			canvas.draw_circle(trail_point + ember_offset, 1.1 + ratio, Color(1.0, 0.36, 0.04, 0.14 + ratio * 0.34))


func _draw_jinroe_tan_trail(canvas: CanvasItem, trail: Array, shake_offset: Vector2) -> void:
	_draw_pokhwatan_trail(canvas, trail, shake_offset)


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

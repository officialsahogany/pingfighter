extends RefCounted

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const ActiveItemCatalog := preload("res://scripts/items/active_item_catalog.gd")
const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const ImpactShockwaveTextureCache := preload("res://scripts/effects/impact_shockwave_texture_cache.gd")

const DYNAMITE_ICON_PATH := ActiveItemCatalog.DYNAMITE_ICON_PATH
const POKRYEOL_HWATONG_PROJECTILE_SHEET_PATH := DYNAMITE_ICON_PATH
const POKRYEOL_HWATONG_BLAST_STAMP_PATH := "res://assets/sprites/effects/items/pokryeol_hwatong/pokryeol_hwatong_blast_stamp_imagegen_v1.png"
const POKRYEOL_HWATONG_EXPLOSION_STYLE := "pokryeol_hwatong"
const POKRYEOL_HWATONG_EXPLOSION_TEXTURE_LAYER_COUNT := 4
const POKRYEOL_HWATONG_STAMP_APPEAR_PROGRESS := 0.04
const POKRYEOL_HWATONG_STAMP_EXPAND_PROGRESS := 0.14
const POKRYEOL_HWATONG_FLASH_EXPAND_PROGRESS := 0.12
const DYNAMITE_DRAW_SIZE := 46.0
const DYNAMITE_PLACED_DRAW_SIZE := 48.0
const DYNAMITE_COUNTDOWN_FRAMES := 420.0
const DYNAMITE_EXPLOSION_RADIUS := 350.0
const DYNAMITE_PARTICLE_ALPHA_CUTOFF := 0.025
const POKRYEOL_HWATONG_TRAIL_POINT_LIMIT := 6

var dynamite_icon_texture: Texture2D
var dynamite_projectile_sheet_texture: Texture2D
var pokryeol_hwatong_blast_stamp_texture: Texture2D
var _pokryeol_hwatong_blast_stamp_load_attempted := false


func prewarm_assets() -> void:
	_touch_texture(get_dynamite_icon_texture())
	_touch_texture(get_dynamite_projectile_sheet_texture())
	ImpactFlareTextureCache.prewarm()
	ImpactShockwaveTextureCache.prewarm()
	_touch_texture(get_pokryeol_hwatong_blast_stamp_texture())


func draw_dynamites(canvas: CanvasItem, dynamites: Array, shake_offset: Vector2) -> void:
	if dynamites.is_empty():
		return
	var texture: Texture2D = get_dynamite_icon_texture()
	for dynamite_value in dynamites:
		if not (dynamite_value is Dictionary):
			continue
		var dynamite: Dictionary = dynamite_value
		_draw_projectile_trail(canvas, dynamite.get("trail", []), shake_offset, 3.0, Color(1.0, 0.62, 0.16, 1.0), 0.50)

		var center: Vector2 = _get_vector2(dynamite, "position", Vector2.ZERO) + shake_offset
		var angle: float = float(dynamite.get("rotation_degrees", 0.0))
		if texture != null:
			_draw_rotated_texture_region(
				canvas,
				texture,
				Rect2(Vector2.ZERO, texture.get_size()),
				center,
				Vector2(DYNAMITE_DRAW_SIZE, DYNAMITE_DRAW_SIZE),
				angle
			)
		else:
			draw_dynamite_fallback(canvas, center, angle, 1.0, false, 0.0)


func draw_placed_dynamites(canvas: CanvasItem, placed_dynamites: Array, shake_offset: Vector2) -> void:
	if placed_dynamites.is_empty():
		return
	var texture: Texture2D = get_dynamite_icon_texture()
	var font: Font = ThemeDB.fallback_font
	for placed_value in placed_dynamites:
		if not (placed_value is Dictionary):
			continue
		var placed: Dictionary = placed_value
		var center: Vector2 = _get_vector2(placed, "position", Vector2.ZERO) + shake_offset
		var countdown: float = float(placed.get("countdown_frames", DYNAMITE_COUNTDOWN_FRAMES))
		var pulse_timer: float = float(placed.get("pulse_timer", 0.0))
		var wobble: float = float(placed.get("wobble_angle", 0.0))
		if countdown < 180.0:
			var blink_speed: float = 0.2 if countdown < 60.0 else 0.1
			if int(pulse_timer * blink_speed) % 2 == 0:
				var warning_radius: float = 20.0 + 5.0 * sin(pulse_timer * 0.3)
				canvas.draw_circle(center, warning_radius, Color(1.0, 0.24, 0.08, 150.0 / 255.0), false, 3.0)

		if texture != null:
			_draw_rotated_texture_region(
				canvas,
				texture,
				Rect2(Vector2.ZERO, texture.get_size()),
				center,
				Vector2(DYNAMITE_PLACED_DRAW_SIZE, DYNAMITE_PLACED_DRAW_SIZE),
				wobble
			)
			_draw_dynamite_flame(canvas, center, wobble, DYNAMITE_PLACED_DRAW_SIZE / DYNAMITE_DRAW_SIZE, countdown)
		else:
			draw_dynamite_fallback(canvas, center, wobble, DYNAMITE_PLACED_DRAW_SIZE / DYNAMITE_DRAW_SIZE, true, countdown)

		if font != null:
			var count_text: String = str(int(floor(countdown / 60.0)) + 1)
			var font_size: int = 24
			var text_size: Vector2 = font.get_string_size(count_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
			var text_pos := center + Vector2(-text_size.x * 0.5, -30.0 + text_size.y * 0.35)
			var bg_rect := Rect2(text_pos - Vector2(5.0, text_size.y - 2.0), text_size + Vector2(10.0, 6.0))
			canvas.draw_rect(bg_rect, Color(50.0 / 255.0, 50.0 / 255.0, 50.0 / 255.0, 200.0 / 255.0))
			canvas.draw_rect(bg_rect, Color(1.0, 100.0 / 255.0, 100.0 / 255.0, 1.0), false, 2.0)
			canvas.draw_string(font, text_pos, count_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color.WHITE)


func draw_dynamite_explosions(canvas: CanvasItem, dynamite_explosions: Array, shake_offset: Vector2) -> void:
	if dynamite_explosions.is_empty():
		return
	for explosion_value in dynamite_explosions:
		if not (explosion_value is Dictionary):
			continue
		var explosion: Dictionary = explosion_value
		var center: Vector2 = _get_vector2(explosion, "position", Vector2.ZERO) + shake_offset
		var progress: float = clamp(float(explosion.get("progress", 0.0)), 0.0, 1.0)
		var shockwave_radius: float = float(explosion.get("shockwave_radius", 0.0))
		var is_pokryeol_hwatong := _is_pokryeol_hwatong_explosion(explosion)
		if is_pokryeol_hwatong:
			_draw_pokryeol_hwatong_backplate(canvas, center, progress)
		if shockwave_radius > 5.0 and progress < 0.6:
			var shock_life: float = max(0.0, 1.0 - progress / 0.6)
			var width: float = max(2.0, 20.0 * (1.0 - progress))
			if is_pokryeol_hwatong:
				ImpactShockwaveTextureCache.draw_full_ring(canvas, center, shockwave_radius + 6.0, Color(1.0, 0.30, 0.06), 0.56 * shock_life)
				ImpactShockwaveTextureCache.draw_full_ring(canvas, center, max(1.0, shockwave_radius - 18.0), Color(1.0, 0.82, 0.24), 0.72 * shock_life)
			else:
				_draw_safe_circle_outline(canvas, center, shockwave_radius + 6.0, Color(1.0, 100.0 / 255.0, 30.0 / 255.0, 70.0 / 255.0 * shock_life), width + 5.0)
				_draw_safe_circle_outline(canvas, center, shockwave_radius - 18.0, Color(1.0, 220.0 / 255.0, 110.0 / 255.0, 150.0 / 255.0 * shock_life), max(2.0, width - 4.0))

		for wave_value in explosion.get("secondary_waves", []):
			if not (wave_value is Dictionary):
				continue
			var wave: Dictionary = wave_value
			var radius: float = float(wave.get("radius", 0.0))
			if radius > 0.0 and radius < DYNAMITE_EXPLOSION_RADIUS:
				var alpha: float = (150.0 / 255.0) * (1.0 - radius / DYNAMITE_EXPLOSION_RADIUS)
				if is_pokryeol_hwatong:
					ImpactShockwaveTextureCache.draw_full_ring(canvas, center, radius, Color(1.0, 0.52, 0.12), alpha)
				else:
					_draw_safe_circle_outline(canvas, center, radius, Color(1.0, 180.0 / 255.0, 80.0 / 255.0, alpha), max(1.0, 8.0 - radius / 40.0))

		if progress < 0.25:
			var flash_progress: float = progress / 0.25
			var flash_alpha: float = 1.0 - flash_progress
			if is_pokryeol_hwatong:
				var outward_flash: float = smoothstep(0.0, 1.0, clamp(progress / POKRYEOL_HWATONG_FLASH_EXPAND_PROGRESS, 0.0, 1.0))
				var flash_radius: float = lerpf(92.0, 255.0, outward_flash)
				ImpactFlareTextureCache.draw_glow(canvas, center, flash_radius, Color(1.0, 0.20, 0.03), 0.62 * flash_alpha)
				ImpactFlareTextureCache.draw_burst(canvas, center, flash_radius * 0.84, Color(1.0, 0.86, 0.32), min(1.0, flash_alpha + 0.08))
			else:
				var flash_radius: float = 150.0 * (1.0 - flash_progress * 0.7)
				canvas.draw_circle(center, flash_radius, Color(1.0, 150.0 / 255.0, 50.0 / 255.0, 0.5 * flash_alpha))
				canvas.draw_circle(center, flash_radius * 0.35, Color(1.0, 1.0, 240.0 / 255.0, min(1.0, flash_alpha + 0.12)))

		_draw_dynamite_smoke_clouds(canvas, explosion.get("smoke_clouds", []), shake_offset)
		_draw_dynamite_sparks(canvas, explosion.get("sparks", []), shake_offset)
		_draw_dynamite_fire_particles(canvas, explosion.get("particles", []), shake_offset)
		if is_pokryeol_hwatong:
			_draw_pokryeol_hwatong_foreground_fragments(canvas, center, progress)


func get_explosion_texture_layer_count(explosion: Dictionary) -> int:
	if not _is_pokryeol_hwatong_explosion(explosion):
		return 0
	return POKRYEOL_HWATONG_EXPLOSION_TEXTURE_LAYER_COUNT if get_pokryeol_hwatong_blast_stamp_texture() != null else 3


func are_explosion_texture_assets_ready() -> bool:
	return (
		ImpactFlareTextureCache.get_glow_texture() != null
		and ImpactFlareTextureCache.get_burst_texture() != null
		and ImpactShockwaveTextureCache.get_full_ring_texture() != null
		and get_pokryeol_hwatong_blast_stamp_texture() != null
	)


func _is_pokryeol_hwatong_explosion(explosion: Dictionary) -> bool:
	return str(explosion.get("explosion_style", "")) == POKRYEOL_HWATONG_EXPLOSION_STYLE


func _draw_pokryeol_hwatong_backplate(canvas: CanvasItem, center: Vector2, progress: float) -> void:
	var stamp_texture: Texture2D = get_pokryeol_hwatong_blast_stamp_texture()
	if stamp_texture == null:
		return
	var appear: float = clamp(progress / POKRYEOL_HWATONG_STAMP_APPEAR_PROGRESS, 0.0, 1.0)
	var linger: float = 1.0 - clamp((progress - 0.42) / 0.38, 0.0, 1.0)
	var stamp_alpha: float = appear * linger
	if stamp_alpha <= 0.01:
		return
	var expansion: float = smoothstep(0.0, 1.0, clamp(progress / POKRYEOL_HWATONG_STAMP_EXPAND_PROGRESS, 0.0, 1.0))
	var stamp_radius: float = DYNAMITE_EXPLOSION_RADIUS * lerpf(0.50, 0.88, expansion)
	ImpactFlareTextureCache.draw_glow(canvas, center, stamp_radius * 0.92, Color(0.82, 0.04, 0.015), 0.34 * stamp_alpha)
	var stamp_size := Vector2.ONE * stamp_radius * 2.0
	canvas.draw_texture_rect(
		stamp_texture,
		Rect2(center - stamp_size * 0.5, stamp_size),
		false,
		Color(1.0, 0.94, 0.82, 0.88 * stamp_alpha)
	)


func _draw_pokryeol_hwatong_foreground_fragments(canvas: CanvasItem, center: Vector2, progress: float) -> void:
	var fragment_life: float = 1.0 - clamp(progress / 0.58, 0.0, 1.0)
	if fragment_life <= 0.01:
		return
	var fragment_progress: float = smoothstep(0.0, 1.0, clamp(progress / 0.30, 0.0, 1.0))
	for index in range(8):
		var angle: float = float(index) * TAU / 8.0 + 0.17
		var direction := Vector2(cos(angle), sin(angle))
		var distance: float = DYNAMITE_EXPLOSION_RADIUS * (0.22 + fragment_progress * (0.34 + float(index % 3) * 0.05))
		var fragment_center: Vector2 = center + direction * distance
		var half_length: float = 8.0 + float(index % 3) * 3.0
		canvas.draw_line(
			fragment_center - direction * half_length,
			fragment_center + direction * half_length,
			Color(0.12, 0.055, 0.025, 0.84 * fragment_life),
			5.0
		)
		canvas.draw_line(
			fragment_center - direction * half_length * 0.65,
			fragment_center + direction * half_length * 0.65,
			Color(0.92, 0.34, 0.07, 0.72 * fragment_life),
			2.0
		)
		if index % 2 == 0:
			ImpactFlareTextureCache.draw_sparkle(canvas, fragment_center, 13.0, Color(1.0, 0.74, 0.20), 0.48 * fragment_life)


func draw_dynamite_fallback(
	canvas: CanvasItem,
	center: Vector2,
	angle_degrees: float,
	scale: float,
	fuse_lit: bool,
	countdown: float
) -> void:
	var angle: float = deg_to_rad(angle_degrees)
	var outer_body := PackedVector2Array([
		_rotated_local(center, Vector2(-13.0, -12.0) * scale, angle),
		_rotated_local(center, Vector2(13.0, -12.0) * scale, angle),
		_rotated_local(center, Vector2(12.0, 13.0) * scale, angle),
		_rotated_local(center, Vector2(-12.0, 13.0) * scale, angle),
	])
	canvas.draw_colored_polygon(outer_body, Color(0.06, 0.05, 0.06, 1.0))
	var inner_body := PackedVector2Array([
		_rotated_local(center, Vector2(-10.5, -9.5) * scale, angle),
		_rotated_local(center, Vector2(10.5, -9.5) * scale, angle),
		_rotated_local(center, Vector2(9.5, 10.5) * scale, angle),
		_rotated_local(center, Vector2(-9.5, 10.5) * scale, angle),
	])
	canvas.draw_colored_polygon(inner_body, Color(0.56, 0.08, 0.06, 1.0))
	for y_offset in [-8.0, 8.0]:
		var left: Vector2 = _rotated_local(center, Vector2(-12.0, y_offset) * scale, angle)
		var right: Vector2 = _rotated_local(center, Vector2(12.0, y_offset) * scale, angle)
		canvas.draw_line(left, right, Color(0.12, 0.11, 0.12, 1.0), max(2.0, 4.0 * scale))
	var sigil_center: Vector2 = _rotated_local(center, Vector2(0.0, 1.0) * scale, angle)
	canvas.draw_circle(sigil_center, 6.0 * scale, Color(0.16, 0.07, 0.03, 1.0))
	canvas.draw_circle(sigil_center, 5.0 * scale, Color(1.0, 0.58, 0.08, 1.0), false, max(1.0, 2.0 * scale))
	canvas.draw_circle(sigil_center, 2.3 * scale, Color(1.0, 0.90, 0.34, 1.0))
	var fuse_start: Vector2 = _rotated_local(center, Vector2(7.0, -11.0) * scale, angle)
	var fuse_end: Vector2 = _rotated_local(center, Vector2(14.0, -19.0) * scale, angle)
	canvas.draw_line(fuse_start, fuse_end, Color(0.08, 0.06, 0.04, 1.0), max(2.0, 3.5 * scale))
	canvas.draw_line(fuse_start, fuse_end, Color(0.48, 0.28, 0.10, 1.0), max(1.0, 1.5 * scale))
	if fuse_lit:
		_draw_dynamite_flame(canvas, center, angle_degrees, scale, countdown)


func get_dynamite_icon_texture() -> Texture2D:
	if dynamite_icon_texture == null:
		dynamite_icon_texture = ProjectResourceLoader.load_texture(
			DYNAMITE_ICON_PATH,
			"Missing dynamite icon at %s",
			"Failed to load dynamite icon at %s"
		)
	return dynamite_icon_texture


func get_dynamite_projectile_sheet_texture() -> Texture2D:
	if dynamite_projectile_sheet_texture == null:
		dynamite_projectile_sheet_texture = get_dynamite_icon_texture()
	return dynamite_projectile_sheet_texture


func get_pokryeol_hwatong_blast_stamp_texture() -> Texture2D:
	if not _pokryeol_hwatong_blast_stamp_load_attempted:
		_pokryeol_hwatong_blast_stamp_load_attempted = true
		pokryeol_hwatong_blast_stamp_texture = ProjectResourceLoader.load_texture(
			POKRYEOL_HWATONG_BLAST_STAMP_PATH,
			"Missing Pokryeol Hwatong blast stamp at %s",
			"Failed to load Pokryeol Hwatong blast stamp at %s"
		)
	return pokryeol_hwatong_blast_stamp_texture


func _draw_projectile_trail(canvas: CanvasItem, trail: Array, shake_offset: Vector2, radius: float, color: Color, alpha_scale: float) -> void:
	var trail_count: int = trail.size()
	if trail_count <= 0:
		return
	var first_index: int = max(0, trail_count - POKRYEOL_HWATONG_TRAIL_POINT_LIMIT)
	var visible_count: int = trail_count - first_index
	for i in range(first_index, trail_count):
		var point_value: Variant = trail[i]
		if not (point_value is Vector2):
			continue
		var normalized_age: float = float(i - first_index + 1) / float(visible_count)
		var alpha: float = alpha_scale * normalized_age
		var point_radius: float = radius * lerpf(0.48, 1.0, normalized_age)
		canvas.draw_circle(point_value + shake_offset, point_radius + 1.2, Color(0.72, 0.07, 0.02, alpha * 0.34))
		canvas.draw_circle(point_value + shake_offset, point_radius, Color(color.r, color.g, color.b, alpha))


func _draw_safe_circle_outline(canvas: CanvasItem, center: Vector2, radius: float, color: Color, width: float) -> void:
	if radius <= 1.0 or width <= 0.0 or color.a <= 0.0:
		return
	var safe_width: float = min(width, max(1.0, radius * 0.85))
	canvas.draw_circle(center, radius, color, false, safe_width)


func _draw_dynamite_smoke_clouds(canvas: CanvasItem, smoke_clouds: Array, shake_offset: Vector2) -> void:
	for cloud_value in smoke_clouds:
		if not (cloud_value is Dictionary):
			continue
		var cloud: Dictionary = cloud_value
		var life_frames: float = float(cloud.get("life_frames", 0.0))
		var max_life_frames: float = max(1.0, float(cloud.get("max_life_frames", 36.0)))
		var life: float = clamp(life_frames / max_life_frames, 0.0, 1.0)
		if life <= DYNAMITE_PARTICLE_ALPHA_CUTOFF:
			continue
		var center: Vector2 = _get_vector2(cloud, "position", Vector2.ZERO) + shake_offset
		var size: float = max(1.0, float(cloud.get("size", 20.0)))
		for i in range(2):
			var radius: float = max(1.0, size - float(i) * size / 2.5)
			var gray: float = (62.0 + float(i) * 32.0) / 255.0
			var alpha: float = (120.0 / 255.0) * life / float(i + 1)
			canvas.draw_circle(center, radius, Color(gray, gray, gray, alpha))


func _draw_dynamite_sparks(canvas: CanvasItem, sparks: Array, shake_offset: Vector2) -> void:
	for spark_value in sparks:
		if not (spark_value is Dictionary):
			continue
		var spark: Dictionary = spark_value
		var life_frames: float = float(spark.get("life_frames", 0.0))
		var max_life_frames: float = max(1.0, float(spark.get("max_life_frames", 20.0)))
		var life: float = clamp(life_frames / max_life_frames, 0.0, 1.0)
		if life <= DYNAMITE_PARTICLE_ALPHA_CUTOFF:
			continue
		var pos: Vector2 = _get_vector2(spark, "position", Vector2.ZERO) + shake_offset
		var vel: Vector2 = _get_vector2(spark, "velocity", Vector2.ZERO)
		var tail: Vector2 = pos - vel * 0.3
		var color := Color(1.0, 230.0 / 255.0, 180.0 / 255.0, life)
		canvas.draw_line(pos, tail, Color(color.r, color.g, color.b, color.a * 0.5), 1.0)
		canvas.draw_circle(pos, 2.5, color)


func _draw_dynamite_fire_particles(canvas: CanvasItem, particles: Array, shake_offset: Vector2) -> void:
	for particle_value in particles:
		if not (particle_value is Dictionary):
			continue
		var particle: Dictionary = particle_value
		var life_frames: float = float(particle.get("life_frames", 0.0))
		var max_life_frames: float = max(1.0, float(particle.get("max_life_frames", 30.0)))
		var life: float = clamp(life_frames / max_life_frames, 0.0, 1.0)
		if life <= DYNAMITE_PARTICLE_ALPHA_CUTOFF:
			continue
		var center: Vector2 = _get_vector2(particle, "position", Vector2.ZERO) + shake_offset
		var size: float = max(1.0, float(particle.get("size", 3.0)))
		var color_type: String = str(particle.get("color_type", "fire"))
		var color := Color(1.0, 120.0 / 255.0 + 100.0 / 255.0 * life, 30.0 / 255.0 * life, life * life)
		if color_type == "spark":
			color = Color(1.0, 230.0 / 255.0 + 25.0 / 255.0 * life, 180.0 / 255.0 + 75.0 / 255.0 * life, life * life)
		elif color_type == "ember":
			color = Color(200.0 / 255.0 + 55.0 / 255.0 * life, 60.0 / 255.0 + 60.0 / 255.0 * life, 20.0 / 255.0 * life, life * life)
		if color.a > 0.08:
			canvas.draw_circle(center, size + 1.5, Color(color.r, color.g * 0.5, color.b * 0.5, color.a * 0.28))
		canvas.draw_circle(center, size, color)


func _draw_dynamite_flame(canvas: CanvasItem, center: Vector2, angle_degrees: float, scale: float, countdown: float) -> void:
	var fuse_progress: float = clamp(countdown / DYNAMITE_COUNTDOWN_FRAMES, 0.0, 1.0)
	var fuse_tip: Vector2 = Vector2(
		lerpf(9.0, 14.0, fuse_progress),
		lerpf(-13.0, -19.0, fuse_progress)
	) * scale
	var flame_center: Vector2 = _rotated_local(center, fuse_tip, deg_to_rad(angle_degrees))
	var flame_intensity: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.02)
	canvas.draw_circle(flame_center, 4.0 * scale, Color(flame_intensity, 150.0 / 255.0 * flame_intensity, 50.0 / 255.0, 1.0))
	canvas.draw_circle(flame_center, 2.0 * scale, Color(1.0, 1.0, 150.0 / 255.0, 1.0))
	for i in range(1):
		var jitter := Vector2(sin(countdown * 0.31 + float(i)) * 2.4, cos(countdown * 0.27 + float(i)) * 1.6)
		canvas.draw_circle(
			flame_center + jitter * scale,
			max(1.0, scale),
			Color(1.0, 200.0 / 255.0, 100.0 / 255.0, 0.9)
		)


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
		texture.get_width()

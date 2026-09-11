extends RefCounted

# Player-facing geometry and CPU composition for the compatibility-owned
# `starpoint` reward. The runtime ID stays stable, while every renderer uses
# this violet soul-orb presentation for 무혼: a glassy amethyst sphere with a
# turning soul haze inside, a lavender-white core, a lit rim and two glints.
# The pickup fallback, the absorption trail, the HUD nameplate icon and the
# result-screen reward all draw through `draw_soul_orb` so one reward never
# splits into two looks; the GPU path (`starpoint_drop.gdshader`) mirrors the
# same layer recipe and offsets in orb-radius units.

const ORB_POLYGON_SEGMENTS := 24
const GLINT_ELLIPSE_SEGMENTS := 12
const KEY_LIGHT_DIR := Vector2(-0.55, -0.62)
# Ten o'clock elongated highlight and four o'clock counter glint, matching the
# shader's `glint_delta` / `glint2_delta` offsets.
const PRIMARY_GLINT_OFFSET := Vector2(-0.36, -0.40)
const PRIMARY_GLINT_RADII := Vector2(0.26, 0.12)
const PRIMARY_GLINT_ANGLE := -0.65
const SECONDARY_GLINT_OFFSET := Vector2(0.34, 0.42)
const SECONDARY_GLINT_RADIUS := 0.075
const CORE_OFFSET := Vector2(0.0, 0.06)
const KEY_LIGHT_DIR3 := Vector3(-0.55, -0.62, 0.56)
const BACK_LIGHT_DIR3 := Vector3(0.62, 0.70, 0.35)
# Baked orb texture: the sphere body, core, rim and glints rendered once at
# prewarm with the same math as the GPU shader so immediate-mode consumers
# (result screen, HUD icon, absorption trail) get shader-grade shading from
# one textured quad. The orb fills BAKE_ORB_RADIUS_NORM of the half-size so
# the anti-aliased rim never touches the texture edge.
const BAKE_TEXTURE_SIZE := 128
const BAKE_ORB_RADIUS_NORM := 0.875


static func orb_polygon_points(
	center: Vector2,
	radius: float,
	segments: int = ORB_POLYGON_SEGMENTS
) -> PackedVector2Array:
	if radius <= 0.0:
		return PackedVector2Array()
	var count: int = maxi(8, segments)
	var points := PackedVector2Array()
	points.resize(count)
	for index in range(count):
		var angle: float = TAU * float(index) / float(count)
		points[index] = center + Vector2(cos(angle), sin(angle)) * radius
	return points


static func closed_polyline_points(points: PackedVector2Array) -> PackedVector2Array:
	if points.is_empty():
		return PackedVector2Array()
	var closed: PackedVector2Array = points.duplicate()
	closed.append(points[0])
	return closed


# Tilted ellipse used for the primary specular glint. `radii` are absolute
# pixel half-axes; `angle` tilts the long axis.
static func glint_ellipse_points(
	center: Vector2,
	radii: Vector2,
	angle: float,
	segments: int = GLINT_ELLIPSE_SEGMENTS
) -> PackedVector2Array:
	if radii.x <= 0.0 or radii.y <= 0.0:
		return PackedVector2Array()
	var count: int = maxi(6, segments)
	var ca: float = cos(angle)
	var sa: float = sin(angle)
	var points := PackedVector2Array()
	points.resize(count)
	for index in range(count):
		var t: float = TAU * float(index) / float(count)
		var local := Vector2(cos(t) * radii.x, sin(t) * radii.y)
		points[index] = center + Vector2(ca * local.x - sa * local.y, sa * local.x + ca * local.y)
	return points


# Shared CPU composition of the soul orb body. Colours are straight palette
# colours; `alpha` scales every layer so callers with faded state pass one
# multiplier instead of five pre-faded colours. Layer order mirrors the GPU
# shader: limb-shaded body -> turning soul haze -> back-lit rim -> lavender
# core -> thin lit rim -> specular glints. Aura discs stay with the caller
# (the pickup fallback and the result screen size them differently).
static func draw_soul_orb(
	canvas: CanvasItem,
	center: Vector2,
	radius: float,
	fill: Color,
	haze: Color,
	rim: Color,
	core: Color,
	alpha: float,
	glow_intensity: float,
	phase: float,
	rim_width: float = -1.0,
	detector_bonus: bool = false,
	orb_texture: Texture2D = null
) -> void:
	if canvas == null or radius <= 0.0 or alpha <= 0.001:
		return
	var safe_alpha: float = clampf(alpha, 0.0, 1.0)
	var safe_glow: float = clampf(glow_intensity, 0.0, 1.4)

	if detector_bonus:
		canvas.draw_arc(center, radius * 1.10, 0.0, TAU, 32, Color(0.42, 0.96, 1.0, safe_alpha * 0.62), maxf(2.2, radius * 0.28), true)

	if orb_texture != null:
		# Prewarmed bake: one textured quad carries body shading, core, rim and
		# glints; only the living haze and the core pulse are drawn per frame.
		var half: float = radius / BAKE_ORB_RADIUS_NORM
		canvas.draw_texture_rect(
			orb_texture,
			Rect2(center - Vector2.ONE * half, Vector2.ONE * half * 2.0),
			false,
			Color(1.0, 1.0, 1.0, safe_alpha)
		)
		_draw_soul_haze(canvas, center, radius, haze, safe_alpha * 0.82, phase)
		var pulse: float = 0.88 + 0.12 * sin(phase * 3.4)
		var core_center: Vector2 = center + CORE_OFFSET * radius
		canvas.draw_circle(core_center, radius * 0.30, Color(core.r, core.g, core.b, safe_alpha * 0.22 * pulse * lerpf(0.82, 1.0, safe_glow)))
		return

	# Vector fallback for frames before the bake exists (early boot, headless).
	# Body: dark limb disc, then lit discs stepping toward the key light so the
	# sphere reads as glass instead of a flat purple sticker.
	var limb_color := Color(fill.r * 0.34, fill.g * 0.34, fill.b * 0.34, safe_alpha)
	canvas.draw_circle(center, radius, limb_color)
	var light_dir: Vector2 = KEY_LIGHT_DIR.normalized()
	var lit_steps: int = 4
	for step in range(lit_steps):
		var t: float = float(step + 1) / float(lit_steps)
		var step_radius: float = radius * lerpf(0.90, 0.46, t)
		var step_center: Vector2 = center + light_dir * radius * lerpf(0.04, 0.24, t)
		var lit: float = lerpf(0.62, 1.12, t)
		canvas.draw_circle(step_center, step_radius, Color(fill.r * lit, fill.g * lit, fill.b * lit, safe_alpha))

	_draw_soul_haze(canvas, center, radius, haze, safe_alpha, phase)

	# Back-lit rim on the lower right gives the sphere its volume.
	var back_color := Color(haze.r, haze.g, haze.b, safe_alpha * 0.50)
	canvas.draw_arc(center, radius * 0.88, 0.25, 1.55, 10, back_color, maxf(1.0, radius * 0.13), true)

	# Lavender-white soul core settled slightly below centre.
	var core_center: Vector2 = center + CORE_OFFSET * radius
	var core_steps: int = 4
	for step in range(core_steps):
		var t: float = float(step) / float(core_steps - 1)
		var core_radius: float = radius * lerpf(0.42, 0.14, t)
		var core_alpha: float = safe_alpha * lerpf(0.16, 0.92, t) * lerpf(0.82, 1.0, safe_glow)
		canvas.draw_circle(core_center, core_radius, Color(core.r, core.g, core.b, core_alpha))
	canvas.draw_circle(core_center, maxf(1.0, radius * 0.11), Color(1.0, 1.0, 1.0, safe_alpha * 0.85))

	# Thin lit rim, brighter toward the key light.
	var rim_line_width: float = rim_width if rim_width > 0.0 else maxf(1.4, radius * 0.12)
	var rim_dark := Color(rim.r * 0.62, rim.g * 0.62, rim.b * 0.62, safe_alpha)
	canvas.draw_arc(center, radius, 0.0, TAU, 40, rim_dark, rim_line_width, true)
	var key_angle: float = atan2(light_dir.y, light_dir.x)
	canvas.draw_arc(center, radius, key_angle - 1.35, key_angle + 1.35, 18, Color(rim.r, rim.g, rim.b, safe_alpha), rim_line_width, true)

	# Specular glints.
	var glint_points: PackedVector2Array = glint_ellipse_points(
		center + PRIMARY_GLINT_OFFSET * radius,
		PRIMARY_GLINT_RADII * radius,
		PRIMARY_GLINT_ANGLE
	)
	if not glint_points.is_empty():
		canvas.draw_colored_polygon(glint_points, Color(1.0, 0.99, 1.0, safe_alpha * 0.92))
	canvas.draw_circle(center + SECONDARY_GLINT_OFFSET * radius, maxf(0.8, radius * SECONDARY_GLINT_RADIUS), Color(0.98, 0.96, 1.0, safe_alpha * 0.55))


# Soul haze: two lobes turning inside the glass, kept off the rim. Shared by
# the textured and vector branches so the animation reads the same.
static func _draw_soul_haze(
	canvas: CanvasItem,
	center: Vector2,
	radius: float,
	haze: Color,
	alpha: float,
	phase: float
) -> void:
	var haze_spin: float = phase * 0.9
	# Three nested passes per lobe (wide/faint -> narrow/brighter) give the
	# band a soft cross-section instead of a hard-edged ring segment.
	for lobe in range(2):
		var lobe_start: float = haze_spin + float(lobe) * PI
		for pass_index in range(3):
			var pass_t: float = float(pass_index) / 2.0
			var band_width: float = maxf(1.0, radius * lerpf(0.34, 0.12, pass_t))
			var band_alpha: float = alpha * lerpf(0.10, 0.20, pass_t)
			var span: float = lerpf(1.75, 1.25, pass_t)
			var band_start: float = lobe_start + (1.55 - span) * 0.5
			canvas.draw_arc(center, radius * 0.56, band_start, band_start + span, 10, Color(haze.r, haze.g, haze.b, band_alpha), band_width, true)
	for pass_index in range(2):
		var pass_t: float = float(pass_index)
		var inner_width: float = maxf(1.0, radius * lerpf(0.22, 0.10, pass_t))
		var inner_alpha: float = alpha * lerpf(0.10, 0.16, pass_t)
		canvas.draw_arc(center, radius * 0.34, -haze_spin * 0.7, -haze_spin * 0.7 + 2.2, 8, Color(haze.r, haze.g, haze.b, inner_alpha), inner_width, true)


# Bake the static orb layers with the same math as starpoint_drop.gdshader.
# Prewarm-only: never call from a draw path (GRT-003). Straight alpha.
static func bake_orb_image(
	fill: Color,
	haze: Color,
	rim: Color,
	core: Color,
	size: int = BAKE_TEXTURE_SIZE
) -> Image:
	var texture_size: int = maxi(16, size)
	var img := Image.create(texture_size, texture_size, false, Image.FORMAT_RGBA8)
	var half: float = float(texture_size) * 0.5
	var orb_radius: float = BAKE_ORB_RADIUS_NORM
	var aa: float = 1.25 / half
	var key_light: Vector3 = KEY_LIGHT_DIR3.normalized()
	var back_light: Vector3 = BACK_LIGHT_DIR3.normalized()
	var fill_rgb := Vector3(fill.r, fill.g, fill.b)
	var haze_rgb := Vector3(haze.r, haze.g, haze.b)
	var rim_rgb := Vector3(rim.r, rim.g, rim.b)
	var core_rgb := Vector3(core.r, core.g, core.b)
	var white := Vector3(1.0, 1.0, 1.0)
	var outline_width: float = orb_radius * 0.075
	var glint_center: Vector2 = PRIMARY_GLINT_OFFSET * orb_radius
	var glint_scale: Vector2 = PRIMARY_GLINT_RADII * orb_radius
	var glint_ca: float = cos(PRIMARY_GLINT_ANGLE)
	var glint_sa: float = sin(PRIMARY_GLINT_ANGLE)
	var glint2_center: Vector2 = SECONDARY_GLINT_OFFSET * orb_radius
	for y in range(texture_size):
		for x in range(texture_size):
			var p := Vector2((float(x) + 0.5) / half - 1.0, (float(y) + 0.5) / half - 1.0)
			var r: float = p.length()
			var d: float = r - orb_radius
			var orb_mask: float = 1.0 - smoothstep(-aa, aa, d)
			var t: float = clampf(r / orb_radius, 0.0, 1.0)
			var normal := Vector3(p.x / orb_radius, p.y / orb_radius, sqrt(maxf(0.0, 1.0 - t * t)))
			var lambert: float = clampf(normal.dot(key_light), 0.0, 1.0)
			var limb: float = smoothstep(0.55, 1.0, t)
			var col: Vector3 = (fill_rgb * 0.42).lerp(fill_rgb * 1.12, lambert)
			col = col.lerp(fill_rgb * 0.30, limb * 0.7)
			var rim_light: float = pow(clampf(normal.dot(back_light), 0.0, 1.0), 3.0) * limb
			col += haze_rgb * rim_light * 0.55
			var core_p: Vector2 = p - CORE_OFFSET * orb_radius
			var core_metric: float = core_p.length() / orb_radius
			var core_glow: float = exp(-core_metric * core_metric * 9.0)
			col = col.lerp(core_rgb, core_glow * 0.88 * orb_mask)
			var core_dot: float = 1.0 - smoothstep(0.10, 0.22, core_metric)
			col = col.lerp(white, core_dot * 0.85 * orb_mask)
			var outline_mask: float = 1.0 - smoothstep(outline_width - aa, outline_width + aa, absf(d))
			var rim_shade: float = 0.55 + 0.45 * lambert
			col = col.lerp(rim_rgb * rim_shade, outline_mask)
			var glint_delta: Vector2 = p - glint_center
			var glint_rot := Vector2(
				glint_ca * glint_delta.x - glint_sa * glint_delta.y,
				glint_sa * glint_delta.x + glint_ca * glint_delta.y
			)
			var glint_metric: float = Vector2(glint_rot.x / glint_scale.x, glint_rot.y / glint_scale.y).length()
			var glint: float = 1.0 - smoothstep(0.55, 1.0, glint_metric)
			col = col.lerp(Vector3(1.0, 0.99, 1.0), glint * 0.92)
			var glint2: float = 1.0 - smoothstep(orb_radius * 0.05, orb_radius * 0.10, (p - glint2_center).length())
			col = col.lerp(Vector3(0.98, 0.96, 1.0), glint2 * 0.55)
			var alpha: float = maxf(orb_mask, maxf(outline_mask, glint * 0.92))
			img.set_pixel(x, y, Color(clampf(col.x, 0.0, 1.0), clampf(col.y, 0.0, 1.0), clampf(col.z, 0.0, 1.0), alpha))
	return img


static func smooth_closed_polygon_points(
	anchors: PackedVector2Array,
	subdivisions: int = 3
) -> PackedVector2Array:
	if anchors.size() < 3:
		return anchors.duplicate()
	var steps: int = max(1, subdivisions)
	var result := PackedVector2Array()
	var count: int = anchors.size()
	for index in range(count):
		var p0: Vector2 = anchors[(index - 1 + count) % count]
		var p1: Vector2 = anchors[index]
		var p2: Vector2 = anchors[(index + 1) % count]
		var p3: Vector2 = anchors[(index + 2) % count]
		for step in range(steps):
			result.append(_hermite_point(p0, p1, p2, p3, float(step) / float(steps)))
	return result


static func smooth_open_polyline_points(
	anchors: PackedVector2Array,
	subdivisions: int = 4
) -> PackedVector2Array:
	if anchors.size() < 2:
		return anchors.duplicate()
	var steps: int = max(1, subdivisions)
	var result := PackedVector2Array()
	for index in range(anchors.size() - 1):
		var p0: Vector2 = anchors[max(0, index - 1)]
		var p1: Vector2 = anchors[index]
		var p2: Vector2 = anchors[index + 1]
		var p3: Vector2 = anchors[min(anchors.size() - 1, index + 2)]
		for step in range(steps):
			result.append(_hermite_point(p0, p1, p2, p3, float(step) / float(steps)))
	result.append(anchors[anchors.size() - 1])
	return result


static func _hermite_point(
	p0: Vector2,
	p1: Vector2,
	p2: Vector2,
	p3: Vector2,
	t: float
) -> Vector2:
	var t2: float = t * t
	var t3: float = t2 * t
	var tangent_in: Vector2 = (p2 - p0) * 0.36
	var tangent_out: Vector2 = (p3 - p1) * 0.36
	return (
		p1 * (2.0 * t3 - 3.0 * t2 + 1.0)
		+ tangent_in * (t3 - 2.0 * t2 + t)
		+ p2 * (-2.0 * t3 + 3.0 * t2)
		+ tangent_out * (t3 - t2)
	)

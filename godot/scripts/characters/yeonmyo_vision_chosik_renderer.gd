extends RefCounted

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")

const CHEST_SIZE := Vector2(46.0, 34.0)
const ELLIPSE_SEGMENTS := 24
# The smoke is a stack of baked textures (no per-frame triangulated circles,
# GRT-066). The veil is a round disc with a uniform narrow feather; it is drawn
# 1/0.975 of the contact radius so its visibility edge (composited alpha
# SMOKE_VISIBLE_COVERAGE) lands on the contact circle within a fraction of a
# pixel at every radius and angle. Every other layer stays inside the circle.
const PUFF_TEXTURE_SIZE := 64
const VEIL_TEXTURE_SIZE := 128
const VEIL_EDGE_START := 0.93
const VEIL_DRAW_SCALE := 1.0 / 0.975
const SMOKE_VISIBLE_COVERAGE := 0.08
const QUAD_LOG_CAPACITY := 18
const QUAD_LOG_STRIDE := 10
# The rim billows draw the hazard edge, so LOD never thins them (the shipped
# 72 FPS cap already runs severe LOD); only the interior layers shed puffs.
const RIM_BILLOW_COUNT := 8
const RIM_BILLOW_RADIUS_RATIO := 0.44
const INNER_PUFF_LOD_COUNTS := [4, 3, 2]
const INNER_PUFF_RADIUS_RATIO := 0.42
const INNER_PUFF_OFFSET_RATIO := 0.30
const VENT_PLUME_LOD_COUNTS := [4, 3, 2]
const VENT_PLUME_PERIOD_SEC := 1.5
const GOLDEN_ANGLE := 2.39996
# Mid-tone plum greys: they lift a dark field and veil a bright one, so the cloud
# reads on every stage without neon violet (docs/art/art_direction.md).
const SMOKE_VEIL_COLOR := Color(0.40, 0.32, 0.46, 0.30)
const SMOKE_INNER_COLOR := Color(0.50, 0.42, 0.58, 0.24)
const SMOKE_BILLOW_COLOR := Color(0.58, 0.48, 0.66, 0.32)
const SMOKE_PLUME_COLOR := Color(0.78, 0.70, 0.86, 0.30)
const SMOKE_CORE_COLOR := Color(0.86, 0.80, 0.92, 0.18)

static var _puff_texture: Texture2D = null
static var _puff_image: Image = null
static var _veil_texture: Texture2D = null
static var _veil_image: Image = null

# Draw diagnostics for seals: submitted quad count, the union of the clipped
# rects, and a preallocated log of every submitted quad (dest, source, alpha,
# texture kind) so a seal can composite what was really drawn.
var last_smoke_quad_count := 0
var last_smoke_drawn_bounds := Rect2()
var _quad_log := PackedFloat32Array()


func _init() -> void:
	# The owning state builds this renderer during battle loading, so the one-time
	# bakes never land on the first visible smoke frame.
	if _puff_texture == null:
		_puff_image = _bake_puff_image()
		_puff_texture = _linear_canvas_texture(_puff_image)
	if _veil_texture == null:
		_veil_image = _bake_veil_image()
		_veil_texture = _linear_canvas_texture(_veil_image)
	_quad_log.resize(QUAD_LOG_CAPACITY * QUAD_LOG_STRIDE)


func get_puff_texture() -> Texture2D:
	return _puff_texture


# Seal helper (never called at runtime): composited MIX alpha of the smoke quads
# submitted by the last draw at a game-space point, sampled like the GPU does
# (bilinear, clamp-to-edge) from the same baked images.
func get_smoke_coverage_at(point: Vector2) -> float:
	var transmitted := 1.0
	for index in range(mini(last_smoke_quad_count, QUAD_LOG_CAPACITY)):
		var base := index * QUAD_LOG_STRIDE
		var dest := Rect2(_quad_log[base], _quad_log[base + 1], _quad_log[base + 2], _quad_log[base + 3])
		if not dest.has_point(point):
			continue
		var source := Rect2(_quad_log[base + 4], _quad_log[base + 5], _quad_log[base + 6], _quad_log[base + 7])
		var image: Image = _veil_image if int(_quad_log[base + 9]) == 1 else _puff_image
		var texel := source.position + (point - dest.position) / dest.size * source.size
		transmitted *= 1.0 - float(_quad_log[base + 8]) * _sample_alpha_bilinear(image, texel)
	return 1.0 - transmitted


func draw(canvas: CanvasItem, snapshot: Dictionary, shake_offset: Vector2 = Vector2.ZERO) -> void:
	if canvas == null:
		return
	var phase := str(snapshot.get("phase", "idle"))
	var chest_pos := _as_vector2(snapshot.get("chest_pos", Vector2.ZERO), Vector2.ZERO) + shake_offset
	if phase == "throw":
		var ground_pos := _as_vector2(snapshot.get("throw_ground_pos", chest_pos), chest_pos) + shake_offset
		var height := maxf(0.0, float(snapshot.get("throw_height", 0.0)))
		_draw_throw_shadow(canvas, ground_pos, height)
		_draw_chest(
			canvas,
			chest_pos,
			0.0,
			float(snapshot.get("throw_rotation", 0.0)),
			float(snapshot.get("throw_scale", 1.0))
		)
		return
	if phase == "open":
		_draw_smoke(canvas, snapshot, chest_pos, shake_offset)
	var landing_ratio := clampf(
		float(snapshot.get("landing_elapsed", 1.0))
		/ maxf(0.001, float(snapshot.get("landing_settle_duration", 0.34))),
		0.0,
		1.0
	)
	var settle_strength := 1.0 - landing_ratio
	var settle_rotation := sin(landing_ratio * PI * 4.0) * 0.16 * settle_strength
	var settle_scale := Vector2(
		1.0 + settle_strength * 0.12,
		1.0 - settle_strength * 0.10
	)
	_draw_ground_shadow(canvas, chest_pos, 1.0 - settle_strength * 0.18)
	_draw_chest(
		canvas,
		chest_pos + Vector2(0.0, sin(landing_ratio * PI) * -5.0 * settle_strength),
		clampf(float(snapshot.get("smoke_elapsed", 0.0)) / 0.18, 0.0, 1.0) if phase == "open" else 0.0,
		settle_rotation,
		settle_scale
	)


func _draw_throw_shadow(canvas: CanvasItem, ground_pos: Vector2, height: float) -> void:
	var height_ratio := clampf(height / 150.0, 0.0, 1.0)
	var shadow_scale := 1.0 - height_ratio * 0.42
	_draw_ellipse(
		canvas,
		ground_pos,
		Vector2(22.0 * shadow_scale, 22.0 * shadow_scale * 0.45),
		Color(0.03, 0.01, 0.05, 0.30 - height_ratio * 0.14)
	)


func _draw_ground_shadow(canvas: CanvasItem, pos: Vector2, scale: float) -> void:
	_draw_ellipse(
		canvas,
		pos + Vector2(0.0, 15.0),
		Vector2(24.0 * scale, 24.0 * scale * 0.42),
		Color(0.03, 0.01, 0.05, 0.26)
	)


func _draw_chest(
	canvas: CanvasItem,
	center: Vector2,
	open_ratio: float,
	rotation: float,
	scale_value: Variant
) -> void:
	var scale := Vector2.ONE
	if scale_value is Vector2:
		scale = scale_value
	else:
		scale *= float(scale_value)
	# This renderer runs inside BattleSceneDrawer's playfield transform. Never
	# replace that shared CanvasItem state: transform every local chest vertex
	# directly instead so following effects retain game_offset/render_scale.
	var direction := Vector2(cos(rotation), sin(rotation))
	var perpendicular := Vector2(-direction.y, direction.x)
	var body_rect := Rect2(-CHEST_SIZE * 0.5, CHEST_SIZE)
	_draw_transformed_rect(
		canvas,
		body_rect,
		center,
		direction,
		perpendicular,
		scale,
		Color(0.18, 0.07, 0.22, 0.98),
		Color(0.72, 0.43, 0.82, 0.94),
		3.0
	)
	var lid_y := lerpf(body_rect.position.y - 8.0, body_rect.position.y - 24.0, open_ratio)
	var lid_height := lerpf(14.0, 10.0, open_ratio)
	if open_ratio > 0.0:
		var mouth_rect := Rect2(
			Vector2(body_rect.position.x + 2.0, body_rect.position.y - 4.0),
			Vector2(body_rect.size.x - 4.0, 10.0)
		)
		_draw_transformed_rect(
			canvas,
			mouth_rect,
			center,
			direction,
			perpendicular,
			scale,
			Color(0.05, 0.01, 0.08, 1.0),
			Color(0.80, 0.38, 0.94, 0.70),
			2.0
		)
	var lid_rect := Rect2(
		Vector2(body_rect.position.x - 2.0, lid_y),
		Vector2(CHEST_SIZE.x + 4.0, lid_height)
	)
	_draw_transformed_rect(
		canvas,
		lid_rect,
		center,
		direction,
		perpendicular,
		scale,
		Color(0.29, 0.09, 0.36, 1.0),
		Color(0.87, 0.62, 0.91, 0.96),
		2.0
	)
	_draw_transformed_rect(
		canvas,
		Rect2(Vector2(-4.0, -2.0), Vector2(8.0, 12.0)),
		center,
		direction,
		perpendicular,
		scale,
		Color(0.92, 0.74, 0.28, 1.0)
	)
	canvas.draw_colored_polygon(
		_build_transformed_ellipse_points(
			Vector2(0.0, 2.0),
			Vector2(2.2, 2.2),
			center,
			direction,
			perpendicular,
			scale
		),
		Color(0.30, 0.12, 0.08, 1.0)
	)


func _draw_ellipse(canvas: CanvasItem, center: Vector2, radius: Vector2, color: Color) -> void:
	canvas.draw_colored_polygon(
		_build_transformed_ellipse_points(
			Vector2.ZERO,
			radius,
			center,
			Vector2.RIGHT,
			Vector2.DOWN,
			Vector2.ONE
		),
		color
	)


func _draw_transformed_rect(
	canvas: CanvasItem,
	rect: Rect2,
	center: Vector2,
	direction: Vector2,
	perpendicular: Vector2,
	scale: Vector2,
	fill_color: Color,
	outline_color: Color = Color.TRANSPARENT,
	outline_width: float = 0.0
) -> void:
	var points := PackedVector2Array([
		_transform_local_point(rect.position, center, direction, perpendicular, scale),
		_transform_local_point(Vector2(rect.end.x, rect.position.y), center, direction, perpendicular, scale),
		_transform_local_point(rect.end, center, direction, perpendicular, scale),
		_transform_local_point(Vector2(rect.position.x, rect.end.y), center, direction, perpendicular, scale),
	])
	canvas.draw_colored_polygon(points, fill_color)
	if outline_width <= 0.0 or outline_color.a <= 0.0:
		return
	var closed_points := PackedVector2Array(points)
	closed_points.append(points[0])
	canvas.draw_polyline(closed_points, outline_color, outline_width, true)


func _build_transformed_ellipse_points(
	local_center: Vector2,
	radius: Vector2,
	center: Vector2,
	direction: Vector2,
	perpendicular: Vector2,
	scale: Vector2
) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(ELLIPSE_SEGMENTS):
		var angle := TAU * float(index) / float(ELLIPSE_SEGMENTS)
		var local_point := local_center + Vector2(cos(angle) * radius.x, sin(angle) * radius.y)
		points.append(_transform_local_point(local_point, center, direction, perpendicular, scale))
	return points


func _transform_local_point(
	local_point: Vector2,
	center: Vector2,
	direction: Vector2,
	perpendicular: Vector2,
	scale: Vector2
) -> Vector2:
	return (
		center
		+ direction * local_point.x * scale.x
		+ perpendicular * local_point.y * scale.y
	)


func _draw_smoke(canvas: CanvasItem, snapshot: Dictionary, chest_pos: Vector2, shake_offset: Vector2) -> void:
	last_smoke_quad_count = 0
	last_smoke_drawn_bounds = Rect2()
	var radius := float(snapshot.get("smoke_radius", 0.0))
	var alpha := clampf(float(snapshot.get("smoke_alpha", 0.0)), 0.0, 1.0)
	if _puff_texture == null or _veil_texture == null or radius <= 0.0 or alpha <= 0.0:
		return
	var center := _as_vector2(snapshot.get("smoke_center", chest_pos), chest_pos) + shake_offset
	var field_size := _as_vector2(snapshot.get("field_size", Vector2(760.0, 750.0)), Vector2(760.0, 750.0))
	# Immediate draws are not clipped by a host; keep the cloud inside the field so
	# a chest near a wall never paints over the pillars or the top HUD band.
	var clip := Rect2(shake_offset, field_size)
	var visual_time := float(snapshot.get("visual_time", 0.0))
	var smoke_elapsed := float(snapshot.get("smoke_elapsed", 0.0))
	var lod_level := _get_lod_level()

	# Veil: the whole hazard disc as a thin ink wash whose visible edge is the
	# contact circle.
	var veil_radius := radius * VEIL_DRAW_SCALE
	_draw_clipped_quad(canvas, center, Vector2(veil_radius, veil_radius), _with_alpha(SMOKE_VEIL_COLOR, alpha), clip, 1)
	# Inner body: overlapping puffs fill the disc so it reads as one cloud mass.
	var inner_count := int(INNER_PUFF_LOD_COUNTS[lod_level])
	for index in range(inner_count):
		var inner_radius := radius * INNER_PUFF_RADIUS_RATIO
		var inner_angle := float(index) * TAU / float(inner_count) + 0.6 + visual_time * 0.05
		_draw_clipped_quad(
			canvas,
			center + Vector2.from_angle(inner_angle) * radius * INNER_PUFF_OFFSET_RATIO,
			Vector2(inner_radius, inner_radius * 0.90),
			_with_alpha(SMOKE_INNER_COLOR, alpha),
			clip,
			0
		)
	# Rim billows: round puffs whose outer edges touch the radius from inside, so
	# the widening edge reads without pushing the visible boundary outward.
	for index in range(RIM_BILLOW_COUNT):
		var breathe := 1.0 + 0.06 * sin(visual_time * 1.7 + float(index) * 1.3)
		var billow_radius := radius * RIM_BILLOW_RADIUS_RATIO * breathe
		var angle := float(index) * GOLDEN_ANGLE + visual_time * (0.10 if index % 2 == 0 else -0.08)
		var billow_center := center + Vector2.from_angle(angle) * (radius - billow_radius)
		_draw_clipped_quad(
			canvas,
			billow_center,
			Vector2(billow_radius, billow_radius),
			_with_alpha(SMOKE_BILLOW_COLOR, alpha),
			clip,
			0
		)
	# Vent plumes: cyclic puffs rising out of the chest mouth while it vents.
	var plume_count := int(VENT_PLUME_LOD_COUNTS[lod_level])
	for index in range(plume_count):
		var stagger := VENT_PLUME_PERIOD_SEC * float(index) / float(plume_count)
		var age := fmod(smoke_elapsed + stagger, VENT_PLUME_PERIOD_SEC) / VENT_PLUME_PERIOD_SEC
		var plume_radius := lerpf(8.0, radius * 0.34, age)
		var drift := Vector2(sin(float(index) * 1.9) * radius * 0.20 * age, -radius * 0.50 * age)
		_draw_clipped_quad(
			canvas,
			center + drift,
			Vector2(plume_radius, plume_radius),
			_with_alpha(SMOKE_PLUME_COLOR, alpha * sin(age * PI)),
			clip,
			0
		)
	_draw_clipped_quad(
		canvas,
		center,
		Vector2(radius * 0.30, radius * 0.26),
		_with_alpha(SMOKE_CORE_COLOR, alpha),
		clip,
		0
	)


# kind 0 = ink puff, 1 = round veil.
func _draw_clipped_quad(
	canvas: CanvasItem,
	quad_center: Vector2,
	quad_radius: Vector2,
	color: Color,
	clip: Rect2,
	kind: int
) -> void:
	if color.a <= 0.002 or quad_radius.x <= 0.5 or quad_radius.y <= 0.5:
		return
	var dest := Rect2(quad_center - quad_radius, quad_radius * 2.0)
	var visible := dest.intersection(clip)
	if visible.size.x <= 0.5 or visible.size.y <= 0.5:
		return
	# Crop the source region with the destination so clipped quads keep their
	# texel mapping instead of squashing the whole texture into the visible part.
	var texture_side := float(VEIL_TEXTURE_SIZE if kind == 1 else PUFF_TEXTURE_SIZE)
	var texture_size := Vector2(texture_side, texture_side)
	var source := Rect2(
		(visible.position - dest.position) / dest.size * texture_size,
		visible.size / dest.size * texture_size
	)
	canvas.draw_texture_rect_region(_veil_texture if kind == 1 else _puff_texture, visible, source, color)
	if last_smoke_quad_count < QUAD_LOG_CAPACITY:
		var base := last_smoke_quad_count * QUAD_LOG_STRIDE
		_quad_log[base] = visible.position.x
		_quad_log[base + 1] = visible.position.y
		_quad_log[base + 2] = visible.size.x
		_quad_log[base + 3] = visible.size.y
		_quad_log[base + 4] = source.position.x
		_quad_log[base + 5] = source.position.y
		_quad_log[base + 6] = source.size.x
		_quad_log[base + 7] = source.size.y
		_quad_log[base + 8] = color.a
		_quad_log[base + 9] = float(kind)
	last_smoke_drawn_bounds = visible if last_smoke_quad_count == 0 else last_smoke_drawn_bounds.merge(visible)
	last_smoke_quad_count += 1


func _get_lod_level() -> int:
	var quality := BattleRenderQuality.effect_scale()
	if quality < 0.66:
		return 2
	if quality < 0.85:
		return 1
	return 0


static func _with_alpha(color: Color, alpha_scale: float) -> Color:
	return Color(color.r, color.g, color.b, color.a * clampf(alpha_scale, 0.0, 1.0))


static func _sample_alpha_bilinear(image: Image, texel: Vector2) -> float:
	var size := image.get_size()
	var x := texel.x - 0.5
	var y := texel.y - 0.5
	var x0 := int(floor(x))
	var y0 := int(floor(y))
	var fx := x - float(x0)
	var fy := y - float(y0)
	var a00 := image.get_pixel(clampi(x0, 0, size.x - 1), clampi(y0, 0, size.y - 1)).a
	var a10 := image.get_pixel(clampi(x0 + 1, 0, size.x - 1), clampi(y0, 0, size.y - 1)).a
	var a01 := image.get_pixel(clampi(x0, 0, size.x - 1), clampi(y0 + 1, 0, size.y - 1)).a
	var a11 := image.get_pixel(clampi(x0 + 1, 0, size.x - 1), clampi(y0 + 1, 0, size.y - 1)).a
	return lerpf(lerpf(a00, a10, fx), lerpf(a01, a11, fx), fy)


static func _linear_canvas_texture(image: Image) -> Texture2D:
	var texture := CanvasTexture.new()
	texture.diffuse_texture = ImageTexture.create_from_image(image)
	# The battle shell draws with a NEAREST filter and these textures are magnified
	# up to ~13 screen px per texel; filter on the CanvasTexture so the feather
	# stays smooth without touching the shared CanvasItem filter.
	texture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return texture


# Round veil disc: a faint interior wash that fades out before the edge band, so
# the narrow feather (VEIL_EDGE_START..1.0) is identical in every direction.
static func _bake_veil_image() -> Image:
	var image := Image.create(VEIL_TEXTURE_SIZE, VEIL_TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	var half := float(VEIL_TEXTURE_SIZE) * 0.5
	for y in range(VEIL_TEXTURE_SIZE):
		for x in range(VEIL_TEXTURE_SIZE):
			var offset := (Vector2(float(x) + 0.5, float(y) + 0.5) - Vector2(half, half)) / half
			var distance := offset.length()
			var alpha := 0.0
			if distance < 1.0:
				var wash := (
					0.5
					+ 0.25 * sin(offset.x * 4.3 + offset.y * 1.9 + 0.4)
					+ 0.25 * sin(offset.y * 5.1 - offset.x * 2.2 + 1.3)
				)
				var interior := lerpf(0.78 + 0.22 * wash, 1.0, smoothstep(0.80, VEIL_EDGE_START, distance))
				alpha = (1.0 - smoothstep(VEIL_EDGE_START, 1.0, distance)) * interior
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return image


# White ink-wash puff: a soft body with low-frequency cartesian turbulence (no
# angular term, so repeated puffs show no pinwheel seams) whose wispy edge
# feathers to zero exactly at the quad radius. Tinted per layer by the draw colour.
static func _bake_puff_image() -> Image:
	var image := Image.create(PUFF_TEXTURE_SIZE, PUFF_TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	var half := float(PUFF_TEXTURE_SIZE) * 0.5
	for y in range(PUFF_TEXTURE_SIZE):
		for x in range(PUFF_TEXTURE_SIZE):
			var offset := (Vector2(float(x) + 0.5, float(y) + 0.5) - Vector2(half, half)) / half
			var distance := offset.length()
			var alpha := 0.0
			if distance < 1.0:
				var billow := (
					0.5
					+ 0.25 * sin(offset.x * 6.1 + offset.y * 2.3 + 1.7)
					+ 0.25 * sin(offset.y * 7.4 - offset.x * 3.1 + 0.6)
				)
				var grain := 0.5 + 0.5 * sin((offset.x + offset.y) * 9.3 + billow * 3.0)
				var edge := 1.0 - smoothstep(0.62 + 0.14 * billow, 1.0, distance)
				var body := 0.55 + 0.30 * billow + 0.15 * grain
				alpha = clampf(edge * body * (1.0 - distance * 0.25), 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return image


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback

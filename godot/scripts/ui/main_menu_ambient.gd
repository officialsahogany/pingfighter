extends Control

# Subtle ambient effects layered on top of the static main-menu background.
# Rendered back-to-front in _draw():
#   1. Color drift -- full-screen tint slowly drifting between midnight indigo
#      and cyan-blue on a ~20 sec cycle.
#   2. Sky twinkling -- 24 small point-lights in the upper ~33% of the screen
#      blink at independent random periods (spirit embers in the storm clouds).
#   3. Sky silhouettes -- occasional crows crossing the moonlit sky band.
#   4. Spirit motes -- slow-rising white/gold motes in the gate fog.
#   5. Logo glint -- slow prismatic highlight strokes clipped to the
#      baked-in 환격전 title pixels plus a masked gate-seam breath.
#   6. Vignette breathing -- soft radial corner darken that breathes +/-5% on
#      a 6 sec cycle (cinematic focus).
# All layers are intentionally low-alpha so the scene reads as "잔잔".

const MainMenuAmbientMaskData := preload("res://scripts/ui/main_menu_ambient_mask_data.gd")
const MainMenuAmbientProjection := preload("res://scripts/ui/main_menu_ambient_projection.gd")
const MainMenuAmbientState := preload("res://scripts/ui/main_menu_ambient_state.gd")
const BAKED_MASK_DATA: MainMenuAmbientMaskData = preload(
	"res://assets/ui/main_menu/main_menu_ambient_masks.res"
)
const BAKED_VIGNETTE_TEXTURE: ImageTexture = preload(
	"res://assets/ui/main_menu/main_menu_ambient_vignette.res"
)
const FOG_LEFT_TEXTURE: Texture2D = preload("res://assets/ui/main_menu/main_menu_fog_left.png")
const FOG_RIGHT_TEXTURE: Texture2D = preload("res://assets/ui/main_menu/main_menu_fog_right.png")
const FOG_LOWER_TEXTURE: Texture2D = preload("res://assets/ui/main_menu/main_menu_fog_lower.png")

const PARTICLE_COUNT := MainMenuAmbientState.PARTICLE_COUNT
const GLINT_PERIOD_SEC := 9.2
const GLINT_SWEEP_DURATION_SEC := 3.15
const GLINT_TILT_DEG := 15.0
const GLINT_INITIAL_PHASE_SEC := 0.55
const GLINT_VISIBLE_ALPHA_SCALE := 0.68
const GLINT_CORE_WIDTH := 1.6
const GLINT_GLOW_WIDTH := 5.0
const GLINT_SPARKLE_COUNT := 54
const GLINT_SPARKLE_BAND_PX := 42.0
const GLINT_SPARKLE_FADE_BAND_PX := 76.0
const GLINT_SPARKLE_MIN_ALPHA := 0.004
const GLINT_SPARKLE_TWINKLE_SPEED := 2.2
const BACKGROUND_SOURCE_SIZE := MainMenuAmbientProjection.BACKGROUND_SOURCE_SIZE
const LOGO_GLINT_SOURCE_RECT := MainMenuAmbientProjection.LOGO_GLINT_SOURCE_RECT
const LOGO_ORB_EFFECT_SOURCE_RECT := MainMenuAmbientProjection.LOGO_ORB_EFFECT_SOURCE_RECT
const LOGO_ORB_SOURCE_CENTER := MainMenuAmbientProjection.LOGO_ORB_SOURCE_CENTER
const GATE_IDLE_LIGHT_SCALE := 0.825
const GATE_IDLE_BREATH_PERIOD_SEC := 3.5
const GATE_IDLE_BREATH_AMPLITUDE := 0.08
const GATE_LIGHT_GRADIENT_BANDS := 18
const LOGO_ORB_SPARKLE_COUNT := 34
const LOGO_ORB_SPARKLE_SWEEP_FADE_PX := 92.0
const LOGO_ORB_SPARKLE_ORB_FADE_PX := 145.0
const LOGO_ORB_SPARKLE_TWINKLE_SPEED := 1.85
const LOGO_LETTER_SAMPLE_STEP_PX := 1.35
const FALLBACK_VIEW_SIZE := Vector2(2020.0, 1246.0)

const COLOR_DRIFT_PERIOD_SEC := 20.0
const COLOR_DRIFT_TINT_COOL := Color(0.16, 0.30, 0.56, 1.0)
const COLOR_DRIFT_TINT_WARM := Color(0.28, 0.55, 0.68, 1.0)
const COLOR_DRIFT_ALPHA := 0.040

const VIGNETTE_BREATH_PERIOD_SEC := 6.0
const VIGNETTE_BASE_STRENGTH := 0.22
const VIGNETTE_BREATH_AMPLITUDE := 0.05
const SKY_BAND_RATIO := MainMenuAmbientState.SKY_BAND_RATIO
const SKY_LIGHT_COUNT := MainMenuAmbientState.SKY_LIGHT_COUNT
const SKY_LIGHT_BASE_ALPHA := 0.55

var _ambient_state: MainMenuAmbientState = MainMenuAmbientState.new()
var particles: Array[Dictionary]:
	get: return _ambient_state.particles
	set(value): _ambient_state.particles = value
var sky_lights: Array[Dictionary]:
	get: return _ambient_state.sky_lights
	set(value): _ambient_state.sky_lights = value
var silhouettes: Array[Dictionary]:
	get: return _ambient_state.silhouettes
	set(value): _ambient_state.silhouettes = value
var next_silhouette_spawn_time: float:
	get: return _ambient_state.next_silhouette_spawn_time
	set(value): _ambient_state.next_silhouette_spawn_time = value
var vignette_texture: ImageTexture = null
var elapsed_time: float:
	get: return _ambient_state.elapsed_time
	set(value): _ambient_state.elapsed_time = value
var rng: RandomNumberGenerator:
	get: return _ambient_state.rng
	set(value): _ambient_state.rng = value
var intro_reveal_active: bool = true
var logo_letter_mask: PackedByteArray = PackedByteArray()
var logo_orb_effect_mask: PackedByteArray = PackedByteArray()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ambient_state.seed_rng()
	_seed_particles(true)
	_seed_sky_lights()
	_schedule_next_silhouette()
	vignette_texture = _build_vignette_texture()
	_build_logo_letter_mask()
	set_process(false)


func _exit_tree() -> void:
	set_process(false)
	vignette_texture = null
	logo_letter_mask = PackedByteArray()
	logo_orb_effect_mask = PackedByteArray()
	if _ambient_state != null:
		_ambient_state.clear_runtime_state()
	_ambient_state = null


func _process(delta: float) -> void:
	if intro_reveal_active:
		return
	if delta < 0.0:
		delta = 0.0
	elapsed_time += delta
	_update_particles(delta)
	_update_silhouettes(delta)
	queue_redraw()


func _draw() -> void:
	if intro_reveal_active:
		return
	var view_size := _view_size()
	_draw_color_drift(view_size)
	_draw_sky_lights(view_size)
	_draw_silhouettes(view_size)
	_draw_moving_fog(view_size)
	_draw_particles(view_size)
	_draw_gate_light_breath(view_size)
	_draw_glint(view_size)
	_draw_vignette(view_size)


# --- Particles ------------------------------------------------------------


func _seed_particles(scatter_initial: bool) -> void:
	_ambient_state.seed_particles(_view_size(), scatter_initial)


func _make_particle(view_size: Vector2, scatter_initial: bool) -> Dictionary:
	return _ambient_state.make_particle(view_size, scatter_initial)


func _update_particles(delta: float) -> void:
	_ambient_state.update_particles(delta, _view_size())


func _draw_particles(_particle_view_size: Vector2) -> void:
	for p in particles:
		var t: float = float(p["age"]) / float(p["lifetime"])
		var alpha: float = 1.0
		if t < 0.18:
			alpha = t / 0.18
		elif t > 0.72:
			alpha = (1.0 - t) / 0.28
		alpha = clampf(alpha, 0.0, 1.0) * 0.58
		if alpha < 0.02:
			continue
		var base_color: Color
		if String(p["kind"]) == "white":
			base_color = Color(0.94, 0.96, 1.0, alpha)
		else:
			base_color = Color(1.0, 0.74, 0.34, alpha)
		var pos := Vector2(float(p["x"]), float(p["y"]))
		var r: float = float(p["size"])
		var halo_color := Color(base_color.r, base_color.g, base_color.b, base_color.a * 0.30)
		draw_circle(pos, r * 2.4, halo_color)
		draw_circle(pos, r, base_color)


# --- Low-frequency fog parallax -----------------------------------------


func _draw_moving_fog(view_size: Vector2) -> void:
	for entry in [
		{"id": &"left", "texture": FOG_LEFT_TEXTURE},
		{"id": &"right", "texture": FOG_RIGHT_TEXTURE},
		{"id": &"lower", "texture": FOG_LOWER_TEXTURE},
	]:
		var spec := MainMenuAmbientProjection.fog_layer_draw_spec(entry["id"], elapsed_time, view_size)
		if spec.is_empty():
			continue
		var texture: Texture2D = entry["texture"]
		var draw_rect: Rect2 = spec["rect"]
		var alpha: float = spec["alpha"]
		draw_texture_rect(texture, draw_rect, false, Color(1.0, 1.0, 1.0, alpha))


# --- Logo glint sweep -----------------------------------------------------


func _draw_glint(view_size: Vector2) -> void:
	if logo_letter_mask.is_empty() and logo_orb_effect_mask.is_empty():
		return
	var logo_rect := _logo_glint_rect(view_size)
	if logo_rect.size.x <= 4.0 or logo_rect.size.y <= 4.0:
		return
	var phase: float = fposmod(elapsed_time, GLINT_PERIOD_SEC)
	if phase > GLINT_SWEEP_DURATION_SEC:
		return
	var progress: float = phase / GLINT_SWEEP_DURATION_SEC
	var sweep_curve: float = sin(progress * PI)  # 0 -> 1 -> 0 smooth
	if sweep_curve < 0.01:
		return
	var sweep_y_top: float = logo_rect.position.y
	var sweep_y_bot: float = logo_rect.end.y
	var band_half_width: float = logo_rect.size.x * 0.055
	var travel: float = logo_rect.size.x + band_half_width * 4.0
	var center_x: float = logo_rect.position.x - band_half_width * 2.0 + progress * travel
	var angle_rad: float = deg_to_rad(GLINT_TILT_DEG)
	var tilt_x: float = (sweep_y_bot - sweep_y_top) * tan(angle_rad)
	var slice_count: int = 22
	for i in slice_count:
		var ti: float = (float(i) / float(slice_count - 1) - 0.5) * 2.0
		var slice_falloff: float = pow(1.0 - absf(ti), 1.35)
		var alpha: float = slice_falloff * sweep_curve * 0.34 * GLINT_VISIBLE_ALPHA_SCALE
		if alpha < 0.01:
			continue
		var glow_color := Color(1.0, 0.72, 0.24, alpha * 0.18)
		var prism_color := Color(0.70, 0.92, 1.0, alpha * 0.10)
		var gold_color := Color(1.0, 0.90, 0.55, alpha * 0.22)
		var core_color := Color(1.0, 0.98, 0.88, alpha * 0.32)
		var slice_x: float = center_x + ti * band_half_width
		var pt_top := Vector2(slice_x, sweep_y_top)
		var pt_bot := Vector2(slice_x + tilt_x, sweep_y_bot)
		var clipped_line := _clipped_line_to_rect(pt_top, pt_bot, logo_rect)
		if clipped_line.size() < 2:
			continue
		_draw_logo_letter_masked_line(clipped_line[0], clipped_line[1], glow_color, GLINT_GLOW_WIDTH, view_size)
		_draw_logo_letter_masked_line(clipped_line[0], clipped_line[1], prism_color, GLINT_GLOW_WIDTH * 0.62, view_size)
		_draw_logo_letter_masked_line(clipped_line[0], clipped_line[1], gold_color, GLINT_GLOW_WIDTH * 0.42, view_size)
		_draw_logo_letter_masked_line(clipped_line[0], clipped_line[1], core_color, GLINT_CORE_WIDTH, view_size)
	_draw_logo_letter_sparkles(view_size, logo_rect, center_x, tilt_x, sweep_curve)
	_draw_logo_orb_effects(view_size, center_x, tilt_x, sweep_curve)


func _logo_glint_rect(view_size: Vector2) -> Rect2:
	return MainMenuAmbientProjection.source_rect_to_screen(LOGO_GLINT_SOURCE_RECT, view_size)


func _logo_orb_effect_rect(view_size: Vector2) -> Rect2:
	return MainMenuAmbientProjection.source_rect_to_screen(LOGO_ORB_EFFECT_SOURCE_RECT, view_size)


func _background_image_rect(view_size: Vector2) -> Rect2:
	return MainMenuAmbientProjection.background_image_rect(view_size)


func _background_source_scale(view_size: Vector2) -> Vector2:
	return MainMenuAmbientProjection.background_source_scale(view_size)


func _source_to_screen(source_pos: Vector2, view_size: Vector2) -> Vector2:
	return MainMenuAmbientProjection.source_to_screen(source_pos, view_size)


func _screen_to_source(screen_pos: Vector2, view_size: Vector2) -> Vector2:
	return MainMenuAmbientProjection.screen_to_source(screen_pos, view_size)


func _intersect_rect(a: Rect2, b: Rect2) -> Rect2:
	return MainMenuAmbientProjection.intersect_rect(a, b)


func _clipped_line_to_rect(line_start: Vector2, line_end: Vector2, rect: Rect2) -> PackedVector2Array:
	return MainMenuAmbientProjection.clipped_line_to_rect(line_start, line_end, rect)


func _draw_logo_letter_masked_line(
	line_start: Vector2,
	line_end: Vector2,
	color: Color,
	width: float,
	view_size: Vector2
) -> void:
	var delta := line_end - line_start
	var length: float = delta.length()
	if length <= 0.5:
		return
	var step_count: int = max(2, int(ceil(length / LOGO_LETTER_SAMPLE_STEP_PX)))
	var drawing_segment := false
	var segment_start := line_start
	var last_visible_point := line_start
	for sample_index in range(step_count + 1):
		var t: float = float(sample_index) / float(step_count)
		var point := line_start + delta * t
		var is_sample_visible := _is_logo_letter_screen_point(point, view_size)
		if is_sample_visible:
			if not drawing_segment:
				segment_start = point
				drawing_segment = true
			last_visible_point = point
		elif drawing_segment:
			if segment_start.distance_to(last_visible_point) >= 0.5:
				draw_line(segment_start, last_visible_point, color, width, true)
			drawing_segment = false
	if drawing_segment and segment_start.distance_to(last_visible_point) >= 0.5:
		draw_line(segment_start, last_visible_point, color, width, true)


func _draw_logo_letter_sparkles(
	view_size: Vector2,
	logo_rect: Rect2,
	center_x: float,
	tilt_x: float,
	sweep_curve: float
) -> void:
	var source_scale_vec := _background_source_scale(view_size)
	var source_scale: float = minf(source_scale_vec.x, source_scale_vec.y)
	if source_scale <= 0.0:
		return
	for i in range(GLINT_SPARKLE_COUNT * 2):
		var sparkle_seed: float = float(i) + 1.0
		var source_pos := Vector2(
			LOGO_GLINT_SOURCE_RECT.position.x + _hash01(sparkle_seed * 12.9898) * LOGO_GLINT_SOURCE_RECT.size.x,
			LOGO_GLINT_SOURCE_RECT.position.y + _hash01(sparkle_seed * 78.233) * LOGO_GLINT_SOURCE_RECT.size.y
		)
		if not _is_logo_letter_source_pixel(source_pos):
			continue
		var screen_pos := _source_to_screen(source_pos, view_size)
		if not logo_rect.has_point(screen_pos):
			continue
		var y_ratio: float = clampf((screen_pos.y - logo_rect.position.y) / maxf(1.0, logo_rect.size.y), 0.0, 1.0)
		var sweep_x_at_y: float = center_x + tilt_x * y_ratio
		var dist: float = absf(screen_pos.x - sweep_x_at_y)
		if dist > GLINT_SPARKLE_FADE_BAND_PX:
			continue
		var band_fade: float = _sparkle_fade_curve(1.0 - dist / GLINT_SPARKLE_FADE_BAND_PX)
		var twinkle: float = _sparkle_fade_curve(0.5 + 0.5 * sin(elapsed_time * GLINT_SPARKLE_TWINKLE_SPEED + sparkle_seed * 2.17))
		var life_fade: float = _sparkle_fade_curve(sweep_curve)
		var alpha: float = clampf(band_fade * life_fade * lerpf(0.50, 1.0, twinkle) * 0.92, 0.0, 0.88)
		if alpha < GLINT_SPARKLE_MIN_ALPHA:
			continue
		var size_fade: float = _sparkle_fade_curve(alpha / 0.88)
		var radius: float = (1.4 + _hash01(sparkle_seed * 37.719) * 2.4) * source_scale * lerpf(0.05, 1.0, size_fade)
		var color := Color(0.62, 0.96, 1.0, alpha)
		if _hash01(sparkle_seed * 5.371) > 0.68:
			color = Color(1.0, 0.78, 0.25, alpha)
		elif _hash01(sparkle_seed * 9.917) > 0.58:
			color = Color(0.80, 0.94, 1.0, alpha)
		draw_circle(screen_pos, radius * 1.75, Color(color.r, color.g, color.b, color.a * 0.22))
		draw_line(screen_pos - Vector2(radius * 2.2, 0.0), screen_pos + Vector2(radius * 2.2, 0.0), color, maxf(0.04, radius * 0.42), true)
		draw_line(screen_pos - Vector2(0.0, radius * 1.8), screen_pos + Vector2(0.0, radius * 1.8), Color(1.0, 1.0, 1.0, alpha * 0.78), maxf(0.04, radius * 0.34), true)


func _draw_gate_light_breath(view_size: Vector2) -> void:
	if logo_orb_effect_mask.is_empty():
		return
	var gate_rect := _logo_orb_effect_rect(view_size)
	if gate_rect.size.x <= 4.0 or gate_rect.size.y <= 4.0:
		return
	var gate_center := _source_to_screen(LOGO_ORB_SOURCE_CENTER, view_size)
	var breath_wave := sin(elapsed_time * TAU / GATE_IDLE_BREATH_PERIOD_SEC)
	var breath_scale := GATE_IDLE_LIGHT_SCALE * (1.0 + GATE_IDLE_BREATH_AMPLITUDE * breath_wave)
	var breath_alpha := 0.18 * breath_scale
	var line_start := Vector2(gate_center.x, gate_rect.position.y)
	var line_end := Vector2(gate_center.x, gate_rect.end.y)
	_draw_gate_light_gradient_line(line_start, line_end, Color(0.18, 0.78, 1.0, breath_alpha * 0.42), 22.0, view_size)
	_draw_gate_light_gradient_line(line_start, line_end, Color(0.88, 0.98, 1.0, breath_alpha), 4.0, view_size)
	var source_scale_vec := _background_source_scale(view_size)
	var source_scale := minf(source_scale_vec.x, source_scale_vec.y)
	draw_circle(gate_center, 48.0 * source_scale, Color(0.16, 0.72, 1.0, breath_alpha * 0.12))
	draw_circle(gate_center, 22.0 * source_scale, Color(0.82, 0.97, 1.0, breath_alpha * 0.10))


func _draw_gate_light_gradient_line(
	line_start: Vector2,
	line_end: Vector2,
	color: Color,
	width: float,
	view_size: Vector2
) -> void:
	var delta := line_end - line_start
	for band_index in GATE_LIGHT_GRADIENT_BANDS:
		var start_t := float(band_index) / float(GATE_LIGHT_GRADIENT_BANDS)
		var end_t := float(band_index + 1) / float(GATE_LIGHT_GRADIENT_BANDS)
		var band_start := line_start + delta * start_t
		var band_end := line_start + delta * end_t
		var source_mid_y := _screen_to_source((band_start + band_end) * 0.5, view_size).y
		var weight := MainMenuAmbientProjection.gate_light_vertical_weight(source_mid_y)
		_draw_logo_orb_masked_line(
			band_start,
			band_end,
			Color(color.r, color.g, color.b, color.a * weight),
			width,
			view_size
		)


func _draw_logo_orb_effects(view_size: Vector2, center_x: float, tilt_x: float, sweep_curve: float) -> void:
	if logo_orb_effect_mask.is_empty():
		return
	var orb_rect := _logo_orb_effect_rect(view_size)
	if orb_rect.size.x <= 4.0 or orb_rect.size.y <= 4.0:
		return
	var source_scale_vec := _background_source_scale(view_size)
	var source_scale: float = minf(source_scale_vec.x, source_scale_vec.y)
	var orb_center := _source_to_screen(LOGO_ORB_SOURCE_CENTER, view_size)
	var sweep_line_start := Vector2(
		_logo_orb_sweep_x_at_y(orb_rect.position.y, orb_center.y, center_x, tilt_x, orb_rect),
		orb_rect.position.y
	)
	var sweep_line_end := Vector2(
		_logo_orb_sweep_x_at_y(orb_rect.end.y, orb_center.y, center_x, tilt_x, orb_rect),
		orb_rect.end.y
	)
	var clipped_line := _clipped_line_to_rect(sweep_line_start, sweep_line_end, orb_rect)
	if clipped_line.size() >= 2:
		var orb_alpha: float = sweep_curve * GLINT_VISIBLE_ALPHA_SCALE
		_draw_logo_orb_masked_line(clipped_line[0], clipped_line[1], Color(0.22, 0.94, 1.0, orb_alpha * 0.30), 10.0, view_size)
		_draw_logo_orb_masked_line(clipped_line[0], clipped_line[1], Color(0.42, 0.74, 1.0, orb_alpha * 0.26), 6.2, view_size)
		_draw_logo_orb_masked_line(clipped_line[0], clipped_line[1], Color(1.0, 0.86, 0.42, orb_alpha * 0.20), 4.2, view_size)
		_draw_logo_orb_masked_line(clipped_line[0], clipped_line[1], Color(1.0, 1.0, 1.0, orb_alpha * 0.54), 2.2, view_size)
	_draw_logo_orb_sparkles(view_size, orb_rect, orb_center, source_scale, center_x, tilt_x, sweep_curve)


func _draw_logo_orb_masked_line(
	line_start: Vector2,
	line_end: Vector2,
	color: Color,
	width: float,
	view_size: Vector2
) -> void:
	var delta := line_end - line_start
	var length: float = delta.length()
	if length <= 0.5:
		return
	var step_count: int = max(2, int(ceil(length / LOGO_LETTER_SAMPLE_STEP_PX)))
	var drawing_segment := false
	var segment_start := line_start
	var last_visible_point := line_start
	for sample_index in range(step_count + 1):
		var t: float = float(sample_index) / float(step_count)
		var point := line_start + delta * t
		var is_sample_visible := _is_logo_orb_effect_screen_point(point, view_size)
		if is_sample_visible:
			if not drawing_segment:
				segment_start = point
				drawing_segment = true
			last_visible_point = point
		elif drawing_segment:
			if segment_start.distance_to(last_visible_point) >= 0.5:
				draw_line(segment_start, last_visible_point, color, width, true)
			drawing_segment = false
	if drawing_segment and segment_start.distance_to(last_visible_point) >= 0.5:
		draw_line(segment_start, last_visible_point, color, width, true)


func _draw_logo_orb_sparkles(
	view_size: Vector2,
	orb_rect: Rect2,
	orb_center: Vector2,
	source_scale: float,
	center_x: float,
	tilt_x: float,
	sweep_curve: float
) -> void:
	for i in range(LOGO_ORB_SPARKLE_COUNT * 3):
		var sparkle_seed: float = float(i) + 2.0
		var source_pos := Vector2(
			LOGO_ORB_EFFECT_SOURCE_RECT.position.x + _hash01(sparkle_seed * 19.113) * LOGO_ORB_EFFECT_SOURCE_RECT.size.x,
			LOGO_ORB_EFFECT_SOURCE_RECT.position.y + _hash01(sparkle_seed * 43.771) * LOGO_ORB_EFFECT_SOURCE_RECT.size.y
		)
		if not _is_logo_orb_effect_source_pixel(source_pos):
			continue
		var screen_pos := _source_to_screen(source_pos, view_size)
		if not orb_rect.has_point(screen_pos):
			continue
		var sweep_x_at_y: float = _logo_orb_sweep_x_at_y(screen_pos.y, orb_center.y, center_x, tilt_x, orb_rect)
		var dist_from_sweep: float = absf(screen_pos.x - sweep_x_at_y)
		var dist_from_orb: float = screen_pos.distance_to(orb_center)
		var sweep_fade: float = _sparkle_fade_curve(1.0 - dist_from_sweep / (LOGO_ORB_SPARKLE_SWEEP_FADE_PX * source_scale))
		var orb_fade: float = _sparkle_fade_curve(1.0 - dist_from_orb / (LOGO_ORB_SPARKLE_ORB_FADE_PX * source_scale))
		var twinkle: float = _sparkle_fade_curve(0.5 + 0.5 * sin(elapsed_time * LOGO_ORB_SPARKLE_TWINKLE_SPEED + sparkle_seed))
		var life_fade: float = _sparkle_fade_curve(sweep_curve)
		var sweep_alpha: float = sweep_fade * life_fade
		var orb_alpha: float = orb_fade * life_fade * lerpf(0.42, 1.0, twinkle)
		var alpha: float = clampf(maxf(sweep_alpha, orb_alpha) * 0.95, 0.0, 0.92)
		if alpha < GLINT_SPARKLE_MIN_ALPHA:
			continue
		var size_fade: float = _sparkle_fade_curve(alpha / 0.92)
		var radius: float = (1.6 + _hash01(sparkle_seed * 31.79) * 3.2) * source_scale * lerpf(0.05, 1.0, size_fade)
		var color := Color(0.54, 0.92, 1.0, alpha)
		if _hash01(sparkle_seed * 7.71) > 0.70:
			color = Color(1.0, 0.72, 0.24, alpha)
		elif _hash01(sparkle_seed * 9.37) > 0.56:
			color = Color(0.76, 0.94, 1.0, alpha)
		draw_circle(screen_pos, radius * 2.0, Color(color.r, color.g, color.b, color.a * 0.20))
		draw_line(screen_pos - Vector2(radius * 2.5, 0.0), screen_pos + Vector2(radius * 2.5, 0.0), color, maxf(0.04, radius * 0.38), true)
		draw_line(screen_pos - Vector2(0.0, radius * 2.0), screen_pos + Vector2(0.0, radius * 2.0), Color(1.0, 1.0, 1.0, alpha * 0.70), maxf(0.04, radius * 0.30), true)


func _logo_sweep_x_at_y(screen_y: float, logo_rect: Rect2, center_x: float, tilt_x: float) -> float:
	return MainMenuAmbientProjection.sweep_x_at_y(screen_y, logo_rect, center_x, tilt_x)


func _logo_orb_sweep_x_at_y(
	screen_y: float,
	orb_center_y: float,
	center_x: float,
	tilt_x: float,
	orb_rect: Rect2
) -> float:
	return MainMenuAmbientProjection.orb_sweep_x_at_y(
		screen_y,
		orb_center_y,
		center_x,
		tilt_x,
		orb_rect
	)


func _sparkle_fade_curve(raw_amount: float) -> float:
	return MainMenuAmbientProjection.sparkle_fade_curve(raw_amount)


func _build_logo_letter_mask() -> void:
	logo_letter_mask.clear()
	logo_orb_effect_mask.clear()
	if not BAKED_MASK_DATA.is_valid_for(
		MainMenuAmbientProjection.LOGO_LETTER_MASK_RECT,
		MainMenuAmbientProjection.LOGO_ORB_MASK_RECT
	):
		push_warning("Main-menu ambient mask resource does not match the current projection schema.")
		return
	logo_letter_mask = BAKED_MASK_DATA.letter_mask.duplicate()
	logo_orb_effect_mask = BAKED_MASK_DATA.orb_mask.duplicate()


func _is_logo_letter_screen_point(screen_point: Vector2, view_size: Vector2) -> bool:
	if logo_letter_mask.is_empty():
		return false
	var source_pos := _screen_to_source(screen_point, view_size)
	return _is_logo_letter_source_pixel(source_pos)


func _is_logo_letter_source_pixel(source_pos: Vector2) -> bool:
	var mask_rect := MainMenuAmbientProjection.LOGO_LETTER_MASK_RECT
	var local_x: int = int(floor(source_pos.x)) - mask_rect.position.x
	var local_y: int = int(floor(source_pos.y)) - mask_rect.position.y
	if local_x < 0 or local_y < 0 or local_x >= mask_rect.size.x or local_y >= mask_rect.size.y:
		return false
	var mask_index: int = local_y * mask_rect.size.x + local_x
	return logo_letter_mask[mask_index] != 0


func _is_logo_orb_effect_screen_point(screen_point: Vector2, view_size: Vector2) -> bool:
	if logo_orb_effect_mask.is_empty():
		return false
	var source_pos := _screen_to_source(screen_point, view_size)
	return _is_logo_orb_effect_source_pixel(source_pos)


func _is_logo_orb_effect_source_pixel(source_pos: Vector2) -> bool:
	var mask_rect := MainMenuAmbientProjection.LOGO_ORB_MASK_RECT
	var local_x: int = int(floor(source_pos.x)) - mask_rect.position.x
	var local_y: int = int(floor(source_pos.y)) - mask_rect.position.y
	if local_x < 0 or local_y < 0 or local_x >= mask_rect.size.x or local_y >= mask_rect.size.y:
		return false
	var mask_index: int = local_y * mask_rect.size.x + local_x
	return logo_orb_effect_mask[mask_index] != 0


func _is_source_point_inside_logo_word(source_pos: Vector2) -> bool:
	return MainMenuAmbientProjection.is_source_point_inside_logo_word(source_pos)


func _is_logo_letter_color(logo_color: Color, base_color: Color) -> bool:
	return MainMenuAmbientProjection.is_logo_letter_color(logo_color, base_color)


func _is_logo_orb_effect_color(logo_color: Color, base_color: Color, source_pos: Vector2) -> bool:
	return MainMenuAmbientProjection.is_logo_orb_effect_color(logo_color, base_color, source_pos)


func _has_logo_letter_mask() -> bool:
	return not logo_letter_mask.is_empty()


func _has_logo_orb_effect_mask() -> bool:
	return not logo_orb_effect_mask.is_empty()


func _max3(a: float, b: float, c: float) -> float:
	return maxf(maxf(a, b), c)


func _min3(a: float, b: float, c: float) -> float:
	return minf(minf(a, b), c)


func _hash01(value: float) -> float:
	return MainMenuAmbientProjection.hash01(value)


# --- Color drift ----------------------------------------------------------


func _draw_color_drift(view_size: Vector2) -> void:
	var t: float = (elapsed_time / COLOR_DRIFT_PERIOD_SEC) * TAU
	var mix_factor: float = 0.5 + 0.5 * sin(t)
	var tint: Color = COLOR_DRIFT_TINT_COOL.lerp(COLOR_DRIFT_TINT_WARM, mix_factor)
	var fill := Color(tint.r, tint.g, tint.b, COLOR_DRIFT_ALPHA)
	draw_rect(Rect2(Vector2.ZERO, view_size), fill)


# --- Sky twinkling --------------------------------------------------------


func _seed_sky_lights() -> void:
	_ambient_state.seed_sky_lights()


func _draw_sky_lights(view_size: Vector2) -> void:
	var sky_h: float = view_size.y * SKY_BAND_RATIO
	for light in sky_lights:
		var x: float = float(light["x_rel"]) * view_size.x
		var y: float = float(light["y_rel"]) * sky_h
		var period: float = float(light["blink_period"])
		var phase: float = float(light["phase"])
		var t: float = elapsed_time * TAU / period + phase
		var raw_pulse: float = (sin(t) + 1.0) * 0.5
		# Cubic shaping -- mostly dim, with occasional spirit-light peaks.
		var pulse: float = raw_pulse * raw_pulse * raw_pulse
		var alpha: float = SKY_LIGHT_BASE_ALPHA * pulse
		if alpha < 0.02:
			continue
		var color: Color
		var kind: int = int(light["color_kind"])
		if kind == 0:
			color = Color(1.0, 0.78, 0.42, alpha)  # warm spirit ember
		elif kind == 1:
			color = Color(0.62, 0.86, 1.0, alpha)  # blue-white spirit mote
		else:
			color = Color(0.96, 0.98, 1.0, alpha)  # white
		var r: float = float(light["size"])
		var halo := Color(color.r, color.g, color.b, color.a * 0.30)
		var pos := Vector2(x, y)
		draw_circle(pos, r * 3.0, halo)
		draw_circle(pos, r, color)


# --- Sky silhouettes (crows) ---------------------------------------------


func _schedule_next_silhouette() -> void:
	_ambient_state.schedule_next_silhouette()


func _make_silhouette(view_size: Vector2) -> Dictionary:
	return _ambient_state.make_silhouette(view_size)


func _update_silhouettes(delta: float) -> void:
	_ambient_state.update_silhouettes(delta, _view_size())


func _draw_silhouettes(view_size: Vector2) -> void:
	for s in silhouettes:
		var pos := Vector2(float(s["x"]), float(s["y"]))
		var scale_factor: float = float(s["scale"])
		var t_local: float = float(s["age"]) + float(s["phase"])
		var dir_sign: float = 1.0 if float(s["vx"]) > 0.0 else -1.0
		# Edge fade: alpha rises while entering the screen and falls before exiting.
		var x_norm: float = clampf(pos.x / view_size.x, 0.0, 1.0)
		var edge_alpha: float = clampf(minf(x_norm * 4.0, (1.0 - x_norm) * 4.0), 0.0, 1.0)
		var alpha: float = 0.55 * edge_alpha
		if alpha < 0.02:
			continue
		var ink := Color(0.04, 0.05, 0.10, alpha)
		_draw_bird_shape(pos, scale_factor, t_local, dir_sign, ink)


func _draw_bird_shape(pos: Vector2, scale_factor: float, t_local: float, dir_sign: float, ink: Color) -> void:
	var span: float = 18.0 * scale_factor
	var flap: float = sin(t_local * 8.0) * 5.0 * scale_factor
	var stroke: float = maxf(1.6 * scale_factor, 1.2)
	var tip_left := pos + Vector2(-span * 0.5 * dir_sign, -flap)
	var tip_right := pos + Vector2(span * 0.5 * dir_sign, -flap)
	var apex := pos + Vector2(0.0, flap * 0.25)
	draw_line(tip_left, apex, ink, stroke, true)
	draw_line(apex, tip_right, ink, stroke, true)


# --- Vignette breathing ---------------------------------------------------


func _build_vignette_texture() -> ImageTexture:
	return BAKED_VIGNETTE_TEXTURE


func _draw_vignette(view_size: Vector2) -> void:
	if vignette_texture == null:
		return
	var breath: float = sin(elapsed_time * TAU / VIGNETTE_BREATH_PERIOD_SEC)
	var strength: float = VIGNETTE_BASE_STRENGTH + VIGNETTE_BREATH_AMPLITUDE * breath
	if strength <= 0.001:
		return
	draw_texture_rect(
		vignette_texture,
		Rect2(Vector2.ZERO, view_size),
		false,
		Color(1.0, 1.0, 1.0, strength)
	)


func set_intro_reveal_active(active: bool) -> void:
	if intro_reveal_active == active:
		return
	intro_reveal_active = active
	if intro_reveal_active:
		set_process(false)
	else:
		elapsed_time = GLINT_INITIAL_PHASE_SEC
		_seed_particles(true)
		_schedule_next_silhouette()
		set_process(true)
	queue_redraw()


# --- Helpers --------------------------------------------------------------


func _view_size() -> Vector2:
	if size.x > 1.0 and size.y > 1.0:
		return size
	var vp: Viewport = get_viewport()
	if vp != null:
		return vp.get_visible_rect().size
	return FALLBACK_VIEW_SIZE

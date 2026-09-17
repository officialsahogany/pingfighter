extends RefCounted

# Draws the existing choice particles, card flights and absorption geometry from runtime snapshots. Effect lifecycle remains in the runtime state.

const ChoiceCards := preload("res://scripts/hud/runtime_perk_choice_card_renderer.gd")

var _cards: ChoiceCards

const PresentationClock := preload("res://scripts/hud/runtime_perk_presentation_clock.gd")

var _clock: PresentationClock
const CommonStarpointVisualHost := preload("res://scripts/effects/common_starpoint_visual_host.gd")

const CHOICE_MODAL_PARTICLE_DRAW_LIMIT := 10

const CHOICE_MODAL_PARTICLE_COMPACT_LIFE_RATIO := 0.68

const CHOICE_FLIGHT_PARTICLE_DRAW_LIMIT := 6

const CHOICE_FLIGHT_SOURCE_RING_COUNT := 1

const CHOICE_FLIGHT_ARRIVAL_RING_COUNT := 1

const STARPOINT_ABSORPTION_ARRIVAL_ARC_SEGMENTS := 24

const STARPOINT_ABSORPTION_GLOW_COLOR := CommonStarpointVisualHost.MUHON_GLOW_COLOR

const STARPOINT_ABSORPTION_CORE_COLOR := CommonStarpointVisualHost.MUHON_CORE_COLOR

const STARPOINT_ABSORPTION_BURST_COLOR := CommonStarpointVisualHost.MUHON_OUTLINE_COLOR

const TEMP_TOWER_REWARD_ABSORB_LIFT_RATIO := 0.22

const TEMP_TOWER_REWARD_ABSORB_LIFT_PX := 30.0

const FLIGHT_SOURCE_ARC_SEGMENTS := 10

const FLIGHT_CORE_ARC_SEGMENTS := 8

const FLIGHT_ARRIVAL_ARC_SEGMENTS := 10


func _init(cards: ChoiceCards, clock: PresentationClock) -> void:
	_cards = cards
	_clock = clock


func build_tower_acquisition_absorbing_rect(
	source_rect: Rect2,
	effect: Dictionary
) -> Rect2:
	return _build_tower_reward_absorbing_rect(source_rect, effect)


func draw_tower_acquisition_absorption(
	canvas: CanvasItem,
	source_rect: Rect2,
	effect: Dictionary
) -> void:
	_draw_tower_reward_absorption(canvas, source_rect, effect)


func _build_tower_reward_absorbing_rect(source_rect: Rect2, effect: Dictionary) -> Rect2:
	var progress: float = clampf(float(effect.get("progress", 0.0)), 0.0, 1.0)
	var center: Vector2 = _tower_reward_absorption_position(source_rect, effect, progress)
	var scale_factor: float
	if progress < TEMP_TOWER_REWARD_ABSORB_LIFT_RATIO:
		scale_factor = lerpf(1.0, 1.055, _ease_out_cubic(progress / TEMP_TOWER_REWARD_ABSORB_LIFT_RATIO))
	else:
		var flight_t: float = (progress - TEMP_TOWER_REWARD_ABSORB_LIFT_RATIO) / (1.0 - TEMP_TOWER_REWARD_ABSORB_LIFT_RATIO)
		scale_factor = lerpf(1.055, 0.12, _ease_in_out_cubic(flight_t))
	var size: Vector2 = source_rect.size * maxf(0.08, scale_factor)
	return Rect2(center - size * 0.5, size)


func _tower_reward_absorption_position(source_rect: Rect2, effect: Dictionary, progress: float) -> Vector2:
	var source: Vector2 = source_rect.get_center()
	var lifted: Vector2 = source + Vector2(0.0, -TEMP_TOWER_REWARD_ABSORB_LIFT_PX)
	if progress < TEMP_TOWER_REWARD_ABSORB_LIFT_RATIO:
		return source.lerp(lifted, _ease_out_cubic(progress / TEMP_TOWER_REWARD_ABSORB_LIFT_RATIO))
	var flight_t: float = clampf(
		(progress - TEMP_TOWER_REWARD_ABSORB_LIFT_RATIO) / (1.0 - TEMP_TOWER_REWARD_ABSORB_LIFT_RATIO),
		0.0,
		1.0
	)
	var eased: float = _ease_in_out_cubic(flight_t)
	var target: Vector2 = _get_vector2(effect.get("target_pos", Vector2(380.0, 690.0)))
	var side: float = -1.0 if source.x > target.x else 1.0
	var control: Vector2 = (lifted + target) * 0.5 + Vector2(side * 52.0, -66.0)
	var inv: float = 1.0 - eased
	return lifted * inv * inv + control * 2.0 * inv * eased + target * eased * eased


func _draw_tower_reward_absorption(canvas: CanvasItem, source_rect: Rect2, effect: Dictionary) -> void:
	var progress: float = clampf(float(effect.get("progress", 0.0)), 0.0, 1.0)
	var head_pos: Vector2 = _tower_reward_absorption_position(source_rect, effect, progress)
	var trail_count := clampi(int(effect.get("trail_count", 3)), 0, 3)
	for trail_index in range(trail_count, 0, -1):
		var trail_progress: float = maxf(0.0, progress - float(trail_index) * 0.045)
		var trail_pos: Vector2 = _tower_reward_absorption_position(source_rect, effect, trail_progress)
		var trail_alpha: float = (1.0 - float(trail_index) * 0.20) * (1.0 - progress * 0.58)
		CommonStarpointVisualHost.draw_muhon_fallback(
			canvas,
			trail_pos,
			maxf(3.0, 8.0 - float(trail_index)),
			trail_alpha,
			0.72,
			false,
			progress * 7.0 - float(trail_index) * 0.7
		)
	CommonStarpointVisualHost.draw_muhon_fallback(
		canvas,
		head_pos,
		lerpf(11.0, 5.0, progress),
		clampf(1.0 - progress * 0.42, 0.0, 1.0),
		1.0,
		false,
		progress * 8.0
	)
	if progress > 0.80:
		var burst_t: float = (progress - 0.80) / 0.20
		var target: Vector2 = _get_vector2(effect.get("target_pos", Vector2(380.0, 690.0)))
		canvas.draw_arc(
			target,
			lerpf(8.0, 42.0, _ease_out_cubic(burst_t)),
			0.0,
			TAU,
			STARPOINT_ABSORPTION_ARRIVAL_ARC_SEGMENTS,
			Color(STARPOINT_ABSORPTION_BURST_COLOR.r, STARPOINT_ABSORPTION_BURST_COLOR.g, STARPOINT_ABSORPTION_BURST_COLOR.b, (1.0 - burst_t) * 0.82),
			maxf(1.0, 3.2 * (1.0 - burst_t))
		)


func _runtime_state_has_visible_effects(runtime_state: Object) -> bool:
	if runtime_state == null:
		return false
	if runtime_state.has_method("is_choice_active") and bool(runtime_state.is_choice_active()):
		return true
	if runtime_state.has_method("is_choice_flight_active") and bool(runtime_state.is_choice_flight_active()):
		return true
	if runtime_state.has_method("is_starpoint_absorption_active") and bool(runtime_state.is_starpoint_absorption_active()):
		return true
	if runtime_state.has_method("has_feedback") and bool(runtime_state.has_feedback()):
		return true
	if runtime_state.has_method("get_snapshot"):
		var snapshot: Dictionary = _get_dict(runtime_state.get_snapshot())
		if float(snapshot.get("feedback_timer", 0.0)) > 0.0 and str(snapshot.get("feedback_text", "")) != "":
			return true
		var flight_effect: Dictionary = _get_dict(snapshot.get("choice_flight_effect", {}))
		if bool(flight_effect.get("active", false)):
			return true
		var absorption_effect: Dictionary = _get_dict(snapshot.get("starpoint_absorption_effect", {}))
		if bool(absorption_effect.get("active", false)):
			return true
	return false


func _draw_particles(canvas: CanvasItem, snapshot: Dictionary) -> void:
	var particles: Array = _get_array(snapshot.get("particles", []))
	var particle_start: int = _recent_start(particles, CHOICE_MODAL_PARTICLE_DRAW_LIMIT)
	for particle_index in range(particle_start, particles.size()):
		var particle_value: Variant = particles[particle_index]
		var particle: Dictionary = _get_dict(particle_value)
		var pos: Vector2 = _get_vector2(particle.get("position", Vector2.ZERO))
		if pos == Vector2.ZERO:
			continue
		var age: float = float(particle.get("age", 0.0))
		var life_ratio: float = clamp(1.0 - age / 1.45, 0.0, 1.0)
		if life_ratio <= 0.0:
			continue
		var color: Color = _get_color(particle.get("color", Color.WHITE))
		var size: float = float(particle.get("size", 3.0))
		if life_ratio >= CHOICE_MODAL_PARTICLE_COMPACT_LIFE_RATIO:
			canvas.draw_circle(pos, size * (1.0 + 0.4 * life_ratio), Color(color.r, color.g, color.b, 0.18 * life_ratio))
		canvas.draw_circle(pos, size, Color(color.r, color.g, color.b, 0.76 * life_ratio))


func _draw_choice_flight_effect(canvas: CanvasItem, effect: Dictionary, icon_renderer: Object) -> void:
	if not bool(effect.get("active", false)):
		return
	var age: float = max(0.0, float(effect.get("age", 0.0)))
	var duration: float = max(0.001, float(effect.get("duration", 1.86)))
	var progress: float = clamp(age / duration, 0.0, 1.0)
	var source: Vector2 = _get_vector2(effect.get("source_pos", Vector2.ZERO))
	var target: Vector2 = _get_vector2(effect.get("target_pos", Vector2.ZERO))
	if source == Vector2.ZERO or target == Vector2.ZERO:
		return
	var color: Color = _get_color(effect.get("icon_color", Color(0.45, 0.75, 1.0)))
	var pulse: float = 0.5 + 0.5 * sin(float(_clock._get_draw_msec()) * 0.018)
	_draw_choice_flight_source_card_fade(canvas, _get_rect2(effect.get("source_rect", Rect2())), color, progress)
	_draw_choice_flight_source_burst(canvas, source, color, progress, pulse)
	_draw_choice_flight_particles(canvas, source, target, effect, color, age)
	_draw_choice_flight_core(canvas, source, target, effect, icon_renderer, color, age, duration, pulse)
	_draw_choice_flight_arrival(canvas, target, color, progress, pulse)


func _draw_choice_flight_source_card_fade(canvas: CanvasItem, source_rect: Rect2, color: Color, progress: float) -> void:
	if source_rect.size.x <= 0.0 or source_rect.size.y <= 0.0:
		return
	var alpha: float = clamp(progress * 3.0, 0.0, 1.0)
	canvas.draw_rect(source_rect.grow(3.0), Color(color.r, color.g, color.b, 0.22 * alpha), false, 2.0)
	canvas.draw_rect(source_rect, Color(4.0 / 255.0, 8.0 / 255.0, 18.0 / 255.0, 0.46 * alpha))


func _draw_choice_flight_source_burst(canvas: CanvasItem, source: Vector2, color: Color, progress: float, pulse: float) -> void:
	var alpha: float = clamp(1.0 - progress * 3.2, 0.0, 1.0)
	if alpha <= 0.0:
		return
	for ring in range(CHOICE_FLIGHT_SOURCE_RING_COUNT):
		var ring_t: float = clamp(progress * 3.0 - float(ring) * 0.18, 0.0, 1.0)
		if ring_t <= 0.0:
			continue
		var radius: float = lerpf(14.0 + float(ring) * 8.0, 74.0 + float(ring) * 12.0, _ease_out_cubic(ring_t))
		canvas.draw_arc(source, radius, 0.0, TAU, FLIGHT_SOURCE_ARC_SEGMENTS, Color(color.r, color.g, color.b, alpha * (0.32 - float(ring) * 0.07)), 2.2)
	canvas.draw_circle(source, 24.0 + pulse * 8.0, Color(color.r, color.g, color.b, alpha * 0.18))


func _draw_choice_flight_particles(canvas: CanvasItem, source: Vector2, target: Vector2, effect: Dictionary, base_color: Color, age: float) -> void:
	var particles: Array = _get_array(effect.get("particles", []))
	var particle_start: int = _recent_start(particles, CHOICE_FLIGHT_PARTICLE_DRAW_LIMIT)
	for particle_index in range(particle_start, particles.size()):
		var value: Variant = particles[particle_index]
		var particle: Dictionary = _get_dict(value)
		var delay: float = float(particle.get("delay", 0.0))
		var duration: float = max(0.001, float(particle.get("duration", 0.75)))
		var t: float = clamp((age - delay) / duration, 0.0, 1.0)
		if t <= 0.0 or t >= 1.0:
			continue
		var eased: float = _ease_in_out_cubic(t)
		var arc: float = float(particle.get("arc", 64.0))
		var side_offset: float = float(particle.get("side_offset", 0.0)) * float(particle.get("side", 1.0))
		var pos: Vector2 = _choice_flight_bezier(source, target, eased, arc, side_offset)
		var prev_pos: Vector2 = _choice_flight_bezier(source, target, clamp(eased - 0.035, 0.0, 1.0), arc, side_offset)
		var fade: float = sin(t * PI)
		var color: Color = _get_color(particle.get("color", base_color))
		var size: float = float(particle.get("size", 3.0)) * (0.75 + 0.45 * fade)
		canvas.draw_line(prev_pos, pos, Color(color.r, color.g, color.b, 0.32 * fade), max(1.0, size * 0.65))
		canvas.draw_circle(pos, size * 2.3, Color(color.r, color.g, color.b, 0.11 * fade))
		canvas.draw_circle(pos, size, Color(color.r, color.g, color.b, 0.78 * fade))


func _draw_choice_flight_core(
	canvas: CanvasItem,
	source: Vector2,
	target: Vector2,
	effect: Dictionary,
	icon_renderer: Object,
	color: Color,
	age: float,
	duration: float,
	pulse: float
) -> void:
	var core_t: float = clamp((age - 0.10) / max(0.001, duration * 0.76), 0.0, 1.0)
	var eased: float = _ease_out_cubic(core_t)
	var pos: Vector2 = _choice_flight_bezier(source, target, eased, 104.0, 0.0)
	var alpha: float = clamp(sin(clamp(core_t, 0.0, 1.0) * PI) * 1.25, 0.0, 1.0)
	if core_t >= 0.96:
		alpha *= clamp(1.0 - (core_t - 0.96) / 0.04, 0.0, 1.0)
	if alpha <= 0.0:
		return
	var size: float = lerpf(62.0, 34.0, eased) * (1.0 + 0.05 * pulse)
	var rect := Rect2(pos - Vector2(size, size) * 0.5, Vector2(size, size))
	canvas.draw_circle(pos, size * 0.72, Color(color.r, color.g, color.b, 0.24 * alpha))
	canvas.draw_arc(pos, size * 0.58, -PI * 0.35 + age * 5.0, PI * 1.55 + age * 5.0, FLIGHT_CORE_ARC_SEGMENTS, Color(1.0, 1.0, 1.0, 0.55 * alpha), 2.2)
	var icon_choice: Dictionary = _get_dict(effect.get("choice", {})).duplicate(true)
	var skill_id: String = str(effect.get("skill_id", ""))
	if skill_id != "":
		icon_choice["id"] = skill_id
	_cards._draw_icon(canvas, icon_renderer, icon_choice, rect.grow(-6.0), alpha)


func _draw_choice_flight_arrival(canvas: CanvasItem, target: Vector2, color: Color, progress: float, pulse: float) -> void:
	var arrival: float = clamp((progress - 0.56) / 0.44, 0.0, 1.0)
	if arrival <= 0.0:
		return
	var settle: float = _ease_out_cubic(arrival)
	for ring in range(CHOICE_FLIGHT_ARRIVAL_RING_COUNT):
		var local_t: float = clamp(arrival - float(ring) * 0.12, 0.0, 1.0)
		if local_t <= 0.0:
			continue
		var radius: float = lerpf(88.0 + float(ring) * 12.0, 22.0 + float(ring) * 5.0, _ease_out_cubic(local_t))
		var alpha: float = (1.0 - local_t) * 0.34 + 0.12
		canvas.draw_arc(target, radius, 0.0, TAU, FLIGHT_ARRIVAL_ARC_SEGMENTS, Color(color.r, color.g, color.b, alpha * (1.0 - float(ring) * 0.18)), 2.4)
	var core_radius: float = lerpf(4.0, 19.0 + pulse * 2.0, settle)
	canvas.draw_circle(target, core_radius * 1.85, Color(color.r, color.g, color.b, 0.16 * settle))
	canvas.draw_circle(target, core_radius, Color(color.r, color.g, color.b, 0.58 * settle))
	canvas.draw_circle(target, max(2.0, core_radius * 0.38), Color(1.0, 1.0, 1.0, 0.78 * settle))


func _choice_flight_bezier(source: Vector2, target: Vector2, t: float, arc: float, side_offset: float) -> Vector2:
	var direction: Vector2 = target - source
	var normal := Vector2.ZERO
	if direction.length() > 0.001:
		normal = Vector2(-direction.y, direction.x).normalized()
	var control: Vector2 = (source + target) * 0.5 + Vector2(0.0, -arc) + normal * side_offset
	var inv: float = 1.0 - t
	return source * inv * inv + control * 2.0 * inv * t + target * t * t


func _draw_starpoint_absorption_effect(canvas: CanvasItem, runtime_state: Object) -> void:
	if canvas == null or runtime_state == null:
		return
	if not runtime_state.has_method("get_snapshot"):
		return
	var snapshot: Dictionary = _get_dict(runtime_state.get_snapshot())
	var effect: Dictionary = _get_dict(snapshot.get("starpoint_absorption_effect", {}))
	if not bool(effect.get("active", false)):
		return
	var age: float = float(effect.get("age", 0.0))
	var duration: float = max(0.001, float(effect.get("duration", 0.7)))
	var progress: float = clamp(age / duration, 0.0, 1.0)
	var source: Vector2 = _get_vector2(effect.get("source_pos", Vector2.ZERO))
	var target: Vector2 = _get_vector2(effect.get("target_pos", Vector2.ZERO))
	if source == Vector2.ZERO or target == Vector2.ZERO:
		# Update hasn't translated the playfield position yet (first frame after
		# trigger before update tick fires, or owner / view_size missing). Skip
		# rendering until coords resolve so we don't draw a star at (0,0).
		return
	var screen_scale: float = max(0.1, float(effect.get("screen_scale", 1.0)))
	var flight_progress: float = clamp(progress / 0.85, 0.0, 1.0)
	# Ease-in acceleration so the star "drops" into the body rather than
	# coasting at constant velocity. Pow(2.0) gives a clean parabolic feel.
	var eased: float = pow(flight_progress, 2.0)
	var center: Vector2 = source.lerp(target, eased)
	# Spiral offset shrinks to zero on arrival. Negative orbit dir for visual
	# rotation feel; radius scales with screen scale so a zoomed-out viewport
	# doesn't drown the spiral.
	var spiral_angle: float = age * 7.0
	var spiral_radius: float = 22.0 * screen_scale * (1.0 - flight_progress)
	var head_pos: Vector2 = center + Vector2(cos(spiral_angle), sin(spiral_angle)) * spiral_radius
	# --- Sparkle trail (deterministic from particles list) ---
	var particles: Array = _get_array(effect.get("particles", []))
	_draw_starpoint_absorption_trail(canvas, source, target, particles, age, flight_progress, screen_scale)
	# --- Main star + outer glow (during flight phase) ---
	if flight_progress < 1.0:
		var star_size: float = (15.0 - flight_progress * 5.0) * screen_scale
		var head_alpha: float = clampf(1.0 - flight_progress * 0.35, 0.0, 1.0)
		# 흡수되는 것은 방금 주운 무혼이므로 필드 드롭과 같은 합성을 그대로 쓴다.
		# 여기서 실루엣을 따로 만들면 같은 보상이 두 모습으로 갈라진다.
		CommonStarpointVisualHost.draw_muhon_fallback(canvas, head_pos, star_size, head_alpha, 1.0, false, age * 6.0)
	# --- Arrival burst (last 15% of effect) ---
	if progress > 0.85:
		var burst_t: float = clamp((progress - 0.85) / 0.15, 0.0, 1.0)
		var burst_radius: float = lerpf(8.0 * screen_scale, 46.0 * screen_scale, _ease_out_cubic(burst_t))
		var burst_alpha: float = (1.0 - burst_t) * 0.85
		canvas.draw_arc(
			target,
			burst_radius,
			0.0,
			TAU,
			STARPOINT_ABSORPTION_ARRIVAL_ARC_SEGMENTS,
			Color(STARPOINT_ABSORPTION_BURST_COLOR.r, STARPOINT_ABSORPTION_BURST_COLOR.g, STARPOINT_ABSORPTION_BURST_COLOR.b, burst_alpha),
			max(1.6, 3.4 * screen_scale * (1.0 - burst_t))
		)
		# Soft inner flash that collapses inward as the burst expands.
		var flash_alpha: float = (1.0 - burst_t) * 0.55
		canvas.draw_circle(target, 18.0 * screen_scale * (1.0 - burst_t * 0.4), Color(STARPOINT_ABSORPTION_CORE_COLOR.r, STARPOINT_ABSORPTION_CORE_COLOR.g, STARPOINT_ABSORPTION_CORE_COLOR.b, flash_alpha))


func _draw_starpoint_absorption_trail(
	canvas: CanvasItem,
	source: Vector2,
	target: Vector2,
	particles: Array,
	age: float,
	flight_progress: float,
	screen_scale: float
) -> void:
	if particles.is_empty():
		return
	# Each particle lags behind the main star by a fixed phase offset so the
	# overall trail looks like a comet tail. Particles ALSO orbit the descending
	# centerline so the trail has a swirling, magical feel rather than a flat
	# line.
	for particle_value in particles:
		if not (particle_value is Dictionary):
			continue
		var particle: Dictionary = particle_value
		var phase: float = float(particle.get("phase", 0.0))
		var radius_seed: float = float(particle.get("radius_seed", 0.5))
		var twinkle_seed: float = float(particle.get("twinkle_seed", 0.5))
		var orbit_dir: float = float(particle.get("orbit_dir", 1.0))
		var lag: float = (radius_seed + 0.15) * 0.18  # 0.027..0.207
		var local_progress: float = clamp(flight_progress - lag, 0.0, 1.0)
		if local_progress <= 0.0:
			continue
		var local_eased: float = pow(local_progress, 2.0)
		var spine: Vector2 = source.lerp(target, local_eased)
		var orbit_angle: float = phase + age * 5.5 * orbit_dir
		var orbit_radius: float = (8.0 + radius_seed * 12.0) * screen_scale * (1.0 - local_progress * 0.7)
		var pos: Vector2 = spine + Vector2(cos(orbit_angle), sin(orbit_angle)) * orbit_radius
		var twinkle: float = 0.55 + 0.45 * sin(age * 6.0 + twinkle_seed * TAU)
		var size: float = max(1.2, (2.6 - local_progress * 1.2) * screen_scale)
		var alpha: float = clampf((1.0 - local_progress) * 0.85 * twinkle, 0.0, 1.0)
		canvas.draw_circle(pos, size * 2.4, Color(STARPOINT_ABSORPTION_GLOW_COLOR.r, STARPOINT_ABSORPTION_GLOW_COLOR.g, STARPOINT_ABSORPTION_GLOW_COLOR.b, alpha * 0.35))
		canvas.draw_circle(pos, size, Color(STARPOINT_ABSORPTION_CORE_COLOR.r, STARPOINT_ABSORPTION_CORE_COLOR.g, STARPOINT_ABSORPTION_CORE_COLOR.b, alpha))


func _recent_start(values: Array, render_limit: int) -> int:
	if render_limit <= 0:
		return values.size()
	return max(0, values.size() - render_limit)


func _ease_out_cubic(t: float) -> float:
	var inv: float = 1.0 - clamp(t, 0.0, 1.0)
	return 1.0 - inv * inv * inv


func _ease_in_out_cubic(t: float) -> float:
	var clamped: float = clamp(t, 0.0, 1.0)
	if clamped < 0.5:
		return 4.0 * clamped * clamped * clamped
	var f: float = -2.0 * clamped + 2.0
	return 1.0 - f * f * f * 0.5


func _get_color(value: Variant) -> Color:
	if value is Color:
		return value
	return Color.WHITE


func _get_array(value: Variant) -> Array:
	if value is Array:
		return value
	return []


func _get_dict(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	return {}


func _get_vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value
	return Vector2.ZERO


func _get_rect2(value: Variant) -> Rect2:
	if value is Rect2:
		return value
	return Rect2()

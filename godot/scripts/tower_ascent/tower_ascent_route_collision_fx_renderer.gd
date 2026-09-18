extends RefCounted

# Collision presentation for Tower route pickups and targets.
#
# The owning flow renderer constructs this helper outside `_draw`, which
# prewarms all texture/material resources. Draw calls then consume the
# state-owned contiguous event/particle windows directly: no resource load,
# image scan, atlas slice, presentation RNG, or sparse index LOD lives here.
# 가산 합성은 재질을 들고 있는 tower_route_collision_fx_host 의 halo/piece 레이어가 draw_*_layer 로 그린다(2026-09-19).
# 이 파일은 캔버스 material 을 바꾸지 않는다(즉시 드로우 재질 교체는 명령별로 적용되지 않는다).

const ImpactFlareTextureCache := preload(
	"res://scripts/effects/impact_flare_texture_cache.gd"
)
const COLLISION_FX_SHADER: Shader = preload(
	"res://shaders/playfield/tower_route_collision_fx.gdshader"
)

const KIND_GOLD := "gold"
const KIND_MUHON := "muhon"

const GOLD_AURA := Color("ffd65c")
const GOLD_BODY := Color("f3a92e")
const GOLD_CORE := Color("fff6cb")
const MUHON_AURA := Color("ff9e38")
const MUHON_BODY := Color("ea1730")
const MUHON_CORE := Color("fff0b3")
const ARRIVAL_AURA := Color("ffd96a")
const ARRIVAL_BODY := Color("ffae32")
const ARRIVAL_CORE := Color("fff9dc")
const ARRIVAL_ENRAGED_AURA := Color("ff6f93")
const ARRIVAL_ENRAGED_BODY := Color("ff3f65")

const ARRIVAL_GLINT_COUNT := 8
const PICKUP_GLINT_COUNT := 3

static var _glow_texture: Texture2D = null
static var _burst_texture: Texture2D = null
static var _sparkle_texture: Texture2D = null
static var _halo_material: ShaderMaterial = null
static var _piece_material: ShaderMaterial = null
static var _prewarmed := false

var _fallback_shard_polygons: Array[PackedVector2Array] = [
	PackedVector2Array([
		Vector2(-0.78, -0.34),
		Vector2(0.92, -0.12),
		Vector2(0.36, 0.54),
		Vector2(-0.62, 0.38),
	]),
	PackedVector2Array([
		Vector2(-0.54, -0.62),
		Vector2(0.82, -0.24),
		Vector2(0.46, 0.64),
		Vector2(-0.72, 0.30),
	]),
]
var _fallback_arrival_piece := PackedVector2Array([
	Vector2(-0.16, -0.52),
	Vector2(1.0, 0.0),
	Vector2(-0.16, 0.52),
	Vector2(-0.42, 0.0),
])
var _last_debug_snapshot := {
	"path": "idle",
	"event_count": 0,
	"particle_count": 0,
	"sparkle_count": 0,
	"textured_draw_count": 0,
	"fallback_draw_count": 0,
	"material_restored": true,
}


func _init() -> void:
	prewarm_assets()


static func prewarm_assets() -> void:
	if _prewarmed:
		return
	ImpactFlareTextureCache.prewarm()
	_glow_texture = ImpactFlareTextureCache.get_glow_texture()
	_burst_texture = ImpactFlareTextureCache.get_burst_texture()
	_sparkle_texture = ImpactFlareTextureCache.get_sparkle_texture()
	_halo_material = _build_material(1.08, 0.72, 0.16)
	_piece_material = _build_material(1.42, 0.88, 0.38)
	_prewarmed = (
		_glow_texture != null
		and _burst_texture != null
		and _sparkle_texture != null
		and _halo_material != null
		and _piece_material != null
	)


func prewarm() -> void:
	prewarm_assets()


func is_pipeline_ready() -> bool:
	return (
		_prewarmed
		and _glow_texture != null
		and _burst_texture != null
		and _sparkle_texture != null
		and _halo_material != null
		and _piece_material != null
	)


func draw_pickup_events(canvas: Object, event_models: Array) -> int:
	if canvas == null or event_models.is_empty():
		return 0
	_reset_draw_debug("pickup")
	if canvas is CanvasItem and is_pipeline_ready():
		return _draw_pickup_events_textured(canvas as CanvasItem, event_models)
	return _draw_pickup_events_fallback(canvas, event_models)


func draw_arrival_flash(canvas: Object, model: Dictionary) -> int:
	if canvas == null or model.is_empty() or not bool(model.get("active", false)):
		return 0
	_reset_draw_debug("arrival")
	if canvas is CanvasItem and is_pipeline_ready():
		_draw_arrival_flash_textured(canvas as CanvasItem, model)
	else:
		_draw_arrival_flash_fallback(canvas, model)
	_last_debug_snapshot["event_count"] = int(model.get("effect_count", 1))
	return int(model.get("effect_count", 1))


func get_debug_snapshot() -> Dictionary:
	return _last_debug_snapshot.duplicate()


static func get_prewarm_debug_snapshot() -> Dictionary:
	return {
		"prewarmed": _prewarmed,
		"glow_texture_ready": _glow_texture != null,
		"burst_texture_ready": _burst_texture != null,
		"sparkle_texture_ready": _sparkle_texture != null,
		"halo_shader_ready": _halo_material != null,
		"piece_shader_ready": _piece_material != null,
	}


static func _build_material(
	energy_gain: float,
	alpha_power: float,
	white_core: float
) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = COLLISION_FX_SHADER
	material.set_shader_parameter("energy_gain", energy_gain)
	material.set_shader_parameter("alpha_power", alpha_power)
	material.set_shader_parameter("white_core", white_core)
	return material


# 코덱스 리뷰 관찰(67b98d41e → 2026-09-19 수정): 즉시 드로우 캔버스의 material 을 _draw 안에서 바꿨다 되돌리는 방식은
# 명령별로 적용되지 않는다(마지막 재질로 전부 렌더 — 솟구침 P2 에서 Vulkan 픽셀 차 0 실측). 그래서 halo/piece 는 각자
# 재질을 "들고 있는" 레이어(tower_route_collision_fx_host)가 draw_*_layer 로 그리고, 여기서는 재질을 절대 바꾸지 않는다.
# 캔버스가 노드가 아닌 씰·폴백·프리웜 경로는 같은 두 부분을 한 캔버스에 순서대로 그린다(재질 없음 — 종전 실효 동작과 같다).
func _draw_pickup_events_textured(canvas: CanvasItem, event_models: Array) -> int:
	_last_debug_snapshot["path"] = "textured"
	draw_pickup_halo_layer(canvas, event_models)
	return draw_pickup_piece_layer(canvas, event_models)


static func peek_halo_material() -> ShaderMaterial:
	return _halo_material


static func peek_piece_material() -> ShaderMaterial:
	return _piece_material


# 이벤트 공통 파라미터(alpha 0 이면 빈 사전 = 건너뜀).
func _pickup_event_params(event: Dictionary) -> Dictionary:
	var progress := clampf(float(event.get("progress", 0.0)), 0.0, 1.0)
	var state_alpha := clampf(float(event.get("alpha", 1.0)), 0.0, 1.0)
	var alpha := state_alpha * _pickup_release_alpha(progress)
	if alpha <= 0.001:
		return {}
	var is_gold := str(event.get("kind", KIND_GOLD)) == KIND_GOLD
	return {
		"center": event.get("center", event.get("position", Vector2.ZERO)),
		"progress": progress,
		"alpha": alpha,
		"flare_radius": maxf(1.0, float(event.get("flare_radius", 8.0))),
		"pop_scale": maxf(0.1, float(event.get("burst_scale", _pickup_pop_scale(progress)))),
		"halo_scale": maxf(0.1, float(event.get("halo_scale", 1.0))),
		"halo_alpha": clampf(float(event.get("halo_alpha", alpha)), 0.0, 1.0),
		"aura_color": GOLD_AURA if is_gold else MUHON_AURA,
		"body_color": GOLD_BODY if is_gold else MUHON_BODY,
		"core_color": GOLD_CORE if is_gold else MUHON_CORE,
	}


# halo 부분(halo 가산 재질 레이어용): 오라·본체 글로우. 반환 = 그린 조각 수.
func draw_pickup_halo_layer(canvas: CanvasItem, event_models: Array) -> int:
	var drawn := 0
	for event_variant in event_models:
		if not event_variant is Dictionary:
			continue
		var p := _pickup_event_params(event_variant as Dictionary)
		if p.is_empty():
			continue
		var center: Vector2 = p["center"]
		var flare_radius: float = p["flare_radius"]
		_draw_textured_piece(
			canvas,
			_glow_texture,
			center,
			Vector2.ONE * flare_radius * 4.4 * float(p["halo_scale"]),
			0.0,
			Color(p["aura_color"], float(p["halo_alpha"]) * 0.20)
		)
		_draw_textured_piece(
			canvas,
			_glow_texture,
			center,
			Vector2.ONE * flare_radius * 3.05 * float(p["pop_scale"]),
			0.0,
			Color(p["body_color"], float(p["alpha"]) * 0.34)
		)
		drawn += 2
	return drawn


# piece 부분(piece 가산 재질 레이어용): 파열·핵·글린트·파편·잔별. 반환 = 그린 파편 수(기존 계약).
func draw_pickup_piece_layer(canvas: CanvasItem, event_models: Array) -> int:
	var rendered_fragments := 0
	var rendered_sparkles := 0
	var event_count := 0
	for event_variant in event_models:
		if not event_variant is Dictionary:
			continue
		var event: Dictionary = event_variant
		var p := _pickup_event_params(event)
		if p.is_empty():
			continue
		var center: Vector2 = p["center"]
		var progress: float = p["progress"]
		var alpha: float = p["alpha"]
		var flare_radius: float = p["flare_radius"]
		var pop_scale: float = p["pop_scale"]
		var body_color: Color = p["body_color"]
		var core_color: Color = p["core_color"]
		_draw_textured_piece(
			canvas,
			_burst_texture,
			center,
			Vector2.ONE * flare_radius * 2.46 * pop_scale,
			-progress * 0.78,
			Color(body_color, alpha * 0.58)
		)
		_draw_textured_piece(
			canvas,
			_sparkle_texture,
			center,
			Vector2.ONE * flare_radius * 0.94 * pop_scale,
			progress * 0.46,
			Color(core_color, alpha * 0.94)
		)
		for glint_index in range(PICKUP_GLINT_COUNT):
			var glint_angle := (
				progress * TAU * 0.68
				+ TAU * float(glint_index) / float(PICKUP_GLINT_COUNT)
				+ float(int(event.get("id", 0)) % 7) * 0.19
			)
			var glint_distance := flare_radius * (1.02 + progress * 1.28)
			var glint_position := center + Vector2.from_angle(glint_angle) * glint_distance
			_draw_textured_piece(
				canvas,
				_sparkle_texture,
				glint_position,
				Vector2.ONE * flare_radius * (0.30 + 0.12 * pop_scale),
				glint_angle,
				Color(core_color, alpha * 0.68)
			)
		event_count += 1
		var fragments_variant: Variant = event.get("fragments", null)
		if fragments_variant is Array:
			for fragment_variant in fragments_variant as Array:
				if not fragment_variant is Dictionary:
					continue
				var fragment: Dictionary = fragment_variant
				var fragment_position: Vector2 = fragment.get("position", center)
				var size := maxf(0.5, float(fragment.get("size", 3.0)))
				var rotation := float(fragment.get("rotation", 0.0))
				var shape_variant := posmod(int(fragment.get("shape_variant", 0)), 2)
				var fragment_size := (
					Vector2(size * 3.1, size * 1.45)
					if shape_variant == 0
					else Vector2(size * 2.15, size * 2.15)
				)
				_draw_textured_piece(
					canvas,
					_burst_texture if shape_variant == 0 else _sparkle_texture,
					fragment_position,
					fragment_size,
					rotation,
					Color(body_color.lerp(core_color, 0.28), alpha * 0.88)
				)
				rendered_fragments += 1
		var sparkles_variant: Variant = event.get("sparkles", null)
		if sparkles_variant is Array:
			for sparkle_variant in sparkles_variant as Array:
				if not sparkle_variant is Dictionary:
					continue
				var sparkle: Dictionary = sparkle_variant
				var sparkle_size := maxf(0.5, float(sparkle.get("size", 3.0)))
				_draw_textured_piece(
					canvas,
					_sparkle_texture,
					sparkle.get("position", center),
					Vector2.ONE * sparkle_size * 3.4,
					float(sparkle.get("twinkle_phase", 0.0)),
					Color(core_color, alpha * 0.82)
				)
				rendered_sparkles += 1
	_last_debug_snapshot["event_count"] = event_count
	_last_debug_snapshot["particle_count"] = rendered_fragments + rendered_sparkles
	_last_debug_snapshot["sparkle_count"] = rendered_sparkles
	return rendered_fragments


func _draw_arrival_flash_textured(canvas: CanvasItem, model: Dictionary) -> void:
	_last_debug_snapshot["path"] = "textured"
	draw_arrival_halo_layer(canvas, model)
	draw_arrival_piece_layer(canvas, model)


func _arrival_params(model: Dictionary) -> Dictionary:
	var target_radius := maxf(4.0, float(model.get("draw_radius", 34.0)))
	var progress := clampf(float(model.get("progress", 0.0)), 0.0, 1.0)
	var state_strength := clampf(float(model.get("strength", 0.0)), 0.0, 1.0)
	var strength := state_strength * _arrival_release_alpha(progress)
	var radius_scale := maxf(1.0, float(model.get("radius_scale", 1.0)))
	var pop_scale := _arrival_pop_scale(progress)
	var enraged := bool(model.get("enraged", false))
	return {
		"center": model.get("position", Vector2.ZERO),
		"target_radius": target_radius,
		"progress": progress,
		"strength": strength,
		"spread": _arrival_spread(progress),
		"pop_scale": pop_scale,
		"pulse_radius": target_radius * radius_scale * pop_scale,
		"aura_color": ARRIVAL_ENRAGED_AURA if enraged else ARRIVAL_AURA,
		"body_color": ARRIVAL_ENRAGED_BODY if enraged else ARRIVAL_BODY,
	}


# 도착 섬광 halo 부분(halo 가산 재질 레이어용).
func draw_arrival_halo_layer(canvas: CanvasItem, model: Dictionary) -> int:
	var p := _arrival_params(model)
	var center: Vector2 = p["center"]
	var pulse_radius: float = p["pulse_radius"]
	var strength: float = p["strength"]
	_draw_textured_piece(
		canvas,
		_glow_texture,
		center,
		Vector2.ONE * pulse_radius * 3.45,
		0.0,
		Color(p["aura_color"], strength * 0.18)
	)
	_draw_textured_piece(
		canvas,
		_glow_texture,
		center,
		Vector2.ONE * pulse_radius * 2.18,
		0.0,
		Color(p["body_color"], strength * 0.31)
	)
	return 2


# 도착 섬광 piece 부분(piece 가산 재질 레이어용): 파열·핵·글린트·상태 입자. 반환 = 그린 조각 수.
func draw_arrival_piece_layer(canvas: CanvasItem, model: Dictionary) -> int:
	var p := _arrival_params(model)
	var center: Vector2 = p["center"]
	var target_radius: float = p["target_radius"]
	var progress: float = p["progress"]
	var strength: float = p["strength"]
	var spread: float = p["spread"]
	var pop_scale: float = p["pop_scale"]
	var pulse_radius: float = p["pulse_radius"]
	var aura_color: Color = p["aura_color"]
	var body_color: Color = p["body_color"]
	_draw_textured_piece(
		canvas,
		_burst_texture,
		center,
		Vector2.ONE * pulse_radius * 2.72,
		float(model.get("ray_rotation", 0.0)),
		Color(body_color, strength * 0.72)
	)
	_draw_textured_piece(
		canvas,
		_sparkle_texture,
		center,
		Vector2.ONE * target_radius * (0.88 + pop_scale * 0.24),
		-progress * 0.64,
		Color(ARRIVAL_CORE, strength * 0.98)
	)
	var drawn := 2
	var ray_rotation := float(model.get("ray_rotation", 0.0))
	for glint_index in range(ARRIVAL_GLINT_COUNT):
		var angle := ray_rotation + TAU * float(glint_index) / float(ARRIVAL_GLINT_COUNT)
		var glint_position := (
			center
			+ Vector2.from_angle(angle) * target_radius * (1.08 + spread * 1.16)
		)
		var glint_length := target_radius * (0.48 + strength * 0.42)
		_draw_textured_piece(
			canvas,
			_sparkle_texture,
			glint_position,
			Vector2(glint_length, maxf(3.0, glint_length * 0.34)),
			angle,
			Color(aura_color, strength * 0.74)
		)
		drawn += 1
	_draw_arrival_state_particles(canvas, model, center, body_color, strength)
	return drawn + int(_last_debug_snapshot.get("particle_count", 0))


func _draw_arrival_state_particles(
	canvas: CanvasItem,
	model: Dictionary,
	center: Vector2,
	body_color: Color,
	strength: float
) -> void:
	var particles_variant: Variant = model.get("particles", null)
	if not particles_variant is Array:
		particles_variant = model.get("fragments", null)
	if not particles_variant is Array:
		return
	var rendered_particles := 0
	for particle_variant in particles_variant as Array:
		if not particle_variant is Dictionary:
			continue
		var particle: Dictionary = particle_variant
		var particle_position: Vector2 = particle.get("position", center)
		var particle_size := maxf(0.5, float(particle.get("size", 3.0)))
		var particle_rotation := float(particle.get("rotation", 0.0))
		_draw_textured_piece(
			canvas,
			_sparkle_texture,
			particle_position,
			Vector2(particle_size * 2.8, particle_size * 1.45),
			particle_rotation,
			Color(body_color.lerp(ARRIVAL_CORE, 0.42), strength * 0.86)
		)
		rendered_particles += 1
	_last_debug_snapshot["particle_count"] = rendered_particles


func _draw_pickup_events_fallback(canvas: Object, event_models: Array) -> int:
	_last_debug_snapshot["path"] = "fallback"
	var rendered_fragments := 0
	var rendered_sparkles := 0
	for event_variant in event_models:
		if not event_variant is Dictionary:
			continue
		var event: Dictionary = event_variant
		var center: Vector2 = event.get("center", event.get("position", Vector2.ZERO))
		var progress := clampf(float(event.get("progress", 0.0)), 0.0, 1.0)
		var alpha := (
			clampf(float(event.get("alpha", 1.0)), 0.0, 1.0)
			* _pickup_release_alpha(progress)
		)
		var flare_radius := maxf(1.0, float(event.get("flare_radius", 8.0)))
		var is_gold := str(event.get("kind", KIND_GOLD)) == KIND_GOLD
		var aura_color := GOLD_AURA if is_gold else MUHON_AURA
		var body_color := GOLD_BODY if is_gold else MUHON_BODY
		var core_color := GOLD_CORE if is_gold else MUHON_CORE
		if canvas.has_method("draw_circle"):
			canvas.draw_circle(center, flare_radius * 1.78, Color(aura_color, alpha * 0.16))
			canvas.draw_circle(center, flare_radius * 1.12, Color(body_color, alpha * 0.48))
			canvas.draw_circle(center, flare_radius * 0.52, Color(core_color, alpha * 0.78))
			canvas.draw_circle(center, flare_radius * 0.20, Color.WHITE * Color(1.0, 1.0, 1.0, alpha * 0.92))
			_last_debug_snapshot["fallback_draw_count"] = int(_last_debug_snapshot["fallback_draw_count"]) + 4
		var fragments_variant: Variant = event.get("fragments", null)
		if not fragments_variant is Array:
			continue
		for fragment_variant in fragments_variant as Array:
			if not fragment_variant is Dictionary:
				continue
			var fragment: Dictionary = fragment_variant
			var fragment_position: Vector2 = fragment.get("position", center)
			var size := maxf(0.5, float(fragment.get("size", 3.0)))
			var rotation := float(fragment.get("rotation", 0.0))
			var shape_variant := posmod(int(fragment.get("shape_variant", 0)), 2)
			if canvas.has_method("draw_colored_polygon"):
				canvas.draw_colored_polygon(
					_transform_points(
						_fallback_shard_polygons[shape_variant],
						fragment_position,
						rotation,
						Vector2.ONE * size
					),
					Color(body_color, alpha * 0.92)
				)
			if canvas.has_method("draw_circle"):
				canvas.draw_circle(
					fragment_position + Vector2(0.18 * size, 0.0).rotated(rotation),
					0.28 * size,
					Color(core_color, alpha * 0.88)
				)
			rendered_fragments += 1
		var sparkles_variant: Variant = event.get("sparkles", null)
		if sparkles_variant is Array:
			for sparkle_variant in sparkles_variant as Array:
				if not sparkle_variant is Dictionary:
					continue
				var sparkle: Dictionary = sparkle_variant
				if canvas.has_method("draw_circle"):
					canvas.draw_circle(
						sparkle.get("position", center),
						maxf(0.5, float(sparkle.get("size", 3.0)) * 0.52),
						Color(core_color, alpha * 0.82)
					)
					_last_debug_snapshot["fallback_draw_count"] = (
						int(_last_debug_snapshot["fallback_draw_count"]) + 1
					)
				rendered_sparkles += 1
		_last_debug_snapshot["event_count"] = int(_last_debug_snapshot["event_count"]) + 1
	_last_debug_snapshot["particle_count"] = rendered_fragments + rendered_sparkles
	_last_debug_snapshot["sparkle_count"] = rendered_sparkles
	return rendered_fragments


func _draw_arrival_flash_fallback(canvas: Object, model: Dictionary) -> void:
	_last_debug_snapshot["path"] = "fallback"
	var center: Vector2 = model.get("position", Vector2.ZERO)
	var target_radius := maxf(4.0, float(model.get("draw_radius", 34.0)))
	var progress := clampf(float(model.get("progress", 0.0)), 0.0, 1.0)
	var strength := (
		clampf(float(model.get("strength", 0.0)), 0.0, 1.0)
		* _arrival_release_alpha(progress)
	)
	var radius_scale := maxf(1.0, float(model.get("radius_scale", 1.0)))
	var pulse_radius := target_radius * radius_scale * _arrival_pop_scale(progress)
	var enraged := bool(model.get("enraged", false))
	var aura_color := ARRIVAL_ENRAGED_AURA if enraged else ARRIVAL_AURA
	var body_color := ARRIVAL_ENRAGED_BODY if enraged else ARRIVAL_BODY
	if canvas.has_method("draw_circle"):
		canvas.draw_circle(center, pulse_radius * 1.48, Color(aura_color, strength * 0.14))
		canvas.draw_circle(center, pulse_radius, Color(body_color, strength * 0.28))
		canvas.draw_circle(center, target_radius * 0.72, Color(ARRIVAL_CORE, strength * 0.48))
		canvas.draw_circle(center, target_radius * 0.22, Color(ARRIVAL_CORE, strength * 0.92))
		_last_debug_snapshot["fallback_draw_count"] = 4
	var ray_rotation := float(model.get("ray_rotation", 0.0))
	for piece_index in range(ARRIVAL_GLINT_COUNT):
		var angle := ray_rotation + TAU * float(piece_index) / float(ARRIVAL_GLINT_COUNT)
		var piece_position := (
			center
			+ Vector2.from_angle(angle) * target_radius * (1.12 + progress * 0.34)
		)
		if canvas.has_method("draw_colored_polygon"):
			canvas.draw_colored_polygon(
				_transform_points(
					_fallback_arrival_piece,
					piece_position,
					angle,
					Vector2(
						target_radius * (0.72 + strength * 0.42),
						target_radius * (0.16 + strength * 0.08)
					)
				),
				Color(aura_color, strength * 0.74)
			)
	_last_debug_snapshot["fallback_draw_count"] = int(_last_debug_snapshot["fallback_draw_count"]) + ARRIVAL_GLINT_COUNT
	var particles_variant: Variant = model.get("particles", null)
	if particles_variant is Array:
		var rendered_particles := 0
		for particle_variant in particles_variant as Array:
			if not particle_variant is Dictionary:
				continue
			var particle: Dictionary = particle_variant
			if canvas.has_method("draw_circle"):
				canvas.draw_circle(
					particle.get("position", center),
					maxf(0.5, float(particle.get("size", 3.0)) * 0.56),
					Color(ARRIVAL_CORE, strength * float(particle.get("alpha", 1.0)))
				)
				rendered_particles += 1
		_last_debug_snapshot["particle_count"] = rendered_particles
		_last_debug_snapshot["fallback_draw_count"] = (
			int(_last_debug_snapshot["fallback_draw_count"]) + rendered_particles
		)


func _draw_textured_piece(
	canvas: CanvasItem,
	texture: Texture2D,
	center: Vector2,
	size: Vector2,
	rotation: float,
	modulate: Color
) -> void:
	if texture == null or size.x <= 0.0 or size.y <= 0.0 or modulate.a <= 0.0:
		return
	var half_size := size * 0.5
	var points := PackedVector2Array([
		center + Vector2(-half_size.x, -half_size.y).rotated(rotation),
		center + Vector2(half_size.x, -half_size.y).rotated(rotation),
		center + Vector2(half_size.x, half_size.y).rotated(rotation),
		center + Vector2(-half_size.x, half_size.y).rotated(rotation),
	])
	canvas.draw_polygon(
		points,
		PackedColorArray([modulate]),
		PackedVector2Array([
			Vector2(0.0, 0.0),
			Vector2(1.0, 0.0),
			Vector2(1.0, 1.0),
			Vector2(0.0, 1.0),
		]),
		texture
	)
	_last_debug_snapshot["textured_draw_count"] = int(_last_debug_snapshot["textured_draw_count"]) + 1


static func _transform_points(
	points: PackedVector2Array,
	center: Vector2,
	rotation: float,
	scale: Vector2
) -> PackedVector2Array:
	var transformed := PackedVector2Array()
	transformed.resize(points.size())
	for point_index in range(points.size()):
		transformed[point_index] = center + (points[point_index] * scale).rotated(rotation)
	return transformed


static func _pickup_pop_scale(progress: float) -> float:
	var attack_elapsed := minf(clampf(progress, 0.0, 1.0), 0.20)
	return float(Tween.interpolate_value(
		0.42,
		0.58,
		attack_elapsed,
		0.20,
		Tween.TRANS_BACK,
		Tween.EASE_OUT
	))


static func _pickup_release_alpha(progress: float) -> float:
	var release_elapsed := maxf(0.0, clampf(progress, 0.0, 1.0) - 0.18)
	return clampf(float(Tween.interpolate_value(
		1.0,
		-1.0,
		release_elapsed,
		0.82,
		Tween.TRANS_CUBIC,
		Tween.EASE_IN
	)), 0.0, 1.0)


static func _arrival_pop_scale(progress: float) -> float:
	var attack_elapsed := minf(clampf(progress, 0.0, 1.0), 0.16)
	return float(Tween.interpolate_value(
		0.58,
		0.52,
		attack_elapsed,
		0.16,
		Tween.TRANS_BACK,
		Tween.EASE_OUT
	))


static func _arrival_spread(progress: float) -> float:
	return clampf(float(Tween.interpolate_value(
		0.0,
		1.0,
		clampf(progress, 0.0, 1.0),
		1.0,
		Tween.TRANS_CUBIC,
		Tween.EASE_OUT
	)), 0.0, 1.0)


static func _arrival_release_alpha(progress: float) -> float:
	var release_elapsed := maxf(0.0, clampf(progress, 0.0, 1.0) - 0.24)
	return clampf(float(Tween.interpolate_value(
		1.0,
		-1.0,
		release_elapsed,
		0.76,
		Tween.TRANS_QUAD,
		Tween.EASE_IN
	)), 0.0, 1.0)


func _reset_draw_debug(mode: String) -> void:
	_last_debug_snapshot["path"] = mode
	_last_debug_snapshot["event_count"] = 0
	_last_debug_snapshot["particle_count"] = 0
	_last_debug_snapshot["sparkle_count"] = 0
	_last_debug_snapshot["textured_draw_count"] = 0
	_last_debug_snapshot["fallback_draw_count"] = 0
	_last_debug_snapshot["material_restored"] = true

extends Node2D

var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)

const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const VenomMistMaterial := preload("res://scripts/items/mythic_item_venom_mist_material.gd")

const SMOKE_TEXTURE_PATH := "res://assets/sprites/characters/viper/wall_leap_raid/serin_blast_smoke_bloom_imagegen_v1.png"
const GAME_SIZE := Vector2(760.0, 750.0)
const SMOKE_FRAGMENT_COUNT := 5
const PARTICLE_AMOUNT := 40
const PARTICLE_FIXED_FPS := 30
const PARTICLE_LOD_ATTENUATION_THRESHOLD := 0.75
const ACTIVATION_TWEEN_SEC := 0.22
const ACTIVATION_OVERSHOOT := 1.12
const LOD_ATTENUATION_REVERSE_FIXTURE_ENV := (
	"FEEDBACK19_CB_DISABLE_VENOM_MIST_LOD_ATTENUATION_FIXTURE"
)


class VenomPlayfieldClip:
	extends Control

	func configure(origin: Vector2, game_size: Vector2 = GAME_SIZE) -> void:
		position = origin
		size = game_size
		clip_contents = true


static var _smoke_texture: Texture2D = null
static var _prewarmed := false

var _clip: VenomPlayfieldClip = null
var _smoke_fragments: Array[Sprite2D] = []
var _smoke_materials: Array[ShaderMaterial] = []
var _acid_core: Sprite2D = null
var _acid_halo: Sprite2D = null
var _particles: GPUParticles2D = null
var _additive_material: CanvasItemMaterial = null
var _activation_tween: Tween = null
var _state: Dictionary = {}
var _active := false
var _activation_envelope := 0.0
var _elapsed_sec := 0.0
var _particle_amount_ratio := 1.0
var _particle_alpha_scale := 1.0
var _boss_emphasis := 0.0


static func prewarm_assets() -> void:
	if _prewarmed:
		return
	VenomMistMaterial.prewarm()
	ImpactFlareTextureCache.prewarm()
	_get_smoke_texture()
	_build_particle_process_material()
	_prewarmed = true


func prewarm_node_pipeline() -> void:
	prewarm_assets()
	_build_children()
	set_active(false)


static func build_pipeline_status() -> Dictionary:
	prewarm_assets()
	return {
		"texture_fragments_ready": _get_smoke_texture() != null,
		"mix_smoke_shader_ready": VenomMistMaterial.is_ready(),
		"bright_mix_core_ready": ImpactFlareTextureCache.get_glow_texture() != null,
		"gpu_particles_ready": ImpactFlareTextureCache.get_sparkle_texture() != null,
		"particle_amount": PARTICLE_AMOUNT,
		"particle_lod_attenuation_threshold": PARTICLE_LOD_ATTENUATION_THRESHOLD,
		"playfield_clip_size": GAME_SIZE,
		"dark_body_blend": "mix",
		"highlight_blend": "add",
		"presentation_rng_domain": "gpu_particles",
	}


func _ready() -> void:
	z_as_relative = false
	z_index = 7
	_build_children()
	_apply_state()
	set_process(visible)


func _process(delta: float) -> void:
	_elapsed_sec += maxf(0.0, delta)
	if visible:
		_apply_state()
	else:
		set_process(false)


func sync_state(next_state: Dictionary, active: bool) -> void:
	if _clip == null:
		_build_children()
	_state = next_state.duplicate(false)
	var was_active := _active
	_active = active
	if active and not was_active:
		_play_activation_tween()
	elif not active:
		_kill_activation_tween()
		_activation_envelope = 0.0
	_apply_state()
	set_process(visible)


func set_active(active: bool) -> void:
	sync_state(_state, active)


func tear_down(free_self: bool = false) -> void:
	_active = false
	_kill_activation_tween()
	_activation_envelope = 0.0
	_boss_emphasis = 0.0
	_state.clear()
	visible = false
	set_process(false)
	if _particles != null:
		_particles.restart()
		_particles.emitting = false
	if free_self:
		queue_free()


func get_debug_status() -> Dictionary:
	return {
		"active": _active,
		"visible": visible,
		"inside_tree": is_inside_tree(),
		"activation_envelope": _activation_envelope,
		"runtime_alpha": float(_state.get("alpha", 0.0)),
		"quality_scale": float(_state.get("quality_scale", 1.0)),
		"fragment_count": _smoke_fragments.size(),
		"clip_enabled": _clip != null and _clip.clip_contents,
		"clip_size": _clip.size if _clip != null else Vector2.ZERO,
		"particles_emitting": _particles != null and _particles.emitting,
		"particle_amount": PARTICLE_AMOUNT,
		"particle_amount_ratio": _particle_amount_ratio,
		"particle_effective_amount": roundi(float(PARTICLE_AMOUNT) * _particle_amount_ratio),
		"particle_alpha_scale": _particle_alpha_scale,
		"core_visible": _acid_core != null and _acid_core.visible,
		"boss_in_field": bool(_state.get("boss_in_field", false)),
		"boss_emphasis": _boss_emphasis,
		"dark_body_blend": "mix",
		"highlight_blend": "add",
	}


func _apply_state() -> void:
	if _clip == null:
		return
	var runtime_alpha: float = clampf(float(_state.get("alpha", 0.0)), 0.0, 1.0)
	var effective_alpha: float = runtime_alpha * clampf(_activation_envelope, 0.0, 1.0)
	visible = _active and effective_alpha > 0.002
	if not visible:
		_set_layers_visible(false)
		if _particles != null:
			_particles.emitting = false
		return
	var screen_center: Vector2 = _as_vector2(_state.get("screen_center"), Vector2.ZERO)
	var render_scale: float = maxf(0.001, float(_state.get("render_scale", 1.0)))
	var game_offset: Vector2 = _as_vector2(_state.get("game_offset"), Vector2.ZERO)
	var radius: float = maxf(1.0, float(_state.get("radius", 120.0)))
	var quality_scale: float = clampf(float(_state.get("quality_scale", 1.0)), 0.0, 1.0)
	var boss_in_field := bool(_state.get("boss_in_field", false))
	_boss_emphasis = 1.0 if boss_in_field else 0.0
	position = screen_center
	scale = Vector2.ONE * render_scale
	var clip_origin: Vector2 = (game_offset - screen_center) / render_scale
	_clip.configure(clip_origin, _as_vector2(_state.get("field_size"), GAME_SIZE))
	var local_center := -clip_origin
	var fragment_texture := _get_smoke_texture()
	var texture_size: Vector2 = fragment_texture.get_size() if fragment_texture != null else Vector2.ONE
	for index in range(_smoke_fragments.size()):
		var fragment: Sprite2D = _smoke_fragments[index]
		var angle: float = float(index) * TAU / float(SMOKE_FRAGMENT_COUNT) + _elapsed_sec * (0.07 if index % 2 == 0 else -0.05)
		var orbit: float = radius * (0.16 + 0.10 * float(index % 3))
		var breathe: float = 0.92 + 0.10 * sin(_elapsed_sec * (1.35 + float(index) * 0.08) + float(index) * 1.7)
		var target_diameter: float = radius * (1.72 + 0.18 * float(index % 2)) * breathe
		fragment.position = local_center + Vector2(cos(angle), sin(angle) * 0.62) * orbit
		fragment.rotation = angle * 0.24 + float(index) * 0.72
		fragment.scale = Vector2(target_diameter / maxf(1.0, texture_size.x), target_diameter / maxf(1.0, texture_size.y))
		fragment.modulate = Color(1.0, 1.0, 1.0, 0.46 + 0.045 * float(index))
		fragment.visible = true
		var material: ShaderMaterial = _smoke_materials[index]
		material.set_shader_parameter("elapsed", _elapsed_sec)
		material.set_shader_parameter("intensity", effective_alpha)
	var core_texture := ImpactFlareTextureCache.get_glow_texture()
	var core_pulse: float = 0.90 + 0.10 * sin(_elapsed_sec * 4.8)
	_size_sprite(_acid_core, core_texture, radius * (1.48 + 0.16 * _boss_emphasis) * core_pulse)
	_acid_core.position = local_center
	_acid_core.modulate = Color(
		0.82 + 0.10 * _boss_emphasis,
		1.0,
		0.38 - 0.12 * _boss_emphasis,
		effective_alpha * (0.88 + 0.10 * _boss_emphasis)
	)
	_acid_core.visible = true
	_size_sprite(
		_acid_halo,
		core_texture,
		radius * (2.32 + 0.22 * _boss_emphasis) * (0.96 + 0.06 * sin(_elapsed_sec * 2.7))
	)
	_acid_halo.position = local_center
	_acid_halo.modulate = Color(
		0.34 + 0.12 * _boss_emphasis,
		1.0,
		0.18,
		effective_alpha * (0.36 + 0.16 * _boss_emphasis)
	)
	_acid_halo.visible = quality_scale >= 0.18
	_particles.position = local_center
	var particle_lod := _get_particle_lod(quality_scale)
	_particle_amount_ratio = float(particle_lod.get("amount_ratio", 1.0))
	_particle_alpha_scale = float(particle_lod.get("alpha_scale", 1.0))
	_particles.amount_ratio = _particle_amount_ratio
	_particles.emitting = effective_alpha > 0.04
	var particle_process := _particles.process_material as ParticleProcessMaterial
	if particle_process != null:
		particle_process.emission_ring_radius = radius * 0.92
		particle_process.emission_ring_inner_radius = radius * 0.28
		particle_process.color = Color(
			0.62,
			1.0,
			0.24,
			effective_alpha * 0.86 * _particle_alpha_scale
		)


func _get_particle_lod(quality_scale: float) -> Dictionary:
	if OS.has_environment(LOD_ATTENUATION_REVERSE_FIXTURE_ENV):
		return {"amount_ratio": 1.0, "alpha_scale": 1.0}
	if quality_scale >= PARTICLE_LOD_ATTENUATION_THRESHOLD:
		return {"amount_ratio": 1.0, "alpha_scale": 1.0}
	var normalized := clampf(
		quality_scale / PARTICLE_LOD_ATTENUATION_THRESHOLD,
		0.0,
		1.0
	)
	return {
		"amount_ratio": maxf(0.35, normalized * normalized),
		"alpha_scale": maxf(0.55, normalized),
	}


func _play_activation_tween() -> void:
	_kill_activation_tween()
	if not is_inside_tree():
		_activation_envelope = 1.0
		return
	_activation_envelope = 0.0
	_activation_tween = create_tween()
	_activation_tween.tween_method(Callable(self, "_set_activation_envelope"), 0.0, ACTIVATION_OVERSHOOT, ACTIVATION_TWEEN_SEC * 0.64).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_activation_tween.tween_method(Callable(self, "_set_activation_envelope"), ACTIVATION_OVERSHOOT, 1.0, ACTIVATION_TWEEN_SEC * 0.36).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _set_activation_envelope(value: float) -> void:
	_activation_envelope = maxf(0.0, value)
	_apply_state()
	set_process(visible)


func _kill_activation_tween() -> void:
	if _activation_tween != null and _activation_tween.is_valid():
		_activation_tween.kill()
	_activation_tween = null


func _build_children() -> void:
	prewarm_assets()
	if _additive_material == null:
		_additive_material = CanvasItemMaterial.new()
		_additive_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	if _clip == null:
		_clip = VenomPlayfieldClip.new()
		_clip.name = "VenomMistPlayfieldClip"
		_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_clip.configure(Vector2.ZERO)
		add_child(_clip)
	if _smoke_fragments.is_empty():
		for index in range(SMOKE_FRAGMENT_COUNT):
			var fragment := Sprite2D.new()
			fragment.name = "VenomSmokeFragment%d" % index
			fragment.centered = true
			fragment.texture = _get_smoke_texture()
			var fragment_material := VenomMistMaterial.build_material(float(index) * 0.73)
			fragment.material = fragment_material
			fragment.visible = false
			fragment.z_index = index
			_clip.add_child(fragment)
			_smoke_fragments.append(fragment)
			_smoke_materials.append(fragment_material)
	if _acid_core == null:
		_acid_core = Sprite2D.new()
		_acid_core.name = "VenomMistAcidCore"
		_acid_core.centered = true
		_acid_core.texture = ImpactFlareTextureCache.get_glow_texture()
		# material=null keeps this bright filled identity core in MIX.
		_acid_core.visible = false
		_acid_core.z_index = SMOKE_FRAGMENT_COUNT + 1
		_clip.add_child(_acid_core)
	if _acid_halo == null:
		_acid_halo = Sprite2D.new()
		_acid_halo.name = "VenomMistAcidHalo"
		_acid_halo.centered = true
		_acid_halo.texture = ImpactFlareTextureCache.get_glow_texture()
		_acid_halo.material = _additive_material
		_acid_halo.visible = false
		_acid_halo.z_index = SMOKE_FRAGMENT_COUNT + 2
		_clip.add_child(_acid_halo)
	if _particles == null:
		_particles = GPUParticles2D.new()
		_particles.name = "VenomMistParticles"
		_particles.amount = PARTICLE_AMOUNT
		_particles.lifetime = 1.35
		_particles.one_shot = false
		_particles.explosiveness = 0.08
		_particles.randomness = 0.82
		_particles.fixed_fps = PARTICLE_FIXED_FPS
		_particles.local_coords = true
		_particles.visibility_rect = Rect2(-180.0, -180.0, 360.0, 360.0)
		_particles.texture = ImpactFlareTextureCache.get_sparkle_texture()
		_particles.material = _additive_material
		_particles.process_material = _build_particle_process_material()
		_particles.emitting = false
		_particles.z_index = SMOKE_FRAGMENT_COUNT + 3
		_clip.add_child(_particles)


func _set_layers_visible(next_visible: bool) -> void:
	for fragment: Sprite2D in _smoke_fragments:
		fragment.visible = next_visible
	if _acid_core != null:
		_acid_core.visible = next_visible
	if _acid_halo != null:
		_acid_halo.visible = next_visible


static func _build_particle_process_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	material.emission_ring_axis = Vector3(0.0, 0.0, 1.0)
	material.emission_ring_radius = 110.0
	material.emission_ring_inner_radius = 34.0
	material.emission_ring_height = 0.0
	material.direction = Vector3(0.0, -1.0, 0.0)
	material.spread = 180.0
	material.gravity = Vector3(0.0, -7.0, 0.0)
	material.initial_velocity_min = 4.0
	material.initial_velocity_max = 22.0
	material.radial_accel_min = -18.0
	material.radial_accel_max = 8.0
	material.tangential_accel_min = -24.0
	material.tangential_accel_max = 24.0
	material.damping_min = 4.0
	material.damping_max = 12.0
	material.scale_min = 0.035
	material.scale_max = 0.11
	material.color = Color(0.62, 1.0, 0.24, 0.82)
	return material


static func _get_smoke_texture() -> Texture2D:
	if _smoke_texture == null:
		_smoke_texture = ProjectResourceLoader.load_texture(
			SMOKE_TEXTURE_PATH,
			"Venom Mist smoke texture missing",
			"Venom Mist smoke texture load failed"
		)
	return _smoke_texture


func _size_sprite(sprite: Sprite2D, texture: Texture2D, diameter: float) -> void:
	if sprite == null or texture == null:
		return
	var texture_size := texture.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return
	sprite.scale = Vector2(diameter / texture_size.x, diameter / texture_size.y)


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value as Vector2 if value is Vector2 else fallback

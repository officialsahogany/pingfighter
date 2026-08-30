extends Node2D

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const MIRROR_FIELD_SHADER_PATH := "res://shaders/stage3_alice_mirror_field.gdshader"
const FORCE_SHADER_LOAD_FAILURE_ENV := "FEEDBACK14_H2_FORCE_SHADER_LOAD_FAILURE"

const HOST_NAME := "Stage3AliceMirrorFxHost"
const FULL_PARTICLE_AMOUNT := 28
const REDUCED_PARTICLE_AMOUNT := 12
const IDENTITY_ATLAS_PATH := (
	"res://assets/sprites/stage3/effects/"
	+ "stage3_alice_mirror_identity_3piece_imagegen_v1.png"
)
const IDENTITY_ATLAS_SIZE := Vector2i(2172, 724)
const IDENTITY_MANIFEST_PATH := (
	"res://assets/sprites/stage3/effects/"
	+ "stage3_alice_mirror_identity_3piece_imagegen_v1_manifest.json"
)
const IDENTITY_GRID := Vector2i(3, 1)
const IDENTITY_FRAME_COUNT := 3
const IDENTITY_CELL_SIZE := Vector2i(724, 724)
const IDENTITY_FRAME_ROLES := ["wave", "shard", "crack"]

static var _white_texture: Texture2D = null
static var _diamond_texture: Texture2D = null
static var _identity_atlas_texture: Texture2D = null
static var _identity_piece_textures: Array[Texture2D] = []
static var _approved_identity_textures_promoted := false
static var _mirror_field_shader: Shader = null
static var _shader_load_route := "not_started"
static var _prewarm_complete := false

var envelope := 0.0:
	set(value):
		envelope = clampf(value, 0.0, 1.0)
		if _field_material != null:
			_field_material.set_shader_parameter("envelope", envelope)

var _field_sprite: Sprite2D = null
var _field_material: ShaderMaterial = null
var _shimmer_particles: GPUParticles2D = null
var _envelope_tween: Tween = null
var _last_activation_serial := -1
var _active := false
var _built := false
var _lod_reason := "none"
var _force_modular_resource_failure_for_tests := false


static func prewarm_assets() -> void:
	if _prewarm_complete:
		return
	_mirror_field_shader = null
	_shader_load_route = "missing_or_invalid"
	if OS.get_environment(FORCE_SHADER_LOAD_FAILURE_ENV) == "1":
		_shader_load_route = "forced_failure_for_tests"
	elif ResourceLoader.exists(MIRROR_FIELD_SHADER_PATH, "Shader"):
		var shader_resource: Resource = ResourceLoader.load(
			MIRROR_FIELD_SHADER_PATH,
			"Shader"
		)
		if shader_resource is Shader:
			_mirror_field_shader = shader_resource as Shader
			_shader_load_route = "dynamic_resource"
	_identity_atlas_texture = null
	if OS.get_environment("FEEDBACK13_V2_BITMAP_ROUTE_REVERSE") != "1":
		_identity_atlas_texture = ProjectResourceLoader.load_imported_texture(
			IDENTITY_ATLAS_PATH,
			"Missing approved Alice mirror identity atlas: %s",
			"Failed to load approved Alice mirror identity atlas: %s"
		)
	_identity_piece_textures.clear()
	if (
		_identity_atlas_texture != null
		and Vector2i(_identity_atlas_texture.get_size()) == IDENTITY_ATLAS_SIZE
	):
		for frame_index in range(IDENTITY_FRAME_COUNT):
			var piece := AtlasTexture.new()
			piece.atlas = _identity_atlas_texture
			piece.region = Rect2(
				Vector2(float(frame_index * IDENTITY_CELL_SIZE.x), 0.0),
				Vector2(IDENTITY_CELL_SIZE)
			)
			piece.filter_clip = true
			_identity_piece_textures.append(piece)
	_approved_identity_textures_promoted = (
		_identity_piece_textures.size() == IDENTITY_FRAME_COUNT
	)
	var white_image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	white_image.fill(Color.WHITE)
	_white_texture = ImageTexture.create_from_image(white_image)
	var diamond_image := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	diamond_image.fill(Color.TRANSPARENT)
	for y in range(24):
		for x in range(24):
			var distance := absf(float(x) - 11.5) + absf(float(y) - 11.5)
			var alpha := clampf((11.5 - distance) / 3.0, 0.0, 1.0)
			diamond_image.set_pixel(x, y, Color(0.78, 0.96, 1.0, alpha))
	_diamond_texture = ImageTexture.create_from_image(diamond_image)
	_prewarm_complete = true


func draw_identity_background(canvas: CanvasItem, context: Dictionary) -> bool:
	if (
		canvas == null
		or not _approved_identity_textures_promoted
		or _identity_piece_textures.size() != IDENTITY_FRAME_COUNT
	):
		return false
	var width := maxf(1.0, float(context.get("width", 760.0)))
	var height := maxf(1.0, float(context.get("height", 750.0)))
	var center := Vector2(width * 0.5, height * 0.5)
	var base_extent := minf(width, height)
	var static_lod := bool(context.get("pillar_hud_static_lod", false))
	if not static_lod:
		static_lod = (
			BattleRenderQuality.is_fps_cap_lod_active()
			or BattleRenderQuality.is_high_refresh_lod_active()
		)
	var alpha_scale := 0.88 if static_lod else 1.0
	var extents := [
		base_extent * 0.96,
		base_extent * 0.72,
		base_extent * 0.64,
	]
	var colors := [
		Color(0.76, 0.90, 1.0, 0.38 * alpha_scale),
		Color(0.84, 0.92, 1.0, 0.34 * alpha_scale),
		Color(0.88, 0.78, 1.0, 0.29 * alpha_scale),
	]
	for frame_index in range(IDENTITY_FRAME_COUNT):
		var extent: float = extents[frame_index]
		canvas.draw_texture_rect(
			_identity_piece_textures[frame_index],
			Rect2(center - Vector2.ONE * extent * 0.5, Vector2.ONE * extent),
			false,
			colors[frame_index]
		)
	return true


func prewarm_node_pipeline() -> void:
	prewarm_assets()
	_build_children()


func sync_effect(context: Dictionary) -> void:
	prewarm_node_pipeline()
	if not is_modular_route_ready():
		reset_host()
		return
	var next_active := (
		str(context.get("stage_boss_variant", "")) == "alice"
		and bool(context.get("stage3_alice_mirror_active", false))
	)
	var width := maxf(1.0, float(context.get("width", 760.0)))
	var height := maxf(1.0, float(context.get("height", 750.0)))
	position = Vector2(width * 0.5, height * 0.5)
	if _field_sprite != null and _white_texture != null:
		_field_sprite.scale = Vector2(width / float(_white_texture.get_width()), height / float(_white_texture.get_height()))
	var phase := float(context.get("stage3_alice_mirror_phase", 0.0))
	if _field_material != null:
		_field_material.set_shader_parameter("effect_phase", phase)
	var static_lod := bool(context.get("pillar_hud_static_lod", false))
	_lod_reason = "static_hud" if static_lod else "none"
	if not static_lod and BattleRenderQuality.is_fps_cap_lod_active():
		static_lod = true
		_lod_reason = "fps_cap"
	elif not static_lod and BattleRenderQuality.is_high_refresh_lod_active():
		static_lod = true
		_lod_reason = "high_refresh"
	if _field_material != null:
		_field_material.set_shader_parameter("detail_scale", 0.46 if static_lod else 1.0)
	if _shimmer_particles != null:
		_shimmer_particles.amount = REDUCED_PARTICLE_AMOUNT if static_lod else FULL_PARTICLE_AMOUNT
		_shimmer_particles.position = Vector2.ZERO
		var process_material := _shimmer_particles.process_material as ParticleProcessMaterial
		if process_material != null:
			process_material.emission_box_extents = Vector3(width * 0.46, height * 0.42, 1.0)
	var activation_serial := int(context.get("stage3_alice_mirror_activation_serial", 0))
	if next_active and (not _active or activation_serial != _last_activation_serial):
		_last_activation_serial = activation_serial
		_begin_activation_tween()
		if _shimmer_particles != null:
			_shimmer_particles.restart()
	_active = next_active
	visible = next_active
	if _shimmer_particles != null:
		_shimmer_particles.emitting = next_active
	if not next_active:
		envelope = 0.0


func reset_host() -> void:
	_active = false
	visible = false
	_last_activation_serial = -1
	if _envelope_tween != null and _envelope_tween.is_valid():
		_envelope_tween.kill()
	_envelope_tween = null
	envelope = 0.0
	if _shimmer_particles != null:
		_shimmer_particles.emitting = false


func set_force_modular_resource_failure_for_tests(enabled: bool) -> void:
	_force_modular_resource_failure_for_tests = enabled
	if enabled:
		reset_host()


func is_modular_route_ready() -> bool:
	return (
		_prewarm_complete
		and _mirror_field_shader != null
		and _built
		and _white_texture != null
		and _diamond_texture != null
		and _field_material != null
		and _field_material.shader == _mirror_field_shader
		and _field_sprite != null
		and _field_sprite.texture == _white_texture
		and _shimmer_particles != null
		and _shimmer_particles.texture == _diamond_texture
		and _shimmer_particles.process_material is ParticleProcessMaterial
		and not _force_modular_resource_failure_for_tests
	)


func get_pipeline_status() -> Dictionary:
	return {
		"assets_prewarmed": _prewarm_complete,
		"prewarm_complete": _prewarm_complete,
		"shader_ready": _mirror_field_shader != null,
		"shader_path": MIRROR_FIELD_SHADER_PATH,
		"shader_load_route": _shader_load_route,
		"texture_piece_ready": _diamond_texture != null,
		"identity_atlas_path": IDENTITY_ATLAS_PATH,
		"identity_manifest_path": IDENTITY_MANIFEST_PATH,
		"identity_atlas_size": IDENTITY_ATLAS_SIZE,
		"identity_grid": IDENTITY_GRID,
		"identity_cell_size": IDENTITY_CELL_SIZE,
		"identity_frame_count": IDENTITY_FRAME_COUNT,
		"identity_frame_roles": IDENTITY_FRAME_ROLES.duplicate(),
		"identity_bitmap_piece_count": _identity_piece_textures.size(),
		"identity_bitmap_runtime_role": "resource_load_failure_fallback",
		"children_built": _built,
		"active": _active,
		"visible": visible,
		"particle_amount": _shimmer_particles.amount if _shimmer_particles != null else 0,
		"lod_reason": _lod_reason,
		"modular_route_ready": is_modular_route_ready(),
		"force_modular_resource_failure_for_tests": (
			_force_modular_resource_failure_for_tests
		),
		"approved_identity_textures_promoted": _approved_identity_textures_promoted,
		"texture_piece_source": (
			"approved_imagegen_v1"
			if _approved_identity_textures_promoted
			else "identity_bitmap_unavailable"
		),
	}


func _build_children() -> void:
	if _built:
		return
	if (
		not _prewarm_complete
		or _mirror_field_shader == null
		or _white_texture == null
		or _diamond_texture == null
	):
		return
	_field_material = ShaderMaterial.new()
	_field_material.shader = _mirror_field_shader
	_field_material.set_shader_parameter("envelope", 0.0)
	_field_sprite = Sprite2D.new()
	_field_sprite.name = "MirrorFieldShaderPiece"
	_field_sprite.texture = _white_texture
	_field_sprite.material = _field_material
	_field_sprite.centered = true
	add_child(_field_sprite)
	_shimmer_particles = GPUParticles2D.new()
	_shimmer_particles.name = "MirrorShimmerParticles"
	_shimmer_particles.amount = FULL_PARTICLE_AMOUNT
	_shimmer_particles.lifetime = 1.8
	_shimmer_particles.randomness = 0.72
	_shimmer_particles.preprocess = 0.4
	_shimmer_particles.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_shimmer_particles.texture = _diamond_texture
	var particle_material := ParticleProcessMaterial.new()
	particle_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	particle_material.emission_box_extents = Vector3(340.0, 310.0, 1.0)
	particle_material.direction = Vector3(0.0, -1.0, 0.0)
	particle_material.spread = 180.0
	particle_material.initial_velocity_min = 3.0
	particle_material.initial_velocity_max = 14.0
	particle_material.gravity = Vector3(0.0, -5.0, 0.0)
	particle_material.scale_min = 0.18
	particle_material.scale_max = 0.58
	particle_material.color = Color(0.56, 0.92, 1.0, 0.38)
	_shimmer_particles.process_material = particle_material
	var particle_canvas_material := CanvasItemMaterial.new()
	particle_canvas_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_shimmer_particles.material = particle_canvas_material
	add_child(_shimmer_particles)
	visible = false
	_built = true


func _begin_activation_tween() -> void:
	if _envelope_tween != null and _envelope_tween.is_valid():
		_envelope_tween.kill()
	_envelope_tween = null
	if not is_inside_tree():
		envelope = 1.0
		return
	envelope = 0.0
	_envelope_tween = create_tween()
	_envelope_tween.tween_property(self, "envelope", 1.0, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

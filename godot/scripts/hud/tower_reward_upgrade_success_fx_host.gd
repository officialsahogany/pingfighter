extends Node2D

var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const FLAME_SHADER := preload(
	"res://shaders/tower_reward_upgrade_success_flame.gdshader"
)

const HOST_NAME := "TowerRewardUpgradeSuccessFxHost"
# The flame and its embers composite OVER the hanji card instead of adding to
# it: the card surface averages 216/255 luminance, so additive light blew 24~35%
# of the card area to pure white and erased the painted silhouette.
const FLAME_BLEND := "mix_over_card"
const FULL_PARTICLE_AMOUNT := 36
const REDUCED_PARTICLE_AMOUNT := 14
const FLAME_ATLAS_PATH := (
	"res://assets/ui/runtime_perk/"
	+ "tower_reward_upgrade_success_flame_3piece_runtime_imagegen_v1.png"
)
const FLAME_MANIFEST_PATH := (
	"res://assets/ui/runtime_perk/"
	+ "tower_reward_upgrade_success_flame_3piece_runtime_imagegen_v1_manifest.json"
)
const FLAME_ATLAS_SIZE := Vector2i(2400, 800)
const FLAME_GRID := Vector2i(3, 1)
const FLAME_CELL_SIZE := Vector2i(800, 800)
const FLAME_PIECE_COUNT := 3
const FLAME_PIECE_ROLES := [
	"lower_crescent",
	"flame_crown",
	"circular_impact",
]
const FLAME_PIECE_REGIONS := [
	Rect2(0.0, 0.0, 800.0, 800.0),
	Rect2(800.0, 0.0, 800.0, 800.0),
	Rect2(1600.0, 0.0, 800.0, 800.0),
]

static var _flame_atlas_texture: Texture2D = null
static var _flame_piece_textures: Array[Texture2D] = []
static var _approved_flame_texture_promoted := false
static var _fallback_wreath_texture: Texture2D = null
static var _ember_texture: Texture2D = null
static var _assets_prewarmed := false

var envelope := 0.0:
	set(value):
		envelope = clampf(value, 0.0, 1.0)
		if _flame_material != null:
			_flame_material.set_shader_parameter("envelope", envelope)

var activation_scale := 1.0:
	set(value):
		activation_scale = clampf(value, 0.0, 1.0)
		scale = Vector2.ONE * activation_scale

var _flame_pieces: Dictionary = {}
var _visible_piece_roles: Array[String] = []
var _flame_material: ShaderMaterial = null
var _burst_particles: GPUParticles2D = null
var _activation_tween: Tween = null
var _built := false
var _active := false
var _last_serial := -1
var _last_burst_serial := -1
# Lifetime counters intentionally survive reset_host() so modal reentry is observable.
var _activation_tween_start_count := 0
var _burst_restart_count := 0
var _last_cut := "off"
var _lod_reason := "none"


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE and _active:
		_begin_activation_tween()


static func prewarm_assets() -> void:
	if _assets_prewarmed:
		return
	_flame_atlas_texture = null
	_flame_piece_textures.clear()
	_approved_flame_texture_promoted = false
	if OS.get_environment("FEEDBACK13_V4_BITMAP_ROUTE_REVERSE") != "1":
		_flame_atlas_texture = ProjectResourceLoader.load_imported_texture(
			FLAME_ATLAS_PATH,
			"Missing approved Tower upgrade-success flame atlas: %s",
			"Failed to load approved Tower upgrade-success flame atlas: %s"
		)
	if (
		_flame_atlas_texture != null
		and Vector2i(_flame_atlas_texture.get_size()) == FLAME_ATLAS_SIZE
	):
		for region_value in FLAME_PIECE_REGIONS:
			var region: Rect2 = region_value
			var piece := AtlasTexture.new()
			piece.atlas = _flame_atlas_texture
			piece.region = region
			piece.filter_clip = true
			_flame_piece_textures.append(piece)
	_approved_flame_texture_promoted = (
		_flame_piece_textures.size() == FLAME_PIECE_COUNT
	)
	if not _approved_flame_texture_promoted:
		_fallback_wreath_texture = ImageTexture.create_from_image(
			_build_fallback_wreath_image()
		)
		_flame_piece_textures.append(_fallback_wreath_texture)
	var ember_image := Image.create(20, 20, false, Image.FORMAT_RGBA8)
	ember_image.fill(Color.TRANSPARENT)
	for y in range(ember_image.get_height()):
		for x in range(ember_image.get_width()):
			var offset := Vector2(float(x) - 9.5, float(y) - 9.5)
			var alpha := clampf((9.5 - offset.length()) / 4.0, 0.0, 1.0)
			ember_image.set_pixel(x, y, Color(1.0, 0.68, 0.18, alpha))
	_ember_texture = ImageTexture.create_from_image(ember_image)
	_assets_prewarmed = (
		FLAME_SHADER is Shader
		and not _flame_piece_textures.is_empty()
		and _ember_texture != null
	)


func prewarm_node_pipeline() -> void:
	prewarm_assets()
	_build_children()


func sync_effect(model: Dictionary) -> void:
	prewarm_node_pipeline()
	var next_active := bool(model.get("active", false))
	var target_rect_value: Variant = model.get("target_rect", Rect2())
	var target_rect: Rect2 = (
		target_rect_value as Rect2
		if target_rect_value is Rect2
		else Rect2()
	)
	if not next_active or not target_rect.has_area():
		reset_host()
		return
	var serial := int(model.get("serial", 0))
	var progress := clampf(float(model.get("progress", 0.0)), 0.0, 1.0)
	var cut := str(model.get("cut", "ignition"))
	var static_lod := bool(model.get("static_hud_lod", false))
	var high_refresh_lod := bool(model.get("high_refresh_lod", false))
	var reduced_lod := static_lod or high_refresh_lod
	_lod_reason = "fps_cap" if static_lod else ("high_refresh" if high_refresh_lod else "normal")
	position = target_rect.get_center()
	_sync_piece_layout(target_rect, cut, progress)
	if _flame_material != null:
		_flame_material.set_shader_parameter("progress", progress)
		_flame_material.set_shader_parameter("detail_scale", 0.48 if reduced_lod else 1.0)
	if _burst_particles != null:
		_burst_particles.amount = REDUCED_PARTICLE_AMOUNT if reduced_lod else FULL_PARTICLE_AMOUNT
		var particle_material := _burst_particles.process_material as ParticleProcessMaterial
		if particle_material != null:
			particle_material.emission_box_extents = Vector3(
				target_rect.size.x * 0.48,
				target_rect.size.y * 0.48,
				1.0
			)
	if not _active or serial != _last_serial:
		_last_serial = serial
		_last_burst_serial = -1
		_active = true
		_begin_activation_tween()
	if cut == "burst" and _last_burst_serial != serial and _burst_particles != null:
		_last_burst_serial = serial
		_burst_particles.restart()
		_burst_restart_count += 1
		_burst_particles.emitting = true
	_last_cut = cut
	_active = true
	visible = true
	queue_redraw()


func reset_host() -> void:
	_active = false
	visible = false
	_last_cut = "off"
	if _activation_tween != null and _activation_tween.is_valid():
		_activation_tween.kill()
	_activation_tween = null
	envelope = 0.0
	activation_scale = 1.0
	_visible_piece_roles.clear()
	for piece_value in _flame_pieces.values():
		if piece_value is Sprite2D:
			(piece_value as Sprite2D).visible = false
	if _burst_particles != null:
		_burst_particles.emitting = false


func get_pipeline_status() -> Dictionary:
	return {
		"assets_prewarmed": _assets_prewarmed,
		"shader_ready": FLAME_SHADER is Shader,
		"texture_piece_ready": not _flame_piece_textures.is_empty(),
		"texture_piece_count": FLAME_PIECE_COUNT if _approved_flame_texture_promoted else 1,
		"children_built": _built,
		"active": _active,
		"visible": visible,
		"serial": _last_serial,
		"cut": _last_cut,
		"envelope": envelope,
		"activation_tween_start_count": _activation_tween_start_count,
		"particle_amount": _burst_particles.amount if _burst_particles != null else 0,
		"burst_restart_count": _burst_restart_count,
		"lod_reason": _lod_reason,
		"inside_tree": is_inside_tree(),
		"parent_name": str(get_parent().name) if get_parent() != null else "",
		"flame_blend": FLAME_BLEND,
		"flame_atlas_path": FLAME_ATLAS_PATH,
		"flame_manifest_path": FLAME_MANIFEST_PATH,
		"flame_atlas_size": FLAME_ATLAS_SIZE,
		"flame_grid": FLAME_GRID,
		"flame_cell_size": FLAME_CELL_SIZE,
		"flame_piece_count": FLAME_PIECE_COUNT,
		"flame_piece_roles": FLAME_PIECE_ROLES.duplicate(),
		"flame_piece_regions": FLAME_PIECE_REGIONS.duplicate(),
		"visible_piece_roles": _visible_piece_roles.duplicate(),
		"approved_flame_texture_promoted": _approved_flame_texture_promoted,
		"texture_piece_source": (
			"approved_imagegen_v1"
			if _approved_flame_texture_promoted
			else "procedural_resource_load_fallback"
		),
		"fallback": (
			"none"
			if _approved_flame_texture_promoted
			else "procedural_wreath_and_ember_images"
		),
	}


func _build_children() -> void:
	if _built:
		return
	name = HOST_NAME
	z_index = 100
	_flame_material = ShaderMaterial.new()
	_flame_material.shader = FLAME_SHADER
	_flame_material.set_shader_parameter("progress", 0.0)
	_flame_material.set_shader_parameter("envelope", 0.0)
	if _approved_flame_texture_promoted:
		for piece_index in range(FLAME_PIECE_COUNT):
			var role := str(FLAME_PIECE_ROLES[piece_index])
			_flame_pieces[role] = _new_flame_piece(
				role,
				_flame_piece_textures[piece_index]
			)
	else:
		_flame_pieces["procedural_wreath_fallback"] = _new_flame_piece(
			"procedural_wreath_fallback",
			_flame_piece_textures[0]
		)
	_burst_particles = GPUParticles2D.new()
	_burst_particles.name = "UpgradeFlameBurstParticles"
	_burst_particles.amount = FULL_PARTICLE_AMOUNT
	_burst_particles.emitting = false
	_burst_particles.one_shot = true
	_burst_particles.explosiveness = 0.92
	_burst_particles.lifetime = 0.62
	_burst_particles.randomness = 0.38
	_burst_particles.texture = _ember_texture
	var particle_material := ParticleProcessMaterial.new()
	particle_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	particle_material.emission_box_extents = Vector3(180.0, 220.0, 1.0)
	particle_material.direction = Vector3(0.0, -1.0, 0.0)
	particle_material.spread = 180.0
	particle_material.initial_velocity_min = 90.0
	particle_material.initial_velocity_max = 210.0
	particle_material.gravity = Vector3(0.0, 82.0, 0.0)
	particle_material.scale_min = 0.28
	particle_material.scale_max = 0.82
	particle_material.color = Color(1.0, 0.56, 0.12, 0.92)
	_burst_particles.process_material = particle_material
	var particle_canvas_material := CanvasItemMaterial.new()
	particle_canvas_material.blend_mode = CanvasItemMaterial.BLEND_MODE_MIX
	_burst_particles.material = particle_canvas_material
	add_child(_burst_particles)
	visible = false
	_built = true


func _new_flame_piece(role: String, texture: Texture2D) -> Sprite2D:
	var piece := Sprite2D.new()
	piece.name = "%sPiece" % role.to_pascal_case()
	piece.texture = texture
	piece.material = _flame_material
	piece.visible = false
	add_child(piece)
	return piece


func _sync_piece_layout(target_rect: Rect2, cut: String, progress: float) -> void:
	_visible_piece_roles.clear()
	if not _approved_flame_texture_promoted:
		var fallback_value: Variant = _flame_pieces.get("procedural_wreath_fallback", null)
		if fallback_value is Sprite2D and _fallback_wreath_texture != null:
			var fallback := fallback_value as Sprite2D
			fallback.position = Vector2.ZERO
			fallback.scale = Vector2(
				target_rect.size.x * 1.12 / float(_fallback_wreath_texture.get_width()),
				target_rect.size.y * 1.10 / float(_fallback_wreath_texture.get_height())
			)
			fallback.visible = true
			_visible_piece_roles.append("procedural_wreath_fallback")
		return
	var active_roles: Array[String] = []
	match cut:
		"ignition":
			active_roles = ["lower_crescent"]
		"wreath":
			active_roles = ["lower_crescent", "flame_crown"]
		"burst":
			active_roles = ["flame_crown", "circular_impact"]
		_:
			active_roles = ["lower_crescent"]
	var cell_extent := maxf(target_rect.size.x * 1.28, target_rect.size.y * 1.16)
	var base_scale := cell_extent / float(FLAME_CELL_SIZE.x)
	for role_value in FLAME_PIECE_ROLES:
		var role := str(role_value)
		var piece_value: Variant = _flame_pieces.get(role, null)
		if not (piece_value is Sprite2D):
			continue
		var piece := piece_value as Sprite2D
		piece.visible = active_roles.has(role)
		match role:
			"lower_crescent":
				piece.position = Vector2(0.0, target_rect.size.y * 0.20)
				piece.scale = Vector2.ONE * base_scale * lerpf(
					0.92,
					1.0,
					clampf(progress / 0.25, 0.0, 1.0)
				)
			"flame_crown":
				piece.position = Vector2(0.0, -target_rect.size.y * 0.08)
				piece.scale = Vector2.ONE * base_scale
			"circular_impact":
				piece.position = Vector2.ZERO
				piece.scale = Vector2.ONE * base_scale * lerpf(
					0.72,
					1.08,
					smoothstep(0.725, 0.86, progress)
				)
	_visible_piece_roles.assign(active_roles)


static func _build_fallback_wreath_image() -> Image:
	var wreath_image := Image.create(128, 160, false, Image.FORMAT_RGBA8)
	wreath_image.fill(Color.TRANSPARENT)
	for y in range(wreath_image.get_height()):
		for x in range(wreath_image.get_width()):
			var uv := Vector2(
				float(x) / float(wreath_image.get_width() - 1),
				float(y) / float(wreath_image.get_height() - 1)
			)
			var edge_distance := minf(minf(uv.x, 1.0 - uv.x), minf(uv.y, 1.0 - uv.y))
			var flame_wave := 0.018 * (0.5 + 0.5 * sin(uv.x * 43.0 + uv.y * 21.0))
			var alpha := 1.0 - smoothstep(0.055 + flame_wave, 0.16 + flame_wave, edge_distance)
			var core := 1.0 - smoothstep(0.0, 0.075, edge_distance)
			wreath_image.set_pixel(x, y, Color(0.78, core, 0.0, alpha))
	return wreath_image


func _begin_activation_tween() -> void:
	if _activation_tween != null and _activation_tween.is_valid():
		_activation_tween.kill()
	_activation_tween = null
	envelope = 0.0
	activation_scale = 0.84
	if not is_inside_tree():
		return
	_activation_tween = create_tween()
	_activation_tween_start_count += 1
	_activation_tween.set_parallel(true)
	_activation_tween.tween_property(self, "envelope", 1.0, 0.22).set_trans(
		Tween.TRANS_QUAD
	).set_ease(Tween.EASE_OUT)
	_activation_tween.tween_property(self, "activation_scale", 1.0, 0.22).set_trans(
		Tween.TRANS_BACK
	).set_ease(Tween.EASE_OUT)

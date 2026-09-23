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
# AutoSprite flipbook of the approved lower_crescent + flame_crown composition
# (see the manifest for provenance, keying and QA). It replaces the two static
# pieces for every cut; circular_impact still comes from the 3-piece atlas.
# Kept as one res:// literal so the committed-symbol gate can pair it with its
# .import sidecar.
const MOTION_SHEET_PATH := "res://assets/ui/runtime_perk/tower_reward_upgrade_success_flame_motion_24f_autosprite_v1.png"
const MOTION_MANIFEST_PATH := (
	"res://assets/ui/runtime_perk/"
	+ "tower_reward_upgrade_success_flame_motion_24f_autosprite_v1_manifest.json"
)
const MOTION_SHEET_SIZE := Vector2i(3864, 3184)
const MOTION_GRID := Vector2i(6, 4)
const MOTION_CELL_SIZE := Vector2i(644, 796)
const MOTION_FRAME_COUNT := 24
# 24 fps over the 24 frames = 2x the native video speed; the effective 24 fps
# clears the sheet-animation smoothness contract (>= 22, no frame blending).
const MOTION_FPS := 24.0
# Where the card centre sits inside a cell, and how many approved-atlas pixels
# one cell pixel spans. Derived from the composite geometry, not the take.
const MOTION_CARD_CENTER_IN_CELL := Vector2(322.0, 376.349)
const MOTION_UNITS_PER_CELL_PX := Vector2(1.178998, 1.174592)
const MOTION_ROLE := "motion_flame"
const MOTION_SHEET_SOURCE := "autosprite_motion_v1"
# The sheet animates itself, so the shader band flicker is switched off on it.
const MOTION_FLICKER_FLOOR := 1.0
# Rise reveal spans the ignition cut: UPGRADE_SUCCESS_IGNITION_END_SEC /
# UPGRADE_SUCCESS_DURATION_SEC in tower_reward_pick_state.gd (0.50 / 2.00).
const IGNITION_PROGRESS_END := 0.25
const ROUTE_REVERSE_ENV := "FEEDBACK13_V4_BITMAP_ROUTE_REVERSE"

static var _flame_atlas_texture: Texture2D = null
static var _flame_piece_textures: Array[Texture2D] = []
static var _approved_flame_texture_promoted := false
static var _motion_sheet_texture: Texture2D = null
static var _motion_sheet_promoted := false
static var _fallback_wreath_texture: Texture2D = null
static var _ember_texture: Texture2D = null
static var _assets_prewarmed := false

var envelope := 0.0:
	set(value):
		envelope = clampf(value, 0.0, 1.0)
		if _flame_material != null:
			_flame_material.set_shader_parameter("envelope", envelope)
		if _motion_material != null:
			_motion_material.set_shader_parameter("envelope", envelope)

var activation_scale := 1.0:
	set(value):
		activation_scale = clampf(value, 0.0, 1.0)
		scale = Vector2.ONE * activation_scale

var _flame_pieces: Dictionary = {}
var _visible_piece_roles: Array[String] = []
var _flame_material: ShaderMaterial = null
var _motion_material: ShaderMaterial = null
var _motion_piece: Sprite2D = null
var _applied_motion_frame := -1
var _motion_rise_reveal := 1.0
var _burst_particles: GPUParticles2D = null
var _activation_tween: Tween = null
var _built := false
var _active := false
var _suppressed := false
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
	_motion_sheet_texture = null
	_motion_sheet_promoted = false
	var route_reverse := OS.get_environment(ROUTE_REVERSE_ENV)
	if route_reverse != "1":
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
	# The flipbook only ever replaces approved pieces, so it needs the atlas too
	# (circular_impact); without the atlas the procedural wreath stands alone.
	if _approved_flame_texture_promoted and route_reverse != "motion":
		_motion_sheet_texture = ProjectResourceLoader.load_imported_texture(
			MOTION_SHEET_PATH,
			"Missing Tower upgrade-success flame motion sheet: %s",
			"Failed to load Tower upgrade-success flame motion sheet: %s"
		)
		_motion_sheet_promoted = (
			_motion_sheet_texture != null
			and Vector2i(_motion_sheet_texture.get_size()) == MOTION_SHEET_SIZE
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
	# Readiness never waits on the flipbook (GRT-004): a missing sheet falls
	# back to the static pieces instead of re-loading every draw.
	_assets_prewarmed = (
		FLAME_SHADER is Shader
		and not _flame_piece_textures.is_empty()
		and _ember_texture != null
	)


# Frame for a presentation clock value. The tiny bias absorbs the float drift
# of summed physics deltas so frame boundaries land on the tick they belong to.
static func motion_frame_for_elapsed(elapsed: float) -> int:
	return posmod(floori(maxf(elapsed, 0.0) * MOTION_FPS + 1.0e-4), MOTION_FRAME_COUNT)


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
	# A screen-space surface drawn after the reward pick (the read-only map
	# preview) covers the board while the presentation clock is frozen. Hide
	# without resetting, so closing it neither re-ignites the tween nor fires
	# the burst embers a second time.
	if bool(model.get("fx_suppressed_by_map_preview", false)):
		_suspend()
		return
	_resume()
	var serial := int(model.get("serial", 0))
	var progress := clampf(float(model.get("progress", 0.0)), 0.0, 1.0)
	var elapsed := float(model.get("elapsed", progress * float(model.get("duration", 2.0))))
	var cut := str(model.get("cut", "ignition"))
	var static_lod := bool(model.get("static_hud_lod", false))
	var high_refresh_lod := bool(model.get("high_refresh_lod", false))
	var reduced_lod := static_lod or high_refresh_lod
	_lod_reason = "fps_cap" if static_lod else ("high_refresh" if high_refresh_lod else "normal")
	position = target_rect.get_center()
	_sync_piece_layout(target_rect, cut, progress)
	var detail_scale := 0.48 if reduced_lod else 1.0
	if _flame_material != null:
		_flame_material.set_shader_parameter("progress", progress)
		_flame_material.set_shader_parameter("detail_scale", detail_scale)
	if _motion_material != null:
		_motion_material.set_shader_parameter("progress", progress)
		_motion_material.set_shader_parameter("detail_scale", detail_scale)
		# Frames keep advancing under the reduced LOD paths: they are the default
		# for most players (60/72 fps caps).
		_apply_motion_frame(motion_frame_for_elapsed(elapsed))
		_motion_rise_reveal = smoothstep(0.0, IGNITION_PROGRESS_END, progress)
		_motion_material.set_shader_parameter("rise_reveal", _motion_rise_reveal)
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
	_suppressed = false
	visible = false
	_last_cut = "off"
	if _activation_tween != null and _activation_tween.is_valid():
		_activation_tween.kill()
	_activation_tween = null
	envelope = 0.0
	activation_scale = 1.0
	_visible_piece_roles.clear()
	_applied_motion_frame = -1
	_motion_rise_reveal = 1.0
	for piece_value in _flame_pieces.values():
		if piece_value is Sprite2D:
			(piece_value as Sprite2D).visible = false
	if _burst_particles != null:
		_burst_particles.emitting = false
		_burst_particles.speed_scale = 1.0


func get_pipeline_status() -> Dictionary:
	var motion_ready := _is_motion_route_ready()
	return {
		"assets_prewarmed": _assets_prewarmed,
		"shader_ready": FLAME_SHADER is Shader,
		"texture_piece_ready": not _flame_piece_textures.is_empty(),
		"texture_piece_count": FLAME_PIECE_COUNT if _approved_flame_texture_promoted else 1,
		"children_built": _built,
		"active": _active,
		"visible": visible,
		"suppressed": _suppressed,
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
		"motion_sheet_path": MOTION_SHEET_PATH,
		"motion_manifest_path": MOTION_MANIFEST_PATH,
		"motion_sheet_promoted": motion_ready,
		"motion_sheet_source": MOTION_SHEET_SOURCE if motion_ready else "unavailable",
		"motion_grid": MOTION_GRID,
		"motion_frame_count": MOTION_FRAME_COUNT,
		"motion_frame_seconds": 1.0 / MOTION_FPS,
		"motion_frame_index": _applied_motion_frame,
		"motion_rise_reveal": _motion_rise_reveal,
	}


# Single decision point for the flipbook route; the smoke overrides it to seal
# the static-piece fallback that ships when the sheet is unavailable.
func _is_motion_route_ready() -> bool:
	return _motion_sheet_promoted and _approved_flame_texture_promoted


func _build_children() -> void:
	if _built:
		return
	name = HOST_NAME
	z_index = 100
	# Discrete per-presentation placement plus idle-time tweens: interpolating
	# between physics ticks would glide the host from its previous spot (GRT-039).
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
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
		if _is_motion_route_ready():
			_build_motion_piece()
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


func _build_motion_piece() -> void:
	# Its own material: region and rise uniforms must not leak onto the atlas
	# pieces, whose UV lies in the 3-piece atlas.
	_motion_material = ShaderMaterial.new()
	_motion_material.shader = FLAME_SHADER
	_motion_material.set_shader_parameter("progress", 0.0)
	_motion_material.set_shader_parameter("envelope", 0.0)
	_motion_material.set_shader_parameter(
		"region_uv_size",
		Vector2(1.0 / float(MOTION_GRID.x), 1.0 / float(MOTION_GRID.y))
	)
	_motion_material.set_shader_parameter("flicker_floor", MOTION_FLICKER_FLOOR)
	_motion_piece = Sprite2D.new()
	_motion_piece.name = "MotionFlamePiece"
	_motion_piece.texture = _motion_sheet_texture
	_motion_piece.hframes = MOTION_GRID.x
	_motion_piece.vframes = MOTION_GRID.y
	_motion_piece.frame = 0
	_motion_piece.material = _motion_material
	_motion_piece.visible = false
	add_child(_motion_piece)
	# Same draw order as the approved pieces it replaces: under circular_impact.
	var impact_value: Variant = _flame_pieces.get("circular_impact", null)
	if impact_value is Node:
		move_child(_motion_piece, (impact_value as Node).get_index())
	_flame_pieces[MOTION_ROLE] = _motion_piece
	_applied_motion_frame = -1
	_apply_motion_frame(0)


func _apply_motion_frame(frame: int) -> void:
	if _motion_piece == null or _motion_material == null or frame == _applied_motion_frame:
		return
	_applied_motion_frame = frame
	_motion_piece.frame = frame
	var column := frame % MOTION_GRID.x
	var row := floori(float(frame) / float(MOTION_GRID.x))
	_motion_material.set_shader_parameter(
		"region_uv_min",
		Vector2(float(column) / float(MOTION_GRID.x), float(row) / float(MOTION_GRID.y))
	)


func _suspend() -> void:
	visible = false
	if not _suppressed:
		_suppressed = true
		if _activation_tween != null and _activation_tween.is_valid() and _activation_tween.is_running():
			_activation_tween.pause()
		if _burst_particles != null:
			_burst_particles.speed_scale = 0.0


func _resume() -> void:
	if not _suppressed:
		return
	_suppressed = false
	if _activation_tween != null and _activation_tween.is_valid():
		_activation_tween.play()
	if _burst_particles != null:
		_burst_particles.speed_scale = 1.0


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
	var motion_route := _is_motion_route_ready()
	var active_roles: Array[String] = []
	if motion_route:
		match cut:
			"burst":
				active_roles = [MOTION_ROLE, "circular_impact"]
			_:
				active_roles = [MOTION_ROLE]
	else:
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
	if _motion_piece != null:
		_motion_piece.visible = motion_route and active_roles.has(MOTION_ROLE)
		if _motion_piece.visible:
			var motion_scale := MOTION_UNITS_PER_CELL_PX * base_scale
			_motion_piece.scale = motion_scale
			_motion_piece.position = (
				Vector2(MOTION_CELL_SIZE) * 0.5 - MOTION_CARD_CENTER_IN_CELL
			) * motion_scale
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

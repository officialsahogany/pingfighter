extends Node2D

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const TEDDY_SKILL_SHADER := preload("res://shaders/stage3_teddy_skill_fx.gdshader")

const HOST_NAME := "Stage3TeddySkillFxHost"
const COTTON_POOL_SIZE := 5
const BOMB_POOL_SIZE := 5
const FRAGMENT_POOL_SIZE := 12
const HEART_TRAIL_POOL_SIZE := 12
const HEART_PARTICLE_POOL_SIZE := 12
const FULL_PARTICLE_AMOUNTS := {
	"cotton_throw": 18,
	"cotton_bomb": 22,
	"deadly_hug": 16,
	"heart_beam": 20,
}
const REDUCED_PARTICLE_AMOUNTS := {
	"cotton_throw": 8,
	"cotton_bomb": 9,
	"deadly_hug": 7,
	"heart_beam": 8,
}
const IDENTITY_ATLAS_PATH := (
	"res://assets/sprites/stage3/effects/"
	+ "stage3_poungui_skill_fx_4cell_runtime_imagegen_v1.png"
)
const IDENTITY_ATLAS_SIZE := Vector2i(2048, 512)
const IDENTITY_MANIFEST_PATH := (
	"res://assets/sprites/stage3/effects/"
	+ "stage3_poungui_skill_fx_4cell_runtime_imagegen_v1_manifest.json"
)
const IDENTITY_GRID := Vector2i(4, 1)
const IDENTITY_FRAME_COUNT := 4
const IDENTITY_CELL_SIZE := Vector2i(512, 512)
const IDENTITY_FRAME_ROLES := [
	"cotton_throw",
	"cotton_bomb",
	"deadly_hug",
	"heart_beam",
]
# Offline promotion isolates the four approved source modules at the alpha
# valley boundaries, then aspect-fits each into an equal transparent cell.
# Runtime regions are therefore exact and never sample a neighboring skill.
const IDENTITY_FRAME_REGIONS := [
	Rect2(0.0, 0.0, 512.0, 512.0),
	Rect2(512.0, 0.0, 512.0, 512.0),
	Rect2(1024.0, 0.0, 512.0, 512.0),
	Rect2(1536.0, 0.0, 512.0, 512.0),
]

static var _cotton_texture: Texture2D = null
static var _bomb_texture: Texture2D = null
static var _arm_texture: Texture2D = null
static var _heart_texture: Texture2D = null
static var _spark_texture: Texture2D = null
static var _identity_atlas_texture: Texture2D = null
static var _approved_identity_textures_promoted := false
static var _assets_prewarmed := false

var _cotton_channel: Node2D = null
var _bomb_channel: Node2D = null
var _hug_channel: Node2D = null
var _heart_channel: Node2D = null
var _cotton_sprites: Array[Sprite2D] = []
var _bomb_sprites: Array[Sprite2D] = []
var _fragment_sprites: Array[Sprite2D] = []
var _hug_arm_sprites: Array[Sprite2D] = []
var _heart_projectile_sprite: Sprite2D = null
var _heart_trail_sprites: Array[Sprite2D] = []
var _heart_particle_sprites: Array[Sprite2D] = []
var _cotton_particles: GPUParticles2D = null
var _bomb_particles: GPUParticles2D = null
var _hug_particles: GPUParticles2D = null
var _heart_particles: GPUParticles2D = null
var _cotton_material: ShaderMaterial = null
var _bomb_material: ShaderMaterial = null
var _hug_material: ShaderMaterial = null
var _heart_material: ShaderMaterial = null
var _channel_active := {
	"cotton_throw": false,
	"cotton_bomb": false,
	"deadly_hug": false,
	"heart_beam": false,
}
var _channel_tweens: Dictionary = {}
var _visible_piece_counts := {
	"cotton_throw": 0,
	"cotton_bomb": 0,
	"deadly_hug": 0,
	"heart_beam": 0,
}
var _active_skills: Array[String] = []
var _built := false
var _lod_reason := "none"
var _force_resource_fallback_for_tests := false


func _notification(what: int) -> void:
	if what != NOTIFICATION_ENTER_TREE:
		return
	for skill_id in _channel_active:
		if bool(_channel_active.get(skill_id, false)):
			_begin_channel_tween(skill_id, _get_channel_node(skill_id))


static func prewarm_assets() -> void:
	if _assets_prewarmed:
		return
	_identity_atlas_texture = null
	if OS.get_environment("FEEDBACK13_V5_BITMAP_ROUTE_REVERSE") != "1":
		_identity_atlas_texture = ProjectResourceLoader.load_imported_texture(
			IDENTITY_ATLAS_PATH,
			"Missing approved Poungui four-cell identity atlas: %s",
			"Failed to load approved Poungui four-cell identity atlas: %s"
		)
	var identity_pieces: Array[Texture2D] = []
	if (
		_identity_atlas_texture != null
		and Vector2i(_identity_atlas_texture.get_size()) == IDENTITY_ATLAS_SIZE
	):
		for region_value in IDENTITY_FRAME_REGIONS:
			var region: Rect2 = region_value
			var piece := AtlasTexture.new()
			piece.atlas = _identity_atlas_texture
			piece.region = region
			piece.filter_clip = true
			identity_pieces.append(piece)
	_approved_identity_textures_promoted = (
		identity_pieces.size() == IDENTITY_FRAME_COUNT
	)
	if _approved_identity_textures_promoted:
		_cotton_texture = identity_pieces[0]
		_bomb_texture = identity_pieces[1]
		_arm_texture = identity_pieces[2]
		_heart_texture = identity_pieces[3]
	else:
		_cotton_texture = ImageTexture.create_from_image(_build_cotton_image())
		_bomb_texture = ImageTexture.create_from_image(_build_bomb_image())
		_arm_texture = ImageTexture.create_from_image(_build_arm_image())
		_heart_texture = ImageTexture.create_from_image(_build_heart_image())
	_spark_texture = ImageTexture.create_from_image(_build_spark_image())
	_assets_prewarmed = (
		TEDDY_SKILL_SHADER is Shader
		and _cotton_texture != null
		and _bomb_texture != null
		and _arm_texture != null
		and _heart_texture != null
		and _spark_texture != null
	)


func prewarm_node_pipeline() -> void:
	prewarm_assets()
	_build_children()


func sync_effect(context: Dictionary, shake_offset: Vector2 = Vector2.ZERO) -> void:
	if not is_modular_route_ready():
		reset_host()
		return
	if str(context.get("stage_boss_variant", "")) != "teddy_bear":
		reset_host()
		return
	var game_offset := _as_vector2(context.get("game_offset", Vector2.ZERO), Vector2.ZERO)
	var render_scale := maxf(0.001, float(context.get("render_scale", 1.0)))
	position = game_offset
	scale = Vector2.ONE * render_scale
	var cotton_projectiles := _as_array(context.get("stage3_teddy_cotton_projectiles", []))
	var cotton_windup := clampf(
		float(context.get("stage3_teddy_cotton_throw_windup_ratio", 0.0)),
		0.0,
		1.0
	)
	var bombs := _as_array(context.get("stage3_teddy_cotton_bombs", []))
	var fragments := _as_array(context.get("stage3_teddy_cotton_fragments", []))
	var bomb_windup := clampf(
		float(context.get("stage3_teddy_cotton_bomb_windup_ratio", 0.0)),
		0.0,
		1.0
	)
	var hug_active := (
		bool(context.get("stage3_teddy_hug_rush_active", false))
		or float(context.get("stage3_teddy_hug_ratio", 0.0)) > 0.0
	)
	var heart_projectile_value: Variant = context.get("stage3_teddy_heart_projectile", {})
	var heart_projectile: Dictionary = (
		heart_projectile_value as Dictionary
		if heart_projectile_value is Dictionary
		else {}
	)
	var heart_trail := _as_array(context.get("stage3_teddy_heart_trail", []))
	var heart_motes := _as_array(context.get("stage3_teddy_heart_particles", []))
	var cotton_active := cotton_windup > 0.0 or not cotton_projectiles.is_empty()
	var bomb_active := bomb_windup > 0.0 or not bombs.is_empty() or not fragments.is_empty()
	var heart_active := (
		not heart_projectile.is_empty()
		or not heart_trail.is_empty()
		or not heart_motes.is_empty()
	)
	_sync_lod(context)
	_set_channel_active("cotton_throw", _cotton_channel, cotton_active)
	_set_channel_active("cotton_bomb", _bomb_channel, bomb_active)
	_set_channel_active("deadly_hug", _hug_channel, hug_active)
	_set_channel_active("heart_beam", _heart_channel, heart_active)
	_sync_cotton_throw(context, shake_offset, cotton_windup, cotton_projectiles)
	_sync_cotton_bomb(context, shake_offset, bomb_windup, bombs, fragments)
	_sync_deadly_hug(context, shake_offset)
	_sync_heart_beam(context, shake_offset, heart_projectile, heart_trail, heart_motes)
	_active_skills.clear()
	for skill_id in _channel_active:
		if bool(_channel_active.get(skill_id, false)):
			_active_skills.append(str(skill_id))
	visible = not _active_skills.is_empty()


func reset_host() -> void:
	visible = false
	_active_skills.clear()
	for skill_id in _channel_active:
		_channel_active[skill_id] = false
		_visible_piece_counts[skill_id] = 0
		var channel := _get_channel_node(skill_id)
		if channel != null:
			channel.visible = false
			channel.scale = Vector2.ONE
	for tween_value: Variant in _channel_tweens.values():
		if tween_value is Tween and (tween_value as Tween).is_valid():
			(tween_value as Tween).kill()
	_channel_tweens.clear()
	for particles in [_cotton_particles, _bomb_particles, _hug_particles, _heart_particles]:
		if particles != null:
			particles.emitting = false
	_hide_sprite_pool(_cotton_sprites)
	_hide_sprite_pool(_bomb_sprites)
	_hide_sprite_pool(_fragment_sprites)
	_hide_sprite_pool(_hug_arm_sprites)
	_hide_sprite_pool(_heart_trail_sprites)
	_hide_sprite_pool(_heart_particle_sprites)
	if _heart_projectile_sprite != null:
		_heart_projectile_sprite.visible = false


func set_force_resource_fallback_for_tests(enabled: bool) -> void:
	_force_resource_fallback_for_tests = enabled
	if enabled:
		reset_host()


func is_modular_route_ready() -> bool:
	return (
		_assets_prewarmed
		and _built
		and _approved_identity_textures_promoted
		and not _force_resource_fallback_for_tests
	)


func get_pipeline_status() -> Dictionary:
	var particle_amounts := {
		"cotton_throw": _cotton_particles.amount if _cotton_particles != null else 0,
		"cotton_bomb": _bomb_particles.amount if _bomb_particles != null else 0,
		"deadly_hug": _hug_particles.amount if _hug_particles != null else 0,
		"heart_beam": _heart_particles.amount if _heart_particles != null else 0,
	}
	return {
		"assets_prewarmed": _assets_prewarmed,
		"shader_ready": TEDDY_SKILL_SHADER is Shader,
		"texture_piece_count": 5 if _assets_prewarmed else 0,
		"children_built": _built,
		"active": not _active_skills.is_empty(),
		"visible": visible,
		"active_skills": _active_skills.duplicate(),
		"visible_piece_counts": _visible_piece_counts.duplicate(true),
		"particle_amounts": particle_amounts,
		"particle_amount_total": (
			int(particle_amounts["cotton_throw"])
			+ int(particle_amounts["cotton_bomb"])
			+ int(particle_amounts["deadly_hug"])
			+ int(particle_amounts["heart_beam"])
		),
		"full_particle_budget": 76,
		"reduced_particle_budget": 32,
		"lod_reason": _lod_reason,
		"inside_tree": is_inside_tree(),
		"parent_name": str(get_parent().name) if get_parent() != null else "",
		"screen_origin": position,
		"render_scale": scale.x,
		"identity_atlas_path": IDENTITY_ATLAS_PATH,
		"identity_manifest_path": IDENTITY_MANIFEST_PATH,
		"identity_atlas_size": IDENTITY_ATLAS_SIZE,
		"identity_grid": IDENTITY_GRID,
		"identity_cell_size": IDENTITY_CELL_SIZE,
		"identity_frame_count": IDENTITY_FRAME_COUNT,
		"identity_frame_roles": IDENTITY_FRAME_ROLES.duplicate(),
		"identity_frame_regions": IDENTITY_FRAME_REGIONS.duplicate(),
		"approved_identity_textures_promoted": _approved_identity_textures_promoted,
		"modular_route_ready": is_modular_route_ready(),
		"force_resource_fallback_for_tests": _force_resource_fallback_for_tests,
		"texture_piece_source": (
			"approved_imagegen_v1"
			if _approved_identity_textures_promoted
			else "procedural_host_staging_suppressed"
		),
	}


func _build_children() -> void:
	if _built:
		return
	name = HOST_NAME
	z_index = 70
	_cotton_channel = _new_channel("CottonThrowModularChannel")
	_bomb_channel = _new_channel("CottonBombModularChannel")
	_hug_channel = _new_channel("DeadlyHugModularChannel")
	_heart_channel = _new_channel("HeartBeamModularChannel")
	_cotton_material = _new_material(0.0)
	_bomb_material = _new_material(1.0)
	_hug_material = _new_material(2.0)
	_heart_material = _new_material(3.0)
	for index in range(COTTON_POOL_SIZE):
		_cotton_sprites.append(_new_piece(
			_cotton_channel,
			_cotton_texture,
			_cotton_material,
			"CottonThrowPiece%02d" % index
		))
	for index in range(BOMB_POOL_SIZE):
		_bomb_sprites.append(_new_piece(
			_bomb_channel,
			_bomb_texture,
			_bomb_material,
			"CottonBombPiece%02d" % index
		))
	for index in range(FRAGMENT_POOL_SIZE):
		_fragment_sprites.append(_new_piece(
			_bomb_channel,
			_cotton_texture,
			_bomb_material,
			"CottonFragmentPiece%02d" % index
		))
	var hug_piece_count := 1 if _approved_identity_textures_promoted else 2
	for index in range(hug_piece_count):
		_hug_arm_sprites.append(_new_piece(
			_hug_channel,
			_arm_texture,
			_hug_material,
			"DeadlyHugArmPiece%02d" % index
		))
	_heart_projectile_sprite = _new_piece(
		_heart_channel,
		_heart_texture,
		_heart_material,
		"HeartBeamCorePiece"
	)
	for index in range(HEART_TRAIL_POOL_SIZE):
		_heart_trail_sprites.append(_new_piece(
			_heart_channel,
			_heart_texture,
			_heart_material,
			"HeartTrailPiece%02d" % index
		))
	for index in range(HEART_PARTICLE_POOL_SIZE):
		_heart_particle_sprites.append(_new_piece(
			_heart_channel,
			_heart_texture,
			_heart_material,
			"HeartMotePiece%02d" % index
		))
	_cotton_particles = _new_particles(
		_cotton_channel,
		"CottonThrowFiberParticles",
		Color(1.0, 0.78, 0.88, 0.76)
	)
	_bomb_particles = _new_particles(
		_bomb_channel,
		"CottonBombSparkParticles",
		Color(1.0, 0.22, 0.44, 0.82)
	)
	_hug_particles = _new_particles(
		_hug_channel,
		"DeadlyHugSoulParticles",
		Color(0.92, 0.22, 0.18, 0.68)
	)
	_heart_particles = _new_particles(
		_heart_channel,
		"HeartBeamPrismParticles",
		Color(1.0, 0.24, 0.66, 0.84)
	)
	visible = false
	_built = true


func _sync_lod(context: Dictionary) -> void:
	var reduced := bool(context.get("pillar_hud_static_lod", false))
	_lod_reason = "static_hud" if reduced else "normal"
	if not reduced and BattleRenderQuality.is_fps_cap_lod_active():
		reduced = true
		_lod_reason = "fps_cap"
	elif not reduced and BattleRenderQuality.is_high_refresh_lod_active():
		reduced = true
		_lod_reason = "high_refresh"
	var detail_scale := 0.48 if reduced else 1.0
	for material in [_cotton_material, _bomb_material, _hug_material, _heart_material]:
		if material != null:
			material.set_shader_parameter("detail_scale", detail_scale)
	_cotton_particles.amount = int(
		REDUCED_PARTICLE_AMOUNTS["cotton_throw"]
		if reduced
		else FULL_PARTICLE_AMOUNTS["cotton_throw"]
	)
	_bomb_particles.amount = int(
		REDUCED_PARTICLE_AMOUNTS["cotton_bomb"]
		if reduced
		else FULL_PARTICLE_AMOUNTS["cotton_bomb"]
	)
	_hug_particles.amount = int(
		REDUCED_PARTICLE_AMOUNTS["deadly_hug"]
		if reduced
		else FULL_PARTICLE_AMOUNTS["deadly_hug"]
	)
	_heart_particles.amount = int(
		REDUCED_PARTICLE_AMOUNTS["heart_beam"]
		if reduced
		else FULL_PARTICLE_AMOUNTS["heart_beam"]
	)


func _sync_cotton_throw(
	context: Dictionary,
	shake_offset: Vector2,
	windup: float,
	projectiles: Array
) -> void:
	if not bool(_channel_active["cotton_throw"]):
		_hide_sprite_pool(_cotton_sprites)
		_cotton_particles.emitting = false
		_visible_piece_counts["cotton_throw"] = 0
		return
	var anchor := _boss_bottom_center(context) + shake_offset
	_cotton_channel.position = anchor
	_cotton_material.set_shader_parameter("effect_phase", windup * TAU * 2.0)
	_cotton_material.set_shader_parameter("energy", maxf(0.52, windup))
	var visible_count := 0
	if projectiles.is_empty():
		for index in range(mini(4, _cotton_sprites.size())):
			var angle := (1.0 - windup) * TAU * 2.0 + float(index) * PI * 0.5
			var sprite := _cotton_sprites[index]
			sprite.position = Vector2.from_angle(angle) * (18.0 + windup * 24.0)
			sprite.scale = Vector2.ONE * (
				(22.0 + (1.0 - windup) * 15.0)
				/ float(_cotton_texture.get_width())
			)
			sprite.visible = true
			visible_count += 1
	else:
		for index in range(mini(projectiles.size(), _cotton_sprites.size())):
			var value: Variant = projectiles[index]
			if not (value is Dictionary):
				continue
			var projectile := value as Dictionary
			var size := maxf(4.0, float(projectile.get("size", 22.0)))
			var sprite := _cotton_sprites[index]
			sprite.position = (
				_as_vector2(projectile.get("pos", Vector2.ZERO), Vector2.ZERO)
				+ shake_offset
				- anchor
			)
			sprite.rotation = float(projectile.get("wobble", 0.0)) * 0.18
			sprite.scale = Vector2.ONE * (size * 2.25 / float(_cotton_texture.get_width()))
			sprite.visible = true
			visible_count += 1
	_hide_pool_tail(_cotton_sprites, visible_count)
	_cotton_particles.position = Vector2.ZERO
	_cotton_particles.emitting = true
	_visible_piece_counts["cotton_throw"] = visible_count


func _sync_cotton_bomb(
	context: Dictionary,
	shake_offset: Vector2,
	windup: float,
	bombs: Array,
	fragments: Array
) -> void:
	if not bool(_channel_active["cotton_bomb"]):
		_hide_sprite_pool(_bomb_sprites)
		_hide_sprite_pool(_fragment_sprites)
		_bomb_particles.emitting = false
		_visible_piece_counts["cotton_bomb"] = 0
		return
	var anchor := _boss_bottom_center(context) + shake_offset
	_bomb_channel.position = anchor
	_bomb_material.set_shader_parameter("effect_phase", windup * TAU * 3.0)
	_bomb_material.set_shader_parameter("energy", maxf(0.60, windup))
	var bomb_count := 0
	if bombs.is_empty() and windup > 0.0:
		for index in range(mini(5, _bomb_sprites.size())):
			var angle := (1.0 - windup) * TAU * 3.0 + float(index) * TAU / 5.0
			var sprite := _bomb_sprites[index]
			sprite.position = Vector2.from_angle(angle) * (22.0 + windup * 34.0)
			sprite.scale = Vector2.ONE * (
				(24.0 + (1.0 - windup) * 20.0)
				/ float(_bomb_texture.get_width())
			)
			sprite.visible = true
			bomb_count += 1
	else:
		for index in range(mini(bombs.size(), _bomb_sprites.size())):
			var value: Variant = bombs[index]
			if not (value is Dictionary):
				continue
			var bomb := value as Dictionary
			var size := maxf(5.0, float(bomb.get("size", 24.0)))
			var sprite := _bomb_sprites[index]
			sprite.position = _as_vector2(bomb.get("pos", Vector2.ZERO), Vector2.ZERO) + shake_offset - anchor
			sprite.rotation = float(bomb.get("pulse", 0.0)) * 0.14
			sprite.scale = Vector2.ONE * (size * 2.35 / float(_bomb_texture.get_width()))
			sprite.visible = true
			bomb_count += 1
	_hide_pool_tail(_bomb_sprites, bomb_count)
	var fragment_count := 0
	for index in range(mini(fragments.size(), _fragment_sprites.size())):
		var value: Variant = fragments[index]
		if not (value is Dictionary):
			continue
		var fragment := value as Dictionary
		var size := maxf(3.0, float(fragment.get("size", 10.0)))
		var sprite := _fragment_sprites[index]
		sprite.position = _as_vector2(fragment.get("pos", Vector2.ZERO), Vector2.ZERO) + shake_offset - anchor
		sprite.scale = Vector2.ONE * (size * 2.0 / float(_cotton_texture.get_width()))
		sprite.visible = true
		fragment_count += 1
	_hide_pool_tail(_fragment_sprites, fragment_count)
	_bomb_particles.position = Vector2.ZERO
	_bomb_particles.emitting = true
	_visible_piece_counts["cotton_bomb"] = bomb_count + fragment_count


func _sync_deadly_hug(context: Dictionary, shake_offset: Vector2) -> void:
	if not bool(_channel_active["deadly_hug"]):
		_hide_sprite_pool(_hug_arm_sprites)
		_hug_particles.emitting = false
		_visible_piece_counts["deadly_hug"] = 0
		return
	var rush_active := bool(context.get("stage3_teddy_hug_rush_active", false))
	var ratio := clampf(float(context.get("stage3_teddy_hug_ratio", 0.0)), 0.0, 1.0)
	var center := Vector2(380.0, 675.0)
	if rush_active:
		center.y = float(context.get("stage3_teddy_hug_rush_y", 0.0))
	_hug_channel.position = center + shake_offset
	_hug_material.set_shader_parameter("effect_phase", ratio * TAU * 2.0)
	_hug_material.set_shader_parameter("energy", 0.72 + ratio * 0.28)
	for index in range(_hug_arm_sprites.size()):
		var sprite := _hug_arm_sprites[index]
		if _approved_identity_textures_promoted:
			sprite.position = Vector2(0.0, -116.0 + ratio * 12.0)
			sprite.rotation = 0.0
			sprite.flip_h = false
			sprite.scale = Vector2.ONE * (
				(330.0 + ratio * 42.0) / float(_arm_texture.get_width())
			)
		else:
			var side := -1.0 if index == 0 else 1.0
			sprite.position = Vector2(side * (98.0 - ratio * 20.0), 10.0)
			sprite.rotation = side * (-0.20 - ratio * 0.12)
			sprite.flip_h = index == 0
			sprite.scale = Vector2(1.72, 1.18) * (0.86 + ratio * 0.24)
		sprite.visible = true
	_hug_particles.position = Vector2(0.0, -10.0)
	_hug_particles.emitting = true
	_visible_piece_counts["deadly_hug"] = _hug_arm_sprites.size()


func _sync_heart_beam(
	context: Dictionary,
	shake_offset: Vector2,
	projectile: Dictionary,
	trail: Array,
	motes: Array
) -> void:
	if not bool(_channel_active["heart_beam"]):
		_heart_projectile_sprite.visible = false
		_hide_sprite_pool(_heart_trail_sprites)
		_hide_sprite_pool(_heart_particle_sprites)
		_heart_particles.emitting = false
		_visible_piece_counts["heart_beam"] = 0
		return
	var anchor := _boss_bottom_center(context) + shake_offset
	if not projectile.is_empty():
		anchor = _as_vector2(projectile.get("pos", anchor), anchor) + shake_offset
	_heart_channel.position = anchor
	_heart_material.set_shader_parameter("effect_phase", float(trail.size()) * 0.37)
	_heart_material.set_shader_parameter("energy", 1.0)
	var visible_count := 0
	if not projectile.is_empty():
		var size := maxf(5.0, float(projectile.get("size", 12.0)))
		_heart_projectile_sprite.position = Vector2.ZERO
		_heart_projectile_sprite.scale = Vector2.ONE * (size * 2.7 / float(_heart_texture.get_width()))
		_heart_projectile_sprite.visible = true
		visible_count += 1
	else:
		_heart_projectile_sprite.visible = false
	var trail_count := 0
	for index in range(mini(trail.size(), _heart_trail_sprites.size())):
		var value: Variant = trail[index]
		if not (value is Dictionary):
			continue
		var entry := value as Dictionary
		var life := clampf(float(entry.get("life", 0.0)), 0.0, 1.0)
		var sprite := _heart_trail_sprites[index]
		sprite.position = _as_vector2(entry.get("pos", Vector2.ZERO), Vector2.ZERO) + shake_offset - anchor
		sprite.scale = Vector2.ONE * (
			(10.0 + life * 12.0) / float(_heart_texture.get_width())
		)
		sprite.modulate = Color(1.0, 1.0, 1.0, life * 0.72)
		sprite.visible = true
		trail_count += 1
	_hide_pool_tail(_heart_trail_sprites, trail_count)
	var mote_count := 0
	for index in range(mini(motes.size(), _heart_particle_sprites.size())):
		var value: Variant = motes[index]
		if not (value is Dictionary):
			continue
		var entry := value as Dictionary
		var life := clampf(float(entry.get("life", 0.0)), 0.0, 1.0)
		var size := maxf(2.0, float(entry.get("size", 4.0)))
		var sprite := _heart_particle_sprites[index]
		sprite.position = _as_vector2(entry.get("pos", Vector2.ZERO), Vector2.ZERO) + shake_offset - anchor
		sprite.scale = Vector2.ONE * (size * 2.0 / float(_heart_texture.get_width()))
		sprite.modulate = Color(1.0, 1.0, 1.0, life)
		sprite.visible = true
		mote_count += 1
	_hide_pool_tail(_heart_particle_sprites, mote_count)
	_heart_particles.position = Vector2.ZERO
	_heart_particles.emitting = true
	_visible_piece_counts["heart_beam"] = visible_count + trail_count + mote_count


func _set_channel_active(skill_id: String, channel: Node2D, next_active: bool) -> void:
	var was_active := bool(_channel_active.get(skill_id, false))
	_channel_active[skill_id] = next_active
	channel.visible = next_active
	if next_active and not was_active:
		_begin_channel_tween(skill_id, channel)
	elif not next_active:
		channel.scale = Vector2.ONE


func _begin_channel_tween(skill_id: String, channel: Node2D) -> void:
	if channel == null:
		return
	var prior_value: Variant = _channel_tweens.get(skill_id)
	if prior_value is Tween and (prior_value as Tween).is_valid():
		(prior_value as Tween).kill()
	channel.scale = Vector2.ONE * 0.76
	if not is_inside_tree():
		channel.scale = Vector2.ONE
		return
	var tween := create_tween()
	tween.tween_property(channel, "scale", Vector2.ONE * 1.08, 0.16).set_trans(
		Tween.TRANS_BACK
	).set_ease(Tween.EASE_OUT)
	tween.tween_property(channel, "scale", Vector2.ONE, 0.10).set_trans(
		Tween.TRANS_QUAD
	).set_ease(Tween.EASE_IN_OUT)
	_channel_tweens[skill_id] = tween


func _new_channel(channel_name: String) -> Node2D:
	var channel := Node2D.new()
	channel.name = channel_name
	channel.visible = false
	add_child(channel)
	return channel


func _new_material(palette_id: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = TEDDY_SKILL_SHADER
	material.set_shader_parameter("palette_id", palette_id)
	material.set_shader_parameter("effect_phase", 0.0)
	material.set_shader_parameter("energy", 1.0)
	material.set_shader_parameter("envelope", 1.0)
	material.set_shader_parameter("detail_scale", 1.0)
	return material


func _new_piece(
	parent: Node2D,
	texture: Texture2D,
	material: ShaderMaterial,
	piece_name: String
) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = piece_name
	sprite.texture = texture
	sprite.material = material
	sprite.visible = false
	parent.add_child(sprite)
	return sprite


func _new_particles(
	parent: Node2D,
	particle_name: String,
	color: Color
) -> GPUParticles2D:
	var particles := GPUParticles2D.new()
	particles.name = particle_name
	particles.amount = 8
	particles.emitting = false
	particles.lifetime = 0.72
	particles.randomness = 0.46
	particles.preprocess = 0.12
	particles.texture = _spark_texture
	var process_material := ParticleProcessMaterial.new()
	process_material.direction = Vector3(0.0, -1.0, 0.0)
	process_material.spread = 180.0
	process_material.initial_velocity_min = 22.0
	process_material.initial_velocity_max = 74.0
	process_material.gravity = Vector3(0.0, 18.0, 0.0)
	process_material.scale_min = 0.18
	process_material.scale_max = 0.62
	process_material.color = color
	particles.process_material = process_material
	var canvas_material := CanvasItemMaterial.new()
	canvas_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	particles.material = canvas_material
	parent.add_child(particles)
	return particles


func _get_channel_node(skill_id: String) -> Node2D:
	match skill_id:
		"cotton_throw":
			return _cotton_channel
		"cotton_bomb":
			return _bomb_channel
		"deadly_hug":
			return _hug_channel
		"heart_beam":
			return _heart_channel
	return null


func _hide_sprite_pool(pool: Array[Sprite2D]) -> void:
	for sprite in pool:
		sprite.visible = false


func _hide_pool_tail(pool: Array[Sprite2D], visible_count: int) -> void:
	for index in range(clampi(visible_count, 0, pool.size()), pool.size()):
		pool[index].visible = false


func _boss_bottom_center(context: Dictionary) -> Vector2:
	var boss_pos := _as_vector2(
		context.get("boss_draw_pos", context.get("boss_pos", Vector2(330.0, 25.0))),
		Vector2(330.0, 25.0)
	)
	var paddle_size := _as_vector2(
		context.get("boss_paddle_size", Vector2(100.0, 40.0)),
		Vector2(100.0, 40.0)
	)
	return boss_pos + Vector2(paddle_size.x * 0.5, paddle_size.y)


func _as_array(value: Variant) -> Array:
	return value if value is Array else []


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback


static func _build_cotton_image() -> Image:
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for y in range(64):
		for x in range(64):
			var p := (Vector2(float(x), float(y)) - Vector2(31.5, 31.5)) / 31.5
			var alpha := 1.0 - smoothstep(0.68, 0.96, p.length())
			for center in [Vector2(-0.34, -0.12), Vector2(0.30, -0.18), Vector2(0.0, 0.26)]:
				alpha = maxf(alpha, 1.0 - smoothstep(0.34, 0.62, p.distance_to(center)))
			var highlight := clampf(1.0 - p.distance_to(Vector2(-0.28, -0.32)), 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 0.80 + highlight * 0.18, 0.86 + highlight * 0.14, alpha))
	return image


static func _build_bomb_image() -> Image:
	var image := Image.create(72, 72, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for y in range(72):
		for x in range(72):
			var p := (Vector2(float(x), float(y)) - Vector2(35.5, 35.5)) / 35.5
			var angle := atan2(p.y, p.x)
			var radius := 0.72 + sin(angle * 7.0) * 0.08
			var alpha := 1.0 - smoothstep(radius, radius + 0.14, p.length())
			var core := 1.0 - smoothstep(0.0, 0.55, p.length())
			image.set_pixel(x, y, Color(1.0, 0.18 + core * 0.32, 0.42 + core * 0.34, alpha))
	return image


static func _build_arm_image() -> Image:
	var image := Image.create(112, 64, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for y in range(64):
		for x in range(112):
			var p := Vector2(
				(float(x) - 55.5) / 55.5,
				(float(y) - 31.5) / 31.5
			)
			var d := pow(p.x / 0.96, 2.0) + pow(p.y / 0.72, 2.0)
			var alpha := 1.0 - smoothstep(0.76, 1.05, d)
			var seam := 0.5 + 0.5 * sin((p.x + p.y) * 24.0)
			image.set_pixel(x, y, Color(0.76 + seam * 0.16, 0.14, 0.10, alpha))
	return image


static func _build_heart_image() -> Image:
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for y in range(64):
		for x in range(64):
			var p := Vector2(
				(float(x) - 31.5) / 23.0,
				-(float(y) - 31.5) / 23.0
			)
			p.y += 0.18
			var base := p.x * p.x + p.y * p.y - 1.0
			var field := base * base * base - p.x * p.x * p.y * p.y * p.y
			var alpha := 1.0 - smoothstep(-0.02, 0.08, field)
			var highlight := clampf(1.0 - p.distance_to(Vector2(-0.35, 0.45)), 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 0.12 + highlight * 0.32, 0.50 + highlight * 0.35, alpha))
	return image


static func _build_spark_image() -> Image:
	var image := Image.create(20, 20, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for y in range(20):
		for x in range(20):
			var distance := absf(float(x) - 9.5) + absf(float(y) - 9.5)
			var alpha := clampf((9.5 - distance) / 3.0, 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 0.72, 0.84, alpha))
	return image

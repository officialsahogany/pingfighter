extends Control

const Geometry := preload("res://scripts/stages/stage6/stage6_tetriser_geometry.gd")

var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)

# Stage 6 테트리서 크리스탈 실드 FX 호스트.
#
# 기존 즉시모드 경로는 블록 하나당 `draw_rect` 네 개(글로우/본체/하이라이트/
# 테두리선)였다. 여기서는 결정 굴절과 내부 반사가 보이는 겹으로 바꾼다.
#
#   CrystalFacet[i]   결정 본체   — 육각 패싯 + 내부 반사 스윕 + 색분산 + 코스틱
#   FormationBand     형성 띠     — draw_arc 스트로크를 대신하는 채움 고리
#   FormationSweep    형성 진행   — 띠를 도는 빛 하나(꼬리 감쇠)
#   ShardBurst[0..2]  피격 증발   — 결정이 깨져 날아가는 파편(한 번에 최대 3블록)
#
# 결정 스프라이트 24개는 머티리얼 하나를 공유한다. 인스턴스 변주는 셰이더가
# MODEL_MATRIX 원점 해시에서 뽑고, 블록 색과 파쇄량은 modulate 로 넘긴다
# (rgb = 블록 색, a = 1 - 파쇄량).
#
# 좌표 계약은 beam fx host 와 같다. 자신이 플레이필드 크기 클리핑 Control 이고
# (GRT-045) 자식 bridge 만 render_scale 로 키운다.

const FxTextureCache := preload("res://scripts/stages/stage6/stage6_tetriser_fx_texture_cache.gd")
const CRYSTAL_SHADER_PATH := "res://shaders/stage6_tetriser_crystal.gdshader"

const HOST_NAME := "Stage6TetriserCrystalFxHost"
const MAX_BLOCK_SPRITES := 24
const SHARD_EMITTER_COUNT := 3
const SHARD_AMOUNT := 26
const PARTICLE_FIXED_FPS := 30
# 블록 논리 크기 대비 쿼드 배율. 결정 실루엣은 쿼드 반경의 약 0.72 를 차지하고
# 나머지는 헤일로/코스틱이 번질 여유다.
const QUAD_SIZE_RATIO := 3.0
const SHARD_QUALITY_GATE := 0.55
const FORMATION_QUALITY_GATE := 0.35

static var _crystal_shader: Shader = null
static var _prewarmed := false

var elapsed_sec := 0.0

var _state: Dictionary = {}
var _built := false
var _active := false
var _bridge: Node2D = null
var _crystal_material: ShaderMaterial = null
var _additive_material: CanvasItemMaterial = null
var _crystal_sprites: Array[Sprite2D] = []
var _formation_band: Sprite2D = null
var _formation_sweep: Sprite2D = null
var _shard_emitters: Array[GPUParticles2D] = []
var _shard_cursor := 0
var _seen_evaporating: Dictionary = {}
var _visible_block_count := 0


static func prewarm_assets() -> void:
	if _prewarmed:
		return
	FxTextureCache.prewarm()
	_load_crystal_shader()
	_prewarmed = true


static func build_pipeline_status() -> Dictionary:
	prewarm_assets()
	return {
		"stage6_tetriser_crystal_shader_ready": _crystal_shader != null,
		"stage6_tetriser_crystal_shader_path": CRYSTAL_SHADER_PATH,
		"stage6_tetriser_crystal_body_texture_ready": FxTextureCache.get_texture("crystal_body") != null,
		"stage6_tetriser_crystal_ring_texture_ready": FxTextureCache.get_texture("crystal_ring") != null,
		"stage6_tetriser_crystal_sweep_texture_ready": FxTextureCache.get_texture("crystal_sweep") != null,
		"stage6_tetriser_crystal_block_sprite_budget": MAX_BLOCK_SPRITES,
	}


static func _load_crystal_shader() -> Shader:
	if _crystal_shader != null:
		return _crystal_shader
	var loaded: Resource = load(CRYSTAL_SHADER_PATH)
	if loaded is Shader:
		_crystal_shader = loaded as Shader
	return _crystal_shader


func _ready() -> void:
	name = HOST_NAME
	z_as_relative = false
	z_index = 8
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_process(false)
	_build_children()
	# beam fx host 와 같은 이유. _ready 는 첫 sync_state 뒤에 온다.
	if _state.is_empty():
		set_active(false)


func sync_state(next_state: Dictionary, active: bool) -> void:
	if not _built:
		_build_children()
	_state = next_state
	elapsed_sec = float(Time.get_ticks_msec()) / 1000.0
	var blocks: Array = next_state.get("blocks", []) as Array
	var should_show: bool = active and _built and not blocks.is_empty()
	set_active(should_show)
	if not should_show:
		_seen_evaporating.clear()
		return
	_apply_layout()
	_apply_blocks(blocks)
	_apply_formation()


func can_handle_state(next_state: Dictionary) -> bool:
	var blocks: Array = next_state.get("blocks", []) as Array
	return not blocks.is_empty()


func is_showing() -> bool:
	return _active and _visible_block_count > 0


func get_visible_block_count() -> int:
	return _visible_block_count


func set_active(active: bool) -> void:
	_active = active
	visible = active
	set_process(false)
	if active:
		return
	_visible_block_count = 0
	for sprite in _crystal_sprites:
		if sprite != null:
			sprite.visible = false
	if _formation_band != null:
		_formation_band.visible = false
	if _formation_sweep != null:
		_formation_sweep.visible = false
	for emitter in _shard_emitters:
		if emitter != null:
			emitter.emitting = false


func tear_down(free_self: bool = false) -> void:
	_state = {}
	_seen_evaporating.clear()
	set_active(false)
	if free_self:
		queue_free()


func prewarm_pipeline_for_boot() -> void:
	prewarm_assets()
	if not _built:
		_build_children()
	if not _built:
		return
	var blocks: Array = []
	for i in range(4):
		var angle: float = TAU * float(i) / 4.0
		blocks.append({
			"position": Geometry.DEFAULT_SIZE * 0.5 + Vector2(cos(angle), sin(angle)) * 165.0,
			"size": 16.0,
			"color": Color.from_hsv(float(i) / 4.0, 0.62, 1.0, 1.0),
			"alpha": 1.0 if i > 0 else 0.45,
			"evaporating": i == 0,
			"source": Vector2(34.0, 110.0 + float(i) * 40.0),
		})
	_state = {
		"blocks": blocks,
		"center": Geometry.DEFAULT_SIZE * 0.5,
		"radius": 165.0,
		"formation_progress": 0.6,
		"freeze_active": true,
		"clip_position": Vector2.ZERO,
		"clip_size": Geometry.DEFAULT_SIZE,
		"render_scale": 1.0,
		"quality_scale": 1.0,
	}
	set_active(true)
	_apply_layout()
	_apply_blocks(blocks)
	_apply_formation()


func get_debug_status() -> Dictionary:
	return {
		"built": _built,
		"active": _active,
		"visible": visible,
		"clip_contents": clip_contents,
		"shader_ready": _crystal_shader != null,
		"crystal_material_bound": _crystal_material != null and _crystal_material.shader == _crystal_shader,
		"block_sprite_pool": _crystal_sprites.size(),
		"visible_block_count": _visible_block_count,
		"formation_band_visible": _formation_band != null and _formation_band.visible,
		"formation_sweep_visible": _formation_sweep != null and _formation_sweep.visible,
		"shard_emitter_count": _shard_emitters.size(),
		"shard_emitting": _any_shard_emitting(),
		"tracked_evaporating": _seen_evaporating.size(),
		"physics_interpolation_off": (
			physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF
		),
	}


func _any_shard_emitting() -> bool:
	for emitter in _shard_emitters:
		if emitter != null and emitter.emitting:
			return true
	return false


func _apply_layout() -> void:
	position = _as_vector2(_state.get("clip_position", Vector2.ZERO), Vector2.ZERO)
	size = _as_vector2(_state.get("clip_size", Geometry.DEFAULT_SIZE), Geometry.DEFAULT_SIZE)
	scale = Vector2.ONE
	if _bridge == null:
		return
	var render_scale: float = maxf(0.001, float(_state.get("render_scale", 1.0)))
	_bridge.position = Vector2.ZERO
	_bridge.scale = Vector2(render_scale, render_scale)


func _apply_blocks(blocks: Array) -> void:
	var quality_scale: float = clampf(float(_state.get("quality_scale", 1.0)), 0.0, 1.0)
	var formation_progress: float = clampf(float(_state.get("formation_progress", 1.0)), 0.0, 1.0)
	if _crystal_material != null:
		_crystal_material.set_shader_parameter("elapsed", elapsed_sec)
		_crystal_material.set_shader_parameter("envelope", 1.0)
		_crystal_material.set_shader_parameter("intensity", 0.90 + 0.30 * quality_scale)
		_crystal_material.set_shader_parameter("detail_scale", clampf(0.35 + 0.65 * quality_scale, 0.25, 1.0))
		_crystal_material.set_shader_parameter("formation", formation_progress)
		_crystal_material.set_shader_parameter("refraction", 0.65 + 0.45 * quality_scale)

	var body_texture: Texture2D = FxTextureCache.get_texture("crystal_body")
	var texture_width: float = 1.0
	if body_texture != null:
		texture_width = maxf(1.0, float(body_texture.get_width()))
	var shown: int = 0
	var live_sources: Dictionary = {}
	for value in blocks:
		if shown >= _crystal_sprites.size():
			break
		if not (value is Dictionary):
			continue
		var block: Dictionary = value
		var alpha: float = clampf(float(block.get("alpha", 1.0)), 0.0, 1.0)
		if alpha <= 0.001:
			continue
		var sprite: Sprite2D = _crystal_sprites[shown]
		if sprite == null:
			continue
		var block_size: float = maxf(4.0, float(block.get("size", 16.0)))
		var block_color: Color = block.get("color", Color(1.0, 0.80, 0.52))
		sprite.position = _as_vector2(block.get("position", Vector2.ZERO), Vector2.ZERO)
		sprite.scale = Vector2.ONE * (block_size * QUAD_SIZE_RATIO / texture_width)
		# modulate.a 는 파쇄 신호다(셰이더에서 shatter = 1 - COLOR.a).
		sprite.modulate = Color(block_color.r, block_color.g, block_color.b, alpha)
		sprite.visible = true
		shown += 1
		var source_key: Vector2 = _as_vector2(block.get("source", Vector2.ZERO), Vector2.ZERO)
		if bool(block.get("evaporating", false)):
			live_sources[source_key] = true
			if not _seen_evaporating.has(source_key):
				_seen_evaporating[source_key] = true
				_emit_shard_burst(sprite.position, block_color, quality_scale)
	for idx in range(shown, _crystal_sprites.size()):
		var spare: Sprite2D = _crystal_sprites[idx]
		if spare != null:
			spare.visible = false
	_visible_block_count = shown
	# 사라진 증발 블록은 추적에서 뺀다(다음 형성 사이클에서 다시 터질 수 있다).
	for key in _seen_evaporating.keys():
		if not live_sources.has(key):
			_seen_evaporating.erase(key)


func _apply_formation() -> void:
	var quality_scale: float = clampf(float(_state.get("quality_scale", 1.0)), 0.0, 1.0)
	var freeze_active: bool = bool(_state.get("freeze_active", false))
	var show_formation: bool = freeze_active and quality_scale >= FORMATION_QUALITY_GATE
	if _formation_band == null or _formation_sweep == null:
		return
	if not show_formation:
		_formation_band.visible = false
		_formation_sweep.visible = false
		return
	var center: Vector2 = _as_vector2(_state.get("center", Geometry.DEFAULT_SIZE * 0.5), Geometry.DEFAULT_SIZE * 0.5)
	var radius: float = maxf(8.0, float(_state.get("radius", 165.0)))
	var progress: float = clampf(float(_state.get("formation_progress", 0.0)), 0.0, 1.0)
	var ring_texture: Texture2D = _formation_band.texture
	if ring_texture == null:
		return
	var ring_width: float = maxf(1.0, float(ring_texture.get_width()))
	# 원본 draw_arc 의 반지름 + 14 + sin 맥동을 채움 띠 배율로 옮긴다.
	var band_extent: float = (radius + 14.0 + sin(progress * TAU) * 6.0) * 2.0 / 0.78
	_formation_band.position = center
	_formation_band.scale = Vector2.ONE * (band_extent / ring_width)
	_formation_band.rotation = elapsed_sec * 0.22
	# 형성 띠: 옛 청록 → 빛돌의 금빛(2026-09-25 돌무지 장군).
	_formation_band.modulate = Color(1.0, 0.82, 0.50, 0.34 + 0.14 * sin(elapsed_sec * 2.4))
	_formation_band.visible = true

	var sweep_extent: float = (radius - 10.0) * 2.0 / 0.72
	_formation_sweep.position = center
	_formation_sweep.scale = Vector2.ONE * (sweep_extent / ring_width)
	# 꼬리의 머리(밝은 쪽)를 진행 각도에 둔다. 원본 기준각은 -PI/2 였다.
	_formation_sweep.rotation = -PI * 0.5 + TAU * progress
	_formation_sweep.modulate = Color(1.0, 0.88, 0.42, clampf(0.30 + 0.55 * progress, 0.0, 1.0))
	_formation_sweep.visible = true


func _emit_shard_burst(at_position: Vector2, block_color: Color, quality_scale: float) -> void:
	if quality_scale < SHARD_QUALITY_GATE or _shard_emitters.is_empty():
		return
	var emitter: GPUParticles2D = _shard_emitters[_shard_cursor % _shard_emitters.size()]
	_shard_cursor += 1
	if emitter == null:
		return
	emitter.position = at_position
	var process_material: ParticleProcessMaterial = emitter.process_material
	if process_material != null:
		process_material.color = Color(block_color.r, block_color.g, block_color.b, 0.92)
	emitter.emitting = false
	emitter.restart()
	emitter.emitting = true


func _build_children() -> void:
	if _built:
		return
	if not FxTextureCache.is_prewarmed() or _crystal_shader == null:
		return
	var body_texture: Texture2D = FxTextureCache.get_texture("crystal_body")
	var ring_texture: Texture2D = FxTextureCache.get_texture("crystal_ring")
	var sweep_texture: Texture2D = FxTextureCache.get_texture("crystal_sweep")
	var shard_texture: Texture2D = FxTextureCache.get_texture("crystal_shard")
	if body_texture == null or ring_texture == null or sweep_texture == null or shard_texture == null:
		return
	if _additive_material == null:
		_additive_material = CanvasItemMaterial.new()
		_additive_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_bridge = Node2D.new()
	_bridge.name = "CrystalFxBridge"
	add_child(_bridge)

	_formation_band = Sprite2D.new()
	_formation_band.name = "FormationBand"
	_formation_band.texture = ring_texture
	_formation_band.centered = true
	_formation_band.material = _additive_material
	_formation_band.visible = false
	_formation_band.z_index = 0
	_bridge.add_child(_formation_band)

	_formation_sweep = Sprite2D.new()
	_formation_sweep.name = "FormationSweep"
	_formation_sweep.texture = sweep_texture
	_formation_sweep.centered = true
	_formation_sweep.material = _additive_material
	_formation_sweep.visible = false
	_formation_sweep.z_index = 1
	_bridge.add_child(_formation_sweep)

	_crystal_material = ShaderMaterial.new()
	_crystal_material.shader = _crystal_shader
	_crystal_material.set_shader_parameter("elapsed", 0.0)
	_crystal_material.set_shader_parameter("envelope", 1.0)
	_crystal_material.set_shader_parameter("intensity", 1.0)
	_crystal_material.set_shader_parameter("detail_scale", 1.0)
	_crystal_material.set_shader_parameter("facet_count", 6.0)
	_crystal_material.set_shader_parameter("refraction", 1.0)
	_crystal_material.set_shader_parameter("dispersion", 0.055)
	_crystal_material.set_shader_parameter("formation", 1.0)

	_crystal_sprites.clear()
	for i in range(MAX_BLOCK_SPRITES):
		var sprite := Sprite2D.new()
		sprite.name = "CrystalFacet%02d" % i
		sprite.texture = body_texture
		sprite.centered = true
		sprite.material = _crystal_material
		sprite.visible = false
		sprite.z_index = 2
		_bridge.add_child(sprite)
		_crystal_sprites.append(sprite)

	_shard_emitters.clear()
	for i in range(SHARD_EMITTER_COUNT):
		var emitter := GPUParticles2D.new()
		emitter.name = "ShardBurst%d" % i
		emitter.amount = SHARD_AMOUNT
		emitter.lifetime = 0.46
		emitter.one_shot = true
		emitter.explosiveness = 0.96
		emitter.randomness = 0.8
		emitter.fixed_fps = PARTICLE_FIXED_FPS
		emitter.local_coords = false
		emitter.texture = shard_texture
		emitter.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		emitter.material = _additive_material
		emitter.process_material = _build_shard_material()
		emitter.emitting = false
		emitter.z_index = 3
		emitter.visibility_rect = Rect2(-160.0, -160.0, 320.0, 320.0)
		_bridge.add_child(emitter)
		_shard_emitters.append(emitter)

	_built = true


static func _build_shard_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.direction = Vector3(0.0, -1.0, 0.0)
	material.spread = 180.0
	material.gravity = Vector3(0.0, 180.0, 0.0)
	material.initial_velocity_min = 120.0
	material.initial_velocity_max = 320.0
	material.damping_min = 90.0
	material.damping_max = 260.0
	material.angular_velocity_min = -420.0
	material.angular_velocity_max = 420.0
	material.angle_min = -180.0
	material.angle_max = 180.0
	material.scale_min = 0.35
	material.scale_max = 1.05
	material.color = Color(1.0, 0.92, 0.78, 0.92)
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	material.emission_sphere_radius = 8.0
	return material


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback

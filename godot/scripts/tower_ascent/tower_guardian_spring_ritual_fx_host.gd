extends Node2D

var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)

# 수호의 샘터 의식 절차 FX 호스트 (FB7-A 손바닥 · FB7-E2 영혼소환술 수락).
#
# 사용자가 지정한 4종 조합을 전부 갖춘다.
#   1. 절차 베이크 텍스처 조각 — TowerGuardianSpringFxTextureCache 7종
#   2. 전용 .gdshader — tower_spring_jade_veil / tower_spring_soul_current
#   3. GPUParticles2D — 유영 티끌 / 상승 영혼 / 옥 파편 폭발 / 흡수 수렴
#   4. Tween — envelope / surge / flash / 파문 두 겹
#
# 시간 축은 이미 승인된 값이다(손바닥 ASCEND 3.4 + REVEAL 0.4 = 3.8초,
# 수락 ABSORB 3.0초). 이 호스트는 길이를 바꾸지 않고 겹만 채운다.
#
# 정리 계약: 즉시모드 드로우와 달리 노드 호스트는 논리 가시성이 false 가 돼도
# 살아남는다. reset_host() 를 소유자(TowerGuardianSpringPresentationState)의
# close_scene / 수락 취소 / 의식 완료 경로가 전부 호출한다.

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const FxTextureCache := preload(
	"res://scripts/tower_ascent/tower_guardian_spring_fx_texture_cache.gd"
)

const HOST_NAME := "TowerGuardianSpringRitualFxHost"
const JADE_VEIL_SHADER_PATH := "res://shaders/tower_spring_jade_veil.gdshader"
const SOUL_CURRENT_SHADER_PATH := "res://shaders/tower_spring_soul_current.gdshader"
const PARTICLE_CLIP_SHADER_PATH := "res://shaders/tower_spring_particle_clip.gdshader"

const PHASE_ASCEND := "ascend"
const PHASE_REVEAL := "reveal"
const PHASE_CONFIRM := "confirm"
const PHASE_ABSORB := "absorb"
const PHASE_IMPACT := "impact"
const PHASE_PRAYER := "prayer"
const RITUAL_PHASES: Array[String] = [
	PHASE_ASCEND,
	PHASE_REVEAL,
	PHASE_CONFIRM,
	PHASE_ABSORB,
	PHASE_IMPACT,
	PHASE_PRAYER,
]

# 프리웜 사다리 상한. 셰이더 1 + 조각 7 + 노드 구성 1 이 정상 경로이고,
# 나머지는 순수 안전 여유다. 사다리는 어떤 경우에도 끝나야 한다.
const PREWARM_STEP_LIMIT := 24

const CURRENT_COUNT := 4
const RIPPLE_COUNT := 2

const AMBIENT_AMOUNT := 34
const AMBIENT_AMOUNT_LOD := 16
const RISE_AMOUNT := 26
const RISE_AMOUNT_LOD := 12
const BURST_AMOUNT := 96
const BURST_AMOUNT_LOD := 44
const CONVERGE_AMOUNT := 64
const CONVERGE_AMOUNT_LOD := 28

# 배치 기준: 승인된 의식 조각(배판 300px, 고리 336px)이 이미 조각상 손바닥
# 앞을 차지한다. 절차 겹은 그 바깥을 감싸고 가운데는 비워, 손바닥(FB7-A)과
# 떠오른 아이콘이 계속 읽히게 한다.
const VEIL_BASE_EXTENT := 452.0
const SEAL_BASE_EXTENT := 336.0
const CURRENT_LENGTH := 318.0
const CURRENT_THICKNESS := 78.0
const CURRENT_ORBIT_RADIUS := 158.0
const RIPPLE_BASE_EXTENT := 232.0

static var _jade_veil_shader: Shader = null
static var _soul_current_shader: Shader = null
static var _particle_clip_shader: Shader = null
static var _shader_load_route := "not_started"
static var _shaders_prewarmed := false

var envelope := 0.0:
	set(value):
		envelope = clampf(value, 0.0, 1.0)
		_push_envelope()

var surge := 0.0:
	set(value):
		surge = clampf(value, 0.0, 1.0)
		_push_surge()

var flash := 0.0:
	set(value):
		flash = clampf(value, 0.0, 1.0)
		_push_flash()

var ripple_lead := 0.0:
	set(value):
		ripple_lead = clampf(value, 0.0, 1.0)
		_push_ripple(0, ripple_lead)

var ripple_trail := 0.0:
	set(value):
		ripple_trail = clampf(value, 0.0, 1.0)
		_push_ripple(1, ripple_trail)

var _veil_sprite: Sprite2D = null
var _veil_material: ShaderMaterial = null
var _seal_sprite: Sprite2D = null
var _seal_material: ShaderMaterial = null
var _current_sprites: Array[Sprite2D] = []
var _current_materials: Array[ShaderMaterial] = []
var _ripple_sprites: Array[Sprite2D] = []
var _ripple_materials: Array[ShaderMaterial] = []
var _ambient_particles: GPUParticles2D = null
var _rise_particles: GPUParticles2D = null
var _burst_particles: GPUParticles2D = null
var _converge_particles: GPUParticles2D = null

var _envelope_tween: Tween = null
var _surge_tween: Tween = null
var _flash_tween: Tween = null
var _ripple_lead_tween: Tween = null
var _ripple_trail_tween: Tween = null

var _built := false
var _build_failed := false
var _active := false
var _last_phase := ""
var _last_operation := ""
var _content_scale := 1.0
var _applied_content_scale := -1.0
var _center := Vector2.ZERO
var _lod_reason := "none"
var _lod_applied_reason := ""
var _burst_fire_count := 0
var _reset_count := 0
var _force_resource_failure_for_tests := false
var _pending_canvas: WeakRef
var _pending_context: Dictionary = {}
var _binding_scheduled := false
var _particle_materials: Array[ShaderMaterial] = []
var _disable_confirmation_clip_for_tests := false


func _init() -> void:
	name = HOST_NAME
	# GRT-039: 이산 시점에만 재배치되는 오버레이 호스트다. 전역 물리 보간이
	# 스폰 프레임의 (0,0) → 조각상 중심 이동을 보간하면 유령이 남는다.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false
	z_index = 1


# ---------------------------------------------------------------------------
# 프리웜 (타워 진입). GRT-003/GRT-042: 첫 의식 프레임에서 굽지 않는다.
# ---------------------------------------------------------------------------

static func prewarm_shaders() -> void:
	if _shaders_prewarmed:
		return
	_jade_veil_shader = _load_shader(JADE_VEIL_SHADER_PATH)
	_soul_current_shader = _load_shader(SOUL_CURRENT_SHADER_PATH)
	_particle_clip_shader = _load_shader(PARTICLE_CLIP_SHADER_PATH)
	_shader_load_route = (
		"dynamic_resource"
		if _jade_veil_shader != null and _soul_current_shader != null and _particle_clip_shader != null
		else "missing_or_invalid"
	)
	_shaders_prewarmed = true


static func _load_shader(path: String) -> Shader:
	if not ResourceLoader.exists(path, "Shader"):
		return null
	var resource: Resource = ResourceLoader.load(path, "Shader")
	return resource as Shader if resource is Shader else null


static func reset_shader_cache_for_test() -> void:
	_jade_veil_shader = null
	_soul_current_shader = null
	_particle_clip_shader = null
	_shader_load_route = "not_started"
	_shaders_prewarmed = false


# 조각 하나 / 셰이더 묶음 하나를 스텝으로 소화한다. 남았으면 false.
func prewarm_step() -> bool:
	if _build_failed:
		return true
	if not _shaders_prewarmed:
		prewarm_shaders()
		return false
	if not FxTextureCache.prewarm_step():
		return false
	if not _built:
		_build_children()
		if not _built:
			# 셰이더나 조각이 하나라도 없으면 재시도해도 결과가 같다. 여기서
			# false 를 계속 돌려주면 프리웜 사다리가 영원히 끝나지 않아 타워
			# 진입이 통째로 멈춘다(9/4 RED 대조에서 300초 타임아웃으로 실측).
			# 사다리를 끝내고 라우트만 닫는다 — 즉시모드 겹은 그대로 남는다.
			_build_failed = true
			push_warning(
				"[GuardianSpringRitualFx] procedural route unavailable; "
				+ "immediate-mode ritual layers stay in charge"
			)
			return true
		return false
	return true


func prewarm_pipeline() -> void:
	# 상한이 있는 사다리다. 어떤 실패 조합에서도 호출자를 붙잡지 않는다.
	for _step in range(PREWARM_STEP_LIMIT):
		if prewarm_step():
			return
	_build_failed = true


func is_route_ready() -> bool:
	return (
		_built
		and not _build_failed
		and not _force_resource_failure_for_tests
		and _jade_veil_shader != null
		and _soul_current_shader != null
		and _particle_clip_shader != null
		and _veil_material != null
		and _veil_material.shader == _jade_veil_shader
		and _seal_material != null
		and _seal_material.shader == _jade_veil_shader
		and _current_materials.size() == CURRENT_COUNT
		and _ripple_materials.size() == RIPPLE_COUNT
		and _ambient_particles != null
		and _rise_particles != null
		and _burst_particles != null
		and _converge_particles != null
	)


# ---------------------------------------------------------------------------
# 프레임 동기화
# ---------------------------------------------------------------------------

func sync_on_canvas(canvas: CanvasItem, context: Dictionary) -> bool:
	if not is_instance_valid(canvas):
		reset_host()
		return false
	if get_parent() == canvas:
		return sync_ritual(context)
	# _draw may request binding, but never displays a root-space frame. Both
	# parent operations and the first layout happen in one deferred callback.
	reset_host()
	_pending_canvas = weakref(canvas)
	_pending_context = context
	if not _binding_scheduled:
		_binding_scheduled = true
		call_deferred("_commit_canvas_binding")
	return is_route_ready()


func _commit_canvas_binding() -> void:
	_binding_scheduled = false
	var canvas: Node = _pending_canvas.get_ref() as Node if _pending_canvas != null else null
	var context := _pending_context
	_pending_canvas = null
	_pending_context = {}
	if not is_instance_valid(canvas) or context.is_empty() or canvas.is_queued_for_deletion():
		return
	if get_parent() != canvas:
		if get_parent() != null:
			get_parent().remove_child(self)
		canvas.add_child(self)
	sync_ritual(context)


func sync_ritual(context: Dictionary) -> bool:
	if not is_route_ready():
		reset_host()
		return false
	var phase := str(context.get("phase", ""))
	if phase not in RITUAL_PHASES:
		reset_host()
		return false
	var operation := str(context.get("operation", ""))
	var progress := clampf(float(context.get("phase_progress", 0.0)), 0.0, 1.0)
	var elapsed := maxf(0.0, float(context.get("ritual_elapsed_sec", 0.0)))
	_content_scale = maxf(0.001, float(context.get("content_scale", 1.0)))
	var center_value: Variant = context.get("center")
	if not (center_value is Vector2) or not (center_value as Vector2).is_finite():
		reset_host()
		return false
	_center = center_value
	var target_value: Variant = context.get("acquisition_target_pos", _center)
	var target: Vector2 = target_value if target_value is Vector2 else _center

	_apply_quality_lod()
	_layout(elapsed)
	_push_confirmation_clip(context, phase)
	_push_elapsed(elapsed)

	var phase_changed := phase != _last_phase or operation != _last_operation
	if not _active:
		_active = true
		visible = true
		_begin_ritual_entry(operation)
	elif phase_changed:
		_on_phase_entered(phase, target)
	_last_phase = phase
	_last_operation = operation

	_apply_phase_state(phase, operation, progress, target)
	return true


func reset_host() -> void:
	_pending_canvas = null
	_pending_context = {}
	if _active:
		_reset_count += 1
	_active = false
	visible = false
	_last_phase = ""
	_last_operation = ""
	_kill_tweens()
	envelope = 0.0
	surge = 0.0
	flash = 0.0
	ripple_lead = 0.0
	ripple_trail = 0.0
	for particles in [
		_ambient_particles,
		_rise_particles,
		_burst_particles,
		_converge_particles,
	]:
		if particles != null:
			particles.emitting = false


# 정리 후 부모에서 뗀다. **해제는 여기서 하지 않는다** — 실행 중인 메서드
# 안에서 self 를 free 하면 Godot 이 "Object is locked and can't be freed"
# 로 거부하고, 그 결과 호스트가 통째로 누수된다(9/4 실측: CanvasItem RID 13개).
# 소유자가 이 호출 뒤에 바깥에서 free() 한다.
# 프리웜만 하고 의식을 한 번도 그리지 않는 경로(타워에 들어왔지만 샘터 노드를
# 지나치는 진행)가 정상이다. 그때 이 Node 를 RefCounted 소유자만 붙들고 있으면
# 엔진 종료까지 살아남아 통째로 누수 보고된다(9/4 실측: CanvasItem RID 13개).
# 구성 직후 트리에 붙여 수명을 트리가 갖게 하고, 실제로 그릴 캔버스가 생기면
# 렌더러가 그쪽으로 옮긴다.
func _attach_to_tree_root() -> void:
	if get_parent() != null:
		return
	var loop := Engine.get_main_loop()
	if not (loop is SceneTree):
		return
	var tree_root: Window = (loop as SceneTree).root
	if tree_root == null:
		return
	tree_root.add_child(self)


func detach_from_parent() -> void:
	reset_host()
	var host_parent := get_parent()
	if host_parent != null:
		host_parent.remove_child(self)


func set_force_resource_failure_for_tests(enabled: bool) -> void:
	_force_resource_failure_for_tests = enabled
	if enabled:
		reset_host()


func get_pipeline_status() -> Dictionary:
	return {
		"host_name": HOST_NAME,
		"shaders_prewarmed": _shaders_prewarmed,
		"shader_load_route": _shader_load_route,
		"jade_veil_shader_path": JADE_VEIL_SHADER_PATH,
		"soul_current_shader_path": SOUL_CURRENT_SHADER_PATH,
		"jade_veil_shader_ready": _jade_veil_shader != null,
		"soul_current_shader_ready": _soul_current_shader != null,
		"texture_piece_count": FxTextureCache.get_piece_count(),
		"texture_pieces_prewarmed": FxTextureCache.is_prewarmed(),
		"baked_pixel_budget": FxTextureCache.total_baked_pixels(),
		"children_built": _built,
		"build_failed": _build_failed,
		"shader_material_count": _shader_material_count(),
		"particle_layer_count": _particle_layer_count(),
		"current_layer_count": _current_sprites.size(),
		"ripple_layer_count": _ripple_sprites.size(),
		"ambient_amount": _ambient_particles.amount if _ambient_particles != null else 0,
		"rise_amount": _rise_particles.amount if _rise_particles != null else 0,
		"burst_amount": _burst_particles.amount if _burst_particles != null else 0,
		"converge_amount": _converge_particles.amount if _converge_particles != null else 0,
		"physics_interpolation_off": (
			physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF
		),
		"route_ready": is_route_ready(),
		"active": _active,
		"visible": visible,
		"phase": _last_phase,
		"operation": _last_operation,
		"envelope": envelope,
		"surge": surge,
		"flash": flash,
		"burst_fire_count": _burst_fire_count,
		"reset_count": _reset_count,
		"tween_active": _any_tween_running(),
		"ambient_emitting": _ambient_particles != null and _ambient_particles.emitting,
		"rise_emitting": _rise_particles != null and _rise_particles.emitting,
		"converge_emitting": _converge_particles != null and _converge_particles.emitting,
		"lod_reason": _lod_reason,
		"force_resource_failure_for_tests": _force_resource_failure_for_tests,
	}


func _shader_material_count() -> int:
	var count := 0
	if _veil_material != null:
		count += 1
	if _seal_material != null:
		count += 1
	count += _current_materials.size()
	count += _ripple_materials.size()
	return count


func _particle_layer_count() -> int:
	var count := 0
	for particles in [
		_ambient_particles,
		_rise_particles,
		_burst_particles,
		_converge_particles,
	]:
		if particles != null:
			count += 1
	return count


# ---------------------------------------------------------------------------
# 노드 구성
# ---------------------------------------------------------------------------

func _build_children() -> void:
	if _built:
		return
	prewarm_shaders()
	if _jade_veil_shader == null or _soul_current_shader == null or _particle_clip_shader == null:
		return
	var veil_texture := FxTextureCache.get_texture("jade_veil")
	var seal_texture := FxTextureCache.get_texture("lotus_seal")
	var band_texture := FxTextureCache.get_texture("water_band")
	var ripple_texture := FxTextureCache.get_texture("ripple_ring")
	var mote_texture := FxTextureCache.get_texture("soul_mote")
	var wisp_texture := FxTextureCache.get_texture("spirit_wisp")
	var shard_texture := FxTextureCache.get_texture("jade_shard")
	if (
		veil_texture == null
		or seal_texture == null
		or band_texture == null
		or ripple_texture == null
		or mote_texture == null
		or wisp_texture == null
		or shard_texture == null
	):
		return

	_seal_material = _build_veil_material(0.012, 0.62, 13.0, 0.58)
	_seal_sprite = _build_shader_sprite("SpringLotusSealPiece", seal_texture, _seal_material, 0)
	add_child(_seal_sprite)

	_current_sprites.clear()
	_current_materials.clear()
	for index in range(CURRENT_COUNT):
		var current_material := _build_current_material(index)
		var current_sprite := _build_shader_sprite(
			"SpringSoulCurrentPiece%d" % index,
			band_texture,
			current_material,
			1
		)
		add_child(current_sprite)
		_current_sprites.append(current_sprite)
		_current_materials.append(current_material)

	_veil_material = _build_veil_material(0.022, 1.0, 19.0, 0.90)
	_veil_sprite = _build_shader_sprite("SpringJadeVeilPiece", veil_texture, _veil_material, 2)
	add_child(_veil_sprite)

	_ripple_sprites.clear()
	_ripple_materials.clear()
	for index in range(RIPPLE_COUNT):
		var ripple_material := _build_veil_material(0.010, 1.5, 26.0, 0.42)
		var ripple_sprite := _build_shader_sprite(
			"SpringRipplePiece%d" % index,
			ripple_texture,
			ripple_material,
			3
		)
		ripple_sprite.modulate = Color(1.0, 1.0, 1.0, 0.0)
		add_child(ripple_sprite)
		_ripple_sprites.append(ripple_sprite)
		_ripple_materials.append(ripple_material)

	_ambient_particles = _build_ambient_particles(mote_texture)
	add_child(_ambient_particles)
	_rise_particles = _build_rise_particles(wisp_texture)
	add_child(_rise_particles)
	_converge_particles = _build_converge_particles(mote_texture)
	add_child(_converge_particles)
	_burst_particles = _build_burst_particles(shard_texture)
	add_child(_burst_particles)

	visible = false
	_built = true
	_attach_to_tree_root()


func _build_shader_sprite(
	sprite_name: String,
	texture: Texture2D,
	shader_material: ShaderMaterial,
	layer_z: int
) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = sprite_name
	sprite.texture = texture
	sprite.centered = true
	sprite.material = shader_material
	sprite.z_index = layer_z
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return sprite


func _build_veil_material(
	distort_strength: float,
	flow_speed: float,
	caustic_scale: float,
	core_clear_strength: float
) -> ShaderMaterial:
	var shader_material := ShaderMaterial.new()
	shader_material.shader = _jade_veil_shader
	shader_material.set_shader_parameter("elapsed", 0.0)
	shader_material.set_shader_parameter("envelope", 0.0)
	shader_material.set_shader_parameter("surge", 0.0)
	shader_material.set_shader_parameter("distort_strength", distort_strength)
	shader_material.set_shader_parameter("flow_speed", flow_speed)
	shader_material.set_shader_parameter("vein_speed", 0.85)
	shader_material.set_shader_parameter("breath_amp", 0.16)
	shader_material.set_shader_parameter("caustic_scale", caustic_scale)
	shader_material.set_shader_parameter("core_clear_strength", core_clear_strength)
	shader_material.set_shader_parameter("core_clear_radius", 0.30)
	shader_material.set_shader_parameter("core_clear_softness", 0.19)
	shader_material.set_shader_parameter("detail_scale", 1.0)
	return shader_material


func _build_current_material(index: int) -> ShaderMaterial:
	var shader_material := ShaderMaterial.new()
	shader_material.shader = _soul_current_shader
	shader_material.set_shader_parameter("elapsed", 0.0)
	shader_material.set_shader_parameter("envelope", 0.0)
	shader_material.set_shader_parameter("intensity", 1.0)
	shader_material.set_shader_parameter("scroll_speed", 1.25 + 0.32 * float(index))
	shader_material.set_shader_parameter("fade_softness", 0.22)
	shader_material.set_shader_parameter("pulse_amp", 0.18)
	shader_material.set_shader_parameter("head_bias", 0.35)
	shader_material.set_shader_parameter("ripple_amp", 0.030 + 0.008 * float(index % 2))
	return shader_material


func _build_particle_shell(
	particles_name: String,
	texture: Texture2D,
	amount: int,
	lifetime: float
) -> GPUParticles2D:
	var particles := GPUParticles2D.new()
	particles.name = particles_name
	particles.amount = amount
	particles.lifetime = lifetime
	particles.texture = texture
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	particles.emitting = false
	particles.z_index = 4
	var canvas_material := ShaderMaterial.new()
	canvas_material.shader = _particle_clip_shader
	_particle_materials.append(canvas_material)
	particles.material = canvas_material
	particles.local_coords = true
	return particles


func _build_ambient_particles(texture: Texture2D) -> GPUParticles2D:
	# 겹: 조각상 주위를 도는 영혼 티끌. 의식 내내 상시.
	var particles := _build_particle_shell("SpringAmbientMotes", texture, AMBIENT_AMOUNT, 2.1)
	particles.preprocess = 0.6
	particles.randomness = 0.62
	var process_material := ParticleProcessMaterial.new()
	process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	process_material.emission_ring_radius = 212.0
	process_material.emission_ring_inner_radius = 148.0
	process_material.emission_ring_axis = Vector3(0.0, 0.0, 1.0)
	process_material.emission_ring_height = 0.0
	process_material.direction = Vector3.ZERO
	process_material.spread = 180.0
	process_material.gravity = Vector3(0.0, -9.0, 0.0)
	process_material.initial_velocity_min = 0.0
	process_material.initial_velocity_max = 16.0
	process_material.radial_accel_min = -14.0
	process_material.radial_accel_max = 10.0
	process_material.tangential_accel_min = 16.0
	process_material.tangential_accel_max = 44.0
	process_material.scale_min = 0.32
	process_material.scale_max = 0.94
	process_material.angle_min = 0.0
	process_material.angle_max = 360.0
	process_material.angular_velocity_min = -40.0
	process_material.angular_velocity_max = 40.0
	# 옥빛 물에서 태어나 영혼의 금빛으로 식는다. 금빛 구간이 알파 0 이면
	# 정체성의 절반이 화면에 한 번도 안 나온다.
	process_material.color_ramp = _build_gradient_texture([
		[0.0, Color(0.62, 0.98, 0.86, 0.0)],
		[0.20, Color(0.72, 1.0, 0.92, 0.56)],
		[0.58, Color(1.0, 0.95, 0.72, 0.46)],
		[1.0, Color(1.0, 0.86, 0.50, 0.0)],
	])
	particles.process_material = process_material
	return particles


func _build_rise_particles(texture: Texture2D) -> GPUParticles2D:
	# 겹: 샘 바닥에서 손바닥 쪽으로 올라가는 영혼 위습.
	var particles := _build_particle_shell("SpringRisingSpirits", texture, RISE_AMOUNT, 2.4)
	particles.preprocess = 0.4
	particles.randomness = 0.48
	var process_material := ParticleProcessMaterial.new()
	process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process_material.emission_box_extents = Vector3(126.0, 18.0, 1.0)
	process_material.direction = Vector3(0.0, -1.0, 0.0)
	process_material.spread = 22.0
	process_material.gravity = Vector3(0.0, -26.0, 0.0)
	process_material.initial_velocity_min = 42.0
	process_material.initial_velocity_max = 96.0
	process_material.radial_accel_min = -34.0
	process_material.radial_accel_max = -12.0
	process_material.damping_min = 8.0
	process_material.damping_max = 24.0
	process_material.scale_min = 0.42
	process_material.scale_max = 1.10
	process_material.angular_velocity_min = -14.0
	process_material.angular_velocity_max = 14.0
	# 위습은 물에서 올라와 위로 갈수록 영혼 금빛을 얻는다.
	process_material.color_ramp = _build_gradient_texture([
		[0.0, Color(0.58, 0.96, 0.82, 0.0)],
		[0.18, Color(0.74, 1.0, 0.93, 0.64)],
		[0.66, Color(1.0, 0.96, 0.76, 0.50)],
		[1.0, Color(1.0, 0.88, 0.54, 0.0)],
	])
	particles.process_material = process_material
	return particles


func _build_burst_particles(texture: Texture2D) -> GPUParticles2D:
	# 겹: 계시(reveal)와 착탄(impact)의 옥 파편 폭발. 원샷.
	var particles := _build_particle_shell("SpringJadeBurst", texture, BURST_AMOUNT, 0.82)
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.randomness = 0.42
	var process_material := ParticleProcessMaterial.new()
	process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	process_material.direction = Vector3.ZERO
	process_material.spread = 180.0
	process_material.gravity = Vector3(0.0, 140.0, 0.0)
	process_material.initial_velocity_min = 210.0
	process_material.initial_velocity_max = 470.0
	process_material.damping_min = 110.0
	process_material.damping_max = 240.0
	process_material.scale_min = 0.34
	process_material.scale_max = 1.05
	process_material.angle_min = 0.0
	process_material.angle_max = 360.0
	process_material.angular_velocity_min = -260.0
	process_material.angular_velocity_max = 260.0
	process_material.color_ramp = _build_gradient_texture([
		[0.0, Color(1.0, 1.0, 0.96, 1.0)],
		[0.28, Color(0.72, 1.0, 0.90, 0.92)],
		[0.68, Color(0.44, 0.90, 0.78, 0.48)],
		[1.0, Color(0.30, 0.72, 0.66, 0.0)],
	])
	particles.process_material = process_material
	return particles


func _build_converge_particles(texture: Texture2D) -> GPUParticles2D:
	# 겹: 수락 후 흡수 구간에서 안쪽으로 빨려드는 영혼 빛.
	var particles := _build_particle_shell("SpringAbsorbConverge", texture, CONVERGE_AMOUNT, 1.15)
	particles.randomness = 0.44
	var process_material := ParticleProcessMaterial.new()
	process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	process_material.emission_ring_radius = 176.0
	process_material.emission_ring_inner_radius = 78.0
	process_material.emission_ring_axis = Vector3(0.0, 0.0, 1.0)
	process_material.emission_ring_height = 0.0
	process_material.direction = Vector3.ZERO
	process_material.spread = 180.0
	process_material.gravity = Vector3.ZERO
	process_material.initial_velocity_min = 0.0
	process_material.initial_velocity_max = 26.0
	process_material.radial_accel_min = -340.0
	process_material.radial_accel_max = -220.0
	process_material.tangential_accel_min = 180.0
	process_material.tangential_accel_max = 320.0
	process_material.scale_min = 0.36
	process_material.scale_max = 1.00
	process_material.angle_min = 0.0
	process_material.angle_max = 360.0
	process_material.angular_velocity_min = -150.0
	process_material.angular_velocity_max = 150.0
	# 흡수는 영혼을 거두는 구간이다. 금빛이 주조가 된다.
	process_material.color_ramp = _build_gradient_texture([
		[0.0, Color(0.86, 1.0, 0.94, 0.0)],
		[0.26, Color(0.98, 1.0, 0.86, 0.90)],
		[0.70, Color(1.0, 0.92, 0.62, 0.72)],
		[1.0, Color(1.0, 0.82, 0.44, 0.0)],
	])
	particles.process_material = process_material
	return particles


func _build_gradient_texture(points: Array) -> GradientTexture1D:
	# 기본 Gradient 는 검정/흰색 두 점을 미리 갖는다. add_point 로 덧붙이면
	# 그 잔재가 램프 양 끝에 남아 ADD 겹의 색을 오염시키므로 배열을 통째로
	# 대입해서 선언한 점만 남긴다.
	var offsets := PackedFloat32Array()
	var colors := PackedColorArray()
	for point_value: Variant in points:
		var point: Array = point_value if point_value is Array else []
		if point.size() >= 2:
			offsets.append(float(point[0]))
			colors.append(point[1] as Color)
	var gradient := Gradient.new()
	gradient.offsets = offsets
	gradient.colors = colors
	var gradient_texture := GradientTexture1D.new()
	gradient_texture.gradient = gradient
	return gradient_texture


# ---------------------------------------------------------------------------
# 배치 · 유니폼 밀어넣기
# ---------------------------------------------------------------------------

func _layout(elapsed: float) -> void:
	position = Vector2.ZERO
	var veil_extent := VEIL_BASE_EXTENT * _content_scale
	var seal_extent := SEAL_BASE_EXTENT * _content_scale
	if _veil_sprite != null:
		_veil_sprite.position = _center
		_veil_sprite.scale = _texture_scale(_veil_sprite, veil_extent)
		_veil_sprite.rotation = elapsed * 0.11
	if _seal_sprite != null:
		_seal_sprite.position = _center
		_seal_sprite.scale = _texture_scale(_seal_sprite, seal_extent)
		_seal_sprite.rotation = -elapsed * 0.24
	for index in range(_current_sprites.size()):
		var current_sprite: Sprite2D = _current_sprites[index]
		if current_sprite == null or current_sprite.texture == null:
			continue
		var orbit := (
			elapsed * (0.42 + 0.14 * float(index))
			+ TAU * float(index) / float(CURRENT_COUNT)
		)
		var radius := CURRENT_ORBIT_RADIUS * _content_scale * (0.82 + 0.16 * float(index % 2))
		current_sprite.position = _center + Vector2(cos(orbit), sin(orbit)) * radius
		current_sprite.rotation = orbit + PI * 0.5
		var texture_size := current_sprite.texture.get_size()
		current_sprite.scale = Vector2(
			CURRENT_LENGTH * _content_scale / maxf(1.0, texture_size.x),
			CURRENT_THICKNESS * _content_scale / maxf(1.0, texture_size.y)
		)
	for index in range(_ripple_sprites.size()):
		var ripple_sprite: Sprite2D = _ripple_sprites[index]
		if ripple_sprite == null:
			continue
		# Both ripple pieces previously kept Sprite2D's default (0,0).
		ripple_sprite.position = _center
		ripple_sprite.rotation = elapsed * (0.18 if index == 0 else -0.13)
	if _ambient_particles != null:
		_ambient_particles.position = _center
	if _rise_particles != null:
		_rise_particles.position = _center + Vector2(0.0, 172.0 * _content_scale)
		if not is_equal_approx(_content_scale, _applied_content_scale):
			_applied_content_scale = _content_scale
			var rise_material := _rise_particles.process_material as ParticleProcessMaterial
			if rise_material != null:
				rise_material.emission_box_extents = Vector3(
					126.0 * _content_scale,
					18.0 * _content_scale,
					1.0
				)


func set_confirmation_clip_disabled_for_tests(disabled: bool) -> void:
	_disable_confirmation_clip_for_tests = disabled


func _push_confirmation_clip(context: Dictionary, phase: String) -> void:
	var panel: Rect2 = context.get("confirmation_panel_rect", Rect2())
	var enabled := phase == PHASE_CONFIRM and panel.has_area() and not _disable_confirmation_clip_for_tests
	var clip := panel
	if enabled and is_inside_tree():
		var to_pixels := get_viewport().get_final_transform() * get_global_transform_with_canvas()
		clip = to_pixels * panel
	var bounds := Vector4(clip.position.x, clip.position.y, clip.end.x, clip.end.y)
	_set_exclusion(_veil_material, enabled, bounds)
	_set_exclusion(_seal_material, enabled, bounds)
	for shader_material in _current_materials:
		_set_exclusion(shader_material, enabled, bounds)
	for shader_material in _ripple_materials:
		_set_exclusion(shader_material, enabled, bounds)
	for shader_material in _particle_materials:
		_set_exclusion(shader_material, enabled, bounds)


func _set_exclusion(shader_material: ShaderMaterial, enabled: bool, bounds: Vector4) -> void:
	if shader_material != null:
		shader_material.set_shader_parameter("exclusion_enabled", enabled)
		shader_material.set_shader_parameter("exclusion_rect_px", bounds)


func _texture_scale(sprite: Sprite2D, extent: float) -> Vector2:
	if sprite.texture == null:
		return Vector2.ONE
	var texture_size := sprite.texture.get_size()
	return Vector2(
		extent / maxf(1.0, texture_size.x),
		extent / maxf(1.0, texture_size.y)
	)


func _push_elapsed(elapsed: float) -> void:
	if _veil_material != null:
		_veil_material.set_shader_parameter("elapsed", elapsed)
	if _seal_material != null:
		_seal_material.set_shader_parameter("elapsed", elapsed * 0.72)
	for index in range(_current_materials.size()):
		var current_material: ShaderMaterial = _current_materials[index]
		if current_material != null:
			current_material.set_shader_parameter(
				"elapsed",
				elapsed + float(index) * 0.63
			)
	for index in range(_ripple_materials.size()):
		var ripple_material: ShaderMaterial = _ripple_materials[index]
		if ripple_material != null:
			ripple_material.set_shader_parameter("elapsed", elapsed * 1.35)


func _push_envelope() -> void:
	if _veil_material != null:
		_veil_material.set_shader_parameter("envelope", envelope)
	if _seal_material != null:
		_seal_material.set_shader_parameter("envelope", envelope * 0.86)
	for current_material in _current_materials:
		if current_material != null:
			current_material.set_shader_parameter("envelope", envelope)


func _push_surge() -> void:
	if _veil_material != null:
		_veil_material.set_shader_parameter("surge", surge)
	if _seal_material != null:
		_seal_material.set_shader_parameter("surge", surge * 0.74)
	for index in range(_current_materials.size()):
		var current_material: ShaderMaterial = _current_materials[index]
		if current_material != null:
			current_material.set_shader_parameter("intensity", 0.72 + 0.68 * surge)
			current_material.set_shader_parameter(
				"head_bias",
				0.24 + 0.52 * surge
			)


func _push_flash() -> void:
	if _veil_material != null:
		_veil_material.set_shader_parameter("breath_amp", 0.16 - 0.10 * flash)
		_veil_material.set_shader_parameter("vein_speed", 0.85 + 2.4 * flash)


func _push_ripple(index: int, value: float) -> void:
	if index < 0 or index >= _ripple_sprites.size():
		return
	var ripple_sprite: Sprite2D = _ripple_sprites[index]
	var ripple_material: ShaderMaterial = (
		_ripple_materials[index] if index < _ripple_materials.size() else null
	)
	if ripple_sprite == null:
		return
	var extent := RIPPLE_BASE_EXTENT * _content_scale * lerpf(0.30, 1.75, value)
	ripple_sprite.scale = _texture_scale(ripple_sprite, extent)
	var alpha := sin(clampf(value, 0.0, 1.0) * PI)
	ripple_sprite.modulate = Color(1.0, 1.0, 1.0, alpha)
	if ripple_material != null:
		ripple_material.set_shader_parameter("envelope", alpha)
		ripple_material.set_shader_parameter("surge", value)


# ---------------------------------------------------------------------------
# 위상 연출
# ---------------------------------------------------------------------------

func _begin_ritual_entry(operation: String) -> void:
	_kill_tweens()
	envelope = 0.0
	surge = 0.0
	flash = 0.0
	ripple_lead = 0.0
	ripple_trail = 0.0
	var peak := 1.0 if operation == "palm" else 0.78
	_envelope_tween = _start_tween(_envelope_tween)
	if _envelope_tween != null:
		_envelope_tween.tween_property(self, "envelope", peak, 0.62).set_trans(
			Tween.TRANS_SINE
		).set_ease(Tween.EASE_OUT)
	else:
		envelope = peak
	if _ambient_particles != null:
		_ambient_particles.restart()
		_ambient_particles.emitting = true
	# 의식 시작의 첫 파문. 샘물이 한 번 크게 퍼진다.
	_fire_ripple_lead(1.10)


func _on_phase_entered(phase: String, target: Vector2) -> void:
	match phase:
		PHASE_REVEAL:
			_fire_burst(_center)
			_fire_flash(0.34)
			_fire_surge_spike(1.0, 0.52)
			_fire_ripple_lead(0.62)
		PHASE_ABSORB:
			_fire_flash(0.20)
			if _converge_particles != null:
				_converge_particles.position = _center
				_converge_particles.restart()
		PHASE_IMPACT:
			_fire_burst(target)
			_fire_flash(0.42)
			_fire_surge_spike(1.0, 0.40)
			_fire_ripple_trail(0.46)
		PHASE_PRAYER:
			_fire_ripple_lead(0.90)


func _apply_phase_state(
	phase: String,
	operation: String,
	progress: float,
	target: Vector2
) -> void:
	var ambient_on := true
	var rise_on := false
	var converge_on := false
	var next_surge := surge
	match phase:
		PHASE_ASCEND:
			rise_on = true
			next_surge = clampf(0.18 + progress * 0.62, 0.0, 1.0)
		PHASE_REVEAL:
			rise_on = true
			next_surge = 1.0
		PHASE_CONFIRM:
			# 수락 대기는 사용자 입력을 기다리는 정지 구간이다. 계속 몰아치면
			# 피로해지므로 숨만 남긴다.
			next_surge = 0.22
		PHASE_ABSORB:
			converge_on = true
			next_surge = clampf(0.34 + progress * 0.60, 0.0, 1.0)
			if _converge_particles != null:
				_converge_particles.position = _center.lerp(target, progress * 0.86)
				var converge_material := (
					_converge_particles.process_material as ParticleProcessMaterial
				)
				if converge_material != null:
					converge_material.emission_ring_radius = lerpf(
						176.0,
						54.0,
						progress
					) * _content_scale
					converge_material.emission_ring_inner_radius = lerpf(
						78.0,
						18.0,
						progress
					) * _content_scale
		PHASE_IMPACT:
			next_surge = clampf(1.0 - progress * 0.72, 0.0, 1.0)
		PHASE_PRAYER:
			rise_on = true
			next_surge = clampf(0.16 + sin(progress * PI) * 0.34, 0.0, 1.0)
	if operation == "prayer":
		# 기도는 조용한 의식이다. 폭발 겹을 쓰지 않는다.
		converge_on = false
	if not _has_active_tween(_surge_tween):
		surge = next_surge
	if _ambient_particles != null:
		_ambient_particles.emitting = ambient_on
	if _rise_particles != null:
		_rise_particles.emitting = rise_on
	if _converge_particles != null:
		_converge_particles.emitting = converge_on


func _fire_burst(at_position: Vector2) -> void:
	if _burst_particles == null:
		return
	_burst_particles.position = at_position
	_burst_particles.emitting = false
	_burst_particles.restart()
	_burst_particles.emitting = true
	_burst_fire_count += 1


func _fire_surge_spike(peak: float, duration: float) -> void:
	_surge_tween = _start_tween(_surge_tween)
	if _surge_tween == null:
		surge = peak
		return
	surge = peak
	_surge_tween.tween_property(self, "surge", 0.30, duration).set_trans(
		Tween.TRANS_SINE
	).set_ease(Tween.EASE_OUT)


func _fire_flash(peak: float) -> void:
	_flash_tween = _start_tween(_flash_tween)
	if _flash_tween == null:
		flash = 0.0
		return
	flash = peak
	_flash_tween.tween_property(self, "flash", 0.0, 0.46).set_trans(
		Tween.TRANS_CUBIC
	).set_ease(Tween.EASE_OUT)


func _fire_ripple_lead(duration: float) -> void:
	_ripple_lead_tween = _start_tween(_ripple_lead_tween)
	if _ripple_lead_tween == null:
		ripple_lead = 0.0
		return
	ripple_lead = 0.0
	_ripple_lead_tween.tween_property(self, "ripple_lead", 1.0, duration).set_trans(
		Tween.TRANS_QUART
	).set_ease(Tween.EASE_OUT)


func _fire_ripple_trail(duration: float) -> void:
	_ripple_trail_tween = _start_tween(_ripple_trail_tween)
	if _ripple_trail_tween == null:
		ripple_trail = 0.0
		return
	ripple_trail = 0.0
	_ripple_trail_tween.tween_property(self, "ripple_trail", 1.0, duration).set_trans(
		Tween.TRANS_QUART
	).set_ease(Tween.EASE_OUT)


func _start_tween(existing: Tween) -> Tween:
	if existing != null and existing.is_valid():
		existing.kill()
	if not is_inside_tree():
		return null
	return create_tween()


func _has_active_tween(candidate: Tween) -> bool:
	return candidate != null and candidate.is_valid() and candidate.is_running()


func _any_tween_running() -> bool:
	for tween in [
		_envelope_tween,
		_surge_tween,
		_flash_tween,
		_ripple_lead_tween,
		_ripple_trail_tween,
	]:
		if _has_active_tween(tween):
			return true
	return false


func _kill_tweens() -> void:
	for tween in [
		_envelope_tween,
		_surge_tween,
		_flash_tween,
		_ripple_lead_tween,
		_ripple_trail_tween,
	]:
		if tween != null and tween.is_valid():
			tween.kill()
	_envelope_tween = null
	_surge_tween = null
	_flash_tween = null
	_ripple_lead_tween = null
	_ripple_trail_tween = null


func _apply_quality_lod() -> void:
	var static_lod := BattleRenderQuality.is_fps_cap_lod_active()
	var reason := "fps_cap" if static_lod else "none"
	if not static_lod and BattleRenderQuality.is_high_refresh_lod_active():
		static_lod = true
		reason = "high_refresh"
	# 값이 같아도 매 프레임 재대입하면 파티클 재할당/유니폼 업로드가 붙는다.
	# 등급이 바뀐 프레임에만 쓴다.
	if reason == _lod_applied_reason:
		_lod_reason = reason
		return
	_lod_reason = reason
	_lod_applied_reason = reason
	var detail := 0.48 if static_lod else 1.0
	if _veil_material != null:
		_veil_material.set_shader_parameter("detail_scale", detail)
	if _seal_material != null:
		_seal_material.set_shader_parameter("detail_scale", detail)
	if _ambient_particles != null:
		_ambient_particles.amount = AMBIENT_AMOUNT_LOD if static_lod else AMBIENT_AMOUNT
	if _rise_particles != null:
		_rise_particles.amount = RISE_AMOUNT_LOD if static_lod else RISE_AMOUNT
	if _burst_particles != null:
		_burst_particles.amount = BURST_AMOUNT_LOD if static_lod else BURST_AMOUNT
	if _converge_particles != null:
		_converge_particles.amount = CONVERGE_AMOUNT_LOD if static_lod else CONVERGE_AMOUNT

extends Control

var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)

# 상승무공 「잔향」(reverb) 분리형 FX 호스트.
#
# 잔향은 초식이 남긴 소리의 여운이다. 한미량이 달릴 때 뒤에 남는 것은 선이
# 아니라 공기가 울리는 층이어야 한다. 이 호스트가 잔향의 모든 겹을 그린다:
#   - 잔상 판: 패들 실루엣이 빛으로 찍힌 캡슐 조각(echo_plate)이 이동 반대
#     방향으로 늘어지며 청록 -> 금빛으로 식어 사라진다(ADD 쿼드, 슬롯 상한 6).
#   - 음파 층: 전용 셰이더(perk_fusion_reverb_wave)가 wave_disc 조각 위에
#     동심 음파 고리·도플러·미세 노이즈를 합성한다(상시, 은은하게).
#   - 입자 여운: GPUParticles2D(mote) 가 이동 방향 뒤로 흐른다(속도 벡터를
#     이동 방향에 묶는다, 월드 좌표라 패들이 지나간 자리에 남는다).
#   - 발동 순간: 충격 파문(ripple_ring) 2겹 + 코어 백열(wave_disc) +
#     흩날리는 빛가루(spark one_shot 버스트) + core_heat/envelope Tween.
#
# 상태 계약(perk_fusion_reverb_vfx_state)은 그대로다. 이 호스트는 상태가 준
# 프레임 스냅샷을 소비할 뿐 잔상을 스스로 스폰하지 않는다.
#
# 좌표: Control 이 플레이필드 전체 클립을 소유하고(스크린 letterbox 침범 금지,
# GRT-045), 자식 브리지 Node2D 가 클립 원점에서 render_scale 로 서서 게임 좌표를
# 그대로 받는다 — offset + (pos+shake)*scale 과 동치.
# GRT-039: 이산 재배치 오버레이 호스트이므로 물리 보간을 끈다.
# GRT-065: ADD 셰이더/재질 출력에 rgb×alpha 프리멀티플라이를 넣지 않는다.
# GRT-066: 잔상/파문 쿼드는 draw_primitive 로 올린다(호출당 삼각분할 금지).

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const ReverbTextureCache := preload(
	"res://scripts/characters/perk_fusion_reverb_texture_cache.gd"
)

const WAVE_SHADER_PATH := "res://shaders/perk_fusion_reverb_wave.gdshader"
const FORCE_SHADER_LOAD_FAILURE_ENV := "FEEDBACK_CG_FORCE_REVERB_SHADER_FAILURE"
const HOST_NAME := "PerkFusionReverbFxHost"

const FULL_TRAIL_AMOUNT := 30
const REDUCED_TRAIL_AMOUNT := 12
const FULL_BURST_AMOUNT := 34
const REDUCED_BURST_AMOUNT := 14

const ACTIVATION_TWEEN_SEC := 0.20
const CORE_HEAT_TWEEN_SEC := 0.46
const EXPIRY_FADE_SEC := 0.35
const STEADY_FIELD_ALPHA := 0.48
const FLASH_FIELD_ALPHA_GAIN := 0.52
const FIELD_EXTENT_X := 2.10
const FIELD_EXTENT_Y := 3.80
const FIELD_MIN_EXTENT_Y_FROM_WIDTH := 0.95

# 잔상 팔레트(정점 색으로 조각을 물들인다).
const ECHO_FRESH := Color(0.36, 0.96, 1.0, 1.0)
const ECHO_WARM := Color(1.0, 0.80, 0.24, 1.0)
const ECHO_CORE := Color(0.96, 1.0, 1.0, 1.0)

# 쿼드 UV 는 항상 정규화 0..1 이다(GRT-033). PackedVector2Array 생성자는 상수식이
# 아니라 static var 로 둔다.
static var QUAD_UVS := PackedVector2Array([
	Vector2(0.0, 0.0),
	Vector2(1.0, 0.0),
	Vector2(1.0, 1.0),
	Vector2(0.0, 1.0),
])
static var _NO_ECHOES: Array = []

static var _wave_shader: Shader = null
static var _shader_load_route := "not_started"
static var _prewarm_complete := false


# 잔상 판·발동 파문을 ADD 로 올리는 즉시모드 자식. 호스트 상태를 읽어 그린다.
class EchoLayer:
	extends Node2D
	var host: Object = null

	func _draw() -> void:
		if host != null and host.has_method("draw_echo_layer"):
			host.draw_echo_layer(self)


var envelope := 0.0:
	set(value):
		envelope = clampf(value, 0.0, 1.0)
		if _field_material != null:
			_field_material.set_shader_parameter("envelope", envelope)

var core_heat := 0.0:
	set(value):
		core_heat = clampf(value, 0.0, 1.0)
		if _field_material != null:
			_field_material.set_shader_parameter("core_heat", core_heat)

var _bridge: Node2D = null
var _field_sprite: Sprite2D = null
var _field_material: ShaderMaterial = null
var _echo_layer: Node2D = null
var _trail_particles: GPUParticles2D = null
var _trail_material: ParticleProcessMaterial = null
var _burst_particles: GPUParticles2D = null
var _burst_material: ParticleProcessMaterial = null
var _envelope_tween: Tween = null
var _core_heat_tween: Tween = null
var _built := false
var _active := false
var _lod_reason := "none"
var _last_trigger_serial := -1
var _force_resource_failure_for_tests := false
var _clip_enabled := true

# 프레임 상태: sync_state 가 채우고 EchoLayer._draw 가 읽는다. 잔상 배열은 상태
# 소유자의 내부 배열을 참조로 받는다(프레임마다 복제 금지).
var _echoes: Array = _NO_ECHOES
var _echo_lifetime_sec := 0.44
var _player_center := Vector2.ZERO
var _player_size := Vector2(155.0, 50.0)
var _move_direction := Vector2.RIGHT
var _move_ratio := 0.0
var _flash_ratio := 0.0
var _shake_offset := Vector2.ZERO
var _echo_draw_count := 0
var _quad_points := PackedVector2Array([
	Vector2.ZERO,
	Vector2.ZERO,
	Vector2.ZERO,
	Vector2.ZERO,
])
var _quad_colors := PackedColorArray([
	Color.WHITE,
	Color.WHITE,
	Color.WHITE,
	Color.WHITE,
])


func _init() -> void:
	_configure_host()


func _ready() -> void:
	_configure_host()
	prewarm_node_pipeline()
	if not _active:
		set_active(false)


static func prewarm_assets() -> void:
	if _prewarm_complete:
		return
	ReverbTextureCache.prewarm()
	_wave_shader = null
	_shader_load_route = "missing_or_invalid"
	if OS.get_environment(FORCE_SHADER_LOAD_FAILURE_ENV) == "1":
		_shader_load_route = "forced_failure_for_tests"
	elif ResourceLoader.exists(WAVE_SHADER_PATH, "Shader"):
		var shader_resource: Resource = ResourceLoader.load(WAVE_SHADER_PATH, "Shader")
		if shader_resource is Shader:
			_wave_shader = shader_resource as Shader
			_shader_load_route = "dynamic_resource"
	_prewarm_complete = ReverbTextureCache.is_prewarmed()


static func reset_prewarm_for_test() -> void:
	_wave_shader = null
	_shader_load_route = "not_started"
	_prewarm_complete = false


static func is_shader_ready() -> bool:
	return _wave_shader != null


func prewarm_node_pipeline() -> void:
	prewarm_assets()
	_build_children()


# 매 프레임 무조건 호출된다(가시성 게이트 밖). 논리 가시성이 false 로 떨어지는
# 프레임에도 호스트가 호출을 받아야 겹이 꺼진다. 만료 틱은 페이드 없이 즉시
# 소멸한다(상태 계약: 만료 틱 동시 소멸). 잦아드는 여운은 fade 유니폼이 만료
# 직전 EXPIRY_FADE_SEC 동안 미리 만든다.
func sync_state(state: Dictionary, active: bool) -> void:
	prewarm_node_pipeline()
	if not is_modular_route_ready():
		reset_host()
		return
	_apply_layout(state)
	if not active:
		if _active:
			reset_host()
		_active = false
		return
	var trigger_serial := int(state.get("trigger_serial", 0))
	if not _active or trigger_serial != _last_trigger_serial:
		_last_trigger_serial = trigger_serial
		_begin_activation()
	_active = true
	visible = true
	_apply_runtime_uniforms(state)
	if _echo_layer != null:
		_echo_layer.queue_redraw()


func set_active(active: bool) -> void:
	if active:
		visible = true
		return
	_active = false
	visible = false
	if _trail_particles != null:
		_trail_particles.emitting = false
	if _burst_particles != null:
		_burst_particles.emitting = false


# 득점·서브 대기·라운드 재시작·리셋·취소·스테이지 전환·만료 틱 공용 정리 경로.
func reset_host() -> void:
	_kill_tweens()
	envelope = 0.0
	core_heat = 0.0
	_flash_ratio = 0.0
	_move_ratio = 0.0
	_echoes = _NO_ECHOES
	_echo_draw_count = 0
	_last_trigger_serial = -1
	set_active(false)


func tear_down(free_self: bool = false) -> void:
	reset_host()
	if free_self:
		queue_free()


func set_force_resource_failure_for_tests(enabled: bool) -> void:
	_force_resource_failure_for_tests = enabled
	if enabled:
		reset_host()


# 역방향 픽셀 씰 전용: 클립을 끄면 플레이필드 밖으로 잔상이 새는 것을 증명한다.
func set_clip_enabled_for_tests(enabled: bool) -> void:
	_clip_enabled = enabled
	clip_contents = enabled


func is_modular_route_ready() -> bool:
	return (
		_prewarm_complete
		and not _force_resource_failure_for_tests
		and _wave_shader != null
		and _built
		and _field_material != null
		and _field_material.shader == _wave_shader
		and _field_sprite != null
		and _field_sprite.texture != null
		and _echo_layer != null
		and _trail_particles != null
		and _trail_particles.texture != null
		and _burst_particles != null
		and _burst_particles.texture != null
		and _bridge != null
	)


func get_pipeline_status() -> Dictionary:
	return {
		"host_name": HOST_NAME,
		"prewarm_complete": _prewarm_complete,
		"texture_pieces_ready": ReverbTextureCache.get_piece_count(),
		"texture_piece_total": ReverbTextureCache.PIECE_ROLES.size(),
		"shader_ready": _wave_shader != null,
		"shader_path": WAVE_SHADER_PATH,
		"shader_load_route": _shader_load_route,
		"children_built": _built,
		"bridge_is_child": _bridge != null and _bridge.get_parent() == self,
		"echo_layer_ready": _echo_layer != null and _echo_layer.get_parent() == _bridge,
		"particle_layer_count": _particle_layer_count(),
		"trail_amount": _trail_particles.amount if _trail_particles != null else 0,
		"burst_amount": _burst_particles.amount if _burst_particles != null else 0,
		"trail_emitting": _trail_particles.emitting if _trail_particles != null else false,
		"burst_emitting": _burst_particles.emitting if _burst_particles != null else false,
		"trail_world_space": (
			not _trail_particles.local_coords if _trail_particles != null else false
		),
		"active": _active,
		"visible": visible,
		"envelope": envelope,
		"core_heat": core_heat,
		"flash_ratio": _flash_ratio,
		"move_ratio": _move_ratio,
		"echo_count": _echoes.size(),
		"echo_draw_count": _echo_draw_count,
		"lod_reason": _lod_reason,
		"clip_enabled": _clip_enabled and clip_contents,
		"physics_interpolation_off": (
			physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF
		),
		"modular_route_ready": is_modular_route_ready(),
		"force_resource_failure_for_tests": _force_resource_failure_for_tests,
	}


func _configure_host() -> void:
	name = HOST_NAME
	z_as_relative = false
	# 결계 마법진(11) 바로 아래. 플레이필드 캔버스보다는 위라 잔상이 배경에 묻히지
	# 않는다.
	z_index = 10
	clip_contents = _clip_enabled
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_process(false)


func _build_children() -> void:
	if _built:
		return
	if _wave_shader == null or not _prewarm_complete:
		return
	var wave_disc: Texture2D = ReverbTextureCache.get_texture("wave_disc")
	var mote: Texture2D = ReverbTextureCache.get_texture("mote")
	var spark: Texture2D = ReverbTextureCache.get_texture("spark")
	if (
		wave_disc == null
		or mote == null
		or spark == null
		or ReverbTextureCache.get_texture("echo_plate") == null
		or ReverbTextureCache.get_texture("ripple_ring") == null
	):
		return
	_bridge = Node2D.new()
	_bridge.name = "ReverbFxBridge"
	add_child(_bridge)

	_field_material = ShaderMaterial.new()
	_field_material.shader = _wave_shader
	_field_material.set_shader_parameter("envelope", 0.0)
	_field_material.set_shader_parameter("core_heat", 0.0)
	_field_material.set_shader_parameter("fade", 1.0)
	_field_material.set_shader_parameter("move_ratio", 0.0)
	_field_material.set_shader_parameter("flow_dir", Vector2.RIGHT)
	_field_sprite = Sprite2D.new()
	_field_sprite.name = "ReverbWaveFieldPiece"
	_field_sprite.texture = wave_disc
	_field_sprite.material = _field_material
	_field_sprite.centered = true
	_field_sprite.modulate = Color(1.0, 1.0, 1.0, STEADY_FIELD_ALPHA)
	_bridge.add_child(_field_sprite)

	var echo_layer := EchoLayer.new()
	echo_layer.name = "ReverbEchoPlates"
	echo_layer.host = self
	echo_layer.material = _make_additive_material()
	_echo_layer = echo_layer
	_bridge.add_child(_echo_layer)

	_trail_material = _build_trail_process_material()
	_trail_particles = GPUParticles2D.new()
	_trail_particles.name = "ReverbTrailMotes"
	_trail_particles.amount = FULL_TRAIL_AMOUNT
	_trail_particles.lifetime = 0.58
	_trail_particles.randomness = 0.62
	_trail_particles.local_coords = false
	_trail_particles.texture = mote
	_trail_particles.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_trail_particles.process_material = _trail_material
	_trail_particles.material = _make_additive_material()
	_trail_particles.emitting = false
	_bridge.add_child(_trail_particles)

	_burst_material = _build_burst_process_material()
	_burst_particles = GPUParticles2D.new()
	_burst_particles.name = "ReverbActivationSparks"
	_burst_particles.amount = FULL_BURST_AMOUNT
	_burst_particles.lifetime = 0.52
	_burst_particles.one_shot = true
	_burst_particles.explosiveness = 0.92
	_burst_particles.randomness = 0.6
	_burst_particles.local_coords = false
	_burst_particles.texture = spark
	_burst_particles.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_burst_particles.process_material = _burst_material
	_burst_particles.material = _make_additive_material()
	_burst_particles.emitting = false
	_bridge.add_child(_burst_particles)

	visible = false
	_built = true


func _make_additive_material() -> CanvasItemMaterial:
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return material


func _build_color_ramp(offsets: PackedFloat32Array, colors: PackedColorArray) -> GradientTexture1D:
	var gradient := Gradient.new()
	gradient.offsets = offsets
	gradient.colors = colors
	var ramp := GradientTexture1D.new()
	ramp.gradient = gradient
	ramp.width = 64
	return ramp


# 이동 방향 뒤로 흐르는 빛점. 월드 좌표라 패들이 지나간 자리에 남는다.
func _build_trail_process_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material.emission_box_extents = Vector3(62.0, 14.0, 1.0)
	material.direction = Vector3(-1.0, 0.0, 0.0)
	material.spread = 24.0
	material.initial_velocity_min = 22.0
	material.initial_velocity_max = 56.0
	material.gravity = Vector3(0.0, -16.0, 0.0)
	material.damping_min = 26.0
	material.damping_max = 64.0
	material.scale_min = 0.46
	material.scale_max = 0.92
	material.particle_flag_align_y = true
	material.color_ramp = _build_color_ramp(
		PackedFloat32Array([0.0, 0.12, 0.55, 1.0]),
		PackedColorArray([
			Color(0.36, 0.96, 1.0, 0.0),
			Color(0.36, 0.96, 1.0, 1.0),
			Color(1.0, 0.80, 0.24, 0.80),
			Color(1.0, 0.80, 0.24, 0.0),
		])
	)
	return material


# 발동 순간 흩날리는 빛가루. one_shot 버스트.
func _build_burst_process_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
	material.emission_sphere_radius = 26.0
	material.direction = Vector3(0.0, -1.0, 0.0)
	material.spread = 180.0
	material.initial_velocity_min = 150.0
	material.initial_velocity_max = 360.0
	material.gravity = Vector3.ZERO
	material.damping_min = 240.0
	material.damping_max = 440.0
	material.angle_min = -180.0
	material.angle_max = 180.0
	material.angular_velocity_min = -140.0
	material.angular_velocity_max = 140.0
	material.scale_min = 0.50
	material.scale_max = 1.15
	material.color_ramp = _build_color_ramp(
		PackedFloat32Array([0.0, 0.30, 0.70, 1.0]),
		PackedColorArray([
			Color(0.96, 1.0, 1.0, 1.0),
			Color(0.36, 0.96, 1.0, 0.95),
			Color(1.0, 0.80, 0.24, 0.70),
			Color(1.0, 0.80, 0.24, 0.0),
		])
	)
	return material


func _apply_layout(state: Dictionary) -> void:
	position = _vector2(state.get("clip_position", Vector2.ZERO), Vector2.ZERO)
	size = _vector2(state.get("clip_size", Vector2(760.0, 750.0)), Vector2(760.0, 750.0))
	scale = Vector2.ONE
	clip_contents = _clip_enabled
	if _bridge == null:
		return
	var render_scale := maxf(0.001, float(state.get("render_scale", 1.0)))
	_bridge.position = Vector2.ZERO
	_bridge.scale = Vector2(render_scale, render_scale)
	_shake_offset = _vector2(state.get("shake_offset", Vector2.ZERO), Vector2.ZERO)
	_player_center = _vector2(state.get("player_center", Vector2.ZERO), Vector2.ZERO)
	_player_size = _vector2(state.get("player_size", Vector2(155.0, 50.0)), Vector2(155.0, 50.0))
	_player_size.x = maxf(1.0, _player_size.x)
	_player_size.y = maxf(1.0, _player_size.y)
	var direction := _vector2(state.get("move_direction", Vector2.RIGHT), Vector2.RIGHT)
	if direction.length_squared() <= 0.0001:
		direction = Vector2.RIGHT
	_move_direction = direction.normalized()
	_move_ratio = clampf(float(state.get("move_ratio", 0.0)), 0.0, 1.0)
	_flash_ratio = clampf(float(state.get("flash_ratio", 0.0)), 0.0, 1.0)
	_echo_lifetime_sec = maxf(0.01, float(state.get("echo_lifetime_sec", 0.44)))
	var echoes: Variant = state.get("echoes", null)
	_echoes = echoes if echoes is Array else _NO_ECHOES

	var center := _player_center + _shake_offset
	if _field_sprite != null and _field_sprite.texture != null:
		_field_sprite.position = center
		var texture_size := Vector2(
			maxf(1.0, float(_field_sprite.texture.get_width())),
			maxf(1.0, float(_field_sprite.texture.get_height()))
		)
		var field_extent := Vector2(
			_player_size.x * FIELD_EXTENT_X,
			maxf(_player_size.y * FIELD_EXTENT_Y, _player_size.x * FIELD_MIN_EXTENT_Y_FROM_WIDTH)
		)
		_field_sprite.scale = field_extent / texture_size
	if _trail_particles != null:
		_trail_particles.position = center
	if _trail_material != null:
		_trail_material.emission_box_extents = Vector3(_player_size.x * 0.40, _player_size.y * 0.28, 1.0)
		_trail_material.direction = Vector3(-_move_direction.x, -_move_direction.y, 0.0)
	if _burst_particles != null:
		_burst_particles.position = center
	if _burst_material != null:
		_burst_material.emission_sphere_radius = maxf(6.0, _player_size.y * 0.55)


func _apply_runtime_uniforms(state: Dictionary) -> void:
	var static_lod := bool(state.get("static_lod", false))
	_lod_reason = "static_hud" if static_lod else "none"
	if not static_lod and BattleRenderQuality.is_fps_cap_lod_active():
		static_lod = true
		_lod_reason = "fps_cap"
	elif not static_lod and BattleRenderQuality.is_high_refresh_lod_active():
		static_lod = true
		_lod_reason = "high_refresh"
	var remaining_sec := float(state.get("remaining_sec", -1.0))
	var fade := 1.0
	if remaining_sec >= 0.0:
		fade = clampf(remaining_sec / EXPIRY_FADE_SEC, 0.0, 1.0)
	if _field_material != null:
		_field_material.set_shader_parameter("elapsed", float(state.get("phase_sec", 0.0)))
		_field_material.set_shader_parameter("move_ratio", _move_ratio)
		_field_material.set_shader_parameter("flow_dir", _move_direction)
		_field_material.set_shader_parameter("fade", fade)
		_field_material.set_shader_parameter("detail_scale", 0.42 if static_lod else 1.0)
		_field_material.set_shader_parameter(
			"intensity",
			clampf(float(state.get("intensity", 1.0)), 0.0, 2.5)
		)
	if _field_sprite != null:
		_field_sprite.modulate = Color(
			1.0,
			1.0,
			1.0,
			(STEADY_FIELD_ALPHA + FLASH_FIELD_ALPHA_GAIN * _flash_ratio) * fade
		)
	if _trail_particles != null:
		var trail_amount := REDUCED_TRAIL_AMOUNT if static_lod else FULL_TRAIL_AMOUNT
		if _trail_particles.amount != trail_amount:
			_trail_particles.amount = trail_amount
		_trail_particles.emitting = fade > 0.0
	if _trail_material != null:
		_trail_material.initial_velocity_min = 22.0 + 80.0 * _move_ratio
		_trail_material.initial_velocity_max = 56.0 + 170.0 * _move_ratio
	if _burst_particles != null:
		var burst_amount := REDUCED_BURST_AMOUNT if static_lod else FULL_BURST_AMOUNT
		if _burst_particles.amount != burst_amount:
			_burst_particles.amount = burst_amount


func _begin_activation() -> void:
	visible = true
	if _trail_particles != null and not _trail_particles.emitting:
		_trail_particles.restart()
		_trail_particles.emitting = true
	if _burst_particles != null:
		_burst_particles.restart()
		_burst_particles.emitting = true
	_kill_core_heat_tween()
	if not is_inside_tree():
		envelope = 1.0
		core_heat = 0.0
		return
	if envelope < 1.0:
		_kill_envelope_tween()
		_envelope_tween = create_tween()
		_envelope_tween.tween_property(self, "envelope", 1.0, ACTIVATION_TWEEN_SEC).set_trans(
			Tween.TRANS_CUBIC
		).set_ease(Tween.EASE_OUT)
	core_heat = 1.0
	_core_heat_tween = create_tween()
	_core_heat_tween.tween_property(self, "core_heat", 0.0, CORE_HEAT_TWEEN_SEC).set_trans(
		Tween.TRANS_QUAD
	).set_ease(Tween.EASE_OUT)


# EchoLayer._draw 진입점(프로브도 같은 경로를 호출한다). 잔상 판 + 발동 파문을
# ADD 쿼드로 올린다. 선은 없다.
func draw_echo_layer(canvas: CanvasItem) -> void:
	_echo_draw_count = 0
	if canvas == null or not _active or not visible:
		return
	var plate: Texture2D = ReverbTextureCache.get_texture("echo_plate")
	if plate != null:
		for echo: Variant in _echoes:
			if not (echo is Dictionary):
				continue
			_draw_echo_plate(canvas, plate, echo as Dictionary)
			_echo_draw_count += 1
	if _flash_ratio > 0.0:
		_draw_activation_burst(canvas)


func _draw_echo_plate(canvas: CanvasItem, plate: Texture2D, echo: Dictionary) -> void:
	var age := clampf(float(echo.get("age_sec", 0.0)), 0.0, _echo_lifetime_sec)
	var age_ratio := age / _echo_lifetime_sec
	var life := 1.0 - age_ratio
	var alpha := pow(life, 1.45)
	if alpha <= 0.004:
		return
	var direction := _vector2(echo.get("direction", Vector2.RIGHT), Vector2.RIGHT)
	if direction.length_squared() <= 0.0001:
		direction = Vector2.RIGHT
	var echo_size := _vector2(echo.get("size", _player_size), _player_size)
	# 첫 잔상은 밝은 청록, 뒤로 갈수록 금빛 여운으로 식는다.
	var tint := ECHO_FRESH.lerp(ECHO_WARM, smoothstep(0.08, 0.78, age_ratio))
	# 이동 방향 반대로 늘어지며 사라진다.
	var center := (
		_vector2(echo.get("center", _player_center), _player_center)
		+ _shake_offset
		- direction * (8.0 + 30.0 * age_ratio)
	)
	var length := echo_size.x * (0.96 + 0.34 * age_ratio)
	var thickness := echo_size.y * (1.0 - 0.28 * age_ratio)
	var angle := direction.angle()
	# 안개 겹은 길게 풀리고, 판 겹은 짧고 밝아 겹친 잔상들이 "찍힌 판"으로 읽힌다.
	_draw_piece(
		canvas,
		plate,
		center,
		Vector2(length * 1.32, thickness * 1.60),
		angle,
		Color(tint.r, tint.g, tint.b, alpha * 0.26)
	)
	var core_tint := tint.lerp(ECHO_CORE, 0.22)
	_draw_piece(
		canvas,
		plate,
		center,
		Vector2(length * 0.80, thickness),
		angle,
		Color(core_tint.r, core_tint.g, core_tint.b, alpha * 0.74)
	)


# 발동 순간(0.46초): 소리가 터지듯 충격 파문 2겹 + 코어 백열. 링을 선으로 긋지
# 않고 ripple_ring 조각을 늘여 올린다.
func _draw_activation_burst(canvas: CanvasItem) -> void:
	var ring: Texture2D = ReverbTextureCache.get_texture("ripple_ring")
	var disc: Texture2D = ReverbTextureCache.get_texture("wave_disc")
	if ring == null or disc == null:
		return
	var t := 1.0 - _flash_ratio
	var ease_out := 1.0 - pow(1.0 - t, 2.2)
	var fade := pow(1.0 - t, 1.35)
	var center := _player_center + _shake_offset
	var width := _player_size.x
	var ring_extent := lerpf(0.45, 2.35, ease_out) * width
	var ring_tint := ECHO_FRESH.lerp(ECHO_CORE, 0.35)
	_draw_piece(
		canvas,
		ring,
		center,
		Vector2(ring_extent, ring_extent * 0.62),
		0.0,
		Color(ring_tint.r, ring_tint.g, ring_tint.b, 0.88 * fade)
	)
	var t2 := clampf((t - 0.14) / 0.86, 0.0, 1.0)
	if t2 > 0.0:
		var ease_out2 := 1.0 - pow(1.0 - t2, 2.2)
		var fade2 := pow(1.0 - t2, 1.30)
		var lag_extent := lerpf(0.35, 1.85, ease_out2) * width
		_draw_piece(
			canvas,
			ring,
			center,
			Vector2(lag_extent, lag_extent * 0.66),
			0.0,
			Color(ECHO_WARM.r, ECHO_WARM.g, ECHO_WARM.b, 0.56 * fade2)
		)
	# 코어 백열은 캐릭터를 지우지 않을 만큼만: 첫 프레임 폭 1.15 × 패들 폭.
	var core_extent := lerpf(1.15, 0.50, t) * width
	_draw_piece(
		canvas,
		disc,
		center,
		Vector2(core_extent * 1.9, core_extent * 1.3),
		0.0,
		Color(ECHO_FRESH.r, ECHO_FRESH.g, ECHO_FRESH.b, 0.40 * fade)
	)
	_draw_piece(
		canvas,
		disc,
		center,
		Vector2(core_extent, core_extent * 0.72),
		0.0,
		Color(ECHO_CORE.r, ECHO_CORE.g, ECHO_CORE.b, 0.80 * fade * fade)
	)


# 조각 쿼드 하나. 회전은 정점에서 처리하므로 draw_set_transform 을 건드리지
# 않는다. UV 는 정규화 0..1(GRT-033). draw_primitive 는 삼각분할이 없다(GRT-066).
func _draw_piece(
	canvas: CanvasItem,
	texture: Texture2D,
	center: Vector2,
	piece_size: Vector2,
	rotation_rad: float,
	color: Color
) -> void:
	if texture == null or color.a <= 0.002:
		return
	var half_x := piece_size.x * 0.5
	var half_y := piece_size.y * 0.5
	var cs := cos(rotation_rad)
	var sn := sin(rotation_rad)
	var axis_x := Vector2(cs, sn) * half_x
	var axis_y := Vector2(-sn, cs) * half_y
	_quad_points[0] = center - axis_x - axis_y
	_quad_points[1] = center + axis_x - axis_y
	_quad_points[2] = center + axis_x + axis_y
	_quad_points[3] = center - axis_x + axis_y
	_quad_colors[0] = color
	_quad_colors[1] = color
	_quad_colors[2] = color
	_quad_colors[3] = color
	canvas.draw_primitive(_quad_points, _quad_colors, QUAD_UVS, texture)


func _kill_tweens() -> void:
	_kill_envelope_tween()
	_kill_core_heat_tween()


func _kill_envelope_tween() -> void:
	if _envelope_tween != null and _envelope_tween.is_valid():
		_envelope_tween.kill()
	_envelope_tween = null


func _kill_core_heat_tween() -> void:
	if _core_heat_tween != null and _core_heat_tween.is_valid():
		_core_heat_tween.kill()
	_core_heat_tween = null


func _particle_layer_count() -> int:
	var count := 0
	if _trail_particles != null:
		count += 1
	if _burst_particles != null:
		count += 1
	return count


func _vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback

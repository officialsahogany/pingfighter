extends Control

var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)

# 파법호신결 결계 마법진 분리형 FX 호스트.
#
# 즉시모드(perk_fusion_spellbreaker_guard_state.draw)가 굽힌 조각으로 진법 원반·
# 부호판·부적 겹을 그리고, 이 호스트는 즉시모드가 못 만드는 겹을 맡는다:
#   - 전용 셰이더(perk_fusion_spellbreaker_ward.gdshader) 법력 파문/팔괘 스윕/파열 충격
#   - 부적 조각 GPUParticles2D(결계 둘레를 도는 종이 부스러기)
#   - 파열 조각 GPUParticles2D(패링 순간 한 번 터지는 ADD 버스트)
#   - 발동/소멸/패링 Tween 엔벨로프
#
# 좌표: Control 이 플레이필드 전체 클립을 소유하고(스크린 letterbox 침범 금지),
# 자식 브리지 Node2D 가 패들 중심 스크린 좌표에 선다 — offset + (pos+shake)*scale.
# GRT-039: 이산 재배치 오버레이 호스트이므로 물리 보간을 끈다.

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const WardTextureCache := preload(
	"res://scripts/characters/perk_fusion_spellbreaker_ward_texture_cache.gd"
)

const WARD_SHADER_PATH := "res://shaders/perk_fusion_spellbreaker_ward.gdshader"
const FORCE_SHADER_LOAD_FAILURE_ENV := "FEEDBACK22_CB_FORCE_WARD_SHADER_FAILURE"
const HOST_NAME := "PerkFusionSpellbreakerWardFxHost"

const FULL_TALISMAN_AMOUNT := 16
const REDUCED_TALISMAN_AMOUNT := 7
const FULL_SHARD_AMOUNT := 22
const REDUCED_SHARD_AMOUNT := 9

const ACTIVATION_TWEEN_SEC := 0.30
const RELEASE_TWEEN_SEC := 0.34
const PARRY_TWEEN_SEC := 0.48
const BREAK_WAVE_TWEEN_SEC := 0.42
const BREAK_WAVE_REST := 1.6

static var _ward_shader: Shader = null
static var _shader_load_route := "not_started"
static var _prewarm_complete := false

var envelope := 0.0:
	set(value):
		envelope = clampf(value, 0.0, 1.0)
		if _field_material != null:
			_field_material.set_shader_parameter("envelope", envelope)

var parry_flash := 0.0:
	set(value):
		parry_flash = clampf(value, 0.0, 1.0)
		if _field_material != null:
			_field_material.set_shader_parameter("parry_flash", parry_flash)

var break_wave := BREAK_WAVE_REST:
	set(value):
		break_wave = clampf(value, 0.0, BREAK_WAVE_REST)
		if _field_material != null:
			_field_material.set_shader_parameter("break_wave", break_wave)

var _bridge: Node2D = null
var _field_sprite: Sprite2D = null
var _field_material: ShaderMaterial = null
var _talisman_particles: GPUParticles2D = null
var _shard_particles: GPUParticles2D = null
var _envelope_tween: Tween = null
var _parry_tween: Tween = null
var _built := false
var _active := false
var _lod_reason := "none"
var _last_activation_serial := -1
var _last_parry_serial := -1
var _force_resource_failure_for_tests := false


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
	WardTextureCache.prewarm()
	_ward_shader = null
	_shader_load_route = "missing_or_invalid"
	if OS.get_environment(FORCE_SHADER_LOAD_FAILURE_ENV) == "1":
		_shader_load_route = "forced_failure_for_tests"
	elif ResourceLoader.exists(WARD_SHADER_PATH, "Shader"):
		var shader_resource: Resource = ResourceLoader.load(WARD_SHADER_PATH, "Shader")
		if shader_resource is Shader:
			_ward_shader = shader_resource as Shader
			_shader_load_route = "dynamic_resource"
	_prewarm_complete = WardTextureCache.is_prewarmed()


static func reset_prewarm_for_test() -> void:
	_ward_shader = null
	_shader_load_route = "not_started"
	_prewarm_complete = false


static func is_shader_ready() -> bool:
	return _ward_shader != null


func prewarm_node_pipeline() -> void:
	prewarm_assets()
	_build_children()


# 매 프레임 무조건 호출된다(가시성 게이트 밖). 논리 가시성이 false 로 떨어져도
# 호스트는 남아 있어야 하므로, 끄는 책임도 이 경로가 진다.
func sync_state(state: Dictionary, active: bool) -> void:
	prewarm_node_pipeline()
	if not is_modular_route_ready():
		reset_host()
		return
	_apply_layout(state)
	if not active:
		if _active:
			_release()
		_active = false
		return
	var activation_serial := int(state.get("activation_serial", 0))
	if not _active or activation_serial != _last_activation_serial:
		_last_activation_serial = activation_serial
		_begin_activation()
	_active = true
	visible = true
	var parry_serial := int(state.get("parry_serial", 0))
	if parry_serial != _last_parry_serial:
		_last_parry_serial = parry_serial
		if parry_serial > 0:
			_begin_parry_flash()
	_apply_runtime_uniforms(state)


func set_active(active: bool) -> void:
	if active:
		visible = true
		return
	_active = false
	visible = false
	if _talisman_particles != null:
		_talisman_particles.emitting = false
	if _shard_particles != null:
		_shard_particles.emitting = false


# 득점·서브 대기·라운드 재시작·리셋·취소·스테이지 전환 공용 정리 경로.
func reset_host() -> void:
	_kill_tweens()
	envelope = 0.0
	parry_flash = 0.0
	break_wave = BREAK_WAVE_REST
	_last_activation_serial = -1
	_last_parry_serial = -1
	set_active(false)


func tear_down(free_self: bool = false) -> void:
	reset_host()
	if free_self:
		queue_free()


func set_force_resource_failure_for_tests(enabled: bool) -> void:
	_force_resource_failure_for_tests = enabled
	if enabled:
		reset_host()


func is_modular_route_ready() -> bool:
	return (
		_prewarm_complete
		and not _force_resource_failure_for_tests
		and _ward_shader != null
		and _built
		and _field_material != null
		and _field_material.shader == _ward_shader
		and _field_sprite != null
		and _field_sprite.texture != null
		and _talisman_particles != null
		and _talisman_particles.texture != null
		and _shard_particles != null
		and _shard_particles.texture != null
		and _bridge != null
	)


func get_pipeline_status() -> Dictionary:
	return {
		"host_name": HOST_NAME,
		"prewarm_complete": _prewarm_complete,
		"texture_pieces_ready": WardTextureCache.get_piece_count(),
		"texture_piece_total": WardTextureCache.PIECE_ROLES.size(),
		"shader_ready": _ward_shader != null,
		"shader_path": WARD_SHADER_PATH,
		"shader_load_route": _shader_load_route,
		"children_built": _built,
		"bridge_is_child": _bridge != null and _bridge.get_parent() == self,
		"particle_layer_count": _particle_layer_count(),
		"talisman_amount": _talisman_particles.amount if _talisman_particles != null else 0,
		"shard_amount": _shard_particles.amount if _shard_particles != null else 0,
		"talisman_emitting": _talisman_particles.emitting if _talisman_particles != null else false,
		"shard_emitting": _shard_particles.emitting if _shard_particles != null else false,
		"active": _active,
		"visible": visible,
		"envelope": envelope,
		"parry_flash": parry_flash,
		"break_wave": break_wave,
		"lod_reason": _lod_reason,
		"physics_interpolation_off": (
			physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF
		),
		"modular_route_ready": is_modular_route_ready(),
		"force_resource_failure_for_tests": _force_resource_failure_for_tests,
	}


func _configure_host() -> void:
	name = HOST_NAME
	z_as_relative = false
	z_index = 11
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_process(false)


func _build_children() -> void:
	if _built:
		return
	if _ward_shader == null or not _prewarm_complete:
		return
	var halo_texture: Texture2D = WardTextureCache.get_texture("halo")
	var talisman_texture: Texture2D = WardTextureCache.get_texture("talisman")
	var shard_texture: Texture2D = WardTextureCache.get_texture("shard")
	if halo_texture == null or talisman_texture == null or shard_texture == null:
		return
	_bridge = Node2D.new()
	_bridge.name = "WardFxBridge"
	add_child(_bridge)

	_field_material = ShaderMaterial.new()
	_field_material.shader = _ward_shader
	_field_material.set_shader_parameter("envelope", 0.0)
	_field_material.set_shader_parameter("parry_flash", 0.0)
	_field_material.set_shader_parameter("break_wave", BREAK_WAVE_REST)
	_field_sprite = Sprite2D.new()
	_field_sprite.name = "WardFieldShaderPiece"
	_field_sprite.texture = halo_texture
	_field_sprite.material = _field_material
	_field_sprite.centered = true
	_bridge.add_child(_field_sprite)

	_talisman_particles = GPUParticles2D.new()
	_talisman_particles.name = "WardTalismanMotes"
	_talisman_particles.amount = FULL_TALISMAN_AMOUNT
	_talisman_particles.lifetime = 1.9
	_talisman_particles.randomness = 0.7
	_talisman_particles.preprocess = 0.5
	_talisman_particles.texture = talisman_texture
	_talisman_particles.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_talisman_particles.process_material = _build_talisman_process_material()
	_bridge.add_child(_talisman_particles)

	_shard_particles = GPUParticles2D.new()
	_shard_particles.name = "WardBreakShards"
	_shard_particles.amount = FULL_SHARD_AMOUNT
	_shard_particles.lifetime = 0.62
	_shard_particles.one_shot = true
	_shard_particles.explosiveness = 0.94
	_shard_particles.randomness = 0.55
	_shard_particles.texture = shard_texture
	_shard_particles.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_shard_particles.process_material = _build_shard_process_material()
	var shard_canvas_material := CanvasItemMaterial.new()
	shard_canvas_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_shard_particles.material = shard_canvas_material
	_bridge.add_child(_shard_particles)

	visible = false
	_built = true


func _build_talisman_process_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	material.emission_ring_axis = Vector3(0.0, 0.0, 1.0)
	material.emission_ring_height = 1.0
	material.emission_ring_radius = 74.0
	material.emission_ring_inner_radius = 52.0
	material.direction = Vector3(0.0, -1.0, 0.0)
	material.spread = 26.0
	material.initial_velocity_min = 6.0
	material.initial_velocity_max = 22.0
	material.gravity = Vector3(0.0, -18.0, 0.0)
	material.tangential_accel_min = 26.0
	material.tangential_accel_max = 58.0
	material.damping_min = 4.0
	material.damping_max = 12.0
	material.angle_min = -50.0
	material.angle_max = 50.0
	material.angular_velocity_min = -70.0
	material.angular_velocity_max = 70.0
	material.scale_min = 0.16
	material.scale_max = 0.34
	material.color = Color(1.0, 0.94, 0.78, 0.82)
	return material


func _build_shard_process_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
	material.emission_sphere_radius = 26.0
	material.direction = Vector3(0.0, -1.0, 0.0)
	material.spread = 180.0
	material.initial_velocity_min = 190.0
	material.initial_velocity_max = 430.0
	material.gravity = Vector3.ZERO
	material.damping_min = 220.0
	material.damping_max = 420.0
	material.angle_min = -180.0
	material.angle_max = 180.0
	material.scale_min = 0.42
	material.scale_max = 1.05
	material.color = Color(0.78, 0.98, 1.0, 1.0)
	return material


func _apply_layout(state: Dictionary) -> void:
	position = _vector2(state.get("clip_position", Vector2.ZERO), Vector2.ZERO)
	size = _vector2(state.get("clip_size", Vector2(760.0, 750.0)), Vector2(760.0, 750.0))
	scale = Vector2.ONE
	if _bridge == null:
		return
	var render_scale := maxf(0.001, float(state.get("render_scale", 1.0)))
	var screen_pos := _vector2(state.get("screen_pos", Vector2.ZERO), Vector2.ZERO)
	_bridge.position = screen_pos - position
	_bridge.scale = Vector2(render_scale, render_scale)
	var ward_radius := maxf(8.0, float(state.get("ward_radius", 72.0)))
	if _field_sprite != null and _field_sprite.texture != null:
		var texture_size := maxf(1.0, float(_field_sprite.texture.get_width()))
		var field_extent := ward_radius * 2.85
		_field_sprite.scale = Vector2.ONE * (field_extent / texture_size)
	if _talisman_particles != null:
		var talisman_material := _talisman_particles.process_material as ParticleProcessMaterial
		if talisman_material != null:
			talisman_material.emission_ring_radius = ward_radius * 1.06
			talisman_material.emission_ring_inner_radius = ward_radius * 0.74


func _apply_runtime_uniforms(state: Dictionary) -> void:
	var static_lod := bool(state.get("static_lod", false))
	_lod_reason = "static_hud" if static_lod else "none"
	if not static_lod and BattleRenderQuality.is_fps_cap_lod_active():
		static_lod = true
		_lod_reason = "fps_cap"
	elif not static_lod and BattleRenderQuality.is_high_refresh_lod_active():
		static_lod = true
		_lod_reason = "high_refresh"
	if _field_material != null:
		_field_material.set_shader_parameter("elapsed", float(state.get("elapsed_seconds", 0.0)))
		_field_material.set_shader_parameter("spin", float(state.get("spin", 0.0)))
		_field_material.set_shader_parameter("detail_scale", 0.42 if static_lod else 1.0)
		_field_material.set_shader_parameter(
			"intensity",
			clampf(float(state.get("intensity", 1.0)), 0.0, 2.5)
		)
	if _talisman_particles != null:
		_talisman_particles.amount = (
			REDUCED_TALISMAN_AMOUNT if static_lod else FULL_TALISMAN_AMOUNT
		)
		_talisman_particles.emitting = true
	if _shard_particles != null:
		_shard_particles.amount = REDUCED_SHARD_AMOUNT if static_lod else FULL_SHARD_AMOUNT


func _begin_activation() -> void:
	visible = true
	if _talisman_particles != null:
		_talisman_particles.restart()
		_talisman_particles.emitting = true
	parry_flash = 0.0
	break_wave = BREAK_WAVE_REST
	_kill_envelope_tween()
	if not is_inside_tree():
		envelope = 1.0
		return
	envelope = 0.0
	_envelope_tween = create_tween()
	_envelope_tween.tween_property(self, "envelope", 1.0, ACTIVATION_TWEEN_SEC).set_trans(
		Tween.TRANS_CUBIC
	).set_ease(Tween.EASE_OUT)


func _begin_parry_flash() -> void:
	if _shard_particles != null:
		_shard_particles.restart()
		_shard_particles.emitting = true
	_kill_parry_tween()
	if not is_inside_tree():
		parry_flash = 0.0
		break_wave = BREAK_WAVE_REST
		return
	parry_flash = 1.0
	break_wave = 0.10
	_parry_tween = create_tween()
	_parry_tween.set_parallel(true)
	_parry_tween.tween_property(self, "parry_flash", 0.0, PARRY_TWEEN_SEC).set_trans(
		Tween.TRANS_QUAD
	).set_ease(Tween.EASE_OUT)
	_parry_tween.tween_property(self, "break_wave", BREAK_WAVE_REST, BREAK_WAVE_TWEEN_SEC).set_trans(
		Tween.TRANS_QUINT
	).set_ease(Tween.EASE_OUT)


func _release() -> void:
	if _talisman_particles != null:
		_talisman_particles.emitting = false
	_kill_envelope_tween()
	if not is_inside_tree():
		reset_host()
		return
	_envelope_tween = create_tween()
	_envelope_tween.tween_property(self, "envelope", 0.0, RELEASE_TWEEN_SEC).set_trans(
		Tween.TRANS_SINE
	).set_ease(Tween.EASE_IN)
	_envelope_tween.tween_callback(func() -> void: set_active(false))


func _kill_tweens() -> void:
	_kill_envelope_tween()
	_kill_parry_tween()


func _kill_envelope_tween() -> void:
	if _envelope_tween != null and _envelope_tween.is_valid():
		_envelope_tween.kill()
	_envelope_tween = null


func _kill_parry_tween() -> void:
	if _parry_tween != null and _parry_tween.is_valid():
		_parry_tween.kill()
	_parry_tween = null


func _particle_layer_count() -> int:
	var count := 0
	if _talisman_particles != null:
		count += 1
	if _shard_particles != null:
		count += 1
	return count


func _vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback

extends Control

const Geometry := preload("res://scripts/stages/stage6/stage6_tetriser_geometry.gd")

var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)

# Stage 6 테트리서 초인 광선 FX 호스트 (stage6 최초의 fx_host 중 하나).
#
# 기존 즉시모드 경로는 `draw_line` 두 줄이었다. 여기서는 충전 예고 / 발사 /
# 잔광 3단계를 서로 다른 겹으로 만든다.
#
#   BeamGroundWash   지면 반사   — 빔이 바닥을 달구는 납작한 저주파 번짐
#   BeamHalo         헤일로      — 넓고 무른 발광 + 색수차 가장자리
#   BeamCore         코어        — 흰빛 포화 심지 + 진행 난류 + 선단 와이프
#   MuzzleBloom      발사점 폭발 — 발사구 백열 플레어
#   MuzzleBurst      발사점 폭발 — 바깥으로 터지는 불티
#   ImpactBloom      착탄점 산란 — 착탄점 플레어
#   ImpactScatter    착탄점 산란 — 사방으로 튀는 파편 불티
#   ChargeInrush     충전 예고   — 발사구로 빨려드는 에너지 알갱이
#   AfterglowEmbers  잔광        — 빔 자리에 남아 떠오르는 잔불
#
# 좌표 계약: 호스트 자신은 플레이필드 크기 클리핑 Control 이다(GRT-045).
# position = clip_position(= game_offset, 스크린), size = clip_size(= game_size,
# 이미 render_scale 이 곱해진 스크린 크기). 자식 bridge 는 (0,0) 에 두고
# scale = render_scale 만 준다. 따라서 bridge 아래 자식은 플레이필드 좌표를
# 그대로 쓴다(레거시 파이썬 80px 인셋 없음).
#
# 잔광 단계는 연출 전용이다. `stage6_tetriser_super_state.gd` 의 charging /
# firing 타이머와 판정에는 손대지 않는다.

const FxTextureCache := preload("res://scripts/stages/stage6/stage6_tetriser_fx_texture_cache.gd")
const BEAM_SHADER_PATH := "res://shaders/stage6_tetriser_beam.gdshader"

const HOST_NAME := "Stage6TetriserBeamFxHost"
const AFTERGLOW_SEC := 0.55
const PARTICLE_FIXED_FPS := 30
const INRUSH_AMOUNT := 40
const MUZZLE_BURST_AMOUNT := 48
const IMPACT_SCATTER_AMOUNT := 56
const EMBER_AMOUNT := 32

# 플레이필드 단위 폭. 원본 draw_line 은 코어 5 / 헤일로 14 였다. 겹을 줄이지
# 않는다는 계약에 따라 코어는 유지하고 헤일로/지면 반사를 위로 넓힌다.
const CORE_WIDTH_CHARGE_MIN := 3.0
const CORE_WIDTH_CHARGE_MAX := 12.0
const CORE_WIDTH_FIRE := 24.0
const CORE_WIDTH_AFTERGLOW := 16.0
const HALO_WIDTH_CHARGE_MIN := 16.0
const HALO_WIDTH_CHARGE_MAX := 46.0
const HALO_WIDTH_FIRE := 92.0
const HALO_WIDTH_AFTERGLOW := 96.0
const GROUND_WIDTH_CHARGE := 46.0
const GROUND_WIDTH_FIRE := 176.0
const GROUND_WIDTH_AFTERGLOW := 148.0
const MUZZLE_FLARE_SIZE_FIRE := 118.0
const IMPACT_FLARE_SIZE_FIRE := 96.0

# LOD 게이트. 낮은 품질에서는 파티클 겹만 떨어뜨리고 셰이더 겹은 유지한다.
const PARTICLE_QUALITY_GATE := 0.55
const GROUND_QUALITY_GATE := 0.35

static var _beam_shader: Shader = null
static var _prewarmed := false

var elapsed_sec := 0.0

var _state: Dictionary = {}
var _built := false
var _active := false
var _phase := "idle"
var _afterglow_remaining := 0.0
var _last_origin := Vector2(Geometry.DEFAULT_SIZE.x * 0.5, 60.0)
var _last_target := Vector2(Geometry.DEFAULT_SIZE.x * 0.5, 690.0)
var _last_sync_msec := 0
var _muzzle_burst_fired := false
var _impact_scatter_fired := false
var _bridge: Node2D = null
var _ground_sprite: Sprite2D = null
var _halo_sprite: Sprite2D = null
var _core_sprite: Sprite2D = null
var _muzzle_flare: Sprite2D = null
var _impact_flare: Sprite2D = null
var _ground_material: ShaderMaterial = null
var _halo_material: ShaderMaterial = null
var _core_material: ShaderMaterial = null
var _charge_inrush: GPUParticles2D = null
var _muzzle_burst: GPUParticles2D = null
var _impact_scatter: GPUParticles2D = null
var _afterglow_embers: GPUParticles2D = null
var _additive_material: CanvasItemMaterial = null


static func prewarm_assets() -> void:
	if _prewarmed:
		return
	FxTextureCache.prewarm()
	_load_beam_shader()
	_prewarmed = true


static func build_pipeline_status() -> Dictionary:
	prewarm_assets()
	return {
		"stage6_tetriser_beam_shader_ready": _beam_shader != null,
		"stage6_tetriser_beam_shader_path": BEAM_SHADER_PATH,
		"stage6_tetriser_beam_profile_texture_ready": FxTextureCache.get_texture("beam_profile") != null,
		"stage6_tetriser_beam_ground_texture_ready": FxTextureCache.get_texture("beam_ground") != null,
		"stage6_tetriser_beam_flare_texture_ready": FxTextureCache.get_texture("beam_flare") != null,
		"stage6_tetriser_beam_layer_count": 9,
	}


static func _load_beam_shader() -> Shader:
	if _beam_shader != null:
		return _beam_shader
	var loaded: Resource = load(BEAM_SHADER_PATH)
	if loaded is Shader:
		_beam_shader = loaded as Shader
	return _beam_shader


func _ready() -> void:
	name = HOST_NAME
	z_as_relative = false
	z_index = 9
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_process(false)
	_build_children()
	# 렌더러는 call_deferred("add_child") 로 붙이므로 _ready 는 첫 sync_state
	# 뒤에 온다. 이미 상태를 받은 호스트를 여기서 다시 끄면 한 프레임이 빈다.
	if _state.is_empty():
		set_active(false)


# 렌더러가 매 draw 프레임 호출한다. laser 가 비어도 잔광이 남아 있으면
# 계속 호출되어야 한다(잔광은 상태 기계가 아니라 호스트가 소유한다).
func sync_state(next_state: Dictionary, active: bool) -> void:
	if not _built:
		_build_children()
	_state = next_state
	var now_msec: int = Time.get_ticks_msec()
	var delta: float = 0.0
	if _last_sync_msec > 0:
		delta = clampf(float(now_msec - _last_sync_msec) / 1000.0, 0.0, 0.1)
	_last_sync_msec = now_msec
	elapsed_sec = float(now_msec) / 1000.0

	var requested: String = String(next_state.get("laser_state", ""))
	_advance_phase(requested, delta)
	var should_show: bool = active and _built and _phase != "idle"
	set_active(should_show)
	if not should_show:
		return
	_apply_layout()
	_apply_layers()


func can_handle_state(next_state: Dictionary) -> bool:
	var requested: String = String(next_state.get("laser_state", ""))
	return requested == "charging" or requested == "firing" or _afterglow_remaining > 0.0


func is_showing() -> bool:
	return _active and _phase != "idle"


func set_active(active: bool) -> void:
	_active = active
	visible = active
	set_process(false)
	if active:
		return
	_hide_layers()


func tear_down(free_self: bool = false) -> void:
	_phase = "idle"
	_afterglow_remaining = 0.0
	_muzzle_burst_fired = false
	_impact_scatter_fired = false
	_last_sync_msec = 0
	_state = {}
	set_active(false)
	if free_self:
		queue_free()


# PSO 프리웜 전용. 부트 프레임에서 세 겹(코어/헤일로/지면)을 실제로 한 번
# 그려 셰이더 컴파일 스톨을 전투 첫 프레임 밖으로 밀어낸다. phase_mode 는
# 유니폼이므로 파이프라인이 갈라지지 않는다 — 한 번 그리면 충전/발사/잔광이
# 모두 같은 PSO 를 쓴다.
func prewarm_pipeline_for_boot() -> void:
	prewarm_assets()
	if not _built:
		_build_children()
	if not _built:
		return
	_state = {
		"laser_state": "firing",
		"progress": 0.5,
		"origin": Vector2(Geometry.DEFAULT_SIZE.x * 0.5, 60.0),
		"target": Vector2(Geometry.DEFAULT_SIZE.x * 0.5, 690.0),
		"clip_position": Vector2.ZERO,
		"clip_size": Geometry.DEFAULT_SIZE,
		"render_scale": 1.0,
		"quality_scale": 1.0,
	}
	_phase = "firing"
	_afterglow_remaining = AFTERGLOW_SEC
	set_active(true)
	_apply_layout()
	_apply_layers()


func get_debug_status() -> Dictionary:
	return {
		"built": _built,
		"active": _active,
		"visible": visible,
		"phase": _phase,
		"afterglow_remaining": _afterglow_remaining,
		"clip_contents": clip_contents,
		"shader_ready": _beam_shader != null,
		"core_material_bound": _core_material != null and _core_material.shader == _beam_shader,
		"halo_material_bound": _halo_material != null and _halo_material.shader == _beam_shader,
		"ground_material_bound": _ground_material != null and _ground_material.shader == _beam_shader,
		"core_visible": _core_sprite != null and _core_sprite.visible,
		"halo_visible": _halo_sprite != null and _halo_sprite.visible,
		"ground_visible": _ground_sprite != null and _ground_sprite.visible,
		"muzzle_visible": _muzzle_flare != null and _muzzle_flare.visible,
		"impact_visible": _impact_flare != null and _impact_flare.visible,
		"inrush_emitting": _charge_inrush != null and _charge_inrush.emitting,
		"muzzle_burst_emitting": _muzzle_burst != null and _muzzle_burst.emitting,
		"impact_scatter_emitting": _impact_scatter != null and _impact_scatter.emitting,
		"ember_emitting": _afterglow_embers != null and _afterglow_embers.emitting,
		"layer_count": _layer_count(),
		"physics_interpolation_off": (
			physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF
		),
	}


func _layer_count() -> int:
	if _bridge == null:
		return 0
	return _bridge.get_child_count()


# charging / firing 은 상태 기계가 준다. 잔광은 firing 이 끝난 뒤 호스트가
# 자기 타이머로 이어 붙인다(판정 타이밍 불변).
func _advance_phase(requested: String, delta: float) -> void:
	match requested:
		"charging":
			if _phase != "charging":
				_muzzle_burst_fired = false
				_impact_scatter_fired = false
			_phase = "charging"
			_afterglow_remaining = 0.0
			return
		"firing":
			_phase = "firing"
			_afterglow_remaining = AFTERGLOW_SEC
			return
		_:
			pass
	if _phase == "firing":
		_phase = "afterglow"
	if _phase == "afterglow":
		_afterglow_remaining = maxf(0.0, _afterglow_remaining - delta)
		if _afterglow_remaining <= 0.0:
			_phase = "idle"
			_muzzle_burst_fired = false
			_impact_scatter_fired = false
	elif _phase != "idle":
		_phase = "idle"


func _apply_layout() -> void:
	position = _as_vector2(_state.get("clip_position", Vector2.ZERO), Vector2.ZERO)
	size = _as_vector2(_state.get("clip_size", Geometry.DEFAULT_SIZE), Geometry.DEFAULT_SIZE)
	scale = Vector2.ONE
	if _bridge == null:
		return
	var render_scale: float = maxf(0.001, float(_state.get("render_scale", 1.0)))
	_bridge.position = Vector2.ZERO
	_bridge.scale = Vector2(render_scale, render_scale)


func _apply_layers() -> void:
	if _bridge == null or _core_sprite == null:
		return
	var origin: Vector2 = _as_vector2(_state.get("origin", _last_origin), _last_origin)
	var target: Vector2 = _as_vector2(_state.get("target", _last_target), _last_target)
	if _phase != "afterglow":
		_last_origin = origin
		_last_target = target
	else:
		origin = _last_origin
		target = _last_target
	var delta_vec: Vector2 = target - origin
	var length: float = maxf(1.0, delta_vec.length())
	var angle: float = delta_vec.angle()
	var mid: Vector2 = origin + delta_vec * 0.5
	var progress: float = clampf(float(_state.get("progress", 0.0)), 0.0, 1.0)
	var quality_scale: float = clampf(float(_state.get("quality_scale", 1.0)), 0.0, 1.0)

	var phase_mode := 1
	var envelope := 1.0
	var core_width := CORE_WIDTH_FIRE
	var halo_width := HALO_WIDTH_FIRE
	var ground_width := GROUND_WIDTH_FIRE
	var flare_gain := 1.0
	match _phase:
		"charging":
			phase_mode = 0
			envelope = 0.35 + 0.65 * progress
			core_width = lerpf(CORE_WIDTH_CHARGE_MIN, CORE_WIDTH_CHARGE_MAX, progress)
			halo_width = lerpf(HALO_WIDTH_CHARGE_MIN, HALO_WIDTH_CHARGE_MAX, progress)
			ground_width = GROUND_WIDTH_CHARGE
			flare_gain = 0.30 + 0.70 * progress
		"firing":
			phase_mode = 1
			envelope = 1.0
			core_width = CORE_WIDTH_FIRE * (1.0 - 0.25 * progress)
			halo_width = HALO_WIDTH_FIRE * (1.0 - 0.18 * progress)
			ground_width = GROUND_WIDTH_FIRE
			flare_gain = 1.0 - 0.45 * progress
		_:
			phase_mode = 2
			var fade: float = clampf(_afterglow_remaining / maxf(0.001, AFTERGLOW_SEC), 0.0, 1.0)
			progress = 1.0 - fade
			envelope = fade
			core_width = lerpf(2.0, CORE_WIDTH_AFTERGLOW, fade)
			halo_width = lerpf(20.0, HALO_WIDTH_AFTERGLOW, fade)
			ground_width = GROUND_WIDTH_AFTERGLOW * fade
			flare_gain = fade * 0.45

	_apply_beam_sprite(_ground_sprite, _ground_material, mid, angle, length, ground_width, 2, phase_mode, progress, envelope * 0.72, quality_scale)
	_apply_beam_sprite(_halo_sprite, _halo_material, mid, angle, length, halo_width, 1, phase_mode, progress, envelope, quality_scale)
	_apply_beam_sprite(_core_sprite, _core_material, mid, angle, length, core_width, 0, phase_mode, progress, envelope, quality_scale)
	if _ground_sprite != null:
		_ground_sprite.visible = _ground_sprite.visible and quality_scale >= GROUND_QUALITY_GATE

	_apply_flares(origin, target, flare_gain, quality_scale)
	_apply_particles(origin, target, angle, length, progress, quality_scale)


func _apply_beam_sprite(
	sprite: Sprite2D,
	material: ShaderMaterial,
	mid: Vector2,
	angle: float,
	length: float,
	width: float,
	layer_mode: int,
	phase_mode: int,
	progress: float,
	envelope: float,
	quality_scale: float
) -> void:
	if sprite == null or sprite.texture == null:
		return
	if envelope <= 0.002 or width <= 0.01:
		sprite.visible = false
		return
	var tex_size: Vector2 = sprite.texture.get_size()
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		sprite.visible = false
		return
	sprite.position = mid
	sprite.rotation = angle
	sprite.scale = Vector2(length / tex_size.x, width / tex_size.y)
	sprite.visible = true
	if material == null:
		return
	material.set_shader_parameter("elapsed", elapsed_sec)
	material.set_shader_parameter("layer_mode", layer_mode)
	material.set_shader_parameter("phase_mode", phase_mode)
	material.set_shader_parameter("progress", progress)
	material.set_shader_parameter("envelope", clampf(envelope, 0.0, 1.0))
	material.set_shader_parameter("intensity", 0.85 + 0.35 * quality_scale)
	material.set_shader_parameter("detail_scale", clampf(0.35 + 0.65 * quality_scale, 0.25, 1.0))
	material.set_shader_parameter("beam_seed", float(layer_mode) * 2.17)


func _apply_flares(origin: Vector2, target: Vector2, gain: float, quality_scale: float) -> void:
	var flare_texture: Texture2D = FxTextureCache.get_texture("beam_flare")
	if flare_texture == null:
		return
	var tex_width: float = maxf(1.0, float(flare_texture.get_width()))
	if _muzzle_flare != null:
		var muzzle_size: float = MUZZLE_FLARE_SIZE_FIRE * gain
		_muzzle_flare.position = origin
		_muzzle_flare.rotation = elapsed_sec * 1.35
		_muzzle_flare.scale = Vector2.ONE * (maxf(1.0, muzzle_size) / tex_width)
		_muzzle_flare.modulate = Color(1.0, 0.92, 0.78, clampf(gain, 0.0, 1.0))
		_muzzle_flare.visible = gain > 0.02
	if _impact_flare != null:
		# 착탄 플레어는 선단이 실제로 목표에 닿은 뒤에만 켠다. 셰이더의
		# 와이프 선단은 head = progress * 3.2 라 progress 0.3125 에서 도달한다.
		var impact_gain: float = gain if _phase != "charging" else gain * 0.55
		if _phase == "firing":
			impact_gain *= smoothstep(0.72, 1.0, _beam_head_progress())
		var impact_size: float = IMPACT_FLARE_SIZE_FIRE * impact_gain
		_impact_flare.position = target
		_impact_flare.rotation = -elapsed_sec * 1.1
		_impact_flare.scale = Vector2.ONE * (maxf(1.0, impact_size) / tex_width)
		_impact_flare.modulate = Color(1.0, 0.86, 0.66, clampf(impact_gain, 0.0, 1.0))
		_impact_flare.visible = impact_gain > 0.02 and quality_scale >= GROUND_QUALITY_GATE


func _apply_particles(
	origin: Vector2,
	target: Vector2,
	angle: float,
	length: float,
	progress: float,
	quality_scale: float
) -> void:
	var allow_particles: bool = quality_scale >= PARTICLE_QUALITY_GATE
	if _charge_inrush != null:
		var charging: bool = _phase == "charging"
		_charge_inrush.position = origin
		_charge_inrush.emitting = charging and allow_particles
		var inrush_material: ParticleProcessMaterial = _charge_inrush.process_material
		if inrush_material != null and charging:
			inrush_material.radial_accel_min = -160.0 - 260.0 * progress
			inrush_material.radial_accel_max = -90.0 - 180.0 * progress
			inrush_material.color = Color(1.0, 0.62 - 0.22 * progress, 0.22, 0.55 + 0.40 * progress)
	if _muzzle_burst != null:
		_muzzle_burst.position = origin
		if _phase == "firing" and allow_particles:
			if not _muzzle_burst_fired:
				_muzzle_burst_fired = true
				_muzzle_burst.emitting = false
				_muzzle_burst.restart()
				_muzzle_burst.emitting = true
		elif _phase == "idle":
			_muzzle_burst.emitting = false
	if _impact_scatter != null:
		_impact_scatter.position = target
		_impact_scatter.rotation = angle
		# 착탄 산란은 선단이 닿은 뒤에 터진다. 발사 시작 프레임에 미리 터지면
		# 빔보다 폭발이 먼저 오는 읽기가 된다.
		if _phase == "firing" and allow_particles and _beam_head_progress() >= 1.0:
			if not _impact_scatter_fired:
				_impact_scatter_fired = true
				_impact_scatter.emitting = false
				_impact_scatter.restart()
				_impact_scatter.emitting = true
		elif _phase == "idle":
			_impact_scatter.emitting = false
	if _afterglow_embers != null:
		var ember_active: bool = _phase == "afterglow" and allow_particles
		_afterglow_embers.position = origin + (target - origin) * 0.5
		_afterglow_embers.rotation = angle
		var ember_material: ParticleProcessMaterial = _afterglow_embers.process_material
		if ember_material != null:
			ember_material.emission_box_extents = Vector3(length * 0.5, 12.0, 0.0)
		_afterglow_embers.emitting = ember_active


# 셰이더의 선단 와이프와 같은 식을 쓴다(stage6_tetriser_beam.gdshader 의
# firing 분기). 두 곳이 갈라지면 폭발이 빔보다 먼저 오거나 늦게 온다.
func _beam_head_progress() -> float:
	return clampf(float(_state.get("progress", 0.0)) * 9.0, 0.0, 1.2)


func _hide_layers() -> void:
	_hide_sprite(_ground_sprite)
	_hide_sprite(_halo_sprite)
	_hide_sprite(_core_sprite)
	_hide_sprite(_muzzle_flare)
	_hide_sprite(_impact_flare)
	_stop_particles(_charge_inrush)
	_stop_particles(_muzzle_burst)
	_stop_particles(_impact_scatter)
	_stop_particles(_afterglow_embers)


func _hide_sprite(sprite: Sprite2D) -> void:
	if sprite != null:
		sprite.visible = false


func _stop_particles(particles: GPUParticles2D) -> void:
	if particles != null:
		particles.emitting = false


# 조각 굽기와 셰이더 로드는 여기서 하지 않는다. 프리웜(부트/스테이지 진입)이
# 끝나기 전에는 그냥 안 짓고 다음 sync 에서 다시 시도한다. 첫 가시 전투
# 프레임에서 이미지 스캔이나 동기 리소스 로드가 일어나면 안 된다.
func _build_children() -> void:
	if _built:
		return
	if not FxTextureCache.is_prewarmed() or _beam_shader == null:
		return
	var profile_texture: Texture2D = FxTextureCache.get_texture("beam_profile")
	var ground_texture: Texture2D = FxTextureCache.get_texture("beam_ground")
	var flare_texture: Texture2D = FxTextureCache.get_texture("beam_flare")
	var mote_texture: Texture2D = FxTextureCache.get_texture("beam_mote")
	if _beam_shader == null or profile_texture == null or ground_texture == null:
		return
	if flare_texture == null or mote_texture == null:
		return
	if _additive_material == null:
		_additive_material = CanvasItemMaterial.new()
		_additive_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_bridge = Node2D.new()
	_bridge.name = "BeamFxBridge"
	add_child(_bridge)

	_ground_material = _make_beam_material(2)
	_ground_sprite = _make_beam_sprite("BeamGroundWash", ground_texture, _ground_material, 0)
	_halo_material = _make_beam_material(1)
	_halo_sprite = _make_beam_sprite("BeamHalo", profile_texture, _halo_material, 1)
	_core_material = _make_beam_material(0)
	_core_sprite = _make_beam_sprite("BeamCore", profile_texture, _core_material, 2)

	_muzzle_flare = Sprite2D.new()
	_muzzle_flare.name = "MuzzleBloom"
	_muzzle_flare.texture = flare_texture
	_muzzle_flare.centered = true
	_muzzle_flare.material = _additive_material
	_muzzle_flare.visible = false
	_muzzle_flare.z_index = 3
	_bridge.add_child(_muzzle_flare)

	_impact_flare = Sprite2D.new()
	_impact_flare.name = "ImpactBloom"
	_impact_flare.texture = flare_texture
	_impact_flare.centered = true
	_impact_flare.material = _additive_material
	_impact_flare.visible = false
	_impact_flare.z_index = 3
	_bridge.add_child(_impact_flare)

	_charge_inrush = _make_particles("ChargeInrush", mote_texture, INRUSH_AMOUNT, 0.62, false, 3)
	_charge_inrush.process_material = _build_inrush_material()
	_muzzle_burst = _make_particles("MuzzleBurst", mote_texture, MUZZLE_BURST_AMOUNT, 0.52, true, 4)
	_muzzle_burst.process_material = _build_muzzle_burst_material()
	_muzzle_burst.explosiveness = 0.94
	_impact_scatter = _make_particles("ImpactScatter", mote_texture, IMPACT_SCATTER_AMOUNT, 0.7, true, 4)
	_impact_scatter.process_material = _build_impact_scatter_material()
	_impact_scatter.explosiveness = 0.88
	_afterglow_embers = _make_particles("AfterglowEmbers", mote_texture, EMBER_AMOUNT, 1.1, false, 1)
	_afterglow_embers.process_material = _build_ember_material()

	_built = true


func _make_beam_material(layer_mode: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = _beam_shader
	material.set_shader_parameter("layer_mode", layer_mode)
	material.set_shader_parameter("phase_mode", 1)
	material.set_shader_parameter("progress", 0.0)
	material.set_shader_parameter("envelope", 0.0)
	material.set_shader_parameter("intensity", 1.0)
	material.set_shader_parameter("detail_scale", 1.0)
	material.set_shader_parameter("beam_seed", float(layer_mode) * 2.17)
	return material


func _make_beam_sprite(sprite_name: String, texture: Texture2D, material: ShaderMaterial, z: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = sprite_name
	sprite.texture = texture
	sprite.centered = true
	sprite.material = material
	sprite.visible = false
	sprite.z_index = z
	_bridge.add_child(sprite)
	return sprite


func _make_particles(
	particles_name: String,
	texture: Texture2D,
	amount: int,
	lifetime: float,
	one_shot: bool,
	z: int
) -> GPUParticles2D:
	var particles := GPUParticles2D.new()
	particles.name = particles_name
	particles.amount = amount
	particles.lifetime = lifetime
	particles.one_shot = one_shot
	particles.randomness = 0.85
	particles.fixed_fps = PARTICLE_FIXED_FPS
	particles.local_coords = false
	particles.texture = texture
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	particles.material = _additive_material
	particles.emitting = false
	particles.z_index = z
	particles.visibility_rect = Rect2(-420.0, -420.0, 840.0, 840.0)
	_bridge.add_child(particles)
	return particles


static func _build_inrush_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.direction = Vector3(0.0, 0.0, 0.0)
	material.spread = 180.0
	material.gravity = Vector3.ZERO
	material.initial_velocity_min = 0.0
	material.initial_velocity_max = 16.0
	material.radial_accel_min = -220.0
	material.radial_accel_max = -120.0
	material.tangential_accel_min = -80.0
	material.tangential_accel_max = 80.0
	material.damping_min = 10.0
	material.damping_max = 40.0
	material.scale_min = 0.35
	material.scale_max = 0.95
	material.color = Color(1.0, 0.60, 0.22, 0.72)
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	material.emission_ring_axis = Vector3(0.0, 0.0, 1.0)
	material.emission_ring_radius = 74.0
	material.emission_ring_inner_radius = 46.0
	material.emission_ring_height = 0.0
	return material


static func _build_muzzle_burst_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.direction = Vector3(0.0, 1.0, 0.0)
	material.spread = 180.0
	material.gravity = Vector3.ZERO
	material.initial_velocity_min = 210.0
	material.initial_velocity_max = 520.0
	material.damping_min = 260.0
	material.damping_max = 520.0
	material.scale_min = 0.45
	material.scale_max = 1.25
	material.color = Color(1.0, 0.84, 0.52, 0.94)
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	material.emission_sphere_radius = 14.0
	return material


static func _build_impact_scatter_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.direction = Vector3(-1.0, 0.0, 0.0)
	material.spread = 82.0
	material.gravity = Vector3(0.0, 220.0, 0.0)
	material.initial_velocity_min = 160.0
	material.initial_velocity_max = 430.0
	material.damping_min = 120.0
	material.damping_max = 320.0
	material.scale_min = 0.30
	material.scale_max = 0.95
	material.color = Color(1.0, 0.70, 0.32, 0.90)
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	material.emission_sphere_radius = 10.0
	return material


static func _build_ember_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.direction = Vector3(0.0, -1.0, 0.0)
	material.spread = 26.0
	material.gravity = Vector3(0.0, -46.0, 0.0)
	material.initial_velocity_min = 12.0
	material.initial_velocity_max = 54.0
	material.damping_min = 14.0
	material.damping_max = 46.0
	material.scale_min = 0.22
	material.scale_max = 0.68
	material.color = Color(1.0, 0.52, 0.20, 0.62)
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material.emission_box_extents = Vector3(180.0, 12.0, 0.0)
	return material


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback

extends "res://scripts/core/battle_field_fx_host.gd"

# NR-FX-2 rev1 (2026-09-14): 근두운비행 도약 연출 host. 발밑 구름은 승인 픽셀
# 시트가 그리고(§2.A 폐기), 이 host 는 LAUNCH 0.8초 동안 버스트 파티클만 얹는다.
#
# 시계는 상태의 `launch_t` 하나(GRT-007: 별도 타이머 없음). 3막:
#   0.00~0.25  흡입 — 바닥 발치로 작은 구름 알갱이가 모인다(GPUParticles2D,
#              amount 16, lifetime 0.25, 안쪽 radial 가속). 이 구간만 앵커를
#              `cloud_anchor.y + offset_y` 로 바닥에 되돌려 "구름이 아래서 밀어
#              올린다"로 읽힌다(cloud_anchor 는 상태가 올린 y 를 이미 따라간다).
#   0.25 첫 통과 프레임  풍운천선무 burst 머티리얼 duplicate 로 amount 28 버스트
#              1회(launch 당 1회 — `_burst_fired` 가드, 풍운천선무 `_sync_hit_burst`
#              의 시리얼 패턴). 그 뒤 0.5 까지 앵커를 lerp 로 패들 밑에 합류시킨다.
#   0.50~0.80  정착 — 앵커 = 패들 하단 중앙, 버스트 잔여가 처지며 사라진다.
#
# 버스트 방향: 앵커가 바닥선(750 = 클립 하단) 위라 아래쪽 반구로 쏘면 전부
# 클립돼 보이지 않는다. 그래서 위로 터져(방향 -y, 스프레드 ±75°) 양의 중력으로
# 처지는 분수형이다 — 조각의 잔여는 아래로 내려온다.
#
# 좌표 계약(akamu / sanjeok 호스트와 동일): host.position = game_offset,
# host.scale = render_scale, 클립 Control(760x750, clip_contents) 안의 자식은
# 플레이필드 px + shake. 부착은 `attach_to_canvas`(BattleFxRegistry 공용 스코프)
# 라 라운드/서브/리셋/취소 경계의 `tear_down_from_canvas` 가 이 host 도 내린다
# (GRT-062). 모든 노드 physics_interpolation OFF(GRT-039). 판정·상태·기력·오디오·
# 카메라·히트스톱 무변 — 표시 전용. 게임플레이 RNG 를 만지지 않는다(파티클
# 난수는 엔진 내부). 드로우 경로에서 new/load 를 하지 않는다: 텍스처·머티리얼은
# `prewarm_assets`, 노드 그래프는 `prewarm_runtime_nodes`(부트) 가 만든다.

const CloudSource := preload("res://scripts/characters/smasher_wheel_cloud_fx_host.gd")

const HOST_NAME := "SmasherNimbusLaunchFxHost"
const GAME_SIZE := Vector2(760.0, 750.0)

var _game_size := GAME_SIZE
# 플레이필드 즉시 드로우(z 0) 위, 풍운천선무 구름 클립(11)·비 젖음(14) 아래.
const Z_INDEX := 10
const PHASE_LAUNCH := 1
const INTAKE_END_T := 0.25
const JOIN_END_T := 0.5
const INTAKE_AMOUNT := 16
const INTAKE_LIFETIME := 0.25
const BURST_AMOUNT := 28
# 0.2초(launch_t 0.25)에 터져 0.8초 LAUNCH 끝까지 잔여가 처진다(0.7초 캡처에 남아야 한다).
const BURST_LIFETIME := 0.6
# 바닥선 위로 띄우는 발치 높이. 앵커 y 가 클립 하단(750)이라 0 이면 흡입 링의
# 절반과 버스트 시작점이 잘린다.
const FLOOR_LIFT_PX := 10.0
const INTAKE_RING_RADIUS := 54.0
const INTAKE_RING_INNER_RADIUS := 34.0
# GPUParticles2D.restart() 는 use_fixed_seed 가 아니면 전역 Math::rand 로 시드를
# 새로 뽑아 게임플레이가 공유하는 전역 RNG 를 전진시킨다. 고정 시드 + launch
# 시리얼 파생값으로 결정적이면서 전역 RNG 무전진.
const INTAKE_SEED_BASE := 20260914
const BURST_SEED_BASE := 20260915

static var _intake_material: ParticleProcessMaterial = null
static var _burst_material: ParticleProcessMaterial = null
static var _intake_ramp: GradientTexture1D = null
static var _burst_ramp: GradientTexture1D = null
static var _prewarmed := false
# 테스트 관측용: 머티리얼 생성 횟수(드로우 경로 무생성 씰).
static var _material_build_count := 0

var _playfield_clip: Control = null
var _intake: GPUParticles2D = null
var _burst: GPUParticles2D = null
var _children_built := false
var _launch_tracking := false
var _last_launch_t := 0.0
var _burst_fired := false
var _burst_restart_count := 0
var _launch_serial := 0
var _intake_anchor := Vector2.ZERO
var _burst_anchor := Vector2.ZERO
var _anchor_y := 0.0
var _last_sync_usec := 0


static func prewarm_assets() -> void:
	if _prewarmed:
		return
	CloudSource.prewarm_assets()
	if _intake_material == null:
		_intake_material = _build_intake_material()
	if _burst_material == null:
		_burst_material = _build_burst_material()
	_prewarmed = true


static func is_pipeline_ready() -> bool:
	return _prewarmed and _intake_material != null and _burst_material != null and CloudSource._get_cloud_texture() != null


static func build_pipeline_status() -> Dictionary:
	return {
		"cloud_texture_ready": CloudSource._get_cloud_texture() != null,
		"intake_material_ready": _intake_material != null,
		"burst_material_ready": _burst_material != null,
		"intake_amount": INTAKE_AMOUNT,
		"burst_amount": BURST_AMOUNT,
		"material_build_count": _material_build_count,
	}


static func get_material_build_count_for_tests() -> int:
	return _material_build_count


static func reset_static_cache_for_test() -> void:
	_intake_material = null
	_burst_material = null
	_intake_ramp = null
	_burst_ramp = null
	_prewarmed = false


func _ready() -> void:
	z_as_relative = false
	z_index = Z_INDEX
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_children()
	set_process(false)
	set_physics_process(false)
	set_active(false)


func prewarm_runtime_nodes() -> void:
	prewarm_assets()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_children()
	set_active(false)


func has_runtime_nodes() -> bool:
	return _children_built


# 렌더러가 프레임당 1회 호출한다. active=false 한 번이면 전부 내려간다.
# context: state, launch_t, offset_y, cloud_anchor, paddle_width, game_offset,
# render_scale, shake_offset (전부 상태 7키 + 뷰 컨텍스트에서 렌더러가 조립).
func sync_state(context: Dictionary, active: bool) -> void:
	var started: int = Time.get_ticks_usec()
	if not _children_built:
		_build_children()
	var launch_active: bool = (
		active and _children_built and int(context.get("state", 0)) == PHASE_LAUNCH
	)
	var launch_t: float = clampf(float(context.get("launch_t", 0.0)), 0.0, 1.0)
	if launch_active:
		# 새 LAUNCH 판정: 추적 중이 아니었거나 launch_t 가 뒤로 감았다(재도약).
		if not _launch_tracking or launch_t < _last_launch_t - 0.0005:
			_begin_launch()
		_last_launch_t = launch_t
	_launch_tracking = launch_active
	if not launch_active:
		set_active(false)
		_last_sync_usec = Time.get_ticks_usec() - started
		return
	set_active(true)
	var render_scale: float = maxf(0.01, float(context.get("render_scale", 1.0)))
	_game_size = Vector2(context.get("game_size", GAME_SIZE * render_scale)) / render_scale
	_playfield_clip.size = _game_size
	position = _as_vector2(context.get("game_offset", Vector2.ZERO), Vector2.ZERO)
	scale = Vector2(render_scale, render_scale)
	_playfield_clip.visible = true
	var shake: Vector2 = _as_vector2(context.get("shake_offset", Vector2.ZERO), Vector2.ZERO)
	var cloud_anchor: Vector2 = _as_vector2(context.get("cloud_anchor", Vector2.ZERO), Vector2.ZERO)
	var offset_y: float = maxf(0.0, float(context.get("offset_y", 0.0)))
	var paddle_width: float = maxf(40.0, float(context.get("paddle_width", 155.0)))
	# 바닥 = 상태가 올린 y 를 되돌린 값. 0~0.25 만 바닥, 0.5 까지 lerp 합류.
	var floor_y: float = cloud_anchor.y + offset_y
	_anchor_y = compute_anchor_y(launch_t, floor_y, cloud_anchor.y)
	_intake_anchor = Vector2(cloud_anchor.x, floor_y - FLOOR_LIFT_PX) + shake
	_intake.position = _intake_anchor
	var ring_scale: float = clampf(paddle_width / 155.0, 0.6, 1.6)
	_intake.scale = Vector2(ring_scale, ring_scale)
	_intake.emitting = launch_t < INTAKE_END_T
	if launch_t >= INTAKE_END_T and not _burst_fired:
		_burst_fired = true
		_burst_restart_count += 1
		_burst_anchor = Vector2(cloud_anchor.x, _anchor_y - FLOOR_LIFT_PX) + shake
		_burst.position = _burst_anchor
		_burst.scale = Vector2(ring_scale, ring_scale)
		_burst.emitting = false
		_burst.restart(true)
		_burst.emitting = true
	_last_sync_usec = Time.get_ticks_usec() - started


# 0~0.25 바닥, 0.25~0.5 lerp 합류, 0.5~ 패들 하단(정착).
static func compute_anchor_y(launch_t: float, floor_y: float, paddle_bottom_y: float) -> float:
	if launch_t < INTAKE_END_T:
		return floor_y
	if launch_t < JOIN_END_T:
		return lerpf(floor_y, paddle_bottom_y, (launch_t - INTAKE_END_T) / (JOIN_END_T - INTAKE_END_T))
	return paddle_bottom_y


func set_active(enabled: bool) -> void:
	visible = enabled
	if enabled:
		# 공용 FX 베이스의 tear_down 이 process_mode 를 끈다. 재활성은 명시 복원이다.
		process_mode = Node.PROCESS_MODE_INHERIT
		return
	if _playfield_clip != null and is_instance_valid(_playfield_clip):
		_playfield_clip.visible = false
	# force_land / 경계 정리: 흡입·버스트 즉시 정지, 다음 LAUNCH 는 다시 1회 터진다.
	if _intake != null and is_instance_valid(_intake):
		_intake.emitting = false
	if _burst != null and is_instance_valid(_burst):
		_burst.emitting = false
	_burst_fired = false
	_launch_tracking = false


func tear_down(free_self: bool = false) -> void:
	set_active(false)
	super.tear_down(free_self)


func get_debug_status() -> Dictionary:
	var clip_ok: bool = (
		_playfield_clip != null
		and is_instance_valid(_playfield_clip)
		and _playfield_clip.clip_contents
		and _playfield_clip.size.is_equal_approx(_game_size)
	)
	return {
		"children_built": _children_built,
		"host_visible": visible,
		"playfield_clip_ok": clip_ok,
		"intake_emitting": _intake != null and _intake.emitting,
		"burst_emitting": _burst != null and _burst.emitting,
		"burst_fired": _burst_fired,
		"burst_restart_count": _burst_restart_count,
		"launch_serial": _launch_serial,
		"intake_anchor": _intake_anchor,
		"burst_anchor": _burst_anchor,
		"anchor_y": _anchor_y,
		"intake_material_id": _intake.process_material.get_instance_id() if _intake != null and _intake.process_material != null else 0,
		"burst_material_id": _burst.process_material.get_instance_id() if _burst != null and _burst.process_material != null else 0,
		"intake_amount": _intake.amount if _intake != null else 0,
		"burst_amount": _burst.amount if _burst != null else 0,
		"intake_parented_to_clip": _intake != null and _intake.get_parent() == _playfield_clip,
		"burst_parented_to_clip": _burst != null and _burst.get_parent() == _playfield_clip,
		"interpolation_off": (
			physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF
			and _intake != null and _intake.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF
			and _burst != null and _burst.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF
		),
		"last_sync_usec": _last_sync_usec,
	}


func _begin_launch() -> void:
	_launch_serial += 1
	_burst_fired = false
	if _intake != null and is_instance_valid(_intake):
		_intake.seed = INTAKE_SEED_BASE + _launch_serial
	if _burst != null and is_instance_valid(_burst):
		_burst.emitting = false
		_burst.seed = BURST_SEED_BASE + _launch_serial


func _build_children() -> void:
	if _children_built:
		return
	prewarm_assets()
	var texture: Texture2D = CloudSource._get_cloud_texture()
	if texture == null or _intake_material == null or _burst_material == null:
		return
	_playfield_clip = Control.new()
	_playfield_clip.name = "NimbusLaunchPlayfieldClip"
	_playfield_clip.position = Vector2.ZERO
	_playfield_clip.size = GAME_SIZE
	# GRT-045: Control.clip_contents 는 Node2D 자식도 rect 로 자른다.
	_playfield_clip.clip_contents = true
	_playfield_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_playfield_clip.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_playfield_clip)

	_intake = GPUParticles2D.new()
	_intake.name = "NimbusLaunchIntake"
	_intake.amount = INTAKE_AMOUNT
	_intake.lifetime = INTAKE_LIFETIME
	_intake.one_shot = false
	_intake.explosiveness = 0.2
	_intake.randomness = 0.6
	_intake.preprocess = 0.08
	_intake.fixed_fps = 60
	_intake.use_fixed_seed = true
	_intake.seed = INTAKE_SEED_BASE
	_intake.local_coords = true
	# 바닥선 안: 발치(-FLOOR_LIFT) 기준 아래로 FLOOR_LIFT 까지만.
	_intake.visibility_rect = Rect2(-90.0, -70.0, 180.0, 70.0 + FLOOR_LIFT_PX)
	_intake.texture = texture
	_intake.process_material = _intake_material
	_intake.emitting = false
	_intake.z_index = 0
	_intake.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_playfield_clip.add_child(_intake)

	_burst = GPUParticles2D.new()
	_burst.name = "NimbusLaunchBurst"
	_burst.amount = BURST_AMOUNT
	_burst.lifetime = BURST_LIFETIME
	_burst.one_shot = true
	_burst.explosiveness = 0.9
	_burst.randomness = 0.85
	_burst.fixed_fps = 60
	_burst.use_fixed_seed = true
	_burst.seed = BURST_SEED_BASE
	_burst.local_coords = true
	_burst.visibility_rect = Rect2(-160.0, -120.0, 320.0, 120.0 + FLOOR_LIFT_PX)
	_burst.texture = texture
	_burst.process_material = _burst_material
	_burst.emitting = false
	_burst.z_index = 1
	_burst.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_playfield_clip.add_child(_burst)
	_children_built = true


# 풍운천선무 swirl 머티리얼을 복제해 안쪽으로 모이는 흡입으로 바꾼다.
static func _build_intake_material() -> ParticleProcessMaterial:
	_material_build_count += 1
	var mat: ParticleProcessMaterial = CloudSource._build_swirl_particle_material(1).duplicate() as ParticleProcessMaterial
	mat.direction = Vector3(0.0, -1.0, 0.0)
	mat.spread = 180.0
	mat.gravity = Vector3.ZERO
	mat.initial_velocity_min = 6.0
	mat.initial_velocity_max = 18.0
	# 음의 radial 가속 = 발치 중심으로 끌려온다(0.25초에 링 반경을 다 지난다).
	mat.radial_accel_min = -2600.0
	mat.radial_accel_max = -1600.0
	mat.tangential_accel_min = 60.0
	mat.tangential_accel_max = 140.0
	mat.damping_min = 0.0
	mat.damping_max = 8.0
	mat.scale_min = 0.07
	mat.scale_max = 0.13
	mat.angle_min = -40.0
	mat.angle_max = 40.0
	mat.color = Color(0.86, 0.94, 1.0, 1.0)
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	mat.emission_ring_axis = Vector3(0.0, 0.0, 1.0)
	mat.emission_ring_radius = INTAKE_RING_RADIUS
	mat.emission_ring_inner_radius = INTAKE_RING_INNER_RADIUS
	mat.emission_ring_height = 0.0
	# 모이는 끝에서 가장 밝다가 구름에 합쳐지며 사라진다.
	if _intake_ramp == null:
		_intake_ramp = _build_ramp([0.0, 0.3, 0.85, 1.0], [0.0, 0.62, 0.85, 0.0])
	mat.color_ramp = _intake_ramp
	return mat


# 풍운천선무 burst 머티리얼을 복제해 위로 터져 처지는 분수형으로 바꾼다.
static func _build_burst_material() -> ParticleProcessMaterial:
	_material_build_count += 1
	var mat: ParticleProcessMaterial = CloudSource._build_burst_particle_material().duplicate() as ParticleProcessMaterial
	mat.direction = Vector3(0.0, -1.0, 0.0)
	mat.spread = 85.0
	# 위로 120~280px/s 부채꼴로 터져 0.3~0.45초에 정점(15~75px), 0.75초쯤 바닥선으로 처진다.
	mat.gravity = Vector3(0.0, 520.0, 0.0)
	mat.initial_velocity_min = 120.0
	mat.initial_velocity_max = 280.0
	mat.angular_velocity_min = -160.0
	mat.angular_velocity_max = 160.0
	# 바깥 radial 가속으로 조각이 옆으로도 벌어져 한 덩이로 뭉치지 않는다.
	mat.radial_accel_min = 60.0
	mat.radial_accel_max = 140.0
	mat.tangential_accel_min = -50.0
	mat.tangential_accel_max = 50.0
	mat.damping_min = 20.0
	mat.damping_max = 50.0
	mat.scale_min = 0.08
	mat.scale_max = 0.17
	mat.angle_min = -75.0
	mat.angle_max = 75.0
	mat.color = Color(0.90, 0.96, 1.0, 1.0)
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mat.emission_sphere_radius = 30.0
	# 잔여(0.5~0.8초)가 읽히도록 60% 수명까지 진하게 유지한 뒤 끝에서 사라진다.
	if _burst_ramp == null:
		_burst_ramp = _build_ramp([0.0, 0.6, 1.0], [0.85, 0.75, 0.0])
	mat.color_ramp = _burst_ramp
	return mat


static func _build_ramp(offsets: Array, alphas: Array) -> GradientTexture1D:
	var gradient := Gradient.new()
	var points := PackedFloat32Array()
	var colors := PackedColorArray()
	for index in range(offsets.size()):
		points.append(float(offsets[index]))
		colors.append(Color(1.0, 1.0, 1.0, float(alphas[index])))
	gradient.offsets = points
	gradient.colors = colors
	var ramp := GradientTexture1D.new()
	ramp.gradient = gradient
	ramp.width = 64
	return ramp


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback

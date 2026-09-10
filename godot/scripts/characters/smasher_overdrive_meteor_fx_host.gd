extends Control

var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)

# Controller-driven, screen-space host for the Byeokryeok Yuseong meteor that
# slams into the ball's REVERSAL point. The skill state owns the clock, the
# impact coordinate, and the approach direction; this host only projects the
# three reused texture pieces and deterministic accent geometry.
#
# The impact sits mid-air near the boss line (y ~180-260), NOT on the floor, so
# the burst is a radial shock with a directional wedge along the ball's new
# heading -- no ground cracks, no flat floor ring, no gravity-dropped debris.

const CORE_TEXTURE_PATH := "res://assets/sprites/skills/plasma_vfx/plasma_backplate.png"
const PARTICLE_TEXTURE_PATH := "res://assets/sprites/skills/plasma_vfx/plasma_particle.png"
const RING_TEXTURE_PATH := "res://assets/sprites/skills/plasma_vfx/plasma_arc.png"

const PIPELINE_WARM_IDLE := 0
const PIPELINE_WARM_SUBMITTED := 1
const PIPELINE_WARM_COMPLETE := 2
const PIPELINE_WARM_RECT_SIZE := Vector2(16.0, 16.0)

const BASE_CORE_DIAMETER := 168.0
const BASE_IMPACT_DIAMETER := 286.0
const BASE_RING_SIZE := Vector2(340.0, 84.0)

# 공유 plasma PNG 는 밝은 코어 둘레에 넓은 중간-회색 본체를 갖고 있다. ADD 로
# 어두운 플레이필드 위에 얹으면 그 본체가 "회색 판 / 대각선 띠"로 읽힌다(지면
# 버전에서도 있었지만 링을 진입면에 수직으로 눕히면서 가시성이 커졌다).
# 공유 PNG 를 전역으로 건드리면 플라즈마 스킬 쪽이 같이 바뀌므로, 이 호스트
# 전용 휘도 게이트 머티리얼로 격리한다 — 밝은 코어/아크만 남기고 흐린 본체는
# 알파까지 같이 떨어뜨린다.
# ⚠️canvas_item fragment 진입 시 COLOR 는 이미 texture(TEXTURE, UV) * modulate 다.
# 여기서 texture() 를 다시 샘플해 곱하면 텍스처가 제곱된다 — 들어온 COLOR 를
# 그대로 게이팅해야 한다. 게이트 임계는 modulate(0.64, 0.90, 1.0 ≈ 휘도 x0.85)가
# 곱해진 뒤의 값 기준이다.
const LUMA_GATE_SHADER := """
shader_type canvas_item;
render_mode blend_add;

uniform float gate_low : hint_range(0.0, 1.0) = 0.30;
uniform float gate_high : hint_range(0.0, 1.0) = 0.72;

void fragment() {
	float luma = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	float gate = smoothstep(gate_low, gate_high, luma);
	COLOR.rgb *= gate;
	COLOR.a *= gate;
}
"""

static var _core_texture: Texture2D = null
static var _particle_texture: Texture2D = null
static var _ring_texture: Texture2D = null

var _state: Dictionary = {}
var _meteor_core: Sprite2D = null
var _impact_burst: Sprite2D = null
var _ground_ring: Sprite2D = null
var _trail_particles: GPUParticles2D = null
var _impact_particles: GPUParticles2D = null
var _additive_material: CanvasItemMaterial = null
var _luma_gate_material: ShaderMaterial = null
var _pipeline_warm_stage := PIPELINE_WARM_IDLE
var _pipeline_warm_frame := -1
var _meteor_local_pos := Vector2.ZERO
var _impact_local_pos := Vector2.ZERO
var _approach_dir := Vector2(0.0, 1.0)
var _break_heading := Vector2(0.0, -1.0)
var _approach_travel := 430.0
var _render_scale := 1.0
var _last_impact_serial := -1


static func prewarm_assets() -> void:
	_get_core_texture()
	_get_particle_texture()
	_get_ring_texture()


func _init() -> void:
	_configure_host()


func _ready() -> void:
	_configure_host()
	_ensure_nodes()
	set_active(false)


func prewarm_node_pipeline() -> void:
	_ensure_nodes()
	set_active(false)


# ⚠️노드와 ShaderMaterial 을 만드는 것만으로는 캔버스 파이프라인이 컴파일되지
# 않는다 — 2D 노드가 **처음 그려질 때** 컴파일된다. 휘도 게이트 셰이더를 첫
# 시전에 처음 그리면 그 프레임에 컴파일 비용이 얹히므로 로딩 중에 미리 한 번
# 제출한다. ⚠️화면 밖(-4096 등)에 두면 캔버스 렌더 컬링에 걸려 draw 자체가
# 나가지 않으므로 반드시 **실제 보이는 영역**이어야 한다 — 알파 1/255, 한 변
# 16px 안에서 사실상 비가시로 처리한다.
func begin_pipeline_warm_draw() -> void:
	if _pipeline_warm_stage != PIPELINE_WARM_IDLE:
		return
	_ensure_nodes()
	if not is_inside_tree():
		return
	position = Vector2.ZERO
	size = PIPELINE_WARM_RECT_SIZE
	scale = Vector2.ONE
	visible = true
	for sprite in [_meteor_core, _impact_burst, _ground_ring]:
		if sprite == null:
			continue
		sprite.visible = true
		sprite.position = PIPELINE_WARM_RECT_SIZE * 0.5
		sprite.scale = Vector2(0.04, 0.04)
		sprite.modulate = Color(1.0, 1.0, 1.0, 1.0 / 255.0)
	queue_redraw()
	_pipeline_warm_frame = Engine.get_frames_drawn()
	_pipeline_warm_stage = PIPELINE_WARM_SUBMITTED


# 제출한 프레임이 **실제로 그려진 뒤에만** 완료로 본다. 프리웜 step 은 이 값이
# true 가 될 때까지 false 를 반환해 "로딩이 끝나기 전에 컴파일 완료" 계약을 만든다.
func poll_pipeline_warm() -> bool:
	if _pipeline_warm_stage == PIPELINE_WARM_COMPLETE:
		return true
	if _pipeline_warm_stage == PIPELINE_WARM_IDLE:
		return false
	if Engine.get_frames_drawn() <= _pipeline_warm_frame:
		return false
	_pipeline_warm_stage = PIPELINE_WARM_COMPLETE
	set_active(false)
	return true


func is_pipeline_warm_complete() -> bool:
	return _pipeline_warm_stage == PIPELINE_WARM_COMPLETE


func sync_state(next_state: Dictionary, active: bool) -> void:
	_state = next_state.duplicate(true)
	_ensure_nodes()
	if not active or not _can_draw_state(_state):
		set_active(false)
		return
	_apply_layout()
	_apply_phase()
	visible = true
	queue_redraw()


func set_active(active: bool) -> void:
	visible = active
	set_process(false)
	if _meteor_core != null:
		_meteor_core.visible = false
	if _impact_burst != null:
		_impact_burst.visible = false
	if _ground_ring != null:
		_ground_ring.visible = false
	if _trail_particles != null:
		_trail_particles.emitting = false
	if _impact_particles != null and not active:
		_impact_particles.emitting = false
	if not active:
		_last_impact_serial = -1
		queue_redraw()


func tear_down(free_self: bool = false) -> void:
	set_active(false)
	if free_self:
		queue_free()


func get_debug_status() -> Dictionary:
	return {
		"active": visible,
		"processing": is_processing(),
		"phase": str(_state.get("phase", "")),
		"meteor_local_pos": _meteor_local_pos,
		"impact_local_pos": _impact_local_pos,
		"meteor_visible": _meteor_core != null and _meteor_core.visible,
		"impact_visible": _impact_burst != null and _impact_burst.visible,
		"ring_visible": _ground_ring != null and _ground_ring.visible,
		"trail_emitting": _trail_particles != null and _trail_particles.emitting,
		"burst_luma_gated": _impact_burst != null and _impact_burst.material is ShaderMaterial,
		"ring_luma_gated": _ground_ring != null and _ground_ring.material is ShaderMaterial,
		"core_luma_gated": _meteor_core != null and _meteor_core.material is ShaderMaterial,
		"impact_emitting": _impact_particles != null and _impact_particles.emitting,
		"clip_position": position,
		"clip_size": size,
	}


func _draw() -> void:
	if not visible:
		return
	var phase: String = str(_state.get("phase", "descent"))
	var phase_progress: float = clampf(float(_state.get("phase_progress", 0.0)), 0.0, 1.0)
	if phase == "descent":
		_draw_descent_trail(phase_progress)
	else:
		# 기하 성장은 단계 경계에서 리셋되지 않는 burst_progress 로, 페이드/플래시만
		# 단계 로컬 phase_progress 로 굴린다.
		_draw_air_burst(
			phase,
			phase_progress,
			clampf(float(_state.get("burst_progress", phase_progress)), 0.0, 1.0)
		)


func _draw_descent_trail(progress: float) -> void:
	var tail_length: float = (170.0 + 70.0 * progress) * _render_scale
	var fall_direction: Vector2 = _approach_dir
	var tail_start: Vector2 = _meteor_local_pos - fall_direction * tail_length
	var trail_normal := Vector2(-fall_direction.y, fall_direction.x)
	draw_colored_polygon(
		PackedVector2Array([
			tail_start - trail_normal * 3.0 * _render_scale,
			tail_start + trail_normal * 3.0 * _render_scale,
			_meteor_local_pos + trail_normal * 28.0 * _render_scale,
			_meteor_local_pos - trail_normal * 28.0 * _render_scale,
		]),
		Color(0.12, 0.42, 1.0, 0.18)
	)
	draw_colored_polygon(
		PackedVector2Array([
			tail_start - trail_normal * 1.5 * _render_scale,
			tail_start + trail_normal * 1.5 * _render_scale,
			_meteor_local_pos + trail_normal * 12.0 * _render_scale,
			_meteor_local_pos - trail_normal * 12.0 * _render_scale,
		]),
		Color(0.28, 0.82, 1.0, 0.48)
	)
	draw_line(tail_start, _meteor_local_pos, Color(0.88, 0.98, 1.0, 0.96), 4.0 * _render_scale, true)
	for branch_index in range(4):
		var branch_ratio: float = 0.22 + float(branch_index) * 0.17
		var branch_root: Vector2 = tail_start.lerp(_meteor_local_pos, branch_ratio)
		var side: float = -1.0 if branch_index % 2 == 0 else 1.0
		var points := PackedVector2Array([
			branch_root,
			branch_root + (
				trail_normal * side * (22.0 + float(branch_index) * 5.0)
				+ fall_direction * 17.0
			) * _render_scale,
			branch_root + (
				trail_normal * side * (38.0 + float(branch_index) * 7.0)
				+ fall_direction * 43.0
			) * _render_scale,
		])
		draw_polyline(points, Color(0.56, 0.91, 1.0, 0.48), maxf(1.0, 1.8 * _render_scale), true)


func _draw_air_burst(phase: String, progress: float, burst_progress: float) -> void:
	var linger: bool = phase == "linger"
	# 페이드도 단계 경계에서 리셋되지 않는 축으로. flash 만 impact 로컬 순간광이다.
	var fade: float = 1.0 - burst_progress
	var flash: float = 1.0 - clampf(progress * 2.8, 0.0, 1.0) if not linger else 0.0
	draw_circle(_impact_local_pos, (42.0 + flash * 48.0) * _render_scale, Color(0.82, 0.96, 1.0, flash * 0.62))
	# 타점이 공중이므로 지면 균열이 아니라 사방으로 뻗는 방전 갈래로 파열한다.
	var spread: float = 0.72 + burst_progress * 0.55
	for arc_index in range(10):
		var base_angle: float = TAU * float(arc_index) / 10.0
		var lane: float = float(arc_index % 4)
		var reach: float = (58.0 + lane * 24.0) * spread * _render_scale
		var arc_dir := Vector2(cos(base_angle), sin(base_angle))
		var arc_normal := Vector2(-arc_dir.y, arc_dir.x)
		var kink: float = (1.0 if arc_index % 2 == 0 else -1.0) * (7.0 + lane * 3.0) * _render_scale
		var points := PackedVector2Array([
			_impact_local_pos + arc_dir * reach * 0.18,
			_impact_local_pos + arc_dir * reach * 0.52 + arc_normal * kink,
			_impact_local_pos + arc_dir * reach * 0.78 - arc_normal * kink * 0.6,
			_impact_local_pos + arc_dir * reach,
		])
		draw_polyline(points, Color(0.52, 0.88, 1.0, fade * (0.44 - lane * 0.055)), maxf(1.0, 2.0 * _render_scale), true)
	_draw_break_wedge(fade, burst_progress)


# 공이 실제로 튕겨 나가는 방향으로 뻗는 쐐기. "유성이 때려서 저쪽으로 꺾었다"를
# 읽히게 하는 지향성 단서다. 볼록 사다리꼴이라 삼각분할이 항상 성립한다
# (half_width > 0, reach > 0).
func _draw_break_wedge(fade: float, progress: float) -> void:
	if _break_heading.length_squared() <= 0.0001:
		return
	var dir: Vector2 = _break_heading.normalized()
	var normal := Vector2(-dir.y, dir.x)
	var reach: float = (96.0 + 118.0 * progress) * _render_scale
	var half_width: float = 30.0 * _render_scale * (1.0 - progress * 0.45)
	draw_colored_polygon(
		PackedVector2Array([
			_impact_local_pos - normal * half_width,
			_impact_local_pos + normal * half_width,
			_impact_local_pos + dir * reach + normal * half_width * 0.22,
			_impact_local_pos + dir * reach - normal * half_width * 0.22,
		]),
		Color(0.72, 0.95, 1.0, fade * 0.34 * (1.0 - progress * 0.5))
	)


func _apply_layout() -> void:
	position = _vector2(_state.get("clip_position", Vector2.ZERO), Vector2.ZERO)
	size = _vector2(_state.get("clip_size", Vector2(760.0, 750.0)), Vector2(760.0, 750.0))
	scale = Vector2.ONE
	_render_scale = maxf(0.001, float(_state.get("render_scale", 1.0)))
	var impact_screen: Vector2 = _vector2(_state.get("impact_screen_pos", position), position)
	_impact_local_pos = impact_screen - position
	var approach: Vector2 = _vector2(_state.get("approach_dir", _approach_dir), _approach_dir)
	_approach_dir = approach.normalized() if approach.length_squared() > 0.0001 else Vector2(0.0, 1.0)
	var heading: Vector2 = _vector2(_state.get("break_heading", _break_heading), _break_heading)
	_break_heading = heading.normalized() if heading.length_squared() > 0.0001 else Vector2(0.0, -1.0)
	_approach_travel = maxf(1.0, float(_state.get("approach_travel", _approach_travel)))


func _apply_phase() -> void:
	var phase: String = str(_state.get("phase", "descent"))
	var phase_progress: float = clampf(float(_state.get("phase_progress", 0.0)), 0.0, 1.0)
	var serial: int = int(_state.get("serial", 0))
	var descent: bool = phase == "descent"
	var impact: bool = phase == "impact"
	var linger: bool = phase == "linger"
	var eased_fall: float = 1.0 - pow(1.0 - phase_progress, 3.0)
	# 타점이 공중이라 수직 낙하로는 보이는 활주로가 200px 남짓뿐이다. 꺾임 반대편
	# 상공에서 사선으로 들어와 활주로를 늘리고 진행 방향을 읽히게 한다.
	var start_pos: Vector2 = _impact_local_pos - _approach_dir * _approach_travel * _render_scale
	var end_pos := _impact_local_pos
	_meteor_local_pos = start_pos.lerp(end_pos, eased_fall) if descent else end_pos

	_meteor_core.visible = descent
	_meteor_core.position = _meteor_local_pos
	_set_sprite_size(_meteor_core, Vector2.ONE * BASE_CORE_DIAMETER * _render_scale * (0.86 + phase_progress * 0.16))
	_meteor_core.modulate = Color(0.72, 0.94, 1.0, 0.92)

	_trail_particles.position = _meteor_local_pos
	_trail_particles.emitting = descent
	_apply_trail_particle_direction()

	# ⚠️크기 곡선의 소스는 phase_progress 가 아니라 burst_progress 다.
	# phase_progress 는 단계마다 0으로 리셋되므로 impact 끝(1.27)에서 linger
	# 시작(0.72)으로 한 프레임에 수축하는 팝이 난다. burst_progress 는 impact +
	# linger 를 가로지르는 단조 진행도라 경계에서 C0 연속이다.
	var burst_progress: float = clampf(float(_state.get("burst_progress", phase_progress)), 0.0, 1.0)
	# 알파도 같은 이유로 단계 로컬 값을 쓰면 안 된다: 단계별 상수(0.88 -> 0.54 /
	# 0.88 -> 0.50)가 경계에서 한 프레임에 떨어져 크기 팝을 없애도 페이드 팝이 남는다.
	var burst_fade: float = 1.0 - burst_progress
	_impact_burst.visible = impact or linger
	_impact_burst.position = _impact_local_pos
	_set_sprite_size(
		_impact_burst,
		Vector2.ONE * BASE_IMPACT_DIAMETER * _render_scale * (0.72 + burst_progress * 0.95)
	)
	_impact_burst.modulate = Color(0.64, 0.90, 1.0, burst_fade * 0.88)

	# 바닥에 누운 지면 링이 아니라 진입 방향에 수직인 충격면. 타점이 공중이므로
	# 아래로 밀어 앉히던 +12px 접지 오프셋도 없앤다.
	_ground_ring.visible = impact or linger
	_ground_ring.position = _impact_local_pos
	_ground_ring.rotation = _approach_dir.angle() + PI * 0.5
	_set_sprite_size(
		_ground_ring,
		BASE_RING_SIZE * _render_scale * (0.58 + burst_progress * 1.10)
	)
	_ground_ring.modulate = Color(0.62, 0.92, 1.0, burst_fade * 0.88)

	_impact_particles.position = _impact_local_pos
	if not descent and serial != _last_impact_serial:
		_last_impact_serial = serial
		_apply_impact_particle_direction()
		_impact_particles.restart()
		_impact_particles.emitting = true


func _apply_trail_particle_direction() -> void:
	var material: ParticleProcessMaterial = _trail_particles.process_material as ParticleProcessMaterial
	if material == null:
		return
	var back := Vector3(-_approach_dir.x, -_approach_dir.y, 0.0)
	material.direction = back
	material.gravity = back * 34.0


# 공중 파열이라 파편이 아래로 떨어지지 않는다. 공이 튕겨 나가는 쪽으로 살짝
# 치우친 방사형 스파크로 뿌린다.
func _apply_impact_particle_direction() -> void:
	var material: ParticleProcessMaterial = _impact_particles.process_material as ParticleProcessMaterial
	if material == null:
		return
	material.direction = Vector3(_break_heading.x, _break_heading.y, 0.0)


func _can_draw_state(candidate: Dictionary) -> bool:
	return (
		bool(candidate.get("active", false))
		and candidate.get("impact_screen_pos", null) is Vector2
		and candidate.get("clip_position", null) is Vector2
		and candidate.get("clip_size", null) is Vector2
		and _vector2(candidate.get("clip_size", Vector2.ZERO), Vector2.ZERO).x > 0.0
		and _vector2(candidate.get("clip_size", Vector2.ZERO), Vector2.ZERO).y > 0.0
	)


func _configure_host() -> void:
	z_as_relative = false
	z_index = 18
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 이 호스트는 이산 재배치형 정지 오버레이다. 전역 물리 보간이 켜진 환경에서는
	# 새 타점으로 옮길 때 물리 틱이 따라잡을 때까지 이전 위치에서 미끄러져 그려진다.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_process(false)


func _ensure_nodes() -> void:
	if _meteor_core != null and is_instance_valid(_meteor_core):
		return
	prewarm_assets()
	_additive_material = CanvasItemMaterial.new()
	_additive_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_luma_gate_material = _build_luma_gate_material()

	_meteor_core = _make_sprite("MeteorCore", _get_core_texture())
	_impact_burst = _make_sprite("ImpactBurst", _get_core_texture())
	_ground_ring = _make_sprite("GroundRing", _get_ring_texture())
	# 강하 코어는 항상 움직이는 작은 점광이라 회색 본체가 문제되지 않는다.
	# 정지한 채 커지는 폭발/충격링만 게이트를 태운다.
	_impact_burst.material = _luma_gate_material
	_ground_ring.material = _luma_gate_material

	_trail_particles = GPUParticles2D.new()
	_trail_particles.name = "MeteorTrailParticles"
	_trail_particles.amount = 28
	_trail_particles.lifetime = 0.34
	_trail_particles.one_shot = false
	_trail_particles.explosiveness = 0.0
	_trail_particles.randomness = 0.72
	_trail_particles.fixed_fps = 60
	_trail_particles.local_coords = false
	# 사선 진입이라 꼬리가 좌우로 최대 ~310px 까지 뻗는다(진입 430 x 측면 0.72).
	_trail_particles.visibility_rect = Rect2(-420.0, -620.0, 840.0, 760.0)
	_trail_particles.texture = _get_particle_texture()
	_trail_particles.material = _additive_material
	_trail_particles.process_material = _build_trail_particle_material()
	add_child(_trail_particles)

	_impact_particles = GPUParticles2D.new()
	_impact_particles.name = "MeteorImpactParticles"
	_impact_particles.amount = 46
	_impact_particles.lifetime = 0.56
	_impact_particles.one_shot = true
	_impact_particles.explosiveness = 0.94
	_impact_particles.randomness = 0.86
	_impact_particles.fixed_fps = 60
	_impact_particles.local_coords = true
	# 방사형 파열은 위아래가 대칭이다(지면 파편처럼 아래로만 쏟아지지 않는다).
	_impact_particles.visibility_rect = Rect2(-300.0, -300.0, 600.0, 600.0)
	_impact_particles.texture = _get_particle_texture()
	_impact_particles.material = _additive_material
	_impact_particles.process_material = _build_impact_particle_material()
	add_child(_impact_particles)


func _make_sprite(node_name: String, texture: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.texture = texture
	sprite.centered = true
	sprite.material = _additive_material
	sprite.visible = false
	add_child(sprite)
	return sprite


func _set_sprite_size(sprite: Sprite2D, target_size: Vector2) -> void:
	if sprite == null or sprite.texture == null:
		return
	var texture_size := Vector2(sprite.texture.get_size())
	sprite.scale = Vector2(
		target_size.x / maxf(1.0, texture_size.x),
		target_size.y / maxf(1.0, texture_size.y)
	)


static func _build_luma_gate_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = LUMA_GATE_SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


static func _build_trail_particle_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.direction = Vector3(-0.18, -1.0, 0.0)
	material.spread = 18.0
	material.gravity = Vector3(0.0, -34.0, 0.0)
	material.initial_velocity_min = 54.0
	material.initial_velocity_max = 128.0
	material.damping_min = 20.0
	material.damping_max = 52.0
	material.scale_min = 0.018
	material.scale_max = 0.060
	material.color = Color(0.56, 0.90, 1.0, 0.72)
	return material


static func _build_impact_particle_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.direction = Vector3(0.0, -1.0, 0.0)
	# 공중 파열: 넓은 방사 + 중력은 잔여 낙하감만 남긴다(지면 파편 260 -> 34).
	material.spread = 150.0
	material.gravity = Vector3(0.0, 34.0, 0.0)
	material.initial_velocity_min = 118.0
	material.initial_velocity_max = 310.0
	material.damping_min = 22.0
	material.damping_max = 68.0
	material.scale_min = 0.018
	material.scale_max = 0.072
	material.color = Color(0.72, 0.94, 1.0, 0.90)
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	material.emission_sphere_radius = 28.0
	return material


static func _get_core_texture() -> Texture2D:
	if _core_texture == null:
		_core_texture = _load_texture(CORE_TEXTURE_PATH)
	return _core_texture


static func _get_particle_texture() -> Texture2D:
	if _particle_texture == null:
		_particle_texture = _load_texture(PARTICLE_TEXTURE_PATH)
	return _particle_texture


static func _get_ring_texture() -> Texture2D:
	if _ring_texture == null:
		_ring_texture = _load_texture(RING_TEXTURE_PATH)
	return _ring_texture


static func _load_texture(path: String) -> Texture2D:
	var resource: Resource = ResourceLoader.load(path, "Texture2D")
	return resource as Texture2D


func _vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback

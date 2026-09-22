extends Node2D

var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)
# 열화병 한 개의 fire zone 전용 모듈러 VFX 호스트.
#
# 화조뢰(코만도)는 이 지대를 그대로 스폰하고, 용염토식(파루키라스)은 자기
# 지대를 같은 스키마로 변환해 별도 풀의 이 호스트로 그린다. 즉 여기가 게임의
# "화염 장판" 단 하나의 그림이다.
#
# 2026-09-22 리디자인. 종전 6겹은 다섯이 blend_add 였고 1층 모래 바닥처럼 밝은
# 지면 위에서는 더할 빛이 없어 지대가 옅은 분홍 얼룩으로 사라졌다(실창 실측:
# 0.5초 시점 강한 화염 픽셀이 판정 면적의 4%, 반생 시점 0.2%). 밝은 바닥에서
# 읽히려면 어두운 몸(그을음·연기)과 색면이 있는 불꽃(MIX)이 있어야 한다.
#
# 레이어 구성 (아래 → 위):
#   1) Scorch       : 그을린 땅. 노이즈 가장자리의 어두운 타원(MIX). 밝은 바닥 위
#                     대비의 뼈대이며 꺼질 때 가장 늦게 사라진다.
#   2) Ember Bed    : 지면에 깔린 잔불 빛(ADD, heat_texture + `hongryun_inferno_charge`).
#                     어두운 스테이지에서 바닥을 비추는 광원.
#   3) Flame Body   : 불꽃 본체. `fire_zone_flame.gdshader` 가 바닥 타원 앞쪽 반원
#                     위에 혀가 솟는 불기둥을 3단 색면(적갈→주황→담황)으로 그린다(MIX).
#   4) Smoke        : GPUParticles2D. 혀 끝에서 회갈색 연기 뭉치가 커지며 흩어진다(MIX).
#   5) Embers       : GPUParticles2D. 위로 떠오르는 불티(ADD).
#   6) Burst Flash  : 착탄 첫 프레임 one-shot 플래시(ADD, `hongryun_inferno_burst`).
#   7) Burst Sparks : 착탄 순간 사방으로 튀는 불티 one-shot(ADD, restart 방식).
#
# 포락: life_ratio 가 LIFE_FULL_UNTIL 아래로 내려갈 때까지는 전력으로 타고, 그
# 뒤 기둥이 내려앉고 연기·잔불이 잦아들며, 그을음이 마지막에 옅어진다.
#
# 멀티-zone 지원: 이 호스트는 단일 zone만 담당. throw_renderer가 zone마다
# 호스트를 하나씩 할당하는 풀을 관리한다. zone이 끝나면 `set_active(false)`
# 한 번이면 모든 자식 sprite/particles가 visible=false + emitting=false로
# 내려가서 leak 없음 (inferno_burst_fx_host의 single-cleanup 패턴 차용).
#
# 좌표: zone_pos 는 renderer 가 game_offset + (zone + shake) * render_scale 로
# 만든 스크린 좌표. 호스트가 그 자리에 서고 scale = render_scale 이라 자식은
# 게임 단위로 배치한다. playfield_clip_rect(스크린 px)가 오면 Control 시저로
# 플레이필드 밖(상단 HUD 띠·기둥 크롬)으로 새는 불꽃을 자른다(GRT-045).

const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const WritheEmber := preload("res://scripts/effects/writhe_ember_material.gd")
const InfernoChargeFxHost := preload("res://scripts/stages/stage5/stage5_hongryun_inferno_charge_fx_host.gd")
const FlameShader := preload("res://shaders/fire_zone_flame.gdshader")

const FLAME_PRESET_DEFAULT := "fire_zone_default"
# fire_zone_flame.gdshader 프리셋 표. 색은 아트 디렉션의 Warm Lantern Orange
# 계열로, 형광 없이 적갈 → 주황 → 담황 세 색면만 쓴다.
const FLAME_PRESETS := {
	FLAME_PRESET_DEFAULT: {
		"column_scale": 1.20,
		"column_edge_pow": 0.55,
		"ceiling_start": 0.80,
		"ceiling_end": 0.98,
		"rise_speed": 1.15,
		"noise_scale": Vector2(7.0, 1.6),
		"detail_mix": 0.15,
		"fuel_contrast": 2.4,
		"fuel_bias": 0.08,
		"fuel_gain": 1.0,
		"tongue_pow": 1.25,
		"base_boost": 0.06,
		"base_wobble": 0.025,
		"root_fade": 0.30,
		"edge_softness": 0.08,
		"mid_threshold": 0.22,
		"core_threshold": 0.64,
		"outer_color": Color(0.86, 0.27, 0.08, 1.0),
		"mid_color": Color(1.00, 0.62, 0.16, 1.0),
		"core_color": Color(1.00, 0.88, 0.48, 1.0),
		"body_alpha": 0.85,
		"flicker_speed": 6.0,
		"flicker_depth": 0.16,
		"sway_amp": 0.05,
		"sway_speed": 1.7,
	},
}

const SCORCH_TEXTURE_SIZE := 192
const SMOKE_PUFF_TEXTURE_SIZE := 64
const FLAME_QUAD_TEXTURE_SIZE := 8
const FLOOR_TEXTURE_BASE_SIZE := 192.0
const BURST_TEXTURE_BASE_SIZE := 192.0
const BURST_FADE_IN_SEC := 0.08
const BURST_HOLD_SEC := 0.10
const BURST_FADE_OUT_SEC := 0.42
const EMBER_PARTICLE_AMOUNT := 28
const SMOKE_PARTICLE_AMOUNT := 14
const BURST_SPARK_AMOUNT := 22
const PARTICLE_FIXED_FPS := 30
const PARTICLE_QUALITY_GATE := 0.55
# life_ratio 가 이 값 아래로 내려가야 불이 잦아들기 시작한다.
const LIFE_FULL_UNTIL := 0.35
# 불꽃·연기·잔불이 완전히 꺼지는 꼬리 구간(life_ratio).
const LIFE_TAIL_FADE := 0.08
# 그을음은 불보다 늦게, 이 구간에서 옅어진다.
const SCORCH_TAIL_FADE := 0.14
# 불기둥이 지면 타원 중심에서 위로 솟는 높이. 지대 높이 배수로 두되 zone 의
# 게임 y 로 자른다. 열화병 지대는 늘 보스 열(y=45)에 놓여 필드 위 가장자리까지
# 15 단위밖에 없으므로, 위 담장 아랫면(필드 y<0, 상단 여백 띠)까지
# FLAME_TOP_OVERSHOOT 만큼 넘어가게 허용하고 클립도 그만큼 위로 넓힌다. 그
# 이상은 상단 HUD 띠라 자른다.
const FLAME_RISE_RATIO := 1.55
const FLAME_RISE_MIN_RATIO := 0.60
const FLAME_TOP_OVERSHOOT := 28.0
const FLAME_WIDTH_RATIO := 1.06
const SCORCH_WIDTH_RATIO := 1.25
const SCORCH_HEIGHT_RATIO := 1.35
const SCORCH_ALPHA := 0.80
const SCORCH_FADE_IN_FRAMES := 6.0

var elapsed_sec := 0.0

var _state: Dictionary = {}
var _playfield_clip: Control = null
var _layers: Node2D = null
var _scorch_sprite: Sprite2D = null
var _floor_sprite: Sprite2D = null
var _floor_material: ShaderMaterial = null
var _flame_sprite: Sprite2D = null
var _flame_material: ShaderMaterial = null
var _smoke_particles: GPUParticles2D = null
var _ember_particles: GPUParticles2D = null
var _burst_sprite: Sprite2D = null
var _burst_material: ShaderMaterial = null
var _burst_sparks: GPUParticles2D = null
var _additive_material: CanvasItemMaterial = null
var _burst_tween: Tween = null
var _burst_intensity := 0.0

static var _prewarmed := false
static var _scorch_texture: ImageTexture = null
static var _smoke_puff_texture: ImageTexture = null
static var _flame_quad_texture: ImageTexture = null
static var _smoke_scale_curve: CurveTexture = null
static var _smoke_color_ramp: GradientTexture1D = null
static var _ember_color_ramp: GradientTexture1D = null
static var _spark_color_ramp: GradientTexture1D = null


static func prewarm_assets() -> void:
	if _prewarmed:
		return
	ImpactFlareTextureCache.prewarm()
	WritheEmber.prewarm()
	InfernoChargeFxHost.prewarm_assets()
	_get_scorch_texture()
	_get_smoke_puff_texture()
	_get_flame_quad_texture()
	_get_smoke_scale_curve()
	_get_smoke_color_ramp()
	_get_ember_color_ramp()
	_get_spark_color_ramp()
	_prewarmed = true


static func build_pipeline_status() -> Dictionary:
	prewarm_assets()
	return {
		"molotov_fx_host_shader_floor_ready":
			WritheEmber.has_preset("hongryun_inferno_charge"),
		"molotov_fx_host_shader_flame_ready":
			FlameShader != null and FLAME_PRESETS.has(FLAME_PRESET_DEFAULT),
		"molotov_fx_host_shader_burst_ready":
			WritheEmber.has_preset("hongryun_inferno_burst"),
		"molotov_fx_host_scorch_ready": _scorch_texture != null,
		"molotov_fx_host_smoke_ready":
			_smoke_puff_texture != null and _smoke_scale_curve != null and _smoke_color_ramp != null,
		"molotov_fx_host_particle_amount": EMBER_PARTICLE_AMOUNT,
		"molotov_fx_host_smoke_particle_amount": SMOKE_PARTICLE_AMOUNT,
		"molotov_fx_host_burst_spark_amount": BURST_SPARK_AMOUNT,
		"molotov_fx_host_layers": 7,
	}


static func get_flame_shader() -> Shader:
	return FlameShader


static func has_flame_preset(preset_name: String) -> bool:
	return FLAME_PRESETS.has(preset_name)


static func apply_flame_preset(mat: ShaderMaterial, preset_name: String) -> void:
	if mat == null:
		return
	if not FLAME_PRESETS.has(preset_name):
		push_warning("MolotovFxHost: unknown flame preset '%s'" % preset_name)
		return
	var preset: Dictionary = FLAME_PRESETS[preset_name]
	for key in preset:
		mat.set_shader_parameter(key, preset[key])


static func build_flame_material(preset_name: String = FLAME_PRESET_DEFAULT) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FlameShader
	apply_flame_preset(mat, preset_name)
	return mat


static func is_flame_material(mat: ShaderMaterial) -> bool:
	return mat != null and mat.shader == FlameShader


func _ready() -> void:
	z_as_relative = false
	z_index = 8
	# 이산 재배치형 호스트: 전역 물리 보간이 스폰 프레임 글라이드를 만든다(GRT-039).
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_additive_material = _make_additive_material()
	_build_children()
	set_active(visible and not _state.is_empty())


func sync_state(next_state: Dictionary, active: bool) -> void:
	if _flame_sprite == null:
		_build_children()
	_state = next_state.duplicate(false)
	set_active(active and can_handle_state(_state))
	if not visible:
		return
	elapsed_sec = float(Time.get_ticks_msec()) / 1000.0
	_apply_state()
	queue_redraw()


func can_handle_state(next_state: Dictionary) -> bool:
	return float(next_state.get("life_ratio", 0.0)) > 0.0


func set_active(active: bool) -> void:
	visible = active
	set_process(false)
	if not active:
		_kill_burst_tween()
		_burst_intensity = 0.0
		if _scorch_sprite != null:
			_scorch_sprite.visible = false
		if _floor_sprite != null:
			_floor_sprite.visible = false
		if _flame_sprite != null:
			_flame_sprite.visible = false
		if _burst_sprite != null:
			_burst_sprite.visible = false
		if _smoke_particles != null:
			_smoke_particles.emitting = false
		if _ember_particles != null:
			_ember_particles.emitting = false
		if _burst_sparks != null:
			_burst_sparks.emitting = false
		return


# 착탄 첫 프레임에 한 번 호출. 0.08초 fade-in → 0.10초 hold → 0.42초 fade-out.
# 이미 burst가 진행 중이면 즉시 끝내고 새로 시작 (state leak 차단). 플래시와
# 함께 불티 one-shot 을 restart 하고, _apply_state 가 _burst_intensity 를 읽어
# 불기둥을 잠깐 더 높고 밝게 세운다(착탄 "훅" 하는 점화).
func trigger_explosion_burst() -> void:
	if _burst_sprite == null:
		_build_children()
	_kill_burst_tween()
	_burst_intensity = 0.0
	if _burst_sprite != null:
		_burst_sprite.visible = true
	if _burst_sparks != null and _is_particle_quality_ok():
		_burst_sparks.restart()
		_burst_sparks.emitting = true
	_burst_tween = create_tween()
	_burst_tween.tween_method(_apply_burst_intensity, 0.0, 1.0, BURST_FADE_IN_SEC).set_ease(Tween.EASE_OUT)
	_burst_tween.tween_interval(BURST_HOLD_SEC)
	_burst_tween.tween_method(_apply_burst_intensity, 1.0, 0.0, BURST_FADE_OUT_SEC).set_ease(Tween.EASE_IN)
	_burst_tween.tween_callback(_finish_burst)


func tear_down(free_self: bool = false) -> void:
	set_active(false)
	if free_self:
		queue_free()


func get_debug_status() -> Dictionary:
	return {
		"active": visible,
		"life_ratio": float(_state.get("life_ratio", 0.0)),
		"burst_intensity": _burst_intensity,
		"floor_shader_ready":
			_floor_material != null and WritheEmber.is_material_using_shader(_floor_material),
		"flame_shader_ready": is_flame_material(_flame_material),
		"burst_shader_ready":
			_burst_material != null and WritheEmber.is_material_using_shader(_burst_material),
		"scorch_visible": _scorch_sprite != null and _scorch_sprite.visible,
		"flame_visible": _flame_sprite != null and _flame_sprite.visible,
		"ember_emitting": _ember_particles != null and _ember_particles.emitting,
		"smoke_emitting": _smoke_particles != null and _smoke_particles.emitting,
		"burst_sparks_emitting": _burst_sparks != null and _burst_sparks.emitting,
		"clip_enabled": _playfield_clip != null and _playfield_clip.clip_contents,
		"flame_rise": _resolve_flame_rise(),
	}


func get_flame_material_for_tests() -> ShaderMaterial:
	return _flame_material


func _is_particle_quality_ok() -> bool:
	return clamp(float(_state.get("quality_scale", 1.0)), 0.0, 1.0) >= PARTICLE_QUALITY_GATE


# 불기둥이 지면 타원 중심에서 위로 솟는 높이(게임 단위). zone 의 게임 y 가
# 오면 플레이필드 위 가장자리를 넘지 않게 자른다. 열화병 지대는 늘 보스 열
# (y=45)에 놓이므로 실전에서는 이 클램프가 항상 걸린다.
func _resolve_flame_rise() -> float:
	var height: float = max(10.0, float(_state.get("height", 60.0)))
	var rise: float = height * FLAME_RISE_RATIO
	var zone_game: Variant = _state.get("zone_game_pos", null)
	if zone_game is Vector2:
		rise = clamp((zone_game as Vector2).y + FLAME_TOP_OVERSHOOT, height * FLAME_RISE_MIN_RATIO, rise)
	return rise


func _apply_state() -> void:
	# zone_pos는 throw_renderer가 game_offset + (zone_center + shake) * render_scale로
	# 계산해 넘긴 screen-space 좌표. host 자신을 그 위치에 두고, 자식
	# sprite/particle은 게임 단위로 두어 host.scale = render_scale가
	# 크기까지 일치시키게 한다 (stage5_hongryun_inferno_burst_fx_host 패턴).
	var zone_pos: Vector2 = _as_vector2(_state.get("zone_pos", Vector2(380.0, 15.0)), Vector2(380.0, 15.0))
	var render_scale: float = max(0.01, float(_state.get("render_scale", 1.0)))
	position = zone_pos
	scale = Vector2(render_scale, render_scale)
	_apply_playfield_clip()

	var width: float = max(20.0, float(_state.get("width", 150.0)))
	var height: float = max(10.0, float(_state.get("height", 60.0)))
	var life_ratio: float = clamp(float(_state.get("life_ratio", 1.0)), 0.0, 1.0)
	var age_frames: float = max(0.0, float(_state.get("age_frames", 0.0)))
	var quality_scale: float = clamp(float(_state.get("quality_scale", 1.0)), 0.0, 1.0)
	var particles_ok: bool = quality_scale >= PARTICLE_QUALITY_GATE

	# 포락. LIFE_FULL_UNTIL 까지 전력, 그 뒤 스무스하게 잦아든다. 꼬리 구간에서
	# 불·연기·잔불이 꺼지고 그을음은 조금 더 남는다.
	var env: float = smoothstep(0.0, LIFE_FULL_UNTIL, life_ratio)
	var tail: float = smoothstep(0.0, LIFE_TAIL_FADE, life_ratio)
	var scorch_tail: float = smoothstep(0.0, SCORCH_TAIL_FADE, life_ratio)
	var ignite: float = _burst_intensity
	var breath: float = 0.94 + 0.06 * sin(elapsed_sec * 1.9)

	# Layer 1 — Scorch (MIX). 착탄 직후 몇 프레임에 걸쳐 나타나고 가장 늦게 사라진다.
	if _scorch_sprite != null:
		_scorch_sprite.position = Vector2(0.0, height * 0.06)
		_scorch_sprite.scale = Vector2(
			width * SCORCH_WIDTH_RATIO / float(SCORCH_TEXTURE_SIZE),
			height * SCORCH_HEIGHT_RATIO / float(SCORCH_TEXTURE_SIZE)
		)
		var fade_in: float = clamp(age_frames / SCORCH_FADE_IN_FRAMES, 0.0, 1.0)
		_scorch_sprite.modulate = Color(1.0, 1.0, 1.0, SCORCH_ALPHA * fade_in * scorch_tail)
		_scorch_sprite.visible = true

	# Layer 2 — Ember Bed (ADD). 어두운 스테이지에서 바닥을 비추는 잔불 빛.
	# 지대보다 넓게 깔아 불이 땅에 빛을 던지는 광원으로 읽히게 한다.
	if _floor_sprite != null:
		_floor_sprite.position = Vector2(0.0, height * 0.05)
		_floor_sprite.scale = Vector2(
			width * 1.55 * breath / FLOOR_TEXTURE_BASE_SIZE,
			height * 1.70 / FLOOR_TEXTURE_BASE_SIZE
		)
		var floor_alpha: float = clamp(0.90 * env * (0.7 + 0.3 * quality_scale) * tail, 0.0, 1.0)
		_floor_sprite.modulate = Color(1.0, 0.86, 0.66, floor_alpha)
		_floor_sprite.visible = true
		if _floor_material != null:
			_floor_material.set_shader_parameter("elapsed", elapsed_sec)
			_floor_material.set_shader_parameter("intensity", 0.80 + 0.30 * env + 0.40 * ignite)

	# Layer 3 — Flame Body (MIX). 쿼드 아랫변 = 타원 앞쪽 가장자리(center + h/2),
	# 윗변 = center - rise. 셰이더의 base_curve 가 아랫변을 타원 반원으로 접는다.
	var rise: float = _resolve_flame_rise()
	if _flame_sprite != null:
		var quad_w: float = width * FLAME_WIDTH_RATIO
		var quad_h: float = rise + height * 0.5
		_flame_sprite.position = Vector2(-quad_w * 0.5, -rise)
		_flame_sprite.scale = Vector2(
			quad_w / float(FLAME_QUAD_TEXTURE_SIZE),
			quad_h / float(FLAME_QUAD_TEXTURE_SIZE)
		)
		_flame_sprite.modulate = Color(1.0, 1.0, 1.0, tail)
		_flame_sprite.visible = true
		if _flame_material != null:
			_flame_material.set_shader_parameter("elapsed", elapsed_sec)
			_flame_material.set_shader_parameter("life", (0.55 + 0.45 * env) * (1.0 + 0.35 * ignite))
			_flame_material.set_shader_parameter("intensity", 1.0 + 0.30 * ignite)
			_flame_material.set_shader_parameter("base_curve", clamp(height * 0.5 / max(1.0, quad_h), 0.0, 0.6))

	# Layer 4 — Smoke (MIX). 혀 끝 바로 위에서 태어나 커지며 흩어진다. 불꽃을
	# 덮으면 안 되므로 기둥 꼭대기보다 위에서 시작한다.
	if _smoke_particles != null:
		_smoke_particles.position = Vector2(0.0, -rise * 0.78)
		var allow_smoke: bool = particles_ok and life_ratio > LIFE_TAIL_FADE
		if allow_smoke and not _smoke_particles.emitting:
			_smoke_particles.restart()
		_smoke_particles.emitting = allow_smoke
		var smoke_mat: ParticleProcessMaterial = _smoke_particles.process_material
		if smoke_mat != null:
			smoke_mat.emission_box_extents = Vector3(width * 0.22, 4.0, 0.0)
			smoke_mat.color = Color(1.0, 1.0, 1.0, 0.55 + 0.45 * env)

	# Layer 5 — Embers (ADD). 바닥 전폭에서 떠오르는 불티. 꺼져 갈수록 붉고 드물다.
	if _ember_particles != null:
		_ember_particles.position = Vector2(0.0, -height * 0.05)
		var allow_embers: bool = particles_ok and life_ratio > 0.05
		# Only restart emission on the rising edge so the existing in-flight
		# sparks live out their natural lifetime instead of snapping off when
		# life_ratio dips below 0.05 mid-tick.
		if allow_embers and not _ember_particles.emitting:
			_ember_particles.restart()
		_ember_particles.emitting = allow_embers
		var ember_mat: ParticleProcessMaterial = _ember_particles.process_material
		if ember_mat != null:
			ember_mat.color = Color(1.0, 0.58 + 0.24 * env, 0.20, 0.70 + 0.30 * env)
			ember_mat.emission_ring_radius = width * 0.40
			ember_mat.emission_ring_inner_radius = width * 0.12

	# Layer 7 — Burst Sparks. one-shot 이라 restart 뒤 스스로 끝난다. 품질 게이트가
	# 내려가면 즉시 끈다.
	if _burst_sparks != null and _burst_sparks.emitting and not particles_ok:
		_burst_sparks.emitting = false


func _apply_playfield_clip() -> void:
	if _playfield_clip == null:
		return
	var rect_value: Variant = _state.get("playfield_clip_rect", null)
	var rect: Rect2 = rect_value if rect_value is Rect2 else Rect2()
	var enabled: bool = rect.has_area()
	_playfield_clip.clip_contents = enabled
	if enabled:
		# 불기둥 overshoot 만큼 위로 넓힌다(스크린 px). 창 밖은 뷰포트가 자른다.
		var overshoot_px: float = FLAME_TOP_OVERSHOOT * max(0.01, scale.y)
		rect = Rect2(rect.position - Vector2(0.0, overshoot_px), rect.size + Vector2(0.0, overshoot_px))
		# 클립 Control 은 호스트 로컬(게임 단위) 좌표. 스크린 rect 를 호스트
		# 위치·배율로 되돌려 놓고, Layers 를 그 반대로 밀어 자식 좌표는 그대로 둔다.
		var local_origin: Vector2 = (rect.position - position) / scale
		_playfield_clip.position = local_origin
		_playfield_clip.size = rect.size / scale
	else:
		_playfield_clip.position = Vector2.ZERO
		_playfield_clip.size = Vector2.ZERO
	_layers.position = -_playfield_clip.position


func _apply_burst_intensity(value: float) -> void:
	_burst_intensity = clamp(value, 0.0, 1.0)
	if _burst_sprite == null:
		return
	# Burst grows outward as it fades, like an inferno shockwave.
	var burst_grow: float = 0.55 + _burst_intensity * 0.95
	var width: float = max(20.0, float(_state.get("width", 150.0)))
	var burst_diameter: float = max(width * 1.6, 220.0) * burst_grow
	_burst_sprite.position = Vector2.ZERO
	_burst_sprite.scale = Vector2(
		burst_diameter / BURST_TEXTURE_BASE_SIZE,
		burst_diameter / BURST_TEXTURE_BASE_SIZE
	)
	var burst_alpha: float = clamp(_burst_intensity * 1.00, 0.0, 1.0)
	_burst_sprite.modulate = Color(1.0, 0.95, 0.78, burst_alpha)
	if _burst_material != null:
		_burst_material.set_shader_parameter("elapsed", elapsed_sec)
		_burst_material.set_shader_parameter("intensity", 0.85 + _burst_intensity * 0.85)


func _finish_burst() -> void:
	if _burst_sprite != null:
		_burst_sprite.visible = false
	_burst_intensity = 0.0


func _kill_burst_tween() -> void:
	if _burst_tween != null and _burst_tween.is_valid():
		_burst_tween.kill()
	_burst_tween = null


func _get_layer_root() -> Node2D:
	if _layers == null:
		_playfield_clip = Control.new()
		_playfield_clip.name = "PlayfieldClip"
		_playfield_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_playfield_clip)
		_layers = Node2D.new()
		_layers.name = "Layers"
		_playfield_clip.add_child(_layers)
	return _layers


func _build_children() -> void:
	if _additive_material == null:
		_additive_material = _make_additive_material()
	var layers: Node2D = _get_layer_root()

	if _scorch_sprite == null:
		# Normal alpha blend (default material): the dark body every additive
		# layer above needs to read on a bright ground.
		_scorch_sprite = Sprite2D.new()
		_scorch_sprite.name = "MolotovScorch"
		_scorch_sprite.centered = true
		_scorch_sprite.texture = _get_scorch_texture()
		_scorch_sprite.visible = false
		_scorch_sprite.z_index = 0
		layers.add_child(_scorch_sprite)

	if _floor_sprite == null:
		_floor_sprite = Sprite2D.new()
		_floor_sprite.name = "MolotovEmberFloor"
		_floor_sprite.centered = true
		_floor_sprite.texture = InfernoChargeFxHost._get_heat_texture()
		_floor_sprite.material = WritheEmber.build_material("hongryun_inferno_charge")
		_floor_sprite.visible = false
		_floor_sprite.z_index = 1
		layers.add_child(_floor_sprite)
		_floor_material = _floor_sprite.material as ShaderMaterial

	if _flame_sprite == null:
		_flame_sprite = Sprite2D.new()
		_flame_sprite.name = "MolotovFlameBody"
		# 좌상단 앵커. _apply_state 가 (-w/2, -rise) 에 놓는다.
		_flame_sprite.centered = false
		_flame_sprite.texture = _get_flame_quad_texture()
		_flame_sprite.material = build_flame_material(FLAME_PRESET_DEFAULT)
		_flame_sprite.visible = false
		_flame_sprite.z_index = 2
		layers.add_child(_flame_sprite)
		_flame_material = _flame_sprite.material as ShaderMaterial

	if _smoke_particles == null:
		_smoke_particles = GPUParticles2D.new()
		_smoke_particles.name = "MolotovSmokeParticles"
		_smoke_particles.amount = SMOKE_PARTICLE_AMOUNT
		_smoke_particles.lifetime = 1.45
		_smoke_particles.one_shot = false
		_smoke_particles.explosiveness = 0.0
		_smoke_particles.randomness = 0.6
		_smoke_particles.fixed_fps = PARTICLE_FIXED_FPS
		_smoke_particles.local_coords = true
		_smoke_particles.visibility_rect = Rect2(-200.0, -260.0, 400.0, 360.0)
		_smoke_particles.texture = _get_smoke_puff_texture()
		_smoke_particles.process_material = _build_smoke_material()
		_smoke_particles.emitting = false
		_smoke_particles.z_index = 3
		layers.add_child(_smoke_particles)

	if _ember_particles == null:
		_ember_particles = GPUParticles2D.new()
		_ember_particles.name = "MolotovEmberParticles"
		_ember_particles.amount = EMBER_PARTICLE_AMOUNT
		_ember_particles.lifetime = 0.95
		_ember_particles.one_shot = false
		_ember_particles.explosiveness = 0.0
		_ember_particles.randomness = 0.95
		_ember_particles.fixed_fps = PARTICLE_FIXED_FPS
		_ember_particles.local_coords = true
		_ember_particles.visibility_rect = Rect2(-220.0, -260.0, 440.0, 360.0)
		_ember_particles.texture = ImpactFlareTextureCache.get_sparkle_texture()
		_ember_particles.material = _additive_material
		_ember_particles.process_material = _build_upward_ember_material()
		_ember_particles.emitting = false
		_ember_particles.z_index = 4
		layers.add_child(_ember_particles)

	if _burst_sprite == null:
		_burst_sprite = Sprite2D.new()
		_burst_sprite.name = "MolotovExplosionBurst"
		_burst_sprite.centered = true
		_burst_sprite.texture = InfernoChargeFxHost._get_heat_texture()
		_burst_sprite.material = WritheEmber.build_material("hongryun_inferno_burst")
		_burst_sprite.visible = false
		_burst_sprite.z_index = 5
		layers.add_child(_burst_sprite)
		_burst_material = _burst_sprite.material as ShaderMaterial

	if _burst_sparks == null:
		_burst_sparks = GPUParticles2D.new()
		_burst_sparks.name = "MolotovBurstSparks"
		_burst_sparks.amount = BURST_SPARK_AMOUNT
		_burst_sparks.lifetime = 0.62
		_burst_sparks.one_shot = true
		_burst_sparks.explosiveness = 0.92
		_burst_sparks.randomness = 0.5
		_burst_sparks.fixed_fps = PARTICLE_FIXED_FPS
		_burst_sparks.local_coords = true
		_burst_sparks.visibility_rect = Rect2(-260.0, -260.0, 520.0, 420.0)
		_burst_sparks.texture = ImpactFlareTextureCache.get_sparkle_texture()
		_burst_sparks.material = _additive_material
		_burst_sparks.process_material = _build_burst_spark_material()
		_burst_sparks.emitting = false
		_burst_sparks.z_index = 6
		layers.add_child(_burst_sparks)


func _make_additive_material() -> CanvasItemMaterial:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return mat


static func _build_upward_ember_material() -> ParticleProcessMaterial:
	var mat := ParticleProcessMaterial.new()
	# Upward bias — embers float up like real fire, not radial outward.
	mat.direction = Vector3(0.0, -1.0, 0.0)
	mat.spread = 32.0
	mat.gravity = Vector3(0.0, -60.0, 0.0)
	mat.initial_velocity_min = 26.0
	mat.initial_velocity_max = 64.0
	mat.radial_accel_min = -8.0
	mat.radial_accel_max = 12.0
	mat.tangential_accel_min = -50.0
	mat.tangential_accel_max = 50.0
	mat.damping_min = 16.0
	mat.damping_max = 40.0
	mat.scale_min = 0.050
	mat.scale_max = 0.100
	mat.color = Color(1.0, 0.62, 0.20, 0.85)
	mat.color_ramp = _get_ember_color_ramp()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	mat.emission_ring_axis = Vector3(0.0, 0.0, 1.0)
	mat.emission_ring_radius = 60.0
	mat.emission_ring_inner_radius = 18.0
	mat.emission_ring_height = 0.0
	return mat


# 연기: 천천히 위로, 조금 옆으로 흔들리며 커지고 옅어진다. 색은 회갈색 MIX.
static func _build_smoke_material() -> ParticleProcessMaterial:
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0.0, -1.0, 0.0)
	mat.spread = 24.0
	mat.gravity = Vector3(0.0, -8.0, 0.0)
	mat.initial_velocity_min = 12.0
	mat.initial_velocity_max = 24.0
	mat.tangential_accel_min = -16.0
	mat.tangential_accel_max = 16.0
	mat.damping_min = 4.0
	mat.damping_max = 10.0
	mat.angle_min = -180.0
	mat.angle_max = 180.0
	mat.angular_velocity_min = -30.0
	mat.angular_velocity_max = 30.0
	mat.scale_min = 0.32
	mat.scale_max = 0.50
	mat.scale_curve = _get_smoke_scale_curve()
	mat.color = Color(1.0, 1.0, 1.0, 1.0)
	mat.color_ramp = _get_smoke_color_ramp()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(45.0, 7.0, 0.0)
	return mat


# 착탄 불티: 사방으로 튀었다가 떨어진다. one-shot.
static func _build_burst_spark_material() -> ParticleProcessMaterial:
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0.0, -1.0, 0.0)
	mat.spread = 180.0
	mat.gravity = Vector3(0.0, 170.0, 0.0)
	mat.initial_velocity_min = 90.0
	mat.initial_velocity_max = 210.0
	mat.damping_min = 40.0
	mat.damping_max = 90.0
	mat.scale_min = 0.035
	mat.scale_max = 0.070
	mat.color = Color(1.0, 0.80, 0.36, 1.0)
	mat.color_ramp = _get_spark_color_ramp()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mat.emission_sphere_radius = 10.0
	return mat


# 그을린 땅. 각방향 저주파 로브로 가장자리를 울퉁불퉁하게, 안쪽은 어두운 적갈
# 흙빛으로. 바깥 알파는 0 까지 확실히 떨어져 쿼드 모서리가 드러나지 않는다.
static func _get_scorch_texture() -> ImageTexture:
	if _scorch_texture != null:
		return _scorch_texture
	var size := SCORCH_TEXTURE_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center: float = (float(size) - 1.0) * 0.5
	var max_dist: float = max(1.0, center)
	var edge_color := Color(0.36, 0.20, 0.11)
	var inner_color := Color(0.24, 0.11, 0.06)
	var hot_color := Color(0.50, 0.15, 0.05)
	for y in range(size):
		var dy: float = (float(y) - center) / max_dist
		for x in range(size):
			var dx: float = (float(x) - center) / max_dist
			var raw_dist: float = sqrt(dx * dx + dy * dy)
			if raw_dist >= 1.0:
				image.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
				continue
			var angle: float = atan2(dy, dx)
			var radius: float = 0.86 + 0.07 * sin(angle * 4.0 + 0.7) + 0.04 * sin(angle * 9.0 + 2.1) + 0.02 * sin(angle * 15.0 - 0.8)
			var dist: float = raw_dist / max(0.4, radius)
			var alpha: float = smoothstep(1.0, 0.86, dist)
			# 안쪽 얼룩: 저주파 사인 곱으로 군데군데 아직 붉게 달아오른 흙.
			var mottle: float = 0.5 + 0.5 * sin(dx * 11.0 + 1.3) * sin(dy * 13.0 - 0.6)
			mottle = pow(mottle, 2.2) * smoothstep(0.85, 0.35, dist)
			var color: Color = edge_color.lerp(inner_color, smoothstep(1.0, 0.25, dist))
			color = color.lerp(hot_color, mottle * 0.7)
			color.a = alpha * clamp((1.0 - raw_dist) / 0.10, 0.0, 1.0)
			image.set_pixel(x, y, color)
	_scorch_texture = ImageTexture.create_from_image(image)
	return _scorch_texture


# 연기 뭉치. 부드러운 로브 실루엣의 흰 알파 덩어리. 색은 파티클 재질이 입힌다.
static func _get_smoke_puff_texture() -> ImageTexture:
	if _smoke_puff_texture != null:
		return _smoke_puff_texture
	var size := SMOKE_PUFF_TEXTURE_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center: float = (float(size) - 1.0) * 0.5
	var max_dist: float = max(1.0, center)
	for y in range(size):
		var dy: float = (float(y) - center) / max_dist
		for x in range(size):
			var dx: float = (float(x) - center) / max_dist
			var raw_dist: float = sqrt(dx * dx + dy * dy)
			if raw_dist >= 1.0:
				image.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
				continue
			var angle: float = atan2(dy, dx)
			var radius: float = 0.74 + 0.14 * sin(angle * 3.0 + 1.1) + 0.08 * sin(angle * 7.0 - 0.4)
			var dist: float = raw_dist / max(0.4, radius)
			var alpha: float = pow(smoothstep(1.0, 0.30, dist), 1.3) * 0.92
			alpha *= clamp((1.0 - raw_dist) / 0.10, 0.0, 1.0)
			# 뭉치 안쪽이 살짝 밝아 두께가 느껴진다(색은 재질 modulate).
			var lum: float = 0.86 + 0.14 * smoothstep(0.9, 0.2, dist)
			image.set_pixel(x, y, Color(lum, lum, lum, alpha))
	_smoke_puff_texture = ImageTexture.create_from_image(image)
	return _smoke_puff_texture


# 불꽃 쿼드용 흰 텍스처. 형태는 전부 셰이더가 만든다.
static func _get_flame_quad_texture() -> ImageTexture:
	if _flame_quad_texture != null:
		return _flame_quad_texture
	var image := Image.create(FLAME_QUAD_TEXTURE_SIZE, FLAME_QUAD_TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color(1.0, 1.0, 1.0, 1.0))
	_flame_quad_texture = ImageTexture.create_from_image(image)
	return _flame_quad_texture


static func _get_smoke_scale_curve() -> CurveTexture:
	if _smoke_scale_curve != null:
		return _smoke_scale_curve
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.6))
	curve.add_point(Vector2(0.45, 1.3))
	curve.add_point(Vector2(1.0, 2.1))
	var texture := CurveTexture.new()
	texture.curve = curve
	_smoke_scale_curve = texture
	return _smoke_scale_curve


static func _get_smoke_color_ramp() -> GradientTexture1D:
	if _smoke_color_ramp != null:
		return _smoke_color_ramp
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.58, 0.50, 0.44, 0.0))
	gradient.set_color(1, Color(0.70, 0.66, 0.62, 0.0))
	gradient.add_point(0.20, Color(0.60, 0.52, 0.46, 0.17))
	gradient.add_point(0.60, Color(0.68, 0.63, 0.59, 0.09))
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	_smoke_color_ramp = texture
	return _smoke_color_ramp


static func _get_ember_color_ramp() -> GradientTexture1D:
	if _ember_color_ramp != null:
		return _ember_color_ramp
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 0.92, 0.62, 1.0))
	gradient.set_color(1, Color(0.80, 0.16, 0.04, 0.0))
	gradient.add_point(0.55, Color(1.0, 0.52, 0.16, 0.9))
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	_ember_color_ramp = texture
	return _ember_color_ramp


static func _get_spark_color_ramp() -> GradientTexture1D:
	if _spark_color_ramp != null:
		return _spark_color_ramp
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 0.96, 0.80, 1.0))
	gradient.set_color(1, Color(0.90, 0.30, 0.08, 0.0))
	gradient.add_point(0.40, Color(1.0, 0.66, 0.22, 1.0))
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	_spark_color_ramp = texture
	return _spark_color_ramp


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback

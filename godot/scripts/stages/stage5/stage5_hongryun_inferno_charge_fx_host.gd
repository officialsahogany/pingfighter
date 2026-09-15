extends "res://scripts/stages/stage5/stage5_inferno_playfield_clip.gd"

var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)

# 홍련폭염 준비기간(phase 1) 화염 응축 VFX 호스트.
#
# 겹 구성(3겹, 유지). 0=화심 스프라이트, 1=용린 고리 스프라이트,
# 2=inward ember GPUParticles2D.
#
# 셰이더는 stage5 전용 `res://shaders/stage5_hongryun_flame.gdshader`다.
# 그 전까지 이 세 호스트는 신화 아이템용 WritheEmber(꿈틀거리는 균열)를
# 빌려 썼고, 그 계열에는 상승 대류도 화심/외염 색온도 분리도 혀 끝도
# 잔불도 없다. 화염 보스에는 넷 다 필요해서 전용 셰이더로 갈아탔다.
#
# `_get_heat_texture()` / `_get_dragon_ring_texture()`는 그대로 둔다.
# 화염병 액티브 아이템(`active_item_molotov_fx_host.gd`)이 이 두 굽기를
# 그대로 공유하므로, 화염 연료 필드는 `_get_flame_core_texture()`라는
# 별도 자산으로 새로 굽는다.
#
# playfield_renderer의 direct-draw aura는 fallback으로 그대로 유지된다.
# 그 aura는 quality_scale이 노드 FX 게이트 아래로 떨어졌을 때 남는
# 유일한 준비-페이즈 텔레그래프라서, 지우면 저사양 LOD에서 보스 예고가
# 통째로 사라진다. 스트로크 링이라는 표현 자체는 교체 대상이지만
# 그 파일은 이 배치의 범위 밖이다.

const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const FLAME_SHADER_PATH := "res://shaders/stage5_hongryun_flame.gdshader"
const FlameShader := preload("res://shaders/stage5_hongryun_flame.gdshader")

const BASE_QUAD_SIZE := 240.0
const MIN_QUAD_SIZE := 110.0
const EMBER_PARTICLE_AMOUNT := 36
const PARTICLE_FIXED_FPS := 30
const PEAK_RATIO_THRESHOLD := 0.65
const HEAT_TEXTURE_SIZE := 192
const DRAGON_RING_BASE_SIZE := 320.0
const DRAGON_RING_MIN_SIZE := 168.0
const DRAGON_RING_TEXTURE_SIZE := 192
const DRAGON_RING_ROTATION_SPEED_BASE := 1.45
const DRAGON_RING_ROTATION_SPEED_PEAK := 2.6

const FLAME_CORE_TEXTURE_SIZE := 192

# stage5_hongryun_flame.gdshader 프리셋 표.
#
# 셋 다 같은 화염 언어(대류 + 색온도 램프 + 혀 끝 + 잔불)를 쓰되 단계별
# 성격이 갈린다. 성격을 가르는 축은 `radial_flow`다.
#   응축(charge)  radial_flow < 0 — 흐름이 안으로 빨려든다.
#   질주(trail)   radial_flow ~ 0 — 흐름이 위로만 흘러 뒤로 눕는다.
#   폭발(burst)   radial_flow > 0 — 흐름이 밖으로 터진다.
#
# 용린 고리는 난류를 충분히 줘야 한다. 낮게 두면 굽기의 18각 x 4밴드
# 다이아몬드 테셀레이션이 낱개로 드러나 동심원 점 배열처럼 보인다
# (1차 실창 캡처에서 실제로 그렇게 났다). 녹여서 흐르는 비늘로 읽힌다.
const FLAME_PRESETS := {
	"hongryun_flame_charge": {
		"rise_speed": 0.75,
		"radial_flow": -1.15,
		"turbulence": 0.085,
		"turbulence_scale": 5.0,
		"tongue_scale": 11.0,
		"tongue_depth": 0.34,
		"tongue_sharpness": 1.7,
		"tongue_speed": 1.4,
		"tongue_band_start": 0.260,
		"tongue_band_end": 0.46,
		"core_color": Color(1.00, 0.90, 0.62, 1.0),
		"mid_color": Color(1.00, 0.46, 0.10, 1.0),
		"outer_color": Color(0.72, 0.07, 0.03, 1.0),
		"core_bias": 0.62,
		"core_gain": 1.05,
		"outer_alpha_gamma": 0.62,
		"fill_gain": 0.22,
		"fill_frequency": 20.0,
		"ember_color": Color(1.00, 0.62, 0.20, 1.0),
		"ember_density": 0.22,
		"ember_rise": 0.90,
		"ember_scale": 18.0,
		"ember_gain": 0.85,
		"flicker_speed": 6.5,
		"flicker_depth": 0.30,
		"breath_amp": 0.20,
		"breath_speed": 1.9,
	},
	"hongryun_flame_charge_peak": {
		"rise_speed": 1.05,
		"radial_flow": -1.75,
		"turbulence": 0.115,
		"turbulence_scale": 5.6,
		"tongue_scale": 13.0,
		"tongue_depth": 0.36,
		"tongue_sharpness": 1.5,
		"tongue_speed": 2.4,
		"tongue_band_start": 0.240,
		"tongue_band_end": 0.44,
		"core_color": Color(1.00, 0.98, 0.86, 1.0),
		"mid_color": Color(1.00, 0.62, 0.16, 1.0),
		"outer_color": Color(0.88, 0.12, 0.04, 1.0),
		"core_bias": 0.50,
		"core_gain": 1.35,
		"outer_alpha_gamma": 0.58,
		"fill_gain": 0.28,
		"fill_frequency": 24.0,
		"ember_color": Color(1.00, 0.74, 0.28, 1.0),
		"ember_density": 0.28,
		"ember_rise": 1.30,
		"ember_scale": 17.0,
		"ember_gain": 1.05,
		"flicker_speed": 10.0,
		"flicker_depth": 0.36,
		"breath_amp": 0.26,
		"breath_speed": 2.6,
	},
	"hongryun_flame_dragon_ring": {
		"rise_speed": 0.35,
		"radial_flow": 0.10,
		"turbulence": 0.130,
		"turbulence_scale": 7.0,
		"tongue_scale": 22.0,
		"tongue_depth": 0.18,
		"tongue_sharpness": 1.2,
		"tongue_speed": 1.0,
		"tongue_band_start": 0.300,
		"tongue_band_end": 0.50,
		"core_color": Color(1.00, 0.88, 0.56, 1.0),
		"mid_color": Color(1.00, 0.52, 0.12, 1.0),
		"outer_color": Color(0.78, 0.10, 0.04, 1.0),
		"core_bias": 0.55,
		"core_gain": 1.10,
		"outer_alpha_gamma": 1.05,
		"fill_gain": 0.85,
		"fill_frequency": 30.0,
		"ember_color": Color(1.00, 0.70, 0.24, 1.0),
		"ember_density": 0.12,
		"ember_rise": 0.70,
		"ember_scale": 24.0,
		"ember_gain": 0.60,
		"flicker_speed": 4.5,
		"flicker_depth": 0.22,
		"breath_amp": 0.14,
		"breath_speed": 1.5,
	},
	"hongryun_flame_trail": {
		"rise_speed": 1.35,
		"radial_flow": -0.15,
		"turbulence": 0.125,
		"turbulence_scale": 4.4,
		"tongue_scale": 7.5,
		"tongue_depth": 0.38,
		"tongue_sharpness": 1.6,
		"tongue_speed": 2.8,
		"tongue_band_start": 0.220,
		"tongue_band_end": 0.44,
		"core_color": Color(1.00, 0.94, 0.74, 1.0),
		"mid_color": Color(1.00, 0.54, 0.12, 1.0),
		"outer_color": Color(0.82, 0.09, 0.03, 1.0),
		"core_bias": 0.56,
		"core_gain": 1.20,
		"outer_alpha_gamma": 0.60,
		"fill_gain": 0.26,
		"fill_frequency": 22.0,
		"ember_color": Color(1.00, 0.72, 0.26, 1.0),
		"ember_density": 0.26,
		"ember_rise": 2.60,
		"ember_scale": 15.0,
		"ember_gain": 1.15,
		"flicker_speed": 9.0,
		"flicker_depth": 0.34,
		"breath_amp": 0.14,
		"breath_speed": 2.2,
	},
	"hongryun_flame_burst": {
		"rise_speed": 0.60,
		"radial_flow": 1.85,
		"turbulence": 0.165,
		"turbulence_scale": 3.8,
		"tongue_scale": 6.0,
		"tongue_depth": 0.34,
		"tongue_sharpness": 1.3,
		"tongue_speed": 4.2,
		"tongue_band_start": 0.200,
		"tongue_band_end": 0.42,
		"core_color": Color(1.00, 0.99, 0.92, 1.0),
		"mid_color": Color(1.00, 0.70, 0.22, 1.0),
		"outer_color": Color(0.94, 0.16, 0.05, 1.0),
		"core_bias": 0.42,
		"core_gain": 1.55,
		"outer_alpha_gamma": 0.52,
		"fill_gain": 0.30,
		"fill_frequency": 18.0,
		"ember_color": Color(1.00, 0.80, 0.34, 1.0),
		"ember_density": 0.30,
		"ember_rise": 3.40,
		"ember_scale": 13.0,
		"ember_gain": 1.35,
		"flicker_speed": 14.0,
		"flicker_depth": 0.28,
		"breath_amp": 0.0,
		"breath_speed": 0.0,
	},
	"hongryun_flame_burst_ring": {
		"rise_speed": 0.45,
		"radial_flow": 1.25,
		"turbulence": 0.165,
		"turbulence_scale": 6.2,
		"tongue_scale": 18.0,
		"tongue_depth": 0.26,
		"tongue_sharpness": 1.3,
		"tongue_speed": 3.0,
		"tongue_band_start": 0.280,
		"tongue_band_end": 0.50,
		"core_color": Color(1.00, 0.94, 0.78, 1.0),
		"mid_color": Color(1.00, 0.58, 0.16, 1.0),
		"outer_color": Color(0.86, 0.12, 0.04, 1.0),
		"core_bias": 0.50,
		"core_gain": 1.30,
		"outer_alpha_gamma": 1.00,
		"fill_gain": 0.95,
		"fill_frequency": 26.0,
		"ember_color": Color(1.00, 0.76, 0.30, 1.0),
		"ember_density": 0.18,
		"ember_rise": 1.80,
		"ember_scale": 20.0,
		"ember_gain": 0.90,
		"flicker_speed": 11.0,
		"flicker_depth": 0.26,
		"breath_amp": 0.0,
		"breath_speed": 0.0,
	},
}

var elapsed_sec := 0.0

var _state: Dictionary = {}
var _heat_sprite: Sprite2D = null
var _heat_material: ShaderMaterial = null
var _ember_particles: GPUParticles2D = null
var _additive_material: ShaderMaterial = null
var _current_preset := ""
var _dragon_ring_sprite: Sprite2D = null
var _dragon_ring_material: ShaderMaterial = null

static var _heat_texture: ImageTexture = null
static var _dragon_ring_texture: ImageTexture = null
static var _flame_core_texture: ImageTexture = null
static var _prewarmed := false


static func prewarm_assets() -> void:
	if _prewarmed:
		return
	ClipMaterial.prewarm()
	ImpactFlareTextureCache.prewarm()
	# 전용 화염 셰이더는 preload 상수라 참조만으로 리소스가 산다. PSO 컴파일은
	# battle_pso_prewarmer가 stage5 스텝에서 따로 굽는다(GRT-042: 여기서
	# 무거운 것을 만들지 않는다).
	var flame_shader := get_flame_shader()
	if flame_shader == null:
		push_error("Stage5HongryunFlame: dedicated flame shader failed to preload")
	_get_flame_core_texture()
	# 아래 두 굽기는 화염병 액티브 아이템이 공유한다. 홍련이 더 이상 쓰지
	# 않더라도 이 프리웜에서 빼면 아이템 쪽이 첫 사용 프레임에 굽게 된다.
	_get_heat_texture()
	_get_dragon_ring_texture()
	_prewarmed = true


static func build_pipeline_status() -> Dictionary:
	prewarm_assets()
	return {
		"stage5_hongryun_inferno_charge_shader_ready": (
			has_flame_preset("hongryun_flame_charge")
			and has_flame_preset("hongryun_flame_charge_peak")
			and get_flame_shader() != null
		),
		"stage5_hongryun_inferno_charge_heat_texture_ready": _get_flame_core_texture() != null,
		"stage5_hongryun_inferno_charge_particle_amount": EMBER_PARTICLE_AMOUNT,
		"stage5_hongryun_inferno_charge_dragon_ring_shader_ready":
			has_flame_preset("hongryun_flame_dragon_ring"),
		"stage5_hongryun_inferno_charge_dragon_ring_texture_ready":
			_get_dragon_ring_texture() != null,
		"stage5_hongryun_inferno_charge_flame_shader_path": FLAME_SHADER_PATH,
		"stage5_hongryun_inferno_charge_shared_heat_texture_ready": _get_heat_texture() != null,
	}


func _ready() -> void:
	z_as_relative = false
	z_index = 12
	_build_children()
	set_active(visible and not _state.is_empty())


func sync_state(next_state: Dictionary, active: bool) -> void:
	if _heat_sprite == null:
		_build_children()
	_state = next_state.duplicate(false)
	set_active(active and can_handle_state(_state))
	if not visible:
		return
	elapsed_sec = float(Time.get_ticks_msec()) / 1000.0
	_apply_state()
	_apply_playfield_clip(_state, [_heat_material, _dragon_ring_material, _additive_material])
	queue_redraw()


func can_handle_state(next_state: Dictionary) -> bool:
	return bool(next_state.get("phase_active", false))


func set_active(active: bool) -> void:
	visible = active
	set_process(false)
	if not active:
		if _heat_sprite != null:
			_heat_sprite.visible = false
		if _ember_particles != null:
			_ember_particles.emitting = false
		if _dragon_ring_sprite != null:
			_dragon_ring_sprite.visible = false
		_current_preset = ""
		return


func tear_down(free_self: bool = false) -> void:
	set_active(false)
	if free_self:
		queue_free()


func get_debug_status() -> Dictionary:
	return {
		"active": visible,
		"preset": _current_preset,
		"heat_texture_ready": _get_flame_core_texture() != null,
		"shader_ready": is_flame_material(_heat_material),
		"ember_emitting": _ember_particles != null and _ember_particles.emitting,
		"dragon_ring_texture_ready": _get_dragon_ring_texture() != null,
		"dragon_ring_visible": _dragon_ring_sprite != null and _dragon_ring_sprite.visible,
	}


func _apply_state() -> void:
	if _heat_sprite == null:
		return
	# ball_pos는 playfield_renderer가 game_offset + (playfield_pos + shake) * render_scale로
	# 계산해 넘긴 screen-space 좌표. 호스트는 그 위치에 자기 자신을 두고,
	# 자식 sprite/particle은 Vector2.ZERO에 두어 host.scale = render_scale가
	# 크기까지 일치시키게 한다 (stage1_commando_firearm_fx_host 패턴).
	var ball_pos: Vector2 = _as_vector2(_state.get("ball_pos", field_center(_state)), field_center(_state))
	var render_scale: float = max(0.01, float(_state.get("render_scale", 1.0)))
	position = ball_pos
	scale = Vector2(render_scale, render_scale)
	var ratio: float = clamp(float(_state.get("charge_ratio", 0.0)), 0.0, 1.0)
	var enraged: bool = bool(_state.get("enraged", false))
	var quality_scale: float = clamp(float(_state.get("quality_scale", 1.0)), 0.0, 1.0)

	# Choose preset by charge progress. Switch to peak variant in last third
	# OR when boss is enraged (low HP) for hotter look.
	var preset_name := "hongryun_flame_charge"
	if ratio >= PEAK_RATIO_THRESHOLD or enraged:
		preset_name = "hongryun_flame_charge_peak"
	if preset_name != _current_preset:
		apply_flame_preset(_heat_material, preset_name)
		_current_preset = preset_name

	# Compression: quad shrinks from 240 → 110 as ratio approaches 1.0.
	var quad_size: float = lerp(BASE_QUAD_SIZE, MIN_QUAD_SIZE, _ease_in_cubic(ratio))
	_heat_sprite.position = Vector2.ZERO
	var heat_texture := _get_flame_core_texture()
	if heat_texture != null:
		var tex_size: Vector2 = heat_texture.get_size()
		if tex_size.x > 0.0 and tex_size.y > 0.0:
			_heat_sprite.scale = Vector2(quad_size / tex_size.x, quad_size / tex_size.y)
	_heat_sprite.visible = true

	# Brightness/alpha ramps with ratio; subtle breath via shader handles
	# the lower-frequency pulse, so we only need the global envelope here.
	var base_alpha: float = 0.32 + ratio * 0.55
	if enraged:
		base_alpha = min(1.0, base_alpha + 0.10)
	# Quality-scale damping so low-LOD machines do not over-blend.
	base_alpha *= 0.55 + 0.45 * quality_scale
	_heat_sprite.modulate = Color(1.0, 1.0, 1.0, clamp(base_alpha, 0.0, 1.0))

	if _heat_material != null:
		_heat_material.set_shader_parameter("elapsed", elapsed_sec)
		_heat_material.set_shader_parameter("intensity", 0.85 + ratio * 0.35)

	# Inward ember particles ring around the ball.
	if _ember_particles != null:
		_ember_particles.position = Vector2.ZERO
		var particle_scale: float = 0.85 + ratio * 0.35
		_ember_particles.scale = Vector2(particle_scale, particle_scale)
		# LOD gate: drop particles on severe quality LOD.
		var allow_particles: bool = quality_scale >= 0.55
		_ember_particles.emitting = allow_particles
		var process_mat: ParticleProcessMaterial = _ember_particles.process_material
		if process_mat != null:
			var ember_color := Color(1.0, 0.46, 0.16, 0.62 + ratio * 0.30)
			if enraged:
				ember_color = Color(1.0, 0.30, 0.10, 0.74 + ratio * 0.24)
			process_mat.color = ember_color
			# Pull harder toward center as compression peaks.
			process_mat.radial_accel_min = -120.0 - 220.0 * ratio
			process_mat.radial_accel_max = -60.0 - 140.0 * ratio
			# Ring radius shrinks slightly so spawn band hugs the compression.
			var ring_radius: float = 86.0 - 26.0 * ratio
			process_mat.emission_ring_radius = ring_radius
			process_mat.emission_ring_inner_radius = max(8.0, ring_radius - 22.0)

	# Layer 3 — rotating dragon scale ring. Compresses inward in sync with the
	# heat sprite and rotates faster as charge ratio approaches 1.0.
	if _dragon_ring_sprite != null:
		var ring_size: float = lerp(DRAGON_RING_BASE_SIZE, DRAGON_RING_MIN_SIZE, _ease_in_cubic(ratio))
		_dragon_ring_sprite.position = Vector2.ZERO
		var ring_tex := _get_dragon_ring_texture()
		if ring_tex != null:
			var ring_tex_size: Vector2 = ring_tex.get_size()
			if ring_tex_size.x > 0.0 and ring_tex_size.y > 0.0:
				_dragon_ring_sprite.scale = Vector2(
					ring_size / ring_tex_size.x,
					ring_size / ring_tex_size.y
				)
		var rot_speed: float = lerp(
			DRAGON_RING_ROTATION_SPEED_BASE,
			DRAGON_RING_ROTATION_SPEED_PEAK,
			ratio
		)
		_dragon_ring_sprite.rotation = elapsed_sec * rot_speed
		var ring_alpha: float = 0.18 + ratio * 0.62
		if enraged:
			ring_alpha = min(1.0, ring_alpha + 0.10)
		ring_alpha *= 0.55 + 0.45 * quality_scale
		_dragon_ring_sprite.modulate = Color(1.0, 1.0, 1.0, clamp(ring_alpha, 0.0, 1.0))
		_dragon_ring_sprite.visible = true
		if _dragon_ring_material != null:
			_dragon_ring_material.set_shader_parameter("elapsed", elapsed_sec)
			_dragon_ring_material.set_shader_parameter("intensity", 0.85 + ratio * 0.45)


func _build_children() -> void:
	if _additive_material == null:
		_additive_material = _make_additive_material()

	if _heat_sprite == null:
		_heat_sprite = Sprite2D.new()
		_heat_sprite.name = "InfernoChargeHeatCore"
		_heat_sprite.centered = true
		_heat_sprite.texture = _get_flame_core_texture()
		_heat_sprite.material = build_flame_material("hongryun_flame_charge")
		_heat_sprite.visible = false
		_heat_sprite.z_index = 0
		_get_fx_layer_root().add_child(_heat_sprite)
		_heat_material = _heat_sprite.material as ShaderMaterial
		_current_preset = "hongryun_flame_charge"

	if _dragon_ring_sprite == null:
		_dragon_ring_sprite = Sprite2D.new()
		_dragon_ring_sprite.name = "InfernoChargeDragonRing"
		_dragon_ring_sprite.centered = true
		_dragon_ring_sprite.texture = _get_dragon_ring_texture()
		_dragon_ring_sprite.material = build_flame_material("hongryun_flame_dragon_ring")
		_dragon_ring_sprite.visible = false
		_dragon_ring_sprite.z_index = 1
		_get_fx_layer_root().add_child(_dragon_ring_sprite)
		_dragon_ring_material = _dragon_ring_sprite.material as ShaderMaterial

	if _ember_particles == null:
		_ember_particles = GPUParticles2D.new()
		_ember_particles.name = "InfernoChargeEmberParticles"
		_ember_particles.amount = EMBER_PARTICLE_AMOUNT
		_ember_particles.lifetime = 0.65
		_ember_particles.one_shot = false
		_ember_particles.explosiveness = 0.0
		_ember_particles.randomness = 0.92
		_ember_particles.fixed_fps = PARTICLE_FIXED_FPS
		_ember_particles.local_coords = true
		_ember_particles.visibility_rect = Rect2(-220.0, -220.0, 440.0, 440.0)
		_ember_particles.texture = ImpactFlareTextureCache.get_sparkle_texture()
		_ember_particles.material = _additive_material
		_ember_particles.process_material = _build_inward_ember_material()
		_ember_particles.emitting = false
		_ember_particles.z_index = 2
		_get_fx_layer_root().add_child(_ember_particles)


func _make_additive_material() -> ShaderMaterial:
	return ClipMaterial.build_material(true)


static func _build_inward_ember_material() -> ParticleProcessMaterial:
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0.0, 0.0, 0.0)
	mat.spread = 180.0
	mat.gravity = Vector3.ZERO
	mat.initial_velocity_min = 0.0
	mat.initial_velocity_max = 12.0
	# Negative radial accel = pull inward toward emission center.
	mat.radial_accel_min = -180.0
	mat.radial_accel_max = -100.0
	mat.tangential_accel_min = -60.0
	mat.tangential_accel_max = 60.0
	mat.damping_min = 12.0
	mat.damping_max = 38.0
	mat.scale_min = 0.022
	mat.scale_max = 0.060
	mat.color = Color(1.0, 0.46, 0.16, 0.62)
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	mat.emission_ring_axis = Vector3(0.0, 0.0, 1.0)
	mat.emission_ring_radius = 86.0
	mat.emission_ring_inner_radius = 62.0
	mat.emission_ring_height = 0.0
	return mat


# Procedural radial heat field pattern. Produces concentric "flame curl"
# rings the WritheEmber shader can warp into living embers without needing
# a new imagegen PNG. Built once and shared.
static func _get_heat_texture() -> ImageTexture:
	if _heat_texture != null:
		return _heat_texture
	var size := HEAT_TEXTURE_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center: float = (float(size) - 1.0) * 0.5
	var max_dist: float = max(1.0, center)
	for y in range(size):
		var dy: float = (float(y) - center) / max_dist
		for x in range(size):
			var dx: float = (float(x) - center) / max_dist
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist >= 1.0:
				image.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
				continue
			# Concentric ring pattern with falloff toward edge.
			var rings: float = 0.5 + 0.5 * sin(dist * 14.0 - 1.2)
			rings = pow(rings, 1.6)
			# Soft outer falloff so corners are clean and rotation/scale
			# does not bake square fringes.
			var radial_falloff: float = pow(max(0.0, 1.0 - dist), 1.4)
			# Hot core bias keeps the center bright before the shader warps.
			var core: float = pow(max(0.0, 1.0 - dist * 1.8), 2.0) * 0.85
			var alpha: float = clamp(rings * radial_falloff * 0.78 + core, 0.0, 1.0)
			var r: float = 1.0
			var g: float = clamp(0.18 + 0.50 * radial_falloff + 0.25 * core, 0.0, 1.0)
			var b: float = clamp(0.05 + 0.15 * core, 0.0, 1.0)
			image.set_pixel(x, y, Color(r, g, b, alpha))
	_heat_texture = ImageTexture.create_from_image(image)
	return _heat_texture


# Procedural dragon scale ring pattern. Diamond tessellation tiled angularly
# (18 cells) across a thin ring band (radius 0.32~0.95), with inner/outer
# alpha falloff so the WritheEmber shader can warp the scale edges without
# baked square fringes. Rotated and scale-compressed by _apply_state.
static func _get_dragon_ring_texture() -> ImageTexture:
	if _dragon_ring_texture != null:
		return _dragon_ring_texture
	var size := DRAGON_RING_TEXTURE_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center: float = (float(size) - 1.0) * 0.5
	var max_dist: float = max(1.0, center)
	for y in range(size):
		var dy: float = (float(y) - center) / max_dist
		for x in range(size):
			var dx: float = (float(x) - center) / max_dist
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist < 0.32 or dist > 0.95:
				image.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
				continue
			var angle: float = atan2(dy, dx)
			var radial_band: float = clamp((dist - 0.32) / 0.63, 0.0, 1.0)
			var scale_idx: float = floor(radial_band * 4.0)
			var scale_phase_angular: float = angle * 18.0 + scale_idx * PI * 0.5
			var local_angular: float = fposmod(scale_phase_angular, TAU) / TAU
			var local_radial: float = fposmod(radial_band * 4.0, 1.0)
			var dxx: float = local_angular - 0.5
			var dyy: float = local_radial - 0.5
			var diamond: float = 1.0 - (abs(dxx) + abs(dyy)) * 2.2
			diamond = clamp(diamond, 0.0, 1.0)
			diamond = pow(diamond, 1.6)
			var inner_falloff: float = clamp((dist - 0.32) / 0.08, 0.0, 1.0)
			var outer_falloff: float = clamp((0.95 - dist) / 0.10, 0.0, 1.0)
			var ring_alpha: float = diamond * inner_falloff * outer_falloff
			# Core glow band so middle of the ring reads hottest.
			var core_band: float = 1.0 - abs(radial_band - 0.5) * 2.0
			core_band = clamp(core_band, 0.0, 1.0)
			ring_alpha *= 0.55 + 0.45 * core_band
			var r: float = 1.0
			var g: float = clamp(0.42 + 0.38 * core_band, 0.0, 1.0)
			var b: float = clamp(0.08 + 0.12 * (1.0 - core_band), 0.0, 1.0)
			image.set_pixel(x, y, Color(r, g, b, ring_alpha))
	_dragon_ring_texture = ImageTexture.create_from_image(image)
	return _dragon_ring_texture


# ---------------------------------------------------------------------------
# 홍련 전용 화염 셰이더 재료 팩토리
# ---------------------------------------------------------------------------
# 세 호스트(charge / trail / burst)가 같은 Shader 인스턴스 하나를 공유한다.
# 같은 셰이더 = 같은 PSO. 프리셋은 유니폼 테이블일 뿐이라 재컴파일이 없다.


static func get_flame_shader() -> Shader:
	return FlameShader


static func has_flame_preset(preset_name: String) -> bool:
	return FLAME_PRESETS.has(preset_name)


static func apply_flame_preset(mat: ShaderMaterial, preset_name: String) -> void:
	if mat == null:
		return
	if not FLAME_PRESETS.has(preset_name):
		push_warning("Stage5HongryunFlame: unknown preset '%s'" % preset_name)
		return
	var preset: Dictionary = FLAME_PRESETS[preset_name]
	for key in preset:
		mat.set_shader_parameter(key, preset[key])


static func build_flame_material(preset_name: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FlameShader
	apply_flame_preset(mat, preset_name)
	return mat


static func is_flame_material(mat: ShaderMaterial) -> bool:
	return mat != null and mat.shader == FlameShader


# 홍련 전용 화염 연료 필드. 위로 늘어난 좌표계(대류)와 각방향 로브 2겹으로
# "혀"의 씨앗을 굽고, 셰이더가 그 위에서 대류 워프·혀 끝 깎기·잔불을 살린다.
# r은 1.0으로 고정하고 g/b에 화심 깊이를 실어 셰이더의 가중 휘도가 화심과
# 외염을 가를 수 있게 한다. 동심원 링인 `_get_heat_texture()`와는 별개
# 자산이다. 그쪽은 화염병 액티브 아이템이 공유하므로 건드리지 않는다.
static func _get_flame_core_texture() -> ImageTexture:
	if _flame_core_texture != null:
		return _flame_core_texture
	var size := FLAME_CORE_TEXTURE_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center: float = (float(size) - 1.0) * 0.5
	var max_dist: float = max(1.0, center)
	for y in range(size):
		var dy: float = (float(y) - center) / max_dist
		for x in range(size):
			var dx: float = (float(x) - center) / max_dist
			# 위쪽(음의 y)일수록 연료가 더 멀리까지 남는다 = 상승 대류.
			var lift: float = clamp(-dy, 0.0, 1.0)
			var raw_dist: float = sqrt(dx * dx + dy * dy)
			if raw_dist >= 1.0:
				image.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
				continue
			var dist: float = raw_dist / (1.0 + 0.42 * lift)
			var angle: float = atan2(dy, dx)
			# 혀 로브 2겹. 저주파가 큰 혀, 고주파가 그 끝의 갈라짐.
			# 진폭을 키우면 실루엣이 불꽃이 아니라 뾰족한 별이 된다(1차 실창
			# 캡처에서 7각 성형으로 읽혔다). 얕게 눌러 둥근 불덩이를 유지한다.
			var lobes: float = 0.78 + 0.22 * sin(angle * 5.0 + 0.6)
			lobes *= 0.88 + 0.12 * sin(angle * 13.0 - 1.3)
			# 화심은 넓고 완만하게, 외염 몸통은 로브 끝까지 살려야 "불"로
			# 읽힌다. 1차 실창 캡처에서 이 둘이 다 좁아 별처럼 보였다.
			var core: float = pow(max(0.0, 1.0 - dist * 1.75), 1.9)
			var body_edge: float = clamp(
				1.0 - dist / max(0.08, 0.72 + 0.30 * lobes), 0.0, 1.0
			)
			var body: float = pow(body_edge, 1.15)
			var alpha: float = clamp(core * 0.92 + body * 0.86, 0.0, 1.0)
			# 쿼드 모서리에서 알파가 확실히 0 이어야 한다. lift 로 나눈 dist 만
			# 쓰면 위쪽 모서리가 1.0 미만이라 알파가 남고, 셰이더의 외염 알파
			# 감마가 그것을 증폭해 화심 쿼드가 사각형으로 드러난다.
			alpha *= clamp((1.0 - raw_dist) / 0.16, 0.0, 1.0)
			var r: float = 1.0
			var g: float = clamp(0.30 + 0.62 * core + 0.26 * body_edge, 0.0, 1.0)
			var b: float = clamp(0.08 + 0.55 * core, 0.0, 1.0)
			image.set_pixel(x, y, Color(r, g, b, alpha))
	_flame_core_texture = ImageTexture.create_from_image(image)
	return _flame_core_texture


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback


func _ease_in_cubic(t: float) -> float:
	return t * t * t

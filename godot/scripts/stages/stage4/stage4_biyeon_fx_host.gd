extends "res://scripts/core/battle_field_fx_host.gd"

## 청풍검객 비연 3-피스 모듈러 VFX 호스트.
## - 정적 3-피스 텍스처:
##   1) biyeon_vfx_backplate_v1.png (백플레이트: 회오리 눈·소용돌이·바람장막 만다라)
##   2) biyeon_vfx_particle_v1.png  (파티클: MIX 실체 잎사귀 + ADD 기류 불꽃/광휘)
##   3) biyeon_vfx_arc_trail_v1.png (호·트레일: 검풍 초승달·회오리 기류 벽·장막 실크 호)
## - 모션: 공용 WritheEmberMaterial(청풍/혈풍 별도 uniform 프리셋) + GPUParticles2D + Tween 엔벨로프.
## - 블렌드 분리: 빛/기류 광휘=ADD, 실체(잎사귀·먹구름 바닥·횡풍 본체)=MIX.
## - 좌표/클립 계약: _clip(Control, clip_contents=true)이 game_offset + render_scale을 담당하고,
##   자식 노드(Sprite2D/GPUParticles2D)는 playfield_pos + shake 로컬 좌표를 쓴다.

const Assets := preload("res://scripts/stages/stage4/stage4_biyeon_assets.gd")
const State := preload("res://scripts/stages/stage4/stage4_biyeon_state.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const WritheEmberMaterial := preload("res://scripts/effects/writhe_ember_material.gd")

const FIELD_SIZE := Vector2(760.0, 750.0)
const VORTEX_ARC_TIERS := 5
const VEIL_ARC_COUNT := 3
const CROSSWIND_ARC_COUNT := 2

var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)


class RibbonLayer:
	extends Control
	## Draws only the horizontal crosswind flipbook body (MIX) and soft painted ball/floor wakes.
	## No shader swaps or draw_set_transform+IDENTITY shader passes occur here.
	var state: Dictionary = {}
	var shake := Vector2.ZERO
	var field_width := 760.0

	func _c(enraged: bool, calm: Color, crimson: Color) -> Color:
		return crimson if enraged else calm

	func _draw() -> void:
		var clock := float(state.get("clock_sec", 0.0))
		var frame := int(clock * 16.0) % 16
		var enraged_now := bool(state.get("enraged_active", false))
		var wind_red := bool(state.get("wind_enraged", enraged_now))
		var remaining := float(state.get("wind_remaining", 0.0))
		var hit_pulse := clampf(float(state.get("wind_hit_pulse", 0.0)) / State.WIND_HIT_PULSE_DURATION, 0.0, 1.0)
		if remaining > 0.0:
			var warning := remaining > 3.0
			var opacity := 0.28 + (4.0 - remaining) * 0.2 if warning else minf(0.95, 0.72 + hit_pulse * 0.23)
			var direction := int(state.get("wind_direction", 1))
			var band_h := 94.0 + hit_pulse * 14.0
			var rect := Rect2(shake.x, 350.0 + shake.y - band_h * 0.5, field_width, band_h)
			if wind_red:
				draw_rect(Rect2(shake.x, 350.0 + shake.y - band_h * 0.30, field_width, band_h * 0.60), Color(0.68, 0.05, 0.09, opacity * (0.18 if warning else 0.30)))
			var tex := Assets.get_texture("wind")
			if tex != null:
				var src := Assets.fx_region("wind", frame)
				if direction < 0:
					src = Rect2(src.position.x + src.size.x, src.position.y, -src.size.x, src.size.y)
				var mod := Color(1.88, 0.26, 0.22, opacity) if wind_red else Color(0.94, 1.0, 0.96, opacity)
				draw_texture_rect_region(tex, rect, src, mod)
		_draw_vortex_roam_wake()
		_draw_ball_trails()

	func _draw_vortex_roam_wake() -> void:
		var rem := float(state.get("vortex_remaining", 0.0))
		if rem <= 0.0:
			return
		var red := bool(state.get("vortex_enraged", state.get("enraged_active", false)))
		var v_scale := clampf(float(state.get("vortex_scale", 1.0)), 0.15, 1.2)
		var size_mult := clampf(float(state.get("vortex_size_mult", 1.5 if red else 1.0)), 1.0, 1.8)
		var draw_scale := v_scale * size_mult
		var vis := clampf((State.VORTEX_DURATION - rem) / 0.18, 0.0, 1.0) * clampf(rem / State.VORTEX_SHRINK_DURATION, 0.0, 1.0)
		var roam_raw: Variant = state.get("vortex_roam_trail", [])
		if not (roam_raw is Array):
			return
		var pts := PackedVector2Array()
		for item in (roam_raw as Array):
			if item is Vector2:
				pts.append((item as Vector2) + Vector2(0.0, 26.0 * draw_scale) + shake)
		if pts.size() < 2:
			return
		var rcnt := pts.size() - 1
		for ri in range(rcnt):
			var rf := float(ri + 1) / float(rcnt)
			var c_wake := _c(red, Color(0.16, 0.56, 0.50, vis * rf * rf * 0.30), Color(0.76, 0.10, 0.14, vis * rf * rf * 0.36))
			draw_line(pts[ri], pts[ri + 1], c_wake, 28.0 * rf * draw_scale + 4.0, true)

	func _draw_ball_trails() -> void:
		# Soft painted ink-wind ribbon for Crosswind curve
		var trail_raw: Variant = state.get("wind_curve_trail", [])
		var curve_rem := float(state.get("wind_curve_remaining", 0.0))
		var fade_rem := float(state.get("wind_curve_trail_fade", 0.0))
		var alpha_scale := 1.0 if curve_rem > 0.0 else clampf(fade_rem / State.WIND_CURVE_TRAIL_FADE_DURATION, 0.0, 1.0)
		if trail_raw is Array and alpha_scale > 0.01:
			var red := bool(state.get("wind_curve_enraged", state.get("wind_enraged", state.get("enraged_active", false))))
			var pts := PackedVector2Array()
			for item in (trail_raw as Array):
				if item is Vector2:
					pts.append((item as Vector2) + shake)
			if curve_rem > 0.0:
				var live_pos: Vector2 = (state.get("wind_curve_ball_pos", Vector2.ZERO) as Vector2) + shake
				if pts.is_empty() or pts[pts.size() - 1].distance_squared_to(live_pos) > 2.0:
					pts.append(live_pos)
			if pts.size() >= 2:
				var cnt := pts.size() - 1
				for i in range(cnt):
					var f := float(i + 1) / float(cnt)
					var a := f * f * alpha_scale
					draw_line(pts[i], pts[i + 1], _c(red, Color(0.28, 0.86, 0.74, a * 0.42), Color(0.92, 0.14, 0.18, a * 0.52)), 20.0 * f + 3.0, true)
					draw_line(pts[i], pts[i + 1], _c(red, Color(0.92, 1.0, 0.96, a * 0.88), Color(1.0, 0.88, 0.84, a * 0.92)), 4.5 * f + 1.0, true)
		# Soft spiral wake while ball whirls inside Azure Vortex
		var ball_spin_rem := float(state.get("vortex_ball_spin_remaining", 0.0))
		if ball_spin_rem > 0.0:
			var red_v := bool(state.get("vortex_enraged", state.get("enraged_active", false)))
			var btrail_raw: Variant = state.get("vortex_ball_trail", [])
			if btrail_raw is Array:
				var bpts := PackedVector2Array()
				for item in (btrail_raw as Array):
					if item is Vector2:
						bpts.append((item as Vector2) + shake)
				if bpts.size() >= 2:
					var bcnt := bpts.size() - 1
					for bi in range(bcnt):
						var bf := float(bi + 1) / float(bcnt)
						draw_line(bpts[bi], bpts[bi + 1], _c(red_v, Color(0.36, 0.94, 0.82, bf * 0.56), Color(0.96, 0.18, 0.20, bf * 0.64)), 14.0 * bf + 2.0, true)
						draw_line(bpts[bi], bpts[bi + 1], _c(red_v, Color(0.96, 1.0, 0.97, bf * 0.92), Color(1.0, 0.88, 0.84, bf * 0.94)), 4.0 * bf + 1.0, true)


var _clip: Control
var _paint: RibbonLayer
var _fx_root: Node2D

# Shared materials (1-pass WritheEmberMaterial presets + blend-separated particle materials)
var _vortex_shader_mat: ShaderMaterial
var _veil_shader_mat: ShaderMaterial
var _arc_shader_mat: ShaderMaterial
var _add_mat: CanvasItemMaterial
var _mix_mat: CanvasItemMaterial

# Track enraged mode per shader family so presets swap cleanly only on state flip
var _vortex_preset_enraged := false
var _veil_preset_enraged := false
var _arc_preset_enraged := false

# Tween-driven envelopes (entry / exit / impact burst)
var _vortex_env := 0.0
var _veil_env := 0.0
var _deflect_env := 0.0
var _vortex_was_active := false
var _veil_was_active := false
var _last_wind_contacts := -1
var _vortex_tween: Tween
var _veil_tween: Tween
var _deflect_tween: Tween

# Skill 1: Crosswind modular sprites & particles
var _crosswind_arcs: Array[Sprite2D] = []
var _deflect_burst_sprite: Sprite2D
var _ball_spin_arcs: Array[Sprite2D] = []
var _crosswind_leaf_particles: GPUParticles2D
var _crosswind_leaf_mat: ParticleProcessMaterial
var _ball_spark_particles: GPUParticles2D
var _ball_spark_mat: ParticleProcessMaterial

# Skill 2: Azure Vortex modular sprites & particles (3-piece: backplate + arc_trail + particle)
# Foreshortened horizontal discs use a parent Node2D (rotation=0, scale.y=squash) + uniform-scaled spinning Sprite2D child
# so every swirl spins around its true vertical Y-axis in perspective instead of tumbling end-over-end!
var _slash_crescent: Sprite2D
var _slash_beam: Sprite2D
var _slash_gather_pivot: Node2D
var _slash_gather: Sprite2D
var _vortex_ground_pivot: Node2D
var _vortex_ground_mix: Sprite2D
var _vortex_ground_glow: Sprite2D
var _vortex_body_low_pivot: Node2D
var _vortex_body_mix_low: Sprite2D
var _vortex_body_high_pivot: Node2D
var _vortex_body_mix_high: Sprite2D
var _vortex_arc_pivots: Array[Node2D] = []
var _vortex_arc_tiers: Array[Sprite2D] = []
var _toss_cushion_pivots: Array[Node2D] = []
var _toss_cushion_arcs: Array[Sprite2D] = []
var _vortex_leaf_particles: GPUParticles2D
var _vortex_leaf_mat: ParticleProcessMaterial
var _vortex_spark_particles: GPUParticles2D
var _vortex_spark_mat: ParticleProcessMaterial

# Skill 3: Wind Veil modular sprites & particles (3-piece: backplate + arc_trail + particle)
var _veil_backplate_mix: Sprite2D
var _veil_backplate_glow: Sprite2D
var _veil_arcs: Array[Sprite2D] = []
var _veil_updraft_pivot: Node2D
var _veil_updraft_glow: Sprite2D
var _veil_leaf_particles: GPUParticles2D
var _veil_leaf_mat: ParticleProcessMaterial
var _veil_spark_particles: GPUParticles2D
var _veil_spark_mat: ParticleProcessMaterial


func prewarm_node_pipeline() -> void:
	if _clip != null:
		return
	WritheEmberMaterial.prewarm()
	_vortex_shader_mat = WritheEmberMaterial.build_material("biyeon_azure_vortex")
	_veil_shader_mat = WritheEmberMaterial.build_material("biyeon_wind_veil")
	_arc_shader_mat = WritheEmberMaterial.build_material("biyeon_crosswind_arc")
	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_mix_mat = CanvasItemMaterial.new()
	_mix_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_MIX
	_mix_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	_clip = Control.new()
	_clip.name = "BiyeonPlayfieldClip"
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.size = FIELD_SIZE
	add_child(_clip)

	_paint = RibbonLayer.new()
	_paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paint.size = FIELD_SIZE
	_paint.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_clip.add_child(_paint)

	_fx_root = Node2D.new()
	_fx_root.name = "BiyeonModularVfxRoot"
	_fx_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_clip.add_child(_fx_root)

	_build_crosswind_nodes()
	_build_vortex_nodes()
	_build_veil_nodes()

	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	top_level = true
	z_as_relative = false
	z_index = 6
	hide()


func _make_sprite(tex_key: String, mat: Material, z_ord: int, parent: Node = null) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = Assets.get_texture(tex_key)
	sp.material = mat
	sp.centered = true
	sp.z_index = z_ord
	sp.visible = false
	(parent if parent != null else _fx_root).add_child(sp)
	return sp


func _make_persp_pivot(squash_y: float, z_ord: int) -> Node2D:
	var pivot := Node2D.new()
	pivot.scale = Vector2(1.0, squash_y)
	pivot.rotation = 0.0
	pivot.z_index = z_ord
	_fx_root.add_child(pivot)
	return pivot


func _build_crosswind_nodes() -> void:
	for i in range(CROSSWIND_ARC_COUNT):
		_crosswind_arcs.append(_make_sprite("vfx_arc_trail", _arc_shader_mat, 2))
	_deflect_burst_sprite = _make_sprite("vfx_arc_trail", _arc_shader_mat, 7)
	for i in range(2):
		_ball_spin_arcs.append(_make_sprite("vfx_arc_trail", _arc_shader_mat, 8))

	# Crosswind MIX solid bamboo leaves blowing horizontally across the wind plane
	_crosswind_leaf_mat = _make_leaf_particle_material(Vector3(360.0, 0.0, 0.0), Vector3(0.0, 28.0, 0.0), 0.14, 0.26, 220.0)
	_crosswind_leaf_particles = _make_gpu_particles(24, 0.85, _mix_mat, _crosswind_leaf_mat, Rect2(-720.0, -90.0, 1440.0, 180.0), 3)

	# Ball curve / whirl ADD glowing wind motes
	_ball_spark_mat = _make_spark_particle_material(26.0, 85.0, 0.07, 0.16)
	_ball_spark_particles = _make_gpu_particles(26, 0.42, _add_mat, _ball_spark_mat, Rect2(-220.0, -220.0, 440.0, 440.0), 9)


func _build_vortex_nodes() -> void:
	_slash_crescent = _make_sprite("vfx_arc_trail", _arc_shader_mat, 7)
	_slash_beam = _make_sprite("vfx_arc_trail", _arc_shader_mat, 6)
	_slash_gather_pivot = _make_persp_pivot(0.42, 5)
	_slash_gather = _make_sprite("vfx_backplate", _vortex_shader_mat, 0, _slash_gather_pivot)

	# Grounded MIX painted wind shadow/cloud + ADD writhing energy eye (true horizontal floor plane spin!)
	_vortex_ground_pivot = _make_persp_pivot(0.42, 1)
	_vortex_ground_mix = _make_sprite("vfx_backplate", _mix_mat, 0, _vortex_ground_pivot)
	_vortex_ground_glow = _make_sprite("vfx_backplate", _vortex_shader_mat, 1, _vortex_ground_pivot)
	# Volumetric MIX body clouds inside funnel spinning strictly in horizontal cross-sections
	_vortex_body_low_pivot = _make_persp_pivot(0.40, 3)
	_vortex_body_mix_low = _make_sprite("vfx_backplate", _mix_mat, 0, _vortex_body_low_pivot)
	_vortex_body_high_pivot = _make_persp_pivot(0.38, 4)
	_vortex_body_mix_high = _make_sprite("vfx_backplate", _mix_mat, 0, _vortex_body_high_pivot)
	# 5 stacked ADD WritheEmberMaterial calligraphy arc-trail rings orbiting 360° in true horizontal perspective
	for tier in range(VORTEX_ARC_TIERS):
		var pivot := _make_persp_pivot(0.35, 5 + tier)
		_vortex_arc_pivots.append(pivot)
		_vortex_arc_tiers.append(_make_sprite("vfx_arc_trail", _vortex_shader_mat, 0, pivot))
	# 2 painted wind-cushion rings cradling tossed player in true horizontal perspective
	for r in range(2):
		var cpivot := _make_persp_pivot(0.42, 9)
		_toss_cushion_pivots.append(cpivot)
		_toss_cushion_arcs.append(_make_sprite("vfx_arc_trail", _arc_shader_mat, 0, cpivot))

	# Tornado MIX solid tumbling leaves (wide swirl up the funnel)
	_vortex_leaf_mat = _make_leaf_particle_material(Vector3(0.0, -165.0, 0.0), Vector3(0.0, -90.0, 0.0), 0.13, 0.25, 160.0)
	_vortex_leaf_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	_vortex_leaf_mat.emission_ring_radius = 78.0
	_vortex_leaf_mat.emission_ring_inner_radius = 24.0
	_vortex_leaf_mat.emission_ring_height = 40.0
	_vortex_leaf_mat.tangential_accel_min = 190.0
	_vortex_leaf_mat.tangential_accel_max = 310.0
	_vortex_leaf_mat.radial_accel_min = -40.0
	_vortex_leaf_mat.radial_accel_max = 55.0
	_vortex_leaf_particles = _make_gpu_particles(32, 0.92, _mix_mat, _vortex_leaf_mat, Rect2(-260.0, -320.0, 520.0, 420.0), 8)

	# Tornado ADD rising wind-spirit sparks
	_vortex_spark_mat = _make_spark_particle_material(64.0, 145.0, 0.08, 0.18)
	_vortex_spark_mat.gravity = Vector3(0.0, -190.0, 0.0)
	_vortex_spark_mat.tangential_accel_min = 160.0
	_vortex_spark_mat.tangential_accel_max = 260.0
	_vortex_spark_particles = _make_gpu_particles(28, 0.68, _add_mat, _vortex_spark_mat, Rect2(-240.0, -320.0, 480.0, 400.0), 9)


func _build_veil_nodes() -> void:
	_veil_backplate_mix = _make_sprite("vfx_backplate", _mix_mat, 2)
	_veil_backplate_glow = _make_sprite("vfx_backplate", _veil_shader_mat, 3)
	for k in range(VEIL_ARC_COUNT):
		_veil_arcs.append(_make_sprite("vfx_arc_trail", _veil_shader_mat, 5 + k))
	_veil_updraft_pivot = _make_persp_pivot(0.38, 4)
	_veil_updraft_glow = _make_sprite("vfx_backplate", _veil_shader_mat, 0, _veil_updraft_pivot)

	# Veil MIX graceful drifting leaves around Biyeon
	_veil_leaf_mat = _make_leaf_particle_material(Vector3(0.0, 45.0, 0.0), Vector3(0.0, 35.0, 0.0), 0.10, 0.19, 130.0)
	_veil_leaf_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	_veil_leaf_mat.emission_ring_radius = 58.0
	_veil_leaf_mat.emission_ring_inner_radius = 30.0
	_veil_leaf_mat.tangential_accel_min = 120.0
	_veil_leaf_mat.tangential_accel_max = 190.0
	_veil_leaf_particles = _make_gpu_particles(18, 0.82, _mix_mat, _veil_leaf_mat, Rect2(-160.0, -140.0, 320.0, 280.0), 6)

	# Veil ADD brisk updraft sparks selling +50% haste flight
	_veil_spark_mat = _make_spark_particle_material(42.0, 110.0, 0.06, 0.14)
	_veil_spark_mat.gravity = Vector3(0.0, -135.0, 0.0)
	_veil_spark_particles = _make_gpu_particles(20, 0.56, _add_mat, _veil_spark_mat, Rect2(-140.0, -160.0, 280.0, 260.0), 7)


func _make_gpu_particles(amt: int, life: float, canvas_mat: Material, proc_mat: ParticleProcessMaterial, vis_rect: Rect2, z_ord: int) -> GPUParticles2D:
	var p := GPUParticles2D.new()
	p.amount = amt
	p.lifetime = life
	p.one_shot = false
	p.explosiveness = 0.0
	p.randomness = 0.78
	p.fixed_fps = 60
	p.local_coords = true
	p.visibility_rect = vis_rect
	p.texture = Assets.get_texture("vfx_particle")
	p.material = canvas_mat
	p.process_material = proc_mat
	p.emitting = false
	p.z_index = z_ord
	_fx_root.add_child(p)
	return p


func _make_leaf_particle_material(dir_vel: Vector3, grav: Vector3, s_min: float, s_max: float, spin_deg: float) -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(320.0, 32.0, 0.0)
	m.direction = dir_vel.normalized() if dir_vel.length_squared() > 0.01 else Vector3(1.0, 0.0, 0.0)
	m.spread = 28.0
	m.initial_velocity_min = maxf(25.0, dir_vel.length() * 0.65)
	m.initial_velocity_max = maxf(55.0, dir_vel.length() * 1.15)
	m.gravity = grav
	m.damping_min = 12.0
	m.damping_max = 38.0
	m.angle_min = -180.0
	m.angle_max = 180.0
	m.angular_velocity_min = -spin_deg
	m.angular_velocity_max = spin_deg
	m.scale_min = s_min
	m.scale_max = s_max
	m.color_ramp = _build_fade_gradient(Color(0.82, 0.98, 0.90, 0.0), Color(0.58, 0.94, 0.82, 0.92), Color(0.32, 0.78, 0.68, 0.0))
	return m


func _make_spark_particle_material(emit_r: float, vel_max: float, s_min: float, s_max: float) -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = emit_r
	m.direction = Vector3(0.0, -1.0, 0.0)
	m.spread = 180.0
	m.initial_velocity_min = vel_max * 0.35
	m.initial_velocity_max = vel_max
	m.gravity = Vector3.ZERO
	m.damping_min = 24.0
	m.damping_max = 60.0
	m.angle_min = -180.0
	m.angle_max = 180.0
	m.angular_velocity_min = -260.0
	m.angular_velocity_max = 260.0
	m.scale_min = s_min
	m.scale_max = s_max
	m.color_ramp = _build_fade_gradient(Color(0.95, 1.0, 0.98, 0.0), Color(0.72, 1.0, 0.92, 0.96), Color(0.24, 0.86, 0.76, 0.0))
	return m


func _build_fade_gradient(c0: Color, c1: Color, c2: Color) -> GradientTexture1D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.22, 0.78, 1.0])
	grad.colors = PackedColorArray([c0, c1, Color(c1.r, c1.g, c1.b, c1.a * 0.75), c2])
	var tex := GradientTexture1D.new()
	tex.gradient = grad
	return tex


func _set_particle_palette(mat: ParticleProcessMaterial, enraged: bool, is_add: bool) -> void:
	if mat == null:
		return
	var ramp := mat.color_ramp as GradientTexture1D
	if ramp == null or ramp.gradient == null:
		return
	var g := ramp.gradient
	if is_add:
		if enraged:
			g.colors = PackedColorArray([Color(1.0, 0.82, 0.74, 0.0), Color(1.0, 0.42, 0.32, 0.98), Color(0.96, 0.16, 0.18, 0.72), Color(0.55, 0.04, 0.10, 0.0)])
		else:
			g.colors = PackedColorArray([Color(0.96, 1.0, 0.98, 0.0), Color(0.72, 1.0, 0.92, 0.96), Color(0.36, 0.94, 0.82, 0.70), Color(0.14, 0.68, 0.62, 0.0)])
	else:
		if enraged:
			g.colors = PackedColorArray([Color(0.98, 0.46, 0.40, 0.0), Color(0.92, 0.22, 0.24, 0.92), Color(0.68, 0.10, 0.16, 0.72), Color(0.42, 0.04, 0.08, 0.0)])
		else:
			g.colors = PackedColorArray([Color(0.84, 0.98, 0.92, 0.0), Color(0.54, 0.92, 0.80, 0.92), Color(0.28, 0.74, 0.64, 0.70), Color(0.16, 0.50, 0.46, 0.0)])


func _ensure_textures_bound() -> void:
	var bp := Assets.get_texture("vfx_backplate")
	var pt := Assets.get_texture("vfx_particle")
	var ar := Assets.get_texture("vfx_arc_trail")
	if _vortex_ground_mix != null and _vortex_ground_mix.texture == null and bp != null:
		for sp in [_slash_gather, _vortex_ground_mix, _vortex_ground_glow, _vortex_body_mix_low, _vortex_body_mix_high, _veil_backplate_mix, _veil_backplate_glow, _veil_updraft_glow]:
			if sp != null:
				sp.texture = bp
	if _deflect_burst_sprite != null and _deflect_burst_sprite.texture == null and ar != null:
		for sp in _crosswind_arcs + _ball_spin_arcs + _vortex_arc_tiers + _toss_cushion_arcs + _veil_arcs + [_deflect_burst_sprite, _slash_crescent, _slash_beam]:
			if sp != null:
				sp.texture = ar
	if _vortex_leaf_particles != null and _vortex_leaf_particles.texture == null and pt != null:
		for p in [_crosswind_leaf_particles, _ball_spark_particles, _vortex_leaf_particles, _vortex_spark_particles, _veil_leaf_particles, _veil_spark_particles]:
			if p != null:
				p.texture = pt


func _sync_shader_presets(wind_red: bool, vortex_red: bool, veil_red: bool, clock: float) -> void:
	if _vortex_shader_mat != null:
		if vortex_red != _vortex_preset_enraged:
			_vortex_preset_enraged = vortex_red
			WritheEmberMaterial.apply_preset(_vortex_shader_mat, "biyeon_azure_vortex_enraged" if vortex_red else "biyeon_azure_vortex")
			_set_particle_palette(_vortex_leaf_mat, vortex_red, false)
			_set_particle_palette(_vortex_spark_mat, vortex_red, true)
		_vortex_shader_mat.set_shader_parameter("elapsed", clock)
	if _veil_shader_mat != null:
		if veil_red != _veil_preset_enraged:
			_veil_preset_enraged = veil_red
			WritheEmberMaterial.apply_preset(_veil_shader_mat, "biyeon_wind_veil_enraged" if veil_red else "biyeon_wind_veil")
			_set_particle_palette(_veil_leaf_mat, veil_red, false)
			_set_particle_palette(_veil_spark_mat, veil_red, true)
		_veil_shader_mat.set_shader_parameter("elapsed", clock)
	if _arc_shader_mat != null:
		var arc_red := wind_red or vortex_red
		if arc_red != _arc_preset_enraged:
			_arc_preset_enraged = arc_red
			WritheEmberMaterial.apply_preset(_arc_shader_mat, "biyeon_crosswind_arc_enraged" if arc_red else "biyeon_crosswind_arc")
			_set_particle_palette(_crosswind_leaf_mat, wind_red, false)
			_set_particle_palette(_ball_spark_mat, arc_red, true)
		_arc_shader_mat.set_shader_parameter("elapsed", clock)


func _drive_tween_envelopes(vortex_active: bool, veil_active: bool, wind_deflections: Array) -> void:
	if vortex_active != _vortex_was_active:
		_vortex_was_active = vortex_active
		if _vortex_tween != null and _vortex_tween.is_valid():
			_vortex_tween.kill()
		if is_inside_tree():
			_vortex_tween = create_tween()
			_vortex_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if vortex_active else Tween.EASE_IN)
			_vortex_tween.tween_property(self, "_vortex_env", 1.0 if vortex_active else 0.0, 0.24 if vortex_active else 0.22)
		else:
			_vortex_env = 1.0 if vortex_active else 0.0
	elif vortex_active and _vortex_env < 0.01:
		_vortex_env = 1.0

	if veil_active != _veil_was_active:
		_veil_was_active = veil_active
		if _veil_tween != null and _veil_tween.is_valid():
			_veil_tween.kill()
		if is_inside_tree():
			_veil_tween = create_tween()
			_veil_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if veil_active else Tween.EASE_IN)
			_veil_tween.tween_property(self, "_veil_env", 1.0 if veil_active else 0.0, 0.26 if veil_active else 0.24)
		else:
			_veil_env = 1.0 if veil_active else 0.0
	elif veil_active and _veil_env < 0.01:
		_veil_env = 1.0

	var deflect_count := wind_deflections.size()
	if deflect_count > 0 and deflect_count != _last_wind_contacts:
		_last_wind_contacts = deflect_count
		if _deflect_tween != null and _deflect_tween.is_valid():
			_deflect_tween.kill()
		_deflect_env = 1.0
		if is_inside_tree():
			_deflect_tween = create_tween()
			_deflect_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_deflect_tween.tween_property(self, "_deflect_env", 0.0, State.WIND_DEFLECT_FX_DURATION)
	elif deflect_count == 0:
		_last_wind_contacts = 0


func _update_modular_nodes(bstate: Dictionary, shake: Vector2, fw: float) -> void:
	_ensure_textures_bound()
	var clock := float(bstate.get("clock_sec", 0.0))
	var enraged_now := bool(bstate.get("enraged_active", false))
	var wind_red := bool(bstate.get("wind_enraged", enraged_now))
	var vortex_red := bool(bstate.get("vortex_enraged", enraged_now))
	var veil_red := bool(bstate.get("veil_enraged", enraged_now))
	_sync_shader_presets(wind_red, vortex_red, veil_red, clock)

	var wind_rem := float(bstate.get("wind_remaining", 0.0))
	var deflections: Array = bstate.get("wind_deflections", []) as Array if bstate.get("wind_deflections", []) is Array else []
	var vortex_rem := float(bstate.get("vortex_remaining", 0.0))
	var veil_rem := float(bstate.get("veil_remaining", 0.0))
	var veil_off_y := float(bstate.get("veil_offset_y", 0.0))
	_drive_tween_envelopes(vortex_rem > 0.0, veil_rem > 0.0 or veil_off_y > 2.0, deflections)

	_update_crosswind_nodes(bstate, shake, fw, clock, wind_rem, wind_red, deflections)
	_update_vortex_nodes(bstate, shake, fw, clock, vortex_rem, vortex_red)
	_update_veil_nodes(bstate, shake, fw, clock, veil_rem, veil_off_y, veil_red)


func _update_crosswind_nodes(bstate: Dictionary, shake: Vector2, fw: float, clock: float, wind_rem: float, wind_red: bool, deflections: Array) -> void:
	var dir := float(int(bstate.get("wind_direction", 1)))
	var hit_pulse := clampf(float(bstate.get("wind_hit_pulse", 0.0)) / State.WIND_HIT_PULSE_DURATION, 0.0, 1.0)
	var wind_active := wind_rem > 0.0 and wind_rem <= State.WIND_DURATION
	var wind_warn := wind_rem > State.WIND_DURATION
	if _arc_shader_mat != null:
		_arc_shader_mat.set_shader_parameter("intensity", 1.15 + hit_pulse * 0.55 + (0.25 if wind_red else 0.0))

	# 2 flowing painted sword-wind arcs gliding across the crosswind band (ADD)
	for i in range(_crosswind_arcs.size()):
		var sp := _crosswind_arcs[i]
		if wind_rem > 0.0:
			var cycle := fmod(clock * (1.25 if wind_red else 0.92) + float(i) * 0.5, 1.0)
			var x_pos := lerpf(-120.0, fw + 120.0, cycle) if dir > 0.0 else lerpf(fw + 120.0, -120.0, cycle)
			var y_pos := 350.0 + sin(clock * 6.0 + float(i) * 2.4) * 14.0
			var a := sin(cycle * PI) * (0.34 if wind_warn else (0.72 + hit_pulse * 0.25))
			sp.visible = true
			sp.position = Vector2(x_pos, y_pos) + shake
			sp.scale = Vector2(dir * (0.78 + float(i) * 0.16), 0.36 + hit_pulse * 0.08)
			sp.rotation = dir * -0.06
			sp.modulate = Color(1.0, 1.0, 1.0, a)
		else:
			sp.visible = false

	# Crosswind MIX bamboo leaves streaming along the wind plane
	if _crosswind_leaf_particles != null:
		_crosswind_leaf_particles.position = Vector2(fw * 0.5, 350.0) + shake
		if _crosswind_leaf_mat != null:
			_crosswind_leaf_mat.emission_box_extents = Vector3(fw * 0.48, 30.0, 0.0)
			_crosswind_leaf_mat.direction = Vector3(dir, 0.0, 0.0)
			_crosswind_leaf_mat.initial_velocity_min = 320.0 if wind_red else 230.0
			_crosswind_leaf_mat.initial_velocity_max = 520.0 if wind_red else 380.0
		_crosswind_leaf_particles.emitting = wind_active

	# Deflection impact burst sprite (Tween-driven scale & fade)
	if _deflect_burst_sprite != null:
		if not deflections.is_empty():
			var d: Dictionary = deflections[deflections.size() - 1]
			var d_dur := maxf(0.001, float(d.get("duration", State.WIND_DEFLECT_FX_DURATION)))
			var d_rem := clampf(float(d.get("remaining", 0.0)), 0.0, d_dur)
			var t := 1.0 - d_rem / d_dur
			var fade := maxf(_deflect_env, (1.0 - t) * (1.0 - t * 0.2))
			var d_dir := float(int(d.get("direction", 1)))
			var d_pos: Vector2 = (d.get("pos", Vector2.ZERO) as Vector2) + shake
			_deflect_burst_sprite.visible = fade > 0.02
			_deflect_burst_sprite.position = d_pos + Vector2(d_dir * (18.0 + t * 88.0), 0.0)
			_deflect_burst_sprite.scale = Vector2(d_dir * (0.48 + t * 0.62), 0.44 + t * 0.28)
			_deflect_burst_sprite.rotation = d_dir * (-0.20 + t * 0.22)
			_deflect_burst_sprite.modulate = Color(1.0, 1.0, 1.0, fade * 0.96)
		else:
			_deflect_burst_sprite.visible = false

	# Ball English spin arcs (2 orbiting calligraphic crescents hugging curving ball)
	var curve_rem := float(bstate.get("wind_curve_remaining", 0.0))
	var curve_dur := maxf(0.001, float(bstate.get("wind_curve_duration", State.WIND_CURVE_DURATION)))
	var ball_spin_rem := float(bstate.get("vortex_ball_spin_remaining", 0.0))
	if curve_rem > 0.0:
		var life := clampf(curve_rem / curve_dur, 0.0, 1.0)
		var bpos: Vector2 = (bstate.get("wind_curve_ball_pos", Vector2.ZERO) as Vector2) + shake
		var cdir := float(int(bstate.get("wind_curve_direction", 1)))
		for i in range(_ball_spin_arcs.size()):
			var sp := _ball_spin_arcs[i]
			sp.visible = true
			sp.position = bpos
			sp.rotation = clock * (24.0 if wind_red else 18.0) * cdir + float(i) * PI
			sp.scale = Vector2(cdir * (0.24 + (1.0 - life) * 0.08), 0.22 + (1.0 - life) * 0.06)
			sp.modulate = Color(1.0, 1.0, 1.0, life * 0.94)
		if _ball_spark_particles != null:
			_ball_spark_particles.position = bpos
			_ball_spark_particles.emitting = true
	elif ball_spin_rem > 0.0:
		var vbpos: Vector2 = (bstate.get("vortex_ball_pos", Vector2.ZERO) as Vector2) + shake
		for sp in _ball_spin_arcs:
			sp.visible = false
		if _ball_spark_particles != null:
			_ball_spark_particles.position = vbpos
			_ball_spark_particles.emitting = true
	else:
		for sp in _ball_spin_arcs:
			sp.visible = false
		if _ball_spark_particles != null:
			_ball_spark_particles.emitting = false


func _update_vortex_nodes(bstate: Dictionary, shake: Vector2, fw: float, clock: float, rem: float, red: bool) -> void:
	var pos: Vector2 = (bstate.get("vortex_pos", Vector2(fw * 0.5, State.VORTEX_Y)) as Vector2) + shake
	var bpos: Vector2 = (bstate.get("veil_boss_pos", Vector2(fw * 0.5 - 50.0, 25.0)) as Vector2) + shake
	var bsize: Vector2 = bstate.get("veil_boss_size", Vector2(100.0, 40.0)) as Vector2

	# 1) Downward sword slash crescent & beam before tornado ignition
	var slash_rem := float(bstate.get("vortex_slash_remaining", 0.0))
	if slash_rem > 0.0:
		var t := clampf(1.0 - slash_rem / State.VORTEX_SLASH_DURATION, 0.0, 1.0)
		var fade := sin(t * PI)
		var origin := bpos + Vector2(bsize.x * 0.5, bsize.y + 30.0)
		var to_target := pos - origin
		var slash_scale := 1.20 if red else 1.0
		_slash_crescent.visible = true
		_slash_crescent.position = origin + Vector2(0.0, 22.0 + t * 26.0)
		_slash_crescent.rotation = -0.75 + t * 1.65
		_slash_crescent.scale = Vector2(0.62 + t * 0.42, 0.58 + t * 0.25) * slash_scale
		_slash_crescent.modulate = Color(1.0, 1.0, 1.0, fade * 0.95)

		_slash_beam.visible = true
		var beam_len := maxf(40.0, to_target.length() * clampf(t * 1.55, 0.0, 1.0))
		_slash_beam.position = origin + to_target.normalized() * (beam_len * 0.5)
		_slash_beam.rotation = to_target.angle()
		_slash_beam.scale = Vector2(beam_len / 410.0, (0.34 if red else 0.26) * fade + 0.06)
		_slash_beam.modulate = Color(1.0, 1.0, 1.0, fade * 0.90)

		_slash_gather.visible = true
		_slash_gather_pivot.position = pos + Vector2(0.0, 26.0)
		_slash_gather_pivot.rotation = 0.0
		_slash_gather_pivot.scale = Vector2(1.0, 0.42)
		_slash_gather.position = Vector2.ZERO
		_slash_gather.rotation = clock * 10.0
		var gs := lerpf(0.65 if red else 0.48, 0.18, t)
		_slash_gather.scale = Vector2(gs, gs)
		_slash_gather.modulate = Color(1.0, 1.0, 1.0, fade * 0.88)
	else:
		_slash_crescent.visible = false
		_slash_beam.visible = false
		_slash_gather.visible = false

	# 2) Roaming 3-piece modular tornado (grows from left/right floor, 1.5x giant crimson when enraged!)
	if rem > 0.0:
		var enter := clampf((State.VORTEX_DURATION - rem) / 0.18, 0.0, 1.0)
		var exit_fade := clampf(rem / State.VORTEX_SHRINK_DURATION, 0.0, 1.0)
		var vis := enter * exit_fade * maxf(0.25, _vortex_env)
		var size_mult := clampf(float(bstate.get("vortex_size_mult", 1.5 if red else 1.0)), 1.0, 1.8)
		var v_scale := clampf(float(bstate.get("vortex_scale", 1.0)), 0.15, 1.2)
		var draw_scale := v_scale * size_mult
		var funnel_h := 148.0 * draw_scale
		if _vortex_shader_mat != null:
			_vortex_shader_mat.set_shader_parameter("intensity", (1.35 if red else 1.15) * (0.70 + 0.30 * v_scale))

		# Ground vortex eye: parent stays flat horizontal (rotation=0, scale.y=0.42),
		# children spin uniformly (1:1) around true vertical axis -> real in-plane floor self-rotation!
		var ground_pos := pos + Vector2(0.0, 28.0 * draw_scale)
		var base_s := 0.58 * draw_scale
		_vortex_ground_pivot.position = ground_pos
		_vortex_ground_pivot.rotation = 0.0
		_vortex_ground_pivot.scale = Vector2(1.0, 0.42)

		_vortex_ground_mix.visible = true
		_vortex_ground_mix.position = Vector2.ZERO
		_vortex_ground_mix.rotation = clock * 6.5
		_vortex_ground_mix.scale = Vector2(base_s * 1.12, base_s * 1.12)
		_vortex_ground_mix.modulate = Color(0.58, 0.08, 0.12, vis * 0.58) if red else Color(0.14, 0.46, 0.42, vis * 0.52)

		_vortex_ground_glow.visible = true
		_vortex_ground_glow.position = Vector2.ZERO
		_vortex_ground_glow.rotation = clock * 10.2
		_vortex_ground_glow.scale = Vector2(base_s * 1.02, base_s * 1.02)
		_vortex_ground_glow.modulate = Color(1.0, 1.0, 1.0, vis * 0.88)

		# Volumetric MIX painted funnel body clouds spinning cleanly in horizontal cross-section planes
		_vortex_body_low_pivot.position = pos + Vector2(sin(clock * 8.0) * 5.0 * draw_scale, -funnel_h * 0.22)
		_vortex_body_low_pivot.rotation = 0.0
		_vortex_body_low_pivot.scale = Vector2(1.0, 0.40)
		_vortex_body_mix_low.visible = true
		_vortex_body_mix_low.position = Vector2.ZERO
		_vortex_body_mix_low.rotation = clock * 8.4
		_vortex_body_mix_low.scale = Vector2(0.46 * draw_scale, 0.46 * draw_scale)
		_vortex_body_mix_low.modulate = Color(0.72, 0.14, 0.18, vis * 0.44) if red else Color(0.24, 0.68, 0.60, vis * 0.40)

		_vortex_body_high_pivot.position = pos + Vector2(sin(clock * 7.2 + 1.8) * 9.0 * draw_scale, -funnel_h * 0.66)
		_vortex_body_high_pivot.rotation = 0.0
		_vortex_body_high_pivot.scale = Vector2(1.0, 0.36)
		_vortex_body_mix_high.visible = true
		_vortex_body_mix_high.position = Vector2.ZERO
		_vortex_body_mix_high.rotation = clock * 6.8
		_vortex_body_mix_high.scale = Vector2(0.68 * draw_scale, 0.68 * draw_scale)
		_vortex_body_mix_high.modulate = Color(0.82, 0.18, 0.20, vis * 0.40) if red else Color(0.32, 0.78, 0.68, vis * 0.36)

		# 5 stacked ADD WritheEmberMaterial calligraphy arc-trail rings orbiting 360° inside horizontal perspective planes
		for tier in range(_vortex_arc_tiers.size()):
			var pivot := _vortex_arc_pivots[tier]
			var sp := _vortex_arc_tiers[tier]
			var frac := float(tier) / float(maxi(1, _vortex_arc_tiers.size() - 1))
			var sway := sin(clock * 9.2 + frac * 3.6) * (4.0 + frac * 11.0) * draw_scale
			var cy := pos.y + 20.0 * draw_scale - frac * funnel_h
			var ring_s := lerpf(0.30, 0.72, frac) * draw_scale
			var spin_speed := lerpf(13.5, 8.2, frac)
			pivot.position = Vector2(pos.x + sway, cy)
			pivot.rotation = 0.0
			pivot.scale = Vector2(1.0, lerpf(0.38, 0.32, frac))
			sp.visible = true
			sp.position = Vector2.ZERO
			# vfx_arc_trail is 512x256 (2:1): scale (ring_s, ring_s*2.0) makes it exact 1:1 circular in child space before parent squash!
			sp.rotation = clock * spin_speed + frac * 2.35
			sp.scale = Vector2(ring_s, ring_s * 2.0)
			sp.modulate = Color(1.0, 1.0, 1.0, vis * (0.62 + frac * 0.28))

		# Tornado MIX leaves + ADD sparks follow the live roaming funnel
		if _vortex_leaf_particles != null:
			_vortex_leaf_particles.position = pos + Vector2(0.0, 14.0 * draw_scale)
			if _vortex_leaf_mat != null:
				_vortex_leaf_mat.emission_ring_radius = 84.0 * draw_scale
				_vortex_leaf_mat.emission_ring_inner_radius = 22.0 * draw_scale
			_vortex_leaf_particles.emitting = true
		if _vortex_spark_particles != null:
			_vortex_spark_particles.position = pos + Vector2(0.0, 10.0 * draw_scale)
			if _vortex_spark_mat != null:
				_vortex_spark_mat.emission_sphere_radius = 58.0 * draw_scale
			_vortex_spark_particles.emitting = true
	else:
		for sp in [_vortex_ground_mix, _vortex_ground_glow, _vortex_body_mix_low, _vortex_body_mix_high] + _vortex_arc_tiers:
			if sp != null:
				sp.visible = false
		if _vortex_leaf_particles != null:
			_vortex_leaf_particles.emitting = false
		if _vortex_spark_particles != null:
			_vortex_spark_particles.emitting = false

	# 3) Painted wind cushion arcs cradling the airborne tossed player
	var toss_rem := float(bstate.get("vortex_player_toss_remaining", 0.0))
	var toss_dur := maxf(0.01, float(bstate.get("vortex_player_toss_duration", State.VORTEX_PLAYER_TOSS_DURATION)))
	if toss_rem > 0.0:
		var toss_life := clampf(toss_rem / toss_dur, 0.0, 1.0)
		var ppos: Vector2 = (bstate.get("vortex_player_toss_pos", Vector2.ZERO) as Vector2) + shake + Vector2(77.5, 28.0)
		for i in range(_toss_cushion_arcs.size()):
			var cpivot := _toss_cushion_pivots[i]
			var sp := _toss_cushion_arcs[i]
			cpivot.position = ppos + Vector2(0.0, 8.0 - float(i) * 12.0)
			cpivot.rotation = 0.0
			cpivot.scale = Vector2(1.0, 0.42)
			sp.visible = true
			sp.position = Vector2.ZERO
			sp.rotation = clock * (11.0 if i == 0 else 8.5) + float(i) * PI
			var cs := 0.28 + float(i) * 0.06
			sp.scale = Vector2(cs, cs * 2.0)
			sp.modulate = Color(1.0, 1.0, 1.0, toss_life * 0.86)
	else:
		for sp in _toss_cushion_arcs:
			sp.visible = false


func _update_veil_nodes(bstate: Dictionary, shake: Vector2, fw: float, clock: float, rem: float, offset_y: float, red: bool) -> void:
	var active := rem > 0.0 or offset_y > 2.0
	if active:
		var vis := (clampf(rem / 0.35, 0.0, 1.0) if rem > 0.0 else clampf(offset_y / 32.0, 0.0, 1.0)) * maxf(0.25, _veil_env)
		var bpos: Vector2 = (bstate.get("veil_boss_pos", Vector2(fw * 0.5 - 50.0, 25.0)) as Vector2) + shake
		var bsize: Vector2 = bstate.get("veil_boss_size", Vector2(100.0, 40.0)) as Vector2
		var center := bpos + Vector2(bsize.x * 0.5, bsize.y + 6.0)
		var feet := bpos + Vector2(bsize.x * 0.5, bsize.y + 46.0)
		if _veil_shader_mat != null:
			_veil_shader_mat.set_shader_parameter("intensity", 0.98 if red else 0.84)

		var breath := 1.0 + sin(clock * 6.4) * 0.05
		# Painted wind mandala backplate framing Biyeon without washing out her silhouette
		_veil_backplate_mix.visible = true
		_veil_backplate_mix.position = center
		_veil_backplate_mix.rotation = clock * 2.8
		_veil_backplate_mix.scale = Vector2.ONE * (0.38 * breath)
		_veil_backplate_mix.modulate = Color(0.62, 0.08, 0.12, vis * 0.28) if red else Color(0.16, 0.50, 0.44, vis * 0.24)

		_veil_backplate_glow.visible = true
		_veil_backplate_glow.position = center
		_veil_backplate_glow.rotation = -clock * 4.4
		_veil_backplate_glow.scale = Vector2.ONE * (0.40 * breath)
		_veil_backplate_glow.modulate = Color(1.0, 1.0, 1.0, vis * 0.44)

		# 3 orbiting calligraphic wind-silk arcs framing Biyeon cleanly around her perimeter
		for k in range(_veil_arcs.size()):
			var sp := _veil_arcs[k]
			var phase := clock * (7.2 + float(k) * 1.8) + float(k) * (TAU / 3.0)
			var ox := cos(phase) * 42.0
			var oy := sin(phase * 0.85) * 26.0
			sp.visible = true
			sp.position = center + Vector2(ox, oy)
			sp.rotation = phase + (0.45 if k % 2 == 0 else -0.45)
			sp.scale = Vector2((0.28 + float(k) * 0.03) * (1.0 if k % 2 == 0 else -1.0), 0.18 + float(k) * 0.025)
			sp.modulate = Color(1.0, 1.0, 1.0, vis * 0.58)

		# Boot updraft swirling air cushion spinning cleanly in horizontal plane
		_veil_updraft_pivot.position = feet + Vector2(0.0, 10.0)
		_veil_updraft_pivot.rotation = 0.0
		_veil_updraft_pivot.scale = Vector2(1.0, 0.38)
		_veil_updraft_glow.visible = true
		_veil_updraft_glow.position = Vector2.ZERO
		_veil_updraft_glow.rotation = clock * 8.8
		var us := 0.34 * breath
		_veil_updraft_glow.scale = Vector2(us, us)
		_veil_updraft_glow.modulate = Color(1.0, 1.0, 1.0, vis * 0.72)

		# Veil MIX floating leaves + ADD brisk updraft sparks
		if _veil_leaf_particles != null:
			_veil_leaf_particles.position = center
			_veil_leaf_particles.emitting = rem > 0.0
		if _veil_spark_particles != null:
			_veil_spark_particles.position = feet
			_veil_spark_particles.emitting = rem > 0.0
	else:
		for sp in [_veil_backplate_mix, _veil_backplate_glow, _veil_updraft_glow] + _veil_arcs:
			if sp != null:
				sp.visible = false
		if _veil_leaf_particles != null:
			_veil_leaf_particles.emitting = false
		if _veil_spark_particles != null:
			_veil_spark_particles.emitting = false


static func field_size(context: Dictionary) -> Vector2:
	return Vector2(State.width_of(context), float(context.get("height", WidthPolicy.PLAYFIELD_HEIGHT)))


func _apply_field_size(size: Vector2) -> void:
	if not _clip.size.is_equal_approx(size):
		_clip.size = size
	if not _paint.size.is_equal_approx(size):
		_paint.size = size
	_paint.field_width = size.x


func sync_state(context: Dictionary, shake: Vector2) -> void:
	if _paint == null:
		return
	var enabled := int(context.get("current_stage", 0)) == 4 and str(context.get("stage_boss_variant", "")) == "biyeon" and bool(context.get("ball_active", false)) and not bool(context.get("waiting_for_serve", false))
	if not enabled:
		tear_down(false)
		return
	process_mode = Node.PROCESS_MODE_INHERIT
	position = context.get("game_offset", Vector2.ZERO)
	scale = Vector2.ONE * maxf(0.001, float(context.get("render_scale", 1.0)))
	var fsize := field_size(context)
	_apply_field_size(fsize)
	var bstate: Dictionary = context.get("stage4_biyeon", {})
	_paint.state = bstate
	_paint.shake = shake
	_paint.queue_redraw()
	_update_modular_nodes(bstate, shake, fsize.x)
	show()


func tear_down(free_self: bool = false) -> void:
	for tw in [_vortex_tween, _veil_tween, _deflect_tween]:
		if tw != null and tw.is_valid():
			tw.kill()
	_vortex_tween = null
	_veil_tween = null
	_deflect_tween = null
	_vortex_env = 0.0
	_veil_env = 0.0
	_deflect_env = 0.0
	_vortex_was_active = false
	_veil_was_active = false
	_last_wind_contacts = -1
	if _paint != null:
		_paint.state = {}
		_paint.queue_redraw()
	for sp in _crosswind_arcs + _ball_spin_arcs + _vortex_arc_tiers + _toss_cushion_arcs + _veil_arcs + [
		_deflect_burst_sprite, _slash_crescent, _slash_beam, _slash_gather,
		_vortex_ground_mix, _vortex_ground_glow, _vortex_body_mix_low, _vortex_body_mix_high,
		_veil_backplate_mix, _veil_backplate_glow, _veil_updraft_glow,
	]:
		if sp != null:
			sp.visible = false
	for p in [_crosswind_leaf_particles, _ball_spark_particles, _vortex_leaf_particles, _vortex_spark_particles, _veil_leaf_particles, _veil_spark_particles]:
		if p != null:
			p.emitting = false
	super.tear_down(free_self)


func get_debug_state() -> Dictionary:
	return {
		"visible": visible,
		"clip_contents": _clip != null and _clip.clip_contents,
		"clip_size": _clip.size if _clip != null else Vector2.ZERO,
		"field_width": _paint.field_width if _paint != null else 0.0,
		"state_empty": _paint == null or _paint.state.is_empty(),
		"uses_writhe_ember_shader": WritheEmberMaterial.is_material_using_shader(_vortex_shader_mat) and WritheEmberMaterial.is_material_using_shader(_veil_shader_mat) and WritheEmberMaterial.is_material_using_shader(_arc_shader_mat),
		"modular_piece_count": 3,
		"particle_layers": 6,
		"vortex_emitting": _vortex_leaf_particles != null and _vortex_leaf_particles.emitting,
		"veil_emitting": _veil_leaf_particles != null and _veil_leaf_particles.emitting,
	}

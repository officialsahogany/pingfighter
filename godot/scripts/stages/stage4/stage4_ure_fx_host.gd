extends "res://scripts/core/battle_field_fx_host.gd"

## 뇌고장군 우레 3-피스 모듈러 VFX 호스트.
## - 정적 3-피스 텍스처 (모두 중립 백색·은빛 루미넌스 + 알파 마진 + 라디얼/오벌 마스크):
##   1) ure_vfx_backplate_v1.png (백플레이트: 조선 삼태극 뇌고진 만다라·낙뢰 지면 진·충격파 링)
##   2) ure_vfx_particle_v1.png  (파티클: GPUParticles2D용 ADD 번개 파편·스파크 + MIX 먹구름 불씨)
##   3) ure_vfx_arc_trail_v1.png (호·트레일: 수직 낙뢰 기둥·지그재그 점멸 벼락·뇌고진 전격 호)
## - 모션: 공용 WritheEmberMaterial(우레 청금 평시 / 적자 광폭화 별도 uniform 프리셋) + GPUParticles2D + Tween 엔벨로프.
## - 블렌드 분리: 빛/번개/방전=ADD, 실체(뇌고진 먹구름 바닥·지면 진 바탕·먹구름 재)=MIX.
## - 회귀 가드: draw_set_transform+IDENTITY 셰이더 패스 없음(1패스 셰이더만 사용),
##   _clip이 game_offset + render_scale 담당, 지면 원근 링은 부모 피벗 squash + 자식 균일 자전 분리.

const Assets := preload("res://scripts/stages/stage4/stage4_ure_assets.gd")
const State := preload("res://scripts/stages/stage4/stage4_ure_state.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const WritheEmberMaterial := preload("res://scripts/effects/writhe_ember_material.gd")

const FIELD_SIZE := Vector2(760.0, 750.0)
const STRIKE_SLOTS := 8
const RESONANCE_BOLT_SLOTS := 4
const PULSE_SLOTS := 4
const DOMAIN_ARC_COUNT := 4
const PULSE_FORK_COUNT := 4

var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)

var _clip: Control
var _fx_root: Node2D
var _state_empty := true
var _field_width := 760.0

# 1-pass WritheEmberMaterial presets (calm thunder gold-cyan / enraged crimson-violet)
var _bolt_shader_mat: ShaderMaterial
var _arc_shader_mat: ShaderMaterial
var _domain_shader_mat: ShaderMaterial
var _add_mat: CanvasItemMaterial
var _mix_mat: CanvasItemMaterial

var _preset_enraged := false

# Tween-driven envelopes (entry / exit / beat punch / blink snap)
var _domain_env := 0.0
var _beat_env := 0.0
var _blink_env := 0.0
var _domain_was_active := false
var _last_domain_pulses := 0
var _last_blink_flash := 0.0
var _domain_tween: Tween
var _beat_tween: Tween
var _blink_tween: Tween

# Skill 1: 삼박낙뢰 (Pooled 3-piece vertical lightning columns + perspective ground rings)
var _strike_ground_pivots: Array[Node2D] = []
var _strike_ground_mix: Array[Sprite2D] = []
var _strike_ground_glow: Array[Sprite2D] = []
var _strike_bolt_outer: Array[Sprite2D] = []
var _strike_bolt_core: Array[Sprite2D] = []
var _strike_impact_burst: Array[Sprite2D] = []
var _strike_spark_particles: GPUParticles2D
var _strike_spark_mat: ParticleProcessMaterial
var _strike_ember_particles: GPUParticles2D
var _strike_ember_mat: ParticleProcessMaterial

# Skill 2: 뇌전공명 (Charged ball aura + preview tether + up to 3 simultaneous chained zigzag lightning bolts)
var _res_ball_mix: Sprite2D
var _res_ball_glow: Sprite2D
var _res_ball_arcs: Array[Sprite2D] = []
var _res_preview_arc: Sprite2D
var _res_preview_pivot: Node2D
var _res_preview_ring: Sprite2D
var _res_ghost_origins: Array[Sprite2D] = []
var _res_blink_segs_glow: Array = [] # Array[Array[Sprite2D]] (3 bolts x 2 segments)
var _res_blink_segs_core: Array = [] # Array[Array[Sprite2D]] (3 bolts x 2 segments)
var _res_mid_flares: Array[Sprite2D] = []
var _res_end_bursts: Array[Sprite2D] = []
var _res_trail_particles: GPUParticles2D
var _res_trail_mat: ParticleProcessMaterial
var _res_burst_particles: GPUParticles2D
var _res_burst_mat: ParticleProcessMaterial

# Skill 3: 폭풍 뇌고진 (Central rotating Thunder Drum Mandala + 3-beat full-court shockwave pulses)
var _domain_mix_base: Sprite2D
var _domain_glow_outer: Sprite2D
var _domain_glow_inner: Sprite2D
var _domain_core_flare: Sprite2D
var _domain_arcs: Array[Sprite2D] = []
var _pulse_rings: Array[Sprite2D] = []
var _pulse_forks: Array = [] # Array[Array[Sprite2D]]
var _domain_pull_particles: GPUParticles2D
var _domain_pull_mat: ParticleProcessMaterial
var _domain_beat_particles: GPUParticles2D
var _domain_beat_mat: ParticleProcessMaterial
var _domain_ember_mix_particles: GPUParticles2D
var _domain_ember_mix_mat: ParticleProcessMaterial


func prewarm_node_pipeline() -> void:
	if _clip != null:
		return
	WritheEmberMaterial.prewarm()
	_bolt_shader_mat = WritheEmberMaterial.build_material("ure_thunder_bolt")
	_arc_shader_mat = WritheEmberMaterial.build_material("ure_resonance_arc")
	_domain_shader_mat = WritheEmberMaterial.build_material("ure_storm_domain")

	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_mix_mat = CanvasItemMaterial.new()
	_mix_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_MIX
	_mix_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	_clip = Control.new()
	_clip.name = "UrePlayfieldClip"
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.size = FIELD_SIZE
	add_child(_clip)

	_fx_root = Node2D.new()
	_fx_root.name = "UreModularVfxRoot"
	_fx_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_clip.add_child(_fx_root)

	_build_domain_nodes()
	_build_resonance_nodes()
	_build_strike_nodes()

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


func _make_gpu_particles(amount: int, lifetime: float, canvas_mat: Material, proc_mat: ParticleProcessMaterial, vis_rect: Rect2, z_ord: int) -> GPUParticles2D:
	var gp := GPUParticles2D.new()
	gp.texture = Assets.get_texture("vfx_particle")
	gp.material = canvas_mat
	gp.process_material = proc_mat
	gp.amount = amount
	gp.lifetime = lifetime
	gp.preprocess = 0.0
	gp.local_coords = false
	gp.emitting = false
	gp.visible = false
	gp.visibility_rect = vis_rect
	gp.z_index = z_ord
	_fx_root.add_child(gp)
	return gp


func _make_spark_mat(vel_min: float, vel_max: float, scale_min: float, scale_max: float, spread_deg: float = 180.0) -> ParticleProcessMaterial:
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0.0, -1.0, 0.0)
	mat.spread = spread_deg
	mat.gravity = Vector3.ZERO
	mat.initial_velocity_min = vel_min
	mat.initial_velocity_max = vel_max
	mat.angular_velocity_min = -320.0
	mat.angular_velocity_max = 320.0
	mat.scale_min = scale_min
	mat.scale_max = scale_max
	mat.damping_min = 35.0
	mat.damping_max = 90.0
	mat.color_ramp = _build_spark_gradient(false)
	return mat


func _make_ember_mix_mat(vel_min: float, vel_max: float, scale_min: float, scale_max: float) -> ParticleProcessMaterial:
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0.0, -1.0, 0.0)
	mat.spread = 180.0
	mat.gravity = Vector3(0.0, -40.0, 0.0)
	mat.initial_velocity_min = vel_min
	mat.initial_velocity_max = vel_max
	mat.angular_velocity_min = -180.0
	mat.angular_velocity_max = 180.0
	mat.scale_min = scale_min
	mat.scale_max = scale_max
	mat.color_ramp = _build_ember_mix_gradient(false)
	return mat


func _build_spark_gradient(enraged: bool) -> GradientTexture1D:
	var g := Gradient.new()
	if enraged:
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.65, 1.0])
		g.colors = PackedColorArray([
			Color(1.00, 0.94, 0.88, 0.0),
			Color(1.00, 0.36, 0.34, 1.0),
			Color(0.76, 0.16, 0.86, 0.80),
			Color(0.32, 0.04, 0.36, 0.0),
		])
	else:
		g.offsets = PackedFloat32Array([0.0, 0.22, 0.65, 1.0])
		g.colors = PackedColorArray([
			Color(1.00, 1.00, 0.92, 0.0),
			Color(0.62, 0.96, 1.00, 1.0),
			Color(1.00, 0.82, 0.32, 0.82),
			Color(0.18, 0.42, 0.82, 0.0),
		])
	var tex := GradientTexture1D.new()
	tex.gradient = g
	return tex


func _build_ember_mix_gradient(enraged: bool) -> GradientTexture1D:
	var g := Gradient.new()
	if enraged:
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.78, 1.0])
		g.colors = PackedColorArray([
			Color(0.30, 0.05, 0.14, 0.0),
			Color(0.42, 0.08, 0.22, 0.68),
			Color(0.18, 0.03, 0.10, 0.44),
			Color(0.10, 0.02, 0.06, 0.0),
		])
	else:
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.78, 1.0])
		g.colors = PackedColorArray([
			Color(0.08, 0.16, 0.32, 0.0),
			Color(0.14, 0.24, 0.44, 0.65),
			Color(0.10, 0.14, 0.24, 0.40),
			Color(0.06, 0.08, 0.14, 0.0),
		])
	var tex := GradientTexture1D.new()
	tex.gradient = g
	return tex


func _build_strike_nodes() -> void:
	for _i in range(STRIKE_SLOTS):
		var gpivot := _make_persp_pivot(0.44, 5)
		_strike_ground_pivots.append(gpivot)
		_strike_ground_mix.append(_make_sprite("vfx_backplate", _mix_mat, 0, gpivot))
		_strike_ground_glow.append(_make_sprite("vfx_backplate", _domain_shader_mat, 1, gpivot))
		_strike_bolt_outer.append(_make_sprite("vfx_arc_trail", _bolt_shader_mat, 8))
		_strike_bolt_core.append(_make_sprite("vfx_arc_trail", _add_mat, 9))
		_strike_impact_burst.append(_make_sprite("vfx_backplate", _bolt_shader_mat, 10))

	_strike_spark_mat = _make_spark_mat(140.0, 340.0, 0.09, 0.22, 75.0)
	_strike_spark_mat.gravity = Vector3(0.0, 260.0, 0.0)
	_strike_spark_particles = _make_gpu_particles(36, 0.52, _add_mat, _strike_spark_mat, Rect2(-220.0, -320.0, 440.0, 380.0), 11)

	_strike_ember_mat = _make_ember_mix_mat(45.0, 130.0, 0.10, 0.20)
	_strike_ember_particles = _make_gpu_particles(18, 0.68, _mix_mat, _strike_ember_mat, Rect2(-200.0, -240.0, 400.0, 300.0), 6)


func _build_resonance_nodes() -> void:
	_res_ball_mix = _make_sprite("vfx_backplate", _mix_mat, 6)
	_res_ball_glow = _make_sprite("vfx_backplate", _arc_shader_mat, 7)
	for i in range(2):
		_res_ball_arcs.append(_make_sprite("vfx_arc_trail", _arc_shader_mat, 8 + i))
	_res_preview_arc = _make_sprite("vfx_arc_trail", _arc_shader_mat, 7)
	_res_preview_pivot = _make_persp_pivot(0.56, 7)
	_res_preview_ring = _make_sprite("vfx_backplate", _arc_shader_mat, 0, _res_preview_pivot)

	for _b in range(RESONANCE_BOLT_SLOTS):
		_res_ghost_origins.append(_make_sprite("vfx_backplate", _arc_shader_mat, 7))
		var seg_g: Array[Sprite2D] = []
		var seg_c: Array[Sprite2D] = []
		for _s in range(2):
			seg_g.append(_make_sprite("vfx_arc_trail", _arc_shader_mat, 8))
			seg_c.append(_make_sprite("vfx_arc_trail", _add_mat, 9))
		_res_blink_segs_glow.append(seg_g)
		_res_blink_segs_core.append(seg_c)
		_res_mid_flares.append(_make_sprite("vfx_particle", _add_mat, 10))
		_res_end_bursts.append(_make_sprite("vfx_backplate", _bolt_shader_mat, 10))

	_res_trail_mat = _make_spark_mat(35.0, 120.0, 0.06, 0.14, 180.0)
	_res_trail_particles = _make_gpu_particles(26, 0.36, _add_mat, _res_trail_mat, Rect2(-240.0, -240.0, 480.0, 480.0), 9)

	_res_burst_mat = _make_spark_mat(150.0, 360.0, 0.09, 0.22, 180.0)
	_res_burst_particles = _make_gpu_particles(32, 0.44, _add_mat, _res_burst_mat, Rect2(-260.0, -260.0, 520.0, 520.0), 11)


func _build_domain_nodes() -> void:
	# Blend separation: MIX grounded storm drum mandala + ADD luminous shader mandalas
	_domain_mix_base = _make_sprite("vfx_backplate", _mix_mat, 1)
	_domain_glow_outer = _make_sprite("vfx_backplate", _domain_shader_mat, 2)
	_domain_glow_inner = _make_sprite("vfx_backplate", _bolt_shader_mat, 3)
	_domain_core_flare = _make_sprite("vfx_particle", _add_mat, 4)
	for i in range(DOMAIN_ARC_COUNT):
		_domain_arcs.append(_make_sprite("vfx_arc_trail", _arc_shader_mat, 4))

	# 3 pooled expanding full-court shockwave pulse rings + radial lightning forks
	for _p in range(PULSE_SLOTS):
		_pulse_rings.append(_make_sprite("vfx_backplate", _domain_shader_mat, 5))
		var forks: Array[Sprite2D] = []
		for _f in range(PULSE_FORK_COUNT):
			forks.append(_make_sprite("vfx_arc_trail", _bolt_shader_mat, 6))
		_pulse_forks.append(forks)

	# Inward spiraling magnetic spark particles (ADD)
	_domain_pull_mat = _make_spark_mat(10.0, 35.0, 0.07, 0.16, 180.0)
	_domain_pull_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	_domain_pull_mat.emission_ring_radius = 240.0
	_domain_pull_mat.emission_ring_inner_radius = 155.0
	_domain_pull_mat.radial_accel_min = -260.0
	_domain_pull_mat.radial_accel_max = -170.0
	_domain_pull_mat.tangential_accel_min = 120.0
	_domain_pull_mat.tangential_accel_max = 210.0
	_domain_pull_particles = _make_gpu_particles(38, 0.85, _add_mat, _domain_pull_mat, Rect2(-320.0, -320.0, 640.0, 640.0), 5)

	# Outward beat discharge burst sparks (ADD)
	_domain_beat_mat = _make_spark_mat(280.0, 560.0, 0.10, 0.24, 180.0)
	_domain_beat_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	_domain_beat_mat.emission_ring_radius = 120.0
	_domain_beat_mat.emission_ring_inner_radius = 70.0
	_domain_beat_particles = _make_gpu_particles(42, 0.56, _add_mat, _domain_beat_mat, Rect2(-520.0, -420.0, 1040.0, 840.0), 7)

	# Grounded storm ash/ink motes (MIX)
	_domain_ember_mix_mat = _make_ember_mix_mat(25.0, 75.0, 0.10, 0.22)
	_domain_ember_mix_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	_domain_ember_mix_mat.emission_ring_radius = 210.0
	_domain_ember_mix_mat.emission_ring_inner_radius = 40.0
	_domain_ember_mix_mat.tangential_accel_min = 70.0
	_domain_ember_mix_mat.tangential_accel_max = 135.0
	_domain_ember_mix_particles = _make_gpu_particles(22, 1.05, _mix_mat, _domain_ember_mix_mat, Rect2(-280.0, -280.0, 560.0, 560.0), 2)


func _ensure_textures_bound() -> void:
	var bp := Assets.get_texture("vfx_backplate")
	var pt := Assets.get_texture("vfx_particle")
	var ar := Assets.get_texture("vfx_arc_trail")
	if bp != null and _domain_mix_base.texture == null:
		_domain_mix_base.texture = bp
		_domain_glow_outer.texture = bp
		_domain_glow_inner.texture = bp
		_res_ball_mix.texture = bp
		_res_ball_glow.texture = bp
		_res_preview_ring.texture = bp
		for sp in _res_ghost_origins:
			sp.texture = bp
		for sp in _res_end_bursts:
			sp.texture = bp
		for sp in _strike_ground_mix:
			sp.texture = bp
		for sp in _strike_ground_glow:
			sp.texture = bp
		for sp in _strike_impact_burst:
			sp.texture = bp
		for sp in _pulse_rings:
			sp.texture = bp
	if pt != null and _domain_core_flare.texture == null:
		_domain_core_flare.texture = pt
		for sp in _res_mid_flares:
			sp.texture = pt
		for gp in [_strike_spark_particles, _strike_ember_particles, _res_trail_particles, _res_burst_particles, _domain_pull_particles, _domain_beat_particles, _domain_ember_mix_particles]:
			gp.texture = pt
	if ar != null and _res_preview_arc.texture == null:
		_res_preview_arc.texture = ar
		for sp in _strike_bolt_outer:
			sp.texture = ar
		for sp in _strike_bolt_core:
			sp.texture = ar
		for sp in _res_ball_arcs:
			sp.texture = ar
		for seg_g in _res_blink_segs_glow:
			for sp in seg_g:
				(sp as Sprite2D).texture = ar
		for seg_c in _res_blink_segs_core:
			for sp in seg_c:
				(sp as Sprite2D).texture = ar
		for sp in _domain_arcs:
			sp.texture = ar
		for forks in _pulse_forks:
			for sp in forks:
				sp.texture = ar


func _sync_enraged_palettes(enraged: bool) -> void:
	if _preset_enraged == enraged:
		return
	_preset_enraged = enraged
	WritheEmberMaterial.apply_preset(_bolt_shader_mat, "ure_thunder_bolt_enraged" if enraged else "ure_thunder_bolt")
	WritheEmberMaterial.apply_preset(_arc_shader_mat, "ure_resonance_arc_enraged" if enraged else "ure_resonance_arc")
	WritheEmberMaterial.apply_preset(_domain_shader_mat, "ure_storm_domain_enraged" if enraged else "ure_storm_domain")
	var spark_grad := _build_spark_gradient(enraged)
	var mix_grad := _build_ember_mix_gradient(enraged)
	for pm in [_strike_spark_mat, _res_trail_mat, _res_burst_mat, _domain_pull_mat, _domain_beat_mat]:
		pm.color_ramp = spark_grad
	for mm in [_strike_ember_mat, _domain_ember_mix_mat]:
		mm.color_ramp = mix_grad


func _trigger_domain_tween(target: float, dur: float) -> void:
	if _domain_tween != null and _domain_tween.is_valid():
		_domain_tween.kill()
	if not is_inside_tree():
		_domain_env = target
		return
	_domain_tween = create_tween()
	_domain_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if target > _domain_env else Tween.EASE_IN)
	_domain_tween.tween_property(self, "_domain_env", target, dur)


func _trigger_beat_punch() -> void:
	if _beat_tween != null and _beat_tween.is_valid():
		_beat_tween.kill()
	_beat_env = 1.0
	if not is_inside_tree():
		return
	_beat_tween = create_tween()
	_beat_tween.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_beat_tween.tween_property(self, "_beat_env", 0.0, 0.42)


func _trigger_blink_punch() -> void:
	if _blink_tween != null and _blink_tween.is_valid():
		_blink_tween.kill()
	_blink_env = 1.0
	if not is_inside_tree():
		return
	_blink_tween = create_tween()
	_blink_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_blink_tween.tween_property(self, "_blink_env", 0.0, State.RESONANCE_FLASH_DURATION)


static func field_size(context: Dictionary) -> Vector2:
	return Vector2(State.width_of(context), float(context.get("height", WidthPolicy.PLAYFIELD_HEIGHT)))


func _apply_field_size(size: Vector2) -> void:
	if not _clip.size.is_equal_approx(size):
		_clip.size = size
	_field_width = size.x


func sync_state(context: Dictionary, shake: Vector2) -> void:
	if _fx_root == null:
		return
	if int(context.get("current_stage", 0)) != 4 or str(context.get("stage_boss_variant", "")) != "ure" or not bool(context.get("ball_active", false)) or bool(context.get("waiting_for_serve", false)):
		tear_down(false)
		return
	_ensure_textures_bound()
	process_mode = Node.PROCESS_MODE_INHERIT
	position = context.get("game_offset", Vector2.ZERO)
	scale = Vector2.ONE * maxf(0.001, float(context.get("render_scale", 1.0)))
	_apply_field_size(field_size(context))

	var ustate: Dictionary = context.get("stage4_ure", {})
	_state_empty = ustate.is_empty()
	var enraged := bool(ustate.get("enraged_active", context.get("enraged_boss_active", false)))
	_sync_enraged_palettes(enraged)

	var clock := float(ustate.get("clock_sec", 0.0))
	var live_ball: Vector2 = context.get("ball_pos", ustate.get("resonance_ball_pos", Vector2(_field_width * 0.5, 350.0)))

	_sync_domain(ustate, shake, clock, enraged)
	_sync_resonance(ustate, shake, clock, live_ball, enraged)
	_sync_strikes(ustate, shake, clock, enraged)
	show()


func _sync_strikes(ustate: Dictionary, shake: Vector2, clock: float, enraged: bool) -> void:
	var strikes: Array = ustate.get("strikes", [])
	var any_fired := false
	var spark_origin := Vector2.ZERO
	var mix_col := Color(0.28, 0.06, 0.16, 1.0) if enraged else Color(0.09, 0.16, 0.30, 1.0)
	var core_col := Color(1.00, 0.90, 0.86, 1.0) if enraged else Color(0.95, 1.00, 1.00, 1.0)

	for i in range(STRIKE_SLOTS):
		if i >= strikes.size():
			_strike_ground_mix[i].visible = false
			_strike_ground_glow[i].visible = false
			_strike_bolt_outer[i].visible = false
			_strike_bolt_core[i].visible = false
			_strike_impact_burst[i].visible = false
			continue
		var strike: Dictionary = strikes[i]
		var x := float(strike.get("x", 0.0))
		var ground_pos := Vector2(x, 702.0) + shake
		var fired := bool(strike.get("fired", false))

		_strike_ground_pivots[i].position = ground_pos
		if fired:
			var age := float(strike.get("age", 0.0))
			var ft := clampf(1.0 - age / State.STRIKE_DURATION, 0.0, 1.0)
			var punch := pow(ft, 0.55)
			any_fired = true
			spark_origin = ground_pos

			# Ground shock crater (MIX dark ring + ADD glowing mandala)
			_strike_ground_mix[i].visible = true
			_strike_ground_mix[i].scale = Vector2.ONE * (0.28 + (1.0 - ft) * 0.24)
			_strike_ground_mix[i].rotation = clock * 2.5 + float(i)
			_strike_ground_mix[i].modulate = Color(mix_col.r, mix_col.g, mix_col.b, 0.65 * ft)

			_strike_ground_glow[i].visible = true
			_strike_ground_glow[i].scale = Vector2.ONE * (0.34 + (1.0 - ft) * 0.30)
			_strike_ground_glow[i].rotation = -clock * 4.5 + float(i)
			_strike_ground_glow[i].modulate = Color(1.0, 1.0, 1.0, 0.95 * punch)

			# Blazing vertical lightning column using 3-piece arc_trail rotated 90° (non-edge-touching!)
			var col_pos := Vector2(x, 360.0) + shake
			var bolt_w_scale := (0.62 + 0.36 * punch) * (1.0 if (i % 2 == 0) else -1.0)
			_strike_bolt_outer[i].visible = true
			_strike_bolt_outer[i].position = col_pos
			_strike_bolt_outer[i].rotation = PI * 0.5
			_strike_bolt_outer[i].scale = Vector2(1.75, bolt_w_scale * 0.95)
			_strike_bolt_outer[i].modulate = Color(1.0, 1.0, 1.0, 0.98 * punch)

			_strike_bolt_core[i].visible = true
			_strike_bolt_core[i].position = col_pos + Vector2(sin(clock * 65.0 + float(i)) * 4.0, 0.0)
			_strike_bolt_core[i].rotation = PI * 0.5
			_strike_bolt_core[i].scale = Vector2(1.72, -bolt_w_scale * 0.44)
			_strike_bolt_core[i].modulate = Color(core_col.r, core_col.g, core_col.b, 0.95 * ft)

			_strike_impact_burst[i].visible = true
			_strike_impact_burst[i].position = ground_pos + Vector2(0.0, -24.0)
			_strike_impact_burst[i].scale = Vector2.ONE * (0.20 + (1.0 - ft) * 0.32)
			_strike_impact_burst[i].rotation = clock * 6.0 + float(i) * 1.4
			_strike_impact_burst[i].modulate = Color(1.0, 1.0, 1.0, 0.90 * ft)
		else:
			var rem := float(strike.get("remaining", 1.0))
			var warn_total := maxf(0.1, float(strike.get("warning_total", State.STRIKE_WARNING)))
			var is_homing := bool(strike.get("homing", false))
			var progress := clampf(1.0 - rem / warn_total, 0.0, 1.0)
			var pulse := 0.80 + 0.20 * sin(clock * ((18.0 if is_homing else 12.0) + progress * 14.0))

			# Ground telegraph rune circle shrinking inward as strike approaches
			var ring_sc := lerpf(0.38 if is_homing else 0.36, 0.22, progress) * pulse
			_strike_ground_mix[i].visible = true
			_strike_ground_mix[i].scale = Vector2.ONE * (ring_sc * 1.08)
			_strike_ground_mix[i].rotation = clock * (2.6 if is_homing else 1.4) + float(i)
			_strike_ground_mix[i].modulate = Color(mix_col.r, mix_col.g, mix_col.b, 0.50 + 0.32 * progress)

			_strike_ground_glow[i].visible = true
			_strike_ground_glow[i].scale = Vector2.ONE * ring_sc
			_strike_ground_glow[i].rotation = -clock * ((3.8 if is_homing else 2.2) + progress * 3.2) + float(i)
			var warn_tint := Color(1.0, 0.92, 0.62, (0.58 + 0.42 * progress) * pulse) if is_homing else Color(1.0, 1.0, 1.0, (0.48 + 0.48 * progress) * pulse)
			_strike_ground_glow[i].modulate = warn_tint

			# Subtle thin sky-to-floor pre-strike static filament
			_strike_bolt_outer[i].visible = true
			_strike_bolt_outer[i].position = Vector2(x, 360.0) + shake
			_strike_bolt_outer[i].rotation = PI * 0.5
			_strike_bolt_outer[i].scale = Vector2(1.68, (0.18 if is_homing else 0.14) + 0.10 * progress)
			_strike_bolt_outer[i].modulate = Color(1.0, 1.0, 1.0, ((0.24 if is_homing else 0.18) + 0.28 * progress) * pulse)

			_strike_bolt_core[i].visible = false
			_strike_impact_burst[i].visible = false

	_strike_spark_particles.position = spark_origin
	_strike_spark_particles.emitting = any_fired
	if any_fired:
		_strike_spark_particles.visible = true
	_strike_ember_particles.position = spark_origin
	_strike_ember_particles.emitting = any_fired
	if any_fired:
		_strike_ember_particles.visible = true


func _sync_resonance(ustate: Dictionary, shake: Vector2, clock: float, live_ball: Vector2, enraged: bool) -> void:
	var rem := float(ustate.get("resonance_remaining", 0.0))
	var waiting_return := bool(ustate.get("resonance_waiting_return", false))
	var wave_chain := bool(ustate.get("resonance_wave_chain_pending", false))
	var wave_timer := float(ustate.get("resonance_wave_chain_timer", 0.0))
	var tele := float(ustate.get("resonance_telegraph", 0.0))
	var tele_total := maxf(0.05, float(ustate.get("resonance_telegraph_total", State.RESONANCE_TELEGRAPH)))
	var flash := float(ustate.get("resonance_flash_remaining", 0.0))
	var bolts: Array = ustate.get("resonance_blink_bolts", [])

	# Trigger crisp Tween burst right when each zigzag blink fires
	if flash > _last_blink_flash + 0.05:
		_trigger_blink_punch()
	_last_blink_flash = flash

	var mix_col := Color(0.32, 0.06, 0.16, 1.0) if enraged else Color(0.08, 0.16, 0.32, 1.0)
	var core_col := Color(1.00, 0.90, 0.86, 1.0) if enraged else Color(0.96, 1.00, 1.00, 1.0)

	# 1) Charged ball aura (subtler carrying spark while waiting for rally return; full preview when descending/chaining)
	if rem > 0.0 or wave_chain:
		var bp := live_ball + shake
		var charge_t := clampf(1.0 - wave_timer / State.RESONANCE_ENRAGED_WAVE_INTERVAL, 0.30, 1.0) if wave_chain else (0.0 if waiting_return else clampf(tele / tele_total, 0.0, 1.0))
		var pulse := (0.84 if (waiting_return and not wave_chain) else 1.0) + 0.12 * sin(clock * 22.0) + charge_t * 0.24
		var carry_alpha := 0.65 if (waiting_return and not wave_chain) else 1.0

		_res_ball_mix.visible = true
		_res_ball_mix.position = bp
		_res_ball_mix.scale = Vector2.ONE * (0.16 * pulse)
		_res_ball_mix.rotation = clock * 2.8
		_res_ball_mix.modulate = Color(mix_col.r, mix_col.g, mix_col.b, (0.55 + 0.25 * charge_t) * carry_alpha)

		_res_ball_glow.visible = true
		_res_ball_glow.position = bp
		_res_ball_glow.scale = Vector2.ONE * (0.17 * pulse)
		_res_ball_glow.rotation = -clock * 5.2
		_res_ball_glow.modulate = Color(1.0, 1.0, 1.0, (0.78 + 0.22 * charge_t) * carry_alpha)

		for idx in range(2):
			var arc := _res_ball_arcs[idx]
			arc.visible = true
			arc.position = bp
			arc.rotation = clock * (7.5 if idx == 0 else -6.4) + float(idx) * 1.6
			arc.scale = Vector2(0.22 * pulse, (0.24 if idx == 0 else -0.22) * pulse)
			arc.modulate = Color(1.0, 1.0, 1.0, (0.82 + 0.18 * charge_t) * carry_alpha)

		_res_trail_particles.position = bp
		_res_trail_particles.emitting = true
		_res_trail_particles.visible = true

		if not waiting_return and charge_t > 0.05:
			var dst: Vector2 = (ustate.get("resonance_preview_target", live_ball) as Vector2) + shake
			_place_arc_ribbon(_res_preview_arc, bp, dst, 0.22 + 0.14 * charge_t, Color(1.0, 1.0, 1.0, 0.42 + 0.45 * charge_t))
			_res_preview_pivot.position = dst
			_res_preview_ring.visible = true
			_res_preview_ring.scale = Vector2.ONE * lerpf(0.22, 0.14, charge_t)
			_res_preview_ring.rotation = clock * 6.0
			_res_preview_ring.modulate = Color(1.0, 1.0, 1.0, 0.45 + 0.50 * charge_t)
		else:
			_res_preview_arc.visible = false
			_res_preview_ring.visible = false
	else:
		_res_ball_mix.visible = false
		_res_ball_glow.visible = false
		for arc in _res_ball_arcs:
			arc.visible = false
		_res_preview_arc.visible = false
		_res_preview_ring.visible = false
		_res_trail_particles.emitting = false

	# 2) Up to 3 simultaneous blazing 2-segment zigzag lightning bolts for chain blinks
	var latest_burst_pos := Vector2.ZERO
	var emit_burst := false
	for b_idx in range(RESONANCE_BOLT_SLOTS):
		var ghost := _res_ghost_origins[b_idx]
		var seg_g: Array = _res_blink_segs_glow[b_idx]
		var seg_c: Array = _res_blink_segs_core[b_idx]
		var mid_f := _res_mid_flares[b_idx]
		var end_b := _res_end_bursts[b_idx]
		if b_idx >= bolts.size():
			ghost.visible = false
			for sp in seg_g:
				(sp as Sprite2D).visible = false
			for sp in seg_c:
				(sp as Sprite2D).visible = false
			mid_f.visible = false
			end_b.visible = false
			continue
		var bolt: Dictionary = bolts[b_idx]
		var b_rem := float(bolt.get("remaining", 0.0))
		var b_tot := maxf(0.05, float(bolt.get("total", State.RESONANCE_FLASH_DURATION)))
		var ft := clampf(b_rem / b_tot, 0.0, 1.0)
		var env := maxf(ft, _blink_env * 0.85) if b_idx == bolts.size() - 1 else ft
		var p_start: Vector2 = (bolt.get("start", Vector2.ZERO) as Vector2) + shake
		var p_mid: Vector2 = (bolt.get("mid", Vector2.ZERO) as Vector2) + shake
		var p_end: Vector2 = (bolt.get("end", Vector2.ZERO) as Vector2) + shake

		ghost.visible = true
		ghost.position = p_start
		ghost.scale = Vector2.ONE * (0.14 + (1.0 - ft) * 0.14)
		ghost.rotation = clock * 4.0 + float(b_idx)
		ghost.modulate = Color(1.0, 1.0, 1.0, 0.72 * ft)

		var segs := [[p_start, p_mid], [p_mid, p_end]]
		for s in range(2):
			var a: Vector2 = segs[s][0]
			var b: Vector2 = segs[s][1]
			_place_arc_ribbon(seg_g[s] as Sprite2D, a, b, 0.44 * (0.55 + 0.45 * env), Color(1.0, 1.0, 1.0, 0.98 * env))
			_place_arc_ribbon(seg_c[s] as Sprite2D, a, b, -0.22 * env, Color(core_col.r, core_col.g, core_col.b, 0.95 * ft))

		mid_f.visible = true
		mid_f.position = p_mid
		mid_f.scale = Vector2.ONE * (0.28 * env)
		mid_f.rotation = clock * 11.0 + float(b_idx)
		mid_f.modulate = Color(core_col.r, core_col.g, core_col.b, 0.95 * ft)

		end_b.visible = true
		end_b.position = p_end
		end_b.scale = Vector2.ONE * (0.16 + (1.0 - ft) * 0.34)
		end_b.rotation = -clock * 5.8 + float(b_idx)
		end_b.modulate = Color(1.0, 1.0, 1.0, 0.96 * env)

		if ft > 0.55:
			latest_burst_pos = p_end
			emit_burst = true

	_res_burst_particles.position = latest_burst_pos
	_res_burst_particles.emitting = emit_burst
	if emit_burst:
		_res_burst_particles.visible = true


func _sync_domain(ustate: Dictionary, shake: Vector2, clock: float, enraged: bool) -> void:
	var rem := float(ustate.get("domain_remaining", 0.0))
	var rings: Array = ustate.get("domain_pulse_rings", [])
	var domain_active := rem > 0.0

	if domain_active and not _domain_was_active:
		_domain_was_active = true
		_last_domain_pulses = 0
		_trigger_domain_tween(1.0, State.DOMAIN_DEPLOY)
	elif not domain_active and _domain_was_active:
		_domain_was_active = false
		_trigger_domain_tween(0.0, 0.25)

	var pulses_fired := int(ustate.get("domain_pulses_fired", 0))
	if domain_active and pulses_fired > _last_domain_pulses:
		_last_domain_pulses = pulses_fired
		_trigger_beat_punch()

	var center: Vector2 = (ustate.get("domain_center", Vector2(_field_width * 0.5, 405.0)) as Vector2) + shake
	var base_r := float(ustate.get("domain_radius", State.DOMAIN_RADIUS))
	var elapsed := float(ustate.get("domain_elapsed", 0.0))
	var deploy := maxf(0.05, float(ustate.get("domain_deploy", State.DOMAIN_DEPLOY)))
	var collapse := maxf(0.05, float(ustate.get("domain_collapse", State.DOMAIN_COLLAPSE)))
	var mix_col := Color(0.28, 0.05, 0.14, 1.0) if enraged else Color(0.08, 0.15, 0.28, 1.0)
	var core_col := Color(1.00, 0.86, 0.78, 1.0) if enraged else Color(1.00, 0.96, 0.78, 1.0)

	if domain_active:
		var env := clampf(elapsed / deploy, 0.0, 1.0) * clampf(rem / collapse, 0.0, 1.0)
		var eff_env := clampf(env * maxf(0.25, _domain_env), 0.0, 1.0)
		var beat_kick := maxf(_beat_env, clampf(float(ustate.get("domain_ball_kick_flash", 0.0)) / 0.28, 0.0, 1.0))
		# 512px backplate active radius ~212px -> scale ~ base_r / 212
		var target_scale := (base_r / 212.0) * lerpf(0.55, 1.0, clampf(elapsed / deploy, 0.0, 1.0)) * (1.0 + 0.08 * beat_kick)

		# Grounded MIX storm mandala base (gives contrast & physical weight on the dark Stage 4 court)
		_domain_mix_base.visible = true
		_domain_mix_base.position = center
		_domain_mix_base.scale = Vector2.ONE * (target_scale * 1.12)
		_domain_mix_base.rotation = clock * 0.42
		_domain_mix_base.modulate = Color(mix_col.r, mix_col.g, mix_col.b, 0.78 * eff_env)

		# Main ADD WritheEmberMaterial rotating Joseon Thunder Drum Mandala
		_domain_glow_outer.visible = true
		_domain_glow_outer.position = center
		_domain_glow_outer.scale = Vector2.ONE * target_scale
		_domain_glow_outer.rotation = clock * 0.65
		_domain_glow_outer.modulate = Color(1.0, 1.0, 1.0, (0.86 + 0.14 * beat_kick) * eff_env)

		# Counter-rotating inner lightning drum-core
		_domain_glow_inner.visible = true
		_domain_glow_inner.position = center
		_domain_glow_inner.scale = Vector2.ONE * (target_scale * (0.54 + 0.10 * beat_kick))
		_domain_glow_inner.rotation = -clock * 1.35
		_domain_glow_inner.modulate = Color(1.0, 1.0, 1.0, (0.72 + 0.28 * beat_kick) * eff_env)

		# Central pulsing electric spark core
		_domain_core_flare.visible = true
		_domain_core_flare.position = center
		_domain_core_flare.scale = Vector2.ONE * ((0.30 + 0.08 * sin(clock * 9.0) + 0.22 * beat_kick) * eff_env)
		_domain_core_flare.rotation = clock * 2.6
		_domain_core_flare.modulate = Color(core_col.r, core_col.g, core_col.b, 0.92 * eff_env)

		# 4 orbiting painted lightning arc ribbons swirling around the mandala rim
		var rim_r := base_r * lerpf(0.55, 0.96, clampf(elapsed / deploy, 0.0, 1.0))
		for k in range(DOMAIN_ARC_COUNT):
			var sp := _domain_arcs[k]
			var ang := clock * (1.85 if (k % 2 == 0) else -1.55) + float(k) * TAU / float(DOMAIN_ARC_COUNT)
			sp.visible = true
			sp.position = center + Vector2(cos(ang), sin(ang)) * rim_r
			sp.rotation = ang + PI * 0.5
			sp.scale = Vector2(0.46 + 0.12 * beat_kick, (0.30 if (k % 2 == 0) else -0.30) * (1.0 + 0.16 * beat_kick))
			sp.modulate = Color(1.0, 1.0, 1.0, (0.68 + 0.30 * beat_kick) * eff_env)

		_domain_pull_particles.position = center
		_domain_pull_particles.emitting = eff_env > 0.25
		if eff_env > 0.25:
			_domain_pull_particles.visible = true

		_domain_ember_mix_particles.position = center
		_domain_ember_mix_particles.emitting = eff_env > 0.25
		if eff_env > 0.25:
			_domain_ember_mix_particles.visible = true

		_domain_beat_particles.position = center
		_domain_beat_particles.emitting = beat_kick > 0.45
		if beat_kick > 0.45:
			_domain_beat_particles.visible = true
	else:
		_domain_mix_base.visible = false
		_domain_glow_outer.visible = false
		_domain_glow_inner.visible = false
		_domain_core_flare.visible = false
		for sp in _domain_arcs:
			sp.visible = false
		_domain_pull_particles.emitting = false
		_domain_ember_mix_particles.emitting = false
		_domain_beat_particles.emitting = false

	# Expanding 3-beat full-court discharge shockwave rings (painted backplate + 4 radial lightning arcs)
	var max_pulse_r := maxf(_field_width * 0.64, 660.0)
	for p in range(PULSE_SLOTS):
		var ring_sp := _pulse_rings[p]
		var forks: Array = _pulse_forks[p]
		if p >= rings.size():
			ring_sp.visible = false
			for fsp in forks:
				(fsp as Sprite2D).visible = false
			continue
		var ring: Dictionary = rings[p]
		var age := float(ring.get("age", 0.0))
		var pt := clampf(age / State.DOMAIN_PULSE_DURATION, 0.0, 1.0)
		var ease_r := lerpf(64.0, max_pulse_r, 1.0 - pow(1.0 - pt, 2.2))
		var alpha := (1.0 - pt) * (1.0 - pt * 0.20)
		var beat_idx := int(ring.get("beat", 0))

		ring_sp.visible = true
		ring_sp.position = center
		ring_sp.scale = Vector2.ONE * (ease_r / 212.0)
		ring_sp.rotation = float(beat_idx) * 0.7 + pt * 1.25
		ring_sp.modulate = Color(1.0, 1.0, 1.0, 0.92 * alpha)

		for fk in range(PULSE_FORK_COUNT):
			var fsp: Sprite2D = forks[fk]
			var ang := float(fk) * TAU / float(PULSE_FORK_COUNT) + float(beat_idx) * 0.48 + pt * 0.75
			fsp.visible = true
			fsp.position = center + Vector2(cos(ang), sin(ang)) * (ease_r * 0.88)
			fsp.rotation = ang + PI * 0.5
			fsp.scale = Vector2(0.55 + pt * 0.55, 0.36 * (1.0 - pt * 0.3))
			fsp.modulate = Color(1.0, 1.0, 1.0, 0.90 * alpha)


func _place_arc_ribbon(sp: Sprite2D, a: Vector2, b: Vector2, thickness_scale: float, mod: Color) -> void:
	var delta := b - a
	var length := delta.length()
	if length < 4.0:
		sp.visible = false
		return
	sp.visible = true
	sp.position = (a + b) * 0.5
	sp.rotation = delta.angle()
	# Active arc content spans ~438px horizontally inside the 512px texture
	sp.scale = Vector2(maxf(0.18, length / 390.0), thickness_scale)
	sp.modulate = mod


func tear_down(free_self: bool = false) -> void:
	_state_empty = true
	_domain_was_active = false
	_last_domain_pulses = 0
	_last_blink_flash = 0.0
	_domain_env = 0.0
	_beat_env = 0.0
	_blink_env = 0.0
	for tw in [_domain_tween, _beat_tween, _blink_tween]:
		if tw != null and tw.is_valid():
			tw.kill()
	if _fx_root != null:
		for gp in [_strike_spark_particles, _strike_ember_particles, _res_trail_particles, _res_burst_particles, _domain_pull_particles, _domain_beat_particles, _domain_ember_mix_particles]:
			if gp != null:
				gp.emitting = false
				gp.visible = false
		for sp in _strike_ground_mix + _strike_ground_glow + _strike_bolt_outer + _strike_bolt_core + _strike_impact_burst + _res_ball_arcs + _res_ghost_origins + _res_mid_flares + _res_end_bursts + _domain_arcs + _pulse_rings:
			if sp != null:
				sp.visible = false
		for seg_g in _res_blink_segs_glow:
			for sp in seg_g:
				if sp != null:
					(sp as Sprite2D).visible = false
		for seg_c in _res_blink_segs_core:
			for sp in seg_c:
				if sp != null:
					(sp as Sprite2D).visible = false
		for forks in _pulse_forks:
			for sp in forks:
				if sp != null:
					(sp as Sprite2D).visible = false
		for sp in [_res_ball_mix, _res_ball_glow, _res_preview_arc, _res_preview_ring, _domain_mix_base, _domain_glow_outer, _domain_glow_inner, _domain_core_flare]:
			if sp != null:
				sp.visible = false
	super.tear_down(free_self)


func get_debug_state() -> Dictionary:
	return {
		"visible": visible,
		"clip_contents": _clip != null and _clip.clip_contents,
		"clip_size": _clip.size if _clip != null else Vector2.ZERO,
		"field_width": _field_width,
		"state_empty": _state_empty,
		"modular_vfx": true,
		"enraged_palette": _preset_enraged,
		"domain_env": _domain_env,
		"beat_env": _beat_env,
		"blink_env": _blink_env,
	}

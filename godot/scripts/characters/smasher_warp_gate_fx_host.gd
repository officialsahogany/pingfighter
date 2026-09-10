extends Node2D

var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)

const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const ImpactShockwaveTextureCache := preload("res://scripts/effects/impact_shockwave_texture_cache.gd")
const WarpGateFlashTextureCache := preload("res://scripts/effects/warp_gate_flash_texture_cache.gd")
const ScreenClipCanvasMaterial := preload("res://scripts/effects/screen_clip_canvas_material.gd")

const MAX_PORTAL_NODES := 10
const SHARD_COUNT := 8
const ARC_SEGMENTS := 18
const BASE_SIZE := 240.0
const OPEN_SCALE_DURATION_SEC := 0.34
const OPEN_BURST_DURATION_SEC := 0.62
const OPEN_BRIGHTNESS_DURATION_SEC := 0.42
const OPEN_BURST_RING_THICKNESS := 0.12

# 입장 번쩍(피드백22-18). 한미량이 실제로 통과한 쪽 벽문 하나에서만 뜬다.
# 짧아야 한다 — 상승 55ms + 감쇠 300ms. 게임 흐름은 멈추지 않는다.
const ENTRY_FLASH_KIND_PREFIX := "entry_flash"
const ENTRY_FLASH_RISE_SEC := 0.055
const ENTRY_FLASH_DECAY_SEC := 0.300
const ENTRY_FLASH_SPEAR_COUNT := 7

var pulse_value := 0.0
var breath_value := 0.0
var elapsed_sec := 0.0
var portal_states: Array[Dictionary] = []

var _core_quads: Array[ColorRect] = []
var _aura_particles: Array[GPUParticles2D] = []
var _spark_particles: Array[GPUParticles2D] = []
var _streak_particles: Array[GPUParticles2D] = []
var _entry_flash_particles: Array[GPUParticles2D] = []
var _core_materials: Array[ShaderMaterial] = []
var _additive_material: ShaderMaterial = null
var _immediate_clip_material: ShaderMaterial = null
var _pulse_tween: Tween = null
var _breath_tween: Tween = null
var _slot_last_spawn_msec: Array[int] = []
var _slot_open_msec: Array[int] = []
var _slot_entry_flash_msec: Array[int] = []
var _screen_clip_enabled := false
var _screen_clip_min_canvas := Vector2.ZERO
var _screen_clip_max_canvas := Vector2.ZERO


static func prewarm_assets() -> void:
	ImpactFlareTextureCache.prewarm()
	ImpactShockwaveTextureCache.prewarm()
	WarpGateFlashTextureCache.prewarm()
	ScreenClipCanvasMaterial.prewarm()
	_build_portal_core_material()
	_build_aura_particle_material()
	_build_spark_particle_material()
	_build_streak_particle_material()
	_build_entry_flash_particle_material()


func _ready() -> void:
	z_as_relative = false
	z_index = 14
	_additive_material = _make_additive_material()
	_immediate_clip_material = ScreenClipCanvasMaterial.build_material(false)
	material = _immediate_clip_material
	_start_tweens()
	set_process(false)
	set_active(false)


func sync_state(next_portal_states: Array, active: bool) -> void:
	portal_states = _coerce_portal_states(next_portal_states)
	_ensure_portal_slot_count(portal_states.size())
	set_active(active and not portal_states.is_empty())
	if not visible:
		return
	elapsed_sec = float(Time.get_ticks_msec()) / 1000.0
	_apply_portal_slots()
	_update_core_uniforms()
	queue_redraw()


func sync_playfield_clip(clip_min_canvas: Vector2, clip_max_canvas: Vector2) -> void:
	_screen_clip_enabled = clip_max_canvas.x > clip_min_canvas.x and clip_max_canvas.y > clip_min_canvas.y
	_screen_clip_min_canvas = clip_min_canvas
	_screen_clip_max_canvas = clip_max_canvas
	_sync_screen_clip_materials()


func set_active(active: bool) -> void:
	visible = active
	set_process(false)
	if not active:
		for particles in _aura_particles:
			particles.emitting = false
		for particles in _spark_particles:
			particles.emitting = false
		for particles in _streak_particles:
			particles.emitting = false
		# 입장 섬광은 one_shot 이라 재진입 때 restart() 로만 다시 뜬다.
		# 득점 / 서브 대기 / 라운드 재시작 / 리셋 / 취소 / 스테이지 전환은
		# 전부 이 경로로 내려오므로 잔여 방출과 엔벨로프를 여기서 끊는다.
		for particles in _entry_flash_particles:
			particles.emitting = false
		for slot in range(_slot_entry_flash_msec.size()):
			_slot_entry_flash_msec[slot] = -1
		for quad in _core_quads:
			quad.visible = false


func tear_down(free_self: bool = false) -> void:
	set_active(false)
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_pulse_tween = null
	if _breath_tween != null and _breath_tween.is_valid():
		_breath_tween.kill()
	_breath_tween = null
	if free_self:
		queue_free()


func _process(delta: float) -> void:
	if not visible:
		return
	elapsed_sec += delta
	_update_core_uniforms()
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	for slot in range(portal_states.size()):
		_draw_portal_pieces(slot, portal_states[slot])


func _ensure_portal_slot_count(count: int) -> void:
	if _additive_material == null:
		_additive_material = _make_additive_material()
	var target_count: int = clampi(count, 0, MAX_PORTAL_NODES)
	while _core_quads.size() < target_count:
		var quad := ColorRect.new()
		quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		quad.color = Color.WHITE
		quad.material = _build_portal_core_material()
		quad.visible = false
		add_child(quad)
		_core_quads.append(quad)
		_core_materials.append(quad.material as ShaderMaterial)
		_apply_screen_clip_to_material(quad.material as ShaderMaterial)

		var aura := GPUParticles2D.new()
		aura.amount = 32
		aura.lifetime = 0.72
		aura.one_shot = false
		aura.explosiveness = 0.0
		aura.randomness = 0.78
		aura.fixed_fps = 60
		aura.local_coords = true
		aura.visibility_rect = Rect2(-180.0, -220.0, 360.0, 440.0)
		aura.texture = ImpactFlareTextureCache.get_glow_texture()
		aura.material = _additive_material
		aura.process_material = _build_aura_particle_material()
		aura.emitting = false
		add_child(aura)
		_aura_particles.append(aura)

		var sparks := GPUParticles2D.new()
		sparks.amount = 18
		sparks.lifetime = 0.38
		sparks.one_shot = false
		sparks.explosiveness = 0.16
		sparks.randomness = 0.86
		sparks.fixed_fps = 60
		sparks.local_coords = true
		sparks.visibility_rect = Rect2(-170.0, -220.0, 340.0, 440.0)
		sparks.texture = ImpactFlareTextureCache.get_sparkle_texture()
		sparks.material = _additive_material
		sparks.process_material = _build_spark_particle_material()
		sparks.emitting = false
		add_child(sparks)
		_spark_particles.append(sparks)

		var streaks := GPUParticles2D.new()
		streaks.amount = 22
		streaks.lifetime = 0.62
		streaks.one_shot = false
		streaks.explosiveness = 0.0
		streaks.randomness = 0.92
		streaks.fixed_fps = 60
		streaks.local_coords = true
		streaks.visibility_rect = Rect2(-260.0, -300.0, 520.0, 600.0)
		streaks.texture = ImpactFlareTextureCache.get_sparkle_texture()
		streaks.material = _additive_material
		streaks.process_material = _build_streak_particle_material()
		streaks.emitting = false
		add_child(streaks)
		_streak_particles.append(streaks)

		# 입장 번쩍 전용 one_shot 폭발. 상시 방출이 아니라 통과 판정이 선
		# 프레임에만 restart() 된다.
		var entry_flash := GPUParticles2D.new()
		entry_flash.amount = 28
		entry_flash.lifetime = 0.34
		entry_flash.one_shot = true
		entry_flash.explosiveness = 1.0
		entry_flash.randomness = 0.88
		entry_flash.fixed_fps = 60
		entry_flash.local_coords = true
		entry_flash.visibility_rect = Rect2(-320.0, -340.0, 640.0, 680.0)
		entry_flash.texture = ImpactFlareTextureCache.get_sparkle_texture()
		entry_flash.material = _additive_material
		entry_flash.process_material = _build_entry_flash_particle_material()
		entry_flash.emitting = false
		add_child(entry_flash)
		_entry_flash_particles.append(entry_flash)

		_slot_last_spawn_msec.append(0)
		_slot_open_msec.append(-1)
		_slot_entry_flash_msec.append(-1)


func _start_tweens() -> void:
	if not is_inside_tree():
		return
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_pulse_tween = create_tween()
	_pulse_tween.set_loops()
	_pulse_tween.tween_property(self, "pulse_value", 1.0, 0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_pulse_tween.tween_property(self, "pulse_value", 0.0, 0.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	if _breath_tween != null and _breath_tween.is_valid():
		_breath_tween.kill()
	_breath_tween = create_tween()
	_breath_tween.set_loops()
	_breath_tween.tween_property(self, "breath_value", 1.0, 0.86).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_breath_tween.tween_property(self, "breath_value", 0.0, 0.74).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _apply_portal_slots() -> void:
	var now_msec: int = Time.get_ticks_msec()
	for slot in range(_core_quads.size()):
		var slot_active: bool = slot < portal_states.size()
		_core_quads[slot].visible = slot_active
		_aura_particles[slot].emitting = slot_active
		_spark_particles[slot].emitting = slot_active
		_streak_particles[slot].emitting = slot_active
		if not slot_active:
			_slot_last_spawn_msec[slot] = 0
			_slot_open_msec[slot] = -1
			_slot_entry_flash_msec[slot] = -1
			_entry_flash_particles[slot].emitting = false
			continue
		var state: Dictionary = portal_states[slot]
		var spawn_msec: int = int(state.get("spawn_msec", 0))
		if spawn_msec != _slot_last_spawn_msec[slot]:
			_slot_last_spawn_msec[slot] = spawn_msec
			_slot_open_msec[slot] = now_msec
			# 슬롯이 새 포탈을 물었고 그게 입장 섬광이면 그때만 터뜨린다.
			# 상시 벽문("active")은 여기 걸리지 않으므로 통과하지 않은 쪽
			# 문은 절대 번쩍이지 않는다.
			if str(state.get("kind", "")).begins_with(ENTRY_FLASH_KIND_PREFIX):
				_slot_entry_flash_msec[slot] = now_msec
				_entry_flash_particles[slot].restart()
			else:
				_slot_entry_flash_msec[slot] = -1
				_entry_flash_particles[slot].emitting = false
		_apply_portal_slot(slot, state)


func _apply_portal_slot(slot: int, state: Dictionary) -> void:
	var center: Vector2 = _as_vector2(state.get("screen_center", Vector2.ZERO), Vector2.ZERO)
	var size: float = max(1.0, float(state.get("screen_size", BASE_SIZE)))
	var side: int = int(state.get("side", 1))
	var alpha: float = clamp(float(state.get("alpha", 1.0)), 0.0, 1.0)
	var progress: float = clamp(float(state.get("progress", 0.0)), 0.0, 1.0)
	var tint: Color = _as_color(state.get("tint", Color(0.92, 0.45, 1.0, 0.88)), Color(0.92, 0.45, 1.0, 0.88))
	var hot: Color = _as_color(state.get("hot", Color(1.0, 0.84, 0.36)), Color(1.0, 0.84, 0.36))
	var open_scale: float = _get_slot_open_scale(slot)
	var open_brightness: float = _get_slot_open_brightness(slot)
	var entry_flash: float = _get_slot_entry_flash(slot)
	var core_size := Vector2(size * 0.64, size * 0.98) * open_scale
	var quad: ColorRect = _core_quads[slot]
	quad.position = center - core_size * 0.5
	quad.size = core_size
	@warning_ignore("shadowed_variable_base_class")
	var material: ShaderMaterial = _core_materials[slot]
	if material != null:
		material.set_shader_parameter("elapsed", elapsed_sec)
		material.set_shader_parameter("pulse", pulse_value)
		material.set_shader_parameter("breath", breath_value)
		material.set_shader_parameter("portal_alpha", alpha)
		material.set_shader_parameter("side", -1.0 if side < 0 else 1.0)
		material.set_shader_parameter("burst_progress", progress)
		material.set_shader_parameter("open_brightness", open_brightness)
		material.set_shader_parameter("entry_flash", entry_flash)
		material.set_shader_parameter("tint_color", Vector4(tint.r, tint.g, tint.b, alpha))
		material.set_shader_parameter("hot_color", Vector4(hot.r, hot.g, hot.b, 1.0))

	var particle_scale := Vector2(size / BASE_SIZE * 0.60, size / BASE_SIZE * 1.05)
	_aura_particles[slot].position = center
	_aura_particles[slot].scale = particle_scale
	_spark_particles[slot].position = center
	_spark_particles[slot].scale = particle_scale
	_streak_particles[slot].position = center
	_streak_particles[slot].scale = particle_scale
	_entry_flash_particles[slot].position = center
	_entry_flash_particles[slot].scale = Vector2(size / BASE_SIZE * 0.86, size / BASE_SIZE * 1.14)

	var aura_mat: ParticleProcessMaterial = _aura_particles[slot].process_material
	if aura_mat != null:
		aura_mat.color = Color(tint.r, tint.g, tint.b, alpha * (0.42 + pulse_value * 0.14 + open_brightness * 0.30))
	var spark_mat: ParticleProcessMaterial = _spark_particles[slot].process_material
	if spark_mat != null:
		spark_mat.color = Color(hot.r, hot.g, hot.b, alpha * (0.62 + pulse_value * 0.18 + open_brightness * 0.40))
	var streak_mat: ParticleProcessMaterial = _streak_particles[slot].process_material
	if streak_mat != null:
		streak_mat.color = Color(tint.r, tint.g, tint.b, alpha * (0.34 + pulse_value * 0.12 + open_brightness * 0.28))
	var entry_flash_mat: ParticleProcessMaterial = _entry_flash_particles[slot].process_material
	if entry_flash_mat != null:
		entry_flash_mat.color = Color(hot.r, hot.g, hot.b, 0.52 + entry_flash * 0.44)


func _update_core_uniforms() -> void:
	for slot in range(min(portal_states.size(), _core_materials.size())):
		@warning_ignore("shadowed_variable_base_class")
		var material: ShaderMaterial = _core_materials[slot]
		if material == null:
			continue
		material.set_shader_parameter("elapsed", elapsed_sec)
		material.set_shader_parameter("pulse", pulse_value)
		material.set_shader_parameter("breath", breath_value)
		material.set_shader_parameter("open_brightness", _get_slot_open_brightness(slot))
		material.set_shader_parameter("entry_flash", _get_slot_entry_flash(slot))


func _get_slot_open_scale(slot: int) -> float:
	if slot < 0 or slot >= _slot_open_msec.size():
		return 1.0
	var open_msec: int = _slot_open_msec[slot]
	if open_msec < 0:
		return 1.0
	var elapsed: float = float(Time.get_ticks_msec() - open_msec) / 1000.0
	if elapsed >= OPEN_SCALE_DURATION_SEC:
		return 1.0
	return Tween.interpolate_value(0.0, 1.0, elapsed, OPEN_SCALE_DURATION_SEC, Tween.TRANS_BACK, Tween.EASE_OUT)


func _get_slot_open_burst_radius(slot: int) -> float:
	if slot < 0 or slot >= _slot_open_msec.size():
		return 0.0
	var open_msec: int = _slot_open_msec[slot]
	if open_msec < 0:
		return 0.0
	var elapsed: float = float(Time.get_ticks_msec() - open_msec) / 1000.0
	if elapsed >= OPEN_BURST_DURATION_SEC:
		return 0.0
	return Tween.interpolate_value(0.0, 1.0, elapsed, OPEN_BURST_DURATION_SEC, Tween.TRANS_QUAD, Tween.EASE_OUT)


func _get_slot_open_burst_alpha(slot: int) -> float:
	if slot < 0 or slot >= _slot_open_msec.size():
		return 0.0
	var open_msec: int = _slot_open_msec[slot]
	if open_msec < 0:
		return 0.0
	var elapsed: float = float(Time.get_ticks_msec() - open_msec) / 1000.0
	if elapsed >= OPEN_BURST_DURATION_SEC:
		return 0.0
	return Tween.interpolate_value(1.0, -1.0, elapsed, OPEN_BURST_DURATION_SEC, Tween.TRANS_CUBIC, Tween.EASE_OUT)


func _get_slot_open_brightness(slot: int) -> float:
	if slot < 0 or slot >= _slot_open_msec.size():
		return 0.0
	var open_msec: int = _slot_open_msec[slot]
	if open_msec < 0:
		return 0.0
	var elapsed: float = float(Time.get_ticks_msec() - open_msec) / 1000.0
	if elapsed >= OPEN_BRIGHTNESS_DURATION_SEC:
		return 0.0
	return Tween.interpolate_value(1.0, -1.0, elapsed, OPEN_BRIGHTNESS_DURATION_SEC, Tween.TRANS_EXPO, Tween.EASE_OUT)


# 입장 번쩍 엔벨로프. 상승은 짧고 각지게(CUBIC), 감쇠는 EXPO 로 빠르게
# 꺼진다 — 총 355ms. 값이 0 이면 아래 겹은 전부 그려지지 않는다.
func _get_slot_entry_flash(slot: int) -> float:
	if slot < 0 or slot >= _slot_entry_flash_msec.size():
		return 0.0
	var flash_msec: int = _slot_entry_flash_msec[slot]
	if flash_msec < 0:
		return 0.0
	var elapsed: float = float(Time.get_ticks_msec() - flash_msec) / 1000.0
	if elapsed < 0.0:
		return 0.0
	if elapsed < ENTRY_FLASH_RISE_SEC:
		return Tween.interpolate_value(0.0, 1.0, elapsed, ENTRY_FLASH_RISE_SEC, Tween.TRANS_CUBIC, Tween.EASE_OUT)
	var decay_elapsed: float = elapsed - ENTRY_FLASH_RISE_SEC
	if decay_elapsed >= ENTRY_FLASH_DECAY_SEC:
		return 0.0
	return Tween.interpolate_value(1.0, -1.0, decay_elapsed, ENTRY_FLASH_DECAY_SEC, Tween.TRANS_EXPO, Tween.EASE_OUT)


func get_entry_flash_for_tests(slot: int) -> float:
	return _get_slot_entry_flash(slot)


# 슬롯이 섬광 시각을 물고 있는가. 엔벨로프 값은 점화 직후 0 에서 출발하므로
# "통과한 쪽만 점화됐다"는 시간과 무관한 이 무장 여부로 판정해야 한다.
func is_entry_flash_armed_for_tests(slot: int) -> bool:
	if slot < 0 or slot >= _slot_entry_flash_msec.size():
		return false
	return _slot_entry_flash_msec[slot] >= 0


# 시각 QA 전용 시간 씨앗. 섬광은 55ms 안에 정점을 찍고 300ms 안에 꺼지므로
# 실프레임 대기로는 정점을 안정적으로 잡을 수 없다. 엔벨로프 계산식 자체는
# 건드리지 않고 시작 시각만 뒤로 민다.
func seed_entry_flash_elapsed_for_tests(slot: int, elapsed_sec: float) -> void:
	if slot < 0 or slot >= _slot_entry_flash_msec.size():
		return
	_slot_entry_flash_msec[slot] = Time.get_ticks_msec() - int(round(max(0.0, elapsed_sec) * 1000.0))


func is_entry_flash_emitting_for_tests(slot: int) -> bool:
	if slot < 0 or slot >= _entry_flash_particles.size():
		return false
	return _entry_flash_particles[slot].emitting


func _get_slot_inflow_progress(slot: int) -> float:
	# 0.0 = just-opened (shards far out), 1.0 = settled into orbit (steady state forever).
	if slot < 0 or slot >= _slot_open_msec.size():
		return 1.0
	var open_msec: int = _slot_open_msec[slot]
	if open_msec < 0:
		return 1.0
	var elapsed: float = float(Time.get_ticks_msec() - open_msec) / 1000.0
	if elapsed >= OPEN_BURST_DURATION_SEC:
		return 1.0
	return Tween.interpolate_value(0.0, 1.0, elapsed, OPEN_BURST_DURATION_SEC, Tween.TRANS_CUBIC, Tween.EASE_OUT)


func _draw_portal_pieces(slot: int, state: Dictionary) -> void:
	var center: Vector2 = _as_vector2(state.get("screen_center", Vector2.ZERO), Vector2.ZERO)
	var size: float = max(1.0, float(state.get("screen_size", BASE_SIZE)))
	var side: int = int(state.get("side", 1))
	var alpha: float = clamp(float(state.get("alpha", 1.0)), 0.0, 1.0)
	var entry_flash: float = _get_slot_entry_flash(slot)
	if alpha <= 0.0:
		_draw_open_burst_ring(slot, center, size, state)
		_draw_entry_flash_layers(center, size, side, state, entry_flash)
		return
	var progress: float = clamp(float(state.get("progress", 0.0)), 0.0, 1.0)
	var tint: Color = _as_color(state.get("tint", Color(0.92, 0.45, 1.0, 0.88)), Color(0.92, 0.45, 1.0, 0.88))
	var hot: Color = _as_color(state.get("hot", Color(1.0, 0.84, 0.36)), Color(1.0, 0.84, 0.36))
	var cyan := Color(0.36, 0.92, 1.0)
	var radius_size := Vector2(size * 0.24, size * 0.43)
	var side_sign: float = -1.0 if side < 0 else 1.0
	var local_phase: float = elapsed_sec * 1.65 + side_sign * 0.8 + progress * 2.2

	ImpactFlareTextureCache.draw_glow(self, center, size * (0.52 + breath_value * 0.05), tint, alpha * 0.10)
	_draw_oval_ring(center, radius_size * (0.76 + breath_value * 0.035), cyan, alpha * 0.16)
	_draw_orbit_shards(center, radius_size, side_sign, tint, hot, alpha, local_phase)
	_draw_swirl_arcs(center, radius_size, side_sign, tint, cyan, hot, alpha, local_phase)

	var throat_x: float = side_sign * radius_size.x * (0.32 + 0.05 * sin(local_phase * 1.6))
	draw_line(
		center + Vector2(throat_x, -radius_size.y * 0.86),
		center + Vector2(throat_x, radius_size.y * 0.86),
		Color(hot.r, hot.g, hot.b, alpha * 0.68),
		4.0 + pulse_value * 3.4,
		true
	)

	_draw_open_burst_ring(slot, center, size, state)
	_draw_entry_flash_layers(center, size, side, state, entry_flash)


# 통과한 벽문 하나에만 얹히는 섬광 겹. 싸구려 둘레선을 긋지 않고 전부
# 채움 조각(문틀 광검 · 스파이크 관 · 렌즈 스트릭 · 광대 · 빛창)으로 쌓는다.
func _draw_entry_flash_layers(
	center: Vector2,
	size: float,
	side: int,
	state: Dictionary,
	entry_flash: float
) -> void:
	if entry_flash <= 0.001:
		return
	var tint: Color = _as_color(state.get("tint", Color(0.92, 0.45, 1.0, 0.88)), Color(0.92, 0.45, 1.0, 0.88))
	var hot: Color = _as_color(state.get("hot", Color(1.0, 0.84, 0.36)), Color(1.0, 0.84, 0.36))
	var white_hot: Color = hot.lerp(Color(1.0, 1.0, 1.0), 0.62)
	var side_sign: float = -1.0 if side < 0 else 1.0
	# 상승 구간은 점 하나에서 터져 나오고, 감쇠 구간에서 퍼진다.
	var spread: float = 1.0 - entry_flash
	var radius := Vector2(size * 0.24, size * 0.43)

	# 1) 광대 — 문 전체를 감싸는 빛무리. 정점에서도 문 구조를 덮어
	#    흰 덩어리로 만들면 안 되므로 얇게 깐다.
	ImpactFlareTextureCache.draw_glow(
		self,
		center,
		size * (0.46 + spread * 0.40),
		white_hot,
		entry_flash * 0.22
	)
	# 정체색 광대를 한 겹 더 얹어 보라가 살아남게 한다.
	ImpactFlareTextureCache.draw_glow(
		self,
		center,
		size * (0.62 + spread * 0.30),
		tint,
		entry_flash * 0.20
	)

	# 2) 스파이크 관 — 봉인이 풀리며 벌어지는 26갈래. 정점의 주 실루엣이다.
	WarpGateFlashTextureCache.draw_crown(
		self,
		center,
		Vector2(size * (0.30 + spread * 0.34), size * (0.44 + spread * 0.40)),
		white_hot,
		entry_flash * 0.82
	)
	WarpGateFlashTextureCache.draw_crown(
		self,
		center,
		Vector2(size * (0.44 + spread * 0.46), size * (0.62 + spread * 0.52)),
		tint,
		entry_flash * 0.34
	)

	# 3) 문틀 광검 — 벽에 붙은 세로 틈이 하얗게 달아오른다.
	var seam_x: float = side_sign * radius.x * 0.30
	WarpGateFlashTextureCache.draw_seam(
		self,
		center + Vector2(seam_x, 0.0),
		Vector2(max(3.0, size * (0.070 - spread * 0.030)), radius.y * (1.02 + spread * 0.16)),
		white_hot,
		entry_flash * 0.86
	)
	WarpGateFlashTextureCache.draw_seam(
		self,
		center + Vector2(seam_x, 0.0),
		Vector2(max(6.0, size * (0.150 + spread * 0.070)), radius.y * (1.16 + spread * 0.26)),
		tint,
		entry_flash * 0.34
	)

	# 4) 가로 렌즈 스트릭 — 필드 안쪽으로 터지는 옆광.
	WarpGateFlashTextureCache.draw_streak(
		self,
		center + Vector2(-side_sign * size * 0.10 * spread, 0.0),
		Vector2(size * (0.52 + spread * 0.62), max(4.0, size * (0.085 - spread * 0.030))),
		white_hot,
		entry_flash * 0.52
	)

	# 5) 빛창 — 문 안쪽 반원으로만 뻗는 방사 빛기둥. 벽 바깥으로는 안 나간다.
	var base_angle: float = Vector2(-side_sign, 0.0).angle()
	for i in range(ENTRY_FLASH_SPEAR_COUNT):
		var ratio: float = float(i) / float(max(1, ENTRY_FLASH_SPEAR_COUNT - 1))
		var angle: float = base_angle - PI * 0.46 + ratio * PI * 0.92
		var reach: float = radius.x * (1.15 + spread * 2.20) * (0.68 + 0.46 * sin(ratio * PI))
		var half_len: float = reach * 0.5
		var half_thick: float = max(2.0, size * (0.032 - spread * 0.014))
		_draw_rotated_streak(
			center + Vector2(cos(angle), sin(angle)) * half_len,
			angle,
			half_len,
			half_thick,
			tint.lerp(white_hot, 0.55),
			entry_flash * (0.32 + 0.22 * sin(ratio * PI))
		)

	# 6) 핫 코어 — 마지막에 흰 점 하나로 못 박는다. 문 구조를 삼키지 않게
	#    작고 단단하게 유지한다.
	ImpactFlareTextureCache.draw_glow(
		self,
		center + Vector2(seam_x, 0.0),
		size * (0.048 + spread * 0.040),
		Color(1.0, 1.0, 1.0),
		entry_flash * 0.62
	)


# 회전한 렌즈 스트릭 조각. draw_texture_rect 는 회전을 못 하고,
# draw_set_transform 리셋은 호출자 변환을 오염시키므로(GRT-061) 정규화 UV 를
# 실은 사각 폴리곤으로 그린다 — 미정규화 UV 는 조용히 사라진다(GRT-033).
func _draw_rotated_streak(
	center: Vector2,
	angle: float,
	half_len: float,
	half_thick: float,
	color: Color,
	alpha: float
) -> void:
	if alpha <= 0.0 or half_len <= 0.0 or half_thick <= 0.0:
		return
	var axis := Vector2(cos(angle), sin(angle))
	var normal := Vector2(-axis.y, axis.x)
	var long_axis: Vector2 = axis * half_len
	var short_axis: Vector2 = normal * half_thick
	var points := PackedVector2Array([
		center - long_axis - short_axis,
		center + long_axis - short_axis,
		center + long_axis + short_axis,
		center - long_axis + short_axis,
	])
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0),
	])
	draw_colored_polygon(
		points,
		Color(color.r, color.g, color.b, alpha),
		uvs,
		WarpGateFlashTextureCache.get_streak_texture()
	)


func _draw_open_burst_ring(slot: int, center: Vector2, size: float, state: Dictionary) -> void:
	var burst_radius: float = _get_slot_open_burst_radius(slot)
	var burst_alpha: float = _get_slot_open_burst_alpha(slot)
	if burst_radius <= 0.0 or burst_alpha <= 0.001:
		return
	var tint: Color = _as_color(state.get("tint", Color(0.92, 0.45, 1.0, 0.88)), Color(0.92, 0.45, 1.0, 0.88))
	var hot: Color = _as_color(state.get("hot", Color(1.0, 0.84, 0.36)), Color(1.0, 0.84, 0.36))
	var base_radius := Vector2(size * 0.30, size * 0.50)
	var ring_radius: Vector2 = base_radius * (0.55 + burst_radius * 1.45)
	var ring_color: Color = tint.lerp(hot, 0.45)
	_draw_oval_ring(center, ring_radius, Color(ring_color.r, ring_color.g, ring_color.b), burst_alpha * 0.55)
	# Inner faster echo for extra punch.
	var inner_radius: Vector2 = base_radius * (0.40 + burst_radius * 0.95)
	_draw_oval_ring(center, inner_radius, Color(hot.r, hot.g, hot.b), burst_alpha * 0.35)


func _draw_orbit_shards(
	center: Vector2,
	radius_size: Vector2,
	side_sign: float,
	tint: Color,
	hot: Color,
	alpha: float,
	local_phase: float
) -> void:
	for i in range(SHARD_COUNT):
		var fi: float = float(i)
		var angle: float = local_phase * (0.85 + float(i % 3) * 0.12) * side_sign + fi * TAU / float(SHARD_COUNT)
		var length: float = 8.0 + float(i % 4) * 3.0 + pulse_value * 5.0
		var orbit: float = 0.78 + 0.10 * sin(local_phase + fi)
		var pos := center + Vector2(cos(angle) * radius_size.x * orbit, sin(angle) * radius_size.y * orbit)
		var tangent := Vector2(-sin(angle), cos(angle)) * side_sign
		var color: Color = hot if i % 3 == 0 else tint
		draw_line(
			pos - tangent * length * 0.45,
			pos + tangent * length * 0.55,
			Color(color.r, color.g, color.b, alpha * (0.30 + pulse_value * 0.18)),
			1.2 + pulse_value * 0.8,
			true
		)


func _draw_swirl_arcs(
	center: Vector2,
	radius_size: Vector2,
	side_sign: float,
	tint: Color,
	cyan: Color,
	hot: Color,
	alpha: float,
	local_phase: float
) -> void:
	for layer in range(4):
		var lf: float = float(layer)
		@warning_ignore("shadowed_variable_base_class")
		var scale: float = 0.42 + lf * 0.15
		var start: float = local_phase * (1.15 + lf * 0.12) * side_sign + lf * 1.38
		var sweep: float = PI * (0.34 + lf * 0.045) * side_sign
		var color: Color = tint.lerp(hot if layer % 2 == 0 else cyan, 0.42)
		_draw_ellipse_arc(
			center,
			radius_size * scale,
			start,
			sweep,
			Color(color.r, color.g, color.b, alpha * (0.34 - lf * 0.045)),
			max(1.0, 2.2 - lf * 0.24)
		)


func _draw_ellipse_arc(center: Vector2, radius_size: Vector2, start_angle: float, sweep: float, color: Color, width: float) -> void:
	if color.a <= 0.0:
		return
	var points := PackedVector2Array()
	for i in range(ARC_SEGMENTS + 1):
		var ratio: float = float(i) / float(ARC_SEGMENTS)
		var angle: float = start_angle + sweep * ratio
		points.append(center + Vector2(cos(angle) * radius_size.x, sin(angle) * radius_size.y))
	draw_polyline(points, color, width, true)


func _draw_oval_ring(center: Vector2, radius_size: Vector2, color: Color, alpha: float) -> void:
	var ring_ratio: float = max(0.001, float(ImpactShockwaveTextureCache.RING_RADIUS_RATIO))
	var half_extents: Vector2 = radius_size / ring_ratio
	draw_texture_rect(
		ImpactShockwaveTextureCache.get_full_ring_texture(),
		Rect2(center - half_extents, half_extents * 2.0),
		false,
		Color(color.r, color.g, color.b, alpha)
	)


static func _build_portal_core_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
render_mode blend_add, unshaded;

uniform float elapsed = 0.0;
uniform float pulse = 0.0;
uniform float breath = 0.0;
uniform float portal_alpha = 1.0;
uniform float side = 1.0;
uniform float burst_progress = 0.0;
uniform float open_brightness = 0.0;
// 입장 번쩍(피드백22-18). 통과한 쪽 문 슬롯에서만 0 을 넘는다.
uniform float entry_flash = 0.0;
uniform vec4 tint_color = vec4(0.92, 0.45, 1.0, 1.0);
uniform vec4 hot_color = vec4(1.0, 0.84, 0.36, 1.0);
uniform bool screen_clip_enabled = false;
uniform vec2 screen_clip_min_px = vec2(-100000.0);
uniform vec2 screen_clip_max_px = vec2(100000.0);
uniform float screen_clip_feather_px = 0.0;

float ring_band_at(float r, float center, float width) {
	return smoothstep(width, 0.0, abs(r - center));
}

void fragment() {
	vec2 screen_px = SCREEN_UV / SCREEN_PIXEL_SIZE;
	if (screen_clip_enabled && (
		screen_px.x < screen_clip_min_px.x
		|| screen_px.y < screen_clip_min_px.y
		|| screen_px.x >= screen_clip_max_px.x
		|| screen_px.y >= screen_clip_max_px.y
	)) {
		discard;
	}
	vec2 p = UV * 2.0 - vec2(1.0);
	p.x *= 1.72;
	float angle_raw = atan(p.y, p.x);
	vec2 dir = vec2(cos(angle_raw), sin(angle_raw));

	// Subtle radial refraction warp on the inner field — gives a depth bend.
	float refract_amp = 0.018 + pulse * 0.014;
	float refract_phase = sin(angle_raw * 3.0 - elapsed * 1.6) * refract_amp;
	vec2 p_warp = p + dir * refract_phase;
	float r = length(p_warp);
	float angle = atan(p_warp.y, p_warp.x);

	// Chromatic radial offset for the rim — R outside, B inside.
	float chroma = 0.022 + breath * 0.012;
	float r_red = length(p_warp - dir * chroma);
	float r_blue = length(p_warp + dir * chroma);

	// Envelope shapes.
	float outer = smoothstep(1.22, 0.10, r);
	float inner_void = smoothstep(0.14, 0.46, r);
	float core = smoothstep(0.20, 0.0, r) * (0.82 + pulse * 0.30);
	float core_pinpoint = smoothstep(0.07, 0.0, r);

	// Cinematic rim line — narrow, with chromatic ghost copies.
	float rim_main = ring_band_at(r, 0.985, 0.045) * (0.85 + pulse * 0.15);
	float rim_red = ring_band_at(r_red, 0.985, 0.062);
	float rim_blue = ring_band_at(r_blue, 0.985, 0.062);

	// Breathing inner ring.
	float ring_band = ring_band_at(r, 0.72 + breath * 0.05, 0.090);

	// Multi-octave swirl — two coarse + one detail.
	float spiral_a = sin(angle * 5.0 * side - elapsed * 4.2 + r * 13.0);
	float spiral_b = sin(angle * -7.0 * side + elapsed * 3.1 + r * 19.0);
	float spiral_c = sin(angle * 11.0 * side + elapsed * 5.5 + r * 27.0);
	float spiral = max(0.0, spiral_a) * 0.48
		+ max(0.0, spiral_b) * 0.30
		+ max(0.0, spiral_c) * 0.16;

	// Energy lanes (inward streaks).
	float lane_phase = fract(r * (3.4 + pulse * 0.50) + angle * 0.12 * side - elapsed * 0.86);
	float lane = smoothstep(0.36, 0.0, abs(lane_phase - 0.5));

	// Throat (tear-through-space slit on the wall side).
	float throat = smoothstep(0.085, 0.0, abs(p_warp.x - side * (0.58 + pulse * 0.05)))
		* smoothstep(1.02, 0.20, abs(p_warp.y));

	// Burst — open / wrap shockwave inside the disc.
	float burst = smoothstep(0.16, 0.0, abs(r - (0.36 + burst_progress * 0.52)))
		* (1.0 - burst_progress);

	// Entry flash — the wall the paddle actually crossed. The iris tears wide
	// open, a hard shockwave band runs out, and the whole disc washes white.
	float flash_spread = 1.0 - entry_flash;
	float flash_iris = smoothstep(0.30 + flash_spread * 0.62, 0.0, abs(p_warp.x - side * (0.46 + flash_spread * 0.20)))
		* smoothstep(1.08, 0.16, abs(p_warp.y))
		* entry_flash;
	float flash_band = smoothstep(0.22, 0.0, abs(r - (0.12 + flash_spread * 1.05)))
		* entry_flash;
	float flash_bloom = smoothstep(1.16, 0.0, r) * entry_flash;

	float interior_alpha = inner_void * (
		spiral * 0.22
		+ lane * 0.18
		+ ring_band * 0.36
		+ throat * 0.40
		+ burst * 0.50
		+ flash_iris * 0.72
		+ flash_band * 0.66
	);
	float rim_alpha = (rim_main + rim_red * 0.55 + rim_blue * 0.55) * 0.55;
	float core_alpha = core * 0.55 + core_pinpoint * 0.55;

	float alpha = outer * (interior_alpha + rim_alpha + core_alpha + flash_bloom * 0.30);
	alpha *= portal_alpha * (0.78 + pulse * 0.22 + open_brightness * 0.50 + entry_flash * 0.95);

	vec3 tint = tint_color.rgb;
	vec3 hot = hot_color.rgb;
	vec3 cyan = vec3(0.34, 0.92, 1.0);

	vec3 base = mix(tint, hot, clamp(throat * 0.80 + ring_band * 0.30 + burst * 0.55 + core * 0.45, 0.0, 1.0));
	base = mix(base, cyan, clamp(max(0.0, spiral_b) * 0.22 + lane * 0.16, 0.0, 0.42));

	// Apply chromatic offset only on the rim — warm shift outside, cool shift inside.
	vec3 rim_color = base;
	rim_color.r += rim_red * 0.50;
	rim_color.b += rim_blue * 0.50;
	float rim_blend = smoothstep(0.0, 0.02, rim_alpha);
	vec3 color = mix(base, rim_color, rim_blend);

	// Hot core pinpoint — white-yellow flash at the very center.
	color = mix(color, mix(hot, vec3(1.0), 0.55), core_pinpoint * 0.75);

	// Activation flash boost — brief warm-white wash on the whole disc.
	color = mix(color, mix(hot, vec3(1.0), 0.40), open_brightness * 0.35 * outer);

	// Entry flash — the crossed door blows out toward white, hottest at the
	// iris slit, with the violet identity surviving at the rim.
	color = mix(color, mix(hot, vec3(1.0), 0.72), clamp(flash_iris * 0.85 + flash_band * 0.55, 0.0, 1.0));
	color = mix(color, mix(hot, vec3(1.0), 0.45), entry_flash * 0.40 * outer);

	COLOR = vec4(color, clamp(alpha, 0.0, 0.99));
}
"""
	@warning_ignore("shadowed_variable_base_class")
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


static func _build_aura_particle_material() -> ParticleProcessMaterial:
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0.0, -1.0, 0.0)
	mat.spread = 180.0
	mat.gravity = Vector3.ZERO
	mat.initial_velocity_min = 18.0
	mat.initial_velocity_max = 70.0
	mat.radial_accel_min = -75.0
	mat.radial_accel_max = 18.0
	mat.tangential_accel_min = -160.0
	mat.tangential_accel_max = 160.0
	mat.damping_min = 16.0
	mat.damping_max = 48.0
	mat.scale_min = 0.020
	mat.scale_max = 0.068
	mat.color = Color(0.92, 0.45, 1.0, 0.46)
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mat.emission_sphere_radius = 72.0
	return mat


static func _build_spark_particle_material() -> ParticleProcessMaterial:
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(1.0, 0.0, 0.0)
	mat.spread = 180.0
	mat.gravity = Vector3.ZERO
	mat.initial_velocity_min = 36.0
	mat.initial_velocity_max = 118.0
	mat.radial_accel_min = 8.0
	mat.radial_accel_max = 80.0
	mat.tangential_accel_min = -110.0
	mat.tangential_accel_max = 110.0
	mat.damping_min = 26.0
	mat.damping_max = 92.0
	mat.scale_min = 0.018
	mat.scale_max = 0.054
	mat.color = Color(1.0, 0.84, 0.36, 0.72)
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mat.emission_sphere_radius = 64.0
	return mat


static func _build_streak_particle_material() -> ParticleProcessMaterial:
	# Inflow streaks — emit on a ring around the portal and accelerate
	# strongly inward, leaving long stretched trails toward the throat.
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0.0, 0.0, 0.0)
	mat.spread = 180.0
	mat.gravity = Vector3.ZERO
	mat.initial_velocity_min = 0.0
	mat.initial_velocity_max = 12.0
	# Negative radial accel pulls particles toward the emitter center.
	mat.radial_accel_min = -440.0
	mat.radial_accel_max = -260.0
	mat.tangential_accel_min = -40.0
	mat.tangential_accel_max = 40.0
	mat.damping_min = 0.0
	mat.damping_max = 14.0
	mat.scale_min = 0.030
	mat.scale_max = 0.085
	mat.color = Color(0.92, 0.45, 1.0, 0.42)
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	mat.emission_ring_axis = Vector3(0.0, 0.0, 1.0)
	mat.emission_ring_radius = 165.0
	mat.emission_ring_inner_radius = 135.0
	mat.emission_ring_height = 0.0
	# Stretch particles along their motion vector for streak look.
	mat.particle_flag_align_y = false
	return mat


static func _build_entry_flash_particle_material() -> ParticleProcessMaterial:
	# 입장 번쩍 전용 폭발. 문 목에서 바깥으로 한 번에 터지고 급감쇠한다.
	# 상시 방출이 아니라 one_shot 이라 통과 프레임에만 존재한다.
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(1.0, 0.0, 0.0)
	mat.spread = 180.0
	mat.gravity = Vector3.ZERO
	mat.initial_velocity_min = 190.0
	mat.initial_velocity_max = 470.0
	mat.radial_accel_min = 40.0
	mat.radial_accel_max = 220.0
	mat.tangential_accel_min = -140.0
	mat.tangential_accel_max = 140.0
	mat.damping_min = 320.0
	mat.damping_max = 720.0
	mat.scale_min = 0.026
	mat.scale_max = 0.098
	mat.color = Color(1.0, 0.94, 0.72, 0.88)
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mat.emission_sphere_radius = 26.0
	return mat


func _make_additive_material() -> ShaderMaterial:
	return ScreenClipCanvasMaterial.build_material(true)


func _sync_screen_clip_materials() -> void:
	var to_framebuffer: Transform2D = _canvas_to_framebuffer_transform()
	var fb_min: Vector2 = to_framebuffer * _screen_clip_min_canvas
	var fb_max: Vector2 = to_framebuffer * _screen_clip_max_canvas
	ScreenClipCanvasMaterial.apply_clip(
		_immediate_clip_material,
		_screen_clip_enabled,
		fb_min,
		fb_max
	)
	ScreenClipCanvasMaterial.apply_clip(
		_additive_material,
		_screen_clip_enabled,
		fb_min,
		fb_max
	)
	for core_material in _core_materials:
		_apply_screen_clip_to_material(core_material)


func _apply_screen_clip_to_material(clip_material: ShaderMaterial) -> void:
	if clip_material == null:
		return
	var to_framebuffer: Transform2D = _canvas_to_framebuffer_transform()
	ScreenClipCanvasMaterial.apply_clip(
		clip_material,
		_screen_clip_enabled,
		to_framebuffer * _screen_clip_min_canvas,
		to_framebuffer * _screen_clip_max_canvas
	)


func _canvas_to_framebuffer_transform() -> Transform2D:
	if not is_inside_tree():
		return Transform2D.IDENTITY
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return Transform2D.IDENTITY
	var xform: Transform2D = viewport.get_final_transform() * get_canvas_transform()
	var framebuffer_scale: Vector2 = xform.get_scale()
	if framebuffer_scale.x <= 0.0001 or framebuffer_scale.y <= 0.0001:
		return Transform2D.IDENTITY
	return xform


func _coerce_portal_states(next_portal_states: Array) -> Array[Dictionary]:
	var typed_states: Array[Dictionary] = []
	for state in next_portal_states:
		if state is Dictionary:
			typed_states.append((state as Dictionary).duplicate(false))
	return typed_states


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback


func _as_color(value: Variant, fallback: Color) -> Color:
	if value is Color:
		return value
	return fallback

extends Node2D

# 금기개함 개함 연출(피드백25 E2). 시계는 배치 C 의 selection_state.timer_frames / 60 뿐이다
# (자체 시계 금지 — 스킵으로 t 가 점프하면 같이 점프하고, 지나친 이벤트는 발화하지 않는다).
# 겹: 뚜껑 틈 안광(밴드 1 + 광선 3, 베이크 글로우) → 0.75 폭발 플레어(베이크 방사 조각) +
# 자개 광택 스윕(몸체 텍스처 × pandora_pearl_sweep 셰이더, 텍스처 알파 = 클립) + 금가루 분수(ADD)
# + 먼지 퍼프(MIX) → 아이템 함마다 스파크 팝 + 착지 먼지 → ≥1.55 함 속 잔광(느린 맥동, 확정 꼬리 페이드).
# 캔버스 직속 top_level 호스트(E1 방식): 오버레이 즉시 드로우(C 드로어) 위에 그려진다.
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Layout := preload("res://scripts/items/pandora_casket_layout.gd")
const LightShader := preload("res://shaders/ember_victory_light.gdshader")
const SweepShader := preload("res://shaders/pandora_pearl_sweep.gdshader")
# Mirrors pandora_legacy_selection_state.CARD_COUNT (three launched item boxes).
const CARD_COUNT := 3
const GLOW_SIZE := 128
const FLARE_SIZE := 256
const SEAM_FADE_END := 0.95
const FLARE_DURATION := 0.35
const SWEEP_DURATION := 0.50
const AFTERGLOW_START := 0.85
const GOLD_LIFETIME := 0.95
const DUST_LIFETIME := 0.85
const SPARK_LIFETIME := 0.55
# Painted lid front edge in C1 lid-source pixels (alpha bbox top row, docs/art_candidates/
# feedback25_forbidden_casket/qa/asset_metrics.json). C's homography maps it onto the seam.
const LID_FRONT_EDGE: Array[Vector2] = [Vector2(25, 43), Vector2(998, 43)]
const GOLD_COLOR := Color(1.0, 0.86, 0.42)
const SEAM_COLOR := Color(1.0, 0.80, 0.36)
const DUST_COLOR := Color(0.42, 0.31, 0.19, 0.32)
const PARTICLE_FLAGS := GPUParticles2D.EMIT_FLAG_POSITION | GPUParticles2D.EMIT_FLAG_VELOCITY | GPUParticles2D.EMIT_FLAG_COLOR
const FxParticleLayer := preload("res://scripts/effects/fx_particle_layer.gd")

var playing := false
var reduced_fx := false
var elapsed := -1.0
var seam: Sprite2D
var rays: Array[Sprite2D] = []
var flare: Sprite2D
var sweep: Sprite2D
var afterglow: Sprite2D
var dust: FxParticleLayer
var gold: FxParticleLayer
var sparks: FxParticleLayer
var burst_count := 0
var pop_count := 0
var landing_count := 0
var skip_count := 0
var _light: ShaderMaterial
var _sweep_material: ShaderMaterial
var _glow_texture: ImageTexture
var _flare_texture: ImageTexture
var _warm_viewport: SubViewport
var _rng := RandomNumberGenerator.new()
var _last_t := -1.0
var _scale := 1.0
var _gold_until := -1.0
var _dust_until := -1.0
var _sparks_until := -1.0
var _burst_done := false
var _pops := PackedByteArray()
var _landings := PackedByteArray()
var _warm_frame := -1
var _warm_ready := false


func _init() -> void:
	name = "PandoraCasketOpenFxHost"
	z_index = 90
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_process(false)
	set_physics_process(false)
	hide()


func attach(canvas: Node) -> void:
	if get_parent() == null and is_instance_valid(canvas):
		canvas.add_child(self)


# Equipped-run prewarm only (same gate as C's chrome). First call bakes the two glow
# pieces, builds the pool and issues one hidden warm draw per material inside a 16-square
# offscreen target (GRT-042); the next call parks everything and returns true.
func prewarm() -> bool:
	if is_instance_valid(flare):
		if Engine.get_process_frames() <= _warm_frame + 1:
			return false
		if not _warm_ready:
			for node: Node in [gold, dust, sparks, flare, sweep]:
				_warm_viewport.remove_child(node)
				add_child(node)
				(node as CanvasItem).hide()
			for particles: FxParticleLayer in [gold, dust, sparks]:
				particles.restart()
				particles.emitting = false
			_warm_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			_warm_ready = true
		return true
	if not Pieces.is_prewarmed():
		return false
	var spark := Pieces.get_texture(Pieces.PIECE_SPARK)
	var smoke := Pieces.get_texture(Pieces.PIECE_SMOKE)
	if spark == null or smoke == null:
		return false
	_glow_texture = ImageTexture.create_from_image(_bake_glow())
	_flare_texture = ImageTexture.create_from_image(_bake_flare())
	_light = ShaderMaterial.new()
	_light.shader = LightShader
	_sweep_material = ShaderMaterial.new()
	_sweep_material.shader = SweepShader
	_warm_viewport = SubViewport.new()
	_warm_viewport.name = "PandoraOpenWarm16"
	_warm_viewport.size = Vector2i(16, 16)
	_warm_viewport.transparent_bg = true
	_warm_viewport.disable_3d = true
	_warm_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_warm_viewport)
	seam = _sprite("LidSeamLight", _glow_texture, _light)
	for index in range(3):
		rays.append(_sprite("LidSeamRay%d" % index, _glow_texture, _light))
	afterglow = _sprite("CasketAfterglow", _glow_texture, _light)
	flare = _sprite("OpenFlare", _flare_texture, _light)
	sweep = _sprite("PearlSweep", spark, _sweep_material)
	dust = _particles("OpenDust", smoke, null, 32, DUST_LIFETIME, Vector3(0, -6, 0), 0.30, 0.55)
	gold = _particles("GoldDust", spark, _light, 128, GOLD_LIFETIME, Vector3(0, 420, 0), 0.10, 0.26)
	sparks = _particles("BoxSparks", spark, _light, 64, SPARK_LIFETIME, Vector3(0, 300, 0), 0.14, 0.30)
	_pops.resize(CARD_COUNT)
	_landings.resize(CARD_COUNT)
	# Warm draws with the real materials, hidden inside the offscreen target.
	for node: Node in [gold, dust, sparks, flare, sweep]:
		remove_child(node)
		_warm_viewport.add_child(node)
		(node as CanvasItem).show()
	flare.position = Vector2(8, 8)
	flare.scale = Vector2.ONE * (16.0 / FLARE_SIZE)
	sweep.position = Vector2(8, 8)
	sweep.scale = Vector2.ONE * (16.0 / float(Pieces.SPARK_SIZE))
	_sweep_material.set_shader_parameter("sweep", 0.5)
	for particles: FxParticleLayer in [gold, dust, sparks]:
		particles.visibility_rect = Rect2(-64, -64, 144, 144)
		particles.emit_particle(Transform2D(0, Vector2(8, 8)), Vector2.ZERO, Color(GOLD_COLOR, 0.8), Color(), PARTICLE_FLAGS)
	_warm_frame = Engine.get_process_frames()
	return false


func is_prewarmed() -> bool:
	return _warm_ready


static func _bake_glow() -> Image:
	var image := Image.create(GLOW_SIZE, GLOW_SIZE, false, Image.FORMAT_RGBA8)
	var center := (float(GLOW_SIZE) - 1.0) * 0.5
	for y in range(GLOW_SIZE):
		for x in range(GLOW_SIZE):
			var r := Vector2((x - center) / center, (y - center) / center).length()
			var alpha := exp(-r * r * 4.2) * clampf((1.0 - r) / 0.12, 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0)))
	image.generate_mipmaps()
	return image


static func _bake_flare() -> Image:
	var image := Image.create(FLARE_SIZE, FLARE_SIZE, false, Image.FORMAT_RGBA8)
	var center := (float(FLARE_SIZE) - 1.0) * 0.5
	for y in range(FLARE_SIZE):
		for x in range(FLARE_SIZE):
			var offset := Vector2((x - center) / center, (y - center) / center)
			var r := offset.length()
			var angle := offset.angle()
			var core := exp(-r * r * 9.0)
			var rays_value := pow(maxf(0.0, cos(angle * 8.0)), 24.0) * exp(-r * 2.6) * 0.9
			var minor := pow(maxf(0.0, cos(angle * 8.0 + PI)), 40.0) * exp(-r * 3.4) * 0.45
			var alpha := (core + rays_value + minor) * clampf((1.0 - r) / 0.1, 0.0, 1.0)
			var warm := clampf(1.0 - r * 0.7, 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, lerpf(0.82, 1.0, warm), lerpf(0.55, 1.0, warm), clampf(alpha, 0.0, 1.0)))
	image.generate_mipmaps()
	return image


func _sprite(node_name: String, texture: Texture2D, shader_material: Material) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.texture = texture
	sprite.material = shader_material
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.hide()
	add_child(sprite)
	return sprite


func _particles(node_name: String, texture: Texture2D, shader_material: Material, count: int, lifetime: float,
	gravity: Vector3, scale_min: float, scale_max: float) -> FxParticleLayer:
	var particles := FxParticleLayer.new()
	particles.name = node_name
	particles.texture = texture
	particles.material = shader_material
	particles.amount = count
	particles.lifetime = lifetime
	particles.emitting = false
	particles.local_coords = true
	particles.use_fixed_seed = true
	particles.random_seed = 250913
	var motion := ParticleProcessMaterial.new()
	motion.gravity = gravity
	motion.damping_min = 40.0 if shader_material != null else 18.0
	motion.damping_max = 90.0 if shader_material != null else 30.0
	motion.scale_min = scale_min
	motion.scale_max = scale_max
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = gradient
	motion.color_ramp = ramp
	particles.process_material = motion
	particles.hide()
	add_child(particles)
	return particles


# Draw-pass consumer. `state` is C's selection state, `body_texture` C's loaded body art.
func sync(state: Object, body_texture: Texture2D, view: Vector2, lod: bool) -> void:
	if not _warm_ready or state == null:
		return
	if not bool(state.is_active()):
		if playing:
			tear_down()
		return
	var t: float = float(state.timer_frames) / 60.0
	if not playing:
		# A late first frame never fires the events C's clock has already passed.
		_begin(body_texture, view, lod)
		_mark_passed_events(t)
	elif t > _last_t + 0.30 or t < _last_t:
		# C skipped (timer jump) or restarted: transient layers vanish and no passed event fires.
		skip_count += 1
		_retire_transients()
		_burst_done = false
		_pops.fill(0)
		_landings.fill(0)
		_mark_passed_events(t)
	elapsed = t
	_sample(state, t, view)
	_last_t = t


func _begin(body_texture: Texture2D, view: Vector2, lod: bool) -> void:
	playing = true
	reduced_fx = lod
	burst_count = 0
	pop_count = 0
	landing_count = 0
	skip_count = 0
	_last_t = -1.0
	_gold_until = -1.0
	_dust_until = -1.0
	_sparks_until = -1.0
	_burst_done = false
	_pops.fill(0)
	_landings.fill(0)
	_rng.seed = 250913
	_scale = maxf(0.5, view.y / 750.0)
	# Fallback runs (C draws no casket) have no body art: the pearl sweep stays hidden.
	sweep.texture = body_texture
	for particles: FxParticleLayer in [gold, dust, sparks]:
		var motion := particles.process_material as ParticleProcessMaterial
		var base_min := 0.30 if particles == dust else (0.10 if particles == gold else 0.14)
		var base_max := 0.55 if particles == dust else (0.26 if particles == gold else 0.30)
		motion.scale_min = base_min * _scale
		motion.scale_max = base_max * _scale
		particles.visibility_rect = Rect2(Vector2.ZERO, view)
		particles.restart()
		particles.emitting = false
		particles.hide()
	_retire_transients()
	show()


func _retire_transients() -> void:
	seam.hide()
	for ray: Sprite2D in rays:
		ray.hide()
	flare.hide()
	sweep.hide()
	for particles: FxParticleLayer in [gold, dust, sparks]:
		particles.restart()
		particles.emitting = false
		particles.hide()
	_gold_until = -1.0
	_dust_until = -1.0
	_sparks_until = -1.0


# Marks (never fires) every event C's clock has already passed. Counters stay untouched.
func _mark_passed_events(t: float) -> void:
	if t >= Layout.LID_OPEN_START:
		_burst_done = true
	for index in range(CARD_COUNT):
		if t >= _pop_time(index):
			_pops[index] = 1
		if t >= _landing_time(index):
			_landings[index] = 1


static func _pop_time(index: int) -> float:
	return Layout.LAUNCH_START + index * Layout.LAUNCH_STAGGER


static func _landing_time(index: int) -> float:
	var start := _pop_time(index)
	return start + minf(Layout.FLIGHT_DURATION, Layout.SELECTABLE_START - start)


func _sample(state: Object, t: float, view: Vector2) -> void:
	var body := Layout.animated_body_rect(view, t)
	var origin := body.position + Vector2(body.size.x * 0.5, body.size.y * 0.29)
	var tail: float = float(state.confirm_progress()) if bool(state.confirming) else 0.0
	var glow_px := float(GLOW_SIZE)
	# 0.35~0.75 (fading to 0.95): light leaking through the lid seam.
	var seam_alpha := 0.0
	if t >= Layout.SKIP_START and t < SEAM_FADE_END:
		var rise := smoothstep(Layout.SKIP_START, Layout.SKIP_START + 0.18, t)
		var pulse := 0.78 + 0.22 * sin((t - Layout.SKIP_START) * TAU * 3.0)
		seam_alpha = rise * pulse * (1.0 - smoothstep(Layout.LID_OPEN_START, SEAM_FADE_END, t))
	seam.visible = seam_alpha > 0.005
	for ray: Sprite2D in rays:
		ray.visible = seam.visible
	if seam.visible:
		var left := Layout.lid_point(LID_FRONT_EDGE[0], body, t)
		var right := Layout.lid_point(LID_FRONT_EDGE[1], body, t)
		var length := left.distance_to(right)
		seam.position = (left + right) * 0.5
		seam.rotation = (right - left).angle()
		seam.scale = Vector2(length * 0.66 / glow_px, body.size.y * 0.11 / glow_px)
		seam.modulate = Color(SEAM_COLOR, seam_alpha)
		for index in range(rays.size()):
			var ray := rays[index]
			var along := 0.30 + 0.20 * index
			var foot := left.lerp(right, along)
			var height := body.size.y * (0.22 + 0.06 * index) * (0.8 + 0.2 * sin(t * 9.0 + index))
			ray.position = foot + Vector2(0.0, -height * 0.45)
			ray.rotation = 0.0
			ray.scale = Vector2(body.size.x * 0.07 / glow_px, height / glow_px)
			ray.modulate = Color(SEAM_COLOR, seam_alpha * 0.7)
	# 0.75: flare + pearl sweep + gold fountain + dust puff (edge-triggered by C's clock).
	if t >= Layout.LID_OPEN_START and not _burst_done:
		_burst_done = true
		burst_count += 1
		_emit_open_burst(origin, body)
	var flare_age := t - Layout.LID_OPEN_START
	flare.visible = flare_age >= 0.0 and flare_age < FLARE_DURATION
	if flare.visible:
		var p := flare_age / FLARE_DURATION
		flare.position = origin + Vector2(0.0, -body.size.y * 0.04)
		flare.rotation = p * 0.35
		flare.scale = Vector2.ONE * (body.size.x * 0.62 / FLARE_SIZE) * lerpf(1.0, 2.2, p)
		flare.modulate = Color(1.0, 0.94, 0.78, sin(p * PI) * 0.95)
	var sweep_age := t - Layout.LID_OPEN_START
	sweep.visible = sweep_age >= 0.0 and sweep_age < SWEEP_DURATION and sweep.texture != null
	if sweep.visible:
		var source := sweep.texture.get_size()
		sweep.position = body.get_center()
		sweep.scale = body.size / source
		_sweep_material.set_shader_parameter("sweep", lerpf(-0.15, 1.15, sweep_age / SWEEP_DURATION))
		_sweep_material.set_shader_parameter("intensity", 1.25 if reduced_fx else 1.0)
		sweep.modulate = Color(1, 1, 1, sin(sweep_age / SWEEP_DURATION * PI) * 0.9 + 0.1)
	# 0.95~1.55: one spark pop per launched item box, landing dust when it settles.
	for index in range(CARD_COUNT):
		if _pops[index] == 0 and t >= _pop_time(index):
			_pops[index] = 1
			pop_count += 1
			_emit_pop(origin)
		if _landings[index] == 0 and t >= _landing_time(index):
			_landings[index] = 1
			landing_count += 1
			var card := Layout.card_rect(index, view)
			_emit_landing(Vector2(card.get_center().x, card.end.y - card.size.y * 0.06))
	gold.visible = t < _gold_until
	dust.visible = t < _dust_until
	sparks.visible = t < _sparks_until
	# 0.75~1.25: interior gush right after opening, then the slow 0.4~0.6 pulse (>= 0.85 ramp);
	# the confirmation tail fades it out.
	var gush := (1.0 - smoothstep(Layout.LID_OPEN_START, Layout.LID_OPEN_START + 0.5, t)) * 0.9 if t >= Layout.LID_OPEN_START else 0.0
	var glow_in := smoothstep(AFTERGLOW_START, Layout.SELECTABLE_START, t)
	var glow_alpha := maxf(gush, glow_in * (0.5 + 0.1 * sin(t * TAU / 1.6)))
	afterglow.visible = glow_alpha > 0.0 and tail < 1.0
	if afterglow.visible:
		afterglow.position = origin + Vector2(0.0, body.size.y * 0.02)
		afterglow.scale = Vector2(body.size.x * 0.46 / glow_px, body.size.y * 0.30 / glow_px)
		afterglow.modulate = Color(GOLD_COLOR, glow_alpha * (1.0 - tail))


func _emit_open_burst(origin: Vector2, body: Rect2) -> void:
	var elapsed_t := elapsed
	gold.show()
	dust.show()
	gold.restart()
	dust.restart()
	gold.emitting = false
	dust.emitting = false
	var gold_count := 36 if reduced_fx else 72
	for _index in range(gold_count):
		var angle := -PI * 0.5 + _rng.randf_range(-0.6, 0.6)
		var speed := _rng.randf_range(180.0, 420.0) * _scale
		var point := origin + Vector2(_rng.randf_range(-0.18, 0.18) * body.size.x, _rng.randf_range(-6.0, 6.0) * _scale)
		var tint := GOLD_COLOR.lerp(Color(1.0, 0.98, 0.9), _rng.randf())
		gold.emit_particle(Transform2D(0.0, point), Vector2.from_angle(angle) * speed, Color(tint, 0.9), Color(), PARTICLE_FLAGS)
	var dust_count := 6 if reduced_fx else 12
	for _index in range(dust_count):
		var point := origin + Vector2(_rng.randf_range(-0.22, 0.22) * body.size.x, _rng.randf_range(-4.0, 10.0) * _scale)
		var velocity := Vector2(_rng.randf_range(-70.0, 70.0), _rng.randf_range(-60.0, -18.0)) * _scale
		dust.emit_particle(Transform2D(0.0, point), velocity, DUST_COLOR, Color(), PARTICLE_FLAGS)
	_gold_until = maxf(_gold_until, elapsed_t + GOLD_LIFETIME)
	_dust_until = maxf(_dust_until, elapsed_t + DUST_LIFETIME)


func _emit_pop(origin: Vector2) -> void:
	sparks.show()
	var count := 5 if reduced_fx else 9
	for _index in range(count):
		var angle := -PI * 0.5 + _rng.randf_range(-1.1, 1.1)
		var speed := _rng.randf_range(120.0, 260.0) * _scale
		sparks.emit_particle(Transform2D(0.0, origin + Vector2(_rng.randf_range(-10.0, 10.0), 0.0) * _scale), Vector2.from_angle(angle) * speed,
			Color(1.0, 0.95, 0.75, 0.9), Color(), PARTICLE_FLAGS)
	_sparks_until = maxf(_sparks_until, elapsed + SPARK_LIFETIME)


func _emit_landing(foot: Vector2) -> void:
	dust.show()
	var count := 3 if reduced_fx else 5
	for _index in range(count):
		var velocity := Vector2(_rng.randf_range(-50.0, 50.0), _rng.randf_range(-24.0, -6.0)) * _scale
		dust.emit_particle(Transform2D(0.0, foot + Vector2(_rng.randf_range(-12.0, 12.0), 0.0) * _scale), velocity, DUST_COLOR, Color(), PARTICLE_FLAGS)
	_dust_until = maxf(_dust_until, elapsed + DUST_LIFETIME * 0.7)


func transient_layer_count() -> int:
	if not playing:
		return 0
	var count := int(seam.visible) + int(flare.visible) + int(sweep.visible) + int(gold.visible) + int(dust.visible) + int(sparks.visible)
	for ray: Sprite2D in rays:
		count += int(ray.visible)
	return count


func active_layer_count() -> int:
	if not playing:
		return 0
	return transient_layer_count() + int(afterglow.visible)


# Explicit lifecycle: C selection clear (finish / cancel / boundary normalize / runtime clear),
# inactive state observed by the draw pass, and renderer destruction all land here.
func tear_down(free_self: bool = false) -> void:
	playing = false
	elapsed = -1.0
	_last_t = -1.0
	if _warm_ready:
		_retire_transients()
		afterglow.hide()
	hide()
	if free_self:
		queue_free()

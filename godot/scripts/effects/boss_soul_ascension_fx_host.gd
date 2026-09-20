extends "res://scripts/core/battle_field_fx_host.gd"

signal retired

const SnapshotCanvas := preload("res://scripts/effects/boss_soul_snapshot_canvas.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const BodyShader := preload("res://shaders/boss_soul_dissolve.gdshader")
const SoulShader := preload("res://shaders/boss_soul_light.gdshader")
const LightShader := preload("res://shaders/ember_victory_light.gdshader")
const Quality := preload("res://scripts/core/battle_render_quality.gd")
const FxParticleLayer := preload("res://scripts/effects/fx_particle_layer.gd")
const DURATION := 2.4
const PARTICLE_FLAGS := GPUParticles2D.EMIT_FLAG_POSITION | GPUParticles2D.EMIT_FLAG_VELOCITY | GPUParticles2D.EMIT_FLAG_COLOR

var snapshot_viewport: SubViewport
var snapshot_canvas: Node2D
var body: Sprite2D
var soul: Sprite2D
var halo: Sprite2D
var dust: FxParticleLayer
var wisps: FxParticleLayer
var elapsed := 0.0
var reduced_fx := false
var playing := false
var _clip: Control
var _body_material: ShaderMaterial
var _soul_material: ShaderMaterial
var _center := Vector2.ZERO
var _foot := Vector2.ZERO
var _rng := RandomNumberGenerator.new()
var _wisp_accumulator := 0.0
var _burst_done := false
var _warm_body: Sprite2D
var _warm_soul: Sprite2D
var _warm_frame := -1
var _warm_ready := false


func _init() -> void:
	name = "BossSoulAscensionFxHost"
	z_index = 70
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	hide()


# Called only by the staged boot owner. No beat-time nodes/resources/images.
func prewarm() -> bool:
	if is_instance_valid(snapshot_viewport):
		if Engine.get_process_frames() <= _warm_frame + 1:
			return false
		if not _warm_ready:
			for particles: FxParticleLayer in [dust, wisps]:
				particles.reparent(_clip, false)
				particles.hide()
				particles.restart()
				particles.emitting = false
			_warm_body.hide()
			_warm_soul.hide()
			_warm_ready = true
		return true
	if not Pieces.is_prewarmed():
		return false
	_clip = Control.new()
	_clip.name = "BossSoulPlayfieldClip"
	_clip.size = Vector2(760, 750)
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clip)
	snapshot_viewport = SubViewport.new()
	snapshot_viewport.name = "BossSoulSnapshot512"
	snapshot_viewport.size = Vector2i(512, 512)
	snapshot_viewport.transparent_bg = true
	snapshot_viewport.disable_3d = true
	snapshot_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	snapshot_canvas = SnapshotCanvas.new()
	snapshot_viewport.add_child(snapshot_canvas)
	add_child(snapshot_viewport)
	_body_material = ShaderMaterial.new()
	_body_material.shader = BodyShader
	_soul_material = ShaderMaterial.new()
	_soul_material.shader = SoulShader
	# Retained, material-bearing draws in the real offscreen target. Merely
	# swapping CanvasItem.material on one immediate draw is not PSO proof.
	_warm_body = Sprite2D.new()
	_warm_body.texture = Pieces.get_texture(Pieces.PIECE_SPARK)
	_warm_body.material = _body_material
	_warm_body.position = Vector2(192, 256)
	snapshot_viewport.add_child(_warm_body)
	_warm_soul = Sprite2D.new()
	_warm_soul.texture = _warm_body.texture
	_warm_soul.material = _soul_material
	_warm_soul.position = Vector2(320, 256)
	_soul_material.set_shader_parameter("opacity", 0.65)
	snapshot_viewport.add_child(_warm_soul)
	_warm_frame = Engine.get_process_frames()
	var additive := ShaderMaterial.new()
	additive.shader = LightShader
	body = _sprite("FadingBossBody", snapshot_viewport.get_texture(), _body_material)
	soul = _sprite("AscendingBossSoul", snapshot_viewport.get_texture(), _soul_material)
	halo = _sprite("SoulEvaporationHalo", Pieces.get_texture(Pieces.PIECE_HALO), additive)
	dust = _particles("BossSoulDust", Pieces.get_texture(Pieces.PIECE_SMOKE), null, 16, 0.5)
	wisps = _particles("BossSoulWisps", Pieces.get_texture(Pieces.PIECE_SPARK), additive, 64, 0.5)
	for particles: FxParticleLayer in [dust, wisps]:
		particles.reparent(snapshot_viewport, false)
		particles.show()
		particles.emit_particle(Transform2D(0, Vector2(256, 256)), Vector2.ZERO, Color.WHITE, Color(), PARTICLE_FLAGS)
	return false


func _sprite(node_name: String, texture: Texture2D, shader_material: Material) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.texture = texture
	sprite.material = shader_material
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.hide()
	_clip.add_child(sprite)
	return sprite


func _particles(node_name: String, texture: Texture2D, shader_material: Material, count: int, lifetime: float) -> FxParticleLayer:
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
	particles.visibility_rect = Rect2(0, 0, 760, 750)
	var motion := ParticleProcessMaterial.new()
	motion.gravity = Vector3(0, -8, 0)
	motion.damping_min = 12.0
	motion.damping_max = 20.0
	motion.scale_min = 0.20
	motion.scale_max = 0.38 if shader_material != null else 0.40
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = gradient
	motion.color_ramp = ramp
	particles.process_material = motion
	particles.hide()
	_clip.add_child(particles)
	return particles


func sync_layout(offset: Vector2, size: Vector2) -> void:
	position = offset
	var render_scale := maxf(0.001, size.y / 750.0)
	scale = Vector2.ONE * render_scale
	var field_size := size / render_scale
	if _clip != null:
		_clip.size = field_size
	if dust != null:
		dust.visibility_rect = Rect2(Vector2.ZERO, field_size)
	if wisps != null:
		wisps.visibility_rect = Rect2(Vector2.ZERO, field_size)


func begin(source: Dictionary) -> bool:
	if source.is_empty() or not _warm_ready or not is_inside_tree():
		return false
	tear_down()
	process_mode = Node.PROCESS_MODE_INHERIT
	playing = true
	_warm_body.hide()
	_warm_soul.hide()
	elapsed = 0.0
	_rng.seed = 250913
	_wisp_accumulator = 0.0
	_burst_done = false
	reduced_fx = Quality.is_fps_cap_lod_active() or Quality.is_high_refresh_lod_active()
	wisps.amount = 32 if reduced_fx else 64
	dust.amount = 8 if reduced_fx else 16
	_center = source.center
	var visual_size: Vector2 = source.draw_size
	_foot = _center + Vector2(0, minf(visual_size.y * 0.38, 90))
	var uv_y := Vector2(0.5 - visual_size.y / 1024.0, 0.5 + visual_size.y / 1024.0)
	_body_material.set_shader_parameter("body_uv_y", uv_y)
	_soul_material.set_shader_parameter("body_uv_y", uv_y)
	snapshot_canvas.capture(source.renderer, source.context, _center)
	snapshot_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	dust.show()
	wisps.show()
	dust.restart()
	wisps.restart()
	dust.emitting = false
	wisps.emitting = false
	for _index in range(6 if reduced_fx else 12):
		var point := _foot + Vector2(_rng.randf_range(-20, 20), _rng.randf_range(-2, 2))
		var velocity := Vector2(_rng.randf_range(-26, 26), _rng.randf_range(-12, -3))
		dust.emit_particle(Transform2D(0, point), velocity, Color(0.45, 0.33, 0.22, 0.40), Color(), PARTICLE_FLAGS)
	sample(0.0, 0.0)
	return true


func sample(time: float, delta: float) -> void:
	if not playing:
		return
	elapsed = clampf(time, 0.0, DURATION)
	var weakness := clampf(elapsed / 0.35, 0.0, 1.0)
	var rise := clampf((elapsed - 0.5) / 1.3, 0.0, 1.0)
	var eased: float = Tween.interpolate_value(0.0, 1.0, rise, 1.0, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	var evaporation := clampf((elapsed - 1.8) / 0.4, 0.0, 1.0)
	body.position = _center + Vector2(sin(elapsed * 28.0) * (1.0 - weakness), weakness * 6.0)
	body.visible = elapsed < 1.8
	_body_material.set_shader_parameter("weakness", weakness)
	_body_material.set_shader_parameter("dissolve", rise)
	soul.position = _center + Vector2(sin(elapsed * 7.0) * 3.0 * rise, 6.0 - 140.0 * eased)
	soul.scale = Vector2.ONE * lerpf(1.0, 1.12, eased)
	_soul_material.set_shader_parameter("body_offset_uv", (soul.position - body.position) / 512.0)
	_soul_material.set_shader_parameter("soul_scale", soul.scale.x)
	_soul_material.set_shader_parameter("body_dissolve", rise)
	soul.visible = elapsed >= 0.5 and elapsed < 2.2
	_soul_material.set_shader_parameter("opacity", minf(1.0, rise * 5.0) * 0.65 * (1.0 - evaporation))
	_soul_material.set_shader_parameter("evaporation", evaporation)
	if elapsed >= 0.5 and elapsed < 1.8:
		_wisp_accumulator += maxf(0.0, delta) * (14.0 if reduced_fx else 28.0)
		while _wisp_accumulator >= 1.0:
			_wisp_accumulator -= 1.0
			_emit_wisp(soul.position + Vector2(_rng.randf_range(-28, 28), _rng.randf_range(-20, 32)), false)
	if elapsed >= 1.8 and not _burst_done:
		_burst_done = true
		for _index in range(16 if reduced_fx else 32):
			_emit_wisp(soul.position + Vector2(_rng.randf_range(-26, 26), _rng.randf_range(-30, 12)), true)
	var halo_age := elapsed - 1.8
	halo.visible = not reduced_fx and halo_age >= 0.0 and halo_age < 0.3
	if halo.visible:
		halo.position = soul.position + Vector2(0, -24)
		halo.scale = Vector2.ONE * lerpf(0.45, 1.10, halo_age / 0.3)
		halo.modulate = Color(0.55, 0.85, 1.0, sin(halo_age / 0.3 * PI) * 0.65)
	if elapsed >= 2.2:
		dust.hide()
		wisps.hide()
	visible = elapsed < DURATION


func _emit_wisp(point: Vector2, burst: bool) -> void:
	var velocity := Vector2(_rng.randf_range(-34, 34) if burst else _rng.randf_range(-5, 5), _rng.randf_range(-80, -32) if burst else -24.0)
	wisps.emit_particle(Transform2D(0, point), velocity, Color(0.55, 0.85, 1.0, 0.85), Color(), PARTICLE_FLAGS)


func snap_to_end() -> void:
	if playing:
		sample(DURATION, 0.0)
	tear_down()


func active_layer_count() -> int:
	if not playing:
		return 0
	return int(body.visible) + int(soul.visible) + int(halo.visible) + int(dust.visible) + int(wisps.visible)


func tear_down(free_self: bool = false) -> void:
	var was_playing := playing
	playing = false
	if is_instance_valid(body):
		body.hide()
		soul.hide()
		halo.hide()
		dust.emitting = false
		wisps.emitting = false
		dust.hide()
		wisps.hide()
		dust.restart()
		wisps.restart()
		snapshot_canvas.clear_snapshot()
		snapshot_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	super.tear_down(free_self)
	if was_playing:
		retired.emit()

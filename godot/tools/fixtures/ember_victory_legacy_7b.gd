# Immutable A/B baseline from ad68b4484c7353d028ac92e93c0d522f381a1c3d.
extends "res://scripts/core/battle_field_fx_host.gd"

const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const CommonStarpointVisualHost := preload("res://scripts/effects/common_starpoint_visual_host.gd")
const MuhonVisualGeometry := preload("res://scripts/effects/muhon_visual_geometry.gd")
# 무혼 보옥 지름(스케일 1 기준). 옛 58px 불꽃과 같은 시각 무게로 맞춘 값.
const MUHON_ORB_DIAMETER := 46.0
const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const LightShader := preload("res://shaders/ember_victory_light.gdshader")
const FontResource := preload("res://assets/fonts/NanumSquareB.ttf")
const TOTAL := 2.4
const FLIGHT_START := 0.6
const CONVERGE_START := 1.7
var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)

var spawned_count := 0
var elapsed := 0.0
var pop := 0.0:
	set(value):
		pop = value
		if is_instance_valid(_number):
			_number.scale = Vector2.ONE * _scale * lerpf(0.72, 1.0, value)
			_number.modulate.a = clampf(value * 2.0, 0.0, 1.0)

var _flames: Array[Sprite2D] = []
var _halos: Array[Sprite2D] = []
var _origins := PackedVector2Array()
var _controls := PackedVector2Array()
var _light: ShaderMaterial
var _tails: GPUParticles2D
var _flash: Sprite2D
# 무혼 보옥: 공용 베이크 텍스처(필드 드롭·결과창과 같은 몸체) + 보라 헤일로.
var _muhon: Sprite2D
var _muhon_halo: Sprite2D
var _number: Label
var _pop_tween: Tween
var _target := Vector2.ZERO
var _offset := Vector2.ZERO
var _size := Vector2.ZERO
var _scale := 1.0
var _slot_height := 20.0
var _layout_ready := false
var _playing := false
var _converged := false
var _emission_accumulator := 0.0


func _init() -> void:
	name = "EmberVictoryFxHost"
	visible = false
	z_index = 80
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


# Called by the battle boot ladder, and by score binding if a later goal grows.
# No resource load, image generation or node creation occurs in sync_layout/sample.
func prewarm(capacity: int = 16) -> bool:
	var flame := Pieces.get_texture(Pieces.PIECE_FLAME)
	var halo := Pieces.get_texture(Pieces.PIECE_HALO)
	var spark := Pieces.get_texture(Pieces.PIECE_SPARK)
	if flame == null or halo == null or spark == null:
		return false
	# 부트 프리웜 전용(멱등). 무혼 몸체는 공용 베이크를 쓰므로 여기서 보장한다.
	CommonStarpointVisualHost.prewarm_assets()
	var orb := CommonStarpointVisualHost.peek_orb_texture()
	if orb == null:
		return false
	if _light == null:
		_light = ShaderMaterial.new()
		_light.shader = LightShader
		_tails = GPUParticles2D.new()
		_tails.name = "EmberConvergenceTails"
		_tails.emitting = false
		_tails.amount = 512
		_tails.lifetime = 0.32
		_tails.local_coords = true
		_tails.use_fixed_seed = true
		_tails.seed = 240911
		_tails.texture = spark
		_tails.material = _light
		var motion := ParticleProcessMaterial.new()
		motion.gravity = Vector3(0, 8, 0)
		motion.scale_min = 0.12
		motion.scale_max = 0.28
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 0.68, 0.3, 0.7))
		gradient.set_color(1, Color(1, 0.25, 0.05, 0))
		var ramp := GradientTexture1D.new()
		ramp.gradient = gradient
		motion.color_ramp = ramp
		_tails.process_material = motion
		add_child(_tails)
		_flash = _sprite("ConvergenceFlash", halo, true)
		_muhon_halo = _sprite("MuhonOrbHalo", halo, true)
		_muhon_halo.modulate = Color(
			CommonStarpointVisualHost.MUHON_GLOW_COLOR.r,
			CommonStarpointVisualHost.MUHON_GLOW_COLOR.g,
			CommonStarpointVisualHost.MUHON_GLOW_COLOR.b,
			0.55
		)
		_muhon = _sprite("MuhonOrb", orb, false)
		_number = Label.new()
		_number.name = "MuhonRewardNumber"
		_number.add_theme_font_override("font", FontResource)
		_number.add_theme_font_size_override("font_size", 52)
		_number.add_theme_color_override("font_color", Color(0.35, 0.10, 0.015))
		_number.add_theme_color_override("font_shadow_color", Color(1.0, 0.84, 0.39, 0.96))
		_number.add_theme_constant_override("shadow_offset_x", 2)
		_number.add_theme_constant_override("shadow_offset_y", 3)
		_number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_number)
	while _flames.size() < capacity:
		var index := _flames.size()
		var glow := _sprite("SlotGlow%d" % index, halo, true)
		var body := _sprite("RecoveredEmber%d" % index, flame, true)
		body.hframes = Pieces.FLAME_FRAMES
		body.frame = index % Pieces.FLAME_FRAMES
		_halos.append(glow)
		_flames.append(body)
	_origins.resize(_flames.size())
	_controls.resize(_flames.size())
	return true


func _sprite(node_name: String, texture: Texture2D, additive: bool) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.texture = texture
	sprite.visible = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if additive:
		sprite.material = _light
	add_child(sprite)
	return sprite


func sync_layout(canvas: CanvasItem, offset: Vector2, size: Vector2) -> void:
	if _light == null or not is_instance_valid(canvas) or size.x <= 0 or size.y <= 0:
		return
	var layout_changed := offset != _offset or size != _size
	_offset = offset
	_size = size
	_scale = size.x / 760.0
	_target = offset + size * 0.5
	_layout_ready = true
	# Screen-space scope includes the top letterbox row; no 760x750 field mask.
	# Scope lifecycle registration is retained, while all light uses pixel clips.
	if is_inside_tree():
		var transform_px := get_viewport().get_final_transform() * get_global_transform_with_canvas()
		var clip := transform_px * Rect2(Vector2(offset.x, 0), Vector2(size.x, offset.y + size.y))
		_light.set_shader_parameter("screen_clip_px", Vector4(clip.position.x, clip.position.y, clip.end.x, clip.end.y))
		_light.set_shader_parameter("clip_enabled", true)
		_tails.visibility_rect = Rect2(Vector2(offset.x, 0), Vector2(size.x, offset.y + size.y))
	if _playing and layout_changed:
		call_deferred("_layout_paths")


func begin(count: int) -> bool:
	if count <= 0 or count > _flames.size() or not _layout_ready or not is_inside_tree():
		return false
	tear_down()
	process_mode = Node.PROCESS_MODE_INHERIT
	spawned_count = count
	_playing = true
	_tails.visible = true
	_number.text = "+%d" % count
	_layout_paths()
	sample(0.0, 0.0)
	return true


func _layout_paths() -> void:
	var height := minf(maxf(30.0, floorf(41.0 * _scale)), _offset.y * 0.86)
	var width := height * 3.585
	var board := Rect2(_offset.x + (_size.x - width) * 0.5, maxf(2, (_offset.y - height) * 0.5), width, height)
	var layout := Row.build_side_layout(board, _scale, _offset, _size, {"boss_max": spawned_count, "boss_current": 0}, "boss")
	_slot_height = maxf(10.0 * _scale, float(layout.height))
	for index in range(spawned_count):
		_origins[index] = Vector2(layout.anchor) + Vector2((index + 0.5) * float(layout.pitch), 0)
		# Fixed arithmetic variation; never consumes gameplay or global RNG.
		_controls[index] = _origins[index].lerp(_target, 0.48) + Vector2((index % 3 - 1) * 62.0, -72.0 - (index % 4) * 16.0) * _scale
	_number.position = _target + Vector2(10, -38) * _scale
	_number.scale = Vector2.ONE * _scale
	_flash.position = _target
	_muhon.position = _target + Vector2(-39, -7) * _scale
	# 베이크 텍스처 안의 보옥 지름 = BAKE_TEXTURE_SIZE * BAKE_ORB_RADIUS_NORM.
	var baked_diameter := float(MuhonVisualGeometry.BAKE_TEXTURE_SIZE) * MuhonVisualGeometry.BAKE_ORB_RADIUS_NORM
	_muhon.scale = Vector2.ONE * (MUHON_ORB_DIAMETER * _scale / baked_diameter)
	_muhon_halo.position = _muhon.position
	_muhon_halo.scale = Vector2.ONE * (MUHON_ORB_DIAMETER * 2.6 * _scale / Pieces.HALO_SIZE)


func sample(time: float, delta: float) -> void:
	if not _playing:
		return
	elapsed = clampf(time, 0, TOTAL)
	visible = is_inside_tree()
	_emission_accumulator += maxf(0, delta)
	var emit_tail := _emission_accumulator >= 1.0 / 30.0
	if emit_tail:
		_emission_accumulator = fmod(_emission_accumulator, 1.0 / 30.0)
	for index in range(_flames.size()):
		var flame := _flames[index]
		var glow := _halos[index]
		var enabled := index < spawned_count and elapsed < CONVERGE_START
		flame.visible = enabled
		glow.visible = enabled
		if not enabled:
			continue
		var delay := float(index) / maxf(1, spawned_count) * 0.4
		var light := clampf((elapsed - delay) / 0.18, 0, 1)
		var flight := clampf((elapsed - FLIGHT_START - delay * 0.35) / (CONVERGE_START - FLIGHT_START - delay * 0.35), 0, 1)
		var at := _origins[index].bezier_interpolate(_controls[index], _target + Vector2(0, -65) * _scale, _target, flight)
		flame.position = at
		glow.position = at
		flame.scale = Vector2.ONE * (_slot_height / Pieces.FLAME_BODY_HEIGHT_RATIO / Pieces.FLAME_CELL) * lerpf(0.45, 1.3, light)
		glow.scale = Vector2.ONE * (_slot_height * 2.8 / Pieces.HALO_SIZE) * lerpf(0.45, 1.0, light)
		flame.modulate = Color(1, 0.67, 0.32, light)
		glow.modulate = Color(1, 0.23, 0.045, light * 0.48)
		if emit_tail and flight > 0 and flight < 1 and is_inside_tree():
			_tails.emit_particle(Transform2D(0, at), Vector2(0, 8), Color(1, 0.55, 0.2, 0.7), Color(), GPUParticles2D.EMIT_FLAG_POSITION | GPUParticles2D.EMIT_FLAG_VELOCITY | GPUParticles2D.EMIT_FLAG_COLOR)
	if elapsed >= CONVERGE_START and not _converged:
		_converged = true
		_number.visible = true
		_muhon.visible = true
		_muhon_halo.visible = true
		pop = 0
		if is_inside_tree():
			_pop_tween = create_tween()
			_pop_tween.tween_property(self, "pop", 1.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			pop = 1
	_flash.visible = elapsed >= CONVERGE_START
	var merge := clampf((elapsed - CONVERGE_START) / 0.7, 0, 1)
	_flash.scale = Vector2.ONE * lerpf(0.7, 3.4, merge) * _scale
	_flash.modulate = Color(1, 0.65, 0.2, (1.0 - merge) * 0.85)


func tear_down(free_self: bool = false) -> void:
	_playing = false
	_converged = false
	elapsed = 0
	_emission_accumulator = 0
	if _pop_tween != null and _pop_tween.is_valid():
		_pop_tween.kill()
	_pop_tween = null
	if _tails != null:
		_tails.emitting = false
		_tails.restart()
		_tails.emitting = false
	for child: Node in get_children():
		if child is CanvasItem:
			child.visible = false
	super.tear_down(free_self)

extends Node2D

var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)

const FORGE_SHADER := preload(
	"res://shaders/tower_reward_upgrade_success_flame.gdshader"
)

const HOST_NAME := "TowerRewardUpgradeSuccessFxHost"
# The card itself is the subject: the shader reads the already-drawn card
# through a BackBufferCopy and heats, burns and whites it out in place. Light is
# only added on the dark board around it; on the hanji card (216/255 mean
# luminance) additive light would erase the painted face.
const FLAME_BLEND := "card_forge_screen_read"
const FORGE_SOURCE := "procedural_card_forge_v1"
# The card swaps to the upgraded one at UPGRADE_SUCCESS_WREATH_END_SEC in
# tower_reward_pick_state.gd; the whiteout must be full on that tick.
const SWAP_SEC := 0.88
# The whole presentation (UPGRADE_SUCCESS_DURATION_SEC there). After the swap the
# upgraded card holds on screen so the player can read that it climbed a stage:
# a slow gold aura breathes round it and a few motes rise, all gone just before
# the modal comes back.
const PRESENTATION_SEC := 2.0
const FULL_PARTICLE_AMOUNT := 36
const REDUCED_PARTICLE_AMOUNT := 14
const FULL_EMBER_AMOUNT := 44
const REDUCED_EMBER_AMOUNT := 20
const FULL_MOTE_AMOUNT := 18
const REDUCED_MOTE_AMOUNT := 8
const EDGE_POINT_COUNT := 96
# Effect quad around the card, as fractions of the card: sides, top, bottom.
const EFFECT_GROW_SIDE := 0.62
const EFFECT_GROW_TOP := 0.42
const EFFECT_GROW_BOTTOM := 0.28
const LAYER_ROLES := ["fuse", "blaze", "radiance", "flash", "reveal", "aura"]
const BURST_PARTICLE_NODE_NAME := "UpgradeFlameBurstParticles"
const EMBER_PARTICLE_NODE_NAME := "CardForgeEmbers"
const MOTE_PARTICLE_NODE_NAME := "CardForgeMotes"
const BACK_BUFFER_NODE_NAME := "CardForgeBackBuffer"
const FORGE_RECT_NODE_NAME := "CardForgeRect"
const WARM_FRAMES := 2

static var _ember_texture: Texture2D = null
static var _glow_texture: Texture2D = null
static var _assets_prewarmed := false

var envelope := 0.0:
	set(value):
		envelope = clampf(value, 0.0, 1.0)
		if _material != null:
			_material.set_shader_parameter("intensity", envelope)

var _back_buffer: BackBufferCopy = null
var _forge_rect: ColorRect = null
var _material: ShaderMaterial = null
var _embers: GPUParticles2D = null
var _burst_particles: GPUParticles2D = null
var _motes: GPUParticles2D = null
var _activation_tween: Tween = null
var _built := false
var _active := false
var _suppressed := false
var _last_serial := -1
var _last_burst_serial := -1
# Lifetime counters intentionally survive reset_host() so modal reentry is observable.
var _activation_tween_start_count := 0
var _burst_restart_count := 0
var _last_cut := "off"
var _lod_reason := "none"
var _last_elapsed := 0.0
var _last_envelopes: Dictionary = {}
var _visible_piece_roles: Array[String] = []
var _edge_emission_size := Vector2.ZERO
var _warm_frames_left := 0


static func prewarm_assets() -> void:
	if _assets_prewarmed:
		return
	var ember_image := Image.create(20, 20, false, Image.FORMAT_RGBA8)
	ember_image.fill(Color.TRANSPARENT)
	for y in range(ember_image.get_height()):
		for x in range(ember_image.get_width()):
			var offset := Vector2(float(x) - 9.5, float(y) - 9.5)
			var alpha := clampf((9.5 - offset.length()) / 4.0, 0.0, 1.0)
			ember_image.set_pixel(x, y, Color(1.0, 0.86, 0.55, alpha))
	_ember_texture = ImageTexture.create_from_image(ember_image)
	var glow_image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(glow_image.get_height()):
		for x in range(glow_image.get_width()):
			var r := Vector2(float(x) - 31.5, float(y) - 31.5).length() / 32.0
			var falloff := (exp(-4.0 * r * r) - exp(-4.0)) / (1.0 - exp(-4.0))
			glow_image.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(falloff, 0.0, 1.0)))
	_glow_texture = ImageTexture.create_from_image(glow_image)
	_assets_prewarmed = (
		FORGE_SHADER is Shader
		and _ember_texture != null
		and _glow_texture != null
	)


# Soft white radial light for the washes the modal renderer lays on the upgraded
# card during the hold. Built by prewarm_assets, never inside a draw.
static func glow_texture() -> Texture2D:
	return _glow_texture


# Layer strengths for a presentation clock value (seconds since the purchase).
# Everything that touches the old card ends on the swap tick; the flash is full
# there, so the swap itself is never seen.
static func envelopes_for_elapsed(elapsed: float) -> Dictionary:
	var e := maxf(elapsed, 0.0)
	var before_swap := 1.0 if e < SWAP_SEC else 0.0
	var fuse := smoothstep(0.01, 0.27, e) * before_swap
	var blaze_in := smoothstep(0.15, 0.85, e)
	var blaze := blaze_in * blaze_in * (3.0 - 2.0 * blaze_in) * before_swap
	var radiance := pow(smoothstep(0.33, 0.86, e), 1.6) * before_swap
	var charge_in := smoothstep(0.67, 0.87, e)
	var charge := charge_in * charge_in * before_swap
	# The whiteout keeps its 0.07 s rise, so one 72 Hz tick before the swap is
	# already near white.
	var flash := minf(smoothstep(0.81, 0.88, e), 1.0 - smoothstep(0.90, 1.07, e))
	var wave := clampf((e - SWAP_SEC) / 0.33, 0.0, 1.0) if e >= SWAP_SEC else 0.0
	var reveal := smoothstep(0.98, 1.20, e)
	var afterglow := (1.0 - smoothstep(0.97, 1.21, e)) * (1.0 - before_swap)
	# Hold: the upgraded card rests in a breathing gold aura while motes rise; both
	# are out before the presentation hands the modal back.
	var hold_out := 1.0 - smoothstep(PRESENTATION_SEC - 0.27, PRESENTATION_SEC - 0.03, e)
	var aura := smoothstep(0.94, 1.24, e) * hold_out
	var motes := smoothstep(0.98, 1.15, e) * (
		1.0 - smoothstep(PRESENTATION_SEC - 0.58, PRESENTATION_SEC - 0.33, e)
	)
	var pop := exp(-pow((e - 0.90) / 0.05, 2.0))
	var lift := 1.0 + 0.016 * blaze + 0.026 * charge + 0.05 * pop
	var tremble_amp := 0.6 * blaze + 2.4 * charge
	return {
		"fuse": fuse,
		"blaze": blaze,
		"radiance": radiance,
		"charge": charge,
		"flash": flash,
		"wave": wave,
		"reveal": reveal,
		"afterglow": afterglow,
		"aura": aura,
		"mote_ratio": motes,
		"mote_alpha": hold_out,
		"lift_scale": lift,
		"tremble_px": Vector2(sin(e * 67.0 + 0.7), cos(e * 59.0 + 2.1)) * tremble_amp,
		"ember_ratio": clampf(0.3 * fuse + 0.8 * blaze + 0.4 * charge, 0.0, 1.0),
	}


static func effect_rect_for_card(card: Rect2) -> Rect2:
	var grow_side := card.size.x * EFFECT_GROW_SIDE
	var grow_top := card.size.y * EFFECT_GROW_TOP
	var grow_bottom := card.size.y * EFFECT_GROW_BOTTOM
	return Rect2(
		card.position - Vector2(grow_side, grow_top),
		card.size + Vector2(grow_side * 2.0, grow_top + grow_bottom)
	)


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE and _active:
		_begin_activation_tween()


func prewarm_node_pipeline() -> void:
	prewarm_assets()
	_build_children()


func sync_effect(model: Dictionary) -> void:
	prewarm_node_pipeline()
	_warm_frames_left = 0
	var target_rect_value: Variant = model.get("target_rect", Rect2())
	var target_rect: Rect2 = (
		target_rect_value as Rect2
		if target_rect_value is Rect2
		else Rect2()
	)
	if not bool(model.get("active", false)) or not target_rect.has_area():
		reset_host()
		return
	# A screen-space surface drawn after the reward pick (the read-only map
	# preview) covers the board while the presentation clock is frozen. Hide
	# without resetting, so closing it neither re-ignites the tween nor fires
	# the burst embers a second time.
	if bool(model.get("fx_suppressed_by_map_preview", false)):
		_suspend()
		return
	_resume()
	var serial := int(model.get("serial", 0))
	var progress := clampf(float(model.get("progress", 0.0)), 0.0, 1.0)
	var elapsed := float(model.get("elapsed", progress * float(model.get("duration", 2.0))))
	var cut := str(model.get("cut", "ignition"))
	var static_lod := bool(model.get("static_hud_lod", false))
	var high_refresh_lod := bool(model.get("high_refresh_lod", false))
	var reduced_lod := static_lod or high_refresh_lod
	_lod_reason = "fps_cap" if static_lod else ("high_refresh" if high_refresh_lod else "normal")
	_apply_forge_state(target_rect, elapsed, reduced_lod)
	var ember_amount := REDUCED_EMBER_AMOUNT if reduced_lod else FULL_EMBER_AMOUNT
	if _embers.amount != ember_amount:
		_embers.amount = ember_amount
	_embers.amount_ratio = float(_last_envelopes.get("ember_ratio", 0.0))
	_embers.emitting = elapsed < SWAP_SEC
	var mote_amount := REDUCED_MOTE_AMOUNT if reduced_lod else FULL_MOTE_AMOUNT
	if _motes.amount != mote_amount:
		_motes.amount = mote_amount
	var mote_ratio := float(_last_envelopes.get("mote_ratio", 0.0))
	_motes.amount_ratio = mote_ratio
	_motes.emitting = mote_ratio > 0.001
	_motes.modulate.a = float(_last_envelopes.get("mote_alpha", 1.0))
	var burst_amount := REDUCED_PARTICLE_AMOUNT if reduced_lod else FULL_PARTICLE_AMOUNT
	if _burst_particles.amount != burst_amount:
		_burst_particles.amount = burst_amount
	if not _active or serial != _last_serial:
		_last_serial = serial
		_last_burst_serial = -1
		_active = true
		_begin_activation_tween()
	if cut == "burst" and _last_burst_serial != serial:
		_last_burst_serial = serial
		_burst_particles.restart()
		_burst_restart_count += 1
		_burst_particles.emitting = true
	_last_cut = cut
	_active = true
	visible = true


# PSO warm-up (battle_pso_prewarmer step 29): issue one real forge draw with
# every layer at rest, so the screen-read pipeline compiles during loading. At
# rest the shader re-emits the copied pixels unchanged, then the host stands
# down on its own after WARM_FRAMES.
func warm_pipeline(card_rect: Rect2) -> void:
	prewarm_node_pipeline()
	if _active or not card_rect.has_area():
		return
	_apply_forge_state(card_rect, 0.0, false)
	envelope = 0.0
	_embers.emitting = false
	_motes.emitting = false
	visible = true
	_warm_frames_left = WARM_FRAMES
	set_process(true)


func _process(_delta: float) -> void:
	if _warm_frames_left <= 0:
		set_process(false)
		return
	_warm_frames_left -= 1
	if _warm_frames_left == 0:
		set_process(false)
		if not _active:
			visible = false


func reset_host() -> void:
	_active = false
	_suppressed = false
	_warm_frames_left = 0
	visible = false
	_last_cut = "off"
	if _activation_tween != null and _activation_tween.is_valid():
		_activation_tween.kill()
	_activation_tween = null
	envelope = 0.0
	_visible_piece_roles.clear()
	if _embers != null:
		_embers.emitting = false
		_embers.speed_scale = 1.0
	if _burst_particles != null:
		_burst_particles.emitting = false
		_burst_particles.speed_scale = 1.0
	if _motes != null:
		_motes.emitting = false
		_motes.speed_scale = 1.0
		_motes.modulate.a = 1.0


func get_pipeline_status() -> Dictionary:
	return {
		"assets_prewarmed": _assets_prewarmed,
		"shader_ready": FORGE_SHADER is Shader,
		"children_built": _built,
		"active": _active,
		"visible": visible,
		"suppressed": _suppressed,
		"warming": _warm_frames_left > 0,
		"serial": _last_serial,
		"cut": _last_cut,
		"elapsed": _last_elapsed,
		"envelope": envelope,
		"envelopes": _last_envelopes.duplicate(),
		"activation_tween_start_count": _activation_tween_start_count,
		"particle_amount": _burst_particles.amount if _burst_particles != null else 0,
		"ember_amount": _embers.amount if _embers != null else 0,
		"mote_amount": _motes.amount if _motes != null else 0,
		"motes_emitting": _motes.emitting if _motes != null else false,
		"burst_restart_count": _burst_restart_count,
		"lod_reason": _lod_reason,
		"inside_tree": is_inside_tree(),
		"parent_name": str(get_parent().name) if get_parent() != null else "",
		"flame_blend": FLAME_BLEND,
		"visible_piece_roles": _visible_piece_roles.duplicate(),
		"approved_flame_texture_promoted": false,
		"texture_piece_source": FORGE_SOURCE,
		"effect_rect": _forge_rect.get_rect() if _forge_rect != null else Rect2(),
	}


func _apply_forge_state(target_rect: Rect2, elapsed: float, reduced_lod: bool) -> void:
	position = Vector2.ZERO
	var effect_rect := effect_rect_for_card(target_rect)
	if is_inside_tree():
		var view := get_viewport_rect()
		if view.has_area():
			effect_rect = effect_rect.intersection(view)
	_forge_rect.position = effect_rect.position
	_forge_rect.size = effect_rect.size
	var env := envelopes_for_elapsed(elapsed)
	_last_elapsed = elapsed
	_last_envelopes = env
	_material.set_shader_parameter("rect_px", Vector4(
		effect_rect.position.x, effect_rect.position.y, effect_rect.size.x, effect_rect.size.y
	))
	_material.set_shader_parameter("card_px", Vector4(
		target_rect.position.x, target_rect.position.y, target_rect.size.x, target_rect.size.y
	))
	_material.set_shader_parameter("time_s", elapsed)
	_material.set_shader_parameter("detail", 0.5 if reduced_lod else 1.0)
	for key in ["fuse", "blaze", "radiance", "charge", "flash", "wave", "reveal", "afterglow", "aura", "lift_scale", "tremble_px"]:
		_material.set_shader_parameter(key, env[key])
	_visible_piece_roles.assign(["card_forge"])
	for role_value in LAYER_ROLES:
		var role := str(role_value)
		if float(env.get(role, 0.0)) > 0.001:
			_visible_piece_roles.append(role)
	_embers.position = target_rect.get_center()
	_burst_particles.position = target_rect.get_center()
	_motes.position = target_rect.get_center()
	_sync_edge_emission(target_rect.size)


# Emission points spread evenly round the card border with outward normals, so
# embers leave the burning edge instead of spawning over the card face.
func _sync_edge_emission(card_size: Vector2) -> void:
	if card_size.is_equal_approx(_edge_emission_size):
		return
	_edge_emission_size = card_size
	var half := card_size * 0.5
	var perimeter := 2.0 * (card_size.x + card_size.y)
	var positions := Image.create(EDGE_POINT_COUNT, 1, false, Image.FORMAT_RGF)
	var normals := Image.create(EDGE_POINT_COUNT, 1, false, Image.FORMAT_RGF)
	for index in range(EDGE_POINT_COUNT):
		var d := (float(index) + 0.5) / float(EDGE_POINT_COUNT) * perimeter
		var point := Vector2.ZERO
		var normal := Vector2.ZERO
		if d < card_size.x:
			point = Vector2(-half.x + d, half.y)
			normal = Vector2(0.0, 1.0)
		elif d < card_size.x + card_size.y:
			point = Vector2(half.x, half.y - (d - card_size.x))
			normal = Vector2(1.0, 0.0)
		elif d < 2.0 * card_size.x + card_size.y:
			point = Vector2(half.x - (d - card_size.x - card_size.y), -half.y)
			normal = Vector2(0.0, -1.0)
		else:
			point = Vector2(-half.x, -half.y + (d - 2.0 * card_size.x - card_size.y))
			normal = Vector2(-1.0, 0.0)
		positions.set_pixel(index, 0, Color(point.x, point.y, 0.0))
		normals.set_pixel(index, 0, Color(normal.x, normal.y, 0.0))
	var position_texture := ImageTexture.create_from_image(positions)
	var normal_texture := ImageTexture.create_from_image(normals)
	for particles: GPUParticles2D in [_embers, _burst_particles, _motes]:
		var process := particles.process_material as ParticleProcessMaterial
		process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_DIRECTED_POINTS
		process.emission_point_texture = position_texture
		process.emission_normal_texture = normal_texture
		process.emission_point_count = EDGE_POINT_COUNT


func _build_children() -> void:
	if _built:
		return
	name = HOST_NAME
	z_index = 100
	# Discrete per-presentation placement plus idle-time tweens: interpolating
	# between physics ticks would glide the host from its previous spot (GRT-039).
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_back_buffer = BackBufferCopy.new()
	_back_buffer.name = BACK_BUFFER_NODE_NAME
	_back_buffer.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(_back_buffer)
	_material = ShaderMaterial.new()
	_material.shader = FORGE_SHADER
	_material.set_shader_parameter("intensity", 0.0)
	_forge_rect = ColorRect.new()
	_forge_rect.name = FORGE_RECT_NODE_NAME
	_forge_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_forge_rect.color = Color.WHITE
	_forge_rect.material = _material
	add_child(_forge_rect)
	_embers = _new_particles(EMBER_PARTICLE_NODE_NAME, FULL_EMBER_AMOUNT, false)
	var ember_material := _embers.process_material as ParticleProcessMaterial
	ember_material.direction = Vector3(0.0, -1.0, 0.0)
	ember_material.spread = 35.0
	ember_material.initial_velocity_min = 20.0
	ember_material.initial_velocity_max = 70.0
	ember_material.gravity = Vector3(0.0, -140.0, 0.0)
	ember_material.scale_min = 0.18
	ember_material.scale_max = 0.5
	ember_material.turbulence_enabled = true
	ember_material.turbulence_noise_strength = 2.2
	ember_material.turbulence_noise_scale = 3.0
	_embers.lifetime = 0.6
	_embers.explosiveness = 0.0
	_burst_particles = _new_particles(BURST_PARTICLE_NODE_NAME, FULL_PARTICLE_AMOUNT, true)
	var burst_material := _burst_particles.process_material as ParticleProcessMaterial
	burst_material.direction = Vector3(1.0, 0.0, 0.0)
	burst_material.spread = 25.0
	burst_material.initial_velocity_min = 260.0
	burst_material.initial_velocity_max = 560.0
	burst_material.gravity = Vector3(0.0, 90.0, 0.0)
	burst_material.damping_min = 280.0
	burst_material.damping_max = 520.0
	burst_material.scale_min = 0.22
	burst_material.scale_max = 0.62
	_burst_particles.lifetime = 0.6
	_burst_particles.explosiveness = 0.96
	# Hold motes: slow pale-gold specks drifting up off the upgraded card's edge.
	# Same feature set as the embers (edge points, colour ramp, turbulence), so the
	# particle process shader is shared rather than compiled a second time.
	_motes = _new_particles(MOTE_PARTICLE_NODE_NAME, FULL_MOTE_AMOUNT, false)
	var mote_material := _motes.process_material as ParticleProcessMaterial
	mote_material.direction = Vector3(1.0, 0.0, 0.0)
	mote_material.spread = 40.0
	mote_material.initial_velocity_min = 6.0
	mote_material.initial_velocity_max = 20.0
	mote_material.gravity = Vector3(0.0, -34.0, 0.0)
	mote_material.scale_min = 0.12
	mote_material.scale_max = 0.3
	mote_material.turbulence_enabled = true
	mote_material.turbulence_noise_strength = 0.8
	mote_material.turbulence_noise_scale = 3.0
	var mote_ramp := Gradient.new()
	mote_ramp.set_color(0, Color(1.0, 0.93, 0.72, 0.0))
	mote_ramp.set_color(1, Color(1.0, 0.78, 0.40, 0.0))
	mote_ramp.add_point(0.22, Color(1.0, 0.92, 0.66, 0.95))
	mote_ramp.add_point(0.7, Color(1.0, 0.84, 0.50, 0.6))
	var mote_ramp_texture := GradientTexture1D.new()
	mote_ramp_texture.gradient = mote_ramp
	mote_material.color_ramp = mote_ramp_texture
	_motes.lifetime = 0.8
	_motes.explosiveness = 0.0
	visible = false
	set_process(false)
	_built = true


func _new_particles(node_name: String, amount: int, one_shot: bool) -> GPUParticles2D:
	var particles := GPUParticles2D.new()
	particles.name = node_name
	particles.amount = amount
	particles.emitting = false
	particles.one_shot = one_shot
	particles.randomness = 0.4
	particles.texture = _ember_texture
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(180.0, 220.0, 1.0)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.95, 0.78, 1.0))
	ramp.set_color(1, Color(0.85, 0.28, 0.08, 0.0))
	ramp.add_point(0.45, Color(1.0, 0.66, 0.24, 0.9))
	var ramp_texture := GradientTexture1D.new()
	ramp_texture.gradient = ramp
	process.color_ramp = ramp_texture
	particles.process_material = process
	# Embers composite OVER the card like the rest of the effect (no additive).
	var canvas_material := CanvasItemMaterial.new()
	canvas_material.blend_mode = CanvasItemMaterial.BLEND_MODE_MIX
	particles.material = canvas_material
	add_child(particles)
	return particles


func _suspend() -> void:
	visible = false
	if not _suppressed:
		_suppressed = true
		if _activation_tween != null and _activation_tween.is_valid() and _activation_tween.is_running():
			_activation_tween.pause()
		if _embers != null:
			_embers.speed_scale = 0.0
		if _burst_particles != null:
			_burst_particles.speed_scale = 0.0
		if _motes != null:
			_motes.speed_scale = 0.0


func _resume() -> void:
	if not _suppressed:
		return
	_suppressed = false
	if _activation_tween != null and _activation_tween.is_valid():
		_activation_tween.play()
	if _embers != null:
		_embers.speed_scale = 1.0
	if _burst_particles != null:
		_burst_particles.speed_scale = 1.0
	if _motes != null:
		_motes.speed_scale = 1.0


func _begin_activation_tween() -> void:
	if _activation_tween != null and _activation_tween.is_valid():
		_activation_tween.kill()
	_activation_tween = null
	envelope = 0.0
	if not is_inside_tree():
		return
	_activation_tween = create_tween()
	_activation_tween_start_count += 1
	_activation_tween.tween_property(self, "envelope", 1.0, 0.10).set_trans(
		Tween.TRANS_QUAD
	).set_ease(Tween.EASE_OUT)

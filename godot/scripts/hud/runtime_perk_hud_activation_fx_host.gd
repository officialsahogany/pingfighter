extends Node2D

const ACTIVATION_SHADER := preload(
	"res://shaders/runtime_perk_hud_activation_aura.gdshader"
)

const HOST_NAME := "RuntimePerkHudActivationFxHost"
const MAX_VISUAL_SLOTS := 6
const FULL_PARTICLE_AMOUNT := 24
const REDUCED_PARTICLE_AMOUNT := 8
const AURA_TEXTURE_SIZE := 96
const SPARK_TEXTURE_SIZE := 16
const EVENT_FRESHNESS_WINDOW_MSEC := 1200

static var _aura_texture: Texture2D = null
static var _spark_texture: Texture2D = null
static var _assets_prewarmed := false

var _slot_roots: Array[Node2D] = []
var _slot_auras: Array[Sprite2D] = []
var _slot_rays: Array[Sprite2D] = []
var _slot_particles: Array[GPUParticles2D] = []
var _slot_materials: Array[ShaderMaterial] = []
var _slot_tweens: Array[Tween] = []
var _slot_serials: Array[int] = []
var _slot_active: Array[bool] = []
var _built := false
var _attach_requested := false
var _attach_request_generation := 0
var _state_epoch := -1
var _generation := -1
var _last_consumed_serial := 0
var _event_trigger_count := 0
var _particle_restart_count := 0
var _tween_start_count := 0
var _layout_sync_count := 0
var _stale_event_skip_count := 0
var _last_lod_reason := "none"
var _last_particle_amount := 0
var _last_motion_scale := 0.0
var _active_count := 0


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


static func prewarm_assets() -> void:
	if _assets_prewarmed:
		return
	_aura_texture = ImageTexture.create_from_image(_build_aura_image())
	_spark_texture = ImageTexture.create_from_image(_build_spark_image())
	_assets_prewarmed = (
		ACTIVATION_SHADER is Shader
		and _aura_texture != null
		and _spark_texture != null
	)


func prepare() -> void:
	prewarm_assets()
	_build_pool()


func request_attach(canvas: CanvasItem) -> void:
	if not is_instance_valid(canvas):
		return
	if get_parent() == canvas:
		return
	if _attach_requested:
		return
	_attach_requested = true
	_attach_request_generation += 1
	call_deferred("_attach_to_canvas", canvas, _attach_request_generation)


func sync_from_snapshot(
	snapshot: Dictionary,
	entries: Array,
	layout: Dictionary,
	strip_renderer: Object,
	static_hud_lod: bool,
	high_refresh_lod: bool
) -> bool:
	if not _built or not is_inside_tree():
		return false
	_layout_sync_count += 1
	var next_state_epoch := int(snapshot.get("state_epoch", 0))
	var next_generation := int(snapshot.get("generation", 0))
	if next_state_epoch != _state_epoch or next_generation != _generation:
		reset_visuals()
		_state_epoch = next_state_epoch
		_generation = next_generation
		_last_consumed_serial = 0
	if (
		entries.is_empty()
		or not bool(layout.get("visible", false))
		or strip_renderer == null
	):
		suspend(snapshot)
		return false

	_sync_active_slot_layout(entries, layout, strip_renderer)
	var latest_serial := int(snapshot.get("latest_serial", 0))
	if latest_serial <= _last_consumed_serial:
		return false

	var triggered := false
	var events_value: Variant = snapshot.get("events", [])
	if events_value is Array:
		for event_value: Variant in events_value:
			if not (event_value is Dictionary):
				continue
			var event: Dictionary = event_value
			var serial := int(event.get("serial", 0))
			if serial <= _last_consumed_serial:
				continue
			var occurred_msec := int(event.get("occurred_msec", 0))
			if (
				occurred_msec > 0
				and Time.get_ticks_msec() - occurred_msec > EVENT_FRESHNESS_WINDOW_MSEC
			):
				_stale_event_skip_count += 1
				continue
			var perk_id := str(event.get("perk_id", ""))
			var slot_index := int(strip_renderer.resolve_activation_slot_index(
				perk_id,
				entries
			))
			if slot_index < 0 or slot_index >= mini(entries.size(), MAX_VISUAL_SLOTS):
				continue
			var target_rect: Rect2 = strip_renderer.get_strip_entry_rect(layout, slot_index)
			if not target_rect.has_area():
				continue
			var entry: Dictionary = entries[slot_index]
			var tint := Color(0.50, 0.82, 1.0)
			if entry.get("color") is Color:
				tint = entry.get("color")
			_trigger_slot(
				slot_index,
				serial,
				target_rect,
				tint,
				static_hud_lod,
				high_refresh_lod
			)
			triggered = true
	_last_consumed_serial = latest_serial
	return triggered


func needs_layout_sync(snapshot: Dictionary) -> bool:
	var next_state_epoch := int(snapshot.get("state_epoch", 0))
	var next_generation := int(snapshot.get("generation", 0))
	if next_state_epoch != _state_epoch or next_generation != _generation:
		reset_visuals()
		_state_epoch = next_state_epoch
		_generation = next_generation
		_last_consumed_serial = 0
	if int(snapshot.get("latest_serial", 0)) > _last_consumed_serial:
		return true
	if _active_count > 0:
		return true
	return false


func suspend(snapshot: Dictionary = {}) -> void:
	var next_state_epoch := int(snapshot.get("state_epoch", _state_epoch))
	var next_generation := int(snapshot.get("generation", _generation))
	var next_serial := int(snapshot.get("latest_serial", _last_consumed_serial))
	if (
		not _attach_requested
		and _active_count == 0
		and next_state_epoch == _state_epoch
		and next_generation == _generation
		and next_serial == _last_consumed_serial
	):
		return
	if _attach_requested:
		_attach_requested = false
		_attach_request_generation += 1
	reset_visuals()
	if snapshot.is_empty():
		return
	_state_epoch = next_state_epoch
	_generation = next_generation
	_last_consumed_serial = next_serial


func reset_visuals() -> void:
	if _active_count == 0:
		return
	for slot_index in range(_slot_roots.size()):
		var tween: Tween = _slot_tweens[slot_index]
		if tween != null and tween.is_valid():
			tween.kill()
		_slot_tweens[slot_index] = null
		_slot_active[slot_index] = false
		_slot_serials[slot_index] = -1
		_slot_roots[slot_index].visible = false
		_slot_particles[slot_index].emitting = false
	_active_count = 0


func prewarm_pipeline_for_boot(target_rect: Rect2) -> bool:
	prepare()
	if not is_inside_tree() or not target_rect.has_area():
		return false
	_trigger_slot(0, 1, target_rect, Color(0.48, 0.82, 1.0), true, false)
	return true


func get_pipeline_status() -> Dictionary:
	return {
		"assets_prewarmed": _assets_prewarmed,
		"shader_ready": ACTIVATION_SHADER is Shader,
		"texture_ready": _aura_texture != null and _spark_texture != null,
		"pool_built": _built,
		"pool_size": _slot_roots.size(),
		"active_count": _active_count,
		"state_epoch": _state_epoch,
		"generation": _generation,
		"last_consumed_serial": _last_consumed_serial,
		"event_trigger_count": _event_trigger_count,
		"particle_restart_count": _particle_restart_count,
		"tween_start_count": _tween_start_count,
		"layout_sync_count": _layout_sync_count,
		"stale_event_skip_count": _stale_event_skip_count,
		"redraw_request_count": 0,
		"lod_reason": _last_lod_reason,
		"last_particle_amount": _last_particle_amount,
		"last_motion_scale": _last_motion_scale,
		"inside_tree": is_inside_tree(),
	}


func _attach_to_canvas(canvas: CanvasItem, request_generation: int) -> void:
	if request_generation != _attach_request_generation:
		return
	_attach_requested = false
	if not is_instance_valid(canvas) or not canvas.is_inside_tree():
		return
	var current_parent := get_parent()
	if current_parent == canvas:
		return
	if current_parent != null:
		reparent(canvas, false)
	else:
		canvas.add_child(self)
	top_level = true


func _build_pool() -> void:
	if _built:
		return
	name = HOST_NAME
	z_index = 180
	z_as_relative = false
	for slot_index in range(MAX_VISUAL_SLOTS):
		var root := Node2D.new()
		root.name = "ActivationSlot%d" % slot_index
		root.visible = false
		add_child(root)

		var material := ShaderMaterial.new()
		material.shader = ACTIVATION_SHADER
		material.set_shader_parameter("envelope", 1.0)
		material.set_shader_parameter("motion_scale", 1.0)

		var aura := Sprite2D.new()
		aura.name = "Aura"
		aura.texture = _aura_texture
		aura.material = material
		root.add_child(aura)

		var rays := Sprite2D.new()
		rays.name = "LightFragments"
		rays.texture = _aura_texture
		rays.material = material
		rays.rotation = PI / 12.0
		root.add_child(rays)

		var particles := _build_particles()
		particles.use_fixed_seed = true
		particles.seed = 0x163D0000 + slot_index
		root.add_child(particles)

		_slot_roots.append(root)
		_slot_auras.append(aura)
		_slot_rays.append(rays)
		_slot_particles.append(particles)
		_slot_materials.append(material)
		_slot_tweens.append(null)
		_slot_serials.append(-1)
		_slot_active.append(false)
	_built = true


func _build_particles() -> GPUParticles2D:
	var particles := GPUParticles2D.new()
	particles.name = "BurstParticles"
	particles.amount = FULL_PARTICLE_AMOUNT
	particles.emitting = false
	particles.one_shot = true
	particles.explosiveness = 0.94
	particles.lifetime = 0.58
	particles.randomness = 0.32
	particles.texture = _spark_texture
	var process_material := ParticleProcessMaterial.new()
	process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process_material.emission_sphere_radius = 18.0
	process_material.direction = Vector3(0.0, -1.0, 0.0)
	process_material.spread = 180.0
	process_material.initial_velocity_min = 42.0
	process_material.initial_velocity_max = 96.0
	process_material.gravity = Vector3(0.0, 34.0, 0.0)
	process_material.scale_min = 0.24
	process_material.scale_max = 0.70
	process_material.color = Color(0.68, 0.88, 1.0, 0.94)
	particles.process_material = process_material
	var canvas_material := CanvasItemMaterial.new()
	canvas_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	particles.material = canvas_material
	return particles


func _sync_active_slot_layout(entries: Array, layout: Dictionary, strip_renderer: Object) -> void:
	for slot_index in range(_slot_roots.size()):
		if not _slot_active[slot_index]:
			continue
		if slot_index >= entries.size():
			_hide_slot(slot_index)
			continue
		var rect: Rect2 = strip_renderer.get_strip_entry_rect(layout, slot_index)
		if not rect.has_area():
			_hide_slot(slot_index)
			continue
		_sync_slot_geometry(slot_index, rect)


func _trigger_slot(
	slot_index: int,
	serial: int,
	target_rect: Rect2,
	tint: Color,
	static_hud_lod: bool,
	high_refresh_lod: bool
) -> void:
	if slot_index < 0 or slot_index >= _slot_roots.size():
		return
	var root := _slot_roots[slot_index]
	var previous_tween: Tween = _slot_tweens[slot_index]
	if previous_tween != null and previous_tween.is_valid():
		previous_tween.kill()
	_sync_slot_geometry(slot_index, target_rect)
	var reduced_lod := static_hud_lod or high_refresh_lod
	_last_lod_reason = (
		"fps_cap"
		if static_hud_lod
		else ("high_refresh" if high_refresh_lod else "normal")
	)
	var material := _slot_materials[slot_index]
	material.set_shader_parameter("tint_color", tint)
	_last_motion_scale = 0.0 if reduced_lod else 1.0
	material.set_shader_parameter("motion_scale", _last_motion_scale)
	root.visible = true
	root.scale = Vector2.ONE * 0.78
	root.modulate = Color.WHITE
	if not _slot_active[slot_index]:
		_active_count += 1
	_slot_active[slot_index] = true
	_slot_serials[slot_index] = serial

	var particles := _slot_particles[slot_index]
	_last_particle_amount = REDUCED_PARTICLE_AMOUNT if reduced_lod else FULL_PARTICLE_AMOUNT
	particles.amount = _last_particle_amount
	var particle_material := particles.process_material as ParticleProcessMaterial
	if particle_material != null:
		particle_material.color = Color(tint.r, tint.g, tint.b, 0.94)
	particles.restart(true)
	particles.emitting = true
	_particle_restart_count += 1

	var tween := root.create_tween()
	_slot_tweens[slot_index] = tween
	_tween_start_count += 1
	tween.tween_property(root, "scale", Vector2.ONE * 1.14, 0.16).set_trans(
		Tween.TRANS_BACK
	).set_ease(Tween.EASE_OUT)
	tween.tween_property(root, "scale", Vector2.ONE, 0.18).set_trans(
		Tween.TRANS_QUAD
	).set_ease(Tween.EASE_OUT)
	tween.tween_property(root, "modulate", Color(1.0, 1.0, 1.0, 0.0), 0.34).set_trans(
		Tween.TRANS_QUAD
	).set_ease(Tween.EASE_IN)
	tween.tween_callback(_complete_slot.bind(slot_index, serial))
	_event_trigger_count += 1


func _sync_slot_geometry(slot_index: int, target_rect: Rect2) -> void:
	var root := _slot_roots[slot_index]
	root.position = target_rect.get_center()
	var base_extent := maxf(target_rect.size.x, target_rect.size.y)
	var aura_scale := base_extent * 1.72 / float(AURA_TEXTURE_SIZE)
	_slot_auras[slot_index].scale = Vector2.ONE * aura_scale
	_slot_rays[slot_index].scale = Vector2.ONE * aura_scale * 1.20
	var particles := _slot_particles[slot_index]
	var process_material := particles.process_material as ParticleProcessMaterial
	if process_material != null:
		process_material.emission_sphere_radius = base_extent * 0.34


func _complete_slot(slot_index: int, serial: int) -> void:
	if slot_index < 0 or slot_index >= _slot_roots.size():
		return
	if _slot_serials[slot_index] != serial:
		return
	_hide_slot(slot_index)


func _hide_slot(slot_index: int) -> void:
	if _slot_active[slot_index]:
		_active_count = maxi(0, _active_count - 1)
	_slot_active[slot_index] = false
	_slot_roots[slot_index].visible = false
	_slot_particles[slot_index].emitting = false


static func _build_aura_image() -> Image:
	var image := Image.create(AURA_TEXTURE_SIZE, AURA_TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var center := Vector2.ONE * (float(AURA_TEXTURE_SIZE - 1) * 0.5)
	var radius := float(AURA_TEXTURE_SIZE) * 0.5
	for y in range(AURA_TEXTURE_SIZE):
		for x in range(AURA_TEXTURE_SIZE):
			var delta := Vector2(float(x), float(y)) - center
			var normalized_radius := delta.length() / radius
			var angle := atan2(delta.y, delta.x)
			var ring := 1.0 - smoothstep(0.07, 0.17, absf(normalized_radius - 0.63))
			var ray_wave := pow(maxf(0.0, cos(angle * 12.0)), 18.0)
			var ray_fade := (1.0 - smoothstep(0.20, 0.98, normalized_radius)) * smoothstep(
				0.12,
				0.42,
				normalized_radius
			)
			var core := 1.0 - smoothstep(0.0, 0.28, normalized_radius)
			var alpha := clampf(maxf(ring * 0.86, ray_wave * ray_fade * 0.76) + core * 0.30, 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 0.88, 0.58, alpha))
	return image


static func _build_spark_image() -> Image:
	var image := Image.create(SPARK_TEXTURE_SIZE, SPARK_TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var center := Vector2.ONE * (float(SPARK_TEXTURE_SIZE - 1) * 0.5)
	for y in range(SPARK_TEXTURE_SIZE):
		for x in range(SPARK_TEXTURE_SIZE):
			var delta := Vector2(float(x), float(y)) - center
			var radial := 1.0 - smoothstep(1.0, float(SPARK_TEXTURE_SIZE) * 0.48, delta.length())
			var cross := 1.0 - smoothstep(0.6, 2.4, minf(absf(delta.x), absf(delta.y)))
			var alpha := clampf(maxf(radial, cross * radial), 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 0.92, 0.68, alpha))
	return image

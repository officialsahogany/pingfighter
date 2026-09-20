extends Node2D

# Manual-emission particle layer shared by the procedural FX hosts that spawn
# every particle themselves (boss soul ascension, casket open, ember victory,
# floor ember charge).
#
# Forward+/Mobile: owns one GPUParticles2D child and forwards the API subset
# those hosts use, so the GPU path is unchanged apart from this wrapper node.
# Compatibility (GLES3 / WebGL2): the renderer rejects
# GPUParticles2D.emit_particle ("does not support manually emitting
# particles"), which silently dropped all four effects in the web build. Here
# the same ParticleProcessMaterial subset (gravity, damping_min/max,
# scale_min/max, color_ramp) is simulated on the CPU from a fixed-capacity
# pool and drawn in _draw as centered texture quads. The pool is sized once
# per `amount` change and the draw path allocates nothing.
#
# Contract: positions are local (local_coords = true, the layer never moves
# itself), emission flags are POSITION | VELOCITY | COLOR, and the
# presentation RNG is private so gameplay randomness is never advanced.
# Color parity: ParticleProcessMaterial recomputes COLOR every frame from its
# own `color` and `color_ramp`, so the per-emission color is dropped on the GPU
# path (measured on Vulkan 4.6.2: tinted emissions render gray/white). The pool
# mirrors that so the web build matches the accepted desktop look.

const COMPATIBILITY_METHOD := "gl_compatibility"
const DEAD := -1.0

static var _force_cpu_override: int = -1

var amount: int = 8:
	set(value):
		amount = maxi(0, value)
		if _gpu != null:
			_gpu.amount = maxi(1, amount)
		_reserve_pool(amount)
var lifetime: float = 1.0:
	set(value):
		lifetime = maxf(0.001, value)
		if _gpu != null:
			_gpu.lifetime = lifetime
var texture: Texture2D:
	set(value):
		texture = value
		_texture_size = texture.get_size() if texture != null else Vector2.ZERO
		if _gpu != null:
			_gpu.texture = texture
var emitting := false:
	set(value):
		emitting = value
		if _gpu != null:
			_gpu.emitting = value
var local_coords := true:
	set(value):
		local_coords = value
		if _gpu != null:
			_gpu.local_coords = value
var use_fixed_seed := false:
	set(value):
		use_fixed_seed = value
		if _gpu != null:
			_gpu.use_fixed_seed = value
		_reseed()
var random_seed: int = 0:
	set(value):
		random_seed = value
		if _gpu != null:
			_gpu.seed = value
		_reseed()
var visibility_rect := Rect2(-100, -100, 200, 200):
	set(value):
		visibility_rect = value
		if _gpu != null:
			_gpu.visibility_rect = value
var process_material: ParticleProcessMaterial:
	set(value):
		process_material = value
		if _gpu != null:
			_gpu.process_material = value
		var ramp: GradientTexture1D = null
		if process_material != null:
			ramp = process_material.color_ramp as GradientTexture1D
		_gradient = ramp.gradient if ramp != null else null

var _gpu: GPUParticles2D
var _cpu := false
var _gradient: Gradient
var _texture_size := Vector2.ZERO
var _rng := RandomNumberGenerator.new()
# CPU pool. Slot i is live while _ages[i] >= 0.
var _positions := PackedVector2Array()
var _velocities := PackedVector2Array()
var _ages := PackedFloat32Array()
var _scales := PackedFloat32Array()
var _dampings := PackedFloat32Array()
var _colors := PackedColorArray()
var _capacity := 0
var _live := 0
var _next := 0


static func is_cpu_fallback_required() -> bool:
	if _force_cpu_override >= 0:
		return _force_cpu_override == 1
	return RenderingServer.get_current_rendering_method() == COMPATIBILITY_METHOD


# Tests only: force the CPU pool (true) or the GPU emitter (false) regardless
# of the active renderer. Applies to layers created after the call.
static func debug_force_cpu_fallback(active: bool) -> void:
	_force_cpu_override = 1 if active else 0


static func debug_clear_cpu_fallback_override() -> void:
	_force_cpu_override = -1


func _init() -> void:
	_cpu = is_cpu_fallback_required()
	if _cpu:
		_reserve_pool(amount)
		return
	_gpu = GPUParticles2D.new()
	_gpu.name = "Emitter"
	_gpu.emitting = false
	_gpu.use_parent_material = true
	add_child(_gpu)


func _ready() -> void:
	# NOTIFICATION_READY enables _process for any script that defines it; the
	# GPU path never needs it and the CPU path only while particles are live.
	set_process(_cpu and _live > 0)


func is_cpu_fallback() -> bool:
	return _cpu


func live_count() -> int:
	return _live if _cpu else -1


func restart() -> void:
	if _gpu != null:
		_gpu.restart()
		return
	for index in range(_capacity):
		_ages[index] = DEAD
	_live = 0
	_next = 0
	_reseed()
	queue_redraw()


func emit_particle(xform: Transform2D, velocity: Vector2, color: Color, custom: Color, flags: int) -> void:
	if _gpu != null:
		_gpu.emit_particle(xform, velocity, color, custom, flags)
		return
	if amount <= 0 or process_material == null:
		return
	_spawn(xform, velocity, flags)


func _spawn(xform: Transform2D, velocity: Vector2, flags: int) -> void:
	var slot := _find_free_slot()
	if slot < 0:
		return
	_positions[slot] = xform.origin if (flags & GPUParticles2D.EMIT_FLAG_POSITION) != 0 else Vector2.ZERO
	_velocities[slot] = velocity if (flags & GPUParticles2D.EMIT_FLAG_VELOCITY) != 0 else Vector2.ZERO
	# `color` is accepted for API parity only; see the color parity note above.
	_colors[slot] = process_material.color
	_ages[slot] = 0.0
	_scales[slot] = _rng.randf_range(process_material.scale_min, process_material.scale_max)
	_dampings[slot] = _rng.randf_range(process_material.damping_min, process_material.damping_max)
	_live += 1
	set_process(true)
	queue_redraw()


# Advances every live particle by `delta` seconds using the same order as the
# particle shader: gravity, then linear damping, then integration.
func advance(delta: float) -> void:
	if not _cpu or _live <= 0 or delta <= 0.0:
		return
	var gravity := Vector2.ZERO
	if process_material != null:
		gravity = Vector2(process_material.gravity.x, process_material.gravity.y)
	var gravity_step := gravity * delta
	for index in amount:
		var age := _ages[index]
		if age < 0.0:
			continue
		age += delta
		if age >= lifetime:
			_ages[index] = DEAD
			_live -= 1
			continue
		_ages[index] = age
		var velocity := _velocities[index] + gravity_step
		var speed := velocity.length()
		if speed > 0.0:
			var damped := maxf(0.0, speed - _dampings[index] * delta)
			velocity = velocity * (damped / speed)
		_velocities[index] = velocity
		_positions[index] = _positions[index] + velocity * delta
	queue_redraw()


func peek_particle(index: int) -> Dictionary:
	if not _cpu or index < 0 or index >= _capacity or _ages[index] < 0.0:
		return {}
	return {
		"position": _positions[index],
		"velocity": _velocities[index],
		"age": _ages[index],
		"scale": _scales[index],
		"color": _colors[index] * _sample_ramp(_ages[index] / lifetime),
	}


func _process(delta: float) -> void:
	if _live <= 0:
		set_process(false)
		return
	advance(delta)


func _draw() -> void:
	if not _cpu or _live <= 0 or texture == null:
		return
	for index in amount:
		var age := _ages[index]
		if age < 0.0:
			continue
		var size := _texture_size * _scales[index]
		draw_texture_rect(texture, Rect2(_positions[index] - size * 0.5, size), false,
			_colors[index] * _sample_ramp(age / lifetime))


func _sample_ramp(progress: float) -> Color:
	if _gradient == null:
		return Color.WHITE
	return _gradient.sample(clampf(progress, 0.0, 1.0))


func _find_free_slot() -> int:
	for step in amount:
		var index: int = (_next + step) % amount
		if _ages[index] < 0.0:
			_next = (index + 1) % amount
			return index
	return -1


func _reserve_pool(size: int) -> void:
	if not _cpu:
		return
	if size <= _capacity:
		# Shrinking keeps the buffers; slots beyond `amount` are simply ignored.
		for index in range(size, _capacity):
			if _ages[index] >= 0.0:
				_ages[index] = DEAD
				_live -= 1
		_next = 0
		return
	_positions.resize(size)
	_velocities.resize(size)
	_ages.resize(size)
	_scales.resize(size)
	_dampings.resize(size)
	_colors.resize(size)
	for index in range(_capacity, size):
		_ages[index] = DEAD
	_capacity = size


func _reseed() -> void:
	if use_fixed_seed:
		_rng.seed = random_seed
	else:
		_rng.randomize()

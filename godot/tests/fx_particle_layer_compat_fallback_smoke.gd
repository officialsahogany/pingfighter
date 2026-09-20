extends SceneTree

# FxParticleLayer seal: the manual-emission particle layer shared by the boss
# soul ascension, casket open, ember victory and floor ember charge hosts.
# GPU path (Forward+/Mobile/headless): one GPUParticles2D child with the
# forwarded API subset. CPU path (Compatibility, where emit_particle is
# unsupported): a fixed pool integrates gravity, linear damping and the color
# ramp exactly like the process material, drops emissions past `amount`, and a
# real production host (floor ember charge) emits into it during flight.
# Reverse leg: with the override cleared in headless the layer must take the
# GPU path, so a CPU-only accessor stays inert.
const Layer := preload("res://scripts/effects/fx_particle_layer.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const HostScript := preload("res://scripts/tower_ascent/tower_floor_ember_charge_fx_host.gd")
const Charge := preload("res://scripts/tower_ascent/tower_ascent_floor_ember_charge.gd")
const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const FLAGS := GPUParticles2D.EMIT_FLAG_POSITION | GPUParticles2D.EMIT_FLAG_VELOCITY | GPUParticles2D.EMIT_FLAG_COLOR
const VIEW := Rect2(0, 0, 1520, 1500)

var failures: Array[String] = []
var checks := 0


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var saved_flag := OS.get_environment("TOWER_ASCENT_EMBER_RULES")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "1")
	Pieces.prewarm()
	verify_gpu_forwarding()
	verify_cpu_pool()
	verify_cpu_pool_limits()
	await verify_cpu_host_emission()
	verify_reverse_leg()
	Layer.debug_clear_cpu_fallback_override()
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", saved_flag)
	for failure: String in failures:
		push_error(failure)
	print("FX_PARTICLE_LAYER_CHECKS checks=%d failures=%s" % [checks, str(failures)])
	print("fx_particle_layer_compat_fallback_smoke: %s" % ["ok" if failures.is_empty() else "FAILED"])
	quit(0 if failures.is_empty() else 1)


func make_material(gravity: Vector3, damping_min: float, damping_max: float, scale_min: float, scale_max: float) -> ParticleProcessMaterial:
	var motion := ParticleProcessMaterial.new()
	motion.gravity = gravity
	motion.damping_min = damping_min
	motion.damping_max = damping_max
	motion.scale_min = scale_min
	motion.scale_max = scale_max
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = gradient
	motion.color_ramp = ramp
	return motion


func make_layer(cpu: bool, count: int, life: float) -> Node2D:
	Layer.debug_force_cpu_fallback(cpu)
	var layer: Node2D = Layer.new()
	layer.name = "Probe"
	layer.texture = Pieces.get_texture(Pieces.PIECE_SPARK)
	layer.amount = count
	layer.lifetime = life
	layer.emitting = false
	layer.local_coords = true
	layer.use_fixed_seed = true
	layer.random_seed = 250913
	layer.visibility_rect = Rect2(0, 0, 760, 750)
	layer.process_material = make_material(Vector3(0, -8, 0), 12.0, 20.0, 0.20, 0.40)
	return layer


func verify_gpu_forwarding() -> void:
	var layer: Node2D = make_layer(false, 16, 0.5)
	root.add_child(layer)
	expect(not layer.is_cpu_fallback() and layer.live_count() == -1, "GPU path reports no CPU pool")
	var emitter := layer.get_node_or_null("Emitter") as GPUParticles2D
	expect(emitter != null and layer.get_child_count() == 1, "GPU path owns exactly one GPUParticles2D child")
	if emitter != null:
		expect(emitter.amount == 16 and is_equal_approx(emitter.lifetime, 0.5) and emitter.texture == layer.texture, "amount/lifetime/texture forward to the emitter")
		expect(not emitter.emitting and emitter.local_coords and emitter.use_fixed_seed and emitter.seed == 250913, "emitting/local/seed forward to the emitter")
		expect(emitter.visibility_rect == Rect2(0, 0, 760, 750) and emitter.process_material == layer.process_material, "visibility rect and process material forward to the emitter")
		expect(emitter.use_parent_material, "emitter draws with the layer material so hosts keep assigning layer.material")
		var additive := ShaderMaterial.new()
		layer.material = additive
		expect(emitter.get_material() == null and layer.material == additive, "layer keeps the host material; the emitter inherits it")
		layer.emit_particle(Transform2D(0, Vector2(10, 10)), Vector2.ZERO, Color.WHITE, Color(), FLAGS)
		layer.restart()
		expect(emitter.emitting, "restart re-arms the emitter exactly like GPUParticles2D.restart")
		layer.emitting = false
		expect(not emitter.emitting, "emitting=false after restart reaches the emitter")
	layer.hide()
	expect(not layer.visible and (emitter == null or not emitter.is_visible_in_tree()), "hiding the layer hides the emitter")
	layer.queue_free()


func verify_cpu_pool() -> void:
	var layer: Node2D = make_layer(true, 8, 0.5)
	root.add_child(layer)
	expect(layer.is_cpu_fallback() and layer.get_child_count() == 0 and layer.live_count() == 0, "CPU path creates no GPU emitter and starts empty")
	expect(not layer.is_processing(), "idle CPU pool does not process")
	layer.emit_particle(Transform2D(0, Vector2(100, 200)), Vector2(30, 0), Color(0.5, 0.8, 1.0, 0.85), Color(), FLAGS)
	layer.emit_particle(Transform2D(0, Vector2(50, 50)), Vector2.ZERO, Color.WHITE, Color(), FLAGS)
	expect(layer.live_count() == 2 and layer.is_processing(), "manual emission fills the pool and starts processing")
	var first: Dictionary = layer.peek_particle(0)
	expect(first.get("position", Vector2.ZERO) == Vector2(100, 200) and first.get("velocity", Vector2.ZERO) == Vector2(30, 0), "emission stores the transform origin and velocity")
	# GPUParticles2D + ParticleProcessMaterial drop the emitted color (COLOR is
	# rebuilt from the material each frame); the pool mirrors that parity.
	expect(first.get("color", Color.BLACK) == Color.WHITE, "fresh particle starts at material color x ramp, not the emitted color")
	var particle_scale: float = float(first.get("scale", 0.0))
	expect(particle_scale >= 0.20 and particle_scale <= 0.40, "scale is drawn from the process material range")
	layer.advance(0.25)
	var mid: Dictionary = layer.peek_particle(0)
	var mid_velocity: Vector2 = mid.get("velocity", Vector2.ZERO)
	# gravity (0,-8) for 0.25s = -2 px/s of y; linear damping 12..20 px/s^2 removes 3..5 px/s of speed.
	expect(mid_velocity.y < 0.0 and mid_velocity.x < 30.0 and mid_velocity.x > 24.0, "gravity lifts and linear damping slows the velocity")
	var mid_position: Vector2 = mid.get("position", Vector2.ZERO)
	expect(mid_position.x > 100.0 and mid_position.x < 108.0 and mid_position.y < 200.0, "position integrates the damped velocity")
	var mid_alpha: float = float((mid.get("color", Color.WHITE) as Color).a)
	expect(is_equal_approx(mid_alpha, 0.5), "halfway through the lifetime the ramp halves the material alpha")
	var still: Dictionary = layer.peek_particle(1)
	# Gravity adds 2 px/s but the 12..20 px/s^2 damping removes 3..5 px/s: the
	# shader clamps the speed at zero, so a resting particle stays put.
	expect(still.get("position", Vector2.ONE) == Vector2(50, 50) and still.get("velocity", Vector2.ONE) == Vector2.ZERO, "strong damping absorbs a gravity-only drift, matching the shader clamp")
	layer.advance(0.30)
	expect(layer.live_count() == 0 and layer.peek_particle(0).is_empty(), "particles retire at the end of their lifetime")
	layer.queue_free()


func verify_cpu_pool_limits() -> void:
	var layer: Node2D = make_layer(true, 2, 1.0)
	root.add_child(layer)
	for _index in range(3):
		layer.emit_particle(Transform2D(0, Vector2(8, 8)), Vector2.ZERO, Color.WHITE, Color(), FLAGS)
	expect(layer.live_count() == 2, "emissions past `amount` are dropped like a full GPU pool")
	layer.restart()
	expect(layer.live_count() == 0 and layer.peek_particle(0).is_empty() and layer.peek_particle(1).is_empty(), "restart clears the pool")
	layer.emit_particle(Transform2D(0, Vector2(8, 8)), Vector2.ZERO, Color.WHITE, Color(), FLAGS)
	layer.amount = 4
	expect(layer.live_count() == 1, "growing the pool keeps live particles")
	for _index in range(4):
		layer.emit_particle(Transform2D(0, Vector2(8, 8)), Vector2.ZERO, Color.WHITE, Color(), FLAGS)
	expect(layer.live_count() == 4, "grown pool accepts up to the new amount")
	layer.amount = 1
	expect(layer.live_count() <= 1, "shrinking the pool retires slots beyond the new amount")
	var bare: Node2D = Layer.new()
	bare.amount = 3
	bare.emit_particle(Transform2D(0, Vector2(8, 8)), Vector2.ZERO, Color.WHITE, Color(), FLAGS)
	expect(bare.live_count() == 0, "no process material means no emission (nothing to sample)")
	bare.free()
	layer.queue_free()


func verify_cpu_host_emission() -> void:
	# The production floor ember charge host builds its emitter through the
	# same factory the other three hosts use; in CPU mode its flight must spawn
	# tails into the pool instead of the rejected GPU emission.
	Layer.debug_force_cpu_fallback(true)
	Row.last_player_layout = {"anchor": Vector2(700.0, 30.0), "direction": -1.0, "pitch": 24.0, "height": 18.0, "socket_center_y": 38.0}
	Row.last_player_frame = Engine.get_process_frames()
	var canvas := Node2D.new()
	root.add_child(canvas)
	var host: Node2D = HostScript.new()
	host.attach(canvas)
	var steps := 0
	while not host.prewarm() and steps < 8:
		steps += 1
		await process_frame
	expect(host.is_prewarmed(), "host prewarms with the CPU layer (%d steps)" % steps)
	var tails: Node = host.tails
	expect(tails != null and tails.has_method("is_cpu_fallback"), "host builds its emitter through FxParticleLayer, not a raw GPUParticles2D")
	if tails == null or not tails.has_method("is_cpu_fallback"):
		canvas.queue_free()
		return
	expect(host.tails.is_cpu_fallback() and host.tails.get_parent() == host and not host.tails.visible, "host tails use the CPU pool, parked hidden after the warm frame")
	expect(host.tails.live_count() == 0, "warm-frame emission has been cleared by the parking restart")
	var charge := Charge.new()
	charge.prepare(2, 3, 1, 7, Vector2(400.0, 500.0))
	charge.begin(4, null, null, Vector2(760.0, 20.0))
	var model: Dictionary = charge.get_visual_model()
	var mid_flight := Tuning.EMBER_CHARGE_LEAD + Tuning.EMBER_CHARGE_FLIGHT * 0.5
	charge.sample(mid_flight)
	host.sync(model, VIEW, false)
	expect(host.playing and host.tails.visible, "flight keeps the tail layer visible")
	expect(host.tails.live_count() == 0, "the first sync after begin has no elapsed delta and emits nothing")
	# One presentation frame later the bounded accumulator releases TAIL_RATE/30 sparks per flight.
	charge.sample(mid_flight + 1.0 / 30.0)
	host.sync(model, VIEW, false)
	expect(host.tails.live_count() > 0, "flight emits tails into the CPU pool")
	var live_before: int = host.tails.live_count()
	host.tails.advance(host.tails.lifetime + 0.01)
	expect(host.tails.live_count() == 0 and live_before > 0, "tails retire after one lifetime without host involvement")
	host.tear_down()
	expect(not host.playing and host.tails.live_count() == 0 and not host.tails.visible, "tear_down restarts the pool and hides the layer")
	canvas.queue_free()
	await process_frame


func verify_reverse_leg() -> void:
	Layer.debug_clear_cpu_fallback_override()
	var layer: Node2D = Layer.new()
	expect(not layer.is_cpu_fallback() and Layer.is_cpu_fallback_required() == (RenderingServer.get_current_rendering_method() == Layer.COMPATIBILITY_METHOD), "without the override the renderer decides the path")
	expect(layer.live_count() == -1 and layer.peek_particle(0).is_empty(), "CPU accessors stay inert on the GPU path")
	layer.advance(1.0)
	layer.free()


func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

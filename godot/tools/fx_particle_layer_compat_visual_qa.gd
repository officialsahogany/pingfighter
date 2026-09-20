extends SceneTree

# Windowed pixel QA for FxParticleLayer under the real renderer. Run through
# tools/run_fx_particle_layer_compat_visual_qa.ps1 with -Renderer
# gl_compatibility (the web build's WebGL2 path) and mobile/vulkan.
#
# Case A: a layer built the production way (renderer decides the path) emits a
#   burst; lit pixels must appear on every renderer.
# Case B: the raw GPUParticles2D path is forced. On Compatibility the renderer
#   rejects emit_particle, so zero lit pixels reproduce the original web defect;
#   on Vulkan the same emission draws.
# Case C: the production floor ember charge host flies with its tails, then the
#   tail layer is hidden; the pixel difference is the tail contribution and must
#   be non-zero on every renderer.
const Layer := preload("res://scripts/effects/fx_particle_layer.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const LightShader := preload("res://shaders/ember_victory_light.gdshader")
const HostScript := preload("res://scripts/tower_ascent/tower_floor_ember_charge_fx_host.gd")
const Charge := preload("res://scripts/tower_ascent/tower_ascent_floor_ember_charge.gd")
const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const FLAGS := GPUParticles2D.EMIT_FLAG_POSITION | GPUParticles2D.EMIT_FLAG_VELOCITY | GPUParticles2D.EMIT_FLAG_COLOR
const OUTPUT := "res://.godot/codex_captures/fx_particle_layer"
const CENTER := Vector2(1010, 623)
const PROBE := Rect2(760, 373, 500, 500)
# 2020x1246 is the acceptance resolution where canvas units map 1:1 to pixels.
const VIEW := Rect2(0, 0, 2020, 1246)

var failures: Array[String] = []
var renderer := ""
var compat := false


func _init() -> void:
	call_deferred("run")


func run() -> void:
	renderer = RenderingServer.get_current_rendering_method()
	compat = renderer == Layer.COMPATIBILITY_METHOD
	var saved_flag := OS.get_environment("TOWER_ASCENT_EMBER_RULES")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "1")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	Pieces.prewarm()
	var backdrop := ColorRect.new()
	backdrop.color = Color.BLACK
	backdrop.size = root.get_visible_rect().size * 2.0
	root.add_child(backdrop)
	await process_frame
	print("FX_LAYER_QA_VIEW visible=%s window=%s" % [str(root.get_visible_rect().size), str(DisplayServer.window_get_size())])
	var lit_a := await capture_layer("a_fallback_or_gpu", -1)
	var lit_b := await capture_layer("b_raw_gpu_counterproof", 0)
	var lit_c := await capture_host()
	print("FX_LAYER_QA renderer=%s case=A production_path lit=%d" % [renderer, lit_a])
	print("FX_LAYER_QA renderer=%s case=B raw_gpu lit=%d" % [renderer, lit_b])
	print("FX_LAYER_QA renderer=%s case=C host_tail_delta lit=%d" % [renderer, lit_c])
	expect(lit_a >= 200, "case A: production layer must light the probe (%d)" % lit_a)
	if compat:
		expect(lit_b == 0, "case B: raw GPU emission on Compatibility must stay dark (%d) - original web defect" % lit_b)
	else:
		expect(lit_b >= 200, "case B: raw GPU emission on %s must light the probe (%d)" % [renderer, lit_b])
	expect(lit_c >= 20, "case C: host tails must add pixels (%d)" % lit_c)
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", saved_flag)
	Layer.debug_clear_cpu_fallback_override()
	for failure in failures:
		push_error(failure)
	print("fx_particle_layer_compat_visual_qa: %s" % ["ok" if failures.is_empty() else "FAILED"])
	quit(0 if failures.is_empty() else 1)


func make_material() -> ParticleProcessMaterial:
	var motion := ParticleProcessMaterial.new()
	motion.gravity = Vector3(0, -8, 0)
	motion.damping_min = 12.0
	motion.damping_max = 20.0
	motion.scale_min = 1.0
	motion.scale_max = 1.6
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = gradient
	motion.color_ramp = ramp
	return motion


# override: -1 keeps the production decision, 0 forces the raw GPU emitter.
func capture_layer(tag: String, override: int) -> int:
	if override < 0:
		Layer.debug_clear_cpu_fallback_override()
	else:
		Layer.debug_force_cpu_fallback(override == 1)
	var stage := Node2D.new()
	root.add_child(stage)
	var additive := ShaderMaterial.new()
	additive.shader = LightShader
	var layer: Node2D = Layer.new()
	layer.name = "QaLayer"
	layer.texture = Pieces.get_texture(Pieces.PIECE_SPARK)
	layer.material = additive
	layer.amount = 64
	layer.lifetime = 1.5
	layer.emitting = false
	layer.local_coords = true
	layer.use_fixed_seed = true
	layer.random_seed = 250913
	layer.visibility_rect = VIEW
	layer.process_material = make_material()
	stage.add_child(layer)
	layer.show()
	await process_frame
	for index in range(64):
		var angle := TAU * float(index) / 64.0
		layer.emit_particle(Transform2D(0, CENTER + Vector2.from_angle(angle) * 24.0), Vector2.from_angle(angle) * 120.0,
			Color(0.55, 0.85, 1.0, 0.95), Color(), FLAGS)
	for _frame in range(10):
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png("%s/%s_%s.png" % [OUTPUT, renderer, tag])
	var lit := count_lit(image, PROBE)
	print("FX_LAYER_QA_DETAIL renderer=%s tag=%s cpu=%s lit=%d" % [renderer, tag, str(layer.is_cpu_fallback()), lit])
	stage.queue_free()
	await process_frame
	Layer.debug_clear_cpu_fallback_override()
	return lit


func capture_host() -> int:
	Layer.debug_clear_cpu_fallback_override()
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
	var charge := Charge.new()
	charge.prepare(2, 3, 1, 7, Vector2(400.0, 500.0))
	charge.begin(4, null, null, Vector2(760.0, 20.0))
	var model: Dictionary = charge.get_visual_model()
	var mid_flight := Tuning.EMBER_CHARGE_LEAD + Tuning.EMBER_CHARGE_FLIGHT * 0.5
	charge.sample(mid_flight)
	host.sync(model, VIEW, false)
	for step in range(4):
		charge.sample(mid_flight + float(step + 1) / 30.0)
		host.sync(model, VIEW, false)
		await process_frame
	await RenderingServer.frame_post_draw
	var with_tails := root.get_texture().get_image()
	with_tails.save_png("%s/%s_c_host_with_tails.png" % [OUTPUT, renderer])
	host.tails.hide()
	await process_frame
	await RenderingServer.frame_post_draw
	var without_tails := root.get_texture().get_image()
	without_tails.save_png("%s/%s_c_host_without_tails.png" % [OUTPUT, renderer])
	var delta := count_difference(with_tails, without_tails, VIEW)
	print("FX_LAYER_QA_DETAIL renderer=%s tag=c_host cpu=%s prewarm_steps=%d delta=%d" % [renderer, str(host.tails.is_cpu_fallback()), steps, delta])
	host.tear_down()
	canvas.queue_free()
	await process_frame
	return delta


func count_lit(image: Image, rect: Rect2) -> int:
	var count := 0
	for y in range(int(rect.position.y), int(rect.end.y)):
		for x in range(int(rect.position.x), int(rect.end.x)):
			var color := image.get_pixel(x, y)
			if color.r + color.g + color.b > 0.35:
				count += 1
	return count


func count_difference(actual: Image, baseline: Image, rect: Rect2) -> int:
	var count := 0
	for y in range(int(rect.position.y), int(rect.end.y)):
		for x in range(int(rect.position.x), int(rect.end.x)):
			var a := actual.get_pixel(x, y)
			var b := baseline.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.12:
				count += 1
	return count


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

extends SceneTree

# Run after extracting the six HEAD-base scripts to the ignored baseline cache.
# This deliberately fails if baseline provenance is unavailable.
const ROOT := "res://scripts/stages/stage5/"
const BASE := "res://.godot/pw9_stage5/baseline/"
var failed := false

class FloorCanvas extends Node2D:
	var renderer: Object
	func _draw() -> void:
		renderer._draw_base(self, Rect2(0, 0, 760, 750), 760.0)
		renderer._draw_inferno_overlay(self, Rect2(0, 0, 760, 750), 760.0)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(760, 750)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	RenderingServer.set_default_clear_color(Color.BLACK)
	var manifest_path := BASE.path_join("manifest.json")
	if not FileAccess.file_exists(manifest_path):
		push_error("Extract 03d3ff860 baseline scripts before mobile differential QA")
		quit(1)
		return
	var manifest: Array = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	for entry: Dictionary in manifest:
		_expect(FileAccess.get_sha256(BASE + str(entry.path).get_file()) == entry.sha256, "baseline script hash")
	var old_trace := _trace(BASE)
	var new_trace := _trace(ROOT)
	_expect(old_trace == new_trace, "760 gameplay positions and RNG match 03d3ff860 over 600 ticks")
	print("PW9_STAGE5_MOBILE_RNG baseline=", old_trace.sha256_text(), " candidate=", new_trace.sha256_text())
	for phase in ["charge", "trail", "burst", "floor"]:
		var images: Array[Image] = []
		for source in [BASE, ROOT]:
			var host: Node2D
			if phase == "floor":
				host = FloorCanvas.new()
				host.renderer = load(source + "stage5_hongryun_pillar_background.gd").new()
				host.renderer.prewarm_assets()
				host.renderer.inferno_blend = 0.65
				root.add_child(host)
			else:
				host = load(source + "stage5_hongryun_inferno_" + phase + "_fx_host.gd").new()
				root.add_child(host)
				if phase == "burst":
					host.trigger_burst(Vector2(45, 375), true, 1.0, 1.0)
					host._kill_active_tween()
					host._apply_intensity(0.8)
				else:
					host.sync_state({"phase_active": true, "ball_pos": Vector2(45, 375), "head_pos": Vector2(45, 375), "charge_ratio": 0.8, "trail_elapsed_sec": 2.0}, true)
					host.elapsed_sec = 2.0
					host._apply_state()
				host.set_process(false)
				host.elapsed_sec = 2.0
				for key in ["_heat_material", "_head_material", "_core_material", "_dragon_ring_material", "_ring_material"]:
					var material: Variant = host.get(key)
					if material is ShaderMaterial:
						material.set_shader_parameter("elapsed", 2.0)
				var particles: GPUParticles2D = host.get("_ember_particles")
				particles.emitting = false
			for frame in range(3):
				await process_frame
			await RenderingServer.frame_post_draw
			var capture := root.get_texture().get_image()
			images.append(capture)
			capture.save_png(ProjectSettings.globalize_path(BASE + phase + ("_baseline.png" if source == BASE else "_candidate.png")))
			host.queue_free()
			await process_frame
		var changed := 0
		for y in range(750):
			for x in range(760):
				if images[0].get_pixel(x, y) != images[1].get_pixel(x, y):
					changed += 1
		_expect(changed == 0, "760 mobile pixels unchanged: " + phase)
		print("PW9_STAGE5_MOBILE_PIXEL phase=", phase, " changed_pixels=", changed, " particles=excluded_deterministic_shader_and_floor_comparison")
	if not failed:
		print("stage5_wide_mobile_parity_qa: ok Vulkan RNG600 pixel4")
	quit(1 if failed else 0)

func _trace(source: String) -> String:
	var state: Object = load(source + "stage5_hongryun_state.gd").new()
	var machine: Object = load(source + "stage5_hongryun_fire_machine_event.gd").new()
	state.rng.seed = 52916
	machine.rng.seed = 52916
	machine.debug_force_ready()
	var context := {"current_stage": 5, "width": 760.0, "height": 750.0, "ball_active": true, "waiting_for_serve": false,
		"player_pos": Vector2(302.5, 700.0), "boss_pos": Vector2(330.0, 25.0), "ball_pos": Vector2(380.0, 400.0), "ball_vel": Vector2(3.0, -12.0)}
	var trace: Array = []
	for tick in range(600):
		state.update(1.0 / 60.0, context)
		machine.update(1.0 / 60.0, context)
		if tick % 10 == 0:
			trace.append([state.fireball_projectiles.duplicate(true), machine.dragons.duplicate(true), machine.phase, machine.spray_count, state.rng.state, machine.rng.state])
	return JSON.stringify(trace)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)

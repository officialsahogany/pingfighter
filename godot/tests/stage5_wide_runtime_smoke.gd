extends SceneTree

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const Fixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const BallContext := preload("res://scripts/ball/ball_update_context.gd")
const State := preload("res://scripts/stages/stage5/stage5_hongryun_state.gd")
const Machine := preload("res://scripts/stages/stage5/stage5_hongryun_fire_machine_event.gd")
const Renderer := preload("res://scripts/stages/stage5/stage5_hongryun_playfield_renderer.gd")
const Clip := preload("res://scripts/stages/stage5/stage5_inferno_playfield_clip.gd")
var failures: Array[String] = []
var assertions := 0

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	for width in [760.0, 1334.0]:
		var owner := Fixture.SelectionOwner.new()
		owner.set("current_stage", 5)
		owner.set("playfield_width", width)
		owner.set("player_pos", Vector2(width * 0.75, Policy.get_player_lane_y(width)))
		var context := BallContext.new().build_update_context(owner)
		context["ball_active"] = true
		context["waiting_for_serve"] = false
		var state := State.new()
		state.fireball_projectiles = [{"pos": Vector2(width - 25.0, 300.0), "vel": Vector2(0.0, 1.0), "radius": State.FIREBALL_RADIUS}]
		state.update(1.0 / 60.0, context)
		_expect(state.fireball_projectiles.size() == 1, "live projectile survives right wing width=%s" % width)
		state.fireball_projectiles = [{"pos": Vector2(width + 101.0, 300.0), "vel": Vector2.ZERO}]
		state.update(1.0 / 60.0, context)
		_expect(state.fireball_projectiles.is_empty(), "outside projectile is culled width=%s" % width)
		for enraged in [false, true]:
			var machine := Machine.new()
			machine.rng.seed = 52916
			machine.set_enraged_mode(enraged)
			machine.update(0.0, context)
			machine.active = true
			machine.phase = "machine_rise_wait"
			machine.timer_frames = Machine.MACHINE_RISE_DELAY
			var rng_control := RandomNumberGenerator.new()
			rng_control.state = machine.rng.state
			machine.update(1.0 / 60.0, context)
			_expect(machine.machine_pos == Vector2(width * 0.5, 375.0), "machine center follows live width")
			for index in range(machine.dragon_count):
				var expected_x := rng_control.randf_range(50.0, 350.0) if enraged and index == 0 else rng_control.randf_range(410.0, 710.0) if enraged else rng_control.randf_range(50.0, 710.0)
				var target: Vector2 = machine.dragons[index].aim_target
				_expect(is_equal_approx(target.x, expected_x * width / 760.0), "target distribution uses width fractions")
				_expect(target.y == Policy.get_player_lane_y(width), "fire zone reaches player row")
			_expect(machine.rng.state == rng_control.state, "target RNG draw count preserved")
			_expect(Machine.FIRE_ZONE_WIDTH == 80.0 and Machine.FIRE_ZONE_HEIGHT == 32.0, "hazard sizes unchanged")
			machine.reset_round()
			_expect(not machine.active and machine.fire_zones.is_empty(), "machine round cleanup")
		state.reset_for_result()
		_expect(state.fireball_projectiles.is_empty() and not state.inferno_active, "state result cleanup")
		context["game_offset"] = Vector2(20.0, 40.0)
		context["render_scale"] = 1.6
		context["game_size"] = Vector2(width, 750.0) * 1.6
		context["ball_pos"] = Vector2(width - 10.0, 500.0)
		context["stage5_hongryun_inferno_active"] = true
		context["stage5_hongryun_inferno_phase"] = 1
		var canvas := Node2D.new()
		root.add_child(canvas)
		var renderer := Renderer.new()
		renderer._sync_inferno_charge_fx_host(canvas, context, Vector2.ZERO, 1.0)
		await process_frame
		renderer._sync_inferno_charge_fx_host(canvas, context, Vector2.ZERO, 1.0)
		var host: Node2D = renderer._inferno_charge_fx_host
		var material: ShaderMaterial = host.get("_heat_material")
		_expect(is_same(host.get("_ember_particles").material, host.get("_additive_material")), "deferred attach keeps the clipped particle material")
		_expect(bool(material.get_shader_parameter("screen_clip_enabled")) == (width > 760.0), "clip is opt-in for wide; mobile legacy retained")
		if width > 760.0:
			var radius: float = host.DRAGON_RING_BASE_SIZE * 0.5
			_expect(is_equal_approx(host.position.x, 20.0 + (width - radius) * 1.6), "charge clamp uses game units before render scale")
			_expect(host.get_node("PlayfieldClip").clip_contents, "all three layers have structural clip")
			var to_pixels := root.get_final_transform() * host.get_canvas_transform()
			_expect((material.get_shader_parameter("screen_clip_max_px") as Vector2).is_equal_approx(to_pixels * Clip.clip_rect(context).end), "clip reaches wide framebuffer edge")
		renderer.reset()
		_expect(not host.visible, "FX reset hides detached host")
		canvas.queue_free()
		await process_frame
	_expect(assertions >= 35, "nonvacuous assertion count")
	if failures.is_empty():
		print("stage5_wide_runtime_smoke: ok assertions=", assertions)
	else:
		for failure in failures:
			push_error(failure)
	quit(0 if failures.is_empty() else 1)

func _expect(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)

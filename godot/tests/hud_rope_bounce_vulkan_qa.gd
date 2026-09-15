extends "res://tests/stage1_playfield_width_fx_clip_smoke.gd"

const RopeFixture := preload("res://tests/support/hud_rope_player_fixture.gd")
const PlayerConfig := preload("res://scripts/core/battle_scene_player_control_config_builder.gd")

func _capture(label: String) -> Image:
	if label != "rally" or _stage != 1:
		return await super._capture(label)
	var registry: Object = _main.get("gameplay_modules")
	var builder: Object = _module("battle_update_context")
	var config: Dictionary = PlayerConfig.new().build_config(_main, registry, "smasher", builder)
	var deps: Dictionary = builder.build_player_control_deps(registry, "smasher")
	var input := RopeFixture.InputReader.new()
	deps.input_reader = input
	deps.dash_input_reader = input
	var movement: Object = deps.movement_state
	var dash: Object = deps.dash_state
	var controller: Object = _module("smasher_player_controller")
	var hit_state: Object = _module("hud_obstacle_hit_state")
	movement.reset()
	dash.reset_full()
	hit_state.reset()
	var tangent := 147.0 + sqrt(55.0 * 55.0 - 50.0 * 50.0)
	_main.set("player_pos", Vector2(tangent + 1, 700))
	var before := await super._capture("rope_before")
	_expect(dash.start(-1, false), "real dash starts for capture")
	var result: Dictionary = controller.update(1.0 / 60.0, 0, _main.get("player_pos"), 0.0, config, deps)
	_main.set("player_pos", result.player_pos)
	_main.set("player_speed", 0.0)
	_expect(movement.rope_motion.stagger_frames == 5.0 and not dash.is_active(), "production contact starts stagger")
	var contact := await super._capture("rope_dash_contact")
	var layout: Dictionary = Layout.new().build_game_layout(Vector2(_view), Policy.get_width(_main), 750.0)
	var center: Vector2 = layout.game_offset + Vector2(147, 650) * float(layout.render_scale)
	var radius := 56.5 * float(layout.render_scale)
	var bright := 0
	for y in range(int(center.y - radius - 4), int(center.y + radius + 5)):
		for x in range(int(center.x - radius - 4), int(center.x + radius + 5)):
			if absf(Vector2(x, y).distance_to(center) - radius) < 2.0 * float(layout.render_scale):
				if contact.get_pixel(x, y).get_luminance() - before.get_pixel(x, y).get_luminance() > 0.03:
					bright += 1
	_expect(bright > 80, "production HUD ring pulse lights framebuffer pixels")
	var start_x: float = result.player_pos.x
	for tick in range(55):
		if not movement.is_rope_motion_active():
			break
		result = controller.update(1.0 / 60.0, tick + 1, result.player_pos, 0.0, config, deps)
		_main.set("player_pos", result.player_pos)
		_main.set("gameplay_frame_counter", tick + 1)
		_main.queue_redraw()
		await create_timer(1.0 / 60.0).timeout
	_main.set("player_pos", result.player_pos)
	_expect(absf(float(result.player_pos.x) - start_x - 199.35) <= 1.0, "PW7 rendered rebound ends 200 px from rope")
	await super._capture("rope_rebound_end")
	print("PW4_VULKAN bright_pixels=%d rebound_px=%.4f resolution=%s" % [bright, float(result.player_pos.x) - start_x, _view])
	deps.clear()
	config.clear()
	return await super._capture("rally")

extends "res://tests/stage1_playfield_width_fx_clip_smoke.gd"

const PlayerConfig := preload("res://scripts/core/battle_scene_player_control_config_builder.gd")
const RopeFixture := preload("res://tests/support/hud_rope_player_fixture.gd")

func _capture(label: String) -> Image:
	if label != "rally":
		return await super._capture(label)
	var registry: Object = _main.get("gameplay_modules")
	var builder: Object = _module("battle_update_context")
	var config: Dictionary = PlayerConfig.new().build_config(_main, registry, "smasher", builder)
	var deps: Dictionary = builder.build_player_control_deps(registry, "smasher")
	var warp: Object = _module("smasher_warp_gate_state")
	var skill: Object = deps.skill_config
	# Use the configured skill and real controller, with deterministic input.
	skill.unlock_and_equip_skill("warp_gate")
	var input := RopeFixture.InputReader.new()
	input.direction = 0
	input.down = true
	deps.input_reader = input
	config.special_gauge = 300.0
	var before := await super._capture("warp_before")
	warp.hold_start_msec = Time.get_ticks_msec() - 501
	var controller: Object = _module("smasher_player_controller")
	var result: Dictionary = controller.update(1.0 / 60.0, 0, _main.get("player_pos"), 0.0, config, deps)
	_main.set("player_pos", result.player_pos)
	_expect(warp.is_active(), "controller activates configured warp gate")
	# Retain only the sustained portal pair for an unambiguous capture.
	warp.portals.clear()
	var rendered := await super._capture("warp_active_hud_anchor")
	var layout: Dictionary = Layout.new().build_game_layout(Vector2(_view), Policy.get_width(_main), 750.0)
	var scale := float(layout.render_scale)
	var lines: Vector2 = warp.get_gate_lines()
	_expect(lines.is_equal_approx(Vector2(config.player_rope_left, config.player_rope_right)), "live HUD rope lines")
	var presentation: Object = warp.get("_presentation")
	var host: Object = presentation.get_fx_host_for_tests()
	_expect(host != null, "production node FX host exists")
	var bright_counts: Array[int] = []
	if host != null:
		var states: Array = host.portal_states
		_expect(states.size() == 2, "two sustained portals")
		for state: Dictionary in states:
			var side := int(state.side)
			var line := lines.x if side < 0 else lines.y
			var seam_x: float = state.screen_center.x + side * state.screen_size * 0.24 * 0.34
			_expect(absf(seam_x - (layout.game_offset.x + line * scale)) < 0.01, "rendered throat matches gameplay line")
			var center := Vector2(seam_x, state.screen_center.y)
			var bright := 0
			for y in range(maxi(0, int(center.y - 70 * scale)), mini(rendered.get_height(), int(center.y + 70 * scale))):
				for x in range(maxi(0, int(center.x - 30 * scale)), mini(rendered.get_width(), int(center.x + 30 * scale))):
					if rendered.get_pixel(x, y).get_luminance() - before.get_pixel(x, y).get_luminance() > 0.06:
						bright += 1
			bright_counts.append(bright)
			_expect(bright > 100, "portal pixels light shared HUD line")
	print("PW6_C_VULKAN lines=%s bright_pixels=%s resolution=%s" % [lines, bright_counts, _view])
	warp.reset()
	deps.clear()
	config.clear()
	return await super._capture("rally")

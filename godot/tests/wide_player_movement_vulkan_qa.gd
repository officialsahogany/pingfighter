extends "res://tests/hud_rope_bounce_vulkan_qa.gd"

const MoveFixture := preload("res://tests/support/wide_player_movement_fixture.gd")

func _capture(label: String) -> Image:
	if label != "rally" or _stage != 1:
		return await super._capture(label)
	var registry: Object = _main.get("gameplay_modules")
	var builder: Object = _module("battle_update_context")
	var config: Dictionary = PlayerConfig.new().build_config(_main, registry, "smasher", builder)
	var deps: Dictionary = builder.build_player_control_deps(registry, "smasher")
	var input := MoveFixture.InputReader.new()
	deps.input_reader = input
	deps.dash_input_reader = input
	deps.movement_state.reset()
	deps.dash_state.reset_full()
	var controller: Object = _module("smasher_player_controller")
	var origin := Vector2(400, 700)
	_main.set("player_pos", origin)
	var before := await super._capture("wide_dash_start")
	input.down = true
	var result: Dictionary = controller.update(1.0 / 60.0, 0, origin, 0.0, config, deps)
	input.down = false
	var launch: Dictionary = deps.dash_state.get_snapshot()
	for tick in range(60):
		if not deps.dash_state.is_active():
			break
		result = controller.update(1.0 / 60.0, tick + 1, result.player_pos, 0.0, config, deps)
	_main.set("player_pos", result.player_pos)
	_main.set("player_speed", 0.0)
	var after := await super._capture("wide_dash_end")
	var distance := float(result.player_pos.x) - origin.x
	var legacy := MoveFixture.new().travel()
	_expect(absf(distance / legacy - 1.3) <= 0.02, "rendered production dash travels 1.3 x legacy")
	_expect(is_equal_approx(float(launch.dash_distance_multiplier), 1.3), "real registry launch contains width scale")
	var layout: Dictionary = Layout.new().build_game_layout(Vector2(_view), Policy.get_width(_main), 750.0)
	var scale: float = layout.render_scale
	var changed := 0
	var region := Rect2i(layout.game_offset + Vector2(380, 590) * scale, Vector2(500, 150) * scale)
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var difference := before.get_pixel(x, y) - after.get_pixel(x, y)
			if Vector3(difference.r, difference.g, difference.b).length() > 0.10:
				changed += 1
	_expect(changed > 500, "moving player changes actual framebuffer pixels")
	var metrics := {"distance_760": legacy, "distance_wide": distance, "ratio": distance / legacy, "changed_pixels": changed, "resolution": str(_view)}
	var file := FileAccess.open("res://.godot/pw6_b/vulkan_metrics.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(metrics, "  "))
	print("PW6_B_VULKAN ", JSON.stringify(metrics))
	deps.clear()
	config.clear()
	return await super._capture(label)

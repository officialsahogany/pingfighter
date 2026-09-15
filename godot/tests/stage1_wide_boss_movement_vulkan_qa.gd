extends "res://tests/stage1_playfield_width_fx_clip_smoke.gd"

func _capture(label: String) -> Image:
	if label == "rally":
		seed(20260915)
		var width := Policy.get_width(_main)
		var registry: Object = _main.get("gameplay_modules")
		_module("boss_ai_state").reset()
		_main.set("boss_pos", Vector2(width * 0.5 - 50.0, 25.0))
		_main.set("boss_vel", 0.0)
		_main.set("ball_pos", Vector2(width * 0.5, 680.0))
		_main.set("ball_prev", Vector2(width * 0.5, 680.0))
		_main.set("ball_vel", Vector2(sin(deg_to_rad(50.0)), -cos(deg_to_rad(50.0))) * 18.0)
		_main.set("ball_impact_boost", 1.0)
		var builder: Object = _module("battle_update_context")
		var context: Dictionary = builder.build_boss_ai_context(_main, registry)
		_expect(is_equal_approx(context.boss_wide_movement_scale, 1334.0 / 760.0), "live context publishes wide movement ratio")
		for tick in range(32):
			_module("battle_scene_actor_update_driver").update_boss_ai(_main, registry, 1.0 / 60.0)
			_module("battle_scene_ball_update_driver").update_ball(_main, registry, 1.0 / 60.0)
			print("PW2_REV1_CHASE tick=", tick, " boss_pos=", _main.get("boss_pos"), " boss_vel=", _main.get("boss_vel"), " ball_pos=", _main.get("ball_pos"))
			_main.queue_redraw()
			await process_frame
		_expect(float(_main.get("boss_pos").x) > width * 0.70, "boss advances toward far right corner")
		_expect(float(_main.get("boss_vel")) > 0.0, "boss still moving toward corner")
		return await super._capture("wide_boss_corner_rally")
	return await super._capture(label)

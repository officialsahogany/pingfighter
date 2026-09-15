extends RefCounted

static func sample(state: Object) -> Dictionary:
	state.reset()
	state.debug_seed_rng(20260916)
	var context := {"current_stage": 7, "width": 760.0, "height": 750.0,
		"boss_pos": Vector2(330, 25), "boss_paddle_size": Vector2(100, 40),
		"player_pos": Vector2(302.5, 700), "player_paddle_size": Vector2(155, 50),
		"ball_pos": Vector2(380, 450), "ball_vel": Vector2(8, -15),
		"ball_active": true, "waiting_for_serve": false}
	var snapshots: Array = []
	for tick in range(1200):
		context.boss_pos.x = 70.0 + float((tick * 7) % 600)
		context.ball_pos = Vector2(50.0 + float((tick * 11) % 660), 350.0)
		if tick in [0, 400, 800]:
			state.debug_set_gauge(500)
			state.debug_spawn_shadow_clones(context.boss_pos + Vector2(50, 20), tick >= 400)
		if tick == 80:
			state.debug_spawn_shuriken(Vector2(680, 45), Vector2(500, 700))
		if tick == 160:
			state.debug_start_cloud(context, {}, true)
		if tick == 320:
			state.reset_round()
		if tick == 360:
			state.debug_start_escape(context, {}, 0.8)
		if tick == 600:
			state.debug_force_complete_awakening(context.boss_pos)
		if tick == 900:
			state.debug_set_superspeed_cooldown_remaining(0.0)
			state.debug_set_gauge(500)
			state.debug_start_superspeed(context)
		state.update(1.0 / 60.0, context)
		if tick % 20 == 0:
			snapshots.append(state.get_actor_draw_context().duplicate(true))
	return {"sha256": JSON.stringify(snapshots).sha256_text(), "rng": state.get("_rng").state}

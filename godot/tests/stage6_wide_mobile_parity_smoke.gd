extends SceneTree

const State := preload("res://scripts/stages/stage6/stage6_tetriser_state.gd")
# 946679a4f1 changed shield snapshot colors to amber; the simulation RNG is unchanged.
const EXPECTED := "33aad691b31e60722631642dd696f0a69bbb1609c7391e07c054a404ec29b52d"

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var state := State.new()
	state.debug_set_rng_seed(20260916)
	state.reset()
	var context := {"current_stage": 6, "width": 760.0, "height": 750.0,
		"boss_pos": Vector2(330, 25), "boss_paddle_size": Vector2(100, 40),
		"player_pos": Vector2(302.5, 700), "player_paddle_size": Vector2(155, 50),
		"ball_pos": Vector2(380, 650), "ball_active": true, "waiting_for_serve": false}
	var snapshots: Array = []
	for tick in range(1200):
		context.boss_pos.x = 70.0 + float((tick * 7) % 600)
		context.ball_pos = Vector2(50.0 + float((tick * 11) % 660), 350.0)
		if tick == 30:
			state.debug_force_spawn_wall()
		if tick == 60:
			state.debug_force_spawn_guard(context)
		if tick == 120:
			state.debug_force_cube_solve_pending()
		if tick == 240:
			state.debug_start_crystal_shield(Vector2(380, 45), true)
		if tick == 360:
			state.reset_round()
		if tick == 500:
			state.debug_set_gauge(500)
		state.update(1.0 / 60.0, context)
		if tick % 20 == 0:
			snapshots.append(state.get_actor_draw_context())
	var digest := JSON.stringify(snapshots).sha256_text()
	print("PW9_STAGE6_MOBILE sha256=", digest, " rng=", state.get("_rng").state)
	if digest != EXPECTED or state.get("_rng").state != 5278416697942177237:
		push_error("Stage 6 mobile snapshot/RNG parity changed from the amber shield baseline")
		quit(1)
		return
	print("stage6_wide_mobile_parity_smoke: ok")
	quit(0)

extends SceneTree

const Hitstop := preload("res://scripts/core/short_hitstop_state.gd")
const Round := preload("res://scripts/core/round_flow_state.gd")
const Flow := preload("res://scripts/core/battle_frame_flow_controller.gd")
const Effects := preload("res://scripts/effects/battle_effects_update_controller.gd")
const Feedback := preload("res://scripts/effects/battle_feedback_state.gd")
const Audio := preload("res://scripts/audio/game_audio.gd")
const Impact := preload("res://scripts/effects/impact_effects.gd")
const BallEffects := preload("res://scripts/ball/ball_effects.gd")
const Viper := preload("res://scripts/characters/viper_skill_runtime.gd")
const Parity := preload("res://tests/viper_shadow_step_port_smoke.gd")
const Simulation := preload("res://scripts/network/online_match_simulation.gd")
const Session := preload("res://scripts/network/online_match_session.gd")
const Protocol := preload("res://scripts/network/online_match_protocol.gd")
const SkillState := preload("res://scripts/characters/smasher_skill_state.gd")
const TimerDriver := preload("res://scripts/core/battle_scene_skill_tooltip_driver.gd")

var failures: Array[String] = []
var ball := Vector2(380.0, 350.0)
var player := Vector2(200.0, 680.0)
var boss := Vector2(300.0, 25.0)
var redraws := 0


class RequestSpy extends Hitstop:
	var requests := 0
	func request_frames(frames: float) -> void:
		requests += 1
		super.request_frames(frames)


class AudioSpy extends Audio:
	var updates := 0
	var loop_syncs := 0
	func update(delta: float) -> void:
		updates += 1
		super.update(delta)
	func sync_dash_delay(_active: bool) -> void:
		loop_syncs += 1


class SessionSpy extends Session:
	var sent_snapshots: Array[Dictionary] = []
	func _has_remote_peer() -> bool:
		return true
	func _send_packet(kind: String, payload: Dictionary, _reliable: bool) -> void:
		if kind == Protocol.KIND_SNAPSHOT:
			sent_snapshots.append(payload)


class Registry:
	var modules: Dictionary = {}
	func get_instance(key: String) -> Object:
		return modules.get(key)
	func get_cached_instance(key: String) -> Object:
		return modules.get(key)


class Owner:
	var selected_character_type := "viper"


func _init() -> void:
	_test_request_and_overlap()
	_test_offline_gate()
	_test_resets()
	_test_skill_routes()
	_test_online()
	_test_rates()
	if failures.is_empty():
		print("short_hitstop_smoke: ok")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _expect(value: bool, message: String) -> void:
	if not value:
		failures.append(message)


func _test_request_and_overlap() -> void:
	var state := Hitstop.new()
	state.request_frames(6.0)
	state.advance(1.0)
	state.request_frames(4.0)
	_expect(state.remaining_frames == 5.0, "SWD-2 overlap uses max, never sum")
	state.request_frames(10.0)
	_expect(state.remaining_frames == 10.0, "SWD-2 longer request replaces remaining")
	state.reset()
	state.request_frames(6.0)
	for tick in range(6):
		_expect(state.is_active(), "SWD-1 frozen before tick %d" % (tick + 1))
		state.advance(1.0)
	_expect(not state.is_active(), "SWD-1 released before seventh tick")
	state.request_frames(-1.0)
	state.request_frames(NAN)
	_expect(not state.is_active(), "SWD-1 invalid requests do not freeze")
	print("[SWD-1/2] request=6 ticks=6; overlap=5,10")


func _test_offline_gate() -> void:
	var round_state := Round.new()
	round_state.begin_serve(100)
	var state: Object = round_state.get_hitstop_state()
	var flow := Flow.new()
	var effects := Effects.new()
	var feedback := Feedback.new()
	var audio := AudioSpy.new()
	var impact := Impact.new()
	var ball_effects := BallEffects.new()
	ball_effects.intensity_effect_state.particle_state.intensity_particles.append({"pos": Vector2.ZERO, "vel": Vector2.ONE, "life": 20.0, "size": 5.0})
	var viper := Viper.new()
	var skills := SkillState.new()
	var registry := Registry.new()
	var owner := Owner.new()
	var timers := TimerDriver.new()
	registry.modules = {"viper_skill_runtime": viper, "viper_skill_state": skills, "round_flow_state": round_state}
	viper.shadow_marshal_delay_frames = 18.0
	viper.shadow_step_activation_msec = 100
	viper.marshal_particles.append({"pos": Vector2.ZERO, "vel": Vector2.ONE, "life": 20.0})
	skills.trigger_cooldown("shadow_step", 100, 10.0)
	audio.paddle_sound_cooldown = 1.0
	audio.wall_sound_cooldown = 1.0
	feedback.gauge_flash_timer = 1.0
	var effect_deps := {"audio": audio, "feedback": feedback, "impact_effects": impact, "ball_effects": ball_effects, "viper_skill_runtime": viper}
	var callbacks := {
		"update_player_control": func(_delta: float) -> void: player.x += 5.0,
		"update_boss_ai": func(_delta: float) -> void: boss.x += 4.0,
		"update_ball": func(_delta: float) -> void: ball.y -= 8.0,
		"update_hitstop_effects": func(delta: float) -> void: effects.update(delta, {"ball_active": true, "short_hitstop_active": true}, effect_deps),
		"shift_hitstop_skill_timers": func(delta: float) -> void: timers.shift_hitstop_skill_timers(delta, owner, registry),
		"queue_redraw": func() -> void: redraws += 1,
	}
	var deps := {"round_state": round_state}
	state.request_frames(6.0)
	for tick in range(6):
		flow.update(1.0 / 60.0, deps, callbacks)
		_expect(ball == Vector2(380.0, 350.0) and player == Vector2(200.0, 680.0) and boss == Vector2(300.0, 25.0), "SWD-3 actual gate coordinates tick=%d" % tick)
	_expect(audio.updates == 6 and audio.loop_syncs == 6, "SWD-4 audio maintenance exactly six updates and loop syncs")
	_expect(is_equal_approx(audio.paddle_sound_cooldown, 0.9) and is_equal_approx(audio.wall_sound_cooldown, 0.9), "SWD-4 audio cooldown decrements once")
	_expect(is_equal_approx(feedback.gauge_flash_timer, 0.9), "SWD-4 feedback cooldown decrements once")
	_expect(viper.shadow_marshal_delay_frames == 18.0, "SWD-3 skill frame timer frozen")
	_expect(viper.marshal_particles[0].life == 14.0, "SWD-4 existing particle lifetime advances once")
	_expect(ball_effects.get_intensity_particles()[0].life == 14.0, "SWD-4 ball particle lifetime advances once without spawning")
	_expect(viper.shadow_step_activation_msec == 200 and skills.cooldowns.shadow_step.start_msec == 200, "SWD-3 wall-clock skill anchors shift exactly 100 ms")
	_expect(redraws == 6, "SWD-3 one redraw request per stopped physics tick")
	flow.update(1.0 / 60.0, deps, callbacks)
	_expect(ball.y == 342.0 and player.x == 205.0 and boss.x == 304.0, "SWD-3 reverse: motion resumes on tick seven")
	print("[SWD-3/4] frozen=(380,350) x6; resumed=(380,342); audio_ticks=%d cooldown=%.6f particle_life=%.1f" % [audio.updates, audio.paddle_sound_cooldown, viper.marshal_particles[0].life])


func _test_resets() -> void:
	var round_state := Round.new()
	var state: Object = round_state.get_hitstop_state()
	for method in ["start_scoreboard_wait", "prepare_serve_after_scoreboard", "reset_round_wait", "reset_game", "cancel_hitstop", "pause_serve_for_intro", "prepare_serve_after_intro"]:
		state.request_frames(6.0)
		round_state.call(method)
		_expect(not state.is_active(), "SWD-6 immediate reset: " + method)
		print("[SWD-6] %s remaining=%.1f" % [method, state.remaining_frames])


func _test_skill_routes() -> void:
	for mode in ["homing", "wave", "paddle"]:
		var runtime := Viper.new()
		var round_state := Round.new()
		var spy := RequestSpy.new()
		round_state._hitstop_state = spy
		var input := Parity.FakeInput.new()
		input.snapshot.down_pressed = true
		var deps := {"round_state": round_state, "input_reader": input, "skill_config": Parity.FakeSkillConfig.new(), "skill_state": Parity.FakeSkillState.new(), "audio": Parity.FakeAudio.new(), "runtime_perk_state": Parity.FakePerkState.new(), "ball_physics": Parity.FakeBallPhysics.new()}
		runtime.dash_origin_pos = Vector2(120.0, 680.0)
		runtime.dash_origin_valid = true
		runtime.dash_grace_frames = 36.0
		var context := {"selected_character_type": "viper", "ball_active": true, "width": 760.0, "height": 750.0, "play_left": 0.0, "play_right": 760.0, "paddle_width": 155.0, "paddle_height": 50.0, "ball_size": 28.6, "ball_pos": Vector2(472.5, 705.0) if mode == "homing" else Vector2(750.0, 100.0), "ball_vel": Vector2(0.0, -8.0), "boss_pos": Vector2(380.0, 45.0), "player_pos": Vector2(120.0, 680.0)}
		var result: Dictionary = runtime.try_activate_before_movement(1.0 / 60.0, Vector2(395.0, 680.0), 300.0, context, deps)
		_expect(bool(result.get("activated", false)), "SWD-7 activation " + mode)
		if mode == "homing":
			# SW-C 는 유도 타격을 9프레임 전개(SHADOW_STEP_WINDUP_FRAMES) 뒤로 미룬다.
			# 활성화 프레임에는 타격이 없는 것이 정상이므로 전개를 태워야 한다.
			_expect(spy.requests == 0 and not result.has("ball_vel"), "SWD-7 homing does not hit on the activation frame")
			for _frame in range(12):
				if result.has("ball_vel"):
					break
				result = runtime.try_activate_before_movement(1.0 / 60.0, Vector2(395.0, 680.0), 300.0, context, deps)
		else:
			_expect(spy.requests == 0, "SWD-7 whiff does not request " + mode)
			context.ball_pos = Vector2(472.5, 705.0)
			if mode == "wave":
				result = runtime.apply_shadow_step_ball_motion(1.0, context, context, deps)
			else:
				result = runtime.apply_shadow_step_paddle_hit(context.ball_vel, context, deps)
		_expect(result.has("ball_vel") and spy.requests == 1 and spy.remaining_frames == 6.0, "SWD-7 exactly one six-frame request: " + mode)
		runtime._apply_shadow_step_hit(Vector2.ZERO, Vector2(100, 100), 1, mode, context, context, deps)
		_expect(spy.requests == 1, "SWD-7 consumed hit never requests twice: " + mode)
		print("[SWD-7] %s requests=%d frames=%.1f" % [mode, spy.requests, spy.remaining_frames])


func _test_online() -> void:
	var host := Simulation.new()
	host.configure()
	host.reset_match()
	host.round_flow_state.begin_serve(100)
	host.ball_active = true
	host.ball_pos = Vector2(380, 350)
	host.ball_vel = Vector2(2, -8)
	var host_pos: Vector2 = host.host_paddle.position
	var client_pos: Vector2 = host.client_paddle.position
	host.round_flow_state.get_hitstop_state().request_frames(6.0)
	var packet: Dictionary = Protocol.decode_packet(Protocol.encode_packet(Protocol.KIND_SNAPSHOT, 1, host.build_snapshot(1, "rally", 0)))
	_expect(packet.payload.hitstop_frames == 6.0, "SWD-online serialized authoritative stop")
	var client := Simulation.new()
	client.configure()
	client.reset_match()
	client.apply_authoritative_snapshot(packet.payload)
	for tick in range(6):
		host.step(1.0 / 60.0, {"move_dir": 1}, {"move_dir": -1}, "rally")
		client.step_predicted_client(1.0 / 60.0, {"move_dir": -1})
		_expect(host.ball_pos == Vector2(380, 350) and host.host_paddle.position == host_pos and host.client_paddle.position == client_pos, "SWD-online host ball/paddles frozen tick=%d" % tick)
		_expect(client.client_paddle.position == client_pos, "SWD-online prediction frozen tick=%d" % tick)
	host.step(1.0 / 60.0, {"move_dir": 1}, {"move_dir": -1}, "rally")
	client.step_predicted_client(1.0 / 60.0, {"move_dir": -1})
	_expect(host.ball_pos != Vector2(380, 350) and client.client_paddle.position != client_pos, "SWD-online reverse movement resumes")
	print("[SWD-online] host/prediction frozen x6; wire roundtrip=6; tick7 resumed")
	var session := SessionSpy.new()
	session._simulation = host
	session.role = "host"
	session.match_phase = "rally"
	session.snapshot_hz = 1
	host.round_flow_state.get_hitstop_state().request_frames(6.0)
	for _tick in range(6):
		session._process_host_tick(1.0 / 60.0, {})
	_expect(session.sent_snapshots.size() == 6, "SWD-online stop/release bypass low snapshot cadence")
	if session.sent_snapshots.size() == 6:
		_expect(session.sent_snapshots[0].hitstop_frames == 5.0 and session.sent_snapshots[5].hitstop_frames == 0.0, "SWD-online first stop and release transmitted")
		var remote := Session.new()
		remote._simulation = client
		remote.role = "client"
		remote.match_phase = "rally"
		remote._client_input_history.append({"tick": 2, "move_dir": -1})
		remote._receive_snapshot(session.sent_snapshots[0])
		var frozen_x: float = session.sent_snapshots[0].p_client.paddle_x
		_expect(client.client_paddle.position.x == frozen_x, "SWD-online snapshot replay respects stop")
		remote._previous_snapshot["ball_pos"] = {"x": 1.0, "y": 1.0}
		_expect(remote._build_interpolated_world_state().ball_pos == session.sent_snapshots[0].ball_pos, "SWD-online stopped rendering does not interpolate")
		remote.stop()
		_expect(not client.round_flow_state.get_hitstop_state().is_active(), "SWD-online session cancel clears stop immediately")
	print("[SWD-online-session] snapshot_hz=1 stop/release packets=%d; replay/render/cancel checked" % session.sent_snapshots.size())


func _test_rates() -> void:
	for hz in [60, 72, 144]:
		var state := Hitstop.new()
		state.request_frames(6.0)
		var ticks := 0
		while state.is_active() and ticks < 100:
			state.advance(60.0 / hz)
			ticks += 1
		var elapsed: float = float(ticks) / hz
		_expect(elapsed >= 0.1 - 0.000001 and elapsed < 0.1 + 1.0 / hz + 0.000001, "SWD-5 rate-independent time hz=%d elapsed=%.6f" % [hz, elapsed])
		print("[SWD-5] simulated_hz=%d ticks=%d seconds=%.6f" % [hz, ticks, elapsed])

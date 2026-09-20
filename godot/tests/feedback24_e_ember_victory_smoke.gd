extends SceneTree

const Scoreboard := preload("res://scripts/hud/scoreboard_state.gd")
const Score := preload("res://scripts/core/match_score_state.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const FxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const VictoryFx := preload("res://scripts/hud/ember_victory_fx_host.gd")
const PetalTime := preload("res://scripts/hud/victory_azalea_timeline.gd")
const ProcessDriver := preload("res://scripts/core/battle_scene_scoreboard_update_driver.gd")
const PhysicsDriver := preload("res://scripts/core/battle_frame_flow_controller.gd")
const MatchDriver := preload("res://scripts/core/battle_scene_match_flow_driver.gd")
var failures: Array[String] = []
var assertions := 0


class Registry:
	extends RefCounted
	var instances: Dictionary = {}
	func get_instance(key: String) -> Variant:
		return instances.get(key)
	func get_cached_instance(key: String) -> Variant:
		return instances.get(key)


class Economy:
	extends RefCounted
	var calls := 0
	var amount := 7
	func apply_victory_margin_reward(_player: int, _boss: int) -> Dictionary:
		calls += 1
		return {"accepted": true, "applied": calls == 1, "amount": amount,
			"record": {"boss_ember_total": amount}, "balances": {"muhon": 27}}


class Driver:
	extends "res://scripts/core/battle_scene_match_flow_driver.gd"
	var finishes := 0
	func _finish_victory_margin_transform(_registry: Object, _callback: Callable, _owner: Object) -> void:
		finishes += 1


class Recorder:
	extends RefCounted
	func get_selected_victory_clips() -> Array[Dictionary]:
		return [{"kind": "state", "duration_sec": 1.0, "goal_t_sec": 0.7}]


class Playback:
	extends RefCounted
	var starts := 0
	func start(_owner: Object, _registry: Object, _clips: Array[Dictionary], _finish: Callable) -> bool:
		starts += 1
		return true


func _init() -> void:
	call_deferred("run")


func run() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	Pieces.prewarm()
	await verify_transform(false, 7)
	await verify_transform(true, 9)
	for count in [1, 7, 16]:
		await verify_replay_order(count)
	await verify_cancellation()
	verify_classic()
	Flags.debug_clear_vertical_slice_override()
	for failure in failures:
		print("FAIL: ", failure)
	print("feedback24_e_ember_victory_smoke: PASS=%d FAIL=%d" % [assertions - failures.size(), failures.size()])
	if failures.is_empty():
		print("feedback24_e_ember_victory_smoke: ok")
	quit(0 if failures.is_empty() else 1)


func prepare(count: int) -> Dictionary:
	var state := Scoreboard.new()
	state.prewarm_ember_victory_fx(count)
	var score := Score.new()
	score.configure_ember_goal(7, count)
	state.start(count, 3, true, "player", count)
	state.sync_score_rules(score)
	expect(state.update_scoreboard(4.0) == Scoreboard.UPDATE_RESET_GAME, "final scoreboard releases into handoff")
	expect(state.is_final_victory_handoff_pending(), "final handoff retained")
	var canvas := Node2D.new()
	root.add_child(canvas)
	state.prewarm_ember_victory_fx(count, canvas)
	state.sync_ember_victory_fx(canvas, Vector2(100, 90), Vector2(760, 750))
	var economy := Economy.new()
	economy.amount = count
	var registry := Registry.new()
	registry.instances = {"scoreboard_state": state, "tower_ascent_flow_owner": economy}
	return {"state": state, "canvas": canvas, "registry": registry, "economy": economy}


func verify_transform(skip: bool, count: int) -> void:
	var fixture := prepare(count)
	await process_frame
	var state: Object = fixture.state
	var driver := Driver.new()
	seed(240911)
	var expected_random := randf()
	seed(240911)
	expect(driver._try_start_victory_margin_transform(fixture.registry, null, Callable()), "production dispatcher starts ember transform")
	expect(randf() == expected_random, "presentation never advances global gameplay RNG")
	expect(state.is_ember_victory_transform_active(), "ember timeline active")
	expect(not state.is_final_victory_handoff_pending(), "handoff consumed once")
	expect(state.get_ember_victory_fx_host().spawned_count == count, "exact record.boss_ember_total flames spawned")
	var visible_flames := 0
	for child: Node in state.get_ember_victory_fx_host().get_children():
		if child is Sprite2D and str(child.name).begins_with("RecoveredEmber") and child.visible:
			visible_flames += 1
	expect(visible_flames == 0, "extraction waits for its first stagger")
	expect(state.get_ember_victory_display_amount(27) == 27 - count, "paid balance display delayed")
	expect(not driver._try_start_victory_margin_transform(fixture.registry, null, Callable()), "duplicate dispatch rejected")
	expect(fixture.economy.calls == 1, "duplicate dispatch does not settle again")
	if skip:
		var event := InputEventKey.new()
		event.pressed = true
		event.keycode = KEY_SPACE
		expect(state.handle_victory_margin_input(event), "skip consumed")
		expect(state.get_ember_victory_display_amount(27) == 27, "skip immediately settles display")
		state.update_victory_margin_transform(VictoryFx.FINISH_HOLD + 0.001)
		expect(driver.finishes == 0 and state.is_victory_petal_exit_active(), "skip glow starts petal exit before finish")
	else:
		var first_arrival := VictoryFx.hud_arrival_time(count, 0)
		state.update_victory_margin_transform(first_arrival - 0.001)
		expect(driver.finishes == 0, "reward flow waits during flight")
		expect(state.get_ember_victory_display_amount(27) == 27 - count, "flight still shows previous balance")
		state.update_victory_margin_transform(0.002)
		expect(state.get_ember_victory_display_amount(27) == 27 - count + 1, "first arrival reveals one reward")
		expect(driver.finishes == 0, "pop precedes reward handoff")
		state.update_victory_margin_transform(VictoryFx.total_duration(count) - first_arrival - 0.002)
		expect(driver.finishes == 0, "last arrival glow precedes finish")
		state.update_victory_margin_transform(0.002)
		expect(driver.finishes == 0 and state.is_victory_petal_exit_active(), "count-dependent reward completion starts petal exit")
	state.update_victory_margin_transform(PetalTime.EXIT_DURATION - 0.01)
	expect(driver.finishes == 0, "continuation waits for the last petal")
	var exit_press := InputEventKey.new()
	exit_press.pressed = true
	exit_press.keycode = KEY_SPACE
	var petal_clock: float = state.get_victory_petal_timer()
	expect(state.handle_victory_margin_input(exit_press), "exit consumes skip presses")
	expect(is_equal_approx(state.get_victory_petal_timer(), petal_clock), "skip cannot rewind or bypass petal exit")
	state.update_victory_margin_transform(0.02)
	expect(driver.finishes == 1, "petal exit emits one finish")
	state.update_victory_margin_transform(10.0)
	expect(driver.finishes == 1, "finish remains exactly once")
	expect(state.get_ember_victory_display_amount(27) == 27, "final balance visible")
	expect(not state.get_ember_victory_fx_host().visible, "finish retires retained FX")
	state.reset()
	fixture.canvas.free()


func verify_cancellation() -> void:
	var fixture := prepare(7)
	await process_frame
	var state: Object = fixture.state
	var driver := Driver.new()
	driver._try_start_victory_margin_transform(fixture.registry, null, Callable())
	state.update_victory_margin_transform(0.8)
	var host: Node2D = state.get_ember_victory_fx_host()
	expect(FxRegistry.has_registered_target(host, fixture.canvas), "screen host registered for shared battle cleanup")
	FxRegistry.tear_down_from_canvas(fixture.canvas, false)
	expect(not host.visible, "shared score/serve/cancel cleanup hides host")
	state.reset()
	state.update_victory_margin_transform(5)
	expect(driver.finishes == 0, "cancel/reset drops stale reward callback")
	state.start(7, 3, true, "player")
	state.update_scoreboard(4.0)
	state.start_victory_margin_transform(null, 4, func() -> void: driver.finishes += 1)
	state.update_victory_margin_transform(Scoreboard.VICTORY_MARGIN_TOTAL_DURATION)
	expect(state.is_victory_petal_exit_active(), "classic reward also enters petal exit")
	state.reset()
	state.update_victory_margin_transform(10.0)
	state.finish_ember_victory_on_physics()
	expect(driver.finishes == 0 and not state.is_victory_petal_exit_active(), "reset during exit drops continuation and petals")
	state.start(1, 0, false, "player")
	expect(is_zero_approx(state.get_victory_petal_timer()), "new scoreboard resets local petal clock")
	fixture.canvas.free()


func verify_replay_order(count: int) -> void:
	var fixture := prepare(count)
	await process_frame
	var state: Object = fixture.state
	var playback := Playback.new()
	fixture.registry.instances["victory_highlight_recorder"] = Recorder.new()
	fixture.registry.instances["victory_highlight_playback_state"] = playback
	var driver := MatchDriver.new()
	expect(driver._try_start_victory_margin_transform(fixture.registry, fixture.canvas, Callable()), "real match driver wires reward continuation")
	var process_driver := ProcessDriver.new()
	var physics_driver := PhysicsDriver.new()
	var duration := VictoryFx.total_duration(count)
	process_driver.update_scoreboard_overlay(fixture.canvas, fixture.registry, duration - 0.01, {})
	physics_driver.update(0.2, {"scoreboard_state": state}, {})
	expect(is_equal_approx(state.get_victory_petal_timer(), PetalTime.HOLD_TIME), "flowers stay full through every count-dependent reward")
	expect(not state.is_victory_petal_exit_active() and playback.starts == 0, "reward has not released petals or replay")
	process_driver.update_scoreboard_overlay(fixture.canvas, fixture.registry, 0.02, {})
	physics_driver.update(0.2, {"scoreboard_state": state}, {})
	expect(state.is_victory_petal_exit_active() and playback.starts == 0, "reward completion starts only petal exit")
	process_driver.update_scoreboard_overlay(fixture.canvas, fixture.registry, PetalTime.EXIT_DURATION - 0.01, {})
	var before_physics: float = state.get_victory_petal_timer()
	physics_driver.update(0.2, {"scoreboard_state": state}, {})
	expect(is_equal_approx(before_physics, state.get_victory_petal_timer()), "physics never double-ticks petal exit")
	expect(playback.starts == 0, "replay waits through petal remnants")
	process_driver.update_scoreboard_overlay(fixture.canvas, fixture.registry, 0.02, {})
	expect(playback.starts == 0 and is_equal_approx(state.get_victory_petal_timer(), PetalTime.END_TIME), "process clears petals before deferred replay handoff")
	physics_driver.update(0.01, {"scoreboard_state": state}, {})
	expect(playback.starts == 1 and not state.is_active(), "real continuation starts replay only after petal exit")
	state.finish_ember_victory_on_physics()
	expect(playback.starts == 1 and fixture.economy.calls == 1, "replay and reward settlement remain exactly once")
	state.reset()
	fixture.canvas.free()


func verify_classic() -> void:
	var state := Scoreboard.new()
	state.start(7, 3, true, "player")
	state.update_scoreboard(4)
	expect(state.start_victory_margin_transform(null, 4, Callable()), "classic subtraction transform unchanged")
	expect(not state.is_ember_victory_transform_active(), "classic path does not spawn ember FX")
	expect(state.get_victory_margin_phase() == "minus_reveal", "classic minus phase retained")
	state.reset()


func expect(value: bool, label: String) -> void:
	assertions += 1
	if not value:
		failures.append(label)

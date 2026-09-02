extends SceneTree

const BallRenderer := preload("res://scripts/ball/ball_renderer.gd")
const BattleDetachedFxHostRegistry := preload(
	"res://scripts/core/battle_detached_fx_host_registry.gd"
)
const BattleDrawContext := preload("res://scripts/core/battle_draw_context.gd")
const BattlePlayfieldBallDrawer := preload(
	"res://scripts/core/battle_playfield_ball_drawer.gd"
)
const BattleSceneMatchFlowDriver := preload(
	"res://scripts/core/battle_scene_match_flow_driver.gd"
)
const EnergyBallFxHost := preload("res://scripts/ball/energy_ball_fx_host.gd")
const EnergyBallRenderer := preload("res://scripts/ball/energy_ball_renderer.gd")
const MatchScoreEventController := preload(
	"res://scripts/core/match_score_event_controller.gd"
)
const MatchScoreState := preload("res://scripts/core/match_score_state.gd")
const TowerAscentRouteServeRuntime := preload(
	"res://scripts/tower_ascent/tower_ascent_route_serve_runtime.gd"
)

var _failures: Array[String] = []


class BallCanvas:
	extends Node2D

	var current_stage := 4
	var selected_character_type := "smasher"
	var ball_active := false
	var ball_pos := Vector2(380.0, 375.0)
	var ball_vel := Vector2.ZERO
	var ball_size := 28.6


class HiddenRoundState:
	extends RefCounted

	var scoreboard_wait_calls := 0
	var player_serves := true

	func is_waiting_for_serve() -> bool:
		return false

	func set_player_serves(value: bool) -> void:
		player_serves = value

	func start_scoreboard_wait() -> void:
		scoreboard_wait_calls += 1


class FinalScoreboard:
	extends RefCounted

	var sparkle_calls := 0
	var start_args: Array = []
	var active := false
	var player_points := 0
	var boss_points := 0
	var pending_game_reset := false
	var last_scoring_side := ""

	func trigger_top_mini_sparkle() -> void:
		sparkle_calls += 1

	func start(
		player_score: int,
		boss_score: int,
		match_finished: bool,
		scoring_side: String,
		win_goal: int,
		deuce_mode: bool,
		deuce_goal: int
	) -> void:
		active = true
		player_points = player_score
		boss_points = boss_score
		pending_game_reset = match_finished
		last_scoring_side = scoring_side
		start_args = [
			player_score,
			boss_score,
			match_finished,
			scoring_side,
			win_goal,
			deuce_mode,
			deuce_goal,
		]

	func is_active() -> bool:
		return active

	func has_pending_game_reset() -> bool:
		return pending_game_reset

	func get_last_scoring_side() -> String:
		return last_scoring_side

	func get_player_points() -> int:
		return player_points

	func get_boss_points() -> int:
		return boss_points


class ResetCounter:
	extends RefCounted

	var calls := 0

	func reset_ball() -> void:
		calls += 1


class FakeTowerFlowOwner:
	extends RefCounted

	var begin_calls := 0

	func begin_vertical_slice(
		_owner: Object,
		_finish_callback: Callable,
		_context: Dictionary = {}
	) -> bool:
		begin_calls += 1
		return true


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		return _as_object(instances.get(key, null))

	func get_cached_instance(key: String) -> Object:
		return _as_object(instances.get(key, null))

	func _as_object(value: Variant) -> Object:
		if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
			return value as Object
		return null


class CountingEnergyBallFxHost:
	extends EnergyBallFxHost

	var tear_down_calls := 0

	func tear_down(free_self: bool = false) -> void:
		tear_down_calls += 1
		super.tear_down(free_self)


class CountingBallRenderer:
	extends BallRenderer

	var clear_calls := 0

	func clear() -> void:
		clear_calls += 1
		super.clear()


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await _verify_inactive_ball_draw_hides_energy_host_once()
	await _verify_final_score_path_hides_energy_host_without_reset_ball()
	await _verify_registered_map_boundary_tears_down_warmed_host_once()
	await _verify_deferred_host_registration_survives_same_frame_map_boundary()
	await _verify_direct_child_fallback_tears_down_energy_host_once()
	await _verify_route_owned_ball_hide_reaches_draw_cleanup()

	if _failures.is_empty():
		print(
			"energy_ball_fx_host_lifecycle_smoke: "
			+ "inactive=1 final=1 map_registered=1 map_deferred=1 fallback=1 route=1"
		)
		print("energy_ball_fx_host_lifecycle_smoke: ok")
		quit(0)
	else:
		for failure: String in _failures:
			push_error(failure)
		quit(1)


func _verify_inactive_ball_draw_hides_energy_host_once() -> void:
	var fixture: Dictionary = await _make_active_ball_fixture()
	var owner: BallCanvas = fixture["owner"]
	var host: CountingEnergyBallFxHost = fixture["host"]
	var ball_renderer: CountingBallRenderer = fixture["ball_renderer"]
	var registry: FakeRegistry = fixture["registry"]
	var drawer := BattlePlayfieldBallDrawer.new()

	_draw_hidden_ball_once(drawer, owner, registry)
	_draw_hidden_ball_once(drawer, owner, registry)

	_expect_host_inactive(host, "inactive production draw")
	_expect(
		ball_renderer.clear_calls == 1,
		"hidden-ball draw should clear once per inactive interval, got %d"
		% ball_renderer.clear_calls
	)
	owner.free()


func _verify_final_score_path_hides_energy_host_without_reset_ball() -> void:
	var fixture: Dictionary = await _make_active_ball_fixture()
	var owner: BallCanvas = fixture["owner"]
	var host: CountingEnergyBallFxHost = fixture["host"]
	var registry: FakeRegistry = fixture["registry"]
	var score_state := MatchScoreState.new()
	score_state.force_score(6, 0)
	var scoreboard := FinalScoreboard.new()
	var round_state := HiddenRoundState.new()
	var reset_counter := ResetCounter.new()
	owner.ball_active = true

	MatchScoreEventController.new().handle_score_event(
		"player",
		{
			"score_state": score_state,
			"scoreboard_state": scoreboard,
			"round_state": round_state,
		},
		{"reset_ball": Callable(reset_counter, "reset_ball")}
	)
	registry.instances["scoreboard_state"] = scoreboard
	BattlePlayfieldBallDrawer.new().draw_ball(
		owner,
		registry,
		BattleDrawContext.new(),
		{
			"ball_active": owner.ball_active,
			"ball_pos": owner.ball_pos,
			"ball_vel": owner.ball_vel,
			"ball_size": owner.ball_size,
			"ball_render_interpolation_enabled": false,
		},
		{
			"round_state": round_state,
			"scoreboard_state": scoreboard,
		},
		Vector2.ZERO
	)

	var score_snapshot: Dictionary = score_state.get_snapshot()
	_expect(
		int(score_snapshot.get("player_score", 0)) == MatchScoreState.WIN_GOAL,
		"final-score leg must award the production seventh player point"
	)
	_expect(
		scoreboard.start_args.size() >= 3 and bool(scoreboard.start_args[2]),
		"final-score leg must start the finished scoreboard"
	)
	_expect(
		reset_counter.calls == 0,
		"finished scoreboard path must not rely on reset_ball cleanup"
	)
	_expect(owner.ball_active, "final-score fixture must preserve the live owner ball flag")
	_expect_host_inactive(host, "final-score draw")
	owner.free()


func _verify_registered_map_boundary_tears_down_warmed_host_once() -> void:
	var owner := BallCanvas.new()
	get_root().add_child(owner)
	var nested_canvas := Node2D.new()
	nested_canvas.name = "NestedPlayfieldCanvas"
	owner.add_child(nested_canvas)
	var host := CountingEnergyBallFxHost.new()
	host.name = "EnergyBallFxHost"
	nested_canvas.add_child(host)
	await process_frame
	_activate_host(host)
	host.burst_value = 0.91
	var aura: GPUParticles2D = host.get_node("EnergyBallGpuAuraParticles")
	var warmed_aura_id := aura.get_instance_id()
	var renderer := EnergyBallRenderer.new()
	renderer.fx_host = host
	_expect(renderer._ensure_fx_host(nested_canvas), "registered map leg must reuse the warm host")
	var flow_owner := FakeTowerFlowOwner.new()
	var registry := FakeRegistry.new()
	registry.instances["tower_ascent_flow_owner"] = flow_owner

	var started := BattleSceneMatchFlowDriver.new()._try_start_tower_ascent_vertical_slice(
		registry,
		Callable(),
		owner
	)

	_expect(started and flow_owner.begin_calls == 1, "map-boundary fixture must start exactly once")
	_expect(host.tear_down_calls == 1, "registered energy host must tear down exactly once")
	_expect_host_inactive(host, "registered map boundary")
	_expect(
		is_zero_approx(host.burst_value) and is_zero_approx(host.elapsed_sec),
		"tear_down(false) must clear transient energy-ball envelope clocks"
	)
	_expect(
		is_instance_valid(aura)
		and aura.get_instance_id() == warmed_aura_id
		and aura.get_parent() == host,
		"tear_down(false) must preserve the warmed GPU aura node"
	)
	owner.free()


func _verify_deferred_host_registration_survives_same_frame_map_boundary() -> void:
	var owner := BallCanvas.new()
	get_root().add_child(owner)
	var nested_canvas := Node2D.new()
	nested_canvas.name = "DeferredPlayfieldCanvas"
	owner.add_child(nested_canvas)
	var renderer := EnergyBallRenderer.new()
	var host: Node = renderer._get_or_create_fx_host(nested_canvas)
	_expect(host != null and host.get_parent() == null, "deferred host must begin unattached")
	host.visible = true
	var flow_owner := FakeTowerFlowOwner.new()
	var registry := FakeRegistry.new()
	registry.instances["tower_ascent_flow_owner"] = flow_owner

	BattleSceneMatchFlowDriver.new()._try_start_tower_ascent_vertical_slice(
		registry,
		Callable(),
		owner
	)

	_expect(
		not host.visible,
		"same-frame map boundary must find the registered host before deferred attachment"
	)
	await process_frame
	await process_frame
	_expect(
		host.get_parent() == nested_canvas and not host.visible,
		"deferred attachment must not re-arm an energy host retired by the map boundary"
	)
	owner.free()


func _verify_direct_child_fallback_tears_down_energy_host_once() -> void:
	var owner := BallCanvas.new()
	get_root().add_child(owner)
	var host := CountingEnergyBallFxHost.new()
	host.name = "EnergyBallFxHost"
	owner.add_child(host)
	await process_frame
	_activate_host(host)

	var tear_down_count := BattleDetachedFxHostRegistry.tear_down_from_canvas(owner, false)

	_expect(tear_down_count == 1, "direct EnergyBallFxHost fallback must yield one target")
	_expect(host.tear_down_calls == 1, "direct EnergyBallFxHost fallback must tear down once")
	_expect_host_inactive(host, "direct-child fallback")
	owner.free()


func _verify_route_owned_ball_hide_reaches_draw_cleanup() -> void:
	var fixture: Dictionary = await _make_active_ball_fixture()
	var owner: BallCanvas = fixture["owner"]
	var host: CountingEnergyBallFxHost = fixture["host"]
	var registry: FakeRegistry = fixture["registry"]
	owner.ball_active = true
	owner.ball_vel = Vector2(0.0, -9.0)
	var route_runtime := TowerAscentRouteServeRuntime.new()
	route_runtime.set("_owner", owner)
	route_runtime.set("_fixture_mode", false)

	route_runtime.finish_selection()
	_draw_hidden_ball_once(BattlePlayfieldBallDrawer.new(), owner, registry)

	_expect(not owner.ball_active, "route selection finish must deactivate the owned live ball")
	_expect(owner.ball_vel == Vector2.ZERO, "route selection finish must stop the owned live ball")
	_expect_host_inactive(host, "route-owned ball draw")
	owner.free()


func _make_active_ball_fixture() -> Dictionary:
	var owner := BallCanvas.new()
	get_root().add_child(owner)
	var host := CountingEnergyBallFxHost.new()
	host.name = "EnergyBallFxHost"
	owner.add_child(host)
	await process_frame
	_activate_host(host)
	var ball_renderer := CountingBallRenderer.new()
	ball_renderer.energy_renderer.fx_host = host
	var registry := FakeRegistry.new()
	registry.instances["ball_renderer"] = ball_renderer
	return {
		"owner": owner,
		"host": host,
		"ball_renderer": ball_renderer,
		"registry": registry,
	}


func _activate_host(host: Node) -> void:
	host.sync_state(
		Vector2(380.0, 375.0),
		1.0,
		Vector2(12.0, -8.0),
		false,
		true
	)
	var aura: GPUParticles2D = host.get_node("EnergyBallGpuAuraParticles")
	_expect(host.visible, "active fixture must show EnergyBallFxHost")
	_expect(aura.emitting, "active fixture must emit EnergyBallGpuAuraParticles")


func _draw_hidden_ball_once(
	drawer: Object,
	owner: BallCanvas,
	registry: FakeRegistry
) -> void:
	drawer.draw_ball(
		owner,
		registry,
		BattleDrawContext.new(),
		{
			"ball_active": owner.ball_active,
			"ball_pos": owner.ball_pos,
			"ball_vel": owner.ball_vel,
			"ball_size": owner.ball_size,
			"ball_render_interpolation_enabled": false,
		},
		{"round_state": HiddenRoundState.new()},
		Vector2.ZERO
	)


func _expect_host_inactive(host: Node, label: String) -> void:
	var aura: GPUParticles2D = host.get_node("EnergyBallGpuAuraParticles")
	var burst: GPUParticles2D = host.get_node("EnergyBallGpuHitBurstParticles")
	_expect(not host.visible, "%s must hide EnergyBallFxHost" % label)
	_expect(not aura.emitting, "%s must stop EnergyBallGpuAuraParticles" % label)
	_expect(not burst.emitting, "%s must stop EnergyBallGpuHitBurstParticles" % label)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

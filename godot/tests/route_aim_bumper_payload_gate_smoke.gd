extends SceneTree

const Fixture := preload("res://tests/support/hud_bumper_payload_fixture.gd")
const ServeTest := preload("res://tests/tower_ascent_route_serve_smoke.gd")
const Route := preload("res://scripts/tower_ascent/tower_ascent_route_serve_runtime.gd")
const WidthFixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const Context := preload("res://scripts/ball/ball_update_context.gd")
const Controller := preload("res://scripts/ball/ball_update_controller.gd")
const PolicyTest := preload("res://tests/battle_playfield_width_policy_smoke.gd")
var _failures: Array[String] = []

class PayloadSpy extends "res://scripts/ball/hud_obstacle_payload_resolver.gd":
	var calls := 0
	func resolve(_id: String, _hitter: String, _context: Dictionary, _deps: Dictionary) -> Dictionary:
		calls += 1
		return {"applied": [], "snapshot": {}}

class PresentationSpy extends RefCounted:
	var clears := 0
	var resets := 0
	func clear() -> void: clears += 1
	func reset() -> void: resets += 1

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var f := Fixture.new()
	var phase := PolicyTest.Flow.new()
	f.registry.modules["tower_ascent_flow_owner"] = phase
	for name in ["ROUTE_AIM", "NODE_MODAL", "MAP_TRANSITION", "COMBAT"]:
		phase.phase = name
		f.refresh()
		_expect(bool(f.context.combat_phase_active) == (name == "COMBAT"), "real context phase gate " + name)
		if name == "COMBAT": continue
		f.drain()
		f.owner.set("active_item_slots", [f.item("gauge_charge")])
		for id in ["player_gauge", "player_dash", "boss_orb", "item_slot_0"]:
			for hitter in ["player", "boss"]:
				var result := f.resolve(id, hitter)
				_expect(result.applied.is_empty() and result.snapshot.is_empty(), "resolver rejects noncombat " + id)
		_expect(f.owner.get("active_item_slots").size() == 1 and f.hits.last_payload_msec.is_empty(), "no consumption or debounce")
	phase.phase = "COMBAT"
	f.refresh()
	_expect(not f.resolve("player_gauge", "boss").applied.is_empty(), "positive combat gauge payload")
	f.hits.reset()
	for hitter in ["player", "boss", ""]:
		_expect(f.resolve("item_slot_0", hitter).applied.is_empty(), "combat item face also has no payload")
	_expect(f.owner.get("active_item_slots") == [f.item("gauge_charge")] and f.hits.last_payload_msec.is_empty(), "combat slot retains inventory and no debounce")
	var spy := PayloadSpy.new()
	f.controller.motion_event_processor._hud_payload = spy
	phase.phase = "ROUTE_AIM"
	f.refresh()
	f.context.last_hit_by = "boss"
	f.launch(Vector2(227, 650), Vector2(-20, 0))
	_expect(spy.calls == 0 and f.dwell.is_active(), "event processor skips resolver call but retains physical dwell")
	_expect(f.hits.last_hit_msec.has("player_gauge"), "contact pulse retained")
	f.dwell.reset()
	phase.phase = "COMBAT"
	f.refresh()
	f.launch(Vector2(227, 650), Vector2(-20, 0))
	_expect(spy.calls == 1, "spy proves combat resolver call")
	_test_live_route()
	Fixture.dispose_all()
	if _failures.is_empty():
		print("route_aim_bumper_payload_gate_smoke: ok")
		quit(0)
	else:
		for failure in _failures: push_error(failure)
		quit(1)

func _test_live_route() -> void:
	var owner := WidthFixture.BattleOwner.new()
	root.add_child(owner)
	var registry := WidthFixture.Registry.new()
	owner.set("gameplay_modules", registry)
	owner.set("current_stage", 1)
	owner.set("playfield_width", 1334.0)
	owner.set("player_pos", Vector2(600, 700))
	owner.set("ball_size", 28.6)
	owner.set("ball_impact_boost", 1.0)
	var round_state := ServeTest.FakeRoundState.new()
	var audio := ServeTest.FakeGameAudio.new()
	var controller := Controller.new()
	var spy := PayloadSpy.new()
	controller.motion_event_processor._hud_payload = spy
	var hits := preload("res://scripts/hud/hud_obstacle_hit_state.gd").new()
	var Dwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")
	var dwell := Dwell.new()
	var presentation := PresentationSpy.new()
	var phase := PolicyTest.Flow.new()
	phase.phase = "ROUTE_AIM"
	registry.modules.merge({
		"tower_ascent_flow_owner": phase, "game_audio": audio,
		"round_flow_state": round_state, "battle_scene_ball_update_driver": ServeTest.FakeBallDriver.new(round_state),
		"ball_motion_stepper": preload("res://scripts/ball/ball_motion_stepper.gd").new(),
		"ball_physics": preload("res://scripts/ball/ball_physics.gd").new(),
		"paddle_bounce_state": preload("res://scripts/ball/paddle_bounce_state.gd").new(),
		"smasher_input_reader": ServeTest.FakeInputReader.new(),
		"player_movement_state": preload("res://scripts/characters/player_movement_state.gd").new(),
		"battle_update_context": ServeTest.FakePlayerControlContext.new(),
		"battle_scene_player_control_config_builder": ServeTest.BattleScenePlayerControlConfigBuilder.new(),
		"ball_update_context": Context.new(), "ball_update_controller": controller,
		"hud_obstacle_hit_state": hits, "hud_bumper_dwell_state": dwell,
		"ball_renderer": presentation, "hud_orb_dent_presentation": presentation,
	}, true)
	var route := Route.new()
	_expect(bool(route.begin(owner, registry).accepted), "production Node route begins")
	round_state.waiting = false
	owner.set("ball_active", true)
	owner.set("ball_pos", Vector2(227, 650))
	owner.set("ball_vel", Vector2(-20, 0))
	route._advance_live_ball(1.0 / 60.0, [], [])
	var contact: Vector2 = owner.get("ball_pos")
	_expect(dwell.is_active() and owner.get("ball_vel") == Vector2.ZERO, "actual route contact begins dwell")
	var serial := dwell.get_serial()
	for tick in range(3): route._advance_live_ball(1.0 / 60.0, [], [])
	_expect(is_equal_approx(contact.x - float(owner.get("ball_pos").x), Dwell.MAX_DEPTH_PX), "route sink reaches real max depth")
	for tick in range(5): route._advance_live_ball(1.0 / 60.0, [], [])
	_expect(not dwell.is_active() and float(owner.get("ball_vel").x) > 0.0 and is_equal_approx(owner.get("ball_vel").length(), 26.0), "frame8 releases existing +30 percent reflection")
	_expect(spy.calls == 0 and dwell.get_serial() == serial and audio.wall_hit_calls.size() == 1, "no payload call or duplicate contact during dwell")
	var context: Dictionary = route._build_route_motion_context()
	_expect(context.width == 1334.0 and context.hud_obstacles.size() > 0, "actual route motion uses full width and bumpers")
	for obstacle: Dictionary in context.hud_obstacles:
		_expect(not str(obstacle.id).begins_with("boss_card_") and not str(obstacle.id).begins_with("boss_tray_cap"), "no invisible boss rail obstacle")
	_expect(context.hud_obstacles.any(func(o: Dictionary): return o.id == "boss_orb"), "visible shared boss orb still reflects")
	# 6c878a6a92 fills the item-tray backwall at y375. Probe the real field wall
	# above that tray, and cross the former x760 boundary in a separate step.
	owner.set("ball_pos", Vector2(750, 250))
	owner.set("ball_vel", Vector2(20, 0))
	route._advance_live_ball(1.0 / 60.0, [], [])
	_expect(float(owner.get("ball_vel").x) > 0.0 and float(owner.get("ball_pos").x) > 760.0, "no obsolete wall at x760")
	owner.set("ball_pos", Vector2(1290, 250))
	route._advance_live_ball(1.0 / 60.0, [], [])
	_expect(float(owner.get("ball_vel").x) > 0.0, "clear corridor remains open before x1334")
	route._advance_live_ball(1.0 / 60.0, [], [])
	_expect(float(owner.get("ball_vel").x) < 0.0, "actual wall at x1334")
	dwell.begin("player_gauge", contact, Vector2.RIGHT, Vector2(26, 0))
	route.finish_selection()
	_expect(not dwell.is_active() and dwell.get_last_release().is_empty() and hits.last_hit_msec.is_empty(), "selection clears dwell and pulse")
	_expect(presentation.clears > 0 and presentation.resets > 0, "selection retires detached ball and dent hosts")
	route.cancel()
	owner.set("gameplay_modules", null)
	registry.modules.clear()
	owner.free()
	print("PW5_ROUTE_DWELL frames=8 depth=%d exit_speed=26 resolver_calls=%d" % [int(Dwell.MAX_DEPTH_PX), spy.calls])

func _expect(value: bool, label: String) -> void:
	if not value: _failures.append(label)

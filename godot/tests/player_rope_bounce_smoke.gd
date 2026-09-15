extends SceneTree

const Fixture := preload("res://tests/support/hud_rope_player_fixture.gd")
const Nimbus := preload("res://scripts/characters/smasher_nimbus_ride_state.gd")
const Jetpack := preload("res://scripts/characters/viper_jetpack_state.gd")
const ArmorFixture := preload("res://tests/player_knockback_immunity_smoke.gd")
const Armor := preload("res://scripts/items/mythic_item_runtime.gd")
const Immunity := preload("res://scripts/stages/common/player_knockback_immunity.gd")
const BallFixture := preload("res://tests/support/hud_obstacle_fixture.gd")
const ActorDriver := preload("res://scripts/core/battle_scene_actor_update_driver.gd")
const UpdateContext := preload("res://scripts/core/battle_update_context.gd")
const WidthFixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
var failures := 0

class WeatherSpy extends RefCounted:
	var ticks := 0
	func apply_player_motion_effects_to_result(result: Dictionary, _owner: Object, _registry: Object, _frames: float) -> void:
		ticks += 1
		result.player_pos.x += 17.0

func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		push_error(label)

func _init() -> void:
	for resistance in [0.0, 50.0, 100.0]:
		var walk := Fixture.new()
		var armor_owner := ArmorFixture.FakeOwner.new()
		var armor_registry := ArmorFixture.FakeRegistry.new()
		var armor := Armor.new()
		check(armor.equip_item("celestial_armor", armor_owner, armor_registry, {"trigger_chance_pct": 100.0, "gauge_cost": 20.0}, false), "real armor equipped")
		walk.deps["mythic_item_runtime"] = armor
		check(Immunity.try_block_player_knockback(walk.deps, {"owner": armor_owner}, "pw4_hostile_control"), "real armor blocks hostile control")
		armor.reset_round(armor_registry)
		walk.movement.set_knockback_resist_pct(resistance)
		walk.tick()
		check(is_equal_approx(walk.pos.x, walk.tangent), "walk tangency")
		check(walk.movement.rope_motion.cooldown_frames == 10.0, "10 frame contact cooldown")
		check(not walk.movement.has_status_effect(), "rope is not cleansable CC")
		var walk_start := walk.pos.x
		for tick in range(30):
			if not walk.movement.is_rope_motion_active():
				break
			walk.tick()
		check(absf(walk.pos.x - walk_start - 20.0) <= 3.0, "walk 20 px ignores resistance %s" % resistance)
		check(walk.audio.bounces == 0, "walk silent")
		var dash := Fixture.new()
		dash.deps["mythic_item_runtime"] = armor
		dash.movement.set_knockback_resist_pct(resistance)
		check(dash.dash.start(-1, false), "real dash starts")
		var tokens: Dictionary = dash.dash.get_snapshot()
		dash.tick()
		check(not dash.dash.is_active() and not dash.dash.is_recovering(), "contact cancels dash without recovery")
		check(dash.movement.rope_motion.stagger_frames == 5.0, "5f stagger starts")
		check(dash.hits.get_paddle_hit("player_gauge").get("kind", "") == "dash", "dash paddle-hit event")
		check(dash.audio.bounces == 0, "trampoline waits for stagger release")
		var ball := BallFixture.new()
		ball.deps["paddle_bounce_controller"] = preload("res://scripts/ball/paddle_bounce_controller.gd").new()
		ball.deps["paddle_bounce_state"] = preload("res://scripts/ball/paddle_bounce_state.gd").new()
		ball.context.player_pos = dash.pos
		var contact := ball.launch(Vector2(dash.pos.x + 77.5, 680), Vector2(0, 25))
		check(ball.context.ball_vel.y < 0, "stagger paddle still reflects the ball; last_substep=" + str(contact.get("event", "")))
		var dash_start := dash.pos.x
		for tick in range(5):
			dash.tick()
			check(is_equal_approx(dash.pos.x, dash_start), "stagger stationary frame %d" % tick)
		check(dash.audio.bounces == 1, "trampoline once on stagger release")
		for tick in range(50):
			if not dash.movement.is_rope_motion_active():
				break
			dash.tick()
		check(absf(dash.pos.x - dash_start - 100.0) < 3.0, "dash 100 px ignores resistance %s" % resistance)
		check(dash.audio.bounces == 1, "no repeated cue")
		check(dash.dash.get_snapshot().get("tokens", -1) == tokens.get("tokens", -2), "spent token remains spent")
		var released_x := dash.pos.x
		dash.tick()
		check(dash.pos.x < released_x, "input resumes immediately")
		print("PW4_PLAYER resistance=%s walk_px=%.4f dash_px=%.4f" % [resistance, walk.pos.x - walk_start, released_x - dash_start])
	var airborne := Fixture.new()
	var nimbus := Nimbus.new()
	nimbus.state = Nimbus.Phase.FLY
	airborne.deps["smasher_nimbus_ride_state"] = nimbus
	airborne.tick()
	check(not airborne.movement.is_rope_motion_active(), "real Nimbus FLY excluded")
	var flying := Fixture.new()
	var jetpack := Jetpack.new()
	jetpack.offset_y = -50.0
	flying.deps["viper_jetpack_state"] = jetpack
	flying.tick()
	check(not flying.movement.is_rope_motion_active(), "real jetpack airborne excluded")
	flying.movement.reset()
	check(not flying.movement.is_rope_motion_active() and flying.movement.rope_motion.cooldown_frames == 0, "rally reset")
	_check_actor_driver()
	print("player_rope_bounce_smoke: %s failures=%d" % ["ok" if failures == 0 else "FAILED", failures])
	quit(0 if failures == 0 else 1)

func _check_actor_driver() -> void:
	var fixture := Fixture.new()
	var owner := BallFixture.Owner.new()
	var registry := WidthFixture.Registry.new()
	var weather := WeatherSpy.new()
	owner.gameplay_modules = registry
	owner.set("playfield_width", 1334.0)
	owner.set("player_pos", fixture.pos)
	owner.set("player_speed", 0.0)
	registry.modules.merge({"battle_update_context": UpdateContext.new(), "smasher_player_controller": fixture.controller,
		"smasher_input_reader": fixture.input, "player_movement_state": fixture.movement,
		"smasher_dash_state": fixture.dash, "weather_event_state": weather,
		"hud_obstacle_hit_state": fixture.hits})
	fixture.dash.start(-1, false)
	var driver := ActorDriver.new()
	driver.update_player_control(owner, registry, 1.0 / 60.0)
	check(is_equal_approx(owner.get("player_pos").x, fixture.tangent), "actor driver commits rope tangent despite weather")
	for tick in range(5):
		driver.update_player_control(owner, registry, 1.0 / 60.0)
		check(is_equal_approx(owner.get("player_pos").x, fixture.tangent), "actor weather cannot displace stagger")
	check(weather.ticks == 6, "weather updates keep ticking during rope lock")

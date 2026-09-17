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
	var last_bounds := Vector2.ZERO
	# 피드백28 A5: 드라이버가 로프 가장자리 경계를 5번째 인자로 넘긴다(GRT-048 호출자 arity).
	func apply_player_motion_effects_to_result(result: Dictionary, _owner: Object, _registry: Object, _frames: float, x_bounds: Vector2 = Vector2(-INF, INF)) -> void:
		ticks += 1
		last_bounds = x_bounds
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
		check(not walk.movement.is_rope_motion_active(), "PW7 walk contact never rope_locked")
		check(walk.hits.get_paddle_hit("player_gauge").get("kind", "") == "walk", "walk paddle-hit event retained")
		var walk_start := walk.pos.x
		walk.input.direction = 0.0
		for tick in range(4):
			walk.tick()
			check(not walk.movement.is_rope_motion_active(), "PW7 walk push does not lock frame %d" % tick)
		check(absf(walk.pos.x - walk_start - 19.8) <= 2.0, "walk 19.8 px ignores resistance %s" % resistance)
		check(is_zero_approx(walk.movement.rope_motion.pending_walk_push), "walk push drains in four frames")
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
		# 피드백28 B4: 경직 중 입력이 튕김 배율을 정한다. 순수(중립) 튕김은 입력 0 으로 잰다.
		dash.input.direction = 0.0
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
		check(dash.audio.bounces == 1 and is_equal_approx(dash.audio.last_speed, 28.0), "trampoline once on stagger release at the neutral 28 px/f")
		# 실플레이 10차(2026-09-16): 경직이 풀리면 튕김 이동 중에도 입력 잠금이 없다. 순수 튕김 거리는 입력 0 으로 잰다.
		check(not dash.movement.is_rope_motion_active() and dash.movement.is_rope_bounce_travelling(), "bounce travel never locks input")
		dash.input.direction = 0.0
		for tick in range(50):
			if not dash.movement.is_rope_bounce_travelling():
				break
			dash.tick()
		check(absf(dash.pos.x - dash_start - 199.35) <= 1.0, "PW7 dash 200 px ignores resistance %s" % resistance)
		check(dash.audio.bounces == 1, "no repeated cue")
		check(dash.dash.get_snapshot().get("tokens", -1) == tokens.get("tokens", -2), "spent token remains spent")
		var released_x := dash.pos.x
		dash.input.direction = -1.0
		dash.tick()
		check(dash.pos.x < released_x, "input resumes immediately")
		# 튕김 이동 도중에도 조작이 겹친다: 같은 조건에서 입력을 유지하면 순수 튕김보다 덜 밀리고, 활주도 곧바로 시작된다.
		var held := Fixture.new()
		held.dash.reset_full(3)
		check(held.dash.start(-1, false), "held-input dash starts")
		held.tick()
		for tick in range(5):
			held.tick()
		check(not held.movement.is_rope_motion_active(), "held input: bounce travel unlocked after the 5f stagger")
		var held_start := held.pos.x
		for tick in range(3):
			held.tick()
		check(held.pos.x - held_start < 3.0 * 28.0, "held input toward the orb counters the bounce (%.1f)" % (held.pos.x - held_start))
		check(held.dash.start(1, false), "a new dash can start during the bounce travel")
		# 코덱스 리뷰 P2(2026-09-16): 새 대시가 튕김을 넘겨받는다. 잔여 튕김이 대시·후딜 동안 얼어 있다가 뒤늦게 재개되면 안 된다.
		held.input.direction = 1.0
		held.input.down = true
		held.tick()
		check(is_zero_approx(held.movement.rope_motion.velocity), "a new dash discards the leftover bounce velocity (%.3f)" % held.movement.rope_motion.velocity)
		held.input.direction = 0.0
		held.input.down = false
		var redash_ticks := 1
		while (held.dash.is_active() or held.dash.is_recovering()) and redash_ticks < 120:
			held.tick()
			redash_ticks += 1
		check(redash_ticks < 120, "re-dash and recovery finish (%d ticks)" % redash_ticks)
		var redash_end_x := held.pos.x
		held.tick()
		check(absf(held.pos.x - redash_end_x) < 0.01, "no stale bounce resumes after the re-dash ends (dx %.3f)" % (held.pos.x - redash_end_x))
		print("PW7_PLAYER resistance=%s walk_px=%.4f dash_px=%.4f" % [resistance, walk.pos.x - walk_start, released_x - dash_start])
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
	_check_walk_input_and_bounds()
	print("player_rope_bounce_smoke: %s failures=%d" % ["ok" if failures == 0 else "FAILED", failures])
	quit(0 if failures == 0 else 1)

func _check_walk_input_and_bounds() -> void:
	for side in [-1, 1]:
		var right_tangent := 1334.0 - 91.0 - sqrt(55.0 * 55.0 - 50.0 * 50.0) - 155.0
		for input_direction in [-1.0, 1.0]:
			var walk := Fixture.new()
			if side > 0:
				walk.pos.x = right_tangent - 1.0
				walk.speed = 6.0
				walk.input.direction = 1.0
			walk.tick()
			check(not walk.movement.is_rope_motion_active(), "PW7 both orb contacts unlocked")
			walk.input.direction = input_direction
			var previous_x := walk.pos.x
			walk.tick()
			check(is_equal_approx(walk.speed, 0.5 * input_direction), "PW7 next-frame direction reaches controller side=%d input=%s" % [side, input_direction])
			check(absf(walk.pos.x - previous_x - (walk.speed - side * 4.95)) < 0.001, "input translation adds to position-only recoil")
			for tick in range(35):
				walk.tick()
				check(not walk.movement.is_rope_motion_active(), "held input stays unlocked across repeated contact cooldowns")
			walk.movement.reset()
			check(is_zero_approx(walk.movement.rope_motion.pending_walk_push), "reset clears walk displacement")
		var dash := Fixture.new()
		if side > 0:
			dash.pos.x = right_tangent - 1.0
			dash.input.direction = 1.0
		check(dash.dash.start(side, false), "bounds dash starts")
		dash.tick()
		var origin := dash.pos.x
		dash.input.direction = 0.0
		for tick in range(60):
			if not dash.movement.is_rope_bounce_travelling() and not dash.movement.is_rope_motion_active(): break
			dash.tick()
			check(dash.pos.x >= dash.tangent - 0.01 and dash.pos.x <= right_tangent + 0.01, "200 px rebound stays between both orb tangents")
		check(absf(absf(dash.pos.x - origin) - 199.35) <= 1.0, "both orb rebound distances doubled")
		# Existing play-area clamp still bounds a rebound adjacent to either wall.
		dash.pos.x = 1.0 if side < 0 else 1178.0
		dash.movement.start_rope_bounce(side * 28.0, 0.86)
		dash.tick()
		check(dash.pos.x == (0.0 if side < 0 else 1179.0), "rope rebound obeys wall clamp")
	print("PW7_INPUT both_orbs=true both_directions=true repeated_contacts=true wall_clamp=true")
	for frame_scale in [0.5, 1.0, 2.0]:
		var walk := Fixture.new()
		walk.tick()
		var origin := walk.pos.x
		for tick in range(int(4.0 / frame_scale)):
			var result: Dictionary = walk.controller.update(frame_scale / 60.0, tick, walk.pos, 0.0, walk.config, {"movement_state": walk.movement, "dash_state": walk.dash})
			walk.pos = result.player_pos
		check(absf(walk.pos.x - origin - 19.8) < 0.001, "walk travel independent of frame scale")
	for boundary in ["dash", "no_ropes", "reset"]:
		var walk := Fixture.new()
		walk.tick()
		if boundary == "dash":
			walk.dash.start(1, false)
			walk.tick()
		elif boundary == "no_ropes":
			walk.config.erase("hud_ropes")
			walk.tick()
		else:
			walk.movement.reset()
		check(is_zero_approx(walk.movement.rope_motion.pending_walk_push), "no stale walk push after " + boundary)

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
	# 피드백28 A5: 풀블리드 조작 config 의 로프 가장자리 경계(player_rope_left/right)가 날씨 이동에 그대로 전달된다.
	check(is_finite(weather.last_bounds.x) and is_finite(weather.last_bounds.y) and weather.last_bounds.x > 0.0 and weather.last_bounds.y < 1334.0, "actor driver forwards the rope edge bounds to weather motion (%s)" % weather.last_bounds)

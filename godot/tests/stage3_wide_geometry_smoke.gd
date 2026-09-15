extends SceneTree

const Geometry := preload("res://scripts/stages/stage3/stage3_playfield_geometry.gd")
const Facade := preload("res://scripts/stages/stage3/stage3_boss_variant_skill_state.gd")
const Fracture := preload("res://scripts/stages/stage3/stage3_kuromi_fracture_particles.gd")
const Tail := preload("res://scripts/stages/stage3/stage3_tail_whip_state.gd")
const TailGeometry := preload("res://scripts/stages/stage3/stage3_tail_whip_geometry.gd")
const TeddyFx := preload("res://scripts/stages/stage3/stage3_teddy_skill_fx_host.gd")
const AliceFx := preload("res://scripts/stages/stage3/stage3_alice_mirror_fx_host.gd")
var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func context(width: float, variant: String) -> Dictionary:
	return {"current_stage": 3, "stage_boss_variant": variant, "width": width, "height": 750.0,
		"ball_active": true, "ball_pos": Vector2(width * 0.5, 550.0), "ball_vel": Vector2(5.0, -12.0),
		"boss_pos": Vector2(width * 0.5 - 50.0, Geometry.WidthPolicy.get_boss_lane_y(width)),
		"player_pos": Vector2(width * 0.5 - 77.5, Geometry.WidthPolicy.get_player_lane_y(width)),
		"player_paddle_size": Vector2(155.0, 50.0), "boss_paddle_size": Vector2(100.0, 50.0)}

func _run() -> void:
	for width: float in [760.0, 1334.0]:
		var ctx := context(width, "yeonmyo")
		var owner := Facade.new()
		owner.rng.seed = 918
		var random := RandomNumberGenerator.new()
		random.seed = 918
		owner.get("_tear_shower_state").tears_cooldown = 0.0
		owner.update(0.0, ctx)
		var count := random.randi_range(4, 7)
		var tears: Array = owner.get_actor_draw_context(true).stage3_falling_tears
		_expect(tears.size() == count, "production scheduler tear count")
		for tear: Dictionary in tears:
			var y := random.randf_range(-200.0, -20.0)
			var x := random.randf_range(0.0, 740.0) * (width / 760.0)
			var speed := random.randf_range(2.0, 5.0)
			_expect(is_equal_approx(tear.x, x) and tear.y == y and tear.speed == speed, "tear spawn fraction and mobile payload")
		_expect(owner.rng.state == random.state, "tear shared RNG exact")
		owner.get("_tear_shower_state").reset()
		owner.get("_curse_chest_state").curse_cooldown = 0.0
		owner.update(0.0, ctx)
		var target: Vector2 = owner.get("_curse_chest_state").curse_target
		var expected_x := random.randf_range(60.0, 700.0) * (width / 760.0)
		var lane := Geometry.WidthPolicy.get_player_lane_y(width)
		var expected_y := random.randf_range(lane, lane + 30.0)
		_expect(target.is_equal_approx(Vector2(expected_x, expected_y)), "scheduler carries width into curse activation")
		_expect(owner.rng.state == random.state, "curse shared RNG exact")
		var tail := Tail.new(random)
		tail.activate(ctx.ball_pos, 900, ctx)
		_expect(tail.tail_points == TailGeometry.build_points(0.0, ctx.ball_pos, Geometry.center(ctx), 900), "tail production geometry uses field center")
		var fracture := Fracture.new(random)
		fracture.configure_playfield(ctx)
		fracture.spawn_explosion()
		_expect(not fracture.particles.is_empty(), "fracture spawned")
		_expect(absf(float(fracture.particles[0].x) - width * 0.5) < 100.0, "fracture follows center")
		_test_teddy(width)
		_test_alice(width)
		print("PW9_STAGE3_GEOMETRY width=", width, " RNG=exact spawn=normalized sizes=fixed")
	await _test_fx()
	if _failures.is_empty():
		print("stage3_wide_geometry_smoke: ok")
	for failure in _failures:
		push_error(failure)
	quit(0 if _failures.is_empty() else 1)

func _test_teddy(width: float) -> void:
	var owner := Facade.new()
	var ctx := context(width, "teddy_bear")
	owner.update(0.0, ctx)
	var teddy: Object = owner.teddy_bear_state
	teddy.rng.seed = 901
	var random := RandomNumberGenerator.new()
	random.seed = 901
	teddy._launch_cotton_bombs(ctx)
	var count := random.randi_range(3, 5)
	_expect(teddy.cotton_bombs.size() == count, "cotton count")
	for bomb: Dictionary in teddy.cotton_bombs:
		var x := random.randf_range(40.0, 720.0) * (width / 760.0)
		var y := random.randf_range(200.0, 650.0)
		_expect(bomb.pos.is_equal_approx(Vector2(x, y)), "cotton bomb fractions")
		# Match the production payload phase sample.
		random.randf_range(0.0, TAU)
		random.randf_range(20.0, 30.0)
	_expect(teddy.rng.state == random.state, "cotton RNG exact")
	teddy.deadly_hug_timer = 3.0
	var zone := Geometry.hug_zone(width)
	teddy.latest_player_pos = Vector2(zone.end.x - 80.0, 650.0)
	_expect(teddy.is_deadly_hug_dash_blocked(), "hug includes expanded right lane")
	teddy.latest_player_pos.x = zone.end.x + 1.0
	_expect(not teddy.is_deadly_hug_dash_blocked(), "hug excludes outside lane")
	teddy.cotton_throw_projectiles = [{"pos": Vector2(width - 60.0, 400.0), "vel": Vector2.ZERO, "remaining": 1.0}]
	teddy._update_cotton_throw(0.01, ctx, {})
	_expect(teddy.cotton_throw_projectiles.size() == 1, "cotton survives right extension")
	teddy.heart_projectile = {"pos": Vector2(width - 60.0, 400.0), "vel": Vector2.ZERO, "remaining": 1.0}
	teddy._update_heart_beam(0.01, ctx, {}, {})
	_expect(not teddy.heart_projectile.is_empty(), "heart survives right extension")

func _test_alice(width: float) -> void:
	var owner := Facade.new()
	var ctx := context(width, "alice")
	owner.update(0.0, ctx)
	var alice: Object = owner.alice_state
	alice.rabbit_projectiles = [{"pos": Vector2(width - 60.0, 400.0), "vel": Vector2.ZERO, "remaining": 1.0}]
	alice._update_rabbits(0.01, ctx, {})
	_expect(alice.rabbit_projectiles.size() == 1, "rabbit survives right extension")

func _test_fx() -> void:
	var teddy := TeddyFx.new()
	root.add_child(teddy)
	teddy.prewarm_node_pipeline()
	var alice := AliceFx.new()
	root.add_child(alice)
	alice.prewarm_node_pipeline()
	for width: float in [1334.0, 760.0, 1334.0]:
		var ctx := context(width, "teddy_bear")
		ctx.merge({"game_offset": Vector2(7.0, 11.0), "render_scale": 1.44, "stage3_teddy_hug_ratio": 0.5})
		teddy.sync_effect(ctx)
		var status := teddy.get_pipeline_status()
		_expect(status.playfield_clip_size == Vector2(width, 750.0), "teddy live clip follows width transitions")
		_expect(teddy.get("_hug_zone_group").position == Geometry.hug_zone(width).get_center(), "teddy FX agrees with gameplay zone")
		ctx.stage_boss_variant = "alice"
		ctx.merge({"stage3_alice_mirror_active": true, "stage3_alice_mirror_ratio": 1.0})
		alice.sync_effect(ctx)
		var field: Sprite2D = alice.get("_field_sprite")
		_expect(field.position == Vector2(width, 750.0) * 0.5, "mirror field centered")
		_expect((field.scale * field.texture.get_size()).is_equal_approx(Vector2(width, 750.0)), "mirror shader covers complete field")
		var true_moon: Sprite2D = alice.get("_true_moon")
		var false_moon: Sprite2D = alice.get("_false_moon")
		_expect(is_equal_approx((true_moon.position.x + false_moon.position.x) * 0.5, width * 0.5), "mirror moons symmetric about current axis")
	teddy.tear_down(true)
	alice.tear_down(true)
	await process_frame

func _expect(ok: bool, message: String) -> void:
	if not ok:
		_failures.append(message)

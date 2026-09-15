extends SceneTree

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const Fixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const Config := preload("res://scripts/core/battle_scene_config.gd")
const Ball := preload("res://scripts/ball/ball_update_context.gd")
const Round := preload("res://scripts/ball/ball_round_controller.gd")
const Draw := preload("res://scripts/core/battle_draw_playfield_scene_context.gd")
const Spawn := preload("res://scripts/core/stage_ball_spawn_intro.gd")
const PlayerConfig := preload("res://scripts/core/battle_scene_player_control_config_builder.gd")
const Context := preload("res://scripts/core/battle_update_context.gd")
const Api := preload("res://scripts/core/battle_scene_api.gd")
const Applier := preload("res://scripts/core/battle_scene_actor_update_result_applier.gd")
const Perks := preload("res://scripts/characters/runtime_perk_owner_effect_sync.gd")
const Rope := preload("res://scripts/hud/hud_rope_context.gd")
const Route := preload("res://scripts/tower_ascent/tower_ascent_route_serve_runtime.gd")
var failures: Array[String] = []

func _init() -> void:
	var owner := Fixture.SelectionOwner.new()
	var registry := Fixture.Registry.new()
	var ball := Ball.new()
	for width: float in [1334.0, 760.0, 1334.0]:
		owner.set("playfield_width", width)
		owner.set("player_paddle_height", 50.0)
		var expected := 688.0 if width > 760.0 else 700.0
		check(Config.new().build_startup_context(owner).player_y == expected, "startup row")
		var reset := Round.new().reset_ball(ball.build_reset_config(owner), {}, {})
		owner.set("player_pos", reset.player_pos)
		check(reset.player_pos.y == expected, "round reset destination including 760 reverse")
		check(ball.build_update_context(owner).player_y == expected, "ball collision row")
		check(ball.build_serve_config(owner).player_y == expected, "serve row")
		check(Draw.new().build(owner, Vector2.ZERO, registry).player_y == expected, "draw and highlight source row")
		check(is_equal_approx(Spawn.new()._get_serve_target(owner).y, expected - Spawn.BALL_RENDER_RADIUS), "intro target")
		var route := Route.new()
		route.set("_owner", owner)
		route.set("_active", true)
		route.debug_serve_toward(Vector2(width * 0.5, 100))
		check(route.get("_fixture_ball_position").y == expected - 35.0, "route selection debug serve origin")
		route.cancel()
		for character in ["smasher", "viper", "commando", "blacksmith", "optimus"]:
			var config := PlayerConfig.new().build_config(owner, registry, character, Context.new())
			check(config.player_floor_y == expected, "movement / skill floor " + character)
		# Size mutation paths must retain the raised bottom, including transformation.
		owner.set("player_paddle_height", 75.0)
		Api.new()._align_player_to_current_paddle(owner, Vector2(155, 50))
		check(owner.get("player_pos").y == expected - 25.0, "API resize")
		owner.set("selected_character_type", "optimus")
		Applier.new()._apply_player_paddle_size_result(owner, {"player_paddle_height": 50.0})
		check(owner.get("player_pos").y == expected, "Optimus transform bottom")
		Perks.new().sync_owner_effects(owner, registry, {"player_paddle_size_multiplier": 1.5}, func(r: Object, key: String) -> Object: return r.get_instance(key))
		check(owner.get("player_pos").y == expected - 25.0, "perk resize anchored to raised bottom")
		owner.set("player_paddle_height", 50.0)
		owner.set("player_pos", Vector2(500, expected - 80.0))
		check(ball.build_update_context(owner).player_y == expected - 80.0, "airborne collision follows owner")
		check(Draw.new().build(owner, Vector2.ZERO, registry).player_y == expected - 80.0, "airborne draw follows owner")
	var rope_owner := Fixture.SelectionOwner.new()
	rope_owner.set("playfield_width", 1334.0)
	rope_owner.set("player_pos", Vector2(500, 688))
	var rope := Rope.new()
	var ground := {"paddle_width": 155.0, "paddle_height": 50.0}
	rope.apply(ground, rope_owner, null, false)
	rope_owner.set("player_pos", Vector2(500, 400))
	var air := {"paddle_width": 155.0, "paddle_height": 50.0}
	rope.apply(air, rope_owner, null, false)
	check(rope.build_count == 2 and ground.player_rope_right != air.player_rope_right, "rope band follows actual owner y and invalidates cache")
	check(Policy.get_player_lane_y(760.000061) == 700.0, "760 rounding stays legacy")
	for failure in failures:
		push_error(failure)
	print("stage1_wide_player_row_smoke: %s wide=688 legacy=700 transitions=3 characters=5" % ("ok" if failures.is_empty() else "FAILED"))
	quit(0 if failures.is_empty() else 1)

func check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)

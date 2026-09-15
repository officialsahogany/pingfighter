extends SceneTree

const Resolver := preload("res://scripts/characters/hud_rope_bounce_resolver.gd")
const Layout := preload("res://scripts/hud/battle_hud_obstacle_layout.gd")
var failures := 0

func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		push_error(label)

func _init() -> void:
	var layout := Layout.new()
	var ropes := layout.build_obstacles(1334.0, 750.0, {"boss_card_size": Vector2(120, 65)})
	var tangent := 147.0 + sqrt(55.0 * 55.0 - 50.0 * 50.0)
	var paddle := Rect2(tangent - 2.0, 700, 155, 50)
	var walk := Resolver.resolve(paddle, -1, false, ropes, {"previous_x": tangent + 2.0})
	check(walk.contact and walk.kind == "walk" and walk.bounce_dir == 1 and is_equal_approx(walk.push_x, 2.0), "gauge chord pushes right")
	var right_tangent := 1334.0 - 91.0 - sqrt(55.0 * 55.0 - 47.0 * 47.0)
	var dash := Resolver.resolve(Rect2(right_tangent - 154.0, 700, 155, 50), 1, true, ropes, {})
	check(dash.contact and dash.kind == "dash" and dash.bounce_dir == -1 and dash.obstacle_id == "player_dash", "right dash symmetry")
	check(not Resolver.resolve(paddle, -1, false, ropes, {"cooldown_frames": 1}).contact, "cooldown")
	check(not Resolver.resolve(paddle, -1, true, ropes, {"airborne": true}).contact, "airborne explicit exclusion")
	check(not Resolver.resolve(paddle, -1, true, layout.build_obstacles(760, 750, {}), {}).contact, "760 empty")
	for obstacle: Dictionary in ropes:
		if str(obstacle.id).begins_with("skill_orb") or obstacle.id == "item_tray":
			check(not Resolver.resolve(paddle, -1, true, [obstacle], {}).contact, "off-band " + str(obstacle.id))
	var swept := Resolver.resolve(Rect2(tangent - 120, 700, 40, 50), -1, true, ropes, {"previous_x": tangent + 10})
	check(swept.contact and swept.bounce_dir == 1 and swept.push_x > 0, "swept dash cannot tunnel")
	check(not Resolver.resolve(paddle, 1, false, ropes, {}).contact, "escape direction has no new impulse")
	print("hud_rope_bounce_resolver_smoke: %s failures=%d" % ["ok" if failures == 0 else "FAILED", failures])
	quit(0 if failures == 0 else 1)

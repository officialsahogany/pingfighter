extends SceneTree

# Small counterproofs complement the fresh-process/full-main S9 seal. These
# arrange owner fields deliberately; they are not the incident reproduction.
const Shell := preload("res://scripts/core/battle_scene_shell.gd")
const State := preload("res://scripts/core/battle_scene_state.gd")
const Route := preload("res://scripts/tower_ascent/tower_ascent_route_serve_runtime.gd")
const Stepper := preload("res://scripts/ball/ball_motion_stepper.gd")
var _checks := 0
var _failures: Array[String] = []

func _initialize() -> void:
	var owner := Shell.new()
	var route := Route.new()
	var stepper := Stepper.new()
	route.set("_owner", owner)
	route.set("_motion_stepper", stepper)
	owner.set("player_pos", Vector2(302.5, 700))
	var reverse := OS.get_environment("S9_REVERSE")
	if reverse == "radius": owner.set("ball_size", 400.0)
	var diameter: float = owner.get("ball_size")
	var radius: float = route.call("_ball_radius")
	_expect(is_equal_approx(diameter, float(State.DEFAULT_VALUES.ball_size)), "production diameter unchanged")
	var pickups: Array[Dictionary] = [
		{"id": "inside", "position": Vector2(380, 424.2), "hit_radius": 10.0},
		{"id": "outside", "position": Vector2(380, 424.4), "hit_radius": 10.0},
		{"id": "far180", "position": Vector2(380, 580), "hit_radius": 10.0},
	]
	var contacts: Array = route.call("_find_hit_pickup_ids", Vector2(370, 400), Vector2(390, 400), radius, pickups)
	_expect(contacts == ["inside"], "normal pickup radius excludes 180px contact")
	var context: Dictionary = route.call("_build_route_motion_context")
	var wall := stepper.step(Vector2(210, 300), Vector2(-20, 0), Vector2.LEFT, context)
	_expect(wall.event == "none", "x=200 is not a wall at normal diameter")
	var edge := stepper.step(Vector2(20, 300), Vector2(-20, 0), Vector2.LEFT, context)
	_expect(edge.event == "wall" and is_equal_approx(edge.ball_pos.x, 14.3), "wall is at normal ball radius")
	if reverse == "installation": context.trampolines = [{"rect": Rect2(300, 360, 160, 20)}]
	var installation := stepper.step(Vector2(380, 330), Vector2(0, 60), Vector2.DOWN, context)
	_expect(installation.event == "none", "route excludes installation collision inputs")
	var paddle := stepper.step(Vector2(380, 660), Vector2(0, 50), Vector2.DOWN, context)
	_expect(paddle.event == "player_paddle", "real player paddle collision retained")
	owner.set("ball_pos", Vector2(380, 400))
	owner.set("ball_vel", Vector2(-6.85, 0))
	owner.set("ball_impact_boost", 0.5 if reverse == "velocity" else 1.0)
	var empty: Array[Dictionary] = []
	route.call("_advance_live_ball", 1.0 / 60.0, empty, empty)
	_expect(owner.get("ball_pos").is_equal_approx(Vector2(373.15, 400)), "live route motion retains velocity/boost contract")
	_expect(owner.get("ball_vel").is_equal_approx(Vector2(-6.85, 0)), "free flight velocity unchanged")
	print("S9_GEOMETRY assertions=%d failures=%s reverse=%s contacts=%s installation=%s wall=%s" % [_checks, JSON.stringify(_failures), reverse, contacts, installation.event, wall.event])
	route.cancel()
	owner.gameplay_modules.clear_all()
	owner.free()
	if _failures.is_empty(): print("tower_route_resume_geometry_smoke: ok")
	quit(0 if _failures.is_empty() else 1)

func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)

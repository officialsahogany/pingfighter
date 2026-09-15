extends RefCounted

const WidthFixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const Context := preload("res://scripts/ball/ball_update_context.gd")
const Ball := preload("res://scripts/ball/ball_update_controller.gd")
const Hits := preload("res://scripts/hud/hud_obstacle_hit_state.gd")
const Dwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")

class Stepper extends "res://scripts/ball/ball_motion_stepper.gd":
	var last_result: Dictionary = {}
	func step(pos: Vector2, move: Vector2, vel: Vector2, context: Dictionary) -> Dictionary:
		last_result = super.step(pos, move, vel, context)
		return last_result

class Owner extends WidthFixture.SelectionOwner:
	var gameplay_modules: Object

var owner := Owner.new()
var registry := WidthFixture.Registry.new()
var builder := Context.new()
var controller := Ball.new()
var stepper := Stepper.new()
var hits := Hits.new()
var dwell := Dwell.new()
var context: Dictionary = {}
var deps: Dictionary = {}

func _init(width: float = 1334.0) -> void:
	owner.set("gameplay_modules", registry)
	owner.set("playfield_width", width)
	owner.set("ball_active", true)
	owner.set("player_pos", Vector2(width * 0.5 - 77.5, 700))
	owner.set("boss_pos", Vector2(width * 0.5 - 50, 25))
	owner.set("ball_impact_boost", 1.0)
	registry.modules["hud_obstacle_hit_state"] = hits
	registry.modules["hud_bumper_dwell_state"] = dwell
	var physics := preload("res://scripts/ball/ball_physics.gd").new()
	physics.configure_context(1, "champion")
	registry.modules["ball_physics"] = physics
	registry.modules["ball_motion_stepper"] = stepper
	registry.modules["wall_bounce_controller"] = preload("res://scripts/ball/wall_bounce_controller.gd").new()
	context = builder.build_update_context(owner)
	deps = builder.build_update_deps(registry, context)

func launch(pos: Vector2, velocity: Vector2) -> Dictionary:
	context.ball_pos = pos
	context.ball_vel = velocity
	context.ball_impact_boost = 1.0
	return tick()

func tick() -> Dictionary:
	var result := controller.update(1.0 / 60.0, context, deps)
	context.merge(result.get("snapshot", {}), true)
	return stepper.last_result

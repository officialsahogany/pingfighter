extends RefCounted

# Probe-only decorator installed once in the existing registry cache. The
# production update driver's unchanged flow_update timer surrounds this call.
const FLOW_PATH := "res://scripts/core/battle_frame_flow_controller.gd"

var original: Object
var owner: Object
var arm := ""
var spin_iterations := 0
var spin_sink := 17
var update_calls := 0
var input_changes := 0
var _direction := 0


func install(scene: Object, registry: Object, selected_arm: String, iterations: int) -> bool:
	if selected_arm != "A" and selected_arm != "B":
		return false
	if iterations < 0 or (selected_arm == "A" and iterations != 0):
		return false
	original = registry.get_cached_instance("battle_frame_flow_controller")
	if original == null or not original.has_method("update"):
		return false
	owner = scene
	arm = selected_arm
	spin_iterations = iterations
	registry.cache.instance_cache[FLOW_PATH] = self
	return registry.get_cached_instance("battle_frame_flow_controller") == self


func update(delta: float, deps: Dictionary, callbacks: Dictionary) -> void:
	if arm == "A":
		_drive_player()
	original.update(delta, deps, callbacks)
	# A fixed integer workload, not a sleep, fake duration or target-time clamp.
	# Calibration is separate; this never adapts to measured frame duration.
	var remaining := spin_iterations
	while remaining > 0:
		spin_sink = (spin_sink * 1664525 + 1013904223) & 0x7fffffff
		remaining -= 1
	update_calls += 1


func _drive_player() -> void:
	var ball: Vector2 = owner.get("ball_pos")
	var velocity: Vector2 = owner.get("ball_vel")
	var player: Vector2 = owner.get("player_pos")
	var paddle_width: float = owner.get("player_paddle_width")
	var target_x := ball.x
	if velocity.y > 0.01:
		var travel := maxf(0.0, player.y - ball.y) / velocity.y
		# Reflect a predicted intersection in the full 760-wide Godot field.
		# This sets ordinary left/right input only; it never moves a paddle/ball,
		# grants gauge, changes cooldowns, calls a boss cast or creates an effect.
		var reflected := fposmod(ball.x + velocity.x * travel, 1520.0)
		target_x = reflected if reflected <= 760.0 else 1520.0 - reflected
	var error := target_x - (player.x + paddle_width * 0.5)
	var next_direction := -1 if error < -8.0 else (1 if error > 8.0 else 0)
	if next_direction == _direction:
		return
	_direction = next_direction
	input_changes += 1
	Input.action_release("ui_left")
	Input.action_release("ui_right")
	if _direction < 0:
		Input.action_press("ui_left")
	elif _direction > 0:
		Input.action_press("ui_right")


func retire(registry: Object) -> void:
	Input.action_release("ui_left")
	Input.action_release("ui_right")
	_direction = 0
	if registry != null and registry.get_cached_instance("battle_frame_flow_controller") == self:
		registry.cache.instance_cache[FLOW_PATH] = original


func receipt() -> Dictionary:
	return {"arm": arm, "spin_iterations": spin_iterations, "spin_sink": spin_sink,
		"update_calls": update_calls, "input_changes": input_changes,
		"production_flow_delegated": original != null,
		"gameplay_rule_overrides": 0, "adaptive_cpu_workload": false}

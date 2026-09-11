extends SceneTree

const Player := preload("res://scripts/characters/viper_player_controller.gd")
const Jetpack := preload("res://scripts/characters/viper_jetpack_state.gd")
const Skill := preload("res://scripts/characters/viper_skill_runtime.gd")
const SkillConfig := preload("res://scripts/characters/viper_skill_config.gd")
const Movement := preload("res://scripts/characters/player_movement_state.gd")
const Ball := preload("res://scripts/ball/ball_update_controller.gd")
const Perks := preload("res://scripts/characters/runtime_perk_state.gd")

class InputState:
	var state: Dictionary = {}
	func get_snapshot() -> Dictionary:
		return state

class Samples:
	var values: Dictionary = {}
	func begin_sample() -> int:
		return Time.get_ticks_usec()
	func finish_sample(label: String, started: int) -> void:
		var row: Array = values.get(label, [0, 0])
		row[0] += Time.get_ticks_usec() - started
		row[1] += 1
		values[label] = row
	func report() -> void:
		for label: String in values:
			print("M7_PROFILE ", label, " avg_us=", float(values[label][0]) / values[label][1], " n=", values[label][1])

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	for phase: String in ["ground", "thrust_glide"]:
		var input := InputState.new()
		var logger := Samples.new()
		var player := Player.new()
		var jetpack := Jetpack.new()
		var skill := Skill.new()
		var ball := Ball.new()
		var deps := {"input_reader": input, "movement_state": Movement.new(), "viper_skill_runtime": skill, "viper_jetpack_state": jetpack, "viper_skill_config": SkillConfig.new(), "runtime_perk_state": Perks.new(), "perf_logger": logger}
		var config := {"selected_character_type": "viper", "ball_active": true, "ball_pos": Vector2(380, 300), "ball_vel": Vector2(0, 4), "paddle_width": 155.0, "paddle_height": 50.0, "player_floor_y": 700.0, "play_left": 0.0, "play_right": 760.0, "special_gauge": 500.0, "viper_jetpack_hover_sheet_fx": true}
		var pos := Vector2(302.5, 700.0)
		for tick in range(2200):
			input.state = {"jetpack_pressed": phase == "thrust_glide" and tick % 240 < 100}
			var started := Time.get_ticks_usec()
			var result: Dictionary = player.update(1.0 / 72.0, tick, pos, 0.0, config, deps)
			logger.finish_sample("physics.player_control.controller", started)
			pos = result.get("player_pos", pos)
			config["player_pos"] = pos
			started = Time.get_ticks_usec()
			ball.update(1.0 / 72.0, config, deps)
			logger.finish_sample("physics.ball.controller", started)
			if tick == 199:
				logger.values.clear()
		print("M7_PHASE ", phase, " diagnostic_only=true")
		logger.report()
	print("stutter_m7_viper_profile: ok")
	quit(0)

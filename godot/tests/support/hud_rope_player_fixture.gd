extends RefCounted

const Movement := preload("res://scripts/characters/player_movement_state.gd")
const Dash := preload("res://scripts/characters/smasher_dash_state.gd")
const Controller := preload("res://scripts/characters/smasher_player_controller.gd")
const Layout := preload("res://scripts/hud/battle_hud_obstacle_layout.gd")
const Hits := preload("res://scripts/hud/hud_obstacle_hit_state.gd")

class InputReader extends RefCounted:
	var direction := -1.0
	var down := false
	func get_snapshot() -> Dictionary:
		return {"direction": direction, "left_pressed": direction < 0, "right_pressed": direction > 0, "down_pressed": down}

class AudioSpy extends RefCounted:
	var bounces := 0
	var expected_speed := 14.0
	# 피드백28 B4: 반대키/진행키에 따라 튕김 속도가 달라진다. 단언 대신 기록하고 씰이 대조한다.
	var last_speed := 0.0
	func play_trampoline_bounce(speed: float) -> void:
		last_speed = speed
		bounces += 1

var movement := Movement.new()
var dash := Dash.new()
var controller := Controller.new()
var input := InputReader.new()
var hits := Hits.new()
var audio := AudioSpy.new()
var tangent := 147.0 + sqrt(55.0 * 55.0 - 50.0 * 50.0)
var pos := Vector2(tangent + 1.0, 700)
var speed := -6.0
var frame := 0
var config := {"play_left": 0.0, "play_right": 1334.0, "width": 1334.0, "paddle_width": 155.0, "paddle_height": 50.0, "special_gauge": 0.0}
var deps: Dictionary

func _init() -> void:
	audio.expected_speed = 28.0
	config["hud_ropes"] = Layout.new().build_obstacles(1334, 750, {})
	config["hud_obstacle_hit_state"] = hits
	config["rope_audio"] = audio
	deps = {"movement_state": movement, "dash_state": dash, "input_reader": input}

func tick() -> void:
	var result := controller.update(1.0 / 60.0, frame, pos, speed, config, deps)
	pos = result.player_pos
	speed = float(result.player_speed)
	frame = int(result.frame_counter)

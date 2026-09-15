extends RefCounted

const WidthFixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const Builder := preload("res://scripts/core/battle_scene_player_control_config_builder.gd")
const Update := preload("res://scripts/core/battle_update_context.gd")
const Characters := preload("res://scripts/characters/player_character_runtime.gd")
const Movement := preload("res://scripts/characters/player_movement_state.gd")
const Dash := preload("res://scripts/characters/smasher_dash_state.gd")
const Controllers := {
	"smasher": preload("res://scripts/characters/smasher_player_controller.gd"),
	"viper": preload("res://scripts/characters/viper_player_controller.gd"),
	"soldier": preload("res://scripts/characters/commando_player_controller.gd"),
	"blacksmith": preload("res://scripts/characters/blacksmith_player_controller.gd"),
	"optimus": preload("res://scripts/characters/optimus_player_controller.gd"),
}

class InputReader extends RefCounted:
	var direction := 1.0
	var down := false
	func get_snapshot() -> Dictionary:
		return {"direction": direction, "left_pressed": direction < 0, "right_pressed": direction > 0, "down_pressed": down}

var owner := WidthFixture.SelectionOwner.new()
var registry := WidthFixture.Registry.new()
var movement := Movement.new()
var dash := Dash.new()
var input := InputReader.new()
var controller: Object
var config: Dictionary
var deps: Dictionary
var pos: Vector2
var speed := 0.0
var frame := 0

func _init(character: String = "smasher", width: float = 760.0, direction: float = 1.0, perk: Object = null) -> void:
	owner.set("playfield_width", width)
	owner.set("selected_character_type", character)
	config = Builder.new().build_config(owner, registry, character, Update.new())
	controller = Controllers[character].new()
	input.direction = direction
	pos = Vector2((width - float(config.paddle_width)) * 0.5, 700.0)
	deps = {"movement_state": movement, "dash_state": dash, "input_reader": input, "dash_input_reader": input, "runtime_perk_state": perk}

func tick() -> void:
	var result: Dictionary = controller.update(1.0 / 60.0, frame, pos, speed, config, deps)
	pos = result.get("player_pos", pos)
	speed = float(result.get("player_speed", speed))
	frame += 1

func travel() -> float:
	var origin := pos.x
	input.down = true
	tick()
	input.down = false
	for tick_index in range(60):
		if not dash.is_active():
			break
		tick()
	return absf(pos.x - origin)

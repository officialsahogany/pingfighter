extends SceneTree

# 풍운천선무는 커맨드가 정한 한 방향으로 발동창 끝까지 진행한다.
# 반격 타격이 성립한 뒤에도 반대 방향 입력으로 자유 조향할 수 없어야 한다.
# 상태 getter만 보지 않고 SmasherPlayerController -> PlayerMovementState 실전 이동
# 경로를 30프레임 관통해 실제 변위 부호를 봉인한다.

const PlayerMovementState := preload("res://scripts/characters/player_movement_state.gd")
const SmasherPlayerController := preload("res://scripts/characters/smasher_player_controller.gd")
const SmasherWheelState := preload("res://scripts/characters/smasher_wheel_state.gd")

var _failed := false


class FakeInputReader:
	var snapshot: Dictionary = {}

	func get_snapshot() -> Dictionary:
		return snapshot


class FakeSkillConfig:
	func is_skill_equipped(skill_name: String) -> bool:
		return skill_name == "smasher_wheel"

	func get_skill_cost(skill_name: String) -> float:
		return 240.0 if skill_name == "smasher_wheel" else 0.0

	func get_cooldown_seconds(skill_name: String) -> float:
		return 25.0 if skill_name == "smasher_wheel" else 0.0


class FakeSkillState:
	func get_configured_cooldown_remaining(
		_skill_name: String,
		_current_msec: int,
		_skill_config: Object
	) -> float:
		return 0.0

	func trigger_configured_cooldown(
		_skill_name: String,
		_current_msec: int,
		_skill_config: Object
	) -> void:
		pass


func _init() -> void:
	_test_right_command_stays_right_after_hit()
	_test_left_command_stays_left_after_hit()
	if _failed:
		quit(1)
		return
	print("smasher_wheel_direction_lock_smoke: ok")
	quit(0)


func _test_right_command_stays_right_after_hit() -> void:
	var harness: Dictionary = _activate_wheel([
		{"left_pressed": true, "direction": -1.0},
		{"up_pressed": true, "direction": 0.0},
		{"right_pressed": true, "direction": 1.0},
	])
	var wheel_state: Object = harness["wheel_state"]
	_consume_hit(wheel_state)
	var start_x: float = Vector2(harness["player_pos"]).x
	var result: Dictionary = _drive_opposite_input(harness, -1.0, 30)
	var travel: float = Vector2(result["player_pos"]).x - start_x
	_expect(
		travel > 100.0,
		"A-W-D 발동은 타격 후 반대 입력을 유지해도 오른쪽으로 계속 진행해야 한다 (실측 %.1fpx)" % travel
	)


func _test_left_command_stays_left_after_hit() -> void:
	var harness: Dictionary = _activate_wheel([
		{"right_pressed": true, "direction": 1.0},
		{"up_pressed": true, "direction": 0.0},
		{"left_pressed": true, "direction": -1.0},
	])
	var wheel_state: Object = harness["wheel_state"]
	_consume_hit(wheel_state)
	var start_x: float = Vector2(harness["player_pos"]).x
	var result: Dictionary = _drive_opposite_input(harness, 1.0, 30)
	var travel: float = Vector2(result["player_pos"]).x - start_x
	_expect(
		travel < -100.0,
		"D-W-A 발동은 타격 후 반대 입력을 유지해도 왼쪽으로 계속 진행해야 한다 (실측 %.1fpx)" % travel
	)


func _activate_wheel(command_frames: Array[Dictionary]) -> Dictionary:
	var controller: Object = SmasherPlayerController.new()
	var wheel_state: Object = SmasherWheelState.new()
	var input_reader := FakeInputReader.new()
	var config := {
		"ball_active": true,
		"special_gauge": 250.0,
		"player_skill_input_locked": false,
		"horizontal_input_locked": false,
		"play_left": 0.0,
		"play_right": 760.0,
		"paddle_width": 155.0,
		"paddle_height": 50.0,
		"paddle_max_speed": 6.0,
		"paddle_accel": 0.5,
		"paddle_decel": 0.5,
		"paddle_turn_decel": 1.0,
	}
	var deps := {
		"input_reader": input_reader,
		"movement_state": PlayerMovementState.new(),
		"skill_config": FakeSkillConfig.new(),
		"skill_state": FakeSkillState.new(),
		"smasher_wheel_state": wheel_state,
	}
	var player_pos := Vector2(300.0, 700.0)
	var player_speed := 0.0
	var frame_counter := 0
	var result: Dictionary = {}
	for snapshot: Dictionary in command_frames:
		input_reader.snapshot = snapshot
		result = controller.update(
			1.0 / 60.0,
			frame_counter,
			player_pos,
			player_speed,
			config,
			deps
		)
		frame_counter = int(result.get("frame_counter", frame_counter + 1))
		player_pos = Vector2(result.get("player_pos", player_pos))
		player_speed = float(result.get("player_speed", player_speed))
		config["special_gauge"] = float(result.get("special_gauge", config["special_gauge"]))
	_expect(bool(wheel_state.is_active()), "전제: 풍운천선무 커맨드가 발동해야 한다")
	return {
		"controller": controller,
		"wheel_state": wheel_state,
		"input_reader": input_reader,
		"config": config,
		"deps": deps,
		"player_pos": player_pos,
		"player_speed": player_speed,
		"frame_counter": frame_counter,
	}


func _drive_opposite_input(harness: Dictionary, input_direction: float, frames: int) -> Dictionary:
	var controller: Object = harness["controller"]
	var input_reader: Object = harness["input_reader"]
	var config: Dictionary = harness["config"]
	var deps: Dictionary = harness["deps"]
	var player_pos: Vector2 = harness["player_pos"]
	var player_speed: float = float(harness["player_speed"])
	var frame_counter: int = int(harness["frame_counter"])
	var result: Dictionary = {}
	for _frame in frames:
		input_reader.snapshot = {
			"left_pressed": input_direction < 0.0,
			"right_pressed": input_direction > 0.0,
			"direction": input_direction,
		}
		result = controller.update(
			1.0 / 60.0,
			frame_counter,
			player_pos,
			player_speed,
			config,
			deps
		)
		frame_counter = int(result.get("frame_counter", frame_counter + 1))
		player_pos = Vector2(result.get("player_pos", player_pos))
		player_speed = float(result.get("player_speed", player_speed))
		config["special_gauge"] = float(result.get("special_gauge", config["special_gauge"]))
	return {
		"player_pos": player_pos,
		"player_speed": player_speed,
	}


func _consume_hit(wheel_state: Object) -> void:
	var hit: Dictionary = wheel_state.consume_ball_hit(
		Vector2(350.0, 690.0),
		Vector2(6.0, 9.0),
		{"player_y": 700.0, "ball_size": 28.6, "base_ball_speed": 9.0},
		{}
	)
	_expect(bool(hit.get("smasher_wheel_hit", false)), "전제: 풍운천선무 반격 타격이 성립해야 한다")


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)

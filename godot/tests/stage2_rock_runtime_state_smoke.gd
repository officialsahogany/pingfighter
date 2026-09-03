extends SceneTree

const Stage2PillarBackground := preload("res://scripts/stages/stage2/stage2_pillar_background.gd")
const Stage2RockRuntimeState := preload("res://scripts/stages/stage2/stage2_rock_runtime_state.gd")

var _failures: Array[String] = []


func _init() -> void:
	_verify_visual_timer_update()
	_verify_water_target_helpers()
	_verify_retained_collection_lifecycle()
	_verify_background_delegates_rock_runtime_state()

	if _failures.is_empty():
		print("stage2_rock_runtime_state_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_visual_timer_update() -> void:
	var rock := {
		"flash": 0.3,
		"water_target_flash": 0.2,
		"phase": 1.0,
	}
	Stage2RockRuntimeState.update_visual_timers(rock, 0.1)
	_expect(is_equal_approx(float(rock.get("flash", 0.0)), 0.2), "rock runtime state should decay flash")
	_expect(is_equal_approx(float(rock.get("water_target_flash", 0.0)), 0.1), "rock runtime state should decay target flash")
	_expect(is_equal_approx(float(rock.get("phase", 0.0)), 1.4), "rock runtime state should advance phase")
	Stage2RockRuntimeState.update_visual_timers(rock, 1.0)
	_expect(is_equal_approx(float(rock.get("flash", 1.0)), 0.0), "rock runtime state should clamp flash to zero")
	_expect(is_equal_approx(float(rock.get("water_target_flash", 1.0)), 0.0), "rock runtime state should clamp target flash to zero")


func _verify_water_target_helpers() -> void:
	var rocks := [
		{"id": 10, "water_target_flash": 0.0},
		{"id": 20, "water_target_flash": 0.0},
	]
	_expect(Stage2RockRuntimeState.mark_water_target(rocks, 20), "rock runtime state should mark matching water target")
	_expect(is_equal_approx(float((rocks[1] as Dictionary).get("water_target_flash", 0.0)), 1.0), "rock runtime state should set target flash")
	_expect(not Stage2RockRuntimeState.mark_water_target(rocks, 99), "rock runtime state should report missing target ids")
	var rock: Dictionary = rocks[1]
	Stage2RockRuntimeState.clear_water_target_flash(rock)
	_expect(is_equal_approx(float(rock.get("water_target_flash", 1.0)), 0.0), "rock runtime state should clear target flash")


func _verify_retained_collection_lifecycle() -> void:
	var state := Stage2RockRuntimeState.new()
	for method_name in ["reset", "append_rock", "append_rocks", "replace_at", "remove_at", "claim_next_id", "get_snapshot"]:
		_expect(state.has_method(method_name), "rock runtime state should own %s" % method_name)
	if not state.has_method("append_rocks") or not state.has_method("claim_next_id") or not state.has_method("get_snapshot"):
		return
	state.append_rocks([
		{"id": 1, "hp": 2},
		{"id": 2, "hp": 3},
	])
	_expect(state.rocks.size() == 2, "rock runtime state should retain appended rocks")
	state.next_id = 7
	_expect(int(state.claim_next_id()) == 7, "rock runtime state should claim the current next id")
	_expect(int(state.next_id) == 8, "rock runtime state should advance next id exactly once")
	state.replace_at(1, {"id": 2, "hp": 1})
	_expect(int((state.rocks[1] as Dictionary).get("hp", -1)) == 1, "rock runtime state should replace indexed rock payloads")
	var snapshot: Array = state.get_snapshot()
	(snapshot[0] as Dictionary)["hp"] = 99
	_expect(int((state.rocks[0] as Dictionary).get("hp", -1)) == 2, "rock runtime snapshot should be a deep copy")
	var removed: Dictionary = state.remove_at(0)
	_expect(int(removed.get("id", -1)) == 1, "rock runtime state should return removed payloads")
	_expect(state.rocks.size() == 1, "rock runtime state should remove exactly one rock")
	state.reset()
	_expect(state.rocks.is_empty(), "rock runtime reset should clear retained rocks")
	_expect(int(state.next_id) == 1, "rock runtime reset should restore the first id")


func _verify_background_delegates_rock_runtime_state() -> void:
	var source: String = FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_pillar_background.gd")
	var water_coordinator_source: String = FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_water_cannon_coordinator.gd")
	var frame_coordinator_source: String = FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_rock_frame_coordinator.gd")
	_expect(
		source.find("var rock_state: Object = Stage2RockRuntimeState.new()") >= 0,
		"Stage 2 background should retain one rock collection owner"
	)
	_expect(
		frame_coordinator_source.find("rock_state.update_visual_timers_at") >= 0,
		"Stage 2 rock-frame owner should delegate visual timer updates"
	)
	_expect(
		water_coordinator_source.find("rock_state.mark_water_target_by_id") >= 0,
		"Stage 2 water-cannon coordinator should delegate target marking"
	)
	_expect(
		water_coordinator_source.find("rock_state.clear_water_target_flash_at") >= 0,
		"Stage 2 water-cannon coordinator should delegate target clearing"
	)
	_expect(source.find("var rocks: Array = []") < 0, "Stage 2 background should not retain a second rock collection")
	_expect(source.find("var rock_next_id := 1") < 0, "Stage 2 background should not retain a second rock id counter")

	var background := Stage2PillarBackground.new()
	background.rocks = [{"id": 5, "water_target_flash": 0.0}]
	background.water_cannon_target_id = 5
	background.rock_state.mark_water_target_by_id(background.water_cannon_target_id)
	_expect(
		is_equal_approx(float((background.rocks[0] as Dictionary).get("water_target_flash", 0.0)), 1.0),
		"Stage 2 background rock arrays should accept delegated water target marking"
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

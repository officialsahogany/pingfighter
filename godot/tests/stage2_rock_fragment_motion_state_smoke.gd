extends SceneTree

const Stage2PillarBackground := preload("res://scripts/stages/stage2/stage2_pillar_background.gd")
const Stage2RockFragmentMotionState := preload("res://scripts/stages/stage2/stage2_rock_fragment_motion_state.gd")

var _failures: Array[String] = []


func _init() -> void:
	_verify_fragment_motion_updates_payload()
	_verify_fragment_bounces_at_floor()
	_verify_fragment_array_compaction()
	_verify_retained_fragment_collection_lifecycle()
	_verify_background_delegates_fragment_motion()

	if _failures.is_empty():
		print("stage2_rock_fragment_motion_state_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_fragment_motion_updates_payload() -> void:
	var fragment := {
		"life": 2.0,
		"pos": Vector2(10.0, 20.0),
		"vel": Vector2(30.0, 40.0),
		"gravity": 180.0,
		"rotation": 0.25,
		"spin": 1.5,
	}
	var alive := Stage2RockFragmentMotionState.update_fragment(fragment, 0.5, 700.0)
	_expect(alive, "rock fragment motion should keep live fragments")
	_expect(Vector2(fragment.get("pos", Vector2.ZERO)).y > 20.0, "rock fragment motion should advance y position")
	_expect(Vector2(fragment.get("vel", Vector2.ZERO)).y > 40.0, "rock fragment motion should apply gravity")
	_expect(is_equal_approx(float(fragment.get("life", 0.0)), 1.5), "rock fragment motion should decrement life")
	_expect(is_equal_approx(float(fragment.get("rotation", 0.0)), 1.0), "rock fragment motion should advance rotation")


func _verify_fragment_bounces_at_floor() -> void:
	var fragment := {
		"life": 2.0,
		"pos": Vector2(100.0, 695.0),
		"vel": Vector2(10.0, 40.0),
		"gravity": 0.0,
		"bounce": 0.5,
	}
	var alive := Stage2RockFragmentMotionState.update_fragment(fragment, 0.5, 700.0)
	_expect(alive, "rock fragment motion should keep bounced fragments")
	_expect(is_equal_approx(Vector2(fragment.get("pos", Vector2.ZERO)).y, 700.0), "rock fragment motion should clamp floor y")
	_expect(Vector2(fragment.get("vel", Vector2.ZERO)).y < 0.0, "rock fragment motion should bounce y velocity")
	_expect(is_equal_approx(Vector2(fragment.get("vel", Vector2.ZERO)).x, 8.0), "rock fragment motion should damp x velocity")


func _verify_fragment_array_compaction() -> void:
	var fragments := [
		{"life": 2.0, "pos": Vector2.ZERO, "vel": Vector2.ZERO},
		{"life": 0.2, "pos": Vector2.ZERO, "vel": Vector2.ZERO},
	]
	Stage2RockFragmentMotionState.update_fragments(fragments, 0.5)
	_expect(fragments.size() == 1, "rock fragment motion should compact expired fragments")
	_expect(is_equal_approx(float((fragments[0] as Dictionary).get("life", 0.0)), 1.5), "rock fragment motion should keep updated survivors")


func _verify_retained_fragment_collection_lifecycle() -> void:
	var state := Stage2RockFragmentMotionState.new()
	_expect(state.has_method("append_fragments"), "rock fragment state should own capped collection append")
	_expect(state.has_method("advance"), "rock fragment state should own per-frame collection advance")
	_expect(state.has_method("reset"), "rock fragment state should own collection reset")
	if not state.has_method("append_fragments") or not state.has_method("advance") or not state.has_method("reset"):
		return
	state.append_fragments([
		{"id": 1, "life": 2.0, "pos": Vector2.ZERO, "vel": Vector2.ZERO},
		{"id": 2, "life": 2.0, "pos": Vector2.ZERO, "vel": Vector2.ZERO},
	], 1)
	_expect(state.fragments.size() == 1, "rock fragment cap should retain one newest entry")
	_expect(int((state.fragments[0] as Dictionary).get("id", -1)) == 2, "rock fragment cap should retain the newest entry")
	state.append_fragments([
		{"id": 3, "life": 0.2, "pos": Vector2.ZERO, "vel": Vector2.ZERO},
	], 2)
	state.advance(0.5)
	_expect(state.fragments.size() == 1, "rock fragment state should compact expired entries")
	_expect(int((state.fragments[0] as Dictionary).get("id", -1)) == 2, "rock fragment state should preserve live entries")
	state.reset()
	_expect(state.fragments.is_empty(), "rock fragment state reset should clear retained entries")


func _verify_background_delegates_fragment_motion() -> void:
	var source: String = FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_pillar_background.gd")
	var feedback_source: String = FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_rock_feedback_coordinator.gd")
	var frame_coordinator_source: String = FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_rock_frame_coordinator.gd")
	_expect(
		source.find("var rock_fragment_state: Object = Stage2RockFragmentMotionState.new()") >= 0,
		"Stage 2 background should retain one rock fragment state owner"
	)
	_expect(
		frame_coordinator_source.find("rock_fragment_state.advance") >= 0
			and source.find("rock_frame_coordinator.advance_fragments") >= 0,
		"Stage 2 rock-frame owner should delegate retained fragment motion"
	)
	_expect(
		source.find("var rock_fragments: Array = []") < 0,
		"Stage 2 background should not retain a second rock fragment collection"
	)
	_expect(
		source.find("rock_feedback_coordinator.emit_fragment_burst") >= 0
			and feedback_source.find("fragment_payload_config_builder.build_config") >= 0
			and source.find("func _get_rock_fragment_payload_config") < 0,
		"Stage 2 rock fragments should delegate the shared payload recipe to the feedback coordinator"
	)
	var background := Stage2PillarBackground.new()
	background.rock_fragments = [
		{"life": 2.0, "pos": Vector2(10.0, 20.0), "vel": Vector2(30.0, 40.0), "gravity": 180.0},
		{"life": 0.2, "pos": Vector2.ZERO, "vel": Vector2.ZERO},
	]
	background._update_rock_fragments(0.5)
	_expect(background.rock_fragments.size() == 1, "Stage 2 background should compact delegated fragments")
	_expect(
		Vector2((background.rock_fragments[0] as Dictionary).get("pos", Vector2.ZERO)).y > 20.0,
		"Stage 2 background should use delegated rock fragment motion"
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

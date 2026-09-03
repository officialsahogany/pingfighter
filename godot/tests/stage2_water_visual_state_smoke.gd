extends SceneTree

const Stage2PillarBackground := preload("res://scripts/stages/stage2/stage2_pillar_background.gd")
const Stage2WaterVisualState := preload("res://scripts/stages/stage2/stage2_water_visual_state.gd")

var _failures: Array[String] = []


func _init() -> void:
	_verify_trail_life_compaction()
	_verify_splash_motion()
	_verify_retained_collection_lifecycle()
	_verify_background_delegates_water_visuals()

	if _failures.is_empty():
		print("stage2_water_visual_state_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_trail_life_compaction() -> void:
	var trail := [
		{"life": 0.5, "pos": Vector2.ZERO},
		{"life": 0.05, "pos": Vector2.ONE},
	]
	Stage2WaterVisualState.update_trail(trail, 0.1)
	_expect(trail.size() == 1, "water trail state should compact expired trail entries")
	_expect(is_equal_approx(float((trail[0] as Dictionary).get("life", 0.0)), 0.4), "water trail state should decrement survivor life")


func _verify_splash_motion() -> void:
	var splash := {
		"life": 1.0,
		"pos": Vector2(10.0, 20.0),
		"vel": Vector2(30.0, 40.0),
		"gravity": 300.0,
		"rot": 0.2,
		"spin": 1.5,
	}
	var alive := Stage2WaterVisualState.update_splash(splash, 0.1)
	_expect(alive, "water splash state should keep live splashes")
	_expect(Vector2(splash.get("pos", Vector2.ZERO)).y > 20.0, "water splash state should advance y position")
	_expect(Vector2(splash.get("vel", Vector2.ZERO)).y > 40.0, "water splash state should apply gravity before drag")
	_expect(is_equal_approx(float(splash.get("life", 0.0)), 0.9), "water splash state should decrement life")
	_expect(float(splash.get("rot", 0.0)) > 0.2, "water splash state should advance rotation")


func _verify_retained_collection_lifecycle() -> void:
	var state := Stage2WaterVisualState.new()
	state.append_trail({"life": 1.0, "pos": Vector2.ZERO}, 1)
	state.append_trail({"life": 0.5, "pos": Vector2.ONE}, 1)
	_expect(state.trail.size() == 1, "retained water state should cap trail to the newest entries")
	_expect(Vector2(state.trail[0].get("pos", Vector2.ZERO)) == Vector2.ONE, "trail cap should retain the newest sample")
	state.append_splashes([
		{"life": 0.05, "pos": Vector2.ZERO, "vel": Vector2.ZERO},
		{"life": 1.0, "pos": Vector2.ONE, "vel": Vector2.ZERO},
	], 2)
	state.advance(0.1)
	_expect(state.trail.size() == 1, "retained water state should keep live trail entries")
	_expect(state.splashes.size() == 1, "retained water state should compact expired splash entries")
	var snapshot: Array = state.get_splashes_snapshot()
	(snapshot[0] as Dictionary)["life"] = 0.0
	_expect(float(state.splashes[0].get("life", 0.0)) > 0.0, "retained water snapshot should not expose mutable storage")
	state.reset()
	_expect(state.trail.is_empty() and state.splashes.is_empty(), "retained water state should clear both collections on reset")


func _verify_background_delegates_water_visuals() -> void:
	var source: String = FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_pillar_background.gd")
	var coordinator_source: String = FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_water_cannon_coordinator.gd")
	var impact_source: String = FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_water_cannon_impact_coordinator.gd")
	_expect(
		source.find("var water_visual_state: Object = Stage2WaterVisualState.new()") >= 0,
		"Stage 2 background should retain the water visual state owner"
	)
	_expect(
		coordinator_source.find("water_visual_state.advance") >= 0,
		"Stage 2 water-cannon coordinator should delegate water collection frame progression"
	)
	_expect(coordinator_source.find("water_visual_state.append_trail") >= 0, "water-cannon coordinator should delegate trail append and cap")
	_expect(source.find("var water_trail: Array = []") < 0, "Stage 2 background should not duplicate water trail storage")
	_expect(
		coordinator_source.find("impact_coordinator.finish_impact") >= 0
			and impact_source.find("payload_config_builder.build_config") >= 0
			and source.find("func _get_water_cannon_payload_config") < 0,
		"Stage 2 water cannon fragments should delegate the payload recipe to the impact coordinator"
	)
	var background := Stage2PillarBackground.new()
	background.water_trail = [
		{"life": 0.5, "pos": Vector2.ZERO},
		{"life": 0.05, "pos": Vector2.ONE},
	]
	background.water_splashes = [{
		"life": 1.0,
		"pos": Vector2(10.0, 20.0),
		"vel": Vector2(30.0, 40.0),
		"gravity": 300.0,
	}]
	background._update_water_visuals(0.1)
	_expect(background.water_trail.size() == 1, "Stage 2 background should compact delegated water trail")
	_expect(background.water_splashes.size() == 1, "Stage 2 background should keep delegated live splash")
	_expect(
		Vector2((background.water_splashes[0] as Dictionary).get("pos", Vector2.ZERO)).y > 20.0,
		"Stage 2 background should use delegated water splash motion"
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

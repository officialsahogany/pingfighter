extends SceneTree

const Stage2PillarBackground := preload("res://scripts/stages/stage2/stage2_pillar_background.gd")
const Stage2RustleState := preload("res://scripts/stages/stage2/stage2_rustle_state.gd")
const Stage2RustlePayloadFactory := preload("res://scripts/stages/stage2/stage2_rustle_payload_factory.gd")

var _failures: Array[String] = []


func _init() -> void:
	_verify_side_wall_band()
	_verify_rustle_mutation_helpers()
	_verify_retained_rustle_lifecycle()
	_verify_background_delegates_rustle_state()

	if _failures.is_empty():
		print("stage2_rustle_state_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_side_wall_band() -> void:
	_expect(Stage2RustleState.is_bush_side_wall_hit(80.0, 750.0, 135.0), "rustle state should treat upper side-wall impacts as bush hits")
	_expect(Stage2RustleState.is_bush_side_wall_hit(700.0, 750.0, 135.0), "rustle state should treat lower side-wall impacts as bush hits")
	_expect(not Stage2RustleState.is_bush_side_wall_hit(375.0, 750.0, 135.0), "rustle state should ignore middle side-wall impacts")


func _verify_rustle_mutation_helpers() -> void:
	var bushes := [
		{"area": "player", "pos": Vector2(100.0, 700.0), "amount": 0.1, "angle": 0.0, "phase": 0.0},
		{"area": "boss", "pos": Vector2(100.0, 40.0), "amount": 0.0, "angle": 0.0, "phase": 0.0},
	]
	Stage2RustleState.trigger_bush_rustle(bushes, "player", 110.0, 18.0, true, 150.0, 8.0, 15.0)
	_expect(float((bushes[0] as Dictionary).get("amount", 0.0)) > 0.1, "rustle state should boost nearby matching bushes")
	_expect(_is_close(float((bushes[0] as Dictionary).get("angle", 0.0)), 0.60), "rustle state should set dash bush angle")
	_expect(float((bushes[1] as Dictionary).get("amount", 0.0)) == 0.0, "rustle state should ignore non-matching bush areas")

	var vines := [
		{"x": 100.0, "amount": 0.0, "angle": 1.0, "phase": 3.0},
		{"x": 500.0, "amount": 0.0, "angle": 0.0, "phase": 0.0},
	]
	Stage2RustleState.trigger_vine_rustle(vines, 110.0, -18.0, false, 120.0, 7.0, 12.0)
	_expect(float((vines[0] as Dictionary).get("amount", 0.0)) > 0.0, "rustle state should boost nearby vines")
	_expect(_is_close(float((vines[0] as Dictionary).get("angle", 0.0)), -0.38), "rustle state should set normal vine angle")
	_expect(float((vines[0] as Dictionary).get("phase", 1.0)) == 0.0, "rustle state should reset inactive vine phase on trigger")
	_expect(Stage2RustleState.has_active(bushes, vines), "rustle state should report active bushes or vines")
	Stage2RustleState.decay(bushes, vines, 1.0)
	_expect(not Stage2RustleState.has_active(bushes, vines), "rustle state should decay long-idle bushes and vines")
	_expect(float((bushes[0] as Dictionary).get("angle", 1.0)) == 0.0, "rustle state should clear bush angle after decay threshold")
	_expect(float((vines[0] as Dictionary).get("angle", 1.0)) == 0.0, "rustle state should clear vine angle after decay threshold")


func _verify_retained_rustle_lifecycle() -> void:
	var state := Stage2RustleState.new()
	for method_name in ["reset", "ensure_layout", "sample_paddle_motion", "trigger_bush_reaction", "trigger_vine_reaction", "advance", "has_active_effects"]:
		_expect(state.has_method(method_name), "retained rustle state should own %s" % method_name)
	if not state.has_method("ensure_layout") or not state.has_method("sample_paddle_motion") or not state.has_method("reset"):
		return
	var payload_factory := Stage2RustlePayloadFactory.new()
	_expect(state.ensure_layout(Vector2(760.0, 750.0), payload_factory), "rustle state should build its first layout")
	_expect(not state.bushes.is_empty() and not state.vines.is_empty(), "rustle state should retain generated layout payloads")
	_expect(not state.ensure_layout(Vector2(760.0, 750.0), payload_factory), "rustle state should reuse a complete matching layout")
	var first_boss_sample: Dictionary = state.sample_paddle_motion("boss", 100.0)
	_expect(not bool(first_boss_sample.get("had_previous", true)), "first boss paddle sample should not emit synthetic motion")
	var second_boss_sample: Dictionary = state.sample_paddle_motion("boss", 118.0)
	_expect(bool(second_boss_sample.get("had_previous", false)), "second boss paddle sample should expose motion")
	_expect(_is_close(float(second_boss_sample.get("delta_x", 0.0)), 18.0), "boss paddle motion should use the immediately previous center")
	var first_player_sample: Dictionary = state.sample_paddle_motion("player", 300.0)
	_expect(not bool(first_player_sample.get("had_previous", true)), "boss history should not prime player motion")
	state.trigger_bush_reaction("boss", 110.0, 18.0, true, 150.0, 8.0, 15.0)
	state.trigger_vine_reaction(110.0, 18.0, true, 120.0, 7.0, 12.0)
	_expect(state.has_active_effects(), "retained rustle state should report triggered effects")
	state.advance(1.0)
	_expect(not state.has_active_effects(), "retained rustle state should decay its effects")
	state.reset()
	_expect(state.bushes.is_empty() and state.vines.is_empty(), "rustle reset should clear retained payloads")
	_expect(state.layout_size == Vector2.ZERO, "rustle reset should invalidate layout cache")
	_expect(not state.boss_center_valid and not state.player_center_valid, "rustle reset should invalidate both paddle histories")


func _verify_background_delegates_rustle_state() -> void:
	var background := Stage2PillarBackground.new()
	background.rustle_bushes = [
		{"area": "player", "pos": Vector2(100.0, 700.0), "amount": 0.0, "angle": 0.0, "phase": 0.0},
	]
	background.rustle_vines = [
		{"x": 100.0, "amount": 0.0, "angle": 0.0, "phase": 0.0},
	]
	background._trigger_bush_rustle("player", 110.0, 18.0, true)
	background._trigger_vine_rustle(110.0, 18.0, true)
	_expect(
		Stage2RustleState.has_active(background.rustle_bushes, background.rustle_vines),
		"background rustle triggers should mutate state owned by rustle helpers"
	)
	Stage2RustleState.decay(background.rustle_bushes, background.rustle_vines, 1.0)
	_expect(
		not Stage2RustleState.has_active(background.rustle_bushes, background.rustle_vines),
		"rustle helpers should decay background rustle state"
	)

	var source: String = FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_pillar_background.gd")
	var wall_reaction_source: String = FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_wall_reaction_coordinator.gd")
	var coordinator_source: String = FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_rustle_coordinator.gd")
	_expect(
		wall_reaction_source.find("Stage2RustleState.is_bush_side_wall_hit") >= 0
			and source.find("wall_reaction_coordinator.trigger(") >= 0,
		"Stage 2 wall-reaction coordinator should own the rustle side-wall decision"
	)
	_expect(
		source.find("var rustle_state: Object = Stage2RustleState.new()") >= 0,
		"Stage 2 background should retain one rustle owner"
	)
	_expect(
		coordinator_source.find("rustle_state.ensure_layout") >= 0
			and coordinator_source.find("rustle_state.sample_paddle_motion") >= 0
			and coordinator_source.find("rustle_state.advance") >= 0,
		"Stage 2 rustle coordinator should delegate layout, paddle history, and decay"
	)
	_expect(
		coordinator_source.find("rustle_state.trigger_bush_reaction") >= 0
			and coordinator_source.find("rustle_state.trigger_vine_reaction") >= 0
			and source.find("rustle_state.has_active_effects") >= 0,
		"Stage 2 coordinator should own mutation while the background keeps visibility projection"
	)
	_expect(
		source.find("var rustle_bushes: Array = []") < 0
			and source.find("var rustle_vines: Array = []") < 0
			and source.find("var rustle_layout_size :=") < 0
			and source.find("var prev_boss_paddle_center_x :=") < 0
			and source.find("var prev_player_paddle_center_x :=") < 0,
		"Stage 2 background should not retain duplicate rustle collections, layout, or paddle history"
	)


func _is_close(actual: float, expected: float, tolerance: float = 0.001) -> bool:
	return abs(actual - expected) <= tolerance


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

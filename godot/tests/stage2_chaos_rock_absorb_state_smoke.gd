extends SceneTree

const Stage2ChaosRockAbsorbState := preload("res://scripts/stages/stage2/stage2_chaos_rock_absorb_state.gd")
const Stage2PillarBackground := preload("res://scripts/stages/stage2/stage2_pillar_background.gd")

var _failures: Array[String] = []


func _init() -> void:
	_verify_absorb_step_moves_rock()
	_verify_absorb_step_marks_destroyed()
	_verify_retained_absorb_session_lifecycle()
	_verify_background_absorbs_water_splash_immediately()
	_verify_background_delegates_chaos_absorb_step()

	if _failures.is_empty():
		print("stage2_chaos_rock_absorb_state_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_absorb_step_moves_rock() -> void:
	var rock := {
		"chaos_spin_dir": 1.0,
		"rotation": 0.0,
		"phase": 0.0,
	}
	var result: Dictionary = Stage2ChaosRockAbsorbState.step_absorbing_rock(
		rock,
		Vector2(100.0, 0.0),
		Vector2.ZERO,
		1.0,
		14.0,
		0.22,
		8.0,
		4.0,
		22.0,
		460.0,
		1.8
	)
	_expect(not bool(result.get("destroyed", true)), "chaos rock absorb state should keep distant rocks alive")
	_expect(bool(result.get("moved", false)), "chaos rock absorb state should report movement")
	_expect(Vector2(result.get("center", Vector2.ZERO)).length() < 100.0, "chaos rock absorb state should pull rock inward")
	_expect(float(rock.get("rotation", 0.0)) > 0.0, "chaos rock absorb state should advance rotation")
	_expect(float(rock.get("phase", 0.0)) > 0.0, "chaos rock absorb state should advance phase")


func _verify_absorb_step_marks_destroyed() -> void:
	var rock := {
		"chaos_spin_dir": 1.0,
	}
	var result: Dictionary = Stage2ChaosRockAbsorbState.step_absorbing_rock(
		rock,
		Vector2(5.0, 0.0),
		Vector2.ZERO,
		1.0,
		14.0,
		0.22,
		8.0,
		4.0,
		22.0,
		460.0,
		1.8
	)
	_expect(bool(result.get("destroyed", false)), "chaos rock absorb state should destroy rocks inside threshold")
	_expect(not bool(result.get("moved", true)), "chaos rock absorb state should not move already-destroyed rocks")
	_expect(Vector2(result.get("center", Vector2.ZERO)) == Vector2(5.0, 0.0), "chaos rock absorb state should report destroy center")


func _verify_retained_absorb_session_lifecycle() -> void:
	var state := Stage2ChaosRockAbsorbState.new()
	for method_name in ["reset", "advance", "refresh", "queue_absorbed_entry"]:
		_expect(state.has_method(method_name), "chaos rock absorb state should own %s" % method_name)
	if not state.has_method("refresh") or not state.has_method("queue_absorbed_entry") or not state.has_method("advance"):
		return
	var queued_entry := {"kind": "rock", "pos": Vector2.ONE}
	state.queue_absorbed_entry(queued_entry)
	var first_drain: Array = state.refresh(Vector2(12.0, 34.0), 0.18)
	_expect(first_drain.size() == 1, "chaos absorb refresh should drain one pending result")
	_expect(state.center == Vector2(12.0, 34.0), "chaos absorb refresh should retain the latest center")
	_expect(is_equal_approx(float(state.timer), 0.18), "chaos absorb refresh should retain its activity window")
	(first_drain[0] as Dictionary)["kind"] = "mutated"
	_expect(str(queued_entry.get("kind", "")) == "rock", "chaos absorb results should drain as deep copies")
	var second_drain: Array = state.refresh(Vector2(20.0, 40.0), 0.18)
	_expect(second_drain.is_empty(), "chaos absorb results should drain exactly once")
	state.advance(0.25)
	_expect(is_equal_approx(float(state.timer), 0.0), "chaos absorb timer should clamp at zero")
	state.queue_absorbed_entry({"kind": "splash"})
	state.reset()
	_expect(state.pending_entries.is_empty(), "chaos absorb reset should clear pending results")
	_expect(state.center == Vector2.ZERO, "chaos absorb reset should clear its center")


func _verify_background_absorbs_water_splash_immediately() -> void:
	var background := Stage2PillarBackground.new()
	background.water_splashes = [
		{"pos": Vector2(12.0, 0.0), "radius": 4.0},
		{"pos": Vector2(120.0, 0.0), "radius": 4.0},
	]
	var absorbed: Array = background.absorb_chaos_spear_objects(Vector2.ZERO, 20.0)
	_expect(absorbed.size() == 1, "Chaos absorb should return nearby water splashes immediately")
	_expect(background.water_splashes.size() == 1, "Chaos absorb should compact only absorbed water splashes")
	_expect(
		Vector2((background.water_splashes[0] as Dictionary).get("pos", Vector2.ZERO)) == Vector2(120.0, 0.0),
		"Chaos absorb should preserve distant water splashes"
	)


func _verify_background_delegates_chaos_absorb_step() -> void:
	var source: String = FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_pillar_background.gd")
	var coordinator_source: String = FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_chaos_rock_absorb_coordinator.gd")
	_expect(
		source.find("var chaos_rock_state: Object = Stage2ChaosRockAbsorbState.new()") >= 0,
		"Stage 2 background should retain one Chaos rock session owner"
	)
	_expect(
		coordinator_source.find("Stage2ChaosRockAbsorbState.step_absorbing_rock") >= 0,
		"Stage 2 Chaos coordinator should delegate retained absorb motion"
	)
	_expect(coordinator_source.find("absorb_state.advance") >= 0, "Stage 2 Chaos coordinator should delegate session timing")
	_expect(coordinator_source.find("absorb_state.refresh") >= 0, "Stage 2 Chaos coordinator should delegate refresh and result drain")
	_expect(coordinator_source.find("absorb_state.queue_absorbed_entry") >= 0, "Stage 2 Chaos coordinator should delegate destroyed-rock result queueing")
	_expect(source.find("var chaos_rock_absorb_center :=") < 0, "Stage 2 background should not retain a second Chaos center")
	_expect(source.find("var chaos_rock_absorb_timer :=") < 0, "Stage 2 background should not retain a second Chaos timer")
	_expect(source.find("var chaos_absorbed_entries: Array = []") < 0, "Stage 2 background should not retain a second Chaos result queue")
	var background := Stage2PillarBackground.new()
	var rock := {
		"id": 1,
		"pos": Vector2(100.0, 0.0),
		"target_pos": Vector2(100.0, 0.0),
		"radius": 20.0,
		"falling": false,
		"chaos_spin_dir": 1.0,
	}
	var destroyed := background._step_chaos_absorbing_rock(rock, Vector2.ZERO, 1.0, {}, {})
	_expect(not destroyed, "Stage 2 background should keep distant chaos-absorbing rock alive")
	_expect(Vector2(rock.get("target_pos", Vector2.ZERO)).length() < 100.0, "Stage 2 background should apply delegated chaos pull")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

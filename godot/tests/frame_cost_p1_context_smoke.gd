extends SceneTree

const Support := preload("res://tests/support/tower_combat_checkpoint_fixture.gd")
const Fixture := preload("res://tools/stutter_f_ember_rules_fixture.gd")
const ScoreEvents := preload("res://scripts/core/match_score_event_controller.gd")
const Scoreboard := preload("res://scripts/hud/scoreboard_state.gd")

var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, label: String) -> void:
	if not value: failures.append(label)

func run() -> void:
	var owner := Support.Owner.new()
	root.add_child(owner)
	current_scene = owner
	owner.set("current_stage", 7)
	owner.set("selected_character_type", "smasher")
	var registry := Support.Registry.new()
	registry.tower = Support.Flow.new()
	var folder := OS.get_user_data_dir().path_join("p1_context_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(folder)
	registry.tower.set_record_store_path_for_tests(folder.path_join("records.cfg"))
	var context := Fixture.prepare_checkpoint_context(registry, owner, folder)
	check(bool(context.get("ok", false)), "real tower context: " + str(context))
	if not bool(context.get("ok", false)):
		print("P1_CONTEXT_FAIL ", failures)
		quit(1)
		return
	var service := root.get_node("TowerRunSaveCoordinator")
	var gate: Object = registry.tower.combat_checkpoint_gate
	var deps := {"owner": owner, "registry": registry, "current_stage": 7,
		"score_state": registry.get_instance("match_score_state"), "round_state": registry.get_instance("round_flow_state"),
		"scoreboard_state": registry.get_instance("scoreboard_state"), "runtime_perk_state": registry.get_instance("runtime_perk_state"),
		"mythic_item_runtime": registry.get_instance("mythic_item_runtime")}
	var initial_generation: int = int(service.get_status().generation)
	for point in range(3):
		var requests: int = int(service.get_status().accepted_requests)
		ScoreEvents.new().handle_score_event("boss", deps, {})
		check(gate.is_dirty() and not Fixture.checkpoint_can_advance(gate), "pending capture blocks rearm")
		check(int(service.get_status().accepted_requests) == requests, "score edge has no capture request")
		service.poll()
		gate.poll_wait()
		check(int(service.get_status().accepted_requests) == requests, "same-frame fence")
		await process_frame
		await process_frame
		service.poll()
		var deadline := Time.get_ticks_msec() + 12000
		# 0fc0dfcc64 splits the private capture over scoreboard-wait frames.
		while int(service.get_status().accepted_requests) == requests and Time.get_ticks_msec() < deadline:
			await process_frame
			service.poll()
		check(int(service.get_status().accepted_requests) == requests + 1, "completed deferred capture admits exactly one real request")
		var released := 0
		while released == 0 and Time.get_ticks_msec() < deadline:
			released = deps.scoreboard_state.update_scoreboard(0.02)
			await create_timer(0.02).timeout
		check(released == Scoreboard.UPDATE_START_SERVE and Fixture.checkpoint_can_advance(gate), "real durable releases serve")
		check(int(service.get_status().generation) > initial_generation + point, "generation advances on disk")
		print("P1_CONTEXT_BOUNDARY sequence=%d generation=%d release=%d dirty=%s" % [int(gate.sequence), int(service.get_status().generation), released, str(gate.is_dirty())])
	# Reverse: a changed scalar during the deferred frame must never be accepted.
	ScoreEvents.new().handle_score_event("boss", deps, {})
	deps.score_state.force_score(0, 0)
	await process_frame
	await process_frame
	service.poll()
	check(str(gate.failure_reason) == "combat_capture_boundary_changed" and not Fixture.checkpoint_can_advance(gate), "reverse changed-score boundary rejected")
	print("P1_CONTEXT_REVERSE reason=%s dirty=%s" % [gate.failure_reason, str(gate.is_dirty())])
	gate.begin_entry(context.encounter)
	var before_shutdown: int = int(service.get_status().generation)
	ScoreEvents.new().handle_score_event("boss", deps, {})
	service.begin_shutdown()
	while not service.advance_shutdown(): await process_frame
	check(not service.is_dirty() and int(service.get_status().generation) > before_shutdown,
		"production shutdown drains same-frame deferred capture before scene teardown")
	print("P1_CONTEXT_DRAIN generation=%d dirty=%s" % [int(service.get_status().generation), str(service.is_dirty())])
	print("frame_cost_p1_context_smoke: %s failures=%s performance_measured=false" % ["ok" if failures.is_empty() else "FAILED", str(failures)])
	current_scene = null
	owner.free()
	registry.tower.call("_reset_runtime_state")
	registry.tower = null
	registry.clear_all()
	quit(0 if failures.is_empty() else 1)

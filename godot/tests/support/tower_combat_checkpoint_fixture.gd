extends SceneTree

const SaveFixture := preload("res://tests/support/tower_ascent_run_save_fixture.gd")
const AsyncFixture := preload("res://tests/support/tower_ascent_run_save_async_fixture.gd")
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Store := preload("res://scripts/tower_ascent/tower_ascent_run_save_store.gd")
const Codec := preload("res://scripts/tower_ascent/tower_ascent_run_save_codec.gd")
const Checkpoint := preload("res://scripts/tower_ascent/tower_combat_checkpoint.gd")
const Owners := preload("res://scripts/tower_ascent/tower_combat_owner_checkpoint.gd")
const ScoreCheckpoint := preload("res://scripts/tower_ascent/tower_combat_score_checkpoint.gd")
const ScoreEvents := preload("res://scripts/core/match_score_event_controller.gd")
const Scoreboard := preload("res://scripts/hud/scoreboard_state.gd")
const BattleState := preload("res://scripts/core/battle_scene_state.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const BossRegistry := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd")
const ResumeEntry := preload("res://scripts/tower_ascent/tower_ascent_resume_entry.gd")

class Owner:
	extends Node2D
	var values: Dictionary = BattleState.DEFAULT_VALUES.duplicate(true)
	var input_dispatch := Callable()
	func _unhandled_input(event: InputEvent) -> void:
		if input_dispatch.is_valid(): input_dispatch.call(event)
	func _get(property: StringName) -> Variant: return values.get(str(property))
	func _set(property: StringName, value: Variant) -> bool:
		if not values.has(str(property)): return false
		values[str(property)] = value
		return true
	func request_battle_redraw() -> void: pass
	func set_tower_ascent_guardian_projection(_guardians: Array, _summoning: bool) -> void: pass

class Registry:
	extends "res://scripts/resources/gameplay_module_registry.gd"
	var tower: Object
	var overrides := {}
	func get_instance(key: String) -> Variant:
		if overrides.has(key): return overrides[key]
		return tower if key == "tower_ascent_flow_owner" else super.get_instance(key)
	func get_cached_instance(key: String) -> Variant:
		if overrides.has(key): return overrides[key]
		return tower if key == "tower_ascent_flow_owner" else super.get_cached_instance(key)

class CancelScore:
	extends "res://scripts/core/match_score_event_controller.gd"
	func _try_start_odins_eye_death_sequence(_side: String, _score: Object, _deps: Dictionary) -> bool: return true

class TimedService:
	extends AsyncFixture.Service
	var main_usec := 0
	var dirty_retry_events := 0
	func _update_receipt(id: int, state: String, reason: String = "", generation: int = 0) -> void:
		super._update_receipt(id, state, reason, generation)
		if state == "retrying" and is_dirty(): dirty_retry_events += 1
	func queue_combat_capture(capture: RefCounted, source_scene: Node) -> bool:
		var accepted := super.queue_combat_capture(capture, source_scene)
		if accepted and OS.get_environment("S5_DEFER_REVERSE") == "inline": flush_combat_capture(capture)
		return accepted
	func _process(delta: float) -> void:
		var started := Time.get_ticks_usec()
		super._process(delta)
		main_usec += Time.get_ticks_usec() - started

class LoadingDriver:
	extends "res://scripts/core/battle_scene_match_event_driver.gd"
	var fresh_intros := 0
	var bgm_starts := 0
	func _get_instance(registry: Object, key: String) -> Object:
		return null if key == "battle_loading_screen_renderer" else super._get_instance(registry, key)
	func _set_top_mini_scoreboard_visible(_owner: Object, _registry: Object, _visible: bool) -> void: pass
	func _replay_ball_spawn_intro_for_stage_transition(_owner: Object, _registry: Object) -> void: fresh_intros += 1
	func _play_stage_bgm(_registry: Object, _stage: int) -> void: bgm_starts += 1

class TerminalDriver:
	extends "res://scripts/core/battle_scene_match_flow_driver.gd"
	var destinations: Array[String] = []
	func _resolve_match_defeat(registry: Object, _owner: Object, _input: Callable, _ball: Callable) -> bool:
		if not registry.get_instance("scoreboard_state").is_player_defeated(): return false
		destinations.append("defeat")
		return true
	func _try_start_victory_presentation(_registry: Object, _owner: Object, _reset: Callable) -> bool:
		destinations.append("victory")
		return true

var _failures: Array[String] = []
var _checks := 0
var _mode := ""
var _token := ""
var _reverse := ""
var _owner: Owner
var _registry: Registry
var _flow: Object
var _service: Node
var _session := {}
var _base := {}
var _encounter := {}
var _deps := {}


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--s5-mode="): _mode = argument.trim_prefix("--s5-mode=")
		if argument.begins_with("--s5-token="): _token = argument.trim_prefix("--s5-token=")
	_reverse = OS.get_environment("S5_REVERSE")
	if not _token.begins_with("tower_s5_") or not OS.get_user_data_dir().replace("\\", "/").ends_with("/" + _token):
		push_error("S5 private user directory guard rejected child")
		quit(1)
		return
	call_deferred("_run")


func _run() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	print("S5_CHILD_BEGIN mode=%s pid=%d private=%s" % [_mode, OS.get_process_id(), OS.get_user_data_dir()])
	_owner = Owner.new()
	root.add_child(_owner)
	current_scene = _owner
	_registry = Registry.new()
	_flow = Flow.new()
	_registry.tower = _flow
	_flow.set_record_store_path_for_tests(OS.get_user_data_dir().path_join("records.cfg"))
	var original := root.get_node("TowerRunSaveCoordinator")
	root.remove_child(original)
	original.free()
	_service = TimedService.new()
	_service.name = "TowerRunSaveCoordinator"
	_service.set_save_path(OS.get_user_data_dir().path_join("checkpoint.cfg"))
	root.add_child(_service)
	if _mode == "write": await _write()
	elif _mode == "read": await _read()
	elif _mode == "wait": await preload("res://tests/support/tower_combat_wait_fixture.gd").new().run(self)
	else: _expect(false, "known mode")
	_expect(_reverse in ["", "entry_max", "order", "replay", "cancel", "durable", "terminal", "boss", "consumption", "clock", "export"], "known reverse")
	print("S5_CHILD_CHECKS mode=%s assertions=%d failures=%s ember=%s reverse=%s" % [_mode, _checks, JSON.stringify(_failures), OS.get_environment("TOWER_ASCENT_EMBER_RULES"), _reverse])
	print("S5_CHILD_DONE mode=%s failures=%d" % [_mode, _failures.size()])
	current_scene = null
	_owner.free()
	_flow.call("_reset_runtime_state")
	_registry.tower = null
	_registry.clear_all()
	quit(0 if _failures.is_empty() else 1)


func _prepare_runtime(stage: int) -> void:
	_owner.set("current_stage", stage)
	_owner.set("selected_character_type", "smasher")
	_expect(Owners.prepare(_registry, stage, "smasher"), "loading prepares required owner manifest")
	_deps = {"owner": _owner, "registry": _registry, "current_stage": stage,
		"score_state": _registry.get_instance("match_score_state"), "round_state": _registry.get_instance("round_flow_state"),
		"scoreboard_state": _registry.get_instance("scoreboard_state"), "runtime_perk_state": _registry.get_instance("runtime_perk_state"),
		"mythic_item_runtime": _registry.get_instance("mythic_item_runtime")}
	_registry.get_instance("ember_run_life_state")
	if OS.get_environment("S5_CAPTURE_PROFILE") == "1":
		_deps.perf_logger = _registry.get_instance("battle_perf_logger")
	_flow.set("_active_owner", _owner)
	_flow.set("_active_registry", _registry)


func _write() -> void:
	var fixture := SaveFixture.new()
	var snapshots: Dictionary = fixture.build(OS.get_user_data_dir())
	for failure in fixture.failures: _expect(false, failure)
	_base = snapshots.MAP_TRANSITION
	_session = fixture.session(_base)
	_expect(_flow.restore_snapshot(_base), "base stable snapshot restores")
	# Fixture chooses a generated boss node; the production score path and disk
	# protocol below are real. This is not a human route-flight/render test.
	for node: Dictionary in _flow.get_graph_nodes():
		var encounter := BossRegistry.new().resolve_battle_encounter_for_node(node)
		if int(encounter.get("stage", 0)) != 1: continue
		var targets: Array = _flow.call("_outgoing_target_ids", str(node.id))
		if targets.is_empty(): continue
		_encounter = encounter
		_flow.set("_current_node_id", str(node.id))
		_flow.set("_route_source_node_id", str(node.id))
		_flow.set("_route_target_ids", targets)
		_flow.set("_selected_target_id", "")
		_flow.call("_refresh_route_target_cache")
		break
	_expect(not _encounter.is_empty(), "generated combat node chosen")
	if _encounter.is_empty(): return
	_flow.set("_phase", 0)
	_prepare_runtime(1)
	var selection := root.get_node("GameSelectionState")
	for key: String in _session: selection.set(key, _session[key])
	var store := Store.new()
	store.set_save_path(_service.get_save_path())
	_expect(bool(store.save(_session, _base).ok), "base committed before battle")
	_service.adopt_loaded_snapshot(_base, store.load().generation)
	var gate: RefCounted = _flow.combat_checkpoint_gate
	gate.begin_entry(_encounter)
	var run: Object = _flow.get_ember_run_state()
	if Flags.is_ember_rules_enabled():
		run.ember_max = maxi(run.ember_max, 9)
		run.ember_current = 9
		_deps.score_state.configure_ember_goal(9, 5)
		_registry.get_instance("ember_run_life_state").begin_battle(run, _deps.score_state)
	var active: Object = _registry.get_instance("active_item_runtime")
	active.effect_controller.doping_potion_use_count = 4
	active.effect_controller.milk_bottle_scale = 1.2
	_expect(active.effect_controller.activate_campfire(_owner, null), "actual installed campfire prepared")
	_expect(active.effect_controller.activate_trampoline(_owner, null), "actual installed trampoline prepared")
	var guardian: Object = _registry.get_instance("lingpet_egg_runtime")
	guardian.get("_companion_skill_states")[0].cooldown = 12.5
	guardian.get("_companion_skill_persistence").trigger_count = 3
	_registry.get_instance("dalji_vision_chosik_state").cooldown_remaining = 8.0
	_expect(active.grant_item_to_slot("doping_potion", _owner, _registry), "active item acquired through inventory owner")
	_expect(active.debug_remove_item_from_slot("doping_potion", _owner, _registry), "consumed inventory slot removed before boundary")
	var runtime: Object = _registry.get_instance("runtime_perk_state")
	runtime.get("_mystic_dice_runtime_state").get_state().use_count = 2
	var catalog: Object = _registry.get_instance("runtime_perk_catalog")
	runtime.runtime_skill_levels = {"item_luck": int(catalog.get_perk_data("item_luck").max_level), "common_bulk_up": int(catalog.get_perk_data("common_bulk_up").max_level)}
	_expect(not runtime.commit_perk_fusion(["item_luck", "common_bulk_up"], {"outcome": "success"}, catalog).is_empty(), "real nonempty fusion committed before capture")
	_registry.get_instance("smasher_skill_state").trigger_cooldown("s5_probe", Time.get_ticks_msec(), 20.0)
	var before: int = int(_service.get_status().accepted_requests)
	CancelScore.new().handle_score_event("boss", _deps, {})
	if _reverse == "cancel": gate.accepted_score(_flow, _owner, _registry)
	_expect(not gate.is_dirty(), "cancelled score has no queued capture")
	_expect(int(_service.get_status().accepted_requests) == before, "cancelled score has no write request")
	for point in range(3):
		_flow.record_player_ball_hit()
		_flow.record_active_item_use("speedboots")
		_flow.record_chosik_use("drive")
		_service.delay_msec = 200 if point == 2 else 0
		_service.fail_next = point == 1
		var score_started := Time.get_ticks_usec()
		var coordinator_before := int(_service.main_usec)
		var requests_before: int = _service.get_status().accepted_requests
		var retries_before: int = _service.dirty_retry_events
		var graph_captures_before: int = gate.get("_graph_capture_count")
		ScoreEvents.new().handle_score_event("boss", _deps, {})
		var main_usec := Time.get_ticks_usec() - score_started
		_expect(_service.get_status().accepted_requests == requests_before and gate.get("_capture_required"), "score edge records scalars without export or admission")
		_service.poll()
		gate.poll_wait()
		_expect(_service.get_status().accepted_requests == requests_before, "same-frame coordinator and gate polls cannot capture")
		await process_frame
		await process_frame
		_service.poll() # process_frame resumes before Node._process callbacks.
		_expect(_service.get_status().accepted_requests == requests_before and gate.get("_capture_required"), "first wait frame cannot collapse all capture stages into one admission")
		var capture_frames := 0
		while bool(_service.get_status().capture_pending) and capture_frames < 120:
			var step_before: int = gate.get("_capture_step")
			_service.poll()
			_service.poll()
			_expect(int(gate.get("_capture_step")) == step_before, "same-frame repeated polls cannot spend another capture slice")
			await process_frame
			_service.poll()
			capture_frames += 1
		if OS.get_environment("S5_CAPTURE_PROFILE") == "1":
			print("S5_CAPTURE_PROFILE point=%d samples=%s" % [point, JSON.stringify(_deps.perf_logger.get("samples"))])
		_expect(_service.get_status().accepted_requests == requests_before + 1, "budgeted capture admits exactly one real snapshot point=%d before=%d after=%d reason=%s" % [point, requests_before, int(_service.get_status().accepted_requests), gate.failure_reason])
		_expect(_deps.score_state.boss_score == point + 1, "accepted production score increment")
		if point > 0:
			_expect(int(gate.get("_graph_capture_count")) == graph_captures_before, "unchanged graph revision skips recapture across accepted scores")
		if point == 2 and _reverse == "durable": gate.get("_receipt").update("durable")
		if point > 0:
			_expect(_deps.scoreboard_state.update_scoreboard(100.0) == Scoreboard.UPDATE_NONE, "admission cannot open next serve before durable")
			_expect(_deps.scoreboard_state.is_active(), "scoreboard remains input barrier while writer delayed")
		var deadline := Time.get_ticks_msec() + 15000
		var released := 0
		var last_poll := Time.get_ticks_usec()
		while (_service.is_dirty() or (point == 0 and released == 0)) and Time.get_ticks_msec() < deadline:
			var poll_started := Time.get_ticks_usec()
			var update_result: int = _deps.scoreboard_state.update_scoreboard(float(poll_started - last_poll) / 1000000.0 if point == 0 else 0.01)
			last_poll = poll_started
			main_usec += Time.get_ticks_usec() - poll_started
			if update_result != 0: released = update_result
			await create_timer(0.01).timeout
		_expect(not _service.is_dirty(), "async writer finishes")
		if point == 1: _expect(_service.dirty_retry_events > retries_before, "failed write stayed dirty and retried before releasing serve")
		if released == 0: released = _deps.scoreboard_state.update_scoreboard(100.0)
		_expect(released == Scoreboard.UPDATE_START_SERVE, "durable receipt releases exactly one next serve")
		if point == 0:
			var wall_usec := Time.get_ticks_usec() - score_started
			var hold_usec := int(Scoreboard.SCOREBOARD_TOTAL_DURATION * 1000000.0)
			print("S5_TIMING natural_hold_usec=%d wall_usec=%d additional_wait_usec=%d main_score_poll_coordinator_usec=%d performance_accepted=false" % [hold_usec, wall_usec, maxi(0, wall_usec - hold_usec), main_usec + int(_service.main_usec) - coordinator_before])
	var loaded: Dictionary = store.load()
	_expect(bool(loaded.found) and loaded.snapshot.has("combat_checkpoint"), "disk contains checkpoint envelope")
	if not bool(loaded.found) or not loaded.snapshot.has("combat_checkpoint"): return
	_expect(loaded.snapshot.combat_checkpoint.score.boss == 3, "disk score is 0:3")
	_expect(loaded.snapshot.combat_checkpoint.generation == loaded.generation, "writer binds actual envelope generation")
	_expect(loaded.snapshot.combat_checkpoint.live_snapshot.run_stats.player_ball_hits == 3, "accepted score capture persists run hits")
	_expect(loaded.snapshot.combat_checkpoint.live_snapshot.run_stats.active_item_uses.speedboots == 3, "accepted score capture persists item uses")
	_expect(Checkpoint.validate(loaded.snapshot).is_empty(), "new live stats preserve durable base fingerprint")
	_expect(not _has_absolute_history_clock(loaded.snapshot), "base and live economic histories carry no absolute process clock")
	var manifest := ConfigFile.new()
	manifest.set_value("writer", "pid", OS.get_process_id())
	manifest.set_value("writer", "ember", run.ember_current)
	manifest.set_value("writer", "entry_max", _registry.get_instance("ember_run_life_state").entry_ember_max)
	manifest.save("user://manifest.cfg")
	_expect(DirAccess.copy_absolute(_service.get_save_path(), OS.get_user_data_dir().path_join("roundtrip.cfg")) == OK, "archive exact 0:3 envelope bytes for reader")
	_expect(_flow.export_persistable_snapshot().is_empty(), "ordinary COMBAT remains non-exportable")
	_flow.set("_phase", 2)
	_expect(_flow.export_persistable_snapshot().is_empty(), "ROUTE_AIM remains non-exportable")
	var invalid: Dictionary = loaded.snapshot.duplicate(true)
	invalid.combat_checkpoint.score.erase("entry_ember_max")
	_expect(not bool(Codec.new().encode(_session, invalid, loaded.generation + 1).ok), "missing entry max is rejected")
	invalid = loaded.snapshot.duplicate(true)
	invalid.combat_checkpoint.owners.state.erase("mythic_item_runtime.revival_state")
	_expect(not bool(Codec.new().encode(_session, invalid, loaded.generation + 1).ok), "missing once owner is rejected")
	invalid = loaded.snapshot.duplicate(true)
	invalid.combat_checkpoint.owners.state["active_item_runtime.effect_controller"].campfires[0].rect["$combat_rect2"] = [1.0]
	_expect(not bool(Codec.new().encode(_session, invalid, loaded.generation + 1).ok), "malformed installed geometry is rejected before restoration")
	print("S5_DISK_WRITE score=0:3 generation=%d pid=%d ember=%d" % [loaded.generation, OS.get_process_id(), run.ember_current])
	_flow.set("_phase", 0)
	for terminal in ["victory", "defeat"]:
		var score: Object = _deps.score_state
		score.force_score(score.get_current_victory_goal() - 1 if terminal == "victory" else 0, 3 if terminal == "victory" else score.get_loss_goal() - 1)
		if score.is_ember_mode() and terminal == "defeat": run.ember_current = 1
		ScoreEvents.new().handle_score_event("player" if terminal == "victory" else "boss", _deps, {})
		var deadline := Time.get_ticks_msec() + 15000
		while _service.is_dirty() and Time.get_ticks_msec() < deadline: await create_timer(0.01).timeout
		_expect(not _service.is_dirty(), "terminal score durable " + terminal)
		_expect(_deps.scoreboard_state.update_scoreboard(100.0) == Scoreboard.UPDATE_RESET_GAME, "terminal writer never releases serve " + terminal)
		_expect(DirAccess.copy_absolute(_service.get_save_path(), OS.get_user_data_dir().path_join(terminal + ".cfg")) == OK, "archive terminal envelope " + terminal)
	await _verify_capture_lifetime()


func _verify_capture_lifetime() -> void:
	# Destructive barrier checks have their own slot; the fresh reader below
	# continues to use the original checkpoint.cfg and its existing generations.
	var original_path: String = _service.get_save_path()
	var isolated_path := OS.get_user_data_dir().path_join("capture_lifetime.cfg")
	_expect(DirAccess.copy_absolute(original_path, isolated_path) == OK, "lifetime slot isolated from fresh reader")
	var original_store := Store.new()
	original_store.set_save_path(original_path)
	var original_image: Dictionary = original_store.load()
	_expect(_service.set_save_path(isolated_path), "lifetime writer uses separate private slot")
	_expect(_service.adopt_loaded_snapshot(original_image.snapshot, original_image.generation), "lifetime writer adopts matching base")
	var gate: RefCounted = _flow.combat_checkpoint_gate
	var node_id: String = _flow.get("_current_node_id")
	var stage: int = _owner.current_stage
	var player: int = _deps.score_state.player_score
	var boss: int = _deps.score_state.boss_score
	var boundary_steps := {"node": 2, "stage": 3, "score": 4, "graph": 5, "scoreboard": 6, "run": 7, "reset": 8}
	var run_id: String = _flow.get_ember_run_state().get_run_id()
	for boundary: String in boundary_steps:
		gate.begin_entry(_encounter)
		_deps.scoreboard_state.active = true # Model the production score-wait prerequisite.
		var before: int = _service.get_status().accepted_requests
		_expect(gate.accepted_score(_flow, _owner, _registry), "live capture queued before " + boundary)
		_expect(gate.filter_result(1) == 0, "queued capture cannot reuse preceding durable receipt")
		for frame in range(180):
			await process_frame
			_service.poll()
			if int(gate.get("_capture_step")) >= int(boundary_steps[boundary]): break
		_expect(_service.get_status().capture_pending and int(gate.get("_capture_step")) == int(boundary_steps[boundary]), "partial capture exists at selected stage before invalidating " + boundary)
		if boundary == "node": _flow.set("_current_node_id", node_id + "_changed")
		elif boundary == "stage": _owner.current_stage = stage + 1
		elif boundary == "score": _deps.score_state.force_score(player, boss + 1)
		elif boundary == "graph": _flow.set("_graph_sync_revision", int(_flow.get("_graph_sync_revision")) + 1)
		elif boundary == "scoreboard": _deps.scoreboard_state.active = false
		elif boundary == "run": _flow.get_ember_run_state().set("_run_id", run_id + "_changed")
		else: gate.detach_scene()
		await process_frame
		await process_frame
		_service.poll()
		_expect(_service.get_status().accepted_requests == before, "changed/reset boundary cannot submit stale live capture " + boundary)
		if boundary != "reset":
			_expect(gate.is_dirty() and gate.failure_reason == "combat_capture_boundary_changed" and gate.filter_result(1) == 0, "invalid boundary fails closed " + boundary)
		_flow.set("_current_node_id", node_id)
		_owner.current_stage = stage
		_deps.score_state.force_score(player, boss)
		_deps.scoreboard_state.active = true
		_flow.get_ember_run_state().set("_run_id", run_id)

	gate.begin_entry(_encounter)
	_expect(gate.accepted_score(_flow, _owner, _registry), "real live capture queued before immediate shutdown")
	var drained: Dictionary = _service.drain_scene_exit()
	var store := Store.new()
	store.set_save_path(_service.get_save_path())
	var loaded: Dictionary = store.load()
	_expect(not drained.dirty and loaded.found and loaded.snapshot.combat_checkpoint.score.boss == boss, "immediate graceful drain preserves real pending score on disk")
	gate.filter_result(1)
	gate.begin_entry(_encounter)
	_expect(gate.accepted_score(_flow, _owner, _registry), "live capture queued before run discard")
	var deletion: Dictionary = _service.request_delete(_flow.get_ember_run_state().get_run_id())
	_expect(deletion.accepted and gate.failure_reason == "combat_capture_deleted", "run discard cancels real gate capture")
	var deadline := Time.get_ticks_msec() + 15000
	while _service.is_dirty() and Time.get_ticks_msec() < deadline: await create_timer(0.01).timeout
	gate.set_clock_for_tests(int(gate.get("_deadline_usec")) + 1)
	gate.poll_wait()
	gate.retry_wait()
	gate.poll_wait()
	await process_frame
	await process_frame
	_expect(deletion.completion.is_durable() and not store.load().found and gate.filter_result(1) == 0, "late poll/retry cannot resurrect deleted run or open serve")
	gate.begin_entry(_encounter)
	gate.set_clock_for_tests(-1)
	_expect(_service.set_save_path(original_path), "restore reader slot after lifetime checks")
	_expect(_service.adopt_loaded_snapshot(original_image.snapshot, original_image.generation), "restore reader generation after lifetime checks")
	print("S5_DEFER_LIFETIME node+stage+score+reset+graceful_drain+delete_barrier checked")


func _read() -> void:
	var manifest := ConfigFile.new()
	_expect(manifest.load("user://manifest.cfg") == OK, "writer manifest read from disk")
	_expect(int(manifest.get_value("writer", "pid")) != OS.get_process_id(), "fresh process PID differs from writer")
	var store := Store.new()
	store.set_save_path(OS.get_user_data_dir().path_join("roundtrip.cfg"))
	var loaded: Dictionary = store.load()
	_expect(bool(loaded.found), "new process decodes disk slot")
	if not bool(loaded.found): return
	_session = loaded.session
	var snapshot: Dictionary = loaded.snapshot
	var entry := ResumeEntry.new()
	_expect(bool(entry.inspect_slot(OS.get_user_data_dir().path_join("roundtrip.cfg")).found), "menu entry inspects combat slot")
	_expect(entry.install(root.get_node("GameSelectionState")), "menu entry installs session and durable base")
	_expect(_service.get_durable_snapshot().generation == loaded.generation, "resume adopts exact loaded generation")
	if _reverse == "entry_max": snapshot.combat_checkpoint.score.erase("entry_ember_max")
	_prepare_runtime(int(snapshot.combat_checkpoint.encounter.stage))
	var checkpoint: Dictionary = snapshot.combat_checkpoint
	# Legacy version-1 saves carry retired dice data; decoding remains valid.
	var retired_dice: Dictionary = checkpoint.owners.state["runtime_perk_state._mystic_dice_runtime_state._state"]
	retired_dice["use_count"] = 17
	retired_dice["revision"] = 9
	for iteration in range(2):
		_expect(_flow.prepare_resume_snapshot(snapshot, _owner, _registry), "production prepare checkpoint resume")
		_expect(_flow.get_run_stats_snapshot() == checkpoint.live_snapshot.run_stats, "fresh process restores complete run stats")
		if _reverse == "entry_max": return
		_expect(_flow.activate_prepared_resume(Callable(self, "_route"), Callable(), Callable()), "production COMBAT activation dispatches encounter")
		# Match loading resets scores/build before finalization; no score replay.
		_deps.score_state.reset()
		_deps.round_state.reset_game()
		var loader := LoadingDriver.new()
		loader.set("_stage_transition_loading_active", true)
		loader.call("_finish_stage_transition_loading", _owner, _registry)
		_expect(not _flow.combat_checkpoint_gate.has_restore() and not bool(loader.get("_stage_transition_loading_active")), "production loading finalizer installs checkpoint before releasing loading")
		_expect(loader.fresh_intros == 0 and loader.bgm_starts == 1, "resume skips fresh intro and starts battle BGM once")
		if _reverse == "order": _deps.score_state.configure_ember_goal(9, 5)
		if _reverse == "replay": ScoreEvents.new().handle_score_event("boss", _deps, {})
		_expect(_deps.score_state.player_score == 0 and _deps.score_state.boss_score == 3, "fresh restored score remains 0:3")
		_expect(_flow.get_ember_run_state().ember_current == manifest.get_value("writer", "ember"), "repeat resume never decrements ember")
		_expect(_registry.get_instance("ember_run_life_state").entry_ember_max == manifest.get_value("writer", "entry_max"), "entry max preserved")
		var retired_runtime: Object = _registry.get_instance("runtime_perk_state")
		_expect(int(retired_runtime.get_mystic_dice_snapshot().get("use_count", -1)) == 0, "A6 legacy dice checkpoint ignored on every resume")
		_expect(not retired_runtime.begin_mystic_dice_active_item(_owner, _registry), "A6 resumed save cannot open dice modal")
		var active: Object = _registry.get_instance("active_item_runtime")
		if _reverse == "consumption": active.effect_controller.doping_potion_use_count = 0
		_expect(active.effect_controller.doping_potion_use_count == 4, "doping use count not restored to unused")
		_expect(int(active.get_debug_item_counts(_owner).get("doping_potion", 0)) == 0, "consumed inventory slot does not return")
		_expect(active.effect_controller.campfires.size() == 1 and active.effect_controller.campfires[0].rect is Rect2, "installed campfire geometry roundtrips through combat-only data codec")
		_expect(active.effect_controller.trampolines.size() == 1 and active.effect_controller.trampolines[0].rect is Rect2, "installed trampoline geometry survives")
		var derived_width: float = active.effect_controller.get_player_paddle_width(float(_owner.get("runtime_paddle_base_width")) * float(_owner.get("runtime_paddle_scale")) * float(_registry.get_instance("mythic_item_runtime").get_player_paddle_scale()))
		_expect(is_equal_approx(float(_owner.get("player_paddle_width")), derived_width), "restored permanent item scale reaches collision owner before serve")
		var guardian: Object = _registry.get_instance("lingpet_egg_runtime")
		_expect(is_equal_approx(float(guardian.get("_companion_skill_states")[0].cooldown), 12.5), "active guardian cooldown captures live state beyond stale per-pet store")
		_expect(guardian.get("_companion_skill_persistence").trigger_count == 3, "guardian consumed skill count restored")
		_expect(is_equal_approx(float(_registry.get_instance("dalji_vision_chosik_state").cooldown_remaining), 8.0), "common vision cooldown is not reset to unused")
		_expect(_registry.get_instance("runtime_perk_state").get("_mystic_dice_runtime_state").get_state().use_count == 0, "retired dice use count ignored")
		var runtime: Object = _registry.get_instance("runtime_perk_state")
		_expect(runtime.get_perk_fusion_snapshot().records.size() == 1 and runtime.get_perk_fusion_slot_reduction() == 1, "nonempty fusion records and folded slot survive fresh process")
		_expect(runtime.get_perk_fusion_display_projection().entries.size() == 1, "restored fusion reaches production display projection")
		var skills: Object = _registry.get_instance("smasher_skill_state")
		if _reverse == "clock": skills.cooldowns.s5_probe.start_msec = 999999999
		var remaining: float = skills.get_cooldown_remaining("s5_probe", Time.get_ticks_msec(), 20.0)
		_expect(remaining > 0.0 and remaining <= 1.0 and int(skills.cooldowns.s5_probe.start_msec) <= Time.get_ticks_msec(), "relative cooldown rebased to new clock")
		if _reverse == "export": _flow.set("_phase", 1)
		_expect(_flow.export_persistable_snapshot().is_empty(), "resume does not broaden general COMBAT export")
		_expect(_deps.scoreboard_state.update_scoreboard(100.0) == Scoreboard.UPDATE_START_SERVE, "restored boundary opens serve through scoreboard")
		print("S5_DISK_READ iteration=%d score=%d:%d ember=%d sequence=%d" % [iteration, _deps.score_state.player_score, _deps.score_state.boss_score, _flow.get_ember_run_state().ember_current, checkpoint.sequence])
	if _reverse.is_empty():
		var before_ember: int = _flow.get_ember_run_state().ember_current
		ScoreEvents.new().handle_score_event("boss", _deps, {})
		var deadline := Time.get_ticks_msec() + 15000
		while _service.is_dirty() and Time.get_ticks_msec() < deadline: await create_timer(0.01).timeout
		_expect(not _service.is_dirty(), "first new score after fresh resume becomes durable")
		_expect(_deps.score_state.boss_score == 4 and _flow.get_ember_run_state().ember_current == before_ember - (1 if Flags.is_ember_rules_enabled() else 0), "only the new score consumes one new Ember")
		_expect(_deps.scoreboard_state.update_scoreboard(100.0) == Scoreboard.UPDATE_START_SERVE, "resumed battle can continue through next durable gate")
	_test_terminal()
	_test_boss_once()
	_test_consumed_boss_reaction()
	_test_character_consumption()
	await process_frame


func _route(encounter: Dictionary) -> void:
	_expect(not encounter.is_empty(), "same saved encounter routed without a new node choice")


func _test_terminal() -> void:
	for side in ["victory", "defeat"]:
		var store := Store.new()
		store.set_save_path(OS.get_user_data_dir().path_join(side + ".cfg"))
		var loaded: Dictionary = store.load()
		_expect(bool(loaded.found), "fresh process decodes terminal envelope " + side)
		if not bool(loaded.found): continue
		_expect(_flow.prepare_resume_snapshot(loaded.snapshot, _owner, _registry), "terminal checkpoint prepares " + side)
		_expect(_flow.activate_prepared_resume(Callable(self, "_route"), Callable(), Callable()), "terminal checkpoint routes saved encounter " + side)
		var loader := LoadingDriver.new()
		loader.call("_finish_stage_transition_loading", _owner, _registry)
		if _reverse == "terminal": _deps.scoreboard_state.pending_game_reset = false
		var result: int = _deps.scoreboard_state.update_scoreboard(100.0)
		_expect(result == Scoreboard.UPDATE_RESET_GAME, "terminal routes settlement/reward, no serve " + side)
		var driver := TerminalDriver.new()
		driver.apply_scoreboard_update_result(result, _registry, _owner, Callable(), Callable(self, "_unexpected_serve"))
		_expect(driver.destinations == [side], "production result branch reaches correct terminal owner " + side)
		_expect(ScoreCheckpoint.Score.boss_phase_trigger_score(_deps.score_state.get_snapshot()) == -1 or not _deps.score_state.is_ember_mode(), "GRT-053 terminal suppresses new boss phase " + side)


func _unexpected_serve() -> void:
	_expect(false, "terminal attempted to reset ball for a new serve")


func _test_boss_once() -> void:
	for stage in range(1, 8):
		_prepare_runtime(stage)
		var data := Owners.capture(_owner, _registry, stage, "smasher")
		_expect(Owners.validate(data), "complete logical boss manifest stage " + str(stage))
		if data.is_empty(): continue
		if stage == 1:
			_expect(not data.state.has(Owners.RETIRED_SANJEOK_OWNER), "new checkpoint omits retired Sanjeok field")
			var retired := data.duplicate(true)
			retired.state[Owners.RETIRED_SANJEOK_OWNER] = {"cooldown_remaining_frames": 1234.0}
			_expect(Owners.validate(retired), "live-session Sanjeok field remains readable")
			_expect(Owners.restore(retired, _owner, _registry), "retired Sanjeok owner is not required for restore")
			retired.state[Owners.RETIRED_SANJEOK_OWNER].cooldown_remaining_frames = -1.0
			_expect(not Owners.validate(retired), "invalid retired cooldown rejected")
			retired.state[Owners.RETIRED_SANJEOK_OWNER] = {"unknown_field": 0.0}
			_expect(not Owners.validate(retired), "unknown retired fields rejected")
			retired.state[Owners.RETIRED_SANJEOK_OWNER] = {"cooldown_remaining_frames": 1234.0}
			retired.state["unknown_owner"] = {}
			_expect(not Owners.validate(retired), "unknown owner remains rejected")
		for path: String in Owners.STAGES[stage]:
			var target := Owners.resolve(path, _owner, _registry)
			for field: String in str(Owners.STAGES[stage][path]).split(" "):
				if typeof(target.get(field)) == TYPE_BOOL:
					target.set(field, true)
		var consumed := Owners.capture(_owner, _registry, stage, "smasher")
		for path: String in Owners.STAGES[stage]:
			var target := Owners.resolve(path, _owner, _registry)
			for field: String in str(Owners.STAGES[stage][path]).split(" "):
				if typeof(target.get(field)) == TYPE_BOOL: target.set(field, false)
		_expect(Owners.restore(consumed, _owner, _registry), "boss owner image restores stage " + str(stage))
		if _reverse == "boss" and stage == 2: _registry.get_instance("stage2_boss_skill_state").arachne_state.rage_triggered = false
		for path: String in Owners.STAGES[stage]:
			var target := Owners.resolve(path, _owner, _registry)
			for field: String in str(Owners.STAGES[stage][path]).split(" "):
				if typeof(target.get(field)) == TYPE_BOOL: _expect(bool(target.get(field)), "once receipt restored " + path + "." + field)


func _test_character_consumption() -> void:
	for character: String in Owners.CHARACTERS:
		_owner.set("selected_character_type", character)
		_expect(Owners.prepare(_registry, 1, character), "character owner prepare " + character)
		var weapons: Object = _registry.get_instance("commando_weapon_controller")
		if character == "soldier":
			weapons.unlock_permanent_weapon("net_gun")
			weapons.set_current_weapon("net_gun")
			weapons.consume_current_weapon_ammo(3)
			weapons.add_rental_weapon("bazooka", 1, 1, false, false)
		var data := Owners.capture(_owner, _registry, 1, character)
		_expect(Owners.validate(data), "all selected-character required owners captured " + character)
		if character == "soldier": weapons.refill_weapon_to_max("net_gun")
		_expect(Owners.restore(data, _owner, _registry), "selected-character image restores " + character)
		if character == "soldier":
			_expect(weapons.get_weapon_data("net_gun").ammo_current == 1, "spent weapon charges stay spent")
			_expect(weapons.get_weapon_data("bazooka").ammo_current == 1, "rental ammo remains without stage refill")


func _test_consumed_boss_reaction() -> void:
	_prepare_runtime(2)
	var arachne: Object = _registry.get_instance("stage2_boss_skill_state").arachne_state
	arachne.rage_triggered = false
	arachne.rage_pending = false
	var score := ScoreCheckpoint.Score.new()
	if Flags.is_ember_rules_enabled(): score.configure_ember_goal(9, 7)
	score.force_score(4, 0)
	arachne.handle_score_event("player", score.get_snapshot())
	_expect(arachne.rage_triggered and arachne.rage_pending, "production boss score reaction consumes once opportunity")
	arachne.rage_pending = false # The old intro already ran before this boundary.
	var consumed := Owners.capture(_owner, _registry, 2, "smasher")
	arachne.rage_triggered = false
	_expect(Owners.restore(consumed, _owner, _registry), "consumed production boss reaction image restores")
	arachne.handle_score_event("player", score.get_snapshot())
	_expect(not arachne.rage_pending, "same production score reaction cannot reserve consumed rage twice")


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)


func _has_absolute_history_clock(value: Variant) -> bool:
	if value is Dictionary:
		for key: Variant in value:
			if str(key) == "msec" and value[key] != 0: return true
			if _has_absolute_history_clock(value[key]): return true
	elif value is Array:
		for entry: Variant in value:
			if _has_absolute_history_clock(entry): return true
	return false

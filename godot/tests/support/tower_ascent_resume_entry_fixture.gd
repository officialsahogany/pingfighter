extends SceneTree

const SaveFixture := preload("res://tests/support/tower_ascent_run_save_fixture.gd")
const Ports := preload("res://tests/support/tower_ascent_run_save_fanout_fixture.gd")
const AsyncFixture := preload("res://tests/support/tower_ascent_run_save_async_fixture.gd")
const EventFixture := preload("res://tests/support/tower_scripted_event_test_fixture.gd")
const EventCatalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")
const EventNode := preload("res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd")
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Store := preload("res://scripts/tower_ascent/tower_ascent_run_save_store.gd")
const Codec := preload("res://scripts/tower_ascent/tower_ascent_run_save_codec.gd")
const Entry := preload("res://scripts/tower_ascent/tower_ascent_resume_entry.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Startup := preload("res://scripts/core/battle_scene_selection_startup_lifecycle.gd")
const Intro := preload("res://scripts/core/battle_scene_stage_intro_flow_lifecycle.gd")
const Tooltip := preload("res://scripts/core/battle_scene_skill_tooltip_driver.gd")
const Plaza := preload("res://scripts/plaza/plaza_save_store.gd")
const Scripts := preload("res://scripts/core/battle_entry_script_prewarm.gd")
const RollbackFixture := preload("res://tests/tower_ascent_restore_validator_smoke.gd")
const RewardFixture := preload("res://tests/tower_reward_pick_smoke.gd")
const Loot := preload("res://scripts/core/victory_loot_phase_state.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const ProductionEventDriver := preload("res://scripts/core/battle_scene_match_event_driver.gd")

var _failures: Array[String] = []
var _checks := 0
var _mode := ""
var _token := ""
var _private := ""
var _writer_pid := 0
var _reverse := ""


class MatchDriver:
	extends "res://scripts/core/battle_scene_match_flow_driver.gd"
	var destinations: Array[String] = []
	func _change_to_scene(_owner: Object, scene_path: String) -> void:
		destinations.append(scene_path)


class EventDriver:
	extends RefCounted
	var encounters: Array[Dictionary] = []
	var resets := 0
	var gauntlet_plans: Array[Dictionary] = []
	func reset_after_stage_clear_result(_owner: Object, _registry: Object) -> void: resets += 1
	func begin_tower_boss_transition(_owner: Object, _registry: Object, encounter: Dictionary, plan: Dictionary = {}) -> bool:
		encounters.append(encounter.duplicate(true))
		if not plan.is_empty(): gauntlet_plans.append(plan.duplicate(true))
		return true


class Audio:
	extends RefCounted
	var loop_stops := 0
	var starts := 0
	var playing := false
	func stop_dash_delay() -> void: loop_stops += 1
	func prewarm_bgm(_id: String) -> bool: return true
	func play_bgm(_id: String) -> bool:
		starts += 1
		playing = true
		return true
	func stop_bgm() -> void: playing = false


class IntroState:
	extends RefCounted
	var _stage_landing_intro_started := false
	var _battle_initialized := true


class ResetProbe:
	extends RefCounted
	var match_only := 0
	var stage_advance := 0
	func reset_for_continue(_owner: Object, _registry: Object, _input: Callable, _ball: Callable) -> void: match_only += 1
	func reset_for_stage_transition(_owner: Object, _registry: Object, _input: Callable, _ball: Callable) -> void: stage_advance += 1


class Menu:
	extends "res://scripts/ui/main_menu_scene.gd"
	var fresh_entries := 0
	# Retain the real confirmation, coordinator and durable-wait path. Replace
	# only the final scene-transition endpoint so this seal can inspect the result.
	func _start_character_select_entry_transition() -> void:
		if OS.get_environment("S4_REVERSE") == "permanent":
			var file := FileAccess.open("user://tower_ascent_unlocks.cfg", FileAccess.WRITE)
			file.store_string("erased by broken new journey")
			file.close()
		fresh_entries += 1
	func broken_cancel() -> void:
		get_node("/root/GameSelectionState").tower_map_seed += 1


class PrematureService:
	extends "res://tests/support/tower_ascent_run_save_async_fixture.gd".Service
	func request_snapshot(snapshot: Dictionary, session: Dictionary, source_scene: Node = null) -> Dictionary:
		var admitted := super.request_snapshot(snapshot, session, source_scene)
		if bool(admitted.get("accepted", false)): admitted.completion.update("durable")
		return admitted


class BrokenAudio:
	extends RefCounted
	func prewarm_bgm(_id: String) -> bool: return false
	func stop_bgm() -> void: pass


class FailureRegistry:
	extends "res://tests/tower_ascent_restore_validator_smoke.gd".Registry
	var broken_audio := BrokenAudio.new()
	func get_instance(key: String) -> Object:
		return broken_audio if key == "game_audio" else super.get_instance(key)


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--s4-mode="): _mode = argument.trim_prefix("--s4-mode=")
		if argument.begins_with("--s4-token="): _token = argument.trim_prefix("--s4-token=")
	_private = OS.get_user_data_dir().replace("\\", "/")
	_reverse = OS.get_environment("S4_REVERSE")
	# Fail before all fixture, menu, store and owner calls if isolation failed.
	if not _token.begins_with("tower_s4_") or not _private.ends_with("/" + _token):
		push_error("S4 private user directory guard rejected the child")
		quit(1)
		return
	call_deferred("_run")


func _run() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	print("S4_CHILD_BEGIN mode=%s pid=%d private=%s" % [_mode, OS.get_process_id(), _private])
	if _mode == "write":
		_write_snapshots()
	elif _mode == "read":
		var manifest := ConfigFile.new()
		_expect(manifest.load("user://manifest.cfg") == OK, "manifest read from disk")
		_writer_pid = int(manifest.get_value("writer", "pid", 0))
		_expect(_writer_pid > 0 and _writer_pid != OS.get_process_id(), "writer and reader are different fresh processes")
		if _reverse in ["", "disk", "seed", "plaza", "prewarm"]:
			for phase in ["NODE_MODAL", "MAP_TRANSITION", "COMBAT", "RUN_SETTLEMENT", "INITIAL_MAP", "GAUNTLET"]:
				await _read_boundary(phase)
		if _reverse in ["", "victory"]: await _verify_event_victory()
		if _reverse in ["", "fallback"]: await _verify_failure()
		if _reverse in ["", "permanent", "cancel"]: await _verify_menu()
		if _reverse in ["", "durable"]: await _verify_durable()
		_expect(_reverse in ["", "disk", "seed", "plaza", "prewarm", "victory", "fallback", "permanent", "cancel", "durable"], "reverse fixture name recognized")
	else:
		_expect(false, "known child mode")
	Flags.debug_clear_vertical_slice_override()
	print("S4_CHILD_CHECKS mode=%s assertions=%d failures=%s ember=%s reverse=%s" % [_mode, _checks, JSON.stringify(_failures), OS.get_environment("TOWER_ASCENT_EMBER_RULES"), _reverse])
	print("S4_CHILD_DONE mode=%s failures=%d" % [_mode, _failures.size()])
	quit(0 if _failures.is_empty() else 1)


func _write_snapshots() -> void:
	var fixture := SaveFixture.new()
	var snapshots := fixture.build(_private)
	for failure in fixture.failures: _expect(false, failure)
	for phase: String in snapshots:
		var store := Store.new()
		store.set_save_path(_slot(phase))
		var snapshot: Dictionary = snapshots[phase]
		var result: Dictionary = store.save(fixture.session(snapshot), snapshot)
		_expect(bool(result.ok), "durable fixture written: " + phase)
		print("S4_DISK_WRITE phase=%s generation=%d pid=%d" % [phase, int(result.get("generation", 0)), OS.get_process_id()])
	var event_flow := Flow.new()
	_install_event_descriptor(event_flow)
	event_flow.set_record_store_path_for_tests(_private.path_join("victory_writer_records.cfg"))
	_expect(event_flow.restore_snapshot(snapshots.COMBAT), "victory source restores unresolved disk payload")
	_expect(event_flow.get("_scripted_event_node").prepare_combat_victory(event_flow.get_current_node_id(), {"gold": 17, "muhon": 3}), "production event marks victory pending")
	var victory := event_flow.export_persistable_snapshot()
	var victory_store := Store.new()
	victory_store.set_save_path(_slot("EVENT_VICTORY"))
	_expect(bool(victory_store.save(fixture.session(victory), victory).ok), "victory-pending snapshot committed by writer")
	event_flow.call("_reset_runtime_state")
	var initial := Flow.new()
	var registry := Ports.registry(_private)
	registry.instances.game_audio = Audio.new()
	initial.set_record_store_path_for_tests(_private.path_join("initial_records.cfg"))
	_expect(initial.prepare_new_run_map(null, {"map_seed": 771122, "current_stage": 1, "registry": registry}), "initial map prepared by production")
	_expect(initial.begin_new_run_map(null, Callable(), {"registry": registry}), "initial map opened by production")
	var initial_snapshot := initial.export_persistable_snapshot()
	var initial_store := Store.new()
	initial_store.set_save_path(_slot("INITIAL_MAP"))
	_expect(bool(initial_store.save(fixture.session(initial_snapshot), initial_snapshot).ok), "initial fullscreen map committed")
	initial.call("_reset_runtime_state")
	registry.instances.clear()
	var gauntlet := Flow.new()
	gauntlet.set_record_store_path_for_tests(_private.path_join("gauntlet_records.cfg"))
	_expect(gauntlet.begin_vertical_slice(null, Callable(), {"map_seed": 771122}), "gauntlet graph begins")
	gauntlet.call("_activate_graph_phase", 1)
	for node: Dictionary in gauntlet.get_graph_nodes():
		if int(node.get("floor", 0)) == 11 and bool(node.get("gatekeeper", false)):
			gauntlet.set("_current_node_id", str(node.id))
			gauntlet.set("_route_source_node_id", str(node.id))
			gauntlet.set("_route_target_ids", gauntlet.call("_outgoing_target_ids", str(node.id)))
			gauntlet.call("_refresh_route_target_cache")
			break
	_expect(bool(gauntlet.begin_floor_eleven_gauntlet("s4:gauntlet").accepted), "gauntlet starts real sequence")
	_expect(bool(gauntlet.resolve_gauntlet_victory(Callable(), null, null, "s4:gauntlet:win").accepted), "gauntlet reaches stable transition")
	var gauntlet_snapshot := gauntlet.export_persistable_snapshot()
	var gauntlet_store := Store.new()
	gauntlet_store.set_save_path(_slot("GAUNTLET"))
	_expect(bool(gauntlet_store.save(fixture.session(gauntlet_snapshot), gauntlet_snapshot).ok), "gauntlet transition committed")
	gauntlet.call("_reset_runtime_state")
	var manifest := ConfigFile.new()
	manifest.set_value("writer", "pid", OS.get_process_id())
	_expect(manifest.save("user://manifest.cfg") == OK, "writer manifest durable")


func _read_boundary(phase: String) -> void:
	var before_checks := _checks
	var before_failures := _failures.size()
	var entry := Entry.new()
	if _reverse != "disk": entry.inspect_slot(_slot(phase))
	_expect(entry.has_save(), "validated disk load: " + phase)
	if not entry.has_save(): return
	var snapshot := entry.get_snapshot()
	var session := entry.get_session()
	var selection := root.get_node("GameSelectionState")
	selection.tower_resume_entry = null
	var seed_before := int(session.tower_map_seed)
	# Stale commands from a cancelled entry must not override a disk resume.
	selection.set("_tower_start_card_entry_requested", true)
	selection.request_character_prologue_entry()
	selection.request_online_match({"mode": "host"})
	_expect(entry.install(selection), "session installed before bootstrap: " + phase)
	if _reverse == "seed": selection.request_tower_start_card_entry()
	_expect(selection.tower_map_seed == seed_before, "resume never rerolls seed")
	_expect([selection.peek_tower_start_card_entry_request(), selection.get("_character_prologue_entry_requested"), selection.skip_battle_logo_once] == [false, false, false], "consumed flags cleared instead of replayed")
	_expect(not selection.has_pending_online_match_request(), "stale online request cannot steal resume bootstrap")
	var owner := Ports.owner()
	for key in ["selected_character_id", "selected_runtime_character_id", "selected_character_name", "stage1_boss_variant", "stage_boss_variant", "ai_mode"]:
		owner.values[key] = ""
	owner.values.merge({"boss_paddle_width": 100.0, "boss_hitbox_height": 40.0, "ball_vel": Vector2(2, 8), "player_collision_cooldown": 0.0}, true)
	root.add_child(owner)
	var plaza := Plaza.new()
	plaza.apply_stage_clear_progress(1, 3703, true)
	var gold := plaza.get_plaza_gold()
	var ap := plaza.get_ap_current()
	if _reverse == "plaza": selection.tower_resume_entry = null
	Startup.new().apply_selection_state(owner)
	if _reverse == "plaza": selection.tower_resume_entry = entry
	var after_plaza := Plaza.new()
	_expect(after_plaza.get_plaza_gold() == gold and after_plaza.get_ap_current() == ap, "stage-one resume preserves plaza gold and AP")
	_expect(owner.values.stage1_boss_variant == session.stage1_boss_variant, "saved boss variant preserved before warmup")
	var normal_keys := Scripts.collect_script_requests(str(session.runtime_character_id), int(session.stage_id))
	var resume_character := str(selection.runtime_character_id) if _reverse != "prewarm" else "viper"
	_expect(normal_keys == Scripts.collect_script_requests(resume_character, int(selection.stage_id)), "normal and resume prewarm keys match")
	var registry := Ports.registry(_private)
	registry.instances["battle_scene_skill_tooltip_driver"] = Tooltip.new()
	var audio := Audio.new()
	registry.instances["game_audio"] = audio
	var events := EventDriver.new()
	registry.instances["battle_scene_match_event_driver"] = events
	var driver := MatchDriver.new()
	registry.instances["battle_scene_match_flow_driver"] = driver
	var tower := Flow.new()
	tower.set("_route_serve_runtime", Ports.RouteServe.new())
	tower.set_record_store_path_for_tests(_private.path_join("reader_records_" + phase + ".cfg"))
	if phase == "COMBAT": _install_event_descriptor(tower)
	registry.instances["tower_ascent_flow_owner"] = tower
	var deadline := Time.get_ticks_msec() + 90000
	while not entry.prepare_step(tower, owner, registry) and Time.get_ticks_msec() < deadline:
		await process_frame
	_expect(entry.state == "ready", "prepared under shared loading gate: " + phase + " " + entry.failure_reason)
	_expect(not tower.is_active() and events.encounters.is_empty(), "preparation does not activate or dispatch")
	if entry.state == "ready":
		var intro_state := IntroState.new()
		Intro.new().begin_stage_landing_intro(intro_state, owner, registry, Callable(registry, "get_instance"), Callable(registry, "get_cached_instance"))
		_expect(entry.activation_count == 1 and entry.state == "active", "activation exactly once before new-run entry")
		_expect(intro_state._stage_landing_intro_started, "normal stage intro suppressed")
		_expect(tower.get_map_seed() == seed_before and tower.get_current_node_id() == str(snapshot.current_node_id), "disk graph cursor preserved")
		if phase != "COMBAT":
			_expect(tower.blocks_battle_physics(), "restored modal blocks physics")
			_expect(registry.instances.runtime_perk_state.get("_skill_cooldown_pause").is_active(), "real skill/item cooldown pause owner entered")
			_expect(audio.loop_stops > 0 and audio.playing, "loop cleanup and warmed node BGM restart")
		match phase:
			"INITIAL_MAP":
				_expect(tower.is_map_overlay_active(), "initial boundary restores fullscreen map presentation")
				for _frame in range(100):
					tower.call("_mark_new_run_map_visible")
					tower.update_selective(0.1, owner)
				var close := InputEventKey.new()
				close.keycode = KEY_ESCAPE
				close.pressed = true
				tower.handle_input(close)
				for _frame in range(100): tower.update_selective(0.1, owner)
				_expect(not tower.is_map_overlay_active() and events.encounters.size() == 1, "initial map close dispatches its original first encounter")
			"GAUNTLET":
				var confirm := InputEventKey.new()
				confirm.keycode = KEY_ENTER
				confirm.pressed = true
				var plan: Dictionary = tower.get("_gauntlet_state").build_transition_plan()
				tower.handle_input(confirm)
				_expect(events.encounters.size() == 1 and events.encounters[0].boss_slot_id == plan.opponent.slot_id, "gauntlet callback starts saved next opponent")
				_expect(events.gauntlet_plans == [plan], "gauntlet reset plan preserved by callback")
				_expect(driver.destinations.is_empty() and events.resets == 0, "gauntlet callback is distinct from settlement and route reset")
				var probe := ResetProbe.new()
				registry.instances.battle_scene_match_flow_driver = probe
				var actual_transition := ProductionEventDriver.new()
				actual_transition.set("_tower_transition_encounter", {"resume_gauntlet_plan": plan})
				actual_transition.call("_reset_match_for_stage_transition", owner, registry)
				_expect(probe.match_only == 1 and probe.stage_advance == 0, "actual gauntlet loader uses match-only reset without mythic stage advance")
			"NODE_MODAL":
				var escape := InputEventKey.new()
				escape.keycode = KEY_ESCAPE
				escape.pressed = true
				_expect(tower.handle_input(escape), "restored node accepts close input")
				_expect(tower.get_phase_name() == "ROUTE_AIM", "node continues to functioning route aim after close")
			"MAP_TRANSITION":
				for _step in range(240): tower.update_selective(0.1, owner)
				_expect(tower.get_phase_name() != "MAP_TRANSITION", "saved map transition reaches its target")
			"COMBAT":
				_expect(events.encounters.size() == 1, "unresolved event resumes through route callback once")
				if events.encounters.size() == 1:
					_expect(str(events.encounters[0].encounter_id) == "s1-event", "disk event identity reaches encounter loader")
			"RUN_SETTLEMENT":
				# S6 confirms through the live scene's writer and waits for its
				# durable tombstone before the existing menu callback can run.
				current_scene = owner
				var service := root.get_node("TowerRunSaveCoordinator")
				_expect(service.set_save_path(_slot(phase)), "settlement coordinator uses resumed private slot")
				var confirm := InputEventKey.new()
				confirm.keycode = KEY_ENTER
				confirm.pressed = true
				_expect(tower.handle_input(confirm), "settlement confirmation consumed")
				await _wait_clean(service)
				await process_frame
				_expect(driver.destinations == ["res://scenes/main_menu.tscn"], "settlement callback exits to menu once")
				_expect(events.resets == 0 and events.encounters.is_empty(), "settlement never uses route/reset callback")
				current_scene = null
		tower.call("_finish_vertical_slice")
		_expect(not registry.instances.runtime_perk_state.get("_skill_cooldown_pause").is_active(), "modal close resumes cooldown owner")
		var safety: Dictionary = registry.instances.runtime_perk_state.get_ball_resume_context()
		if phase != "COMBAT":
			_expect(bool(safety.get("perk_resume_freeze_active", false)), "real descending-ball exit safety armed")
			_expect(owner.values.ball_vel == Vector2.ZERO, "modal exit freezes live ball velocity")
	tower.call("_reset_runtime_state")
	selection.tower_resume_entry = null
	registry.instances.clear()
	owner.queue_free()
	await process_frame
	print("S4_BOUNDARY phase=%s writer=%d reader=%d assertions=%d failures=%d continued=%s" % [phase, _writer_pid, OS.get_process_id(), _checks - before_checks, _failures.size() - before_failures, _failures.size() == before_failures])


func _verify_event_victory() -> void:
	var before_checks := _checks
	var entry := Entry.new()
	_expect(bool(entry.inspect_slot(_slot("EVENT_VICTORY")).found), "fresh reader loads saved event victory")
	if not entry.has_save(): return
	var selection := root.get_node("GameSelectionState")
	selection.tower_resume_entry = null
	_expect(entry.install(selection), "event victory session installed")
	var owner := Ports.owner()
	root.add_child(owner)
	var registry := Ports.registry(_private)
	registry.instances.game_audio = Audio.new()
	registry.instances.battle_scene_skill_tooltip_driver = Tooltip.new()
	registry.instances.runtime_perk_overlay_renderer = RewardFixture.FakeCardRenderer.new()
	registry.instances.runtime_perk_icon_renderer = RewardFixture.FakeIconRenderer.new()
	var tower := Flow.new()
	_install_event_descriptor(tower)
	tower.set_record_store_path_for_tests(_private.path_join("victory_reader_records.cfg"))
	registry.instances.tower_ascent_flow_owner = tower
	var loot := Loot.new()
	registry.instances.victory_loot_phase_state = loot
	registry.instances.battle_scene_match_event_driver = EventDriver.new()
	var driver := MatchDriver.new()
	var deadline := Time.get_ticks_msec() + 90000
	while not entry.prepare_step(tower, owner, registry) and Time.get_ticks_msec() < deadline: await process_frame
	_expect(entry.state == "ready", "victory cards prepared under loading gate: " + entry.failure_reason)
	_expect(not loot.is_active() and not loot.is_reward_pick_active(), "prepared cards stay hidden before activation")
	var before_economy: Dictionary = tower.get("_run_state").export_economy()
	if _reverse == "victory":
		# Remove the production activation dispatch without bypassing restore.
		entry.claim_activation()
		tower.activate_prepared_resume(Callable(), Callable(), Callable())
	else:
		driver.try_start_tower_resume(registry, owner)
	_expect(loot.is_active() and loot.is_reward_pick_active(), "event victory dispatch opens real reward cards before completion")
	_expect(str(tower.get_event_combat_state().get("status", "")) == "victory_pending", "event completion waits for cards")
	_expect(tower.get("_run_state").export_economy() == before_economy, "activation never fabricates scores or repeats event reward")
	if loot.is_reward_pick_active():
		var pick: Object = loot.get("_reward_pick_state")
		_expect(not pick.choices.is_empty(), "real offer contains selectable cards")
		pick.call("_finish")
		_expect(str(tower.get_event_combat_state().get("status", "")) == "resolved", "card completion reaches existing event completion")
		_expect(not loot.is_active(), "reward phase ends after card exit")
	loot.reset(owner)
	tower.call("_reset_runtime_state")
	selection.tower_resume_entry = null
	registry.instances.clear()
	owner.queue_free()
	await process_frame
	print("S4_EVENT_VICTORY assertions=%d" % (_checks - before_checks))


func _verify_failure() -> void:
	var source := Entry.new()
	source.inspect_slot(_slot("NODE_MODAL"))
	var snapshot := source.get_snapshot()
	# S0a's fixture ports expose both saved-state installation and compensation.
	snapshot.fallen_monk_history = [{"node_id": snapshot.current_node_id, "node_resolution_id": "s4:rollback"}]
	snapshot.fallen_monk_runtime_snapshot = {"perk": "saved"}
	snapshot.fallen_monk_skill_config_snapshot = {"equipped_skills": ["saved"]}
	snapshot.guardian_state = {"runtime_snapshot": {"pet": "saved"}}
	var store := Store.new()
	store.set_save_path(_slot("PARTIAL"))
	_expect(bool(store.save(source.get_session(), snapshot).ok), "partial-failure fixture uses validated disk envelope")
	var entry := Entry.new()
	entry.inspect_slot(_slot("PARTIAL"))
	var selection := root.get_node("GameSelectionState")
	selection.tower_resume_entry = null
	var old_session: Dictionary = selection.get_selection().duplicate(true)
	_expect(entry.install(selection), "failure fixture installs session")
	var owner := RollbackFixture.Owner.new()
	var registry := FailureRegistry.new()
	var tower := Flow.new()
	tower.set_record_store_path_for_tests(_private.path_join("failure_records.cfg"))
	var deadline := Time.get_ticks_msec() + 90000
	while not entry.prepare_step(tower, owner, registry) and Time.get_ticks_msec() < deadline: await process_frame
	_expect(entry.state == "failed", "real BGM prepare failure rejects partial resume")
	_expect(registry.perks.applies >= 2 and registry.pet.applies >= 2, "partial install and S0a rollback both executed")
	_expect(owner.perk == "before" and owner.pet == "before" and registry.skills.equipped_skills == ["before"], "owner perk pet skills restored before fallback")
	_expect(selection.get_selection() == old_session, "failed resume restores prior session")
	_expect(not tower.is_active() and tower.get("_resume_activation").is_empty(), "failed flow cannot enter mixed state")
	if _reverse != "fallback": entry.fallback_once(self)
	_expect(entry.fallback_count == 1, "failure schedules exactly one menu fallback")
	if _reverse != "fallback":
		_expect(not entry.fallback_once(self), "second fallback rejected")
		for _frame in range(4): await process_frame
		_expect(current_scene != null and current_scene.scene_file_path == "res://scenes/main_menu.tscn", "fallback actually reaches menu")
		await _free_menu(current_scene)
	selection.tower_resume_entry = null
	selection.tower_resume_failure_reason = ""
	print("S4_FAILURE partial_rollback=true assertions_total=%d" % _checks)


func _verify_menu() -> void:
	var loaded := Entry.new()
	loaded.inspect_slot(_slot("NODE_MODAL"))
	var service := root.get_node("TowerRunSaveCoordinator")
	_expect(service.set_save_path(_private.path_join("menu_run.cfg")), "menu coordinator uses private slot")
	var store := Store.new()
	store.set_save_path(service.get_save_path())
	_expect(bool(store.save(loaded.get_session(), loaded.get_snapshot()).ok), "menu current run exists")
	var permanent_paths := ["user://tower_ascent_unlocks.cfg", "user://guardian_codex.cfg", "user://language_settings.cfg"]
	for path: String in permanent_paths:
		var config := ConfigFile.new()
		config.set_value("s4_sentinel", "preserve", "permanent_progress")
		_expect(config.save(path) == OK, "private permanent file seeded: " + path)
	var permanent_hashes := _file_hashes(permanent_paths)
	var packed := load("res://scenes/main_menu.tscn") as PackedScene
	var menu := packed.instantiate() as Control
	menu.set_script(Menu)
	root.add_child(menu)
	current_scene = menu
	await process_frame
	menu.get_node("RevealLayer").call("_finish_reveal")
	await process_frame
	var controls: Object = menu.run_controls
	_expect(menu.run_entry.has_save() and controls.new_button.visible, "valid save exposes new journey")
	_expect(menu.start_button.text == Language.translate("main_menu.continue"), "primary button says Continue")
	_expect(controls.new_button.get_theme_font_size("font_size") < menu.start_button.get_theme_font_size("font_size"), "new journey uses smaller type than primary")
	var selection := root.get_node("GameSelectionState")
	var session: Dictionary = selection.get_selection().duplicate(true)
	var pending: Object = selection.tower_resume_entry
	var bytes := FileAccess.get_sha256(service.get_save_path())
	controls.new_button.pressed.emit()
	_expect(controls.is_confirmation_open() and controls.cancel_button.has_focus(), "new journey opens confirmation with cancel focused")
	_expect(controls.prompt.text == Language.translate("main_menu.new_journey_prompt"), "confirmation uses catalog decision text")
	if _reverse == "cancel": controls.cancelled.connect(Callable(menu, "broken_cancel"))
	controls.cancel_button.pressed.emit()
	_expect(not controls.is_confirmation_open(), "cancel closes confirmation")
	_expect(FileAccess.get_sha256(service.get_save_path()) == bytes and selection.get_selection() == session and selection.tower_resume_entry == pending, "cancel preserves disk session and pending resume")
	controls.open_confirmation()
	controls.confirm_button.pressed.emit()
	controls.confirm_button.pressed.emit()
	menu.call("_on_start_pressed")
	var deadline := Time.get_ticks_msec() + 10000
	while menu.fresh_entries == 0 and Time.get_ticks_msec() < deadline: await process_frame
	_expect(menu.fresh_entries == 1, "double confirmation and start produce one fresh entry")
	_expect(not store.load().found, "new journey revokes current run including backup")
	_expect(_file_hashes(permanent_paths) == permanent_hashes, "new journey preserves permanent unlock codex and settings bytes")
	_expect(not controls.new_button.visible, "new journey hides unavailable resume actions after deletion")
	await _free_menu(menu)
	# The same production menu must fail closed for malformed input, once.
	var corrupt_path := _private.path_join("corrupt_menu.cfg")
	var corrupt := FileAccess.open(corrupt_path, FileAccess.WRITE)
	corrupt.store_string("corrupted S4 save")
	corrupt.close()
	_expect(service.set_save_path(corrupt_path), "corrupt fixture selects private slot")
	menu = packed.instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	_expect(not menu.run_entry.has_save() and not menu.run_controls.new_button.visible, "corrupt menu stays on fresh entry without resume")
	_expect(not menu.run_controls.notice.text.is_empty(), "corrupt save failure visible once")
	await _free_menu(menu)
	print("S4_MENU cancel_unchanged=true permanent_unchanged=true single_fresh_entry=true")


func _file_hashes(paths: Array) -> Array[String]:
	var result: Array[String] = []
	for path: String in paths: result.append(FileAccess.get_sha256(path))
	return result


func _free_menu(menu: Node) -> void:
	if menu == null: return
	menu.call("_stop_main_menu_bgm")
	menu.call("_stop_start_transition_sfx")
	if current_scene == menu: current_scene = null
	menu.queue_free()
	await process_frame
	await process_frame


func _install_event_descriptor(tower: Object) -> void:
	# Same declared S1 fixture descriptor is installed in a NEW process. Neither
	# its graph nor its visit state is reconstructed from a writer's live object.
	var descriptor := EventFixture.descriptor()
	descriptor.phases = []
	var option: Dictionary = descriptor.final_options[0].duplicate(true)
	option.effect = {"combat": {"encounter_id": "s1-event", "victory_reply_key": descriptor.intro_line_keys[0], "defeat_reply_key": descriptor.intro_line_keys[1]}}
	descriptor.final_options = [option]
	var catalog := EventCatalog.new({"taiji_elder": descriptor})
	tower.set("_scripted_event_catalog", catalog)
	tower.set("_scripted_event_node", EventNode.new(catalog))
	tower.set_event_combat_encounter_resolver(Callable(self, "_resolve_event"))


func _resolve_event(encounter_id: String) -> Dictionary:
	return {"encounter_id": encounter_id, "stage": 1, "variant": "podo", "display_name": "fixture"}


func _verify_durable() -> void:
	var stored := Store.new()
	stored.set_save_path(_slot("NODE_MODAL"))
	var loaded := stored.load()
	var service: Node = PrematureService.new() if _reverse == "durable" else AsyncFixture.Service.new()
	service.delay_msec = 200
	service.set_save_path(_private.path_join("durable.cfg"))
	root.add_child(service)
	var admitted: Dictionary = service.request_snapshot(loaded.snapshot, loaded.session)
	var receipt: RefCounted = admitted.completion
	_expect(not receipt.is_durable(), "admission never releases durable wait")
	var started := Time.get_ticks_msec()
	while not receipt.is_durable() and Time.get_ticks_msec() - started < 10000:
		if Time.get_ticks_msec() - started < 100:
			_expect(not receipt.is_durable(), "slow worker still pending while frames advance")
		await process_frame
	_expect(receipt.is_durable(), "specific request completes after durable rename")
	_expect(service.get_request_status(admitted.request_id).durable, "request-id polling agrees with retained receipt")
	var first: Dictionary = service.request_snapshot(loaded.snapshot, loaded.session)
	var second: Dictionary = service.request_snapshot(loaded.snapshot, loaded.session)
	_expect(first.completion.get_status().state == "superseded" and not first.completion.is_durable(), "coalesced-away request is explicitly non-durable")
	await _wait_clean(service)
	_expect(second.completion.is_durable(), "latest coalesced request durable")
	var late_write: Dictionary = service.request_snapshot(loaded.snapshot, loaded.session)
	service.poll()
	_expect(service.get_active_count() == 1, "write is active before delete is admitted")
	var deletion: Dictionary = service.request_delete(str(loaded.snapshot.run_id))
	_expect(not deletion.completion.is_durable(), "delete barrier admission remains non-durable")
	_expect(not service.request_snapshot(loaded.snapshot, loaded.session).accepted, "late save rejected while delete barrier is pending")
	_expect(not service.request_delete(str(loaded.snapshot.run_id)).accepted, "duplicate deletion rejected")
	await _wait_clean(service)
	_expect(late_write.completion.is_durable(), "already active write finishes before deletion")
	_expect(deletion.completion.is_durable(), "delete barrier durable before continuation")
	var reader := Store.new()
	reader.set_save_path(service.get_save_path())
	_expect(not reader.load().found, "primary and backup cannot resurrect deleted run")
	_expect(service.set_save_path(_private.path_join("durable_failure.cfg")), "failed write uses another private slot")
	service.fail_next = true
	var failed: Dictionary = service.request_snapshot(loaded.snapshot, loaded.session)
	var deadline := Time.get_ticks_msec() + 10000
	while failed.completion.get_status().state != "retrying" and Time.get_ticks_msec() < deadline: await process_frame
	_expect(failed.completion.get_status().state == "retrying" and not failed.completion.is_durable(), "write failure never releases durable wait")
	_expect(service.retry(), "failed request can retry with same completion receipt")
	await _wait_clean(service)
	_expect(failed.completion.is_durable(), "same request becomes durable after successful retry")
	service.queue_free()
	await process_frame
	print("S4_DURABLE nonblocking=true specific_request=true superseded_not_durable=true")


func _wait_clean(service: Node) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while service.is_dirty() and Time.get_ticks_msec() < deadline: await process_frame
	_expect(not service.is_dirty(), "serial writer completes within fixture deadline")


func _slot(phase: String) -> String:
	return _private.path_join("boundary_" + phase + ".cfg")


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)

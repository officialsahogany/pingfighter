extends SceneTree

const Isolation := preload("res://tests/support/battle_qa_save_isolation.gd")
const TowerFixture := preload("res://tests/support/tower_ascent_vertical_slice_fixture.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Policy := preload("res://scripts/characters/perk_fusion_triumph_kindle_policy.gd")
const PerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const Presentation := preload("res://scripts/hud/ember_round_presentation.gd")
const Driver := preload("res://scripts/core/battle_scene_match_flow_driver.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const VIEW_SIZE := Vector2i(2020, 1246)
const OUTPUT := "res://../docs/qa_evidence/triumph_kindle_20260914"

var failures: Array[String] = []
var previous_ember_flag := ""
var tower_save_path := ""
var tower_save_hash := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var before := Isolation.canonical_hashes()
	var coordinator: Node = root.get_node("TowerRunSaveCoordinator")
	tower_save_path = coordinator.get_save_path()
	tower_save_hash = Isolation._hash_or_missing(tower_save_path)
	var run_id := "tk1_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_expect(coordinator.set_save_path("user://qa_isolated/%s/tower_run_save.cfg" % run_id), "isolate tower autosave before scene entry")
	previous_ember_flag = OS.get_environment("TOWER_ASCENT_EMBER_RULES")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "1")
	TowerFixture.begin_legacy_campaign()
	Language.set_test_locale_override("ko")
	_expect(DisplayServer.get_name() != "headless", "QA requires a real window")
	_expect(RenderingServer.get_current_rendering_driver_name() == "vulkan", "QA requires Vulkan")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": "ufo_player", "runtime_id": "smasher", "name": "스매셔"})
	selection.set_stage(1)
	selection.set_league_mode("champion")
	selection.set_stage1_boss_variant("gaksi")
	selection.debug_set_tower_map_seed(731)
	selection.request_skip_battle_logo_once()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var owner: Node = packed.instantiate()
	_expect(not Isolation.install(owner, run_id).is_empty(), "isolate plaza and Lingpet before scene entry")
	root.add_child(owner)
	current_scene = owner
	var deadline := Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < deadline:
		if owner._is_boot_warmup_finished() and owner._is_battle_initialized() and owner._is_mobile_touch_scene_ready(): break
		await process_frame
	_expect(owner._is_boot_warmup_finished() and owner._is_battle_initialized(), "main.tscn must finish production startup")
	owner.set_process(false)
	owner.set_physics_process(false)
	owner.set("ball_active", false)
	root.mode = Window.MODE_WINDOWED
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = VIEW_SIZE
	print("TK1_RENDER scene=%s viewport=%s content_scale=DISABLED driver=%s" % [owner.scene_file_path, root.size, RenderingServer.get_current_rendering_driver_name()])
	var registry: Object = owner.get("gameplay_modules")
	registry.get_instance("stage_landing_intro").update(10.0, registry)
	registry.get_instance("stage_ball_spawn_intro").reset()
	registry.get_instance("round_flow_state").begin_serve(Time.get_ticks_msec() - 5000)
	var perks: Object = registry.get_instance("runtime_perk_state")
	var catalog := PerkCatalog.new()
	perks.runtime_skill_levels.merge({"common_bulk_up": 5, "common_training": 5}, true)
	var record: Dictionary = perks.commit_perk_fusion(["common_bulk_up", "common_training"], {
		"outcome": "byproduct", "byproducts": ["triumph_kindle"],
	}, catalog)
	_expect(not record.is_empty() and perks.has_perk_fusion_byproduct("triumph_kindle"), "production fusion must grant the approved byproduct")
	var modal: Object = perks.get("_fusion_runtime_state").get_modal_flow()
	# Stage the confirmed result; acquisition, timeline and every draw owner are real.
	modal.set("_phase", "confirm")
	_expect(modal.begin_committed_result(record), "production modal must accept its committed record")
	modal.update(10.0)
	perks.set("choice_active", true)
	await _capture(owner, "01_fusion_result")
	modal.reset()
	perks.set("choice_active", false)
	Flags.debug_set_vertical_slice_enabled(true)
	var flow: Object = registry.get_instance("tower_ascent_flow_owner")
	flow.set_record_store_path_for_tests("user://qa_isolated/%s/tower_records.json" % run_id)
	# Select a deterministic successful run identity before settlement, without
	# overriding the roll or replacing any production gameplay/presentation owner.
	for attempt in range(16):
		flow.call("_reset_runtime_state", true)
		_expect(flow.prepare_vertical_slice_combat(owner, {"registry": registry, "map_seed": 731,
			"run_id": "tk1-visual-%d" % attempt}), "prepare the real victory transaction")
		if Policy.resolve(true, 731, str(flow.get("_prepared_resolution_id")) + ":triumph_kindle").succeeded: break
	_expect(flow.get("_prepared_battle_registry").get_ref() == registry, "production preparation must borrow the settlement registry")
	var run: Object = flow.get("_run_state")
	run.apply_ember_delta(-2, "qa_setup")
	var score: Object = registry.get_instance("match_score_state")
	var life: Object = registry.get_instance("ember_run_life_state")
	_expect(flow.configure_ember_battle(registry, owner), "production stage entry must configure Ember rules")
	var boss_goal := int(score.get_win_goal())
	score.force_score(boss_goal - 1, 0)
	life.sync()
	Presentation.clear()
	await _capture(owner, "02_before_victory")
	var ember_before := int(run.get_ember())
	score.force_score(boss_goal, 0)
	life.sync()
	var board: Object = registry.get_instance("scoreboard_state")
	board.set("player_points", boss_goal)
	board.set("boss_points", 0)
	board.set("last_scoring_side", "player")
	board.sync_score_rules(score, life)
	board.set("_final_victory_handoff_pending", true)
	var driver := Driver.new()
	_expect(driver.call("_try_start_victory_presentation", registry, owner, Callable()), "real final scoreboard handoff must settle victory")
	var history: Array = flow.get_triumph_kindle_history()
	var receipt: Dictionary = history[0] if not history.is_empty() else {}
	_expect(bool(receipt.get("succeeded", false)) and run.get_ember() == ember_before + 1, "settlement must restore exactly one Ember")
	Presentation.update_presentation({"ember_run_life_state": life})
	await _capture(owner, "03_victory_relight_start")
	var relight_deadline := Time.get_ticks_msec() + 230
	while Time.get_ticks_msec() < relight_deadline: await process_frame
	await _capture(owner, "04_victory_relight")
	_expect(Presentation._pickup_to == ember_before + 1, "real HUD must consume the settlement relight")
	print("TK1_VICTORY receipt=%s projection=%s relight_from=%d relight_to=%d" % [receipt, life.player_current, Presentation._pickup_from, Presentation._pickup_to])
	board.reset()
	_expect(flow.begin_vertical_slice(owner, Callable(), {"registry": registry}), "victory continuation must enter the real route")
	_expect(flow.open_map_overlay(owner, registry), "production map overlay must open after victory")
	flow.set_map_overlay_fade_progress_for_qa(1.0)
	await _capture(owner, "05_map_ember_plus_one")
	print("TK1_MAP ember_before=%d ember_after=%d phase=%s" % [ember_before, run.get_ember(), flow.get_phase_name()])
	await _finish(owner, before)


func _capture(owner: Node, label: String) -> void:
	owner.request_battle_redraw()
	owner._flush_battle_redraw_request()
	await process_frame
	await RenderingServer.frame_post_draw
	var captured: Image = root.get_texture().get_image()
	_expect(captured != null and captured.get_size() == VIEW_SIZE, "capture must be 2020x1246")
	if captured != null:
		_expect(captured.save_png(OUTPUT.path_join(label + ".png")) == OK, "capture must save")
		print("TK1_CAPTURE %s" % label)


func _finish(owner: Node, before: Dictionary) -> void:
	var registry: Object = owner.get("gameplay_modules")
	var mythic: Object = registry.get_cached_instance("mythic_item_runtime")
	if mythic != null: mythic.tear_down_venom_mist_fx(true)
	current_scene = null
	owner.queue_free()
	for _frame in range(6): await process_frame
	TowerFixture.end_feature_flag_scope()
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", previous_ember_flag)
	Language.set_test_locale_override("")
	_expect(Isolation.canonical_hashes() == before, "canonical plaza and Lingpet saves must remain unchanged")
	_expect(Isolation._hash_or_missing(tower_save_path) == tower_save_hash, "canonical tower save must remain unchanged")
	print("TK1_SAVE canonical_hashes_unchanged=%s" % (Isolation.canonical_hashes() == before and Isolation._hash_or_missing(tower_save_path) == tower_save_hash))
	if failures.is_empty(): print("perk_fusion_triumph_kindle_visual_qa: ok")
	else:
		for failure in failures: push_error(failure)
	root.get_node("ApplicationQuitCoordinator").request_quit(0 if failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition: failures.append(message)

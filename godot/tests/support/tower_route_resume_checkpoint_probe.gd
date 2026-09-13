extends RefCounted

const SaveFixture := preload("res://tests/support/tower_ascent_run_save_fixture.gd")
const Store := preload("res://scripts/tower_ascent/tower_ascent_run_save_store.gd")
const Owners := preload("res://scripts/tower_ascent/tower_combat_owner_checkpoint.gd")
const Bosses := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd")

# The graph location is arranged; capture, disk codec, fresh bootstrap restore,
# score events and the victory-to-map handoff use their production owners.
func write(tree: SceneTree, owner: Object, registry: Object, flow: Object, expect: Callable) -> void:
	var fixture := SaveFixture.new()
	var snapshots: Dictionary = fixture.build(OS.get_user_data_dir())
	for failure: String in fixture.failures: expect.call(false, failure)
	var base: Dictionary = snapshots.MAP_TRANSITION
	expect.call(flow.restore_snapshot(base), "checkpoint base restored")
	var encounter := {}
	for node: Dictionary in flow.get_graph_nodes():
		var candidate := Bosses.new().resolve_battle_encounter_for_node(node)
		var targets: Array = flow.call("_outgoing_target_ids", str(node.id))
		if int(candidate.get("stage", 0)) != 1 or targets.is_empty(): continue
		encounter = candidate
		flow.set("_current_node_id", str(node.id))
		flow.set("_route_source_node_id", str(node.id))
		flow.set("_route_target_ids", targets)
		flow.set("_selected_target_id", "")
		flow.call("_refresh_route_target_cache")
		break
	expect.call(not encounter.is_empty(), "checkpoint real generated battle selected")
	if encounter.is_empty(): return
	flow.set("_phase", 0)
	flow.set("_active", false)
	flow.set("_active_owner", owner)
	flow.set("_active_registry", registry)
	expect.call(Owners.prepare(registry, 1, "smasher"), "checkpoint actual owners prepared")
	var selection := tree.root.get_node("GameSelectionState")
	var session: Dictionary = fixture.session(base)
	for key: String in session: selection.set(key, session[key])
	var service := tree.root.get_node("TowerRunSaveCoordinator")
	service.set_save_path(OS.get_user_data_dir().path_join("s9_checkpoint.cfg"))
	var store := Store.new()
	store.set_save_path(service.get_save_path())
	expect.call(bool(store.save(session, base).ok), "checkpoint stable base durable")
	service.adopt_loaded_snapshot(base, store.load().generation)
	flow.combat_checkpoint_gate.begin_entry(encounter)
	flow.configure_ember_battle(registry, owner)
	# Non-default persisted scale and installations challenge the reported
	# candidate sources without changing collision size or route contracts.
	var effects: Object = registry.get_instance("active_item_runtime").effect_controller
	expect.call(effects.activate_milk_bottle({}, owner, registry), "milk uses production owner paddle sync")
	expect.call(effects.activate_trampoline(owner, null), "checkpoint installed trampoline")
	registry.get_instance("battle_scene_effects_update_driver").update_effects(owner, registry, 1.0 / 60.0)
	registry.get_instance("battle_scene_match_event_driver").handle_score_event("boss", owner, registry)
	var deadline := Time.get_ticks_msec() + 20000
	var loaded := {}
	while Time.get_ticks_msec() < deadline:
		await tree.process_frame
		service.poll()
		loaded = store.load()
		if loaded.get("snapshot", {}).has("combat_checkpoint"): break
	expect.call(loaded.get("snapshot", {}).has("combat_checkpoint"), "accepted score checkpoint durable")
	expect.call(DirAccess.copy_absolute(service.get_save_path(), OS.get_user_data_dir().path_join("s9_checkpoint_resume.cfg")) == OK, "checkpoint frozen before normal victory autosave")
	print("S9_CHECKPOINT_WRITTEN generation=%s reason=%s" % [loaded.get("generation", 0), flow.combat_checkpoint_gate.failure_reason])

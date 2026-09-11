extends RefCounted

const SaveFixture := preload("res://tests/support/tower_ascent_run_save_fixture.gd")
const BossRegistry := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd")
const Store := preload("res://scripts/tower_ascent/tower_ascent_run_save_store.gd")
const Checkpoint := preload("res://scripts/tower_ascent/tower_combat_checkpoint.gd")
const Owners := preload("res://scripts/tower_ascent/tower_combat_owner_checkpoint.gd")


static func prepare_checkpoint_context(registry: Object, owner: Node, evidence_dir: String) -> Dictionary:
	# Entry-only fixture setup. Real graph, codec, disk base and coordinator;
	# never disable checkpoints or synthesize a durable completion receipt.
	if owner.get_tree().current_scene != owner or int(owner.get("current_stage")) != 7:
		return {"ok": false, "reason": "P1 requires actual current S7 scene"}
	var service: Node = owner.get_tree().root.get_node("TowerRunSaveCoordinator")
	if service.is_dirty(): return {"ok": false, "reason": "save coordinator busy before P1 setup"}
	var fixture := SaveFixture.new()
	var snapshots := fixture.build(evidence_dir)
	if not fixture.failures.is_empty(): return {"ok": false, "reason": str(fixture.failures)}
	var base: Dictionary = snapshots.MAP_TRANSITION
	var tower: Object = registry.get_instance("tower_ascent_flow_owner")
	if not tower.restore_snapshot(base): return {"ok": false, "reason": "stable tower base rejected"}
	var encounter: Dictionary = {}
	for phase in range(2):
		if not tower.call("_activate_graph_phase", phase, false): continue
		for node: Dictionary in tower.get_graph_nodes():
			var candidate := BossRegistry.new().resolve_battle_encounter_for_node(node)
			if int(candidate.get("stage", 0)) != 7: continue
			encounter = candidate
			tower.set("_current_node_id", str(node.id))
			tower.set("_route_source_node_id", str(node.id))
			tower.set("_route_target_ids", tower.call("_outgoing_target_ids", str(node.id)))
			tower.set("_selected_target_id", "")
			tower.call("_refresh_route_target_cache")
			break
		if not encounter.is_empty(): break
	if encounter.is_empty(): return {"ok": false, "reason": "generated graph has no S7 encounter"}
	tower.set("_phase", 0)
	tower.set("_active", false)
	tower.set("_active_owner", owner)
	tower.set("_active_registry", registry)
	var resolved := Checkpoint.resolve_encounter(tower.export_snapshot())
	if int(resolved.get("stage", 0)) != 7 or resolved.get("variant", "") != encounter.get("variant", ""):
		return {"ok": false, "reason": "live graph encounter mismatch"}
	# Reuse the existing tower-stage entry owner preparation, with its unchanged
	# manifest. Direct F stage selection never takes the tower-transition branch.
	# This is entry setup, not a new boot/prewarm registration or measured work.
	if not tower.combat_checkpoint_gate.prepare_owners(owner, registry):
		return {"ok": false, "reason": "existing tower entry owner preparation failed"}
	if Owners.capture(owner, registry, 7, "smasher").is_empty():
		return {"ok": false, "reason": "tower entry did not prepare checkpoint owners"}
	var selection: Node = owner.get_tree().root.get_node("GameSelectionState")
	var session := fixture.session(base)
	session.stage_id = 7
	session.stage_boss_variant = str(encounter.get("variant", ""))
	for key: String in session: selection.set(key, session[key])
	var store := Store.new()
	var path := evidence_dir.path_join("p1_checkpoint.cfg")
	if not service.set_save_path(path): return {"ok": false, "reason": "private save path rejected"}
	store.set_save_path(path)
	var saved: Dictionary = store.save(session, base)
	if not bool(saved.get("ok", false)): return {"ok": false, "reason": str(saved)}
	var loaded: Dictionary = store.load()
	if not bool(loaded.get("found", false)) or not service.adopt_loaded_snapshot(base, int(loaded.generation)):
		return {"ok": false, "reason": "real durable base unavailable"}
	if not tower.configure_ember_battle(registry): return {"ok": false, "reason": "ember battle configuration failed"}
	tower.combat_checkpoint_gate.begin_entry(encounter)
	return {"ok": true, "run_id": str(base.run_id), "node_id": str(tower.get("_current_node_id")),
		"encounter": resolved, "base_generation": int(loaded.generation), "save_path": path,
		"context": "tower_s7_real_checkpoint_v1", "checkpoint_enabled": true}


static func checkpoint_can_advance(gate: Object) -> bool:
	# dde2ea8b5: is_dirty includes the next-process-frame capture obligation.
	return not gate.is_dirty() and str(gate.wait_state) == "idle"


static func should_rearm(score: Object) -> bool:
	if score == null:
		return false
	var win_boundary := mini(3, maxi(1, int(score.get_current_victory_goal()) - 1))
	var loss_boundary := mini(3, maxi(1, int(score.get_loss_goal()) - 1))
	return int(score.player_score) >= win_boundary or int(score.boss_score) >= loss_boundary


static func rearm(score: Object, ember: Object, run_state: Object) -> void:
	if score.is_ember_mode() and run_state != null:
		# Diagnostic repeated-serve fixture only; restore the losses that are
		# about to be removed from its scoreboard. Never used by live gameplay.
		run_state.apply_ember_delta(int(score.boss_score), "probe_rearm")
	score.force_score(0, 0)
	if ember != null:
		ember.sync()


static func prepare(registry: Object, owner: Object, map_seed: int = 20260907) -> bool:
	var tower: Object = registry.get_instance("tower_ascent_flow_owner")
	if not tower.prepare_vertical_slice_combat(owner, {"registry": registry, "map_seed": map_seed}):
		return false
	return bool(tower.configure_ember_battle(registry))


static func retire(registry: Object) -> Dictionary:
	# Diagnostic cleanup after all samples/captures are frozen. The pinned base
	# frees the spring host from NOTIFICATION_PREDELETE during a busy parent
	# teardown. Detach it while the parent is available; do not certify that
	# unrelated production shutdown path with this probe.
	var tower: Object = registry.get_cached_instance("tower_ascent_flow_owner")
	if tower == null:
		return {"spring_host_pre_detached": false}
	var modal: Object = tower.get("_node_modal_state")
	var presentation: Object = modal.get("_guardian_spring_presentation")
	var host: Node = presentation.get_ritual_fx_host()
	var attached := host != null and host.get_parent() != null
	if attached:
		host.detach_from_parent()
	return {"spring_host_pre_detached": attached,
		"production_shutdown_certified": false}

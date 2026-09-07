extends RefCounted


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

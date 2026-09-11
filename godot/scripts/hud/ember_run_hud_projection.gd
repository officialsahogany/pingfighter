extends RefCounted

const TowerFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")

# Display-only projection, prewarmed with the pillar HUD. Battle life/reset and
# run rewards retain their existing owners. No boss exists in an NPC modal.
var rules_active := true
var player_current := 0
var player_max := 0
var boss_current := 0
var boss_max := 0


static func is_node_modal(registry: Object) -> bool:
	if registry == null or not registry.has_method("get_cached_instance"):
		return false
	var flow: Object = registry.get_cached_instance("tower_ascent_flow_owner")
	return flow != null and flow.has_method("is_active") and bool(flow.is_active()) \
		and flow.has_method("get_phase_name") and str(flow.get_phase_name()) == "NODE_MODAL"


static func cached_projection(registry: Object) -> Object:
	if not is_node_modal(registry) or not TowerFlags.is_ember_rules_enabled():
		return null
	var flow: Object = registry.get_cached_instance("tower_ascent_flow_owner")
	if not flow.has_method("get_ember_run_state"):
		return null
	var run: Object = flow.get_ember_run_state()
	if run == null or not run.has_started():
		return null
	var projection: Object = registry.get_cached_instance("ember_run_hud_projection")
	if projection == null:
		return null
	projection.player_current = run.get_ember()
	projection.player_max = run.get_ember_max()
	return projection

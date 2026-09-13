extends RefCounted

const TowerFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const EmberScoreDisplay := preload("res://scripts/hud/ember_score_display.gd")
const SurfacePolicy := preload("res://scripts/tower_ascent/tower_ascent_screen_space_surface_policy.gd")

# Display-only projection, prewarmed with the pillar HUD. Battle life/reset and
# run rewards retain their existing owners. A fallback run projection has no boss.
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


static func is_run_projection_phase(registry: Object) -> bool:
	if registry == null or not registry.has_method("get_cached_instance"):
		return false
	var flow: Object = registry.get_cached_instance("tower_ascent_flow_owner")
	return flow != null and flow.has_method("is_active") and bool(flow.is_active()) \
		and EmberScoreDisplay.cached_projection(registry) == null


static func should_defer_top_bar(registry: Object) -> bool:
	if registry == null or not registry.has_method("get_cached_instance"):
		return false
	var loot: Object = registry.get_cached_instance("victory_loot_phase_state")
	if loot != null and loot.has_method("is_reward_pick_active") and bool(loot.is_reward_pick_active()):
		return true
	var flow: Object = registry.get_cached_instance("tower_ascent_flow_owner")
	if flow == null:
		return false
	if flow.has_method("is_map_overlay_closing") and bool(flow.is_map_overlay_closing()):
		return true
	if not flow.has_method("is_active") or not bool(flow.is_active()) or not flow.has_method("get_phase_name"):
		return false
	var phase := str(flow.get_phase_name())
	var transition: Dictionary = flow.get_map_transition_visual_model() if phase == "MAP_TRANSITION" and flow.has_method("get_map_transition_visual_model") else {}
	return is_node_modal(registry) or SurfacePolicy.uses_screen_space_flow_phase(phase, transition) or phase == "ROUTE_AIM"


# Active Tower flow consumes TAB. Map/transition hints stay disabled rather
# than adding a second close route; ROUTE_AIM uses the existing M router.
static func hint_enabled(registry: Object, map_hint: bool) -> bool:
	if registry == null or not registry.has_method("get_cached_instance"):
		return true
	var flow: Object = registry.get_cached_instance("tower_ascent_flow_owner")
	if flow != null and flow.has_method("is_active") and bool(flow.is_active()):
		if flow.has_method("is_map_overlay_closing") and bool(flow.is_map_overlay_closing()):
			return false
		return map_hint and flow.has_method("get_phase_name") and str(flow.get_phase_name()) == "ROUTE_AIM" \
			and flow.has_method("can_open_map_overlay") and bool(flow.can_open_map_overlay())
	var loot: Object = registry.get_cached_instance("victory_loot_phase_state")
	if loot != null and loot.has_method("is_reward_pick_active") and bool(loot.is_reward_pick_active()):
		return map_hint and not (loot.has_method("is_reward_pick_external_modal_active") \
			and bool(loot.is_reward_pick_external_modal_active()))
	return true


static func cached_projection(registry: Object) -> Object:
	if not is_run_projection_phase(registry) or not TowerFlags.is_ember_rules_enabled():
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

extends RefCounted

const TowerFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const EmberScoreDisplay := preload("res://scripts/hud/ember_score_display.gd")
const SurfacePolicy := preload("res://scripts/tower_ascent/tower_ascent_screen_space_surface_policy.gd")
const Presentation := preload("res://scripts/hud/ember_round_presentation.gd")

# Display-only projection, prewarmed with the pillar HUD. Battle life/reset and
# run rewards retain their existing owners. A fallback run projection has no boss.
var rules_active := true
var player_current := 0
var player_max := 0
var boss_current := 0
var boss_max := 0
var last_event: Dictionary = {}
var floor_charge_from := -1
var floor_charge_to := -1
var floor_charge_arrived := 0
var display_hold := {"player_current_override": -1, "player_max_override": -1}
# 피드백26-8/9: 최대치 +1 층의 새 받침 공개. slot = 새 받침 인덱스, msec = 공개 시각(행 렌더러 펄스).
var max_reveal := {"slot": -1, "msec": 0, "to": -1}


func begin_floor_display_hold(before: int, after: int, max_before: int = -1, max_after: int = -1) -> void:
	floor_charge_from = before
	floor_charge_to = after
	floor_charge_arrived = 0
	display_hold.player_current_override = before
	player_current = before
	last_event = {}
	max_reveal = {"slot": -1, "msec": 0, "to": -1}
	if max_before >= 0 and max_after > max_before:
		display_hold.player_max_override = max_before
		player_max = max_before
		max_reveal.to = max_after
		max_reveal.slot = max_before


func reveal_floor_max() -> void:
	if int(display_hold.player_max_override) < 0:
		return
	display_hold.player_max_override = -1
	player_max = int(max_reveal.to)
	max_reveal.msec = maxi(1, Time.get_ticks_msec())


func advance_floor_display_hold(arrived_count: int, present: bool = true) -> void:
	floor_charge_arrived = arrived_count
	player_current = floor_charge_from + arrived_count
	display_hold.player_current_override = player_current
	if present:
		var slot := floor_charge_from + arrived_count - 1
		last_event = {"side": "player", "from": slot, "to": slot + 1,
			"kind": "floor", "msec": maxi(1, Time.get_ticks_msec()), "arrival": arrived_count}


func clear_display_hold() -> void:
	if floor_charge_to >= 0:
		player_current = floor_charge_to
	if int(display_hold.player_max_override) >= 0 and int(max_reveal.to) >= 0:
		player_max = int(max_reveal.to)
	display_hold.player_current_override = -1
	display_hold.player_max_override = -1
	max_reveal = {"slot": -1, "msec": 0, "to": -1}
	floor_charge_from = -1
	floor_charge_to = -1
	floor_charge_arrived = 0


func sync_run(run: Object, phase: String) -> void:
	if phase != "MAP_TRANSITION":
		clear_floor_presentation()
	player_current = int(display_hold.player_current_override) if int(display_hold.player_current_override) >= 0 else run.get_ember()
	player_max = int(display_hold.player_max_override) if int(display_hold.player_max_override) >= 0 else run.get_ember_max()


func clear_floor_presentation() -> void:
	clear_display_hold()
	clear_floor_glow()
	Presentation.clear_floor_relight()
	last_event.clear()


func sample_floor_glow(elapsed: float, lead: float, duration: float) -> void:
	Presentation.sample_floor_glow(elapsed, lead, duration)


func clear_floor_glow() -> void:
	Presentation.clear_floor_glow()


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


# Active Tower flow consumes TAB except inside NODE_MODAL, where both hints share
# the NPC-node side-overlay gate (read-only map preview / character info).
# Map/transition hints stay disabled rather than adding a second close route;
# ROUTE_AIM uses the existing M router.
static func hint_enabled(registry: Object, map_hint: bool) -> bool:
	if registry == null or not registry.has_method("get_cached_instance"):
		return true
	var flow: Object = registry.get_cached_instance("tower_ascent_flow_owner")
	if flow != null and flow.has_method("is_active") and bool(flow.is_active()):
		if flow.has_method("is_map_overlay_closing") and bool(flow.is_map_overlay_closing()):
			return false
		var phase := str(flow.get_phase_name()) if flow.has_method("get_phase_name") else ""
		if phase == "NODE_MODAL":
			return flow.has_method("can_open_node_modal_side_overlay") \
				and bool(flow.can_open_node_modal_side_overlay())
		return map_hint and phase == "ROUTE_AIM" \
			and flow.has_method("can_open_map_overlay") and bool(flow.can_open_map_overlay())
	var loot: Object = registry.get_cached_instance("victory_loot_phase_state")
	if loot != null and loot.has_method("is_reward_pick_active") and bool(loot.is_reward_pick_active()):
		return map_hint and not (loot.has_method("is_reward_pick_external_modal_active") \
			and bool(loot.is_reward_pick_external_modal_active()))
	return true


static func cached_projection(registry: Object) -> Object:
	var cached: Object = registry.get_cached_instance("ember_run_hud_projection") if registry != null and registry.has_method("get_cached_instance") else null
	if not is_run_projection_phase(registry) or not TowerFlags.is_ember_rules_enabled():
		if cached != null:
			cached.clear_floor_presentation()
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
	projection.sync_run(run, str(flow.get_phase_name()))
	return projection

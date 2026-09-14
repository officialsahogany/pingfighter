extends RefCounted

# Decides which score-rule copy the loading screen shows (BattleLoadingTips
# 13 / 17: ember win/loss rule vs classic 7-point / deuce rule).
#
# Why this exists: `MatchScoreState.is_ember_mode()` only turns on at stage
# transition loading step 2 (`configure_ember_battle`), so the first loading
# of a run read `false` for its opening frames and the online lobby route
# (main menu → online) never configures embers at all. The loading owner
# therefore has to decide the rule copy up front:
#   - an online route (pending request armed before the battle scene loads,
#     or an online runtime that already consumed it) is classic 7-point play;
#   - otherwise every production battle is a Tower Ascent ember battle
#     (vertical slice + ember rules), and a score state that already carries
#     the ember goal confirms it.
# Reads are non-instantiating: the autoload lookup and the registry cached
# peek never create the online modules (GRT-003 / GRT-042).

const TowerAscentFeatureFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")

const SELECTION_STATE_NODE_NAME := "GameSelectionState"
const ONLINE_RUNTIME_MODULE_KEY := "online_match_runtime"


static func resolve_ember_mode(score_ember_mode: bool, online_route: bool, tower_rules_expected: bool) -> bool:
	if online_route:
		return false
	return score_ember_mode or tower_rules_expected


static func resolve_from_owner(owner: Object, score: Object) -> bool:
	var score_ember_mode := score != null and score.has_method("is_ember_mode") and bool(score.is_ember_mode())
	return resolve_ember_mode(score_ember_mode, is_online_route(owner), is_tower_rules_expected())


static func is_tower_rules_expected() -> bool:
	return TowerAscentFeatureFlags.is_vertical_slice_enabled() and TowerAscentFeatureFlags.is_ember_rules_enabled()


static func is_online_route(owner: Object) -> bool:
	if has_pending_online_match_request():
		return true
	var runtime: Object = _peek_cached_module(owner, ONLINE_RUNTIME_MODULE_KEY)
	return runtime != null and runtime.has_method("is_active") and bool(runtime.is_active())


static func has_pending_online_match_request() -> bool:
	var main_loop: MainLoop = Engine.get_main_loop()
	if not main_loop is SceneTree:
		return false
	var root: Window = (main_loop as SceneTree).root
	if root == null:
		return false
	var selection_state: Node = root.get_node_or_null(SELECTION_STATE_NODE_NAME)
	return (
		selection_state != null
		and selection_state.has_method("has_pending_online_match_request")
		and bool(selection_state.has_pending_online_match_request())
	)


static func _peek_cached_module(owner: Object, key: String) -> Object:
	if owner == null:
		return null
	var registry_value: Variant = owner.get("gameplay_modules")
	if typeof(registry_value) != TYPE_OBJECT or not is_instance_valid(registry_value):
		return null
	var registry: Object = registry_value
	if not registry.has_method("get_cached_instance"):
		return null
	var cached: Variant = registry.get_cached_instance(key)
	if typeof(cached) == TYPE_OBJECT and is_instance_valid(cached):
		return cached
	return null

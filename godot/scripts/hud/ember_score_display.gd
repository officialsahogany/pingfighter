extends RefCounted

# Presentation mode has one authority. Never derive remaining life from scores
# here: the run-life projection owns those values, including live recovery.
static func is_ember_mode(score: Object) -> bool:
	return score != null and score.has_method("is_ember_mode") and bool(score.is_ember_mode())


static func resolve(score: Object, ember: Object) -> Object:
	return ember if is_ember_mode(score) and ember != null and bool(ember.rules_active) else null


static func cached_projection(registry: Object, score: Object = null) -> Object:
	if registry == null or not registry.has_method("get_cached_instance"):
		return null
	if score == null:
		score = registry.get_cached_instance("match_score_state")
	return resolve(score, registry.get_cached_instance("ember_run_life_state"))


static func add_display_snapshot(snapshot: Dictionary, ember: Object) -> void:
	if ember == null:
		return
	snapshot["display_player_score"] = int(ember.player_current)
	snapshot["display_boss_score"] = int(ember.boss_current)

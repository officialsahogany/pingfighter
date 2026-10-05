extends RefCounted

const ScoringFeelExperiment := preload("res://scripts/core/scoring_feel_experiment.gd")


func build_deps(registry: Object) -> Dictionary:
	return {
		"score_state": _get_instance(registry, "match_score_state"),
		"round_state": _get_instance(registry, "round_flow_state"),
		"scoreboard_state": _get_instance(registry, "scoreboard_state"),
		"ball_intensity": _get_instance(registry, "ball_intensity"),
		# 리셋·취소·스테이지 전환 경계에서 실점 파단을 내리기 위해 필요하다.
		"score_concede_breach_state": _get_instance(registry, "score_concede_breach_state"),
		# 즉살 연출도 같은 경계에서 내린다. peek 전용: 부트 선택 캐릭터 모듈이 만든다(리셋 경로는 만들지 않는다).
		"instant_kill_state": _get_cached_instance(registry, "instant_kill_state"),
		# 득점의 손맛 실험(B): 흔들림 게이지·연출도 같은 경계에서 내린다. 꺼져 있으면(기본값) 만들지 않는다.
		"scoring_feel_runtime": _get_instance(registry, "scoring_feel_runtime") if ScoringFeelExperiment.is_any_enabled() else null,
		"victory_highlight_playback_state": _get_instance(registry, "victory_highlight_playback_state"),
		"boss_soul_ascension_state": _get_instance(registry, "boss_soul_ascension_state"),
		"victory_highlight_recorder": _get_instance(registry, "victory_highlight_recorder"),
		"victory_loot_phase_state": _get_instance(registry, "victory_loot_phase_state"),
		"audio": _get_instance(registry, "game_audio"),
		"match_score_event_controller": _get_instance(registry, "match_score_event_controller"),
		"match_scoreboard_flow_controller": _get_instance(registry, "match_scoreboard_flow_controller"),
		"match_round_restart_controller": _get_instance(registry, "match_round_restart_controller"),
		"match_reset_controller": _get_instance(registry, "match_reset_controller"),
	}


func _get_instance(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_instance"):
		return null
	return registry.get_instance(key)


func _get_cached_instance(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_cached_instance"):
		return null
	var value: Variant = registry.get_cached_instance(key)
	if value is Object and is_instance_valid(value):
		return value as Object
	return null

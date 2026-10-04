extends RefCounted

const ScoringFeelExperiment := preload("res://scripts/core/scoring_feel_experiment.gd")


func build_deps(registry: Object) -> Dictionary:
	return {
		"feedback": _get_instance(registry, "battle_feedback_state"),
		"audio": _get_instance(registry, "game_audio"),
		"score_state": _get_instance(registry, "match_score_state"),
		"scoreboard_state": _get_instance(registry, "scoreboard_state"),
		"orb_hud_state": _get_instance(registry, "orb_hud_state"),
		"animation_state": _get_instance(registry, "actor_animation_state"),
		"impact_effects": _get_instance(registry, "impact_effects"),
		"ball_effects": _get_instance(registry, "ball_effects"),
		"score_concede_breach_state": _get_instance(registry, "score_concede_breach_state"),
		# 득점의 손맛 실험(B): 무너짐 판정·연출 시계. 랠리 단계는 런타임이 레지스트리에서 peek 한다
		# (ball_intensity 를 여기 실으면 효과 경로에서 그 키를 읽는 기존 소비자의 동작이 바뀐다).
		# 실험이 꺼져 있으면(기본값) 모듈을 만들지 않는다.
		"scoring_feel_runtime": _get_instance(registry, "scoring_feel_runtime") if ScoringFeelExperiment.is_any_enabled() else null,
		"movement_state": _get_instance(registry, "player_movement_state"),
		"status_effect_state": _get_instance(registry, "status_effect_state"),
		"active_item_runtime": _get_instance(registry, "active_item_runtime"),
		"mythic_item_runtime": _get_instance(registry, "mythic_item_runtime"),
		"runtime_perk_state": _get_instance(registry, "runtime_perk_state"),
		"runtime_perk_catalog": _get_instance(registry, "runtime_perk_catalog"),
	}


func _get_instance(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_instance"):
		return null
	return registry.get_instance(key)

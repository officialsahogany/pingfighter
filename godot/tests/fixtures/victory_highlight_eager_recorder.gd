extends "res://scripts/core/victory_highlight_recorder.gd"

# Frozen eager promotion from base 73c911437; independent before/after oracle.
func _promote_player_goal(
	goal_sec: float,
	score_result: Dictionary,
	rally_count: int,
	last_hit_by: String,
	skill_tag: String
) -> bool:
	if _visual_count <= 0:
		return false
	var clip_start: float = maxf(goal_sec - MAX_ACTION_SEC, _oldest_visual_time())
	var samples: Array[Dictionary] = []
	for offset in range(_visual_count):
		var slot: Dictionary = _visual_slots[(_visual_head + offset) % VISUAL_CAPACITY]
		var sample_sec: float = float(slot.get("capture_time_sec", -INF))
		if sample_sec < clip_start or sample_sec > goal_sec + 0.0001:
			continue
		var copy: Dictionary = slot.duplicate()
		copy["t_sec"] = maxf(0.0, sample_sec - clip_start)
		samples.append(copy)
	if samples.is_empty():
		return false
	var goal_t_sec: float = clampf(goal_sec - clip_start, 0.0, MAX_ACTION_SEC)
	var hold_sample: Dictionary = samples[-1].duplicate()
	hold_sample["capture_time_sec"] = goal_sec + GOAL_HOLD_SEC
	hold_sample["t_sec"] = goal_t_sec + GOAL_HOLD_SEC
	samples.append(hold_sample)

	var events: Array[Dictionary] = []
	for offset in range(_event_count):
		var event_slot: Dictionary = _event_slots[(_event_head + offset) % EVENT_CAPACITY]
		var event_sec: float = float(event_slot.get("capture_time_sec", -INF))
		if event_sec < clip_start or event_sec > goal_sec + 0.0001:
			continue
		var event_copy: Dictionary = event_slot.duplicate()
		event_copy["t_sec"] = maxf(0.0, event_sec - clip_start)
		events.append(event_copy)

	var player_score: int = int(score_result.get("player_score", 0))
	var boss_score: int = int(score_result.get("boss_score", 0))
	var deuce_mode: bool = bool(score_result.get("last_ember_both", score_result.get("deuce_mode", false)))
	var near_distance: float = _current_near_boss_distance
	var clutch_score := 0.0
	if skill_tag != "":
		clutch_score += 3.0
	if near_distance <= 18.0:
		clutch_score += 2.0
	if deuce_mode:
		clutch_score += 2.0
	if player_score <= boss_score + 1:
		clutch_score += 1.0

	var promoted_clip := {
		"id": _next_clip_id,
		"capture_time_sec": goal_sec,
		"samples": samples,
		"events": events,
		"duration_sec": clampf(goal_t_sec + GOAL_HOLD_SEC, MIN_CLIP_SEC, MAX_CLIP_SEC),
		"goal_t_sec": goal_t_sec,
		"last_player_hit_t_sec": (
			_last_player_hit_sec - clip_start
			if is_finite(_last_player_hit_sec)
			and _last_player_hit_sec >= clip_start
			and _last_player_hit_sec <= goal_sec + 0.0001
			else -1.0
		),
		"rally_count": rally_count,
		"last_hit_by": last_hit_by,
		"skill_tag": skill_tag,
		"ball_speed": _latest_ball_speed,
		"near_boss_distance": near_distance,
		"clutch_score": clutch_score,
		"player_score": player_score,
		"boss_score": boss_score,
		"is_final": bool(score_result.get("match_finished", false)),
	}
	_promoted_clips.append(promoted_clip)
	if _frame_capture_state != null and _frame_capture_state.has_method("request_goal_capture"):
		_frame_capture_state.request_goal_capture(promoted_clip, _get_provisional_selected_clip_ids())
	_next_clip_id += 1
	return true

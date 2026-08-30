extends SceneTree

const MatchScoreState := preload("res://scripts/core/match_score_state.gd")
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")

var _failures: Array[String] = []


func _init() -> void:
	_verify_round_scoreboard_keeps_full_hold()
	_verify_final_victory_scoreboard_keeps_celebration_hold()
	_verify_final_defeat_keeps_regular_result_hold()
	_verify_scoreboard_preserves_overtime_snapshot()

	if _failures.is_empty():
		print("scoreboard_state_timing_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_round_scoreboard_keeps_full_hold() -> void:
	var scoreboard: Object = ScoreboardState.new()
	scoreboard.start(1, 0, false, "player", MatchScoreState.WIN_GOAL)
	var early_time := ScoreboardState.SCOREBOARD_TOTAL_DURATION - 0.01
	_expect(
		int(scoreboard.update_scoreboard(early_time)) == ScoreboardState.UPDATE_NONE,
		"normal round scoreboard should keep the full round-end hold"
	)
	_expect(scoreboard.is_active(), "normal round scoreboard should remain active before the full hold finishes")
	_expect(
		int(scoreboard.update_scoreboard(0.02)) == ScoreboardState.UPDATE_START_SERVE,
		"normal round scoreboard should hand off to serve after the full hold"
	)
	_expect(not scoreboard.is_active(), "normal round scoreboard should clear after serve handoff")


func _verify_final_victory_scoreboard_keeps_celebration_hold() -> void:
	var scoreboard: Object = ScoreboardState.new()
	scoreboard.start(MatchScoreState.WIN_GOAL, 0, true, "player", MatchScoreState.WIN_GOAL)
	_expect(
		is_equal_approx(scoreboard.get_total_duration(), 3.0),
		"player final victory should keep the celebration visible for three seconds"
	)
	_expect(
		int(scoreboard.update_scoreboard(ScoreboardState.SCOREBOARD_TOTAL_DURATION + 0.01)) == ScoreboardState.UPDATE_NONE,
		"player final victory must remain visible beyond the regular round-result boundary"
	)
	var early_time: float = ScoreboardState.SCOREBOARD_FINAL_VICTORY_TOTAL_DURATION - scoreboard.get_timer() - 0.01
	_expect(
		int(scoreboard.update_scoreboard(early_time)) == ScoreboardState.UPDATE_NONE,
		"player final victory should keep the full celebration hold"
	)
	_expect(scoreboard.is_active(), "player final victory should remain active before replay handoff")
	_expect(
		int(scoreboard.update_scoreboard(0.02)) == ScoreboardState.UPDATE_RESET_GAME,
		"player final victory should hand off after the full three-second hold"
	)
	_expect(scoreboard.is_active(), "player final victory should retain its settled scroll until physics handoff")
	_expect(
		scoreboard.is_final_victory_handoff_pending(),
		"player final victory should mark the process-to-physics handoff pending"
	)
	_expect(
		int(scoreboard.update_scoreboard(1.0)) == ScoreboardState.UPDATE_NONE,
		"pending final victory should not repeat its reset result"
	)
	_expect(scoreboard.release_final_victory_handoff(), "fallback should release the pending final-victory hold once")
	_expect(not scoreboard.is_active(), "released final victory should clear after replay handoff")
	_expect(
		not scoreboard.release_final_victory_handoff(),
		"released final-victory hold should remain one-shot"
	)


func _verify_final_defeat_keeps_regular_result_hold() -> void:
	var scoreboard: Object = ScoreboardState.new()
	scoreboard.start(0, MatchScoreState.WIN_GOAL, true, "boss", MatchScoreState.WIN_GOAL)
	_expect(
		is_equal_approx(scoreboard.get_total_duration(), ScoreboardState.SCOREBOARD_TOTAL_DURATION),
		"final defeat should retain the regular result-screen duration"
	)
	_expect(
		int(scoreboard.update_scoreboard(ScoreboardState.SCOREBOARD_TOTAL_DURATION - 0.01)) == ScoreboardState.UPDATE_NONE,
		"final defeat should remain active until the regular result hold finishes"
	)
	_expect(
		int(scoreboard.update_scoreboard(0.02)) == ScoreboardState.UPDATE_RESET_GAME,
		"final defeat should not inherit the extended victory celebration hold"
	)


func _verify_scoreboard_preserves_overtime_snapshot() -> void:
	var scoreboard: Object = ScoreboardState.new()
	scoreboard.start(6, 6, false, "boss", MatchScoreState.WIN_GOAL, true, 8)
	_expect(scoreboard.is_deuce_mode(), "6:6 scoreboard should preserve overtime entry state")
	_expect(scoreboard.get_deuce_goal() == 8, "6:6 scoreboard should expose the eight-point overtime target")
	_expect(scoreboard.get_current_victory_goal() == 8, "overtime scoreboard should expose the active target")
	scoreboard.start(7, 6, false, "player", MatchScoreState.WIN_GOAL, true, 8)
	_expect(scoreboard.is_deuce_mode(), "overtime state should stay latched when the score is no longer tied")
	_expect(scoreboard.get_current_victory_goal() == 8, "7:6 should retain the current overtime target")
	scoreboard.reset()
	_expect(not scoreboard.is_deuce_mode(), "full scoreboard reset should clear overtime state")
	_expect(scoreboard.get_current_victory_goal() == MatchScoreState.WIN_GOAL, "full reset should restore the regular target")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

extends RefCounted

const Score := preload("res://scripts/core/match_score_state.gd")

# Only accepted scores reach this codec. Restoring never calls score_for or
# Ember.accept_score: goals precede score injection, then presentation sync.
static func capture(score: Object, ember: Object, round_state: Object) -> Dictionary:
	if score == null or ember == null or round_state == null: return {}
	return {
		"player": int(score.player_score), "boss": int(score.boss_score),
		"ember_mode": bool(score.is_ember_mode()),
		"entry_win_goal": int(score.get_win_goal()), "entry_loss_goal": int(score.get_loss_goal()) if score.is_ember_mode() else Score.WIN_GOAL,
		"deuce_mode": bool(score.deuce_mode), "deuce_goal": int(score.deuce_goal),
		"entry_ember_max": int(ember.entry_ember_max),
		"next_player_serves": bool(round_state.does_player_serve()),
		"terminal": "victory" if score.is_match_won() else ("defeat" if score.is_player_defeated() else "serve"),
	}


static func validate(data: Dictionary) -> bool:
	for key in ["player", "boss", "entry_win_goal", "entry_loss_goal", "deuce_goal", "entry_ember_max"]:
		if typeof(data.get(key)) != TYPE_INT or int(data[key]) < 0: return false
	for key in ["ember_mode", "deuce_mode", "next_player_serves"]:
		if typeof(data.get(key)) != TYPE_BOOL: return false
	if data.entry_win_goal < 1 or data.entry_loss_goal < 1: return false
	if not data.ember_mode and (data.entry_win_goal != Score.WIN_GOAL or data.entry_loss_goal != Score.WIN_GOAL): return false
	if data.ember_mode and (data.entry_ember_max < data.entry_loss_goal or data.deuce_mode): return false
	if data.deuce_goal < Score.DEUCE_GOAL_BASE or data.deuce_goal > Score.DEUCE_GOAL_MAX: return false
	var probe := Score.new()
	if data.ember_mode: probe.configure_ember_goal(data.entry_loss_goal, data.entry_win_goal)
	probe.force_score(data.player, data.boss)
	if probe.deuce_mode != data.deuce_mode or probe.deuce_goal != data.deuce_goal: return false
	var terminal := "victory" if probe.is_match_won() else ("defeat" if probe.is_player_defeated() else "serve")
	return data.get("terminal") == terminal


static func restore(data: Dictionary, score: Object, ember: Object, round_state: Object, scoreboard: Object, run_state: Object) -> bool:
	if not validate(data) or score == null or ember == null or round_state == null or scoreboard == null or run_state == null: return false
	if data.ember_mode:
		score.configure_ember_goal(data.entry_loss_goal, data.entry_win_goal)
	else:
		score.reset()
	score.force_score(data.player, data.boss)
	# Bind the projection without replaying begin_battle's intro/entry mutations.
	ember.set("_run_state", run_state)
	ember.set("_score", score)
	ember.entry_ember_max = data.entry_ember_max
	ember.boss_max = data.entry_win_goal
	ember.first_battle_intro = false
	ember.battle_started_msec = Time.get_ticks_msec()
	ember.last_event = {}
	ember.set("_last_run_event", run_state.ember_last_event)
	ember.sync()
	round_state.cancel_hitstop()
	round_state.set_player_serves(data.next_player_serves)
	round_state.start_scoreboard_wait()
	scoreboard.start(data.player, data.boss, data.terminal != "serve", "boss" if data.next_player_serves else "player", data.entry_win_goal, data.deuce_mode, data.deuce_goal)
	scoreboard.sync_score_rules(score, ember)
	return true

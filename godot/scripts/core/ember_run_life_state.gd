extends RefCounted

# Read-only projection for Batch 2. Event dictionaries change at boundaries;
# sync() only updates scalars/references and allocates nothing per frame.
var rules_active := false
var player_current := 0
var player_max := 0
var boss_current := 0
var boss_max := 0
var last_event: Dictionary = {}
var last_ember_both := false
var battle_started_msec := 0
# Version-1 combat checkpoint compatibility; no longer used for reward tiers.
var entry_ember_max := 0
var first_battle_intro := false
var _run_state: Object = null
var _score: Object = null
var _last_run_event: Dictionary = {}
var _hold_started_msec := -1


func begin_battle(run_state: Object, score: Object) -> void:
	_run_state = run_state
	_score = score
	rules_active = score != null and score.is_ember_mode()
	battle_started_msec = Time.get_ticks_msec()
	entry_ember_max = int(run_state.get_ember_max())
	first_battle_intro = not bool(run_state.ember_intro_seen)
	run_state.ember_intro_seen = true
	boss_max = int(score.get_win_goal())
	last_event = {}
	_last_run_event = run_state.ember_last_event
	_hold_started_msec = -1
	sync()


func reset() -> void:
	rules_active = false
	first_battle_intro = false
	_run_state = null
	_score = null
	last_event = {}
	_last_run_event = {}
	last_ember_both = false
	_hold_started_msec = -1


func sync() -> void:
	if _run_state == null or _score == null:
		return
	rules_active = bool(_score.is_ember_mode())
	player_current = int(_run_state.get_ember())
	player_max = int(_run_state.get_ember_max())
	boss_current = maxi(0, boss_max - int(_score.player_score))
	last_ember_both = rules_active and bool(_score.is_last_ember_both())
	if _last_run_event != _run_state.ember_last_event:
		_last_run_event = _run_state.ember_last_event
		last_event = _last_run_event


# live=true: 라운드가 끝나지 않은 채 꺼지는 불씨(혼란의 틈의 공 하나를 놓침). 상단 미니판은 서브 대기가
# 아니어도 그 자리에서 흔들고 끈다(ember_round_presentation). 기록 종류는 그대로 "round" 다.
func accept_score(scoring_side: String, live: bool = false) -> void:
	if not rules_active or _score == null or not _score.is_ember_mode():
		return
	if scoring_side == "boss":
		_run_state.apply_ember_delta(-1, "round_lost")
	else:
		last_event = {"side": "boss", "from": boss_current, "to": maxi(0, boss_current - 1),
			"msec": Time.get_ticks_msec(), "kind": "round"}
	sync()
	if live:
		# 런 상태의 기록 사전은 건드리지 않는다(다음 sync 는 같은 기록이라 이 사본을 덮지 않는다).
		last_event = last_event.duplicate()
		last_event["live"] = true


func should_hold_final(presentation: Object, current_msec: int = -1) -> bool:
	if not rules_active or (player_current > 0 and boss_current > 0):
		_hold_started_msec = -1
		return false
	if presentation == null or not presentation.has_method("is_final_extinguish_active"):
		return false
	if not bool(presentation.is_final_extinguish_active()):
		return false
	var now := Time.get_ticks_msec() if current_msec < 0 else current_msec
	if _hold_started_msec < 0:
		_hold_started_msec = now
	return now - _hold_started_msec < 900

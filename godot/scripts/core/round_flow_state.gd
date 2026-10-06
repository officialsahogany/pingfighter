extends RefCounted

const RuntimePerkModalTimeShift := preload("res://scripts/core/runtime_perk_modal_time_shift.gd")
const MatchScoreState := preload("res://scripts/core/match_score_state.gd")
const ShortHitstopState := preload("res://scripts/core/short_hitstop_state.gd")

const SERVE_DELAY := 1.0
const SERVE_BANNER_DURATION := 0.85
const ROUND_RESTART_NOTICE_DURATION := 1.0
const DEUCE_ENTRY_ANNOUNCEMENT_DURATION := 1.55
const DEUCE_ENTRY_DISMISS_LOCK_DURATION := 1.0
# 탑 분노 전투 시작 변신(사용자 2026-10-07): 공 생성 인트로가 분노 전투를 무장하면 보스는 평상 모습으로 나타나고,
# 인트로가 경기를 넘기는 순간 이 발표자로 재시작 보류를 걸어 서브를 막은 채 떨다가 어둠이 터지며 분노 모습이 된다.
# 연출 구간은 boss_enraged_transformation_visual.gd 가 이 길이의 진행도로 나눈다.
const ENRAGED_TRANSFORMATION_PRESENTER := "boss_enraged_transformation"
const ENRAGED_TRANSFORMATION_DURATION := 2.7

var round_start_time_msec := 0
var serve_timer := 0.0
var serve_target_delay := SERVE_DELAY
var waiting_for_serve := true
var player_serves := true
var serve_banner_timer := 0.0
var round_restart_notice_timer := 0.0
# 재시작 알림을 다른 연출이 직접 그릴 때의 발표자(예: 반전결 "foul_whistle"). 비어 있으면 일반 "재시작!" 알림이 그려진다.
var round_restart_notice_presenter := ""
var round_restart_notice_duration := ROUND_RESTART_NOTICE_DURATION
# 공 생성 인트로가 분노 전투에 건 변신 무장. 인트로가 경기를 넘길 때 변신 보류로 바뀌고, 서브·리셋이 지운다.
var _enraged_transformation_armed := false
var deuce_entry_announcement_timer := 0.0
var deuce_entry_announcement_elapsed := 0.0
var deuce_entry_goal := MatchScoreState.DEUCE_GOAL_BASE
var _deuce_entry_announcement_active := false
var _deuce_entry_announcement_pending := false
var _runtime_perk_modal_pause_started_msec := -1
var _hitstop_state: Object = ShortHitstopState.new()


func get_hitstop_state() -> Object:
	return _hitstop_state


func cancel_hitstop() -> void:
	_hitstop_state.reset()


func reset_game() -> void:
	player_serves = true
	round_start_time_msec = 0
	_runtime_perk_modal_pause_started_msec = -1
	reset_round_wait()


# 퍽 모달 동안 벽시계 앵커 동결. 라운드 시작 시각은 초반 잠금 / 경과 판정의
# 공용 기준점이라, 밀지 않으면 모달을 연 만큼 라운드가 늙어 보인다.
# 규칙은 runtime_perk_modal_time_shift.gd 참조.
func pause_runtime_perk_modal_time(current_msec: int) -> void:
	_runtime_perk_modal_pause_started_msec = RuntimePerkModalTimeShift.begin_pause(
		_runtime_perk_modal_pause_started_msec, current_msec
	)


func resume_runtime_perk_modal_time(current_msec: int) -> void:
	if _runtime_perk_modal_pause_started_msec < 0:
		return
	var pause_started_msec: int = _runtime_perk_modal_pause_started_msec
	_runtime_perk_modal_pause_started_msec = -1
	shift_runtime_perk_modal_time(pause_started_msec, current_msec)


func shift_runtime_perk_modal_time(pause_started_msec: int, resumed_msec: int) -> void:
	var delta_msec: int = RuntimePerkModalTimeShift.resolve_paused_duration(pause_started_msec, resumed_msec)
	if delta_msec <= 0:
		return
	round_start_time_msec = RuntimePerkModalTimeShift.shift_anchor(round_start_time_msec, delta_msec)


func reset_round_wait() -> void:
	cancel_hitstop()
	waiting_for_serve = true
	serve_timer = 0.0
	serve_target_delay = SERVE_DELAY
	serve_banner_timer = 0.0
	round_restart_notice_timer = 0.0
	round_restart_notice_presenter = ""
	deuce_entry_announcement_timer = 0.0
	deuce_entry_announcement_elapsed = 0.0
	deuce_entry_goal = MatchScoreState.DEUCE_GOAL_BASE
	_enraged_transformation_armed = false
	_deuce_entry_announcement_active = false
	_deuce_entry_announcement_pending = false


func start_scoreboard_wait() -> void:
	cancel_hitstop()
	serve_timer = 0.0
	serve_target_delay = SERVE_DELAY


func prepare_serve_after_scoreboard() -> void:
	cancel_hitstop()
	waiting_for_serve = true
	serve_timer = 0.0
	serve_target_delay = SERVE_DELAY
	if _deuce_entry_announcement_pending:
		_deuce_entry_announcement_pending = false
		_deuce_entry_announcement_active = true
		deuce_entry_announcement_timer = DEUCE_ENTRY_ANNOUNCEMENT_DURATION
		deuce_entry_announcement_elapsed = 0.0
		serve_banner_timer = 0.0
	else:
		_deuce_entry_announcement_active = false
		deuce_entry_announcement_timer = 0.0
		deuce_entry_announcement_elapsed = 0.0
		serve_banner_timer = SERVE_BANNER_DURATION


func queue_deuce_entry_announcement(current_goal: int = MatchScoreState.DEUCE_GOAL_BASE) -> void:
	_deuce_entry_announcement_pending = true
	deuce_entry_goal = clampi(
		current_goal,
		MatchScoreState.DEUCE_GOAL_BASE,
		MatchScoreState.DEUCE_GOAL_MAX
	)


func pause_serve_for_intro() -> void:
	cancel_hitstop()
	waiting_for_serve = false
	serve_timer = 0.0
	serve_target_delay = SERVE_DELAY
	serve_banner_timer = 0.0
	round_restart_notice_timer = 0.0
	round_restart_notice_presenter = ""
	deuce_entry_announcement_timer = 0.0
	deuce_entry_announcement_elapsed = 0.0
	_deuce_entry_announcement_active = false
	_deuce_entry_announcement_pending = false


func prepare_serve_after_intro() -> void:
	cancel_hitstop()
	waiting_for_serve = true
	serve_timer = 0.0
	serve_target_delay = SERVE_DELAY


func update_waiting(delta: float, target_delay: float = SERVE_DELAY) -> bool:
	if not waiting_for_serve:
		return false
	serve_target_delay = max(0.0, target_delay)
	serve_timer += delta
	return serve_timer >= serve_target_delay


func begin_serve(start_time_msec: int) -> void:
	cancel_hitstop()
	waiting_for_serve = false
	serve_timer = 0.0
	serve_target_delay = SERVE_DELAY
	serve_banner_timer = 0.0
	round_restart_notice_timer = 0.0
	round_restart_notice_presenter = ""
	deuce_entry_announcement_timer = 0.0
	deuce_entry_announcement_elapsed = 0.0
	_deuce_entry_announcement_active = false
	_deuce_entry_announcement_pending = false
	_enraged_transformation_armed = false
	round_start_time_msec = start_time_msec


func update_deuce_entry_announcement(delta: float) -> bool:
	if not _deuce_entry_announcement_active:
		return false
	deuce_entry_announcement_elapsed += max(0.0, delta)
	# The timer remains positive as a compatibility-active marker. Unlike the
	# ordinary banners, this presentation has no automatic expiry: only a new
	# dismissal click may hand control to the serve banner.
	deuce_entry_announcement_timer = DEUCE_ENTRY_ANNOUNCEMENT_DURATION
	return true


func dismiss_deuce_entry_announcement() -> bool:
	if not can_dismiss_deuce_entry_announcement():
		return false
	_deuce_entry_announcement_active = false
	deuce_entry_announcement_timer = 0.0
	deuce_entry_announcement_elapsed = 0.0
	serve_banner_timer = SERVE_BANNER_DURATION
	return true


func is_deuce_entry_announcement_active() -> bool:
	return _deuce_entry_announcement_active


func can_dismiss_deuce_entry_announcement() -> bool:
	return (
		_deuce_entry_announcement_active
		and deuce_entry_announcement_elapsed >= DEUCE_ENTRY_DISMISS_LOCK_DURATION
	)


func get_deuce_entry_announcement_timer() -> float:
	return deuce_entry_announcement_timer


func get_deuce_entry_announcement_elapsed() -> float:
	return deuce_entry_announcement_elapsed


func get_deuce_entry_announcement_duration() -> float:
	return DEUCE_ENTRY_ANNOUNCEMENT_DURATION


func get_deuce_entry_dismiss_lock_duration() -> float:
	return DEUCE_ENTRY_DISMISS_LOCK_DURATION


func has_pending_deuce_entry_announcement() -> bool:
	return _deuce_entry_announcement_pending


func update_serve_banner(delta: float) -> bool:
	if serve_banner_timer <= 0.0:
		return false
	serve_banner_timer = max(0.0, serve_banner_timer - max(0.0, delta))
	return serve_banner_timer > 0.0


func start_round_restart_notice() -> void:
	round_restart_notice_timer = ROUND_RESTART_NOTICE_DURATION
	round_restart_notice_duration = ROUND_RESTART_NOTICE_DURATION
	round_restart_notice_presenter = ""
	serve_timer = 0.0


# 재시작 서브 보류를 걸되 일반 "재시작!" 알림은 그리지 않는다: 발표자 연출(반전결)이 재시작 문구를 직접 그린다.
# 보류 길이는 발표자가 정한다(반전결은 발동 순간부터 리셋 박자까지, 리셋 박자에 다시 1초).
func hold_round_restart_notice(presenter: String, duration: float = ROUND_RESTART_NOTICE_DURATION) -> void:
	round_restart_notice_timer = maxf(0.0, duration)
	round_restart_notice_duration = maxf(0.001, duration)
	round_restart_notice_presenter = presenter
	serve_timer = 0.0


func update_round_restart_notice(delta: float) -> bool:
	if round_restart_notice_timer <= 0.0:
		return false
	round_restart_notice_timer = max(0.0, round_restart_notice_timer - max(0.0, delta))
	if round_restart_notice_timer <= 0.0:
		round_restart_notice_presenter = ""
	return round_restart_notice_timer > 0.0


func is_round_restart_notice_active() -> bool:
	return round_restart_notice_timer > 0.0


func get_round_restart_notice_timer() -> float:
	return round_restart_notice_timer


func get_round_restart_notice_duration() -> float:
	return round_restart_notice_duration


func get_round_restart_notice_presenter() -> String:
	return round_restart_notice_presenter


# 공 생성 인트로가 시작할 때 부른다: 분노 전투면 무장한다(보스는 인트로 내내 평상 모습). 분노가 아니면 해제한다.
func arm_enraged_transformation(enraged: bool) -> void:
	_enraged_transformation_armed = enraged


# 인트로가 경기를 넘길 때 부른다: 무장돼 있으면 변신 보류(서브 막기)를 건다. 반환값 = 변신을 시작했는지. 한 번만 시작한다.
func begin_enraged_transformation() -> bool:
	var armed := _enraged_transformation_armed
	_enraged_transformation_armed = false
	if not armed:
		return false
	hold_round_restart_notice(ENRAGED_TRANSFORMATION_PRESENTER, ENRAGED_TRANSFORMATION_DURATION)
	return true


func is_enraged_transformation_armed() -> bool:
	return _enraged_transformation_armed


# 변신 보류가 걸려 있는가(다른 발표자가 보류를 덮으면 끝난 것으로 본다).
func is_enraged_transformation_active() -> bool:
	return round_restart_notice_timer > 0.0 and round_restart_notice_presenter == ENRAGED_TRANSFORMATION_PRESENTER


# 변신 진행도 0~1. 변신 중이 아니면 -1.
func get_enraged_transformation_progress() -> float:
	if not is_enraged_transformation_active():
		return -1.0
	return clampf(1.0 - round_restart_notice_timer / maxf(0.001, round_restart_notice_duration), 0.0, 1.0)


func is_serve_banner_active() -> bool:
	return serve_banner_timer > 0.0


func get_serve_banner_timer() -> float:
	return serve_banner_timer


func get_serve_banner_duration() -> float:
	return SERVE_BANNER_DURATION


func set_player_serves(value: bool) -> void:
	player_serves = value


func is_waiting_for_serve() -> bool:
	return waiting_for_serve


func does_player_serve() -> bool:
	return player_serves


func get_round_start_time_msec() -> int:
	return round_start_time_msec


func get_snapshot() -> Dictionary:
	return {
		"round_start_time_msec": round_start_time_msec,
		"serve_timer": serve_timer,
		"waiting_for_serve": waiting_for_serve,
		"player_serves": player_serves,
		"serve_delay": serve_target_delay,
		"serve_banner_timer": serve_banner_timer,
		"serve_banner_duration": SERVE_BANNER_DURATION,
		"round_restart_notice_timer": round_restart_notice_timer,
		"round_restart_notice_duration": round_restart_notice_duration,
		"round_restart_notice_presenter": round_restart_notice_presenter,
		"deuce_entry_announcement_timer": deuce_entry_announcement_timer,
		"deuce_entry_announcement_elapsed": deuce_entry_announcement_elapsed,
		"deuce_entry_announcement_duration": DEUCE_ENTRY_ANNOUNCEMENT_DURATION,
		"deuce_entry_dismiss_lock_duration": DEUCE_ENTRY_DISMISS_LOCK_DURATION,
		"deuce_entry_can_dismiss": can_dismiss_deuce_entry_announcement(),
		"deuce_entry_announcement_active": _deuce_entry_announcement_active,
		"deuce_entry_announcement_pending": _deuce_entry_announcement_pending,
		"deuce_entry_goal": deuce_entry_goal,
	}

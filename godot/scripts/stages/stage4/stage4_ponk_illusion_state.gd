extends RefCounted

const PerfEventTrace := preload("res://scripts/core/battle_perf_event_trace.gd")
const MatchScoreRules := preload("res://scripts/core/match_score_state.gd")

# 2026-07-31 7점제 재보정: 4/5(80%) -> 6/7(86%). 온라인·연습·직접 진입(7점제)에서 쓴다.
const ILLUSION_UNLOCK_PLAYER_SCORE := 6
# 2026-09-13 불씨제 재튜닝: 7점제의 6/7(승리 1점 전)을 "보스 마지막 불씨"로 옮긴다.
# 비율 환산(boss_phase_score = floor(득점×7/보스 불씨))은 층 보스 불씨 2~7에서
# 불씨 7 이상일 때만 6에 닿아 탑 런에서는 사실상 영구 잠김이었다. 불씨 모드에서는
# 남은 보스 불씨(승리 목표 - 득점)가 이 값 이하가 되는 비종료 득점에서 해금한다.
# (같은 날 환산기도 "마지막 불씨 = 6"으로 개정돼 투영과 일치한다. 이 소유자 규칙은
#  카드 문구·7점제 int 경로를 함께 가진 정본으로 유지한다.)
const ILLUSION_UNLOCK_BOSS_EMBER_REMAINING := 1
const ILLUSION_DURATION_FRAMES := 360.0
const ILLUSION_COOLDOWN_SEC := 70.0
const ILLUSION_FIRST_CAST_DELAY_FRAMES := 180.0
const ILLUSION_AWAKEN_BURST_FRAMES := 90.0
const ILLUSION_AWAKEN_STAGE_LOCKED := 0
const ILLUSION_AWAKEN_STAGE_WAIT_SERVE := 1
const ILLUSION_AWAKEN_STAGE_SERVE_WAIT := 2
const ILLUSION_AWAKEN_STAGE_COUNTDOWN := 3
const ILLUSION_AWAKEN_STAGE_LOOP := 4

# Mutable owner for Ponk's illusion-ripple unlock, first-cast ceremony,
# cooldown loop, active duration, and awaken-aura projection. The runtime
# coordinator keeps frame/reset ordering; FX hosts remain externally owned.

var illusion_unlocked := false
var illusion_awaken_stage := ILLUSION_AWAKEN_STAGE_LOCKED
var illusion_first_cast_delay_frames := 0.0
var illusion_awaken_burst_frames := 0.0
var illusion_awaken_burst_played := false
var illusion_active := false
var illusion_timer_frames := 0.0
var illusion_cooldown_seconds := 0.0
var illusion_aura_enraged := false
# 표시 전용 투영(체크포인트 비대상): 카드 트리거 문구가 불씨 규칙을 보여줄지.
# 라이브 update(컨텍스트/score_state)와 득점 스냅샷에서 매번 재동기된다.
var illusion_ember_rules := false


func reset() -> void:
	illusion_unlocked = false
	illusion_awaken_stage = ILLUSION_AWAKEN_STAGE_LOCKED
	illusion_first_cast_delay_frames = 0.0
	illusion_awaken_burst_frames = 0.0
	illusion_awaken_burst_played = false
	illusion_active = false
	illusion_timer_frames = 0.0
	illusion_cooldown_seconds = 0.0
	illusion_aura_enraged = false
	illusion_ember_rules = false


func reset_round() -> void:
	illusion_active = false
	illusion_timer_frames = 0.0
	illusion_awaken_burst_frames = 0.0


func clear_stage_transients() -> void:
	illusion_active = false
	illusion_timer_frames = 0.0
	illusion_awaken_burst_frames = 0.0
	illusion_aura_enraged = false


# score: 득점 결과 스냅샷(Dictionary, 제품 경로 — 불씨/7점제를 스스로 판별) 또는
# 7점제 플레이어 점수(int, 레거시 씰 경로). 종료 득점은 새 페이즈를 열지 않는다.
func handle_score_event(scoring_side: String, score: Variant) -> void:
	var score_result: Dictionary = {}
	if score is Dictionary:
		score_result = score
		sync_score_rules(bool(score_result.get("ember_mode", false)))
	if scoring_side != "player" or illusion_unlocked:
		return
	if score is Dictionary:
		if not is_unlock_reached(score_result):
			return
	elif int(score) < ILLUSION_UNLOCK_PLAYER_SCORE:
		return
	illusion_unlocked = true
	illusion_awaken_stage = ILLUSION_AWAKEN_STAGE_WAIT_SERVE
	illusion_first_cast_delay_frames = 0.0


func sync_score_rules(ember_rules: bool) -> void:
	illusion_ember_rules = ember_rules


static func boss_ember_remaining(score_result: Dictionary) -> int:
	return int(score_result.get("win_goal", MatchScoreRules.WIN_GOAL)) - int(score_result.get("player_score", 0))


static func is_unlock_reached(score_result: Dictionary) -> bool:
	if MatchScoreRules.is_boss_phase_terminal(score_result):
		return false
	if bool(score_result.get("ember_mode", false)):
		return boss_ember_remaining(score_result) <= ILLUSION_UNLOCK_BOSS_EMBER_REMAINING
	return int(score_result.get("player_score", 0)) >= ILLUSION_UNLOCK_PLAYER_SCORE


func set_aura_enraged(value: bool) -> void:
	illusion_aura_enraged = value


func update_cooldown(delta: float) -> void:
	if not illusion_unlocked:
		return
	illusion_cooldown_seconds = maxf(0.0, illusion_cooldown_seconds - maxf(0.0, delta))


func update_awaken_burst(fps_scale: float) -> void:
	if illusion_awaken_burst_frames <= 0.0:
		return
	illusion_awaken_burst_frames = maxf(
		0.0,
		illusion_awaken_burst_frames - maxf(0.0, fps_scale)
	)


func update_awaken_state(fps_scale: float, serve_waiting: bool, cooldown_paused: bool) -> bool:
	if not illusion_unlocked:
		return false
	if illusion_awaken_stage <= ILLUSION_AWAKEN_STAGE_LOCKED or illusion_awaken_stage >= ILLUSION_AWAKEN_STAGE_LOOP:
		return false
	if illusion_awaken_stage == ILLUSION_AWAKEN_STAGE_WAIT_SERVE:
		if serve_waiting:
			illusion_awaken_stage = ILLUSION_AWAKEN_STAGE_SERVE_WAIT
			illusion_first_cast_delay_frames = ILLUSION_FIRST_CAST_DELAY_FRAMES
		return false
	if illusion_awaken_stage == ILLUSION_AWAKEN_STAGE_SERVE_WAIT:
		if serve_waiting or cooldown_paused:
			return false
		illusion_awaken_stage = ILLUSION_AWAKEN_STAGE_COUNTDOWN
		illusion_first_cast_delay_frames = ILLUSION_FIRST_CAST_DELAY_FRAMES
		_arm_awaken_burst()
		return false
	if illusion_awaken_stage != ILLUSION_AWAKEN_STAGE_COUNTDOWN:
		return false
	if serve_waiting:
		illusion_awaken_stage = ILLUSION_AWAKEN_STAGE_SERVE_WAIT
		illusion_first_cast_delay_frames = ILLUSION_FIRST_CAST_DELAY_FRAMES
		return false
	if cooldown_paused or not can_activate(serve_waiting):
		return false
	illusion_first_cast_delay_frames = maxf(
		0.0,
		illusion_first_cast_delay_frames - maxf(0.0, fps_scale)
	)
	if illusion_first_cast_delay_frames > 0.0:
		return false
	activate()
	return true


func can_activate(serve_waiting: bool) -> bool:
	return illusion_unlocked and not illusion_active and not serve_waiting


func can_auto_activate(serve_waiting: bool) -> bool:
	return (
		illusion_unlocked
		and illusion_awaken_stage >= ILLUSION_AWAKEN_STAGE_LOOP
		and illusion_cooldown_seconds <= 0.0
		and can_activate(serve_waiting)
	)


func force_activate() -> bool:
	activate()
	return illusion_active


func activate() -> void:
	illusion_unlocked = true
	illusion_awaken_stage = ILLUSION_AWAKEN_STAGE_LOOP
	illusion_first_cast_delay_frames = 0.0
	illusion_active = true
	PerfEventTrace.emit(11, 106)
	illusion_timer_frames = ILLUSION_DURATION_FRAMES
	illusion_cooldown_seconds = ILLUSION_COOLDOWN_SEC


func consume_parried() -> void:
	illusion_unlocked = true
	illusion_awaken_stage = ILLUSION_AWAKEN_STAGE_LOOP
	illusion_first_cast_delay_frames = 0.0
	illusion_active = false
	illusion_timer_frames = 0.0
	illusion_cooldown_seconds = ILLUSION_COOLDOWN_SEC


func update_active(fps_scale: float) -> void:
	if not illusion_active:
		return
	illusion_timer_frames = maxf(0.0, illusion_timer_frames - maxf(0.0, fps_scale))
	if illusion_timer_frames <= 0.0:
		illusion_active = false


func get_awaken_aura_intensity(context: Dictionary = {}) -> float:
	if bool(context.get("stage4_illusion_active", illusion_active)):
		return 1.0
	if not bool(context.get("stage4_illusion_unlocked", illusion_unlocked)):
		return 0.0
	var awaken_stage := int(context.get("stage4_illusion_awaken_stage", illusion_awaken_stage))
	if awaken_stage < ILLUSION_AWAKEN_STAGE_SERVE_WAIT:
		return 0.0
	if awaken_stage == ILLUSION_AWAKEN_STAGE_SERVE_WAIT:
		return 0.42
	if awaken_stage == ILLUSION_AWAKEN_STAGE_COUNTDOWN:
		var total: float = maxf(1.0, float(context.get(
			"stage4_illusion_first_cast_delay_total",
			ILLUSION_FIRST_CAST_DELAY_FRAMES
		)))
		var remaining: float = clampf(float(context.get(
			"stage4_illusion_first_cast_delay",
			illusion_first_cast_delay_frames
		)), 0.0, total)
		return clampf(0.34 + (1.0 - remaining / total) * 0.66, 0.0, 1.0)
	return 0.55


func get_snapshot() -> Dictionary:
	return {
		"illusion_unlocked": illusion_unlocked,
		"illusion_awaken_stage": illusion_awaken_stage,
		"illusion_first_cast_delay_frames": illusion_first_cast_delay_frames,
		"illusion_awaken_burst_frames": illusion_awaken_burst_frames,
		"illusion_awaken_burst_played": illusion_awaken_burst_played,
		"illusion_active": illusion_active,
		"illusion_timer_frames": illusion_timer_frames,
		"illusion_cooldown_seconds": illusion_cooldown_seconds,
		"illusion_aura_enraged": illusion_aura_enraged,
	}


func get_actor_draw_context(modular_ready: bool) -> Dictionary:
	return {
		"stage4_illusion_unlocked": illusion_unlocked,
		"stage4_illusion_awaken_stage": illusion_awaken_stage,
		"stage4_illusion_first_cast_delay": illusion_first_cast_delay_frames,
		"stage4_illusion_first_cast_delay_total": ILLUSION_FIRST_CAST_DELAY_FRAMES,
		"stage4_illusion_awaken_burst": illusion_awaken_burst_frames,
		"stage4_illusion_awaken_burst_total": ILLUSION_AWAKEN_BURST_FRAMES,
		"stage4_illusion_active": illusion_active,
		"stage4_illusion_timer": illusion_timer_frames,
		"stage4_illusion_duration_total": ILLUSION_DURATION_FRAMES,
		"stage4_illusion_cooldown_remaining": illusion_cooldown_seconds,
		"stage4_illusion_cooldown_total": ILLUSION_COOLDOWN_SEC,
		"stage4_illusion_awaken_aura_intensity": get_awaken_aura_intensity(),
		"stage4_illusion_awaken_aura_enraged": illusion_aura_enraged,
		"stage4_illusion_awaken_aura_modular_ready": modular_ready,
	}


func _arm_awaken_burst() -> void:
	if illusion_awaken_burst_played:
		return
	illusion_awaken_burst_frames = ILLUSION_AWAKEN_BURST_FRAMES
	illusion_awaken_burst_played = true

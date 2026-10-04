extends RefCounted

# 보스 흔들림 게이지와 무너짐 (득점의 손맛 실험 B2, 2026-09-29).
#
# 왜: 상위 리그의 기본 타구는 보스의 실수 굴림에 기대야 점수가 된다(GRT-009: 보스는 벽 반사까지
# 매 프레임 정확히 예측한다). 가장자리 강타·보스를 크게 휘두르는 코스·초식·상태이상이 보스를 흔들고,
# 가득 차면 보스가 잠깐 헬렐레(스턴)에 빠져 "읽히는 결정타 기회"가 생긴다.
#
# 소유: 게임플레이 상태만 가진다(그리기 없음). 레지스트리 모듈 scoring_feel_runtime 이 한 벌을 들고
# 공 경로(패들 타격)·효과 틱·득점 초크 포인트가 같은 인스턴스를 부른다. 소유자 스냅샷 키가 아니므로
# 공 경로 중간 기록이 프레임 끝에 환불되는 일이 없다(GRT-049).
#
# 무너짐은 새 스턴 체계를 만들지 않는다. status_effect_state.apply_status("boss", "stun") 한 곳을 쓰므로
# 보스 이동·예측 정지, 보스별 스턴 시트(헬렐레), 별 오버레이가 기존 규칙 그대로 따라온다.
#
# 헬렐레는 짧다(사용자 2026-10-03 실플레이: "게이지차서 상대가 스턴걸리면 무조건 거의 이기던데").
# 9/29 2차에는 헬렐레를 무너짐 타구가 보스 줄에 닿을 때까지 늘려, 멈춘 보스(패들 100px)만 피해 치면 1334px 전장에서
# 득점이 사실상 확정이었다. 이제 헬렐레는 무너짐 타구 비행의 앞부분(챔피언 60%)만 덮고, 보스는 정신을 차려 남은 시간에
# 공을 쫓는다. 그 공이 끝날 때까지 보스는 대시(구조 돌진)를 못 쓴다(대시 굴림 운으로 막히지 않게). 그래서 보스 가까이
# 친 공·느린 공은 막히고, 빠르고 멀리 보낸 공만 들어간다. 결정타는 "무너뜨린 그 공이 보스에 닿지 않고 득점"이다.
# 스킬 봉인은 따라오지 않는다: 공통 봉인 체계가 없고 스턴을 보는 스킬 소유자는 일부뿐이다(비연·묵현·우레·단홍·
# 탑 원숭이·산적 폭탄). 타격 발동 카드 19장 중 대부분은 헬렐레 중에도 보스가 공을 받아치면 발동한다(9/29 조사).
# 스턴 중 보스 패들은 공을 그대로 막는다 — 플레이어가 보스를 피해 쳐야 결정타다.
#
# 가득 차도 곧바로 무너지지 않는다. 대기(게이지 금빛 깜빡임)에 들어가고, 플레이어의 다음 타구가 보스 쪽으로 가는
# 순간 무너진다. 채운 타구 그 공에서 바로 무너지면 결정타가 운이 된다 — 대기를 보고 멈출 보스를 피해 칠 틈을 준다.
#
# RNG: 굴림이 없다. 같은 사건 순서면 같은 결과다.

const BattleSceneConfig := preload("res://scripts/core/battle_scene_config.gd")

const SOURCE := "scoring_feel_posture_break"
const TARGET_BOSS := "boss"
const STATUS_STUN := "stun"
const STATUS_DASH_BLOCK := "dash_block"

const GAUGE_MAX := 100.0

const KIND_EDGE_HIT := "edge_hit"
const KIND_SWEET_SPOT := "sweet_spot"
const KIND_HIT_WHILE_DEBUFFED := "hit_while_debuffed"
# 휘두르기는 먼 쪽/가까운 쪽을 따로 센다(충전량이 달라 빈도 재계산에 둘을 나눠 써야 한다).
const KIND_BOSS_SCRAMBLE_FAR := "boss_scramble_far"
const KIND_BOSS_SCRAMBLE_NEAR := "boss_scramble_near"
const KIND_SKILL_SHOT_RETURN := "skill_shot_return"
const KIND_FRESH_DEBUFF := "fresh_debuff"

# 9/29 빈도 프로브(실제 1층 달지 격전을 자동 플레이어로 끝까지, tools/scoring_feel_frequency_probe.gd)로 조정했다.
# 첫 값(가장자리 12·정타 8·휘둘림 12/6·초식 18·상태이상 20·상태이상 중 10, 보스 득점 때 절반 유지)은 기본 타구만으로
# 격전 한 전투에 무너짐 0.2회(21전 4회)라 결정타가 거의 나오지 않았다. 기본 충전 ×2.5, 초식·상태이상 ×1.5,
# 보스 득점 때 75% 유지로 올렸다(×2 에서는 1층 격전 결정타 0.7회, 16전 중 4전은 무너짐 0 → 처음 켜서 한 판 해 볼 때
# 못 볼 수 있어 한 단 더). 수치는 가안이고 실플레이 체감으로 다시 정한다.
const CHARGE_EDGE_HIT := 30.0
const CHARGE_SWEET_SPOT := 20.0
const CHARGE_HIT_WHILE_DEBUFFED := 15.0
const CHARGE_BOSS_SCRAMBLE_FAR := 30.0
const CHARGE_BOSS_SCRAMBLE_NEAR := 15.0
const CHARGE_SKILL_SHOT_RETURN := 28.0
const CHARGE_FRESH_DEBUFF := 30.0

# 패들 접점 구간. paddle_bounce_contact_shape_resolver 의 CENTER/SMASH 문턱과 같은 값이다.
const SWEET_SPOT_THRESHOLD := 0.05
const EDGE_HIT_THRESHOLD := 0.75
# 보스가 받아내려고 가로로 움직인 거리 / 전장 폭.
const SCRAMBLE_FAR_RATIO := 0.45
const SCRAMBLE_NEAR_RATIO := 0.30
# 같은 상태이상 원천이 짧게 끊겼다 다시 걸리며 게이지를 연달아 채우지 않게 한다(GRT-011 계열).
const FRESH_DEBUFF_COOLDOWN_SEC := 0.75

const MOMENTUM_STEP := 0.10
const RESISTANCE_STEP := 0.25
const RESISTANCE_MAX := 1.0
const LEAGUE_CHARGE_SCALE := {
	"junior": 1.15,
	"champion": 1.0,
	"limit": 0.95,
	"mythic": 0.9,
}
# 헬렐레 = 무너짐 타구가 보스 접촉선에 닿기까지 걸리는 시간 × 리그 비율. 나머지 시간에 보스가 정신을 차려 쫓는다.
# 챔피언 0.6: 보통 빠르기 공(약 1.1초 비행)이면 보스는 0.44초 동안 약 250px(패들 반폭 포함)을 따라잡는다.
const DIZZY_FLIGHT_RATIO := {
	"junior": 0.7,
	"champion": 0.6,
	"limit": 0.55,
	"mythic": 0.5,
}
# 비행 시간을 모를 때(공이 이미 접촉선 위 등) 쓰는 길이.
const DIZZY_FALLBACK_SECONDS := {
	"junior": 1.0,
	"champion": 0.9,
	"limit": 0.8,
	"mythic": 0.7,
}
const DIZZY_MIN_SEC := 0.3
const DIZZY_MAX_SEC := 1.5
# 무너짐 타구가 보스 줄을 지날 때까지(+넉넉한 여유) 보스는 대시를 못 쓴다. 보스가 그 공을 받아치면 곧바로 풀린다.
# 이 상태(출처 SOURCE)는 무너짐 표식도 겸한다: 득점 취소 경로(오딘·반칙 호루라기·부활)의 reset_ball 이 상태이상을
# 지우면 결정타 기회도 같이 끝난다(표식이 다음 랠리로 새지 않는다).
const BREAK_DASH_BLOCK_MARGIN_SEC := 0.75
const BREAK_DASH_BLOCK_FALLBACK_SEC := 2.0
const BOSS_SCORE_KEEP_RATIO := 0.75
# 공이 보스 쪽으로 간다고 보는 세로 속도 문턱(px/frame, 위쪽이 음수).
const TOWARD_BOSS_VEL_Y := -0.05

const BOSS_DEBUFF_STATUSES: Array[String] = ["stun", "slow", "confusion", "reverse", "dash_block", "slip", "burn"]

var _value := 0.0
var _pending_break := false
# 가득 찬 채 끝난 랠리가 넘긴 무너짐 대기는 서브(자동 발사)가 아니라 플레이어가 실제로 친 타구에서만 시작한다.
var _await_player_hit := false
var _break_count := 0
var _league := "champion"
var _dizzy_active := false
# 무너짐 타구가 아직 살아 있다(보스가 받아치기 전·랠리가 끝나기 전). 이 공으로 득점하면 결정타다.
var _break_shot_live := false
var _debuff_cooldown := 0.0
var _debuff_serial_seen := -1
var _boss_x_at_player_hit := 0.0
var _has_boss_x_mark := false
var _last_break_frames := 0.0
var _break_serial := 0
var _decisive_count := 0
var _charge_total := 0.0
var _charge_counts: Dictionary = {}


func reset() -> void:
	_value = 0.0
	_pending_break = false
	_await_player_hit = false
	_break_count = 0
	_dizzy_active = false
	_break_shot_live = false
	_debuff_cooldown = 0.0
	_debuff_serial_seen = -1
	_boss_x_at_player_hit = 0.0
	_has_boss_x_mark = false
	_last_break_frames = 0.0
	_decisive_count = 0
	_charge_total = 0.0
	_charge_counts.clear()


# 랠리가 끝날 때(득점 경계). 게이지 값은 득점 규칙(resolve_score)이 따로 정한다.
# 가득 찬 채 끝난 랠리(플레이어 일반 득점)는 무너짐 대기를 다음 랠리로 넘긴다 — 값 100 에
# 대기가 없으면 charge() 가 더할 자리가 없어 게이지가 영영 멈춘다.
func reset_rally() -> void:
	_pending_break = _value >= GAUGE_MAX
	_await_player_hit = _pending_break
	_has_boss_x_mark = false
	_dizzy_active = false
	_break_shot_live = false


# 매치가 끝난 득점(승리·패배) 뒤: 남은 게이지는 의미가 없다. 결과·전리품 화면에 띠가 떠 있지 않게 비운다.
func clear_for_match_end() -> void:
	_value = 0.0
	_pending_break = false
	_await_player_hit = false
	_has_boss_x_mark = false
	_break_shot_live = false


func configure_league(league_mode: String) -> void:
	_league = BattleSceneConfig.normalize_league_mode(league_mode)


func get_league() -> String:
	return _league


# 공통 충전 입구. 반환 = 실제로 더해진 양.
func charge(kind: String, base_amount: float, rally_tier: int = 0) -> float:
	if _value >= GAUGE_MAX:
		_pending_break = true
	# 무너짐 타구가 끝나기 전에는 다음 게이지를 채우지 않는다(헬렐레가 짧아져도 같은 공으로 다시 차지 않게).
	if base_amount <= 0.0 or _pending_break or _dizzy_active or _break_shot_live:
		return 0.0
	var amount: float = base_amount * get_charge_multiplier(rally_tier)
	var before: float = _value
	_value = minf(GAUGE_MAX, _value + amount)
	var applied: float = _value - before
	if applied <= 0.0:
		return 0.0
	_charge_total += applied
	_charge_counts[kind] = int(_charge_counts.get(kind, 0)) + 1
	if _value >= GAUGE_MAX:
		_pending_break = true
		# 채운 공에서는 무너지지 않는다. 플레이어의 다음 타구(note_player_paddle_hit)가 대기를 연다.
		_await_player_hit = true
	return applied


func get_charge_multiplier(rally_tier: int = 0) -> float:
	var momentum: float = 1.0 + MOMENTUM_STEP * float(clampi(rally_tier, 0, 5))
	var league_scale: float = float(LEAGUE_CHARGE_SCALE.get(_league, 1.0))
	var resistance: float = 1.0 + minf(RESISTANCE_MAX, RESISTANCE_STEP * float(_break_count))
	return momentum * league_scale / resistance


# 플레이어 패들 타격(공 경로). hit_pos 는 -1..1 접점, boss_center_x 는 이 순간 보스 중심.
func note_player_paddle_hit(hit_pos: float, boss_center_x: float, boss_debuffed: bool, rally_tier: int = 0) -> float:
	_await_player_hit = false
	_boss_x_at_player_hit = boss_center_x
	_has_boss_x_mark = true
	var applied := 0.0
	var contact: float = absf(hit_pos)
	if contact > EDGE_HIT_THRESHOLD:
		applied += charge(KIND_EDGE_HIT, CHARGE_EDGE_HIT, rally_tier)
	elif contact < SWEET_SPOT_THRESHOLD:
		applied += charge(KIND_SWEET_SPOT, CHARGE_SWEET_SPOT, rally_tier)
	if boss_debuffed:
		applied += charge(KIND_HIT_WHILE_DEBUFFED, CHARGE_HIT_WHILE_DEBUFFED, rally_tier)
	return applied


# 보스가 공을 받아낸 순간(공 경로). 직전 플레이어 타격 이후 보스가 가로로 움직인 거리로 "휘둘림"을 잰다.
func note_boss_return(boss_center_x: float, field_width: float, skill_shot: bool, rally_tier: int = 0) -> float:
	if _break_shot_live:
		# 보스가 무너짐 타구를 받아냈다: 결정타 기회는 끝났고, 그 공의 휘두르기·초식으로 게이지를 다시 채우지 않는다.
		# 대시 불가 상태는 다음 효과 틱(update)이 푼다.
		_break_shot_live = false
		_has_boss_x_mark = false
		return 0.0
	var applied := 0.0
	if _has_boss_x_mark and field_width > 1.0:
		var travel_ratio: float = absf(boss_center_x - _boss_x_at_player_hit) / field_width
		if travel_ratio >= SCRAMBLE_FAR_RATIO:
			applied += charge(KIND_BOSS_SCRAMBLE_FAR, CHARGE_BOSS_SCRAMBLE_FAR, rally_tier)
		elif travel_ratio >= SCRAMBLE_NEAR_RATIO:
			applied += charge(KIND_BOSS_SCRAMBLE_NEAR, CHARGE_BOSS_SCRAMBLE_NEAR, rally_tier)
	_has_boss_x_mark = false
	if skill_shot:
		applied += charge(KIND_SKILL_SHOT_RETURN, CHARGE_SKILL_SHOT_RETURN, rally_tier)
	return applied


# 효과 틱(프레임당 1회). ball_live = 랠리 중(공 활성·서브 대기 아님·스코어보드 아님).
# flight_frames = 공이 보스 접촉선에 닿기까지 남은 프레임(모르면 음수). 헬렐레를 그만큼 늘린다.
# 반환 = 이번 틱에 무너짐(헬렐레)이 시작됐는가. 매 프레임 불리므로 사전을 만들지 않는다.
func update(
	delta: float,
	ball_vel_y: float,
	ball_live: bool,
	status_effect_state: Object,
	rally_tier: int = 0,
	flight_frames: float = -1.0
) -> bool:
	var step: float = maxf(0.0, delta)
	_debuff_cooldown = maxf(0.0, _debuff_cooldown - step)
	_dizzy_active = is_boss_dizzy(status_effect_state)
	if _break_shot_live and not ball_live:
		# 공이 죽었다(득점·취소·서브 대기). 득점이면 판정은 이미 초크 포인트에서 읽혔다.
		_break_shot_live = false
	if not _break_shot_live and status_effect_state != null and status_effect_state.has_method("has_status_source"):
		if bool(status_effect_state.has_status_source(TARGET_BOSS, STATUS_DASH_BLOCK, SOURCE)):
			status_effect_state.clear_status(TARGET_BOSS, STATUS_DASH_BLOCK, SOURCE)

	var serial: int = _read_fresh_debuff_serial(status_effect_state)
	if _debuff_serial_seen < 0:
		_debuff_serial_seen = serial
	elif serial != _debuff_serial_seen:
		_debuff_serial_seen = serial
		if ball_live and _debuff_cooldown <= 0.0:
			if charge(KIND_FRESH_DEBUFF, CHARGE_FRESH_DEBUFF, rally_tier) > 0.0:
				_debuff_cooldown = FRESH_DEBUFF_COOLDOWN_SEC

	if not _pending_break or not ball_live or _await_player_hit:
		return false
	if ball_vel_y > TOWARD_BOSS_VEL_Y:
		return false
	return _start_break(status_effect_state, flight_frames) > 0.0


static func resolve_dizzy_frames(league: String, flight_frames: float) -> float:
	if flight_frames <= 0.0:
		return float(DIZZY_FALLBACK_SECONDS.get(league, 0.9)) * 60.0
	var ratio: float = float(DIZZY_FLIGHT_RATIO.get(league, 0.6))
	return clampf(flight_frames * ratio, DIZZY_MIN_SEC * 60.0, DIZZY_MAX_SEC * 60.0)


static func resolve_dash_block_frames(flight_frames: float) -> float:
	if flight_frames <= 0.0:
		return BREAK_DASH_BLOCK_FALLBACK_SEC * 60.0
	return flight_frames + BREAK_DASH_BLOCK_MARGIN_SEC * 60.0


func _start_break(status_effect_state: Object, flight_frames: float = -1.0) -> float:
	if status_effect_state == null or not status_effect_state.has_method("apply_status"):
		return 0.0
	var frames: float = resolve_dizzy_frames(_league, flight_frames)
	status_effect_state.apply_status(TARGET_BOSS, STATUS_STUN, frames, {}, SOURCE)
	status_effect_state.apply_status(TARGET_BOSS, STATUS_DASH_BLOCK, resolve_dash_block_frames(flight_frames), {}, SOURCE)
	_pending_break = false
	_value = 0.0
	_break_count += 1
	_break_serial += 1
	_dizzy_active = true
	_break_shot_live = true
	# 무너짐 타구를 보스가 막아도 그 공의 "휘두르기"로 게이지를 다시 채우지 않는다.
	_has_boss_x_mark = false
	_last_break_frames = frames
	return frames


func is_boss_dizzy(status_effect_state: Object) -> bool:
	if status_effect_state == null or not status_effect_state.has_method("has_status_source"):
		return false
	return bool(status_effect_state.has_status_source(TARGET_BOSS, STATUS_STUN, SOURCE))


static func is_boss_debuffed(status_effect_state: Object) -> bool:
	if status_effect_state == null or not status_effect_state.has_method("has_status"):
		return false
	for status_id in BOSS_DEBUFF_STATUSES:
		if bool(status_effect_state.has_status(TARGET_BOSS, status_id)):
			return true
	return false


# 득점 초크 포인트, 점수 흐름보다 먼저(취소 경로의 reset_ball 이 스턴을 지우기 전). 상태를 바꾸지 않는다.
# 결정타 = 무너뜨린 그 공이 보스에 닿지 않고 득점. 헬렐레가 먼저 풀려도(보스가 쫓아와도) 못 막았으면 결정타다.
# 무너짐 표식(SOURCE 의 dash_block)이 살아 있어야 한다: 점수 흐름의 취소 경로가 상태이상을 지운 뒤 읽으면 놓친다
# (그래서 득점 초크 포인트는 흐름보다 먼저 읽는다).
func is_decisive_window(status_effect_state: Object) -> bool:
	if not _break_shot_live or status_effect_state == null or not status_effect_state.has_method("has_status_source"):
		return false
	return bool(status_effect_state.has_status_source(TARGET_BOSS, STATUS_DASH_BLOCK, SOURCE))


# 점수가 실제로 받아들여진 뒤 한 번(취소된 득점에는 부르지 않는다).
func resolve_score(scoring_side: String, decisive: bool) -> void:
	if scoring_side == "player":
		if decisive:
			_decisive_count += 1
	elif scoring_side == "boss":
		_value *= BOSS_SCORE_KEEP_RATIO
	reset_rally()


func _read_fresh_debuff_serial(status_effect_state: Object) -> int:
	if status_effect_state == null or not status_effect_state.has_method("get_boss_fresh_debuff_serial"):
		return 0
	return int(status_effect_state.get_boss_fresh_debuff_serial())


func get_value() -> float:
	return _value


func get_fill_ratio() -> float:
	return clampf(_value / GAUGE_MAX, 0.0, 1.0)


func is_pending_break() -> bool:
	return _pending_break


func is_dizzy_active() -> bool:
	return _dizzy_active


func get_break_count() -> int:
	return _break_count


func get_break_serial() -> int:
	return _break_serial


func is_break_shot_live() -> bool:
	return _break_shot_live


func get_decisive_count() -> int:
	return _decisive_count


func get_debug_state() -> Dictionary:
	return {
		"value": _value,
		"pending_break": _pending_break,
		"await_player_hit": _await_player_hit,
		"break_count": _break_count,
		"break_serial": _break_serial,
		"league": _league,
		"dizzy_active": _dizzy_active,
		"break_shot_live": _break_shot_live,
		"last_break_frames": _last_break_frames,
		"decisive_count": _decisive_count,
		"charge_total": _charge_total,
		"charge_counts": _charge_counts.duplicate(),
		"has_boss_x_mark": _has_boss_x_mark,
	}

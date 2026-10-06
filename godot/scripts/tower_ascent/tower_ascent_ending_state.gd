extends RefCounted

const TowerAscentEndingLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_ending_localization.gd"
)
const TowerAscentRecordStore := preload(
	"res://scripts/tower_ascent/tower_ascent_record_store.gd"
)
const TowerAuditionBuildConfig := preload(
	"res://scripts/tower_ascent/tower_audition_build_config.gd"
)
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)

const JUDGMENT_NONE := ""
const JUDGMENT_STANDARD_CLEAR := "standard_clear"
const JUDGMENT_CHOICE_REQUIRED := "choice_required"
const CHOICE_DESCEND := "descend"
const CHOICE_CONTINUE := "continue"

# 엔딩 선택 확정 계약 (화면 전환 연출 조사 2026-09-23 §3 결함).
# 런의 최대 분기점인데 첫 좌클릭·첫 Enter/Space 가 곧바로 커밋했다. 기본 선택이
# "하산한다"(= 런 종료·기록 확정)라 전투에서 넘어오며 누르던 Space 한 번, 또는 호버
# 표시가 없던 오클릭 한 번으로 런이 끝날 수 있었다.
#   1. 진입 유예: 패널이 처음 그려진 뒤 CHOICE_ENTRY_GRACE_MSEC 동안 확정 입력은 버린다.
#   2. 두 번 눌러 확정: 첫 확정 입력은 그 선택지를 지정만 하고, 같은 선택지에 한 번 더
#      와야 커밋 신호를 준다. 선택이 다른 쪽으로 옮겨 가면 지정은 풀린다.
#   3. 지정·유예 시계는 저장하지 않는다(export_state 밖). 복원은 reset() 을 거치므로
#      항상 지정 없음·유예 처음부터다.
# 시계는 벽시계(ms)이고 테스트는 now_msec 를 넣는다. 탑 흐름 프레임 틱은 모달 게이트에
# 따라 건너뛰어질 수 있어 유예가 영영 안 끝나는 경로를 만들 수 있으므로 쓰지 않는다.
const CHOICE_ENTRY_GRACE_MSEC := 450
const CHOICE_CONFIRM_IGNORED := "ignored"
const CHOICE_CONFIRM_ARMED := "armed"
const CHOICE_CONFIRM_COMMIT := "commit"

var _resolution_id := ""
var _judgment := JUDGMENT_NONE
var _teaser_required := false
var _teaser_presented := false
var _choice_required := false
var _choice := ""
var _route_unlocked := false
var _terminal_committed := false
var _selected_choice_index := 0
var _clear_floor := TowerAuditionBuildConfig.STANDARD_CLEAR_FLOOR
# 확정 계약의 일시 상태(저장 안 함). -1 = 아직 그려지지 않음 / 지정 없음.
var _choice_presented_msec := -1
var _armed_choice_index := -1


func reset() -> void:
	_reset_choice_interaction()
	_resolution_id = ""
	_judgment = JUDGMENT_NONE
	_teaser_required = false
	_teaser_presented = false
	_choice_required = false
	_choice = ""
	_route_unlocked = false
	_terminal_committed = false
	_selected_choice_index = 0
	_clear_floor = TowerAuditionBuildConfig.STANDARD_CLEAR_FLOOR


func resolve_floor_nine(
	run_id: String,
	resolution_id: String,
	record_store: Object,
	clear_floor: int = TowerAuditionBuildConfig.STANDARD_CLEAR_FLOOR
) -> Dictionary:
	var normalized_run_id := run_id.strip_edges()
	var normalized_resolution_id := resolution_id.strip_edges()
	if normalized_run_id.is_empty():
		return _result(false, false, "invalid_run_id")
	if normalized_resolution_id.is_empty():
		return _result(false, false, "invalid_resolution_id")
	if not _resolution_id.is_empty():
		if _resolution_id != normalized_resolution_id:
			return _result(false, false, "resolution_id_conflict")
		return _result(true, false, "already_resolved")
	if (
		record_store == null
		or not record_store.has_method("has_fake_ending_clear")
		or not record_store.has_method("record_clear")
	):
		return _result(false, false, "record_store_unavailable")

	_resolution_id = normalized_resolution_id
	_clear_floor = maxi(1, clear_floor)
	# 재클리어의 하산/더 오른다 선택은 신선계가 열려 있을 때만 연다. 닫혀 있으면(기본, 사용자 2026-10-07)
	# 다시 깬 판도 첫 클리어처럼 기록 → 가짜 끝 예고 → 정산으로 끝나 "더 오른다"가 보이지 않는다.
	if bool(record_store.call("has_fake_ending_clear")) and TowerAscentFeatureFlags.is_immortal_realm_enabled():
		_judgment = JUDGMENT_CHOICE_REQUIRED
		_choice_required = true
		_reset_choice_interaction()
		return _result(true, true, "choice_required")

	var record_result: Dictionary = record_store.call(
		"record_clear",
		_clear_floor,
		TowerAscentRecordStore.ENDING_STANDARD,
		false,
		"%s:standard_clear" % normalized_resolution_id
	)
	if not bool(record_result.get("accepted", false)):
		reset()
		return _result(false, false, str(record_result.get("reason", "record_commit_failed")))
	_judgment = JUDGMENT_STANDARD_CLEAR
	_teaser_required = true
	_terminal_committed = true
	return _result(true, true, "standard_clear_committed")


func mark_teaser_presented() -> Dictionary:
	if _judgment != JUDGMENT_STANDARD_CLEAR or not _teaser_required:
		return _result(false, false, "teaser_not_required")
	if _teaser_presented:
		return _result(true, false, "already_presented")
	_teaser_presented = true
	return _result(true, true, "teaser_presented")


func move_choice_selection(direction: int) -> void:
	if direction != 0:
		_set_selected_choice_index(posmod(_selected_choice_index + signi(direction), 2))


func select_choice_index(index: int) -> bool:
	if index < 0 or index >= 2:
		return false
	_set_selected_choice_index(index)
	return true


func get_selected_choice() -> String:
	return CHOICE_DESCEND if _selected_choice_index <= 0 else CHOICE_CONTINUE


func get_selected_choice_index() -> int:
	return _selected_choice_index


# 확정 입력 1회를 처리한다. 반환: CHOICE_CONFIRM_IGNORED / ARMED / COMMIT.
# COMMIT 이어도 여기서 커밋하지 않는다. 호출자가 commit_choice 경로(저장 포함)를 탄다.
# index 는 확정하려는 선택지다. 현재 선택과 다르면 선택을 옮기고(= 지정 해제) 새로 지정한다.
func request_choice_confirm(index: int, now_msec: int = -1) -> String:
	if _judgment != JUDGMENT_CHOICE_REQUIRED or not _choice.is_empty():
		return CHOICE_CONFIRM_IGNORED
	if index < 0 or index >= 2:
		return CHOICE_CONFIRM_IGNORED
	if not is_choice_input_open(now_msec):
		return CHOICE_CONFIRM_IGNORED
	if index != _selected_choice_index:
		_set_selected_choice_index(index)
	if _armed_choice_index == index:
		_armed_choice_index = -1
		return CHOICE_CONFIRM_COMMIT
	_armed_choice_index = index
	return CHOICE_CONFIRM_ARMED


func get_armed_choice_index() -> int:
	return _armed_choice_index


# 지정을 푼다(ESC·우클릭 취소). 풀린 것이 있었으면 true.
func disarm_choice() -> bool:
	var was_armed := _armed_choice_index >= 0
	_armed_choice_index = -1
	return was_armed


# 패널이 처음 그려진 순간부터 유예를 잰다. 그리기 전에는(복원 직후 포함) 입력을 받지 않는다.
func is_choice_input_open(now_msec: int = -1) -> bool:
	if _choice_presented_msec < 0:
		return false
	return _now_msec(now_msec) - _choice_presented_msec >= CHOICE_ENTRY_GRACE_MSEC


func mark_choice_presented(now_msec: int = -1) -> void:
	if _choice_presented_msec < 0:
		_choice_presented_msec = _now_msec(now_msec)


func _set_selected_choice_index(index: int) -> void:
	if index == _selected_choice_index:
		return
	_selected_choice_index = index
	# 지정은 그 선택지에 대한 것이다. 선택이 옮겨 가면 확정 대기도 같이 풀린다.
	_armed_choice_index = -1


func _reset_choice_interaction() -> void:
	_choice_presented_msec = -1
	_armed_choice_index = -1


func _now_msec(now_msec: int) -> int:
	return now_msec if now_msec >= 0 else Time.get_ticks_msec()


func commit_choice(choice: String, record_store: Object) -> Dictionary:
	var normalized_choice := choice.strip_edges().to_lower()
	if _judgment != JUDGMENT_CHOICE_REQUIRED:
		return _result(false, false, "choice_not_available")
	if normalized_choice not in [CHOICE_DESCEND, CHOICE_CONTINUE]:
		return _result(false, false, "invalid_choice")
	if not _choice.is_empty():
		if _choice != normalized_choice:
			return _result(false, false, "choice_is_irreversible")
		return _result(true, false, "already_committed")
	if normalized_choice == CHOICE_DESCEND:
		if record_store == null or not record_store.has_method("record_clear"):
			return _result(false, false, "record_store_unavailable")
		var record_result: Dictionary = record_store.call(
			"record_clear",
			_clear_floor,
			TowerAscentRecordStore.ENDING_STANDARD,
			false,
			"%s:standard_clear" % _resolution_id
		)
		if not bool(record_result.get("accepted", false)):
			return _result(false, false, str(record_result.get("reason", "record_commit_failed")))
	_choice = normalized_choice
	_choice_required = false
	_route_unlocked = normalized_choice == CHOICE_CONTINUE
	_terminal_committed = normalized_choice == CHOICE_DESCEND
	return _result(true, true, "choice_committed")


func is_teaser_pending() -> bool:
	return _teaser_required and not _teaser_presented


func export_state() -> Dictionary:
	return {
		"resolution_id": _resolution_id,
		"judgment": _judgment,
		"teaser_required": _teaser_required,
		"teaser_presented": _teaser_presented,
		"choice_required": _choice_required,
		"choice": _choice,
		"route_unlocked": _route_unlocked,
		"terminal_committed": _terminal_committed,
		"selected_choice_index": _selected_choice_index,
		"clear_floor": _clear_floor,
	}


func restore_state(value: Variant) -> bool:
	reset()
	if not (value is Dictionary):
		return true
	var source := value as Dictionary
	var judgment := str(source.get("judgment", JUDGMENT_NONE))
	if judgment not in [JUDGMENT_NONE, JUDGMENT_STANDARD_CLEAR, JUDGMENT_CHOICE_REQUIRED]:
		return false
	_resolution_id = str(source.get("resolution_id", "")).strip_edges()
	_judgment = judgment
	_teaser_required = bool(source.get("teaser_required", false))
	_teaser_presented = bool(source.get("teaser_presented", false))
	_choice_required = bool(source.get("choice_required", false))
	_choice = str(source.get("choice", "")).strip_edges()
	_route_unlocked = bool(source.get("route_unlocked", false))
	_terminal_committed = bool(source.get("terminal_committed", false))
	_selected_choice_index = clampi(int(source.get("selected_choice_index", 0)), 0, 1)
	_clear_floor = maxi(1, int(source.get("clear_floor", TowerAuditionBuildConfig.STANDARD_CLEAR_FLOOR)))
	if _judgment == JUDGMENT_NONE:
		return _resolution_id.is_empty()
	if _resolution_id.is_empty():
		return false
	if _judgment == JUDGMENT_STANDARD_CLEAR:
		return _teaser_required and _terminal_committed and not _choice_required
	if _choice.is_empty():
		return _choice_required and not _terminal_committed and not _route_unlocked
	if _choice == CHOICE_DESCEND:
		return not _choice_required and _terminal_committed and not _route_unlocked
	if _choice == CHOICE_CONTINUE:
		return not _choice_required and not _terminal_committed and _route_unlocked
	return false


func get_clear_floor() -> int:
	return _clear_floor


func build_teaser_view_model() -> Dictionary:
	return {
		"title": TowerAscentEndingLocalization.text(TowerAscentEndingLocalization.KEY_TEASER_TITLE),
		"body": TowerAscentEndingLocalization.text(TowerAscentEndingLocalization.KEY_TEASER_BODY),
		"prompt": TowerAscentEndingLocalization.text(TowerAscentEndingLocalization.KEY_TEASER_PROMPT),
	}


# 그리기 경로가 매 프레임 부른다. 첫 호출이 "패널이 보이기 시작한 순간"이라 유예 시계가 여기서 선다.
func build_choice_view_model(now_msec: int = -1) -> Dictionary:
	mark_choice_presented(now_msec)
	var prompt_key := TowerAscentEndingLocalization.KEY_CHOICE_PROMPT
	if _armed_choice_index == 0:
		prompt_key = TowerAscentEndingLocalization.KEY_CHOICE_CONFIRM_DESCEND
	elif _armed_choice_index == 1:
		prompt_key = TowerAscentEndingLocalization.KEY_CHOICE_CONFIRM_CONTINUE
	return {
		"title": TowerAscentEndingLocalization.text(TowerAscentEndingLocalization.KEY_CHOICE_TITLE),
		"body": TowerAscentEndingLocalization.text(TowerAscentEndingLocalization.KEY_CHOICE_BODY),
		"prompt": TowerAscentEndingLocalization.text(prompt_key),
		"selected_index": _selected_choice_index,
		"armed_index": _armed_choice_index,
		"actions": [
			{
				"id": CHOICE_DESCEND,
				"label": TowerAscentEndingLocalization.text(TowerAscentEndingLocalization.KEY_CHOICE_DESCEND),
			},
			{
				"id": CHOICE_CONTINUE,
				"label": TowerAscentEndingLocalization.text(TowerAscentEndingLocalization.KEY_CHOICE_CONTINUE),
			},
		],
	}


func _result(accepted: bool, changed: bool, reason: String) -> Dictionary:
	return {
		"accepted": accepted,
		"changed": changed,
		"reason": reason,
		"state": export_state(),
	}

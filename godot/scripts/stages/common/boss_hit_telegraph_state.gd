extends RefCounted

# 보스 적중 예고 판정 (득점의 손맛 실험 B6, 2026-09-29). 게임플레이 상태를 읽기만 한다.
#
# 규칙: 공이 보스 쪽으로 가고 보스 접촉선까지 WINDOW_FRAMES 안에 들어오면, 이번 접촉에 발동할 준비된
# "타격" 카드가 있는지 한 번 본다. 있으면 무장(armed) → 연출이 보스 곁에 주홍 표식을 띄운다.
# 공이 돌아서거나(보스 반환·다른 반사) 창을 벗어나면 풀린다.
#
# 두 단계 API(할당 없는 틱): step_window() 가 "지금 카드를 읽어야 하는가"만 알려 주고, 호출자가 카드 소유자를
# 한 번 읽어 commit_evaluation() 으로 돌려준다. 창에 들어온 첫 틱에 한 번, 무장 전이면 REEVALUATE_FRAMES 마다
# 다시 본다(창 안에서 카드가 준비되는 경우). 매 프레임 HUD 사전을 만들지 않는다(GRT-028/032). 난수 없음.
#
# 거짓말 금지: 카드 판정은 boss_hit_telegraph_sources 가 카드 소유자의 실제 발동 조건으로 한다. 보스 스턴을 여기서
# 일괄로 막지 않는다 — 대부분의 타격 카드는 스턴 중에도 발동하고, 스턴을 보는 카드(비연·묵현)는 소유자 판정이 거른다.

const WINDOW_FRAMES := 24.0
const REEVALUATE_FRAMES := 4.0
const TOWARD_BOSS_VEL_Y := -0.05

var _in_window := false
var _armed := false
var _armed_card := ""
var _frames_since_eval := 0.0
var _approach := 0.0
var _side := 1.0
var _arm_serial := 0
var _evaluation_count := 0


func reset() -> void:
	_in_window = false
	_armed = false
	_armed_card = ""
	_frames_since_eval = 0.0
	_approach = 0.0
	_side = 1.0


# 틱마다 한 번. 반환 = 지금 카드 소유자를 읽어 commit_evaluation() 을 불러야 하는가.
func step_window(
	fps_scale: float,
	ball_pos: Vector2,
	ball_vel: Vector2,
	ball_radius: float,
	boss_pos: Vector2,
	boss_size: Vector2,
	ball_live: bool
) -> bool:
	var contact_frames: float = frames_to_boss_contact(ball_pos, ball_vel, ball_radius, boss_pos, boss_size)
	if not ball_live or contact_frames < 0.0 or contact_frames > WINDOW_FRAMES:
		_leave_window()
		return false
	var entered: bool = not _in_window
	_in_window = true
	_approach = 1.0 - clampf(contact_frames / WINDOW_FRAMES, 0.0, 1.0)
	var landing_x: float = ball_pos.x + ball_vel.x * contact_frames
	_side = -1.0 if landing_x < boss_pos.x + boss_size.x * 0.5 else 1.0
	if _armed:
		return false
	_frames_since_eval += maxf(0.0, fps_scale)
	if not entered and _frames_since_eval < REEVALUATE_FRAMES:
		return false
	_frames_since_eval = 0.0
	return true


# 반환 = 이번에 새로 무장했는가.
func commit_evaluation(card_id: String) -> bool:
	_evaluation_count += 1
	if not _in_window or _armed or card_id.is_empty():
		return false
	_armed = true
	_armed_card = card_id
	_arm_serial += 1
	return true


func _leave_window() -> void:
	_in_window = false
	_armed = false
	_armed_card = ""
	_frames_since_eval = 0.0


# 공 중심이 보스 접촉선(히트박스 아래 + 공 반지름)에 닿기까지 남은 프레임. 보스 쪽으로 가지 않으면 -1.
static func frames_to_boss_contact(
	ball_pos: Vector2,
	ball_vel: Vector2,
	ball_radius: float,
	boss_pos: Vector2,
	boss_size: Vector2
) -> float:
	if ball_vel.y > TOWARD_BOSS_VEL_Y:
		return -1.0
	var contact_y: float = boss_pos.y + boss_size.y + maxf(0.0, ball_radius)
	var gap: float = ball_pos.y - contact_y
	if gap < 0.0:
		return -1.0
	return gap / maxf(0.001, -ball_vel.y)


func is_armed() -> bool:
	return _armed


func get_armed_card() -> String:
	return _armed_card


func get_approach() -> float:
	return _approach


func get_side() -> float:
	return _side


func get_arm_serial() -> int:
	return _arm_serial


func get_debug_state() -> Dictionary:
	return {
		"in_window": _in_window,
		"armed": _armed,
		"armed_card": _armed_card,
		"approach": _approach,
		"side": _side,
		"arm_serial": _arm_serial,
		"evaluation_count": _evaluation_count,
	}

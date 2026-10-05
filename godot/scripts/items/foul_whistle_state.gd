extends RefCounted

# 반전결(foul_whistle) 발동 상태. 시계는 animation_frame 하나다(60fps 프레임 단위, fps_scale 로 전진; GRT-007).
# 발동 → reset_frame 에 라운드 리셋 신호(reset_ready) → 소비(consume_reset_ready)는 리셋 신호만 끄고, 연출 꼬리
# (재시작 박자·여운)는 total_frames 까지 이어 흐른다. 2026-10-05 전까지는 소비가 clear() 로 연출을 리셋 순간에 잘라
# 냈다(포팅 결함: 원본 FoulWhistle.consume_reset_ready 도 연출을 끄지 않는다).
# 연출 소비자용 필드: serial(발동 회차; 호스트가 경계 tear_down 뒤 같은 회차를 되살리지 않는다), origin(실점 자리,
# 전장 좌표, 모르면 x < 0), last_update_msec(마지막 물리 갱신; 물리가 모달로 멈추면 연출을 숨긴다).

var animation_active := false
var animation_frame := 0.0
var reset_ready := false
var pending_round_reset := false
var last_loss_type := ""
var serial := 0
var origin := Vector2(-1.0, -1.0)
var last_update_msec := 0


func clear() -> void:
	animation_active = false
	animation_frame = 0.0
	reset_ready = false
	pending_round_reset = false
	last_loss_type = ""
	origin = Vector2(-1.0, -1.0)


# 라운드 경계 정리(신화 런타임 reset_round). 반전결 자신의 리셋(소비 직후 공 리셋)도 이 경계를 지나므로, 리셋을 이미
# 소비한 연출 꼬리는 남기고 나머지(아직 리셋 전인 발동)는 전부 지운다. 전체 초기화·해제는 clear() 다.
func clear_round() -> void:
	if is_presentation_tail():
		return
	clear()


func is_presentation_tail() -> bool:
	return animation_active and not pending_round_reset


func start(loss_type: String, origin_position: Vector2 = Vector2(-1.0, -1.0)) -> void:
	animation_active = true
	animation_frame = 0.0
	reset_ready = false
	pending_round_reset = true
	last_loss_type = loss_type
	serial += 1
	origin = origin_position
	last_update_msec = Time.get_ticks_msec()


func update(fps_scale: float, reset_frame: float, total_frames: float) -> void:
	if not animation_active:
		return
	animation_frame += max(0.0, fps_scale)
	last_update_msec = Time.get_ticks_msec()
	if pending_round_reset and not reset_ready and animation_frame >= reset_frame:
		reset_ready = true
	if animation_frame >= total_frames:
		animation_active = false


func consume_reset_ready() -> bool:
	if not pending_round_reset or not reset_ready:
		return false
	pending_round_reset = false
	reset_ready = false
	return true
